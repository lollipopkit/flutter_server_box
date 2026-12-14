import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/files.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/backend/sftp_escalation.dart';
import 'package:server_box/data/file/backend/sftp_sudo.dart';
import 'package:server_box/data/file/backend/sftp_timeout.dart';
import 'package:server_box/data/file/backend/ssh.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/ssh_file_edit.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_issue.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/src/rust/api/files.dart' as files;
import 'package:server_box/view/page/file/args.dart';
import 'package:server_box/view/page/file/file_browser.dart';
import 'package:server_box/view/page/file/file_edit.dart';
import 'package:server_box/view/page/file/send_to.dart';
import 'package:server_box/view/page/file/show_transfers.dart';
import 'package:server_box/view/page/routes.dart';
import 'package:server_box/view/page/ssh/page/args.dart';

export 'package:server_box/view/page/file/args.dart' show ServerFilePageArgs;

/// A server's files.
///
/// A [FileBrowserPage] over whichever backend this server's SSH connection
/// carries — SFTP, or `scp` and a shell — plus what only a server has:
/// somewhere to escalate to, an archive that can be unpacked in place, an
/// editor that has to fetch the file first, and a transfer queue. None of that
/// depends on which protocol is underneath, which is why one page serves both.
class SftpPage extends ConsumerStatefulWidget {
  final ServerFilePageArgs args;

  /// Called when opening the SSH file backend fails. Returning true hands
  /// off to another transport so this page stays quiet while it is swapped out.
  final Future<bool> Function(Object error)? onOpenFailed;

  /// Called once the SSH file backend opens successfully.
  final VoidCallback? onOpened;

  /// Overrides Retry on the error view so a dual-transport wrapper can restart
  /// resolution from the configured primary transport.
  final VoidCallback? onRetry;

  const SftpPage({
    super.key,
    required this.args,
    this.onOpenFailed,
    this.onOpened,
    this.onRetry,
  });

  @override
  ConsumerState<SftpPage> createState() => _SftpPageState();

  static const route = AppRouteArg<String, ServerFilePageArgs>(
    page: SftpPage.new,
    path: '/sftp',
  );
}

class _SftpPageState extends ConsumerState<SftpPage> {
  /// Resolved in [_open] rather than in `initState`, and not `final` because
  /// [_retry] resolves it again.
  late SSHClient _client;
  late SftpSudoHelper _sudoHelper;

  /// The server as it was when the browser's backend was opened: what the
  /// listing, and so any answer given about it, is of. Null until then.
  Spi? _openedOn;
  String? _openedRouteDigest;
  late _SudoEscalation _escalation;

  /// Whether every operation goes through sudo without trying first. Turned on
  /// by hand, and by an escalation that worked: the next file in the same
  /// directory is not going to be any more readable than the last.
  final _sudoMode = false.vn;

  final _stateKey = Object();

  /// The home directory, the remembered path, and the SFTP channel, because
  /// the browser wants a backend and a place to start and both of those take a
  /// round trip.
  ///
  /// Replaceable, so that a connection that failed can be tried again without
  /// closing the page and opening it.
  Future<_SftpStart?>? _activeStart;

  Future<_SftpStart?> _ensureStart() => _activeStart ??= _opening();

  /// The server this page was opened on, as the route named it.
  ///
  /// Its **id** is what this is for. Everything else about it is a snapshot
  /// taken when the tab opened, and a tab outlives an edit — see [_current].
  Spi get _spi => widget.args.spi;

  /// The server as it is now: what the page opens on, and, while it still
  /// reaches what the listing was of, what a transfer carries ([_refOf]). The
  /// queued job takes its own copy of the credentials and the transport into
  /// an isolate, so a snapshot would send with a key or password edited since.
  ///
  /// Falls back to the snapshot for a server that has since been deleted,
  /// which is the one case the provider has nothing to say about.
  Spi get _current {
    try {
      return ref.read(serverProvider(_spi.id)).spi;
    } catch (e) {
      Loggers.app.warning('No live server for ${_spi.id}', e);
      return _spi;
    }
  }

  bool _sameOpenedEndpoint(Spi next) {
    final opened = _openedOn;
    if (opened == null) return true;
    if (!sameFileEndpoint(opened, next)) return false;
    final openedDigest = _openedRouteDigest;
    return openedDigest == null || fileEndpointRouteDigest(next) == openedDigest;
  }

  /// [SshFileRef.forServer] on the server the listing is of, so what is sent
  /// from it, or replaced on approval given in it, is where it was shown; an
  /// edit that points the server elsewhere opens the browser again (`build`).
  SshFileRef _refOf(String path) {
    final now = _current;
    final opened = _openedOn;
    return SshFileRef.forServer(
      opened == null || _sameOpenedEndpoint(now) ? now : opened,
      path,
    );
  }

  @override
  void dispose() {
    final active = _activeStart;
    if (active != null) _release(active);
    _sudoMode.dispose();
    super.dispose();
  }

  /// Closes the channel this page opened, not the connection, which the server
  /// provider owns. Ignores a start that never got one.
  void _release(Future<_SftpStart?> start) =>
      start.then((start) => start?.backend.close()).ignore();

  void _retry() {
    if (!mounted) return;
    if (widget.onRetry case final onRetry?) {
      onRetry();
      return;
    }
    final previous = _activeStart;
    if (previous != null) _release(previous);
    final started = _opening();
    _activeStart = started;
    ref.read(_sftpStartProvider(_stateKey).notifier).set(started);
  }

  void _openTerminal() {
    final spi = _current;
    if (widget.args.actionsSink != null) {
      ref.read(terminalRequestsProvider.notifier).add(spi);
      ref.read(homeTabRequestProvider.notifier).go(AppTab.ssh);
    } else {
      unawaited(
        AppRoutes.openSsh(context, SshPageArgs(source: ServerSource(spi))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = ref.watch(_sftpStartProvider(_stateKey)) ?? _ensureStart();
    ref.listen(serverProvider(_spi.id).select((s) => s.spi), (_, next) {
      if (_openedOn != null && !_sameOpenedEndpoint(next)) _retry();
    });
    if (getIt.isRegistered<ServerStore>()) {
      ref.listen(
        serversProvider.select(
          (s) => (spi: s.servers[_spi.id], rev: s.routeRevision),
        ),
        (_, next) {
          if (_openedOn == null) return;
          final nextSpi = next.spi ?? _current;
          if (!_sameOpenedEndpoint(nextSpi)) _retry();
        },
      );
    }
    return FutureWidget(
      future: start,
      loading: _buildPlaceholder(UIs.centerLoading),
      error: (e, _) {
        final isPwChange =
            e is SSHErr && e.type == SSHErrType.passwordChangeRequired;
        return _buildPlaceholder(
          PageIssueView(
            title: isPwChange
                ? libL10n.authRequired
                : switch (classifyFileError(e)) {
                    FileIssue.timeout => libL10n.timeout,
                    FileIssue.denied => libL10n.permissionDenied,
                    _ => l10n.serverUnreachable,
                  },
            // Only for the one failure it can do anything about. A host with no
            // SFTP subsystem fails here on every visit and nothing else in the
            // app mentions that there is another way — see `SftpUnavailable`.
            explain: isPwChange
                ? e.solution
                : (e is SftpUnavailable ? l10n.sftpUnavailableUseScp : null),
            detail: isPwChange ? e.message : '$e',
            suggestion: isPwChange
                ? FilledButton.icon(
                    onPressed: _openTerminal,
                    icon: const Icon(Icons.terminal),
                    label: Text(libL10n.terminal),
                  )
                : null,
            onRetry: _retry,
          ),
        );
      },
      success: (start) {
        if (start == null) return _buildPlaceholder(UIs.placeholder);
        return FileBrowserPage(
          args: FileBrowserArgs(
            backend: start.backend,
            // A server's files start at the top. Anywhere lower would be a
            // sandbox this app cannot enforce anyway.
            root: '/',
            initialPath: start.path,
            homePath: start.home,
            isPickDir: widget.args.isSelect,
            actionsSink: widget.args.actionsSink,
            onPathChanged: _onPathChanged,
            extraActions: _toolbarActions,
            createActions: _createActions,
            entryActions: _entryActions,
            pathTrailing: _sudoMode.listenVal(
              (on) => on
                  ? Icon(Icons.security, size: 16, color: UIs.primaryColor)
                  : UIs.placeholder,
            ),
            pathHistory: const _GotoHistory(),
            refOf: _refOf,
            onOpenFile: _openFile,
          ),
        );
      },
    );
  }

  /// The same chrome the browser would draw, around whatever is not a browser
  /// yet: without it a pushed page has no title and no way back while it
  /// connects.
  Widget _buildPlaceholder(Widget body) {
    if (widget.args.actionsSink != null) return Scaffold(body: body);
    return Scaffold(
      appBar: CustomAppBar(title: Text(_spi.name)),
      body: body,
    );
  }

  void _onPathChanged(String path) {
    widget.args.onPathChanged?.call(path);
    if (Stores.setting.sftpOpenLastPath.fetch()) {
      Stores.history.sftpLastPath.put(_spi.id, _normalizeSftpPath(path));
    }
  }
}

/// Where the browser opens, and on what.
class _SftpStart {
  const _SftpStart({
    required this.backend,
    required this.home,
    required this.path,
  });

  final FileBackend backend;

  /// This user's home directory, as the server reports it.
  final String home;

  /// Where to open: what the caller asked for, else where this server was left
  /// last time, else home.
  final String path;
}

final _sftpStartProvider = NotifierProvider.autoDispose
    .family<_SftpStartNotifier, Future<_SftpStart?>?, Object>(
      _SftpStartNotifier.new,
    );

final class _SftpStartNotifier extends Notifier<Future<_SftpStart?>?> {
  _SftpStartNotifier(this.key);

  final Object key;

  @override
  Future<_SftpStart?>? build() => null;

  void set(Future<_SftpStart?> start) => state = start;
}

extension _Open on _SftpPageState {
  Duration get _opTimeout =>
      sftpOperationTimeout(Stores.setting.timeout.fetch());

  /// [_open], marked as handled from the moment it exists.
  ///
  /// The page's [FutureWidget] only subscribes on its next build, and
  /// `ensureShellClient` can fail before then — a server past its reconnect
  /// limit refuses at once. A future that fails with nobody listening is
  /// reported as uncaught (SERVERBOX-9S), though the error view would have
  /// shown it a frame later. `ignore` adds a listener and changes nothing for
  /// the ones that come after it.
  Future<_SftpStart?> _opening() => _open()..ignore();

  Future<_SftpStart?> _open() async {
    try {
      final start = await _openSsh();
      if (mounted) widget.onOpened?.call();
      return start;
    } catch (e) {
      final fallback = widget.onOpenFailed;
      if (fallback != null && mounted && await fallback(e)) {
        return null;
      }
      rethrow;
    }
  }

  Future<_SftpStart> _openSsh() async {
    // [_current], not `_spi`, and read once for everything below. The page
    // holds the server as it was when the route was pushed, and a tab outlives
    // an edit — so opening has to use the settings the editor just wrote, on
    // this attempt and on every retry.
    //
    // Once, because it was three separate decisions and only one of them was
    // made this way: the transport came from `_current` while the sudo helper
    // and the home-directory guess still came off the snapshot. Changing a
    // server's SSH user and pressing Retry then opened the protocol the user
    // had chosen and asked for a password labelled with the account they had
    // just moved away from.
    final spi = _current;

    // `ensureShellClient`, not `state.client`: pressing a server's file button
    // is asking to reach it, so a server that is merely not connected yet
    // connects rather than reporting that it is not connected — and Retry
    // then does something, where re-reading a provider that has not changed
    // could only fail again.
    //
    // This is also where `initState` used to read `state.client!` and crash
    // the page red. The file tab restores its sessions on the first frame,
    // while the provider is still connecting, so a relaunch with a server tab
    // open hit that null every time. As a failure of `_open` it lands in the
    // error branch this page already draws.
    final client = await ref
        .read(serverProvider(spi.id).notifier)
        .ensureShellClient();
    _client = client;
    _openedOn = spi;
    _openedRouteDigest = fileEndpointRouteDigest(spi);
    final connectedUser =
        sshClientUsername(client) ?? SpiRouteQuery.primarySshUserOf(spi);
    _sudoHelper = SftpSudoHelper(
      spi: spi,
      exec: SshExec(client),
      connectedUser: connectedUser,
      knownPassword: () => SudoPassword.known(spi.id),
      forgetPassword: () => SudoPassword.forget(spi.id),
      askPassword: () async {
        if (!mounted) return null;
        return SudoPassword.ask(
          context,
          spi.id,
          label: connectedUser,
        );
      },
    );
    _escalation = _SudoEscalation(
      helper: _sudoHelper,
      mode: _sudoMode,
      contextProvider: () => mounted ? context : null,
    );

    final home = await _homeDir(spi);
    final backend = await openSshFileBackend(
      _client,
      transport: spi.sshUsage?.fileTransport ?? SshFileTransport.sftp,
      escalation: _escalation,
      timeout: _opTimeout,
    );
    try {
      return _SftpStart(
        backend: backend,
        home: home,
        // Checked like the other three: an `initPath` that has since been
        // deleted or become unreadable opened the browser straight onto a
        // listing error with nothing to press.
        path:
            await _openable(backend, widget.args.initPath) ??
            await _lastPath(backend) ??
            await _openable(backend, home) ??
            '/',
      );
    } catch (_) {
      unawaited(backend.close().catchError((_) {}));
      rethrow;
    }
  }

  /// Whether [error] from a startup directory probe indicates the SSH link or
  /// SFTP subsystem itself failed (rather than a missing or unreadable path),
  /// so `_open()` can report it to `onOpenFailed` for transport failover.
  bool _isStartupTransportError(Object error) =>
      _client.isClosed ||
      error is SocketException ||
      error is TimeoutException ||
      error is SSHError ||
      error is SSHErr ||
      isSftpTransportFailure(error) ||
      error is ProcessException;

  /// [path] if it can be listed, else null.
  ///
  /// The remembered path has always been checked this way; the home directory
  /// was not, and a home that cannot be listed is not rare — a user whose home
  /// is `/root` by way of the fallback below, an account with no home on this
  /// host, a chrooted SFTP subsystem. Unchecked it opened the browser onto a
  /// permission error every single time, with nothing to press: the roots
  /// offered by that error view come from a monitor agent, and this is SFTP.
  ///
  /// `/` is the last resort rather than a failure. It is the same place the
  /// browser's root already is, so going up from anywhere reaches it anyway.
  Future<String?> _openable(FileBackend backend, String? path) async {
    if (path == null) return null;
    try {
      await backend.list(path);
      return path;
    } catch (e) {
      if (_isStartupTransportError(e)) rethrow;
      return null;
    }
  }

  /// Asked of the server rather than assumed: a user's home is wherever
  /// `passwd` says it is, and only the guess is `/home/<user>`.
  ///
  /// [spi] is passed in rather than read off the page, which held the snapshot
  /// the tab was opened with: after an edit the fallback named the old user's
  /// home even though the connection was the new user's.
  Future<String> _homeDir(Spi spi) async {
    final user =
        sshClientUsername(_client) ?? SpiRouteQuery.primarySshUserOf(spi) ?? '';
    String? passwd;
    try {
      final result = await _client.runWithResult(
        files.filesHomeCommand(user: user),
      );
      final stderrText = result.stderr.string.trim();
      final stdoutText = result.stdout.string;
      final combined = stderrText.isEmpty
          ? stdoutText
          : '$stderrText\n$stdoutText';
      if (result.exitCode != 0 && isPasswordChangeRequiredMessage(combined)) {
        throw SSHErr(
          type: SSHErrType.passwordChangeRequired,
          message: stderrText.isNotEmpty ? stderrText : stdoutText.trim(),
        );
      }
      passwd = stdoutText;
    } on SSHErr {
      rethrow;
    } catch (_) {
      // A server without `getent`, or one that refused to run anything. The
      // guess is still better than refusing to open.
    }
    return files.filesHomeFrom(output: passwd, user: user);
  }

  /// Where this server was left, if it is still listable — a remembered path
  /// that has since been deleted should not be what the browser opens into.
  Future<String?> _lastPath(FileBackend backend) async {
    if (!Stores.setting.sftpOpenLastPath.fetch()) return null;
    final remembered = Stores.history.sftpLastPath.fetch(_spi.id);
    if (remembered == null) return null;
    return _openable(backend, _normalizeSftpPath(remembered));
  }
}

extension _Actions on _SftpPageState {
  List<BarAction> _toolbarActions(FileBrowserHandle handle) => [
    transfersBarAction(context),
    if (_sudoHelper.enabled)
      BarAction.listen(
        listenable: _sudoMode,
        build: (_) => BarAction(
          icon: Icons.security,
          label: l10n.trySudo,
          color: _sudoMode.value ? UIs.primaryColor : null,
          onTap: () {
            _sudoMode.value = !_sudoMode.value;
            handle.refresh();
          },
        ),
      ),
  ];

  /// Uploading is done to the directory, not to a file in it.
  List<ContextMenuAction> _createActions(FileBrowserHandle handle) => [
    ContextMenuAction(
      icon: Icons.upload_file,
      text: libL10n.upload,
      onTap: () => _upload(handle),
    ),
  ];

  List<ContextMenuAction> _entryActions(
    FileBrowserHandle handle,
    FileEntry entry,
    String fullPath,
  ) => [
    if (!entry.isDir) ...[
      ContextMenuAction(
        icon: Icons.edit,
        text: libL10n.edit,
        onTap: () => _openEntry(handle, entry, fullPath, forceEditor: true),
      ),
      ContextMenuAction(
        icon: Icons.download,
        text: libL10n.download,
        onTap: () => _download(entry, fullPath),
      ),
      if (_canDecompress(entry.name))
        ContextMenuAction(
          icon: Icons.folder_zip,
          text: libL10n.decompress,
          onTap: () => _decompress(handle, entry, fullPath),
        ),
    ],
  ];

  void _openFile(
    FileBrowserHandle handle,
    FileEntry entry,
    String fullPath,
  ) => _openEntry(handle, entry, fullPath, forceEditor: false);

  void _download(FileEntry entry, String fullPath) {
    context.showSheet(
      title: libL10n.attention,
      child: Text('${l10n.dl2Local(entry.name)}\n${l10n.keepForeground}'),
      actions: [
        Btn.cancel(),
        TextButton(
          onPressed: () async {
            context.popSheet();
            // The transfer worker creates the destination itself, but it runs
            // in an isolate — and on desktop the first write into
            // [Paths.file] is what raises the documents-folder prompt. Doing
            // it here means a refusal is answered by this page, in front of
            // the user who just asked for the download.
            try {
              await LocalFiles.ensure();
            } catch (e, s) {
              Loggers.app.warning('Prepare ${Paths.file}', e, s);
              if (mounted) context.showErrSheet(e, s);
              return;
            }
            if (!mounted) return;
            ref
                .read(fileTransferProvider.notifier)
                .add(
                  FileTransfer(
                    from: _refOf(fullPath),
                    to: LocalFileRef(serverLocalPath(_spi.id, fullPath)),
                    // This app's own copy of the server's file.
                    replace: true,
                  ),
                );
          },
          child: Text(libL10n.download),
        ),
      ],
    );
  }

  Future<void> _upload(FileBrowserHandle handle) async {
    final from = await context.showSheet<int>(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Btn.tile(
            icon: const Icon(Icons.open_in_new),
            text: libL10n.system,
            onTap: () => context.popSheet(1),
          ),
          Btn.tile(
            icon: const Icon(Icons.folder),
            text: libL10n.inner,
            onTap: () => context.popSheet(0),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final local = switch (from) {
      0 => await AppRoutes.openLocalFiles(
        context,
        const LocalFilePageArgs(isPickFile: true),
      ),
      1 => await Pfs.pickFilePath(),
      _ => null,
    };
    if (local == null || !mounted) return;

    final name = local.split(Platform.pathSeparator).lastOrNull;
    if (name == null || name.isEmpty) return;
    final remote = '${handle.path}/$name';
    Loggers.app.info('SFTP upload local: $local, remote: $remote');
    // Everything below is asked of, and sent to, the server the browser is
    // open on: an answer about one endpoint is no approval for another.
    final spi = _openedOn;
    if (spi == null) return;
    final expectedDigest = _openedRouteDigest ?? fileEndpointRouteDigest(spi);
    if (!_stillOn(spi, expectedDigest: expectedDigest)) return;
    final settled = await settleTakenNames(context, handle.backend, [
      (name: name, isDir: false, path: remote),
    ]);
    if (settled == null || !settled.go.contains(remote) || !mounted) return;
    if (!_stillOn(spi, expectedDigest: expectedDigest)) return;
    final replace = settled.replacing.containsKey(remote);

    if (!_sudoMode.value) {
      // Asked before the transfer starts rather than after it fails: an upload
      // is a queued job, and a job that dies on the far side reports its
      // refusal in a list nobody is looking at.
      if (await _sudoHelper.canWrite(handle.path)) {
        if (!_stillOn(spi, expectedDigest: expectedDigest)) return;
        ref
            .read(fileTransferProvider.notifier)
            .add(
              FileTransfer(
                from: LocalFileRef(local),
                to: _refOf(remote),
                replace: replace,
              ),
            );
        return;
      }
      if (!mounted || !await _escalation.confirmRetry()) return;
      if (!_stillOn(spi, expectedDigest: expectedDigest)) return;
    }

    final ok = await _uploadViaSudo(
      spi: spi,
      expectedDigest: expectedDigest,
      local: local,
      remote: remote,
      name: name,
      replace: replace,
    );
    if (ok) await handle.refresh();
  }

  /// Uploads somewhere this user cannot write: to `/tmp` as themselves, then
  /// into place as root. SFTP has no way to write a file it is refused, and
  /// piping the bytes through a shell would be a base64 round trip.
  Future<bool> _uploadViaSudo({
    required Spi spi,
    required String expectedDigest,
    required String local,
    required String remote,
    required String name,
    required bool replace,
  }) async {
    final pwd = await _sudoHelper.ensurePassword();
    if (pwd == null ||
        !mounted ||
        !_stillOn(spi, expectedDigest: expectedDigest)) {
      return false;
    }

    final staging = '/tmp/serverbox-upload-'
        '${DateTime.now().microsecondsSinceEpoch}-$name';
    final completer = Completer<bool>();
    final reqId = ref
        .read(fileTransferProvider.notifier)
        .add(
          FileTransfer(
            from: LocalFileRef(local),
            to: _refOf(staging),
          ),
          completer: completer,
        );

    final (moved, err) = await context.showLoadingSheet(
      // No timeout: this waits for a transfer, whose length is the file's
      // business and not this dialog's.
      timeout: null,
      fn: () => _sudoHelper.finishUploadAsRoot(
        staging,
        remote,
        password: pwd,
        replace: replace,
        // A failed transfer leaves its error on the row; a cancelled one takes
        // the row with it, and only the completer's own answer says so.
        staged: completer.future.then((finished) {
          final status = ref.read(fileTransferProvider.notifier).get(reqId);
          if (status?.error != null) throw status!.error!;
          return finished;
        }),
      ),
    );
    if (moved != true || err != null) return false;
    _sudoMode.value = true;
    return true;
  }

  /// Whether the server is still reached the way it was when [spi] was read
  /// and [expectedDigest] was captured. One edited since is opened again, and
  /// nothing is sent this time.
  bool _stillOn(Spi spi, {required String expectedDigest}) {
    if (!mounted) return false;
    final current = _current;
    if (sameFileEndpoint(spi, current) &&
        fileEndpointRouteDigest(current) == expectedDigest) {
      return true;
    }
    Toast.error(libL10n.fail);
    _retry();
    return false;
  }

  Future<void> _decompress(
    FileBrowserHandle handle,
    FileEntry entry,
    String fullPath,
  ) async {
    final cmd = _getDecompressCmd(fullPath);
    if (cmd == null) {
      await context.showSheet(
        title: libL10n.error,
        child: Text('${libL10n.unsupported}: ${entry.name}'),
        actions: Btnx.oks,
      );
      return;
    }

    final confirm = await context.showSheet<bool>(
      title: libL10n.attention,
      child: SimpleMarkdown(data: '```sh\n$cmd\n```'),
      actions: Btnx.cancelRedOk,
    );
    if (confirm != true || !mounted) return;

    // In a terminal rather than silently: unpacking can take a while, can ask
    // about overwriting, and can fail in ways only its own output explains.
    await AppRoutes.openSsh(
      context,
      SshPageArgs(
        source: ServerSource(_spi),
        initCmd: files.filesInDirCommand(dir: handle.path, command: cmd),
      ),
    );
    await handle.refresh();
  }
}

extension _Edit on _SftpPageState {
  /// Previews or edits a remote file over SFTP/SCP.
  ///
  /// Uses a configured terminal editor (#489) for text-capable formats or an
  /// explicit Edit action; otherwise downloads within format-aware caps with a
  /// cancellable progress sheet and routes through the built-in preview/editor
  /// pipeline, falling back to the remote chunked viewer for oversized files.
  Future<void> _openEntry(
    FileBrowserHandle handle,
    FileEntry entry,
    String remotePath, {
    required bool forceEditor,
  }) async {
    final kindByName = classifyFilePreviewByName(entry.name);
    final isTextLike = switch (kindByName) {
      FilePreviewKind.text ||
      FilePreviewKind.markdown ||
      FilePreviewKind.structured ||
      FilePreviewKind.svg => true,
      _ => false,
    };

    final editor = Stores.setting.sftpEditor.fetch();
    if (editor.isNotEmpty && (forceEditor || isTextLike)) {
      final useSudo = _sudoMode.value && _sudoHelper.enabled;
      final cmd = files.filesEditorCommand(
        editor: editor,
        path: remotePath,
        sudo: useSudo,
      );
      await AppRoutes.openSsh(
        context,
        SshPageArgs(
          source: ServerSource(_spi),
          initCmd: cmd,
          initCmdSudo: useSudo,
        ),
      );
      await handle.refresh();
      return;
    }

    final downloadCap = forceEditor
        ? FilePreviewLimits.editorMaxBytes()
        : FilePreviewLimits.downloadCapFor(kindByName);
    final supportsRandomAccess = handle.backend.traits.randomAccess;
    // Capture the source reference before opening any viewer or awaiting
    // confirmations so later downloads use the exact endpoint that was opened.
    final sourceRef = _refOf(remotePath);

    Future<void> queueDownload() async {
      try {
        await LocalFiles.ensure();
      } catch (e, s) {
        Loggers.app.warning('Prepare ${Paths.file}', e, s);
        if (mounted) context.showErrSheet(e, s);
        return;
      }
      if (!mounted) return;
      final destPath = serverLocalPath(_spi.id, remotePath);
      final settled = await settleTakenNames(
        context,
        const LocalFileBackend(),
        [(name: entry.name, isDir: false, path: destPath)],
      );
      if (settled == null || settled.go.isEmpty || !mounted) return;
      ref.read(fileTransferProvider.notifier).add(
        FileTransfer(
          from: sourceRef,
          to: LocalFileRef(destPath),
          replace: settled.replacing.containsKey(destPath),
          approved: settled.replacing[destPath],
        ),
      );
      Toast.show(libL10n.download);
    }

    // Known binary formats stream directly in the chunked hex inspector instead
    // of downloading up to 20 MB first. Probe via `withoutEscalation()` so
    // permission errors fall through cleanly to the single sudo-capable
    // `SshFileEdit` coordinator without double sudo prompts.
    if (downloadCap == null && !_sudoMode.value) {
      final rawBackend = handle.backend.withoutEscalation();
      var fallbackToSudoCoordinator = false;
      FileEntry? fresh;
      try {
        fresh = await rawBackend.stat(remotePath, followLinks: true);
        if (fresh != null && fresh.kind == FileKind.file && fresh.size != null) {
          await rawBackend.read(remotePath, offset: 0).take(1).drain<void>();
        }
      } catch (e, s) {
        if (_sudoHelper.enabled && isPermissionDenied(e)) {
          fallbackToSudoCoordinator = true;
        } else {
          Loggers.app.warning('Failed to open $remotePath', e, s);
          if (mounted) Toast.error('${libL10n.fail}: ${entry.name}', body: '$e');
          return;
        }
      }
      if (!mounted) return;
      if (!fallbackToSudoCoordinator) {
        if (fresh == null || fresh.kind != FileKind.file || fresh.size == null) {
          Toast.error('${libL10n.fail}: ${entry.name}');
          return;
        }
        await openRemoteChunkedViewer(
          context,
          backend: rawBackend,
          remotePath: remotePath,
          title: entry.name,
          totalSize: fresh.size!,
          supportsRandomAccess: supportsRandomAccess,
          initialHex: true,
          onDownload: queueDownload,
        );
        return;
      }
    }

    final effectiveCap = downloadCap ?? FilePreviewLimits.editorMaxBytes();
    final localPath = serverStagingPath(_spi.id, remotePath);
    final coordinator = SshFileEdit(
      backend: handle.backend,
      sudoHelper: _sudoHelper,
      sudoMode: _sudoMode,
      confirmSudoRetry: _escalation.confirmRetry,
      fallbackSize: (path) async {
        final result = await SshExec(_client).run(
          files.filesSizeCommand(path: path),
        );
        if (result.exitCode != 0) return null;
        return files.filesParseSize(output: result.stdout);
      },
    );

    final (opened, err, cancelled) =
        await runCancellableDownload<SshFileEditOpenResult>(
          context,
          fileName: entry.name,
          fn: (onProgress, isCancelled, cancelSignal, beginCommit) =>
              coordinator.open(
                remotePath: remotePath,
                localPath: localPath,
                maxBytes: effectiveCap,
                onProgress: onProgress,
                cancelled: isCancelled,
                cancelSignal: cancelSignal,
                onBeforeCommit: beginCommit,
              ),
        );
    if (cancelled || err != null || opened == null || !mounted) return;

    final SshFileEditSession session;
    switch (opened) {
      case SshFileEditOpened(session: final s):
        session = s;
      case SshFileEditCancelled():
        return;
      case SshFileEditMissing():
        Toast.error('${libL10n.fail}: ${entry.name}');
        return;
      case SshFileEditUnsupported():
        Toast.error('${libL10n.unsupported}: ${entry.name}');
        return;
      case SshFileEditTooLarge(:final size, :final requiresSudo):
        if (requiresSudo) {
          // SFTP streaming cannot escalate via sudo; inform the user cleanly.
          Toast.show(
            l10n.fileTooLarge(
              entry.name,
              size.bytes2Str,
              effectiveCap.bytes2Str,
            ),
          );
          return;
        }
        await openRemoteChunkedViewer(
          context,
          backend: handle.backend,
          remotePath: remotePath,
          title: entry.name,
          totalSize: size,
          supportsRandomAccess: supportsRandomAccess,
          initialHex: isKnownBinaryPreviewKind(kindByName),
          onDownload: queueDownload,
        );
        return;
    }

    await openLocalPreviewOrEditor(
      context,
      nativePath: localPath,
      title: entry.name,
      modified: entry.modified,
      forceEditor: forceEditor,
      openEditor: (ctx) => openRemoteFileEditor(
        ctx,
        handle: handle,
        remotePath: remotePath,
        localPath: localPath,
        title: entry.name,
        saveBack: () => _saveBack(entry.name, localPath, session),
      ),
    );
  }

  Future<bool> _saveBack(
    String name,
    String localPath,
    SshFileEditSession session,
  ) async {
    if (!mounted) return false;
    final (saved, err) = await context.showLoadingSheet(
      timeout: null,
      fn: () => session.save(
        localPath,
        confirmOverwrite: () => confirmOverwriteRemoteFile(context, name),
      ),
    );
    return err == null && saved == true && mounted;
  }
}

/// [SftpEscalation] over the sudo helper.
///
/// The helper knows how to get a password and run a command with it; this says
/// when that is worth offering, and remembers that it worked.
final class _SudoEscalation implements SftpEscalation {
  const _SudoEscalation({
    required this.helper,
    required this.mode,
    required this.contextProvider,
  });

  final SftpSudoHelper helper;
  final ValueNotifier<bool> mode;
  final BuildContext? Function() contextProvider;

  @override
  bool get available => helper.enabled;

  @override
  bool get always => mode.value;

  @override
  Future<bool> confirmRetry() async {
    final context = contextProvider();
    if (context == null) return false;
    final retry = await context.showSheet<bool>(
      title: l10n.trySudo,
      child: Text(
        '${libL10n.permissionDenied}\n${libL10n.askContinue(l10n.trySudo)}',
      ),
      actions: Btnx.cancelRedOk,
    );
    return retry == true;
  }

  @override
  Future<String> run(String command) => helper.runAsRoot(command);

  @override
  void onEscalated() => mode.value = true;
}

/// Where the goto dialog's suggestions come from.
final class _GotoHistory implements BrowsePathHistory {
  const _GotoHistory();

  @override
  List<String> get all => Stores.setting.recordHistory.fetch()
      ? Stores.history.sftpGoPath.all.cast<String>()
      : const [];

  @override
  void add(String path) {
    if (!Stores.setting.recordHistory.fetch()) return;
    Stores.history.sftpGoPath.add(path);
  }
}

String _normalizeSftpPath(String path) => path.replaceAll(RegExp(r'/+'), '/');

/// The command that unpacks [filename] where it is, from
/// `sbm_parser::files`; null for a file it does not know how to unpack.
String? _getDecompressCmd(String filename) =>
    files.filesExtractCommand(path: filename);

bool _canDecompress(String filename) => _getDecompressCmd(filename) != null;
