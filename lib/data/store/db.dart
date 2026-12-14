import 'package:drift/drift.dart';
import 'package:fl_lib/fl_lib.dart' show SqliteDb;

part 'db.g.dart';

/// The entity schema, as Drift sees it.
///
/// Drift owns the DDL: two sources for one schema is the failure this whole
/// change exists to stop, and `tables_schema_test.dart` is the acceptance
/// test — every guarantee it asserts has to hold against what Drift creates.
///
/// Data classes carry a `Row` suffix because the app's own models are the
/// external interface and several share these names: a Drift `Snippet` and
/// the freezed `Snippet` in the same file would be unreadable.
///
/// What is *not* here: `setting` and `history`. Those stay rows in `kv` — 103
/// unrelated preferences with no relations and nothing that queries by field,
/// where adding one should stay a one-line change rather than a migration.

/// Columns every syncable record carries.
///
/// `updatedAt` is what an incremental pull selects on; `rev` separates two
/// edits inside one millisecond, which a clock cannot.
mixin SyncMeta on Table {
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();
  IntColumn get rev => integer().withDefault(const Constant(0))();
}

/// `name` is what the user typed and what the UI lists; `id` is what
/// [Servers.sshKeyId] points at, so renaming a key cannot orphan a server.
@DataClassName('PrivateKeyRow')
class PrivateKeys extends Table with SyncMeta {
  @override
  String get tableName => 'private_key';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get key => text()();

  /// The OpenSSH comment to put at the end of the public key line.
  ///
  /// Held here rather than rewritten into the key: the key file carries its own
  /// copy, inside the part that gets encrypted, so changing that one means
  /// opening the key and writing it out again — a passphrase prompt and a
  /// rewrite of key material, to edit a label.
  ///
  /// Null for a key stored before this column, and for one whose comment has
  /// never been edited. The key's own comment is read in that case, which is
  /// what keeps an imported key showing what it arrived with.
  TextColumn get comment => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A BMC account, referenced by the servers whose BMC it opens.
///
/// A table rather than columns on `server`, which is what separates it from
/// the SSH and monitor credentials below: those are one-to-one, this is not.
/// BMCs are provisioned a rack at a time and answer to one directory or one
/// factory password, so the normal case is many servers to one account —
/// stored per server it would be typed once per machine and, on a rotation,
/// changed once per machine.
///
/// The address and the pinned certificate stay on `server`. Both belong to one
/// device: two BMCs never present the same certificate, so a fingerprint here
/// would be the first device's, used to verify the second.
@DataClassName('BmcCredentialRow')
class BmcCredentials extends Table with SyncMeta {
  @override
  String get tableName => 'bmc_credential';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get user => text()();
  TextColumn get pwd => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Reusable userspace Tailscale / Headscale accounts referenced by
/// `node.account_id`.
///
/// Only account configuration lives here; each device keeps its own `tsnet`
/// state directory (node keys) locally so syncing never creates duplicate nodes.
@DataClassName('TailscaleAccountRow')
class TailscaleAccounts extends Table with SyncMeta {
  @override
  String get tableName => 'tailscale_account';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get controlUrl => text().nullable()();
  TextColumn get hostname => text().nullable()();
  TextColumn get authMode =>
      text().withDefault(const Constant('interactive'))();
  TextColumn get authKey => text().nullable()();
  BoolColumn get ephemeral => boolean().withDefault(const Constant(false))();
  BoolColumn get held => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Servers, holding metadata and SSH usage preferences. Every connection path
/// lives in `server_route` -> `node` -> `credential` (#2107).
@DataClassName('ServerRow')
class Servers extends Table with SyncMeta {
  @override
  String get tableName => 'server';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get autoConnect => boolean().withDefault(const Constant(true))();
  TextColumn get systemType => text().nullable()();
  BoolColumn get held => boolean().withDefault(const Constant(false))();

  /// Per-server `DialMode` (`sequential` | `race`); null defers to the global
  /// setting.
  TextColumn get dialMode => text().nullable()();

  /// `SshUsage`: how the machine is used once connected over SSH.
  ///
  /// `SshFileTransport`, by name. Null is `sftp`, which is what every row
  /// written before the column existed meant — see `m014`.
  TextColumn get sshFileTransport => text().nullable()();
  BoolColumn get sshMoshEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get sshMoshPort => text().nullable()();
  TextColumn get sshMoshServerPath => text().nullable()();
  TextColumn get sshMoshPrediction => text().nullable()();

  TextColumn get wolMac => text().nullable()();
  TextColumn get wolIp => text().nullable()();
  TextColumn get wolPwd => text().nullable()();

  TextColumn get preferTempDev => text().nullable()();
  BoolColumn get tempIsCelsius => boolean().withDefault(const Constant(true))();
  TextColumn get logoUrl => text().nullable()();
  TextColumn get netDev => text().nullable()();
  TextColumn get scriptDir => text().nullable()();
  /// Where this server is drawn on the globe, said by hand.
  ///
  /// Both or neither: half a coordinate is not a place. Nothing in SQL
  /// enforces that, and nothing checks the ranges either — a CHECK here would
  /// make a restore carrying one bad value fail the whole insert, losing the
  /// server over a field nothing else reads. The pair is made whole on the way
  /// out instead, by `GeoCoord.tryNew` in `ServerStore._customOf`.
  RealColumn get geoLat => real().nullable()();
  RealColumn get geoLon => real().nullable()();

  /// Whether NFS, SMB and the like count in the disk total when status comes
  /// over SSH; see [ServerCustom.diskCountsNetwork]. False for every row
  /// written before the column (#1669).
  BoolColumn get diskCountsNetwork =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (dial_mode IS NULL OR dial_mode IN ('sequential', 'race'))",
  ];
}

/// Shared and server-owned credentials (`ssh` | `monitor` | `proxy`).
///
/// One table with `UNIQUE (id, kind)` so `node`'s composite foreign key
/// `(credential_id, credential_kind)` enforces kind matching in SQLite.
@DataClassName('CredentialRow')
class Credentials extends Table with SyncMeta {
  @override
  String get tableName => 'credential';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text().nullable()();
  TextColumn get ownerServerId =>
      text().nullable().references(Servers, #id, onDelete: KeyAction.cascade)();
  BoolColumn get held => boolean().withDefault(const Constant(false))();

  TextColumn get user => text().nullable()();
  TextColumn get pwd => text().nullable()();
  TextColumn get identityAgent => text().nullable()();
  BoolColumn get forwardAgent => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'UNIQUE (id, kind)',
    "CHECK (kind IN ('ssh', 'monitor', 'proxy'))",
    'CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL))',
    "CHECK (kind != 'ssh' OR user IS NOT NULL)",
    "CHECK (kind != 'monitor' OR (user IS NULL AND identity_agent IS NULL AND forward_agent = 0))",
    "CHECK (kind != 'proxy' OR (identity_agent IS NULL AND forward_agent = 0))",
  ];
}

/// Ordered stored private keys (`PrivateKeyInfo.id`) assigned to an SSH
/// credential.
@DataClassName('CredentialKeyRow')
class CredentialKeys extends Table {
  @override
  String get tableName => 'credential_key';
  @override
  bool get withoutRowId => true;

  TextColumn get credentialId =>
      text().references(Credentials, #id, onDelete: KeyAction.cascade)();
  IntColumn get ord => integer()();
  TextColumn get keyId =>
      text().references(PrivateKeys, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {credentialId, ord};
}

/// Ordered `IdentityFile` paths assigned to an SSH credential.
@DataClassName('CredentialIdentityFileRow')
class CredentialIdentityFiles extends Table {
  @override
  String get tableName => 'credential_identity_file';
  @override
  bool get withoutRowId => true;

  TextColumn get credentialId =>
      text().references(Credentials, #id, onDelete: KeyAction.cascade)();
  IntColumn get ord => integer()();
  TextColumn get path => text()();

  @override
  Set<Column> get primaryKey => {credentialId, ord};
}

/// Shared and server-owned network topology nodes (`ssh` | `monitor` | `proxy`
/// | `tailscale` | `tailcat` | `command` | `local`).
///
/// Foreign keys to `node(id)`, `credential(id, kind)`, and
/// `tailscale_account(id)` are `ON DELETE NO ACTION DEFERRABLE INITIALLY
/// DEFERRED` so multi-table cleanup in one transaction checks integrity at
/// commit while still rejecting dangling references.
@DataClassName('NodeRow')
class Nodes extends Table with SyncMeta {
  @override
  String get tableName => 'node';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text().nullable()();
  TextColumn get ownerServerId =>
      text().nullable().references(Servers, #id, onDelete: KeyAction.cascade)();
  BoolColumn get held => boolean().withDefault(const Constant(false))();

  TextColumn get via => text().nullable()();
  TextColumn get credentialId => text().nullable()();
  TextColumn get credentialKind => text().nullable()();
  TextColumn get accountId => text().nullable()();

  TextColumn get host => text().nullable()();
  IntColumn get port => integer().nullable()();
  BoolColumn get legacyAlgorithms =>
      boolean().withDefault(const Constant(false))();
  TextColumn get controlPath => text().nullable()();

  TextColumn get url => text().nullable()();
  TextColumn get certSha256 => text().nullable()();
  BoolColumn get allowInsecure =>
      boolean().withDefault(const Constant(false))();

  TextColumn get proxyType => text().nullable()();
  TextColumn get tailcatAddress => text().nullable()();
  TextColumn get tailcatDerpMapUrl => text().nullable()();
  TextColumn get command => text().nullable()();
  TextColumn get alias => text().nullable()();
  TextColumn get cfHostname => text().nullable()();
  TextColumn get cfServiceTokenId => text().nullable()();
  TextColumn get cfServiceTokenSecret => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (via) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED',
    'FOREIGN KEY (credential_id, credential_kind) REFERENCES credential (id, kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED',
    'FOREIGN KEY (account_id) REFERENCES tailscale_account (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED',
    "CHECK (kind IN ('ssh', 'monitor', 'proxy', 'tailscale', 'tailcat', 'command', 'cloudflare', 'local'))",
    'CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL))',
    'CHECK (port IS NULL OR port BETWEEN 1 AND 65535)',
    "CHECK (proxy_type IS NULL OR proxy_type IN ('socks5', 'http'))",
    "CHECK (kind != 'ssh' OR (host IS NOT NULL AND port BETWEEN 1 AND 65535 AND credential_id IS NOT NULL AND credential_kind = 'ssh' AND account_id IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'monitor' OR (url IS NOT NULL AND credential_id IS NOT NULL AND credential_kind = 'monitor' AND account_id IS NULL AND host IS NULL AND port IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'proxy' OR (proxy_type IN ('socks5', 'http') AND host IS NOT NULL AND port BETWEEN 1 AND 65535 AND ((credential_id IS NULL AND credential_kind IS NULL) OR (credential_id IS NOT NULL AND credential_kind = 'proxy')) AND account_id IS NULL AND url IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'tailscale' OR (account_id IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'tailcat' OR (tailcat_address IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'command' OR (command IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
    "CHECK (kind != 'cloudflare' OR (via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND ((cf_service_token_id IS NULL AND cf_service_token_secret IS NULL) OR (cf_service_token_id IS NOT NULL AND cf_service_token_secret IS NOT NULL))))",
    "CHECK (kind != 'local' OR (via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL AND cf_hostname IS NULL AND cf_service_token_id IS NULL AND cf_service_token_secret IS NULL))",
  ];
}

/// Ordered destination routes per server (`Spi.routes`).
@DataClassName('ServerRouteRow')
class ServerRoutes extends Table {
  @override
  String get tableName => 'server_route';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  IntColumn get ord => integer()();
  TextColumn get nodeId => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {serverId, ord};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (node_id) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED',
  ];
}

/// A tag was an element of a JSON array, so "which servers have this tag"
/// meant decoding every server. It is an index lookup now.
@DataClassName('ServerTagRow')
class ServerTags extends Table {
  @override
  String get tableName => 'server_tag';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {serverId, tag};
}

@DataClassName('ServerEnvRow')
class ServerEnvs extends Table {
  @override
  String get tableName => 'server_env';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {serverId, key};
}

@DataClassName('ServerDisabledCmdRow')
class ServerDisabledCmds extends Table {
  @override
  String get tableName => 'server_disabled_cmd';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get cmdType => text()();

  @override
  Set<Column> get primaryKey => {serverId, cmdType};
}

@DataClassName('SnippetRow')
class Snippets extends Table with SyncMeta {
  @override
  String get tableName => 'snippet';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get script => text()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SnippetTagRow')
class SnippetTags extends Table {
  @override
  String get tableName => 'snippet_tag';
  @override
  bool get withoutRowId => true;

  TextColumn get snippetId =>
      text().references(Snippets, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {snippetId, tag};
}

/// Both sides cascade: a deleted snippet stops being auto-run, and a deleted
/// server stops being a target. Neither used to happen.
@DataClassName('SnippetAutoRunRow')
class SnippetAutoRunOn extends Table {
  @override
  String get tableName => 'snippet_auto_run_on';
  @override
  bool get withoutRowId => true;

  TextColumn get snippetId =>
      text().references(Snippets, #id, onDelete: KeyAction.cascade)();
  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {snippetId, serverId};
}

@DataClassName('PortForwardRow')
class PortForwards extends Table with SyncMeta {
  @override
  String get tableName => 'port_forward';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get type => text()();
  TextColumn get localHost => text().nullable()();
  IntColumn get localPort => integer().withDefault(const Constant(0))();
  TextColumn get remoteHost => text().nullable()();
  IntColumn get remotePort => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('local', 'remote', 'dynamic'))",
  ];
}

/// A desktop endpoint, either reached directly or through the SSH server
/// named by [serverId].
@DataClassName('RemoteDesktopProfileRow')
class RemoteDesktopProfiles extends Table with SyncMeta {
  @override
  String get tableName => 'remote_desktop_profile';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get serverId =>
      text().nullable().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get protocol => text()();
  TextColumn get host => text().withDefault(const Constant('127.0.0.1'))();
  IntColumn get port => integer()();
  TextColumn get username => text().nullable()();
  TextColumn get password => text().nullable()();
  TextColumn get domain => text().nullable()();
  BoolColumn get viewOnly => boolean().withDefault(const Constant(false))();
  BoolColumn get shared => boolean().withDefault(const Constant(true))();
  TextColumn get trustedCertSha256 => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (protocol IN ('rdp', 'vnc'))",
    'CHECK (port BETWEEN 1 AND 65535)',
    'UNIQUE (server_id, name)',
  ];
}

/// `DOCKER_HOST` (or the podman equivalent) for one server.
///
/// A child of `server` rather than a record of its own: it is per-server
/// configuration with no meaning apart from the server, so it cascades with it
/// and the parent's `updated_at` is what moves when it changes — the same rule
/// tags and envs follow.
@DataClassName('ContainerHostRow')
class ContainerHosts extends Table {
  @override
  String get tableName => 'container_host';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()();
  TextColumn get host => text()();

  @override
  Set<Column> get primaryKey => {serverId, type};

  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('docker', 'podman'))",
  ];
}

/// How this app reaches one server's Proxmox VE API: the address, how it logs
/// in, and the certificate the user confirmed.
///
/// A child of `server` rather than columns on it, for `container_host`'s
/// reason: it has no meaning apart from the server, cascades with it, and a
/// change to it stamps the parent. At most one per server.
///
/// [auth] is a `PveAuth` name — by name, never by index. Only the chosen
/// method's credentials are kept: [pwd] for `password` (null means the SSH
/// password is reused), [tokenId] and [tokenSecret] for `token`.
///
/// [certSha256] is the SHA-256 of the certificate's DER form the user
/// confirmed, lowercase hex. Null means nothing has been confirmed, and the
/// next connection to a certificate no CA vouches for asks.
@DataClassName('ServerPveRow')
class ServerPves extends Table {
  @override
  String get tableName => 'server_pve';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get addr => text()();
  TextColumn get auth => text()();
  TextColumn get pwd => text().nullable()();
  TextColumn get tokenId => text().nullable()();
  TextColumn get tokenSecret => text().nullable()();
  TextColumn get certSha256 => text().nullable()();

  @override
  Set<Column> get primaryKey => {serverId};

  @override
  List<String> get customConstraints => [
    "CHECK (auth IN ('password', 'token'))",
  ];
}

/// Which runtime the user picked for one server, where absent means the global
/// default (`SettingStore.usePodman`).
///
/// Was `providerConfig<serverId>` in the `docker` K-V store, holding
/// `ContainerType.podman` — the result of `toString()` on an enum, so a
/// renamed case would have read as the default without saying so.
@DataClassName('ContainerRuntimeRow')
class ContainerRuntimes extends Table {
  @override
  String get tableName => 'container_runtime';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()();

  @override
  Set<Column> get primaryKey => {serverId};

  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('docker', 'podman'))",
  ];
}

/// `id` is generated rather than `<serverId>_<millis>`: two attempts in the
/// same millisecond shared that key and the second overwrote the first, which
/// the counters are computed from.
///
/// `serverName` stays denormalised on purpose — it is what the server was
/// called at the time, and renaming it must not rewrite its history.
@DataClassName('ConnStatRow')
class ConnStats extends Table {
  @override
  String get tableName => 'conn_stat';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  TextColumn get serverName => text()();
  IntColumn get timestamp => integer()();
  TextColumn get result => text()();
  TextColumn get errorMessage => text().withDefault(const Constant(''))();
  IntColumn get durationMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// What each server was last seen running, so a row can show its mark before
/// the machine has been asked again.
///
/// A cache and not a field of the record: the distribution is a fact about the
/// far end, observed rather than configured, and a server the user has just
/// added has none until it connects. Keeping it here means the pickers, the
/// known-hosts page and the order page can all draw the right mark without
/// holding a live status — which none of them does.
///
/// One row per server, keyed by the server, cascading with it: a cache entry
/// for a server that no longer exists is a row nothing can ever read.
///
/// No sync columns, and deliberately not a sync root. What this device last
/// observed is not an edit anybody made, and a peer's observation is not more
/// authoritative than this one's — syncing it would let a stale reading from
/// another device overwrite a fresh one here.
@DataClassName('ServerDistRow')
class ServerDists extends Table {
  @override
  String get tableName => 'server_dist';
  @override
  bool get withoutRowId => true;

  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();

  /// A `Dist` name. By name, never by index — an index silently changes
  /// meaning when a case is inserted, and this outlives the build that wrote
  /// it. A name no build knows reads back as null, which draws the fallback.
  TextColumn get dist => text()();

  /// When it was last seen, so a reading can be aged out if that is ever
  /// wanted. Nothing reads it yet.
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {serverId};
}

/// One yabs benchmark, from the moment it was started.
///
/// A row is written when the run *starts*, not when it finishes: a benchmark
/// takes ten to twenty minutes and is deliberately detached from the connection
/// that launched it, so the record is what lets the app find a run again after
/// the phone changed network or the app was closed. [runDir] is part of that —
/// it is where the far side keeps the run, and it follows the user's chosen
/// working directory, so it cannot be recomputed from the server id alone.
///
/// `options` and `resultJson` stay JSON for opposite reasons. Options are read
/// only ever whole, to say what produced a result and to seed the next run.
/// `resultJson` is yabs' own output kept verbatim, so a field this build did
/// not understand — or one a later yabs adds — is still on the device instead of
/// having been dropped at parse time; it is worth more than the fifteen minutes
/// it would take to collect again.
///
/// No sync columns, and deliberately not a sync root, for `conn_stat`'s reason:
/// a measurement is not an edit anyone made. It is also bulky and specific to
/// one machine at one moment, which is not something to push at every other
/// device the user owns.
@DataClassName('BenchmarkRunRow')
class BenchmarkRuns extends Table {
  @override
  String get tableName => 'benchmark_run';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get serverId =>
      text().references(Servers, #id, onDelete: KeyAction.cascade)();
  IntColumn get startedAt => integer()();
  IntColumn get finishedAt => integer().nullable()();

  /// A `BenchmarkStatus` name — by name, never by index, for `server_dist`'s
  /// reason: these rows outlive the build that wrote them.
  TextColumn get status => text()();

  /// [YabsOptions] as JSON.
  TextColumn get options => text()();

  /// Where the run lives on the far side, so it can be polled, cancelled and
  /// cleaned up by a later launch of the app.
  TextColumn get runDir => text()();

  /// yabs' `-w` output, verbatim. Null until the run produced one.
  TextColumn get resultJson => text().nullable()();

  /// What the run printed. Kept because it is the only record of a phase yabs
  /// skipped and why — "less than 2GB of space available" appears here and
  /// nowhere in the JSON.
  TextColumn get log => text().withDefault(const Constant(''))();

  IntColumn get exitCode => integer().nullable()();
  TextColumn get error => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// A delete has to be a fact that can travel. Without this the peer that still
/// holds the row reads its absence as an addition and puts it back, which is
/// how a deleted server returns on the next sync.
@DataClassName('TombstoneRow')
class Tombstones extends Table {
  @override
  String get tableName => 'tombstone';
  @override
  bool get withoutRowId => true;

  TextColumn get tbl => text()();
  TextColumn get rowId => text()();
  IntColumn get deletedAt => integer()();

  @override
  Set<Column> get primaryKey => {tbl, rowId};
}

/// This device's id and how far it has read each peer's log. Key-value because
/// it is bookkeeping *about* sync rather than anything synced, and it must
/// never itself be uploaded.
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  @override
  String get tableName => 'sync_state';
  @override
  bool get withoutRowId => true;

  TextColumn get k => text()();
  TextColumn get v => text()();

  @override
  Set<Column> get primaryKey => {k};
}

/// What a sync engine (`e`: `log.`, `seg.`) took from the others and this
/// device does not sync now (a category turned off here): kept as it came,
/// the newest op of each record, so a snapshot written here carries it on.
@DataClassName('SyncPassedRow')
class SyncPassed extends Table {
  @override
  String get tableName => 'sync_passed';
  @override
  bool get withoutRowId => true;

  TextColumn get e => text()();
  TextColumn get c => text()();
  TextColumn get id => text()();
  TextColumn get h => text()();

  /// The op's data as JSON: a blob's name for a large one.
  TextColumn get d => text()();

  @override
  Set<Column> get primaryKey => {e, c, id};
}

/// Each synced record's newest stamp (`fl_sync`'s HLC): the last change made
/// here or applied from elsewhere. `c` is the record's collection (a sync
/// root's table, or `kv:<store>` for a key of a kv store), `id` its id or key.
/// The stamp carries the device that made it, so what this device still has
/// to send is its own stamps after the last one sent (`SyncRecorder`).
@DataClassName('SyncRecordRow')
class SyncRecords extends Table {
  @override
  String get tableName => 'sync_record';
  @override
  bool get withoutRowId => true;

  TextColumn get c => text()();
  TextColumn get id => text()();
  TextColumn get hlc => text()();

  @override
  Set<Column> get primaryKey => {c, id};
}

/// Standalone or server-linked Redfish BMC endpoints (`BmcTarget`).
///
/// Unlinked rows appear as independent cards in the Status tab; rows with
/// [serverId] attach to that server's card and detail page. Deleting the
/// referenced credential or server clears the pointer rather than taking the
/// BMC record with it.
@DataClassName('BmcTargetRow')
class BmcTargets extends Table with SyncMeta {
  @override
  String get tableName => 'bmc_target';
  @override
  bool get withoutRowId => true;

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get addr => text()();
  TextColumn get credId => text()
      .nullable()
      .references(BmcCredentials, #id, onDelete: KeyAction.setNull)();
  TextColumn get certSha256 => text().nullable()();
  TextColumn get serverId => text()
      .nullable()
      .references(Servers, #id, onDelete: KeyAction.setNull)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BmcTargetTagRow')
class BmcTargetTags extends Table {
  @override
  String get tableName => 'bmc_target_tag';
  @override
  bool get withoutRowId => true;

  TextColumn get targetId => text().references(
    BmcTargets,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {targetId, tag};
}

/// The database, over the connection the app already opened and keyed.
///
/// Drift is a query and mapping layer here, not the owner of the connection:
/// `SqliteDb` opens the file, applies `PRAGMA cipher`/`PRAGMA key` and
/// `foreign_keys`, and hands the live handle over. Letting Drift open its own
/// would mean an unencrypted database and a connection without the pragmas —
/// `foreign_keys` is per-connection.
///
/// [schemaVersion] is 1 and stays there. Version is tracked by
/// `SchemaVersion`, because the steps that matter are outside what a Drift
/// migration can say: m003 reads Hive boxes, m004 remaps ids and rewrites the
/// references between them. Two mechanisms each advancing the same number
/// would be the ambiguity this file exists to remove.
@DriftDatabase(
  tables: [
    PrivateKeys,
    // Named rather than left to be pulled in by `BmcTargets.credId`. Drift does
    // follow that reference today, so the table is created either way, but a
    // schema that exists only as a side effect of a foreign key disappears from
    // fresh installs the moment the key is changed — while every migrated
    // install keeps it, so the failure would be `no such table` on new devices
    // alone.
    BmcCredentials,
    TailscaleAccounts,
    Servers,
    Credentials,
    CredentialKeys,
    CredentialIdentityFiles,
    Nodes,
    ServerRoutes,
    ServerTags,
    ServerEnvs,
    ServerDisabledCmds,
    BmcTargets,
    BmcTargetTags,
    Snippets,
    SnippetTags,
    SnippetAutoRunOn,
    PortForwards,
    RemoteDesktopProfiles,
    ContainerHosts,
    ContainerRuntimes,
    ServerPves,
    ConnStats,
    ServerDists,
    BenchmarkRuns,
    Tombstones,
    SyncStates,
    SyncRecords,
    SyncPassed,
  ],
)
class AppDb extends _$AppDb {
  AppDb(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      for (final statement in indexStatements) {
        await customStatement(statement);
      }
    },
  );

  /// Indexes the read patterns need, which the table definitions do not carry.
  ///
  /// A migration that *rebuilds* a table has to put them back, through
  /// [restoreIndexes]: `DROP TABLE` takes its indexes with it, and Drift only
  /// runs this list on `onCreate`, which an upgrading install never reaches.
  /// Every statement is `IF NOT EXISTS`, so re-running the list is the safe
  /// way to do that — safer than a migration naming the two it knows about,
  /// which is a list that goes stale the next time someone adds an index to
  /// `server`.
  static const _indexes = <({String table, String? column, String sql})>[
    (
      table: 'tailscale_account',
      column: 'held',
      sql:
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_tailscale_account_name '
          'ON tailscale_account(name) WHERE held = 0;',
    ),
    (
      table: 'credential',
      column: null,
      sql:
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_credential_shared_name '
          'ON credential(kind, name) WHERE name IS NOT NULL AND held = 0;',
    ),
    (
      table: 'credential',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_credential_owner '
          'ON credential(owner_server_id);',
    ),
    (
      table: 'credential_key',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_credential_key_ref '
          'ON credential_key(key_id);',
    ),
    (
      table: 'node',
      column: null,
      sql:
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_node_shared_name '
          'ON node(name) WHERE name IS NOT NULL AND held = 0;',
    ),
    (
      table: 'node',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_node_owner '
          'ON node(owner_server_id);',
    ),
    (
      table: 'node',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_node_via ON node(via);',
    ),
    (
      table: 'node',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_node_credential '
          'ON node(credential_id, credential_kind);',
    ),
    (
      table: 'node',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_node_account ON node(account_id);',
    ),
    (
      table: 'server_route',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_server_route_node '
          'ON server_route(node_id);',
    ),
    (
      table: 'bmc_target',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_bmc_target_cred ON bmc_target(cred_id);',
    ),
    (
      table: 'bmc_target',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_bmc_target_server ON bmc_target(server_id);',
    ),
    (
      table: 'bmc_target_tag',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_bmc_target_tag_tag ON bmc_target_tag(tag);',
    ),
    (
      table: 'server_tag',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_server_tag_tag ON server_tag(tag);',
    ),
    (
      table: 'snippet_tag',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_snippet_tag_tag ON snippet_tag(tag);',
    ),
    (
      table: 'snippet_auto_run_on',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_snippet_auto_run_server '
          'ON snippet_auto_run_on(server_id);',
    ),
    (
      table: 'port_forward',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_port_forward_server '
          'ON port_forward(server_id);',
    ),
    (
      table: 'remote_desktop_profile',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_remote_desktop_profile_server '
          'ON remote_desktop_profile(server_id);',
    ),
    (
      table: 'remote_desktop_profile',
      column: null,
      sql:
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_remote_desktop_profile_direct_name '
          'ON remote_desktop_profile(name) WHERE server_id IS NULL;',
    ),
    // Every read is "this server, newest first"; the per-server cap is the
    // same order with a LIMIT.
    (
      table: 'conn_stat',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_conn_stat_server_ts '
          'ON conn_stat(server_id, timestamp DESC);',
    ),
    // The age sweep asks about `timestamp` alone, which the index above
    // cannot serve — its leading column is `server_id`.
    (
      table: 'conn_stat',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_conn_stat_ts ON conn_stat(timestamp);',
    ),
    // The history list is per server, newest first, and that is the only way
    // this table is ever read.
    (
      table: 'benchmark_run',
      column: null,
      sql:
          'CREATE INDEX IF NOT EXISTS idx_benchmark_run_server_started '
          'ON benchmark_run(server_id, started_at DESC);',
    ),
    (
      table: 'tombstone',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_tombstone_deleted ON tombstone(deleted_at);',
    ),
    // What is still to send: this device's stamps after the last one sent.
    (
      table: 'sync_record',
      column: null,
      sql: 'CREATE INDEX IF NOT EXISTS idx_sync_record_hlc ON sync_record(hlc);',
    ),
  ];

  static final indexStatements = [for (final index in _indexes) index.sql];

  /// [indexStatements] for the tables there are: what a migration that rebuilt
  /// a table runs. A table a later step makes brings its own index, and naming
  /// it before then is `no such table` — m030 with `sync_record`, which m033
  /// makes, stopped every database older than v31 from opening.
  static void restoreIndexes() {
    final db = SqliteDb.instance;
    final tables = {
      for (final row in db.select("SELECT name FROM sqlite_master WHERE type = 'table';"))
        row['name'] as String,
    };
    final colsByTable = <String, Set<String>>{};
    Set<String> columnsOf(String table) => colsByTable.putIfAbsent(
      table,
      () => {
        for (final row in db.select('PRAGMA table_info($table);'))
          row['name'] as String,
      },
    );
    for (final index in _indexes) {
      if (!tables.contains(index.table)) continue;
      if (index.column != null && !columnsOf(index.table).contains(index.column)) {
        continue;
      }
      db.execute(index.sql);
    }
    // Historical migrations (m017..m051) rebuild or alter `server` while
    // legacy columns/tables still existed; restore their indexes when present.
    if (tables.contains('server')) {
      final serverCols = columnsOf('server');
      if (serverCols.contains('bmc_cred_id')) {
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_server_bmc_cred ON server(bmc_cred_id);',
        );
      }
      if (serverCols.contains('ssh_key_id')) {
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_server_key ON server(ssh_key_id);',
        );
      }
      if (serverCols.contains('ssh_proxy_id')) {
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_server_ssh_proxy ON server(ssh_proxy_id);',
        );
      }
      if (serverCols.contains('ssh_tailscale_account_id')) {
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_server_ssh_tailscale '
          'ON server(ssh_tailscale_account_id);',
        );
      }
      if (serverCols.contains('monitor_tailscale_account_id')) {
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_server_monitor_tailscale '
          'ON server(monitor_tailscale_account_id);',
        );
      }
    }
    if (tables.contains('server_key')) {
      db.execute(
        'CREATE INDEX IF NOT EXISTS idx_server_key_ref ON server_key(key_id);',
      );
    }
    if (tables.contains('server_jump')) {
      db.execute(
        'CREATE INDEX IF NOT EXISTS idx_server_jump_target ON server_jump(jump_id);',
      );
    }
  }
}
