import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/utils/tag_group.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/hub.dart';
import 'package:server_box/view/page/remote_desktop/pane_slide.dart';
import 'package:server_box/view/page/remote_desktop/profile_edit.dart';
import 'package:server_box/view/page/remote_desktop/profiles.dart';
import 'package:server_box/view/page/remote_desktop/viewer.dart';
import 'package:server_box/view/widget/dist_icon.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/server_picker_sort.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

class RemoteDesktopTabPage extends ConsumerStatefulWidget {
  const RemoteDesktopTabPage({super.key});

  @override
  ConsumerState<RemoteDesktopTabPage> createState() =>
      _RemoteDesktopTabPageState();
}

const _unset = Object();

final class _RemoteDesktopTabUiState {
  const _RemoteDesktopTabUiState({
    this.selectedServerId,
    this.editingProfileId,
    this.addingNewProfile = false,
    this.editToken = 0,
    this.showPicker = false,
    this.sortVersion = 0,
  });

  final String? selectedServerId;
  final String? editingProfileId;
  final bool addingNewProfile;
  final int editToken;
  final bool showPicker;
  final int sortVersion;

  _RemoteDesktopTabUiState copyWith({
    Object? selectedServerId = _unset,
    Object? editingProfileId = _unset,
    bool? addingNewProfile,
    int? editToken,
    bool? showPicker,
    int? sortVersion,
  }) => _RemoteDesktopTabUiState(
    selectedServerId: identical(selectedServerId, _unset)
        ? this.selectedServerId
        : selectedServerId as String?,
    editingProfileId: identical(editingProfileId, _unset)
        ? this.editingProfileId
        : editingProfileId as String?,
    addingNewProfile: addingNewProfile ?? this.addingNewProfile,
    editToken: editToken ?? this.editToken,
    showPicker: showPicker ?? this.showPicker,
    sortVersion: sortVersion ?? this.sortVersion,
  );
}

final class _RemoteDesktopTabUiNotifier
    extends Notifier<_RemoteDesktopTabUiState> {
  _RemoteDesktopTabUiNotifier(this._key);

  // ignore: unused_field
  final Object _key;
  late final _sortBySetting = Stores.setting.remoteDesktopSortBy.listenable();
  late final _sortAscSetting = Stores.setting.remoteDesktopSortAsc.listenable();

  @override
  _RemoteDesktopTabUiState build() {
    _sortBySetting.addListener(_onSortChanged);
    _sortAscSetting.addListener(_onSortChanged);
    ref.onDispose(() {
      _sortBySetting.removeListener(_onSortChanged);
      _sortAscSetting.removeListener(_onSortChanged);
    });
    return const _RemoteDesktopTabUiState();
  }

  void _onSortChanged() {
    if (!ref.mounted) return;
    state = state.copyWith(sortVersion: state.sortVersion + 1);
  }

  void selectServer(String serverId) => state = state.copyWith(
    selectedServerId: serverId,
    editingProfileId: null,
    addingNewProfile: false,
    showPicker: false,
  );

  void editProfile(String serverId, String profileId) => state = state.copyWith(
    selectedServerId: serverId,
    editingProfileId: profileId,
    addingNewProfile: false,
    editToken: state.editToken + 1,
    showPicker: false,
  );

  void addProfileOnServer(String serverId) => state = state.copyWith(
    selectedServerId: serverId,
    editingProfileId: null,
    addingNewProfile: true,
    editToken: state.editToken + 1,
    showPicker: false,
  );

  void showActiveSession() => state = state.copyWith(
    selectedServerId: null,
    editingProfileId: null,
    addingNewProfile: false,
    showPicker: false,
  );

  void openPicker() => state = state.copyWith(
    selectedServerId: null,
    editingProfileId: null,
    addingNewProfile: false,
    showPicker: true,
  );

  void clearSelection() => state = state.copyWith(
    selectedServerId: null,
    editingProfileId: null,
    addingNewProfile: false,
  );
}

final _remoteDesktopTabUiProvider = NotifierProvider.autoDispose
    .family<_RemoteDesktopTabUiNotifier, _RemoteDesktopTabUiState, Object>(
      _RemoteDesktopTabUiNotifier.new,
    );

class _RemoteDesktopTabPageState extends ConsumerState<RemoteDesktopTabPage> {
  final _stateKey = Object();
  String? _shownCertificate;
  String? _testingSessionId;
  late final _sortPref = ServerPickerSortPref(
    sortBy: Stores.setting.remoteDesktopSortBy,
    sortAsc: Stores.setting.remoteDesktopSortAsc,
  );

  /// Read once and kept, because [dispose] cannot read it.
  ///
  /// `ref` resolves through this element's `BuildContext`, and by the time the
  /// element is unmounted that is gone — `ref.read` there throws
  /// `Using "ref" when a widget is about to or has been unmounted is unsafe`,
  /// which surfaced as an exception every time this tab left the tree. The
  /// provider is `keepAlive`, so the notifier outlives this page whichever way
  /// it is reached.
  late final RemoteDesktopSessions _sessions;

  _RemoteDesktopTabUiState get _ui =>
      ref.read(_remoteDesktopTabUiProvider(_stateKey));

  _RemoteDesktopTabUiNotifier get _uiNotifier =>
      ref.read(_remoteDesktopTabUiProvider(_stateKey).notifier);

  @override
  void initState() {
    super.initState();
    _sessions = ref.read(remoteDesktopSessionsProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sessions.setSurfaceVisible(
        ref.read(currentHomeTabProvider) == AppTab.remoteDesktop,
      );
      _drainServerRequest();
    });
  }

  /// Selects the server a request names, once — whether it was made before
  /// this tab existed or while it is on screen.
  void _drainServerRequest() {
    final id = ref.read(remoteDesktopServerRequestProvider);
    if (id == null) return;
    ref.read(remoteDesktopServerRequestProvider.notifier).done();
    if (ref.read(serversProvider).servers[id] case final spi?) {
      _selectServer(spi);
    }
  }

  @override
  void dispose() {
    _sessions.setSurfaceVisible(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_remoteDesktopTabUiProvider(_stateKey));
    final state = ref.watch(remoteDesktopSessionsProvider);
    final profiles = ref.watch(allRemoteDesktopProfilesProvider);
    final servers = ref.watch(serversProvider);
    final order = _sortPref.read().apply(servers.serverOrder, servers.servers);
    final tagOrder = ref.watch(
      tagRegistryProvider(TagScope.server).select((s) => s.allNames),
    );
    final groups = groupByTag(
      order,
      (id) => servers.servers[id]?.tags,
      tagOrder: tagOrder,
    );
    ref.listen(
      remoteDesktopServerRequestProvider,
      (_, _) => _drainServerRequest(),
    );
    ref.listen(currentHomeTabProvider, (_, tab) {
      final current = _ui;
      _sessions.setSurfaceVisible(
        tab == AppTab.remoteDesktop &&
            current.selectedServerId == null &&
            !current.showPicker,
      );
    });
    ref.listen(remoteDesktopSessionsProvider, (previous, next) {
      final activeId = next.activeId;
      if (activeId == null ||
          activeId == previous?.activeId ||
          (previous?.sessions.containsKey(activeId) ?? false) ||
          activeId == _testingSessionId) {
        return;
      }
      final current = _ui;
      if (current.selectedServerId == null && !current.showPicker) return;
      _uiNotifier.showActiveSession();
      _sessions.setSurfaceVisible(
        ref.read(currentHomeTabProvider) == AppTab.remoteDesktop,
      );
    });
    ref.listen(
      remoteDesktopSessionsProvider.select(
        (value) => value.active?.certificate,
      ),
      (_, certificate) {
        if (certificate == null) {
          _shownCertificate = null;
        } else if (_shownCertificate != certificate.sha256) {
          _shownCertificate = certificate.sha256;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_confirmCertificate(certificate));
          });
        }
      },
    );
    final selectedMissing =
        ui.selectedServerId != null &&
        !servers.servers.containsKey(ui.selectedServerId);
    if (selectedMissing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ui.selectedServerId == ui.selectedServerId) {
          _clearSelection();
        }
      });
    }
    return SbPaneList(
      sideBuilder: (_) => _buildRail(ui, state, profiles, servers, groups),
      builder: (_, split) {
        final surface = _buildSurface(
          ui,
          state,
          profiles,
          servers,
          groups,
          split,
        );
        return RemoteDesktopPaneSlide(
          child: NestedNavigator(
            rootId: _surfaceId(ui, state, servers, split),
            rootBuilder: (_) => surface,
          ),
        );
      },
    );
  }

  Object _surfaceId(
    _RemoteDesktopTabUiState ui,
    RemoteDesktopSessionsState state,
    ServersState servers,
    bool split,
  ) {
    if (ui.selectedServerId case final id?
        when servers.servers.containsKey(id)) {
      return ('server', id, ui.editToken);
    }
    if (ui.showPicker || (!split && state.active == null)) return #picker;
    if (state.activeId case final id?) return ('session', id);
    return #empty;
  }

  Widget _buildRail(
    _RemoteDesktopTabUiState ui,
    RemoteDesktopSessionsState state,
    List<RemoteDesktopProfile> profiles,
    ServersState servers,
    List<TagGroup<String>> groups,
  ) => Scaffold(body: _rail(ui, state, profiles, servers, groups));

  Widget _buildSurface(
    _RemoteDesktopTabUiState ui,
    RemoteDesktopSessionsState state,
    List<RemoteDesktopProfile> profiles,
    ServersState servers,
    List<TagGroup<String>> groups,
    bool split,
  ) {
    if (ui.selectedServerId case final serverId?) {
      if (servers.servers[serverId] case final spi?) {
        return RemoteDesktopProfilesPage(
          key: ValueKey((
            serverId,
            ui.editingProfileId,
            ui.addingNewProfile,
            ui.editToken,
          )),
          args: SpiRequiredArgs(spi),
          onBack: _clearSelection,
          onSessionOpened: _showActiveSession,
          onTestSessionOpening: (id) => _testingSessionId = id,
          initialEditingProfileId: ui.editingProfileId,
          initialNewProfile: ui.addingNewProfile,
          editToken: ui.editToken,
        );
      }
    }
    if (!split && (ui.showPicker || state.active == null)) {
      return _buildPicker(state, profiles, servers, groups);
    }
    final active = state.active;
    if (active == null || (split && ui.showPicker)) {
      return _buildHub(state, profiles, servers, groups);
    }
    // One bar, the viewer's own: in a single column its name opens the other
    // sessions, as the terminal tab's does.
    return RemoteDesktopViewer(
      sessionId: active.id,
      switcher: split
          ? null
          : (
              position:
                  state.ordered.indexWhere((e) => e.id == active.id) + 1,
              total: state.sessions.length,
              onTap: () => _showSessions(state),
            ),
    );
  }

  /// The first page of a single column: the servers, as cards, under the
  /// same bar the terminal and file tabs put over their pickers.
  ///
  /// Not the rail. The rail is an index beside a surface; on its own it is a
  /// column of small rows with nothing on the other side of them.
  Widget _buildPicker(
    RemoteDesktopSessionsState state,
    List<RemoteDesktopProfile> profiles,
    ServersState servers,
    List<TagGroup<String>> groups,
  ) {
    final validProfiles = [
      for (final p in profiles)
        if (servers.servers.containsKey(p.serverId)) p,
    ];
    if (validProfiles.isNotEmpty) {
      return _buildHub(
        state,
        validProfiles,
        servers,
        groups,
        appBar: _pickerBar(
          state,
          showAdd: servers.servers.isNotEmpty,
          showSort: false,
        ),
      );
    }
    return Scaffold(
      appBar: _pickerBar(state),
      body: servers.servers.isEmpty
          ? const EmptyPane(icon: Icons.dns_outlined)
          : ListView(
              padding: context.padBottom(UIs.roundRectCardPadding),
              children: [
                for (final group in groups) ...[
                  if (group.label case final label?) CenterGreyTitle(label),
                  for (final id in group.items)
                    if (servers.servers[id] case final spi?)
                      CardTile(
                        key: ValueKey('server:$id'),
                        // No fallback icon: with marks off every row would
                        // carry the same one, which says nothing.
                        leading: distIcon(spi.id, size: 24),
                        title: spi.name,
                        subtitle: spi.displayAddr,
                        onTap: () => _selectServer(spi),
                      ),
                ],
              ],
            ),
    );
  }

  Widget _buildHub(
    RemoteDesktopSessionsState state,
    List<RemoteDesktopProfile> profiles,
    ServersState servers,
    List<TagGroup<String>> groups, {
    PreferredSizeWidget? appBar,
  }) => RemoteDesktopHub(
    profiles: profiles,
    sessions: state,
    servers: servers.servers,
    appBar: appBar,
    onConnectProfile: _connectProfile,
    onEditProfile: _editProfile,
    onSelectSession: _selectSession,
    onAddProfile: servers.servers.isEmpty
        ? null
        : () => unawaited(_pickServerForNewProfile(servers, groups)),
  );

  /// The terminal tab's strip: the picker as its leading entry, the running
  /// sessions behind the switcher.
  PreferredSizeWidget _pickerBar(
    RemoteDesktopSessionsState state, {
    bool showAdd = false,
    bool showSort = true,
  }) {
    final sessions = state.ordered;
    // A list to pick from, as the terminal tab's is (#1808).
    return SessionTabBar(
      names: [libL10n.select, for (final session in sessions) session.profile.name],
      leadingIcon: null,
      index: 0,
      onTap: (index) {
        if (index > 0) _selectSession(sessions[index - 1].id);
      },
      onClose: (index) {
        if (index > 0) _sessions.close(sessions[index - 1].id);
      },
      detailOf: (index) => _sessionDetail(sessions[index - 1]),
      sessionActions: const [],
      leadingActions: [
        if (showAdd)
          BarAction(
            icon: Icons.add,
            label: libL10n.add,
            onTap: () {
              final servers = ref.read(serversProvider);
              final order = _sortPref.read().apply(
                servers.serverOrder,
                servers.servers,
              );
              final tagOrder = ref
                  .read(tagRegistryProvider(TagScope.server))
                  .allNames;
              final groups = groupByTag(
                order,
                (id) => servers.servers[id]?.tags,
                tagOrder: tagOrder,
              );
              unawaited(_pickServerForNewProfile(servers, groups));
            },
          ),
        if (showSort) _sortAction,
      ],
    );
  }

  BarAction get _sortAction => BarAction(
    icon: _sortPref.read().icon,
    label: libL10n.sort,
    onTap: _showSortSheet,
  );

  String _sessionDetail(RemoteDesktopSessionView session) =>
      '${session.profile.protocol.name.toUpperCase()} · '
      '${_connectionStateLabel(session.connectionState)}';

  Widget _rail(
    _RemoteDesktopTabUiState ui,
    RemoteDesktopSessionsState state,
    List<RemoteDesktopProfile> profiles,
    ServersState servers,
    List<TagGroup<String>> groups,
  ) {
    final runningIds = state.sessions.keys.toSet();
    final savedProfiles = [
      for (final p in profiles)
        if (!runningIds.contains(p.id) && servers.servers.containsKey(p.serverId))
          p,
    ];
    return SideBarList(
      actions: [
        BarAction(
          icon: Icons.grid_view_outlined,
          label: l10n.remoteDesktop,
          onTap: _openPicker,
        ),
        _sortAction,
      ],
      padding: const EdgeInsets.only(bottom: 77),
      children: [
        if (state.ordered.isNotEmpty) SideBarSection(libL10n.running),
        for (final session in state.ordered)
          _sessionTile(ui, state, session),
        if (savedProfiles.isNotEmpty) SideBarSection(l10n.remoteDesktop),
        for (final profile in savedProfiles)
          SideBarTile(
            key: ValueKey('profile:${profile.id}'),
            title: profile.name,
            leading: Icon(
              profile.protocol == RemoteDesktopProtocol.rdp
                  ? Icons.desktop_windows_outlined
                  : Icons.connected_tv_outlined,
              size: 16,
            ),
            onTap: () => _connectProfile(profile),
            onMenu: (at) => _showProfileMenu(profile, at),
          ),
        for (final group in groups) ...[
          if (group.label case final label?) SideBarSection(label),
          for (final id in group.items)
            if (servers.servers[id] case final spi?)
              ServerSideTile(
                key: ValueKey('server:$id'),
                spi: spi,
                selected: ui.selectedServerId == id,
                onTap: () => _selectServer(spi),
              ),
        ],
      ],
    );
  }

  /// A session's row, its state shown as every rail shows one — see
  /// [railRow]: how the connection is doing, which a connected one leaves to
  /// the ordinary live colours.
  Widget _sessionTile(
    _RemoteDesktopTabUiState ui,
    RemoteDesktopSessionsState state,
    RemoteDesktopSessionView session,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selected =
        ui.selectedServerId == null &&
        !ui.showPicker &&
        state.activeId == session.id;
    final row = railRow(
      serverId: session.profile.serverId,
      live: true,
      color: switch (session.connectionState) {
        ffi.RemoteDesktopConnectionState.connecting ||
        ffi.RemoteDesktopConnectionState.reconnecting => scheme.primary,
        ffi.RemoteDesktopConnectionState.disconnected => scheme.error,
        ffi.RemoteDesktopConnectionState.connected => null,
      },
      selected: selected,
    );
    return SideBarTile(
      key: ValueKey(session.id),
      title: session.profile.name,
      leading: row.leading,
      live: row.live,
      liveColor: row.liveColor,
      selected: selected,
      onTap: () => _selectSession(session.id),
      onMenu: (at) => _showSessionMenu(session, at),
    );
  }

  Future<void> _showSortSheet() async {
    final current = _sortPref.read();
    await showRowsSheet<void>(
      context,
      rows: (sheetContext) => [
        for (final order in ServerPickerSortOrder.all)
          SheetChoiceTile(
            icon: order.icon,
            title: order.label,
            selected: order == current,
            onTap: () {
              _sortPref.write(order);
              Navigator.of(sheetContext).pop();
            },
          ),
      ],
    );
  }

  void _selectServer(Spi spi) {
    _uiNotifier.selectServer(spi.id);
    _sessions.setSurfaceVisible(false);
  }

  Future<void> _connectProfile(RemoteDesktopProfile profile) async {
    if (await openRemoteDesktop(context, ref, profile) && mounted) {
      _showActiveSession();
    }
  }

  void _editProfile(RemoteDesktopProfile profile) {
    _uiNotifier.editProfile(profile.serverId, profile.id);
    _sessions.setSurfaceVisible(false);
  }

  Future<void> _pickServerForNewProfile(
    ServersState servers,
    List<TagGroup<String>> groups,
  ) async {
    final list = [
      for (final g in groups)
        for (final id in g.items) ?servers.servers[id],
    ];
    if (list.isEmpty) return;
    final chosen = list.length == 1
        ? list.first
        : await showRowsSheet<Spi>(
            context,
            title: libL10n.select,
            rows: (sheetContext) => [
              for (final spi in list)
                ListTile(
                  leading: distIcon(spi.id, size: 22),
                  title: Text(spi.name),
                  subtitle: Text(spi.displayAddr, style: UIs.text12Grey),
                  onTap: () => Navigator.of(sheetContext).pop(spi),
                ),
            ],
          );
    if (chosen == null || !mounted) return;
    _uiNotifier.addProfileOnServer(chosen.id);
    _sessions.setSurfaceVisible(false);
  }

  void _showProfileMenu(RemoteDesktopProfile profile, Offset? at) {
    showContextMenu(
      context,
      [
        ContextMenuAction(
          text: l10n.connect,
          icon: Icons.play_arrow,
          onTap: () => _connectProfile(profile),
        ),
        ContextMenuAction(
          text: libL10n.edit,
          icon: Icons.edit_outlined,
          onTap: () => _editProfile(profile),
        ),
      ],
      title: profile.name,
      at: at,
    );
  }

  void _selectSession(String id) {
    _sessions.select(id);
    _showActiveSession();
  }

  void _showActiveSession() {
    _uiNotifier.showActiveSession();
    _sessions.setSurfaceVisible(
      ref.read(currentHomeTabProvider) == AppTab.remoteDesktop,
    );
  }

  void _openPicker() {
    _uiNotifier.openPicker();
    _sessions.setSurfaceVisible(false);
  }

  void _clearSelection() {
    _uiNotifier.clearSelection();
    _sessions.setSurfaceVisible(
      ref.read(currentHomeTabProvider) == AppTab.remoteDesktop,
    );
  }

  void _showSessionMenu(RemoteDesktopSessionView session, Offset? at) {
    showContextMenu(
      context,
      [
        ContextMenuAction(
          text: libL10n.close,
          icon: Icons.close,
          destructive: true,
          onTap: () => ref
              .read(remoteDesktopSessionsProvider.notifier)
              .close(session.id),
        ),
      ],
      title: session.profile.name,
      at: at,
    );
  }

  String _connectionStateLabel(ffi.RemoteDesktopConnectionState state) =>
      switch (state) {
        ffi.RemoteDesktopConnectionState.connected => libL10n.ready,
        ffi.RemoteDesktopConnectionState.connecting =>
          context.l10n.pveLoadingConnect,
        ffi.RemoteDesktopConnectionState.reconnecting => libL10n.reconnecting,
        ffi.RemoteDesktopConnectionState.disconnected => libL10n.disconnected,
      };

  Future<void> _showSessions(RemoteDesktopSessionsState state) async {
    await showResizableSheet<void>(
      context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final session in state.ordered)
              ListTile(
                selected: session.id == state.activeId,
                leading: Semantics(
                  label: _connectionStateLabel(session.connectionState),
                  excludeSemantics: true,
                  child: Tooltip(
                    message: _connectionStateLabel(session.connectionState),
                    child: const Icon(Icons.desktop_windows_outlined),
                  ),
                ),
                title: Text(session.profile.name),
                subtitle: Text(_sessionDetail(session)),
                trailing: IconButton(
                  tooltip: libL10n.close,
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    ref
                        .read(remoteDesktopSessionsProvider.notifier)
                        .close(session.id);
                  },
                ),
                onTap: () {
                  ref
                      .read(remoteDesktopSessionsProvider.notifier)
                      .select(session.id);
                  Navigator.of(sheetContext).pop();
                },
              ),
            const Divider(height: 17, indent: 17, endIndent: 17),
            // Last, as in the terminal's sheet: back to the picker, under the
            // name its entry in the strip has. No icon, as there; the space
            // keeps the name in line with the sessions above.
            ListTile(
              leading: const SizedBox.square(dimension: 24),
              title: Text(libL10n.select),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openPicker();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmCertificate(
    RemoteDesktopCertificatePrompt certificate,
  ) async {
    final state = ref.read(remoteDesktopSessionsProvider);
    final session = state.active;
    if (session == null || session.certificate?.sha256 != certificate.sha256) {
      return;
    }
    final replacing = certificate.replacesExisting;
    final accepted = await context.showSheet<bool>(
      title: replacing
          ? l10n.remoteDesktopCertificateChanged
          : l10n.remoteDesktopTrustCertificate,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              replacing
                  ? l10n.remoteDesktopCertificateChangedTip
                  : l10n.remoteDesktopCertificateUnverifiedTip,
            ),
            const SizedBox(height: 12),
            SelectableText('SHA-256\n${certificate.sha256}'),
            if (certificate.previousSha256 case final previous?) ...[
              const SizedBox(height: 8),
              SelectableText(l10n.remoteDesktopPreviousCertificate(previous)),
            ],
            const SizedBox(height: 8),
            SelectableText(
              l10n.remoteDesktopCertificateSubject(certificate.subject),
            ),
            SelectableText(
              l10n.remoteDesktopCertificateIssuer(certificate.issuer),
            ),
            SelectableText(
              l10n.remoteDesktopCertificateValidity(
                certificate.validFrom,
                certificate.validTo,
              ),
            ),
          ],
        ),
      ),
      actions: [
        Btn.cancel(),
        TextButton(
          onPressed: () => context.popSheet(true),
          child: Text(
            replacing
                ? l10n.remoteDesktopReplaceTrust
                : l10n.remoteDesktopTrustReconnect,
          ),
        ),
      ],
    );
    if (!mounted) return;
    if (accepted == true) {
      await ref
          .read(remoteDesktopSessionsProvider.notifier)
          .trustCertificate(session.id);
    } else {
      await ref.read(remoteDesktopSessionsProvider.notifier).close(session.id);
    }
  }
}
