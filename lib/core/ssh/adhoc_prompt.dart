import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/store/stores.dart';

final _adHocSshKeyIdProvider = NotifierProvider.autoDispose
    .family<_AdHocSshKeyIdNotifier, String?, Object>(
      _AdHocSshKeyIdNotifier.new,
    );

final class _AdHocSshKeyIdNotifier extends Notifier<String?> {
  _AdHocSshKeyIdNotifier(this.key);

  final Object key;

  @override
  String? build() => null;

  void set(String? value) => state = value;
}

/// How to authenticate to a host the Agent wants to reach.
///
/// Exactly one of the two: a password typed for this connection only, or one
/// of the private keys already in the app.
@immutable
class AdHocSshCredential {
  const AdHocSshCredential.password(String this.password) : keyId = null;

  const AdHocSshCredential.privateKey(String this.keyId) : password = null;

  final String? password;
  final String? keyId;
}

/// Asks the user how to authenticate to a host the Agent wants to connect to.
///
/// A dialog rather than a tool argument, and this is the whole point of it:
/// `AgentCommand.arguments` is written into the conversation verbatim and
/// persisted with it, so a password passed that way would sit in the
/// transcript for as long as the conversation does — and go back to the model
/// on every following turn. What the model gets instead is an opaque session
/// id.
///
/// Lives beside `showHostKeyPrompt`, which reaches the screen the same way and
/// for the same reason: the code that needs to ask is not a widget.
///
/// Returns null when the user declines, which the caller must treat as "do not
/// connect" rather than "connect without a credential".
Future<AdHocSshCredential?> promptAdHocSshCredential({
  required String user,
  required String host,
  required int port,
  BuildContext? context,
}) async {
  final ctx = context?.mounted == true ? context : AppNavigator.context;
  if (ctx == null) {
    Loggers.app.warning(
      'Ad-hoc SSH credential prompt skipped: navigator context unavailable.',
    );
    return null;
  }

  final keys = Stores.key.fetch();
  final controller = TextEditingController();
  // The stored key in use, or null for the password. Not offered at all when
  // there are no keys, so the common case stays one field.
  final stateKey = Object();

  // Disposed with the field, not when the dialog answers. See [DisposeWith].
  return await ctx.showSheet<AdHocSshCredential>(
    title: ctx.l10n.agentSshConnectTitle,
    dismissible: false,
    child: DisposeWith(
      notifiers: [controller],
      child: Consumer(
        builder: (context, ref, _) {
          final keyId = ref.watch(_adHocSshKeyIdProvider(stateKey));
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.l10n.agentSshConnectTip),
              const SizedBox(height: 12),
              SelectableText(
                '$user@$host:$port',
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 12),
              if (keys.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: keyId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: ctx.l10n.agentAuthMethod,
                  ),
                  items: [
                    DropdownMenuItem(value: null, child: Text(libL10n.pwd)),
                    for (final key in keys)
                      DropdownMenuItem(value: key.id, child: Text(key.id)),
                  ],
                  onChanged: (value) => ref
                      .read(_adHocSshKeyIdProvider(stateKey).notifier)
                      .set(value),
                ),
                const SizedBox(height: 8),
              ],
              if (keyId == null)
                TextField(
                  controller: controller,
                  autofocus: true,
                  obscureText: true,
                  decoration: InputDecoration(labelText: libL10n.pwd),
                  onSubmitted: (value) =>
                      ctx.pop(AdHocSshCredential.password(value)),
                ),
            ],
          );
        },
      ),
    ),
    actionsBuilder: (dialogContext) => [
      Btn.cancel(),
      Consumer(
        builder: (_, ref, _) => Btn.text(
          text: libL10n.ok,
          onTap: () {
            final keyId = ref.read(_adHocSshKeyIdProvider(stateKey));
            dialogContext.pop(
              keyId == null
                  ? AdHocSshCredential.password(controller.text)
                  : AdHocSshCredential.privateKey(keyId),
            );
          },
        ),
      ),
    ],
  );
}

/// What the user decided to save an ad-hoc host as.
@immutable
class AdHocServerSaveResult {
  const AdHocServerSaveResult({
    required this.name,
    this.monitorAddr,
    this.monitorPwd,
  });

  final String name;

  /// Where this server's `monitor` agent answers, when it has one.
  final String? monitorAddr;
  final String? monitorPwd;
}

/// Asks whether to keep an ad-hoc host as a server, and under what name.
///
/// This dialog is the review step for saving, which is why `add_server` does
/// not also raise a confirmation: what would be confirmed is exactly what is
/// being filled in here, and it can be cancelled from here.
///
/// The monitor agent's credentials are collected here for the same reason the
/// SSH password is: the alternative is the Agent reading them off the machine
/// with a shell command, whose output goes into the conversation.
Future<AdHocServerSaveResult?> promptSaveAdHocServer({
  required String suggestedName,
  String? suggestedMonitorAddr,
  BuildContext? context,
}) async {
  final ctx = context?.mounted == true ? context : AppNavigator.context;
  if (ctx == null) {
    Loggers.app.warning(
      'Save-server prompt skipped: navigator context unavailable.',
    );
    return null;
  }

  final name = TextEditingController(text: suggestedName);
  final addr = TextEditingController(text: suggestedMonitorAddr ?? '');
  final pwd = TextEditingController();
  String? trimmed(TextEditingController c) {
    final value = c.text.trim();
    return value.isEmpty ? null : value;
  }

  return await ctx.showSheet<AdHocServerSaveResult>(
    title: ctx.l10n.agentSaveServerTitle,
    dismissible: false,
    // All three disposed by the tree rather than after the `await`. The
    // name field is autofocused, which is the case that reliably still
    // has an animation running when the route is popped.
    child: DisposeWith(
      notifiers: [name, addr, pwd],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ctx.l10n.agentSaveServerTip),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(labelText: libL10n.name),
            ),
            const SizedBox(height: 16),
            Text(
              ctx.l10n.agentMonitorOptional,
              style: TextStyle(color: ctx.theme.colorScheme.onSurfaceVariant),
            ),
            TextField(
              controller: addr,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: libL10n.addr,
                hintText: 'http://127.0.0.1:3770',
              ),
            ),
            TextField(
              controller: pwd,
              obscureText: true,
              decoration: InputDecoration(labelText: libL10n.pwd),
            ),
          ],
        ),
      ),
    ),
    actionsBuilder: (dialogContext) => [
      Btn.cancel(),
      Btn.text(
        text: libL10n.save,
        onTap: () {
          final value = name.text.trim();
          if (value.isEmpty) return;
          dialogContext.pop(
            AdHocServerSaveResult(
              name: value,
              monitorAddr: trimmed(addr),
              monitorPwd: trimmed(pwd),
            ),
          );
        },
      ),
    ],
  );
}
