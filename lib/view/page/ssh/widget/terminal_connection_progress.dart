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
  });

  final TerminalConnectionStep step;
  final String? failureDetail;
  final VoidCallback onRetry;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          color: scheme.surfaceContainerHigh,
          elevation: 6,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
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
                            : const SizedLoading(
                                20,
                                key: ValueKey('busy'),
                                padding: 0,
                                builder: SizedLoading.circularBuilder,
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            libL10n.terminal,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              detail,
                              key: ValueKey(detail),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: failed ? scheme.error : null,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (failed && failureDetail != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    failureDetail!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (failed) ...[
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
                          Btn.text(
                            onTap: onSecondaryAction,
                            text: secondaryActionLabel!,
                          ),
                        Btn.row(
                          mainAxisSize: MainAxisSize.min,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          onTap: onRetry,
                          icon: Icon(
                            Icons.refresh,
                            size: 18,
                            color: scheme.primary,
                          ),
                          text: libL10n.retry,
                          textStyle: TextStyle(color: scheme.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
