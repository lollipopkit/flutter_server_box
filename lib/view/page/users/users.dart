import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/pending_ops.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/admin/user_manager.dart';
import 'package:server_box/data/model/admin/system_user.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/users/group_detail.dart';
import 'package:server_box/view/page/users/user_detail.dart';
import 'package:server_box/view/page/users/widgets.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

enum _Subject { users, groups }

enum _UserFilter { all, regular, system, disabled }

enum _UserSort { uid, name }

enum _GroupFilter { all, regular, system }

enum _GroupSort { gid, name }


/// Below this the Status column is dropped and the mono line loses the group,
/// which is the narrow layout the design draws at 393pt.
const _kWideWidth = 600.0;

/// Groups that make an account an administrator on the distributions this app
/// talks to. Shown as a badge because it is the one thing about an account
/// that the shell and home path do not say.
const _kAdminGroups = {'sudo', 'wheel', 'admin'};

final class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: UsersPage.new,
    path: '/users',
  );

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

const _unset = Object();

final class _UsersUiState {
  const _UsersUiState({
    this.catalog,
    this.subject = _Subject.users,
    this.filter = _UserFilter.all,
    this.sort = _UserSort.uid,
    this.groupFilter = _GroupFilter.all,
    this.groupSort = _GroupSort.gid,
    this.searching = false,
    this.query = '',
    this.systemExpanded = true,
    this.groupSystemExpanded = true,
    this.busy = false,
    this.unsupported = false,
    this.failure,
  });

  final UserCatalog? catalog;
  final _Subject subject;
  final _UserFilter filter;
  final _UserSort sort;
  final _GroupFilter groupFilter;
  final _GroupSort groupSort;
  final bool searching;
  final String query;
  final bool systemExpanded;
  final bool groupSystemExpanded;
  final bool busy;
  final bool unsupported;
  final String? failure;

  _UsersUiState copyWith({
    Object? catalog = _unset,
    _Subject? subject,
    _UserFilter? filter,
    _UserSort? sort,
    _GroupFilter? groupFilter,
    _GroupSort? groupSort,
    bool? searching,
    String? query,
    bool? systemExpanded,
    bool? groupSystemExpanded,
    bool? busy,
    bool? unsupported,
    Object? failure = _unset,
  }) {
    return _UsersUiState(
      catalog: identical(catalog, _unset)
          ? this.catalog
          : catalog as UserCatalog?,
      subject: subject ?? this.subject,
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
      groupFilter: groupFilter ?? this.groupFilter,
      groupSort: groupSort ?? this.groupSort,
      searching: searching ?? this.searching,
      query: query ?? this.query,
      systemExpanded: systemExpanded ?? this.systemExpanded,
      groupSystemExpanded: groupSystemExpanded ?? this.groupSystemExpanded,
      busy: busy ?? this.busy,
      unsupported: unsupported ?? this.unsupported,
      failure: identical(failure, _unset) ? this.failure : failure as String?,
    );
  }
}

final _usersUiProvider = NotifierProvider.autoDispose
    .family<_UsersUiNotifier, _UsersUiState, Object>(_UsersUiNotifier.new);

final class _UsersUiNotifier extends Notifier<_UsersUiState> {
  _UsersUiNotifier(Object _);

  @override
  _UsersUiState build() => const _UsersUiState();

  void setBusy(bool value) {
    if (!ref.mounted || state.busy == value) return;
    state = state.copyWith(busy: value);
  }

  void setSubject(_Subject subject) => state = state.copyWith(subject: subject);

  void setFilter(_UserFilter filter) => state = state.copyWith(filter: filter);

  void setSort(_UserSort sort) => state = state.copyWith(sort: sort);

  void setGroupFilter(_GroupFilter filter) =>
      state = state.copyWith(groupFilter: filter);

  void setGroupSort(_GroupSort sort) =>
      state = state.copyWith(groupSort: sort);

  void setQuery(String value) => state = state.copyWith(query: value);

  bool toggleSearch() {
    final next = !state.searching;
    state = state.copyWith(
      searching: next,
      query: next ? state.query : '',
    );
    return next;
  }

  void toggleSystemExpanded() =>
      state = state.copyWith(systemExpanded: !state.systemExpanded);

  void toggleGroupSystemExpanded() =>
      state = state.copyWith(groupSystemExpanded: !state.groupSystemExpanded);

  void setUnsupported() =>
      state = state.copyWith(unsupported: true, failure: null, catalog: null);

  void beginRefresh() => state = state.copyWith(unsupported: false, failure: null);

  void setCatalog(UserCatalog catalog) =>
      state = state.copyWith(catalog: catalog);

  void setFailure(String message) => state = state.copyWith(failure: message);
}

final _usersBoolFlagProvider = NotifierProvider.autoDispose
    .family<_UsersBoolFlagNotifier, bool, (Object, bool)>(
      _UsersBoolFlagNotifier.new,
    );

final class _UsersBoolFlagNotifier extends Notifier<bool> {
  _UsersBoolFlagNotifier(this._arg);

  final (Object, bool) _arg;

  @override
  bool build() => _arg.$2;

  void set(bool value) => state = value;
}

final class _UserEditorStateData {
  const _UserEditorStateData({
    this.createHome = true,
    this.moveHome = false,
    required this.systemAccount,
  });

  final bool createHome;
  final bool moveHome;
  final bool systemAccount;

  _UserEditorStateData copyWith({
    bool? createHome,
    bool? moveHome,
    bool? systemAccount,
  }) {
    return _UserEditorStateData(
      createHome: createHome ?? this.createHome,
      moveHome: moveHome ?? this.moveHome,
      systemAccount: systemAccount ?? this.systemAccount,
    );
  }
}

final _userEditorProvider = NotifierProvider.autoDispose
    .family<_UserEditorNotifier, _UserEditorStateData, (Object, bool)>(
      _UserEditorNotifier.new,
    );

final class _UserEditorNotifier extends Notifier<_UserEditorStateData> {
  _UserEditorNotifier(this._arg);

  final (Object, bool) _arg;

  @override
  _UserEditorStateData build() => _UserEditorStateData(systemAccount: _arg.$2);

  void setSystemAccount(bool value) {
    state = state.copyWith(
      systemAccount: value,
      createHome: value ? false : state.createHome,
    );
  }

  void setCreateHome(bool value) => state = state.copyWith(createHome: value);

  void setMoveHome(bool value) => state = state.copyWith(moveHome: value);
}

final class _UsersPageState extends ConsumerState<UsersPage> {
  final _stateKey = Object();
  late final _provider = serverProvider(widget.args.spi.id);
  final _searchCtrl = TextEditingController();
  final _ops = PendingOps();
  bool _refreshQueued = false;
  Future<void>? _refreshing;

  _UsersUiNotifier get _uiNotifier =>
      ref.read(_usersUiProvider(_stateKey).notifier);

  _UsersUiState get _ui => ref.read(_usersUiProvider(_stateKey));

  void _onOpsChanged() {
    if (mounted) _uiNotifier.setBusy(_ops.isBusy);
  }

  @override
  void initState() {
    super.initState();
    _ops.loading.addListener(_onOpsChanged);
    Future.microtask(_refresh);
  }

  @override
  void dispose() {
    _ops.loading.removeListener(_onOpsChanged);
    _ops.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_usersUiProvider(_stateKey));
    final system = ref.watch(_provider.select((state) => state.status.system));
    final supported = system == SystemType.linux;
    final canMutate =
        supported && !ui.unsupported && ui.failure == null && ui.catalog != null;
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(
          up: ui.subject == _Subject.users
              ? l10n.systemUsers
              : l10n.systemGroups,
          down: widget.args.spi.name,
        ),
        actions: _buildActions(ui, canMutate),
      ),
      body: RefreshIndicator(onRefresh: _refresh, child: _buildBody(ui)),
      floatingActionButton: canMutate
          ? FloatingActionButton(
              tooltip: libL10n.add,
              onPressed: ui.busy
                  ? null
                  : ui.subject == _Subject.users
                  ? () => _editUser()
                  : () => _editGroup(),
              child: Icon(
                ui.subject == _Subject.users
                    ? Icons.person_add_alt_1
                    : Icons.group_add,
              ),
            )
          : null,
    );
  }
}

// --- Widget builders ---

extension on _UsersPageState {
  List<Widget> _buildActions(_UsersUiState ui, bool canMutate) {
    return [
      Btn.icon(
        text: libL10n.search,
        icon: Icon(ui.searching ? Icons.search_off : Icons.search, size: 18),
        onTap: canMutate ? _toggleSearch : null,
      ),
      ContextMenuButton(
        tooltip: libL10n.sort,
        enabled: canMutate,
        actions: () => ui.subject == _Subject.users
            ? [
                for (final (sort, text) in [
                  (_UserSort.uid, l10n.userUid),
                  (_UserSort.name, libL10n.sortByName),
                ])
                  ContextMenuAction(
                    text: text,
                    checked: sort == ui.sort,
                    onTap: () => _uiNotifier.setSort(sort),
                  ),
              ]
            : [
                for (final (sort, text) in [
                  (_GroupSort.gid, l10n.userGid),
                  (_GroupSort.name, libL10n.sortByName),
                ])
                  ContextMenuAction(
                    text: text,
                    checked: sort == ui.groupSort,
                    onTap: () => _uiNotifier.setGroupSort(sort),
                  ),
              ],
        child: const Padding(
          padding: EdgeInsets.all(7),
          child: Icon(Icons.sort, size: 18),
        ),
      ),
      if (isDesktop)
        Btn.icon(
          text: libL10n.refresh,
          icon: const Icon(Icons.refresh, size: 18),
          onTap: ui.busy ? null : _refresh,
        ),
    ];
  }

  Widget _buildBody(_UsersUiState ui) {
    if (ui.unsupported) {
      return PullableIssueView(
        title: libL10n.unsupported,
        explain: l10n.userManagerLinuxOnly,
        icon: Icons.not_interested,
        onRetry: _refresh,
      );
    }
    if (ui.failure case final failure?) {
      return PullableIssueView(
        title: libL10n.fail,
        detail: failure,
        icon: Icons.error_outline,
        onRetry: _refresh,
      );
    }
    final catalog = ui.catalog;
    if (catalog == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [SizedBox(height: 280, child: UIs.centerLoading)],
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final wide = constraints.maxWidth >= _kWideWidth;
        final users = _visibleUsers(catalog, ui);
        final groups = _visibleGroups(catalog, ui);
        final empty =
            ui.subject == _Subject.users ? users.isEmpty : groups.isEmpty;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildSearchField(ui)),
            SliverToBoxAdapter(child: _buildSubjectTabs(ui)),
            SliverToBoxAdapter(
              child: ui.subject == _Subject.users
                  ? _buildFilters(catalog, ui, wide: wide)
                  : _buildGroupFilters(catalog, ui),
            ),
            if (ui.busy)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (empty)
              SliverToBoxAdapter(
                child: CenterGreyTitle(libL10n.empty).paddingOnly(top: 80),
              )
            else if (ui.subject == _Subject.users)
              ..._buildSections(catalog, users, ui, wide: wide)
            else
              ..._buildGroupSections(catalog, groups, ui, wide: wide),
            const SliverToBoxAdapter(child: SizedBox(height: 90)),
          ],
        );
      },
    );
  }

  /// Grows and shrinks rather than appearing, so the list below it is seen to
  /// move down for the field instead of jumping.
  ///
  /// The field is built only while searching, which is what keeps its autofocus
  /// honest and keeps a hidden text field out of the focus order. [AnimatedSize]
  /// animates the swap either way, so nothing has to be kept in the tree for
  /// the sake of the exit.
  Widget _buildSearchField(_UsersUiState ui) {
    return AnimatedSize(
      duration: context.motion(const Duration(milliseconds: 200)),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: ui.searching
          ? SizedBox(
              height: 40,
              child: InlineSearchField(
                controller: _searchCtrl,
                onChanged: _uiNotifier.setQuery,
                onClose: _toggleSearch,
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _buildSubjectTabs(_UsersUiState ui) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 8, 13, 0),
      child: SegmentedTabs<_Subject>(
        expand: true,
        segments: [
          SegmentedTab(
            value: _Subject.users,
            label: '${l10n.systemUsers} ${ui.catalog?.users.length ?? 0}',
          ),
          SegmentedTab(
            value: _Subject.groups,
            label: '${l10n.systemGroups} ${ui.catalog?.groups.length ?? 0}',
          ),
        ],
        selected: ui.subject,
        onSelected: _uiNotifier.setSubject,
      ),
    );
  }

  /// The same segmented control the Container page switches tabs with: these
  /// are four views of one list, and a row of chips read as four independent
  /// toggles when only one of them can be on.
  ///
  /// Narrow offers three segments, not four — Disabled is the filter whose
  /// answer the Status column gave, and narrow has no Status column. One
  /// chosen while wide is still offered after a rotation, or there would be no
  /// way back out of it.
  ///
  /// No current-account segment at either width: that account's row is
  /// highlighted and carries its own badge, so it would repeat on every screen
  /// what one row already says.
  Widget _buildFilters(
    UserCatalog catalog,
    _UsersUiState ui, {
    required bool wide,
  }) {
    final filters = _UserFilter.values
        .where(
          (filter) =>
              wide || filter != _UserFilter.disabled || ui.filter == filter,
        )
        .toList(growable: false);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: SegmentedTabs<_UserFilter>(
        expand: true,
        segments: [
          for (final filter in filters)
            SegmentedTab(
              value: filter,
              label: '${_filterLabel(filter)} ${_filterCount(catalog, filter)}',
            ),
        ],
        selected: ui.filter,
        onSelected: _uiNotifier.setFilter,
      ),
    );
  }

  Widget _buildGroupFilters(UserCatalog catalog, _UsersUiState ui) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: SegmentedTabs<_GroupFilter>(
        expand: true,
        segments: [
          for (final filter in _GroupFilter.values)
            SegmentedTab(
              value: filter,
              label:
                  '${_groupFilterLabel(filter)} ${_groupFilterCount(catalog, filter)}',
            ),
        ],
        selected: ui.groupFilter,
        onSelected: _uiNotifier.setGroupFilter,
      ),
    );
  }

  /// One card per section, so the System block can collapse without leaving a
  /// gap inside a card that is still drawing its own background.
  List<Widget> _buildSections(
    UserCatalog catalog,
    List<SystemUser> users,
    _UsersUiState ui, {
    required bool wide,
  }) {
    // Sections say what a filter has already said, so they only earn their
    // place when everything is on screen.
    if (ui.filter != _UserFilter.all) {
      return [_buildSectionCard(catalog, null, users, ui, wide: wide)];
    }

    final regular = users
        .where((user) => !user.isSystem(catalog.uidMin))
        .toList(growable: false);
    final system = users
        .where((user) => user.isSystem(catalog.uidMin))
        .toList(growable: false);

    return [
      if (regular.isNotEmpty)
        _buildSectionCard(
          catalog,
          _SectionSpec(title: l10n.userRegularAccount, users: regular),
          regular,
          ui,
          wide: wide,
        ),
      if (system.isNotEmpty)
        _buildSectionCard(
          catalog,
          _SectionSpec(
            title: libL10n.system,
            users: system,
            collapsible: true,
            expanded: ui.systemExpanded,
          ),
          ui.systemExpanded ? system : const [],
          ui,
          wide: wide,
        ),
    ];
  }

  Widget _buildSectionCard(
    UserCatalog catalog,
    _SectionSpec? section,
    List<SystemUser> users,
    _UsersUiState ui, {
    required bool wide,
  }) {
    final theme = Theme.of(context);
    final cardColor =
        theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    const radius = BorderRadius.all(Radius.circular(13));

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 10),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(color: cardColor, borderRadius: radius),
        sliver: SliverMainAxisGroup(
          slivers: [
            if (wide) SliverToBoxAdapter(child: _buildColumnHeader()),
            if (section != null)
              SliverToBoxAdapter(
                child: _buildSectionHeader(section, rounded: !wide),
              ),
            SliverList.builder(
              itemCount: users.length,
              itemBuilder: (_, index) => _buildUser(
                users[index],
                catalog,
                ui,
                wide: wide,
                last: index == users.length - 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumnHeader() {
    final style = UIs.text11Grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(l10n.userUid, textAlign: TextAlign.end, style: style),
          ),
          const SizedBox(width: 13),
          Expanded(child: Text(libL10n.user, style: style)),
          const SizedBox(width: 13),
          SizedBox(width: 150, child: Text(l10n.userLoginStatus, style: style)),
          const SizedBox(width: 24),
        ],
      ),
    );
  }

  Widget _buildGroupColumnHeader() {
    final style = UIs.text11Grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(l10n.userGid, textAlign: TextAlign.end, style: style),
          ),
          const SizedBox(width: 13),
          Expanded(child: Text(l10n.systemGroups, style: style)),
          const SizedBox(width: 13),
          SizedBox(width: 150, child: Text(l10n.userGroupMembers, style: style)),
          const SizedBox(width: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(_SectionSpec section, {required bool rounded}) {
    final scheme = Theme.of(context).colorScheme;
    final disabled = section.users.where((user) => user.loginDisabled).length;
    final header = Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: rounded
            ? const BorderRadius.vertical(top: Radius.circular(13))
            : null,
      ),
      child: Row(
        children: [
          Text(
            '${section.title} · ${section.users.length}',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          if (disabled > 0) ...[
            const SizedBox(width: 7),
            Text('$disabled ${libL10n.disabled}', style: UIs.text11Grey),
          ],
          const Spacer(),
          if (section.collapsible)
            Icon(
              section.expanded ? Icons.expand_less : Icons.expand_more,
              size: 15,
              color: UIs.textGrey.color,
            ),
        ],
      ),
    );
    if (!section.collapsible) return header;
    return InkWell(
      onTap: _uiNotifier.toggleSystemExpanded,
      child: header,
    );
  }

  Widget _buildUser(
    SystemUser user,
    UserCatalog catalog,
    _UsersUiState ui, {
    required bool wide,
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isCurrent = user.name == catalog.currentUser;
    final isSystem = user.isSystem(catalog.uidMin);
    final nameColor = isSystem && !user.isRoot ? scheme.onSurfaceVariant : null;

    final row = Container(
      decoration: BoxDecoration(
        color: isCurrent ? scheme.surfaceContainerHigh : null,
        border: last
            ? null
            : Border(bottom: BorderSide(color: _hairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: wide ? 44 : 38,
            child: Text(
              '${user.uid}',
              textAlign: TextAlign.end,
              style: _monoStyle(12),
            ),
          ),
          SizedBox(width: wide ? 13 : 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildUserTitle(user, isCurrent: isCurrent, color: nameColor),
                const SizedBox(height: 2),
                Text(
                  _detailLine(user, wide: wide),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _monoStyle(11),
                ),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 13),
            SizedBox(
              width: 150,
              child: Text(
                user.loginDisabled ? libL10n.disabled : l10n.userLoginEnabled,
                style: TextStyle(
                  fontSize: 12,
                  color: user.loginDisabled
                      ? UIs.textGrey.color
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (wide)
            _buildUserMenu(user, isCurrent: isCurrent, busy: ui.busy)
          else
            SizedBox(
              width: 24,
              child: Icon(
                Icons.chevron_right,
                size: 17,
                color: UIs.textGrey.color,
              ),
            ),
        ],
      ),
    );

    if (wide) return row;
    return InkWell(
      key: ValueKey('user-row-${user.uid}'),
      onTap: () => _openDetail(user, catalog),
      child: row,
    );
  }

  Widget _buildUserTitle(
    SystemUser user, {
    required bool isCurrent,
    required Color? color,
  }) {
    final adminGroup = user.supplementaryGroups.firstWhereOrNull(
      (group) => _kAdminGroups.contains(group.toLowerCase()),
    );
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 7,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          user.name,
          style: TextStyle(fontWeight: FontWeight.w500, color: color),
        ),
        if (user.isRoot)
          UserTag('root', foreground: scheme.onErrorContainer, background: scheme.errorContainer),
        if (isCurrent)
          UserTag(l10n.userCurrentAccount, foreground: scheme.onPrimaryContainer, background: scheme.primaryContainer),
        if (adminGroup != null)
          UserTag(adminGroup, foreground: scheme.onSurfaceVariant, background: scheme.surfaceContainerHighest),
      ],
    );
  }

  Widget _buildUserMenu(
    SystemUser user, {
    required bool isCurrent,
    required bool busy,
  }) {
    if (!UserManager.validName(user.name) || busy) {
      return const SizedBox(width: 24);
    }
    return SizedBox(
      width: 24,
      child: ContextMenuButton(
        tooltip: libL10n.more,
        actions: () => [
          ContextMenuAction(
            text: libL10n.edit,
            icon: Icons.edit_outlined,
            onTap: () => _editUser(user),
          ),
          if (UserManager.userDeletable(user, current: isCurrent ? user.name : null))
            ContextMenuAction(
              text: libL10n.delete,
              icon: Icons.delete_outline,
              destructive: true,
              onTap: () => _deleteUser(user),
            ),
        ],
      ),
    );
  }

  TextStyle _monoStyle(double size) => TextStyle(
    fontFamily: 'monospace',
    fontSize: size,
    color: UIs.textGrey.color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  Color get _hairline =>
      Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35);
}

// --- Utils ---

extension on _UsersPageState {
  void _openDetail(SystemUser user, UserCatalog catalog) {
    UserDetailPage.route.go(
      context,
      UserDetailPageArgs(
        spi: widget.args.spi,
        user: user,
        catalog: catalog,
        onEdit: _editUser,
        onDelete: _deleteUser,
      ),
    );
  }

  void _toggleSearch() {
    if (!_uiNotifier.toggleSearch()) {
      _searchCtrl.clear();
    }
  }

  String _filterLabel(_UserFilter filter) => switch (filter) {
    _UserFilter.all => libL10n.all,
    _UserFilter.regular => l10n.userRegularAccount,
    _UserFilter.system => libL10n.system,
    _UserFilter.disabled => libL10n.disabled,
  };

  int _filterCount(UserCatalog catalog, _UserFilter filter) {
    return switch (filter) {
      _UserFilter.all => catalog.users.length,
      _UserFilter.regular => catalog.users
          .where((user) => !user.isSystem(catalog.uidMin))
          .length,
      _UserFilter.system => catalog.users
          .where((user) => user.isSystem(catalog.uidMin))
          .length,
      _UserFilter.disabled => catalog.users
          .where((user) => user.loginDisabled)
          .length,
    };
  }

  List<SystemUser> _visibleUsers(UserCatalog catalog, _UsersUiState ui) {
    final filtered = switch (ui.filter) {
      _UserFilter.all => catalog.users,
      _UserFilter.regular => catalog.users
          .where((user) => !user.isSystem(catalog.uidMin))
          .toList(),
      _UserFilter.system => catalog.users
          .where((user) => user.isSystem(catalog.uidMin))
          .toList(),
      _UserFilter.disabled => catalog.users
          .where((user) => user.loginDisabled)
          .toList(),
    };

    final query = ui.query.trim().toLowerCase();
    final matched = query.isEmpty
        ? [...filtered]
        : filtered
              .where(
                (user) =>
                    user.name.toLowerCase().contains(query) ||
                    '${user.uid}'.contains(query),
              )
              .toList();

    matched.sort(switch (ui.sort) {
      _UserSort.uid => (a, b) => a.uid.compareTo(b.uid),
      _UserSort.name => (a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    });
    return matched;
  }

  /// `group · home · shell` on wide, `home · shell` on narrow — the group is
  /// what the Status column's width buys back.
  ///
  /// A disabled account's shell is shown as its basename: every one of them is
  /// some path ending in `nologin`, and the paths differ between distributions
  /// without the difference meaning anything.
  String _detailLine(SystemUser user, {required bool wide}) {
    final shell = user.loginDisabled
        ? user.shell.split('/').last
        : user.shell;
    final parts = [
      if (wide) user.primaryGroup ?? '${user.gid}',
      user.home,
      shell,
    ];
    return parts.join(' · ');
  }

  List<Widget> _buildGroupSections(
    UserCatalog catalog,
    List<SystemGroup> groups,
    _UsersUiState ui, {
    required bool wide,
  }) {
    if (ui.groupFilter != _GroupFilter.all) {
      return [_buildGroupSectionCard(catalog, null, groups, ui, wide: wide)];
    }

    final regular = groups
        .where((group) => !group.isSystem(catalog.gidMin))
        .toList(growable: false);
    final system = groups
        .where((group) => group.isSystem(catalog.gidMin))
        .toList(growable: false);

    return [
      if (regular.isNotEmpty)
        _buildGroupSectionCard(
          catalog,
          _GroupSectionSpec(title: l10n.userRegularGroup, groups: regular),
          regular,
          ui,
          wide: wide,
        ),
      if (system.isNotEmpty)
        _buildGroupSectionCard(
          catalog,
          _GroupSectionSpec(
            title: libL10n.system,
            groups: system,
            collapsible: true,
            expanded: ui.groupSystemExpanded,
          ),
          ui.groupSystemExpanded ? system : const [],
          ui,
          wide: wide,
        ),
    ];
  }

  Widget _buildGroupSectionCard(
    UserCatalog catalog,
    _GroupSectionSpec? section,
    List<SystemGroup> groups,
    _UsersUiState ui, {
    required bool wide,
  }) {
    final theme = Theme.of(context);
    final cardColor =
        theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    const radius = BorderRadius.all(Radius.circular(13));

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 10),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(color: cardColor, borderRadius: radius),
        sliver: SliverMainAxisGroup(
          slivers: [
            if (wide) SliverToBoxAdapter(child: _buildGroupColumnHeader()),
            if (section != null)
              SliverToBoxAdapter(
                child: _buildGroupSectionHeader(section, rounded: !wide),
              ),
            SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (_, index) => _buildGroup(
                groups[index],
                catalog,
                ui,
                wide: wide,
                last: index == groups.length - 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupSectionHeader(
    _GroupSectionSpec section, {
    required bool rounded,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final header = Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: rounded
            ? const BorderRadius.vertical(top: Radius.circular(13))
            : null,
      ),
      child: Row(
        children: [
          Text(
            '${section.title} · ${section.groups.length}',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const Spacer(),
          if (section.collapsible)
            Icon(
              section.expanded ? Icons.expand_less : Icons.expand_more,
              size: 15,
              color: UIs.textGrey.color,
            ),
        ],
      ),
    );
    if (!section.collapsible) return header;
    return InkWell(
      onTap: _uiNotifier.toggleGroupSystemExpanded,
      child: header,
    );
  }

  Widget _buildGroup(
    SystemGroup group,
    UserCatalog catalog,
    _UsersUiState ui, {
    required bool wide,
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isSystem = group.isSystem(catalog.gidMin);
    final nameColor = isSystem && !group.isRoot ? scheme.onSurfaceVariant : null;

    final row = Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: _hairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: wide ? 44 : 38,
            child: Text(
              '${group.gid}',
              textAlign: TextAlign.end,
              style: _monoStyle(12),
            ),
          ),
          SizedBox(width: wide ? 13 : 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGroupTitle(group, nameColor),
                const SizedBox(height: 2),
                Text(
                  _groupDetailLine(group, wide: wide),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _monoStyle(11),
                ),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 13),
            SizedBox(
              width: 150,
              child: Text(
                group.members.isEmpty ? '—' : group.members.join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          if (wide)
            _buildGroupMenu(group, busy: ui.busy)
          else
            SizedBox(
              width: 24,
              child: Icon(
                Icons.chevron_right,
                size: 17,
                color: UIs.textGrey.color,
              ),
            ),
        ],
      ),
    );

    if (wide) return row;
    return InkWell(
      key: ValueKey('group-row-${group.gid}-${group.name}'),
      onTap: () => _openGroupDetail(group, catalog),
      child: row,
    );
  }

  Widget _buildGroupTitle(SystemGroup group, Color? color) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 7,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          group.name,
          style: TextStyle(fontWeight: FontWeight.w500, color: color),
        ),
        if (group.isRoot)
          UserTag('root', foreground: scheme.onErrorContainer, background: scheme.errorContainer),
      ],
    );
  }

  Widget _buildGroupMenu(SystemGroup group, {required bool busy}) {
    if (busy) return const SizedBox(width: 24);
    return SizedBox(
      width: 24,
      child: ContextMenuButton(
        tooltip: libL10n.more,
        actions: () => [
          if (group.local)
            ContextMenuAction(
              text: libL10n.edit,
              icon: Icons.edit_outlined,
              onTap: () => _editGroup(group),
            ),
          if (UserManager.groupDeletable(group))
            ContextMenuAction(
              text: libL10n.delete,
              icon: Icons.delete_outline,
              destructive: true,
              onTap: () => _deleteGroup(group),
            ),
        ],
      ),
    );
  }

  String _groupFilterLabel(_GroupFilter filter) => switch (filter) {
    _GroupFilter.all => libL10n.all,
    _GroupFilter.regular => l10n.userRegularGroup,
    _GroupFilter.system => libL10n.system,
  };

  int _groupFilterCount(UserCatalog catalog, _GroupFilter filter) {
    return switch (filter) {
      _GroupFilter.all => catalog.groups.length,
      _GroupFilter.regular => catalog.groups
          .where((group) => !group.isSystem(catalog.gidMin))
          .length,
      _GroupFilter.system => catalog.groups
          .where((group) => group.isSystem(catalog.gidMin))
          .length,
    };
  }

  List<SystemGroup> _visibleGroups(UserCatalog catalog, _UsersUiState ui) {
    final filtered = switch (ui.groupFilter) {
      _GroupFilter.all => catalog.groups,
      _GroupFilter.regular => catalog.groups
          .where((group) => !group.isSystem(catalog.gidMin))
          .toList(),
      _GroupFilter.system => catalog.groups
          .where((group) => group.isSystem(catalog.gidMin))
          .toList(),
    };

    final query = ui.query.trim().toLowerCase();
    final matched = query.isEmpty
        ? [...filtered]
        : filtered
              .where(
                (group) =>
                    group.name.toLowerCase().contains(query) ||
                    '${group.gid}'.contains(query) ||
                    group.members.any(
                      (member) => member.toLowerCase().contains(query),
                    ),
              )
              .toList();

    matched.sort(switch (ui.groupSort) {
      _GroupSort.gid => (a, b) => a.gid.compareTo(b.gid),
      _GroupSort.name => (a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    });
    return matched;
  }

  String _groupDetailLine(SystemGroup group, {required bool wide}) {
    final primary = group.primaryMembers;
    final parts = [
      if (!wide && group.members.isNotEmpty)
        group.members.join(', ')
      else
        '${l10n.userGroupMembers} ${group.members.length}',
      if (primary.isNotEmpty) '${l10n.userPrimaryMembers} ${primary.length}',
    ];
    return parts.join(' · ');
  }
}

final class _SectionSpec {
  const _SectionSpec({
    required this.title,
    required this.users,
    this.collapsible = false,
    this.expanded = true,
  });

  final String title;
  final List<SystemUser> users;
  final bool collapsible;
  final bool expanded;
}

final class _GroupSectionSpec {
  const _GroupSectionSpec({
    required this.title,
    required this.groups,
    this.collapsible = false,
    this.expanded = true,
  });

  final String title;
  final List<SystemGroup> groups;
  final bool collapsible;
  final bool expanded;
}

// --- Actions ---

extension on _UsersPageState {
  Future<void> _refresh() async {
    if (!mounted) return;
    if (_ops.isRunning('refresh')) {
      _refreshQueued = true;
      return;
    }
    final system = ref.read(_provider).status.system;
    if (system != SystemType.linux) {
      _uiNotifier.setUnsupported();
      return;
    }

    late final Future<void> refreshing;
    refreshing = _ops.run('refresh', () async {
      _uiNotifier.beginRefresh();
      try {
        final exec = await ref.read(_provider.notifier).ensureExec();
        final catalog = await UserManager.list(exec);
        if (!mounted) return;
        _uiNotifier.setCatalog(catalog);
      } catch (e, s) {
        Loggers.app.warning('List users for ${widget.args.spi.id}', e, s);
        if (mounted) _uiNotifier.setFailure('$e');
      }
    });
    _refreshing = refreshing;
    await refreshing;
    if (identical(_refreshing, refreshing)) _refreshing = null;
    if (mounted && _refreshQueued) {
      _refreshQueued = false;
      unawaited(_refresh());
    }
  }

  /// The catalog once every refresh running or queued has finished, so a
  /// change is never planned against the list a previous change made stale.
  Future<UserCatalog?> _settledCatalog() async {
    for (var r = _refreshing; r != null; r = _refreshing) {
      await r;
    }
    return mounted ? _ui.catalog : null;
  }

  Future<bool> _editUser([SystemUser? stale]) async {
    final catalog = await _settledCatalog();
    if (catalog == null) return false;
    final user = stale == null
        ? null
        : catalog.users.firstWhereOrNull((u) => u.name == stale.name);
    if (stale != null && user == null) return false;
    final draft = await _showEditor(user);
    if (draft == null || !mounted) return false;
    final script = user == null
        ? UserManager.createScript(draft)
        : UserManager.editScript(user, draft);
    if (!await _runMutation(script)) return false;
    unawaited(_refresh());
    return true;
  }

  Future<bool> _deleteUser(SystemUser stale) async {
    final user = (await _settledCatalog())?.users.firstWhereOrNull(
      (u) => u.name == stale.name,
    );
    if (user == null || !mounted) return false;
    final stateKey = (Object(), false);
    final sub = ref.listenManual(_usersBoolFlagProvider(stateKey), (_, _) {});
    try {
      final confirmed = await context.showSheet<bool>(
        title: libL10n.attention,
        child: Consumer(
          builder: (_, sheetRef, _) {
            final removeHome = sheetRef.watch(_usersBoolFlagProvider(stateKey));
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(libL10n.delFmt(libL10n.user, user.name)),
                CheckboxListTile(
                  value: removeHome,
                  title: Text(l10n.userRemoveHome),
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) => sheetRef
                      .read(_usersBoolFlagProvider(stateKey).notifier)
                      .set(value ?? false),
                ),
              ],
            );
          },
        ),
        actions: Btnx.cancelRedOk,
      );
      if (confirmed != true || !mounted) return false;
      final script = UserManager.deleteScript(user, removeHome: sub.read());
      if (!await _runMutation(script)) return false;
      unawaited(_refresh());
      return true;
    } finally {
      sub.close();
    }
  }

  void _openGroupDetail(SystemGroup group, UserCatalog catalog) {
    GroupDetailPage.route.go(
      context,
      GroupDetailPageArgs(
        spi: widget.args.spi,
        group: group,
        catalog: catalog,
        onEdit: _editGroup,
        onDelete: _deleteGroup,
      ),
    );
  }

  Future<bool> _editGroup([SystemGroup? stale]) async {
    final catalog = await _settledCatalog();
    if (catalog == null) return false;
    final group = stale == null
        ? null
        : catalog.groups.firstWhereOrNull((g) => g.name == stale.name);
    if (stale != null && group == null) return false;
    final draft = await _showGroupEditor(group);
    if (draft == null || !mounted) return false;
    final script = group == null
        ? UserManager.createGroupScript(draft, catalog)
        : UserManager.editGroupScript(group, draft, catalog);
    if (!await _runMutation(script)) return false;
    unawaited(_refresh());
    return true;
  }

  Future<bool> _deleteGroup(SystemGroup stale) async {
    final group = (await _settledCatalog())?.groups.firstWhereOrNull(
      (g) => g.name == stale.name,
    );
    if (group == null || !mounted) return false;
    // The refreshed list may have made it an account's primary group.
    if (UserManager.groupDeleteRefusal(group) case final refusal?) {
      Toast.error(refusal);
      return false;
    }
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.delFmt(l10n.systemGroups, group.name)),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted) return false;
    final script = UserManager.deleteGroupScript(group);
    if (!await _runMutation(script)) return false;
    unawaited(_refresh());
    return true;
  }

  Future<bool> _runMutation(String script) async {
    final result = await _ops.run<bool>('mutate', () async {
      try {
        final exec = await ref.read(_provider.notifier).ensureExec();
        if (!mounted) return false;
        final currentUser = _ui.catalog?.currentUser;
        final isRoot =
            SpiRouteQuery.isRootUserOf(widget.args.spi) || currentUser == 'root';
        final res = await SudoPassword.retry(
          context,
          widget.args.spi.id,
          label: SpiRouteQuery.primarySshUserOf(widget.args.spi) ?? currentUser,
          attempt: (password) => PrivilegedExec.run(
            exec,
            script,
            isRoot: password == null && isRoot,
            password: password,
          ),
          rejected: (r) => r.sudoRejected,
        );
        if (res == null) return false;
        if (!res.succeeded) {
          if (mounted) {
            final detail = res.combined.trim();
            Toast.error(libL10n.fail, body: detail.isEmpty ? null : detail);
          }
          return false;
        }
        if (mounted) Toast.success(libL10n.success);
        return true;
      } catch (e, s) {
        Loggers.app.warning('Change user on ${widget.args.spi.id}', e, s);
        if (mounted) Toast.error('$e');
        return false;
      }
    });
    return result == true;
  }
}

// --- Editor ---

extension on _UsersPageState {
  Future<UserDraft?> _showEditor(SystemUser? user) {
    final catalog = _ui.catalog;
    if (catalog == null) return Future.value(null);
    return showResizableSheet<UserDraft>(
      context,
      restLimit: SheetScaffold.restLimit,
      builder: (_) => _UserEditor(user: user, catalog: catalog),
    );
  }

  Future<GroupDraft?> _showGroupEditor(SystemGroup? group) {
    final catalog = _ui.catalog;
    if (catalog == null) return Future.value(null);
    return showResizableSheet<GroupDraft>(
      context,
      restLimit: SheetScaffold.restLimit,
      builder: (_) => _GroupEditor(group: group, catalog: catalog),
    );
  }
}

final class _UserEditor extends ConsumerStatefulWidget {
  const _UserEditor({required this.user, required this.catalog});

  final SystemUser? user;
  final UserCatalog catalog;

  @override
  ConsumerState<_UserEditor> createState() => _UserEditorState();
}

final class _UserEditorState extends ConsumerState<_UserEditor> {
  late final _stateKey = (
    Object(),
    widget.user?.isSystem(widget.catalog.uidMin) ?? false,
  );
  late final _nameCtrl = TextEditingController(text: widget.user?.name ?? '');
  late final _commentCtrl = TextEditingController(
    text: widget.user?.comment ?? '',
  );
  late final _homeCtrl = TextEditingController(text: widget.user?.home ?? '');
  late final _shellCtrl = TextEditingController(
    text: widget.user?.shell ?? '/bin/bash',
  );
  late final _primaryGroupCtrl = TextEditingController(
    text: widget.user?.primaryGroup ?? '',
  );
  late final _groupsCtrl = TextEditingController(
    text: widget.user?.supplementaryGroups.join(',') ?? '',
  );
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    _homeCtrl.dispose();
    _shellCtrl.dispose();
    _primaryGroupCtrl.dispose();
    _groupsCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final editor = ref.read(_userEditorProvider(_stateKey));
    final groups = _groupsCtrl.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final password = _passwordCtrl.text;
    final draft = UserDraft(
      name: _nameCtrl.text.trim(),
      comment: _commentCtrl.text.trim(),
      home: _homeCtrl.text.trim(),
      shell: _shellCtrl.text.trim(),
      primaryGroup: _primaryGroupCtrl.text.trim(),
      supplementaryGroups: groups,
      createHome: editor.createHome,
      moveHome: editor.moveHome,
      system: editor.systemAccount,
      password: password.isEmpty ? null : password,
    );
    final duplicate =
        widget.user == null &&
        widget.catalog.users.any((existing) => existing.name == draft.name);
    final validation = UserManager.validateDraft(draft);
    if (validation != null || duplicate) {
      Toast.error(validation ?? l10n.nameAlreadyExistsFmt(draft.name));
      return;
    }
    context.popSheet(draft);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final editor = ref.watch(_userEditorProvider(_stateKey));
    final notifier = ref.read(_userEditorProvider(_stateKey).notifier);
    return SheetScaffold(
      title: Text(user == null ? libL10n.add : libL10n.edit),
      actions: [
        Btn.cancel(),
        Btn.ok(onTap: _submit),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              controller: _nameCtrl,
              label: libL10n.user,
              icon: Icons.person_outline,
              enabled: user == null,
              autoFocus: user == null,
              suggestion: false,
            ),
            Input(
              controller: _commentCtrl,
              label: l10n.userComment,
              icon: Icons.badge_outlined,
            ),
            Input(
              controller: _homeCtrl,
              label: l10n.homeDir,
              hint: '/home/${_nameCtrl.text}',
              icon: Icons.home_outlined,
              suggestion: false,
            ),
            Input(
              controller: _shellCtrl,
              label: l10n.userLoginShell,
              hint: '/bin/bash',
              icon: Icons.terminal,
              suggestion: false,
            ),
            Input(
              controller: _primaryGroupCtrl,
              label: l10n.userPrimaryGroup,
              icon: Icons.group_outlined,
              suggestion: false,
            ),
            Input(
              controller: _groupsCtrl,
              label: l10n.userSupplementaryGroups,
              hint: 'docker,wheel',
              icon: Icons.groups_outlined,
              suggestion: false,
            ),
            Input(
              controller: _passwordCtrl,
              label: libL10n.pwd,
              icon: Icons.password,
              obscureText: true,
              suggestion: false,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                user == null
                    ? l10n.userPasswordCreateTip
                    : l10n.userPasswordEditTip,
                style: UIs.textGrey,
              ),
            ),
            if (user == null)
              ListTile(
                title: Text(l10n.userSystemAccount),
                trailing: SwitchX(
                  value: editor.systemAccount,
                  onChanged: notifier.setSystemAccount,
                ),
                onTap: () => notifier.setSystemAccount(!editor.systemAccount),
              ),
            if (user == null)
              ListTile(
                title: Text(l10n.userCreateHome),
                trailing: SwitchX(
                  value: editor.createHome,
                  onChanged: notifier.setCreateHome,
                ),
                onTap: () => notifier.setCreateHome(!editor.createHome),
              ),
            if (user != null)
              ListTile(
                title: Text(l10n.userMoveHome),
                trailing: SwitchX(
                  value: editor.moveHome,
                  onChanged: notifier.setMoveHome,
                ),
                onTap: () => notifier.setMoveHome(!editor.moveHome),
              ),
          ],
        ),
      ),
    );
  }
}

final class _GroupEditor extends ConsumerStatefulWidget {
  const _GroupEditor({required this.group, required this.catalog});

  final SystemGroup? group;
  final UserCatalog catalog;

  @override
  ConsumerState<_GroupEditor> createState() => _GroupEditorState();
}

final class _GroupEditorState extends ConsumerState<_GroupEditor> {
  late final _stateKey = (
    Object(),
    widget.group?.isSystem(widget.catalog.gidMin) ?? false,
  );
  late final _nameCtrl = TextEditingController(text: widget.group?.name ?? '');
  late final _membersCtrl = TextEditingController(
    text: widget.group?.members.join(',') ?? '',
  );

  @override
  void dispose() {
    _nameCtrl.dispose();
    _membersCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final group = widget.group;
    final systemGroup = ref.read(_usersBoolFlagProvider(_stateKey));
    final members = _membersCtrl.text
        .split(RegExp(r'[\s,]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final draft = GroupDraft(
      name: group?.name ?? _nameCtrl.text.trim(),
      members: members,
      system: systemGroup,
    );
    final duplicate =
        group == null &&
        widget.catalog.groups.any((existing) => existing.name == draft.name);
    final validation = UserManager.validateGroupDraft(
      draft,
      widget.catalog,
      original: group,
    );
    if (validation != null || duplicate) {
      Toast.error(validation ?? l10n.nameAlreadyExistsFmt(draft.name));
      return;
    }
    context.popSheet(draft);
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final systemGroup = ref.watch(_usersBoolFlagProvider(_stateKey));
    void setSystemGroup(bool value) =>
        ref.read(_usersBoolFlagProvider(_stateKey).notifier).set(value);
    return SheetScaffold(
      title: Text(group == null ? libL10n.add : libL10n.edit),
      actions: [
        Btn.cancel(),
        Btn.ok(onTap: _submit),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              controller: _nameCtrl,
              label: libL10n.name,
              icon: Icons.group_outlined,
              enabled: group == null,
              autoFocus: group == null,
              suggestion: false,
            ),
            Input(
              controller: _membersCtrl,
              label: l10n.userGroupMembers,
              hint: l10n.userMembersHint,
              icon: Icons.groups_outlined,
              suggestion: false,
            ),
            if (group == null)
              ListTile(
                title: Text(l10n.userSystemGroup),
                trailing: SwitchX(
                  value: systemGroup,
                  onChanged: setSystemGroup,
                ),
                onTap: () => setSystemGroup(!systemGroup),
              ),
          ],
        ),
      ),
    );
  }
}
