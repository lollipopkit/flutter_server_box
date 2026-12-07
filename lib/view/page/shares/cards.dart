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
    final primary = Theme.of(context).colorScheme.primary;
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: ListTile(
        title: Text(text),
        trailing: Btn.row(
          onTap: busy ? null : onTap,
          icon: Icon(Icons.download, size: 17, color: primary),
          text: action,
          textStyle: TextStyle(color: primary),
          mainAxisSize: MainAxisSize.min,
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return TagChip(
      text: running ? l10n.sharingRunning : l10n.sharingStopped,
      color: running
          ? Colors.green.withValues(alpha: isDark ? 0.22 : 0.14)
          : theme.colorScheme.surfaceContainerHighest,
      textColor: running
          ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
          : theme.colorScheme.onSurfaceVariant,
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
    final scheme = Theme.of(context).colorScheme;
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
                : TagChip(
                    text: l10n.sharingElsewhere,
                    color: scheme.surfaceContainerHighest,
                    textColor: scheme.onSurfaceVariant,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (share.comment?.isNotEmpty == true) ...[
                  Text(share.comment!),
                  const SizedBox(height: 4),
                ],
                Text(_smbAccess(share), style: UIs.text12Grey),
              ],
            ),
          ),
          if (share.managed)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                children: [
                  Btn.text(
                    onTap: busy ? null : onRemove,
                    text: l10n.sharingRemove,
                  ),
                  Btn.text(
                    onTap: busy ? null : onEdit,
                    text: l10n.sharingEdit,
                  ),
                ],
              ),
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
    final scheme = Theme.of(context).colorScheme;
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
                : TagChip(
                    text: l10n.sharingElsewhere,
                    color: scheme.surfaceContainerHighest,
                    textColor: scheme.onSurfaceVariant,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                children: [
                  Btn.text(
                    onTap: busy ? null : onRemove,
                    text: l10n.sharingRemove,
                  ),
                  Btn.text(
                    onTap: busy ? null : onEdit,
                    text: l10n.sharingEdit,
                  ),
                ],
              ),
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
    final canTapPwd = !busy && canSetPassword && accounts.isNotEmpty;
    return ListTile(
      title: Text(l10n.sharingPasswords),
      subtitle: Text(l10n.sharingPasswordsBody),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accounts.isNotEmpty)
            ContextMenuButton(
              enabled: !busy,
              actions: () => [
                for (final account in accounts)
                  ContextMenuAction(
                    text: account,
                    checked: account == user,
                    onTap: () => onUserChanged(account),
                  ),
              ],
              child: ContextMenuButton.value(
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    user,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          Btn.icon(
            text: l10n.sharingSetPassword,
            icon: Icon(
              Icons.password,
              size: 19,
              color: canTapPwd ? null : Theme.of(context).disabledColor,
            ),
            onTap: canTapPwd ? () => onSetPassword(user) : null,
          ),
        ],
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
            trailing: Btn.icon(
              text: locked
                  ? l10n.sharingShowConnections
                  : libL10n.refresh,
              icon: Icon(
                locked ? Icons.lock_outline : Icons.refresh,
                size: 19,
                color: busy ? Theme.of(context).disabledColor : null,
              ),
              onTap: busy ? null : onRefresh,
            ),
          ),
          if (locked)
            ListTile(
              title: Text(l10n.sharingShowConnectionsBody),
              trailing: Btn.text(
                onTap: busy ? null : onRefresh,
                text: l10n.sharingShowConnections,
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
