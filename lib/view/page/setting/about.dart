import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/github_id.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/view/page/setting/group.dart';

const _sponsorUrl = 'https://lollipopkit.com/donate';
const _ackBoxBaseHeight = 112.0;

final class _CommunityLink {
  final String name;
  final String url;
  final IconData icon;
  final Color? darkFg;
  final Color? lightFg;

  const _CommunityLink({
    required this.name,
    required this.url,
    required this.icon,
    this.darkFg,
    this.lightFg,
  });
}

const _communityLinks = <_CommunityLink>[
  _CommunityLink(
    name: 'X',
    url: Urls.myX,
    icon: MingCute.social_x_fill,
  ),
  _CommunityLink(
    name: 'Discord',
    url: Urls.discord,
    icon: MingCute.discord_fill,
    darkFg: Color(0xFF8EA1FF),
    lightFg: Color(0xFF5865F2),
  ),
  _CommunityLink(
    name: 'Telegram',
    url: Urls.telegram,
    icon: MingCute.telegram_fill,
    darkFg: Color(0xFF38BDF8),
    lightFg: Color(0xFF0284C7),
  ),
];

final class _OtherApp {
  final String name;
  final String url;
  final String Function() desc;
  final IconData icon;
  final Color darkFg;
  final Color lightFg;

  const _OtherApp({
    required this.name,
    required this.url,
    required this.desc,
    required this.icon,
    required this.darkFg,
    required this.lightFg,
  });
}

final _otherApps = <_OtherApp>[
  _OtherApp(
    name: 'MosaicIt',
    url: 'https://mosaic.lollipopkit.com/',
    desc: () => l10n.aboutMosaicItDesc,
    icon: Icons.grid_view_rounded,
    darkFg: const Color(0xFFC084FC),
    lightFg: const Color(0xFF7E22CE),
  ),
  _OtherApp(
    name: 'LLMBox',
    url: 'https://github.com/lollipopkit/llmbox',
    desc: () => l10n.aboutLlmBoxDesc,
    icon: Icons.auto_awesome,
    darkFg: const Color(0xFF38BDF8),
    lightFg: const Color(0xFF0369A1),
  ),
  _OtherApp(
    name: 'MFuse',
    url: 'https://mfuse.lollipopkit.com',
    desc: () => l10n.aboutMFuseDesc,
    icon: Icons.play_circle_outline_rounded,
    darkFg: const Color(0xFF34D399),
    lightFg: const Color(0xFF047857),
  ),
];

final class AppAboutPage extends StatefulWidget {
  const AppAboutPage({super.key, @visibleForTesting this.onLaunchUrl});

  /// Test hook overriding external URL launches; defaults to `String.launchUrl`.
  @visibleForTesting
  final void Function(String url)? onLaunchUrl;

  @override
  State<AppAboutPage> createState() => _AppAboutPageState();
}

final class _AppAboutPageState extends State<AppAboutPage>
    with AutomaticKeepAliveClientMixin {
  void _launch(String url) {
    final override = widget.onLaunchUrl;
    if (override != null) {
      override(url);
      return;
    }
    url.launchUrl();
  }

  late final TapGestureRecognizer _authorTap = TapGestureRecognizer()
    ..onTap = () => _launch(Urls.myGithub);
  late final List<GhId> _contributors =
      GithubIds.contributors.toList(growable: false);
  late final List<GhId> _participants =
      GithubIds.participants.toList(growable: false);

  @override
  void dispose() {
    _authorTap.dispose();
    super.dispose();
  }

  void _copyVersion() {
    const text = '${BuildData.name} v${BuildData.build}';
    Pfs.copy(text);
    Toast.success('${libL10n.copy}: $text', tag: 'about_copy_ver');
  }

  void _openLicenses() {
    showLicensePage(
      context: context,
      applicationName: BuildData.name,
      applicationVersion: 'v${BuildData.build}',
      applicationIcon: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 48, height: 48, child: UIs.appIcon),
        ),
      ),
      // Not an `AppRoute`, so [NavTargetScope] is read by hand.
      useRootNavigator: NavTargetScope.maybeOf(context) == NavTarget.root,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxWidth = PageColumns.widthFor(
      2,
      padding: kSettingsGridPadding,
      spacing: kSettingsGridSpacing,
    );
    return SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SizedBox.expand(
            child: LayoutBuilder(
              builder: (context, cons) {
                final columns = PageColumns.columnsFor(
                  cons.maxWidth,
                  padding: kSettingsGridPadding,
                  spacing: kSettingsGridSpacing,
                );
                final twoCols = columns >= 2;
                final otherApps = _buildOtherAppsGroup(context);
                final acknowledgements = _buildAcknowledgementsGroup(context);
                final mapData = _buildMapDataGroup(context);

                return SingleChildScrollView(
                  padding: kSettingsGridPadding.copyWith(
                    bottom: kSettingsGridPadding.bottom + bottomInset,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: kSettingsGridSpacing,
                    children: [
                      _buildHeroCard(context),
                      if (twoCols)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: kSettingsGridSpacing,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: kSettingsGridSpacing,
                                children: [otherApps, mapData],
                              ),
                            ),
                            Expanded(child: acknowledgements),
                          ],
                        )
                      else ...[
                        otherApps,
                        acknowledgements,
                        mapData,
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = (MediaQuery.textScalerOf(context).scale(14.0) / 14.0)
        .clamp(1.0, 2.5);

    return CardX(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: LayoutBuilder(
              builder: (context, cons) {
                final innerWidth = cons.maxWidth;
                final effectiveWidth = innerWidth / textScale;
                final centered = effectiveWidth < 400;

                // Reserve enough room for icon + title/version/byline before allowing
                // actions to sit inline on the right; bound the Wrap so long locales
                // wrap neatly instead of crushing `info` or overflowing the Row.
                final minInfoWidth = 210.0 * textScale.clamp(1.0, 1.8);
                final maxActionsWidth = innerWidth - 54.0 - 32.0 - minInfoWidth;
                final inline = effectiveWidth >= 660 && maxActionsWidth >= 220.0;

                final icon = ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(width: 54, height: 54, child: UIs.appIcon),
                );

                final nameAndVer = Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: centered
                      ? WrapAlignment.center
                      : WrapAlignment.start,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const Text(
                      BuildData.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    _buildVersionPill(scheme),
                  ],
                );

                final info = Column(
                  crossAxisAlignment: centered
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    nameAndVer,
                    const SizedBox(height: 5),
                    _buildMadeByLine(scheme, centered: centered),
                  ],
                );

                const actionPadding = EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                );
                const actionRadius = BorderRadius.all(Radius.circular(9));
                final primaryStyle = TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: scheme.primary,
                );
                final secondaryStyle = TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                );

                final actions = Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  alignment: centered
                      ? WrapAlignment.center
                      : inline
                          ? WrapAlignment.end
                          : WrapAlignment.start,
                  children: [
                    Material(
                      color: scheme.primary.withValues(
                        alpha: isDark ? 0.14 : 0.10,
                      ),
                      borderRadius: actionRadius,
                      clipBehavior: Clip.antiAlias,
                      child: Btn.row(
                        onTap: () => _launch(_sponsorUrl),
                        icon: Icon(
                          MingCute.heart_fill,
                          size: 15,
                          color: scheme.primary,
                        ),
                        text: l10n.sponsor,
                        textStyle: primaryStyle,
                        gap: 5,
                        padding: actionPadding,
                        mainAxisSize: MainAxisSize.min,
                        borderRadius: actionRadius,
                      ),
                    ),
                    Btn.row(
                      onTap: () => _launch(Urls.appHelp),
                      icon: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      text: libL10n.feedback,
                      textStyle: secondaryStyle,
                      gap: 5,
                      padding: actionPadding,
                      mainAxisSize: MainAxisSize.min,
                      borderRadius: actionRadius,
                    ),
                    Btn.row(
                      onTap: _openLicenses,
                      icon: Icon(
                        Icons.description_outlined,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      text: libL10n.license,
                      textStyle: secondaryStyle,
                      gap: 5,
                      padding: actionPadding,
                      mainAxisSize: MainAxisSize.min,
                      borderRadius: actionRadius,
                    ),
                  ],
                );

                if (inline) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: 16,
                    children: [
                      icon,
                      Expanded(child: info),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxActionsWidth),
                        child: actions,
                      ),
                    ],
                  );
                }

                if (centered) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const SizedBox(height: 12),
                      info,
                      const SizedBox(height: 12),
                      actions,
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: 14,
                      children: [
                        icon,
                        Expanded(child: info),
                      ],
                    ),
                    const SizedBox(height: 12),
                    actions,
                  ],
                );
              },
            ),
          ),
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
          _buildCommunityBar(
            context,
            scheme,
            isDark: isDark,
            textScale: textScale,
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityBar(
    BuildContext context,
    ColorScheme scheme, {
    required bool isDark,
    required double textScale,
  }) {
    final labelStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: scheme.onSurface,
    );

    Widget buildButton(_CommunityLink link) {
      final fg = (isDark ? link.darkFg : link.lightFg) ?? scheme.onSurface;
      return Btn.row(
        onTap: () => _launch(link.url),
        icon: Icon(link.icon, size: 15, color: fg),
        text: link.name,
        textStyle: labelStyle,
        gap: 6,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.max,
        borderRadius: BorderRadius.zero,
      );
    }

    return Material(
      color: scheme.surfaceContainerHigh.withValues(
        alpha: isDark ? 0.35 : 0.45,
      ),
      child: LayoutBuilder(
        builder: (context, cons) {
          final stacked = cons.maxWidth / textScale < 300;
          if (stacked) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _communityLinks.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: Hairline.thickness,
                      thickness: Hairline.thickness,
                      color: Hairline.color(context),
                    ),
                  buildButton(_communityLinks[i]),
                ],
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _communityLinks.length; i++) ...[
                  if (i > 0)
                    VerticalDivider(
                      width: Hairline.thickness,
                      thickness: Hairline.thickness,
                      indent: 10,
                      endIndent: 10,
                      color: Hairline.color(context),
                    ),
                  Expanded(child: buildButton(_communityLinks[i])),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVersionPill(ColorScheme scheme) {
    return Semantics(
      button: true,
      label: '${libL10n.copy} ${BuildData.name} v${BuildData.build}',
      child: Tooltip(
        message: libL10n.copy,
        excludeFromSemantics: true,
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: _copyVersion,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      'v${BuildData.build}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.primary,
                        fontFamily: 'monospace',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Icon(Icons.copy_rounded, size: 12, color: scheme.primary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMadeByLine(ColorScheme scheme, {required bool centered}) {
    const token = '\u0000';
    final parts = l10n.madeWithLove(token).split(token);
    final baseStyle = TextStyle(
      fontSize: 12.5,
      color: UIs.textGrey.color,
    );
    final linkStyle = baseStyle.copyWith(
      color: scheme.primary,
      fontWeight: FontWeight.w500,
    );

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (parts[i].isNotEmpty) TextSpan(text: parts[i]),
            if (i + 1 < parts.length)
              TextSpan(
                text: 'lollipopkit',
                style: linkStyle,
                mouseCursor: SystemMouseCursors.click,
                recognizer: _authorTap,
              ),
          ],
        ],
      ),
      textAlign: centered ? TextAlign.center : TextAlign.start,
    );
  }

  Widget _buildOtherAppsGroup(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SettingsGroupView(
      SettingsGroup(l10n.aboutOtherApps, [
        for (final app in _otherApps)
          SettingsRow(
            app.name,
            () => ListTile(
              leading: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (isDark ? app.darkFg : app.lightFg).withValues(
                    alpha: isDark ? 0.16 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  app.icon,
                  size: 18,
                  color: isDark ? app.darkFg : app.lightFg,
                ),
              ),
              title: Text(
                app.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                app.desc(),
                style: UIs.text12Grey,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: UIs.textGrey.color,
              ),
              onTap: app.url.launchUrl,
            ),
          ),
      ]),
    );
  }

  Widget _buildAcknowledgementsGroup(BuildContext context) {
    final total = _contributors.length + _participants.length;
    return SettingsGroupView(
      SettingsGroup(
        l10n.aboutAcknowledgements,
        [
          SettingsRow(
            l10n.aboutContributors,
            () => _RotatingChipSection(
              key: const ValueKey('about_contributors_rotator'),
              title: l10n.aboutContributors,
              ids: _contributors,
              urlFor: (id) => id.prsUrl,
              initialDelay: const Duration(seconds: 3),
              interval: const Duration(seconds: 4),
            ),
          ),
          SettingsRow(
            l10n.aboutParticipants,
            () => _RotatingChipSection(
              key: const ValueKey('about_participants_rotator'),
              title: l10n.aboutParticipants,
              ids: _participants,
              urlFor: (id) => id.issuesUrl,
              initialDelay: const Duration(milliseconds: 4800),
              interval: const Duration(milliseconds: 4200),
            ),
          ),
        ],
        right: '$total',
      ),
    );
  }

  Widget _buildMapDataGroup(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mdStyle = MarkdownStyleSheet(
      p: TextStyle(
        fontSize: 12.5,
        height: 1.5,
        color: scheme.onSurfaceVariant,
      ),
    );
    // The DB-IP line is required, not courteous: the city data is a CC BY
    // 4.0 derivative and attribution has to travel with it. Nothing is
    // bundled any more — the download is the whole of it — so this page
    // is not where the licence condition is discharged; the consent
    // dialog carries the manifest's own attribution line, which is the
    // copy that arrives with the data. It is repeated here because that
    // dialog is seen once, and somebody looking for what this app is
    // built on looks at About.
    return SettingsGroupView(
      SettingsGroup(l10n.aboutMapData, [
        SettingsRow(
          'db-ip',
          () => Padding(
            padding: const EdgeInsets.all(13),
            child: SimpleMarkdown(
              styleSheet: mdStyle,
              data:
                  'IP geolocation by [DB-IP](https://db-ip.com), used under '
                  '[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). '
                  'Built into [ipgeo-shards](${Urls.geoDataRepo}), which is where the recipe is.',
            ),
          ),
        ),
        SettingsRow(
          'natural-earth',
          () => Padding(
            padding: const EdgeInsets.all(13),
            child: SimpleMarkdown(
              styleSheet: mdStyle,
              data:
                  'Coastlines from [Natural Earth](https://www.naturalearthdata.com/), '
                  'which is in the public domain. Named as a source, not as an endorsement — '
                  'the project asks that none be implied.',
            ),
          ),
        ),
      ]),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

final class _EdgeFadeState {
  const _EdgeFadeState({this.fadeTop = false, this.fadeBottom = false});

  final bool fadeTop;
  final bool fadeBottom;

  @override
  bool operator ==(Object other) =>
      other is _EdgeFadeState &&
      other.fadeTop == fadeTop &&
      other.fadeBottom == fadeBottom;

  @override
  int get hashCode => Object.hash(fadeTop, fadeBottom);
}

final _edgeFadeProvider = NotifierProvider.autoDispose
    .family<_EdgeFadeNotifier, _EdgeFadeState, Object>(_EdgeFadeNotifier.new);

final class _EdgeFadeNotifier extends Notifier<_EdgeFadeState> {
  _EdgeFadeNotifier(this.key);

  final Object key;

  @override
  _EdgeFadeState build() => const _EdgeFadeState();

  void update({required bool fadeTop, required bool fadeBottom}) {
    if (state.fadeTop == fadeTop && state.fadeBottom == fadeBottom) return;
    state = _EdgeFadeState(fadeTop: fadeTop, fadeBottom: fadeBottom);
  }
}

final class _RotatingChipSection extends ConsumerStatefulWidget {
  const _RotatingChipSection({
    super.key,
    required this.title,
    required this.ids,
    required this.urlFor,
    required this.initialDelay,
    required this.interval,
  });

  final String title;
  final List<GhId> ids;
  final String Function(GhId) urlFor;
  final Duration initialDelay;
  final Duration interval;

  @override
  ConsumerState<_RotatingChipSection> createState() =>
      _RotatingChipSectionState();
}

final class _RotatingChipSectionState
    extends ConsumerState<_RotatingChipSection> {
  final _stateKey = Object();
  final _scrollCtrl = ScrollController();
  Timer? _timer;
  bool _hovered = false;
  bool _pointerDown = false;
  bool _userScrolling = false;
  bool _focused = false;
  bool _animating = false;
  bool _hasRunOnce = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;

  bool get _canAutoScroll =>
      mounted &&
      !_hovered &&
      !_pointerDown &&
      !_userScrolling &&
      !_focused &&
      !_reduceMotion &&
      _tickerEnabled;

  bool _metricsReady(ScrollPosition pos) =>
      pos.hasPixels && pos.hasContentDimensions && pos.hasViewportDimension;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_updateFade);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateFade();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = context.reduceMotion;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (!_canAutoScroll) {
      _cancelTimer();
      if ((_reduceMotion || !_tickerEnabled) &&
          _animating &&
          _scrollCtrl.hasClients) {
        final pos = _scrollCtrl.position;
        if (pos.hasPixels) {
          _scrollCtrl.jumpTo(pos.pixels);
        }
      }
    } else if (_timer == null && !_animating) {
      _schedule(_hasRunOnce ? widget.interval : widget.initialDelay);
    }
  }

  @override
  void dispose() {
    _cancelTimer();
    _scrollCtrl.removeListener(_updateFade);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _schedule(Duration delay) {
    _cancelTimer();
    if (!_canAutoScroll) return;
    _timer = Timer(delay, _tick);
  }

  void _updateFade() {
    if (!mounted || !_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (!_metricsReady(pos)) return;
    final top = pos.pixels > 2.0;
    final bottom =
        pos.maxScrollExtent > 2.0 && pos.pixels < pos.maxScrollExtent - 2.0;
    ref
        .read(_edgeFadeProvider(_stateKey).notifier)
        .update(fadeTop: top, fadeBottom: bottom);
  }

  Future<void> _tick() async {
    _timer = null;
    if (!_canAutoScroll) return;
    if (!_scrollCtrl.hasClients) {
      _schedule(widget.interval);
      return;
    }
    final pos = _scrollCtrl.position;
    if (!_metricsReady(pos) || pos.viewportDimension <= 0) {
      _schedule(widget.interval);
      return;
    }
    if (pos.maxScrollExtent <= 1.0) return;

    final atEnd = pos.pixels >= pos.maxScrollExtent - 2.0;
    final double target;
    final Duration duration;
    if (atEnd) {
      target = 0.0;
      duration = const Duration(milliseconds: 520);
    } else {
      final step = math.min(
        pos.viewportDimension,
        math.max(48.0, pos.viewportDimension * 0.85),
      );
      final raw = (pos.pixels + step).clamp(0.0, pos.maxScrollExtent);
      target = (pos.maxScrollExtent - raw) < 24.0 ? pos.maxScrollExtent : raw;
      duration = const Duration(milliseconds: 650);
    }

    _animating = true;
    _hasRunOnce = true;
    try {
      await _scrollCtrl.animateTo(
        target,
        duration: duration,
        curve: Curves.easeInOutCubic,
      );
    } finally {
      _animating = false;
      if (_canAutoScroll) {
        _schedule(widget.interval);
      }
    }
  }

  bool _onScrollMetrics(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    _updateFade();
    if (_canAutoScroll &&
        _timer == null &&
        !_animating &&
        notification.metrics.maxScrollExtent > 1.0) {
      _schedule(_hasRunOnce ? widget.interval : widget.initialDelay);
    }
    return false;
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null || !_animating) {
        _userScrolling = true;
        _cancelTimer();
      }
    } else if (notification is ScrollEndNotification && _userScrolling) {
      _userScrolling = false;
      if (_canAutoScroll && !_animating) {
        _schedule(widget.interval);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textScale = (MediaQuery.textScalerOf(context).scale(14.0) / 14.0)
        .clamp(1.0, 1.5);
    final boxHeight = _ackBoxBaseHeight * textScale;

    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${widget.ids.length}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: UIs.textGrey.color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (hasFocus) {
              _focused = hasFocus;
              if (hasFocus) {
                _cancelTimer();
              } else if (_canAutoScroll && !_animating) {
                _schedule(widget.interval);
              }
            },
            child: Listener(
              onPointerDown: (_) {
                _pointerDown = true;
                _cancelTimer();
              },
              onPointerUp: (_) {
                _pointerDown = false;
                if (_canAutoScroll && !_animating) {
                  _schedule(widget.interval);
                }
              },
              onPointerCancel: (_) {
                _pointerDown = false;
                if (_canAutoScroll && !_animating) {
                  _schedule(widget.interval);
                }
              },
              child: MouseRegion(
                onEnter: (_) {
                  _hovered = true;
                  _cancelTimer();
                },
                onExit: (_) {
                  _hovered = false;
                  if (_canAutoScroll && !_animating) {
                    _schedule(const Duration(milliseconds: 1200));
                  }
                },
                child: SizedBox(
                  height: boxHeight,
                  child: Consumer(
                    builder: (_, ref, child) {
                      final fade = ref.watch(_edgeFadeProvider(_stateKey));
                      return _EdgeFade(
                        fadeTop: fade.fadeTop,
                        fadeBottom: fade.fadeBottom,
                        child: child!,
                      );
                    },
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(scrollbars: false),
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: _onScrollMetrics,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScrollNotification,
                          child: SingleChildScrollView(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final id in widget.ids)
                                    _GhChip(
                                      label: '@$id',
                                      onTap: () => widget.urlFor(id).launchUrl(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Applies top/bottom alpha edge fades without rebuilding or reparenting its
/// child when fade visibility toggles, and skips compositing when unfaded.
final class _EdgeFade extends SingleChildRenderObjectWidget {
  const _EdgeFade({
    required this.fadeTop,
    required this.fadeBottom,
    required super.child,
  });

  final bool fadeTop;
  final bool fadeBottom;

  @override
  _RenderEdgeFade createRenderObject(BuildContext context) =>
      _RenderEdgeFade(fadeTop, fadeBottom);

  @override
  void updateRenderObject(BuildContext context, _RenderEdgeFade renderObject) {
    renderObject
      ..fadeTop = fadeTop
      ..fadeBottom = fadeBottom;
  }
}

final class _RenderEdgeFade extends RenderProxyBox {
  _RenderEdgeFade(this._fadeTop, this._fadeBottom);

  bool _fadeTop;
  set fadeTop(bool value) {
    if (_fadeTop == value) return;
    _fadeTop = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _fadeBottom;
  set fadeBottom(bool value) {
    if (_fadeBottom == value) return;
    _fadeBottom = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  ShaderMaskLayer? get layer => super.layer as ShaderMaskLayer?;

  @override
  bool get alwaysNeedsCompositing => child != null && (_fadeTop || _fadeBottom);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    if (!_fadeTop && !_fadeBottom) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    assert(needsCompositing);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        _fadeTop ? Colors.transparent : Colors.black,
        Colors.black,
        Colors.black,
        _fadeBottom ? Colors.transparent : Colors.black,
      ],
      stops: const [0.0, 0.14, 0.86, 1.0],
    ).createShader(Offset.zero & size);
    layer ??= ShaderMaskLayer();
    layer!
      ..shader = shader
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    context.pushLayer(layer!, super.paint, offset);
  }
}

final class _GhChip extends StatelessWidget {
  const _GhChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(999);
    return Semantics(
      button: true,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
