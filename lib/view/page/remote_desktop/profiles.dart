import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/view/page/remote_desktop/profile_edit.dart';

/// What the pane is on when it is on a profile being added.
const _newProfile = #newRemoteDesktopProfile;

typedef _ProfilesEditingKey = ({String serverId, Object? initial, int token});

final class _ProfilesEditingNotifier extends Notifier<Object?> {
  _ProfilesEditingNotifier(this._key);

  final _ProfilesEditingKey _key;

  @override
  Object? build() => _key.initial;

  void edit(Object? target) => state = target;

  void clear() => state = null;

  void clearIf(Object expected) {
    if (ref.mounted && state == expected) state = null;
  }
}

final _profilesEditingProvider = NotifierProvider.autoDispose
    .family<_ProfilesEditingNotifier, Object?, _ProfilesEditingKey>(
      _ProfilesEditingNotifier.new,
    );

/// One server's remote desktop profiles: a list, and the form each row opens.
///
/// Two columns where there is room for two, the same way the snippet, server
/// and benchmark pages are laid out — a record list on the left and what is
/// done with one on the right. This page was the app's only list-and-form pair
/// that did not: the list filled the window and the form arrived as a modal
/// over the list that opened it.
///
/// A profile can be connected or edited directly from its list row.
/// Inside the remote desktop tab, the enclosing server rail owns the other
/// column, so this page shows the list and form in that column in turn.
final class RemoteDesktopProfilesPage extends ConsumerWidget {
  const RemoteDesktopProfilesPage({
    super.key,
    required this.args,
    required this.onBack,
    this.onSessionOpened,
    this.onTestSessionOpening,
    this.initialEditingProfileId,
    this.initialNewProfile = false,
    this.editToken = 0,
  });

  final SpiRequiredArgs args;

  /// Back to the session or server picker of the remote desktop tab, which
  /// this page is always part of: a server's profiles are reached by selecting
  /// the server there (`RemoteDesktopServerRequest`), not as a page of their
  /// own.
  final VoidCallback onBack;
  final VoidCallback? onSessionOpened;
  final ValueChanged<String?>? onTestSessionOpening;
  final String? initialEditingProfileId;
  final bool initialNewProfile;
  final int editToken;

  _ProfilesEditingKey get _providerKey => (
    serverId: args.spi.id,
    initial: initialNewProfile ? _newProfile : initialEditingProfileId,
    token: editToken,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(remoteDesktopProfilesProvider(args.spi.id));
    final editingKey = ref.watch(_profilesEditingProvider(_providerKey));
    final editingNotifier = ref.read(
      _profilesEditingProvider(_providerKey).notifier,
    );
    final editing = switch (editingKey) {
      final String id => profiles.firstWhereOrNull((e) => e.id == id),
      _ => null,
    };
    // A profile deleted from under the pane. Cleared next frame rather than
    // now, because this runs during a build.
    final gone = editingKey is String && editing == null;
    if (gone) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => editingNotifier.clearIf(editingKey),
      );
    }

    final pane = editingKey == null || gone
        ? _buildList(context, ref, profiles)
        : RemoteDesktopProfileEditPage(
            args: RemoteDesktopProfileEditArgs(
              serverId: args.spi.id,
              profile: editing,
              onClose: editingNotifier.clear,
              onTestSessionOpening: onTestSessionOpening,
            ),
          );
    return NestedNavigator(
      rootId: gone ? null : editingKey,
      rootBuilder: (_) => pane,
    );
  }
}

// --- Widgets ---

extension _Widgets on RemoteDesktopProfilesPage {
  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    List<RemoteDesktopProfile> profiles,
  ) {
    return Scaffold(
      appBar: CustomAppBar(
        // Back returns to the tab's session or server picker.
        leading: Btn.icon(
          text: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          onTap: onBack,
        ),
        title: TwoLineText(
          up: l10n.remoteDesktop,
          down: args.spi.name,
          mark: Feature.remoteDesktop.mark(),
        ),
        actions: [
          Btn.icon(
            text: libL10n.add,
            icon: const Icon(Icons.add, size: 18),
            onTap: () => _edit(ref, null),
          ),
        ],
      ),
      body: profiles.isEmpty
          ? _empty(ref)
          : _buildCards(context, ref, profiles),
    );
  }

  /// The whole width: what each profile is and where it points.
  Widget _buildCards(
    BuildContext context,
    WidgetRef ref,
    List<RemoteDesktopProfile> profiles,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 77),
          itemCount: profiles.length,
          itemBuilder: (_, index) {
            final profile = profiles[index];
            return LayoutBuilder(
              builder: (_, constraints) {
                final compact = constraints.maxWidth < 480;
                return CardTile(
                  key: ValueKey(profile.id),
                  icon: profile.protocol == RemoteDesktopProtocol.rdp
                      ? Icons.desktop_windows_outlined
                      : Icons.connected_tv_outlined,
                  title: profile.name,
                  subtitle:
                      '${profile.protocol.name.toUpperCase()} · '
                      '${profile.host}:${profile.port}',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Consumer(
                        builder: (_, rowRef, _) =>
                            rowRef.watch(
                              remoteDesktopSessionsProvider.select(
                                (state) => state.sessions.containsKey(profile.id),
                              ),
                            )
                            ? const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: _LiveMark(),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (compact)
                        Btn.icon(
                          text: l10n.connect,
                          icon: const Icon(Icons.play_arrow),
                          onTap: () => _connect(context, ref, profile),
                        )
                      else
                        Btn.row(
                          mainAxisSize: MainAxisSize.min,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          onTap: () => _connect(context, ref, profile),
                          icon: Icon(
                            Icons.play_arrow,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          text: l10n.connect,
                          textStyle: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      if (compact)
                        Btn.icon(
                          text: libL10n.edit,
                          icon: const Icon(Icons.edit_outlined),
                          onTap: () => _edit(ref, profile),
                        )
                      else
                        Btn.row(
                          mainAxisSize: MainAxisSize.min,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          onTap: () => _edit(ref, profile),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          text: libL10n.edit,
                          textStyle: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                  onTap: () => _connect(context, ref, profile),
                  onLongPress: () => _showRowMenu(context, ref, profile, null),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _empty(WidgetRef ref) => EmptyPane(
    icon: Icons.desktop_windows_outlined,
    label: l10n.remoteDesktopNoProfiles,
    action: FilledButton.icon(
      onPressed: () => _edit(ref, null),
      icon: const Icon(Icons.add),
      label: Text(l10n.remoteDesktopAddProfile),
    ),
  );
}

/// Says a session is already open on the row it marks.
final class _LiveMark extends StatelessWidget {
  const _LiveMark();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: libL10n.ready,
      excludeSemantics: true,
      child: Tooltip(
        message: libL10n.ready,
        excludeFromSemantics: true,
        child: const Icon(Icons.circle, size: 9, color: Colors.green),
      ),
    );
  }
}

// --- Actions ---

extension _Actions on RemoteDesktopProfilesPage {
  Future<void> _connect(
    BuildContext context,
    WidgetRef ref,
    RemoteDesktopProfile profile,
  ) async {
    if (await openRemoteDesktop(context, ref, profile) && context.mounted) {
      onSessionOpened?.call();
    }
  }

  /// Opens [profile] — or a new one when null — in the editor, in this pane.
  void _edit(WidgetRef ref, RemoteDesktopProfile? profile) => ref
      .read(_profilesEditingProvider(_providerKey).notifier)
      .edit(profile?.id ?? _newProfile);

  void _showRowMenu(
    BuildContext context,
    WidgetRef ref,
    RemoteDesktopProfile profile,
    Offset? at,
  ) {
    showContextMenu(
      context,
      [
        ContextMenuAction(
          text: l10n.connect,
          icon: Icons.play_arrow,
          onTap: () => _connect(context, ref, profile),
        ),
        ContextMenuAction(
          text: libL10n.edit,
          icon: Icons.edit_outlined,
          // Selected rather than pushed: this is the row the pane is about to
          // show, and a menu is not a second way to leave the layout.
          onTap: () => _edit(ref, profile),
        ),
        ContextMenuAction(
          text: libL10n.delete,
          icon: Icons.delete_outline,
          destructive: true,
          onTap: () => _delete(context, ref, profile),
        ),
      ],
      title: profile.name,
      at: at,
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    RemoteDesktopProfile profile,
  ) async {
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.remoteDesktopDeleteProfile(profile.name)),
      actions: Btnx.cancelOk,
    );
    if (confirmed != true || !context.mounted) return;
    // Both read before the wait: the deletion was confirmed, and finishes
    // even if this page is gone by the time the sessions have closed — `ref`
    // is not to be used then. Both providers are kept alive.
    final sessions = ref.read(remoteDesktopSessionsProvider.notifier);
    final profiles = ref.read(remoteDesktopProfilesProvider(args.spi.id).notifier);
    await sessions.closeForProfile(profile.id);
    profiles.delete(profile);
  }
}
