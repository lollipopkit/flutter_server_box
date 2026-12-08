import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/admin/shares_manager.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/system_user.dart';

final class _SmbEditorState {
  const _SmbEditorState({
    required this.readOnly,
    required this.guest,
    required this.timeMachine,
    required this.recycle,
    required this.selectedUsers,
  });

  final bool readOnly;
  final bool guest;
  final bool timeMachine;
  final bool recycle;
  final List<String> selectedUsers;

  _SmbEditorState copyWith({
    bool? readOnly,
    bool? guest,
    bool? timeMachine,
    bool? recycle,
    List<String>? selectedUsers,
  }) => _SmbEditorState(
    readOnly: readOnly ?? this.readOnly,
    guest: guest ?? this.guest,
    timeMachine: timeMachine ?? this.timeMachine,
    recycle: recycle ?? this.recycle,
    selectedUsers: selectedUsers ?? this.selectedUsers,
  );
}

final _smbEditorProvider = NotifierProvider.autoDispose.family<
  _SmbEditorNotifier,
  _SmbEditorState,
  ({Object key, SmbShare? original})
>(_SmbEditorNotifier.new);

final class _SmbEditorNotifier extends Notifier<_SmbEditorState> {
  _SmbEditorNotifier(this._arg);

  final ({Object key, SmbShare? original}) _arg;

  @override
  _SmbEditorState build() {
    final original = _arg.original;
    return _SmbEditorState(
      readOnly: original?.readOnly ?? false,
      guest: original?.guest ?? false,
      timeMachine: original?.timeMachine ?? false,
      recycle: original?.recycle ?? false,
      selectedUsers: [...?original?.users],
    );
  }

  void setReadOnly(bool value) => state = state.copyWith(readOnly: value);
  void setGuest(bool value) => state = state.copyWith(guest: value);
  void setTimeMachine(bool value) => state = state.copyWith(timeMachine: value);
  void setRecycle(bool value) => state = state.copyWith(recycle: value);

  void toggleUser(String user, bool selected) {
    final next = List<String>.from(state.selectedUsers);
    if (selected) {
      if (!next.contains(user)) next.add(user);
    } else {
      next.remove(user);
    }
    state = state.copyWith(selectedUsers: next);
  }
}

final class _NfsEditorState {
  const _NfsEditorState({required this.clients, this.revision = 0});

  final List<_NfsClientDraft> clients;
  final int revision;
}

final _nfsEditorProvider = NotifierProvider.autoDispose.family<
  _NfsEditorNotifier,
  _NfsEditorState,
  ({Object key, List<_NfsClientDraft> initial})
>(_NfsEditorNotifier.new);

final class _NfsEditorNotifier extends Notifier<_NfsEditorState> {
  _NfsEditorNotifier(this._arg);

  final ({Object key, List<_NfsClientDraft> initial}) _arg;

  @override
  _NfsEditorState build() => _NfsEditorState(clients: _arg.initial);

  void setSquash(_NfsClientDraft client, String squash) {
    client.squash = squash;
    state = _NfsEditorState(
      clients: state.clients,
      revision: state.revision + 1,
    );
  }

  void setReadOnly(_NfsClientDraft client, bool readOnly) {
    client.readOnly = readOnly;
    state = _NfsEditorState(
      clients: state.clients,
      revision: state.revision + 1,
    );
  }

  void addClient(_NfsClientDraft client) {
    state = _NfsEditorState(
      clients: [...state.clients, client],
      revision: state.revision + 1,
    );
  }

  void removeClient(_NfsClientDraft client) {
    state = _NfsEditorState(
      clients: [
        for (final c in state.clients)
          if (!identical(c, client)) c,
      ],
      revision: state.revision + 1,
    );
  }
}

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
  final editorArg = (key: Object(), original: original);
  final draft = await context.showSheet<SmbShare>(
    title: original == null ? l10n.sharingAddShare : l10n.sharingEdit,
    child: Consumer(
      builder: (context, ref, _) {
        final form = ref.watch(_smbEditorProvider(editorArg));
        final notifier = ref.read(_smbEditorProvider(editorArg).notifier);
        return SizedBox(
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
                    runSpacing: 5,
                    children: [
                      for (final folder in folders)
                        Semantics(
                          button: true,
                          label: folder,
                          child: Material(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(30),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => path.text = folder,
                              child: TagChip(
                                text: folder,
                                textColor: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                Input(controller: comment, label: l10n.sharingComment),
                CheckboxListTile(
                  value: form.readOnly,
                  title: Text(l10n.sharingReadOnly),
                  onChanged: (value) => notifier.setReadOnly(value ?? false),
                ),
                CheckboxListTile(
                  value: form.guest,
                  title: Text(l10n.sharingGuestLabel),
                  onChanged: (value) => notifier.setGuest(value ?? false),
                ),
                CheckboxListTile(
                  value: form.timeMachine,
                  title: Text(l10n.sharingTimeMachineOption),
                  onChanged: (value) => notifier.setTimeMachine(value ?? false),
                ),
                CheckboxListTile(
                  value: form.recycle,
                  title: Text(l10n.sharingRecycleOption),
                  onChanged: (value) => notifier.setRecycle(value ?? false),
                ),
                if (users.isNotEmpty) ...[
                  Text(l10n.sharingUsersHint, style: UIs.text12Grey),
                  for (final user in users.where(
                    (u) => !u.isSystem(uidMin) && !u.isRoot,
                  ))
                    CheckboxListTile(
                      dense: true,
                      value: form.selectedUsers.contains(user.name),
                      title: Text(user.name),
                      onChanged: (value) =>
                          notifier.toggleUser(user.name, value == true),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    ),
    actions: [
      Btn.cancel(),
      Consumer(
        builder: (sheetCtx, ref, _) => Btn.ok(
          onTap: () {
            final form = ref.read(_smbEditorProvider(editorArg));
            sheetCtx.popSheet(
              SmbShare(
                name: name.text.trim(),
                path: path.text.trim(),
                comment: comment.text.trim().isEmpty
                    ? null
                    : comment.text.trim(),
                readOnly: form.readOnly,
                guest: form.guest,
                users: form.selectedUsers,
                timeMachine: form.timeMachine,
                recycle: form.recycle,
                managed: true,
              ),
            );
          },
        ),
      ),
    ],
  );
  _disposeLater([name, path, comment]);
  if (draft == null || !context.mounted) return null;
  return draft;
}

Future<NfsExport?> showNfsExportEditorSheet(
  BuildContext context, {
  NfsExport? original,
}) async {
  final path = TextEditingController(text: original?.path ?? '/mnt/');
  final initialClients = <_NfsClientDraft>[
    for (final client in original?.clients ??
        const [
          NfsClient(host: '', readOnly: false, squash: 'root', options: []),
        ])
      _NfsClientDraft(client),
  ];
  final controllers = <TextEditingController>[
    path,
    ...initialClients.map((client) => client.host),
  ];
  final editorArg = (key: Object(), initial: initialClients);
  final draft = await context.showSheet<NfsExport>(
    title: original == null ? l10n.sharingAddExport : l10n.sharingEdit,
    child: Consumer(
      builder: (context, ref, _) {
        final clients = ref.watch(_nfsEditorProvider(editorArg)).clients;
        final notifier = ref.read(_nfsEditorProvider(editorArg).notifier);
        return SizedBox(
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
                      ContextMenuButton(
                        actions: () => [
                          ContextMenuAction(
                            text: l10n.sharingSquashRoot,
                            checked: client.squash == 'root',
                            onTap: () => notifier.setSquash(client, 'root'),
                          ),
                          ContextMenuAction(
                            text: l10n.sharingSquashAll,
                            checked: client.squash == 'all',
                            onTap: () => notifier.setSquash(client, 'all'),
                          ),
                          ContextMenuAction(
                            text: l10n.sharingSquashNone,
                            checked: client.squash == 'none',
                            onTap: () => notifier.setSquash(client, 'none'),
                          ),
                        ],
                        child: ContextMenuButton.value(
                          Text(switch (client.squash) {
                            'all' => l10n.sharingSquashAll,
                            'none' => l10n.sharingSquashNone,
                            _ => l10n.sharingSquashRoot,
                          }),
                        ),
                      ),
                      Checkbox(
                        value: client.readOnly,
                        onChanged: (value) =>
                            notifier.setReadOnly(client, value ?? false),
                      ),
                      Btn.icon(
                        text: l10n.sharingRemove,
                        icon: Icon(
                          Icons.remove_circle_outline,
                          size: 20,
                          color: clients.length == 1
                              ? Theme.of(context).disabledColor
                              : null,
                        ),
                        onTap: clients.length == 1
                            ? null
                            : () => notifier.removeClient(client),
                      ),
                    ],
                  ),
                Btn.row(
                  mainAxisSize: MainAxisSize.min,
                  onTap: () {
                    final added = _NfsClientDraft.empty();
                    controllers.add(added.host);
                    notifier.addClient(added);
                  },
                  icon: Icon(
                    Icons.add,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  text: l10n.sharingAddClient,
                  textStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
    actions: [
      Btn.cancel(),
      Consumer(
        builder: (sheetCtx, ref, _) => Btn.ok(
          onTap: () {
            final clients = ref.read(_nfsEditorProvider(editorArg)).clients;
            sheetCtx.popSheet(
              NfsExport(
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
              ),
            );
          },
        ),
      ),
    ],
  );
  _disposeLater(controllers);
  if (draft == null || !context.mounted) return null;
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
