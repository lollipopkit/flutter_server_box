import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/app/menu/container.dart';
import 'package:server_box/data/model/container/image.dart';
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/data/model/container/type.dart';

typedef ContainerItemTrailingBuilder = Widget Function(ContainerPs item);
typedef ContainerImageTrailingBuilder = Widget Function(ContainerImg image);
typedef ContainerQuickActionHandler =
    void Function(ContainerMenu action, ContainerPs item);

const containerColMenu = 24.0;
const containerColGap = 13.0;

/// Keeps the list off the window edges, and off a 27-inch monitor's middle.
double containerResourceGutter(double maxWidth) =>
    maxWidth > 1226 ? (maxWidth - 1200) / 2 : 13.0;

Color containerHairlineOf(BuildContext context) =>
    context.theme.colorScheme.outlineVariant.withValues(alpha: 0.35);

TextStyle containerMonoGrey(double size) => TextStyle(
  fontFamily: 'monospace',
  fontSize: size,
  color: UIs.textGrey.color,
);

/// Displays the output of a running container command without allowing a long
/// log to consume the page's remaining layout space.
class ContainerRunLogView extends StatelessWidget {
  final String log;

  const ContainerRunLogView({required this.log, super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Center(
            child: SizedLoading(
              36,
              padding: 0,
              builder: SizedLoading.circularBuilder,
            ),
          ),
          UIs.height13,
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: SingleChildScrollView(
              key: const ValueKey('container-run-log-scroll'),
              reverse: true,
              child: SizedBox(
                width: double.infinity,
                child: Text(log),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The same gutter as the lists below it, for chrome that has to line up with
/// them — the runtime summary and the tab selector.
class ContainerGutter extends StatelessWidget {
  final Widget child;

  const ContainerGutter({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: containerResourceGutter(constraints.maxWidth),
        ),
        child: child,
      ),
    );
  }
}

class ContainerResourceList extends StatelessWidget {
  final List<Widget> children;

  const ContainerResourceList({required this.children, super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final horizontal = containerResourceGutter(constraints.maxWidth);
        return ListView(
          padding: EdgeInsets.fromLTRB(horizontal, 13, horizontal, 96),
          children: children,
        );
      },
    );
  }
}

class ContainerResourceBuilderList extends StatelessWidget {
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  const ContainerResourceBuilderList({
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final horizontal = containerResourceGutter(constraints.maxWidth);
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(horizontal, 13, horizontal, 96),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}

/// Renders one virtualized slice of a shared card container so lazy
/// [ContainerResourceBuilderList] lists keep the single-card look.
class ContainerRowCardSegment extends StatelessWidget {
  final int index;
  final int itemCount;
  final Widget child;

  const ContainerRowCardSegment({
    required this.index,
    required this.itemCount,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final first = index == 0;
    final last = index == itemCount - 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(4, first ? 4 : 0, 4, last ? 4 : 0),
      child: Material(
        color:
            context.theme.cardTheme.color ??
            context.theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.vertical(
          top: first ? const Radius.circular(13) : Radius.zero,
          bottom: last ? const Radius.circular(13) : Radius.zero,
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// The runtime and its totals, above whatever tab is showing: one line where
/// there is room, two where there is not.
///
/// Not a card. It labels the table under it and the bar over it, and a card
/// here read as a third thing to get past before reaching the list the page
/// exists for.
///
/// The title is the runtime rather than the page. The bar already says
/// Container, and what the icon, the version and the counts all belong to is
/// Docker.
class ContainerRuntimeHeader extends StatelessWidget {
  final ContainerType type;
  final String? version;

  /// `3 running · 1 stopped · 12 images · 809 MB`, assembled by the page,
  /// which is what knows which of those it has.
  final String summary;

  /// What survives when the line has to fold. Narrow drops the totals that do
  /// not fit rather than wrapping them onto a third line.
  final String compactSummary;

  /// Container / Image / Settings. Built here rather than passed in, because
  /// only this widget knows whether the line folded — and a selector sharing a
  /// line sizes to its labels while one with a row to itself spreads across
  /// it.
  final Widget Function(bool expand) selector;

  const ContainerRuntimeHeader({
    required this.type,
    required this.version,
    required this.summary,
    required this.compactSummary,
    required this.selector,
    super.key,
  });

  /// Below this the line cannot hold the counts and the selector at once.
  static const wideWidth = 620.0;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final icon = Icon(_runtimeIcon(type), size: 19, color: scheme.primary);
    final title = Text(
      type.name.capitalize,
      style: const TextStyle(fontWeight: FontWeight.w500),
    );

    return LayoutBuilder(
      builder: (_, constraints) {
        if (constraints.maxWidth < wideWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  icon,
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        Text(
                          compactSummary,
                          key: const ValueKey('container-runtime-summary'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              UIs.height13,
              selector(true),
            ],
          );
        }

        return Row(
          children: [
            icon,
            const SizedBox(width: 9),
            title,
            const SizedBox(width: 9),
            Text(version ?? libL10n.unknown, style: containerMonoGrey(12)),
            const SizedBox(width: 9),
            Container(
              width: 1,
              height: 15,
              color: containerHairlineOf(context),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                summary,
                key: const ValueKey('container-runtime-summary'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: UIs.textGrey.color),
              ),
            ),
            const SizedBox(width: 9),
            selector(false),
          ],
        );
      },
    );
  }
}

class EmptyResourceCard extends StatelessWidget {
  final IconData icon;
  final String message;

  const EmptyResourceCard({
    required this.icon,
    required this.message,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 30),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: context.theme.colorScheme.onSurfaceVariant,
            ),
            UIs.height13,
            Text(message, textAlign: TextAlign.center, style: UIs.text13Grey),
          ],
        ),
      ),
    );
  }
}

IconData _runtimeIcon(ContainerType type) => switch (type) {
  ContainerType.docker => IonIcons.logo_docker,
  ContainerType.podman => OctIcons.container,
};
