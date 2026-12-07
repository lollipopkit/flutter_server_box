import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/admin/shares_manager.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/system_user.dart';

String shareErrorMessage(Exception error) => switch (error) {
  SharesNotAFolder(:final path) => l10n.sharingNotAFolder(path ?? ''),
  SharesRefused(:final detail) => l10n.sharingRefused(detail),
  SharesInvalid(:final error) => switch (error) {
    ShareError.duplicate => l10n.sharingDuplicate,
    ShareError.invalidName => l10n.sharingInvalidName,
    ShareError.invalidPath => l10n.sharingInvalidPath,
    ShareError.invalidUser ||
    ShareError.invalidClient => l10n.sharingInvalidClient,
    ShareError.invalidSquash ||
    ShareError.invalidComment => l10n.sharingInvalidPath,
    ShareError.invalidPassword => l10n.sharingInvalidPassword,
  },
  _ => '$error',
};

Future<bool> confirmShareAction(
  BuildContext context,
  String title,
  String body,
) async =>
    await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(body),
      actions: Btnx.cancelRedOk,
    ) ==
    true;

Future<String?> showSmbPasswordSheet(BuildContext context) async {
  final password = TextEditingController();
  final repeated = TextEditingController();
  final ok = await context.showSheet<bool>(
    title: l10n.sharingSetPassword,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Input(
          controller: password,
          label: l10n.sharingNewPassword,
          obscureText: true,
        ),
        Input(
          controller: repeated,
          label: l10n.sharingNewPasswordAgain,
          obscureText: true,
        ),
      ],
    ),
    actions: Btnx.cancelOk,
  );
  final value = password.text;
  final matches = value == repeated.text;
  _disposeLater([password, repeated]);
  if (ok != true || !context.mounted) return null;
  if (!matches || value.isEmpty) {
    Toast.error(
      matches ? l10n.sharingInvalidPassword : l10n.sharingPasswordsDiffer,
    );
    return null;
  }
  return value;
}

Future<SmbShare?> showSmbShareEditorSheet(
  BuildContext context, {
  SmbShare? original,
  required List<String> folders,
  required List<SystemUser> users,
  required int uidMin,
}) async {
  final name = TextEditingController(text: original?.name ?? '');
  final path = TextEditingController(text: original?.path ?? '/mnt/');
  final comment = TextEditingController(text: original?.comment ?? '');
  var readOnly = original?.readOnly ?? false;
  var guest = original?.guest ?? false;
  var timeMachine = original?.timeMachine ?? false;
  var recycle = original?.recycle ?? false;
  final selectedUsers = [...?original?.users];
  final ok = await context.showSheet<bool>(
    title: original == null ? l10n.sharingAddShare : l10n.sharingEdit,
    child: StatefulBuilder(
      builder: (context, setDialogState) => SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Input(controller: name, label: l10n.storageName),
              Input(
                controller: path,
                label: l10n.sharingFolder,
                hint: l10n.sharingFolderHint,
                suggestion: false,
              ),
              if (folders.isNotEmpty)
                Wrap(
                  spacing: 5,
                  children: [
                    for (final folder in folders)
                      ActionChip(
                        label: Text(folder),
                        onPressed: () => path.text = folder,
                      ),
                  ],
                ),
              Input(controller: comment, label: l10n.sharingComment),
              CheckboxListTile(
                value: readOnly,
                title: Text(l10n.sharingReadOnly),
                onChanged: (value) =>
                    setDialogState(() => readOnly = value ?? false),
              ),
              CheckboxListTile(
                value: guest,
                title: Text(l10n.sharingGuestLabel),
                onChanged: (value) =>
                    setDialogState(() => guest = value ?? false),
              ),
              CheckboxListTile(
                value: timeMachine,
                title: Text(l10n.sharingTimeMachineOption),
                onChanged: (value) =>
                    setDialogState(() => timeMachine = value ?? false),
              ),
              CheckboxListTile(
                value: recycle,
                title: Text(l10n.sharingRecycleOption),
                onChanged: (value) =>
                    setDialogState(() => recycle = value ?? false),
              ),
              if (users.isNotEmpty) ...[
                Text(l10n.sharingUsersHint, style: UIs.text12Grey),
                for (final user in users.where(
                  (u) => !u.isSystem(uidMin) && !u.isRoot,
                ))
                  CheckboxListTile(
                    dense: true,
                    value: selectedUsers.contains(user.name),
                    title: Text(user.name),
                    onChanged: (value) => setDialogState(() {
                      if (value == true) {
                        selectedUsers.add(user.name);
                      } else {
                        selectedUsers.remove(user.name);
                      }
                    }),
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: Btnx.cancelOk,
  );
  final draft = SmbShare(
    name: name.text.trim(),
    path: path.text.trim(),
    comment: comment.text.trim().isEmpty ? null : comment.text.trim(),
    readOnly: readOnly,
    guest: guest,
    users: selectedUsers,
    timeMachine: timeMachine,
    recycle: recycle,
    managed: true,
  );
  _disposeLater([name, path, comment]);
  if (ok != true || !context.mounted) return null;
  return draft;
}

Future<NfsExport?> showNfsExportEditorSheet(
  BuildContext context, {
  NfsExport? original,
}) async {
  final path = TextEditingController(text: original?.path ?? '/mnt/');
  final clients = <_NfsClientDraft>[
    for (final client in original?.clients ??
        const [
          NfsClient(host: '', readOnly: false, squash: 'root', options: []),
        ])
      _NfsClientDraft(client),
  ];
  final ok = await context.showSheet<bool>(
    title: original == null ? l10n.sharingAddExport : l10n.sharingEdit,
    child: StatefulBuilder(
      builder: (context, setDialogState) => SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Input(controller: path, label: l10n.sharingFolder),
              Text(l10n.sharingClientsHint, style: UIs.text12Grey),
              for (final client in clients)
                Row(
                  children: [
                    Expanded(
                      child: Input(
                        controller: client.host,
                        label: l10n.sharingClient,
                      ),
                    ),
                    DropdownButton<String>(
                      value: client.squash,
                      items: [
                        DropdownMenuItem(
                          value: 'root',
                          child: Text(l10n.sharingSquashRoot),
                        ),
                        DropdownMenuItem(
                          value: 'all',
                          child: Text(l10n.sharingSquashAll),
                        ),
                        DropdownMenuItem(
                          value: 'none',
                          child: Text(l10n.sharingSquashNone),
                        ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => client.squash = value ?? 'root'),
                    ),
                    Checkbox(
                      value: client.readOnly,
                      onChanged: (value) => setDialogState(
                        () => client.readOnly = value ?? false,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.sharingRemove,
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: clients.length == 1
                          ? null
                          : () => setDialogState(() => clients.remove(client)),
                    ),
                  ],
                ),
              TextButton.icon(
                onPressed: () =>
                    setDialogState(() => clients.add(_NfsClientDraft.empty())),
                icon: const Icon(Icons.add),
                label: Text(l10n.sharingAddClient),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: Btnx.cancelOk,
  );
  final draft = NfsExport(
    path: path.text.trim(),
    clients: [
      for (final client in clients)
        if (client.host.text.trim().isNotEmpty)
          NfsClient(
            host: client.host.text.trim(),
            readOnly: client.readOnly,
            squash: client.squash,
            options: const [],
          ),
    ],
    managed: true,
  );
  _disposeLater([path, ...clients.map((client) => client.host)]);
  if (ok != true || !context.mounted) return null;
  return draft;
}

void _disposeLater(List<TextEditingController> controllers) {
  Future<void>.delayed(const Duration(milliseconds: 350), () {
    for (final controller in controllers) {
      controller.dispose();
    }
  });
}

final class _NfsClientDraft {
  _NfsClientDraft(NfsClient client)
    : host = TextEditingController(text: client.host),
      readOnly = client.readOnly,
      squash = client.squash;

  factory _NfsClientDraft.empty() => _NfsClientDraft(
    const NfsClient(host: '', readOnly: false, squash: 'root', options: []),
  );

  final TextEditingController host;
  bool readOnly;
  String squash;
}
