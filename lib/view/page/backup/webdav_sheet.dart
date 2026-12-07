import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/core/utils/app_auth.dart';

enum WebdavEditOutcome { saved, removed }

Future<WebdavEditOutcome?> showWebdavSettingSheet(
  BuildContext context, {
  String? initialError,
  required VoidCallback onEdited,
}) async {
  if (!context.mounted) return null;
  Future<WebdavEditOutcome?>? commitInFlight;
  final result = await showResizableSheet<WebdavEditOutcome>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _WebdavSettingSheet(
      initialError: initialError,
      onEdited: onEdited,
      onCommitStarted: (commit) => commitInFlight = commit,
    ),
  );
  if (commitInFlight case final commit?) {
    final outcome = await commit;
    return result ?? outcome;
  }
  return result;
}

final class _WebdavSettingSheet extends StatefulWidget {
  const _WebdavSettingSheet({
    required this.initialError,
    required this.onEdited,
    required this.onCommitStarted,
  });

  final String? initialError;
  final VoidCallback onEdited;
  final ValueSetter<Future<WebdavEditOutcome?>> onCommitStarted;

  @override
  State<_WebdavSettingSheet> createState() => _WebdavSettingSheetState();
}

final class _WebdavSettingSheetState extends State<_WebdavSettingSheet> {
  final _hasSaved = SyncRemotes.hasWebdav;
  late final _url = TextEditingController(text: SyncRemotes.webdavUrl ?? '');
  late final _user = TextEditingController(text: SyncRemotes.webdavUser ?? '');
  late final _pwd = TextEditingController(text: SyncRemotes.webdavPwd ?? '');
  final _nodeUrl = FocusNode();
  final _nodeUser = FocusNode();
  final _nodePwd = FocusNode();

  bool _busy = false;
  bool _committing = false;
  late String? _error = widget.initialError;
  CancelToken? _activeCancel;

  @override
  void dispose() {
    _activeCancel?.cancel();
    _url.dispose();
    _user.dispose();
    _pwd.dispose();
    _nodeUrl.dispose();
    _nodeUser.dispose();
    _nodePwd.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  /// Null when the settings could not be written; the editor stays open with
  /// the error.
  Future<WebdavEditOutcome?> _commitSave(
    String url,
    String user,
    String pwd,
  ) async {
    // Capture old store id BEFORE mutating SyncRemotes (webdavAccount reads live state).
    final oldId = fileLog.storeIdOf(SyncRemotes.webdav);
    try {
      SyncRemotes.setWebdav(url: url, user: user, pwd: pwd);
    } catch (e, s) {
      _commitFailed(e, s);
      return null;
    }
    final newId = fileLog.storeIdOf(SyncRemotes.webdav);
    try {
      // The sync shortcut remembers a tag from *a* WebDAV server, and the
      // backend's type is the same whichever one it points at. Pointing it
      // somewhere new is exactly when the skip would be wrong.
      await BakSyncer.forgetCheckpoint();
      if (oldId != null && oldId != newId) {
        await fileLog.forgetRemote(id: oldId);
      } else {
        fileLog.reset();
      }
    } catch (e, s) {
      Loggers.app.warning('WebDAV post-save cleanup failed', e, s);
    }
    bakSync.lastFailure.value = null;
    widget.onEdited();
    Toast.success(libL10n.success);
    return WebdavEditOutcome.saved;
  }

  /// As [_commitSave]. Sync may be off by the time the clear fails: the page
  /// is told, and Delete stays for the retry.
  Future<WebdavEditOutcome?> _commitRemove() async {
    final oldId = fileLog.storeIdOf(SyncRemotes.webdav);
    try {
      if (PrefProps.webdavSync.get()) {
        await PrefProps.webdavSync.set(false);
      }
    } catch (e, s) {
      Loggers.app.warning('WebDAV disable failed during removal', e, s);
    }
    try {
      SyncRemotes.clearWebdav();
    } catch (e, s) {
      widget.onEdited();
      _commitFailed(e, s);
      return null;
    }
    try {
      await BakSyncer.forgetCheckpoint();
      await fileLog.forgetRemote(id: oldId);
    } catch (e, s) {
      Loggers.app.warning('WebDAV removal cleanup failed', e, s);
    }
    bakSync.lastFailure.value = null;
    widget.onEdited();
    return WebdavEditOutcome.removed;
  }

  void _commitFailed(Object e, StackTrace s) {
    Loggers.app.warning('WebDAV settings write failed', e, s);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _committing = false;
      _error = syncFailureText(e) ?? '$e';
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final url = _url.text.trim();
    final user = _user.text.trim();
    final pwd = _pwd.text;
    final parsed = Uri.tryParse(url);
    if (url.isEmpty ||
        parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      setState(() => _error = libL10n.invalidUrl);
      return;
    }
    final cancel = _activeCancel = CancelToken();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Webdav.test(url, user, pwd, cancelToken: cancel);
    } catch (e, s) {
      if (!cancel.isCancelled) {
        Loggers.app.warning('WebDAV test failed', e, s);
      }
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _busy = false;
          _error = e is FormatException
              ? libL10n.invalidUrl
              : (syncFailureText(e) ?? '$e');
        });
      }
      return;
    } finally {
      if (identical(_activeCancel, cancel)) _activeCancel = null;
    }
    if (!mounted || cancel.isCancelled) return;
    setState(() => _committing = true);
    final commit = _commitSave(url, user, pwd);
    widget.onCommitStarted(commit);
    final outcome = await commit;
    if (outcome == null || !mounted) return;
    setState(() => _committing = false);
    context.popSheet(outcome);
  }

  Future<void> _remove() async {
    if (_busy) return;
    final activeBeforeConfirm = PrefProps.webdavSync.get();
    final confirmed = await context.showSheet<bool>(
      title: '${libL10n.delete} WebDAV',
      child: Text(
        activeBeforeConfirm
            ? l10n.webdavRemoveActiveConfirm
            : l10n.webdavRemoveConfirm,
      ),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _committing = true;
    });
    final commit = _commitRemove();
    widget.onCommitStarted(commit);
    final outcome = await commit;
    if (outcome == null || !mounted) return;
    setState(() => _committing = false);
    context.popSheet(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final errText = _error;
    return PopScope(
      canPop: !_committing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _activeCancel?.cancel();
      },
      child: SheetScaffold(
        title: const Text('WebDAV'),
        actions: [
          if (_hasSaved)
            TextButton(
              onPressed: _busy ? null : _remove,
              child: Text(
                libL10n.delete,
                style: TextStyle(color: _busy ? null : scheme.error),
              ),
            ),
          TextButton(
            onPressed: _committing
                ? null
                : () {
                    _activeCancel?.cancel();
                    context.popSheet();
                  },
            child: Text(libL10n.cancel),
          ),
          FilledButton.tonal(
            onPressed: _busy ? null : _submit,
            child: _busy ? SizedLoading.small : Text(libL10n.save),
          ),
        ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (errText != null) ...[
                Container(
                  key: const ValueKey('webdav_error_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: scheme.onErrorContainer,
                      ),
                      UIs.width7,
                      Expanded(
                        child: Text(
                          errText,
                          style: UIs.text13.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                UIs.height13,
              ],
              Input(
                key: const ValueKey('webdav_url_input'),
                label: 'URL',
                hint: 'https://example.com/dav/',
                controller: _url,
                node: _nodeUrl,
                type: TextInputType.url,
                suggestion: false,
                enabled: !_busy,
                onChanged: _clearError,
                onSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_nodeUser),
              ),
              Input(
                key: const ValueKey('webdav_user_input'),
                label: libL10n.user,
                controller: _user,
                node: _nodeUser,
                suggestion: false,
                enabled: !_busy,
                onChanged: _clearError,
                onSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_nodePwd),
              ),
              Input(
                key: const ValueKey('webdav_pwd_input'),
                label: libL10n.pwd,
                controller: _pwd,
                node: _nodePwd,
                obscureText: true,
                onReveal: (SyncRemotes.webdavPwd?.isNotEmpty ?? false)
                    ? AppAuth.confirm
                    : null,
                suggestion: false,
                enabled: !_busy,
                onChanged: _clearError,
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
