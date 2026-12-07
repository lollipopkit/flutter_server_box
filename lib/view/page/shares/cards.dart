import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/system_user.dart';

class SharesNoticeCard extends StatelessWidget {
  final String text;
  final String action;
  final bool busy;
  final VoidCallback onTap;

  const SharesNoticeCard({
    required this.text,
    required this.action,
    required this.busy,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: ListTile(
        title: Text(text),
        trailing: TextButton.icon(
          onPressed: busy ? null : onTap,
          icon: const Icon(Icons.download, size: 17),
          label: Text(action),
        ),
      ),
    );
  }
}

class SharesEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;

  const SharesEmptyView({required this.icon, required this.title, super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [Icon(icon, size: 45, color: UIs.textGrey.color), Text(title)],
      ),
    );
  }
}

class SharesServiceBadge extends StatelessWidget {
  final bool running;

  const SharesServiceBadge({required this.running, super.key});

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(running ? l10n.sharingRunning : l10n.sharingStopped),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class SmbServiceCard extends StatelessWidget {
  final bool active;
  final bool hasSmbPasswd;
  final List<SystemUser> users;
  final int uidMin;
  final String? selectedUser;
  final bool busy;
  final ValueChanged<String?> onUserChanged;
  final ValueChanged<String> onSetPassword;

  const SmbServiceCard({
    required this.active,
    required this.hasSmbPasswd,
    required this.users,
    required this.uidMin,
    required this.selectedUser,
    required this.busy,
    required this.onUserChanged,
    required this.onSetPassword,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        children: [
          ListTile(
            title: Text(l10n.sharingService),
            subtitle: const Text('Samba'),
            trailing: SharesServiceBadge(running: active),
          ),
          if (!hasSmbPasswd)
            ListTile(
              title: Text(l10n.sharingPasswordsBody),
              trailing: const Icon(Icons.info_outline),
            )
          else
            SmbPasswordRow(
              users: users,
              uidMin: uidMin,
              selectedUser: selectedUser,
              busy: busy,
              canSetPassword: hasSmbPasswd,
              onUserChanged: onUserChanged,
              onSetPassword: onSetPassword,
            ),
        ],
      ),
    );
  }
}

class NfsServiceCard extends StatelessWidget {
  final bool active;

  const NfsServiceCard({required this.active, super.key});

  @override
  Widget build(BuildContext context) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: ListTile(
        title: Text(l10n.sharingNfsServer),
        subtitle: Text(l10n.sharingService),
        trailing: SharesServiceBadge(running: active),
      ),
    );
  }
}

class SmbShareCard extends StatelessWidget {
  final SmbShare share;
  final bool busy;
  final VoidCallback onRemove;
  final VoidCallback onEdit;

  const SmbShareCard({
    required this.share,
    required this.busy,
    required this.onRemove,
    required this.onEdit,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(share.name),
            subtitle: Text(
              share.path,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            trailing: share.managed
                ? null
                : Chip(
                    label: Text(l10n.sharingElsewhere),
                    visualDensity: VisualDensity.compact,
                  ),
          ),
          if (share.comment?.isNotEmpty == true)
            ListTile(dense: true, title: Text(share.comment!)),
          ListTile(dense: true, title: Text(_smbAccess(share))),
          if (share.managed)
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: busy ? null : onRemove,
                  child: Text(l10n.sharingRemove),
                ),
                TextButton(
                  onPressed: busy ? null : onEdit,
                  child: Text(l10n.sharingEdit),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class NfsExportCard extends StatelessWidget {
  final NfsExport export;
  final bool busy;
  final VoidCallback onRemove;
  final VoidCallback onEdit;

  const NfsExportCard({
    required this.export,
    required this.busy,
    required this.onRemove,
    required this.onEdit,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(
              export.path,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            trailing: export.managed
                ? null
                : Chip(
                    label: Text(l10n.sharingElsewhere),
                    visualDensity: VisualDensity.compact,
                  ),
          ),
          for (final client in export.clients)
            ListTile(
              dense: true,
              title: Text(
                client.host,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              subtitle: Text(_clientText(client)),
            ),
          if (export.managed)
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: busy ? null : onRemove,
                  child: Text(l10n.sharingRemove),
                ),
                TextButton(
                  onPressed: busy ? null : onEdit,
                  child: Text(l10n.sharingEdit),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class SmbPasswordRow extends StatelessWidget {
  final List<SystemUser> users;
  final int uidMin;
  final String? selectedUser;
  final bool busy;
  final bool canSetPassword;
  final ValueChanged<String?> onUserChanged;
  final ValueChanged<String> onSetPassword;

  const SmbPasswordRow({
    required this.users,
    required this.uidMin,
    required this.selectedUser,
    required this.busy,
    required this.canSetPassword,
    required this.onUserChanged,
    required this.onSetPassword,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final accounts = users
        .where((user) => !user.isSystem(uidMin) && !user.isRoot)
        .map((user) => user.name)
        .toList();
    final user = accounts.contains(selectedUser)
        ? selectedUser!
        : (accounts.firstOrNull ?? '');
    return ListTile(
      title: Text(l10n.sharingPasswords),
      subtitle: Text(l10n.sharingPasswordsBody),
      trailing: SizedBox(
        width: 190,
        child: Row(
          children: [
            Expanded(
              child: accounts.isEmpty
                  ? const SizedBox.shrink()
                  : DropdownButton<String>(
                      isExpanded: true,
                      value: user,
                      items: [
                        for (final account in accounts)
                          DropdownMenuItem(
                            value: account,
                            child: Text(account),
                          ),
                      ],
                      onChanged: onUserChanged,
                    ),
            ),
            IconButton(
              tooltip: l10n.sharingSetPassword,
              icon: const Icon(Icons.password),
              onPressed: busy || !canSetPassword || accounts.isEmpty
                  ? null
                  : () => onSetPassword(user),
            ),
          ],
        ),
      ),
    );
  }
}

class SharesConnectionsCard extends StatelessWidget {
  final Connections? connections;
  final bool locked;
  final bool busy;
  final bool nfs;
  final VoidCallback onRefresh;

  const SharesConnectionsCard({
    required this.connections,
    required this.locked,
    required this.busy,
    required this.onRefresh,
    this.nfs = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final labels = nfs
        ? [if (connections != null) ...connections!.nfs]
        : [
            if (connections != null)
              for (final item in connections!.smb)
                '${item.share} · ${item.user ?? '—'} · ${item.machine}',
          ];
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(l10n.sharingConnectedNow),
            trailing: IconButton(
              tooltip: locked
                  ? l10n.sharingShowConnections
                  : libL10n.refresh,
              icon: Icon(locked ? Icons.lock_outline : Icons.refresh),
              onPressed: busy ? null : onRefresh,
            ),
          ),
          if (locked)
            ListTile(
              title: Text(l10n.sharingShowConnectionsBody),
              trailing: TextButton(
                onPressed: busy ? null : onRefresh,
                child: Text(l10n.sharingShowConnections),
              ),
            )
          else if (connections != null && labels.isEmpty)
            ListTile(title: Text(l10n.sharingNobodyConnected))
          else
            for (final label in labels)
              ListTile(dense: true, title: Text(label)),
        ],
      ),
    );
  }
}

String _smbAccess(SmbShare share) => [
  share.readOnly ? l10n.sharingReadOnly : l10n.sharingReadWrite,
  if (share.guest) l10n.sharingGuest,
  if (share.timeMachine) l10n.sharingTimeMachine,
  if (share.recycle) l10n.sharingRecycle,
  if (share.users.isNotEmpty) share.users.join(', '),
].join(' · ');

String _clientText(NfsClient client) => [
  client.readOnly ? l10n.sharingReadOnly : l10n.sharingReadWrite,
  switch (client.squash) {
    'all' => l10n.sharingSquashAll,
    'none' => l10n.sharingSquashNone,
    _ => l10n.sharingSquashRoot,
  },
  ...client.options,
].join(' · ');
