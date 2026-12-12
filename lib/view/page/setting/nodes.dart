import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/lkc.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/view/page/backup.dart';
import 'package:server_box/view/page/bmc/credential/list.dart';
import 'package:server_box/view/page/plugin/list.dart';
import 'package:server_box/view/page/private_key/list.dart';
import 'package:server_box/view/page/route/credentials_page.dart';
import 'package:server_box/view/page/route/nodes_page.dart';
import 'package:server_box/view/page/setting/about.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/setting/entries/home_tabs.dart';
import 'package:server_box/view/page/setting/entries/keybindings.dart';
import 'package:server_box/view/page/setting/menu.dart';
import 'package:server_box/view/page/setting/platform/desktop.dart';
import 'package:server_box/view/page/setting/platform/ios.dart';
import 'package:server_box/view/page/setting/seq/known_hosts.dart';
import 'package:server_box/view/page/setting/seq/srv_orders.dart';
import 'package:server_box/view/page/setting/seq/virtual_key.dart';
import 'package:server_box/view/page/tailscale/list.dart';

/// The menu, built here because every title comes from the l10n of the
/// moment. A group with settings of its own carries them in a leaf under
/// itself, so that opening a branch and showing a page stay separate.
List<SettingsNode> buildSettingsNodes() {
  return [
    if (Lkc.enabled)
      SettingsNode.leaf(
        id: 'lkc',
        title: libL10n.lkcAccount,
        icon: Icons.account_circle_outlined,
        page: () =>
            LkcAccountPage(args: LkcPageArgs(Lkc.client, embedded: true)),
        leading: (size) => LkcAvatar(client: Lkc.client, size: size),
        subtitle: () =>
            LkcAccountSummary(client: Lkc.client, style: UIs.text12Grey),
      ),
    // Grouped by what a setting belongs to, using the same names the app's
    // own tabs do — so "is SFTP under connections or under files" is not a
    // question anyone has to answer. Two levels throughout: a third made
    // reaching a page two taps of guessing.
    SettingsNode.branch(
      id: 'app',
      title: libL10n.app,
      icon: Icons.tune,
      groupTitle: l10n.settingsGroupPreferences,
      children: [
        SettingsNode.leaf(
          id: 'app.setting',
          title: libL10n.general,
          icon: Icons.settings_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.app),
        ),
        // Theme, font, and full-screen display are one appearance page.
        SettingsNode.leaf(
          id: 'app.appearance',
          title: libL10n.appearanceSettings,
          icon: Icons.style_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.appearance),
        ),
        SettingsNode.leaf(
          id: 'app.privacy',
          title: l10n.privacy,
          icon: Icons.privacy_tip_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.privacy),
        ),
        // A tab of its own rather than a row leading out of the general
        // page: pushed from there it drew a second title bar under the one
        // this page already has, naming the same thing twice.
        SettingsNode.leaf(
          id: 'app.homeTabs',
          title: l10n.homeTabs,
          icon: Icons.tab_outlined,
          keywords: 'tabs navigation bar rail bottom',
          page: () => const HomeTabsConfigPage(embedded: true),
        ),
        SettingsNode.leaf(
          id: 'app.keybindings',
          title: l10n.keybindings,
          icon: Icons.keyboard_outlined,
          keywords: 'shortcut hotkey keyboard',
          page: () => const KeybindingsPage(embedded: true),
        ),
        SettingsNode.leaf(
          id: 'app.plugins',
          title: l10n.plugins,
          icon: Icons.extension_outlined,
          keywords: 'plugin wasm extension fsba reload',
          page: () => const PluginsPage(embedded: true),
        ),
        if (isIOS)
          SettingsNode.leaf(
            id: 'app.ios',
            title: 'iOS',
            icon: MingCute.apple_fill,
            keywords: 'live activity watch widget push token apns',
            page: () => const IosSettingsPage(embedded: true),
          ),
        // Named after the desktop it is running on, like the iOS page above:
        // what is in there is about the platform rather than about the app.
        if (isDesktop)
          SettingsNode.leaf(
            id: 'app.desktop',
            title: DesktopSettingsPage.platformName,
            icon: DesktopSettingsPage.platformIcon,
            keywords: 'tray status icon menu bar chart compact',
            page: () => const DesktopSettingsPage(embedded: true),
          ),
      ],
    ),
    SettingsNode.branch(
      id: 'ai',
      title: libL10n.ai,
      icon: Icons.auto_awesome_outlined,
      children: [
        SettingsNode.leaf(
          id: 'ai.general',
          title: libL10n.general,
          icon: Icons.auto_awesome_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.ai),
        ),
        SettingsNode.leaf(
          id: 'ai.mcp',
          title: l10n.appMcpServer,
          icon: Icons.dns_outlined,
          keywords: 'MCP server token HTTP endpoint',
          page: () => const AppSettingsPage(section: SettingsSection.mcp),
        ),
      ],
    ),
    SettingsNode.branch(
      id: 'server',
      title: libL10n.server,
      icon: Icons.dns_outlined,
      children: [
        SettingsNode.leaf(
          id: 'server.setting',
          title: libL10n.general,
          icon: Icons.settings_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.server),
        ),
        // One row for all three orderings. Apart they read alike — the row
        // could not say which list it opened — and side by side as tabs each
        // is named by what the other two are not.
        SettingsNode.leaf(
          id: 'server.order',
          title: libL10n.sequence,
          icon: Icons.sort,
          keywords: 'order sort detail card',
          page: () => const ServerOrdersPage(embedded: true),
        ),
      ],
    ),
    SettingsNode.branch(
      id: 'terminal',
      title: libL10n.terminal,
      icon: Icons.terminal,
      children: [
        SettingsNode.leaf(
          id: 'terminal.setting',
          title: libL10n.general,
          icon: Icons.settings_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.ssh),
        ),
        // Under the terminal because that is where a Linux system is
        // reached from, and absent when this build carries none — the same
        // question the terminal's own tab asks before it offers to install
        // one. Named for Linux rather than for the distribution: which one
        // is installed is allowed to change, and none of what is on that
        // page is about which.
        if (Rootfs.isAvailable)
          SettingsNode.leaf(
            id: 'terminal.linux',
            // Not localized, and not searched for either: the id above is
            // what the settings search matches on, and "Linux" is the same
            // word in every locale this ships in.
            title: 'Linux',
            icon: Icons.layers_outlined,
            feature: Feature.linux,
            page: () => const AppSettingsPage(section: SettingsSection.linux),
          ),
        SettingsNode.leaf(
          id: 'terminal.virtKey',
          title: l10n.editVirtKeys,
          icon: Icons.keyboard_outlined,
          keywords: 'virtual keys ctrl alt esc tab',
          page: () => const SSHVirtualKeySettingPage(embedded: true),
        ),
      ],
    ),
    SettingsNode.branch(
      id: 'file',
      title: libL10n.file,
      icon: Icons.folder_outlined,
      children: [
        SettingsNode.leaf(
          id: 'file.sftp',
          title: 'SFTP',
          icon: Icons.cloud_outlined,
          page: () => const AppSettingsPage(section: SettingsSection.sftp),
        ),
        // Under files rather than under the app: it is what opens one.
        SettingsNode.leaf(
          id: 'file.editor',
          title: libL10n.editor,
          icon: Icons.edit_note,
          page: () => const AppSettingsPage(section: SettingsSection.editor),
        ),
      ],
    ),
    SettingsNode.leaf(
      id: 'container',
      title: libL10n.container,
      icon: Icons.inbox_outlined,
      page: () => const AppSettingsPage(section: SettingsSection.container),
    ),
    SettingsNode.branch(
      id: 'credentials',
      title: l10n.settingsCredentials,
      icon: Icons.key_outlined,
      groupTitle: l10n.settingsGroupConnections,
      children: [
        SettingsNode.leaf(
          id: 'credentials.shared',
          title: l10n.sharedCredentials,
          icon: Icons.badge_outlined,
          keywords: 'ssh monitor proxy credential password shared',
          page: () => const SharedCredentialsPage(),
        ),
        SettingsNode.leaf(
          id: 'credentials.privateKey',
          title: l10n.privateKey,
          icon: Icons.key_outlined,
          keywords: 'ssh key ed25519 rsa pem passphrase',
          page: () => const PrivateKeysListPage(),
        ),
        SettingsNode.leaf(
          id: 'credentials.bmcCredential',
          title: l10n.bmcAccounts,
          icon: Icons.developer_board,
          keywords: 'bmc ipmi redfish account',
          page: () => const BmcCredentialsListPage(),
        ),
        SettingsNode.leaf(
          id: 'credentials.knownHosts',
          title: l10n.sshKnownHostKeys,
          icon: Icons.verified_user_outlined,
          keywords: 'known_hosts fingerprint host key trust',
          page: () => const KnownHostsPage(embedded: true),
        ),
      ],
    ),
    SettingsNode.branch(
      id: 'network',
      title: l10n.settingsNetwork,
      icon: Icons.lan_outlined,
      children: [
        SettingsNode.leaf(
          id: 'network.sharedNodes',
          title: l10n.sharedNodes,
          icon: Icons.alt_route,
          keywords: 'ssh monitor proxy socks5 http tailcat command node hop jump',
          page: () => const SharedNodesPage(),
        ),
        SettingsNode.leaf(
          id: 'network.tailscale',
          title: l10n.tailscaleAccounts,
          icon: Icons.hub_outlined,
          keywords: 'tailscale headscale tsnet vpn tailnet mesh',
          page: () => const TailscaleAccountsListPage(),
        ),
      ],
    ),
    SettingsNode.branch(
      id: 'backup',
      title: libL10n.backup,
      icon: Icons.backup_outlined,
      groupTitle: l10n.settingsGroupDataAbout,
      children: [
        SettingsNode.leaf(
          id: 'backup.sync',
          title: libL10n.sync,
          icon: Icons.cloud_sync_outlined,
          keywords: 'webdav icloud sync password encrypt',
          page: () => const BackupPage(section: BackupSection.sync),
        ),
        SettingsNode.leaf(
          id: 'backup.import',
          title: libL10n.import,
          icon: Icons.file_download_outlined,
          keywords: 'import export restore backup file',
          page: () => const BackupPage(section: BackupSection.import),
        ),
      ],
    ),
    SettingsNode.leaf(
      id: 'about',
      title: libL10n.about,
      icon: Icons.info_outline,
      page: () => const AppAboutPage(),
    ),
  ];
}
