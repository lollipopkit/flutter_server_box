import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';

enum TerminalConnectionStep {
  connecting,
  openingShell,
  ready,
  connectionFailed,
  shellFailed,
}

/// Shows only the foreground terminal's connection, not the server's status poll.
class TerminalConnectionProgress extends StatelessWidget {
  const TerminalConnectionProgress({
    super.key,
    required this.step,
    this.failureDetail,
    required this.onRetry,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.foregroundColor,
  });

  final TerminalConnectionStep step;
  final String? failureDetail;
  final VoidCallback onRetry;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final failed =
        step == TerminalConnectionStep.connectionFailed ||
        step == TerminalConnectionStep.shellFailed;
    final detail = switch (step) {
      TerminalConnectionStep.connecting => context.l10n.connecting,
      TerminalConnectionStep.openingShell => context.l10n.userOpenShell,
      TerminalConnectionStep.ready => libL10n.success,
      TerminalConnectionStep.connectionFailed =>
        '${context.l10n.connect} · ${libL10n.fail}',
      TerminalConnectionStep.shellFailed =>
        '${context.l10n.userOpenShell} · ${libL10n.fail}',
    };

    final labelStyle = textTheme.labelMedium?.copyWith(color: foregroundColor);
    final detailStyle = textTheme.bodyMedium?.copyWith(
      color: failed ? scheme.error : foregroundColor,
    );
    final failureStyle = textTheme.bodySmall?.copyWith(
      color: foregroundColor?.withValues(alpha: 0.78),
    );

    final header = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 20,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: failed
                ? Icon(
                    Icons.error_outline,
                    key: const ValueKey('failed'),
                    size: 20,
                    color: scheme.error,
                  )
                : CircularProgressIndicator(
                    key: const ValueKey('busy'),
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(libL10n.terminal, style: labelStyle),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  detail,
                  key: ValueKey(detail),
                  style: detailStyle,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  if (failureDetail != null) ...[
                    const SizedBox(height: 10),
                    Text(failureDetail!, style: failureStyle),
                  ],
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (secondaryActionLabel != null &&
                            onSecondaryAction != null)
                          TextButton(
                            onPressed: onSecondaryAction,
                            child: Text(secondaryActionLabel!),
                          ),
                        TextButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(libL10n.retry),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : header,
      ),
    );
  }
}
