import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final class UnixPermOp {
  final bool r;
  final bool w;
  final bool x;

  const UnixPermOp({required this.r, required this.w, required this.x});

  UnixPermOp copyWith({bool? r, bool? w, bool? x}) {
    return UnixPermOp(r: r ?? this.r, w: w ?? this.w, x: x ?? this.x);
  }

  int get value {
    return (r ? 4 : 0) + (w ? 2 : 0) + (x ? 1 : 0);
  }
}

enum UnixPermScope {
  user,
  group,
  other;

  String get title {
    return switch (this) {
      user => 'User',
      group => 'Group',
      other => 'Other',
    };
  }
}

final class UnixPerm {
  final UnixPermOp user;
  final UnixPermOp group;
  final UnixPermOp other;

  const UnixPerm({
    required this.user,
    required this.group,
    required this.other,
  });

  UnixPerm copyWith({UnixPermOp? user, UnixPermOp? group, UnixPermOp? other}) {
    return UnixPerm(
      user: user ?? this.user,
      group: group ?? this.group,
      other: other ?? this.other,
    );
  }

  UnixPerm copyWithScope(UnixPermScope scope, UnixPermOp rwx) {
    switch (scope) {
      case UnixPermScope.user:
        return copyWith(user: rwx);
      case UnixPermScope.group:
        return copyWith(group: rwx);
      case UnixPermScope.other:
        return copyWith(other: rwx);
    }
  }

  /// eg.: 744
  String get perm {
    return '${user.value}${group.value}${other.value}';
  }

  /// The nine bits this editor shows, as an octal number.
  ///
  /// [valueWith] is what a caller wants: on its own this would clear setuid,
  /// setgid and sticky on anything it was applied to.
  int get value => (user.value << 6) | (group.value << 3) | other.value;

  /// These nine bits, with everything above them taken from [original].
  ///
  /// The editor cannot show setuid, setgid or sticky, so it must not be able
  /// to clear them: toggling group-write on `/usr/bin/sudo` used to send
  /// `0o775` and drop the setuid bit, with nothing on screen saying so.
  int valueWith(int original) => (original & ~0x1FF) | value;

  /// The nine low bits of [mode]; anything above them — setuid, sticky, the
  /// type — is left alone rather than shown as something this editor could
  /// change.
  factory UnixPerm.fromValue(int mode) => UnixPerm(
    user: _op(mode >> 6),
    group: _op(mode >> 3),
    other: _op(mode),
  );

  static UnixPermOp _op(int bits) =>
      UnixPermOp(r: bits & 4 != 0, w: bits & 2 != 0, x: bits & 1 != 0);

  static UnixPerm get empty => const UnixPerm(
    user: UnixPermOp(r: false, w: false, x: false),
    group: UnixPermOp(r: false, w: false, x: false),
    other: UnixPermOp(r: false, w: false, x: false),
  );
}

final _unixPermProvider = NotifierProvider.autoDispose
    .family<_UnixPermNotifier, UnixPerm, (Object, UnixPerm)>(
      _UnixPermNotifier.new,
    );

final class _UnixPermNotifier extends Notifier<UnixPerm> {
  _UnixPermNotifier(this._arg);

  final (Object, UnixPerm) _arg;

  @override
  UnixPerm build() => _arg.$2;

  UnixPerm setScope(UnixPermScope scope, UnixPermOp rwx) {
    final next = state.copyWithScope(scope, rwx);
    state = next;
    return next;
  }
}

final class UnixPermEditor extends ConsumerStatefulWidget {
  final UnixPerm perm;
  final void Function(UnixPerm) onChanged;

  const UnixPermEditor({
    super.key,
    required this.perm,
    required this.onChanged,
  });

  @override
  ConsumerState<UnixPermEditor> createState() => _UnixPermEditorState();
}

final class _UnixPermEditorState extends ConsumerState<UnixPermEditor> {
  late final _stateKey = (Object(), widget.perm);

  @override
  Widget build(BuildContext context) {
    final perm = ref.watch(_unixPermProvider(_stateKey));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Text('Read'),
            Text('Writ'), // Keep it short to fit UI
            Text('Exec'),
          ],
        ).paddingOnly(left: 13),
        UIs.height7,
        _buildRow(UnixPermScope.user, perm.user),
        _buildRow(UnixPermScope.group, perm.group),
        _buildRow(UnixPermScope.other, perm.other),
      ],
    );
  }

  Widget _buildRow(UnixPermScope scope, UnixPermOp rwx) {
    void update(UnixPermOp nextOp) {
      final updated = ref
          .read(_unixPermProvider(_stateKey).notifier)
          .setScope(scope, nextOp);
      widget.onChanged(updated);
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(width: 7, child: Text(scope.title)),
        _buildSwitch(rwx.r, (v) => update(rwx.copyWith(r: v))),
        _buildSwitch(rwx.w, (v) => update(rwx.copyWith(w: v))),
        _buildSwitch(rwx.x, (v) => update(rwx.copyWith(x: v))),
      ],
    );
  }

  Widget _buildSwitch(bool value, void Function(bool) onChanged) {
    return SwitchX(value: value, onChanged: onChanged);
  }
}
