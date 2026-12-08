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

  /// Device-local state directory for one [accountId].
  Future<String> stateDirFor(String accountId, {String? stateRoot}) async {
    final root = stateRoot ?? await stateRootDir();
    final safe = accountId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return p.join(root, safe);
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
    final existing = _handles[account.id] ?? _engine.lookupNode(account.id);
    if (existing > 0) {
      _handles[account.id] = existing;
      return existing;
    }
    final inFlight = _opening[account.id];
    if (inFlight != null) return inFlight;

    final future = () async {
      final dir = await stateDirFor(account.id, stateRoot: stateRoot);
      final handle = await _engine.openNode(
        account: account,
        stateDir: dir,
        defaultHostname: _defaultHostname(),
      );
      _handles[account.id] = handle;
      try {
        await _engine.startNode(handle);
        await refreshState(account.id, handle: handle);
        return handle;
      } catch (_) {
        _handles.remove(account.id);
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
    final initial = await refreshState(account.id, handle: handle);
    if (initial.isRunning) return initial;
    await _engine.startLoginInteractive(handle);

    final deadline = DateTime.now().add(waitForUrl);
    var snap = await refreshState(account.id, handle: handle);
    while (snap.authUrl == null &&
        !snap.isRunning &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      snap = await refreshState(account.id, handle: handle);
    }
    if (!snap.isRunning && _loginWatches.add(handle)) {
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

  /// Stops [accountId]'s running node while keeping its local state on disk so
  /// reconnecting does not require signing in again.
  Future<void> disconnect(String accountId) async {
    final handle = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
    if (handle > 0) {
      await _engine.closeNode(handle);
    }
    _setState(accountId, const TailscaleNodeState());
  }

  /// Logs out from the control server and wipes the device-local `tsnet` state
  /// directory for [accountId].
  Future<void> logout(
    String accountId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final handle = _handles.remove(accountId) ?? _engine.lookupNode(accountId);
    if (handle > 0) {
      await _engine.logoutNode(handle, timeout);
    }
    await _deleteStateDir(accountId);
    _setState(accountId, const TailscaleNodeState());
  }

  /// Stops and resets [old]'s runtime state when its connection parameters
  /// change; wipes local state when switching control servers.
  Future<void> onAccountUpdated(
    TailscaleAccount old,
    TailscaleAccount fresh,
  ) async {
    if (old.sameConnectionConfigAs(fresh)) return;
    await disconnect(fresh.id);
    if (!old.sameControlServerAs(fresh)) {
      await _deleteStateDir(fresh.id);
    }
  }

  /// Stops [account]'s node and deletes its device-local state directory.
  Future<void> onAccountDeleted(TailscaleAccount account) async {
    await disconnect(account.id);
    await _deleteStateDir(account.id);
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
    final ids = {..._handles.keys, ..._states.keys}.toList();
    _handles.clear();
    for (final id in ids) {
      _setState(id, const TailscaleNodeState());
    }
    await _engine.closeAllNodes();
  }

  Future<void> _deleteStateDir(String accountId) async {
    try {
      final dir = Directory(await stateDirFor(accountId));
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
