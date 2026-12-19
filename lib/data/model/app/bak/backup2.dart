import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/port_forward.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/schema.dart';

part 'backup2.freezed.dart';
part 'backup2.g.dart';

@freezed
abstract class BackupV2 with _$BackupV2 {
  const BackupV2._();

  /// Construct a backup with the latest format (v2).
  ///
  /// All `Map<String, dynamic>` are:
  /// ```json
  /// {
  ///   "key1": Model{},
  ///   "_lastModTime": {
  ///     "key1": 1234567890,
  ///   },
  /// }
  /// ```
  const factory BackupV2({
    required int version,
    required int date,
    required Map<String, Object?> spis,
    required Map<String, Object?> snippets,
    required Map<String, Object?> keys,
    required Map<String, Object?> container,
    required Map<String, Object?> history,
    required Map<String, Object?> settings,

    /// Absent from every file written before port forwards became a record of
    /// their own, so it defaults rather than being required — an older backup
    /// has to keep decoding.
    @Default(<String, Object?>{}) Map<String, Object?> portForwards,

    /// Absent from files written before built-in RDP/VNC support.
    @Default(<String, Object?>{}) Map<String, Object?> remoteDesktopProfiles,

    /// Reusable SOCKS5 / HTTP CONNECT SSH proxies (legacy pre-v53 backups).
    ///
    /// TODO(#2107): drop once pre-v53 backups are no longer supported.
    @Default(<String, Object?>{}) Map<String, Object?> sshProxies,

    /// Shared and server-owned credentials (`CredentialStore`, schema v53+).
    @Default(<String, Object?>{}) Map<String, Object?> credentials,

    /// Shared and server-owned topology nodes (`NodeStore`, schema v53+).
    @Default(<String, Object?>{}) Map<String, Object?> nodes,

    /// Reusable userspace Tailscale / Headscale accounts
    /// (`TailscaleAccountStore`). Only account configuration is backed up;
    /// each device's `tsnet` node keys stay local.
    @Default(<String, Object?>{}) Map<String, Object?> tailscaleAccounts,

    /// Same reason as [portForwards]: no file written before BMC support has
    /// one. A target whose `credId` names an account this map does not carry
    /// restores with the address and no account, which the editor shows.
    @Default(<String, Object?>{}) Map<String, Object?> bmcCredentials,

    /// Standalone and server-linked Redfish BMC targets (`BmcTargetStore`).
    /// Absent from files written at schema v43 and earlier, where BMC config
    /// lived under each server's `bmc` field.
    @Default(<String, Object?>{}) Map<String, Object?> bmcTargets,

    /// Each server's `PveConfig`, by server id — `PveStore.getAllMap`.
    ///
    /// The only place a file carries PVE. One written before PVE had a table
    /// of its own has no such section and restores without PVE; see
    /// `_pveToRestore`.
    @Default(<String, Object?>{}) Map<String, Object?> pve,

    /// The installed theme packages, by installation id — see
    /// `ThemeBackup`. Only beside [settings]: they are what the theme
    /// settings point at. Absent from files written before themes were
    /// carried (#1637), whose theme settings restore onto the default.
    @Default(<String, Object?>{}) Map<String, Object?> themes,

    /// The synced kv stores beside [settings], by name
    /// (`SyncRecorder.syncedStores`): the Agent's. Absent from files written
    /// before they synced.
    @Default(<String, Object?>{}) Map<String, Object?> stores,

    /// Plugin metadata, placement, custom catalog URL, and non-sensitive
    /// `PluginStore` KV entries (gated by `SyncCategory.plugins`). High-risk
    /// permissions (`process`, `root`) and Wasm binaries are never included.
    @Default(<String, Object?>{}) Map<String, Object?> plugins,
  }) = _BackupV2;

  /// Must stay a single expression with a cascade, not a block body.
  /// `Freezed.needsJsonSerializable` only enables JSON generation when the
  /// `fromJson` factory's body `is ExpressionFunctionBody`; with a block body
  /// it silently emits no `@JsonSerializable()`, json_serializable then writes
  /// no `backup2.g.dart`, and `toJson`/`_$BackupV2FromJson` stop existing. The
  /// checked-in generated files predate that check, so the breakage only shows
  /// up the next time codegen runs from scratch.
  factory BackupV2.fromJson(Map<String, dynamic> json) =>
      _$BackupV2FromJson(json)..validateRestorableTypedStores();

  /// Envelope version. Bumped to 3 with the nested `Spi.ssh` layout, so a
  /// reader can tell whether it understands the file before decoding it.
  ///
  /// Kept in step with [SchemaVersion.current]: the stores a backup carries
  /// are exactly the stores the schema describes, and two independent numbers
  /// would drift.
  static const formatVer = SchemaVersion.current;

  /// Whether a new backup is compressed before it is encrypted.
  ///
  /// TODO: remove this constant once no supported build predates it, and
  /// compress unconditionally.
  static const compressBackups = true;

  /// gzip's own header.
  static const _gzipMagic = [0x1f, 0x8b];

  /// The most a backup may expand to when decompressed.
  static const _maxPlainBytes = 256 * 1024 * 1024;

  /// [data] as written by backup: an encrypted backup opened with [password]
  /// (`AgeCryptor`: age, or the `LKFL_ENC` envelope of every build before),
  /// or a plain export.
  static Future<BackupV2> open(List<int> data, [String? password]) async =>
      BackupV2.fromPlainBytes(await unlock(data, password));

  /// [data] decrypted when it is encrypted ([password] required then), and
  /// as it is otherwise: gzip or JSON, what [BackupV2.fromPlainBytes] reads.
  static Future<Uint8List> unlock(List<int> data, String? password) async {
    if (!AgeCryptor.isEncrypted(data)) {
      return data is Uint8List ? data : Uint8List.fromList(data);
    }
    if (password == null || password.isEmpty) {
      throw const RemoteBackupPasswordMissing();
    }
    return AgeCryptor.decrypt(data, password);
  }

  /// What the envelope holds, or a plain export: gzip, or the JSON itself.
  factory BackupV2.fromPlainBytes(List<int> bytes) => BackupV2.fromJsonString(
    utf8.decode(_looksGzipped(bytes) ? gunzipCapped(bytes) : bytes),
  );

  factory BackupV2.fromJsonString(String jsonString) {
    final map = json.decode(jsonString) as Map<String, dynamic>;

    // Checked before decoding. `is num`, not `is int`: JSON has one number
    // type, so a writer emitting `13.0` reaches here as a `double`.
    final ver = map['version'];
    if (ver is num && ver > formatVer) {
      throw SchemaTooNewException(stored: ver.ceil(), supported: formatVer);
    }

    return BackupV2.fromJson(map);
  }

  String toJsonString() => json.encode(toJsonValue(toJson()));

  static Object? toJsonValue(Object? value) => _toJsonValue(value);

  static bool _looksGzipped(List<int> bytes) =>
      bytes.length >= 2 &&
      bytes[0] == _gzipMagic[0] &&
      bytes[1] == _gzipMagic[1];

  /// gunzip that stops rather than allocating whatever the stream asks for.
  @visibleForTesting
  static Uint8List gunzipCapped(List<int> bytes) {
    final out = BytesBuilder(copy: false);
    final decoder = gzip.decoder.startChunkedConversion(
      _CountingSink(out, _maxPlainBytes),
    );
    try {
      decoder.add(bytes);
      decoder.close();
    } catch (_) {
      try {
        decoder.close();
      } catch (_) {}
      rethrow;
    }
    return out.takeBytes();
  }

  void validateRestorableTypedStores() {
    _validateRestorableStore('spis', spis);
    _validateRestorableStore('snippets', snippets);
    _validateRestorableStore('keys', keys);
    _validateRestorableStore('portForwards', portForwards);
    _validateRestorableStore('remoteDesktopProfiles', remoteDesktopProfiles);
    _validateRestorableStore('sshProxies', sshProxies);
    _validateRestorableStore('credentials', credentials);
    _validateRestorableStore('nodes', nodes);
    _validateRestorableStore('tailscaleAccounts', tailscaleAccounts);
    _validateRestorableStore('bmcCredentials', bmcCredentials);
    _validateRestorableStore('bmcTargets', bmcTargets);
  }

  static bool isInternalStoreKey(String key) =>
      key.startsWith(StoreDefaults.prefixKey) ||
      key.startsWith(StoreDefaults.prefixKeyOld);
}

Object? _toEncodable(Object? value) {
  if (value is Enum) return value.name;

  return switch (value) {
    final Spi spi => spi.toJson(),
    final Snippet snippet => snippet.toJson(),
    final PrivateKeyInfo key => key.toJson(),
    final PortForwardConfig forward => forward.toJson(),
    final ServerCustom custom => custom.toJson(),
    final WakeOnLanCfg wolCfg => wolCfg.toJson(),
    final SshCredential ssh => ssh.toJson(),
    final SshProxy proxy => proxy.toJson(),
    final route.Credential cred => cred.toJson(),
    final Node node => node.toJson(),
    final ServerRoute serverRoute => serverRoute.toJson(),
    final SshUsage sshUsage => sshUsage.toJson(),
    final TailscaleAccount account => account.toJson(),
    final MonitorHttpCredential monitor => monitor.toJson(),
    final BmcCfg bmc => bmc.toJson(),
    final BmcCredential cred => cred.toJson(),
    final BmcTarget bmcTarget => bmcTarget.toJson(),
    final PveConfig pve => pve.toJson(),
    final RemoteDesktopProfile profile => profile.toJson(),
    _ => throw UnsupportedError(
      'Cannot JSON-encode ${value.runtimeType}: missing supported toJson()',
    ),
  };
}

Object? _toJsonValue(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return value;
  }
  if (value is Map) {
    return value.map((key, entryValue) {
      if (key is! String) {
        throw UnsupportedError(
          'Cannot JSON-encode map key ${key.runtimeType}: keys must be String',
        );
      }
      return MapEntry(key, _toJsonValue(entryValue));
    });
  }
  if (value is Iterable) {
    return value.map(_toJsonValue).toList(growable: false);
  }
  return _toJsonValue(_toEncodable(value));
}

void _validateRestorableStore(String storeName, Map<String, Object?> data) {
  for (final entry in data.entries) {
    if (BackupV2.isInternalStoreKey(entry.key) || entry.value == null) continue;
    if (entry.value is Map) continue;

    throw FormatException(
      'Backup contains corrupted $storeName entry "${entry.key}": '
      'expected JSON object, got ${entry.value.runtimeType}. '
      'Backups created by app versions 1.0.1448-1.0.1450 may be affected '
      'and cannot be fully restored.',
    );
  }
}

/// Counts what a decompressor produces and refuses past a limit.
final class _CountingSink implements Sink<List<int>> {
  _CountingSink(this._out, this._max);

  final BytesBuilder _out;
  final int _max;
  var _seen = 0;

  @override
  void add(List<int> chunk) {
    _seen += chunk.length;
    if (_seen > _max) {
      throw FormatException(
        'Backup expands past the $_max bytes this will decompress',
      );
    }
    _out.add(chunk);
  }

  @override
  void close() {}
}
