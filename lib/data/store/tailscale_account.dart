import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:sqlite3/sqlite3.dart';

/// Reusable userspace Tailscale / Headscale accounts, as rows in
/// `tailscale_account`.
class TailscaleAccountStore extends EntityStore<TailscaleAccount> {
  TailscaleAccountStore();

  @override
  String get table => 'tailscale_account';

  @override
  String idOf(TailscaleAccount item) => item.id;

  @override
  String? nameOf(TailscaleAccount item) => item.name;

  @override
  List<TailscaleAccount> readAll() => db
      .select(
        'SELECT id, name, control_url, hostname, auth_mode, auth_key, ephemeral '
        'FROM tailscale_account ORDER BY name;',
      )
      .map(_fromRow)
      .toList();

  static TailscaleAccount _fromRow(Row row) => TailscaleAccount(
    id: row['id'] as String,
    name: row['name'] as String,
    controlUrl: row['control_url'] as String?,
    hostname: row['hostname'] as String?,
    authMode: TailscaleAuthMode.fromName(row['auth_mode']),
    authKey: row['auth_key'] as String?,
    ephemeral: (row['ephemeral'] as int? ?? 0) == 1,
  );

  @override
  void write(TailscaleAccount item) => upsert(
    const [
      'id',
      'name',
      'control_url',
      'hostname',
      'auth_mode',
      'auth_key',
      'ephemeral',
    ],
    [
      item.id,
      item.name,
      item.controlUrl,
      item.hostname,
      item.authMode.name,
      item.authKey,
      item.ephemeral ? 1 : 0,
    ],
  );

  @override
  Map<String, dynamic> toJson(TailscaleAccount item) => item.toJson();

  @override
  TailscaleAccount decodeJson(Map<String, dynamic> json) =>
      TailscaleAccount.fromJson(json);

  @override
  TailscaleAccount reconcile(TailscaleAccount incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final existing = fetchByName(incoming.name);
    return existing == null ? incoming : incoming.copyWith(id: existing.id);
  }

  @override
  TailscaleAccount? fetchOne(String? id) => id == null ? null : fetchOneRaw(id);

  /// How many distinct servers reference [id] on SSH or Monitor HTTP.
  int serversUsing(String id) =>
      db.select(
            'SELECT COUNT(*) AS n FROM server '
            'WHERE ssh_tailscale_account_id = ? '
            '   OR monitor_tailscale_account_id = ?;',
            [id, id],
          ).single['n']
          as int;
}
