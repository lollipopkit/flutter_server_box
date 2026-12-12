import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/container/type.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:sqlite3/sqlite3.dart';

/// Per-server container settings: the runtime the user picked, and the host to
/// reach it on.
///
/// Not an [EntityStore]: both are children of `server`, so neither carries its
/// own `updated_at` and there is nothing here to tombstone. A change is a
/// change to the server, which is what [ServerStore.touch] records — and what
/// makes the row travel with the server it belongs to instead of arriving
/// before it.
///
/// The keys these replaced were `containerHost<type><serverId>` and
/// `providerConfig<serverId>` in one K-V store, so nothing stopped a host
/// belonging to a server that had been deleted, and a serverId beginning with
/// `docker` would have been read as a runtime name.
class ContainerStore {
  ContainerStore({this._onServerChanged, this._usePodman});

  final void Function()? _onServerChanged;
  final bool Function()? _usePodman;

  static const _serverTable = SyncedTable('server');

  Database get _db => SqliteDb.instance;

  /// The host for [id] under [type], or null to use the runtime's own default.
  String? fetch(String? id, ContainerType type) {
    if (id == null) return null;
    final rows = _db.select(
      'SELECT host FROM container_host WHERE server_id = ? AND type = ?;',
      [id, type.name],
    );
    return rows.singleOrNull?['host'] as String?;
  }

  void put(String id, ContainerType type, String host, {bool notify = true}) {
    SqliteStore.transact(() {
      _db.execute(
        'INSERT INTO container_host (server_id, type, host) VALUES (?, ?, ?) '
        'ON CONFLICT (server_id, type) DO UPDATE SET host = excluded.host;',
        [id, type.name, host],
      );
      _serverTable.stamp(id);
    });
    if (notify) _onServerChanged?.call();
  }

  /// The runtime chosen for [id], falling back to the global default.
  ContainerType getType(String id) {
    final rows = _db.select(
      'SELECT type FROM container_runtime WHERE server_id = ?;',
      [id],
    );
    final name = rows.singleOrNull?['type'] as String?;
    return ContainerType.values.firstWhereOrNull((e) => e.name == name) ??
        defaultType;
  }

  ContainerType get defaultType =>
      (_usePodman?.call() ?? SettingStore.resolve().usePodman.get())
      ? ContainerType.podman
      : ContainerType.docker;

  /// Records [type] for [id], or drops the row when it matches the default —
  /// so a later change to the global setting still reaches servers the user
  /// never chose one for.
  void setType(String id, ContainerType type, {bool notify = true}) {
    SqliteStore.transact(() {
      if (type == defaultType) {
        _db.execute('DELETE FROM container_runtime WHERE server_id = ?;', [id]);
      } else {
        _db.execute(
          'INSERT INTO container_runtime (server_id, type) VALUES (?, ?) '
          'ON CONFLICT (server_id) DO UPDATE SET type = excluded.type;',
          [id, type.name],
        );
      }
      _serverTable.stamp(id);
    });
    if (notify) _onServerChanged?.call();
  }

  /// Everything this store holds, keyed the way a backup carries it.
  ///
  /// One entry per server, so a restore writes both tables from one object
  /// rather than reconstructing the old flattened key names.
  Map<String, Object?> getAllMap() {
    final out = <String, Map<String, Object?>>{};
    for (final row in _db.select(
      'SELECT server_id, type, host FROM container_host;',
    )) {
      (out[row['server_id'] as String] ??= {})['host_${row['type']}'] =
          row['host'] as String;
    }
    for (final row in _db.select(
      'SELECT server_id, type FROM container_runtime;',
    )) {
      (out[row['server_id'] as String] ??= {})['runtime'] =
          row['type'] as String;
    }
    return out;
  }

  /// Restores the flattened map the v1 backup format carries.
  ///
  /// That format holds this store's old K-V keys verbatim:
  /// `containerHost<type><serverId>`, `providerConfig<serverId>`, and a bare
  /// `<serverId>` for the Docker host from before there was a runtime to name.
  void restoreLegacyMap(
    Map<String, Object?> flat, {
    bool notify = true,
    Map<String, String> serverIdMap = const {},
  }) {
    const hostPrefix = 'containerHost';
    const typePrefix = 'providerConfig';
    String remap(String id) => serverIdMap[id] ?? id;

    flat.forEach((key, value) {
      if (value is! String || value.isEmpty) return;
      if (key.startsWith(hostPrefix)) {
        final rest = key.substring(hostPrefix.length);
        final type = ContainerType.values.firstWhereOrNull(
          (e) => rest.startsWith(e.name),
        );
        if (type == null) return;
        _restoreHost(
          remap(rest.substring(type.name.length)),
          type,
          value,
          notify: notify,
        );
        return;
      }
      if (key.startsWith(typePrefix)) {
        final serverId = remap(key.substring(typePrefix.length));
        final type = ContainerType.values.firstWhereOrNull(
          (e) => value.endsWith(e.name),
        );
        if (type == null || !_known(serverId)) return;
        setType(serverId, type, notify: notify);
        return;
      }
      _restoreHost(remap(key), ContainerType.docker, value, notify: notify);
    });
  }

  void _restoreHost(
    String serverId,
    ContainerType type,
    String host, {
    bool notify = true,
  }) {
    if (!_known(serverId)) return;
    put(serverId, type, host, notify: notify);
  }

  /// Both tables have a foreign key, and a backup can name a server this device
  /// deleted.
  bool _known(String serverId) =>
      _db.select('SELECT 1 FROM server WHERE id = ?;', [serverId]).isNotEmpty;

  /// Writes one entry of [getAllMap] back. Skips a server that is not here:
  /// both tables have a foreign key, and a backup can name a server this
  /// device deleted.
  bool restoreOne(String serverId, Object? value, {bool notify = true}) {
    if (value is! Map || !_known(serverId)) return false;

    // Writing what is already there is not a restore. It used to delete and
    // reinsert unconditionally and stamp the server either way, so a sync pull
    // that changed nothing still marked every server as edited here — and this
    // device then looked like the newest copy of all of them, so the next push
    // overwrote the peer's genuinely newer edits.
    final desired = _desiredState(value);
    if (_currentState(serverId) == desired) return false;

    SqliteStore.transact(() {
      // One backup entry is the complete state for this server. Rows absent
      // from it were removed on the source device and must not survive here.
      _db.execute('DELETE FROM container_host WHERE server_id = ?;', [
        serverId,
      ]);
      _db.execute('DELETE FROM container_runtime WHERE server_id = ?;', [
        serverId,
      ]);

      for (final type in ContainerType.values) {
        final host = value['host_${type.name}'];
        if (host is! String || host.isEmpty) continue;
        _db.execute(
          'INSERT INTO container_host (server_id, type, host) VALUES (?, ?, ?);',
          [serverId, type.name, host],
        );
      }

      final runtime = ContainerType.values.firstWhereOrNull(
        (type) => type.name == value['runtime'],
      );
      if (runtime != null) {
        // Presence in the backup means it was explicit on the source device,
        // even when it happens to equal this device's current global default.
        _db.execute(
          'INSERT INTO container_runtime (server_id, type) VALUES (?, ?);',
          [serverId, runtime.name],
        );
      }
      // Not stamped: the server's timestamp is the one the incoming record
      // carried, which the server merge set before this. Stamping it now
      // would make a restored copy outrank later edits made elsewhere.
    });
    if (notify) _onServerChanged?.call();
    return true;
  }

  /// One server's whole container state, in a form two of them compare by
  /// value — a record holding a `Map` would compare the maps by identity.
  static String _stateKey(Map<String, String> hosts, String? runtime) {
    final types = hosts.keys.toList()..sort();
    return [
      for (final type in types) '$type=${hosts[type]}',
      '|$runtime',
    ].join('\x00');
  }

  /// The state as the backup entry describes it.
  String _desiredState(Map<Object?, Object?> value) {
    final hosts = <String, String>{};
    for (final type in ContainerType.values) {
      final host = value['host_${type.name}'];
      if (host is! String || host.isEmpty) continue;
      hosts[type.name] = host;
    }
    final runtime = ContainerType.values
        .firstWhereOrNull((type) => type.name == value['runtime'])
        ?.name;
    return _stateKey(hosts, runtime);
  }

  /// The state as the database holds it now.
  String _currentState(String serverId) {
    final hosts = <String, String>{};
    for (final row in _db.select(
      'SELECT type, host FROM container_host WHERE server_id = ?;',
      [serverId],
    )) {
      hosts[row['type'] as String] = row['host'] as String;
    }
    final runtime = _db
        .select('SELECT type FROM container_runtime WHERE server_id = ?;', [
          serverId,
        ])
        .map((row) => row['type'] as String)
        .firstOrNull;
    return _stateKey(hosts, runtime);
  }
}
