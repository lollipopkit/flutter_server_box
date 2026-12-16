import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh_discovery/sources.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/core/utils/server_dedup.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:server_box/view/widget/column_inset.dart';
import 'package:server_box/view/widget/search_pill.dart';

part 'actions.dart';
part 'same_machine.dart';

enum _Phase { idle, running, done, failed }

const _unset = Object();

final class _SourceState {
  const _SourceState({
    this.phase = _Phase.idle,
    this.scope,
    this.hosts = const [],
    this.error,
    this.file,
    this.filterText = '',
  });

  final _Phase phase;
  final String? scope;
  final List<DiscoveredSshHost> hosts;
  final SshDiscoveryException? error;

  /// The file picked after [SshDiscoveryException.needsFile], used again.
  final String? file;
  final String filterText;

  _SourceState copyWith({
    _Phase? phase,
    Object? scope = _unset,
    List<DiscoveredSshHost>? hosts,
    Object? error = _unset,
    Object? file = _unset,
    String? filterText,
  }) {
    return _SourceState(
      phase: phase ?? this.phase,
      scope: identical(scope, _unset) ? this.scope : scope as String?,
      hosts: hosts ?? this.hosts,
      error: identical(error, _unset)
          ? this.error
          : error as SshDiscoveryException?,
      file: identical(file, _unset) ? this.file : file as String?,
      filterText: filterText ?? this.filterText,
    );
  }
}

final class _SshDiscoveryState {
  const _SshDiscoveryState({
    this.sources = const [],
    this.sourceStates = const {},
    this.current,
    this.selected = const {},
    this.added = const {},
    this.known = const {},
    this.selfSelected = false,
    this.selfAdded = false,
    this.adding = false,
  });

  final List<SshDiscovery> sources;
  final Map<String, _SourceState> sourceStates;
  final String? current;
  final Map<String, DiscoveredSshHost> selected;
  final Set<String> added;
  final Set<String> known;
  final bool selfSelected;
  final bool selfAdded;
  final bool adding;

  int get selectedCount => selected.length + (selfSelected ? 1 : 0);

  _SourceState stateOf(String id) => sourceStates[id] ?? const _SourceState();

  _SshDiscoveryState copyWith({
    List<SshDiscovery>? sources,
    Map<String, _SourceState>? sourceStates,
    Object? current = _unset,
    Map<String, DiscoveredSshHost>? selected,
    Set<String>? added,
    Set<String>? known,
    bool? selfSelected,
    bool? selfAdded,
    bool? adding,
  }) {
    return _SshDiscoveryState(
      sources: sources ?? this.sources,
      sourceStates: sourceStates ?? this.sourceStates,
      current: identical(current, _unset) ? this.current : current as String?,
      selected: selected ?? this.selected,
      added: added ?? this.added,
      known: known ?? this.known,
      selfSelected: selfSelected ?? this.selfSelected,
      selfAdded: selfAdded ?? this.selfAdded,
      adding: adding ?? this.adding,
    );
  }
}

final _sshDiscoveryProvider = NotifierProvider.autoDispose
    .family<
      _SshDiscoveryNotifier,
      _SshDiscoveryState,
      (Object, List<SshDiscovery>?)
    >(_SshDiscoveryNotifier.new);

final class _SshDiscoveryNotifier extends Notifier<_SshDiscoveryState> {
  _SshDiscoveryNotifier(this._arg);

  final (Object, List<SshDiscovery>?) _arg;

  @override
  _SshDiscoveryState build() {
    final given = _arg.$2;
    if (given == null) return const _SshDiscoveryState();
    return _SshDiscoveryState(
      sources: given,
      sourceStates: {for (final s in given) s.id: const _SourceState()},
      current: given.firstOrNull?.id,
    );
  }

  void setSources(List<SshDiscovery> sources) {
    state = state.copyWith(
      sources: sources,
      sourceStates: {for (final s in sources) s.id: const _SourceState()},
      current: sources.firstOrNull?.id,
    );
  }

  void _updateSource(String id, _SourceState Function(_SourceState) fn) {
    final next = Map<String, _SourceState>.of(state.sourceStates);
    next[id] = fn(next[id] ?? const _SourceState());
    state = state.copyWith(sourceStates: next);
  }

  void setCurrent(String id) {
    if (state.current == id) return;
    state = state.copyWith(current: id);
  }

  void setScope(String id, String? scope) {
    final st = state.stateOf(id);
    if (st.phase == _Phase.done || st.scope == scope) return;
    _updateSource(id, (s) => s.copyWith(scope: scope));
  }

  void setFile(String id, String path) {
    _updateSource(id, (s) => s.copyWith(file: path));
  }

  void setFilterText(String id, String text) {
    _updateSource(id, (s) => s.copyWith(filterText: text));
  }

  void markRunning(String id) {
    _updateSource(id, (s) => s.copyWith(phase: _Phase.running));
  }

  void markDone(
    String id, {
    required List<DiscoveredSshHost> hosts,
    required String? scope,
    required Map<String, DiscoveredSshHost> foundHosts,
  }) {
    final nextSources = Map<String, _SourceState>.of(state.sourceStates);
    final prev = nextSources[id] ?? const _SourceState();
    nextSources[id] = prev.copyWith(
      hosts: hosts,
      scope: scope ?? prev.scope,
      error: null,
      phase: _Phase.done,
    );
    final nextSelected = <String, DiscoveredSshHost>{};
    for (final entry in state.selected.entries) {
      if (!entry.key.startsWith('$id/')) {
        nextSelected[entry.key] = entry.value;
      } else if (foundHosts[entry.key] case final updated?) {
        nextSelected[entry.key] = updated;
      }
    }
    state = state.copyWith(sourceStates: nextSources, selected: nextSelected);
  }

  void markFailed(String id, SshDiscoveryException error) {
    _updateSource(id, (s) => s.copyWith(error: error, phase: _Phase.failed));
  }

  void markIdle(String id) {
    _updateSource(id, (s) => s.copyWith(phase: _Phase.idle));
  }

  void disconnectSource(String id) {
    final nextSources = Map<String, _SourceState>.of(state.sourceStates);
    final prev = nextSources[id] ?? const _SourceState();
    nextSources[id] = prev.copyWith(hosts: const [], phase: _Phase.idle);
    final nextSelected = Map<String, DiscoveredSshHost>.of(state.selected)
      ..removeWhere((key, _) => key.startsWith('$id/'));
    state = state.copyWith(sourceStates: nextSources, selected: nextSelected);
  }

  void toggleSelf() {
    state = state.copyWith(selfSelected: !state.selfSelected);
  }

  void toggleHost(String key, DiscoveredSshHost host) {
    final next = Map<String, DiscoveredSshHost>.of(state.selected);
    if (next.remove(key) == null) next[key] = host;
    state = state.copyWith(selected: next);
  }

  void toggleAllHosts(
    SshDiscovery source,
    List<DiscoveredSshHost> free, {
    required bool allSelected,
  }) {
    final next = Map<String, DiscoveredSshHost>.of(state.selected);
    for (final h in free) {
      final key = _SshDiscoveryViewState._keyOf(source, h);
      allSelected ? next.remove(key) : next[key] = h;
    }
    state = state.copyWith(selected: next);
  }

  void setAdding(bool value) {
    if (state.adding == value) return;
    state = state.copyWith(adding: value);
  }

  void clearSelfSelection({bool added = false}) {
    state = state.copyWith(
      selfSelected: false,
      selfAdded: added ? true : state.selfAdded,
    );
  }

  void markKnown(Iterable<String> keys) {
    final nextSelected = Map<String, DiscoveredSshHost>.of(state.selected);
    final nextKnown = Set<String>.of(state.known);
    for (final k in keys) {
      nextSelected.remove(k);
      nextKnown.add(k);
    }
    state = state.copyWith(selected: nextSelected, known: nextKnown);
  }

  void markAdded(Iterable<String> keys) {
    final nextSelected = Map<String, DiscoveredSshHost>.of(state.selected);
    final nextAdded = Set<String>.of(state.added);
    for (final k in keys) {
      nextSelected.remove(k);
      nextAdded.add(k);
    }
    state = state.copyWith(selected: nextSelected, added: nextAdded);
  }
}

/// The hosts every [SshDiscovery] in [sources] finds, one tab per source.
///
/// [SshDiscoveryView.batch] checks hosts off and adds them all as servers;
/// [SshDiscoveryView.pick] hands one back to fill in a form.
final class SshDiscoveryView extends ConsumerStatefulWidget {
  const SshDiscoveryView.batch({
    super.key,
    this.header = const [],
    this.columnWidth,
    this.thisDevice = true,
    this.sources,
    @visibleForTesting this.probe,
  }) : onPick = null;

  const SshDiscoveryView.pick({super.key, required this.onPick, this.sources})
    : probe = null,
      header = const [],
      columnWidth = null,
      thisDevice = false;

  /// Scrolls with the list, above it.
  final List<Widget> header;

  /// The content column the list and the add bar are centred in; null fills
  /// the width.
  final double? columnWidth;

  /// Offers the device running the app, above the sources.
  final bool thisDevice;

  final ValueChanged<DiscoveredSshHost>? onPick;

  /// [SshDiscovery.available] when null.
  final List<SshDiscovery>? sources;

  /// [probeHostKey] when null.
  final Future<HostKeyId?> Function(SshNode node, {String? prefer})? probe;

  bool get _picking => onPick != null;

  @override
  ConsumerState<SshDiscoveryView> createState() => _SshDiscoveryViewState();
}

final class _SshDiscoveryViewState extends ConsumerState<SshDiscoveryView> {
  late final _stateKey = (Object(), widget.sources);
  final _tokenCtrls = <String, TextEditingController>{};
  final _filterCtrls = <String, TextEditingController>{};

  static const _minPad = 17.0;
  static const _filterFrom = 7;
  static const _mono = TextStyle(fontFamily: 'monospace', fontSize: 14);

  _SshDiscoveryNotifier get _notifier =>
      ref.read(_sshDiscoveryProvider(_stateKey).notifier);

  _SshDiscoveryState get _ui => ref.read(_sshDiscoveryProvider(_stateKey));

  TextEditingController _tokenCtrl(String id) =>
      _tokenCtrls.putIfAbsent(id, TextEditingController.new);

  TextEditingController _filterCtrl(String id) =>
      _filterCtrls.putIfAbsent(id, TextEditingController.new);

  bool get _offersThisDevice =>
      widget.thisDevice && !widget._picking && LocalServer.isSupported;

  static String _keyOf(SshDiscovery source, DiscoveredSshHost h) =>
      '${source.id}/${h.key}';

  @override
  void initState() {
    super.initState();
    final given = widget.sources;
    if (given != null) {
      _bindSources(given);
    } else {
      availableSshDiscoveries().then((sources) {
        if (!mounted) return;
        _notifier.setSources(sources);
        _bindSources(sources);
      });
    }
  }

  @override
  void dispose() {
    for (final ctrl in _tokenCtrls.values) {
      ctrl.dispose();
    }
    for (final ctrl in _filterCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _bindSources(List<SshDiscovery> sources) {
    for (final s in sources) {
      s.scope().then(
        (scope) {
          if (mounted) _notifier.setScope(s.id, scope);
        },
        onError: (Object e, StackTrace t) {
          Loggers.app.warning('Discovery scope of ${s.id}', e, t);
        },
      );
    }
    final first = sources.firstOrNull;
    if (first != null && first.auto) {
      Future.microtask(() => _run(first));
    }
  }

  /// Makes [source] the current tab, and starts it when it runs on its own.
  void _show(SshDiscovery source) {
    _notifier.setCurrent(source.id);
    if (source.auto && _ui.stateOf(source.id).phase == _Phase.idle) {
      Future.microtask(() => _run(source));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_sshDiscoveryProvider(_stateKey));
    final servers = ref.watch(serversProvider).servers.values;
    final routeNodes = ref.watch(routeNodesProvider);
    final nodesById = {for (final n in routeNodes) n.id: n};
    final localExists =
        _offersThisDevice &&
        servers.any((s) => SpiRouteQuery.isLocalServer(s, nodesById: nodesById));
    final hideSelf = localExists && !ui.selfAdded;
    if (hideSelf && ui.selfSelected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ui.selfSelected) {
          _notifier.clearSelfSelection(added: false);
        }
      });
    }
    final selectedCount = hideSelf ? ui.selected.length : ui.selectedCount;
    return LayoutBuilder(
      builder: (context, cons) {
        final width = widget.columnWidth;
        final pad = width == null
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                horizontal: columnInset(cons.maxWidth, column: width),
              );
        final list = ListView(
          padding: pad.copyWith(bottom: width == null ? 0 : 26),
          children: [
            ...widget.header,
            ..._buildContent(context, ui, localExists: localExists),
          ],
        );
        if (widget._picking) return list;
        return Column(
          children: [
            Expanded(child: list),
            if (selectedCount > 0)
              _buildAddBar(context, pad, ui, selectedCount: selectedCount),
          ],
        );
      },
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    _SshDiscoveryState ui, {
    required bool localExists,
  }) {
    final source = ui.sources.firstWhereOrNull((s) => s.id == ui.current);
    return [
      if (_offersThisDevice && (!localExists || ui.selfAdded)) ...[
        _card(context, [_buildThisDevice(context, ui, exists: localExists)]),
        UIs.height13,
      ],
      if (ui.sources.length > 1) ...[_buildTabs(ui), UIs.height13],
      if (source != null) ..._buildSource(context, source, ui),
    ];
  }

  Widget _buildTabs(_SshDiscoveryState ui) {
    return SegmentedTabs<String>(
      expand: true,
      selected: ui.current!,
      onSelected: (id) => _show(ui.sources.firstWhere((s) => s.id == id)),
      segments: [
        for (final s in ui.sources)
          SegmentedTab(
            value: s.id,
            icon: s.icon,
            label: switch (ui.stateOf(s.id)) {
              final st when st.phase == _Phase.done =>
                '${s.label} ${st.hosts.length}',
              _ => s.label,
            },
          ),
      ],
    );
  }

  Widget _buildThisDevice(
    BuildContext context,
    _SshDiscoveryState ui, {
    required bool exists,
  }) {
    void toggle() => _notifier.toggleSelf();
    return ListTile(
      leading: const Icon(Icons.computer),
      title: Text(l10n.thisDevice),
      subtitle: Text(
        '${Platform.localHostname} · ${l10n.localServerNoSsh}',
        style: UIs.textGrey,
      ),
      trailing: _trailing(
        context,
        added: ui.selfAdded,
        exists: exists,
        selected: ui.selfSelected,
        adding: ui.adding,
        onChanged: toggle,
      ),
      onTap: ui.selfAdded || exists ? null : toggle,
    );
  }

  List<Widget> _buildSource(
    BuildContext context,
    SshDiscovery source,
    _SshDiscoveryState ui,
  ) {
    final st = ui.stateOf(source.id);
    return switch (st.phase) {
      _Phase.done => _buildResults(context, source, st, ui),
      _Phase.failed => [_buildError(context, source, st)],
      _ when source.credential != null => _buildCredential(context, source, st),
      _ => [
        _card(
          context,
          [
            ListTile(
              leading: Icon(source.icon),
              title: Text(source.label),
              subtitle: st.scope == null
                  ? null
                  : Text(st.scope!, style: UIs.textGrey),
              trailing: st.phase == _Phase.running
                  ? Text(l10n.discoveryScanning, style: UIs.text12Grey)
                  : FilledButton.tonal(
                      onPressed: () => _run(source),
                      child: Text(l10n.discoveryScan),
                    ),
            ),
          ],
          footer: st.phase == _Phase.running ? const _Progress() : null,
        ),
      ],
    };
  }

  List<Widget> _buildCredential(
    BuildContext context,
    SshDiscovery source,
    _SourceState st,
  ) {
    final credential = source.credential!;
    final running = st.phase == _Phase.running;
    return [
      _card(
        context,
        [
          Padding(
            padding: const EdgeInsets.fromLTRB(_minPad, 13, 13, 13),
            child: Row(
              children: [
                Expanded(
                  child: Input(
                    controller: _tokenCtrl(source.id),
                    label: credential.label,
                    obscureText: true,
                    enabled: !running,
                    autoCorrect: false,
                    suggestion: false,
                    noWrap: true,
                    onSubmitted: (_) => _run(source),
                  ),
                ),
                UIs.width13,
                FilledButton.tonal(
                  onPressed: running ? null : () => _run(source),
                  child: Text(
                    running ? l10n.discoveryScanning : l10n.connect,
                  ),
                ),
              ],
            ),
          ),
        ],
        footer: running ? const _Progress() : null,
      ),
      if (credential.hint case final hint?) _note(hint),
    ];
  }

  Widget _buildError(
    BuildContext context,
    SshDiscovery source,
    _SourceState st,
  ) {
    final err = st.error;
    return _card(context, [
      ListTile(
        leading: Icon(source.icon),
        title: Text(err?.message ?? libL10n.fail),
        subtitle: err?.tip == null
            ? null
            : Text(err!.tip!, style: UIs.textGrey),
        trailing: FilledButton.tonal(
          onPressed: () => err?.needsFile == true
              ? _pickFile(source)
              : _retry(source),
          child: Text(
            err?.needsFile == true ? l10n.discoveryChooseFile : libL10n.retry,
          ),
        ),
      ),
    ]);
  }

  List<Widget> _buildResults(
    BuildContext context,
    SshDiscovery source,
    _SourceState st,
    _SshDiscoveryState ui,
  ) {
    final servers = ref.watch(serversProvider).servers.values;
    bool exists(DiscoveredSshHost h) =>
        ui.known.contains(_keyOf(source, h)) || servers.any(h.isServer);
    final query = st.filterText.trim().toLowerCase();
    final shown = query.isEmpty
        ? st.hosts
        : st.hosts.where(
            (h) => [
              h.server.name,
              h.address,
              ?h.detail,
            ].any((e) => e.toLowerCase().contains(query)),
          ).toList();
    // What "select all" acts on: the rows on screen that can be checked.
    final free = [
      for (final h in shown)
        if (!ui.added.contains(_keyOf(source, h)) && !exists(h)) h,
    ];
    final allSelected =
        free.isNotEmpty &&
        free.every((h) => ui.selected.containsKey(_keyOf(source, h)));
    return [
      if (st.hosts.length >= _filterFrom)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
          child: SearchPill(
            controller: _filterCtrl(source.id),
            hint: l10n.discoveryFilter,
            onChanged: (v) => _notifier.setFilterText(source.id, v),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(_minPad, 0, 4, 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                [?st.scope, l10n.discoveryFound(st.hosts.length)].join(' · '),
                style: UIs.text12Grey,
              ),
            ),
            if (!widget._picking && free.isNotEmpty)
              Btn.text(
                onTap: () => _notifier.toggleAllHosts(
                  source,
                  free,
                  allSelected: allSelected,
                ),
                text: allSelected ? libL10n.clear : l10n.discoverySelectAll,
              ),
            if (source.credential != null)
              Btn.text(
                onTap: () => _disconnect(source),
                text: l10n.disconnect,
              )
            else
              Btn.text(
                onTap: () => _run(source),
                text: l10n.discoveryScanAgain,
              ),
          ],
        ),
      ),
      if (shown.isNotEmpty)
        _card(context, [
          for (final h in shown) _buildHost(context, source, h, exists(h), ui),
        ]),
    ];
  }

  Widget _buildHost(
    BuildContext context,
    SshDiscovery source,
    DiscoveredSshHost h,
    bool exists,
    _SshDiscoveryState ui,
  ) {
    final key = _keyOf(source, h);
    final user = h.server.user;
    final address = [
      if (!h.unnamed) '${user == 'root' ? '' : '$user@'}${h.host}',
      if (h.port != 22) '${h.port}',
    ].join(':');
    final subtitle = [
      if (address.isNotEmpty) address,
      ?h.detail,
    ].join(' · ');
    final added = ui.added.contains(key);
    void toggle() => _notifier.toggleHost(key, h);
    final offline = h.online == false;
    final online = switch (h.online) {
      null => null,
      final on => _OnlineState(on),
    };
    // Faded, the whole row: a state worth reading at a glance down a list.
    Widget dim(Widget child) =>
        offline ? Opacity(opacity: .5, child: child) : child;
    return ListTile(
      leading: dim(const Icon(Icons.dns_outlined)),
      title: dim(Text(h.server.name, style: h.unnamed ? _mono : null)),
      subtitle: subtitle.isEmpty
          ? null
          : dim(
              Text(
                subtitle,
                style: UIs.textGrey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?online,
          if (online != null) UIs.width7,
          if (widget._picking)
            const Icon(Icons.chevron_right)
          else
            _trailing(
              context,
              added: added,
              exists: exists,
              selected: ui.selected.containsKey(key),
              adding: ui.adding,
              onChanged: toggle,
            ),
        ],
      ),
      onTap: widget._picking
          ? () => widget.onPick!(h)
          : added || exists
          ? null
          : toggle,
    );
  }

  Widget _trailing(
    BuildContext context, {
    required bool added,
    required bool exists,
    required bool selected,
    required bool adding,
    required VoidCallback onChanged,
  }) {
    if (added) {
      return Text(
        l10n.discoveryAdded,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }
    if (exists) return Text(l10n.discoveryExists, style: UIs.text12Grey);
    return Checkbox(
      value: selected,
      onChanged: adding ? null : (_) => onChanged(),
    );
  }

  Widget _buildAddBar(
    BuildContext context,
    EdgeInsets pad,
    _SshDiscoveryState ui, {
    required int selectedCount,
  }) {
    final n = selectedCount;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Hairline.color(context))),
      ),
      child: Padding(
        padding: pad.add(const EdgeInsets.fromLTRB(4, 9, 4, 13)),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 13),
                child: Text(l10n.discoverySelected(n), style: UIs.textGrey),
              ),
            ),
            FilledButton(
              onPressed: ui.adding ? null : _addSelected,
              child: Text(l10n.discoveryAddN(n)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(_minPad, 5, _minPad, 0),
    child: Text(text, style: UIs.text12Grey),
  );

  /// Rows on one surface, a hairline between each two.
  static Widget _card(
    BuildContext context,
    List<Widget> rows, {
    Widget? footer,
  }) {
    final line = Divider(
      height: Hairline.thickness,
      thickness: Hairline.thickness,
      indent: _minPad,
      endIndent: _minPad,
      color: Hairline.color(context),
    );
    return CardX(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, row) in rows.indexed) ...[if (i > 0) line, row],
          ?footer,
        ],
      ),
    );
  }
}

/// A dot and a word: filled in the accent when online, hollow when not.
final class _OnlineState extends StatelessWidget {
  const _OnlineState(this.online);

  final bool online;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = online ? scheme.primary : scheme.outline;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: online ? color : null,
            border: online ? null : Border.all(color: color, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          online ? l10n.discoveryOnline : l10n.discoveryOffline,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: online ? FontWeight.w500 : null,
          ),
        ),
      ],
    );
  }
}

final class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) =>
      const LinearProgressIndicator(minHeight: 3);
}

/// Asks for one discovered host, in a dialog. Null when dismissed.
Future<DiscoveredSshHost?> pickDiscoveredHost(BuildContext context) {
  return context.showSheet<DiscoveredSshHost>(
    title: l10n.discoverSshServers,
    child: SizedBox(
      width: 400,
      height: 380,
      child: Builder(
        builder: (ctx) =>
            SshDiscoveryView.pick(onPick: (h) => ctx.popSheet(h)),
      ),
    ),
    actions: [Btn.cancel()],
  );
}

/// The batch view in a sheet, for [sources] alone when given.
Future<void> showSshDiscoverySheet(
  BuildContext context, {
  List<SshDiscovery>? sources,
}) {
  return showResizableSheet<void>(
    context,
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * ResizableSheet.restFactor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 0, 17, 9),
            child: Text(
              l10n.discoverSshServers,
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: SshDiscoveryView.batch(
                thisDevice: sources == null,
                sources: sources,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
