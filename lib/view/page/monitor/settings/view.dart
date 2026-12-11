import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show llmL10n;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_push.dart';
import 'package:server_box/data/model/server/monitor/monitor_settings.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/view/page/agent/permissions.dart';
import 'package:server_box/view/page/monitor/settings/api_tokens.dart';
import 'package:server_box/view/page/monitor/settings/lists.dart';
import 'package:server_box/view/page/monitor/settings/password.dart';
import 'package:server_box/view/page/monitor/settings/widgets.dart';

const _unset = Object();

final class _MonitorSettingsState {
  final bool agentMode;
  final bool mcp;
  final MonitorSettings? settings;
  final MonitorPushList? push;
  final bool idlePause;
  final bool? diskCountsNetwork;
  final bool retentionEnabled;
  final List<MonitorRule> rules;
  final List<String> cors;
  final List<MonitorPushEntry> pushes;
  final String? err;
  final bool refused;
  final bool saving;
  final bool settingsDirty;
  final bool pushDirty;

  const _MonitorSettingsState({
    this.agentMode = false,
    this.mcp = false,
    this.settings,
    this.push,
    this.idlePause = true,
    this.diskCountsNetwork,
    this.retentionEnabled = false,
    this.rules = const [],
    this.cors = const [],
    this.pushes = const [],
    this.err,
    this.refused = false,
    this.saving = false,
    this.settingsDirty = false,
    this.pushDirty = false,
  });

  _MonitorSettingsState copyWith({
    bool? agentMode,
    bool? mcp,
    Object? settings = _unset,
    Object? push = _unset,
    bool? idlePause,
    Object? diskCountsNetwork = _unset,
    bool? retentionEnabled,
    List<MonitorRule>? rules,
    List<String>? cors,
    List<MonitorPushEntry>? pushes,
    Object? err = _unset,
    bool? refused,
    bool? saving,
    bool? settingsDirty,
    bool? pushDirty,
  }) => _MonitorSettingsState(
    agentMode: agentMode ?? this.agentMode,
    mcp: mcp ?? this.mcp,
    settings: identical(settings, _unset)
        ? this.settings
        : settings as MonitorSettings?,
    push: identical(push, _unset) ? this.push : push as MonitorPushList?,
    idlePause: idlePause ?? this.idlePause,
    diskCountsNetwork: identical(diskCountsNetwork, _unset)
        ? this.diskCountsNetwork
        : diskCountsNetwork as bool?,
    retentionEnabled: retentionEnabled ?? this.retentionEnabled,
    rules: rules ?? this.rules,
    cors: cors ?? this.cors,
    pushes: pushes ?? this.pushes,
    err: identical(err, _unset) ? this.err : err as String?,
    refused: refused ?? this.refused,
    saving: saving ?? this.saving,
    settingsDirty: settingsDirty ?? this.settingsDirty,
    pushDirty: pushDirty ?? this.pushDirty,
  );
}

final _monitorSettingsProvider = NotifierProvider.autoDispose
    .family<_MonitorSettingsNotifier, _MonitorSettingsState, Object>(
      _MonitorSettingsNotifier.new,
    );

final class _MonitorSettingsNotifier extends Notifier<_MonitorSettingsState> {
  _MonitorSettingsNotifier(Object _);

  int _settingsEditSeq = 0;
  int _pushEditSeq = 0;

  int get settingsEditSeq => _settingsEditSeq;
  int get pushEditSeq => _pushEditSeq;

  @override
  _MonitorSettingsState build() => const _MonitorSettingsState();

  void startLoad() => state = state.copyWith(
    err: null,
    refused: false,
    settings: null,
  );

  void setCapabilities({required bool agentMode, required bool mcp}) =>
      state = state.copyWith(agentMode: agentMode, mcp: mcp);

  void setRefused() => state = state.copyWith(refused: true);

  void applyLoaded({
    required MonitorSettings settings,
    required MonitorPushList push,
  }) => state = state.copyWith(
    settings: settings,
    push: push,
    idlePause: settings.idlePauseEnabled,
    diskCountsNetwork: settings.diskCountsNetwork,
    retentionEnabled: settings.dataRetention != null,
    rules: [...settings.rules],
    cors: [...settings.corsAllowedOrigins],
    pushes: [...push.pushes],
    settingsDirty: false,
    pushDirty: false,
  );

  void setError(String err) => state = state.copyWith(err: err);

  void setSaving(bool saving) => state = state.copyWith(saving: saving);

  void markSettingsDirty() {
    _settingsEditSeq++;
    if (!state.settingsDirty) state = state.copyWith(settingsDirty: true);
  }

  void markPushDirty() {
    _pushEditSeq++;
    if (!state.pushDirty) state = state.copyWith(pushDirty: true);
  }

  void clearSettingsDirty({int? ifUnchangedSince}) {
    if (ifUnchangedSince != null && _settingsEditSeq != ifUnchangedSince) {
      return;
    }
    state = state.copyWith(settingsDirty: false);
  }

  void applySavedPush(MonitorPushList saved, {int? ifUnchangedSince}) {
    final unchanged =
        ifUnchangedSince == null || _pushEditSeq == ifUnchangedSince;
    state = state.copyWith(
      push: saved,
      pushes: unchanged ? [...saved.pushes] : state.pushes,
      pushDirty: !unchanged,
    );
  }

  void setIdlePause(bool value) {
    _settingsEditSeq++;
    state = state.copyWith(idlePause: value, settingsDirty: true);
  }

  void setDiskCountsNetwork(bool value) {
    _settingsEditSeq++;
    state = state.copyWith(diskCountsNetwork: value, settingsDirty: true);
  }

  void setRetentionEnabled(bool value) {
    _settingsEditSeq++;
    state = state.copyWith(retentionEnabled: value, settingsDirty: true);
  }

  void setRules(List<MonitorRule> rules) {
    _settingsEditSeq++;
    state = state.copyWith(rules: rules, settingsDirty: true);
  }

  void setPushes(List<MonitorPushEntry> pushes) {
    _pushEditSeq++;
    state = state.copyWith(pushes: pushes, pushDirty: true);
  }

  void setCors(List<String> cors) {
    _settingsEditSeq++;
    state = state.copyWith(cors: cors, settingsDirty: true);
  }
}

/// The bar's half of [MonitorSettingsView].
///
/// The view owns the form and the two requests; whoever hosts it owns the bar
/// the save button sits in — `MonitorSettingsPage`'s app bar when it was
/// opened from a server, and the tab's own bar when it is a column of one. So
/// what that button needs to know lives here and the view drives it, rather
/// than each host reaching into the view's state.
final class MonitorSettingsController extends ChangeNotifier {
  bool _ready = false;
  bool _saving = false;
  bool _dirty = false;
  Future<void> Function()? _save;

  /// Whether the agent has answered. Nothing can be saved before it has.
  bool get ready => _ready;
  bool get saving => _saving;

  /// Whether there are edits the agent has not been told about. Read by a host
  /// that has somewhere to navigate away to.
  bool get dirty => _dirty;

  Future<void> save() async => _save?.call();

  void _bind(Future<void> Function() save) => _save = save;

  void _set({bool? ready, bool? saving, bool? dirty}) {
    final changed =
        (ready != null && ready != _ready) ||
        (saving != null && saving != _saving) ||
        (dirty != null && dirty != _dirty);
    _ready = ready ?? _ready;
    _saving = saving ?? _saving;
    _dirty = dirty ?? _dirty;
    if (changed) notifyListeners();
  }
}

/// Editor for a `monitor` agent's own configuration.
///
/// The settings are the agent's `config.toml`, and that file is the only copy:
/// this reads it on open and writes it back on save. So it needs the agent to
/// be reachable, and says so when it is not, rather than collecting edits that
/// would have nowhere to go.
///
/// Two saves behind one button, because the agent has two endpoints. A
/// notification channel holds a credential the agent will not disclose, and
/// keeping that on its own request is what stops an edit to a collection
/// interval from being able to drop one. Each is sent only if it changed, and
/// a failure in one is reported without claiming the other did not happen.
///
/// A widget rather than a page, because one of its two hosts is a tab column:
/// choosing a different agent there rebuilds the column, and pushing a route
/// instead would stack one copy per choice. The page wrapper is
/// `MonitorSettingsPage`.
///
/// Leases a pooled [RouteMonitorLease] via [RouteDialService.acquireMonitor]
/// rather than borrowing `ServerNotifier`'s: what this edits is the agent's
/// own configuration across whatever Monitor routes [spi] defines.
final class MonitorSettingsView extends ConsumerStatefulWidget {
  final Spi spi;

  /// Driven by this view, read by whoever draws the bar. Optional, because a
  /// host with no bar of its own does not need one.
  final MonitorSettingsController? controller;

  /// This account's password was changed here. The app logs in with the one it
  /// stores, so the host saves [newPassword] on [credentialId] (or the server).
  final Future<void> Function(String newPassword, String? credentialId)?
  onOwnPasswordChanged;

  const MonitorSettingsView({
    super.key,
    required this.spi,
    this.controller,
    this.onOwnPasswordChanged,
  });

  @override
  ConsumerState<MonitorSettingsView> createState() =>
      _MonitorSettingsViewState();
}

final class _MonitorSettingsViewState
    extends ConsumerState<MonitorSettingsView> {
  final _stateKey = Object();
  late String _configDigest = RouteDialService.monitorConfigDigest(widget.spi);
  Set<String>? _allowedAgentNodeIds;
  late var _holder = _createHolder(widget.spi);

  RouteMonitorHolder _createHolder(Spi spi) => RouteMonitorHolder(
    (cancel) => RouteDialService.acquireMonitor(
      spi,
      allowedNodeIds: _allowedAgentNodeIds,
      cancel: cancel,
    ),
  );

  /// Bumped by every [_load]. An answer that comes back from an earlier one —
  /// after the server was edited under this view, which the tab's key does
  /// not catch because the server is the same — must not land in the form.
  var _loadGeneration = 0;
  var _applying = false;

  final _intervalCtrl = TextEditingController();
  final _extendedCtrl = TextEditingController();
  final _idleThresholdCtrl = TextEditingController();
  final _metricsDaysCtrl = TextEditingController();
  final _alertsDaysCtrl = TextEditingController();
  final _cleanupHoursCtrl = TextEditingController();
  final _maxDbSizeCtrl = TextEditingController();
  final _pushRateCtrl = TextEditingController();

  _MonitorSettingsNotifier get _notifier =>
      ref.read(_monitorSettingsProvider(_stateKey).notifier);

  void _syncController(_MonitorSettingsState s) {
    widget.controller?._set(
      ready: s.settings != null && s.err == null,
      saving: s.saving,
      dirty: s.settingsDirty || s.pushDirty,
    );
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._bind(_save);
    for (final ctrl in [
      _intervalCtrl,
      _extendedCtrl,
      _idleThresholdCtrl,
      _metricsDaysCtrl,
      _alertsDaysCtrl,
      _cleanupHoursCtrl,
      _maxDbSizeCtrl,
    ]) {
      ctrl.addListener(_markSettingsDirty);
    }
    _pushRateCtrl.addListener(_markPushDirty);
    // The controller outlives any one view — the tab keeps one per server — so
    // a fresh view has to say so, or the bar goes on showing the save button
    // and the dirty flag the previous one left behind.
    _syncController(const _MonitorSettingsState());
    Future.microtask(_load);
  }

  /// The same server can arrive with a different address, login or TLS
  /// setting — edited in the server editor while this view is alive behind
  /// another tab. The key the tab gives this widget is the server's id, so
  /// that case rebuilds nothing and the old session would go on being used.
  @override
  void didUpdateWidget(covariant MonitorSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextDigest = RouteDialService.monitorConfigDigest(widget.spi);
    if (widget.spi.id == oldWidget.spi.id && nextDigest == _configDigest) {
      return;
    }
    _configDigest = nextDigest;
    _allowedAgentNodeIds = null;
    final nextHolder = _createHolder(widget.spi);
    _holder.release();
    _holder = nextHolder;
    Future.microtask(_load);
  }

  @override
  void dispose() {
    for (final ctrl in [
      _intervalCtrl,
      _extendedCtrl,
      _idleThresholdCtrl,
      _metricsDaysCtrl,
      _alertsDaysCtrl,
      _cleanupHoursCtrl,
      _maxDbSizeCtrl,
      _pushRateCtrl,
    ]) {
      ctrl.dispose();
    }
    _holder.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_monitorSettingsProvider(_stateKey), (_, next) {
      _syncController(next);
    });
    final s = ref.watch(_monitorSettingsProvider(_stateKey));
    return _buildBody(s);
  }
}

// --- Widget build ---

extension on _MonitorSettingsViewState {
  Widget _buildBody(_MonitorSettingsState s) {
    final err = s.err;
    if (err != null) {
      return PageIssueView(title: libL10n.error, detail: err, onRetry: _load);
    }
    if (s.refused) return _buildRefused();

    final settings = s.settings;
    if (settings == null) return UIs.centerLoading;

    // The same grid the server editor lays its form out in, rather than a
    // full-width list. This is a form of the same kind and the same length, and
    // on a tablet or a desktop window one column of it spanning the whole
    // surface is a line of text nobody can follow from end to end.
    //
    // Each entry below is one group. A group rather than a field, because the
    // grid places its children across the columns in turn — field by field,
    // a section's heading and the boxes under it would land in different
    // columns.
    //
    // Each carries a heading, and the heading names the category rather than
    // the first row under it: a title that repeats the label below it is the
    // reason these were dropped once. It is also what makes the grid's own
    // spacing between two groups readable — without it, the extra four points
    // where one group ends is a gap belonging to nothing.
    return PageColumns(
      children: [
        _buildCollection(settings, s),
        _buildAlerts(settings, s),
        _buildRetention(s),
        _buildCors(s),
        if (s.agentMode) _buildAgent(),
        _buildAccess(s),
      ],
    );
  }

  /// How the agent's Agent tasks run commands, saved on its own page.
  Widget _buildAgent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(l10n.agentPermsGroup),
        ListTile(
          leading: const Icon(Icons.rule),
          title: Text(llmL10n.permTitle),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: () => AgentPermissions.route.go(
            context,
            MonitorPermissionsSource(widget.spi),
          ),
        ).cardx,
      ],
    );
  }

  /// The agent's one account.
  Widget _buildAccess(_MonitorSettingsState s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(l10n.monitorAccess),
        ListTile(
          leading: const Icon(Icons.password),
          title: Text(l10n.monitorChangePassword),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: _changeOwnPassword,
        ).cardx,
        if (s.mcp)
          ListTile(
            leading: const Icon(Icons.hub_outlined),
            title: Text(l10n.monitorMcpAccess),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () => MonitorApiTokensPage.route.go(
              context,
              MonitorApiTokensArgs(widget.spi),
            ),
          ).cardx,
      ],
    );
  }

  Widget _buildRefused() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 37),
          UIs.height13,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 27),
            child: Text(
              l10n.monitorNoRemoteAccess,
              style: UIs.textGrey,
              textAlign: TextAlign.center,
            ),
          ),
          UIs.height13,
          Btn.text(text: libL10n.retry, onTap: _load),
        ],
      ),
    );
  }

  Widget _buildCollection(MonitorSettings settings, _MonitorSettingsState s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(l10n.monitorCollection),
        Input(
          controller: _intervalCtrl,
          label: '${l10n.updateServerStatusInterval} (${libL10n.second})',
          icon: Icons.timer_outlined,
          type: TextInputType.number,
          suggestion: false,
        ),
        MonitorUi.effectNote(settings, 'interval_seconds'),
        Input(
          controller: _extendedCtrl,
          label: '${l10n.extendedInterval} (${libL10n.second})',
          hint: l10n.monitorAgentDefault,
          icon: Icons.more_time,
          type: TextInputType.number,
          suggestion: false,
        ),
        MonitorUi.effectNote(settings, 'extended_interval_secs'),
        ListTile(
          leading: const Icon(Icons.pause_circle_outline),
          title: TipText(l10n.idlePause, l10n.idlePauseTip),
          trailing: SwitchX(
            value: s.idlePause,
            onChanged: _notifier.setIdlePause,
          ),
        ).cardx,
        MonitorUi.effectNote(settings, 'idle_pause_enabled'),
        Input(
          controller: _idleThresholdCtrl,
          label: '${l10n.idlePauseThreshold} (${libL10n.second})',
          hint: l10n.monitorAgentDefault,
          icon: Icons.hourglass_empty,
          type: TextInputType.number,
          suggestion: false,
        ),
        // Its own field, not the switch's. Both are live today, so both draw
        // nothing and passing the wrong one here would look identical —
        // `live_fields` is the agent's answer and has changed before, and the
        // day it moves one of these two the mark has to land on the right box.
        MonitorUi.effectNote(settings, 'idle_pause_threshold_secs'),
        if (s.diskCountsNetwork case final counts?) ...[
          ListTile(
            leading: const Icon(Icons.lan_outlined),
            title: TipText(
              l10n.diskCountsNetwork,
              l10n.diskCountsNetworkAgentTip,
            ),
            trailing: SwitchX(
              value: counts,
              onChanged: _notifier.setDiskCountsNetwork,
            ),
          ).cardx,
          MonitorUi.effectNote(settings, 'disk_counts_network'),
        ],
      ],
    );
  }

  /// When to alert, and where the alert goes.
  ///
  /// One group because they are one decision split in two: a rule decides that
  /// something is wrong and a channel decides who hears about it, and either
  /// one alone does nothing. Each is a row that opens a page — laid out here
  /// the two lists were most of the form.
  Widget _buildAlerts(MonitorSettings settings, _MonitorSettingsState s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(l10n.monitorAlerts),
        MonitorUi.navTile(
          icon: MingCute.alert_line,
          title: l10n.monitoringRules,
          names: [for (final rule in s.rules) rule.name],
          onTap: () => MonitorRulesPage.route.go(
            context,
            MonitorRulesArgs(
              rules: s.rules,
              settings: settings,
              onChanged: _notifier.setRules,
            ),
          ),
        ),
        MonitorUi.navTile(
          icon: MingCute.notification_line,
          title: l10n.pushChannels,
          names: [for (final entry in s.pushes) entry.name],
          onTap: () => MonitorPushListPage.route.go(
            context,
            MonitorPushListArgs(
              pushes: s.pushes,
              push: s.push,
              rateCtrl: _pushRateCtrl,
              run: _holder.run,
              onChanged: _notifier.setPushes,
            ),
          ),
        ),
      ],
    );
  }

  /// Who may reach this agent from a browser.
  ///
  /// Its own group rather than a row among the alert lists: what it decides is
  /// which origins the agent answers, which is nothing to do with when it
  /// alerts. One row under a heading is what the server editor gives PVE and
  /// BMC too.
  Widget _buildCors(_MonitorSettingsState s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(libL10n.network),
        MonitorUi.navTile(
          icon: MingCute.web_line,
          title: l10n.corsOrigins,
          names: s.cors,
          onTap: () => MonitorCorsPage.route.go(
            context,
            MonitorCorsArgs(
              origins: s.cors,
              onChanged: _notifier.setCors,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRetention(_MonitorSettingsState s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CenterGreyTitle(libL10n.storage),
        ListTile(
          leading: const Icon(Icons.auto_delete_outlined),
          title: TipText(l10n.dataRetention, l10n.dataRetentionTip),
          trailing: SwitchX(
            value: s.retentionEnabled,
            onChanged: _notifier.setRetentionEnabled,
          ),
        ).cardx,
        if (s.retentionEnabled) ...[
          Input(
            controller: _metricsDaysCtrl,
            label: '${l10n.retentionMetrics} (${libL10n.day})',
            icon: Icons.show_chart,
            type: TextInputType.number,
            suggestion: false,
          ),
          Input(
            controller: _alertsDaysCtrl,
            label: '${l10n.retentionAlerts} (${libL10n.day})',
            icon: MingCute.alert_line,
            type: TextInputType.number,
            suggestion: false,
          ),
          Input(
            controller: _cleanupHoursCtrl,
            label: '${l10n.retentionCleanup} (${libL10n.hour})',
            icon: Icons.cleaning_services_outlined,
            type: TextInputType.number,
            suggestion: false,
          ),
          Input(
            controller: _maxDbSizeCtrl,
            label: '${l10n.retentionMaxDbSize} (MB)',
            icon: Icons.storage,
            type: TextInputType.number,
            suggestion: false,
          ),
        ],
      ],
    );
  }

}

// --- Actions ---

extension on _MonitorSettingsViewState {
  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    // Allow fresh agent selection on reload, then bind subsequent reads and
    // saves to the agent that populated the form (or its legacy fallback pair).
    if (_allowedAgentNodeIds != null) {
      _allowedAgentNodeIds = null;
      final nextHolder = _createHolder(widget.spi);
      _holder.release();
      _holder = nextHolder;
    }
    final holder = _holder;
    _notifier.startLoad();
    try {
      // First: over a refused connection every request below is a 403, which
      // would be shown as an error rather than as the reason.
      final lease = await holder.current();
      if (!mounted || generation != _loadGeneration) return;
      _allowedAgentNodeIds = SpiRouteQuery.equivalentMonitorAgentNodeIds(
        widget.spi,
        lease.destination.id,
      );
      final MonitorCapabilities caps =
          lease.connection.takeInitialCapabilities(
            maxAge: const Duration(seconds: 30),
          ) ??
          await holder.run((c) => c.capabilities());
      final access = caps.access;
      if (!mounted || generation != _loadGeneration) return;
      _notifier.setCapabilities(
        agentMode: caps.features.contains(MonitorFeature.agentMode),
        mcp: caps.features.contains(MonitorFeature.mcp),
      );
      if (!access.ok) {
        _notifier.setRefused();
        return;
      }
      // Sequential rather than concurrent: both go through the same session,
      // and a first request that has to log in is what the second one waits
      // for anyway.
      final settings = await holder.run((c) => c.settings());
      final push = await holder.run((c) => c.push());
      if (!mounted || generation != _loadGeneration) return;
      _applyControllers(settings, push);
      _notifier.applyLoaded(settings: settings, push: push);
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      _notifier.setError('$e');
    }
  }

  Future<void> _save() async {
    final s = ref.read(_monitorSettingsProvider(_stateKey));
    final settings = s.settings;
    if (settings == null) return;

    // Before either request: a rejected field must not leave the push half
    // saved and the settings half not, which is what validating inside the
    // first request would do.
    final retention = _retention(s.retentionEnabled);
    if (retention.invalid case final field?) {
      Toast.show('${libL10n.invalid}: $field');
      return;
    }

    _notifier.setSaving(true);

    final failures = <String>[];
    if (s.settingsDirty) {
      final settingsSeq = _notifier.settingsEditSeq;
      try {
        await _holder.run(
          (c) => c.saveSettings(_collectSettings(settings, s, retention.value)),
        );
        if (mounted) {
          _notifier.clearSettingsDirty(ifUnchangedSince: settingsSeq);
        }
      } catch (e) {
        failures.add('$e');
      }
    }
    if (s.pushDirty) {
      final pushSeq = _notifier.pushEditSeq;
      try {
        // Answers with the saved set read back: after a reorder the
        // `from_index` an editor needs next are the new positions, so what
        // comes back replaces what is on screen.
        final rate = _pushRateCtrl.text.trim();
        final saved = await _holder.run(
          (c) => c.savePush(
            // Blank is the agent's default of one a minute, expressed as null —
            // an empty string is not a rate it can read.
            MonitorPushList(
              pushes: s.pushes,
              pushRate: rate.isEmpty ? null : rate,
            ),
          ),
        );
        if (mounted) {
          _notifier.applySavedPush(saved, ifUnchangedSince: pushSeq);
        }
      } catch (e) {
        failures.add('$e');
      }
    }

    if (!mounted) return;
    _notifier.setSaving(false);
    if (failures.isEmpty) {
      Toast.show(libL10n.saved);
    } else {
      // Named one by one: a failure in one half says nothing about the other,
      // which may well have been written.
      await context.showSheet(
        title: libL10n.error,
        child: Text(failures.join('\n\n')),
        actions: Btnx.oks,
      );
    }
  }

}

// --- Utils ---

extension on _MonitorSettingsViewState {
  void _markSettingsDirty() {
    if (!_applying) _notifier.markSettingsDirty();
  }

  void _markPushDirty() {
    if (!_applying) _notifier.markPushDirty();
  }

  void _applyControllers(MonitorSettings settings, MonitorPushList push) {
    _applying = true;
    try {
      _intervalCtrl.text = '${settings.intervalSeconds}';
      _extendedCtrl.text = settings.extendedIntervalSecs?.toString() ?? '';
      _idleThresholdCtrl.text =
          settings.idlePauseThresholdSecs?.toString() ?? '';

      // Switched off, the boxes show the agent's own defaults, so switching it
      // on is a save away rather than four fields to fill in. Absent means no
      // cleanup runs at all, which is why this is a switch and not four blanks.
      final retention = settings.dataRetention ?? settings.dataRetentionDefaults;
      _metricsDaysCtrl.text = '${retention.metricsDays}';
      _alertsDaysCtrl.text = '${retention.alertsDays}';
      _cleanupHoursCtrl.text = '${retention.cleanupIntervalHours}';
      _maxDbSizeCtrl.text = '${retention.maxDbSizeMb}';

      _pushRateCtrl.text = push.pushRate ?? '';
    } finally {
      _applying = false;
    }
  }

  /// The retention fields, or the label of the first one the agent would
  /// refuse.
  ///
  /// No local fallbacks. A blank box used to become a hardcoded 30/90/24 — a
  /// second copy of the agent's defaults, which is what `dataRetentionDefaults`
  /// exists to avoid — and a blank size cap became 0, which is not a default
  /// but *no cap at all*. The bounds mirror `DataRetentionConfig::validate`;
  /// the agent checks them again, and would have, but never saw the blank.
  ({MonitorDataRetention? value, String? invalid}) _retention(
    bool retentionEnabled,
  ) {
    if (!retentionEnabled) return (value: null, invalid: null);

    final metrics = int.tryParse(_metricsDaysCtrl.text.trim());
    if (metrics == null || metrics < 1) {
      return (value: null, invalid: l10n.retentionMetrics);
    }
    final alerts = int.tryParse(_alertsDaysCtrl.text.trim());
    if (alerts == null || alerts < 1) {
      return (value: null, invalid: l10n.retentionAlerts);
    }
    final cleanup = int.tryParse(_cleanupHoursCtrl.text.trim());
    if (cleanup == null || cleanup < 1) {
      return (value: null, invalid: l10n.retentionCleanup);
    }
    // 0 is the one legitimate zero here: it turns the cap off.
    final maxDb = int.tryParse(_maxDbSizeCtrl.text.trim());
    if (maxDb == null || maxDb < 0) {
      return (value: null, invalid: l10n.retentionMaxDbSize);
    }

    return (
      value: MonitorDataRetention(
        metricsDays: metrics,
        alertsDays: alerts,
        cleanupIntervalHours: cleanup,
        maxDbSizeMb: maxDb,
      ),
      invalid: null,
    );
  }

  MonitorSettings _collectSettings(
    MonitorSettings loaded,
    _MonitorSettingsState s,
    MonitorDataRetention? retention,
  ) {
    return loaded.copyWith(
      intervalSeconds:
          int.tryParse(_intervalCtrl.text.trim()) ?? loaded.intervalSeconds,
      extendedIntervalSecs: () => int.tryParse(_extendedCtrl.text.trim()),
      idlePauseEnabled: s.idlePause,
      idlePauseThresholdSecs: () => int.tryParse(_idleThresholdCtrl.text.trim()),
      rules: s.rules,
      dataRetention: () => retention,
      corsAllowedOrigins: s.cors,
      diskCountsNetwork: s.diskCountsNetwork,
    );
  }
}

extension on _MonitorSettingsViewState {
  /// The agent's password: the current one, which the agent checks, and the
  /// new one — saved where the app keeps the server too, since that is what
  /// it logs in with.
  Future<void> _changeOwnPassword() async {
    final change = await askMonitorPasswordChange(context);
    if (change == null || !mounted) return;
    final next = change.next;
    final String? credentialId;
    try {
      final lease = await _holder.current();
      credentialId = lease.destination.credentialId;
      await _holder.run(
        (c) => c.changeOwnPassword(
          currentPassword: change.current,
          newPassword: next,
        ),
      );
    } catch (e) {
      Toast.show(monitorPasswordErrText(e));
      return;
    }
    var saved = true;
    try {
      await widget.onOwnPasswordChanged?.call(next, credentialId);
    } catch (e, s) {
      Loggers.app.warning('Saving the new Monitor password failed', e, s);
      saved = false;
    }
    if (!mounted) return;
    // The session this view holds logged in with the old password; invalidate
    // so the next request acquires a fresh lease with the saved credential.
    _holder.currentLease?.invalidate();
    // Not a success when the app still holds the old password: the agent has
    // the new one, and the next login from here would fail.
    if (saved) {
      Toast.success(libL10n.success);
    } else {
      Toast.show(l10n.monitorPasswordNotSaved);
    }
  }
}
