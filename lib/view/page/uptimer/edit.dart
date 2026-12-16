import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/uptimer/uptimer.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/provider/uptimer/client.dart';
import 'package:server_box/data/provider/uptimer/uptimer.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/uptimer/common.dart';
import 'package:server_box/view/page/uptimer/detail_sections.dart';
import 'package:server_box/view/page/uptimer/edit_http_section.dart';
import 'package:server_box/view/page/uptimer/edit_sections.dart';
import 'package:server_box/view/page/uptimer/edit_validator.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

/// Create / edit page for an Uptimer monitor, following [ServerEditPage]'s
/// single-column `GroupTitle` + `CardX` + `ExpandableTile` layout and AppBar
/// `Save` action.
final class UptimerEditPage extends ConsumerStatefulWidget {
  final UptimerEditArgs? args;

  const UptimerEditPage({super.key, this.args});

  static const route = AppRoute<UptimerEditResult?, UptimerEditArgs>(
    page: UptimerEditPage.new,
    path: '/uptimer/edit',
  );

  /// Validates a TCP monitor target (`host:port` or `[ipv6]:port`, port 1..65535).
  static bool isValidTcpTarget(String target) =>
      isValidUptimerTcpTarget(target);

  @override
  ConsumerState<UptimerEditPage> createState() => _UptimerEditPageState();
}

const _kProbeMaxRedirects = 5;
const _kProbeMaxBodyBytes = 64 * 1024;

void _probeRegexWorker((SendPort, String, String) args) {
  final (reply, pattern, text) = args;
  reply.send(RegExp(pattern).hasMatch(text));
}

const _unset = Object();

final class _UptimerEditKey {
  final _UptimerEditState initial;
  _UptimerEditKey(this.initial);
}

final class _UptimerEditState {
  final UptimerMonitorType type;
  final String groupName;
  final bool customInterval;
  final bool intervalTouched;
  final UptimerHttpMethod httpMethod;
  final bool followRedirects;
  final Map<String, String> headers;
  final UptimerKeywordMode keywordMode;
  final UptimerKeywordMode forbiddenKeywordMode;
  final UptimerUnknownWire unknown;
  final bool showOnStatusPage;
  final bool isActive;
  final bool initialIsActive;
  final bool initialWasPaused;
  final bool expandHttpReq;
  final bool expandHttpRule;
  final bool saving;
  final bool loadingConfig;
  final bool hydratedConfig;
  final Object? loadError;
  final bool probing;
  final ({bool ok, String label})? probeResult;
  final int validationTick;

  const _UptimerEditState({
    this.type = UptimerMonitorType.http,
    this.groupName = '',
    this.customInterval = false,
    this.intervalTouched = false,
    this.httpMethod = UptimerHttpMethod.get,
    this.followRedirects = true,
    this.headers = const {},
    this.keywordMode = UptimerKeywordMode.contains,
    this.forbiddenKeywordMode = UptimerKeywordMode.contains,
    this.unknown = const UptimerUnknownWire(),
    this.showOnStatusPage = false,
    this.isActive = true,
    this.initialIsActive = true,
    this.initialWasPaused = false,
    this.expandHttpReq = false,
    this.expandHttpRule = false,
    this.saving = false,
    this.loadingConfig = false,
    this.hydratedConfig = false,
    this.loadError,
    this.probing = false,
    this.probeResult,
    this.validationTick = 0,
  });

  _UptimerEditState copyWith({
    UptimerMonitorType? type,
    String? groupName,
    bool? customInterval,
    bool? intervalTouched,
    UptimerHttpMethod? httpMethod,
    bool? followRedirects,
    Map<String, String>? headers,
    UptimerKeywordMode? keywordMode,
    UptimerKeywordMode? forbiddenKeywordMode,
    UptimerUnknownWire? unknown,
    bool? showOnStatusPage,
    bool? isActive,
    bool? initialIsActive,
    bool? initialWasPaused,
    bool? expandHttpReq,
    bool? expandHttpRule,
    bool? saving,
    bool? loadingConfig,
    bool? hydratedConfig,
    Object? loadError = _unset,
    bool? probing,
    Object? probeResult = _unset,
    int? validationTick,
  }) => _UptimerEditState(
    type: type ?? this.type,
    groupName: groupName ?? this.groupName,
    customInterval: customInterval ?? this.customInterval,
    intervalTouched: intervalTouched ?? this.intervalTouched,
    httpMethod: httpMethod ?? this.httpMethod,
    followRedirects: followRedirects ?? this.followRedirects,
    headers: headers ?? this.headers,
    keywordMode: keywordMode ?? this.keywordMode,
    forbiddenKeywordMode: forbiddenKeywordMode ?? this.forbiddenKeywordMode,
    unknown: unknown ?? this.unknown,
    showOnStatusPage: showOnStatusPage ?? this.showOnStatusPage,
    isActive: isActive ?? this.isActive,
    initialIsActive: initialIsActive ?? this.initialIsActive,
    initialWasPaused: initialWasPaused ?? this.initialWasPaused,
    expandHttpReq: expandHttpReq ?? this.expandHttpReq,
    expandHttpRule: expandHttpRule ?? this.expandHttpRule,
    saving: saving ?? this.saving,
    loadingConfig: loadingConfig ?? this.loadingConfig,
    hydratedConfig: hydratedConfig ?? this.hydratedConfig,
    loadError: identical(loadError, _unset) ? this.loadError : loadError,
    probing: probing ?? this.probing,
    probeResult: identical(probeResult, _unset)
        ? this.probeResult
        : probeResult as ({bool ok, String label})?,
    validationTick: validationTick ?? this.validationTick,
  );
}

final _uptimerEditProvider = NotifierProvider.autoDispose
    .family<_UptimerEditNotifier, _UptimerEditState, _UptimerEditKey>(
      _UptimerEditNotifier.new,
    );

final class _UptimerEditNotifier extends Notifier<_UptimerEditState> {
  _UptimerEditNotifier(this._key);
  final _UptimerEditKey _key;

  @override
  _UptimerEditState build() => _key.initial;

  void startLoadingConfig() =>
      state = state.copyWith(loadingConfig: true, loadError: null);

  void applyLoadedConfig(_UptimerEditState next) => state = next;

  void setLoadError(Object error) =>
      state = state.copyWith(loadingConfig: false, loadError: error);

  void clearProbe() {
    if (state.probing || state.probeResult != null) {
      state = state.copyWith(probing: false, probeResult: null);
    }
  }

  void startProbe() => state = state.copyWith(probing: true, probeResult: null);

  void setProbeResult(({bool ok, String label}) result) =>
      state = state.copyWith(probeResult: result);

  void finishProbe() => state = state.copyWith(probing: false);

  void timeoutProbe(String label) => state = state.copyWith(
    probing: false,
    probeResult: (ok: false, label: label),
  );

  void applyQuotaMinInterval(bool customInterval) =>
      state = state.copyWith(customInterval: customInterval);

  void setGroupName(String groupName) =>
      state = state.copyWith(groupName: groupName);

  void setType(UptimerMonitorType type) =>
      state = state.copyWith(type: type, probing: false, probeResult: null);

  void selectPresetInterval() =>
      state = state.copyWith(customInterval: false, intervalTouched: true);

  void selectCustomInterval() =>
      state = state.copyWith(customInterval: true, intervalTouched: true);

  void notifyFieldsChanged() =>
      state = state.copyWith(validationTick: state.validationTick + 1);

  void setShowOnStatusPage(bool v) =>
      state = state.copyWith(showOnStatusPage: v);

  void toggleShowOnStatusPage() =>
      state = state.copyWith(showOnStatusPage: !state.showOnStatusPage);

  void setActive(bool v) => state = state.copyWith(isActive: v);

  void toggleActive() => state = state.copyWith(isActive: !state.isActive);

  void setExpandHttpReq(bool v) => state = state.copyWith(expandHttpReq: v);

  void setExpandHttpRule(bool v) => state = state.copyWith(expandHttpRule: v);

  void setHttpMethod(UptimerHttpMethod m) => state = state.copyWith(
    httpMethod: m,
    unknown: state.unknown.withoutHttpMethod(),
    probing: false,
    probeResult: null,
  );

  void setFollowRedirects(bool v) => state = state.copyWith(
    followRedirects: v,
    probing: false,
    probeResult: null,
  );

  void toggleFollowRedirects() => state = state.copyWith(
    followRedirects: !state.followRedirects,
    probing: false,
    probeResult: null,
  );

  void setHeaders(Map<String, String> headers) => state = state.copyWith(
    headers: headers,
    probing: false,
    probeResult: null,
  );

  void setKeywordMode(UptimerKeywordMode mode) => state = state.copyWith(
    keywordMode: mode,
    unknown: state.unknown.withoutKeywordMode(),
    probing: false,
    probeResult: null,
  );

  void setForbiddenKeywordMode(UptimerKeywordMode mode) =>
      state = state.copyWith(
        forbiddenKeywordMode: mode,
        unknown: state.unknown.withoutForbiddenKeywordMode(),
        probing: false,
        probeResult: null,
      );

  void setSaving(bool saving) => state = state.copyWith(saving: saving);

  void reconcileActiveBaseline(UptimerMonitorConfig persisted) =>
      state = state.copyWith(
        initialIsActive: persisted.isActive,
        initialWasPaused: persisted.status == UptimerMonitorStatus.paused,
      );
}

final class _UptimerEditPageState extends ConsumerState<UptimerEditPage> {
  final _ctrls = UptimerEditControllers();
  late final Listenable _summaryListenable;
  late final List<TextEditingController> _probeInputs;
  late final _UptimerEditKey _stateKey;

  bool _applyingConfig = false;
  int _probeGen = 0;
  Timer? _probeDeadline;
  Dio? _probeDio;
  CancelToken? _probeCancel;
  ConnectionTask<Socket>? _probeSocketTask;
  Isolate? _probeRegexIsolate;
  ReceivePort? _probeRegexPort;

  int? get _editingId => widget.args?.config?.id ?? widget.args?.card?.id;
  bool get _isEditing => _editingId != null;
  _UptimerEditState get _editState => ref.read(_uptimerEditProvider(_stateKey));
  _UptimerEditNotifier get _notifier =>
      ref.read(_uptimerEditProvider(_stateKey).notifier);

  bool _canSubmit(_UptimerEditState s) =>
      !s.saving && !s.loadingConfig && (!_isEditing || s.hydratedConfig);

  @override
  void initState() {
    super.initState();
    _summaryListenable = Listenable.merge([
      _ctrls.name,
      _ctrls.target,
      _ctrls.interval,
      _ctrls.grace,
      _ctrls.timeout,
      _ctrls.expectedStatus,
      _ctrls.forbiddenStatus,
      _ctrls.keyword,
      _ctrls.forbiddenKeyword,
    ]);
    _probeInputs = [
      _ctrls.target,
      _ctrls.timeout,
      _ctrls.body,
      _ctrls.expectedStatus,
      _ctrls.forbiddenStatus,
      _ctrls.keyword,
      _ctrls.forbiddenKeyword,
    ];
    final state = ref.read(uptimerProvider);
    final minInterval = state.quota?.minIntervalSec ?? 60;
    final card = widget.args?.card;
    final cfg =
        widget.args?.config ?? (card != null ? state.configs[card.id] : null);
    final _UptimerEditState initial;
    if (cfg != null) {
      initial = _buildConfigState(
        const _UptimerEditState(),
        cfg,
        minInterval: minInterval,
      );
    } else if (card != null) {
      _ctrls.name.text = card.name;
      _ctrls.displayUrl.text = card.displayUrl ?? '';
      final active = card.status != UptimerMonitorStatus.paused;
      // Start in loading state synchronously so frame 0 never flashes an
      // unhydrated form before `_loadInitial` runs.
      initial = _UptimerEditState(
        type: card.type,
        groupName: card.groupName ?? '',
        showOnStatusPage: card.isPublic,
        isActive: active,
        initialIsActive: active,
        initialWasPaused: card.status == UptimerMonitorStatus.paused,
        loadingConfig: true,
      );
    } else if (minInterval > 60) {
      _ctrls.interval.text = '$minInterval';
      initial = _UptimerEditState(
        customInterval: !kUptimerIntervalPresets.contains(minInterval),
      );
    } else {
      initial = const _UptimerEditState();
    }
    _stateKey = _UptimerEditKey(initial);
    for (final ctrl in _probeInputs) {
      ctrl.addListener(_onProbeInputChanged);
    }
    Future.microtask(_loadInitial);
  }

  Future<void> _loadInitial() async {
    if (!mounted) return;
    final notifier = ref.read(uptimerProvider.notifier);
    final s = _editState;
    if (_editingId case final id? when !s.hydratedConfig) {
      if (!s.loadingConfig || s.loadError != null) {
        _notifier.startLoadingConfig();
      }
      try {
        final cfg = await notifier.ensureConfig(id, rethrowOnError: true);
        if (!mounted) return;
        if (cfg != null) {
          final minInterval =
              ref.read(uptimerProvider).quota?.minIntervalSec ?? 60;
          final next = _buildConfigState(_editState, cfg, minInterval: minInterval);
          _notifier.applyLoadedConfig(next);
        } else {
          _notifier.setLoadError(StateError('Monitor #$id not found'));
        }
      } catch (e) {
        if (!mounted) return;
        _notifier.setLoadError(e);
      }
    } else {
      unawaited(notifier.loadConfigs());
    }
  }

  _UptimerEditState _buildConfigState(
    _UptimerEditState base,
    UptimerMonitorConfig cfg, {
    required int minInterval,
  }) {
    _applyingConfig = true;
    try {
      _ctrls.applyConfig(cfg);
      final httpMethod = UptimerHttpMethod.fromWire(cfg.httpMethod);
      final unknown = UptimerUnknownWire.of(cfg);
      final headers = cfg.httpHeaders == null
          ? const <String, String>{}
          : sanitizeUptimerHeaders(cfg.httpHeaders!);
      final initialIsActive = cfg.isActive;
      final initialWasPaused = cfg.status == UptimerMonitorStatus.paused;
      return base.copyWith(
        type: cfg.type,
        groupName: cfg.groupName ?? '',
        customInterval:
            cfg.intervalSec < minInterval ||
            !kUptimerIntervalPresets.contains(cfg.intervalSec),
        httpMethod: httpMethod,
        unknown: unknown,
        followRedirects: cfg.followRedirects,
        headers: headers,
        keywordMode: UptimerKeywordMode.fromWire(cfg.responseKeywordMode),
        forbiddenKeywordMode: UptimerKeywordMode.fromWire(
          cfg.responseForbiddenKeywordMode,
        ),
        showOnStatusPage: cfg.showOnStatusPage,
        initialIsActive: initialIsActive,
        initialWasPaused: initialWasPaused,
        isActive: initialIsActive && !initialWasPaused,
        expandHttpReq:
            httpMethod != UptimerHttpMethod.get ||
            unknown.httpMethod != null ||
            !cfg.followRedirects ||
            headers.isNotEmpty ||
            (cfg.httpBody != null && cfg.httpBody!.isNotEmpty),
        expandHttpRule:
            cfg.expectedStatus != null ||
            cfg.forbiddenStatus != null ||
            cfg.responseKeyword != null ||
            cfg.responseForbiddenKeyword != null,
        hydratedConfig: true,
        loadingConfig: false,
        loadError: null,
      );
    } finally {
      _applyingConfig = false;
    }
  }

  void _onProbeInputChanged() {
    if (_applyingConfig) return;
    final s = _editState;
    if (s.probing || s.probeResult != null) {
      _cancelProbe();
    }
  }

  void _abortActiveProbeResources() {
    _probeDeadline?.cancel();
    _probeDeadline = null;
    _probeCancel?.cancel();
    _probeCancel = null;
    _probeDio?.close(force: true);
    _probeDio = null;
    final task = _probeSocketTask;
    _probeSocketTask = null;
    if (task != null) {
      task.cancel();
      unawaited(task.socket.then((s) => s.destroy(), onError: (_) {}));
    }
    _probeRegexIsolate?.kill(priority: Isolate.immediate);
    _probeRegexIsolate = null;
    _probeRegexPort?.close();
    _probeRegexPort = null;
  }

  void _cancelProbe({bool updateState = true}) {
    _probeGen++;
    _abortActiveProbeResources();
    if (updateState && mounted) {
      _notifier.clearProbe();
    }
  }

  @override
  void dispose() {
    for (final ctrl in _probeInputs) {
      ctrl.removeListener(_onProbeInputChanged);
    }
    _cancelProbe(updateState: false);
    _ctrls.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(_uptimerEditProvider(_stateKey));
    ref.listen<int?>(uptimerProvider.select((s) => s.quota?.minIntervalSec), (
      _,
      nextMin,
    ) {
      if (nextMin == null || _isEditing || _editState.intervalTouched) return;
      final current = int.tryParse(_ctrls.interval.text.trim()) ?? 0;
      if (current < nextMin) {
        _ctrls.interval.text = '$nextMin';
        _notifier.applyQuotaMinInterval(
          !kUptimerIntervalPresets.contains(nextMin),
        );
      }
    });
    ref.listen(tagRegistryProvider(TagScope.server), (prev, next) {
      final groupName = _editState.groupName;
      if (groupName.isEmpty) return;
      final nextGroup = resolveSingleTagOnRegistryChange(
        groupName,
        prev,
        next,
      );
      if (nextGroup != groupName) {
        _notifier.setGroupName(nextGroup);
      }
    });
    final quota = ref.watch(uptimerProvider.select((s) => s.quota));
    final minInterval = quota?.minIntervalSec ?? 60;

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(
          _isEditing
              ? '${libL10n.edit} ${l10n.uptimer}'
              : '${libL10n.add} ${l10n.uptimer}',
        ),
        actions: [
          if (_isEditing)
            Btn.icon(
              text: libL10n.delete,
              onTap: (s.saving || s.loadingConfig) ? null : _onDelete,
              icon: Icon(
                Icons.delete,
                color: (s.saving || s.loadingConfig)
                    ? Theme.of(context).disabledColor
                    : null,
              ),
            ),
          _buildSaveBtn(s, minInterval),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: _buildBody(context, s, minInterval),
      ),
    );
  }

  /// Mirrors `ServerEditPage._buildSaveBtn`: a compact filled button in the
  /// AppBar instead of a FAB floating over the last row of the form.
  Widget _buildSaveBtn(_UptimerEditState s, int minInterval) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: FilledButton(
        onPressed: _canSubmit(s) ? () => _onSave(minInterval) : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          visualDensity: VisualDensity.compact,
        ),
        child: s.saving ? kUptimerCircularLoading : Text(libL10n.save),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    _UptimerEditState s,
    int minInterval,
  ) {
    if (s.loadingConfig ||
        (_isEditing && !s.hydratedConfig && s.loadError == null)) {
      return const Center(
        child: SizedLoading(
          28,
          padding: 2,
          builder: SizedLoading.circularBuilder,
        ),
      );
    }
    if (_isEditing && !s.hydratedConfig && s.loadError != null) {
      return UptimerEditLoadError(
        error: s.loadError!,
        onRetry: () => unawaited(_loadInitial()),
      );
    }

    final formColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Identity rows (matching ServerEditPage top: Name + TagTile)
        Input(
          autoFocus: !_isEditing,
          controller: _ctrls.name,
          label: libL10n.name,
          hint: 'API / Blog / Backup',
          icon: BoxIcons.bx_rename,
          autoCorrect: false,
          suggestion: false,
        ),
        ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: Text(l10n.uptimerGroup),
          subtitle: Text(
            s.groupName.isEmpty ? libL10n.none : s.groupName,
            style: UIs.textGrey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: () => unawaited(_pickGroup()),
        ).cardx,
        UptimerTargetSection(
          isEditing: _isEditing,
          saving: s.saving,
          type: s.type,
          targetCtrl: _ctrls.target,
          onTypeChanged: (t) {
            _cancelProbe(updateState: false);
            _notifier.setType(t);
          },
          onRotatePushUrl: _onRotatePushUrl,
        ),
        UptimerScheduleSection(
          type: s.type,
          minInterval: minInterval,
          customInterval: s.customInterval,
          intervalCtrl: _ctrls.interval,
          graceCtrl: _ctrls.grace,
          timeoutCtrl: _ctrls.timeout,
          onPresetSelected: (preset) {
            _ctrls.interval.text = '$preset';
            _notifier.selectPresetInterval();
          },
          onCustomSelected: _notifier.selectCustomInterval,
          onCustomIntervalChanged: _notifier.selectCustomInterval,
          onFieldChanged: _notifier.notifyFieldsChanged,
        ),
        UptimerBehaviourSection(
          isEditing: _isEditing,
          saving: s.saving,
          showOnStatusPage: s.showOnStatusPage,
          onShowOnStatusPageChanged: _notifier.setShowOnStatusPage,
          onToggleShowOnStatusPage: _notifier.toggleShowOnStatusPage,
          isActive: s.isActive,
          onActiveChanged: _notifier.setActive,
          onToggleActive: _notifier.toggleActive,
          displayUrlCtrl: _ctrls.displayUrl,
        ),
        if (s.type == UptimerMonitorType.http)
          UptimerHttpOptionalSection(
            hydratedConfig: s.hydratedConfig,
            expandHttpReq: s.expandHttpReq,
            expandHttpRule: s.expandHttpRule,
            onExpandHttpReqChanged: _notifier.setExpandHttpReq,
            onExpandHttpRuleChanged: _notifier.setExpandHttpRule,
            httpMethod: s.httpMethod,
            onHttpMethodChanged: (m) {
              _cancelProbe(updateState: false);
              _notifier.setHttpMethod(m);
            },
            followRedirects: s.followRedirects,
            onFollowRedirectsChanged: (v) {
              _cancelProbe(updateState: false);
              _notifier.setFollowRedirects(v);
            },
            onToggleFollowRedirects: () {
              _cancelProbe(updateState: false);
              _notifier.toggleFollowRedirects();
            },
            headers: s.headers,
            onEditHeaders: () => unawaited(_editHeaders()),
            bodyCtrl: _ctrls.body,
            expectedStatusCtrl: _ctrls.expectedStatus,
            forbiddenStatusCtrl: _ctrls.forbiddenStatus,
            keywordCtrl: _ctrls.keyword,
            keywordMode: s.keywordMode,
            onKeywordModeChanged: (v) {
              _cancelProbe(updateState: false);
              _notifier.setKeywordMode(v);
            },
            forbiddenKeywordCtrl: _ctrls.forbiddenKeyword,
            forbiddenKeywordMode: s.forbiddenKeywordMode,
            onForbiddenKeywordModeChanged: (v) {
              _cancelProbe(updateState: false);
              _notifier.setForbiddenKeywordMode(v);
            },
            onValidationChanged: _notifier.notifyFieldsChanged,
            unknown: s.unknown,
          ),
      ],
    );

    final summaryAside = _buildSummaryCard(context, s);

    return LayoutBuilder(
      builder: (context, cons) {
        final wide = cons.maxWidth >= 900;
        if (!wide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(13, 7, 13, 34),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    formColumn,
                    const SizedBox(height: 12),
                    summaryAside,
                  ],
                ),
              ),
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: formColumn),
                  const SizedBox(width: 20),
                  SizedBox(width: 320, child: summaryAside),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context, _UptimerEditState s) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: _summaryListenable,
      builder: (context, _) {
        final target = _ctrls.target.text.trim();
        final intervalSec = int.tryParse(_ctrls.interval.text.trim());
        final timeoutMs = int.tryParse(_ctrls.timeout.text.trim());
        final graceSec = int.tryParse(_ctrls.grace.text.trim());
        final expected = _ctrls.expectedStatus.text.trim();
        final forbidden = _ctrls.forbiddenStatus.text.trim();
        final keyword = _ctrls.keyword.text.trim();
        final forbiddenKeyword = _ctrls.forbiddenKeyword.text.trim();
        final method = s.unknown.httpMethod ?? s.httpMethod.wire;
        final keywordModeLabel = s.unknown.keywordMode ?? s.keywordMode.wire;
        final forbiddenKeywordModeLabel =
            s.unknown.forbiddenKeywordMode ?? s.forbiddenKeywordMode.wire;

        final stateLabel = s.isActive
            ? l10n.uptimerActive
            : l10n.uptimerStatusPaused;
        final specLines = <String>[
          switch (s.type) {
            UptimerMonitorType.http =>
              '$method ${target.isEmpty ? 'https://…' : target}',
            UptimerMonitorType.tcp =>
              'TCP ${target.isEmpty ? 'host:port' : target}',
            UptimerMonitorType.heartbeat => 'PUSH heartbeat',
          },
          if (s.type == UptimerMonitorType.http) ...[
            '${l10n.uptimerExpectedStatus}: ${expected.isEmpty ? '200-299' : expected}',
            if (forbidden.isNotEmpty)
              '${l10n.uptimerForbiddenStatus}: $forbidden',
            if (keyword.isNotEmpty) 'Keyword ($keywordModeLabel): "$keyword"',
            if (forbiddenKeyword.isNotEmpty)
              '${l10n.uptimerForbiddenKeyword} ($forbiddenKeywordModeLabel): "$forbiddenKeyword"',
          ],
          if (s.type == UptimerMonitorType.heartbeat)
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerGracePeriod}: ${graceSec != null && graceSec >= 0 ? formatDurationSec(graceSec) : '—'}'
                ' · $stateLabel'
          else
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerTimeout}: ${timeoutMs != null && timeoutMs > 0 ? formatLatencyMs(timeoutMs) : '—'}'
                ' · $stateLabel',
        ];

        final canProbe =
            !s.probing &&
            s.type != UptimerMonitorType.heartbeat &&
            target.isNotEmpty;

        return CardX(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      uptimerTypeIcon(s.type),
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.type.shortLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.isActive
                            ? StatePalette.running
                            : scheme.outlineVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Hairline.color(context),
                      width: Hairline.thickness,
                    ),
                  ),
                  child: SelectableText(
                    specLines.join('\n'),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      height: 1.55,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                if (s.showOnStatusPage || s.groupName.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (s.groupName.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: scheme.primaryContainer,
                          ),
                          child: Text(
                            s.groupName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      if (s.showOnStatusPage)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: scheme.surfaceContainerHigh,
                          ),
                          child: Text(
                            l10n.uptimerPublic,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (s.type != UptimerMonitorType.heartbeat) ...[
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: canProbe ? _runProbe : null,
                    icon: s.probing
                        ? const SizedLoading(
                            14,
                            padding: 0,
                            builder: SizedLoading.circularBuilder,
                          )
                        : const Icon(Icons.bolt, size: 17),
                    label: Text(l10n.uptimerTest),
                  ),
                  if (s.probeResult case final res?) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: (res.ok
                                ? StatePalette.running
                                : StatePalette.failed)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        res.label,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: res.ok
                              ? StatePalette.running
                              : StatePalette.failed,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _runProbe() async {
    final s = _editState;
    final target = _ctrls.target.text.trim();
    if (target.isEmpty || s.probing) return;

    _cancelProbe(updateState: false);
    final gen = _probeGen;
    final cancel = CancelToken();
    _probeCancel = cancel;
    final timeoutMs = (int.tryParse(_ctrls.timeout.text.trim()) ?? 10000).clamp(
      1000,
      15000,
    );
    final timeout = Duration(milliseconds: timeoutMs);
    final deadlineAt = DateTime.now().add(timeout);
    var timedOut = false;

    _notifier.startProbe();

    _probeDeadline = Timer(timeout, () {
      if (gen != _probeGen) return;
      timedOut = true;
      _abortActiveProbeResources();
      if (mounted) {
        _notifier.timeoutProbe('Timeout (${formatLatencyMs(timeoutMs)})');
      }
    });

    final sw = Stopwatch()..start();
    try {
      if (s.type == UptimerMonitorType.http) {
        final uri = Uri.tryParse(target);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          if (mounted && gen == _probeGen && !timedOut) {
            _notifier.setProbeResult((ok: false, label: libL10n.invalid));
          }
          return;
        }

        final List<UptimerStatusRule>? expectedRules;
        final List<UptimerStatusRule>? forbiddenRules;
        final rawKeyword = _ctrls.keyword.text;
        final rawForbiddenKeyword = _ctrls.forbiddenKeyword.text;
        final hasKeyword = rawKeyword.trim().isNotEmpty;
        final hasForbiddenKeyword = rawForbiddenKeyword.trim().isNotEmpty;
        final keywordIsRegex =
            hasKeyword && s.keywordMode == UptimerKeywordMode.regex;
        final forbiddenKeywordIsRegex =
            hasForbiddenKeyword &&
            s.forbiddenKeywordMode == UptimerKeywordMode.regex;
        try {
          expectedRules = UptimerStatusRule.parseInput(
            _ctrls.expectedStatus.text,
          );
          forbiddenRules = UptimerStatusRule.parseInput(
            _ctrls.forbiddenStatus.text,
          );
          if (keywordIsRegex) RegExp(rawKeyword);
          if (forbiddenKeywordIsRegex) RegExp(rawForbiddenKeyword);
        } on FormatException catch (e) {
          if (mounted && gen == _probeGen && !timedOut) {
            _notifier.setProbeResult((ok: false, label: e.message));
          }
          return;
        }

        final res = await _runHttpProbe(
          s: s,
          gen: gen,
          uri: uri,
          cancel: cancel,
          deadlineAt: deadlineAt,
          isExpired: () => timedOut || gen != _probeGen,
          expectedRules: expectedRules,
          forbiddenRules: forbiddenRules,
          hasKeyword: hasKeyword,
          rawKeyword: rawKeyword,
          keywordIsRegex: keywordIsRegex,
          hasForbiddenKeyword: hasForbiddenKeyword,
          rawForbiddenKeyword: rawForbiddenKeyword,
          forbiddenKeywordIsRegex: forbiddenKeywordIsRegex,
          sw: sw,
        );
        if (mounted && gen == _probeGen && !timedOut) {
          _notifier.setProbeResult(res);
        }
      } else if (s.type == UptimerMonitorType.tcp) {
        if (!isValidUptimerTcpTarget(target)) {
          if (mounted && gen == _probeGen && !timedOut) {
            _notifier.setProbeResult((ok: false, label: libL10n.invalid));
          }
          return;
        }
        final String host;
        final int port;
        if (target.startsWith('[')) {
          final close = target.indexOf(']:');
          host = target.substring(1, close);
          port = int.parse(target.substring(close + 2));
        } else {
          final colon = target.lastIndexOf(':');
          host = target.substring(0, colon);
          port = int.parse(target.substring(colon + 1));
        }
        final task = await Socket.startConnect(host, port);
        if (!mounted || gen != _probeGen || timedOut) {
          task.cancel();
          unawaited(task.socket.then((s) => s.destroy(), onError: (_) {}));
          return;
        }
        _probeSocketTask = task;
        final socket = await task.socket;
        sw.stop();
        socket.destroy();
        if (mounted && gen == _probeGen && !timedOut) {
          _notifier.setProbeResult((
            ok: true,
            label: 'TCP OK · ${formatLatencyMs(sw.elapsedMilliseconds)}',
          ));
        }
      }
    } catch (e) {
      if (mounted && gen == _probeGen && !timedOut && !cancel.isCancelled) {
        _notifier.setProbeResult((
          ok: false,
          label: _probeErrorMessage(e, timeoutMs),
        ));
      }
    } finally {
      if (gen == _probeGen) {
        _abortActiveProbeResources();
        if (mounted && !timedOut) _notifier.finishProbe();
      }
    }
  }

  Future<({bool ok, String label})> _runHttpProbe({
    required _UptimerEditState s,
    required int gen,
    required Uri uri,
    required CancelToken cancel,
    required DateTime deadlineAt,
    required bool Function() isExpired,
    required List<UptimerStatusRule>? expectedRules,
    required List<UptimerStatusRule>? forbiddenRules,
    required bool hasKeyword,
    required String rawKeyword,
    required bool keywordIsRegex,
    required bool hasForbiddenKeyword,
    required String rawForbiddenKeyword,
    required bool forbiddenKeywordIsRegex,
    required Stopwatch sw,
  }) async {
    Duration remaining() {
      final left = deadlineAt.difference(DateTime.now());
      if (left <= Duration.zero || isExpired()) {
        throw TimeoutException('Probe timed out');
      }
      return left;
    }

    final initialRemaining = remaining();
    final dio = Dio(
      BaseOptions(
        connectTimeout: initialRemaining,
        receiveTimeout: initialRemaining,
        sendTimeout: initialRemaining,
        followRedirects: false,
        validateStatus: (_) => true,
        responseType: ResponseType.stream,
      ),
    );
    _probeDio = dio;
    try {
      var currentUri = uri;
      var currentMethod = s.unknown.httpMethod ?? s.httpMethod.wire;
      final currentHeaders = Map<String, String>.from(
        sanitizeUptimerHeaders(s.headers),
      );
      Object? currentData =
          (s.httpMethod.hasBody || s.unknown.httpMethod != null) &&
              _ctrls.body.text.isNotEmpty
          ? _ctrls.body.text
          : null;

      for (var hop = 0; ; hop++) {
        final hopTimeout = remaining();
        dio.options
          ..connectTimeout = hopTimeout
          ..sendTimeout = hopTimeout
          ..receiveTimeout = hopTimeout;
        final resp = await dio.requestUri<ResponseBody>(
          currentUri,
          cancelToken: cancel,
          data: currentData,
          options: Options(
            method: currentMethod,
            headers: currentHeaders,
            responseType: ResponseType.stream,
          ),
        );
        if (isExpired()) throw TimeoutException('Probe timed out');

        final code = resp.statusCode ?? 0;
        final location = resp.headers.value(HttpHeaders.locationHeader);
        final isRedirect =
            s.followRedirects &&
            location != null &&
            location.isNotEmpty &&
            (code == 301 ||
                code == 302 ||
                code == 303 ||
                code == 307 ||
                code == 308);
        if (isRedirect) {
          await _discardBody(resp.data);
          if (hop >= _kProbeMaxRedirects) {
            return (ok: false, label: 'Too many redirects');
          }
          final nextUri = currentUri.resolve(location);
          if ((nextUri.scheme != 'http' && nextUri.scheme != 'https') ||
              nextUri.host.isEmpty) {
            return (ok: false, label: 'Invalid redirect target');
          }
          final crossOrigin =
              nextUri.scheme != currentUri.scheme ||
              nextUri.host.toLowerCase() != currentUri.host.toLowerCase() ||
              nextUri.port != currentUri.port;
          final downgrade =
              currentUri.scheme == 'https' && nextUri.scheme == 'http';
          if (crossOrigin || downgrade) {
            if (currentHeaders.isNotEmpty || currentData != null) {
              return (
                ok: false,
                label: 'Cross-origin redirect blocked',
              );
            }
          }
          if (code == 303 ||
              ((code == 301 || code == 302) &&
                  currentMethod.toUpperCase() == 'POST')) {
            currentMethod = 'GET';
            currentData = null;
            currentHeaders.removeWhere((k, _) {
              final lower = k.toLowerCase();
              return lower == 'content-type' || lower == 'content-length';
            });
          }
          currentUri = nextUri;
          continue;
        }

        final needBody = hasKeyword || hasForbiddenKeyword;
        final ({String text, bool truncated}) bodyRead;
        if (needBody) {
          bodyRead = await _readBoundedBody(resp.data, _kProbeMaxBodyBytes);
        } else {
          await _discardBody(resp.data);
          bodyRead = (text: '', truncated: false);
        }
        sw.stop();
        if (isExpired()) throw TimeoutException('Probe timed out');

        final latency = formatLatencyMs(sw.elapsedMilliseconds);
        final status = '$code ${resp.statusMessage ?? ''}'.trim();
        final statusAllowed = expectedRules != null
            ? expectedRules.any((r) => code >= r.from && code <= r.to)
            : (code >= 200 && code < 300);
        if (!statusAllowed) {
          return (ok: false, label: '$status · $latency');
        }
        if (forbiddenRules != null &&
            forbiddenRules.any((r) => code >= r.from && code <= r.to)) {
          return (ok: false, label: '$status (forbidden) · $latency');
        }
        final unverified = (
          ok: false,
          label: '$status (truncated >64 KB, unverified) · $latency',
        );
        // A plain keyword found in a prefix is in the body; a regex takes the
        // prefix's end for the body's (`READY$`), so it decides nothing there.
        if (hasForbiddenKeyword) {
          if (forbiddenKeywordIsRegex && bodyRead.truncated) return unverified;
          final matched = forbiddenKeywordIsRegex
              ? await _evalRegexOffUi(
                  rawForbiddenKeyword,
                  bodyRead.text,
                  gen: gen,
                )
              : bodyRead.text.contains(rawForbiddenKeyword);
          if (matched) {
            return (ok: false, label: '$status (forbidden keyword) · $latency');
          }
        }
        if (hasKeyword) {
          if (keywordIsRegex && bodyRead.truncated) return unverified;
          final matched = keywordIsRegex
              ? await _evalRegexOffUi(rawKeyword, bodyRead.text, gen: gen)
              : bodyRead.text.contains(rawKeyword);
          if (!matched) {
            return bodyRead.truncated
                ? unverified
                : (ok: false, label: '$status (keyword mismatch) · $latency');
          }
        }
        if (hasForbiddenKeyword && bodyRead.truncated) return unverified;
        return (ok: true, label: '$status · $latency');
      }
    } finally {
      if (identical(_probeDio, dio)) _probeDio = null;
      dio.close(force: true);
    }
  }

  Future<bool> _evalRegexOffUi(
    String pattern,
    String text, {
    required int gen,
  }) async {
    final port = ReceivePort();
    _probeRegexPort = port;
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn(
        _probeRegexWorker,
        (port.sendPort, pattern, text),
        onError: port.sendPort,
        onExit: port.sendPort,
      );
      if (gen != _probeGen) {
        isolate.kill(priority: Isolate.immediate);
        throw TimeoutException('Probe cancelled');
      }
      _probeRegexIsolate = isolate;
      final result = await port.first;
      if (result is bool) return result;
      throw TimeoutException('Regex evaluation aborted');
    } finally {
      if (identical(_probeRegexIsolate, isolate)) _probeRegexIsolate = null;
      isolate?.kill(priority: Isolate.immediate);
      if (identical(_probeRegexPort, port)) _probeRegexPort = null;
      port.close();
    }
  }

  Future<void> _discardBody(ResponseBody? body) async {
    if (body == null) return;
    final sub = body.stream.listen((_) {}, onError: (_) {});
    await sub.cancel();
  }

  Future<({String text, bool truncated})> _readBoundedBody(
    ResponseBody? body,
    int maxBytes,
  ) async {
    if (body == null) return (text: '', truncated: false);
    final builder = BytesBuilder(copy: false);
    final done = Completer<({String text, bool truncated})>();
    late final StreamSubscription<Uint8List> sub;
    sub = body.stream.listen(
      (chunk) {
        if (done.isCompleted) return;
        final remaining = maxBytes - builder.length;
        if (remaining <= 0) {
          if (chunk.isNotEmpty) {
            done.complete((
              text: utf8.decode(builder.takeBytes(), allowMalformed: true),
              truncated: true,
            ));
            unawaited(sub.cancel());
          }
          return;
        }
        if (chunk.length <= remaining) {
          builder.add(chunk);
        } else {
          builder.add(Uint8List.sublistView(chunk, 0, remaining));
          done.complete((
            text: utf8.decode(builder.takeBytes(), allowMalformed: true),
            truncated: true,
          ));
          unawaited(sub.cancel());
        }
      },
      onDone: () {
        if (!done.isCompleted) {
          done.complete((
            text: utf8.decode(builder.takeBytes(), allowMalformed: true),
            truncated: false,
          ));
        }
      },
      onError: (Object e, StackTrace s) {
        if (!done.isCompleted) done.completeError(e, s);
      },
      cancelOnError: true,
    );
    return done.future;
  }

  String _probeErrorMessage(Object error, int timeoutMs) {
    if (error is TimeoutException) {
      return 'Timeout (${formatLatencyMs(timeoutMs)})';
    }
    if (error is DioException) {
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          'Timeout (${formatLatencyMs(timeoutMs)})',
        DioExceptionType.badCertificate => 'TLS certificate error',
        DioExceptionType.connectionError => 'Connection failed',
        DioExceptionType.cancel => libL10n.cancel,
        _ => libL10n.fail,
      };
    }
    if (error is SocketException) {
      final osMsg = error.osError?.message.trim();
      return (osMsg != null && osMsg.isNotEmpty) ? osMsg : 'Connection failed';
    }
    if (error is FormatException) return error.message;
    return libL10n.fail;
  }

  Future<void> _pickGroup() async {
    final result = await showManagedTagSinglePicker(
      context,
      scope: TagScope.server,
      title: l10n.uptimerGroup,
      current: _editState.groupName,
      allowClear: true,
    );
    if (result != null && mounted) {
      _notifier.setGroupName(result);
    }
  }

  Future<void> _editHeaders() async {
    final res = await KvEditor.route.go(
      context,
      KvEditorArgs(data: Map<String, String>.from(_editState.headers)),
    );
    if (res == null || !mounted) return;
    _cancelProbe(updateState: false);
    _notifier.setHeaders(sanitizeUptimerHeaders(res));
  }

  Future<void> _showPushUrl(String name, String? token) async {
    if (token == null) return;
    final api = ref.read(uptimerApiProvider);
    await showUptimerPushUrlSheet(context, name: name, url: api.pushUrl(token));
  }

  Future<void> _onRotatePushUrl() async {
    final id = _editingId;
    final s = _editState;
    if (id == null || s.saving || s.loadingConfig) return;
    final name = _ctrls.name.text.trim();
    final confirmed = await context.showSheet<bool>(
      title: l10n.uptimerRotatePushUrl,
      child: Text(l10n.uptimerRotatePushUrlConfirm(name)),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted || _editState.saving) return;

    _notifier.setSaving(true);
    try {
      final mutation = await ref
          .read(uptimerProvider.notifier)
          .rotatePushToken(id);
      if (!mounted) return;
      _notifier.setSaving(false);
      await _showPushUrl(name, mutation.pushToken);
    } catch (e) {
      if (mounted) Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _editState.saving) _notifier.setSaving(false);
    }
  }

  Future<void> _onSave(int minInterval) async {
    final s = _editState;
    if (!_canSubmit(s)) return;
    final submittedActive = s.isActive;
    final result = validateAndBuildUptimerPayload(
      isEditing: _isEditing,
      type: s.type,
      ctrls: _ctrls,
      rawGroupName: s.groupName,
      minInterval: minInterval,
      showOnStatusPage: s.showOnStatusPage,
      submittedActive: submittedActive,
      initialIsActive: s.initialIsActive,
      initialWasPaused: s.initialWasPaused,
      httpMethod: s.httpMethod,
      followRedirects: s.followRedirects,
      rawHeaders: s.headers,
      keywordMode: s.keywordMode,
      forbiddenKeywordMode: s.forbiddenKeywordMode,
      unknown: s.unknown,
    );
    if (result case UptimerPayloadInvalid(:final message)) {
      Toast.show(message);
      return;
    }

    final preRegistry = ref.read(tagRegistryProvider(TagScope.server));
    final preGroup = s.groupName;
    final tagRegistryNotifier = ref.read(
      tagRegistryProvider(TagScope.server).notifier,
    );

    _notifier.setSaving(true);
    try {
      await tagRegistryNotifier.runSerialized(() async {
        if (!mounted) return;
        final cur = _editState;
        final liveRegistry = ref.read(tagRegistryProvider(TagScope.server));
        final effectiveGroup = cur.groupName != preGroup
            ? cur.groupName
            : resolveSingleTagOnRegistryChange(
                preGroup,
                preRegistry,
                liveRegistry,
              );
        if (effectiveGroup != cur.groupName) {
          _notifier.setGroupName(effectiveGroup);
        }
        final rebuilt = effectiveGroup == preGroup
            ? result
            : validateAndBuildUptimerPayload(
                isEditing: _isEditing,
                type: cur.type,
                ctrls: _ctrls,
                rawGroupName: effectiveGroup,
                minInterval: minInterval,
                showOnStatusPage: cur.showOnStatusPage,
                submittedActive: submittedActive,
                initialIsActive: cur.initialIsActive,
                initialWasPaused: cur.initialWasPaused,
                httpMethod: cur.httpMethod,
                followRedirects: cur.followRedirects,
                rawHeaders: cur.headers,
                keywordMode: cur.keywordMode,
                forbiddenKeywordMode: cur.forbiddenKeywordMode,
                unknown: cur.unknown,
              );
        final activePayload = switch (rebuilt) {
          UptimerPayloadInvalid(:final message) => () {
            Toast.show(message);
            return null;
          }(),
          UptimerPayloadOk(:final payload) => payload,
        };
        if (activePayload == null) return;
        final committedGroup = (activePayload['group_name'] as String?) ?? '';
        final notifier = ref.read(uptimerProvider.notifier);
        if (_editingId case final id?) {
          final updated = await notifier.updateMonitor(id, activePayload);
          if (!mounted) return;
          _notifier.reconcileActiveBaseline(updated);
          if (submittedActive && _editState.initialWasPaused) {
            final resumed = await notifier.resumeMonitor(id);
            if (!mounted) return;
            _notifier.reconcileActiveBaseline(resumed);
          } else if (!submittedActive && !_editState.initialWasPaused) {
            final paused = await notifier.pauseMonitor(id);
            if (!mounted) return;
            _notifier.reconcileActiveBaseline(paused);
          }
          if (!mounted) return;
          if (committedGroup.isNotEmpty) {
            tagRegistryNotifier.ensureRegistered([committedGroup]);
          }
          Navigator.of(context).pop(UptimerEditResult.saved);
        } else {
          final mutation = await notifier.createMonitor(activePayload);
          if (!mounted) return;
          if (committedGroup.isNotEmpty) {
            tagRegistryNotifier.ensureRegistered([committedGroup]);
          }
          _notifier.setSaving(false);
          await _showPushUrl(mutation.monitor.name, mutation.pushToken);
          if (mounted) Navigator.of(context).pop(UptimerEditResult.saved);
        }
      });
    } catch (e) {
      if (!mounted) return;
      if (_editingId case final id?) {
        final latest = ref.read(uptimerProvider).configs[id];
        if (latest != null) _notifier.reconcileActiveBaseline(latest);
      }
      Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _editState.saving) _notifier.setSaving(false);
    }
  }

  Future<void> _onDelete() async {
    final id = _editingId;
    final s = _editState;
    if (id == null || s.saving || s.loadingConfig) return;
    final name = _ctrls.name.text.trim();
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} $name')),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted || _editState.saving) return;

    _notifier.setSaving(true);
    try {
      await ref.read(uptimerProvider.notifier).deleteMonitor(id);
      if (mounted) Navigator.of(context).pop(UptimerEditResult.deleted);
    } catch (e) {
      if (mounted) Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _editState.saving) _notifier.setSaving(false);
    }
  }
}
