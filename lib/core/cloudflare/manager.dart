import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/login_sheet.dart';
import 'package:server_box/core/cloudflare/socket.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/store/cloudflare_token.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';

/// Handle to an in-flight Cloudflare Access browser sign-in, abstracted so
/// unit tests can exercise login, token caching, and cancellation without FFI.
abstract interface class CloudflareLoginHandle {
  String get loginUrl;
  CloudflareAccessApp get app;
  void cancel();
  Future<CloudflareTokens> wait();
}

final class _FfiCloudflareLoginHandle implements CloudflareLoginHandle {
  _FfiCloudflareLoginHandle(this._session);

  final CloudflareLoginSession _session;

  @override
  String get loginUrl => _session.loginUrl();

  @override
  CloudflareAccessApp get app => _session.app();

  @override
  void cancel() => _session.cancel();

  @override
  Future<CloudflareTokens> wait() => _session.wait();
}

/// Low-level FFI seam for Cloudflare Access operations.
abstract interface class CloudflareAccessBackend {
  Future<CloudflareStreamBackend> connect({
    required String host,
    required CloudflareAuth auth,
    required Duration timeout,
  });

  Future<CloudflareLoginHandle?> startLogin({
    required String host,
    required Duration timeout,
  });

  Future<CloudflareAccessApp?> discover({required String host});
}

final class _FfiCloudflareAccessBackend implements CloudflareAccessBackend {
  const _FfiCloudflareAccessBackend();

  @override
  Future<CloudflareStreamBackend> connect({
    required String host,
    required CloudflareAuth auth,
    required Duration timeout,
  }) async {
    final ms = timeout.inMilliseconds.clamp(1000, 120000);
    final session = await CloudflareTunnelSession.connect(
      host: host,
      auth: auth,
      timeoutMs: ms,
    );
    return FfiCloudflareStreamBackend(session);
  }

  @override
  Future<CloudflareLoginHandle?> startLogin({
    required String host,
    required Duration timeout,
  }) async {
    final secs = timeout.inSeconds.clamp(10, 1800);
    final session = await CloudflareLoginSession.start(
      host: host,
      timeoutSecs: BigInt.from(secs),
    );
    return session == null ? null : _FfiCloudflareLoginHandle(session);
  }

  @override
  Future<CloudflareAccessApp?> discover({required String host}) =>
      cloudflareDiscover(host: host);
}

/// Interactive login UI callback invoked only when [CloudflareAccessManager.connect]
/// is called with `interactive: true` and Access requires a browser sign-in.
typedef CloudflareLoginPromptCallback =
    Future<CloudflareTokens> Function({
      required String host,
      required String loginUrl,
      required CloudflareAccessApp app,
      required Future<CloudflareTokens> Function() waitForTokens,
      required void Function() cancelLogin,
      required DialCancel cancel,
    });

/// Coordinates native Cloudflare Access tunnel dialing, browser sign-in, and
/// device-local token caching (#2130).
///
/// Key invariants:
/// - Background / unattended calls (`interactive: false`) NEVER open a browser
///   or prompt the user; missing/expired tokens fail with
///   [CloudflareAccessErrType.loginRequired].
/// - Browser-acquired tokens are persisted only in device-local
///   [CloudflareTokenStore] (never synced, never backed up).
/// - Concurrent interactive sign-in requests for the same host share one
///   in-flight login sheet.
class CloudflareAccessManager {
  CloudflareAccessManager({
    CloudflareAccessBackend? backend,
    CloudflareLoginPromptCallback? loginPrompt,
    PromptQueue? promptQueue,
    this.loginTimeout = const Duration(minutes: 10),
  }) : _backend = backend ?? const _FfiCloudflareAccessBackend(),
       _loginPrompt = loginPrompt ?? _defaultLoginPrompt,
       _promptQueue = promptQueue ?? PromptQueue.shared;

  static final shared = CloudflareAccessManager();

  final CloudflareAccessBackend _backend;
  final CloudflareLoginPromptCallback _loginPrompt;
  final PromptQueue _promptQueue;
  final Duration loginTimeout;

  /// Active browser sign-ins deduplicated by normalized hostname.
  final Map<String, _InFlightLogin> _inFlightLogins = {};

  static Future<CloudflareTokens> _defaultLoginPrompt({
    required String host,
    required String loginUrl,
    required CloudflareAccessApp app,
    required Future<CloudflareTokens> Function() waitForTokens,
    required void Function() cancelLogin,
    required DialCancel cancel,
  }) => showCloudflareLoginSheet(
    host: host,
    loginUrl: loginUrl,
    app: app,
    waitForTokens: waitForTokens,
    cancelLogin: cancelLogin,
    cancel: cancel,
  );

  static CloudflareTokenStore? _resolveTokenStore(
    CloudflareTokenStore? override,
  ) {
    if (override != null) return override;
    if (getIt.isRegistered<CloudflareTokenStore>()) {
      return Stores.cloudflareToken;
    }
    return null;
  }

  /// Whether a valid, non-expired device-local token is currently cached for
  /// [host].
  bool hasValidTokenForHost(
    String host, {
    CloudflareTokenStore? tokenStore,
    DateTime? now,
  }) {
    final store = _resolveTokenStore(tokenStore);
    return store?.tokenForHost(host, now: now) != null;
  }

  /// Returns the valid cached token record for [host], if any.
  CloudflareAccessTokenRecord? tokenForHost(
    String host, {
    CloudflareTokenStore? tokenStore,
    DateTime? now,
  }) => _resolveTokenStore(tokenStore)?.tokenForHost(host, now: now);

  /// Clears any cached device-local token for [host].
  void signOut(String host, {CloudflareTokenStore? tokenStore}) {
    _resolveTokenStore(tokenStore)?.forgetForHost(host);
  }

  /// Opens a Cloudflare Tunnel WebSocket stream to [host].
  ///
  /// - When [serviceTokenId] and [serviceTokenSecret] are both provided, uses
  ///   service-token authentication and never triggers browser sign-in.
  /// - Otherwise tries any cached device-local token (or `Auth::None` if no
  ///   token is cached). If Access answers with `LoginRequired`:
  ///   - Evicts any stale cached token.
  ///   - When [interactive] is false, throws [CloudflareAccessErrType.loginRequired]
  ///     without opening any UI or browser.
  ///   - When [interactive] is true, runs browser sign-in, caches the token
  ///     locally, and retries the WebSocket dial once with the fresh token.
  Future<RouteTransport> connect({
    required String host,
    String? serviceTokenId,
    String? serviceTokenSecret,
    Duration timeout = const Duration(seconds: 15),
    required DialCancel cancel,
    required bool interactive,
    CloudflareTokenStore? tokenStore,
    Map<String, String>? snapshotTokens,
    CloudflareLoginPromptCallback? loginPrompt,
    PromptQueue? promptQueue,
  }) async {
    cancel.throwIfCancelled();
    final trimmedHost = host.trim();
    if (trimmedHost.isEmpty) {
      throw const CloudflareAccessErr(type: CloudflareAccessErrType.invalidHost);
    }

    final svcId = serviceTokenId?.trim();
    final svcSecret = serviceTokenSecret?.trim();
    final hasSvcId = svcId != null && svcId.isNotEmpty;
    final hasSvcSecret = svcSecret != null && svcSecret.isNotEmpty;
    if (hasSvcId != hasSvcSecret) {
      throw CloudflareAccessErr(
        type: CloudflareAccessErrType.invalidCredential,
        detail: 'Service token needs both a client id and a secret',
        host: trimmedHost,
      );
    }
    if (hasSvcId && hasSvcSecret) {
      try {
        final stream = await _dialOnce(
          host: trimmedHost,
          auth: CloudflareAuth.service(id: svcId, secret: svcSecret),
          timeout: timeout,
          cancel: cancel,
        );
        return CloudflareTunnelTransport(stream, host: trimmedHost);
      } on CloudflareAccessErr catch (e) {
        if (e.type == CloudflareAccessErrType.loginRequired) {
          // Access redirected a service-token request to browser login: the
          // token was not accepted by the policy, and service-token routes
          // cannot recover through browser sign-in.
          throw CloudflareAccessErr(
            type: CloudflareAccessErrType.denied,
            detail: 'Access redirected service-token request to login',
            host: trimmedHost,
            cause: e,
          );
        }
        rethrow;
      }
    }

    final store = _resolveTokenStore(tokenStore);
    // Before the lookup: a token saved while this dial is out must still read
    // as new to whoever retries on it.
    final revisionBefore = store?.revision;
    final cached = store?.tokenForHost(trimmedHost);
    // Use snapshot tokens only when no live token store is available (worker
    // isolates), so an in-process dial never reuses a token after sign-out.
    final initialToken = store != null
        ? cached?.appToken
        : _lookupSnapshotToken(snapshotTokens, trimmedHost);
    final initialAuth = initialToken != null && initialToken.isNotEmpty
        ? CloudflareAuth.token(token: initialToken)
        : const CloudflareAuth.none();

    try {
      final stream = await _dialOnce(
        host: trimmedHost,
        auth: initialAuth,
        timeout: timeout,
        cancel: cancel,
      );
      return CloudflareTunnelTransport(stream, host: trimmedHost);
    } on CloudflareAccessErr catch (e) {
      if (e.type != CloudflareAccessErrType.loginRequired) rethrow;
      // A wildcard token only guessed for this host may belong to another
      // app: dropping it would sign every sibling host out.
      if (cached != null && store!.isBoundTo(trimmedHost, cached)) {
        final current = store.tokenForHost(trimmedHost);
        if (current != null && current.appToken == cached.appToken) {
          store.forgetApp(cached.appHostname);
        }
      }
      if (!interactive) {
        throw CloudflareAccessErr(
          type: e.type,
          detail: e.detail,
          host: e.host,
          cause: e.cause,
          tokenRevision: revisionBefore,
        );
      }
    }

    final record = await signIn(
      host: trimmedHost,
      cancel: cancel,
      tokenStore: store,
      loginPrompt: loginPrompt,
      promptQueue: promptQueue,
      refusedToken: initialToken,
    );
    cancel.throwIfCancelled();

    final stream = await _dialOnce(
      host: trimmedHost,
      auth: CloudflareAuth.token(token: record.appToken),
      timeout: timeout,
      cancel: cancel,
    );
    return CloudflareTunnelTransport(stream, host: trimmedHost);
  }

  static String? _lookupSnapshotToken(
    Map<String, String>? snapshotTokens,
    String host,
  ) {
    if (snapshotTokens == null || snapshotTokens.isEmpty) return null;
    final norm = CloudflareTokenStore.normalizeHost(host);
    if (norm.isEmpty) return null;
    final direct = snapshotTokens[norm];
    if (direct != null && direct.isNotEmpty) return direct;
    String? bestPattern;
    String? bestToken;
    for (final entry in snapshotTokens.entries) {
      if (entry.value.isEmpty) continue;
      if (!CloudflareTokenStore.matchesAppHostname(norm, entry.key)) continue;
      if (bestPattern == null || entry.key.length > bestPattern.length) {
        bestPattern = entry.key;
        bestToken = entry.value;
      }
    }
    return bestToken;
  }

  /// Runs an explicit interactive browser sign-in for [host] and persists the
  /// resulting token in the device-local [CloudflareTokenStore].
  ///
  /// [refusedToken] is a cached token Access just refused for [host]: it is
  /// never reused, and dropped once [host]'s app is known to be its app.
  Future<CloudflareAccessTokenRecord> signIn({
    required String host,
    DialCancel? cancel,
    CloudflareTokenStore? tokenStore,
    CloudflareLoginPromptCallback? loginPrompt,
    PromptQueue? promptQueue,
    String? refusedToken,
  }) async {
    final effectiveCancel = cancel ?? DialCancel();
    effectiveCancel.throwIfCancelled();
    final trimmedHost = host.trim();
    if (trimmedHost.isEmpty) {
      throw const CloudflareAccessErr(type: CloudflareAccessErrType.invalidHost);
    }
    final normKey = CloudflareTokenStore.normalizeHost(trimmedHost);
    final (settled, record) = await _joinSignIn(
      trimmedHost: trimmedHost,
      normKey: normKey,
      effectiveCancel: effectiveCancel,
      tokenStore: tokenStore,
      loginPrompt: loginPrompt,
      promptQueue: promptQueue,
      refusedToken: refusedToken,
    );
    if (refusedToken == null || record.appToken != refusedToken) return record;
    // Joined a flight that had already settled on the refused token: another
    // one starts knowing it, shared by every waiter in the same spot.
    final (_, retried) = await _joinSignIn(
      trimmedHost: trimmedHost,
      normKey: normKey,
      effectiveCancel: effectiveCancel,
      tokenStore: tokenStore,
      loginPrompt: loginPrompt,
      promptQueue: promptQueue,
      refusedToken: refusedToken,
      notFlight: settled,
    );
    return retried;
  }

  /// Joins (or starts) the sign-in flight for [normKey], never [notFlight].
  Future<(_InFlightLogin, CloudflareAccessTokenRecord)> _joinSignIn({
    required String trimmedHost,
    required String normKey,
    required DialCancel effectiveCancel,
    required CloudflareTokenStore? tokenStore,
    required CloudflareLoginPromptCallback? loginPrompt,
    required PromptQueue? promptQueue,
    required String? refusedToken,
    _InFlightLogin? notFlight,
  }) async {
    var flight = _inFlightLogins[normKey];
    if (flight == null ||
        identical(flight, notFlight) ||
        flight.flightCancel.isCancelled) {
      final flightCancel = DialCancel();
      final refusedTokens = <String>{?refusedToken};
      final future = _runSignIn(
        host: trimmedHost,
        cancel: flightCancel,
        tokenStore: _resolveTokenStore(tokenStore),
        loginPrompt: loginPrompt ?? _loginPrompt,
        promptQueue: promptQueue ?? _promptQueue,
        refusedTokens: refusedTokens,
      );
      final created = _InFlightLogin(
        flightCancel: flightCancel,
        future: future,
        refusedTokens: refusedTokens,
      );
      _inFlightLogins[normKey] = created;
      // Ignore the derived cleanup Future so failed/cancelled flights do not
      // trigger unhandled async errors in the ambient Zone.
      future.whenComplete(() {
        if (identical(_inFlightLogins[normKey], created)) {
          _inFlightLogins.remove(normKey);
        }
      }).ignore();
      flight = created;
    }

    // A caller joining a flight still has the token Access refused it skipped.
    if (refusedToken != null) flight.refusedTokens.add(refusedToken);
    flight.activeWaiters++;
    var released = false;
    void releaseWaiter({required bool cancelIfLast}) {
      if (released) return;
      released = true;
      flight!.activeWaiters--;
      if (cancelIfLast && flight.activeWaiters == 0) {
        if (identical(_inFlightLogins[normKey], flight)) {
          _inFlightLogins.remove(normKey);
        }
        flight.flightCancel.cancel();
      }
    }

    final disposeCancel = effectiveCancel.listen(
      () => releaseWaiter(cancelIfLast: true),
    );
    try {
      return (flight, await _raceCancel(flight.future, effectiveCancel));
    } finally {
      disposeCancel();
      releaseWaiter(cancelIfLast: false);
    }
  }

  Future<CloudflareAccessTokenRecord> _runSignIn({
    required String host,
    required DialCancel cancel,
    required CloudflareTokenStore? tokenStore,
    required CloudflareLoginPromptCallback loginPrompt,
    required PromptQueue promptQueue,
    required Set<String> refusedTokens,
  }) async {
    cancel.throwIfCancelled();
    final CloudflareLoginHandle? rawHandle;
    try {
      rawHandle = await _raceCancel(
        _backend.startLogin(host: host, timeout: loginTimeout),
        cancel,
        onLateComplete: (h) => h?.cancel(),
      );
    } on CloudflareBridgeError catch (e) {
      throw CloudflareAccessErr.fromBridge(e, host: host);
    }
    if (rawHandle == null) {
      throw CloudflareAccessErr(
        type: CloudflareAccessErrType.noAccessApp,
        host: host,
      );
    }

    final handle = rawHandle;
    final app = handle.app;
    final loginUrl = handle.loginUrl;
    final disposeCancel = cancel.listen(handle.cancel);
    var completed = false;
    try {
      final result = await promptQueue.add<CloudflareAccessTokenRecord>(
        () async {
          cancel.throwIfCancelled();
          // Another sign-in (for example on a wildcard sibling subdomain) may
          // have already cached a valid token for this app while waiting in
          // PromptQueue.
          final cached = tokenStore?.tokenForApp(app.hostname);
          if (cached != null && cached.aud == app.aud.trim()) {
            if (refusedTokens.contains(cached.appToken)) {
              tokenStore!.forgetApp(cached.appHostname);
            } else {
              handle.cancel();
              if (!tokenStore!.bindHost(host, cached.appHostname)) {
                throw CloudflareAccessErr(
                  type: CloudflareAccessErrType.notSaved,
                  detail: 'Cloudflare Access binding not saved',
                  host: host,
                );
              }
              return cached;
            }
          }
          final tokens = await loginPrompt(
            host: host,
            loginUrl: loginUrl,
            app: app,
            waitForTokens: handle.wait,
            cancelLogin: handle.cancel,
            cancel: cancel,
          );
          // Every waiter gave up while the sheet was closing: keep nothing.
          cancel.throwIfCancelled();
          final expiresAtSec = tokens.expiresAt?.toInt();
          final saved = tokenStore?.saveToken(
            appHostname: app.hostname,
            authDomain: app.authDomain,
            aud: app.aud,
            appToken: tokens.appToken,
            expiresAtSec: expiresAtSec,
            forHost: host,
          );
          if (saved == false) {
            throw CloudflareAccessErr(
              type: CloudflareAccessErrType.notSaved,
              detail: 'Cloudflare Access token not saved',
              host: host,
            );
          }
          return CloudflareAccessTokenRecord(
            appHostname: CloudflareTokenStore.normalizeHost(app.hostname),
            authDomain: app.authDomain.trim().toLowerCase(),
            aud: app.aud.trim(),
            appToken: tokens.appToken,
            expiresAtSec: expiresAtSec,
            savedAtMs: DateTime.now().millisecondsSinceEpoch,
          );
        },
        cancel: cancel,
      );
      completed = true;
      return result;
    } on CloudflareBridgeError catch (e) {
      throw CloudflareAccessErr.fromBridge(e, host: host);
    } finally {
      disposeCancel();
      if (!completed) {
        handle.cancel();
      }
    }
  }

  Future<CloudflareStreamBackend> _dialOnce({
    required String host,
    required CloudflareAuth auth,
    required Duration timeout,
    required DialCancel cancel,
  }) async {
    cancel.throwIfCancelled();
    try {
      return await _raceCancel(
        _backend.connect(host: host, auth: auth, timeout: timeout),
        cancel,
        onLateComplete: (stream) => stream.close(),
      );
    } on CloudflareBridgeError catch (e) {
      throw CloudflareAccessErr.fromBridge(e, host: host);
    }
  }

  /// Discovers the Access application protecting [host], if any.
  Future<CloudflareAccessApp?> discover(String host) async {
    try {
      return await _backend.discover(host: host.trim());
    } on CloudflareBridgeError catch (e) {
      throw CloudflareAccessErr.fromBridge(e, host: host);
    }
  }

  @visibleForTesting
  void clearInFlightForTesting() => _inFlightLogins.clear();
}

final class _InFlightLogin {
  _InFlightLogin({
    required this.flightCancel,
    required this.future,
    required this.refusedTokens,
  });

  final DialCancel flightCancel;
  final Future<CloudflareAccessTokenRecord> future;

  /// Cached tokens Access refused a waiter; the flight never hands them back.
  final Set<String> refusedTokens;
  int activeWaiters = 0;
}

Future<T> _raceCancel<T>(
  Future<T> future,
  DialCancel cancel, {
  void Function(T value)? onLateComplete,
}) {
  if (cancel.isCancelled) {
    if (onLateComplete != null) {
      unawaited(future.then(onLateComplete, onError: (Object _) {}));
    }
    return Future<T>.error(const DialCancelledException());
  }
  final completer = Completer<T>();
  final dispose = cancel.listen(() {
    if (!completer.isCompleted) {
      completer.completeError(const DialCancelledException());
    }
  });
  future.then(
    (value) {
      dispose();
      if (!completer.isCompleted) {
        completer.complete(value);
      } else {
        onLateComplete?.call(value);
      }
    },
    onError: (Object error, StackTrace stack) {
      dispose();
      if (!completer.isCompleted) {
        completer.completeError(error, stack);
      }
    },
  );
  return completer.future;
}
