import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/db.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/schema.dart';

/// Schema v54 -> v55: the native `cloudflare` hop kind (#2130): `node` gains
/// `cf_hostname` and may reference a `cloudflare` credential (a service
/// token, in `credential.user` / `pwd`).
///
/// Rebuilds `credential` and `node` via the twelve-step create-copy-drop-rename
/// pattern because SQLite cannot alter table `CHECK` constraints in place. `foreign_keys` is
/// disabled and `legacy_alter_table` enabled outside the transaction so
/// self-referencing `node.via` and `server_route.node_id` foreign keys remain
/// intact across the swap.
class CloudflareNodeMigration extends SchemaMigration {
  const CloudflareNodeMigration();

  static const appliedAt = 54;

  @override
  int get from => appliedAt;

  @override
  bool get olderBuildsRead => false;

  static const _nodeV55Cols = '''
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "name" TEXT NULL,
  "owner_server_id" TEXT NULL REFERENCES server (id) ON DELETE CASCADE,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "via" TEXT NULL,
  "credential_id" TEXT NULL,
  "credential_kind" TEXT NULL,
  "account_id" TEXT NULL,
  "host" TEXT NULL,
  "port" INTEGER NULL,
  "legacy_algorithms" INTEGER NOT NULL DEFAULT 0 CHECK ("legacy_algorithms" IN (0, 1)),
  "control_path" TEXT NULL,
  "url" TEXT NULL,
  "cert_sha256" TEXT NULL,
  "allow_insecure" INTEGER NOT NULL DEFAULT 0 CHECK ("allow_insecure" IN (0, 1)),
  "proxy_type" TEXT NULL,
  "tailcat_address" TEXT NULL,
  "tailcat_derp_map_url" TEXT NULL,
  "command" TEXT NULL,
  "alias" TEXT NULL,
  "cf_hostname" TEXT NULL,
  PRIMARY KEY ("id"),
  FOREIGN KEY (via) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (credential_id, credential_kind) REFERENCES credential (id, kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (account_id) REFERENCES tailscale_account (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  CHECK (kind IN ('ssh', 'monitor', 'proxy', 'tailscale', 'tailcat', 'command', 'cloudflare', 'local')),
  CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL)),
  CHECK (port IS NULL OR port BETWEEN 1 AND 65535),
  CHECK (proxy_type IS NULL OR proxy_type IN ('socks5', 'http')),
  CHECK (kind != 'ssh' OR (host IS NOT NULL AND port BETWEEN 1 AND 65535 AND credential_id IS NOT NULL AND credential_kind = 'ssh' AND account_id IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'monitor' OR (url IS NOT NULL AND credential_id IS NOT NULL AND credential_kind = 'monitor' AND account_id IS NULL AND host IS NULL AND port IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'proxy' OR (proxy_type IN ('socks5', 'http') AND host IS NOT NULL AND port BETWEEN 1 AND 65535 AND ((credential_id IS NULL AND credential_kind IS NULL) OR (credential_id IS NOT NULL AND credential_kind = 'proxy')) AND account_id IS NULL AND url IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'tailscale' OR (account_id IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'tailcat' OR (tailcat_address IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND command IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'command' OR (command IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND cf_hostname IS NULL)),
  CHECK (kind != 'cloudflare' OR (via IS NULL AND ((credential_id IS NULL AND credential_kind IS NULL) OR (credential_id IS NOT NULL AND credential_kind = 'cloudflare')) AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'local' OR (via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL))
''';

  static const _credentialV55Cols = '''
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "name" TEXT NULL,
  "owner_server_id" TEXT NULL REFERENCES server (id) ON DELETE CASCADE,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "user" TEXT NULL,
  "pwd" TEXT NULL,
  "identity_agent" TEXT NULL,
  "forward_agent" INTEGER NOT NULL DEFAULT 0 CHECK ("forward_agent" IN (0, 1)),
  PRIMARY KEY ("id"),
  UNIQUE (id, kind),
  CHECK (kind IN ('ssh', 'monitor', 'proxy', 'cloudflare')),
  CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL)),
  CHECK (kind != 'ssh' OR user IS NOT NULL),
  CHECK (kind != 'monitor' OR (user IS NULL AND identity_agent IS NULL AND forward_agent = 0)),
  CHECK (kind != 'proxy' OR (identity_agent IS NULL AND forward_agent = 0)),
  CHECK (kind != 'cloudflare' OR (user IS NOT NULL AND pwd IS NOT NULL AND identity_agent IS NULL AND forward_agent = 0))
''';

  static const _credentialCols = '''
  updated_at, rev, id, kind, name, owner_server_id, held,
  user, pwd, identity_agent, forward_agent
''';

  static const _copiedCols = '''
  updated_at, rev, id, kind, name, owner_server_id, held,
  via, credential_id, credential_kind, account_id,
  host, port, legacy_algorithms, control_path,
  url, cert_sha256, allow_insecure,
  proxy_type, tailcat_address, tailcat_derp_map_url, command, alias
''';

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final columns = db
        .select('PRAGMA table_info(node);')
        .map((row) => row['name'] as String)
        .toSet();
    if (columns.isEmpty || columns.contains('cf_hostname')) return;
    // TODO: drop once no pre-merge `plugin-system` v54 dev builds remain.
    // Those builds reached v54 via `DropBenchmarkRunMigration` before `m053`
    // added `node.alias`, so migrating v54 -> v55 must add `alias` before
    // copying `_copiedCols`.
    if (!columns.contains('alias')) {
      await const NodeAliasMigration().apply();
    }

    db.execute('PRAGMA foreign_keys = OFF;');
    db.execute('PRAGMA legacy_alter_table = ON;');
    try {
      db.execute('BEGIN;');
      try {
        db.execute('DROP TABLE IF EXISTS credential_m054;');
        db.execute(
          'CREATE TABLE credential_m054 ($_credentialV55Cols) WITHOUT ROWID;',
        );
        db.execute(
          'INSERT INTO credential_m054 ($_credentialCols) '
          'SELECT $_credentialCols FROM credential;',
        );
        db.execute('DROP TABLE credential;');
        db.execute('ALTER TABLE credential_m054 RENAME TO credential;');

        db.execute('DROP TABLE IF EXISTS node_m054;');
        db.execute('CREATE TABLE node_m054 ($_nodeV55Cols) WITHOUT ROWID;');
        db.execute(
          'INSERT INTO node_m054 ($_copiedCols) SELECT $_copiedCols FROM node;',
        );
        db.execute('DROP TABLE node;');
        db.execute('ALTER TABLE node_m054 RENAME TO node;');
        AppDb.restoreIndexes();
        db.execute('COMMIT;');
      } catch (_) {
        db.execute('ROLLBACK;');
        rethrow;
      }
      final broken = db.select('PRAGMA foreign_key_check;');
      if (broken.isNotEmpty) {
        Loggers.app.warning(
          'm054 left ${broken.length} foreign key violations',
        );
      }
    } finally {
      db.execute('PRAGMA legacy_alter_table = OFF;');
      db.execute('PRAGMA foreign_keys = ON;');
    }
  }
}
