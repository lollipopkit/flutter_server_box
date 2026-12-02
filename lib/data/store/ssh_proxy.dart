import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:sqlite3/sqlite3.dart';

/// Reusable SSH proxies (SOCKS5 / HTTP CONNECT), as rows in `ssh_proxy`.
class SshProxyStore extends EntityStore<SshProxy> {
  SshProxyStore();

  @override
  String get table => 'ssh_proxy';

  @override
  String idOf(SshProxy item) => item.id;

  @override
  String? nameOf(SshProxy item) => item.name;

  @override
  List<SshProxy> readAll() => db
      .select(
        'SELECT id, name, type, host, port, user, pwd '
        'FROM ssh_proxy ORDER BY name;',
      )
      .map(_fromRow)
      .toList();

  static SshProxy _fromRow(Row row) => SshProxy(
    id: row['id'] as String,
    name: row['name'] as String,
    type: SshProxyType.fromName(row['type']),
    host: row['host'] as String,
    port: row['port'] as int,
    user: row['user'] as String?,
    pwd: row['pwd'] as String?,
  );

  @override
  void write(SshProxy item) => upsert(
    const ['id', 'name', 'type', 'host', 'port', 'user', 'pwd'],
    [
      item.id,
      item.name,
      item.type.name,
      item.host,
      item.port,
      item.user,
      item.pwd,
    ],
  );

  @override
  Map<String, dynamic> toJson(SshProxy item) => item.toJson();

  @override
  SshProxy decodeJson(Map<String, dynamic> json) => SshProxy.fromJson(json);

  @override
  SshProxy reconcile(SshProxy incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final existing = fetchByName(incoming.name);
    return existing == null ? incoming : incoming.copyWith(id: existing.id);
  }

  SshProxy? fetchOne(String? id) => id == null ? null : fetchOneRaw(id);

  /// How many servers reference [id].
  int serversUsing(String id) =>
      db.select('SELECT COUNT(*) AS n FROM server WHERE ssh_proxy_id = ?;', [
            id,
          ]).single['n']
          as int;
}
