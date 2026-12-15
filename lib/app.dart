import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmL10nX;
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/chan.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/motion.dart';
import 'package:server_box/core/service/diagnostics_upload.dart';
import 'package:server_box/core/ssh_discovery/sources.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/agent/screen.dart';
import 'package:server_box/view/page/file/local.dart';
import 'package:server_box/view/page/file/server_file.dart';
import 'package:server_box/view/page/home.dart';
import 'package:server_box/view/page/routes.dart';
import 'package:server_box/view/page/server/full_screen.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/platform/platform_pub.dart';
import 'package:server_box/view/page/setting/tiles.dart';
import 'package:server_box/view/page/ssh/page/page.dart';
import 'package:server_box/view/page/ssh/widget/session_keep_alive_notice.dart';
import 'package:server_box/view/widget/column_inset.dart';
import 'package:server_box/view/widget/diagnostics_level_picker.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';

part 'intro.dart';

/// Registers peer-page route delegates so mutually reachable pages stay acyclic.
void installAppRoutes() {
  AppRoutes.register(
    openSsh: (context, args) => SSHPage.route.go(context, args),
    openLocalFiles: (context, args) =>
        LocalFilePage.route.go(context, args: args),
    openServerFiles: (context, args) => ServerFilePage.route.go(context, args),
  );
}

Widget _buildHomeWithWindowFrame() {
  return VirtualWindowFrame(title: BuildData.name, child: const HomePage());
}

final _themeCache = <Object, ThemeData>{};
const _kThemeCacheLimit = 4;

ThemeData _theme({Color? seed, Brightness? brightness}) {
  final source = AppThemeSource.current();
  final palette = brightness == Brightness.dark
      ? source.paletteDark
      : source.paletteLight;
  final key = (
    source.seed,
    source.cardRadius,
    source.tileRadius,
    source.buttonRadius,
    source.hasBackground,
    palette,
    source.components,
    AppFont.families.join('\x00'),
    seed?.toARGB32(),
    brightness,
  );
  if (_themeCache[key] case final cached?) return cached;
  final built = buildAppTheme(
    source,
    seed: seed,
    brightness: brightness,
  );
  if (_themeCache.length >= _kThemeCacheLimit) {
    _themeCache.remove(_themeCache.keys.first);
  }
  return _themeCache[key] = built;
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final bool _needsIntro = _IntroPage.needsIntroSync;
  late final Future<List<IntroPageBuilder>>? _introFuture =
      _needsIntro ? _IntroPage.builders : null;
  bool _transparentNavBarConfigured = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_transparentNavBarConfigured) return;
    _transparentNavBarConfigured = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SystemUIs.setTransparentNavigationBar(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        RNodes.app,
        ThemePackages.preview,
        Stores.setting.locale.listenable(),
      ]),
      builder: (context, _) {
        if (!(ThemePackages.preview.value?.systemColor ??
            Stores.setting.useSystemPrimaryColor.fetch())) {
          return _build(context);
        }

        return _buildDynamicColor(context);
      },
    );
  }

  Widget _build(BuildContext context) {
    final colorSeed = Color(
      ThemePackages.preview.value?.seed ?? Stores.setting.colorSeed.fetch(),
    );

    UIs.colorSeed = colorSeed;
    UIs.primaryColor = colorSeed;

    return _buildApp(
      context,
      light: _theme(seed: UIs.colorSeed),
      dark: _theme(seed: UIs.colorSeed, brightness: Brightness.dark),
    );
  }

  Widget _buildDynamicColor(BuildContext context) {
    return DynamicColorBuilder(
      builder: (light, dark) {
        final lightSeed = light?.primary;
        final darkSeed = dark?.primary;

        final lightTheme = _theme(seed: lightSeed);
        final darkTheme = _theme(seed: darkSeed, brightness: Brightness.dark);
        final fallbackColor = Color(
          ThemePackages.preview.value?.seed ?? Stores.setting.colorSeed.fetch(),
        );

        return _buildApp(
          context,
          light: lightTheme,
          dark: darkTheme,
          lightSeed: lightSeed ?? fallbackColor,
          darkSeed: darkSeed ?? fallbackColor,
        );
      },
    );
  }

  /// Hand the theme to the app name drawn behind the Dynamic Island, which is
  /// a native view and cannot read it. Deduplicated in [MethodChans].
  void _syncIslandBrandColors(BuildContext ctx) {
    if (!isIOS) return;
    final scheme = Theme.of(ctx).colorScheme;
    unawaited(
      MethodChans.setIslandBrandColors(
        scheme.primary.toARGB32(),
        scheme.onPrimary.toARGB32(),
      ),
    );
  }

  Widget _buildApp(
    BuildContext ctx, {
    required ThemeData light,
    required ThemeData dark,
    Color? lightSeed,
    Color? darkSeed,
  }) {
    final themeMode = ThemePackages.effectiveMode;
    ServerFullScreenTheme.dark = dark;
    TerminalLook.appLightTheme = light;
    TerminalLook.appDarkTheme = dark;
    final locale = Stores.setting.locale.fetch().toLocale;

    return MaterialApp(
      key: ValueKey(locale),
      restorationScopeId: 'serverbox',
      navigatorKey: AppNavigator.key,
      // It sits over the top-right corner, which is where every page's app bar
      // keeps its actions — and it says nothing a debug build does not already
      // say everywhere else.
      debugShowCheckedModeBanner: false,
      // Outside the breakpoints builder: a toast is sized against the window,
      // not against the scaled layout the breakpoints hand to the pages.
      builder: (ctx, child) {
        // Below [MaterialApp] so `ctx.isDark` reflects the resolved ThemeMode
        // and system platform brightness (which has no MediaQuery ancestor above).
        if (lightSeed != null && darkSeed != null) {
          final seed = ctx.isDark ? darkSeed : lightSeed;
          UIs.primaryColor = seed;
          UIs.colorSeed = seed;
        }
        // Here rather than at launch: this `ctx` is below the theme, so it
        // rebuilds when the seed color, the brightness or the system's dynamic
        // color changes — each of which the native badge has to follow.
        _syncIslandBrandColors(ctx);
        // The same three changes the chart colours are worked out from, and
        // this runs before any page builds — see [ChartPalette.resolve].
        // `UIs.colorSeed` rather than the scheme's primary: it is the colour
        // that was picked, which the two builders above keep current whether
        // it came from the setting or from the system.
        ChartPalette.resolve(UIs.colorSeed, dark: ctx.isDark);
        // Above everything that reads the padding, toasts included — see
        // [WindowCornerInsets].
        final content = WindowCornerInsets(
          child: ToastHost(
            // Under the host, whose toasts it raises, and over every page:
            // a remote session closes as idle whichever page is showing.
            child: SessionKeepAliveNotices(
              child: TerminalColorSchemeSync(
                child: ResponsivePoints.builder(ctx, child),
              ),
            ),
          ),
        );
        // The one background the whole app stands on. A page takes a copy of
        // it while it moves, so that it covers the page below — see
        // [AppPageTransitions].
        //
        // Under [MotionScope], which says for everything below whether the
        // app moves less — see [AppMotion].
        // TODO: remove once the dependencies below that still import
        // package:flutter/material.dart migrate to material_ui (#1591). It
        // hands them the theme and localizations, which they look up by the
        // legacy types.
        // ignore: deprecated_member_use
        return MaterialUiCompatibilityBridge(
          child: MotionScope(
            child: ThemeSplashGate(child: AppBackground(child: content)),
          ),
        );
      },
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: LocaleUtil.resolve,
      navigatorObservers: [AppRouteObserver.instance, AgentScreen.rootObserver],
      title: BuildData.name,
      themeMode: themeMode,
      theme: light,
      darkTheme: dark,
      home: _introFuture == null
          ? Builder(
              builder: (context) {
                context.setLibL10n();
                context.setLlmL10n();
                final appL10n = AppLocalizations.of(context);
                if (appL10n != null) l10n = appL10n;
                return _buildHomeWithWindowFrame();
              },
            )
          : FutureBuilder<List<IntroPageBuilder>>(
              future: _introFuture,
              builder: (context, snapshot) {
                context.setLibL10n();
                context.setLlmL10n();
                final appL10n = AppLocalizations.of(context);
                if (appL10n != null) l10n = appL10n;

                Widget child;
                var hasWindowFrame = false;
                if (snapshot.connectionState == ConnectionState.waiting) {
                  child = const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                } else {
                  final intros = snapshot.data ?? [];
                  if (intros.isNotEmpty) {
                    child = _IntroPage(intros);
                  } else {
                    child = _buildHomeWithWindowFrame();
                    hasWindowFrame = true;
                  }
                }

                if (hasWindowFrame) return child;
                return VirtualWindowFrame(title: BuildData.name, child: child);
              },
            ),
    );
  }
}
