import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/dist_icon.dart';

final _knownHostsProvider =
    NotifierProvider.autoDispose<
      _KnownHostsNotifier,
      Map<String, List<KnownHostKey>>
    >(_KnownHostsNotifier.new);

final class _KnownHostsNotifier
    extends Notifier<Map<String, List<KnownHostKey>>> {
  @override
  Map<String, List<KnownHostKey>> build() => _load();

  static Map<String, List<KnownHostKey>> _load() => groupHostKeysByServer(
    Stores.setting.sshKnownHostFingerprints.get(),
    groupOf: _groupOf,
  );

  /// Where the keys under [id] are listed: the server owning the SSH node it
  /// names (each of a server's nodes holds the same keys), the node itself
  /// when shared, or [id].
  /// TODO(#2107): list per SshNode once PR 3 verifies per node.
  static String _groupOf(String id) {
    final node = Stores.node.fetchOneRaw(id);
    return node == null ? id : node.ownerServerId ?? node.id;
  }

  void reload() => state = _load();
}

/// Every host key this app has accepted, and a way to take one back.
///
/// The app files a fingerprint the first time a server offers one and checks
/// it on every connection after that — which is what makes a changed key a
/// question rather than a silent reconnect. Until this page there was no way
/// to undo that: `forgetHostKeyFingerprints` existed, had tests, and was
/// reachable only from the cleanup that runs when an ad-hoc connection is
/// dropped.
///
/// So a server that was rebuilt, or a key that was rotated, left the app
/// refusing with no way forward, and a key accepted by mistake stayed accepted.
class KnownHostsPage extends ConsumerWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  ///
  /// The pane already names what it is showing, in the one bar the page has;
  /// a second one under it would say it twice.
  final bool embedded;

  const KnownHostsPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: KnownHostsPage.new,
    path: '/settings/known_hosts',
  );

  /// The server's name, a shared node's name and address, or the bare id
  /// where there is neither any more.
  ///
  /// An id with nothing behind it is the normal end of an ad-hoc connection
  /// and of a server since deleted. Shown rather than hidden: it is something
  /// this app still trusts, and the whole point of the page is to be able to
  /// see that.
  String _label(String group) {
    if (Stores.server.fetchOneRaw(group) case final server?) return server.name;
    return switch (Stores.node.fetchOneRaw(group)) {
      final SshNode node => '${node.name ?? node.id} · ${node.derivedLabel()}',
      _ => '${libL10n.unknown} ($group)',
    };
  }

  /// The ids [keys] are filed under.
  static Set<String> _idsOf(Iterable<KnownHostKey> keys) => {
    for (final key in keys) splitHostKeyStorageKey(key.storageKey).$1,
  };

  /// Confirms and then forgets — either every key of [serverId], or the single
  /// [key].
  ///
  /// The question names what is about to be untrusted. Taking one key of one
  /// server used to ask "Delete?" and nothing else, which is the one case where
  /// the row under the finger is not enough to go on: the dialog covers the
  /// list, and the two rows of a server that offers Ed25519 and RSA look the
  /// same from behind it. Untrusting the wrong one is a connection that stops
  /// working, or one that stops being checked.
  Future<void> _forget(
    BuildContext context,
    WidgetRef ref, {
    required String group,
    required List<KnownHostKey> keys,
    KnownHostKey? key,
  }) async {
    final what = key == null
        ? _label(group)
        : '${_label(key.serverId)} · '
              '${key.keyType.isEmpty ? libL10n.unknown : key.keyType}\n'
              '${key.fingerprint}';
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} $what')),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true) return;
    // Awaited: the forget is queued behind any acceptance still being written,
    // so reloading without waiting would read the map as it was before the
    // pruning and put the row straight back on screen.
    // Resolve the group's current storage IDs at execution time inside the
    // host-key queue so a recent save that rehomed keys onto replacement SSH
    // nodes is still forgotten, while a distinct fingerprint for the same key
    // type on another node is left alone.
    final snapshotIds = _idsOf(
      key == null
          ? keys
          : keys.where(
              (k) =>
                  k.keyType == key.keyType && k.fingerprint == key.fingerprint,
            ),
    );
    await forgetHostKeysWhere(
      () => {
        ...snapshotIds,
        group,
        // Only owned SSH nodes of `group` (not shared nodes that have their own
        // group on this page).
        ...Stores.server.ownedSshNodeIdsOf(group),
      },
      keyType: key?.keyType,
      fingerprint: key?.fingerprint,
    );
    if (!context.mounted) return;
    ref.read(_knownHostsProvider.notifier).reload();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grouped = ref.watch(_knownHostsProvider);
    final body = grouped.isEmpty
        ? Center(child: Text(libL10n.empty, style: UIs.textGrey))
        : ListView(
            padding: context.padBottom(const EdgeInsets.all(7)),
            children: [
              CardX(
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Text(l10n.sshKnownHostKeysTip, style: UIs.textGrey),
                ),
              ),
              for (final entry in grouped.entries)
                CardX(
                  child: _buildServer(context, ref, entry.key, entry.value),
                ),
            ],
          );
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.sshKnownHostKeys)),
      body: body,
    );
  }

  Widget _buildServer(
    BuildContext context,
    WidgetRef ref,
    String serverId,
    List<KnownHostKey> keys,
  ) {
    final shown = {for (final k in keys) (k.keyType, k.fingerprint): k}.values;
    return ExpandTile(
      // From the cache, since this page holds ids and nothing else: a known
      // host is a server that connected at some point, so there is usually a
      // reading for it even though no status is live here.
      leading: distIcon(serverId, size: 24),
      title: Text(_label(serverId)),
      subtitle: Text(
        '${shown.length} ${l10n.sshHostKeyType}',
        style: UIs.text13Grey,
      ),
      trailing: IconButton(
        tooltip: libL10n.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: () =>
            _forget(context, ref, group: serverId, keys: keys),
      ),
      children: [
        for (final key in shown)
          ListTile(
            title: Text(
              key.keyType.isEmpty ? libL10n.unknown : key.keyType,
              style: UIs.text13,
            ),
            // The fingerprint in full, wrapped rather than cut: what it is for
            // is being compared against what the server says, and half of one
            // compares equal to nothing.
            subtitle: Text(key.fingerprint, style: UIs.text11Grey),
            trailing: IconButton(
              tooltip: libL10n.delete,
              icon: const Icon(Icons.close, size: 17),
              onPressed: () =>
                  _forget(context, ref, group: serverId, keys: keys, key: key),
            ),
          ),
      ],
    );
  }
}
