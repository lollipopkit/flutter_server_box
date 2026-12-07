import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/hosts.dart';

import '../../helpers/spi_fixture.dart';

class _FakeServersNotifier extends ServersNotifier {
  _FakeServersNotifier(this._state);

  final ServersState _state;

  @override
  ServersState build() => _state;
}

class _FakeVirtHostsNotifier extends VirtHosts {
  _FakeVirtHostsNotifier(this._state);

  final VirtHostsState _state;

  @override
  VirtHostsState build() => _state;
}

void main() {
  Future<void> pumpPicker(
    WidgetTester tester, {
    required Map<String, Spi> servers,
    required VirtHostsState hostsState,
    String? selectedId,
    ValueChanged<String>? onSelect,
    Future<bool> Function(String)? onCheck,
    Future<bool> Function(String)? onSetUpPve,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(
            () => _FakeServersNotifier(
              ServersState(
                servers: servers,
                serverOrder: servers.keys.toList(),
              ),
            ),
          ),
          virtHostsProvider.overrideWith(
            () => _FakeVirtHostsNotifier(hostsState),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: VirtHostPicker(
                  selectedId: selectedId,
                  onSelect: onSelect ?? (_) {},
                  onCheck: onCheck ?? (_) async => false,
                  onSetUpPve: onSetUpPve ?? (_) async => false,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders empty hosts message when no virtualization hosts exist', (
    tester,
  ) async {
    await pumpPicker(
      tester,
      servers: const {},
      hostsState: const VirtHostsState(),
    );

    expect(find.text(app_locale.l10n.virtHosts.toUpperCase()), findsOneWidget);
    expect(find.text(app_locale.l10n.virtNoHosts), findsOneWidget);
    expect(find.text(app_locale.l10n.virtCheckServer.toUpperCase()), findsNothing);
  });

  testWidgets('renders hosts and invokes onSelect when tapped', (tester) async {
    final s1 = spiFixture(id: 'h1', name: 'PVE-Node', ip: '10.0.0.1');
    final s2 = spiFixture(id: 'h2', name: 'KVM-Node', ip: '10.0.0.2');
    final selected = <String>[];

    await pumpPicker(
      tester,
      servers: {'h1': s1, 'h2': s2},
      hostsState: const VirtHostsState(
        hosts: {'h1': VirtHostKind.pve, 'h2': VirtHostKind.libvirt},
      ),
      selectedId: 'h1',
      onSelect: selected.add,
    );

    expect(find.text('PVE-Node'), findsOneWidget);
    expect(find.text('KVM-Node'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtNoHosts), findsNothing);

    await tester.tap(find.byKey(const ValueKey('host:h2')));
    await tester.pump();
    expect(selected, ['h2']);
  });

  testWidgets('renders probe statuses and routes taps to onCheck / onSetUpPve', (
    tester,
  ) async {
    final servers = {
      'u1': spiFixture(id: 'u1', name: 'Unchecked', ip: '10.0.1.1'),
      'u2': spiFixture(id: 'u2', name: 'Probing', ip: '10.0.1.2'),
      'u3': spiFixture(id: 'u3', name: 'PveFound', ip: '10.0.1.3'),
      'u4': spiFixture(id: 'u4', name: 'DockerGuest', ip: '10.0.1.4'),
      'u5': spiFixture(id: 'u5', name: 'BareAbsent', ip: '10.0.1.5'),
      'u6': spiFixture(id: 'u6', name: 'FailedHost', ip: '10.0.1.6'),
    };
    final checked = <String>[];
    final pveSetup = <String>[];

    await pumpPicker(
      tester,
      servers: servers,
      hostsState: VirtHostsState(
        others: servers.keys.toList(),
        probes: {
          'u2': const VirtProbe(status: VirtProbeStatus.probing),
          'u3': const VirtProbe(status: VirtProbeStatus.pve),
          'u4': const VirtProbe(
            status: VirtProbeStatus.absent,
            container: 'docker',
          ),
          'u5': const VirtProbe(status: VirtProbeStatus.absent),
          'u6': const VirtProbe(
            status: VirtProbeStatus.failed,
            error: VirtErr(type: VirtErrType.unknown, message: 'refused'),
          ),
        },
      ),
      onCheck: (id) async {
        checked.add(id);
        return false;
      },
      onSetUpPve: (id) async {
        pveSetup.add(id);
        return false;
      },
    );

    expect(
      find.text(app_locale.l10n.virtCheckServer.toUpperCase()),
      findsOneWidget,
    );
    expect(find.text(app_locale.l10n.virtProbeNotChecked), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(app_locale.l10n.virtProbePve), findsOneWidget);
    expect(find.text(app_locale.l10n.virtProbeContainer('Docker')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtProbeAbsent), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);

    // Unchecked calls onCheck
    await tester.tap(find.byKey(const ValueKey('other:u1')));
    await tester.pump();
    expect(checked, ['u1']);

    // Probing row has null onTap
    await tester.tap(find.byKey(const ValueKey('other:u2')));
    await tester.pump();
    expect(checked, ['u1']);

    // PVE row calls onSetUpPve
    await tester.tap(find.byKey(const ValueKey('other:u3')));
    await tester.pump();
    expect(pveSetup, ['u3']);
  });
}
