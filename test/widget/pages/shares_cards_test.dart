import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/system_user.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/shares/cards.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(body: SingleChildScrollView(child: child));
          },
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('SharesNoticeCard triggers onTap only when not busy', (
    tester,
  ) async {
    var taps = 0;
    await pumpApp(
      tester,
      Column(
        children: [
          SharesNoticeCard(
            text: 'Install Samba',
            action: 'Install',
            busy: false,
            onTap: () => taps++,
          ),
          SharesNoticeCard(
            text: 'Install NFS',
            action: 'BusyInstall',
            busy: true,
            onTap: () => taps++,
          ),
        ],
      ),
    );

    await tester.tap(find.text('Install'));
    await tester.pump();
    await tester.tap(find.text('BusyInstall'));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('SharesEmptyView and SharesServiceBadge render expected content', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Column(
        children: [
          SharesEmptyView(icon: Icons.folder_off, title: 'Nothing shared'),
          SharesServiceBadge(running: true),
          SharesServiceBadge(running: false),
        ],
      ),
    );

    expect(find.byIcon(Icons.folder_off), findsOneWidget);
    expect(find.text('Nothing shared'), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingRunning), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingStopped), findsOneWidget);
  });

  testWidgets('SmbServiceCard switches between info tile and password row', (
    tester,
  ) async {
    const users = [
      SystemUser(
        name: 'alice',
        uid: 1000,
        gid: 1000,
        comment: '',
        home: '/home/alice',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
    ];

    await pumpApp(
      tester,
      SmbServiceCard(
        active: false,
        hasSmbPasswd: false,
        users: users,
        uidMin: 1000,
        selectedUser: null,
        busy: false,
        onUserChanged: (_) {},
        onSetPassword: (_) {},
      ),
    );

    expect(find.text('Samba'), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingStopped), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(find.byType(SmbPasswordRow), findsNothing);

    await pumpApp(
      tester,
      SmbServiceCard(
        active: true,
        hasSmbPasswd: true,
        users: users,
        uidMin: 1000,
        selectedUser: 'alice',
        busy: false,
        onUserChanged: (_) {},
        onSetPassword: (_) {},
      ),
    );

    expect(find.text(app_locale.l10n.sharingRunning), findsOneWidget);
    expect(find.byType(SmbPasswordRow), findsOneWidget);
  });

  testWidgets('NfsServiceCard renders localized labels and status badge', (
    tester,
  ) async {
    await pumpApp(tester, const NfsServiceCard(active: true));

    expect(find.text(app_locale.l10n.sharingNfsServer), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingService), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingRunning), findsOneWidget);
  });

  testWidgets('SmbShareCard renders managed vs unmanaged shares and access flags', (
    tester,
  ) async {
    var removed = 0;
    var edited = 0;
    const managed = SmbShare(
      name: 'media',
      path: '/srv/media',
      comment: 'Movies',
      readOnly: false,
      guest: true,
      users: ['alice', 'bob'],
      timeMachine: true,
      recycle: true,
      managed: true,
    );
    const unmanaged = SmbShare(
      name: 'legacy',
      path: '/srv/legacy',
      readOnly: true,
      guest: false,
      users: [],
      timeMachine: false,
      recycle: false,
      managed: false,
    );

    await pumpApp(
      tester,
      Column(
        children: [
          SmbShareCard(
            share: managed,
            busy: false,
            onRemove: () => removed++,
            onEdit: () => edited++,
          ),
          SmbShareCard(
            share: unmanaged,
            busy: false,
            onRemove: () => removed++,
            onEdit: () => edited++,
          ),
        ],
      ),
    );

    expect(find.text('media'), findsOneWidget);
    expect(find.text('/srv/media'), findsOneWidget);
    expect(find.text('Movies'), findsOneWidget);
    expect(
      find.text(
        [
          app_locale.l10n.sharingReadWrite,
          app_locale.l10n.sharingGuest,
          app_locale.l10n.sharingTimeMachine,
          app_locale.l10n.sharingRecycle,
          'alice, bob',
        ].join(' · '),
      ),
      findsOneWidget,
    );

    expect(find.text('legacy'), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingElsewhere), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingReadOnly), findsOneWidget);

    await tester.tap(find.text(app_locale.l10n.sharingRemove));
    await tester.pump();
    await tester.tap(find.text(app_locale.l10n.sharingEdit));
    await tester.pump();

    expect(removed, 1);
    expect(edited, 1);
  });

  testWidgets('NfsExportCard renders clients, squash modes, and managed actions', (
    tester,
  ) async {
    var removed = 0;
    var edited = 0;
    const managedExport = NfsExport(
      path: '/srv/nfs',
      managed: true,
      clients: [
        NfsClient(
          host: '10.0.0.0/24',
          readOnly: false,
          squash: 'all',
          options: ['sync'],
        ),
        NfsClient(
          host: '10.0.0.2',
          readOnly: true,
          squash: 'none',
          options: [],
        ),
      ],
    );
    const externalExport = NfsExport(
      path: '/srv/ext',
      managed: false,
      clients: [
        NfsClient(
          host: '*',
          readOnly: true,
          squash: 'root',
          options: ['no_subtree_check'],
        ),
      ],
    );

    await pumpApp(
      tester,
      Column(
        children: [
          NfsExportCard(
            export: managedExport,
            busy: false,
            onRemove: () => removed++,
            onEdit: () => edited++,
          ),
          NfsExportCard(
            export: externalExport,
            busy: false,
            onRemove: () => removed++,
            onEdit: () => edited++,
          ),
        ],
      ),
    );

    expect(find.text('/srv/nfs'), findsOneWidget);
    expect(find.text('10.0.0.0/24'), findsOneWidget);
    expect(
      find.text(
        '${app_locale.l10n.sharingReadWrite} · ${app_locale.l10n.sharingSquashAll} · sync',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '${app_locale.l10n.sharingReadOnly} · ${app_locale.l10n.sharingSquashNone}',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '${app_locale.l10n.sharingReadOnly} · ${app_locale.l10n.sharingSquashRoot} · no_subtree_check',
      ),
      findsOneWidget,
    );
    expect(find.text(app_locale.l10n.sharingElsewhere), findsOneWidget);

    await tester.tap(find.text(app_locale.l10n.sharingRemove));
    await tester.pump();
    await tester.tap(find.text(app_locale.l10n.sharingEdit));
    await tester.pump();

    expect(removed, 1);
    expect(edited, 1);
  });

  testWidgets('SmbPasswordRow filters system/root users and fires callbacks', (
    tester,
  ) async {
    const users = [
      SystemUser(
        name: 'root',
        uid: 0,
        gid: 0,
        comment: '',
        home: '/root',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
      SystemUser(
        name: 'daemon',
        uid: 200,
        gid: 200,
        comment: '',
        home: '/usr/sbin',
        shell: '/usr/sbin/nologin',
        supplementaryGroups: [],
      ),
      SystemUser(
        name: 'alice',
        uid: 1000,
        gid: 1000,
        comment: '',
        home: '/home/alice',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
      SystemUser(
        name: 'bob',
        uid: 1001,
        gid: 1001,
        comment: '',
        home: '/home/bob',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
    ];

    String? changedTo;
    String? passwordFor;

    await pumpApp(
      tester,
      SmbPasswordRow(
        users: users,
        uidMin: 1000,
        selectedUser: 'alice',
        busy: false,
        canSetPassword: true,
        onUserChanged: (v) => changedTo = v,
        onSetPassword: (u) => passwordFor = u,
      ),
    );

    expect(find.text('root'), findsNothing);
    expect(find.text('daemon'), findsNothing);
    expect(find.text('alice'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.password));
    await tester.pump();
    expect(passwordFor, 'alice');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('bob').last);
    await tester.pumpAndSettle();
    expect(changedTo, 'bob');
  });

  testWidgets('SmbPasswordRow disables action when no non-system users exist', (
    tester,
  ) async {
    var called = false;
    await pumpApp(
      tester,
      SmbPasswordRow(
        users: const [
          SystemUser(
            name: 'root',
            uid: 0,
            gid: 0,
            comment: '',
            home: '/root',
            shell: '/bin/bash',
            supplementaryGroups: [],
          ),
        ],
        uidMin: 1000,
        selectedUser: null,
        busy: false,
        canSetPassword: true,
        onUserChanged: (_) {},
        onSetPassword: (_) => called = true,
      ),
    );

    expect(find.byType(DropdownButton<String>), findsNothing);
    final btn = tester.widget<IconButton>(find.byType(IconButton));
    expect(btn.onPressed, isNull);
    expect(called, isFalse);
  });

  testWidgets('SharesConnectionsCard renders locked, empty, SMB, and NFS states', (
    tester,
  ) async {
    var refreshes = 0;

    // Locked state
    await pumpApp(
      tester,
      SharesConnectionsCard(
        connections: null,
        locked: true,
        busy: false,
        onRefresh: () => refreshes++,
      ),
    );
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(
      find.text(app_locale.l10n.sharingShowConnectionsBody),
      findsOneWidget,
    );
    await tester.tap(find.text(app_locale.l10n.sharingShowConnections));
    await tester.pump();
    expect(refreshes, 1);

    // Unlocked empty state
    await pumpApp(
      tester,
      SharesConnectionsCard(
        connections: const Connections(smb: [], nfs: []),
        locked: false,
        busy: false,
        onRefresh: () => refreshes++,
      ),
    );
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.text(app_locale.l10n.sharingNobodyConnected), findsOneWidget);

    // Unlocked SMB connections
    await pumpApp(
      tester,
      SharesConnectionsCard(
        connections: const Connections(
          smb: [
            SmbConnection(share: 'media', user: 'alice', machine: '10.0.0.5'),
            SmbConnection(share: 'pub', user: null, machine: '10.0.0.6'),
          ],
          nfs: ['10.0.0.9:/srv/nfs'],
        ),
        locked: false,
        busy: false,
        onRefresh: () => refreshes++,
      ),
    );
    expect(find.text('media · alice · 10.0.0.5'), findsOneWidget);
    expect(find.text('pub · — · 10.0.0.6'), findsOneWidget);

    // Unlocked NFS connections
    await pumpApp(
      tester,
      SharesConnectionsCard(
        connections: const Connections(
          smb: [],
          nfs: ['10.0.0.9:/srv/nfs'],
        ),
        locked: false,
        busy: false,
        nfs: true,
        onRefresh: () => refreshes++,
      ),
    );
    expect(find.text('10.0.0.9:/srv/nfs'), findsOneWidget);
  });
}
