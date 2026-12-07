import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/container/image.dart';
import 'package:server_box/view/page/container/resource_common.dart';

/// The image list, laid out like the container table beside it: one card, a
/// column header where the columns fit, and no rule between rows.
///
/// Still built lazily rather than as one Column — an image store with two
/// hundred entries in it is normal, and only the rows on screen are worth
/// building.
///
/// The runtime summary above it belongs to the page rather than to this view:
/// it is the same header on every tab. See [ContainerRuntimeHeader].
class ContainerImagesView extends StatelessWidget {
  final List<ContainerImg> images;
  final ContainerImageTrailingBuilder trailingBuilder;

  const ContainerImagesView({
    required this.images,
    required this.trailingBuilder,
    super.key,
  });

  /// Below this the size and age columns leave the reference nothing, and the
  /// age folds under it instead.
  static const wideWidth = 620.0;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return ContainerResourceList(
        children: [
          EmptyResourceCard(
            icon: MingCute.clapperboard_line,
            message: context.libL10n.empty,
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final wide = constraints.maxWidth >= wideWidth;
        final headerCount = wide ? 1 : 0;
        return ContainerResourceBuilderList(
          itemCount: images.length + headerCount,
          itemBuilder: (context, index) => _ImageRowCardSegment(
            index: index,
            itemCount: images.length + headerCount,
            child: wide && index == 0
                ? const _ImageColumnHeader()
                : _ContainerImageRow(
                    index: index - headerCount,
                    image: images[index - headerCount],
                    trailing: trailingBuilder(images[index - headerCount]),
                    wide: wide,
                  ),
          ),
        );
      },
    );
  }
}

class _ImageRowCardSegment extends StatelessWidget {
  final int index;
  final int itemCount;
  final Widget child;

  const _ImageRowCardSegment({
    required this.index,
    required this.itemCount,
    required this.child,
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

/// Image columns, sized the way the container table's are and for the same
/// reason: a size is worth comparing down the page, and it can only be
/// compared if it starts in the same place on every row.
const _kColImgSize = 88.0;
const _kColImgCreated = 140.0;

Widget _imageLine({
  required Widget name,
  required Widget size,
  required Widget created,
  required Widget menu,
  required bool wide,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: name),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColImgSize, child: size),
      if (wide) ...[
        const SizedBox(width: containerColGap),
        SizedBox(width: _kColImgCreated, child: created),
      ],
      const SizedBox(width: containerColGap),
      SizedBox(width: containerColMenu, child: menu),
    ],
  );
}

class _ImageColumnHeader extends StatelessWidget {
  const _ImageColumnHeader();

  @override
  Widget build(BuildContext context) {
    Widget label(String text, {bool trailing = true}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: trailing ? TextAlign.end : TextAlign.start,
      style: UIs.text11Grey,
    );

    return Container(
      key: const ValueKey('image-table-header'),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: containerHairlineOf(context))),
      ),
      child: _imageLine(
        wide: true,
        name: label(libL10n.name, trailing: false),
        size: label(libL10n.size),
        created: label(libL10n.time),
        menu: const SizedBox.shrink(),
      ),
    );
  }
}

/// One image: its reference and id, with size and age in their own columns
/// where there is room and folded under the name where there is not.
///
/// No leading icon. Every row of this list would carry the same one, and what
/// distinguishes a row — being unused, being dangling — is already a badge
/// beside the name.
class _ContainerImageRow extends StatelessWidget {
  final int index;
  final ContainerImg image;
  final Widget trailing;
  final bool wide;

  const _ContainerImageRow({
    required this.index,
    required this.image,
    required this.trailing,
    required this.wide,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final id = image.id ?? image.reference;
    final created = _imageCreatedLabel(image, Localizations.localeOf(context));
    final shortId = _shortId(image.id) ?? libL10n.unknown;
    final unused = image.isUnused;

    final sizeText = Text(
      image.size ?? '—',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontSize: 13,
        color: unused ? UIs.textGrey.color : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    // The menu sits in the outer row so its tap padding overlaps the row's
    // rather than adding to it — the same reason the container row does it.
    return KeyedSubtree(
      key: ValueKey('image-row-${wide ? 'wide' : 'compact'}-$index-$id'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 9, 5, 9),
        child: _imageLine(
          wide: wide,
          name: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      image.reference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: unused ? scheme.onSurfaceVariant : null,
                      ),
                    ),
                  ),
                  if (image.isDangling) ...[
                    UIs.width7,
                    _ImageBadge(label: context.l10n.dangling),
                  ] else if (unused) ...[
                    UIs.width7,
                    _ImageBadge(label: context.l10n.unused),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                wide || created == null ? shortId : '$shortId · $created',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: containerMonoGrey(11),
              ),
            ],
          ),
          size: sizeText,
          created: Text(
            created ?? '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: UIs.text11Grey.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          menu: trailing,
        ),
      ),
    );
  }
}

class _ImageBadge extends StatelessWidget {
  final String label;

  const _ImageBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: UIs.text11.copyWith(color: scheme.onTertiaryContainer),
      ),
    );
  }
}

String? _shortId(String? id) {
  if (id == null || id.isEmpty) return null;
  final normalized = id.startsWith('sha256:') ? id.substring(7) : id;
  if (normalized.length <= 12) return normalized;
  return normalized.substring(0, 12);
}

/// Docker's own creation text when it printed one, else Podman's time.
String? _imageCreatedLabel(ContainerImg image, Locale locale) =>
    image.createdAt ?? _formatUnixDate(image.created, locale);

String? _formatUnixDate(int? seconds, Locale locale) {
  if (seconds == null || seconds <= 0) return null;
  final date = DateTime.fromMillisecondsSinceEpoch(
    seconds * 1000,
    isUtc: true,
  ).toLocal();
  return DateFormat.yMd(locale.toLanguageTag()).format(date);
}
