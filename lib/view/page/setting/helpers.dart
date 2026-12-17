import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';

final class _HostRefreshNotifier extends Notifier<int> {
  _HostRefreshNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  int build() => 0;

  void bump() => state++;
}

final _hostRefreshProvider = NotifierProvider.autoDispose
    .family<_HostRefreshNotifier, int, Object>(_HostRefreshNotifier.new);

/// Bounded single-line value text for [ListTile.trailing] in settings rows,
/// preventing long filenames or user-entered values from consuming the tile width.
Widget settingTrailingText(
  String text, {
  TextStyle? style,
  double maxWidth = 180,
}) => LayoutBuilder(
  builder: (_, cons) {
    final cap = cons.maxWidth.isFinite
        ? math.min(maxWidth, cons.maxWidth * 0.4)
        : maxWidth;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: cap),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ?? UIs.text15,
      ),
    );
  },
);

/// A settings [ListTile] whose [control] sits in [ListTile.trailing] when the
/// row has room and drops into [ListTile.subtitle] on narrow widths.
Widget responsiveSettingTile({
  required Widget leading,
  required Widget title,
  required Widget control,
  double minTrailingWidth = 360,
}) => LayoutBuilder(
  builder: (_, cons) {
    if (cons.maxWidth < minTrailingWidth) {
      return ListTile(
        leading: leading,
        title: title,
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 7),
          // Unwrap ListTile.subtitle's tight width so shrink-wrapping controls
          // like SegmentedTabs keep their natural width instead of stretching.
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: control,
          ),
        ),
      );
    }
    return ListTile(leading: leading, title: title, trailing: control);
  },
);

/// Shared state and sheet helpers exposed by [AppSettingsPage] to its
/// standalone section libraries without circular imports.
abstract class AppSettingsHost<W extends ConsumerStatefulWidget>
    extends ConsumerState<W> {
  SettingStore get setting => Stores.setting;

  String? get savedCrashReport;
  void clearSavedCrashReport();

  bool? get bioAuthAvail;

  TextEditingController get serverLogoCtrl;
  TextEditingController get serverMarkCtrl;

  final _hostRefreshKey = Object();

  /// Watches host-level refresh signals in subclasses that rely on the default
  /// [refresh] implementation.
  void watchHostRefresh() => ref.watch(_hostRefreshProvider(_hostRefreshKey));

  /// Redraws after something a listenable does not cover.
  ///
  /// The Linux page reads `Rootfs.profiles`, which is built by scanning a
  /// directory rather than from a store key, so nothing notifies when an
  /// install or a removal changes it.
  void refresh() {
    if (!mounted) return;
    ref.read(_hostRefreshProvider(_hostRefreshKey).notifier).bump();
  }

  Future<void> showTextSettingSheet({
    required String title,
    required String initialValue,
    required String label,
    required String hint,
    required IconData icon,
    required ValueChanged<String> onSave,
    bool suggestion = false,
  }) async {
    final ctrl = TextEditingController(text: initialValue);

    void save() {
      onSave(ctrl.text.trim());
      context.popSheet();
    }

    await context.showSheet<bool>(
      title: title,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          autoFocus: true,
          label: label,
          hint: hint,
          icon: icon,
          suggestion: suggestion,
          onSubmitted: (_) => save(),
        ),
      ),
      actions: Btn.ok(onTap: save).toList,
    );
  }
}
