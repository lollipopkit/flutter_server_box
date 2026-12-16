import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// The filter field over an admin list (processes, services, scheduled tasks),
/// styled by the theme's `ComponentStyles.search` as the settings search is.
class SearchPill extends StatelessWidget {
  const SearchPill({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.autocorrect = false,
    this.enableSuggestions,
    this.onClear,
    this.emptyTrailing,
    this.compact = false,
  });

  final TextEditingController controller;
  final String hint;

  /// Also called with `''` when the field is cleared.
  final ValueChanged<String> onChanged;

  final FocusNode? focusNode;
  final bool autofocus;
  final bool autocorrect;

  /// Defaults to [PrefProps.imeSuggestions] (falling back to `true`), matching
  /// `fl_lib`'s [Input].
  final bool? enableSuggestions;

  /// Optional custom clear handler; defaults to clearing [controller] and
  /// invoking [onChanged] with `''`.
  final VoidCallback? onClear;

  /// Optional widget rendered on the trailing edge while [controller] is empty
  /// (e.g. a desktop keyboard shortcut chord).
  final Widget? emptyTrailing;

  /// Slimmer height and icon metrics for embedding inside a 46px toolbar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = ComponentStyles.of(context).search;
    final iconColor = style.iconColor ?? UIs.textGrey.color;
    final text = TextStyle(
      fontSize: compact ? 12.5 : 13,
      height: 1,
      color: style.textColor,
    );

    return Material(
      shape: style.shape(const StadiumBorder()),
      color: style.backgroundColor ?? scheme.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: style.height ?? (compact ? 30 : 36),
        ),
        child: Padding(
          padding:
              style.padding ??
              EdgeInsets.only(left: compact ? 10 : 11, right: 4),
          child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.search, size: compact ? 15 : 17, color: iconColor),
          SizedBox(width: compact ? 6 : 7),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              autocorrect: autocorrect,
              enableSuggestions:
                  enableSuggestions ?? PrefProps.imeSuggestions.get() ?? true,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: text,
              strutStyle: StrutStyle.disabled,
              decoration: bareInputDecoration(
                isCollapsed: true,
                hintText: hint,
                hintStyle: text.copyWith(
                  color: style.hintColor ?? UIs.textGrey.color,
                ),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, value, _) {
              if (value.text.isEmpty) {
                return emptyTrailing ?? UIs.placeholder;
              }
              return Btn.icon(
                text: libL10n.clear,
                padding: EdgeInsets.all(compact ? 4 : 6),
                icon: Icon(
                  Icons.close,
                  size: compact ? 14 : 16,
                  color: iconColor,
                ),
                onTap: () {
                  if (onClear != null) {
                    onClear!();
                  } else {
                    controller.clear();
                    onChanged('');
                  }
                },
              );
            },
          ),
        ],
      ),
        ),
      ),
    );
  }
}
