import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/core/tailscale/socket.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;

typedef TailscaleStatusParser = ts_ffi.TailscaleStatusItem Function(String raw);

/// Zone key carrying a mutable [TailscaleScopedRouteRef] for a committing file
/// transfer that must retain its Tailscale route until its tree swap or
/// rollback settles after account deletion.
final tailscaleScopedRouteZoneKey = Object();

final class TailscaleScopedRouteRef {
  final tokens = <String, Object>{};

  Object? tokenFor(String accountId) => tokens[accountId.trim()];
}

/// Returns the scoped route token for [accountId] in the current [Zone], if any.
Object? currentTailscaleScopedRouteToken(String accountId) {
  final ref = Zone.current[tailscaleScopedRouteZoneKey];
  return ref is TailscaleScopedRouteRef ? ref.tokenFor(accountId) : null;
}

/// Process-wide lifecycle manager for userspace Tailscale accounts.
///
/// Each [TailscaleAccount] gets its own `tsnet.Server` and device-local state
/// directory (`<appSupport>/tailscale/<accountId>`). Multiple accounts run
/// concurrently without touching the system VPN, and every server bound to an
/// account shares its running node.
final class TailscaleManager {
  TailscaleManager({
    this._engine = const NativeTailscaleEngine(),
    this._stateRootResolver,
    this._defaultHostnameResolver,
    this._statusParser,
  });

  static TailscaleManager shared = TailscaleManager();

  final TailscaleEngine _engine;
  final Future<String> Function()? _stateRootResolver;
  final String Function()? _defaultHostnameResolver;
  final TailscaleStatusParser? _statusParser;

  final _handles = <String, int>{};
  final _states = <String, TailscaleNodeState>{};
  final _opening = <String, Future<int>>{};
  final _closing = <String, Future<void>>{};
  final _epochs = <String, int>{};
  final _knownAccounts = <String, TailscaleAccount>{};
  final _authoritativeAccounts = <String, TailscaleAccount>{};
  final _scopedRouteAccounts = <Object, TailscaleAccount>{};
  final _deletedAccountIds = <String>{};
  final _loginWatches = <int>{};
  final _cachedStatus = <String, TailscaleTailnetStatus>{};
  final _cachedStatusAt = <String, DateTime>{};
  static const _statusCacheTtl = Duration(seconds: 30);
  final _refreshChains = <String, Future<void>>{};
  var _reconcileSeq = 0;
  var _opSeq = 0;
  final _accountMutationSeq = <String, int>{};
  final _pendingReconcileKnownIds = <String>{};
  final _pendingReconcilePrevious = <String, TailscaleAccount>{};
  Future<void> _reconcileChain = Future<void>.value();
  final _stateController =
      StreamController<(String accountId, TailscaleNodeState state)>.broadcast();

  String? _cachedStateRoot;

  /// File in a node's state directory naming the control server its node key
  /// belongs to (empty for tailscale.com); the native node writes it before it
  /// can persist a key.
  static const _controlMarker = 'serverbox-control';

  bool get isAvailable => _engine.isAvailable;

  /// Broadcasts runtime state updates keyed by [TailscaleAccount.id].
  Stream<(String accountId, TailscaleNodeState state)> get stateChanges =>
      _stateController.stream;

  /// Last observed runtime state for [accountId], defaulting to stopped.
  TailscaleNodeState stateOf(String accountId) =>
      _states[accountId] ?? const TailscaleNodeState();

  /// Resolves the device-local base directory where per-account `tsnet` state
  /// directories live (never synced or included in backups).
  Future<String> stateRootDir() async {
    if (_cachedStateRoot case final root?) return root;
    if (_stateRootResolver case final resolver?) {
      final root = await resolver();
      _cachedStateRoot = root;
      return root;
    }
    final support = await getApplicationSupportDirectory();
    final root = p.join(support.path, 'tailscale');
    _cachedStateRoot = root;
    return root;
  }

  /// Snapshot of all observed runtime node states (for diagnostics redaction).
  Map<String, TailscaleNodeState> get currentStates =>
      Map<String, TailscaleNodeState>.unmodifiable(_states);

  /// Marks [accountId] as deleted across isolates so stale worker snapshots
  /// cannot reopen its node.
  void markAccountDeleted(String accountId) {
    final trimmed = accountId.trim();
    if (trimmed.isEmpty) return;
    _accountMutationSeq[trimmed] = ++_opSeq;
    _deletedAccountIds.add(trimmed);
    _cachedStatus.remove(trimmed);
    _cachedStatusAt.remove(trimmed);
    _engine.setAccountDeleted(trimmed, deleted: true);
  }

  /// Clears a prior deletion tombstone when [accountId] is added or restored.
  void clearAccountDeleted(String accountId) {
    final trimmed = accountId.trim();
    if (trimmed.isEmpty) return;
    _accountMutationSeq[trimmed] = ++_opSeq;
    _deletedAccountIds.remove(trimmed);
    _engine.setAccountDeleted(trimmed, deleted: false);
  }

  /// Grants a temporary route token scoped to one committing transfer so it
  /// can still resolve and dial [account]'s live node during commit/rollback
  /// after [account] is deleted, without exposing the deleted account to other
  /// callers.
  Object grantScopedRoute(TailscaleAccount account) {
    final token = Object();
    _scopedRouteAccounts[token] = account;
    return token;
  }

  /// Releases a route token previously returned by [grantScopedRoute].
  void releaseScopedRoute(Object token) {
    _scopedRouteAccounts.remove(token);
  }

  /// Returns the [TailscaleAccount] authorized for [accountId] by [token], or
  /// `null` when [token] does not authorize [accountId].
  TailscaleAccount? scopedRouteAccount(String accountId, Object? token) {
    if (token == null) return null;
    final account = _scopedRouteAccounts[token];
    if (account == null || account.id.trim() != accountId.trim()) return null;
    return account;
  }

  /// Device-local state directory for one [accountId].
  Future<String> stateDirFor(String accountId, {String? stateRoot}) async {
    final root = stateRoot ?? await stateRootDir();
    final safe = _accountDirName(accountId);
    final normRoot = p.normalize(p.absolute(root));
    final target = p.normalize(p.join(normRoot, safe));
    if (!p.isWithin(normRoot, target)) {
      throw TailscaleErr(
        type: TailscaleErrType.invalidArg,
        message: 'Invalid Tailscale account id for state directory: $accountId',
      );
    }
    return target;
  }

  static String _accountDirName(String accountId) {
    final trimmed = accountId.trim();
    if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') {
      throw TailscaleErr(
        type: TailscaleErrType.invalidArg,
        message: 'Invalid Tailscale account id: $accountId',
      );
    }
    final cleaned = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final prefix = cleaned.isEmpty
        ? 'acc'
        : (cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned);
    final hash = sha256.convert(utf8.encode(trimmed)).toString().substring(0, 16);
    return '${prefix}_$hash';
  }

  int _bumpEpoch(String accountId) {
    final next = (_epochs[accountId] ?? 0) + 1;
    _epochs[accountId] = next;
    return next;
  }

  String _defaultHostname() {
    if (_defaultHostnameResolver case final resolver?) return resolver();
    final raw = Platform.localHostname.split('.').first.toLowerCase();
    final cleaned = raw
        .replaceAll(RegExp(r'[^a-z0-9-]'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (cleaned.isEmpty) return 'serverbox';
    final prefix = 'serverbox-$cleaned';
    return prefix.length <= 63 ? prefix : prefix.substring(0, 63);
  }

  /// Opens and starts [account]'s userspace node if it is not already running.
  Future<int> ensureStarted(
    TailscaleAccount account, {
    String? stateRoot,
    Object? scopedRouteToken,
  }) async {
    if (!isAvailable) {
      throw const TailscaleErr(
        type: TailscaleErrType.unavailable,
        message: 'Userspace Tailscale is unavailable in this build',
      );
    }
    final activeToken =
        scopedRouteToken ?? currentTailscaleScopedRouteToken(account.id);
    final hasScopedRoute = scopedRouteAccount(account.id, activeToken) != null;
    if (hasScopedRoute) {
      final live = _handles[account.id] ?? _engine.lookupNode(account.id);
      if (live > 0) return live;
      // Never wait on `_closing` (which may be awaiting this committing
      // transfer's `settled`) or reopen a deleted account if its live handle
      // is already gone.
      if (_deletedAccountIds.contains(account.id.trim())) {
        throw TailscaleErr(
          type: TailscaleErrType.accountNotFound,
          message: 'Tailscale account was deleted: ${account.id}',
        );
      }
    }
    final dirName = _accountDirName(account.id);
    while (true) {
      // Reject deleted accounts immediately before waiting on any close
      // barrier (which may be waiting for a committing transfer to finish),
      // unless this call carries an explicit scoped route token for a
      // committing transfer.
      if (!hasScopedRoute && _deletedAccountIds.contains(account.id.trim())) {
        throw TailscaleErr(
          type: TailscaleErrType.accountNotFound,
          message: 'Tailscale account was deleted: ${account.id}',
        );
      }
      // Wait for any in-flight disconnect/logout on this account so we never
      // pick up a transient handle being closed or logged out.
      final closing = _closing[account.id] ?? _closing[dirName];
      if (closing != null) {
        if (hasScopedRoute) {
          final live = _handles[account.id] ?? _engine.lookupNode(account.id);
          if (live > 0) return live;
        }
        await closing.catchError((Object _) {});
        continue;
      }
      if (!hasScopedRoute) {
        _checkAuthoritativeConfig(account);
      }
      final running = _knownAccounts[account.id];
      final inFlight = _opening[account.id];
      if (inFlight != null) {
        if (running != null && !running.sameConnectionConfigAs(account)) {
          await disconnect(account.id);
          continue;
        }
        return inFlight;
      }
      final existing = _handles[account.id] ?? _engine.lookupNode(account.id);
      if (existing > 0) {
        if (running != null && !running.sameConnectionConfigAs(account)) {
          await disconnect(account.id);
          continue;
        }
        _handles[account.id] = existing;
        _knownAccounts[account.id] = account;
        return existing;
      }
      break;
    }

    final epoch = _epochs[account.id] ?? 0;
    bool isStillCurrent() =>
        (_epochs[account.id] ?? 0) == epoch &&
        (hasScopedRoute ||
            (!_deletedAccountIds.contains(account.id.trim()) &&
                !_isStaleConfig(account)));
    // The settings this open runs with, so a concurrent caller with the same
    // ones joins it instead of restarting it.
    _knownAccounts[account.id] = account;
    final future = () async {
      final dir = await stateDirFor(account.id, stateRoot: stateRoot);
      if (!isStillCurrent()) {
        throw const TailscaleErr(
          type: TailscaleErrType.invalidHandle,
          message: 'Tailscale account was closed while starting.',
        );
      }
      await _releaseForeignState(account, dir, isStillCurrent: isStillCurrent);
      if (!isStillCurrent()) {
        throw const TailscaleErr(
          type: TailscaleErrType.invalidHandle,
          message: 'Tailscale account was closed while starting.',
        );
      }
      final handle = await _engine.openNode(
        account: account,
        stateDir: dir,
        defaultHostname: _defaultHostname(),
      );
      try {
        if (!isStillCurrent()) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        await _engine.startNode(handle);
        if (!isStillCurrent()) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        _handles[account.id] = handle;
        await refreshState(account.id, handle: handle, expectedEpoch: epoch);
        if ((_epochs[account.id] ?? 0) != epoch ||
            _handles[account.id] != handle) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        return handle;
      } catch (_) {
        if (_handles[account.id] == handle) {
          _handles.remove(account.id);
        }
        await _engine.closeNode(handle);
        rethrow;
      }
    }();
    _opening[account.id] = future;
    try {
      return await future;
    } finally {
      if (identical(_opening[account.id], future)) {
        unawaited(_opening.remove(account.id));
      }
    }
  }

  /// Ensures [account]'s userspace node is connected and ready to dial peers.
  Future<int> ensureRunning(
    TailscaleAccount account, {
    Duration timeout = const Duration(seconds: 20),
    String? stateRoot,
  }) async {
    final handle = await ensureStarted(account, stateRoot: stateRoot);
    final epoch = _epochs[account.id] ?? 0;
    try {
      await _engine.waitUp(handle, timeout);
      await refreshState(account.id, handle: handle, expectedEpoch: epoch);
      return handle;
    } on TailscaleErr catch (e) {
      await refreshState(account.id, handle: handle, expectedEpoch: epoch);
      if ((e.type == TailscaleErrType.internal ||
              e.type == TailscaleErrType.invalidHandle) &&
          _handles[account.id] == handle &&
          (_epochs[account.id] ?? 0) == epoch &&
          !_deletedAccountIds.contains(account.id.trim()) &&
          !_closing.containsKey(account.id)) {
        await disconnect(account.id);
      }
      rethrow;
    } catch (_) {
      await refreshState(account.id, handle: handle, expectedEpoch: epoch);
      rethrow;
    }
  }

  /// Starts [account] and triggers an interactive browser OAuth login flow,
  /// returning the latest [TailscaleNodeState] (carrying `authUrl` once ready).
  Future<TailscaleNodeState> startInteractiveLogin(
    TailscaleAccount account, {
    Duration waitForUrl = const Duration(seconds: 12),
  }) async {
    final handle = await ensureStarted(account);
    final deadline = DateTime.now().add(waitForUrl);

    // Wait briefly for `tsnet` to move past initial `NoState`/`Starting` so
    // already-authenticated accounts transition straight to `Running` without
    // reopening the browser login flow.
    var snap = await refreshState(account.id, handle: handle);
    final settleDeadline = DateTime.now().add(
      waitForUrl < const Duration(seconds: 4)
          ? waitForUrl
          : const Duration(seconds: 4),
    );
    bool stoppedOrDone(TailscaleNodeState s) =>
        _handles[account.id] != handle ||
        s.isRunning ||
        s.state == TailscaleBackendState.stopped ||
        s.state == TailscaleBackendState.needsMachineAuth;

    while ((snap.state == TailscaleBackendState.noState ||
            snap.state == TailscaleBackendState.starting) &&
        !stoppedOrDone(snap) &&
        DateTime.now().isBefore(settleDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      snap = await refreshState(account.id, handle: handle);
    }
    if (stoppedOrDone(snap)) return snap;

    if (snap.authUrl == null) {
      await _engine.startLoginInteractive(handle);
      snap = await refreshState(account.id, handle: handle);
    }
    while (snap.authUrl == null &&
        !stoppedOrDone(snap) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      snap = await refreshState(account.id, handle: handle);
    }
    if (!stoppedOrDone(snap) && _loginWatches.add(handle)) {
      unawaited(_watchInteractiveLogin(account.id, handle));
    }
    return snap;
  }

  Future<void> _watchInteractiveLogin(String accountId, int handle) async {
    try {
      final deadline = DateTime.now().add(const Duration(minutes: 5));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (_handles[accountId] != handle) return;
        final state = await refreshState(accountId, handle: handle);
        if (state.isRunning || state.state == TailscaleBackendState.stopped) {
          return;
        }
      }
    } catch (e, s) {
      Loggers.app.warning('tailscale login state refresh', e, s);
    } finally {
      _loginWatches.remove(handle);
    }
  }

  bool _isStaleConfig(TailscaleAccount account) {
    final authoritative = _authoritativeAccounts[account.id];
    return authoritative != null &&
        !authoritative.sameConnectionConfigAs(account);
  }

  void _checkAuthoritativeConfig(TailscaleAccount account) {
    if (_isStaleConfig(account)) {
      throw TailscaleErr(
        type: TailscaleErrType.invalidArg,
        message: 'Tailscale account configuration changed: ${account.id}',
      );
    }
  }

  /// Polls the native node for its current state and emits updates.
  /// Serialized per [accountId] so an older observation cannot overwrite a
  /// newer one for the same handle.
  Future<TailscaleNodeState> refreshState(
    String accountId, {
    int? handle,
    int? expectedEpoch,
  }) {
    final epoch = expectedEpoch ?? (_epochs[accountId] ?? 0);
    final prev = _refreshChains[accountId] ?? Future<void>.value();
    final completer = Completer<TailscaleNodeState>();
    late final Future<void> tail;
    tail = prev.catchError((Object _) {}).then((_) async {
      try {
        final state = await _refreshStateSerialized(
          accountId,
          handle: handle,
          epoch: epoch,
        );
        completer.complete(state);
      } catch (e, s) {
        completer.completeError(e, s);
      } finally {
        if (identical(_refreshChains[accountId], tail)) {
          unawaited(_refreshChains.remove(accountId));
        }
      }
    });
    _refreshChains[accountId] = tail;
    return completer.future;
  }

  Future<TailscaleNodeState> _refreshStateSerialized(
    String accountId, {
    int? handle,
    required int epoch,
  }) async {
    if ((_epochs[accountId] ?? 0) != epoch) {
      return stateOf(accountId);
    }
    final h = handle ?? _handles[accountId] ?? _engine.lookupNode(accountId);
    if (h <= 0) {
      if ((_epochs[accountId] ?? 0) != epoch) {
        return stateOf(accountId);
      }
      const stopped = TailscaleNodeState();
      _setState(accountId, stopped);
      return stopped;
    }
    try {
      final snap = await _engine.getState(h);
      if ((_epochs[accountId] ?? 0) != epoch ||
          (_handles[accountId] != null && _handles[accountId] != h)) {
        return stateOf(accountId);
      }
      _setState(accountId, snap);
      return snap;
    } on TailscaleErr catch (e) {
      if (e.type == TailscaleErrType.invalidHandle) {
        if ((_epochs[accountId] ?? 0) != epoch ||
            (_handles[accountId] != null && _handles[accountId] != h)) {
          return stateOf(accountId);
        }
        if (_handles[accountId] == h) {
          _handles.remove(accountId);
        }
        const stopped = TailscaleNodeState();
        _setState(accountId, stopped);
        return stopped;
      }
      rethrow;
    }
  }

  /// Reads raw `ipnstate.Status` JSON from [account]'s in-memory LocalAPI.
  Future<String> statusJson(
    TailscaleAccount account, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final handle = await ensureRunning(account, timeout: timeout);
    return _engine.statusJson(handle, timeout);
  }

  /// Fetches and parses [account]'s live tailnet status and peers.
  Future<TailscaleTailnetStatus> fetchStatus(
    TailscaleAccount account, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final epoch = _epochs[account.id] ?? 0;
    final raw = await statusJson(account, timeout: timeout);
    final ts_ffi.TailscaleStatusItem item;
    try {
      item = (_statusParser ?? _parseStatus)(raw);
    } catch (e) {
      throw TailscaleErr(
        type: TailscaleErrType.io,
        message: 'Failed to parse Tailscale status: $e',
      );
    }
    final parsed = TailscaleTailnetStatus.fromFfi(item);
    if ((_epochs[account.id] ?? 0) == epoch &&
        !_deletedAccountIds.contains(account.id)) {
      _cachedStatus[account.id] = parsed;
      _cachedStatusAt[account.id] = DateTime.now();
    }
    return parsed;
  }

  /// Fetches status only from an already-running handle without calling
  /// [ensureStarted] (so teardown/disconnect cannot be reversed by a save).
  Future<TailscaleTailnetStatus?> _fetchStatusIfRunning(
    TailscaleAccount account, {
    required Duration timeout,
  }) async {
    if (_deletedAccountIds.contains(account.id) ||
        _closing.containsKey(account.id)) {
      return null;
    }
    final handle = _handles[account.id] ?? _engine.lookupNode(account.id);
    if (handle <= 0) return null;
    final epoch = _epochs[account.id] ?? 0;
    try {
      final raw = await _engine.statusJson(handle, timeout);
      final item = (_statusParser ?? _parseStatus)(raw);
      final parsed = TailscaleTailnetStatus.fromFfi(item);
      if ((_epochs[account.id] ?? 0) != epoch ||
          _deletedAccountIds.contains(account.id) ||
          _closing.containsKey(account.id)) {
        return null;
      }
      _cachedStatus[account.id] = parsed;
      _cachedStatusAt[account.id] = DateTime.now();
      return parsed;
    } catch (_) {
      return null;
    }
  }

  /// Cached peer addresses (IPv4, IPv6, DNS names) per account ID from recent
  /// [fetchStatus] calls, formatted for `RoutePlanner.tailscalePeersByAccountId`.
  Map<String, Set<String>> cachedPeerAddressesByAccountId() => {
    for (final entry in _cachedStatus.entries)
      entry.key: _peerAddressesOf(entry.value),
  };

  /// Best-effort peer address lookup for save-time validation warnings.
  ///
  /// Uses fresh cached peers when available and queries already-running
  /// accounts with a short timeout; never starts stopped accounts or throws.
  Future<Map<String, Set<String>>> peerAddressesForSave(
    Iterable<TailscaleAccount> accounts, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final now = DateTime.now();
    final requested = accounts.toList();
    final snapshotEpochs = <String, int>{
      for (final acc in requested) acc.id: _epochs[acc.id] ?? 0,
    };
    final out = <String, Set<String>>{};
    final toFetch = <TailscaleAccount>[];
    for (final acc in requested) {
      if (_deletedAccountIds.contains(acc.id) || _closing.containsKey(acc.id)) {
        continue;
      }
      final cached = _cachedStatus[acc.id];
      final cachedAt = _cachedStatusAt[acc.id];
      final fresh =
          cached != null &&
          cachedAt != null &&
          now.difference(cachedAt) <= _statusCacheTtl;
      if (fresh) {
        out[acc.id] = _peerAddressesOf(cached);
      } else {
        if (cached != null) out[acc.id] = _peerAddressesOf(cached);
        if (isAvailable && stateOf(acc.id).isRunning) {
          toFetch.add(acc);
        }
      }
    }
    if (toFetch.isNotEmpty) {
      await Future.wait([
        for (final acc in toFetch)
          _fetchStatusIfRunning(acc, timeout: timeout).then((status) {
            if (status != null) out[acc.id] = _peerAddressesOf(status);
          }),
      ]);
      // Revalidate every collected entry against current lifecycle state so
      // an account deleted or disconnected during the wait is dropped.
      out.removeWhere((id, _) {
        if (_deletedAccountIds.contains(id) || _closing.containsKey(id)) {
          return true;
        }
        if ((_epochs[id] ?? 0) != (snapshotEpochs[id] ?? 0)) return true;
        return !_cachedStatus.containsKey(id);
      });
    }
    return out;
  }

  static Set<String> _peerAddressesOf(TailscaleTailnetStatus status) {
    final addrs = <String>{};
    for (final peer in status.peers) {
      if (peer.ipv4 case final v4? when v4.isNotEmpty) addrs.add(v4);
      if (peer.ipv6 case final v6? when v6.isNotEmpty) addrs.add(v6);
      if (peer.dnsName case final dns? when dns.isNotEmpty) addrs.add(dns);
      if (peer.name.isNotEmpty) addrs.add(peer.name);
    }
    return addrs;
  }

  static ts_ffi.TailscaleStatusItem _parseStatus(String raw) =>
      ts_ffi.tailscaleParseStatus(raw: raw);

  /// Dials a TCP connection to [host]:[port] through [account]'s tailnet.
  /// [timeout] covers the connection only: bringing the node up (first start,
  /// control plane sign-in, netmap) has its own [ensureRunning] budget.
  Future<TailscaleConn> dialTcp(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) async {
    final handle = await ensureRunning(account, stateRoot: stateRoot);
    try {
      return await _engine.dialTcp(handle, host, port, timeout);
    } finally {
      unawaited(refreshState(account.id, handle: handle).catchError((Object _) {
        return const TailscaleNodeState();
      }));
    }
  }

  /// Dials an [TailscaleSocket] (implementing `SSHSocket`) to [host]:[port]
  /// over [account].
  Future<TailscaleSocket> connectSsh(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) async {
    final conn = await dialTcp(
      account,
      host,
      port,
      timeout: timeout,
      stateRoot: stateRoot,
    );
    return TailscaleSocket(
      conn,
      accountLabel: account.name,
      target: '$host:$port',
    );
  }

  /// Validates a Tailcat `tc...` address via the bundled native library.
  ///
  /// Returns `true` when valid, `false` when malformed
  /// ([TailscaleErrType.invalidArg]), or throws [TailscaleErr] when the native
  /// library is not loaded or hits an internal error.
  bool validateTailcatAddress(String address) =>
      _engine.validateTailcatAddr(address);

  /// Validates [address] using pure-Dart syntax checks plus the native CBOR/key
  /// parser whenever the native library is bundled in this build.
  bool verifyTailcatAddressIfAvailable(String address) {
    if (!TailcatAddress.isPlausible(address)) return false;
    if (!isAvailable) return true;
    try {
      return validateTailcatAddress(address);
    } on TailscaleErr catch (e) {
      if (e.type == TailscaleErrType.unavailable) return true;
      Loggers.app.warning('Tailcat address validation failed', e);
      return false;
    }
  }

  /// Dials a [TailscaleSocket] (implementing `SSHSocket`) to [port] on a
  /// Tailcat peer without requiring a Tailscale account login.
  Future<TailscaleSocket> connectTailcatSsh(
    String address,
    int port, {
    String? derpMapUrl,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (!isAvailable) {
      throw const TailscaleErr(
        type: TailscaleErrType.unavailable,
        message: 'Userspace Tailscale native library is not bundled in this build',
      );
    }
    final conn = await _engine.dialTailcatTcp(
      address,
      port,
      derpMapUrl: derpMapUrl,
      timeout: timeout,
    );
    return TailscaleSocket(
      conn,
      accountLabel: 'Tailcat',
      target: 'tailcat:$port',
    );
  }

  /// Dials a `dart:io` [Socket] bridged to [account]'s tailnet together with
  /// an [abort] callback that destroys the underlying userspace transport even
  /// after `SecureSocket.secure` detaches the socket.
  Future<({Socket socket, void Function() abort})> connectSocketWithAbort(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) async {
    final conn = await dialTcp(
      account,
      host,
      port,
      timeout: timeout,
      stateRoot: stateRoot,
    );
    try {
      final socket = await bridgeTailscaleConnToSocket(conn, timeout: timeout);
      return (
        socket: socket,
        abort: () {
          conn.destroy();
          socket.destroy();
        },
      );
    } catch (_) {
      conn.destroy();
      rethrow;
    }
  }

  /// Dials a `dart:io` [Socket] bridged to [account]'s tailnet, suitable for
  /// `HttpClient.connectionFactory` (Monitor HTTP over Tailscale).
  Future<Socket> connectSocket(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) async {
    final (:socket, abort: _) = await connectSocketWithAbort(
      account,
      host,
      port,
      timeout: timeout,
      stateRoot: stateRoot,
    );
    return socket;
  }

  /// `HttpClient.connectionFactory` helper for dialing through [account].
  ConnectionTask<Socket> startConnect(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) {
    var cancelled = false;
    void Function()? abortConn;
    final future = connectSocketWithAbort(
      account,
      host,
      port,
      timeout: timeout,
      stateRoot: stateRoot,
    ).then((res) {
      if (cancelled) {
        res.abort();
        throw const SocketException('Connection attempt cancelled');
      }
      abortConn = res.abort;
      return res.socket;
    });
    future.ignore();
    return ConnectionTask.fromSocket(future, () {
      cancelled = true;
      abortConn?.call();
    });
  }

  Future<void> _runTrackedClose(
    String accountId,
    Future<void> Function() action,
  ) {
    final prev = _closing[accountId];
    final future = () async {
      if (prev != null) {
        await prev.catchError((Object _) {});
      }
      await action();
    }();
    _closing[accountId] = future;
    return future.whenComplete(() {
      if (identical(_closing[accountId], future)) {
        _closing.remove(accountId);
      }
    });
  }

  /// Stops [accountId]'s running node. When [deleteState] is false (default),
  /// local state stays on disk so reconnecting does not require signing in
  /// again; when true, state deletion runs inside the same close barrier so
  /// concurrent starts cannot race with directory removal.
  Future<void> disconnect(String accountId, {bool deleteState = false}) {
    _bumpEpoch(accountId);
    _cachedStatus.remove(accountId);
    _cachedStatusAt.remove(accountId);
    final pending = _opening.remove(accountId);
    return _runTrackedClose(accountId, () async {
      final handle = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
      if (handle > 0) {
        await _engine.closeNode(handle);
      }
      if (pending != null) {
        await pending.catchError((Object _) => 0);
      }
      final leftover = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
      if (leftover > 0) {
        await _engine.closeNode(leftover);
      }
      if (deleteState) {
        await _deleteStateDir(accountId);
      }
      _setState(accountId, const TailscaleNodeState());
    });
  }

  /// Logs out from the control server and wipes the device-local `tsnet` state
  /// directory for [accountId]. If remote key revocation fails, the error is
  /// surfaced to the caller and local state is preserved on disk for retry.
  Future<void> logout(
    String accountId, {
    TailscaleAccount? account,
    Duration timeout = const Duration(seconds: 10),
  }) => _signOut(accountId, account: account, timeout: timeout);

  /// [logout]; with [force] the state is deleted even when revocation fails,
  /// inside the same close barrier. With [orphan] nothing happens if the
  /// directory has become an account's by the time the barrier is reached.
  Future<void> _signOut(
    String accountId, {
    TailscaleAccount? account,
    required Duration timeout,
    bool force = false,
    bool orphan = false,
    Future<void>? waitFor,
  }) {
    // An orphan has no account to stop: touching the epoch or an open would
    // cut short one that has just taken the directory.
    if (orphan && _ownsDir(accountId)) return Future.value();
    if (!orphan && waitFor == null) {
      _bumpEpoch(accountId);
      _cachedStatus.remove(accountId);
    _cachedStatusAt.remove(accountId);
      if (force) _knownAccounts.remove(accountId);
    }
    final pending = (orphan || waitFor != null)
        ? null
        : _opening.remove(accountId);
    return _runTrackedClose(accountId, () async {
      Future<int>? deferredPending = pending;
      if (waitFor != null) {
        await waitFor.catchError((Object _) {});
        // Abort teardown if the account was restored while waiting for
        // committing transfers to settle, preserving `_knownAccounts` so a
        // later start with different settings still detects the config diff.
        if (force && !orphan && !_deletedAccountIds.contains(accountId.trim())) {
          return;
        }
        if (!orphan) {
          _bumpEpoch(accountId);
          _cachedStatus.remove(accountId);
    _cachedStatusAt.remove(accountId);
          if (force) _knownAccounts.remove(accountId);
          deferredPending = _opening.remove(accountId);
        }
      }
      if (orphan && _ownsDir(accountId)) return;
      // Wait for any pending open to settle first so we see whether startup
      // produced a live started handle or failed before starting.
      if (deferredPending != null) {
        await deferredPending.catchError((Object _) => 0);
      }
      Object? logoutError;
      StackTrace? logoutStack;
      var revokedLive = false;
      final handle = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
      if (handle > 0) {
        try {
          await _engine.logoutNode(handle, timeout);
          revokedLive = true;
        } on TailscaleErr catch (e, s) {
          if (e.type != TailscaleErrType.notStarted) {
            logoutError = e;
            logoutStack = s;
            revokedLive = true;
          }
        } catch (e, s) {
          logoutError = e;
          logoutStack = s;
          revokedLive = true;
        }
      }
      final dir = orphan
          ? p.join(await stateRootDir(), accountId)
          : await stateDirFor(accountId);
      if (!revokedLive && isAvailable && await _hasStateInDir(dir)) {
        // Node was stopped or closed before finishing startup, but persisted
        // tailnet credentials exist: revoke the node key before wiping disk
        // state so the node does not linger orphaned in the tailnet.
        if (_stateOwner(accountId, dir, account) case final owner?) {
          try {
            await _revokeStoredNode(owner, dir, timeout);
          } catch (e, s) {
            logoutError = e;
            logoutStack = s;
          }
        }
      }
      _setState(accountId, const TailscaleNodeState());
      if (logoutError != null) {
        if (!force) {
          Error.throwWithStackTrace(
            logoutError,
            logoutStack ?? StackTrace.current,
          );
        }
        Loggers.app.warning(
          'tailscale revoke on delete ($accountId)',
          logoutError,
          logoutStack,
        );
      }
      if (orphan) {
        await _deleteDirWithinRoot(dir, label: accountId);
      } else {
        await _deleteStateDir(accountId);
      }
    });
  }

  /// Stops [old]'s node when its connection parameters change. State left by
  /// a previous control server is revoked and wiped on the next start.
  Future<void> onAccountUpdated(
    TailscaleAccount old,
    TailscaleAccount fresh,
  ) {
    final trimmed = fresh.id.trim();
    if (_deletedAccountIds.contains(trimmed)) return Future<void>.value();
    if (trimmed.isNotEmpty) {
      _accountMutationSeq[trimmed] = ++_opSeq;
    }
    return _applyAccountUpdate(old, fresh);
  }

  Future<void> _applyAccountUpdate(
    TailscaleAccount old,
    TailscaleAccount fresh,
  ) async {
    if (_deletedAccountIds.contains(fresh.id.trim())) return;
    _authoritativeAccounts[fresh.id] = fresh;
    _knownAccounts[fresh.id] = fresh;
    if (old.sameConnectionConfigAs(fresh)) return;
    await disconnect(fresh.id);
  }

  /// Revokes [account]'s node key and deletes its device-local state.
  /// When [waitFor] is provided (e.g. committing file transfers swapping in a
  /// replaced tree), teardown waits for it before logging out or closing the
  /// live node.
  Future<void> onAccountDeleted(
    TailscaleAccount account, {
    Future<void>? waitFor,
  }) {
    markAccountDeleted(account.id);
    _authoritativeAccounts.remove(account.id);
    return _forget(account.id, account, waitFor: waitFor);
  }

  /// Signs [accountId]'s node out of its tailnet and deletes its state; the
  /// state is deleted even when the control server cannot be reached.
  Future<void> _forget(
    String accountId,
    TailscaleAccount? account, {
    bool orphan = false,
    Future<void>? waitFor,
  }) {
    return _signOut(
      accountId,
      account: account,
      timeout: _forgetTimeout,
      force: true,
      orphan: orphan,
      waitFor: waitFor,
    );
  }

  static void _warnForget(Object e, StackTrace s) =>
      Loggers.app.warning('tailscale forget', e, s);

  bool _ownsDir(String dirName) => {
    ..._knownAccounts.keys,
    ..._handles.keys,
    ..._opening.keys,
  }.any((id) => _accountDirName(id) == dirName);

  /// Waits for every stop, sign-out and state deletion in flight, including
  /// the revocations [reconcileAccounts] leaves running.
  @visibleForTesting
  Future<void> settled() async {
    while (_closing.isNotEmpty) {
      await Future.wait(
        _closing.values.map((f) => f.catchError((Object _) {})),
      );
    }
  }

  static const _forgetTimeout = Duration(seconds: 5);

  /// Reconciles live nodes and on-disk state directories against [accounts]
  /// after backup restore or sync reload, even if no Tailscale UI provider has
  /// been instantiated yet. Serialized in invocation order so superseded
  /// snapshots cannot clear deletion marks or restore deleted accounts.
  /// Returns the IDs of accounts whose connection config changed or that were
  /// deleted so callers can refresh affected servers.
  Future<Set<String>> reconcileAccounts(
    List<TailscaleAccount> accounts, {
    Iterable<String> knownAccountIds = const <String>[],
    Map<String, TailscaleAccount> previousAccountsById =
        const <String, TailscaleAccount>{},
    Future<void> Function(String accountId, TailscaleAccount? previous)?
    onAccountRemoved,
  }) {
    final seq = ++_reconcileSeq;
    final opSeq = ++_opSeq;
    _pendingReconcileKnownIds.addAll(knownAccountIds);
    for (final entry in previousAccountsById.entries) {
      _pendingReconcilePrevious.putIfAbsent(entry.key, () => entry.value);
    }
    final prev = _reconcileChain;
    final completer = Completer<Set<String>>();
    _reconcileChain = prev.catchError((Object _) {}).then((_) async {
      try {
        final changed = await _reconcileAccountsSerialized(
          accounts,
          seq,
          opSeq,
          onAccountRemoved: onAccountRemoved,
        );
        completer.complete(changed);
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  Future<Set<String>> _reconcileAccountsSerialized(
    List<TailscaleAccount> accounts,
    int seq,
    int opSeq, {
    Future<void> Function(String accountId, TailscaleAccount? previous)?
    onAccountRemoved,
  }) async {
    if (seq != _reconcileSeq) return const <String>{};
    final pendingKnownIds = Set<String>.of(_pendingReconcileKnownIds);
    final pendingPrevious = Map<String, TailscaleAccount>.of(
      _pendingReconcilePrevious,
    );
    _pendingReconcileKnownIds.clear();
    _pendingReconcilePrevious.clear();
    bool isSupersededAccount(String id) =>
        (_accountMutationSeq[id.trim()] ?? 0) > opSeq;
    final byId = {
      for (final a in accounts)
        if (!isSupersededAccount(a.id)) a.id: a,
    };
    for (final id in byId.keys) {
      final trimmed = id.trim();
      if (trimmed.isEmpty || isSupersededAccount(trimmed)) continue;
      _deletedAccountIds.remove(trimmed);
      _engine.setAccountDeleted(trimmed, deleted: false);
    }
    final known = Map.of(_knownAccounts);
    final trackedIds = <String>{
      ..._handles.keys,
      ..._opening.keys,
      ...known.keys,
      ...pendingKnownIds,
      ...pendingPrevious.keys,
    };
    final changedIds = <String>{};
    for (final id in trackedIds) {
      if (seq != _reconcileSeq) return changedIds;
      if (isSupersededAccount(id)) continue;
      final fresh = byId[id];
      final old = known[id] ?? pendingPrevious[id];
      if (fresh == null) {
        changedIds.add(id);
        _authoritativeAccounts.remove(id);
        final trimmed = id.trim();
        if (trimmed.isNotEmpty) {
          _accountMutationSeq[trimmed] = opSeq;
          _deletedAccountIds.add(trimmed);
          _engine.setAccountDeleted(trimmed, deleted: true);
        }
        final waitFor = onAccountRemoved?.call(id, old);
        unawaited(_forget(id, old, waitFor: waitFor).catchError(_warnForget));
      } else if (old != null && !old.sameConnectionConfigAs(fresh)) {
        changedIds.add(id);
        await _applyAccountUpdate(old, fresh);
      }
    }
    if (seq != _reconcileSeq) return changedIds;
    _knownAccounts.removeWhere(
      (id, _) =>
          !byId.containsKey(id) &&
          !isSupersededAccount(id) &&
          !_closing.containsKey(id),
    );
    _authoritativeAccounts.removeWhere(
      (id, _) => !byId.containsKey(id) && !isSupersededAccount(id),
    );
    for (final entry in byId.entries) {
      if (!isSupersededAccount(entry.key)) {
        _knownAccounts[entry.key] = entry.value;
        _authoritativeAccounts[entry.key] = entry.value;
      }
    }

    // State directories of accounts deleted on another device.
    final orphans = await _orphanStateDirs(accounts, opSeq);
    if (seq != _reconcileSeq) return changedIds;
    for (final name in orphans) {
      if (_isMutatedActiveDir(name, opSeq)) continue;
      unawaited(_forget(name, null, orphan: true).catchError(_warnForget));
    }
    return changedIds;
  }

  bool _isMutatedActiveDir(String dirName, int opSeq) =>
      _accountMutationSeq.entries.any(
        (e) =>
            e.value > opSeq &&
            !_deletedAccountIds.contains(e.key) &&
            _safeDirNameOrSelf(e.key) == dirName,
      );

  Future<List<String>> _orphanStateDirs(
    List<TailscaleAccount> accounts,
    int opSeq,
  ) async {
    final orphans = <String>[];
    try {
      final root = Directory(await stateRootDir());
      if (!await root.exists()) return orphans;
      final normRoot = p.normalize(p.absolute(root.path));
      final activeDirs = <String>{
        for (final a in accounts) _accountDirName(a.id),
        for (final id in _knownAccounts.keys) _accountDirName(id),
        for (final id in _handles.keys) _accountDirName(id),
        for (final id in _opening.keys) _accountDirName(id),
        for (final id in _closing.keys) id,
        for (final id in _closing.keys) _safeDirNameOrSelf(id),
        for (final e in _accountMutationSeq.entries)
          if (e.value > opSeq && !_deletedAccountIds.contains(e.key))
            _safeDirNameOrSelf(e.key),
      };
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = p.basename(entity.path);
        if (name == '_logs' || activeDirs.contains(name)) continue;
        if (!p.isWithin(normRoot, p.normalize(p.absolute(entity.path)))) {
          continue;
        }
        orphans.add(name);
      }
    } catch (e, s) {
      Loggers.app.warning('tailscale reconcile state cleanup', e, s);
    }
    return orphans;
  }

  static String _safeDirNameOrSelf(String key) {
    try {
      return _accountDirName(key);
    } catch (_) {
      return key;
    }
  }

  /// Whether [account] has a node key on disk from its current control
  /// server: state another one issued is revoked and wiped on the next start.
  Future<bool> hasLocalState(TailscaleAccount account) async {
    final dir = await stateDirFor(account.id);
    if (!await _hasStateInDir(dir)) return false;
    return _stateOwner(account.id, dir, account)!.sameControlServerAs(account);
  }

  Future<bool> _hasStateInDir(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return false;
      return await dir
          .list(followLinks: false)
          .any((e) => p.basename(e.path) != _controlMarker);
    } catch (_) {
      return false;
    }
  }

  /// The account whose control server issued the node key stored in [dir]:
  /// [account] pointed at the control server recorded there.
  TailscaleAccount? _stateOwner(
    String accountId,
    String dir,
    TailscaleAccount? account,
  ) {
    final String control;
    try {
      final marker = File(p.join(dir, _controlMarker));
      if (!marker.existsSync()) return account;
      control = marker.readAsStringSync().trim();
    } on FileSystemException catch (e, s) {
      Loggers.app.warning('tailscale control marker ($accountId)', e, s);
      return account;
    }
    return (account ?? TailscaleAccount(id: accountId, name: accountId))
        .copyWith(controlUrl: () => control.isEmpty ? null : control);
  }

  /// Revokes, then wipes, state in [dir] that a different control server than
  /// [account]'s issued; the wipe proceeds when the old server is unreachable.
  ///
  /// Rechecks [isStillCurrent] before each destructive step so a superseded
  /// start never revokes or deletes state belonging to a newer account config.
  Future<void> _releaseForeignState(
    TailscaleAccount account,
    String dir, {
    required bool Function() isStillCurrent,
  }) async {
    if (!isStillCurrent()) {
      throw const TailscaleErr(
        type: TailscaleErrType.invalidHandle,
        message: 'Tailscale account was closed while starting.',
      );
    }
    final owner = _stateOwner(account.id, dir, null);
    if (owner == null || owner.sameControlServerAs(account)) return;
    try {
      await _revokeStoredNode(
        owner,
        dir,
        _forgetTimeout,
        isStillCurrent: isStillCurrent,
      );
    } on TailscaleErr catch (e) {
      if (e.type == TailscaleErrType.invalidHandle && !isStillCurrent()) {
        rethrow;
      }
      Loggers.app.warning('tailscale revoke previous control (${account.id})', e);
    } catch (e, s) {
      Loggers.app.warning('tailscale revoke previous control (${account.id})', e, s);
    }
    if (!isStillCurrent()) {
      throw const TailscaleErr(
        type: TailscaleErrType.invalidHandle,
        message: 'Tailscale account was closed while starting.',
      );
    }
    try {
      final stale = Directory(dir);
      if (await stale.exists()) {
        if (!isStillCurrent()) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        await stale.delete(recursive: true);
      }
    } on FileSystemException catch (e) {
      throw TailscaleErr(
        type: TailscaleErrType.io,
        message: 'Failed to clear previous control server state: ${e.message}',
      );
    }
  }

  static var _revokeSeq = 0;

  /// Starts a stopped node from [dir] only to log it out of [owner]'s control
  /// server, using an internal non-matching registry id so worker isolates
  /// calling `lookupNode(owner.id)` can never grab a revocation-only node.
  Future<void> _revokeStoredNode(
    TailscaleAccount owner,
    String dir,
    Duration timeout, {
    bool Function()? isStillCurrent,
  }) async {
    void ensureCurrent() {
      if (isStillCurrent != null && !isStillCurrent()) {
        throw const TailscaleErr(
          type: TailscaleErrType.invalidHandle,
          message: 'Tailscale account was closed while starting.',
        );
      }
    }

    ensureCurrent();
    final revocationAccount = owner.copyWith(
      id: '__revoke__:${owner.id}:${++_revokeSeq}',
    );
    int? handle;
    try {
      handle = await _engine.openNode(
        account: revocationAccount,
        stateDir: dir,
        defaultHostname: _defaultHostname(),
      );
      ensureCurrent();
      await _engine.startNode(handle).timeout(timeout);
      ensureCurrent();
      final h = handle;
      handle = null;
      await _engine.logoutNode(h, timeout);
    } finally {
      if (handle != null) await _engine.closeNode(handle);
    }
  }

  Future<void> _deleteStateDir(String accountId) async {
    try {
      final root = p.normalize(p.absolute(await stateRootDir()));
      final dir = await stateDirFor(accountId, stateRoot: root);
      await _deleteDirWithinRoot(dir, root: root, label: accountId);
    } catch (e, s) {
      Loggers.app.warning('tailscale state cleanup ($accountId)', e, s);
    }
  }

  Future<void> _deleteDirWithinRoot(
    String dirPath, {
    String? root,
    required String label,
  }) async {
    try {
      final normRoot = p.normalize(p.absolute(root ?? await stateRootDir()));
      final dir = Directory(dirPath);
      final normTarget = p.normalize(p.absolute(dir.path));
      if (!p.isWithin(normRoot, normTarget)) {
        Loggers.app.warning(
          'tailscale state cleanup refused outside root ($label)',
        );
        return;
      }
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e, s) {
      Loggers.app.warning('tailscale state cleanup ($label)', e, s);
    }
  }

  void _setState(String accountId, TailscaleNodeState next) {
    if (_states[accountId] == next) return;
    _states[accountId] = next;
    if (!_stateController.isClosed) {
      _stateController.add((accountId, next));
    }
  }
}
