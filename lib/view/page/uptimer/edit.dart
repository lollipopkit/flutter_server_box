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

final class _UptimerEditPageState extends ConsumerState<UptimerEditPage> {
  final _ctrls = UptimerEditControllers();
  late final Listenable _summaryListenable;
  late final List<TextEditingController> _probeInputs;

  UptimerMonitorType _type = UptimerMonitorType.http;
  String _groupName = '';
  bool _customInterval = false;
  bool _intervalTouched = false;
  UptimerHttpMethod _httpMethod = UptimerHttpMethod.get;
  bool _followRedirects = true;
  Map<String, String> _headers = {};
  UptimerKeywordMode _keywordMode = UptimerKeywordMode.contains;
  UptimerKeywordMode _forbiddenKeywordMode = UptimerKeywordMode.contains;
  UptimerUnknownWire _unknown = const UptimerUnknownWire();
  bool _showOnStatusPage = false;
  bool _isActive = true;
  bool _initialIsActive = true;
  bool _initialWasPaused = false;
  bool _expandHttpReq = false;
  bool _expandHttpRule = false;
  bool _saving = false;
  bool _loadingConfig = false;
  bool _hydratedConfig = false;
  bool _applyingConfig = false;
  Object? _loadError;
  bool _probing = false;
  ({bool ok, String label})? _probeResult;
  int _probeGen = 0;
  Timer? _probeDeadline;
  Dio? _probeDio;
  CancelToken? _probeCancel;
  ConnectionTask<Socket>? _probeSocketTask;
  Isolate? _probeRegexIsolate;
  ReceivePort? _probeRegexPort;

  int? get _editingId => widget.args?.config?.id ?? widget.args?.card?.id;
  bool get _isEditing => _editingId != null;
  bool get _canSubmit =>
      !_saving && !_loadingConfig && (!_isEditing || _hydratedConfig);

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
    if (cfg != null) {
      _applyConfig(cfg, minInterval: minInterval);
      _hydratedConfig = true;
    } else if (card != null) {
      _ctrls.name.text = card.name;
      _type = card.type;
      _ctrls.displayUrl.text = card.displayUrl ?? '';
      _groupName = card.groupName ?? '';
      _showOnStatusPage = card.isPublic;
      _isActive = card.status != UptimerMonitorStatus.paused;
      _initialIsActive = _isActive;
      _initialWasPaused = card.status == UptimerMonitorStatus.paused;
      // Start in loading state synchronously so frame 0 never flashes an
      // unhydrated form before `_loadInitial` runs.
      _loadingConfig = true;
    } else if (minInterval > 60) {
      _ctrls.interval.text = '$minInterval';
      _customInterval = !kUptimerIntervalPresets.contains(minInterval);
    }
    for (final ctrl in _probeInputs) {
      ctrl.addListener(_onProbeInputChanged);
    }
    Future.microtask(_loadInitial);
  }

  Future<void> _loadInitial() async {
    if (!mounted) return;
    final notifier = ref.read(uptimerProvider.notifier);
    if (_editingId case final id? when !_hydratedConfig) {
      if (!_loadingConfig || _loadError != null) {
        setState(() {
          _loadingConfig = true;
          _loadError = null;
        });
      }
      try {
        final cfg = await notifier.ensureConfig(id, rethrowOnError: true);
        if (!mounted) return;
        if (cfg != null) {
          final minInterval =
              ref.read(uptimerProvider).quota?.minIntervalSec ?? 60;
          _applyConfig(cfg, minInterval: minInterval);
          setState(() {
            _hydratedConfig = true;
            _loadingConfig = false;
            _loadError = null;
          });
        } else {
          setState(() {
            _loadingConfig = false;
            _loadError = StateError('Monitor #$id not found');
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _loadingConfig = false;
          _loadError = e;
        });
      }
    } else {
      unawaited(notifier.loadConfigs());
    }
  }

  void _applyConfig(UptimerMonitorConfig cfg, {required int minInterval}) {
    _applyingConfig = true;
    try {
      _ctrls.applyConfig(cfg);
      _type = cfg.type;
      _groupName = cfg.groupName ?? '';
      _customInterval =
          cfg.intervalSec < minInterval ||
          !kUptimerIntervalPresets.contains(cfg.intervalSec);
      _httpMethod = UptimerHttpMethod.fromWire(cfg.httpMethod);
      _unknown = UptimerUnknownWire.of(cfg);
      _followRedirects = cfg.followRedirects;
      _headers = cfg.httpHeaders == null
          ? {}
          : sanitizeUptimerHeaders(cfg.httpHeaders!);
      _keywordMode = UptimerKeywordMode.fromWire(cfg.responseKeywordMode);
      _forbiddenKeywordMode = UptimerKeywordMode.fromWire(
        cfg.responseForbiddenKeywordMode,
      );
      _showOnStatusPage = cfg.showOnStatusPage;
      _reconcileActiveBaseline(cfg);
      _isActive = _initialIsActive && !_initialWasPaused;
      _expandHttpReq =
          _httpMethod != UptimerHttpMethod.get ||
          _unknown.httpMethod != null ||
          !cfg.followRedirects ||
          _headers.isNotEmpty ||
          (cfg.httpBody != null && cfg.httpBody!.isNotEmpty);
      _expandHttpRule =
          cfg.expectedStatus != null ||
          cfg.forbiddenStatus != null ||
          cfg.responseKeyword != null ||
          cfg.responseForbiddenKeyword != null;
    } finally {
      _applyingConfig = false;
    }
  }

  void _onProbeInputChanged() {
    if (_applyingConfig) return;
    if (_probing || _probeResult != null) {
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
    if (updateState && mounted && (_probing || _probeResult != null)) {
      setState(() {
        _probing = false;
        _probeResult = null;
      });
    }
  }

  void _reconcileActiveBaseline(UptimerMonitorConfig persisted) {
    _initialIsActive = persisted.isActive;
    _initialWasPaused = persisted.status == UptimerMonitorStatus.paused;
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
    ref.listen<int?>(uptimerProvider.select((s) => s.quota?.minIntervalSec), (
      _,
      nextMin,
    ) {
      if (nextMin == null || _isEditing || _intervalTouched) return;
      final current = int.tryParse(_ctrls.interval.text.trim()) ?? 0;
      if (current < nextMin) {
        setState(() {
          _ctrls.interval.text = '$nextMin';
          _customInterval = !kUptimerIntervalPresets.contains(nextMin);
        });
      }
    });
    ref.listen(tagRegistryProvider(TagScope.server), (prev, next) {
      if (_groupName.isEmpty) return;
      final nextGroup = resolveSingleTagOnRegistryChange(
        _groupName,
        prev,
        next,
      );
      if (nextGroup != _groupName) {
        setState(() => _groupName = nextGroup);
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
            IconButton(
              tooltip: libL10n.delete,
              onPressed: (_saving || _loadingConfig) ? null : _onDelete,
              icon: const Icon(Icons.delete),
            ),
          _buildSaveBtn(minInterval),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: _buildBody(context, minInterval),
      ),
    );
  }

  /// Mirrors `ServerEditPage._buildSaveBtn`: a compact filled button in the
  /// AppBar instead of a FAB floating over the last row of the form.
  Widget _buildSaveBtn(int minInterval) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: FilledButton(
        onPressed: _canSubmit ? () => _onSave(minInterval) : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          visualDensity: VisualDensity.compact,
        ),
        child: _saving ? kUptimerCircularLoading : Text(libL10n.save),
      ),
    );
  }

  Widget _buildBody(BuildContext context, int minInterval) {
    if (_loadingConfig ||
        (_isEditing && !_hydratedConfig && _loadError == null)) {
      return const Center(
        child: SizedLoading(
          28,
          padding: 2,
          builder: SizedLoading.circularBuilder,
        ),
      );
    }
    if (_isEditing && !_hydratedConfig && _loadError != null) {
      return UptimerEditLoadError(
        error: _loadError!,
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
            _groupName.isEmpty ? libL10n.none : _groupName,
            style: UIs.textGrey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: () => unawaited(_pickGroup()),
        ).cardx,
        UptimerTargetSection(
          isEditing: _isEditing,
          saving: _saving,
          type: _type,
          targetCtrl: _ctrls.target,
          onTypeChanged: (t) {
            _cancelProbe(updateState: false);
            setState(() {
              _type = t;
              _probing = false;
              _probeResult = null;
            });
          },
          onRotatePushUrl: _onRotatePushUrl,
        ),
        UptimerScheduleSection(
          type: _type,
          minInterval: minInterval,
          customInterval: _customInterval,
          intervalCtrl: _ctrls.interval,
          graceCtrl: _ctrls.grace,
          timeoutCtrl: _ctrls.timeout,
          onPresetSelected: (preset) => setState(() {
            _customInterval = false;
            _intervalTouched = true;
            _ctrls.interval.text = '$preset';
          }),
          onCustomSelected: () => setState(() {
            _customInterval = true;
            _intervalTouched = true;
          }),
          onCustomIntervalChanged: () => setState(() {
            // Keep custom input open while typing prefixes of presets
            // (e.g. typing "3000" passes through "300").
            _customInterval = true;
            _intervalTouched = true;
          }),
          onFieldChanged: () => setState(() {}),
        ),
        UptimerBehaviourSection(
          isEditing: _isEditing,
          saving: _saving,
          showOnStatusPage: _showOnStatusPage,
          onShowOnStatusPageChanged: (v) =>
              setState(() => _showOnStatusPage = v),
          onToggleShowOnStatusPage: () =>
              setState(() => _showOnStatusPage = !_showOnStatusPage),
          isActive: _isActive,
          onActiveChanged: (v) => setState(() => _isActive = v),
          onToggleActive: () => setState(() => _isActive = !_isActive),
          displayUrlCtrl: _ctrls.displayUrl,
        ),
        if (_type == UptimerMonitorType.http)
          UptimerHttpOptionalSection(
            hydratedConfig: _hydratedConfig,
            expandHttpReq: _expandHttpReq,
            expandHttpRule: _expandHttpRule,
            onExpandHttpReqChanged: (v) => _expandHttpReq = v,
            onExpandHttpRuleChanged: (v) => _expandHttpRule = v,
            httpMethod: _httpMethod,
            onHttpMethodChanged: (m) {
              _cancelProbe(updateState: false);
              setState(() {
                _httpMethod = m;
                _unknown = _unknown.withoutHttpMethod();
                _probing = false;
                _probeResult = null;
              });
            },
            followRedirects: _followRedirects,
            onFollowRedirectsChanged: (v) {
              _cancelProbe(updateState: false);
              setState(() {
                _followRedirects = v;
                _probing = false;
                _probeResult = null;
              });
            },
            onToggleFollowRedirects: () {
              _cancelProbe(updateState: false);
              setState(() {
                _followRedirects = !_followRedirects;
                _probing = false;
                _probeResult = null;
              });
            },
            headers: _headers,
            onEditHeaders: () => unawaited(_editHeaders()),
            bodyCtrl: _ctrls.body,
            expectedStatusCtrl: _ctrls.expectedStatus,
            forbiddenStatusCtrl: _ctrls.forbiddenStatus,
            keywordCtrl: _ctrls.keyword,
            keywordMode: _keywordMode,
            onKeywordModeChanged: (v) {
              _cancelProbe(updateState: false);
              setState(() {
                _keywordMode = v;
                _unknown = _unknown.withoutKeywordMode();
                _probing = false;
                _probeResult = null;
              });
            },
            forbiddenKeywordCtrl: _ctrls.forbiddenKeyword,
            forbiddenKeywordMode: _forbiddenKeywordMode,
            onForbiddenKeywordModeChanged: (v) {
              _cancelProbe(updateState: false);
              setState(() {
                _forbiddenKeywordMode = v;
                _unknown = _unknown.withoutForbiddenKeywordMode();
                _probing = false;
                _probeResult = null;
              });
            },
            onValidationChanged: () => setState(() {}),
            unknown: _unknown,
          ),
      ],
    );

    final summaryAside = _buildSummaryCard(context);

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

  Widget _buildSummaryCard(BuildContext context) {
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
        final method = _unknown.httpMethod ?? _httpMethod.wire;
        final keywordModeLabel = _unknown.keywordMode ?? _keywordMode.wire;
        final forbiddenKeywordModeLabel =
            _unknown.forbiddenKeywordMode ?? _forbiddenKeywordMode.wire;

        final stateLabel = _isActive
            ? l10n.uptimerActive
            : l10n.uptimerStatusPaused;
        final specLines = <String>[
          switch (_type) {
            UptimerMonitorType.http =>
              '$method ${target.isEmpty ? 'https://…' : target}',
            UptimerMonitorType.tcp =>
              'TCP ${target.isEmpty ? 'host:port' : target}',
            UptimerMonitorType.heartbeat => 'PUSH heartbeat',
          },
          if (_type == UptimerMonitorType.http) ...[
            '${l10n.uptimerExpectedStatus}: ${expected.isEmpty ? '200-299' : expected}',
            if (forbidden.isNotEmpty)
              '${l10n.uptimerForbiddenStatus}: $forbidden',
            if (keyword.isNotEmpty) 'Keyword ($keywordModeLabel): "$keyword"',
            if (forbiddenKeyword.isNotEmpty)
              '${l10n.uptimerForbiddenKeyword} ($forbiddenKeywordModeLabel): "$forbiddenKeyword"',
          ],
          if (_type == UptimerMonitorType.heartbeat)
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerGracePeriod}: ${graceSec != null && graceSec >= 0 ? formatDurationSec(graceSec) : '—'}'
                ' · $stateLabel'
          else
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerTimeout}: ${timeoutMs != null && timeoutMs > 0 ? formatLatencyMs(timeoutMs) : '—'}'
                ' · $stateLabel',
        ];

        final canProbe =
            !_probing &&
            _type != UptimerMonitorType.heartbeat &&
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
                      uptimerTypeIcon(_type),
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _type.shortLabel,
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
                        color: _isActive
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
                if (_showOnStatusPage || _groupName.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (_groupName.isNotEmpty)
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
                            _groupName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      if (_showOnStatusPage)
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
                if (_type != UptimerMonitorType.heartbeat) ...[
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: canProbe ? _runProbe : null,
                    icon: _probing
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bolt, size: 17),
                    label: Text(l10n.uptimerTest),
                  ),
                  if (_probeResult case final res?) ...[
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
    final target = _ctrls.target.text.trim();
    if (target.isEmpty || _probing) return;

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

    setState(() {
      _probing = true;
      _probeResult = null;
    });

    _probeDeadline = Timer(timeout, () {
      if (gen != _probeGen) return;
      timedOut = true;
      _abortActiveProbeResources();
      if (mounted) {
        setState(() {
          _probing = false;
          _probeResult = (
            ok: false,
            label: 'Timeout (${formatLatencyMs(timeoutMs)})',
          );
        });
      }
    });

    final sw = Stopwatch()..start();
    try {
      if (_type == UptimerMonitorType.http) {
        final uri = Uri.tryParse(target);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          if (mounted && gen == _probeGen && !timedOut) {
            setState(() => _probeResult = (ok: false, label: libL10n.invalid));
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
            hasKeyword && _keywordMode == UptimerKeywordMode.regex;
        final forbiddenKeywordIsRegex =
            hasForbiddenKeyword &&
            _forbiddenKeywordMode == UptimerKeywordMode.regex;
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
            setState(() => _probeResult = (ok: false, label: e.message));
          }
          return;
        }

        final res = await _runHttpProbe(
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
          setState(() => _probeResult = res);
        }
      } else if (_type == UptimerMonitorType.tcp) {
        if (!isValidUptimerTcpTarget(target)) {
          if (mounted && gen == _probeGen && !timedOut) {
            setState(() => _probeResult = (ok: false, label: libL10n.invalid));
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
          setState(() {
            _probeResult = (
              ok: true,
              label: 'TCP OK · ${formatLatencyMs(sw.elapsedMilliseconds)}',
            );
          });
        }
      }
    } catch (e) {
      if (mounted && gen == _probeGen && !timedOut && !cancel.isCancelled) {
        setState(
          () => _probeResult = (
            ok: false,
            label: _probeErrorMessage(e, timeoutMs),
          ),
        );
      }
    } finally {
      if (gen == _probeGen) {
        _abortActiveProbeResources();
        if (mounted && !timedOut) setState(() => _probing = false);
      }
    }
  }

  Future<({bool ok, String label})> _runHttpProbe({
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
      var currentMethod = _unknown.httpMethod ?? _httpMethod.wire;
      final currentHeaders = Map<String, String>.from(
        sanitizeUptimerHeaders(_headers),
      );
      Object? currentData =
          (_httpMethod.hasBody || _unknown.httpMethod != null) &&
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
            _followRedirects &&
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
      current: _groupName,
      allowClear: true,
    );
    if (result != null && mounted) {
      setState(() => _groupName = result);
    }
  }

  Future<void> _editHeaders() async {
    final res = await KvEditor.route.go(
      context,
      KvEditorArgs(data: Map<String, String>.from(_headers)),
    );
    if (res == null || !mounted) return;
    _cancelProbe(updateState: false);
    setState(() {
      _headers = sanitizeUptimerHeaders(res);
      _probing = false;
      _probeResult = null;
    });
  }

  Future<void> _showPushUrl(String name, String? token) async {
    if (token == null) return;
    final api = ref.read(uptimerApiProvider);
    await showUptimerPushUrlSheet(context, name: name, url: api.pushUrl(token));
  }

  Future<void> _onRotatePushUrl() async {
    final id = _editingId;
    if (id == null || _saving || _loadingConfig) return;
    final name = _ctrls.name.text.trim();
    final confirmed = await context.showSheet<bool>(
      title: l10n.uptimerRotatePushUrl,
      child: Text(l10n.uptimerRotatePushUrlConfirm(name)),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted || _saving) return;

    setState(() => _saving = true);
    try {
      final mutation = await ref
          .read(uptimerProvider.notifier)
          .rotatePushToken(id);
      if (!mounted) return;
      setState(() => _saving = false);
      await _showPushUrl(name, mutation.pushToken);
    } catch (e) {
      if (mounted) Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _onSave(int minInterval) async {
    if (!_canSubmit) return;
    final submittedActive = _isActive;
    final result = validateAndBuildUptimerPayload(
      isEditing: _isEditing,
      type: _type,
      ctrls: _ctrls,
      rawGroupName: _groupName,
      minInterval: minInterval,
      showOnStatusPage: _showOnStatusPage,
      submittedActive: submittedActive,
      initialIsActive: _initialIsActive,
      initialWasPaused: _initialWasPaused,
      httpMethod: _httpMethod,
      followRedirects: _followRedirects,
      rawHeaders: _headers,
      keywordMode: _keywordMode,
      forbiddenKeywordMode: _forbiddenKeywordMode,
      unknown: _unknown,
    );
    if (result case UptimerPayloadInvalid(:final message)) {
      Toast.show(message);
      return;
    }

    final preRegistry = ref.read(tagRegistryProvider(TagScope.server));
    final preGroup = _groupName;
    final tagRegistryNotifier = ref.read(
      tagRegistryProvider(TagScope.server).notifier,
    );

    setState(() => _saving = true);
    try {
      await tagRegistryNotifier.runSerialized(() async {
        if (!mounted) return;
        final liveRegistry = ref.read(tagRegistryProvider(TagScope.server));
        final effectiveGroup = _groupName != preGroup
            ? _groupName
            : resolveSingleTagOnRegistryChange(
                preGroup,
                preRegistry,
                liveRegistry,
              );
        if (effectiveGroup != _groupName) {
          setState(() => _groupName = effectiveGroup);
        }
        final rebuilt = effectiveGroup == preGroup
            ? result
            : validateAndBuildUptimerPayload(
                isEditing: _isEditing,
                type: _type,
                ctrls: _ctrls,
                rawGroupName: effectiveGroup,
                minInterval: minInterval,
                showOnStatusPage: _showOnStatusPage,
                submittedActive: submittedActive,
                initialIsActive: _initialIsActive,
                initialWasPaused: _initialWasPaused,
                httpMethod: _httpMethod,
                followRedirects: _followRedirects,
                rawHeaders: _headers,
                keywordMode: _keywordMode,
                forbiddenKeywordMode: _forbiddenKeywordMode,
                unknown: _unknown,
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
          _reconcileActiveBaseline(updated);
          if (submittedActive && _initialWasPaused) {
            _reconcileActiveBaseline(await notifier.resumeMonitor(id));
          } else if (!submittedActive && !_initialWasPaused) {
            _reconcileActiveBaseline(await notifier.pauseMonitor(id));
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
          setState(() => _saving = false);
          await _showPushUrl(mutation.monitor.name, mutation.pushToken);
          if (mounted) Navigator.of(context).pop(UptimerEditResult.saved);
        }
      });
    } catch (e) {
      if (!mounted) return;
      if (_editingId case final id?) {
        final latest = ref.read(uptimerProvider).configs[id];
        if (latest != null) _reconcileActiveBaseline(latest);
      }
      Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _onDelete() async {
    final id = _editingId;
    if (id == null || _saving || _loadingConfig) return;
    final name = _ctrls.name.text.trim();
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} $name')),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted || _saving) return;

    setState(() => _saving = true);
    try {
      await ref.read(uptimerProvider.notifier).deleteMonitor(id);
      if (mounted) Navigator.of(context).pop(UptimerEditResult.deleted);
    } catch (e) {
      if (mounted) Toast.show(uptimerErrorMessage(e));
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }
}
