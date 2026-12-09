# Backups as the builds that wrote them wrote them (`backup/`)

Input for `test/unit/store/backup_age_test.dart`: one backup (`backup_v4.json`,
a server, a snippet and a setting) in every envelope a user may hold, all with
the password `fixture-password`, each of which must restore to it.

| File | Written by |
| --- | --- |
| `lkfl_enc_v01.txt` | fl_lib `Cryptor` at its default cost, gzip inside: what every release before age synced and exported |
| `lkfl_enc_v02.txt` | `Cryptor` with a cost written into the envelope (150000 rounds) |
| `age_armored.txt` | `age -p -a` (age 1.3.2) over `backup_v4.json` |
| `age_binary.age` | `age -p` over the gzip of `backup_v4.json`, as the app writes inside its envelope |

Never regenerated: a fixture made by today's code only proves today's code
is self-consistent.

# Hive boxes as the released builds wrote them

Input for `test/migration/hive_release_migration_test.dart`, which runs the whole upgrade
against them: `HiveImport` into `kv`, then `KvToTablesMigration` into the entity
tables. Asserting between the two would only prove the data reached a shape no
build ships.

Every file here was produced by **that release's own generated adapters**, not
by the current tree — which is the whole point. The first run against the
tables migration found four field names the migration had guessed wrong, each
of which silently dropped an entire store, plus generated adapters that could
no longer open a released box at all.

The SQLite layout shipped in v1.0.1574 (schema v21) and v1.0.1617 (schema
v23); every install on an earlier release is still on Hive, so **every Hive
release is a migration source**:

| Fixture | Boxes | Notes |
| --- | --- | --- |
| `hive_v1466/` | 8 | The oldest still in the field, and what the App Store served while this was written |
| `hive_v1480/` | 8 | `hive_adapters.g.dart` is byte-identical to 1466; the generator ran unchanged |
| `hive_v1491/` | 9 | Adds `agent_conversation`, and new `setting` keys |

1480 is kept even though its adapters match 1466: that they match is a fact
about today, checked by generating from the tag rather than assumed.

A test that seeds its boxes through today's adapters can only prove today's
code is self-consistent; it cannot catch a decoder that disagrees with what
the old release actually put on disk.

## What is in it

| File | Contents |
| --- | --- |
| `server_enc.hive` | 5 servers: password auth, key auth with every optional field set, jump hosts, `ProxyCommand`, and one with nothing optional |
| `key_enc.hive` | 2 private keys (OpenSSH and RSA, fake bodies) |
| `snippet_enc.hive` | 3 snippets, one with CJK, emoji, quotes, backslashes and a newline |
| `setting_enc.hive` | 14 keys covering `int`, `double`, `bool`, `String`, `List<String>`, `List<int>`, `Map` and an enum stored by name |
| `history_enc.hive` | SFTP paths, SSH tabs |
| `docker_enc.hive` | Docker and Podman hosts, global and per-server |
| `port_forward_enc.hive` | A local and a remote forward |
| `connection_stats_enc.hive` | 120 rows across 2 servers, every `ConnectionResult` kind |
| `conn_stats_index.hive` | The one box 1466 wrote **without a cipher**, kept so the test can prove the import deletes it |

The data is invented. No key, password or host here belongs to anyone.

The boxes are encrypted with the key the test derives from `Random(1)`, so
they open there and nowhere else.

## Regenerating, or adding a fixture for another release

`gen_fixture.dart.txt` is the generator. It is `.txt` rather than `.dart`
because it is written against v1.0.1466's APIs and would fail `flutter analyze`
in this tree.

```sh
git worktree add /tmp/sb1466 v1.0.1466
cd /tmp/sb1466
git submodule update --init packages/dartssh2 packages/circle_chart \
  packages/xterm packages/watch_connectivity packages/plain_notification_token \
  packages/fl_lib packages/fl_build
flutter pub get
cp <repo>/test/fixtures/hive_v<tag>/gen_fixture.dart.txt test/gen_fixture.dart
flutter test test/gen_fixture.dart
cp /tmp/sb<tag>-out/*.hive <repo>/test/fixtures/hive_v<tag>/
cd <repo> && git worktree remove /tmp/sb1466
```

Two things bite when pointing this at a different tag:

- **The box directory.** At 1466 `HiveStore.init` asks path_provider for the
  documents directory on every platform but Linux and Windows, so the
  generator mocks that channel. A different tag may resolve it differently.
- **The encryption key.** The generator and the reading test must derive the
  same one. Both build it from `Random(1)`; keep that in step or the boxes
  will not open.
- **Build the records through that release's own models.** The 1491 agent
  conversations were first hand-written as JSON and silently dropped on
  import: the keys are snake_case and the item discriminator is `kind`, and
  both guesses were wrong. A fixture written by hand tests the guess, not the
  release.

Do not regenerate these files to make a failing test pass. They are a record
of what a shipped release wrote, and editing them to suit the current decoder
removes the only evidence the decoder is wrong.

# `server` as a release created it (`schema/`)

Each is the `CREATE TABLE` the Drift of that schema wrote, read back from
`sqlite_master`; input for the test of the step from it. Never regenerated.

| File | Main at |
| --- | --- |
| `server_v39.sql` | `645487fae` |
| `server_v40.sql` | `ff3eac150` |
| `server_v41.sql` | `afb3850e7` |
| `v46_store.db` | `def727a31` (full SQLite v46 database, keyed with `Random(46)`) |
| `v47_store.db` | `034fa01e` (full SQLite v47 database with int picker sort settings, keyed with `Random(47)`) |
| `v50_store.db` | `0fb333126` (full SQLite v50 database before userspace Tailscale accounts, keyed with `Random(50)`) |
| `v51_store.db` | `6b195a449` (full SQLite v51 database before Tailcat SSH transport, keyed with `Random(51)`) |
| `v52_store.db` | the commit adding `test/unit/ssh/dial_baseline_test.dart`, on `cde56c42f` (full SQLite v52 database holding the dial cases of #2107: every way a server is reached before routes, host keys only in the setting and a `known_host` row disagreeing; keyed with `Random(52)`, written by `test/unit/ssh/dial_baseline_test.dart`) |

# The dial order before routes (`route/`)

`v52_dial_attempts.json`: what `genClient` asked of the network for every case
of `schema/v52_store.db`, under each scenario of
`test/unit/ssh/dial_baseline_test.dart` (none, all, every address but the
case's, every address but its primary, every address but a jump's primary, a
proxy or Tailscale account refusing). Per case: the order of SSH and the
Monitor (`ServerConnectCredential.orderedOf`); over SSH each stream opened (an
OpenSSH master's included), each forward asked of a jump, each client made (as
whom, over what, against which recorded host keys, for which certificate
names); over the Monitor each connection a request opens (`addr`, then
`fallbackAddr`, through a Tailscale account when set); then how each ended. Written by the commit adding that test, on `cde56c42f`, with
`SBM_WRITE_DIAL_BASELINE=1`; the route migration (#2107) is
lossless when the routes it writes do the same. Never regenerated.

