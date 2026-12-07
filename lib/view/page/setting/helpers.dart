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
  }) {
    return Future<void>.sync(
      () => withTextFieldController((ctrl) async {
        ctrl.text = initialValue;

        void save() {
          onSave(ctrl.text.trim());
          context.popSheet();
        }

        await context.showSheet<bool>(
          title: title,
          child: Input(
            controller: ctrl,
            autoFocus: true,
            label: label,
            hint: hint,
            icon: icon,
            suggestion: suggestion,
            onSubmitted: (_) => save(),
          ),
          actions: Btn.ok(onTap: save).toList,
        );
      }),
    );
  }

  /// Frees a sheet's controller once its route has finished leaving.
  ///
  /// A second is far longer than any sheet transition and costs a controller
  /// held that much longer; the alternative is delaying the caller, and what
  /// follows this is a download.
  void disposeAfterExit(TextEditingController ctrl) {
    Future.delayed(const Duration(seconds: 1), ctrl.dispose);
  }
}
