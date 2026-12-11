import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/bmc.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/utils/cert_fingerprint.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/bmc.dart'
    show BmcError, CertInfo, bmcFetchServerCert;

/// Shows a certificate the system does not trust — a PVE node's, a BMC's, a
/// monitor agent's own — and answers whether the user accepts it.
///
/// [previous] is the fingerprint accepted before, when this one replaces it;
/// [source] the `host:port` it was read from, where the user typed that.
/// [reconnects] says whether accepting connects again at once, which the
/// button says. The dialog only answers; the caller pins the certificate.
Future<bool> showCertTrustSheet(
  BuildContext context, {
  required CertInfo cert,
  String? previous,
  String? source,
  bool reconnects = true,
}) async {
  final changed = previous != null && previous.isNotEmpty;
  final fmt = DateFormat.yMMMd(l10n.localeName);
  final accepted = await context.showSheet<bool>(
    title: changed ? l10n.virtErrCertChanged : l10n.remoteDesktopTrustCertificate,
    dismissible: false,
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            changed
                ? l10n.remoteDesktopCertificateChangedTip
                : l10n.remoteDesktopCertificateUnverifiedTip,
          ),
          UIs.height13,
          if (source != null) SelectableText('${libL10n.addr}: $source'),
          SelectableText('SHA-256\n${cert.prettyFingerprint}'),
          if (changed) ...[
            UIs.height7,
            SelectableText(
              l10n.remoteDesktopPreviousCertificate(
                prettyCertFingerprint(previous),
              ),
            ),
          ],
          UIs.height7,
          SelectableText(l10n.remoteDesktopCertificateSubject(cert.subject)),
          SelectableText(l10n.remoteDesktopCertificateIssuer(cert.issuer)),
          SelectableText(
            l10n.remoteDesktopCertificateValidity(
              fmt.format(cert.startValidity),
              fmt.format(cert.endValidity),
            ),
          ),
          if (cert.isExpired) ...[
            UIs.height7,
            Text(
              l10n.bmcCertExpired,
              style: const TextStyle(color: StatePalette.warn),
            ),
          ],
        ],
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.text(
        text: changed
            ? l10n.remoteDesktopReplaceTrust
            : reconnects
            ? l10n.remoteDesktopTrustReconnect
            : l10n.certTrust,
        textStyle: changed ? UIs.textRed : null,
        onTap: () => context.popSheet(true),
      ),
    ],
  );
  return accepted == true;
}

/// Fetches a server's TLS certificate — directly or through [tailscaleAccountId]
/// when provided — and opens [showCertTrustSheet] for review.
///
/// Returns the accepted SHA-256 fingerprint, or `null` on error, cancel, or
/// when [isStale] reports the caller's target changed while fetching.
Future<String?> reviewServerTlsCert(
  BuildContext context, {
  required String host,
  required int port,
  String? pinned,
  String? tailscaleAccountId,
  bool Function()? isStale,
}) async {
  final CertInfo info;
  try {
    final tsId = tailscaleAccountId?.trim();
    if (tsId != null && tsId.isNotEmpty) {
      final account = Stores.tailscaleAccount.fetchOne(tsId);
      if (account == null) {
        Toast.error(libL10n.fail, body: l10n.routeErrMissingTailscale);
        return null;
      }
      info = await _fetchCertViaTailscale(account, host, port);
    } else {
      info = await bmcFetchServerCert(host: host, port: port);
    }
  } on TailscaleErr catch (e) {
    Toast.error(libL10n.fail, body: e.message);
    return null;
  } on BmcError catch (e) {
    Toast.error(libL10n.fail, body: e.message);
    return null;
  } catch (e) {
    Toast.error(libL10n.fail, body: '$e');
    return null;
  }
  if (!context.mounted || (isStale?.call() ?? false)) return null;

  final accepted = await showCertTrustSheet(
    context,
    cert: info,
    previous: pinned != info.fingerprint ? pinned : null,
    source: '$host:$port',
    reconnects: false,
  );
  if (!accepted || !context.mounted) return null;
  return info.fingerprint;
}

Future<CertInfo> _fetchCertViaTailscale(
  TailscaleAccount account,
  String host,
  int port,
) async {
  const timeout = Duration(seconds: 15);
  final (:socket, :abort) = await TailscaleManager.shared.connectSocketWithAbort(
    account,
    host,
    port,
    timeout: timeout,
  );
  var timedOut = false;
  SecureSocket? secure;
  try {
    final handshake = SecureSocket.secure(
      socket,
      host: host,
      onBadCertificate: (_) => true,
    );
    unawaited(
      handshake.then<void>(
        (lateSock) {
          if (timedOut) lateSock.destroy();
        },
        onError: (Object _) {},
      ),
    );
    secure = await handshake.timeout(
      timeout,
      onTimeout: () {
        timedOut = true;
        abort();
        throw TimeoutException('Tailscale TLS cert fetch timed out', timeout);
      },
    );
    final peerCert = secure.peerCertificate;
    if (peerCert == null) {
      throw const SocketException('No TLS certificate presented by peer');
    }
    return certInfoOf(peerCert);
  } finally {
    timedOut = true;
    await secure?.close().catchError((Object _) {});
    abort();
  }
}
