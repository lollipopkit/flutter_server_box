import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// A thin bar that says something is happening, and how far along when that is
/// known.
///
/// Two states in one widget because a download has both: bytes arriving with a
/// `Content-Length` are a fraction, bytes arriving without one are not, and the
/// parse that follows them never is. A bar that changed shape between the two
/// would read as two different things happening.
///
/// Not `LinearProgressIndicator`: its indeterminate form is a short segment
/// travelling left to right, which reads as motion across a track. This one
/// grows and shrinks from the same edge the determinate form fills from, so
/// the two forms are the same picture with the length either measured or not.
class ProgressLine extends StatefulWidget {
  const ProgressLine({super.key, this.value, this.height = 3});

  /// How far along, or null while there is no measure of it.
  ///
  /// Clamped rather than asserted: a server that reports a length and then
  /// sends more is a real thing, and a bar is not worth an exception.
  final double? value;

  final double height;

  @override
  State<ProgressLine> createState() => _ProgressLineState();
}

class _ProgressLineState extends State<ProgressLine>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _length;

  double? get _finiteValue => switch (widget.value) {
    final v? when v.isFinite => v.clamp(0.0, 1.0),
    _ => null,
  };

  AnimationController _ensureController() {
    final existing = _controller;
    if (existing != null) return existing;
    final ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _controller = ctrl;
    _length = Tween<double>(begin: 0.12, end: 1).animate(
      CurvedAnimation(parent: ctrl, curve: Curves.easeInOut),
    );
    return ctrl;
  }

  /// Whether the unmeasured length is moving, which it is only while there is
  /// no measure and the device has not asked for less movement.
  ///
  /// Here rather than in `initState`: the second half needs a context.
  void _syncLoop() {
    final loop = _finiteValue == null && !context.reduceMotion;
    if (loop) {
      final ctrl = _ensureController();
      if (!ctrl.isAnimating) ctrl.repeat(reverse: true);
    } else {
      _controller?.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(ProgressLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncLoop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(widget.height);
    final value = _finiteValue;

    return Semantics(
      value: value == null ? null : '${(value * 100).round()}%',
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: widget.height,
          child: ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: Align(
              alignment: Alignment.centerLeft,
              child: switch (value) {
                // Measured: animated to the new length rather than jumped, so a
                // download reporting in chunks reads as one movement.
                final v? => TweenAnimationBuilder<double>(
                  tween: Tween(end: v),
                  duration: Durations.short4,
                  curve: Curves.easeOut,
                  builder: (context, length, _) =>
                      _Bar(length: length, color: scheme.primary),
                ),
                // With less movement asked for, the whole track in a fainter
                // colour: any shorter length held still would read as a measure.
                null when context.reduceMotion => _Bar(
                  length: 1,
                  color: scheme.primary.withValues(alpha: 0.4),
                ),
                null => AnimatedBuilder(
                  animation: () {
                    _ensureController();
                    return _length!;
                  }(),
                  builder: (context, _) =>
                      _Bar(length: _length!.value, color: scheme.primary),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.length, required this.color});

  final double length;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // The height too: the track hands its bar a loose height, and a
    // childless box takes the least it may — none, a bar nobody can see.
    return FractionallySizedBox(
      widthFactor: length,
      heightFactor: 1,
      child: ColoredBox(color: color),
    );
  }
}
