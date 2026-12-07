import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/monitor/monitor_stack.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/server/detail/readout.dart';
import 'package:server_box/view/page/web_apps/status.dart';

MonitorWebApp _app({required String state, String? health}) => MonitorWebApp(
  id: 'pub.app',
  title: const {'en': 'Demo'},
  state: state,
  health: health,
);

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('webAppStatus', () {
    test('prioritizes installing and failed deployment states over health', () {
      expect(
        webAppStatus(_app(state: 'installing', health: 'healthy')),
        (l10n.webAppInstalling, ReadoutVerdict.idle),
      );
      expect(
        webAppStatus(_app(state: 'failed', health: 'healthy')),
        (libL10n.fail, ReadoutVerdict.bad),
      );
    });

    test('maps every known health state for installed apps', () {
      expect(
        webAppStatus(_app(state: 'installed', health: 'healthy')),
        (libL10n.running, ReadoutVerdict.ok),
      );
      expect(
        webAppStatus(_app(state: 'installed', health: 'starting')),
        (l10n.starting, ReadoutVerdict.warn),
      );
      expect(
        webAppStatus(_app(state: 'installed', health: 'unhealthy')),
        (l10n.webAppUnhealthy, ReadoutVerdict.bad),
      );
      expect(
        webAppStatus(_app(state: 'installed', health: 'down')),
        (l10n.webAppDown, ReadoutVerdict.bad),
      );
      expect(
        webAppStatus(_app(state: 'installed', health: 'stopped')),
        (libL10n.stopped, ReadoutVerdict.idle),
      );
    });

    test('falls back to unknown + idle for null or unrecognized health', () {
      expect(
        webAppStatus(_app(state: 'installed', health: null)),
        (libL10n.unknown, ReadoutVerdict.idle),
      );
      expect(
        webAppStatus(_app(state: 'installed', health: 'degraded')),
        (libL10n.unknown, ReadoutVerdict.idle),
      );
    });
  });
}
