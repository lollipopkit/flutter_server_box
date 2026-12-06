import 'dart:async';
import 'dart:io';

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
import 'package:server_box/view/widget/group_title.dart';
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

final class _UptimerEditPageState extends ConsumerState<UptimerEditPage> {
  final _ctrls = UptimerEditControllers();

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
  Object? _loadError;
  bool _probing = false;
  ({bool ok, String label})? _probeResult;
  CancelToken? _probeCancel;

  int? get _editingId => widget.args?.config?.id ?? widget.args?.card?.id;
  bool get _isEditing => _editingId != null;
  bool get _canSubmit =>
      !_saving && !_loadingConfig && (!_isEditing || _hydratedConfig);

  @override
  void initState() {
    super.initState();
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
  }

  void _reconcileActiveBaseline(UptimerMonitorConfig persisted) {
    _initialIsActive = persisted.isActive;
    _initialWasPaused = persisted.status == UptimerMonitorStatus.paused;
  }

  @override
  void dispose() {
    _probeCancel?.cancel();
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
          onTypeChanged: (t) => setState(() {
            _type = t;
            _probeResult = null;
          }),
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
            onHttpMethodChanged: (m) => setState(() {
              _httpMethod = m;
              _unknown = _unknown.withoutHttpMethod();
            }),
            followRedirects: _followRedirects,
            onFollowRedirectsChanged: (v) =>
                setState(() => _followRedirects = v),
            onToggleFollowRedirects: () =>
                setState(() => _followRedirects = !_followRedirects),
            headers: _headers,
            onEditHeaders: () => unawaited(_editHeaders()),
            bodyCtrl: _ctrls.body,
            expectedStatusCtrl: _ctrls.expectedStatus,
            forbiddenStatusCtrl: _ctrls.forbiddenStatus,
            keywordCtrl: _ctrls.keyword,
            keywordMode: _keywordMode,
            onKeywordModeChanged: (v) => setState(() {
              _keywordMode = v;
              _unknown = _unknown.withoutKeywordMode();
            }),
            forbiddenKeywordCtrl: _ctrls.forbiddenKeyword,
            forbiddenKeywordMode: _forbiddenKeywordMode,
            onForbiddenKeywordModeChanged: (v) => setState(() {
              _forbiddenKeywordMode = v;
              _unknown = _unknown.withoutForbiddenKeywordMode();
            }),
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
    final listenable = Listenable.merge([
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
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final target = _ctrls.target.text.trim();
        final intervalSec = int.tryParse(_ctrls.interval.text.trim());
        final timeoutMs = int.tryParse(_ctrls.timeout.text.trim());
        final graceSec = int.tryParse(_ctrls.grace.text.trim());
        final expected = _ctrls.expectedStatus.text.trim();
        final keyword = _ctrls.keyword.text.trim();
        final method = _unknown.httpMethod ?? _httpMethod.wire;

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
            if (keyword.isNotEmpty) 'Keyword (${_keywordMode.wire}): "$keyword"',
          ],
          if (_type == UptimerMonitorType.heartbeat)
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerGracePeriod}: ${graceSec != null && graceSec >= 0 ? formatDurationSec(graceSec) : '—'}'
                ' · $stateLabel'
          else
            '${l10n.uptimerInterval}: ${intervalSec != null && intervalSec > 0 ? formatDurationSec(intervalSec) : '—'}'
                ' · ${l10n.uptimerTimeout}: ${timeoutMs != null && timeoutMs > 0 ? '${timeoutMs}ms' : '—'}'
                ' · $stateLabel',
        ];

        final canProbe =
            !_probing &&
            _type != UptimerMonitorType.heartbeat &&
            target.isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            GroupTitle(l10n.uptimerTarget),
            CardX(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
            ),
          ],
        );
      },
    );
  }

  Future<void> _runProbe() async {
    final target = _ctrls.target.text.trim();
    if (target.isEmpty || _probing) return;

    _probeCancel?.cancel();
    final cancel = CancelToken();
    _probeCancel = cancel;
    final timeoutMs = (int.tryParse(_ctrls.timeout.text.trim()) ?? 10000).clamp(
      1000,
      15000,
    );

    setState(() {
      _probing = true;
      _probeResult = null;
    });

    final sw = Stopwatch()..start();
    try {
      if (_type == UptimerMonitorType.http) {
        final uri = Uri.tryParse(target);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          if (mounted) {
            setState(() => _probeResult = (ok: false, label: libL10n.invalid));
          }
          return;
        }
        final dio = Dio(
          BaseOptions(
            connectTimeout: Duration(milliseconds: timeoutMs),
            receiveTimeout: Duration(milliseconds: timeoutMs),
            sendTimeout: Duration(milliseconds: timeoutMs),
            followRedirects: _followRedirects,
            validateStatus: (_) => true,
            responseType: ResponseType.plain,
          ),
        );
        try {
          final method = _unknown.httpMethod ?? _httpMethod.wire;
          final resp = await dio.request<String>(
            target,
            cancelToken: cancel,
            data: _httpMethod.hasBody && _ctrls.body.text.isNotEmpty
                ? _ctrls.body.text
                : null,
            options: Options(method: method, headers: _headers),
          );
          sw.stop();
          final code = resp.statusCode ?? 0;
          final ok = code >= 200 && code < 400;
          final status = '$code ${resp.statusMessage ?? ''}'.trim();
          if (mounted) {
            setState(() {
              _probeResult = (
                ok: ok,
                label: '$status · ${sw.elapsedMilliseconds} ms',
              );
            });
          }
        } finally {
          dio.close();
        }
      } else if (_type == UptimerMonitorType.tcp) {
        if (!isValidUptimerTcpTarget(target)) {
          if (mounted) {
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
        final socket = await Socket.connect(
          host,
          port,
          timeout: Duration(milliseconds: timeoutMs),
        );
        sw.stop();
        socket.destroy();
        if (mounted) {
          setState(() {
            _probeResult = (
              ok: true,
              label: 'TCP OK · ${sw.elapsedMilliseconds} ms',
            );
          });
        }
      }
    } catch (e) {
      if (mounted && !cancel.isCancelled) {
        final msg = e is DioException ? (e.message ?? '$e') : '$e';
        setState(() => _probeResult = (ok: false, label: msg));
      }
    } finally {
      if (mounted) setState(() => _probing = false);
    }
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
    setState(() => _headers = sanitizeUptimerHeaders(res));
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
