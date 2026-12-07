import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/app.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/service/diagnostics_upload.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/port_forward.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/bmc/selection.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/selection.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/uptimer/selection.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/main.dart' as app_main;
import 'package:server_box/view/page/container/container.dart';
import 'package:server_box/view/page/firewall/firewall.dart';
import 'package:server_box/view/page/port_forward.dart';
import 'package:server_box/view/page/process/process.dart';
import 'package:server_box/view/page/scheduled_tasks/scheduled_tasks.dart';
import 'package:server_box/view/page/services/services.dart';
import 'package:server_box/view/page/shares/page.dart';
import 'package:server_box/view/page/storage/page.dart';
import 'package:server_box/view/page/users/users.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

/// Optional comma-separated subset of feature names to capture; empty = all.
const _kFeaturesFilter = String.fromEnvironment('SB_SHOT_FEATURES');

/// Target identifier (`mac`, `iphone`, `iphone-duo`), used for logging and
/// macOS window sizing.
const _kTarget = String.fromEnvironment('SB_SHOT_TARGET', defaultValue: 'mac');

/// Optional logical `WxH` window size override for macOS screenshots.
/// Empty (default) keeps the user's saved macOS window size.
const _kMacSize = String.fromEnvironment('SB_SHOT_MAC_SIZE');

/// Local HTTP(S) bridge started by `scripts/capture-screenshots.py`.
const _kCallbackUrl = String.fromEnvironment('SB_SHOT_CALLBACK_URL');
const _kCallbackToken = String.fromEnvironment('SB_SHOT_CALLBACK_TOKEN');
const _kCallbackCertSha256 = String.fromEnvironment(
  'SB_SHOT_CALLBACK_CERT_SHA256',
);

/// When `"1"`, sweep any leftover temporary `shot-*` servers / ephemeral PVE
/// tokens from an interrupted run and exit immediately without launching UI.
const _kCleanupOnly =
    String.fromEnvironment('SB_SHOT_CLEANUP_ONLY', defaultValue: '0') == '1';

/// When `"1"`, capture PNG bytes from the root [RepaintBoundary] in-process
/// and POST them to the bridge (used on macOS and as physical-device fallback).
/// When `"0"` (iOS Simulators), POST an empty body so the host invokes
/// `xcrun simctl io <udid> screenshot` synchronously with the native status bar.
const _kSendBytes =
    String.fromEnvironment('SB_SHOT_SEND_BYTES', defaultValue: '0') == '1';

/// All supported screenshot feature keys in capture order.
const kAllScreenshotFeatures = <String>[
  'home',
  'server-details',
  'terminal',
  'files',
  'container',
  'process',
  'services',
  'users',
  'agent',
  'bench',
  'virt',
  'settings',
  'themes',
  'monitor',
  'workspace',
  'remote-desktop',
  'storage',
  'firewall',
  'shares',
  'scheduled-tasks',
  'snippets',
  'port-forward',
  'globe',
  'more',
];

final class _PveSeed {
  const _PveSeed({
    required this.addr,
    required this.tokenId,
    required this.tokenSecret,
    this.certSha256,
  });

  final String addr;
  final String tokenId;
  final String tokenSecret;
  final String? certSha256;

  static _PveSeed? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final addr = '${raw['addr'] ?? ''}'.trim();
    final tokenId = '${raw['tokenId'] ?? ''}'.trim();
    final tokenSecret = '${raw['tokenSecret'] ?? ''}'.trim();
    if (addr.isEmpty || tokenId.isEmpty || tokenSecret.isEmpty) return null;
    return _PveSeed(
      addr: addr,
      tokenId: tokenId,
      tokenSecret: tokenSecret,
      certSha256: (raw['certSha256'] as String?)?.trim().toLowerCase(),
    );
  }
}

final class _MonitorSeed {
  const _MonitorSeed({
    required this.key,
    required this.name,
    required this.addr,
    required this.pwd,
    this.sudoPwd,
    this.pveConfig,
    this.fallbackAddr,
    this.certSha256,
    this.allowInsecure = false,
  });

  final String key;
  final String name;
  final String addr;
  final String pwd;
  final String? sudoPwd;
  final _PveSeed? pveConfig;
  final String? fallbackAddr;
  final String? certSha256;
  final bool allowInsecure;

  static List<_MonitorSeed> parseList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          _MonitorSeed(
            key: '${item['key'] ?? ''}'.trim().toLowerCase(),
            name: '${item['name'] ?? ''}'.trim(),
            addr: '${item['addr'] ?? ''}'.trim(),
            pwd: '${item['pwd'] ?? ''}',
            sudoPwd: (item['sudoPwd'] as String?)?.trim(),
            pveConfig: _PveSeed.tryParse(item['pveConfig']),
            fallbackAddr: (item['fallbackAddr'] as String?)?.trim(),
            certSha256: (item['certSha256'] as String?)?.trim().toLowerCase(),
            allowInsecure: item['allowInsecure'] == true,
          ),
    ];
  }
}

Future<void> _pumpFor(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 200),
}) async {
  var elapsed = Duration.zero;
  while (elapsed < total) {
    await tester.pump(step);
    elapsed += step;
  }
}

Future<bool> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 15),
  Duration step = const Duration(milliseconds: 250),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(step);
    if (condition()) return true;
  }
  return condition();
}

String? _normalizedHostPort(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty) return null;
  final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
  return '${uri.host.toLowerCase()}:$port';
}

bool _matchesSeed(Spi spi, _MonitorSeed seed) {
  final seedEndpoints = <String>{
    ?_normalizedHostPort(seed.addr),
    ?_normalizedHostPort(seed.fallbackAddr),
  };
  if (seedEndpoints.isNotEmpty) {
    final mon = spi.monitorHttp;
    if (mon == null) return false;
    final spiEndpoints = <String>{
      ?_normalizedHostPort(mon.addr),
      ?_normalizedHostPort(mon.fallbackAddr),
    };
    return seedEndpoints.any(spiEndpoints.contains);
  }
  final lowerName = spi.name.trim().toLowerCase();
  return lowerName == seed.name.toLowerCase() || lowerName == seed.key;
}

Future<void> _cleanupLeftoverScreenshotCredentials(
  ProviderContainer container,
) async {
  final notifier = container.read(serversProvider.notifier);
  for (final spi in Stores.server.fetch()) {
    if (spi.id.startsWith('shot-')) {
      await notifier.delServer(spi.id);
    }
  }
  for (final entry in Stores.pve.fetchAll().entries) {
    final tokenId = entry.value.tokenId ?? '';
    if (tokenId.contains('!sbshot')) {
      Stores.pve.remove(entry.key);
    }
  }
}

Future<Map<String, Spi>> _ensureScreenshotMonitors(
  ProviderContainer container,
  List<_MonitorSeed> seeds, {
  required List<String> addedIds,
}) async {
  final resolved = <String, Spi>{};
  final notifier = container.read(serversProvider.notifier);

  for (final seed in seeds) {
    final existing = Stores.server.fetch().firstWhereOrNull(
      (spi) => _matchesSeed(spi, seed),
    );
    if (existing != null) {
      debugPrint(
        '[screenshot] reusing existing server "${existing.name}" (${existing.id}) for ${seed.key}',
      );
      resolved[seed.key] = existing;
      continue;
    }

    if (seed.addr.isEmpty || seed.pwd.isEmpty) {
      debugPrint('[screenshot] skipping ${seed.key}: incomplete seed data');
      continue;
    }

    final spi = Spi(
      id: 'shot-${seed.key}',
      name: seed.name.isEmpty ? seed.key : seed.name,
      monitorHttp: MonitorHttpCredential(
        addr: seed.addr,
        fallbackAddr:
            (seed.fallbackAddr == null || seed.fallbackAddr!.isEmpty)
            ? null
            : seed.fallbackAddr,
        pwd: seed.pwd,
        certSha256: (seed.certSha256 == null || seed.certSha256!.isEmpty)
            ? null
            : seed.certSha256,
        allowInsecure: seed.allowInsecure,
      ),
    );
    await notifier.addServer(spi);
    addedIds.add(spi.id);
    debugPrint('[screenshot] auto-configured monitor "${spi.name}" (${spi.id})');
    resolved[seed.key] = spi;
  }

  if (resolved.isEmpty) {
    final all = Stores.server.fetch();
    // Prefer servers configured with Monitor HTTP credentials.
    final ordered = [
      ...all.where((s) => s.monitorHttp != null),
      ...all.where((s) => s.monitorHttp == null),
    ];
    for (final spi in ordered) {
      final lower = spi.name.trim().toLowerCase();
      if (lower == 'pve' || lower.contains('pve')) {
        resolved.putIfAbsent('pve', () => spi);
      } else if (lower.contains('wsl') || lower.contains('docker')) {
        resolved.putIfAbsent('secondary', () => spi);
      }
    }
    if (ordered.isNotEmpty) {
      resolved.putIfAbsent('pve', () => ordered.first);
      final fallbackSecondary =
          ordered.firstWhereOrNull((s) => s.id != resolved['pve']?.id) ??
          ordered.first;
      resolved.putIfAbsent('secondary', () => fallbackSecondary);
    }
  }

  return resolved;
}

final class _ExternalSeedChanges {
  final addedSnippetIds = <String>[];
  final addedPortForwardIds = <String>[];
  final addedRemoteDesktopIds = <String>[];
  String? prevWorkspaces;
  int? prevWorkspaceIndex;
  bool replacedWorkspaces = false;

  void restore() {
    for (final id in addedSnippetIds) {
      Stores.snippet.deleteById(id);
    }
    for (final id in addedPortForwardIds) {
      Stores.portForward.deleteById(id);
    }
    for (final id in addedRemoteDesktopIds) {
      Stores.remoteDesktop.deleteById(id);
    }
    if (replacedWorkspaces) {
      Stores.history.workspaces.put(prevWorkspaces ?? '');
      Stores.history.workspaceIndex.put(prevWorkspaceIndex ?? 0);
    }
  }
}

void _applyExternalSeed(
  Map<String, Spi> monitors,
  Object? decoded,
  _ExternalSeedChanges changes,
) {
  if (decoded is! Map) return;

  String? resolveServerRef(Object? ref) {
    if (ref is! String || ref.isEmpty) return null;
    if (ref.startsWith(r'$')) {
      return monitors[ref.substring(1)]?.id;
    }
    return monitors[ref]?.id ?? ref;
  }

  Object? substituteRefs(Object? value) {
    if (value is String && value.startsWith(r'$')) {
      return monitors[value.substring(1)]?.id ?? value;
    }
    if (value is List) return [for (final item in value) substituteRefs(item)];
    if (value is Map) {
      return {for (final e in value.entries) '${e.key}': substituteRefs(e.value)};
    }
    return value;
  }

  if (decoded['snippets'] case final List<Object?> rawSnippets
      when Stores.snippet.fetch().isEmpty) {
    for (final item in rawSnippets) {
      if (item is Map) {
        final snippet = Snippet.fromJson(Map<String, dynamic>.from(item));
        Stores.snippet.put(snippet);
        changes.addedSnippetIds.add(snippet.id);
      }
    }
  }

  if (decoded['workspaces'] case final List<Object?> rawWorkspaces) {
    final existing = Stores.history.workspaces.fetch();
    final hasPanes = existing.contains('"panes"') && existing.contains('"tabs"');
    if (!hasPanes && rawWorkspaces.isNotEmpty) {
      changes.prevWorkspaces = existing;
      changes.prevWorkspaceIndex = Stores.history.workspaceIndex.fetch();
      changes.replacedWorkspaces = true;
      Stores.history.workspaces.put(jsonEncode(substituteRefs(rawWorkspaces)));
      Stores.history.workspaceIndex.put(0);
    }
  }

  if (decoded['portForwards'] case final List<Object?> rawForwards
      when Stores.portForward.fetch().isEmpty) {
    for (final item in rawForwards) {
      if (item is Map) {
        final mapped = Map<String, dynamic>.from(item);
        final serverId = resolveServerRef(mapped['serverId']);
        if (serverId == null) continue;
        mapped['serverId'] = serverId;
        final cfg = PortForwardConfig.fromJson(mapped);
        Stores.portForward.put(cfg);
        changes.addedPortForwardIds.add(cfg.id);
      }
    }
  }

  if (decoded['remoteDesktops'] case final List<Object?> rawRd
      when Stores.remoteDesktop.fetch().isEmpty) {
    for (final item in rawRd) {
      if (item is Map) {
        final mapped = Map<String, dynamic>.from(item);
        if (mapped['serverId'] != null) {
          mapped['serverId'] = resolveServerRef(mapped['serverId']);
        }
        final profile = RemoteDesktopProfile.fromJson(mapped);
        Stores.remoteDesktop.put(profile);
        changes.addedRemoteDesktopIds.add(profile.id);
      }
    }
  }
}

Future<bool> _waitForSpinnersGone(
  WidgetTester tester, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final ready = await _pumpUntil(
    tester,
    () =>
        find.byType(CircularProgressIndicator).evaluate().isEmpty &&
        find.byType(LinearProgressIndicator).evaluate().isEmpty,
    timeout: timeout,
  );
  if (ready) {
    await _pumpFor(tester, const Duration(milliseconds: 600));
  }
  return ready;
}

Future<void> _hideKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  await _pumpFor(tester, const Duration(milliseconds: 500));
}

Future<void> _popIfPossible(WidgetTester tester) async {
  final nav = AppNavigator.key.currentState;
  if (nav == null) return;
  var popped = 0;
  while (nav.canPop() && popped < 5) {
    nav.pop();
    popped++;
    await _pumpFor(tester, const Duration(milliseconds: 350));
  }
}

Future<void> _closeServerDetail(
  WidgetTester tester,
  ProviderContainer container,
) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    final backButton = find.byType(BackButton);
    final iosBack = find.byIcon(Icons.arrow_back_ios_new);
    if (backButton.evaluate().isNotEmpty) {
      await tester.tap(backButton.first);
      await _pumpFor(tester, const Duration(milliseconds: 600));
    } else if (iosBack.evaluate().isNotEmpty) {
      await tester.tap(iosBack.first);
      await _pumpFor(tester, const Duration(milliseconds: 600));
    } else {
      break;
    }
  }
  container.read(serverSelectionProvider.notifier).select(null);
  container.read(bmcSelectionProvider.notifier).select(null);
  container.read(uptimerSelectionProvider.notifier).select(null);
  await _pumpFor(tester, const Duration(milliseconds: 400));
}

Future<List<int>> _captureBoundaryPng(
  WidgetTester tester,
  GlobalKey shotKey,
) async {
  await tester.pump(const Duration(milliseconds: 100));
  final ro = shotKey.currentContext?.findRenderObject();
  if (ro is! RenderRepaintBoundary) {
    throw StateError('Root RepaintBoundary not mounted');
  }
  final dpr = tester.view.devicePixelRatio;
  final image = await ro.toImage(pixelRatio: dpr);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw StateError('Failed to encode RepaintBoundary as PNG');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

Future<Map<String, Object?>> _fetchBridgeSeed(HttpClient client) async {
  if (_kCallbackUrl.isEmpty) return const {};
  final uri = Uri.parse('$_kCallbackUrl/seed');
  final req = await client.getUrl(uri);
  req.headers.set('X-Shot-Token', _kCallbackToken);
  final resp = await req.close();
  final body = await utf8.decodeStream(resp);
  if (resp.statusCode != 200) {
    throw HttpException('Bridge returned ${resp.statusCode} for /seed: $body');
  }
  final decoded = jsonDecode(body);
  if (decoded is! Map) return const {};
  return Map<String, Object?>.from(decoded);
}

Future<void> _postSnap(
  HttpClient client,
  String name, {
  List<int> pngBytes = const [],
}) async {
  if (_kCallbackUrl.isEmpty) {
    throw StateError('SB_SHOT_CALLBACK_URL is not set');
  }
  final uri = Uri.parse(
    '$_kCallbackUrl/snap?name=${Uri.encodeQueryComponent(name)}',
  );
  final req = await client.postUrl(uri);
  req.headers.set('X-Shot-Token', _kCallbackToken);
  if (pngBytes.isNotEmpty) {
    req.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
    req.headers.contentLength = pngBytes.length;
    req.add(pngBytes);
  } else {
    req.headers.contentLength = 0;
  }
  final resp = await req.close();
  final body = await utf8.decodeStream(resp);
  if (resp.statusCode != 200) {
    throw HttpException('Bridge returned ${resp.statusCode} for $name: $body');
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // `benchmarkLive` runs real frames without blocking `pump()` on macOS when
  // the test window is occluded by another app or Space.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.benchmarkLive;

  testWidgets('capture ServerBox feature screenshots', (tester) async {
    final container = ProviderContainer();
    await app_main.initApp(
      container,
      const [],
      initBinding: false,
      enableCloudSync: false,
    );

    // Sweep any leftover temporary screenshot credentials from a prior crashed
    // or killed run before seeding anything new.
    await _cleanupLeftoverScreenshotCredentials(container);
    if (_kCleanupOnly) {
      debugPrint('[screenshot] cleanup-only sweep finished');
      return;
    }

    // Temporarily suppress first-run wizards, coach-mark overlays, and iOS
    // notification prompts; every changed setting is restored in `finally`.
    final prevIntroVer = Stores.setting.introVer.fetch();
    if (prevIntroVer == 0) {
      Stores.setting.introVer.put(BuildData.build);
    }
    final prevDiagnosticsConsentVer =
        Stores.setting.diagnosticsConsentVer.fetch();
    if (prevDiagnosticsConsentVer < kDiagnosticsConsentVer) {
      Stores.setting.diagnosticsConsentVer.put(kDiagnosticsConsentVer);
    }
    final prevNavTabMenuGuided = Stores.setting.navTabMenuGuided.fetch();
    if (!prevNavTabMenuGuided) {
      Stores.setting.navTabMenuGuided.put(true);
    }
    final prevGlobeGuided = Stores.setting.globeGuided.fetch();
    if (!prevGlobeGuided) {
      Stores.setting.globeGuided.put(true);
    }
    final prevRemoteDesktopGuided = Stores.setting.remoteDesktopGuided.fetch();
    if (!prevRemoteDesktopGuided) {
      Stores.setting.remoteDesktopGuided.put(true);
    }
    final prevVirtualKeyIntroShown =
        Stores.setting.virtualKeyIntroShown.fetch();
    if (!prevVirtualKeyIntroShown) {
      Stores.setting.virtualKeyIntroShown.put(true);
    }
    final prevSshTermHelpShown = Stores.setting.sshTermHelpShown.fetch();
    if (!prevSshTermHelpShown) {
      Stores.setting.sshTermHelpShown.put(true);
    }
    final prevPortForwardBetaWarned =
        Stores.setting.portForwardBetaWarned.fetch();
    if (!prevPortForwardBetaWarned) {
      Stores.setting.portForwardBetaWarned.put(true);
    }
    final prevLinuxBetaWarned = Stores.setting.linuxBetaWarned.fetch();
    if (!prevLinuxBetaWarned) {
      Stores.setting.linuxBetaWarned.put(true);
    }
    final prevShowSuspendTip = Stores.setting.showSuspendTip.fetch();
    if (prevShowSuspendTip) {
      Stores.setting.showSuspendTip.put(false);
    }
    final prevProgramStatusAlerts = Stores.setting.programStatusAlerts.fetch();
    if (prevProgramStatusAlerts) {
      Stores.setting.programStatusAlerts.put(false);
    }
    final prevGlobeEnabled = Stores.setting.globeEnabled.fetch();
    if (!prevGlobeEnabled) {
      Stores.setting.globeEnabled.put(true);
    }
    final prevServerPageGlobe = Stores.setting.serverPageGlobe.fetch();
    if (prevServerPageGlobe) {
      Stores.setting.serverPageGlobe.put(false);
    }

    if (Platform.isMacOS && _kMacSize.isNotEmpty) {
      final parts = _kMacSize.toLowerCase().split('x');
      final width = parts.length == 2 ? double.tryParse(parts[0]) : null;
      final height = parts.length == 2 ? double.tryParse(parts[1]) : null;
      if (width != null && height != null) {
        await SystemUIs.initDesktopWindow(
          hideTitleBar: Stores.setting.hideTitleBar.fetch(),
          size: Size(width, height),
          show: true,
        );
      }
    }

    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    if (_kCallbackCertSha256.isNotEmpty) {
      final expectedPin = _kCallbackCertSha256.trim().toLowerCase();
      final callbackHost = Uri.tryParse(_kCallbackUrl)?.host;
      httpClient.badCertificateCallback = (cert, host, port) {
        if (callbackHost != null && host != callbackHost) return false;
        final actual = sha256.convert(cert.der).toString().toLowerCase();
        return actual == expectedPin;
      };
    }
    final prevRememberPwd = Stores.setting.rememberPwdInMem.fetch();
    if (!prevRememberPwd) {
      Stores.setting.rememberPwdInMem.put(true);
    }
    final addedServerIds = <String>[];
    final addedEphemeralPveIds = <String>[];
    final externalSeedChanges = _ExternalSeedChanges();
    final captured = <String>[];
    final skipped = <String>[];

    try {
      final bridgeSeed = await _fetchBridgeSeed(httpClient);
      final seeds = _MonitorSeed.parseList(bridgeSeed['monitors']);
      final monitors = await _ensureScreenshotMonitors(
        container,
        seeds,
        addedIds: addedServerIds,
      );
      _applyExternalSeed(monitors, bridgeSeed['seed'], externalSeedChanges);
      for (final seed in seeds) {
        final spi = monitors[seed.key];
        if (spi == null) continue;
        final sudoPwd = seed.sudoPwd;
        if (sudoPwd != null && sudoPwd.isNotEmpty) {
          SudoPassword.remember(spi.id, sudoPwd);
        }
        final pveCfg = seed.pveConfig;
        if (pveCfg != null && Stores.pve.fetch(spi.id) == null) {
          Stores.pve.put(
            spi.id,
            PveConfig(
              addr: pveCfg.addr,
              auth: PveAuth.token,
              tokenId: pveCfg.tokenId,
              tokenSecret: pveCfg.tokenSecret,
              certSha256:
                  (pveCfg.certSha256 == null || pveCfg.certSha256!.isEmpty)
                  ? null
                  : pveCfg.certSha256,
            ),
          );
          addedEphemeralPveIds.add(spi.id);
          debugPrint(
            '[screenshot] attached ephemeral PVE config to "${spi.name}" (${spi.id})',
          );
        }
      }

      final shotKey = GlobalKey(debugLabel: 'screenshotRoot');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(key: shotKey, child: const MyApp()),
        ),
      );
      await _pumpFor(tester, const Duration(seconds: 2));

      // Wait for configured monitors to connect and report live readings.
      final monitorIds = [for (final s in monitors.values) s.id];
      if (monitorIds.isNotEmpty) {
        await _pumpUntil(
          tester,
          () => monitorIds.every(
            (id) =>
                container.read(serverProvider(id)).conn == ServerConn.finished,
          ),
          timeout: const Duration(seconds: 25),
        );
        await _pumpFor(tester, const Duration(seconds: 2));
      }

      final primary =
          monitors['pve'] ?? monitors['primary'] ?? monitors.values.firstOrNull;
      final secondary =
          monitors['secondary'] ??
          monitors.entries
              .firstWhereOrNull((e) => e.value.id != primary?.id)
              ?.value ??
          primary;

      final wanted = _kFeaturesFilter.trim().isEmpty
          ? kAllScreenshotFeatures.toSet()
          : _kFeaturesFilter
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toSet();

      Future<void> snap(String name) async {
        await _pumpFor(tester, const Duration(milliseconds: 500));
        final pngBytes = _kSendBytes
            ? await _captureBoundaryPng(tester, shotKey)
            : const <int>[];
        await _postSnap(httpClient, name, pngBytes: pngBytes);
        captured.add(name);
        debugPrint('[screenshot] captured $_kTarget/$name');
      }

      bool isWide() {
        final ctx = AppNavigator.context;
        return ctx != null &&
            ctx.mounted &&
            MediaQuery.sizeOf(ctx).width >= 700;
      }

      Future<void> goTab(AppTab tab) async {
        await _popIfPossible(tester);
        container.read(homeTabRequestProvider.notifier).go(tab);
        await _pumpFor(tester, const Duration(milliseconds: 1100));
      }

      Future<void> pushAndSnap(
        String name,
        Spi? spi,
        Future<void> Function(BuildContext ctx, Spi spi) open, {
        Duration extraWait = const Duration(seconds: 2),
      }) async {
        if (!wanted.contains(name)) return;
        if (spi == null) {
          skipped.add('$name (no server)');
          return;
        }
        await _popIfPossible(tester);
        final ctx = AppNavigator.context;
        if (ctx == null || !ctx.mounted) {
          skipped.add('$name (no navigator context)');
          return;
        }
        try {
          unawaited(open(ctx, spi));
          await _pumpFor(tester, const Duration(milliseconds: 800));
          final ready = await _waitForSpinnersGone(tester);
          if (!ready) {
            debugPrint('[screenshot] timed out waiting for $name');
            skipped.add('$name (timed out)');
            return;
          }
          await _pumpFor(tester, extraWait);
          await snap(name);
        } catch (e, s) {
          debugPrint('[screenshot] failed $name: $e\n$s');
          skipped.add('$name ($e)');
        } finally {
          await _popIfPossible(tester);
        }
      }

      // 1. home (server list with primary card expanded)
      if (wanted.contains('home')) {
        await goTab(AppTab.server);
        await _closeServerDetail(tester, container);
        await _pumpFor(tester, const Duration(milliseconds: 800));
        final prevExpanded = Map<String, bool>.from(
          Stores.setting.serverCardExpandedOverride.fetch(),
        );
        var toggledPrimary = false;
        Finder? primaryFoldBtn;
        if (primary != null) {
          final primaryCard = find.byKey(Key('srv:${primary.id}'));
          final foldBtn = find.descendant(
            of: primaryCard,
            matching: find.byIcon(Icons.expand_more),
          );
          final alreadyExpanded = prevExpanded[primary.id] ??
              !Stores.setting.collapseUIDefault.fetch();
          if (!alreadyExpanded && foldBtn.evaluate().isNotEmpty) {
            primaryFoldBtn = foldBtn;
            await tester.tap(foldBtn.first);
            toggledPrimary = true;
            await _pumpFor(tester, const Duration(milliseconds: 1200));
          }
        }
        try {
          await snap('home');
        } finally {
          if (toggledPrimary &&
              primaryFoldBtn != null &&
              primaryFoldBtn.evaluate().isNotEmpty) {
            await tester.tap(primaryFoldBtn.first);
            await _pumpFor(tester, const Duration(milliseconds: 500));
          }
          if (primary != null) {
            Stores.setting.serverCardExpandedOverride.put(prevExpanded);
          }
        }
      }

      // 2. server-details (prefer primary)
      if (wanted.contains('server-details')) {
        if (primary != null) {
          await goTab(AppTab.server);
          container.read(serverDetailRequestProvider.notifier).go(primary.id);
          await _pumpFor(tester, const Duration(seconds: 2));
          final ready = await _waitForSpinnersGone(
            tester,
            timeout: const Duration(seconds: 8),
          );
          if (ready) {
            await snap('server-details');
          } else {
            skipped.add('server-details (timed out)');
          }
          await _closeServerDetail(tester, container);
        } else {
          skipped.add('server-details (no server)');
        }
      }

      // 3. terminal
      if (wanted.contains('terminal')) {
        final targetSpi = secondary ?? primary;
        if (targetSpi != null) {
          await _popIfPossible(tester);
          container
              .read(terminalRequestsProvider.notifier)
              .add(
                targetSpi,
                snippet: const Snippet(
                  id: 'shot-demo',
                  name: 'screenshot',
                  script: 'uname -a && cat /etc/os-release\n',
                ),
              );
          container.read(homeTabRequestProvider.notifier).go(AppTab.ssh);
          await _pumpFor(tester, const Duration(seconds: 2));
          final connected = await _pumpUntil(
            tester,
            () => find.textContaining(l10n.connecting).evaluate().isEmpty,
            timeout: const Duration(seconds: 12),
          );
          if (connected) {
            await _pumpFor(tester, const Duration(seconds: 3));
            await _hideKeyboard(tester);
            await snap('terminal');
          } else {
            skipped.add('terminal (timed out)');
          }
        } else {
          skipped.add('terminal (no server)');
        }
      }

      // 4. files (browse /etc so no personal home path is shown)
      if (wanted.contains('files')) {
        final targetSpi = primary ?? secondary;
        if (targetSpi != null) {
          await _popIfPossible(tester);
          final prevOpenLast = Stores.setting.sftpOpenLastPath.fetch();
          final prevLastPath = Stores.history.sftpLastPath.fetch(targetSpi.id);
          Stores.setting.sftpOpenLastPath.put(true);
          Stores.history.sftpLastPath.put(targetSpi.id, '/etc');
          try {
            container.read(fileBrowserRequestsProvider.notifier).add(targetSpi);
            container.read(homeTabRequestProvider.notifier).go(AppTab.file);
            await _pumpFor(tester, const Duration(seconds: 2));
            final ready = await _waitForSpinnersGone(tester);
            if (ready) {
              await snap('files');
            } else {
              skipped.add('files (timed out)');
            }
          } finally {
            Stores.setting.sftpOpenLastPath.put(prevOpenLast);
            if (prevLastPath != null) {
              Stores.history.sftpLastPath.put(targetSpi.id, prevLastPath);
            } else {
              Stores.history.sftpLastPath.remove(targetSpi.id);
            }
          }
        } else {
          skipped.add('files (no server)');
        }
      }

      // 5. container (Docker host)
      await pushAndSnap(
        'container',
        secondary,
        (ctx, spi) => ContainerPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 6. process
      await pushAndSnap(
        'process',
        secondary,
        (ctx, spi) => ProcessPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 7. services (systemd host)
      await pushAndSnap(
        'services',
        primary,
        (ctx, spi) => ServicesPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 8. users
      await pushAndSnap(
        'users',
        primary,
        (ctx, spi) => UsersPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 9. agent
      if (wanted.contains('agent')) {
        await goTab(AppTab.agent);
        await _pumpFor(tester, const Duration(seconds: 2));
        await _waitForSpinnersGone(tester, timeout: const Duration(seconds: 8));
        if (isWide()) {
          final sampleChat = find.text('Check disk usage');
          if (sampleChat.evaluate().isNotEmpty) {
            await tester.tap(sampleChat.first);
            await _pumpFor(tester, const Duration(seconds: 1));
          }
        }
        await snap('agent');
      }

      // 10. bench
      if (wanted.contains('bench')) {
        await goTab(AppTab.benchmark);
        await _pumpFor(tester, const Duration(seconds: 1));
        if (isWide() && primary != null) {
          final savedBench = find.text(primary.name);
          if (savedBench.evaluate().isNotEmpty) {
            await tester.tap(savedBench.first);
            await _pumpFor(tester, const Duration(seconds: 1));
          }
        }
        await snap('bench');
      }

      // 11. virt (PVE node)
      if (wanted.contains('virt')) {
        await goTab(AppTab.virt);
        if (primary != null) {
          await _pumpUntil(
            tester,
            () =>
                container.read(virtHostsProvider).hosts.containsKey(primary.id),
            timeout: const Duration(seconds: 15),
          );
          container.read(virtHostRequestProvider.notifier).go(primary.id);
          await _pumpUntil(
            tester,
            () => container.read(virtHostProvider(primary.id)).data != null,
            timeout: const Duration(seconds: 15),
          );
          await _pumpFor(tester, const Duration(seconds: 1));
          if (isWide()) {
            final guests = container.read(virtHostProvider(primary.id)).guests;
            final targetGuest =
                guests.firstWhereOrNull(
                  (g) => g.state == VirtGuestState.running,
                ) ??
                guests.firstOrNull;
            if (targetGuest != null) {
              final guestTile = find.text(targetGuest.name);
              if (guestTile.evaluate().isNotEmpty) {
                await tester.tap(guestTile.first);
                await _pumpFor(tester, const Duration(seconds: 1));
              }
              // Ensure at least two live polls so Disk I/O and Network rates
              // are populated instead of `--` (even if auto-polling is slower
              // or paused when a desktop test window is occluded).
              if ((container
                          .read(virtHostProvider(primary.id))
                          .samples[targetGuest.id]
                          ?.length ??
                      0) <
                  2) {
                await _pumpFor(tester, const Duration(seconds: 2));
                await container
                    .read(virtHostProvider(primary.id).notifier)
                    .refresh();
                await _pumpFor(tester, const Duration(milliseconds: 600));
              }
              // Switch from Live (few session polls) to PVE's 1h RRD history
              // so the guest overview chart shows a complete trend curve.
              final liveChip = find.text(l10n.rangeLive);
              if (liveChip.evaluate().isNotEmpty) {
                await tester.tap(liveChip.last);
                await _pumpFor(tester, const Duration(milliseconds: 500));
                final oneHour = find.text('1h');
                if (oneHour.evaluate().isNotEmpty) {
                  await tester.tap(oneHour.last);
                  await _pumpFor(tester, const Duration(milliseconds: 800));
                  await _waitForSpinnersGone(
                    tester,
                    timeout: const Duration(seconds: 10),
                  );
                }
              }
            }
          }
        }
        await _pumpFor(tester, const Duration(seconds: 1));
        await snap('virt');
      }

      // 12. settings (select Application pane on wide screens so Account ID is never shown)
      if (wanted.contains('settings')) {
        await _popIfPossible(tester);
        container.read(settingsRequestProvider.notifier).go();
        await _pumpFor(tester, const Duration(seconds: 2));
        if (isWide()) {
          final appTile = find.text(libL10n.app);
          if (appTile.evaluate().isNotEmpty) {
            await tester.tap(appTile.first);
            await _pumpFor(tester, const Duration(seconds: 1));
          }
        }
        await snap('settings');
      }

      // 13. themes (Theme Store with Piggy installed & applied, then restored)
      if (wanted.contains('themes')) {
        await _popIfPossible(tester);
        final ctx = AppNavigator.context;
        if (ctx != null && ctx.mounted) {
          final ts = ThemeHost.settings;
          final installedBefore = {
            for (final pkg in ThemePackages.listInstalled()) pkg.installationId,
          };
          final prevThemeMode = ts.themeMode.fetch();
          final prevColorSeed = ts.colorSeed.fetch();
          final prevSystemColor = ts.useSystemPrimaryColor.fetch();
          final prevIconStyle = ts.appIconStyle.fetch();
          final prevThemePackage = ts.appThemePackage.fetch();
          final prevPaletteEnabled = ts.appThemePaletteEnabled.fetch();
          final prevBgStyle = ts.appBackgroundStyle.fetch();
          final prevBgPath = ts.appBackgroundPath.fetch();
          final prevBgOpacity = ts.appBackgroundOpacity.fetch();
          final prevBgBlur = ts.appBackgroundBlur.fetch();
          final prevBgTile = ts.appBackgroundTile.fetch();
          final prevCardRadius = ts.appCardRadius.fetch();
          final prevTileRadius = ts.appTileRadius.fetch();
          final prevButtonRadius = ts.appButtonRadius.fetch();
          final prevThemePreset = ts.appThemePreset.fetch();
          try {
            unawaited(ThemeStorePage.route.go(ctx));
            await _pumpFor(tester, const Duration(seconds: 2));
            await _waitForSpinnersGone(tester);
            final piggy = find.text('Piggy');
            if (piggy.evaluate().isNotEmpty) {
              await tester.ensureVisible(piggy.first);
              await _pumpFor(tester, const Duration(milliseconds: 300));
              await tester.tap(piggy.first);
              await _pumpFor(tester, const Duration(milliseconds: 800));
              await _waitForSpinnersGone(
                tester,
                timeout: const Duration(seconds: 25),
              );
              // Wait for the install toast (if any) to dismiss and the SVG
              // pattern background to paint cleanly.
              await _pumpFor(tester, const Duration(seconds: 4));
            }
            await snap('themes');
          } catch (e, s) {
            debugPrint('[screenshot] failed themes: $e\n$s');
            skipped.add('themes ($e)');
          } finally {
            ts.themeMode.put(prevThemeMode);
            ts.colorSeed.put(prevColorSeed);
            ts.useSystemPrimaryColor.put(prevSystemColor);
            ts.appIconStyle.put(prevIconStyle);
            ts.appThemePackage.put(prevThemePackage);
            ts.appThemePaletteEnabled.put(prevPaletteEnabled);
            ts.appBackgroundStyle.put(prevBgStyle);
            ts.appBackgroundPath.put(prevBgPath);
            ts.appBackgroundOpacity.put(prevBgOpacity);
            ts.appBackgroundBlur.put(prevBgBlur);
            ts.appBackgroundTile.put(prevBgTile);
            ts.appCardRadius.put(prevCardRadius);
            ts.appTileRadius.put(prevTileRadius);
            ts.appButtonRadius.put(prevButtonRadius);
            ts.appThemePreset.put(prevThemePreset);
            for (final pkg in ThemePackages.listInstalled()) {
              if (!installedBefore.contains(pkg.installationId)) {
                await ThemePackages.remove(pkg.installationId);
              }
            }
            unawaited(RNodes.app.notify());
            await _pumpFor(tester, const Duration(milliseconds: 800));
            await _popIfPossible(tester);
          }
        }
      }

      // 14. monitor tab
      if (wanted.contains('monitor')) {
        await goTab(AppTab.monitor);
        await _pumpFor(tester, const Duration(seconds: 2));
        await _waitForSpinnersGone(tester, timeout: const Duration(seconds: 8));
        await snap('monitor');
      }

      // 15. workspace
      if (wanted.contains('workspace')) {
        final prevOpenLast = Stores.setting.sftpOpenLastPath.fetch();
        final prevPrimaryPath = primary != null
            ? Stores.history.sftpLastPath.fetch(primary.id)
            : null;
        if (primary != null) {
          Stores.setting.sftpOpenLastPath.put(true);
          Stores.history.sftpLastPath.put(primary.id, '/etc');
        }
        try {
          await goTab(AppTab.workspace);
          await _pumpFor(tester, const Duration(seconds: 2));
          await _pumpUntil(
            tester,
            () => find.textContaining(l10n.connecting).evaluate().isEmpty,
            timeout: const Duration(seconds: 12),
          );
          await _waitForSpinnersGone(
            tester,
            timeout: const Duration(seconds: 8),
          );
          final retryBtn = find.text(libL10n.refresh);
          if (retryBtn.evaluate().isNotEmpty) {
            await tester.tap(retryBtn.first);
            await _pumpFor(tester, const Duration(milliseconds: 600));
            await _waitForSpinnersGone(
              tester,
              timeout: const Duration(seconds: 8),
            );
          }
          await _pumpFor(tester, const Duration(milliseconds: 1200));
          final termView = find.byType(TerminalView);
          final ranHtop = Platform.isMacOS && termView.evaluate().isNotEmpty;
          if (ranHtop) {
            tester
                .widget<TerminalView>(termView.first)
                .terminal
                .textInput('htop\n');
            await _hideKeyboard(tester);
            await _pumpFor(tester, const Duration(milliseconds: 2200));
          } else {
            await _hideKeyboard(tester);
          }
          await snap('workspace');
          if (ranHtop && termView.evaluate().isNotEmpty) {
            tester.widget<TerminalView>(termView.first).terminal.textInput('q');
            await _pumpFor(tester, const Duration(milliseconds: 400));
          }
        } finally {
          Stores.setting.sftpOpenLastPath.put(prevOpenLast);
          if (primary != null) {
            if (prevPrimaryPath != null) {
              Stores.history.sftpLastPath.put(primary.id, prevPrimaryPath);
            } else {
              Stores.history.sftpLastPath.remove(primary.id);
            }
          }
        }
      }

      // 16. remote-desktop (Remote Desktop Hub)
      if (wanted.contains('remote-desktop')) {
        await goTab(AppTab.remoteDesktop);
        await _pumpFor(tester, const Duration(seconds: 1));
        await snap('remote-desktop');
      }

      // 17. storage
      await pushAndSnap(
        'storage',
        primary,
        (ctx, spi) => StoragePage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 18. firewall (ufw host with in-memory sudo password)
      await pushAndSnap(
        'firewall',
        secondary,
        (ctx, spi) => FirewallPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 19. shares
      await pushAndSnap(
        'shares',
        primary,
        (ctx, spi) => SharesPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 20. scheduled-tasks
      await pushAndSnap(
        'scheduled-tasks',
        primary,
        (ctx, spi) => ScheduledTasksPage.route.go(ctx, SpiRequiredArgs(spi)),
      );

      // 21. snippets
      if (wanted.contains('snippets')) {
        await goTab(AppTab.snippet);
        await _pumpFor(tester, const Duration(seconds: 1));
        if (isWide()) {
          final firstSnippet = Stores.snippet.fetch().firstOrNull;
          if (firstSnippet != null) {
            final tile = find.text(firstSnippet.name);
            if (tile.evaluate().isNotEmpty) {
              await tester.tap(tile.first);
              await _pumpFor(tester, const Duration(milliseconds: 800));
            }
          }
        }
        await snap('snippets');
      }

      // 22. port-forward
      await pushAndSnap(
        'port-forward',
        primary,
        (ctx, spi) => PortForwardPage.route.go(ctx, SpiRequiredArgs(spi)),
        extraWait: const Duration(seconds: 1),
      );

      // 23. globe
      if (wanted.contains('globe')) {
        await goTab(AppTab.server);
        await _closeServerDetail(tester, container);
        await _pumpFor(tester, const Duration(milliseconds: 800));
        final globeBtn = find.byIcon(Icons.public);
        if (globeBtn.evaluate().isNotEmpty) {
          await tester.tap(globeBtn.first);
          await _pumpFor(tester, const Duration(seconds: 3));
          await snap('globe');
          final closeBtn = find.byIcon(Icons.close);
          final backBtn = find.byIcon(Icons.grid_view_rounded);
          if (closeBtn.evaluate().isNotEmpty) {
            await tester.tap(closeBtn.first);
            await _pumpFor(tester, const Duration(milliseconds: 800));
          } else if (backBtn.evaluate().isNotEmpty) {
            await tester.tap(backBtn.first);
            await _pumpFor(tester, const Duration(milliseconds: 800));
          }
        } else {
          skipped.add('globe (button not visible)');
        }
      }

      // 24. more menu / sheet (mobile bottom bar uses more_vert or more_horiz)
      if (wanted.contains('more')) {
        await goTab(AppTab.server);
        await _closeServerDetail(tester, container);
        await _pumpFor(tester, const Duration(milliseconds: 800));
        final horiz = find.byIcon(Icons.more_horiz);
        final vert = find.byIcon(Icons.more_vert);
        final hasHoriz = horiz.evaluate().isNotEmpty;
        final hasVert = vert.evaluate().isNotEmpty;
        if (hasHoriz || hasVert) {
          await tester.tap(hasHoriz ? horiz.last : vert.last);
          await _pumpFor(tester, const Duration(seconds: 1));
          await snap('more');
          await _popIfPossible(tester);
        } else {
          skipped.add('more (all tabs fit in bar)');
        }
      }
    } finally {
      httpClient.close(force: true);
      SudoPassword.forgetAll();
      for (final id in addedEphemeralPveIds) {
        Stores.pve.remove(id);
      }
      externalSeedChanges.restore();
      if (Stores.setting.introVer.fetch() != prevIntroVer) {
        Stores.setting.introVer.put(prevIntroVer);
      }
      if (Stores.setting.diagnosticsConsentVer.fetch() !=
          prevDiagnosticsConsentVer) {
        Stores.setting.diagnosticsConsentVer.put(prevDiagnosticsConsentVer);
      }
      if (Stores.setting.navTabMenuGuided.fetch() != prevNavTabMenuGuided) {
        Stores.setting.navTabMenuGuided.put(prevNavTabMenuGuided);
      }
      if (Stores.setting.globeGuided.fetch() != prevGlobeGuided) {
        Stores.setting.globeGuided.put(prevGlobeGuided);
      }
      if (Stores.setting.remoteDesktopGuided.fetch() !=
          prevRemoteDesktopGuided) {
        Stores.setting.remoteDesktopGuided.put(prevRemoteDesktopGuided);
      }
      if (Stores.setting.virtualKeyIntroShown.fetch() !=
          prevVirtualKeyIntroShown) {
        Stores.setting.virtualKeyIntroShown.put(prevVirtualKeyIntroShown);
      }
      if (Stores.setting.sshTermHelpShown.fetch() != prevSshTermHelpShown) {
        Stores.setting.sshTermHelpShown.put(prevSshTermHelpShown);
      }
      if (Stores.setting.portForwardBetaWarned.fetch() !=
          prevPortForwardBetaWarned) {
        Stores.setting.portForwardBetaWarned.put(prevPortForwardBetaWarned);
      }
      if (Stores.setting.linuxBetaWarned.fetch() != prevLinuxBetaWarned) {
        Stores.setting.linuxBetaWarned.put(prevLinuxBetaWarned);
      }
      if (!prevRememberPwd) {
        Stores.setting.rememberPwdInMem.put(false);
      }
      if (prevShowSuspendTip) {
        Stores.setting.showSuspendTip.put(true);
      }
      // Close terminals and unmount the widget tree before deleting temporary
      // servers or restoring `programStatusAlerts`, so no mounted SSHPage
      // listener can trigger a native iOS notification prompt during teardown.
      container.read(terminalCloseAllRequestProvider.notifier).go();
      await _popIfPossible(tester);
      await _pumpFor(tester, const Duration(milliseconds: 300));
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpFor(tester, const Duration(milliseconds: 300));
      for (final id in addedServerIds) {
        await container.read(serversProvider.notifier).delServer(id);
      }
      if (prevProgramStatusAlerts) {
        Stores.setting.programStatusAlerts.put(true);
      }
      if (!prevGlobeEnabled) {
        Stores.setting.globeEnabled.put(false);
      }
      if (prevServerPageGlobe != Stores.setting.serverPageGlobe.fetch()) {
        Stores.setting.serverPageGlobe.put(prevServerPageGlobe);
      }
    }

    debugPrint(
      '[screenshot] DONE ($_kTarget): captured=${captured.length} (${captured.join(', ')}); '
      'skipped=${skipped.length} (${skipped.join(', ')})',
    );
    expect(captured, isNotEmpty);
  });
}
