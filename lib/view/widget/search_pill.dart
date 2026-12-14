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
    this.compact = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;

  /// Also called with `''` when the field is cleared.
  final ValueChanged<String> onChanged;

  /// Slimmer height and icon metrics for embedding inside a 46px toolbar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = ComponentStyles.of(context).search;
    final iconColor = style.iconColor ?? UIs.textGrey.color;
    final text = TextStyle(
      fontSize: compact ? 12.5 : 13,
      color: style.textColor,
    );

    return Container(
      constraints: BoxConstraints(
        minHeight: style.height ?? (compact ? 30 : 36),
      ),
      padding:
          style.padding ??
          EdgeInsets.only(left: compact ? 10 : 11, right: 4),
      decoration: ShapeDecoration(
        shape: style.shape(const StadiumBorder()),
        color: style.backgroundColor ?? scheme.surfaceContainer,
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: compact ? 15 : 17, color: iconColor),
          SizedBox(width: compact ? 6 : 7),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: text,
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
            builder: (_, value, _) => value.text.isEmpty
                ? UIs.placeholder
                : Btn.icon(
                    text: libL10n.clear,
                    padding: compact ? const EdgeInsets.all(4) : null,
                    icon: Icon(
                      Icons.close,
                      size: compact ? 14 : 16,
                      color: iconColor,
                    ),
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
