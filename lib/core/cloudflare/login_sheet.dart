import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shows a cancellable bottom sheet while opening [loginUrl] in the system
/// browser and awaiting [waitForTokens] from Cloudflare's transfer service.
///
/// Closes itself automatically as soon as [waitForTokens] resolves or [cancel]
/// fires. Returns the [CloudflareTokens] on success, or throws a typed
/// [CloudflareAccessErr] on cancellation, timeout, or transfer error.
Future<CloudflareTokens> showCloudflareLoginSheet({
  required String host,
  required String loginUrl,
  required CloudflareAccessApp app,
  required Future<CloudflareTokens> Function() waitForTokens,
  required void Function() cancelLogin,
  required DialCancel cancel,
  BuildContext? contextOverride,
}) async {
  cancel.throwIfCancelled();
  final context = contextOverride ?? AppNavigator.context;
  if (context == null || !context.mounted) {
    cancelLogin();
    throw CloudflareAccessErr(
      type: CloudflareAccessErrType.loginRequired,
      message: l10n.cloudflareSignInRequired,
      host: host,
    );
  }

  final uri = Uri.tryParse(loginUrl);
  if (uri == null || !uri.isScheme('https') || uri.host.isEmpty) {
    cancelLogin();
    throw CloudflareAccessErr(
      type: CloudflareAccessErrType.invalidHost,
      message: 'Invalid Cloudflare Access login URL',
      host: host,
    );
  }
  Future<void> openBrowser() async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e, s) {
      Loggers.app.warning('Failed to launch Cloudflare login URL', e, s);
    }
  }

  final outcome = Completer<CloudflareTokens>();
  // Prevent unhandled async error reports if `waitForTokens` or `cancel`
  // completes `outcome` before `return outcome.future` is reached.
  outcome.future.ignore();
  void Function()? closeSheet;
  void Function()? disposeCancel;
  var sheetClosed = false;

  void finishError(Object error, StackTrace stack) {
    if (!outcome.isCompleted) outcome.completeError(error, stack);
    if (!sheetClosed) closeSheet?.call();
  }

  void finishSuccess(CloudflareTokens tokens) {
    if (!outcome.isCompleted) outcome.complete(tokens);
    if (!sheetClosed) closeSheet?.call();
  }

  // Launch the browser immediately and begin polling in parallel.
  unawaited(openBrowser());
  unawaited(
    waitForTokens().then(
      finishSuccess,
      onError: (Object error, StackTrace stack) {
        if (error is CloudflareBridgeError) {
          finishError(
            CloudflareAccessErr.fromBridge(error, host: host),
            stack,
          );
        } else {
          finishError(error, stack);
        }
      },
    ),
  );

  disposeCancel = cancel.listen(() {
    cancelLogin();
    finishError(
      const DialCancelledException(),
      StackTrace.current,
    );
  });

  try {
    await context.showSheet<void>(
      title: l10n.cloudflareSignInTitle,
      onShown: (close) {
        closeSheet = close;
        if (outcome.isCompleted) close();
      },
      childBuilder: (dialogContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardX(
            child: ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: Text(host),
              subtitle: Text(app.authDomain, style: UIs.text13Grey),
            ),
          ),
          UIs.height13,
          Row(
            children: [
              const SizedLoading(25, builder: SizedLoading.circularBuilder),
              UIs.width13,
              Expanded(
                child: Text(
                  dialogContext.l10n.cloudflareWaitingLogin,
                  style: UIs.text13Grey,
                ),
              ),
            ],
          ),
          UIs.height13,
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: openBrowser,
                  icon: const Icon(Icons.open_in_browser, size: 18),
                  label: Text(dialogContext.l10n.cloudflareOpenBrowser),
                ),
              ),
              UIs.width7,
              Btn.icon(
                icon: const Icon(Icons.copy, size: 18),
                text: libL10n.copy,
                onTap: () => Pfs.copy(loginUrl),
              ),
            ],
          ),
        ],
      ),
      actionsBuilder: (dialogContext) => [
        Btn.cancel(
          onTap: () {
            cancelLogin();
            dialogContext.popSheet();
          },
        ),
      ],
    );
  } finally {
    sheetClosed = true;
    disposeCancel();
  }

  if (!outcome.isCompleted) {
    cancelLogin();
    outcome.completeError(
      CloudflareAccessErr(
        type: CloudflareAccessErrType.loginCancelled,
        message: 'Cloudflare Access sign-in cancelled',
        host: host,
      ),
      StackTrace.current,
    );
  }
  return outcome.future;
}
