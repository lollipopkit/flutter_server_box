import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/core/tailscale/socket.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;

typedef TailscaleStatusParser = ts_ffi.TailscaleStatusItem Function(String raw);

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
  final _loginWatches = <int>{};
  final _stateController =
      StreamController<(String accountId, TailscaleNodeState state)>.broadcast();

  String? _cachedStateRoot;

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

  /// Device-local state directory for one [accountId].
  Future<String> stateDirFor(String accountId, {String? stateRoot}) async {
    final root = stateRoot ?? await stateRootDir();
    final safe = _sanitizeAccountDirName(accountId);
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

  static String _sanitizeAccountDirName(String accountId) {
    final trimmed = accountId.trim();
    if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') {
      throw TailscaleErr(
        type: TailscaleErrType.invalidArg,
        message: 'Invalid Tailscale account id: $accountId',
      );
    }
    final safe = trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (safe.isEmpty || safe == '.' || safe == '..') {
      throw TailscaleErr(
        type: TailscaleErrType.invalidArg,
        message: 'Invalid Tailscale account id: $accountId',
      );
    }
    return safe;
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
  }) async {
    if (!isAvailable) {
      throw const TailscaleErr(
        type: TailscaleErrType.unavailable,
        message: 'Userspace Tailscale is unavailable in this build',
      );
    }
    // Wait for any in-flight disconnect/logout on this account so we never
    // pick up a transient handle being closed or logged out.
    while (true) {
      final closing =
          _closing[account.id] ?? _closing[_sanitizeAccountDirName(account.id)];
      if (closing == null) break;
      await closing.catchError((Object _) {});
    }
    final existing = _handles[account.id] ?? _engine.lookupNode(account.id);
    if (existing > 0) {
      _handles[account.id] = existing;
      _knownAccounts[account.id] = account;
      return existing;
    }
    final inFlight = _opening[account.id];
    if (inFlight != null) return inFlight;

    final epoch = _epochs[account.id] ?? 0;
    final future = () async {
      final dir = await stateDirFor(account.id, stateRoot: stateRoot);
      final handle = await _engine.openNode(
        account: account,
        stateDir: dir,
        defaultHostname: _defaultHostname(),
      );
      try {
        if ((_epochs[account.id] ?? 0) != epoch) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        await _engine.startNode(handle);
        if ((_epochs[account.id] ?? 0) != epoch) {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidHandle,
            message: 'Tailscale account was closed while starting.',
          );
        }
        _handles[account.id] = handle;
        _knownAccounts[account.id] = account;
        await refreshState(account.id, handle: handle);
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
    try {
      await _engine.waitUp(handle, timeout);
      await refreshState(account.id, handle: handle);
      return handle;
    } on TailscaleErr catch (e) {
      await refreshState(account.id, handle: handle);
      if (e.type == TailscaleErrType.internal ||
          e.type == TailscaleErrType.invalidHandle) {
        await disconnect(account.id);
      }
      rethrow;
    } catch (_) {
      await refreshState(account.id, handle: handle);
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

  /// Polls the native node for its current state and emits updates.
  Future<TailscaleNodeState> refreshState(
    String accountId, {
    int? handle,
  }) async {
    final h = handle ?? _handles[accountId] ?? _engine.lookupNode(accountId);
    if (h <= 0) {
      const stopped = TailscaleNodeState();
      _setState(accountId, stopped);
      return stopped;
    }
    try {
      final snap = await _engine.getState(h);
      _setState(accountId, snap);
      return snap;
    } on TailscaleErr catch (e) {
      if (e.type == TailscaleErrType.invalidHandle) {
        _handles.remove(accountId);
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
    return TailscaleTailnetStatus.fromFfi(item);
  }

  static ts_ffi.TailscaleStatusItem _parseStatus(String raw) =>
      ts_ffi.tailscaleParseStatus(raw: raw);

  /// Dials a TCP connection to [host]:[port] through [account]'s tailnet.
  Future<TailscaleConn> dialTcp(
    TailscaleAccount account,
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 15),
    String? stateRoot,
  }) async {
    final handle = await ensureStarted(account, stateRoot: stateRoot);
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

  /// Dials a `dart:io` [Socket] bridged to [account]'s tailnet, suitable for
  /// `HttpClient.connectionFactory` (Monitor HTTP over Tailscale).
  Future<Socket> connectSocket(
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
      return await bridgeTailscaleConnToSocket(conn, timeout: timeout);
    } catch (_) {
      conn.destroy();
      rethrow;
    }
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
    final future = connectSocket(
      account,
      host,
      port,
      timeout: timeout,
      stateRoot: stateRoot,
    ).then((socket) {
      if (!cancelled) return socket;
      socket.destroy();
      throw const SocketException('Connection attempt cancelled');
    });
    future.ignore();
    return ConnectionTask.fromSocket(future, () => cancelled = true);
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
  }) {
    _bumpEpoch(accountId);
    final pending = _opening.remove(accountId);
    return _runTrackedClose(accountId, () async {
      Object? logoutError;
      StackTrace? logoutStack;
      final handle = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
      if (handle > 0) {
        try {
          await _engine.logoutNode(handle, timeout);
        } catch (e, s) {
          logoutError = e;
          logoutStack = s;
        }
      }
      if (pending != null) {
        await pending.catchError((Object _) => 0);
      }
      final leftover = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
      if (leftover > 0) {
        try {
          await _engine.logoutNode(leftover, timeout);
        } catch (e, s) {
          logoutError ??= e;
          logoutStack ??= s;
        }
      } else if (handle <= 0 &&
          account != null &&
          isAvailable &&
          await hasLocalState(accountId)) {
        // Node is currently stopped, but persisted tailnet credentials exist:
        // briefly start and revoke the node key with the control plane before
        // wiping disk state so the node does not linger orphaned in the tailnet.
        int? tmpHandle;
        try {
          final dir = await stateDirFor(accountId);
          tmpHandle = await _engine.openNode(
            account: account,
            stateDir: dir,
            defaultHostname: _defaultHostname(),
          );
          await _engine.startNode(tmpHandle).timeout(timeout);
          await _engine.logoutNode(tmpHandle, timeout);
          tmpHandle = null;
        } catch (e, s) {
          logoutError = e;
          logoutStack = s;
          if (tmpHandle != null) {
            await _engine.closeNode(tmpHandle);
          }
        }
      }
      _setState(accountId, const TailscaleNodeState());
      if (logoutError != null) {
        Error.throwWithStackTrace(
          logoutError,
          logoutStack ?? StackTrace.current,
        );
      }
      await _deleteStateDir(accountId);
    });
  }

  /// Stops and resets [old]'s runtime state when its connection parameters
  /// change; wipes local state when switching control servers.
  Future<void> onAccountUpdated(
    TailscaleAccount old,
    TailscaleAccount fresh,
  ) async {
    _knownAccounts[fresh.id] = fresh;
    if (old.sameConnectionConfigAs(fresh)) return;
    await disconnect(
      fresh.id,
      deleteState: !old.sameControlServerAs(fresh),
    );
  }

  /// Stops [account]'s node and deletes its device-local state directory.
  Future<void> onAccountDeleted(TailscaleAccount account) async {
    _knownAccounts.remove(account.id);
    await disconnect(account.id, deleteState: true);
  }

  /// Reconciles live nodes and on-disk state directories against [accounts]
  /// after backup restore or sync reload, even if no Tailscale UI provider has
  /// been instantiated yet.
  Future<void> reconcileAccounts(
    List<TailscaleAccount> accounts, {
    List<TailscaleAccount>? previous,
  }) async {
    final byId = {for (final a in accounts) a.id: a};
    final prevById = <String, TailscaleAccount>{
      ..._knownAccounts,
      if (previous != null)
        for (final a in previous) a.id: a,
    };
    final trackedIds = <String>{
      ..._handles.keys,
      ..._opening.keys,
      ...prevById.keys,
    };
    for (final id in trackedIds) {
      final fresh = byId[id];
      final old = prevById[id];
      if (fresh == null) {
        _knownAccounts.remove(id);
        await disconnect(id, deleteState: true);
      } else if (old != null && !old.sameConnectionConfigAs(fresh)) {
        await onAccountUpdated(old, fresh);
      }
    }
    _knownAccounts
      ..clear()
      ..addAll(byId);

    // Clean up any orphaned state subdirectories left by synced deletions.
    try {
      final root = Directory(await stateRootDir());
      if (!await root.exists()) return;
      final normRoot = p.normalize(p.absolute(root.path));
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = p.basename(entity.path);
        final activeDirs = <String>{
          for (final a in accounts) _sanitizeAccountDirName(a.id),
          for (final id in _knownAccounts.keys) _sanitizeAccountDirName(id),
          for (final id in _handles.keys) _sanitizeAccountDirName(id),
          for (final id in _opening.keys) _sanitizeAccountDirName(id),
          for (final id in _closing.keys) _sanitizeAccountDirName(id),
        };
        if (name == '_logs' || activeDirs.contains(name)) continue;
        final normTarget = p.normalize(p.absolute(entity.path));
        if (!p.isWithin(normRoot, normTarget)) continue;
        await _runTrackedClose(name, () async {
          final stillActive =
              _knownAccounts.keys.any(
                (id) => _sanitizeAccountDirName(id) == name,
              ) ||
              _handles.keys.any((id) => _sanitizeAccountDirName(id) == name) ||
              _opening.keys.any((id) => _sanitizeAccountDirName(id) == name);
          if (!stillActive && await entity.exists()) {
            await entity.delete(recursive: true);
          }
        });
      }
    } catch (e, s) {
      Loggers.app.warning('tailscale reconcile state cleanup', e, s);
    }
  }

  /// Whether [accountId] has non-empty persisted `tsnet` state on disk.
  Future<bool> hasLocalState(String accountId) async {
    try {
      final dir = Directory(await stateDirFor(accountId));
      if (!await dir.exists()) return false;
      return !(await dir.list(followLinks: false).isEmpty);
    } catch (_) {
      return false;
    }
  }

  /// Closes every active userspace node (used on shutdown or tests).
  Future<void> closeAll() async {
    final ids = {..._handles.keys, ..._states.keys, ..._opening.keys}.toList();
    for (final id in ids) {
      _bumpEpoch(id);
    }
    _handles.clear();
    _knownAccounts.clear();
    for (final id in ids) {
      _setState(id, const TailscaleNodeState());
    }
    await _engine.closeAllNodes();
  }

  Future<void> _deleteStateDir(String accountId) async {
    try {
      final root = p.normalize(p.absolute(await stateRootDir()));
      final dir = Directory(await stateDirFor(accountId, stateRoot: root));
      final normTarget = p.normalize(p.absolute(dir.path));
      if (!p.isWithin(root, normTarget)) {
        Loggers.app.warning(
          'tailscale state cleanup refused outside root ($accountId)',
        );
        return;
      }
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e, s) {
      Loggers.app.warning('tailscale state cleanup ($accountId)', e, s);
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
