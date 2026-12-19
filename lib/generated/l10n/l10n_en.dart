// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get crashCollect => 'Diagnostic data';

  @override
  String get crashCollectIntro =>
      'ServerBox records what happens while it runs so problems can be fixed. Choose how much information to send.';

  @override
  String get crashCollectNone => 'Nothing';

  @override
  String get crashCollectNoneTip =>
      'Reports remain on this device; after a crash, you can send one manually.';

  @override
  String get crashCollectBasic => 'Basic information';

  @override
  String get crashCollectBasicTip =>
      'Only crash information is included; logs and performance data are not. **This helps us improve the app and fix bugs.**';

  @override
  String get crashCollectFooter =>
      'At every level, known server names, addresses and usernames are replaced with placeholders when recorded. You can change the collection level later in Settings.';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get crashLastRunFailed =>
      'ServerBox exited unexpectedly during its last run.';

  @override
  String get crashReportTitle => 'Crash report';

  @override
  String get crashReportHint =>
      'This is the log from the previous run. Known server names and addresses have been replaced with placeholders, but other details may remain. Please read it carefully before submitting.';

  @override
  String get crashReportSubmit => 'Copy & report';

  @override
  String get preReleaseUpdates => 'Receive pre-release updates';

  @override
  String get addSystemPrivateKeyTip =>
      'Currently private keys don\'t exist, do you want to add the one that comes with the system (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Added to task list';

  @override
  String get askAi => 'Ask AI';

  @override
  String get askAiInsertTerminal => 'Insert into terminal';

  @override
  String get remoteDesktop => 'Remote desktop';

  @override
  String get askAiRiskReadOnly => 'Read-only';

  @override
  String get askAiRiskCaution => 'Changes system';

  @override
  String get askAiRiskUnvetted => 'Unvetted host';

  @override
  String get askAiRiskDestructive => 'High risk';

  @override
  String get askAiHistory => 'Conversation history';

  @override
  String get askAiNewConversation => 'New conversation';

  @override
  String get askAiUntitledConversation => 'Untitled';

  @override
  String get askAiRenameConversation => 'Rename conversation';

  @override
  String get askAiDeleteConversationTitle => 'Delete this conversation?';

  @override
  String get askAiDeleteConversationTip =>
      'Deletes it from this device. Cannot be undone.';

  @override
  String get agentNoConversations => 'No saved conversations';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Clear this terminal\'s conversations?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Conversations in this server\'s terminal will be removed from this device. Cannot be undone.';

  @override
  String get agentClearAllHistoryTitle =>
      'Clear all conversations on this device?';

  @override
  String get agentClearAllHistoryTip =>
      'All Agent conversations on this device, including those in each server\'s terminal, will be removed. Cannot be undone.';

  @override
  String get agentTransfer => 'Import or export';

  @override
  String get agentExportMarkdown => 'Export as Markdown';

  @override
  String get agentExportJson => 'Export as JSON';

  @override
  String get agentExportListMarkdown => 'Export list as Markdown';

  @override
  String get agentExportListJson => 'Export list as JSON';

  @override
  String get agentExportAll => 'Export all conversations';

  @override
  String get agentImport => 'Import conversations';

  @override
  String get agentImportInvalid =>
      'This file is not an Agent conversation export.';

  @override
  String get agentImportNone => 'No new conversations to import.';

  @override
  String agentImportResult(int imported, int skipped) {
    return 'Imported $imported. Skipped $skipped that already exist.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'The stopped command may still be running on the server.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Read file';

  @override
  String get agentToolWriteFile => 'Write file';

  @override
  String get floatOverTabs => 'Float over other tabs';

  @override
  String get agentToolSshConnect => 'SSH connect';

  @override
  String get agentToolSshDisconnect => 'Disconnect SSH';

  @override
  String get agentSshConnectTitle => 'Connect to a new host';

  @override
  String get agentAuthMethod => 'Authentication';

  @override
  String get agentSshConnectTip =>
      'The Agent wants an SSH connection. Enter the password here';

  @override
  String get agentAdHocSessions => 'Temporary connections';

  @override
  String get agentSaveServerTitle => 'Save as a server';

  @override
  String get agentSaveServerTip =>
      'This host and the password you enter are saved on this device';

  @override
  String get agentMonitorOptional => 'Monitor (optional)';

  @override
  String get authFailTip => 'Authentication failed. Check the details';

  @override
  String get autoConnect => 'Auto connect';

  @override
  String get autoRun => 'Auto run';

  @override
  String get autoUpdateHomeWidget => 'Automatic home widget update';

  @override
  String get availableTabs => 'Available Tabs';

  @override
  String get backupEncrypted => 'Backup is encrypted';

  @override
  String get backupPassword => 'Backup password';

  @override
  String get backupPasswordRemoveSynced =>
      'This will remove the backup password from all devices using the same iCloud Keychain. Sync will pause on those devices until a new password is set.';

  @override
  String get backupPasswordRemoved => 'Backup password removed';

  @override
  String get backupPasswordSet => 'Backup password set';

  @override
  String get backupPasswordTip =>
      'Used to encrypt backups and synced data. All synced devices must use the same password—if you change it on one device, enter the new password on the others.';

  @override
  String get backupPasswordRequired => 'Backups require a backup password';

  @override
  String get backupPasswordWrong => 'Incorrect backup password';

  @override
  String get connectAll => 'Connect all';

  @override
  String get disconnectAll => 'Disconnect all';

  @override
  String get distIcon => 'Distribution marks';

  @override
  String get distIconIntroLegal =>
      'A mark says only what this device read from the remote system, which can be wrong or out of date, and identifies neither a derivative, a rebuild, nor any particular version. Where it cannot be identified, a plain icon is drawn.\n\nEach mark is a trademark of its respective owner and is used only to refer to the system it identifies.';

  @override
  String get distIconTip =>
      'Show a small mark beside each server for the system it appears to be running.';

  @override
  String get distNameMap => 'Name overrides';

  @override
  String get distNameMapTip =>
      'Only for a distribution whose file is named something else where you host the marks. The key is the name this app uses; the value is the name to fetch. Leave it empty unless a mark is missing.';

  @override
  String get logoUrl => 'Logo URL';

  @override
  String get logoUrlTip =>
      'The large image at the top of a server\'s own page, drawn in its own colours.';

  @override
  String get globe => 'Globe';

  @override
  String get locationTip =>
      'Where this server is drawn on the globe. Latitude then longitude, in degrees — for example 39.9042, 116.4074.';

  @override
  String get markUrl => 'Mark URL';

  @override
  String get markUrlTip =>
      'The small mark beside a server\'s name in lists. Empty means none is drawn.\n\nNot the same picture as the logo';

  @override
  String get navTabMenuTip =>
      'Long press a tab — or right-click it — to connect or disconnect everything on it at once.';

  @override
  String nTags(int count) {
    return '$count Tags';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Remote backups require a non-empty backup password';

  @override
  String get monitorHttpsRequired =>
      'A remote Monitor needs HTTPS, unless HTTP is allowed for it.';

  @override
  String get monitorAllowInsecureHttp => 'Allow HTTP';

  @override
  String get plainHttpTitle => 'This Monitor is served over plain HTTP';

  @override
  String get plainHttpTip =>
      'The password and everything this app asks for would travel unencrypted. Nothing has been sent yet.';

  @override
  String get allowForThisServer => 'Allow for this server';

  @override
  String get viewError => 'View error';

  @override
  String get copyConnectionTrace => 'Copy trace';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Only on a trusted private network that encrypts the transport itself, such as Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Read this server\'s status from the **Monitor**\'s HTTP API instead of running commands over SSH.\n\nThe Monitor has to be installed on the server first, and it is what makes trends, the watch app and the home-screen widgets possible.\n\n[Setting up the Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Restored, except these themes. Install them again from the theme store or the file they came from.';

  @override
  String get icloudBackupStateConflict => 'Conflict detected';

  @override
  String get bgRun => 'Run in background';

  @override
  String get bgRunTip =>
      'This switch only means the program will try to run in the background. Whether it can run in the background depends on whether the permission is enabled or not. For AOSP-based Android ROMs, please disable \"Battery Optimization\" in this app. For MIUI / HyperOS, please change the power saving policy to \"Unlimited\".';

  @override
  String get trayReadings => 'Readings';

  @override
  String get trayChart => 'Chart';

  @override
  String get trayChartNone => 'None';

  @override
  String get trayCompact => 'Compact rows';

  @override
  String get trayCompactTip =>
      'One line per server, without the chart. Linux always uses a single-line layout because its panel menu is sent over D-Bus, which carries a label rather than a custom layout; it may still include the selected chart as an image.';

  @override
  String get trayKeepRunning => 'Keep running in the tray';

  @override
  String get trayKeepRunningTip =>
      'Closing the window leaves the app in the menu bar or notification area, still watching your servers. Turn this off to have the close button end the app.';

  @override
  String get desktopStartup => 'Startup';

  @override
  String get launchAtLogin => 'Launch at login';

  @override
  String get startMinimized => 'Start minimized to tray';

  @override
  String get bgRunNeedsNotification =>
      'Running in the background needs an ongoing notification, and this app has no notification permission. Tap to allow notifications.';

  @override
  String get clearAllStatsContent =>
      'Are you sure you want to clear all server connection statistics? This action cannot be undone.';

  @override
  String get clearAllStatsTitle => 'Clear All Statistics';

  @override
  String get clearAllSettings => 'Clear all settings';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Are you sure you want to clear connection statistics for server \"$serverName\"? This action cannot be undone.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Clear $serverName Statistics';
  }

  @override
  String get clearThisServerStats => 'Clear This Server Statistics';

  @override
  String get closeAfterSave => 'Save and close';

  @override
  String get collapseUITip =>
      'Whether to collapse long lists present in the UI by default';

  @override
  String get connectionDetails => 'Connection Details';

  @override
  String get connectionStats => 'Connection Statistics';

  @override
  String get connectionStatsDesc =>
      'View server connection success rate and history';

  @override
  String get containerTrySudoTip =>
      'For example: In the app, the user is set to aaa, but Docker is installed under the root user. In this case, you need to enable this option.';

  @override
  String get containerSudoPasswordRequired =>
      'Sudo password is required to access Docker. Please enter your password.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Sudo password is incorrect or not allowed. Please try again.';

  @override
  String get copyPath => 'Copy path';

  @override
  String get customCmd => 'Custom commands';

  @override
  String get deleteServers => 'Batch delete servers';

  @override
  String get deleteDirRecursive => 'Delete the folder and everything in it';

  @override
  String get dirEmpty => 'Make sure the folder is empty.';

  @override
  String get discoverSshServers => 'Discover SSH Servers';

  @override
  String get discoveryFailed => 'Discovery failed';

  @override
  String get distro => 'Distribution';

  @override
  String get diskHealth => 'Disk Health';

  @override
  String dl2Local(String fileName) {
    return 'Download $fileName to local?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'There are no running containers.\nThis could be because:\n- The Docker installation user is not the same as the username configured within the App.\n- The environment variable DOCKER_HOST was not read correctly. You can get it by running `echo \$DOCKER_HOST` in the terminal.';

  @override
  String get dockerProjectOther => 'Other';

  @override
  String get dockerPruneTip => 'Remove unused data to free up disk space';

  @override
  String get editVirtKeys => 'Virtual keys';

  @override
  String get editorHighlightTip =>
      'The current code highlighting performance is not ideal and can be optionally turned off to improve.';

  @override
  String get envVars => 'Environment variable';

  @override
  String get extraArgs => 'Extra arguments';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'File \'$file\' too large $size, max $sizeMax';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' was changed elsewhere after it was opened. Overwrite it?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' changed on the server after it was opened. Overwrite it?';
  }

  @override
  String get fileDirGone => 'This folder is no longer here';

  @override
  String get fileDirGoneTip => 'It was deleted or renamed';

  @override
  String get fullScreen => 'Full screen';

  @override
  String get fullScreenAllServers => 'All servers';

  @override
  String get fullScreenOneServer => 'One server';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total connected';
  }

  @override
  String get fullScreenExit => 'Exit full screen';

  @override
  String get fullScreenJitter => 'Burn-in protection';

  @override
  String get fullScreenTip =>
      'Should full-screen mode be enabled when the device is rotated to landscape mode? This option only applies to the server tab.';

  @override
  String get goto => 'Go to';

  @override
  String get homeTabs => 'Home Tabs';

  @override
  String get homeTabsCustomizeDesc =>
      'Customize which tabs appear on the home page and their order';

  @override
  String get image => 'Image';

  @override
  String get macDmgImportDenied =>
      'macOS would not let this read the previous build’s data';

  @override
  String get macDmgImported => 'Imported the previous build’s data';

  @override
  String get macDmgImportFailed => 'Could not read the previous build’s data';

  @override
  String get macDmgTitle => 'DMG build';

  @override
  String get showHiddenFiles => 'Show hidden files';

  @override
  String get sshKeyAlgorithm => 'Algorithm';

  @override
  String get sshKeyComment => 'Comment';

  @override
  String get sshKeyGenerate => 'Generate key pair';

  @override
  String get sshKeyGenerating => 'Generating…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'The private key [$name] was not unlocked.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Optional. A key with a passphrase is stored encrypted, and you are asked for it the first time a connection uses the key.';

  @override
  String get sshKeyPassphraseWrong => 'Wrong passphrase.';

  @override
  String get sshKeyPublicKey => 'Public key';

  @override
  String get sshKeyPublicKeyTip =>
      'Append this line to ~/.ssh/authorized_keys on the server.';

  @override
  String get sshKeyRecommended => 'Recommended';

  @override
  String get rememberKeyPassphrase => 'Remember key passphrases';

  @override
  String get rememberKeyPassphraseTip =>
      'Save passphrases for encrypted private keys so you don\'t need to re-enter them after restarting the app. Turning this off deletes saved passphrases from this device.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Enter the passphrase for the private key [$name].';
  }

  @override
  String get ungrouped => 'Ungrouped';

  @override
  String get containerReclaimable => 'Reclaimable';

  @override
  String get unused => 'Unused';

  @override
  String get dangling => 'Dangling';

  @override
  String get pruneUnusedImages => 'Prune unused images';

  @override
  String get pruneDanglingImages => 'Prune dangling images';

  @override
  String get pruneImages => 'Prune images';

  @override
  String get unusedTaggedImages => 'Unused tagged';

  @override
  String get pruneDanglingImagesTip => 'Removes dangling images only.';

  @override
  String get pruneUnusedImagesTip =>
      'Also remove tagged images not used by any container.';

  @override
  String get includeUnusedVolumesTip =>
      'Also remove volumes not used by any container.';

  @override
  String get pruneCommandPreview => 'Command preview';

  @override
  String get pruneForceSshTip =>
      '-f skips the interactive prompt and is always enabled for SSH execution.';

  @override
  String get pruneVolumes => 'Prune volumes';

  @override
  String get pruneUnusedData => 'Prune unused data';

  @override
  String get pull => 'Pull';

  @override
  String get invalidHostFormat =>
      'Invalid host format. Only IPv4, IPv6, and domain characters are allowed.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '\"$name\" already exists';
  }

  @override
  String get noJumpServerAvailable => 'No jump server available.';

  @override
  String get keepForeground => 'Keep app foreground!';

  @override
  String get keepStatusWhenErr => 'Preserve the last server state';

  @override
  String get keepStatusWhenErrTip =>
      'Only in the event of an error during script execution';

  @override
  String get keyAuth => 'Key Auth';

  @override
  String get lastFailure => 'Last Failure';

  @override
  String get lastSuccess => 'Last Success';

  @override
  String get letterCache => 'Normal keyboard input';

  @override
  String get letterCacheTip =>
      'When enabled, input goes through the regular IME, which can avoid secure keyboard prompts in the terminal on some systems.';

  @override
  String get linuxShellTip =>
      'Which shell a terminal starts. Empty restores /bin/sh.';

  @override
  String get linuxDnsTip => 'DNS servers. Empty restores the defaults.';

  @override
  String get linuxMirrorTip =>
      'Package mirror for the selected distribution. Empty restores the default.';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro mirror';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Made with ❤️ by $myGithub';
  }

  @override
  String get maxRetryCount => 'Number of server reconnections';

  @override
  String get mirror => 'Mirror';

  @override
  String get needRestart => 'App needs to be restarted';

  @override
  String get newContainer => 'New container';

  @override
  String get noConnectionStatsData => 'No connection statistics data';

  @override
  String get noPrivateKeyTip =>
      'The private key does not exist, it may have been deleted or there is a configuration error.';

  @override
  String get noPromptAgain => 'Do not prompt again';

  @override
  String get openLastPath => 'Open the last path';

  @override
  String get openLastPathTip =>
      'Different servers will have different logs, and the log is the path to the exit';

  @override
  String get parseContainerStatsTip =>
      'Parsing the occupancy status of Docker is relatively slow.';

  @override
  String get privateKey => 'Private Key';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Private key [$keyId] not found.';
  }

  @override
  String get bmcPowerOnAction => 'Power on';

  @override
  String get bmcShutdown => 'Shut down';

  @override
  String get bmcForceOff => 'Force off';

  @override
  String get restart => 'Restart';

  @override
  String get bmcPowerCycle => 'Power cycle';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Send this to $server? The service will be asked for \"$resetType\"';
  }

  @override
  String get bmcPowerDone => 'The power state changed';

  @override
  String get bmcPowerAccepted =>
      'Accepted, but the power state has not changed. A graceful operation depends on the OS';

  @override
  String get bmcPowerUnsupported =>
      'This service allows nothing for that action';

  @override
  String get bmcUnauthorized => 'The BMC refused the account';

  @override
  String get bmcAccountMissing => 'No account is set for this BMC';

  @override
  String get bmcPowerOn => 'Powered on';

  @override
  String get bmcPowerOff => 'Powered off';

  @override
  String get bmcCertRejected =>
      'Certificate refused — review it in the server settings';

  @override
  String get bmcNotAService => 'No Redfish service at this address';

  @override
  String get bmcNoSystem => 'The service reports no system';

  @override
  String get bmcSensorsTruncated => 'Only the first sensors are shown';

  @override
  String get bmcMultipleSystems => 'Only the first system is shown';

  @override
  String get bmcTip =>
      'The BMC is a separate computer on the motherboard, reachable when the host OS is not. Configured here, it can report power state and hardware sensors while the server is off or hung. Needs Redfish, which most enterprise hardware from about 2016 on has.';

  @override
  String get bmcCert => 'Certificate';

  @override
  String get bmcCertPinned => 'Reviewed and pinned';

  @override
  String get bmcCertUnreviewed =>
      'Not reviewed yet — tap to see the certificate';

  @override
  String get bmcCertExpired => 'Expired.';

  @override
  String get bmcAddrInvalid =>
      'The BMC address must be a URL, e.g. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Cannot read the private key file $path: $reason';
  }

  @override
  String get pushToken => 'Push token';

  @override
  String get liveActivity => 'Live Activity';

  @override
  String get liveActivityTip =>
      'Show terminal sessions on the Lock Screen and Dynamic Island. Without unlocking, the server name and connection state are visible there.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS is not allowing one. The switches are at Settings › ServerBox › Live Activities and Settings › Face ID & Passcode › Live Activities.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand runs in this device\'s Linux environment. Install a Linux system first.';

  @override
  String get pvePasswordRequired =>
      'PVE password is required. Please set it in server settings.';

  @override
  String get pveOtpRequired =>
      'Two-factor authentication is enabled on this PVE server. Please enter the OTP code.';

  @override
  String get pveOtpCodeRequired => 'OTP code is required.';

  @override
  String get pveOtpVerificationFailed =>
      'OTP verification failed. Please try again with a fresh code.';

  @override
  String get pveOtpTitle => 'OTP Verification';

  @override
  String get pveOtpLabel => 'OTP Code';

  @override
  String get pveInvalidResponseBody =>
      'PVE login returned an invalid response body.';

  @override
  String get pveInvalidResponseData =>
      'PVE login response did not contain a valid data payload.';

  @override
  String get pveMissingAuthTicket =>
      'PVE login succeeded but no authentication ticket was returned.';

  @override
  String get pveLoadingConnect => 'Connecting...';

  @override
  String get pvePassword => 'PVE Password';

  @override
  String get pvePasswordHint =>
      'Required when using key-based SSH authentication';

  @override
  String get read => 'Read';

  @override
  String get recentConnections => 'Recent Connections';

  @override
  String get rememberPwdInMem => 'Remember password in memory';

  @override
  String get rememberPwdInMemTip => 'Used for containers, suspending, etc.';

  @override
  String get remotePath => 'Remote path';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '$distro $installed is installed; $latest is available. Updating replaces the whole container: $pm data is lost';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Close the terminals on $name before deleting it';
  }

  @override
  String get rootfsSubtitle => 'A Linux userland on this device';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Downloads $distro $version (about $size MB) and unpacks it on this device.';
  }

  @override
  String get sameIdServerExist => 'A server with the same ID already exists';

  @override
  String get second => 's';

  @override
  String get serverFilesUnavailableTip =>
      'Needs SSH to this server, or the Monitor installed with its file API on.';

  @override
  String get back => 'Back';

  @override
  String get history => 'History';

  @override
  String get homeDir => 'Home';

  @override
  String selected(int count) {
    return '$count selected';
  }

  @override
  String get sendTo => 'Send to…';

  @override
  String get serverFuncBtns => 'Server function buttons';

  @override
  String get serverOrder => 'Server order';

  @override
  String get serverOverview => 'Server overview';

  @override
  String get serverOverviewTip =>
      'Show the summary at the top of the server list, and the row of servers above an open one';

  @override
  String get serverTabEmpty => 'No servers yet';

  @override
  String get serverTabConnBadge => 'Connection count on the server tab';

  @override
  String get serverTabConnBadgeTip =>
      'How many servers are connected, such as 2/4';

  @override
  String get serverTabRequired => 'Server tab cannot be removed';

  @override
  String get shareCodeHint =>
      'Tell the recipient these digits separately. They are not included in the QR code.';

  @override
  String get shareCodePrompt => '6-digit code';

  @override
  String get shareCodeTitle => 'One-time code';

  @override
  String get shareExpired => 'This share has expired. Ask for a new one.';

  @override
  String get shareImportFile => 'From a shared file';

  @override
  String get shareImportTitle => 'Import shared server';

  @override
  String get shareIncludesKey => 'The share includes the private key.';

  @override
  String get shareOmittedBmc =>
      'BMC credentials. The address is included, but the credentials are not.';

  @override
  String get shareOmittedJump =>
      'The jump server, because it is stored as a separate server on this device.';

  @override
  String get shareOmittedKeyPath =>
      'The key file, because its path is only valid on this device.';

  @override
  String get shareOmittedMissingKey =>
      'The private key, because it is not in this device’s key store.';

  @override
  String get shareOmittedTip => 'Not included; the recipient must configure:';

  @override
  String get sharePassphraseTip =>
      'This passphrase encrypts the file. The recipient needs it to import the server, and it cannot be recovered.';

  @override
  String shareQrTip(int minutes) {
    return 'The connection details in this QR code are encrypted. The share expires in $minutes minutes.';
  }

  @override
  String get shareScanQr => 'Scan a QR code';

  @override
  String shareServerExists(String name) {
    return '“$name” on this device already uses this address. Import anyway?';
  }

  @override
  String get shareTooBigForQr =>
      'Too large for a QR code. Share it as a file instead.';

  @override
  String get shareTooNew =>
      'This share was created with a newer version of ServerBox. Update the app to open it.';

  @override
  String get shareUnreadable => 'This is not a valid ServerBox share.';

  @override
  String get shareVia => 'Share via';

  @override
  String get sftpDlPrepare => 'Preparing to connect...';

  @override
  String get sftpEditorTip =>
      'Empty uses the built-in editor. For example `vim` (reading `EDITOR` is suggested).';

  @override
  String get sftpRmrDirSummary => 'Use `rm -r` to delete a folder in SFTP.';

  @override
  String get sftpSSHConnected => 'SFTP Connected';

  @override
  String get sftpShowFoldersFirst => 'Display folders first';

  @override
  String get sftpUnavailableUseScp =>
      'If this host has no SFTP subsystem, as many embedded devices do not, set its file transfer to SCP in the server settings.';

  @override
  String get sshFileTransportTip =>
      'SFTP suits anything current. Choose SCP for an old or embedded host whose SSH server has no SFTP subsystem: it needs the `scp` command and a shell that also has the usual file utilities (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Specify device';

  @override
  String get specifyDevTip =>
      'Network traffic counts every device by default; name one here instead';

  @override
  String get tempIsCelsiusTip =>
      'When enabled, the temperature value will be treated as Celsius instead of millicelsius. Turn on only if the temperature displays incorrectly (e.g., showing 0.1°C instead of 58°C).';

  @override
  String get diskCountsNetwork => 'Count network filesystems in the total';

  @override
  String get diskCountsNetworkTip =>
      'NFS, SMB and similar mounts are always listed. Their capacity belongs to another machine, so by default they are left out of the disk total. Applies when status is collected over SSH; over the Monitor, the Monitor\'s own setting decides.';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS, SMB and similar mounts are always listed. Their capacity belongs to another machine, so by default they are left out of the disk total — the figure the Monitor stores in its history and checks disk alerts against.';

  @override
  String spentTime(String time) {
    return 'Spent time: $time';
  }

  @override
  String get sshConfigFound => 'We found SSH configuration on your system.';

  @override
  String get sshConfigImport => 'SSH Config Import';

  @override
  String get sshConfigImportPermission =>
      'Would you like to give permission to read ~/.ssh/config and automatically import server settings?';

  @override
  String get sshConfigImportTip =>
      'Prompt to read ~/.ssh/config on first server creation';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'The SSH host key changed for $serverName. Only continue if you trust this server.';
  }

  @override
  String get sshHostKeyType => 'SSH host key type';

  @override
  String get sshKnownHostKeys => 'Known hosts';

  @override
  String get sshKnownHostKeysTip => 'The host keys this app has accepted';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'A new SSH host key was received from $serverName. Review the fingerprint before trusting.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Stored fingerprint: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Verification code';

  @override
  String get sshConfigManualSelect =>
      'Would you like to select the SSH config file manually?';

  @override
  String get sshConfigPermissionDenied =>
      'Cannot access SSH config file due to macOS permissions.';

  @override
  String get sshTermHelp =>
      'When the terminal is scrollable, dragging horizontally can select text. Clicking the keyboard button turns the keyboard on/off. The file icon opens the current path SFTP. The clipboard button copies the content when text is selected, and pastes content from the clipboard into the terminal when no text is selected and there is content on the clipboard. The code icon pastes code snippets into the terminal and executes them.';

  @override
  String get sshVirtualKeyAutoOff => 'Auto switching of virtual keys';

  @override
  String get supportFmtArgs =>
      'The following formatting parameters are supported:';

  @override
  String get suspendTip =>
      'The suspend function requires root permission and systemd support.';

  @override
  String switchTo(String val) {
    return 'Switch to $val';
  }

  @override
  String get syncedData => 'Synced data';

  @override
  String get syncSecrets => 'Sudo passwords and API keys';

  @override
  String get keyPassphrases => 'Key passphrases';

  @override
  String get syncFiles => 'Fonts, images and skills';

  @override
  String get syncRemoteTooNew =>
      'Synced data was created by a newer version of ServerBox. Update the app to continue syncing.';

  @override
  String get syncPasswordMismatch =>
      'Synced data is encrypted with a different backup password. Enter the backup password used on your other devices.';

  @override
  String get syncUnreachable =>
      'Could not connect to the sync service. Check your network connection and try again.';

  @override
  String get termFontSizeTip =>
      'This setting will affect the terminal size (width and height). You can zoom in on the terminal page to adjust the font size of the current session.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (original size), only works on server page part of the font, not recommended to change.';

  @override
  String get times => 'Times';

  @override
  String get trySudo => 'Try using sudo';

  @override
  String get sudoPromptNotFound => 'No sudo password prompt is active.';

  @override
  String get updateServerStatusInterval => 'Server status update interval';

  @override
  String get useNoPwd => 'No password will be used';

  @override
  String get usePodmanByDefault => 'Use Podman by default';

  @override
  String get priority => 'Priority';

  @override
  String get used => 'Used';

  @override
  String get viewDetails => 'View Details';

  @override
  String get virtKeyHelpIME => 'Turn on/off the keyboard';

  @override
  String get virtKeyHelpSFTP => 'Open current directory in SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Pick a snippet and run it in this terminal.';

  @override
  String get virtKeyHelpTmux => 'Switch between tmux sessions and windows.';

  @override
  String get virtKeyIntroActions => 'Shortcuts';

  @override
  String get virtKeyIntroActionsTip =>
      'These open something instead of typing. Hold one to read what it does.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'Reorder these keys, turn on more (the file browser, sudo, F1–F12…), or hide the ones you never reach for, in the terminal settings.';

  @override
  String get virtKeyIntroModifiers => 'Modifiers';

  @override
  String get virtKeyIntroModifiersTip =>
      'Tap one to arm it, then tap a letter on the keyboard. It stays on for that one key.';

  @override
  String get virtKeyIntroNav => 'Navigation';

  @override
  String get virtKeyIntroNavTip =>
      'These move the cursor. Hold an arrow to repeat it.';

  @override
  String get virtKeyIntroSelect =>
      'Drag sideways over the terminal to select text, whenever it has something to scroll.';

  @override
  String get virtKeyRows => 'Rows shown at once';

  @override
  String get virtKeyRowsTip =>
      'The rest go on a page of their own, swiped sideways.';

  @override
  String get waitConnection =>
      'Please wait for the connection to be established.';

  @override
  String get wakeLock => 'Keep awake';

  @override
  String get watchNotPaired => 'No paired Apple Watch';

  @override
  String get webdavSettingEmpty => 'WebDav setting is empty';

  @override
  String get whenOpenApp => 'When opening the app';

  @override
  String get wolTip =>
      'After configuring WOL (Wake-on-LAN), a WOL request is sent each time the server is connected.';

  @override
  String get write => 'Write';

  @override
  String get writeScriptFailTip =>
      'Writing to the script failed, possibly due to lack of permissions or the directory does not exist.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Password expired. Open the terminal to change it, then update the saved password.';

  @override
  String get writeScriptTip =>
      'For servers connected via SSH, a script will be written to `~/.config/server_box` \n | `/tmp/server_box` after connecting to monitor the system status. You can review the script content.';

  @override
  String get menuGitHubRepository => 'GitHub Repository';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker emulation detected. Please switch to Podman in settings.';

  @override
  String get betaTip =>
      'This feature is still in beta testing. Functionality is not guaranteed.';

  @override
  String get portForward_startPrompt =>
      'Add a port forward rule to get started';

  @override
  String get portForward_localHost => 'Local Host';

  @override
  String get portForward_localPort => 'Local Port';

  @override
  String get portForward_remoteHost => 'Remote Host';

  @override
  String get portForward_remotePort => 'Remote Port';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Delete $name?';
  }

  @override
  String get sponsor => 'Sponsor';

  @override
  String get sortByJoinTime => 'By join time';

  @override
  String get tmuxAutoAttach => 'tmux auto-attach';

  @override
  String get tmuxAuto => 'Auto tmux';

  @override
  String get tmuxAutoTip =>
      'Automatically start or attach tmux when connecting over SSH';

  @override
  String get tmuxSessionSelector => 'Session selector';

  @override
  String get tmuxSessionSelectorTip =>
      'Show the session picker when connecting';

  @override
  String get tmuxDefaultSessionName => 'Default session name';

  @override
  String get tmuxSessionName => 'Session name';

  @override
  String get tmuxNewSession => 'New session';

  @override
  String get tmuxNewWindow => 'New window';

  @override
  String get tmuxNoWindowsFound => 'No windows found';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count windows',
      one: '1 window',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Attached';

  @override
  String get tmuxSkip => 'Skip';

  @override
  String get tmuxNotAvailable => 'tmux is not available';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Unexpected container response segment count: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Another container operation is already in progress';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count processes',
      one: '1 process',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'The process list format is not supported.';

  @override
  String get processParseInvalidRows =>
      'Some process entries could not be read.';

  @override
  String get processParseInvalidWindowsJson =>
      'The Windows process response could not be read.';

  @override
  String get processParseInvalidWindowsRows =>
      'Some Windows process entries could not be read.';

  @override
  String get processKillTargetChanged =>
      'The process changed or exited. Refresh and try again.';

  @override
  String get processSearchHint => 'Name, user or PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count kernel threads',
      one: 'Show 1 kernel thread',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Force kill';

  @override
  String get processStarted => 'Started';

  @override
  String get processThreads => 'Threads';

  @override
  String get watchServers => 'Servers on the watch';

  @override
  String get watchServersTip =>
      'The watch fetches from the Monitor on its own, so only servers with the Monitor can be picked.';

  @override
  String get watchNoMonitorServer => 'No server has the Monitor configured';

  @override
  String get legacyStatusGoneTitle => 'Status URLs no longer work';

  @override
  String get legacyStatusGoneBody =>
      'The watch app and home widgets used to read a `/status` address typed by hand. That endpoint is gone: it could only report current values as text, which is why they could never show a chart.\n\nThey now read the Monitor\'s authenticated API, so they draw trends and stay in step with the app on their own. Configure the server in the app once, and every watch and widget picks it up.';

  @override
  String get services => 'Services';

  @override
  String get status => 'Status';

  @override
  String get enable => 'Enable';

  @override
  String get disable => 'Disable';

  @override
  String get starting => 'Starting';

  @override
  String get stopping => 'Stopping';

  @override
  String get serviceManagerUnsupported => 'Unsupported service manager';

  @override
  String get serviceManagerUnsupportedTip =>
      'This server uses a service manager that ServerBox does not support yet. Supported managers: systemd, procd, and OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Managed by $manager';
  }

  @override
  String get serviceListFailed => 'Could not list services';

  @override
  String get serviceDetailsUnavailable =>
      'Some service details are unavailable';

  @override
  String get serviceDetailsUnavailableTip =>
      'The service list is usable, but the manager did not return all status or startup information.';

  @override
  String get systemdUserScopeMissing => 'User units are not listed';

  @override
  String get systemdUserScopeMissingTip =>
      'This account has no user session bus on the server, so only system units are shown.';

  @override
  String get serviceSearchHint => 'Unit name';

  @override
  String get serviceNeedsAttention => 'Needs attention';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count other units',
      one: '1 other unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unit';

  @override
  String get serviceUnitType => 'Type';

  @override
  String get serviceScope => 'Scope';

  @override
  String get serviceStartup => 'Startup';

  @override
  String serviceUpFor(String duration) {
    return 'up $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'down $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'next $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Stopped $duration ago';
  }

  @override
  String serviceExitStatus(int code) {
    return 'exit status $code';
  }

  @override
  String get serviceFullJournal => 'Full journal';

  @override
  String get serviceUnitFile => 'Unit file';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last $count lines',
      one: 'Last line',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable => 'This account cannot read the journal';

  @override
  String get serverUnreachable => 'Could not run a command on this server';

  @override
  String get containerNoRuntime => 'No container runtime here';

  @override
  String get containerNoRuntimeTip =>
      'Neither `docker` nor `podman` answered on this machine. If one is installed for another account, turn on \"Try using sudo\" in Settings.';

  @override
  String get containerUnreadable =>
      'The container runtime answered in an unexpected form';

  @override
  String get power => 'Power';

  @override
  String get fan => 'Fan';

  @override
  String get clockSpeed => 'Clock';

  @override
  String get vendor => 'Vendor';

  @override
  String get continueInTerminal => 'Continue in terminal';

  @override
  String get askAiRiskUnknown => 'Unclassified';

  @override
  String get agentLocalExec => 'Run commands on this device';

  @override
  String get agentLocalExecTip =>
      'Allows the Agent to run commands on this device according to the permission mode';

  @override
  String get agentLocalExecRootfsTip =>
      'Lets the Agent work locally, confined to the Linux container ServerBox installed';

  @override
  String get agentRedact => 'Redact secrets before sending';

  @override
  String macDmgImportedPartly(String path) {
    return 'Imported the data of the previously installed build. Downloaded files were left where they were, in $path.';
  }

  @override
  String get bmcAccount => 'Account';

  @override
  String get bmcAccountUnset => 'None picked - tap to choose or create one';

  @override
  String bmcAccountShared(int count) {
    return 'Used by $count servers';
  }

  @override
  String get bmcAccounts => 'BMC accounts';

  @override
  String get bmcAccountSharedTip =>
      'Editing this changes what all of them use.';

  @override
  String bmcAccountInUse(int count) {
    return '$count servers use it. They keep their address and lose the account.';
  }

  @override
  String get bmcStaleWrite =>
      'The BMC changed while this was being written. Try again.';

  @override
  String get bmcWriteInProgress => 'Another BMC write is already in progress.';

  @override
  String get privacyBlur => 'Background privacy';

  @override
  String get privacyBlurTip => 'Hide app content in the app switcher';

  @override
  String get floatReturnToTab => 'Return to tab';

  @override
  String get termInFloatWindow => 'This terminal is in the floating window';

  @override
  String get globeEnabledTip =>
      'Draw servers on a globe, at where their addresses are. Off removes the button from the server tab and stops every lookup.';

  @override
  String get geoShardsConsentAttribution =>
      'IP geolocation by [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Private address';

  @override
  String get geoMissNoData => 'No location data';

  @override
  String get globeGuide =>
      'Tap here to see your servers on a globe, at where their addresses are.';

  @override
  String get publicIp => 'Public IP';

  @override
  String get geoData => 'City-level data';

  @override
  String get geoDataTip =>
      'After download, every geolocation lookup uses data stored on this device. Server addresses and lookup activity are not sent to the download service.';

  @override
  String get geoDataMissing => 'Not downloaded';

  @override
  String get geoDataUnreachable => 'Could not fetch the data.';

  @override
  String get geoDataRemoveFailed => 'Could not delete the data.';

  @override
  String geoDataCurrent(String month) {
    return '$month is already installed.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Download: $download · On-device storage: $disk.** The complete dataset is stored on this device, and every later geolocation lookup is performed locally. Server addresses and lookup activity are not sent to the download service.\n\nUpdated monthly. A newer version replaces the installed data without keeping an extra copy. You can delete it at any time.';
  }

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkNoRuns => 'No benchmarks yet.';

  @override
  String get benchmarkRunning => 'Benchmark running';

  @override
  String get benchmarkStartFailed => 'Could not start the benchmark';

  @override
  String get benchmarkCancelConfirm =>
      'Stop this benchmark? What it has measured so far is lost.';

  @override
  String get benchmarkDeleteConfirm => 'Delete this benchmark result?';

  @override
  String get benchmarkNothingSelected => 'System info only · a few seconds';

  @override
  String get benchmarkDiskTip => 'fio · 4K/64K/512K/1M · 2 GB temp file';

  @override
  String get benchmarkNetworkTip => 'iperf3 · public bidirectional nodes';

  @override
  String get benchmarkReducedNetwork => 'Fewer locations';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return '3 locations instead of 7 · $full → $reduced';
  }

  @override
  String get benchmarkCpuTip => 'Geekbench proprietary binary';

  @override
  String get benchmarkIpInfoTip => 'ip-api.com';

  @override
  String get benchmarkIpInfo => 'Look up IP owner';

  @override
  String get benchmarkPreferBin => 'Download fio and iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Fetch from GitHub instead of host packages';

  @override
  String get benchmarkWorkDir => 'Working directory';

  @override
  String get benchmarkWorkDirTip => 'Defaults to login home directory';

  @override
  String get benchmarkAdvanced => 'Advanced';

  @override
  String get benchmarkCompare => 'Compare';

  @override
  String get benchmarkRerun => 'Re-run';

  @override
  String get benchmarkThroughput => 'Throughput';

  @override
  String get benchmarkBlockSize => 'Block';

  @override
  String get benchmarkPeakDisk => 'Peak disk';

  @override
  String get benchmarkBestDown => 'Best down';

  @override
  String get benchmarkPublicBadge => 'Public on geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'Plain HTTP';

  @override
  String get benchmarkPublic => 'Public';

  @override
  String get benchmarkCopySummary => 'Markdown summary';

  @override
  String get benchmarkCopyJson => 'Raw JSON';

  @override
  String get benchmarkFilterIssues => 'Issues';

  @override
  String get benchmarkPickCompare => 'Pick run to compare';

  @override
  String get benchmarkNoComparable =>
      'Need at least two completed runs to compare.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'About $minutes min';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'About $size of traffic';
  }

  @override
  String get benchmarkPhaseSystem => 'Reading system information';

  @override
  String get benchmarkPhaseDisk => 'Testing disk';

  @override
  String get benchmarkPhaseNetwork => 'Testing network';

  @override
  String get benchmarkPhaseCpu => 'Testing CPU';

  @override
  String get benchmarkPhaseDone => 'Finishing';

  @override
  String get benchmarkResultUnreadable =>
      'This result could not be read as JSON. The raw text is below.';

  @override
  String get benchmarkViewOnGeekbench => 'View on Geekbench';

  @override
  String get benchmarkSingleCore => 'Single core';

  @override
  String get benchmarkMultiCore => 'Multi core';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Up';

  @override
  String get benchmarkRecv => 'Down';

  @override
  String get benchmarkLatency => 'Latency';

  @override
  String get benchmarkVirt => 'Virtualization';

  @override
  String get benchmarkRawLog => 'Run log';

  @override
  String benchmarkUpstream(String version) {
    return 'Powered by Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Starting';

  @override
  String get benchmarkNoOutputYet =>
      'No output yet. Before printing its first line, YABS checks whether google.com and icanhazip.com are reachable. On networks that block either site, this can take several minutes.';

  @override
  String get tagsEmptyTip =>
      'No tags yet. Create one here or while editing a server.';

  @override
  String get benchmarkNoServers =>
      'Add a server first, then return here to benchmark it.';

  @override
  String get schemaTooNewTitle => 'This data is newer than the app';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'It was written by a newer version of ServerBox (storage v$stored). This version reads up to v$supported; nothing has been changed.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Reinstall the newer version to open all your data again.';

  @override
  String get schemaTooNewPwdRepeat => 'Repeat the password';

  @override
  String get schemaTooNewPwdMismatch => 'The passwords do not match';

  @override
  String get schemaTooNewWipe => 'Delete all data';

  @override
  String get schemaTooNewWipeConfirm =>
      'All servers, keys, snippets and settings on this device will be deleted. This cannot be undone. A backup exported here would be the only copy left.';

  @override
  String get schemaTooNewWipeDone =>
      'Data deleted. Open the app again to start fresh.';

  @override
  String get schemaTooNewWipeFailed =>
      'Some of the data could not be deleted, and this build still cannot open what is left. Reinstall the newer version to reach it.';

  @override
  String get systemUsers => 'Users';

  @override
  String get userManagerLinuxOnly =>
      'System user management currently supports Linux servers.';

  @override
  String get userRegularAccount => 'Regular';

  @override
  String get userCurrentAccount => 'Current account';

  @override
  String get userSystemAccount => 'System account';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Status';

  @override
  String get userLoginEnabled => 'Login enabled';

  @override
  String get userDetailAccount => 'Account';

  @override
  String get userDetailSecurity => 'Security';

  @override
  String get userSshKeys => 'SSH keys';

  @override
  String get userExpires => 'Expires';

  @override
  String get userNever => 'Never';

  @override
  String get userPasswordSet => 'Set';

  @override
  String get userPasswordLocked => 'Locked';

  @override
  String get userPasswordNone => 'None';

  @override
  String get userSuperuser => 'Superuser';

  @override
  String get userOpenShell => 'Open shell';

  @override
  String get userRootChangesWarning =>
      'Changes to root take effect in every session at once.';

  @override
  String get userComment => 'Comment';

  @override
  String get userPrimaryGroup => 'Primary group';

  @override
  String get userSupplementaryGroups => 'Supplementary groups';

  @override
  String get userLoginShell => 'Login shell';

  @override
  String get userCreateHome => 'Create home directory';

  @override
  String get userMoveHome =>
      'Move the existing home directory when the path changes';

  @override
  String get userRemoveHome => 'Remove the home directory';

  @override
  String get userPasswordCreateTip =>
      'Leave the password empty to create a password-locked account.';

  @override
  String get userPasswordEditTip =>
      'Leave the password empty to keep the existing password.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func is not available over this server\'s connection.';
  }

  @override
  String get rangeLive => 'Live';

  @override
  String get diskIo => 'Disk I/O';

  @override
  String get peak => 'peak';

  @override
  String get hardware => 'Hardware';

  @override
  String get cores => 'Cores';

  @override
  String get historyNoStored =>
      'Only the Monitor stores history. This connection keeps what this app has seen since it connected.';

  @override
  String get noHistoryYet => 'Nothing measured yet';

  @override
  String get noData => 'no data';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get beyondRetention => 'beyond what this Monitor kept';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor keeps $kept';
  }

  @override
  String get agentServerTools => 'Server tools';

  @override
  String get agentServerToolsTip =>
      'Run commands and read or write files on your servers, connect to other hosts over SSH, and use ServerBox\'s own actions.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'In a terminal\'s own chats: read what the terminal shows, and run commands on its server.';

  @override
  String get agentToolTerminalScreen => 'Read the screen';

  @override
  String get agentProviders => 'Providers';

  @override
  String get agentProvidersTip =>
      'API keys, models, and the model a new chat uses';

  @override
  String get agentToolsTip => 'What the Agent may use, and its MCP servers';

  @override
  String get agentSnippetToolsTip =>
      'List, add, change and delete your snippets. Changes are asked about.';

  @override
  String get agentVirtToolsTip =>
      'Read the VMs and containers the Virtualization tab has loaded.';

  @override
  String get agentBenchmarkToolsTip =>
      'Read benchmark results, and run or stop a benchmark with your approval.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'List remote desktop profiles, and connect or disconnect with your approval.';

  @override
  String get agentSkills => 'Skills';

  @override
  String get agentSkillsTip =>
      'Instructions for particular tasks, installed from GitHub or a link';

  @override
  String get agentPermissions => 'Permissions';

  @override
  String get agentEmptyHint =>
      'Ask about your servers, or ask the Agent to do something on them.';

  @override
  String get agentTerminalEmptyHint =>
      'Ask about this server. The Agent can read this terminal and run commands here.';

  @override
  String oldestSampleFmt(String time) {
    return 'oldest sample $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'The end of the range has to be after its start.';

  @override
  String get samples => 'samples';

  @override
  String get unavailable => 'unavailable';

  @override
  String get metricUnavailableTip =>
      'The rest of this page is unaffected. Check the command this reading comes from on the host.';

  @override
  String get waitingFirstSample => 'Waiting for the first sample';

  @override
  String atTimeFmt(String time) {
    return 'at $time';
  }

  @override
  String get stored => 'stored';

  @override
  String lastSampleFmt(String ago) {
    return 'last sample $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Everything below is from $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'no data before $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Loading $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'No stored history for $metric';
  }

  @override
  String devicesFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices',
      one: '1 device',
    );
    return '$_temp0';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count devices · $name busiest';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted of $total devices';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensors · $name hottest';
  }

  @override
  String get oneDeviceAtLeast => 'At least one device stays on the chart.';

  @override
  String showAllFmt(int count) {
    return 'Show all $count';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown of $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Filesystems';

  @override
  String get blockDevices => 'Block devices';

  @override
  String get notMounted => 'Not mounted';

  @override
  String get unitDevices => 'devices';

  @override
  String get unitBatteries => 'batteries';

  @override
  String get unitCommands => 'commands';

  @override
  String get hottest => 'hottest';

  @override
  String get oldest => 'oldest';

  @override
  String get notApplicable => 'not applicable';

  @override
  String get attributes => 'attributes';

  @override
  String get powerOnHours => 'Power-on hours';

  @override
  String get powerCycles => 'Power cycles';

  @override
  String get lifeLeft => 'Life left';

  @override
  String get lifetimeWrite => 'Lifetime write';

  @override
  String get lifetimeRead => 'Lifetime read';

  @override
  String get averageErase => 'Average erase';

  @override
  String get unsafeShutdowns => 'Unsafe shutdowns';

  @override
  String get diskAllPassed => 'all PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count warnings',
      one: '1 warning',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong of $total devices';
  }

  @override
  String get diskSmartSortedTip => 'Sorted worst first';

  @override
  String readAgoFmt(String ago) {
    return 'read $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count processes';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count failing';
  }

  @override
  String get diskSmartOpenTip => 'Open one for its attributes';

  @override
  String get cycle => 'Cycle';

  @override
  String get window => 'window';

  @override
  String ofFmt(String total) {
    return 'of $total';
  }

  @override
  String get serverDetailCards => 'Detail page cards';

  @override
  String get connection => 'Connection';

  @override
  String get transportNoneOn => 'Enable at least one connection method.';

  @override
  String get thisDevice => 'This device';

  @override
  String get localServerTip =>
      'Reads this device directly, by running the status script here. SSH and the Monitor are not used, and their settings are kept.';

  @override
  String get localServerUnsupported =>
      'This platform cannot read this device as a server. Linux, Windows and the macOS DMG build can.';

  @override
  String get transportSectionOff =>
      'Off. The fields below are kept for when you turn it back on.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Credentials and metrics cross the network unencrypted. Keep it to a LAN or a Tailscale address, or put the Monitor behind TLS.';

  @override
  String get behaviour => 'Behaviour';

  @override
  String get optional => 'Optional';

  @override
  String get sshAdvanced => 'SSH advanced';

  @override
  String get sshAdvancedTip => 'File transport, Mosh, remote path, system type';

  @override
  String get sshLegacyAlgorithms => 'Legacy algorithms';

  @override
  String get appearanceAndPlace => 'Appearance & location';

  @override
  String get appearanceAndPlaceTip => 'Logo, coordinates';

  @override
  String get statusCollection => 'Status collection';

  @override
  String get statusCollectionTip =>
      'Which commands run, custom commands, which device to read';

  @override
  String get tagNewHint => 'New tag';

  @override
  String tagCreateFmt(String tag) {
    return 'Create #$tag';
  }

  @override
  String get scheduledTasks => 'Scheduled tasks';

  @override
  String get scheduledTaskLinuxOnly =>
      'Scheduled task management currently supports Linux servers.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab is not available on this server.';

  @override
  String get scheduledTaskPreserveTip =>
      'Comments, environment variables, and unrecognized lines in this crontab are preserved.';

  @override
  String get scheduledTaskSchedule => 'Schedule';

  @override
  String get scheduledTaskAdd => 'Add task';

  @override
  String get scheduledTaskNextRun => 'Next run';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'in $time';
  }

  @override
  String get scheduledTaskEnabled => 'Enabled';

  @override
  String get scheduledTaskCommentedOut => 'Commented out';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '$total tasks · $enabled enabled';
  }

  @override
  String get scheduledTaskFilterHint => 'Filter tasks';

  @override
  String get scheduledTaskPreserved => 'Preserved lines';

  @override
  String get scheduledTaskRaw => 'Raw crontab';

  @override
  String get scheduledTaskEnableNow => 'Enable now';

  @override
  String get scheduledTaskEnableNowTip => 'Off writes the line commented out.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'No scheduled tasks for $user. What is added here is written into that account\'s crontab.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minute';

  @override
  String get scheduledTaskFieldHour => 'Hour';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Day of month';

  @override
  String get scheduledTaskFieldMonth => 'Month';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Day of week';

  @override
  String get cronErrScheduleEmpty => 'A schedule is required.';

  @override
  String get cronErrCommandEmpty => 'A command is required.';

  @override
  String get cronErrLineBreak => 'A crontab line cannot contain line breaks.';

  @override
  String get cronErrMacro => 'A macro is one word, such as @reboot.';

  @override
  String get cronErrFieldCount =>
      'A cron schedule has five fields, or a macro such as @reboot.';

  @override
  String get cronAtBoot => 'At boot';

  @override
  String get cronEveryMin => 'Every minute';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Every $minutes minutes';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Every hour at :$minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Every $hours hours';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Every $hours hours at :$minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Every day at $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'On weekdays at $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Every $day at $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Day $day of every month at $time';
  }

  @override
  String get monitorSettings => 'Monitor settings';

  @override
  String get monitorAgentDefault => 'Monitor default';

  @override
  String get monitorNeedsRestart => 'Takes effect after the Monitor restarts';

  @override
  String get monitorCollection => 'Collection';

  @override
  String get extendedInterval => 'Extended cycle interval';

  @override
  String get idlePause => 'Pause when nothing is watching';

  @override
  String get idlePauseTip =>
      'The extended cycle runs smartctl, sensors and amd-smi. Pausing it while no client is polling keeps a disk from being woken for data nobody is reading.';

  @override
  String get idlePauseThreshold => 'Idle after';

  @override
  String get monitorAlerts => 'Alerts';

  @override
  String get monitoringRules => 'Alert rules';

  @override
  String get ruleMonitorType => 'Metric';

  @override
  String get ruleThreshold => 'Threshold';

  @override
  String get ruleMatcher => 'Matcher';

  @override
  String get ruleTip =>
      'Metric: cpu / memory / swap / disk / network / temperature. Matcher: cpu0 for one core, used / free / avail for memory, rx / tx for network; disk and temperature ignore it. Threshold: a comparator and a value, such as >=80%, >=70c or >10m/s.';

  @override
  String get pushChannels => 'Notification channels';

  @override
  String get pushType => 'Type';

  @override
  String get pushRate => 'Rate limit';

  @override
  String get pushHeaders => 'Headers';

  @override
  String get pushSecretSet => 'Set on the Monitor, not shown';

  @override
  String get pushSecretKeep => 'Leave blank to keep';

  @override
  String get pushTestTip =>
      'Sends one notification through this channel as it stands here, saved or not.';

  @override
  String get pushTestSent => 'The channel accepted it';

  @override
  String get pushTestFailed => 'The channel refused it';

  @override
  String get pushTestMessage => 'Test notification from ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'This Monitor has no sender for this channel type, so its settings are not shown. It can be removed here, or edited in the Monitor\'s config.toml.';

  @override
  String get pushJsonInvalid => 'is not valid JSON';

  @override
  String get dataRetention => 'Data retention';

  @override
  String get dataRetentionTip =>
      'Off means the Monitor never deletes anything and its database grows without limit.';

  @override
  String get retentionMetrics => 'Keep metrics';

  @override
  String get retentionAlerts => 'Keep alerts';

  @override
  String get retentionCleanup => 'Run cleanup every';

  @override
  String get retentionMaxDbSize => 'Database size cap';

  @override
  String get corsOrigins => 'CORS allowed origins';

  @override
  String get corsOriginsTip =>
      'Origins a browser panel may call this Monitor from. Empty means same-origin only.';

  @override
  String get monitorNoRemoteAccess =>
      'This Monitor refuses everything beyond monitoring over plain HTTP. Connect over HTTPS, or allow plain HTTP on both the Monitor ([remote_access] allow_insecure) and this app.';

  @override
  String get monitorAgentTooOld =>
      'This Monitor is older than this version of ServerBox supports. Update the Monitor on the server.';

  @override
  String get monitorClientTooOld =>
      'This Monitor no longer supports this version of ServerBox. Update the app.';

  @override
  String get alerts => 'Alerts';

  @override
  String get online => 'online';

  @override
  String get densityCards => 'Cards';

  @override
  String get densityRows => 'Rows';

  @override
  String get densityGrid => 'Grid';

  @override
  String get statusLayoutStyle => 'Layout style';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Connect';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get searchServerTip => 'Search by server name or address.';

  @override
  String get addServerTip =>
      'Fill one in, scan a QR code, or import a file somebody shared.';

  @override
  String get move => 'Move';

  @override
  String get moveToTop => 'Move to top';

  @override
  String get moveToBottom => 'Move to bottom';

  @override
  String get groupByTag => 'Group by tag';

  @override
  String get connecting => 'Connecting…';

  @override
  String get authShort => 'Auth';

  @override
  String get remoteDesktopFitToWindow => 'Fit to window';

  @override
  String get remoteDesktopActualSize => 'Actual size';

  @override
  String get remoteDesktopZoom => 'Zoom';

  @override
  String get remoteDesktopViewOnly => 'View only';

  @override
  String get remoteDesktopDisableViewOnly => 'Disable view only';

  @override
  String get remoteDesktopSendClipboardText => 'Send clipboard text';

  @override
  String get remoteDesktopShowKeyboard => 'Show keyboard';

  @override
  String get remoteDesktopMoreControls => 'More controls';

  @override
  String get remoteDesktopUseDirectPointer => 'Use direct pointer';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Use touchpad pointer';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Send Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => 'Reconnect';

  @override
  String get remoteDesktopFullScreen => 'Full screen';

  @override
  String get remoteDesktopExitFullScreen => 'Exit full screen';

  @override
  String get remoteDesktopCloseSession => 'Close session';

  @override
  String get remoteDesktopConnected => 'Connected';

  @override
  String get remoteDesktopConnecting => 'Connecting';

  @override
  String get remoteDesktopReconnecting => 'Reconnecting';

  @override
  String get remoteDesktopDisconnected => 'Disconnected';

  @override
  String get remoteDesktopGuideTouch => 'Touchpad';

  @override
  String get remoteDesktopGuideTouchTip =>
      'One finger moves the pointer like a touchpad, and a tap clicks. Tap with two fingers to right-click, drag with two to scroll, and pinch to zoom. Tap twice and keep the finger down to drag.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Opens the on-screen keyboard. What you type is sent to the remote desktop.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Stops sending the pointer and keys, so you can look without clicking anything by accident.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete, reconnecting, and controls that do not fit on the toolbar are in here. Full screen sits on the toolbar when there is room.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'VNC clipboard supports Latin-1 text only.';

  @override
  String get remoteDesktopAddProfile => 'Add profile';

  @override
  String get remoteDesktopNoProfiles => 'No remote desktop profiles';

  @override
  String get remoteDesktopAdd => 'Add remote desktop';

  @override
  String get remoteDesktopEdit => 'Edit remote desktop';

  @override
  String get remoteDesktopDomain => 'Domain (optional)';

  @override
  String get remoteDesktopPassword => 'Password (optional)';

  @override
  String get remoteDesktopSavePassword => 'Save password';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Stored in the encrypted database. Backups include saved passwords and are always encrypted.';

  @override
  String get remoteDesktopShareSession => 'Share session';

  @override
  String get remoteDesktopProtocol => 'Protocol';

  @override
  String get remoteDesktopUniqueName =>
      'Profile names must be unique for this server.';

  @override
  String get remoteDesktopNameRequired => 'Enter a profile name.';

  @override
  String get remoteDesktopHostRequired => 'Enter a target host.';

  @override
  String get remoteDesktopPortRequired => 'Enter a valid port.';

  @override
  String get remoteDesktopUsernameRequired => 'Enter the RDP username.';

  @override
  String get remoteDesktopNameInvalid =>
      'The profile name can be up to 64 characters and cannot contain line breaks.';

  @override
  String get remoteDesktopHostInvalid =>
      'The target host cannot contain spaces or line breaks.';

  @override
  String get remoteDesktopProtocolInvalid => 'Unsupported protocol.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'The username and domain can be up to 256 characters and cannot contain line breaks.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Classic VNC uses only the first 8 characters';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Classic VNC passwords must contain ASCII characters only.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Certificate confirmation required';

  @override
  String get remoteDesktopWaiting => 'Waiting for desktop…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'The server only offers Standard RDP Security (RC4), which is not supported. In xrdp.ini set security_layer=tls (or negotiate) and make sure xrdp can read its TLS certificate.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'The server has no TLS certificate. Install one on the server; for xrdp, set certificate and key_file in xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'The server requires a client certificate (smart card logon), which is not supported.';

  @override
  String get remoteDesktopFailWrongCredentials => 'Wrong username or password.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'The account is locked out. Try again later, or ask an administrator to unlock it.';

  @override
  String get remoteDesktopFailAccountDisabled => 'The account is disabled.';

  @override
  String get remoteDesktopFailAccountExpired => 'The account has expired.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'The password has expired or must be changed. Change it on the server first.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'The account may not log on at this time or from this device, or its blank password is not allowed for remote logon.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'The account is not allowed to log on through Remote Desktop. Add it to the Remote Desktop Users group on the server.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'The server does not accept saved credentials. Enter the password again.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'The session was disconnected after the server\'s idle time limit.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'The session reached the server\'s time limit.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Another connection took over this session.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'The session was disconnected on the server.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'An administrator logged off the session.';

  @override
  String get remoteDesktopFailLoggedOff => 'The session was logged off.';

  @override
  String get remoteDesktopFailServerShutdown => 'The server is shutting down.';

  @override
  String get remoteDesktopFailServerReboot => 'The server is restarting.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'The server denied the connection.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Remote Desktop licensing failed on the server. Check its license server and Client Access Licenses.';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'The VNC server offers no supported security type; only a VNC password or none is supported. For TigerVNC, set SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'The VNC server requires a password.';

  @override
  String get tcpTargetUnreachable =>
      'The server could not connect to this address. Check that the service is running and listening on that port.';

  @override
  String get sshTcpForwardingProhibited =>
      'The SSH server refused to forward this connection. Check AllowTcpForwarding and PermitOpen in its sshd_config, and any no-port-forwarding or permitopen option on the key in authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'The Monitor refused this connection: its password has changed, or it does not act over plain HTTP. Sign in again, or connect over HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Remote desktop certificate changed';

  @override
  String get remoteDesktopTrustCertificate => 'Trust certificate?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'The certificate fingerprint no longer matches the saved value. Verify the new fingerprint before replacing trust.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'The system could not verify this certificate. Verify its SHA-256 fingerprint before continuing.';

  @override
  String get remoteDesktopReplaceTrust => 'Replace trust';

  @override
  String get remoteDesktopTrustReconnect => 'Trust and reconnect';

  @override
  String get certTrust => 'Trust';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Delete remote desktop profile “$name”?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Reconnecting ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Previously trusted\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Subject: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Issuer: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Valid: $start – $end';
  }

  @override
  String get pveAuthToken => 'API token';

  @override
  String get pveVersionLow =>
      'This feature is currently in the testing phase and has only been tested on PVE 8+. Please use it with caution.';

  @override
  String get pveTokenId => 'Token ID';

  @override
  String get pveTokenSecret => 'Token secret';

  @override
  String get pveTokenTip =>
      'Create one in PVE under Datacenter → Permissions → API Tokens. It needs VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit and Sys.Audit on the paths to show; with privilege separation on, grant them to the token itself.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'The token $account may not see anything on this host. A token with privilege separation does not have its user\'s permissions; grant it some, on the PVE host:\n$command\nor untick \"Privilege Separation\" for the token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account may not see anything on this host. Grant it permissions, on the PVE host:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'The token ID must look like user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Logs in as the SSH user in the PAM realm, with the SSH password, or with the PVE password below when SSH uses a key. A two-factor code is asked for when needed.';

  @override
  String get pveCertUnpinned =>
      'None confirmed yet. Unless a trusted CA signed it, the next connection shows the certificate for confirmation.';

  @override
  String get pveCertForget => 'Forget certificate';

  @override
  String get pveCertForgetTip =>
      'The next connection will show the PVE certificate for confirmation again.';

  @override
  String get virtualization => 'Virtualization';

  @override
  String get virtGuests => 'Virtual machines';

  @override
  String get virtHosts => 'Hosts';

  @override
  String get virtCheckServer => 'Check this server';

  @override
  String get virtCheckAll => 'Check all servers';

  @override
  String get virtProbeNotChecked => 'Not checked yet';

  @override
  String get virtProbeAbsent => 'Not a host';

  @override
  String virtProbeContainer(String kind) {
    return '$kind container';
  }

  @override
  String get virtProbeContainerTip =>
      'This server runs in a container, so it is a guest rather than a host. It is managed from the host that runs it.';

  @override
  String get virtProbePve => 'PVE, not set up';

  @override
  String virtPveSetupTip(String version) {
    return '$version is running on this server. Fill in its API access in the server\'s settings (an API token is recommended) to manage its virtual machines and containers here.';
  }

  @override
  String get virtNoHosts => 'No virtualization hosts';

  @override
  String get virtNoHostsTip =>
      'A server running Proxmox VE, with its API access filled in, is a host, and so is one where virsh answers. The other servers can be checked from the host switcher.';

  @override
  String get virtNoGuests => 'No virtual machines or containers';

  @override
  String get virtPaused => 'Paused';

  @override
  String get virtStarting => 'Starting…';

  @override
  String get virtStopping => 'Stopping…';

  @override
  String get virtRebooting => 'Rebooting…';

  @override
  String get virtMigrating => 'Migrating…';

  @override
  String get virtBackingUp => 'Backing up…';

  @override
  String get virtResume => 'Resume';

  @override
  String get virtOverview => 'Overview';

  @override
  String get virtConsole => 'Console';

  @override
  String get virtConsoleNone => 'No console is configured for this guest';

  @override
  String get virtConsoleGraphical => 'Graphical';

  @override
  String get virtVncPasswordNeeded => 'This display asks for a password';

  @override
  String get virtConsoleSerialTip =>
      'Opens the guest\'s serial console with virsh on the host. Disconnect, or Ctrl+], returns to the host\'s shell.';

  @override
  String virtConsoleVia(String transport) {
    return 'via $transport';
  }

  @override
  String get virtConsoleEnterTip => 'No output? Press Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return 'Pressing Enter in $_temp0 to bring up the prompt';
  }

  @override
  String get virtConsoleEnterNow => 'Now';

  @override
  String get virtOffTip =>
      'Start it to see live CPU, memory, disk and network here.';

  @override
  String get virtAllocated => 'Allocated';

  @override
  String virtRunningCount(int running, int total) {
    return '$running running · $total in total';
  }

  @override
  String get virtTemplate => 'Template';

  @override
  String get virtAutostart => 'Starts with the host';

  @override
  String get virtErrUnreachable => 'Could not reach this host';

  @override
  String get virtErrNotConfigured =>
      'The PVE settings of this server are incomplete';

  @override
  String get virtErrNotConfiguredTip =>
      'Check the address, and the password or API token, in the server\'s settings.';

  @override
  String get virtErrAuthFailed => 'The host refused the login';

  @override
  String get virtErrCertUnconfirmed => 'Confirm the host\'s certificate';

  @override
  String get virtErrCertChanged => 'The host\'s certificate has changed';

  @override
  String get virtErrRelayNotGranted =>
      'The Monitor does not open TCP connections from the server over this link';

  @override
  String get virtErrExecNotGranted => 'The Monitor does not run commands';

  @override
  String get virtErrNotInstalled => 'virsh is not installed on this server';

  @override
  String get virtErrServerRemoved => 'This server no longer exists';

  @override
  String get virtErrSudoRequired => 'sudo needs a password to reach libvirt';

  @override
  String get virtErrSudoRejected => 'sudo rejected the password';

  @override
  String get virtErrInvalidResponse =>
      'The host answered in an unexpected form';

  @override
  String get virtErrActionFailed => 'The host refused the action';

  @override
  String get remoteSessionIdleTimeout => 'Close when left idle';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'How long a remote desktop or a guest\'s console stays connected after you leave it. Before it closes, a notice gives you 10 seconds to keep it.';

  @override
  String get remoteSessionKeepAlive => 'Keep alive';

  @override
  String get remoteSessionClosedAway => 'Closed while you were away';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Closing in $seconds s';
  }

  @override
  String get virtSnapshots => 'Snapshots';

  @override
  String get virtSnapshotCreate => 'Take a snapshot';

  @override
  String get virtSnapshotNone => 'No snapshots yet';

  @override
  String get virtSnapshotWithMemory => 'Disks and memory';

  @override
  String get virtSnapshotDiskOnly => 'Disks only';

  @override
  String get virtSnapshotParent => 'Parent';

  @override
  String get virtSnapshotRevert => 'Revert';

  @override
  String get virtSnapshotMemory => 'Include memory';

  @override
  String get virtSnapshotMemoryTip =>
      'Reverting resumes the guest at this moment.';

  @override
  String get virtSnapshotMemoryAlways =>
      'A snapshot of a running guest always includes its memory here.';

  @override
  String get virtSnapshotMemoryOff =>
      'The guest is not running, so only its disks are saved.';

  @override
  String get virtSnapshotNameInvalid =>
      'A letter first, then letters, digits, - or _; 2 to 40 characters.';

  @override
  String get virtSnapshotNameTaken => 'A snapshot with this name exists.';

  @override
  String get virtSnapshotRevertTip =>
      'Reverting discards every change made since the snapshot.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Revert $guest to $snapshot? Every change since it was taken is lost.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'This snapshot has no memory: $guest will be stopped.';
  }

  @override
  String get virtSnapshotStartAfter => 'Start it afterwards';

  @override
  String get virtVolumes => 'Volumes';

  @override
  String get virtNoPools => 'No storage pools';

  @override
  String get virtNoNetworks => 'No networks';

  @override
  String get virtPoolInactive =>
      'The pool is not active, so its volumes cannot be listed.';

  @override
  String get virtShared => 'Shared between nodes';

  @override
  String get virtBackingFile => 'Backing file';

  @override
  String get virtNetIsolated => 'Isolated';

  @override
  String get virtNetBridged => 'Bridged';

  @override
  String get virtNetRouted => 'Routed';

  @override
  String get virtBridge => 'Bridge';

  @override
  String get virtPorts => 'Ports';

  @override
  String get virtAttachedGuests => 'Guests on it';

  @override
  String get virtNoAttachedGuests => 'No guest is on it';

  @override
  String get virtCreateVm => 'New virtual machine';

  @override
  String get virtCreateLxc => 'New container';

  @override
  String get virtCreateGuest => 'New virtual machine or container';

  @override
  String get virtKindVm => 'Virtual machine';

  @override
  String get virtKindLxc => 'Container';

  @override
  String get virtHostname => 'Hostname';

  @override
  String get virtInstallMedia => 'Install media';

  @override
  String get virtNoIsos => 'No ISO images on this host';

  @override
  String get virtNoTemplates =>
      'No container templates on this host. A storage\'s CT Templates in PVE can download one.';

  @override
  String get virtNoDiskStorage => 'Nowhere on this host takes a new disk';

  @override
  String get virtStartAfterCreate => 'Start it once created';

  @override
  String get virtUnprivileged => 'Unprivileged container';

  @override
  String get virtUnprivilegedTip => 'Its root is an ordinary user on the host.';

  @override
  String get virtSshKeys => 'SSH public keys';

  @override
  String get virtCredentialsTip => 'A root password, SSH keys, or both.';

  @override
  String virtCreated(String name) {
    return '$name created';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name was created but did not start';
  }

  @override
  String get virtErrExists => 'A guest or disk with this name already exists';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Letters, digits, ., _ and -, starting with a letter or digit; up to 63 characters.';

  @override
  String get virtCreateNameInvalidPve =>
      'Letters, digits and -, in parts separated by dots; up to 63 characters.';

  @override
  String get virtCreateNameTaken => 'A guest with this name exists.';

  @override
  String get virtCreateVmidTaken => 'This VMID is taken.';

  @override
  String get virtCreateCoresInvalid => 'More cores than this host allows.';

  @override
  String get virtCreateMemoryInvalid => 'Not enough memory.';

  @override
  String get virtCreateStorageMissing => 'Choose where its disk goes.';

  @override
  String get virtCreateDiskInvalid => 'From 1 GiB to 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Choose a template.';

  @override
  String get virtCreateCredentialsMissing =>
      'Set a root password or an SSH key.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'At least $min characters.';
  }

  @override
  String get virtCreateSshKeysInvalid => 'One OpenSSH public key per line.';

  @override
  String get virtDeleteDisks => 'Delete its disks too';

  @override
  String get virtDeleteDisksPve =>
      'Its disks are deleted with it; install media is kept.';

  @override
  String virtDeleted(String name) {
    return '$name deleted';
  }

  @override
  String get pveTokenTipCreate =>
      'Creating and deleting guests also needs VM.Allocate, VM.Config.*, Datastore.AllocateSpace and SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Editing hardware needs VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network and VM.Config.Options; new disks and interfaces also need Datastore.AllocateSpace and SDN.Use. The video card and USB and PCI devices also need VM.Config.HWType; a device given through a resource mapping needs Mapping.Use on it, and Mapping.Audit to list mappings.';

  @override
  String get pveTokenTipBackup =>
      'Cloning needs VM.Clone, backing up and restoring VM.Backup, and turning a guest into a template VM.Allocate; backup jobs also need Sys.Audit to read them and Sys.Modify on / to make, edit and delete them, with Datastore.AllocateSpace where the copy or the backup goes.';

  @override
  String get virtErrConflict => 'Changed elsewhere';

  @override
  String get virtErrConflictTip =>
      'Someone changed this configuration after it was read here, so nothing was changed. It has been read again: make the change again if it still applies.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Add disk';

  @override
  String get virtHwAddMount => 'Add mount point';

  @override
  String get virtHwAddNic => 'Add network interface';

  @override
  String get virtHwAppliesOnRestart =>
      'Saved. It takes effect at the next start.';

  @override
  String get virtHwAutostart => 'Start with the host';

  @override
  String get virtHwAutostartPve => 'onboot · started in VMID order';

  @override
  String get virtHwBalloonLibvirt => 'Current memory';

  @override
  String get virtHwBalloonNote =>
      'Lets the host take back the guest\'s idle memory when memory runs short';

  @override
  String get virtHwBoot => 'Boot';

  @override
  String get virtHwBootOrder => 'Boot order';

  @override
  String get virtHwBootTip =>
      'The arrows move a device; tapping it switches booting from it on or off.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Configuration file';

  @override
  String get virtHwCores => 'Cores';

  @override
  String get virtHwCpuTypeDefault => 'Default';

  @override
  String get virtHwDeleteVolume => 'Delete its volume too';

  @override
  String get virtHwDetach => 'Detach';

  @override
  String get virtHwDiskHotplug => 'Hot-pluggable: can be added while it runs';

  @override
  String get virtHwDisksLxc => 'Root disk and mount points';

  @override
  String get virtHwEject => 'Eject';

  @override
  String get virtHwEmpty => 'No media';

  @override
  String get virtHwFirewall => 'Firewall';

  @override
  String virtHwFree(String size) {
    return '$size free';
  }

  @override
  String get virtHwGrow => 'Grow';

  @override
  String get virtHwGrowNote => 'Disks only grow from their size.';

  @override
  String get virtHwGrowNoteRunning =>
      'Disks only grow from their size. Grown while running, the partition has to be grown inside the guest.';

  @override
  String get virtHwGuestUsed => 'Used by the guest';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads threads · $allocated allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated allocated';
  }

  @override
  String get virtHwHotplugNow => 'Hot-plugged: it takes effect at once.';

  @override
  String get virtHwIssueBootEmpty => 'Tick at least one device';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Between 1 and $max vCPUs in total';
  }

  @override
  String get virtHwIssueCpuOnline => 'Online vCPUs: from 1 to the total';

  @override
  String get virtHwIssueDiskShrink => 'Larger than it is: disks only grow';

  @override
  String get virtHwIssueDiskSize => 'From 1 to 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'From $min to $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'Not more than the memory';

  @override
  String get virtHwIssueMountPoint => 'An absolute path, like /data';

  @override
  String get virtHwIssueStorageSpace => 'More than the storage has free';

  @override
  String get virtHwLater => 'Applies at restart';

  @override
  String get virtHwLess => 'Less';

  @override
  String get virtHwLinkDown => 'Disconnected';

  @override
  String get virtHwLinkNote =>
      'Off, the guest sees its cable pulled; no restart needed';

  @override
  String get virtHwLinkUp => 'Connected';

  @override
  String get virtHwMac => 'MAC address';

  @override
  String get virtHwModel => 'Model';

  @override
  String get virtHwMore => 'More';

  @override
  String get virtHwMountFromPool =>
      'Mount points are allocated straight from a storage';

  @override
  String get virtHwMountPoint => 'Mount point';

  @override
  String get virtHwMoveDown => 'Move down';

  @override
  String get virtHwMoveUp => 'Move up';

  @override
  String get virtHwNewDisk => 'New disk';

  @override
  String get virtHwNewMount => 'New mount point';

  @override
  String get virtHwNewNic => 'New network interface';

  @override
  String get virtHwNicHotplug => 'virtio NICs are hot-pluggable';

  @override
  String get virtHwNics => 'Network interfaces';

  @override
  String get virtHwNoMedia => 'No media';

  @override
  String get virtHwNoNetworks => 'No networks or bridges here';

  @override
  String get virtHwNoStorage => 'No storage here takes disks';

  @override
  String get virtHwOnline => 'Online vCPUs';

  @override
  String get virtHwPendingBanner =>
      'Some hardware changes take effect at restart';

  @override
  String get virtHwPickNet => 'Pick a network';

  @override
  String get virtHwPickPool => 'Pick a storage and a size';

  @override
  String get virtHwProcessor => 'Processor';

  @override
  String get virtHwRemove => 'Remove';

  @override
  String get virtHwRemoveCdrom => 'Remove CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Remove $disk from $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Remove $nic from $guest?';
  }

  @override
  String get virtHwResources => 'Resources';

  @override
  String get virtHwRestartNow => 'Restart now';

  @override
  String get virtHwRevert => 'Revert';

  @override
  String get virtHwRevertAll => 'Revert all';

  @override
  String get virtSetRenameStopped =>
      'Shut the guest down to rename it: libvirt renames only a guest that is not running.';

  @override
  String virtSetIssueDescription(int max) {
    return 'At most $max bytes (UTF-8), and no control characters.';
  }

  @override
  String get virtSetManualStart => 'Started by hand';

  @override
  String get virtSetProtection => 'Protection';

  @override
  String get virtSetProtectionNote =>
      'Blocks deleting the guest and changing its disks';

  @override
  String get virtSetIrreversible => 'Cannot be undone';

  @override
  String get virtSetDeleteStopFirst => 'Shut it down before deleting it.';

  @override
  String get virtSetDeleteProtected =>
      'Protection is on: turn it off under General first.';

  @override
  String get virtSetDeleteAgain => 'Press again to confirm';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Delete $name';
  }

  @override
  String get virtSetDeleteVm => 'Delete virtual machine';

  @override
  String get virtSetDeleteLxc => 'Delete container';

  @override
  String get virtHwSockets => 'Sockets';

  @override
  String get virtHwSource => 'Source';

  @override
  String get virtHwSwap => 'Swap';

  @override
  String get virtHwTopology => 'Sockets × cores';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets sockets × $cores cores × $threads threads';
  }

  @override
  String virtHwTotal(String size) {
    return '$size total';
  }

  @override
  String get virtHwVolumeKept =>
      'Removed, but the running guest still uses the disk, so its volume was kept. It is detached at the next start.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped =>
      'The bus changes only while the guest is stopped.';

  @override
  String get virtHwMacGenerate => 'Generate';

  @override
  String get virtHwIssueMac =>
      'Must be a unicast MAC address, such as 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Stop the guest first';

  @override
  String get virtHwIssueStorageMissing => 'Pick a storage for it first';

  @override
  String get virtHwIssueDevice => 'Pick a device first';

  @override
  String get virtHwDevices => 'CD-ROM and passthrough';

  @override
  String get virtHwDevicesEmpty => 'USB and PCI passthrough, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Add device';

  @override
  String get virtHwNewDevice => 'New device';

  @override
  String get virtHwUsbHotplug => 'USB passthrough is hot-pluggable.';

  @override
  String get virtHwPci => 'PCI passthrough';

  @override
  String get virtHwIommuOffTitle => 'The host has no IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Turn on VT-d or AMD-Vi in the host\'s BIOS and IOMMU in its kernel first. Until then, a guest given a PCI device won\'t start.';

  @override
  String get virtHwPciTitle => 'Needs IOMMU on the host';

  @override
  String get virtHwPciBody =>
      'Once passed through, the host can\'t use the device, and the guest can\'t migrate while running.';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU group $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count devices share its IOMMU group and are passed through together';
  }

  @override
  String get virtHwNoHostDevices => 'No devices to pass through on this host';

  @override
  String get virtHwMappingsOnly =>
      'Only resource mappings can be used here: PVE lets only root@pam, signed in with its password, pass a raw device through. Create mappings under Datacenter → Resource Mappings.';

  @override
  String get virtHwTpmNote => 'Windows 11 needs TPM 2.0.';

  @override
  String get virtHwDisplay => 'Display';

  @override
  String get virtHwProtocol => 'Protocol';

  @override
  String get virtHwListen => 'Listen';

  @override
  String get virtHwGpu => 'Video card';

  @override
  String get virtHwListenAllTitle => 'The console is open to the network';

  @override
  String get virtHwListenAllBody =>
      'Listening on all addresses lets anyone who can reach the host connect to the console. Keep 127.0.0.1 and connect through an SSH tunnel.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · Secure Boot capable, needed by Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · older systems and MBR disks';

  @override
  String get virtHwSecureBootNote =>
      'Boots only signed kernels and boot loaders';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Don\'t switch the firmware of an installed system';

  @override
  String get virtHwFirmwareWarnBody =>
      'Switching between UEFI and BIOS leaves an installed system unable to boot.';

  @override
  String get virtHwFirmwareStopped =>
      'The firmware changes only while the guest is stopped.';

  @override
  String get virtHwSecureBootVars =>
      'Turning Secure Boot on or off makes the EFI variables anew; boot entries saved in them are lost.';

  @override
  String get virtHwEfiStorage => 'Where the EFI variables go';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Switch $guest to $firmware?';
  }

  @override
  String get virtCloneName => 'New name';

  @override
  String get virtCloneFull => 'Full clone';

  @override
  String get virtCloneCopyDisks => 'Copy disk contents';

  @override
  String get virtCloneLinkedNote =>
      'Off: a linked clone, which depends on the template\'s disks';

  @override
  String get virtCloneFullOnly =>
      'Only a template can be cloned as a linked clone';

  @override
  String get virtCloneEmptyNote => 'Off: new empty disks of the same size';

  @override
  String get virtCloneStopFirst => 'Shut it down before cloning.';

  @override
  String get virtCloneFullShort => 'Full';

  @override
  String get virtCloneLinkedShort => 'Linked';

  @override
  String get virtCloneEmptyShort => 'Empty disks';

  @override
  String get virtCloning => 'Cloning…';

  @override
  String virtCloned(String name) {
    return 'Cloned as $name';
  }

  @override
  String get virtBackupPlan => 'Plan';

  @override
  String get virtBackupPlanWhere => 'Datacenter → Backup';

  @override
  String get virtBackupNoPlanShort => 'No plan';

  @override
  String get virtBackupNoPlan => 'No scheduled backup job takes this guest.';

  @override
  String get virtBackupKeep => 'Keep';

  @override
  String get virtBackupJobDisabled => 'This job is disabled.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backups',
      one: '1 backup',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count snapshots',
      one: '1 snapshot',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage => 'No storage on this node holds backups.';

  @override
  String get virtBackupLiveTip => 'Running: snapshot mode, no downtime';

  @override
  String get virtBackupStoppedTip => 'Stopped: backed up as it is';

  @override
  String get virtBackupNow => 'Back up now';

  @override
  String get virtBackupNotes => 'Notes';

  @override
  String get virtBackupProtected =>
      'Protected: it cannot be deleted until protection is removed in PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Verification: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Restoring overwrites the current disks';

  @override
  String get virtBackupStopFirst => 'Shut it down before restoring.';

  @override
  String get virtBackupRestoreAgain =>
      'The guest\'s disks and configuration are replaced by the backup\'s.';

  @override
  String get virtBackupDeleteConfirm => 'Delete backup';

  @override
  String get virtBackupRestoreNew => 'Restore as new';

  @override
  String get virtBackupRestoreConfirm => 'Restore over it';

  @override
  String get virtBackupDone => 'Backup finished';

  @override
  String get virtBackupDeleted => 'Backup deleted';

  @override
  String virtBackupRestored(String time) {
    return 'Restored from $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account lacks $privilege on $path. Grant it, on the PVE host:\n$command';
  }

  @override
  String get virtCanDelete => 'Can be deleted';

  @override
  String get virtInUse => 'In use';

  @override
  String get virtOps => 'Operations';

  @override
  String get virtPool => 'Storage pool';

  @override
  String get virtPoolNew => 'New storage pool';

  @override
  String get virtStorageAdd => 'Add storage';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% used';
  }

  @override
  String get virtPoolInUse =>
      'A guest uses a volume here, so the pool cannot be stopped or removed.';

  @override
  String get virtPoolDelete => 'Delete pool';

  @override
  String get virtStorageRemove => 'Remove storage';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Remove the pool $name? Its definition goes; its volumes stay where they are.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Remove the storage $name from PVE\'s configuration? What is on it stays.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Its $count volumes are kept on disk.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Also delete its directory (only when empty)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Stop the pool $name? Its volumes cannot be listed or created until it starts again.';
  }

  @override
  String get virtStorageClusterWide =>
      'This applies to every node of the cluster that has this storage.';

  @override
  String get virtStorageDisable => 'Disable';

  @override
  String get virtStorageEnable => 'Enable';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Disable the storage $name? Guests with disks on it cannot start until it is enabled again.';
  }

  @override
  String get virtPoolLogicalNote =>
      'An existing volume group is used as it is; nothing is formatted.';

  @override
  String get virtPoolMountPoint => 'Mount point';

  @override
  String get virtPoolSourceNfs => 'Source (host:/path)';

  @override
  String get virtPoolSourceVg => 'Volume group';

  @override
  String get virtPoolSourceThin => 'Volume group / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS pool';

  @override
  String get virtPoolTypeVg => 'LVM volume group';

  @override
  String get virtResNameEmpty => 'Enter a name';

  @override
  String get virtResNotFound => 'It is no longer on this host';

  @override
  String get virtResUnsupported => 'This host does not do that';

  @override
  String get virtResNameInvalid =>
      'Not a name this host takes (letters, digits, . _ -)';

  @override
  String get virtResSourceInvalid => 'Not a path or source the host takes';

  @override
  String get virtResTargetInvalid => 'An absolute path';

  @override
  String get virtResCidrInvalid =>
      'An address with its prefix, e.g. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Two addresses in the network, in order, without the host\'s own';

  @override
  String get virtResSubnetTaken => 'Another network here is on this subnet';

  @override
  String get virtResBridgeInvalid => 'Not an interface name';

  @override
  String get virtResFormat => 'Not a format this pool holds';

  @override
  String get virtVolNew => 'New volume';

  @override
  String virtVolCount(int count) {
    return '$count volumes';
  }

  @override
  String get virtVolNone => 'This pool has no volumes yet.';

  @override
  String get virtVolEmptyAttach =>
      'A new volume can be attached to any VM later';

  @override
  String get virtVolEmptyUpload => 'An ISO can also be uploaded directly';

  @override
  String get virtVolPveName =>
      'PVE names a volume for its VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Used by';

  @override
  String get virtVolAllocated => 'Allocated';

  @override
  String get virtVolGrowFromGuest =>
      'A guest uses it: grow it from that guest\'s Hardware view';

  @override
  String get virtVolInUse => 'A guest uses this volume';

  @override
  String virtVolBackingOf(String names) {
    return 'Backing file of $names';
  }

  @override
  String get virtVolIsBase =>
      'Other volumes are made on this one; deleting it would break them';

  @override
  String get virtVolAttach => 'Attach to VM';

  @override
  String get virtVolAttachNote =>
      'Attached as a new disk, on the bus its first disk is on';

  @override
  String virtVolAttached(String name) {
    return 'Attached to $name';
  }

  @override
  String get virtVolInsert => 'Insert into CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Inserted into $name\'s CD-ROM drive';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name has no CD-ROM drive';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Delete the volume $name from $pool? What is in it is gone for good.';
  }

  @override
  String get virtUploadIso => 'Upload ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Upload to $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name uploaded';
  }

  @override
  String get virtNetConfig => 'Configuration';

  @override
  String get virtNetConfigFile => 'Configuration file';

  @override
  String get virtNetInternal => 'Internal';

  @override
  String get virtNetBridgePorts => 'Bridge ports';

  @override
  String get virtNetHostBridge => 'Host bridge';

  @override
  String get virtNetPortsHint => 'eno2; empty for an internal bridge';

  @override
  String get virtNetDhcpRange => 'DHCP range';

  @override
  String get virtNetDhcpTip => 'dnsmasq gives guests their addresses';

  @override
  String get virtNetVlanTip => 'Guests\' NICs may carry a VLAN tag';

  @override
  String get virtNetNatTip =>
      'Through the host: guests reach out, nothing reaches in';

  @override
  String get virtNetRoutedTip =>
      'Routed by the host without NAT: the LAN needs a route back';

  @override
  String get virtNetIsolatedTip =>
      'Only the guests and the host reach each other';

  @override
  String get virtNetBridgedTip =>
      'Guests join a bridge of the host\'s, on its physical network';

  @override
  String get virtNetNew => 'New network';

  @override
  String get virtNetNewBridge => 'New Linux bridge';

  @override
  String get virtNetVirtual => 'Virtual network';

  @override
  String get virtNetDelete => 'Delete network';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Delete the network $name? It is stopped and its definition removed.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Remove the bridge $name from $node? It leaves the pending configuration now, and the host once that is applied.';
  }

  @override
  String virtNetInUse(int count) {
    return 'Guests on it: $count. It cannot be deleted.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Stop $name? The $count guests on it lose their network until it starts again.';
  }

  @override
  String get virtNetInactivePve =>
      'Not active: a new bridge waits in the pending configuration until it is applied.';

  @override
  String get virtNetPveApplyNote =>
      'Saved as a pending change: it takes effect when the configuration is applied (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Saved as pending: apply the configuration for it to take effect';

  @override
  String virtNetPendingTitle(String node) {
    return 'Pending network changes on $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE keeps network changes in interfaces.new until they are applied.';

  @override
  String get virtNetPendingShow => 'Show changes';

  @override
  String get virtNetApply => 'Apply configuration';

  @override
  String virtNetApplyAsk(String node) {
    return 'Apply the pending network configuration on $node? PVE reloads the host\'s network (ifreload -a): a mistake in it can cut the host off.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Drop the pending network configuration on $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Managing storage needs Datastore.Allocate on /storage (adding, disabling, removing), Datastore.AllocateSpace (volumes) and Datastore.AllocateTemplate (uploads); Linux bridges and applying the network configuration need Sys.Modify on the node.';

  @override
  String get virtCreateUnnamed => 'Unnamed';

  @override
  String get virtCreateNotChosen => 'Not chosen';

  @override
  String get virtCreateKindVmSub => 'qm · a full KVM virtual machine';

  @override
  String get virtCreateKindLxcSub => 'pct · shares the host\'s kernel, lighter';

  @override
  String get virtCloudImage => 'Cloud image';

  @override
  String get virtCloudImageTip =>
      'A disk with a system on it: copied, grown to the size under Storage, and set up by cloud-init at its first boot. The image itself is left as it is.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'No cloud images here: put a qcow2 or raw image in a pool (upload it in Storage), one no guest uses.';

  @override
  String get virtNoCloudImagesPve =>
      'No cloud images here: upload a qcow2, raw or vmdk image to a storage with the Import content type (PVE 8.2+).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 needs UEFI and TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Choose UEFI and turn the TPM on above.';

  @override
  String get virtCreateWindowsNoTpm =>
      'This host has no software TPM (swtpm): install it to give the guest one.';

  @override
  String virtCreateImageSize(String size) {
    return 'The image is $size: the disk must be at least that big.';
  }

  @override
  String get virtCreateImageMissing => 'Choose a cloud image.';

  @override
  String get virtCreateIncomplete => 'Complete the parts marked orange first.';

  @override
  String virtCreateOn(String host) {
    return 'Created on $host';
  }

  @override
  String get virtCiTip =>
      'An account with sudo, logged in to with its password, an SSH key, or both.';

  @override
  String get virtCiUserInvalid =>
      'Lowercase letters, digits, _ and -, starting with a letter or _';

  @override
  String get virtCiCredentialsMissing => 'Set a password or an SSH key.';

  @override
  String get virtCiHostnamePve => 'The hostname is the VM\'s name.';

  @override
  String get virtCiStatic => 'Static';

  @override
  String get virtCiAddressInvalid =>
      'An IPv4 address with its prefix, like 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'An IPv4 address, like 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Empty: from DHCP';

  @override
  String get virtCiDnsInvalid => 'IP addresses, separated by spaces or commas';

  @override
  String get virtCiSearch => 'Search domain';

  @override
  String get virtCiSeedNote =>
      'Written to a small ISO next to the disk, attached as a CD-ROM and deleted with the VM. Only the password\'s hash is stored.';

  @override
  String get virtCiNoToolTitle =>
      'No tool on the host to make the cloud-init data';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Install one of $tools on the host. Without cloud-init the image starts with no account to log in with.';
  }

  @override
  String get virtHwCloudInitNote =>
      'What cloud-init reads at the first boot. Not install media: nothing to insert here.';

  @override
  String get virtHwCdromLater =>
      'While it runs, the drive is added at its next start (SATA and IDE take none live).';

  @override
  String virtCreateDiskKept(String size) {
    return 'The disk was kept at $size, the image\'s own size, which is more than was asked for: a disk is never cut below the system on it.';
  }

  @override
  String get virtCiEditTip =>
      'What cloud-init sets up in this VM: an account with sudo, how to log in to it, the hostname and the address.';

  @override
  String get virtCiForeignTitle => 'This seed holds more than this app writes';

  @override
  String get virtCiForeignBody =>
      'Settings made elsewhere (packages, commands, other accounts) are not shown here. Saving replaces the seed with what is shown.';

  @override
  String get virtCiPasswordKept => 'Set. Leave empty to keep it';

  @override
  String get virtCiRemovePassword => 'Remove the password';

  @override
  String get virtCiRemovePasswordNote => 'Log in with an SSH key only';

  @override
  String get virtCiKeysAdded =>
      'Keys are added to the account. A key taken out here stays in the system until it is removed there, and a new user name makes a new account beside the old one.';

  @override
  String get virtCiEffectTitle => 'Takes effect at the next boot';

  @override
  String get virtCiEffectLibvirt =>
      'Saving writes a new seed with a new instance ID.';

  @override
  String get virtCiEffectPve =>
      'PVE writes its cloud-init drive at once, with an instance ID derived from these settings, so any change here makes a new one.';

  @override
  String get virtCiNewInstance =>
      'At the next boot cloud-init treats the system as a new instance: it sets the hostname again, makes the account if it is missing, sets its password, adds the keys and writes the network configuration again. It also makes new SSH host keys, so SSH clients warn that the host key changed. Nothing changes before that boot.';

  @override
  String get virtCiSaved => 'Saved. It takes effect at the next boot.';

  @override
  String get virtSnapshotExternal => 'Disk-only while running';

  @override
  String get virtSnapshotExternalTip =>
      'The guest keeps running. Each disk gets a qcow2 overlay in the chosen pool; the guest stays on a chain.';

  @override
  String get virtSnapshotFormInternal => 'Internal (in the image)';

  @override
  String get virtSnapshotOverlayPool => 'Overlay pool';

  @override
  String get virtSnapshotOverlayBeside => 'Beside each disk';

  @override
  String get virtSnapshotExternalNoMemory =>
      'An external snapshot never holds the memory: the guest is not stopped.';

  @override
  String get virtSnapshotChain => 'Disk chain';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count layers';
  }

  @override
  String get virtSnapshotChainFile => 'File';

  @override
  String get virtSnapshotChainActive => 'In use now';

  @override
  String get virtSnapshotChainBase => 'Base image';

  @override
  String get virtSnapshotNoSupport =>
      'The guest\'s storage does not support snapshots, so none can be taken.';

  @override
  String get virtSnapshotRevertChain =>
      'Reverting on a chain merges the running overlay into the image and leaves every later snapshot unusable. Only the newest snapshot can be reverted to.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Refused while a later snapshot sits on this one.';

  @override
  String get virtSnapshotDiff => 'Differences from now';

  @override
  String get virtSnapshotDiffNone =>
      'The configuration is unchanged since this snapshot.';

  @override
  String get virtSnapshotDiffShow => 'Compare with now';

  @override
  String get virtSnapshotDiffGroupCpu => 'Processor';

  @override
  String get virtSnapshotDiffGroupMemory => 'Memory';

  @override
  String get virtSnapshotDiffGroupDisks => 'Disks';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfaces';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Boot';

  @override
  String get virtSnapshotDiffGroupOther => 'Other';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'removed';

  @override
  String get virtSnapshotDiffAdded => 'added';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'What changes if you revert to $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'The host could not say what differs: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'The guest is already on $count layers; this snapshot adds one more.';
  }

  @override
  String get virtToTemplate => 'Make a template';

  @override
  String get virtToTemplateNote =>
      'A template cannot be started and cannot be turned back into a guest. Its disks become base images, which is what a linked clone shares.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Turn $name into a template?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'This cannot be undone: a template cannot be turned back into a guest.';

  @override
  String get virtToTemplateStopped => 'Shut it down first.';

  @override
  String get virtToTemplateSnapshots =>
      'A guest with snapshots cannot become a template.';

  @override
  String virtTemplateCreated(String name) {
    return '$name is a template now';
  }

  @override
  String get virtTemplateTip => 'A template only runs once it is cloned.';

  @override
  String get virtCloneStorageSame => 'Same as the source';

  @override
  String get virtCloneNodeSame => 'Same as the source';

  @override
  String get virtCloneStorageContent => 'This storage does not hold VM images.';

  @override
  String get virtCloneStorageShared =>
      'Copying to another node needs a shared storage.';

  @override
  String get virtCloneNodeUnknown => 'This host has no such node.';

  @override
  String get virtCloneLinkedTarget =>
      'A linked clone shares the template\'s disks, so it cannot name a storage or a node.';

  @override
  String get virtBackupJobs => 'Backup jobs';

  @override
  String get virtBackupJobsNone =>
      'No scheduled backup job. Add one to back guests up on a schedule.';

  @override
  String get virtBackupJobNew => 'New job';

  @override
  String get virtBackupJobRun => 'Run now';

  @override
  String get virtBackupJobRunAsk => 'Start this backup job now?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Delete the backup job $id? The backups it made stay.';
  }

  @override
  String get virtBackupJobSaved => 'Job saved';

  @override
  String get virtBackupJobDeleted => 'Job deleted';

  @override
  String get virtBackupJobStarted => 'Backup job started';

  @override
  String get virtBackupSchedule => 'Schedule';

  @override
  String get virtBackupScheduleHelp =>
      'A subset of systemd calendar events: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'Not a schedule the host takes.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Next runs: $times';
  }

  @override
  String get virtBackupSelection => 'Guests';

  @override
  String get virtBackupSelectionAll => 'All guests';

  @override
  String get virtBackupSelectionList => 'Selected guests';

  @override
  String get virtBackupSelectionNone => 'Pick at least one guest.';

  @override
  String get virtBackupMail => 'Notification';

  @override
  String get virtBackupNotesTemplate => 'Backup notes';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'The notes are added to each backup the job makes. These are replaced by their values: $vars.';
  }

  @override
  String get virtBackupPrune => 'Retention';

  @override
  String get virtBackupPruneTip =>
      'PVE\'s retention options, e.g. keep-last=7,keep-daily=4. Empty: the storage\'s or the node\'s own.';

  @override
  String get virtBackupJobNode => 'Node';

  @override
  String get virtBackupJobNodeAny => 'Every node';

  @override
  String get virtBackupEnabled => 'Enabled';

  @override
  String get virtBackupOptions => 'Options';

  @override
  String get virtBackupProtect => 'Protect';

  @override
  String get virtBackupProtectTip =>
      'A protected backup is kept from pruning and cannot be deleted until protection is removed.';

  @override
  String get virtBackupEditNotes => 'Notes';

  @override
  String get virtBackupSaveNotes => 'Save';

  @override
  String get virtBackupEdited => 'Backup updated';

  @override
  String get virtBackupRestoreStorage => 'Restore to storage';

  @override
  String get virtBackupRestoreStorageSame => 'As in the backup';

  @override
  String get virtCloneStorageMissing =>
      'No storage on this node holds VM images.';

  @override
  String get virtBackupCompress => 'Compression';

  @override
  String get virtBackupUnprotect => 'Unprotect';

  @override
  String get virtBackupModeStops =>
      'suspend and stop interrupt a running guest while it is copied.';

  @override
  String get virtBackupScheduleValidate => 'Check with the host';

  @override
  String virtBackupSelected(int count) {
    return '$count selected';
  }

  @override
  String get virtBackupExcludeTip =>
      'Every guest on the node is taken. Turn one off to leave it out.';

  @override
  String virtNetEditAsk(int count) {
    return 'The running network keeps what it has until it is restarted. Restarting cuts off the $count guests on it.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'The running network keeps what it has until it is restarted.';

  @override
  String get virtNetEditRestart => 'Restart it to apply now';

  @override
  String get virtNetEditRestartNote =>
      'The guests on it lose their network while it restarts.';

  @override
  String get virtNetEditPending =>
      'The definition has a change the running network is not on yet.';

  @override
  String get virtNetRestart => 'Restart';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Restart $name? The $count guests on it lose their network until it is back.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Restart $name? Nothing is on it.';
  }

  @override
  String get virtNetHosts => 'Static addresses';

  @override
  String get virtNetHostAdd => 'Add an address';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Address';

  @override
  String get virtNetHostName => 'Name (optional)';

  @override
  String get virtNetHostEmpty =>
      'No address is handed to a MAC of its own: every guest gets one from the DHCP range.';

  @override
  String get virtNetHostOthers =>
      'Every other guest gets one from the DHCP range.';

  @override
  String get virtNetHostInvalid =>
      'A MAC, an address or a name the host would refuse, or the same MAC twice.';

  @override
  String get virtNetManagementIface =>
      'This interface carries the host\'s own address. Editing or applying it would cut the host off.';

  @override
  String get virtNetManagementTip =>
      'It carries the host\'s management traffic, or sits under an interface that does: the app does not edit it.';

  @override
  String get virtNetPhysicalTip =>
      'A physical interface is the host\'s own: the app edits bridges only.';

  @override
  String get virtNetVlanAware => 'VLAN aware';

  @override
  String get virtCiExpire => 'The password expires';

  @override
  String get virtCiExpireNote =>
      'The first login with it has to set a new one. libvirt only: PVE writes \"expire: false\" and has no option for it.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Several, separated by a space; resolv.conf keeps the first few.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NICs in the seed\'s network config; the form edits the first.';
  }

  @override
  String get virtUsbByVendor => 'By vendor and product';

  @override
  String get virtUsbByAddress => 'By address';

  @override
  String get virtUsbAddressTip =>
      'The device follows this address: whatever is plugged there is given to the guest. libvirt names a USB hostdev by bus and device number.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · port $port';
  }

  @override
  String get virtSbUnsupported =>
      'The host\'s firmware descriptors have no Secure Boot firmware with enrolled keys, so a domain with it cannot start.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Only signed kernels and bootloaders are booted.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · device $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Discard the pending changes';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name is put back on what it is running: the definition is written again from the running one, and the next start gets exactly what this one has. Its NVRAM file and firmware stay as they are.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Drop every change waiting for $name\'s next start?';
  }

  @override
  String get virtBackupPlanNew => 'New plan';

  @override
  String get virtBackupPlanNewTip =>
      'A schedule that backs up this guest alone.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Also backs up $count other guests',
      one: 'Also backs up 1 other guest',
      zero: 'No other guest',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Reduce motion';

  @override
  String get copyLink => 'Copy link';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func needs HTTPS to this Monitor, or plain HTTP allowed on both the Monitor and this app.';
  }

  @override
  String get monitorAccess => 'Access';

  @override
  String get monitorChangePassword => 'Change password';

  @override
  String get monitorNewPassword => 'New password';

  @override
  String get monitorCurrentPassword => 'Your current password';

  @override
  String get monitorPasswordTooShort => 'At least 8 characters';

  @override
  String get monitorPasswordMismatch => 'The passwords do not match';

  @override
  String get monitorErrReauth => 'Your password was wrong.';

  @override
  String get monitorPasswordNotSaved =>
      'The password was changed on the Monitor, but the app could not save it. Update this server\'s Monitor password in its settings.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'Firewall management supports Linux servers with ufw or firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Reading the firewall\'s rules needs root. Enter the sudo password to continue.';

  @override
  String get firewallIncoming => 'Incoming';

  @override
  String get firewallOutgoing => 'Outgoing';

  @override
  String get firewallRouted => 'Routed';

  @override
  String get firewallDefaultPolicy => 'Default policy';

  @override
  String get firewallLogging => 'Logging';

  @override
  String get firewallRules => 'Rules';

  @override
  String get firewallRule => 'Rule';

  @override
  String get firewallAddRule => 'Add rule';

  @override
  String get firewallAnywhere => 'Anywhere';

  @override
  String firewallFromFmt(String source) {
    return 'from $source';
  }

  @override
  String get firewallFrom => 'From';

  @override
  String get firewallTo => 'To';

  @override
  String get firewallProtocol => 'Protocol';

  @override
  String get firewallInterface => 'Interface';

  @override
  String get firewallComment => 'Comment';

  @override
  String get firewallAppProfile => 'App profile';

  @override
  String get firewallPrepend => 'Put before all other rules';

  @override
  String get firewallIpv6Off =>
      'IPv6 is off (IPV6=no): v6 rules are not loaded.';

  @override
  String get firewallReload => 'Reload';

  @override
  String get firewallNothingMatched =>
      'Enter a port, an app profile, an address or an interface.';

  @override
  String get firewallInvalidPort =>
      'Invalid port. Use 22, 80,443 or 6000:6010.';

  @override
  String get firewallTooManyPorts => 'At most 15 ports; a range counts as two.';

  @override
  String get firewallPortsNeedProtocol =>
      'A port list or range needs tcp or udp.';

  @override
  String get firewallInvalidAddress =>
      'Invalid address. Use an IP address or a network such as 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'From and To must both be IPv4 or both be IPv6.';

  @override
  String get firewallInvalidInterface => 'Invalid interface name.';

  @override
  String get firewallInvalidComment =>
      'The comment cannot contain \' or line breaks.';

  @override
  String get firewallInvalidProtocol => 'Unsupported protocol.';

  @override
  String get firewallInterfaceIn => 'Incoming interface';

  @override
  String get firewallInterfaceOut => 'Outgoing interface';

  @override
  String get firewallSourcePort => 'Source port';

  @override
  String get firewallMoreOptions => 'More options';

  @override
  String get firewallNoneInstalled =>
      'Neither ufw nor firewalld is installed on this server. Install one with the system\'s package manager, for example `apt install ufw` or `dnf install firewalld`.';

  @override
  String get firewallKeepAccess => 'Keep this app\'s ports open first';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: new connections from this app will be refused. The connection in use stays up until it drops.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: new connections from this app may be refused. It depends on the address or interface they arrive by, which this app cannot tell.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: connections will be rate-limited. An address that opens 6 or more within 30 seconds is refused, and this app may reconnect that often.';
  }

  @override
  String get firewallConflict =>
      'Both ufw and firewalld are on. Each writes the kernel\'s rules, and whichever loaded last decides what gets through.';

  @override
  String get firewallDefaultZone => 'Default zone';

  @override
  String get firewallZone => 'Zone';

  @override
  String get firewallTarget => 'Target';

  @override
  String get firewallMasquerade => 'Masquerade';

  @override
  String get firewallServices => 'Services';

  @override
  String get firewallPorts => 'Ports';

  @override
  String get firewallSources => 'Sources';

  @override
  String get firewallInterfaces => 'Interfaces';

  @override
  String get firewallRichRules => 'Rich rules';

  @override
  String get firewallForwardPorts => 'Forwarded ports';

  @override
  String get firewallRuntimeOnly => 'runtime only';

  @override
  String get firewallPermanentOnly => 'permanent only';

  @override
  String get firewallThisConnection => 'this connection';

  @override
  String get firewallDefaultTag => 'default';

  @override
  String get firewallDrift =>
      'What is in force differs from what is saved. A reload or a reboot replaces it with the saved configuration.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'After a reload or a reboot, $access will be refused: the saved configuration does not let it in.';
  }

  @override
  String get firewallSaveRuntime => 'Save as permanent';

  @override
  String get firewallReloadLoses =>
      'Changes not saved as permanent will be lost.';

  @override
  String get firewallPanic => 'Panic mode is on: every packet is dropped.';

  @override
  String get firewallPanicOff => 'Turn off panic mode';

  @override
  String get firewallStoppedNote =>
      'firewalld is stopped. Changes are saved, and take effect when it starts.';

  @override
  String get firewallInvalidSource =>
      'Invalid source. Use an address, a network such as 192.168.1.0/24, ipset:NAME or a MAC address.';

  @override
  String get firewallInvalidRichRule =>
      'A rich rule starts with \"rule\" and fits on one line.';

  @override
  String get firewallInvalidForwardPort =>
      'Use port=80:proto=tcp:toport=8080, with toport, toaddr or both.';

  @override
  String get virtCreateVmidInvalid => 'A VMID from 100 to 999999999.';

  @override
  String get virtCreateNodeOffline => 'That node is not online.';

  @override
  String get virtCreateMediaMissing =>
      'That install media is not on this host.';

  @override
  String get virtCreateNetworkMissing => 'A new guest cannot use that network.';

  @override
  String get virtCreateNotOffered =>
      'This host does not offer that for a new VM.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot needs UEFI.';

  @override
  String get virtGuestNotStopped => 'Shut it down first.';

  @override
  String get virtGuestIsTemplate => 'It is a template already.';

  @override
  String get virtCreateImageBigger =>
      'The image is bigger than the disk: make the disk at least as big.';

  @override
  String get virtBackupIssueStorage =>
      'That storage does not hold backups on this node.';

  @override
  String get virtBackupIssueOption => 'Not a mode or compression PVE takes.';

  @override
  String get virtBackupIssueNodeOffline => 'The job\'s node is not online.';

  @override
  String get programWaiting => 'Waiting for you';

  @override
  String get programWaitingPermission => 'Waiting for your approval';

  @override
  String get programWaitingQuestion => 'Waiting for your answer';

  @override
  String get programWaitingAuth => 'Waiting for you to sign in';

  @override
  String get programStatus => 'Program status';

  @override
  String get programIdle => 'Idle';

  @override
  String get programThisShell => 'This shell';

  @override
  String get programProgress => 'Progress';

  @override
  String get programCommandRunning => 'A command is running';

  @override
  String get programCommandSucceeded => 'The last command succeeded';

  @override
  String programCommandFailed(int code) {
    return 'The last command exited with $code';
  }

  @override
  String get programStatusAlerts => 'Notify when a program needs you';

  @override
  String get programStatusAlertsTip =>
      'For a terminal out of sight: a program waiting for you, finished or failed, as it reports itself (OSC 7501, OSC 9;4), or a command that ran for 30 seconds or more ending (OSC 133).';

  @override
  String get termLineHeight => 'Line height';

  @override
  String get termLineHeightTip =>
      'The space a terminal row takes, as a multiple of the font size, from 1.0 to 2.0. Like the font size, it changes how many rows fit.';

  @override
  String get termFontTip =>
      'Without a font file, the terminal uses the system\'s monospace font, then fonts with CJK and emoji glyphs for what it lacks.';

  @override
  String get termPalette => 'Palette';

  @override
  String get termPaletteLight => 'Light palette';

  @override
  String get termPaletteDark => 'Dark palette';

  @override
  String get termPaletteTip =>
      'Import Windows Terminal, iTerm2, or ServerBox JSON palettes. Theme packages (.fsbt) do not change terminal colors.';

  @override
  String get termPaletteApplyBoth => 'Apply to light & dark';

  @override
  String termPaletteShowAll(int count) {
    return 'Show all ($count)';
  }

  @override
  String get termPaletteCollapse => 'Show less';

  @override
  String get termPaletteDragHere => 'Drag here';

  @override
  String get termPaletteFileTooLarge => 'Palette file is too large.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Maximum number of imported palettes ($max) reached. Delete an existing custom palette first.';
  }

  @override
  String get termPaletteEmptyFile => 'The palette file is empty.';

  @override
  String get termPaletteBinaryUnsupported =>
      'This file is not UTF-8 text. Binary .itermcolors files are not supported; export as XML .itermcolors or JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Not a ServerBox terminal palette, Windows Terminal scheme, or iTerm2 color file.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Unsupported palette version ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'A ServerBox palette must have dark and light color maps.';

  @override
  String get termPaletteNoWtSchemes =>
      'No valid Windows Terminal schemes found in this file.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Missing or invalid color \"$key\".';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Unsupported iTerm2 color space \"$space\". Only sRGB and Calibrated are supported.';
  }

  @override
  String get termFollowAppBg => 'Follow app theme background';

  @override
  String get termFollowAppBgTip =>
      'Use the app theme\'s background color instead of the palette\'s when both use the same light or dark mode.';

  @override
  String get netSpeed => 'Net speed';

  @override
  String get inRange => 'in range';

  @override
  String threadsFmt(int count) {
    return '$count threads';
  }

  @override
  String get workspace => 'Workspace';

  @override
  String get workspaceTroubleshoot => 'Troubleshoot';

  @override
  String workspaceNotConnected(String server) {
    return '$server is not connected';
  }

  @override
  String get workspaceConnectHint =>
      'This server is set not to connect at launch.';

  @override
  String workspaceAllTabs(int count) {
    return 'All tabs ($count)';
  }

  @override
  String get workspaceAsleep => 'Not connected';

  @override
  String workspaceClosed(String what) {
    return 'Closed $what';
  }

  @override
  String get workspaceClosePane => 'Close pane';

  @override
  String get workspaceClosePaneHint => 'Closes every tab in it; can be undone';

  @override
  String get workspaceDropLeft => 'Left';

  @override
  String get workspaceDropRight => 'Right';

  @override
  String get workspaceDropTop => 'Top';

  @override
  String get workspaceDropBottom => 'Bottom';

  @override
  String get workspaceDropMerge => 'Join this pane';

  @override
  String get workspaceEmpty => 'Empty workspace';

  @override
  String get workspaceEmptyTemplate =>
      'An empty workspace has no layout to save';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'New workspace from “$template” on $server';
  }

  @override
  String get workspaceHidden => 'Hidden';

  @override
  String get workspaceMaximize => 'Maximize';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Pane $pane maximized, $hidden hidden';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, or double-click the tab bar';
  }

  @override
  String get workspaceNewEmpty => 'New empty workspace';

  @override
  String get workspaceNewPane => 'New pane';

  @override
  String get workspaceNewTab => 'New tab';

  @override
  String get workspaceNewTabFocused => 'New tab · in the focused pane';

  @override
  String get workspaceNoMatch => 'No matches';

  @override
  String get workspaceNothingToReopen => 'Nothing to reopen';

  @override
  String workspacePane(int index) {
    return 'Pane $index';
  }

  @override
  String get workspacePaneActions => 'Pane actions';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count panes',
      one: '1 pane',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Panes';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · two panes are shown; the tapped one gets focus';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Tabs of pane $index';
  }

  @override
  String workspacePickView(String server) {
    return 'New tab on $server · choose a view';
  }

  @override
  String get workspaceQuickOpen => 'Quick open';

  @override
  String get workspaceQuickOpenHead => 'Quick open · Enter opens the first';

  @override
  String get workspaceQuickOpenHint =>
      'Servers, views, tabs or workspaces, e.g. db docker';

  @override
  String get workspaceRestore => 'Restore';

  @override
  String get workspaceSaveTemplate => 'Save layout as template';

  @override
  String get workspaceSeamTip => 'Drag to resize, double-click to even out';

  @override
  String get workspaceSplitDown => 'Split down';

  @override
  String get workspaceSplitRight => 'Split right';

  @override
  String get workspaceSwitchTo => 'Switch to';

  @override
  String get workspaceSwitchWorkspace => 'Switch workspace';

  @override
  String workspaceSyncBar(int count) {
    return 'Sync input: typing goes to the $count terminals of this workspace';
  }

  @override
  String get workspaceSyncOff => 'Stop syncing input';

  @override
  String get workspaceSyncOn => 'Sync input to all terminals';

  @override
  String get workspaceSyncOnToast =>
      'Sync input on: typing in any terminal goes to every terminal of this workspace';

  @override
  String get workspaceSyncOffToast => 'Sync input off';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace layout';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Saved template “$name”';
  }

  @override
  String get workspaceTemplatesHead =>
      'Layout templates · new workspace on the focused pane\'s server';

  @override
  String get workspaceMoveTo => 'Move to workspace';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server moved to “$workspace”, still connected';
  }

  @override
  String get workspaceNew => 'New workspace';

  @override
  String get workspaceIntoFocused => 'Into the focused pane';

  @override
  String get keybindings => 'Keyboard shortcuts';

  @override
  String get kbSearchHint => 'Search commands, keys or scopes';

  @override
  String get kbOnlyModified => 'Only modified';

  @override
  String get kbResetAll => 'Reset all to default';

  @override
  String get kbResetAllAsk =>
      'Reset every shortcut on this platform to its default?';

  @override
  String get kbResetDone => 'Default shortcuts restored';

  @override
  String get kbResetOne => 'Reset to default';

  @override
  String get kbUnassigned => 'Not assigned';

  @override
  String get kbFixed => 'Fixed';

  @override
  String get kbModified => 'Modified';

  @override
  String get kbDefault => 'Default';

  @override
  String get kbFixedHint => 'These keys cannot be changed';

  @override
  String get kbNote =>
      'Workspace shortcuts work only in a workspace. Global shortcuts, such as opening Settings, work on every page. On other terminal pages, shortcuts for workspace, Settings, or server-tab actions are sent to the shell because those actions are unavailable there. Copy, paste, and select all are terminal controls, not configurable shortcuts.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Current: $keys · Scope: $scope';
  }

  @override
  String get kbPress => 'Press a key combination';

  @override
  String get kbRecordHint =>
      'Enter to confirm, Esc to cancel. If focus leaves, tap the box above and press again.';

  @override
  String kbConflict(String name, String scope) {
    return 'Conflicts with “$name” ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Confirming removes this combination from the conflicting command.';

  @override
  String get kbRemove => 'Remove shortcut';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” is now $keys';
  }

  @override
  String get kbScopeGlobal => 'Global';

  @override
  String get kbScopeSettings => 'Settings page';

  @override
  String get kbScopeServerTab => 'Server tab';

  @override
  String get kbWsSplitRight => 'Workspace: split right';

  @override
  String get kbWsSplitDown => 'Workspace: split down';

  @override
  String get kbWsFocusLeft => 'Workspace: focus the pane on the left';

  @override
  String get kbWsFocusRight => 'Workspace: focus the pane on the right';

  @override
  String get kbWsFocusUp => 'Workspace: focus the pane above';

  @override
  String get kbWsFocusDown => 'Workspace: focus the pane below';

  @override
  String get kbWsNewTab => 'Workspace: new tab';

  @override
  String get kbWsCloseTab => 'Workspace: close tab';

  @override
  String get kbWsNextTab => 'Workspace: next tab';

  @override
  String get kbWsPrevTab => 'Workspace: previous tab';

  @override
  String get kbWsTabs => 'Workspace: tabs of the focused pane';

  @override
  String get kbWsReopenTab => 'Workspace: reopen closed tab';

  @override
  String get kbWsMaximize => 'Workspace: maximize or restore pane';

  @override
  String get kbWsSync => 'Workspace: sync input to all terminals';

  @override
  String get kbWsQuickOpen => 'Workspace: quick open';

  @override
  String get kbWsSwitcher => 'Workspace: switch workspace';

  @override
  String get kbHomeTab => 'Home: go to tab 1–9';

  @override
  String get kbAppSettings => 'Open settings';

  @override
  String get kbSettingsSearch => 'Settings: search';

  @override
  String get kbServerPrev => 'Servers: previous server';

  @override
  String get kbServerNext => 'Servers: next server';

  @override
  String get kbServerList => 'Servers: server list';

  @override
  String get kbServerClose => 'Servers: close details';

  @override
  String get storageTitle => 'Storage';

  @override
  String get storageLinuxOnly =>
      'Storage management currently supports Linux servers.';

  @override
  String get storageDisks => 'Disks';

  @override
  String get storageRaid => 'RAID';

  @override
  String get storagePools => 'ZFS pools';

  @override
  String get storageNoFilesystem => 'No filesystem';

  @override
  String storageUsage(Object total, Object used) {
    return '$used of $total';
  }

  @override
  String storageFree(Object size) {
    return '$size free';
  }

  @override
  String get storageBusyMounted => 'In use';

  @override
  String get storageBusySwap => 'Swap';

  @override
  String get storageBusyRaid => 'In an array';

  @override
  String get storageBusyPool => 'In a pool';

  @override
  String get storageBusyVolume => 'Holds a volume';

  @override
  String get storageBusyReadOnly => 'Read only';

  @override
  String get storageBusySystem => 'System partition';

  @override
  String get storageSystemMount =>
      'The system uses this mount; it stays mounted.';

  @override
  String get storageNotMounted => 'Nothing is mounted there any more.';

  @override
  String get storageMount => 'Mount';

  @override
  String get storageUnmount => 'Unmount';

  @override
  String get storageFormat => 'Format';

  @override
  String get storageInitialize => 'Initialize';

  @override
  String get storageSmartTest => 'SMART test';

  @override
  String get storageFilesystem => 'Filesystem';

  @override
  String get storageLabel => 'Label';

  @override
  String get storageMountpoint => 'Mount point';

  @override
  String get storageMountPersist => 'Mount again at every start (/etc/fstab)';

  @override
  String get storageMountOwn => 'Let ServerBox write here (for backups)';

  @override
  String get storageName => 'Name';

  @override
  String get storageLevel => 'Level';

  @override
  String get storageLayout => 'Layout';

  @override
  String storagePickDevices(Object count) {
    return 'Pick at least $count devices. What they hold is lost.';
  }

  @override
  String get storageCreateRaid => 'Create array';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Builds /dev/$name (RAID $level) from $devices. Everything on them is lost.';
  }

  @override
  String get storageCreatePool => 'Create pool';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Builds pool $name ($layout) from $devices. Everything on them is lost.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Makes a new filesystem on $device. Everything on it is lost.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Wipes $device and gives it one partition for the whole disk. Everything on it is lost.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Mounts $device at $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Unmounts $mountpoint and stops mounting it at start.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Starts a short self-test on $device. It takes a few minutes; its progress and result show here.';
  }

  @override
  String get storageAddMember => 'Add disk';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Adds $device to /dev/$array: it replaces a failed member, or waits as a spare. What it holds is lost.';
  }

  @override
  String get storageRemoveMember => 'Remove';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Marks $device failed and takes it out of /dev/$array. The array runs on without it, degraded if it was a working member.';
  }

  @override
  String get storageDeleteRaid => 'Delete array';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Stops /dev/$array and wipes its members\' RAID signatures. Its data is lost.';
  }

  @override
  String get storageDestroyPool => 'Destroy pool';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Destroys pool $name and everything in it.';
  }

  @override
  String get storageScrub => 'Scrub';

  @override
  String storageScrubBody(Object name) {
    return 'Reads all of pool $name and repairs what it can. It runs in the background.';
  }

  @override
  String get storageState => 'State';

  @override
  String get storageHealthy => 'Healthy';

  @override
  String get storageDegraded => 'Degraded';

  @override
  String storageSync(Object action) {
    return 'Sync ($action)';
  }

  @override
  String get storageFaulty => 'Failed';

  @override
  String get storageSpare => 'Spare';

  @override
  String get storageActive => 'Working';

  @override
  String get storageScan => 'Last scan';

  @override
  String storageErrors(Object count) {
    return '$count errors';
  }

  @override
  String get storageNoDisks => 'No disks';

  @override
  String get storageNoArrays => 'No arrays';

  @override
  String get storageNoPools => 'No pools';

  @override
  String get storageNoMdadm =>
      'mdadm is not installed: arrays cannot be built or changed here.';

  @override
  String get storageNoZfs => 'ZFS is not installed (zfsutils).';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Type $word to confirm';
  }

  @override
  String get storageConfirmationMismatch =>
      'The confirmation text did not match.';

  @override
  String storageInUse(Object device) {
    return '$device is in use.';
  }

  @override
  String get storageHealthRead => 'Read disk health';

  @override
  String get storageHealthWearing => 'Wearing';

  @override
  String get storageHealthFailing => 'Failing';

  @override
  String get storageHealthAsleep => 'Asleep';

  @override
  String get storageHealthUnsupported => 'No SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours h powered on';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count bad sectors';
  }

  @override
  String storageTesting(Object percent) {
    return 'Self-test: $percent% left';
  }

  @override
  String get storageGrowPartition => 'Grow partition';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Grows $device into the free space after it. Expand its filesystem after.';
  }

  @override
  String get storageEncrypt => 'Encrypt (LUKS)';

  @override
  String get storagePassphrase => 'Passphrase';

  @override
  String get storagePassphraseAgain => 'The same again';

  @override
  String get storagePassphraseHint =>
      'At least 8 characters. Without it the data cannot be read: keep it safe.';

  @override
  String get storageInvalidPassphrase =>
      'The passphrase must be 8 to 512 characters, on one line.';

  @override
  String get storagePassphrasesDiffer => 'The two passphrases differ.';

  @override
  String get storageEncrypted => 'Encrypted';

  @override
  String get storageLocked => 'Locked';

  @override
  String get storageUnlock => 'Unlock';

  @override
  String storageUnlockBody(Object device) {
    return 'Opens $device with its passphrase.';
  }

  @override
  String get storageLock => 'Lock';

  @override
  String storageLockBody(Object device) {
    return 'Closes $device. Its filesystem must be unmounted.';
  }

  @override
  String get storageReplace => 'Replace';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Replaces $old in pool $name with $replacement. The pool copies its data onto it; what $replacement holds is lost.';
  }

  @override
  String get storageAttach => 'Mirror';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Mirrors $existing onto $replacement. What $replacement holds is lost.';
  }

  @override
  String get storageAddSpare => 'Add spare';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Adds $devices to pool $name as spares. What they hold is lost.';
  }

  @override
  String get storageRemoveDevice => 'Remove';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Takes $device out of pool $name.';
  }

  @override
  String get storageOnline => 'Bring online';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Brings $device back into pool $name, grown into the whole disk.';
  }

  @override
  String get storageDetails => 'Details';

  @override
  String get storageAttributes => 'Attributes';

  @override
  String get storageAttrValue => 'Value';

  @override
  String get storageAttrWorst => 'Worst';

  @override
  String get storageAttrThresh => 'Threshold';

  @override
  String get storageSelfTests => 'Self-tests';

  @override
  String get storageTestShort => 'Short';

  @override
  String get storageTestLong => 'Long';

  @override
  String get storageTestPassed => 'Passed';

  @override
  String get storageTestFailed => 'Failed';

  @override
  String get storageTestAborted => 'Stopped';

  @override
  String storageAtHours(Object hours) {
    return 'at $hours h';
  }

  @override
  String get storageNothingToShow => 'Nothing to show';

  @override
  String get storageLongTest => 'Long test';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Starts a long self-test on $device. It reads the whole disk: hours on a large one.';
  }

  @override
  String get storageMountedInside => 'Unmount its filesystem first.';

  @override
  String get storageNotRemovable =>
      'Only a spare or cache device can be taken out here.';

  @override
  String get storageNotGrowable => 'This device cannot be grown here.';

  @override
  String get storageOverlapping => 'Choose devices that do not overlap.';

  @override
  String get storageInvalidDevice =>
      'The device is invalid or no longer available.';

  @override
  String get storageInvalidMountpoint => 'The mount point is invalid.';

  @override
  String get storageInvalidName => 'The name is invalid.';

  @override
  String get storageInvalidFilesystem => 'The filesystem is not supported.';

  @override
  String get storageInvalidLabel => 'The label is invalid.';

  @override
  String get storageInvalidLevel => 'The RAID level or pool layout is invalid.';

  @override
  String get storageTooFewDevices => 'Not enough valid devices were selected.';

  @override
  String get storageKeyRequired => 'A passphrase is required.';

  @override
  String get storageExpand => 'Expand';

  @override
  String storageExpandBody(Object device) {
    return 'Grows the filesystem on $device to fill its device. It stays mounted.';
  }

  @override
  String get storageGrowRaid => 'Grow';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Adds $device to /dev/$array as one more working member. RAID 1 gains a mirror; RAID 5 and 6 gain room once the reshape ends, which can take hours. Expand its filesystem after. What $device holds is lost.';
  }

  @override
  String get storageAddToPool => 'Add disks';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Adds $layout of $devices to pool $name for more room. They cannot be taken out again, and what they hold is lost.';
  }

  @override
  String get sharingTitle => 'Sharing';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Service';

  @override
  String get sharingRunning => 'Running';

  @override
  String get sharingStopped => 'Stopped';

  @override
  String get sharingNfsServer => 'NFS server';

  @override
  String get sharingNoSamba =>
      'Samba is not installed. Windows, macOS and Linux open SMB shares.';

  @override
  String get sharingNoNfs =>
      'The NFS server is not installed. Linux and macOS mount NFS exports.';

  @override
  String get sharingInstallSamba => 'Install Samba';

  @override
  String get sharingInstallSambaBody =>
      'Installs Samba with the machine\'s package manager.';

  @override
  String get sharingInstallNfs => 'Install NFS server';

  @override
  String get sharingInstallNfsBody =>
      'Installs the NFS server with the machine\'s package manager.';

  @override
  String get sharingAddShare => 'Add share';

  @override
  String get sharingAddExport => 'Add export';

  @override
  String get sharingEdit => 'Edit';

  @override
  String get sharingRemove => 'Remove';

  @override
  String get sharingSave => 'Save';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Shares $path over SMB as $name, then reloads Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exports $path over NFS, then reloads the exports.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Stops sharing $name. The folder and its files stay.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Stops exporting $path. The folder and its files stay.';
  }

  @override
  String get sharingElsewhere => 'Set up outside ServerBox';

  @override
  String get sharingNoShares => 'No SMB shares';

  @override
  String get sharingNoExports => 'No NFS exports';

  @override
  String get sharingReadOnly => 'Read only';

  @override
  String get sharingReadWrite => 'Read and write';

  @override
  String get sharingGuest => 'Guests';

  @override
  String get sharingGuestLabel =>
      'Let anyone on the network in without an account';

  @override
  String get sharingUsersHint =>
      'Accounts allowed in (none ticked: every account with an SMB password):';

  @override
  String get sharingFolder => 'Folder';

  @override
  String get sharingFolderHint =>
      'A folder on the server, e.g. a disk mounted in Storage.';

  @override
  String get sharingComment => 'Description';

  @override
  String get sharingPasswords => 'SMB passwords';

  @override
  String get sharingPasswordsBody =>
      'Samba keeps its own passwords: set one for each account that connects.';

  @override
  String get sharingSetPassword => 'Set password';

  @override
  String get sharingNewPassword => 'New SMB password';

  @override
  String get sharingNewPasswordAgain => 'The same again';

  @override
  String get sharingPasswordsDiffer => 'The two passwords differ.';

  @override
  String get sharingClientsHint =>
      'Who may mount it: * for anyone, a host, an address or a network such as 192.168.1.0/24.';

  @override
  String get sharingClient => 'Client';

  @override
  String get sharingAddClient => 'Add client';

  @override
  String get sharingSquashRoot => 'Root is nobody';

  @override
  String get sharingSquashAll => 'Everyone is nobody';

  @override
  String get sharingSquashNone => 'Root stays root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path is not a folder on the server.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'The configuration was refused and the previous one is back: $detail';
  }

  @override
  String get sharingDuplicate => 'Another share has this name or folder.';

  @override
  String get sharingInvalidName =>
      'A name is letters, digits, _ . - (32 at most).';

  @override
  String get sharingInvalidPath =>
      'The folder must be an absolute path without quotes, backslashes or ..';

  @override
  String get sharingInvalidClient =>
      'A client is *, a host, an address or a network.';

  @override
  String get sharingInvalidPassword => 'This password cannot be used.';

  @override
  String get sharingTimeMachineOption => 'Time Machine backups (Mac)';

  @override
  String get sharingRecycleOption => 'Keep deleted files in .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Recycle bin';

  @override
  String get sharingConnectedNow => 'Connected now';

  @override
  String get sharingNobodyConnected => 'Nobody is connected';

  @override
  String get sharingShowConnections => 'Show connections';

  @override
  String get sharingShowConnectionsBody => 'Reads who is connected, as root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Sharing management currently supports Linux servers.';

  @override
  String get agentThisDevice => 'This device';

  @override
  String get agentSource => 'Source';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'The task is deleted on $server.';
  }

  @override
  String get agentPlan => 'Plan';

  @override
  String get agentRemoteGone => 'This task is no longer on the server.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Reply to the task on $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'Queued',
      'running': 'Running',
      'waiting': 'Waiting for you',
      'done': 'Done',
      'failed': 'Failed',
      'cancelled': 'Stopped',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Always allow $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Type $name to run';
  }

  @override
  String get agentRemoteRunAnyway => 'Run anyway';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Password of $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Wrong password';

  @override
  String get agentRemoteSudoRemember => 'Remember for 15 minutes';

  @override
  String agentNewOn(String place) {
    return 'New in $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Ask the agent on $server, or give it a task.';
  }

  @override
  String get agentModeBypassWarn =>
      'Allow all: deleting, restarting and config changes run directly, without asking.';

  @override
  String get webApps => 'Web apps';

  @override
  String get webAppUnhealthy => 'Unhealthy';

  @override
  String get webAppDown => 'Down';

  @override
  String get webAppInstalling => 'Installing';

  @override
  String get webAppsEmpty =>
      'No web apps yet. Deploy them from the App Store of the Monitor panel.';

  @override
  String get deskAppOpensInPanel => 'Opens in the panel';

  @override
  String get webAppVersion => 'Version';

  @override
  String get webAppHomepage => 'Homepage';

  @override
  String webAppUpdate(String version) {
    return 'Version $version is available. Update it in the Monitor panel.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app is down';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Not running: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'None of its containers is running.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app is unhealthy';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Failing its health check: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app is running again';
  }

  @override
  String get noticeStackBackBody => 'Every container is up.';

  @override
  String noticeStackUpdate(String app) {
    return '$app: an update is available';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version can be installed (now $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array is degraded';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'A member failed or is missing; the array runs without its redundancy.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array is healthy again';
  }

  @override
  String get noticeStorageArrayBackBody => 'Every member is working.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Pool $pool is $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Open Storage to see which device.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Pool $pool is online again';
  }

  @override
  String get noticeStoragePoolBackBody => 'Every device is working.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device is failing';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Its SMART check or self-test failed: copy what it holds elsewhere and replace it.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device has $count bad sectors';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'It had $was. A disk losing sectors often fails soon.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Storage maintenance did not run: $task';
  }

  @override
  String get storageTaskScrub => 'Scrub pools and check arrays';

  @override
  String get storageTaskSmartShort => 'Short SMART test';

  @override
  String get storageTaskSmartLong => 'Long SMART test';

  @override
  String get storageNeedsSudo =>
      'sudo asked for a password: run the Monitor as root, or allow these commands (above).';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Overview';

  @override
  String get monitorNotices => 'Notifications';

  @override
  String get monitorAudit => 'Audit log';

  @override
  String get monitorLive => 'Sessions & devices';

  @override
  String get monitorNoAgents => 'No server is reached through a Monitor yet.';

  @override
  String get monitorNotOffered =>
      'This Monitor version does not offer this. Update the Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'This Monitor version does not report alerts.';

  @override
  String get monitorAlertsNone => 'No rule is firing.';

  @override
  String monitorFiringFor(String duration) {
    return 'firing for $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version available';
  }

  @override
  String monitorUnread(int count) {
    return '$count unread';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps with problems: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'App updates: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Updates only';

  @override
  String get monitorNoUpdates => 'No app has an update.';

  @override
  String get monitorNoticesEmpty => 'No notifications.';

  @override
  String get monitorMarkAllRead => 'Mark all as read';

  @override
  String get monitorAuditExec => 'Commands';

  @override
  String get monitorAuditMachine => 'Machine management';

  @override
  String get monitorAuditListen => 'Listened ports';

  @override
  String get monitorAuditTicket => 'Connection tickets';

  @override
  String get monitorAuditPush => 'Notification channels';

  @override
  String get monitorAuditAdmin => 'Account';

  @override
  String get monitorAuditDenied => 'Denied';

  @override
  String get monitorLoadMore => 'Load more';

  @override
  String get monitorLiveSessions => 'Terminal sessions';

  @override
  String get monitorLiveConnections => 'Connections';

  @override
  String get monitorLiveWatchTokens => 'Watch and widget tokens';

  @override
  String get monitorLiveDevices => 'Signed-in devices';

  @override
  String get monitorLiveDevicesTip =>
      'Forgetting a device makes its next sign-in count against the account-wide limit on failed attempts. It does not sign the device out: a device that has the password signs in again. Change the password to keep a device out.';

  @override
  String get monitorLiveAttached => 'Attached';

  @override
  String get monitorLiveDetached => 'Detached';

  @override
  String get monitorLiveEnd => 'End';

  @override
  String get monitorLiveRevoke => 'Revoke';

  @override
  String get monitorLiveForget => 'Forget';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'End the terminal session \"$name\"? What runs in it stops.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'End the connection to $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Revoke the token of $name? It stops updating until it is set up again.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Forget $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Expires $time';
  }

  @override
  String get monitorLiveStream => 'Relayed connection';

  @override
  String get monitorLiveAccepted => 'Forwarded connection';

  @override
  String get monitorLiveConsole => 'Console';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitors';
  }

  @override
  String get monitorStatOnline => 'Online';

  @override
  String get monitorStatFiring => 'Alerts firing';

  @override
  String get monitorStatUnread => 'Unread';

  @override
  String get monitorStatUpdates => 'App updates';

  @override
  String get monitorAuditEmpty => 'Nothing recorded matches.';

  @override
  String get monitorLiveNoSessions => 'No terminal session is open.';

  @override
  String get monitorLiveNoConnections => 'Nothing is forwarded or relayed.';

  @override
  String get monitorLiveNoTokens => 'No watch or widget is paired.';

  @override
  String get monitorLiveNoDevices => 'No device has signed in.';

  @override
  String get monitorUpdateAgent => 'Update the Monitor';

  @override
  String get monitorAgentTooOldTip =>
      'The Monitor tab has the steps to update it.';

  @override
  String get monitorAgentTooOldBody =>
      'This Monitor is from before it had one password, and this app cannot sign in to it. After the update, its password is the one its oldest admin account had.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest is out; this Monitor runs $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Run this on the server, as the account the Monitor was installed from:';

  @override
  String get monitorUpdateSshHint =>
      'The terminal runs it. If the Monitor was installed system-wide and the terminal goes over SSH, sudo asks for its password there.';

  @override
  String get monitorUpdateNoSsh =>
      'The app cannot open a terminal on this server: run it there yourself.';

  @override
  String get monitorUpdateDocker =>
      'In Docker? Pull the new image and recreate the container instead.';

  @override
  String get monitorUpdateAfter =>
      'Once it has restarted, refresh the Monitor tab.';

  @override
  String get monitorUpdateInTerminal => 'Run in a terminal';

  @override
  String get monitorHowToUpdate => 'How to update';

  @override
  String get monitorUpdateNix =>
      'Installed by the NixOS module: update it through your system configuration and rebuild.';

  @override
  String get noticeAgentUpdate => 'The Monitor has an update';

  @override
  String get monitorUpdateLegacyUser => 'Its account name';

  @override
  String get monitorUpdateLegacyHint =>
      'This Monitor still signs in with an account name and a password: the name this app used before (often admin) and the saved password.';

  @override
  String get monitorUpdateNow => 'Update now';

  @override
  String get monitorUpdating => 'Updating…';

  @override
  String get monitorUpdateRestarting =>
      'The Monitor is restarting; the connection is back in a few seconds…';

  @override
  String monitorUpdateDone(String version) {
    return 'Updated: the Monitor runs $version.';
  }

  @override
  String get monitorUpdateFailed => 'The update failed. Its output is above.';

  @override
  String get monitorUpdateAgentHint =>
      'The Monitor runs the installer apart from itself, so its restart does not stop the update. The connection to it drops for a few seconds meanwhile; this window follows the update across the restart.';

  @override
  String get monitorUpdateSudoPassword => 'sudo password';

  @override
  String get monitorUpdateSudoHint =>
      'The installer needs root here (an OpenRC service). The password is used once and not saved.';

  @override
  String get monitorUpdateSudoRefused => 'sudo did not accept this password.';

  @override
  String get monitorUpdateNoAnswer =>
      'The Monitor has not come back. Check it on the server.';

  @override
  String get keyArrowDown => 'Down arrow';

  @override
  String get keyArrowLeft => 'Left arrow';

  @override
  String get keyArrowRight => 'Right arrow';

  @override
  String get keyArrowUp => 'Up arrow';

  @override
  String get keyControl => 'Control';

  @override
  String get keyEscape => 'Escape';

  @override
  String get keyPageDown => 'Page down';

  @override
  String get keyPageUp => 'Page up';

  @override
  String get termTextView => 'View as text';

  @override
  String termTextLetGo(int count) {
    return 'Earlier lines no longer kept: $count';
  }

  @override
  String get systemGroups => 'Groups';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Members';

  @override
  String get userPrimaryMembers => 'Primary members';

  @override
  String get userSystemGroup => 'System group';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Regular';

  @override
  String get termMetricsBar => 'Server readings under the terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, memory, network and disk, as the server card shows them. Above the virtual keys on a phone.';

  @override
  String get launchFailedTitle => 'ServerBox could not start';

  @override
  String get launchFailedBody =>
      'Copy the error below and report it in a GitHub issue, with the log files.';

  @override
  String launchFailedLogs(String path) {
    return 'Logs: $path';
  }

  @override
  String get reconnect => 'Reconnect';

  @override
  String get reconnectEndsShell =>
      'There is no tmux session to re-attach, so reconnecting ends this shell and anything still running in it, and clears its output from the screen.';

  @override
  String get handedness => 'Handedness';

  @override
  String get handednessLeft => 'Left hand';

  @override
  String get handednessRight => 'Right hand';

  @override
  String get handednessTip =>
      'On the side of the hand you hold it in, the tabs stand in the column beside the status bar, as the system\'s own bars do.';

  @override
  String get storeUnreadableTitle => 'Previous data could not be opened';

  @override
  String get storeUnreadableKeyLost =>
      'The key that encrypts ServerBox\'s data is no longer in the system keystore. This happens when the system resets the keystore, when the keyring service is not available, or when the app\'s data was copied from another device, for example by a phone migration tool. The data cannot be decrypted without that key, so ServerBox started with no data.';

  @override
  String get storeUnreadableKeyRejected =>
      'The key in the system keystore does not open ServerBox\'s data: the data was encrypted with another key, or the file is damaged. ServerBox started with no data.';

  @override
  String storeUnreadableKept(String path) {
    return 'The old file is kept at:\n$path\nRestore a backup to get your servers back.';
  }

  @override
  String get storeKeyLostAsk =>
      'The key that encrypts ServerBox\'s data is not in the system keystore. If the keystore or keyring is only unavailable right now, for example not yet unlocked, try again. Otherwise ServerBox can start with no data; the old file is kept.';

  @override
  String get storeKeyLostStartEmpty => 'Start with no data';

  @override
  String get storeVaultFailedAsk =>
      'The system keystore could not decrypt the key that encrypts ServerBox\'s data. If the keystore failed only this once, try again, if needed after restarting the device. If it fails every time, the data cannot be decrypted, and ServerBox can start with no data; the old file is kept. Starting with no data also clears the backup password, the WebDAV and GitHub credentials and the saved sudo passwords.';

  @override
  String get storeVaultFailedRootHint =>
      'On a rooted device, a module that intercepts the keystore (such as TrickyStore) causes this. Remove this app from the module\'s target list, then start with no data.';

  @override
  String get storeUnreadableVaultFailed =>
      'The system keystore could not decrypt the key that encrypts ServerBox\'s data, so ServerBox reset the keystore entries and started with no data. The backup password, the WebDAV and GitHub credentials and the saved sudo passwords have to be entered again.';

  @override
  String get hostCertAuthorities => 'Host certificate authorities';

  @override
  String get hostCertAuthoritiesTip =>
      'A host whose certificate one of these signed is trusted without asking, as OpenSSH\'s @cert-authority; other hosts are asked about on first connection, as before. Hosts are comma-separated patterns with * and ?, and ! to exclude; a port other than 22 is matched as [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Not a supported SSH public key (ssh-ed25519, ssh-rsa or ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Enter the hosts it vouches for, for example *';

  @override
  String get hostCertAuthorityExists => 'Already in the list';

  @override
  String get addToHomeScreen => 'Add to home screen';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transfers',
      one: '1 transfer',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Replace sync key';

  @override
  String get discoverIntro => 'Find machines to add as servers.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Scan';

  @override
  String get discoveryScanAgain => 'Scan again';

  @override
  String get discoveryScanning => 'Scanning…';

  @override
  String discoveryFound(int count) {
    return 'Found $count';
  }

  @override
  String discoverySelected(int count) {
    return '$count selected';
  }

  @override
  String discoveryAddN(int count) {
    return 'Add $count';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count added';
  }

  @override
  String get discoveryAdded => 'Added';

  @override
  String get discoveryExists => 'Exists';

  @override
  String get localServerNoSsh => 'Runs without SSH';

  @override
  String get introWelcome =>
      'Status, terminal, files and containers for Linux, Unix and Windows servers, over SSH or the Monitor.';

  @override
  String get security => 'Security';

  @override
  String get sshConfig => 'SSH config';

  @override
  String get tailscaleStopped => 'Tailscale is not running';

  @override
  String get tailscaleStoppedTip =>
      'Installed on this device, but not connected to a tailnet.';

  @override
  String get cloudflareApiToken => 'API token';

  @override
  String get cloudflareApiTokenTip =>
      'Needs Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Choose file';

  @override
  String get discoveryOnline => 'Online';

  @override
  String get discoveryOffline => 'Offline';

  @override
  String get discoverySelectAll => 'Select all';

  @override
  String get discoveryFilter => 'Filter by name or address';

  @override
  String get discoverySameMachine => 'Same machine, more than one address';

  @override
  String get discoveryPrimaryAddress => 'Primary address';

  @override
  String get discoveryAlternateAddress => 'Alternate address';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Discard unsaved changes?';

  @override
  String get syncAuto => 'Auto sync';

  @override
  String get syncOff => 'Off';

  @override
  String get syncDone => 'Synced';

  @override
  String syncLastAt(String time) {
    return 'Last sync $time';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String syncSwitchBody(String name) {
    return 'Auto sync with $name will be turned off. Existing backups on $name will not be deleted.';
  }

  @override
  String get bakPwdSet => 'Set';

  @override
  String get bakPwdNotSet => 'Not set';

  @override
  String get syncChannel => 'Channel';

  @override
  String get syncStateFailed => 'Sync failed';

  @override
  String get syncStatePassword => 'Password mismatch';

  @override
  String get syncStateUpdate => 'Update required';

  @override
  String get syncStateRunning => 'Syncing';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud refused the sync ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Forward to the server';

  @override
  String sshAgentUnset(String name) {
    return 'No ssh-agent socket can be found from $name';
  }

  @override
  String get sshAgentUnsupported => 'This device cannot use an ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'On Windows an ssh-agent is reached through a named pipe, and $path is not one';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Cannot reach the ssh-agent at $path: $reason';
  }

  @override
  String get bmcLocator => 'Locator light';

  @override
  String get bmcBoot => 'Boot override';

  @override
  String get bmcBootDisabled => 'Default order';

  @override
  String get bmcBootOnce => 'Next boot only';

  @override
  String get bmcBootContinuous => 'Every boot';

  @override
  String get bmcBootTarget => 'Device';

  @override
  String get bmcVirtualMedia => 'Virtual media';

  @override
  String get bmcInsertMedia => 'Insert';

  @override
  String get bmcEjectMedia => 'Eject';

  @override
  String get bmcImageUrl => 'Image URL';

  @override
  String get bmcImageUrlInvalid =>
      'Needs an http(s), NFS or SMB URL of the image, without credentials in it';

  @override
  String get bmcDrives => 'Drives';

  @override
  String get bmcNoStorage => 'The service reports no storage';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Clear $log on $server?';
  }

  @override
  String get bmcEntriesTruncated => 'Only the newest entries are shown';

  @override
  String get bmcDrivesTruncated => 'Only the first drives are shown';

  @override
  String get shareStatus => 'Share status';

  @override
  String get hideServerName => 'Hide server name';

  @override
  String get hideSystemVersion => 'Hide system version';

  @override
  String get average => 'average';

  @override
  String get monitorMcpAccess => 'MCP access';

  @override
  String get monitorMcpEndpoint => 'Endpoint';

  @override
  String get monitorMcpGlobalPolicy => 'Global permissions';

  @override
  String get monitorMcpTokens => 'Tokens';

  @override
  String get monitorMcpNewToken => 'New token';

  @override
  String get monitorMcpDays => 'Days';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Revoke';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Revoke $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Last used';

  @override
  String get monitorMcpNeverUsed => 'Never used';

  @override
  String get monitorMcpExpires => 'Expires';

  @override
  String get monitorMcpExpired => 'Expired';

  @override
  String get monitorMcpNoTokens => 'No tokens';

  @override
  String get monitorMcpAllScopes => 'All permissions';

  @override
  String get monitorMcpAllowlist => 'Allowlist';

  @override
  String get monitorMcpScopeRead => 'Readings';

  @override
  String get monitorMcpScopeFsRead => 'Read files';

  @override
  String get monitorMcpScopeFsWrite => 'Write files';

  @override
  String get monitorMcpScopeExec => 'Run commands';

  @override
  String get monitorMcpScopeProcess => 'Processes';

  @override
  String get monitorMcpScopeService => 'Services';

  @override
  String get monitorMcpScopeContainer => 'Containers';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualization';

  @override
  String get monitorMcpScopeStacks => 'Web apps';

  @override
  String get monitorMcpScopePower => 'Power';

  @override
  String get monitorMcpNameRequired => 'Enter a name.';

  @override
  String get monitorMcpScopesRequired => 'Choose at least one permission.';

  @override
  String get monitorMcpPasswordRequired => 'Enter the password.';

  @override
  String get appMcpServer => 'MCP Server';

  @override
  String get appMcpClient => 'Tools & MCP client';

  @override
  String get appMcpAddress => 'IPv4:port / [IPv6]:port';

  @override
  String get appMcpRegistry => 'Invalid MCP token registry.';

  @override
  String get appMcpName => 'Enter a token name.';

  @override
  String get appMcpBusy => 'Another token change is being saved.';

  @override
  String get appMcpProtect => 'Could not protect the token registry.';

  @override
  String get appMcpListenBusy => 'The MCP server is changing state.';

  @override
  String get appMcpInvalidAddress =>
      'Enter an IP address and port, e.g. 0.0.0.0:49762 or [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Up';

  @override
  String get uptimerStatusDown => 'Down';

  @override
  String get uptimerStatusMaintenance => 'Maintenance';

  @override
  String get uptimerStatusPaused => 'Paused';

  @override
  String get uptimerStatusUnknown => 'Unknown';

  @override
  String get uptimerTest => 'Test';

  @override
  String get uptimerPause => 'Pause';

  @override
  String get uptimerResume => 'Resume';

  @override
  String get uptimerLatency => 'Latency';

  @override
  String get uptimerOutages => 'Outages';

  @override
  String get uptimerNoOutages => 'No outages';

  @override
  String get uptimerOngoing => 'Ongoing';

  @override
  String get uptimerUpcoming => 'Upcoming';

  @override
  String get uptimerInterval => 'Interval';

  @override
  String get uptimerTimeout => 'Timeout';

  @override
  String get uptimerGracePeriod => 'Grace period';

  @override
  String get uptimerGroup => 'Group';

  @override
  String get uptimerDisplayUrl => 'Display URL';

  @override
  String get uptimerTarget => 'Target';

  @override
  String get uptimerType => 'Type';

  @override
  String get uptimerPublic => 'Public status page';

  @override
  String get uptimerActive => 'Active';

  @override
  String get uptimerMethod => 'Method';

  @override
  String get uptimerFollowRedirects => 'Follow redirects';

  @override
  String get uptimerExpectedStatus => 'Expected status codes';

  @override
  String get uptimerForbiddenStatus => 'Forbidden status codes';

  @override
  String get uptimerHeaders => 'Headers';

  @override
  String get uptimerBody => 'Body';

  @override
  String get uptimerKeyword => 'Required keyword';

  @override
  String get uptimerForbiddenKeyword => 'Forbidden keyword';

  @override
  String get uptimerMatchContains => 'Contains';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'Push URL';

  @override
  String get uptimerRotatePushUrl => 'Rotate push URL';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Rotate the push URL for $name? The previous URL stops working immediately.';
  }

  @override
  String get uptimerPushUrlOnce => 'Shown once. Save this URL before closing.';

  @override
  String get uptimerDowntime => 'Downtime';

  @override
  String get uptimerLoadMore => 'Load more';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min ${sec}s';
  }

  @override
  String get uptimerSchedule => 'Schedule';

  @override
  String get uptimerHttpRequest => 'HTTP Request';

  @override
  String get uptimerResponseValidation => 'Response validation';

  @override
  String get sshTooManyKeysWarning =>
      'Selecting many keys may hit the server\'s auth retry limit or trigger an IP ban.';

  @override
  String get webdavRemoveConfirm =>
      'Clear the saved WebDAV URL and credentials? Remote backups will not be deleted.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Clear the saved WebDAV URL and credentials and turn off auto sync? Remote backups will not be deleted.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Proxies';

  @override
  String get sshRouteDirect => 'Direct';

  @override
  String get sshRouteCommand => 'Command';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat address';

  @override
  String get tailcatDerpMapUrl => 'Custom DERP map URL';

  @override
  String get tailcatAddressInvalid =>
      'Invalid Tailcat address (expected tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Invalid DERP map URL (use https://, or http:// only for loopback/private hosts, with no embedded credentials)';

  @override
  String get tailcatScanQr => 'Scan Tailcat QR';

  @override
  String get shareOmittedMissingProxy =>
      'The SSH proxy, because it is not in this device’s proxy store.';

  @override
  String get shareOmittedTailscale => 'The Tailscale network binding.';

  @override
  String get shareOmittedCloudflareToken =>
      'The Cloudflare service token, because it has not synced to this device yet.';

  @override
  String get settingsCredentials => 'Credentials';

  @override
  String get tray => 'Tray';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'UDP terminal with local echo prediction and roaming. Requires mosh-server and direct UDP access.';

  @override
  String get moshPrediction => 'Prediction';

  @override
  String get moshPredictionAdaptive => 'Adaptive';

  @override
  String get moshPredictionAlways => 'Always';

  @override
  String get moshPredictionNever => 'Never';

  @override
  String get moshUdpPort => 'UDP port';

  @override
  String get moshServerPath => 'mosh-server path';

  @override
  String get moshUnavailableViaProxy =>
      'Unavailable with jump server, proxy, Tailscale, Tailcat, or ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Last contact ${sec}s ago';
  }

  @override
  String get moshUseSsh => 'Use SSH';

  @override
  String get moshServerNotFound => 'mosh-server was not found on the server.';

  @override
  String get moshUdpTimeout =>
      'UDP handshake timed out. Ensure UDP ports 60000–61000 are open.';

  @override
  String get appleWatchApp => 'Watch app';

  @override
  String get settingsGroupPreferences => 'Preferences';

  @override
  String get settingsGroupDataAbout => 'Data & About';

  @override
  String get syncReset => 'Reset sync';

  @override
  String get syncResetLocal => 'Reset local state';

  @override
  String syncResetLocalTip(String remote) {
    return 'Clear local sync state and pull again from $remote. Cloud data is kept.';
  }

  @override
  String get syncResetRemote => 'Reset cloud data';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Delete synced data and key on $remote, then upload from this device.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Delete synced data and the sync key on $remote, then re-upload from this device? Other devices will need the current backup password to sync again.';
  }

  @override
  String get aboutOtherApps => 'Other apps';

  @override
  String get aboutMosaicItDesc => 'On-device offline privacy redaction';

  @override
  String get aboutLlmBoxDesc => 'Cross-platform multi-model AI client';

  @override
  String get aboutMFuseDesc => 'Lightweight media & file utility';

  @override
  String get aboutAcknowledgements => 'Acknowledgements';

  @override
  String get aboutContributors => 'Contributors';

  @override
  String get aboutParticipants => 'Participants';

  @override
  String get aboutMapData => 'Map data';

  @override
  String get tagManage => 'Manage tags';

  @override
  String get tagHidden => 'Hidden';

  @override
  String get tagDuplicate => 'Tag already exists';

  @override
  String get tagHideInstead => 'Hide instead';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Removes #$tag from $count items without deleting the items themselves.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'No items currently use #$tag. Turn off its switch instead if you want to keep it for later.';
  }

  @override
  String tagHiddenToast(String tag) {
    return 'Hidden #$tag';
  }

  @override
  String tagEnabledToast(String tag) {
    return 'Enabled #$tag';
  }

  @override
  String get tagBuiltIn => 'Built-in';

  @override
  String tagEmptyState(String tag) {
    return 'No items under #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'No items currently use #$tag.';
  }

  @override
  String get tagAllHidden => 'All tags are hidden';

  @override
  String get tailscaleAccount => 'Tailscale Account';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Authentication';

  @override
  String get tailscaleAuthInteractive => 'Interactive sign-in';

  @override
  String get tailscaleAuthKey => 'Auth key';

  @override
  String get tailscaleControlUrl => 'Control server URL';

  @override
  String get tailscaleHostname => 'Node hostname';

  @override
  String get tailscaleEphemeral => 'Ephemeral node';

  @override
  String get tailscaleSignIn => 'Sign in';

  @override
  String get tailscaleConnect => 'Connect';

  @override
  String get tailscaleDisconnect => 'Disconnect';

  @override
  String get tailscaleLogout => 'Log out';

  @override
  String get tailscaleLogoutConfirm =>
      'Log out this device from the tailnet and clear its local Tailscale node state?';

  @override
  String get tailscaleStateConnected => 'Connected';

  @override
  String get tailscaleStateConnecting => 'Connecting';

  @override
  String get tailscaleStateNeedsLogin => 'Sign-in required';

  @override
  String get tailscaleStateNeedsApproval => 'Approval required';

  @override
  String get tailscaleStateDisconnected => 'Disconnected';

  @override
  String get tailscaleUnavailable =>
      'Userspace Tailscale is not available in this build.';

  @override
  String get tailscalePeers => 'Peers';

  @override
  String get tailscaleNoPeers => 'No peers in this tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total online';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'View all ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Show mobile ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Batch import';

  @override
  String termLiveSessions(int count) {
    return '$count live';
  }

  @override
  String get termNewShellHere => 'New shell here';

  @override
  String get hideHostAndIp => 'Hide host & IP';

  @override
  String get sharePlainText => 'Plain text';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Text';

  @override
  String get filePreviewTree => 'Tree';

  @override
  String get filePreviewFormatted => 'Formatted';

  @override
  String get filePreviewOpenExternal => 'Open with System App';

  @override
  String get filePreviewHead => 'Head';

  @override
  String get filePreviewTail => 'Tail';

  @override
  String get filePreviewJumpOffset => 'Jump to Offset';

  @override
  String filePreviewTruncated(int count) {
    return 'Showing first $count items';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Downloading $name';
  }

  @override
  String get filePreviewNotFound => 'No matches found';

  @override
  String get remoteDesktopShortcuts => 'Shortcuts';

  @override
  String get remoteDesktopHideToolbar => 'Hide toolbar';

  @override
  String get remoteDesktopDirect => 'Direct';

  @override
  String get remoteDesktopViaServer => 'Via server';

  @override
  String get remoteDesktopRightClick => 'Right click';

  @override
  String get remoteDesktopMiddleClick => 'Middle click';

  @override
  String get remoteDesktopHideKeyboard => 'Hide keyboard';

  @override
  String get settingsNetwork => 'Network';

  @override
  String get settingsGroupConnections => 'Connections';

  @override
  String get smartNoPerm => 'Permission required';

  @override
  String get smartStopSudo => 'Disable passwordless sudo';

  @override
  String get smartConfigure => 'Configure';

  @override
  String get smartPermSheetTitle => 'Configure S.M.A.R.T. access';

  @override
  String get smartPermSheetSub =>
      'smartctl needs read access to block devices. Choose how to grant permission without triggering sudo alert emails:';

  @override
  String get smartPermTabDisk => 'disk group';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Adds the account to the disk group and reconnects SSH so the new group takes effect immediately.';

  @override
  String get smartPermMonitorDiskNote =>
      'Add the Monitor service account to the disk group (SATA/SCSI only) and restart the Monitor service so the new group takes effect.';

  @override
  String get smartPermSudoNote =>
      'Writes a scoped sudoers file (/etc/sudoers.d/zz-serverbox-smartctl, 0440) and enables passwordless sudo for smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'After writing sudoers, set SBM_SMARTCTL_SUDO=1 on the Monitor service and restart it.';

  @override
  String get smartPermApply => 'Configure now';

  @override
  String get smartPermApplying => 'Configuring…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. access configured';

  @override
  String get smartPermFailed => 'Configuration failed';

  @override
  String get smartPermEnableRecheck => 'Enable & Recheck';

  @override
  String get smartPermRecheck => 'Recheck';

  @override
  String get smartOpenTerminal => 'Open SSH Terminal';

  @override
  String permGrantGroupTitle(String group) {
    return 'Grant $group group access';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Add this account to the $group group and reconnect SSH so access works without prompting for sudo every time.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Adds the account to the $group group and reconnects SSH so the new group takes effect immediately.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Added to $group group';
  }

  @override
  String get routeDialMode => 'Dial mode';

  @override
  String get routeDialModeGlobal => 'Follow global setting';

  @override
  String get routeDialModeSequential => 'Sequential';

  @override
  String get routeDialModeRace => 'Race';

  @override
  String get routeEditorSimple => 'Simple';

  @override
  String get routeEditorAdvanced => 'Advanced';

  @override
  String get routeAddRoute => 'Add route';

  @override
  String get routeHop => 'Hop';

  @override
  String get routeHopThroughServer => 'Through a server';

  @override
  String get routeHopThisDeviceTailscale => 'This device\'s Tailscale';

  @override
  String get routePromoteToShared => 'Promote to shared';

  @override
  String get routeSharedBadge => 'Shared';

  @override
  String get routePrivateBadge => 'Private';

  @override
  String get routeUseSharedCredential => 'Use shared credential';

  @override
  String get routeUseSharedNode => 'Use shared node';

  @override
  String get routePickServerNode => 'Select server endpoint';

  @override
  String get sharedCredentials => 'Shared credentials';

  @override
  String get sharedNodes => 'Shared nodes';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Affects $count servers',
      one: 'Affects 1 server',
      zero: 'Not used by any server',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Used by $count nodes',
      one: 'Used by 1 node',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count other servers route through this server. Their affected routes will be removed.',
      one: '1 other server routes through this server. Its affected routes will be removed.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servers will have no enabled route left:',
      one: '1 server will have no enabled route left:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle => 'Cannot delete while in use';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Still referenced by $count servers. Remove its references first.',
      one: 'Still referenced by 1 server. Remove its reference first.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Still referenced by $count nodes. Remove its references first.',
      one: 'Still referenced by 1 node. Remove its reference first.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Used by $count credentials. Deleting removes this key from them.',
      one: 'Used by 1 credential. Deleting removes this key from it.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Add at least one route.';

  @override
  String get routeErrNoEnabled => 'Enable at least one route.';

  @override
  String get routeErrNonDestination =>
      'A route destination must be SSH, Monitor, or Local.';

  @override
  String get routeErrLocalNotSole =>
      'Local cannot be enabled alongside other routes.';

  @override
  String get routeErrLocalAsVia => 'Local cannot be used as a hop.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat, and ProxyCommand cannot use a hop.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat can only carry SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand can only carry SSH.';

  @override
  String get routeErrViaCycle => 'Hop chain contains a cycle.';

  @override
  String get routeErrMissingNode => 'A referenced node no longer exists.';

  @override
  String get routeErrMissingCredential =>
      'A referenced credential no longer exists.';

  @override
  String get routeErrMissingTailscale =>
      'A referenced Tailscale account no longer exists.';

  @override
  String get routeErrPendingRef => 'A referenced object is still syncing.';

  @override
  String get routeErrCredKindMismatch =>
      'Credential type does not match the node.';

  @override
  String get routeErrInvalidOwnership =>
      'Shared objects cannot reference private objects.';

  @override
  String get routeWarnTitle => 'Check routes before saving';

  @override
  String get routeWarnSaveAnyway => 'Save anyway';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'Hop chain depth ($depth) exceeds 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host looks like a Tailscale address, but has no Tailscale account or hop.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host is not among $account\'s peers. If another server reaches it over its own Tailscale, connect through that server instead.';
  }

  @override
  String get routeCanvasTitle => 'Topology';

  @override
  String get routeCanvasFitView => 'Fit view';

  @override
  String get routeCanvasAddRouteVia => 'Add route via this hop';

  @override
  String get routeCanvasChangeHop => 'Change hop';

  @override
  String get routeCanvasDeviceAnchored => 'Device-only';

  @override
  String get routeBatchApply => 'Apply to servers';

  @override
  String get routeBatchApplyReplace => 'Replace routes';

  @override
  String get routeBatchApplyAppend => 'Append routes';

  @override
  String get routeBatchKeepEndpoints =>
      'Keep each server\'s address & credentials';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Applied routes to $count servers',
      one: 'Applied routes to 1 server',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Skipped $count servers',
      one: 'Skipped 1 server',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Resolved';

  @override
  String get termTitleFormat => 'Terminal title format';

  @override
  String get termTitleFormatVars => 'Variables';

  @override
  String get termTitleFormatPresets => 'Presets';

  @override
  String get termTitleVarDir => 'Short dir';

  @override
  String get termTitleVarFullDir => 'Full dir';

  @override
  String get termTitleVarBin => 'Binary';

  @override
  String get termTitleVarOsc => 'OSC title';

  @override
  String get termTitleVarServer => 'Server';

  @override
  String get termTitleVarProto => 'Protocol';

  @override
  String get termTitleModeBlocks => 'Blocks';

  @override
  String get termTitleModeTemplate => 'Template';

  @override
  String get termTitleOrder => 'Order';

  @override
  String get termTitleSeparator => 'Separator';

  @override
  String get termTitleSepSpace => 'Space';

  @override
  String get termTitleEmptyTrack => 'Tap fields below to add';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Hostname override';

  @override
  String get cloudflareAuthBrowser => 'Browser sign-in';

  @override
  String get cloudflareAuthServiceToken => 'Service token';

  @override
  String get cloudflareServiceTokenId => 'Client ID';

  @override
  String get cloudflareServiceTokenSecret => 'Client Secret';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Both Client ID and Client Secret are required';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Open browser';

  @override
  String get cloudflareBrowserNotOpened => 'The browser did not open';

  @override
  String get cloudflareWaitingLogin => 'Waiting for sign-in...';

  @override
  String get cloudflareSignedIn => 'Signed in';

  @override
  String get cloudflareNotSignedIn => 'Not signed in';

  @override
  String get cloudflareSignInRequired => 'Cloudflare Access sign-in required';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access denied the request';

  @override
  String get cloudflareSignOut => 'Sign out';

  @override
  String get cloudflareNoPolicy => 'No Cloudflare Access policy on this host';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare Access sign-in timed out';

  @override
  String get cloudflareMetadataInvalid =>
      'Cloudflare Access application could not be verified';

  @override
  String get cloudflareInvalidHost => 'Invalid Cloudflare Tunnel hostname';

  @override
  String get cloudflareInvalidCredential => 'Invalid Cloudflare service token';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel connection failed';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access can only carry SSH.';

  @override
  String get localShell => 'Local shell';

  @override
  String get localShellNotFound => 'Shell executable not found';

  @override
  String get hostHintTailscaleTitle => 'Tailscale address';

  @override
  String get hostHintTailscaleTip =>
      'Direct connection requires a system VPN; switch to Advanced mode to use a Tailscale hop.';

  @override
  String get hostHintCloudflareTip =>
      'Switch to Advanced mode to connect through a Cloudflare Access hop.';

  @override
  String get hostHintTailcatTip =>
      'Switch to Advanced mode to attach this address as a Tailcat hop.';

  @override
  String hostHintUseHop(String hop) {
    return 'Use $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'Switch to Advanced';

  @override
  String get hostHintProbeCloudflare => 'Probe';

  @override
  String get viewConnectionTrace => 'View trace';

  @override
  String get traceTopology => 'Route path';

  @override
  String get traceTimeline => 'Stage timing';

  @override
  String get traceThisDevice => 'Device';

  @override
  String get traceNotReached => 'Not reached';

  @override
  String get traceCancelled => 'Cancelled';

  @override
  String get traceEmpty => 'No in-memory trace';

  @override
  String get traceStageTransport => 'transport';

  @override
  String get traceStageVerify => 'verify';

  @override
  String get traceStageAuth => 'auth';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Race';

  @override
  String get traceModeSequential => 'Sequential';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hops',
      one: '1 hop',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Skip';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Cellular';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satellite';

  @override
  String get traceNetOther => 'Other';

  @override
  String get traceNetNone => 'Offline';

  @override
  String get traceNetUnknown => 'Unknown';

  @override
  String get traceFailUnreachable => 'Unreachable';

  @override
  String get traceFailVerifyMismatch => 'Key mismatch';

  @override
  String get traceFailFirstContact => 'Unverified';

  @override
  String get traceFailAuth => 'Auth failed';

  @override
  String get traceFailProxyDenial => 'Proxy denied';

  @override
  String get traceFailUserDecision => 'Cancelled';

  @override
  String get traceFailConfig => 'Config error';

  @override
  String get traceNodeLocal => 'Local';
}
