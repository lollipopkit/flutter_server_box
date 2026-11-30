part of 'app.dart';

/// One resolved page of the intro, with optional Next/Done gating and commit.
typedef _IntroPageEntry = ({
  IntroPageBuilder build,
  ValueListenable<bool>? canProceed,
  Future<bool> Function()? onBeforeNext,
  VoidCallback? dispose,
});

/// One step of the intro, and the question of whether it applies.
///
/// The predicate travels with the page, so a step's condition sits next to
/// the step it belongs to.
typedef _IntroStep = ({Future<bool> Function() applies, IntroPageBuilder build});

final class _IntroPage extends StatefulWidget {
  const _IntroPage(
    this.pages, {
    this.disposeOnUnmount = false,
    this.onDisposed,
    this.onDoneOverride,
  });

  final List<_IntroPageEntry> pages;

  /// Disposes [pages] whenever this unmounts; otherwise, by [onDisposed],
  /// only once finished: one unmounted before (its app made anew for a
  /// locale) is built again from them.
  final bool disposeOnUnmount;
  final VoidCallback? onDisposed;
  final void Function(BuildContext)? onDoneOverride;

  static final _setting = Stores.setting;

  static const _kHeadPad = EdgeInsets.symmetric(horizontal: 13);

  /// The steps this launch should show, in the order they are shown.
  static Future<List<_IntroPageEntry>> get builders async {
    final firstLaunch = await _isFirstLaunch();
    // A key that cannot be read is neither shown nor made anew: its step
    // waits for a launch that reads it, the others go on.
    SecretKeyIntroController? secretKeyCtrl;
    try {
      secretKeyCtrl = await SecretKeyIntroController.detect(firstLaunch: firstLaunch);
    } catch (e, s) {
      Loggers.app.warning('Intro: secret key not read', e, s);
    }
    final entries = <_IntroPageEntry>[];
    if (firstLaunch) {
      final bio = await PlatformPublicSettings.bioAuthAvailable;
      entries.add((
        build: (BuildContext ctx, double padTop) =>
            _buildAppSettings(ctx, padTop, bio: bio),
        canProceed: null,
        onBeforeNext: null,
        dispose: null,
      ));
    }
    if (secretKeyCtrl case final ctrl?) {
      entries.add((
        build: (BuildContext ctx, double padTop) =>
            SecretKeyIntroPage(controller: ctrl, padTop: padTop),
        canProceed: ctrl.canProceed,
        onBeforeNext: ctrl.commit,
        dispose: ctrl.dispose,
      ));
    }
    final remaining = <_IntroStep>[
      (applies: _needsDiagnosticsConsent, build: _buildDiagnostics),
      (applies: _offersDiscovery, build: _buildDiscovery),
    ];
    for (final step in remaining) {
      if (await step.applies()) {
        entries.add((
          build: step.build,
          canProceed: null,
          onBeforeNext: null,
          dispose: null,
        ));
      }
    }
    return entries;
  }

  // — When a step applies ————————————————————————————————————————————

  /// Nothing has ever completed the intro on this install.
  static Future<bool> _isFirstLaunch() async => _setting.introVer.fetch() == 0;

  /// The user has not seen the current diagnostics arrangement.
  ///
  /// Its own counter rather than [SettingStore.introVer], which [_onDone] sets
  /// to the build number; keyed on the arrangement, so a change to what is
  /// collected asks again. Not asked in a build that cannot upload (an empty
  /// `SENTRY_DSN`), where every level behaves the same.
  static Future<bool> _needsDiagnosticsConsent() async {
    if (!DiagnosticsUpload.availableInBuild) return false;
    return _setting.diagnosticsConsentVer.fetch() < kDiagnosticsConsentVer;
  }

  /// A first launch, on a device with something to discover.
  static Future<bool> _offersDiscovery() async =>
      await _isFirstLaunch() &&
      (LocalServer.isSupported || (await availableSshDiscoveries()).isNotEmpty);

  @override
  State<_IntroPage> createState() => _IntroPageState();

  static void _onDone(BuildContext ctx) {
    SqliteStore.transact(() {
      _setting.introVer.putSync(BuildData.build);
      final lastVer = _setting.lastVer;
      if (lastVer.fetch() == 0) lastVer.putSync(BuildData.build);
      // Written here rather than on the page itself, so that leaving the intro
      // without reaching the end counts as unanswered and asks again. Only in
      // a build that shows the page.
      if (DiagnosticsUpload.availableInBuild) {
        _setting.diagnosticsConsentVer.putSync(kDiagnosticsConsentVer);
      }
    });
    // Nothing has been uploaded before this point: `DiagnosticsUpload.sync`
    // refuses to start until the consent counter above is written.
    unawaited(DiagnosticsUpload.sync());
    Navigator.of(ctx).pushReplacement(
      AppPageRoute(builder: (_) => _buildHomeWithWindowFrame()),
    );
  }

  // — Shared pieces —————————————————————————————————————————————————

  /// The content column, with the scrollbar at the window edge.
  static Widget _introList({required List<Widget> children}) {
    // `IntroPage` is a bare `Scaffold` holding a `PageView`: bounding the
    // viewport keeps a scrolled title from sliding under the status bar.
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (_, cons) {
          final inset = columnInset(cons.maxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, 26),
            children: children,
          );
        },
      ),
    );
  }

  /// A page's title, with a glyph or the app icon above it and a sentence
  /// under it.
  static Widget _head(
    BuildContext ctx,
    double padTop, {
    required String title,
    required String lead,
    IconData? glyph,
    Widget? mark,
  }) {
    final scheme = Theme.of(ctx).colorScheme;
    return Padding(
      padding: _kHeadPad.copyWith(top: padTop, bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (glyph != null) Icon(glyph, size: 24, color: scheme.primary),
          ?mark,
          UIs.height13,
          Text(
            title,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 9),
          Text(lead, style: const TextStyle(fontSize: 13, height: 1.5)),
        ],
      ),
    );
  }

  static Widget _note(BuildContext ctx, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 17),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.5,
        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  static Widget _group(String title, List<SettingsRow> rows) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: SettingsGroupView(SettingsGroup(title, rows)),
  );

  // — Pages —————————————————————————————————————————————————————————

  static Widget _buildAppSettings(
    BuildContext ctx,
    double padTop, {
    required bool bio,
  }) {
    final libL10n = ctx.libL10n;
    final l10n = ctx.l10n;
    final privacyBlur = PlatformPublicSettings.privacyBlur;

    return _introList(
      children: [
        _head(
          ctx,
          padTop,
          title: BuildData.name,
          lead: l10n.introWelcome,
          mark: Image.asset('assets/app_icon.png', width: 64, height: 64),
        ),
        _group(libL10n.general, [
          SettingsRow(libL10n.language, () => const LocaleTile()),
          SettingsRow(libL10n.checkUpdate, () => const CheckUpdateTile()),
        ]),
        _group(libL10n.appearanceSettings, [
          SettingsRow(libL10n.themeMode, () => const ThemeModeTile()),
          SettingsRow(l10n.reduceMotion, () => const MotionPrefTile()),
        ]),
        _group(libL10n.servers, [
          SettingsRow(
            l10n.updateServerStatusInterval,
            () => const UpdateIntervalTile(),
          ),
        ]),
        if (bio || privacyBlur != null)
          _group(l10n.security, [
            if (bio)
              SettingsRow(libL10n.bioAuth, PlatformPublicSettings.buildBioAuth),
            if (privacyBlur != null)
              SettingsRow(privacyBlur.label, privacyBlur.build),
          ]),
      ],
    );
  }

  /// Where diagnostics collection is explained and chosen.
  ///
  /// The level starts at `none`, so going past this page sends nothing; the
  /// choice takes effect in [_onDone].
  static Widget _buildDiagnostics(BuildContext ctx, double padTop) {
    final l10n = ctx.l10n;

    return _introList(
      children: [
        _head(
          ctx,
          padTop,
          glyph: Icons.monitor_heart_outlined,
          title: l10n.crashCollect,
          lead: l10n.crashCollectIntro,
        ),
        // Stored only: nothing uploads until the intro is finished.
        const DiagnosticsLevelPicker(),
        UIs.height13,
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: Text(l10n.privacyPolicy),
          trailing: const Icon(Icons.open_in_new, size: 17),
          onTap: Urls.privacyPolicy.launchUrl,
        ).cardx,
        UIs.height13,
        _note(ctx, l10n.crashCollectFooter),
      ],
    );
  }

  /// This device and every [SshDiscovery] this build has, to add as servers.
  static Widget _buildDiscovery(BuildContext ctx, double padTop) {
    final l10n = ctx.l10n;
    return SafeArea(
      bottom: false,
      child: SshDiscoveryView.batch(
        columnWidth: PageColumns.columnWidth,
        header: [
          _head(
            ctx,
            padTop,
            glyph: Icons.radar,
            title: l10n.discoverSshServers,
            lead: l10n.discoverIntro,
          ),
        ],
      ),
    );
  }
}

/// The intro this launch would show, or null when none applies.
@visibleForTesting
Future<Widget?> introForTest({void Function(BuildContext)? onDone}) async {
  final pages = await _IntroPage.builders;
  return pages.isEmpty
      ? null
      : _IntroPage(pages, disposeOnUnmount: true, onDoneOverride: onDone);
}

final class _IntroPageState extends State<_IntroPage> {
  var _done = false;

  @override
  void dispose() {
    // Gone once its route is: the pages it builds no longer need them.
    if (widget.disposeOnUnmount) {
      for (final entry in widget.pages) {
        entry.dispose?.call();
      }
    } else if (_done) {
      widget.onDisposed?.call();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        final padTop = (cons.maxHeight * .1).clamp(26.0, 77.0);
        return IntroPage(
          args: IntroPageArgs(
            pages: widget.pages.map((e) => e.build(context, padTop)).toList(),
            maxWidth: PageColumns.columnWidth,
            canProceed: (index) => widget.pages[index].canProceed,
            onBeforeNext: (index) => widget.pages[index].onBeforeNext,
            onDone: (ctx) {
              _done = true;
              (widget.onDoneOverride ?? _IntroPage._onDone)(ctx);
            },
          ),
        );
      },
    );
  }
}
