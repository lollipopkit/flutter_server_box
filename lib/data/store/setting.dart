import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:get_it/get_it.dart';
import 'package:server_box/data/model/app/diagnostics_level.dart';
import 'package:server_box/data/model/app/float_shell_config.dart';
import 'package:server_box/data/model/app/menu/server_func.dart';
import 'package:server_box/data/model/app/motion.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/app/tray.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/server_picker_sort.dart';
import 'package:server_box/data/model/server/server_sort.dart';
import 'package:server_box/data/model/terminal/palette.dart'
    show kDefaultTerminalPaletteId;
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/res/default.dart';
import 'package:server_box/data/store/field_prop.dart';
import 'package:server_box/data/terminal/terminal_title.dart';

/// The virtual-key lists, read as names and nothing else.
///
/// `whereType`, so a row still holding the indices these replaced reads as
/// empty rather than throwing while a page is building. Empty is a value the
/// readers already handle — it falls back to the default order — and
/// [VirtKeyNamesMigration] is what stops it being reached.
List<String> _virtKeyNames(Object? raw) =>
    raw is List ? raw.whereType<String>().toList() : const [];

class SettingStore extends SqliteStore with ThemeSettings {
  SettingStore([super.storeName = 'setting']);

  /// The registered default `'setting'` store when initialized, otherwise a
  /// fresh instance over the open database for standalone migrations and tests.
  static SettingStore resolve() {
    if (GetIt.instance.isRegistered<SettingStore>()) {
      final registered = GetIt.instance<SettingStore>();
      if (registered.name == 'setting') return registered;
    }
    return SettingStore();
  }

  /// Timeout for server connections and related operations.
  late final timeout = propertyDefault('timeOut', 5);

  /// Whether to remember previously opened SFTP paths.
  late final recordHistory = propertyDefault('recordHistory', true);

  /// UI scale factor. `1.0` means 100%.
  ///
  /// Large values may cause layout issues.
  late final textFactor = propertyDefault('textFactor', 1.0);

  late final serverStatusUpdateInterval = propertyDefault(
    'serverStatusUpdateInterval',
    Defaults.updateInterval,
  );

  // Maximum number of server connection retries.
  late final maxRetryCount = propertyDefault('maxRetryCount', 2);

  /// Whether the app moves less than it would, over what the device asks —
  /// see [MotionPref]. Full motion unless the user turns it down here: the
  /// app's own transitions are its design, whatever the device asks.
  late final motionPref = propertyDefault(
    'motionPref',
    MotionPref.full,
    fromObj: MotionPref.parse,
    toObj: (pref) => pref?.name,
  );

  // Path to the terminal font file.
  late final fontPath = propertyDefault('fontPath', '');

  // Whether the app may continue running in the background on Android.
  late final bgRun = propertyDefault('bgRun', isAndroid);

  /// Whether closing the desktop window leaves the app running in the tray.
  ///
  /// On by default, because it is what makes the status icon worth having: an
  /// icon that goes away with the window says nothing at the moment anybody
  /// would look at it. Off restores what every desktop build did before —
  /// closing the window ends the app.
  late final trayKeepRunning = propertyDefault('trayKeepRunning', isDesktop);

  /// Whether the desktop app registers itself to start when the user logs in.
  late final launchAtLogin = propertyDefault('launchAtLogin', false);

  /// Whether the desktop app starts hidden in the system tray without showing
  /// or focusing the main window.
  late final startMinimized = propertyDefault('startMinimized', false);

  /// Which readings each row of the tray menu carries, by [TrayMetric.name].
  ///
  /// A list rather than a set of switches: the order is the order they are
  /// drawn in, and a row has only so much width.
  late final trayMetrics = listProperty<String>(
    'trayMetrics',
    defaultValue: [TrayMetric.cpu.name, TrayMetric.mem.name],
  );

  /// Which series the row's chart draws, by [TrayMetric.name]. The empty name
  /// draws none.
  ///
  /// Stored as a name rather than as the enum, and this is the one setting here
  /// that is: the value it holds has one more member than [TrayMetric] does.
  /// `propertyDefault` takes a non-nullable element type, so "draws nothing"
  /// has nowhere to live in one and is spelled as the absent name.
  /// [TrayMetric.byName] reads the setting back, answering null for that name
  /// and for one this build does not know alike — both draw nothing, which is
  /// the same answer either way.
  late final trayChart = propertyDefault('trayChart', TrayMetric.cpu.name);

  /// One line per server instead of two, and no chart.
  ///
  /// What the menu was before it could do better, and what a list of twenty
  /// servers wants. Also all Linux can draw — see `TrayService`.
  late final trayCompact = propertyDefault('trayCompact', false);

  // Server order
  late final serverOrder = listProperty<String>('serverOrder');

  late final snippetOrder = listProperty<String>('snippetOrder');

  // Disabled detail cards (for persistence when toggling visibility)
  late final detailCardDisabled = listProperty<String>('detailCardDisabled');

  /// Virtual keys the user has hidden, by [VirtualKey.name] — see [sshVirtKeys]
  /// for why not by index.
  late final sshVirtKeysDisabled = listProperty<String>(
    'sshVirtKeysDisabled',
    fromObj: _virtKeyNames,
  );

  // SSH term font size
  late final termFontSize = propertyDefault('termFontSize', 13.0);

  /// A terminal row's height as a multiple of the font size, 1.0–2.0. 1.2 is
  /// what every terminal had before this was a setting.
  late final termLineHeight = propertyDefault('termLineHeight', 1.2);

  /// Custom interactive shell command for local desktop terminals; empty uses
  /// the OS default (`COMSPEC` / `$SHELL`).
  late final localShell = propertyDefault('localShell', '');

  // Locale
  late final locale = propertyDefault('locale', '');

  // SSH virtual key (ctrl | alt) auto turn off
  late final sshVirtualKeyAutoOff = propertyDefault(
    'sshVirtualKeyAutoOff',
    true,
  );

  late final editorFontSize = propertyDefault('editorFontSize', 12.5);

  late final editorFontFamily = propertyDefault('editorFontFamily', '');

  /// Default route dial strategy (`sequential` or `race`) when a server leaves
  /// `Spi.dialMode` unset (#2107).
  late final dialMode = propertyDefault<DialMode>(
    'dialMode',
    DialMode.sequential,
    fromObj: DialMode.tryFromName,
    toObj: (v) => v?.name,
  );

  /// Trusted SSH host key fingerprints keyed by `nodeId::keyType`.
  late final sshKnownHostFingerprints = propertyDefault<Map<String, String>>(
    'sshKnownHostFingerprints',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        return raw.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
      }
      return <String, String>{};
    },
  );

  /// Certificate authorities trusted to sign host keys, as OpenSSH's
  /// `@cert-authority` lines — see [HostCertAuthority].
  late final sshHostCertAuthorities = listProperty<HostCertAuthority>(
    'sshHostCertAuthorities',
    // Row by row: one a sync or a restore brought in malformed is dropped,
    // not every authority with it.
    fromObj: (raw) => raw is List
        ? [
            for (final item in raw)
              if (item is Map && item['publicKey'] is String)
                HostCertAuthority.fromJson(Map<String, dynamic>.from(item)),
          ]
        : null,
    toObj: (list) => list?.map((ca) => ca.toJson()).toList(),
  );

  /// Which profile a terminal opens in, by `LinuxProfile.id`.
  ///
  /// Empty until something is chosen; the platform layer reads that as "the
  /// first one installed". A profile and not a distribution, because two of the
  /// same distribution can be installed side by side.
  late final linuxProfile = propertyDefault('linuxProfile', '');

  /// Which distribution a *new* profile would be of, by `LinuxDistro.id`.
  ///
  /// By name, never by index: an index silently changes meaning when a case is
  /// inserted, and this outlives the build that wrote it. Read through
  /// `linuxDistro()`, which falls back for a name no build knows.
  late final linuxDistro = propertyDefault(
    'linuxDistro',
    LinuxDistro.alpine.id,
  );

  /// Each distribution's mirror, keyed by `LinuxDistro.id`.
  ///
  /// A map rather than one string, because a mirror of one distribution is not
  /// a mirror of another — switching away and back would otherwise drop what
  /// was typed. Absent means "the distribution's own default", so nothing here
  /// pins a default against a release that moves it. Read and written through
  /// `linuxMirror()` / `setLinuxMirror()`.
  late final linuxMirrors = propertyDefault<Map<String, String>>(
    'linuxMirrors',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        return raw.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
      }
      return <String, String>{};
    },
  );

  /// The resolvers written into the guest's `/etc/resolv.conf`.
  ///
  /// Not per distribution: this is the network the device is on. Read through
  /// `linuxNameservers()`, which is also what decides what counts as an address
  /// in it.
  late final linuxDns = propertyDefault('linuxDns', FlTty.defaultDns);

  // Editor theme
  late final editorTheme = propertyDefault('editorTheme', Defaults.editorTheme);

  late final editorDarkTheme = propertyDefault(
    'editorDarkTheme',
    Defaults.editorDarkTheme,
  );

  late final fullScreen = propertyDefault('fullScreen', false);

  late final fullScreenJitter = propertyDefault('fullScreenJitter', true);

  /// The order the virtual keys are drawn in, by [VirtualKey.name].
  ///
  /// By name, never by index. An index changes meaning the moment a case is
  /// inserted into [VirtualKey] — every stored arrangement then names different
  /// keys, silently, with nothing to say it happened — and this value outlives
  /// the build that wrote it, through a backup and through a sync. It was a
  /// list of indices; [VirtKeyNamesMigration] is the one pass that converts.
  ///
  /// A name this build cannot place reads as absent rather than as a key,
  /// which is what [virtualKeys] drops.
  late final sshVirtKeys = listProperty<String>(
    'sshVirtKeys',
    defaultValue: VirtualKeyX.defaultOrder.map((e) => e.name).toList(),
    fromObj: _virtKeyNames,
  );

  /// [sshVirtKeys] as keys: [VirtualKeyX.fromNames], the default when nothing
  /// in it is drawable.
  ///
  /// Only what was dropped is written back, and only when something was: the
  /// unknown key is then gone for good, which is the price of not carrying a
  /// name nothing can render. An empty result is a stored value that says
  /// nothing at all, and falls back to the default without being saved over.
  /// [persistRepairs] off reads without writing, for a caller that only wants
  /// to know what is stored.
  List<VirtualKey> virtualKeys({bool persistRepairs = true}) {
    try {
      final names = sshVirtKeys.fetch();
      final keys = VirtualKeyX.fromNames(names);
      if (keys.isEmpty) return VirtualKeyX.defaultOrder;
      if (persistRepairs && keys.length != names.length) {
        sshVirtKeys.put(keys.map((e) => e.name).toList());
      }
      return keys;
    } catch (e, s) {
      Loggers.app.warning('Failed to load sshVirtKeys', e, s);
      return VirtualKeyX.defaultOrder;
    }
  }

  // Only valid on iOS
  late final autoUpdateHomeWidget = propertyDefault(
    'autoUpdateHomeWidget',
    isIOS,
  );

  /// Hide the app's content once it leaves the foreground, so the app
  /// switcher's card does not leave server names or terminal output readable.
  /// Mobile only.
  ///
  /// iOS blurs the window; Android sets `FLAG_SECURE`, which blanks the recents
  /// thumbnail instead — Flutter draws into a `SurfaceView` that no in-process
  /// blur can reach, and a cover that has to render a frame races the system's
  /// capture.
  ///
  /// The native side keeps its own copy — a cold launch can reach the switcher
  /// before Dart has pushed anything — so a change here has to go through
  /// [MethodChans.setPrivacyBlur], and every launch re-pushes.
  late final privacyBlur = propertyDefault('privacyBlur', false);

  /// Whether this app may put a Live Activity on the lock screen at all.
  ///
  /// iOS only, and one switch for every kind rather than one per kind: the user
  /// question is whether this app appears on the lock screen, not which of its
  /// features does. What is behind it today is the terminal session activity;
  /// the monitor status one will sit behind the same switch.
  ///
  /// **Off by default, which is a change of behaviour.** A Live Activity used
  /// to appear whenever a terminal connected, with nothing to stop it. It shows
  /// a server's name and the state of a connection to it, on a screen that is
  /// readable without unlocking the phone, and that is not something to opt
  /// somebody into — least of all silently, on a device they hand to other
  /// people. An install that wants it turns it on once.
  ///
  /// Independent of iOS' own per-app Live Activity permission, which can also
  /// be off: this says whether the app *asks*.
  late final liveActivity = propertyDefault('liveActivity', false);

  /// Servers the watch app may show, by [Spi.id], in display order.
  ///
  /// The watch used to be configured by a list of URLs living only inside the
  /// WCSession application context — invisible to backup and sync, lost on
  /// reinstall, and unrelated to the server list the user actually maintains.
  /// Keeping the selection here makes the app the source of truth and the
  /// context merely the transport. iOS only.
  ///
  /// Read only by the v15 -> v16 migration now, which turns whatever is in it
  /// into [watchExcludedServerIds]. Every monitor server syncs by default.
  ///
  /// TODO: drop with `WatchSelectionToExclusionMigration`.
  late final watchServerIds = listProperty<String>('watchServerIds');

  /// Servers held back from the watch, by [Spi.id].
  ///
  /// The inverse of what came before, and the inversion is the feature: a
  /// server the user adds is on their watch without a second step, which is
  /// what "sync automatically" has to mean. An opt-*in* list is a place to
  /// forget a server, and forgetting one looks exactly like the watch being
  /// broken.
  ///
  /// It exists at all because syncing a server means minting a credential for
  /// it and putting that on a second device. That is worth being able to
  /// refuse per server — the default is what changed, not whether there is a
  /// choice. iOS only.
  late final watchExcludedServerIds = listProperty<String>(
    'watchExcludedServerIds',
  );

  /// Raw Go-compat `/status` URLs typed by hand in builds before the watch
  /// could read a server record.
  ///
  /// Read only by [LegacyStatusUrlsMigration], which empties it and arranges
  /// for the user to be told — a bare address cannot reach the authenticated
  /// API, so there is nothing to convert it into.
  ///
  /// TODO: drop with `LegacyStatusUrlsMigration`.
  late final watchLegacyUrls = listProperty<String>('watchLegacyUrls');

  /// Whether this install still has to be told that its hand-typed `/status`
  /// URLs stopped working.
  ///
  /// Set by [LegacyStatusUrlsMigration] and cleared by the dialog. Persisted
  /// rather than shown from the migration itself, because a migration runs
  /// before there is a screen to show anything on — and a message about a
  /// feature that has gone must not be lost to whichever launch happened to
  /// run the migration.
  late final legacyStatusNoticePending = propertyDefault(
    'legacyStatusNoticePending',
    false,
  );

  /// The timestamp of the most recent `ApplicationExitInfo` already reported.
  ///
  /// Android hands back the same record on every launch until another one
  /// replaces it, and the records carry no id — the timestamp is the only thing
  /// telling two apart. Without this, one crash would raise the prompt on every
  /// launch after it, forever.
  /// Device-local twice over, which takes both the prefix and the flag.
  ///
  /// `updateLastModified: false` because a crash is not an edit: stamping the
  /// sync clock for one would make a phone that merely crashed claim the newer
  /// copy of every setting at the next merge.
  ///
  /// The internal-key prefix because the value must not travel. It is compared
  /// against *this* device's `ApplicationExitInfo.timestamp`, so another
  /// device's — which is simply a different clock reading — arriving here
  /// would silently discard every crash older than it, permanently.
  late final lastExitInfoTs = propertyDefault(
    '${StoreDefaults.prefixKey}lastExitInfoTs',
    0,
    updateLastModified: false,
  );

  /// How much of a crash is uploaded — see `DiagnosticsLevel`.
  ///
  /// Stored by name, never by index: an index changes meaning the moment a
  /// case is inserted, and this value outlives the build that wrote it.
  ///
  /// The default is `defaultDiagnosticsLevel`, `none`: nothing is uploaded
  /// until the user picks a level that uploads, in the intro or in Settings.
  /// A value is stored only by such a pick.
  late final diagnosticsLevel = propertyDefault<DiagnosticsLevel>(
    'diagnosticsLevel',
    defaultDiagnosticsLevel,
    fromObj: (v) => v is String ? DiagnosticsLevel.fromName(v) : null,
    toObj: (v) => v?.name,
  );

  /// The revision of the crash-collection notice this install has seen.
  ///
  /// Its own counter rather than `introVer`, which is set to the *build
  /// number* when an intro completes — so every key in `_builders` is
  /// permanently below it for anyone who has ever seen one, and a newly added
  /// page could never appear. Bumping `kDiagnosticsConsentVer` shows this again,
  /// which is what a change to what is collected would need.
  late final diagnosticsConsentVer = propertyDefault(
    'diagnosticsConsentVer',
    0,
  );

  late final autoCheckAppUpdate = propertyDefault('autoCheckAppUpdate', true);

  /// Width of the list column, wherever one shares the window with what it
  /// opens: the server list, the terminal and file rails, the agent's
  /// history. One width for all of them, so the columns line up between
  /// tabs.
  ///
  /// Remembered because it is a working preference, not a one-off: someone who
  /// widens it to read long server names wants it that way tomorrow too.
  ///
  /// The default is what dragging used to bottom out at. Only new installs see
  /// it — anyone who has dragged a divider has a number of their own stored,
  /// and moving that under them would undo the choice this exists to keep.
  late final paneListWidth = propertyDefault('paneListWidth', 220.0);

  /// Which hand the tab rail is for, where the system keeps a column of its own
  /// bars at one side — iPhone Duo. The rail stands in that column when it is
  /// on this hand's side, as the system's own bars do; otherwise it is where
  /// it is on every other device. Right by default: the column is on the right
  /// unless the window is the left one of two.
  late final rightHanded = propertyDefault('rightHanded', true);

  /// Whether that column is folded away entirely.
  ///
  /// Shared with [paneListWidth] for the same reason: one answer for every
  /// list-beside-content layout, so folding the column on one tab does not
  /// leave the next tab looking like it forgot.
  ///
  /// Separate from the width rather than a width of zero. Zero is not a width
  /// any drag can produce, so storing it there would mean every reader had to
  /// know that one value means something else — and unfolding would have
  /// nowhere to find the width to go back to.
  late final paneListCollapsed = propertyDefault('paneListCollapsed', false);

  /// Whether use `rm -r` to delete directory on SFTP
  late final sftpRmrDir = propertyDefault('sftpRmrDir', false);

  /// Only valid on iOS / Android / Windows
  late final useBioAuth = propertyDefault('useBioAuth', false);

  /// Delay to lock the App with BioAuth, in seconds.
  /// Set to `0` to disable this feature.
  late final delayBioAuthLock = propertyDefault('delayBioAuthLock', 0);

  /// The performance of highlight is bad
  late final editorHighlight = propertyDefault('editorHighlight', true);

  /// Open SFTP with last viewed path
  late final sftpOpenLastPath = propertyDefault('sftpOpenLastPath', true);

  /// Whether the SFTP browser lists directories before files.
  late final sftpShowFoldersFirst = propertyDefault(
    'sftpShowFoldersFirst',
    true,
  );

  /// List entries whose name starts with a dot.
  ///
  /// Off, because the common case is looking for something you put there. Not
  /// per-backend: someone who wants to see `.ssh` on a server wants to see
  /// `.config` on this device too.
  late final showHiddenFiles = propertyDefault('showHiddenFiles', false);

  /// Whether to show the warning before suspending a process.
  late final showSuspendTip = propertyDefault('showSuspendTip', true);

  /// Whether collapse UI items by default
  late final collapseUIDefault = propertyDefault('collapseUIDefault', true);

  /// Whether the Agent may run commands on this device.
  ///
  /// Off until asked for, unlike a configured server. A server was added
  /// deliberately and is somewhere else; this machine is where the app's own
  /// stores, private keys and keychain live, and nobody opted into a model
  /// touching those by adding a server.
  ///
  /// Device-local — see [deviceLocalKeys]: this is what the app will let a
  /// model do to this machine, and a restore should not carry it.
  late final agentLocalExec = propertyDefault('agentLocalExec', false);

  /// The device-local MCP token registry path and listener state.
  late final appMcp = property<({bool enabled, String path, String listen})>(
    'appMcp',
    fromObj: (raw) => switch (raw) {
      {'enabled': bool enabled, 'path': String path, 'listen': String listen} =>
        (enabled: enabled, path: path, listen: listen),
      // TODO(migration): remove after builds with loopback-only MCP settings retire.
      {'enabled': bool enabled, 'path': String path} when !raw.containsKey('listen') =>
        (enabled: enabled, path: path, listen: '127.0.0.1:49762'),
      _ => null,
    },
    toObj: (value) => value == null ? null : {'enabled': value.enabled, 'path': value.path, 'listen': value.listen},
  );

  /// Whether secrets in what the Agent sends a model are replaced first. On
  /// by default: a server's output is full of credentials nobody meant to
  /// paste, and the model is somebody else's endpoint.
  late final agentRedact = propertyDefault('agentRedact', true);

  /// Built-in redaction kinds switched off, by the name their placeholders
  /// carry. Empty keeps every one.
  late final agentRedactOff = propertyDefault<List<String>>(
    'agentRedactOff',
    const [],
    fromObj: stringList,
  );

  /// Rules of the user's own, each `{pattern, group, name}`, as the
  /// redaction layer takes them.
  late final agentRedactRules = propertyDefault<List<Map<String, Object?>>>(
    'agentRedactRules',
    const [],
    fromObj: (raw) => [
      if (raw is List)
        for (final r in raw)
          if (r is Map) r.map((k, v) => MapEntry(k.toString(), v)),
    ],
  );

  /// Values a rule never replaces, whatever it matches.
  late final agentRedactAllow = propertyDefault<List<String>>(
    'agentRedactAllow',
    const [],
    fromObj: stringList,
  );

  /// [raw]'s non-empty strings, whatever else it holds.
  static List<String> stringList(Object? raw) => [
    if (raw is List)
      for (final v in raw)
        if (v is String && v.isNotEmpty) v,
  ];

  /// Settings that describe *this device* rather than a preference worth
  /// carrying to another one, so a backup neither exports nor restores them.
  ///
  /// Both are answers to "what may this machine do", and a backup file does not
  /// know which machine it is being read on.
  ///
  /// [agentLocalExec]'s doc says a restore of a provider configuration must not
  /// carry it, and until this existed it did: the key is an ordinary settings
  /// row, so exporting on a machine where the Agent had been let loose and
  /// restoring on a phone turned it on there with nothing said.
  ///
  /// [liveActivity] the same, one screen out. It decides whether a server's
  /// name and the state of a connection to it are readable without unlocking,
  /// so restoring a phone's backup onto a second phone would start putting
  /// them on that phone's lock screen without anyone deciding it. It is also
  /// iOS-only, which makes the other direction wrong too: a backup taken on
  /// Android carries the untouched default and would switch it off on an iPhone
  /// that had it on.
  ///
  /// Handled beside the internal keys rather than by giving them internal
  /// names, so an install that has already answered the question keeps its
  /// answer instead of being quietly reset by a rename.
  static const deviceLocalKeys = {
    'agentLocalExec',
    'appMcp',
    'liveActivity',
    // Whether the app switcher card blurs this device's content: the same
    // "readable without unlocking" question as `liveActivity`, answered about
    // this machine's screen, not a preference worth carrying.
    'privacyBlur',
    // Whether this device keeps key passphrases: one that does not neither
    // sends nor takes them (`SyncCategory.passphrases`).
    'rememberKeyPassphrase',
    // Where this device installed the selected theme, and its background
    // inside that: the backup carries the themes themselves (`themes`), and a
    // restore points these at this device's copy — `ThemeBackup.reselect`.
    'appThemePackage',
    'appBackgroundPath',
    // This device's copy of a picked file; the file syncs (`PickedFiles`).
    'appCustomBackgroundPath',
    'appImportedFontPath',
    'themeStoreCache',
    // What this device's themes directory holds, like `appThemePackage`.
    // TODO: remove with the key; no theme is bundled any more, it only
    // records the ones seeded before.
    'bundledThemesSeeded',
    // The rootfs manifest this device last verified: a cache, re-verified
    // when read.
    'rootfsManifestSerial',
    'rootfsManifestCache',
    'rootfsManifestCacheSig',
    // The build this install last ran: another device's newer one makes
    // `migrateBuildFeatures` skip the upgrade it gates.
    'lastVer',
    // What this install has been shown or asked.
    'introVer',
    // TODO(migration): drop with removeRetiredKeys once no supported build writes `featureIntroVer`.
    'featureIntroVer',
    'diagnosticsConsentVer',
    // The App Store build's, retired: an older build still writes it, and it
    // stays on that device.
    // TODO(migration): drop once no supported build writes `dmgTipBuild`.
    'dmgTipBuild',
    'legacyStatusNoticePending',
    'firstTimeReadSSHCfg',
    // This device's copy of a picked file, as above.
    'fontPath',
    'sshBgImage',
    // This device's screen, hardware and network.
    'windowState',
    'launchAtLogin',
    'startMinimized',
    'agentShell',
    'terminalShell',
    'useBioAuth',
    'delayBioAuthLock',
    'bgRun',
    // A profile installed on this device, and the network it is on.
    'linuxProfile',
    'linuxDns',
    // Local interactive shell path on this machine: OS- and host-specific.
    'localShell',
    // Sized for this device's screen: a phone's and a desktop's differ.
    'textFactor',
    'termFontSize',
    'editorFontSize',
    'paneListWidth',
    'paneListCollapsed',
    'fullScreen',
    'rightHanded',
    // Local plugin usage frequencies, installation order, card placements,
    // and catalog URL (placements + catalog URL sync under `SyncCategory.plugins`).
    'pluginCardPlacements',
    'pluginUsageCounts',
    'pluginInstallOrder',
    'pluginCustomCatalogUrl',
    'pluginAllowedServers',
    'pluginStateUpdatedAtMs',
  };

  /// [deviceLocalKeys]: neither stamped nor counted — a change to one is not
  /// an edit a sync moves, and stamping it moved [Stores.lastModTime]
  /// (`windowState` on every resize) and with it a whole sync and upload.
  @override
  bool isDeviceLocalKey(String key) => deviceLocalKeys.contains(key);

  /// The floating Agent's placement and size, as one row.
  ///
  /// Eight keys before this. See [FloatShellConfig] for the nesting and
  /// [FloatShellProps] for the [FieldProp]s onto it.
  late final agentShell = FloatShellProps(
    propertyDefault<FloatShellConfig>(
      'agentShell',
      const FloatShellConfig(),
      fromObj: (raw) => raw is Map
          ? FloatShellConfig.fromJson(Map<String, dynamic>.from(raw))
          : null,
      toObj: (val) => val?.toJson(),
    ),
  );

  /// The floating terminal's placement and size. Same shape, own row.
  ///
  /// Two defaults differ from the Agent's, and both are about not landing on
  /// top of it. The window is wider and shorter because a terminal is measured
  /// in columns and a conversation in messages; the pill sits higher up the
  /// edge, which is the only thing that keeps two collapsed panels apart on a
  /// phone, where the position is the whole of what tells them apart.
  late final terminalShell = FloatShellProps(
    propertyDefault<FloatShellConfig>(
      'terminalShell',
      const FloatShellConfig(
        window: FloatShellWindow(width: 560, height: 400),
        pill: FloatShellPill(y: 0.38),
      ),
      fromObj: (raw) => raw is Map
          ? FloatShellConfig.fromJson(Map<String, dynamic>.from(raw))
          : null,
      toObj: (val) => val?.toJson(),
    ),
  );

  late final serverFuncBtns = listProperty<String>(
    'serverBtns',
    defaultValue: ServerFuncBtn.defaultNames,
    // Tolerates the `Enum.index` list this used to hold, which a device on an
    // older build still syncs over. Tagged rows carry their layout provenance;
    // bare legacy rows remain readable for old backups and post-feature
    // indices 9 and 10 continue to use the current layout.
    fromObj: ServerFuncBtn.namesFromStored,
    toObj: ServerFuncBtn.toStored,
  );

  /// Whether container commands use Podman instead of Docker.
  late final usePodman = propertyDefault('usePodman', false);

  /// Whether to try `sudo` when running container commands.
  late final containerTrySudo = propertyDefault('containerTrySudo', true);

  /// Whether to retain the previous server status after a refresh error.
  late final keepStatusWhenErr = propertyDefault('keepStatusWhenErr', false);

  /// Whether to collect container resource statistics.
  late final containerParseStat = propertyDefault('containerParseStat', true);

  /// Whether to refresh container status automatically.
  late final containerAutoRefresh = propertyDefault(
    'containerAutoRefresh',
    true,
  );

  /// Whether the strip above the server list is shown: the overview over the
  /// grid, and the row of servers it turns into over an open one.
  late final serverOverview = propertyDefault('serverOverview', true);

  /// Remerber pwd in memory
  /// Used for [SheetX.showPwdSheet]
  late final rememberPwdInMem = propertyDefault('rememberPwdInMem', true);

  /// SSH terminal theme mode (followApp / light / dark).
  late final termTheme = propertyDefault<TerminalThemeMode>(
    'termTheme',
    TerminalThemeMode.followApp,
    fromObj: TerminalThemeMode.fromStored,
    toObj: (v) => v?.name,
  );

  /// The selected terminal palette id for light terminal appearance.
  ///
  /// Unknown ids fall back to the built-in ServerBox palette at use time.
  late final termPaletteLightId = propertyDefault(
    'termPaletteLightId',
    kDefaultTerminalPaletteId,
  );

  /// The selected terminal palette id for dark terminal appearance.
  ///
  /// Unknown ids fall back to the built-in ServerBox palette at use time.
  late final termPaletteDarkId = propertyDefault(
    'termPaletteDarkId',
    kDefaultTerminalPaletteId,
  );

  /// When true and the terminal's light/dark mode matches the app's, paint
  /// the terminal on the app's scaffold background instead of the palette's
  /// own background color.
  late final termFollowAppBg = propertyDefault('termFollowAppBg', false);

  /// Imported terminal palettes, stored as ServerBox palette JSON objects.
  ///
  /// Theme packages (`.fsbt`) do not carry or change these: they style the
  /// app, not the terminal's ANSI colors.
  late final termPaletteCustom = propertyDefault<List<Map<String, Object?>>>(
    'termPaletteCustom',
    const [],
    fromObj: _mapList,
  );
  late final lastVer = propertyDefault('lastVer', 0);

  /// Layout version of this device's local storage — see [SchemaVersion].
  ///
  /// Defaults to 2, not 0: storage that predates versioning is, by definition,
  /// whatever the last unversioned release wrote, and that is v2 (Spi with a
  /// flat SSH layout plus `monitorHttp`). A fresh install overwrites this with
  /// [SchemaVersion.current] before any migration runs.
  ///
  /// An **internal** key, so `getAllMap` leaves it out of a backup and `clear`
  /// leaves it alone. Under a plain key it travelled: restoring a backup taken
  /// on a device still on the previous release wrote that device's version
  /// back, and the next launch found a version with no migration registered for
  /// it and threw `SchemaTooNewException`'s counterpart — a `StateError` that
  /// nothing catches.
  ///
  /// Being internal also means it never stamps `lastUpdateTs`, which it must
  /// not: it describes this device's storage, so counting a migration writing
  /// it as a user edit would make a device that has only just upgraded claim
  /// the newer copy of everything at the next sync.
  ///
  /// TODO: drop `schemaVersion` from `removeRetiredKeys` once no install can
  /// still carry the plain-key copy this replaced.
  late final schemaVersion = propertyDefault(
    '${StoreDefaults.prefixKey}schemaVersion',
    2,
    updateLastModified: false,
  );

  /// The lowest [SchemaVersion.current] that reads this storage as it is
  /// ([SchemaVersion.minReader]), recorded by the build that last migrated it.
  /// 0 when no build has: nothing older reads it. Internal, as [schemaVersion].
  late final schemaMinReader = propertyDefault(
    '${StoreDefaults.prefixKey}schemaMinReader',
    0,
    updateLastModified: false,
  );

  /// Hide title bar on desktop
  late final hideTitleBar = propertyDefault('hideTitleBar', isDesktop);

  late final editorSoftWrap = propertyDefault('editorSoftWrap', isIOS);

  late final sshTermHelpShown = propertyDefault('sshTermHelpShown', false);

  /// Whether the walkthrough over the virtual keys has run.
  ///
  /// Separate from [sshTermHelpShown], which gates a dialog about the terminal
  /// body and is the only guidance a desktop gets — there are no virtual keys
  /// there to walk through.
  late final virtualKeyIntroShown = propertyDefault('virtKeyIntroShown', false);

  /// How many rows of virtual keys the terminal shows at once, 0 for all.
  ///
  /// Rows past that go on a page of their own, swiped sideways. It replaced a
  /// switch meaning "one row, scrolled sideways", which is this set to 1 —
  /// with the difference that a swipe now lands on whole rows rather than
  /// leaving the row halfway between two keys. See [VirtKeyRowsMigration].
  late final virtualKeyRows = propertyDefault('virtKeyRows', 0);

  /// general wake lock
  late final generalWakeLock = propertyDefault('generalWakeLock', false);

  /// ssh page
  late final sshWakeLock = propertyDefault('sshWakeLock', true);

  /// Keep the passphrases of encrypted private keys, so they are not asked
  /// for again after a restart. See `KeyPassphrases`.
  late final rememberKeyPassphrase = propertyDefault(
    'rememberKeyPassphrase',
    true,
  );

  /// Notify when a program in a terminal out of sight is waiting for the
  /// user, finishes or fails (OSC 7501, OSC 9;4), or a long command ends
  /// (OSC 133).
  late final programStatusAlerts = propertyDefault('programStatusAlerts', true);

  /// The server's CPU, memory, network and disk under its terminal — see
  /// `TerminalMetricsBar`.
  late final termMetricsBar = propertyDefault('termMetricsBar', false);

  /// Template for the first line of the unified terminal AppBar title — see
  /// [TerminalTitleFormat].
  late final termTitleFormat = propertyDefault(
    'termTitleFormat',
    TerminalTitleFormat.defaultTemplate,
  );
  late final sshBgImage = propertyDefault('sshBgImage', '');
  late final sshBgOpacity = propertyDefault('sshBgOpacity', 0.3);
  late final sshBlurRadius = propertyDefault('sshBlurRadius', 0.0);

  /// fmt: https://example.com/{DIST}-{BRIGHT}.png
  late final serverLogoUrl = propertyDefault('serverLogoUrl', '');

  late final betaTest = propertyDefault('betaTest', false);

  /// For desktop only.
  /// Record the position and size of the window.
  /// Stored as an object, not as a string holding one.
  ///
  /// `SqliteStore.set` encodes whatever `toObj` returns, so returning an
  /// already-encoded string got it encoded a second time and the `value`
  /// column held `"{\"size\":{\"width\":1324.0,...}}"`. Twice the bytes, and
  /// the raw settings editor could only show it as one escaped line instead of
  /// a value with fields.
  ///
  /// No migration: `WindowStateListener` writes on every move and resize, so
  /// the row rewrites itself the first time the window is touched. The string
  /// branch below is what reads it until then.
  late final windowState = property<WindowState>(
    'windowState',
    fromObj: (raw) => switch (raw) {
      // TODO: delete the string branch once no install can still hold one.
      final String s => WindowState.fromJson(
        jsonDecode(s) as Map<String, dynamic>,
      ),
      final Map<Object?, Object?> m => WindowState.fromJson(
        Map<String, dynamic>.from(m),
      ),
      _ => null,
    },
    toObj: (state) => state?.toJson(),
  );

  late final introVer = propertyDefault('introVer', 0);

  late final letterCache = propertyDefault('letterCache', false);

  /// Remote editor command used in the SSH terminal, such as `$EDITOR` or
  /// `vim`. Leave empty to use the local GUI editor.
  late final sftpEditor = propertyDefault('sftpEditor', '');

  /// Close the editor after saving
  late final closeAfterSave = propertyDefault('closeAfterSave', false);

  /// Whether to read SSH config from ~/.ssh/config on first time
  late final firstTimeReadSSHCfg = propertyDefault('firstTimeReadSSHCfg', true);

  /// The workspace layouts saved as templates, as JSON; empty for the
  /// built-in ones — see `WorkspaceTemplates`.
  late final workspaceTemplates = propertyDefault('workspaceTemplates', '');

  /// The keyboard shortcuts changed from their defaults, keyed
  /// `platform:command` (`mac:ws.splitRight`) to the chord, an empty string
  /// for one removed — see `Keybindings`.
  ///
  /// Keyed by platform as well as command because a backup restored on
  /// another kind of machine should not carry a Mac's chords onto a PC.
  late final keybindings = propertyDefault<Map<String, String>>(
    'keybindings',
    const {},
    // Decoded JSON is a `Map<String, dynamic>`, which is not this type.
    fromObj: (raw) {
      if (raw is! Map) return <String, String>{};
      return {
        for (final e in raw.entries)
          if (e.value is String) e.key.toString(): e.value as String,
      };
    },
  );

  /// The connection count (`2/4`) on the server tab (#1637).
  late final serverTabConnBadge = propertyDefault('serverTabConnBadge', true);

  /// Tabs at home page
  ///
  /// [AppTab.defaultOrder] rather than `AppTab.values`: the two differ, and
  /// the difference is which tab the bar has room for.
  late final homeTabs = listProperty(
    'homeTabs',
    defaultValue: AppTab.defaultOrder,
    fromObj: AppTab.parseAppTabsFromObj,
    toObj: (val) {
      return val?.map((e) => e.name).toList() ?? [];
    },
  );

  /// What `{DIST}` expands to, for a distribution whose file is named
  /// something else wherever the marks are hosted.
  ///
  /// Keyed by `Dist`'s own case name, which is the value `{DIST}` carries by
  /// default. Absent means "use the case name", so this holds only the
  /// disagreements — an empty map is the normal state.
  ///
  /// It exists because there is no correct table to ship. The names belong to
  /// whichever collection the user pointed at: font-logos calls Arch
  /// `archlinux` and RHEL `redhat`, another set will call them something else,
  /// and a table baked in here would be right for one of them and wrong for
  /// the rest. Edited by hand in the settings' key-value editor.
  late final distNameMap = propertyDefault<Map<String, String>>(
    'distNameMap',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        return raw.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
      }
      return <String, String>{};
    },
  );

  /// Per-plugin server-detail card placement overrides, keyed by plugin ID
  /// (`'inline'`, `'card'`, or `'hidden'`). Absent entries follow the plugin
  /// manifest's declared `cardSlot` (`inline` when a host slot is declared,
  /// otherwise `card`).
  late final pluginCardPlacements = propertyDefault<Map<String, String>>(
    'pluginCardPlacements',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        const valid = {'inline', 'card', 'hidden'};
        return <String, String>{
          for (final entry in raw.entries)
            if (valid.contains(entry.value?.toString().trim()))
              entry.key.toString(): entry.value.toString().trim(),
        };
      }
      return <String, String>{};
    },
  );

  /// Custom plugin catalog JSON URL (empty string means official catalog).
  /// Synced under `SyncCategory.plugins` via `BackupV2.plugins`.
  late final pluginCustomCatalogUrl = propertyDefault<String>(
    'pluginCustomCatalogUrl',
    '',
  );

  /// Monotonic local edit timestamp for `SyncCategory.plugins` dirty checks.
  late final pluginStateUpdatedAtMs = propertyDefault<int>(
    'pluginStateUpdatedAtMs',
    0,
  );

  /// Per-plugin allowed server IDs on this device. Absent entry allows all
  /// servers; an explicit empty list denies all servers. Kept device-local so
  /// restrictions are never weakened unexpectedly by sync.
  late final pluginAllowedServers = propertyDefault<Map<String, List<String>>>(
    'pluginAllowedServers',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        return <String, List<String>>{
          for (final entry in raw.entries)
            if (entry.value is List)
              entry.key.toString(): [
                for (final v in entry.value as List)
                  if (v is String && v.isNotEmpty) v,
              ],
        };
      }
      return <String, List<String>>{};
    },
  );

  /// Open count per plugin ID used by the plugin picker sheet's "Frequent" sort.
  late final pluginUsageCounts = propertyDefault<Map<String, int>>(
    'pluginUsageCounts',
    const {},
    fromObj: (raw) {
      if (raw is Map) {
        final out = <String, int>{};
        for (final entry in raw.entries) {
          final key = entry.key.toString().trim();
          if (key.isEmpty) continue;
          final v = entry.value;
          final n = v is num
              ? (v.isFinite ? v.toInt() : null)
              : int.tryParse(v?.toString() ?? '');
          if (n != null && n > 0) {
            out[key] = n;
          }
        }
        return out;
      }
      return <String, int>{};
    },
  );

  /// Ordered list of plugin IDs capturing installation order for the plugin
  /// picker sheet's "Installed" sort.
  late final pluginInstallOrder = propertyDefault<List<String>>(
    'pluginInstallOrder',
    const [],
    fromObj: (raw) {
      final seen = <String>{};
      return [
        for (final id in stringList(raw))
          if (seen.add(id)) id,
      ];
    },
  );

  /// Active sort mode for the plugin picker sheet (`frequent`, `installed`,
  /// or `name`).
  late final pluginSheetSort = propertyDefault<String>(
    'pluginSheetSort',
    'frequent',
    fromObj: (raw) {
      const valid = {'frequent', 'installed', 'name'};
      final s = raw?.toString().trim();
      return valid.contains(s) ? s! : 'frequent';
    },
  );

  /// Whether the plugin picker sheet's current sort direction is descending.
  late final pluginSheetSortDesc = propertyDefault<bool>(
    'pluginSheetSortDesc',
    true,
  );

  /// Where the small mark beside a server's name is fetched from.
  ///
  /// Separate from [serverLogoUrl], which is the large image on a server's own
  /// page, because the two are different pictures: artwork that reads at full
  /// width is a smudge at 20px, and an icon that works at 20px is lost on a
  /// detail page. Both take `{DIST}` and `{BRIGHT}`.
  ///
  /// Empty means the marks shipped with the app are used where there are any,
  /// and the fallback icon everywhere else. See [showDistMark] for the switch
  /// that governs whether any of it is drawn at all.
  late final serverMarkUrl = propertyDefault('serverMarkUrl', '');

  /// Whether to draw a mark beside a server's name at all.
  ///
  /// **Off by default.** Five distributions' logos ship with the app and the
  /// rest fall back to an icon, so this is the difference between a column of
  /// marks and no column — not, as an earlier version of it was, a second gate
  /// over an address that was already blank. Turning it on shows the terms
  /// first; turning it off is agreement to nothing and asks nothing.
  ///
  /// Off means *nothing*, not a blank of the same size: the callers ask for
  /// `distIcon(...)`, which answers null, and leave the slot out entirely.
  ///
  /// A new key rather than the old `showDistIcon`, which defaulted to on and
  /// would have carried that answer past the terms for anyone who had it
  /// stored. TODO: the old key sits unread in the `setting` table on installs
  /// that wrote it; nothing looks at it.
  late final showDistMark = propertyDefault('showDistMark', false);

  /// Hide port forward beta warning
  late final portForwardBetaWarned = propertyDefault(
    'portForwardBetaWarned',
    false,
  );

  /// Whether the one-off guide over the tab strip has been shown.
  ///
  /// The bulk actions there open on a long press or a right-click, and neither
  /// leaves a mark on screen — nothing about the strip says the menu exists.
  /// A version flag would show it again after every update; what is wanted is
  /// once per install, so this is set the first time it is dismissed and never
  /// read again.
  late final navTabMenuGuided = propertyDefault('navTabMenuGuided', false);

  /// The highest rootfs-manifest serial this device has accepted.
  ///
  /// A signature stays valid for as long as the key does, so verifying one
  /// does not make it current. Refusing a serial below this is what stops an
  /// old signed manifest being replayed to pin a device to a rootfs whose
  /// problems are known.
  ///
  /// Device-local bookkeeping, so it does not stamp the sync clock: which
  /// manifest a phone has seen is not an edit anyone made.
  late final rootfsManifestSerial = propertyDefault(
    'rootfsManifestSerial',
    0,
    updateLastModified: false,
  );

  /// The last manifest that verified, and its signature, base64.
  ///
  /// Both, because the cache is re-verified when it is read rather than
  /// trusted for having once been verified — it sits in app storage, and
  /// re-checking 64 bytes costs nothing next to believing whatever is there.
  late final rootfsManifestCache = propertyDefault(
    'rootfsManifestCache',
    '',
    updateLastModified: false,
  );
  late final rootfsManifestCacheSig = propertyDefault(
    'rootfsManifestCacheSig',
    '',
    updateLastModified: false,
  );

  /// Hide the Linux beta warning, which is asked before an install.
  ///
  /// Separate from [portForwardBetaWarned] rather than one flag for every beta
  /// feature: dismissing the warning on one says nothing about having read the
  /// other, and the two are not the same risk.
  late final linuxBetaWarned = propertyDefault('linuxBetaWarned', false);

  late final sshPageSortBy = propertyDefault<String>(
    'sshPageSortBy',
    ServerPickerSortField.name.name,
    // TODO: remove once no device syncs legacy int indices.
    fromObj: (obj) => ServerPickerSortField.fromStored(obj).name,
  );
  late final sshPageSortAsc = propertyDefault('sshPageSortAsc', true);

  /// The remote desktop server picker has the terminal picker's four orders,
  /// but keeps its own choice so changing tabs does not change the ordering.
  late final remoteDesktopSortBy = propertyDefault<String>(
    'remoteDesktopSortBy',
    ServerPickerSortField.name.name,
    // TODO: remove once no device syncs legacy int indices.
    fromObj: (obj) => ServerPickerSortField.fromStored(obj).name,
  );
  late final remoteDesktopSortAsc = propertyDefault(
    'remoteDesktopSortAsc',
    true,
  );

  /// Whether to automatically start/attach tmux on SSH connect.
  late final tmuxAuto = propertyDefault('tmuxAuto', false);

  /// Whether to show the tmux session selector dialog on connect.
  late final tmuxShowSelector = propertyDefault('tmuxShowSelector', true);

  /// Default tmux session name. Empty string means use 'server_box'.
  late final tmuxSessionName = propertyDefault('tmuxSessionName', '');

  /// Which reading each server's card draws in full, by server id.
  ///
  /// Per server because the answer is: a database is watched for its disk and
  /// a build box for its CPU. Carried into the detail page as well, so picking
  /// a row on the card and picking one on the page are the same choice — which
  /// is the whole reason the card and the page are one structure.
  ///
  /// A kind's `name`, never its index: a case inserted into
  /// `ServerMetricKind` would silently repoint every stored choice.
  late final serverCardMetric = propertyDefault<Map<String, String>>(
    'serverCardMetric',
    const {},
    fromObj: (obj) => Map<String, String>.from(obj as Map),
  );

  /// Whether a server's card has its rows unfolded, for the servers somebody
  /// has said so about, by [Spi.id].
  ///
  /// A card with no entry rests at what [collapseUIDefault] says, which is
  /// what makes that setting a default rather than a starting value: a server
  /// added tomorrow follows it without anything being written, and so does
  /// every card nobody has touched when the setting is changed.
  ///
  /// Per server for the reason [serverCardMetric] is: the two machines worth
  /// keeping open on a page of forty are not the same two for everybody.
  late final serverCardExpandedOverride = propertyDefault<Map<String, bool>>(
    'serverCardExpandedOverride',
    const {},
    fromObj: (obj) => Map<String, bool>.from(obj as Map),
  );

  /// How much of each server the list shows, by tag.
  ///
  /// Per tag because a tag is a set of machines: `#prod` with forty in it and
  /// `#local` with two want different answers. The empty key is "all", which
  /// is the set the app opens on.
  ///
  /// A [ServerListDensity]'s `name`, and absent means `auto` — so an install
  /// that has never chosen follows the count rather than a stored guess.
  late final serverListDensity = propertyDefault<Map<String, String>>(
    'serverListDensity',
    const {},
    fromObj: (obj) => Map<String, String>.from(obj as Map),
  );

  /// Visual layout style of the Status tab (`bento` or `crisp`).
  late final statusLayoutStyle = propertyDefault('statusLayoutStyle', 'bento');

  /// Primary metric shown in Status grid tiles (`cpu`, `mem`, `disk`, `temp`).
  late final serverGridMetric = propertyDefault('serverGridMetric', 'cpu');

  /// How the list is ordered, by tag — the same shape, and the same empty key
  /// for "all", as [serverListDensity].
  ///
  /// Per tag for the reason the density is: `#prod` with forty in it wants to
  /// be read busiest-first, and `#local` with two wants the arrangement it was
  /// given. One field and one direction, written `<field>:<asc|desc>` — a bare
  /// field name reads as ascending.
  late final serverListSort = propertyDefault<Map<String, String>>(
    'serverListSort',
    const {},
    fromObj: (obj) => Map<String, String>.from(obj as Map),
  );

  /// Whether the list is cut into sections, by tag.
  ///
  /// A string rather than a bool because what it names is what the sections
  /// are cut by: `tag` today, and absent is one list. A second answer — by
  /// status, say — is then a value rather than a second setting.
  ///
  /// Only ever means anything under the empty key: inside `#prod` every
  /// machine is in `#prod`, so grouping by tag there is one section. It is
  /// stored per tag anyway, because a setting that is remembered in one place
  /// and forgotten in another is the harder thing to explain.
  late final serverListGroup = propertyDefault<Map<String, String>>(
    'serverListGroup',
    const {},
    fromObj: (obj) => Map<String, String>.from(obj as Map),
  );

  /// Ordered persisted tag definitions (`{name, enabled}`) for the server tab
  /// (covering servers, BMC targets, and uptimer monitors).
  late final serverTagRegistry = propertyDefault<List<Map<String, Object?>>>(
    'serverTagRegistry',
    const [],
    fromObj: _mapList,
  );

  /// Persists any tags in [rawNames] that are not yet in [serverTagRegistry],
  /// stamping the setting for cross-device sync and notifying listeners.
  void ensureServerTagsRegistered(Iterable<String> rawNames) {
    final stored = [
      for (final item in serverTagRegistry.fetch()) ?TagEntry.fromJson(item),
    ];
    final storedNames = {for (final e in stored) e.name};
    final sanitized = <String>[];
    var needsPersist = false;
    for (final raw in rawNames) {
      final name = sanitizeTagName(raw);
      if (name.isEmpty) continue;
      sanitized.add(name);
      if (!storedNames.contains(name)) needsPersist = true;
    }
    if (!needsPersist) return;
    final next = reconcileTagEntries(stored, sanitized);
    serverTagRegistry.put([for (final e in next) e.toJson()]);
  }

  /// Whether the built-in "Ungrouped" filter entry is shown on the server tab.
  late final serverShowUngroupedTag = propertyDefault(
    'serverShowUngroupedTag',
    true,
  );

  /// Ordered persisted tag definitions (`{name, enabled}`) for snippets.
  late final snippetTagRegistry = propertyDefault<List<Map<String, Object?>>>(
    'snippetTagRegistry',
    const [],
    fromObj: _mapList,
  );

  /// Whether the built-in "Ungrouped" filter entry is shown on the snippet tab.
  late final snippetShowUngroupedTag = propertyDefault(
    'snippetShowUngroupedTag',
    true,
  );

  static List<Map<String, Object?>> _mapList(Object? raw) => [
    if (raw is List)
      for (final r in raw)
        if (r is Map) r.map((k, v) => MapEntry(k.toString(), v)),
  ];

  /// Migrates per-tag server list preferences (density, sort, grouping) when a
  /// tag is renamed from [from] to [to].
  void renamePerTagServerPrefs(String from, String to) {
    if (from.isEmpty || to.isEmpty || from == to) return;
    for (final prop in [serverListDensity, serverListSort, serverListGroup]) {
      final map = Map<String, String>.from(prop.fetch());
      if (!map.containsKey(from)) continue;
      final value = map.remove(from)!;
      map.putIfAbsent(to, () => value);
      prop.put(map);
    }
  }

  /// Removes per-tag server list preferences when [tag] is deleted.
  void removePerTagServerPrefs(String tag) {
    if (tag.isEmpty) return;
    for (final prop in [serverListDensity, serverListSort, serverListGroup]) {
      final map = Map<String, String>.from(prop.fetch());
      if (map.remove(tag) != null) {
        prop.put(map);
      }
    }
  }

  /// Whether the globe exists at all.
  ///
  /// On by default, and off is a real off: no button in the server tab, no
  /// asset read, no name resolved, no request made. That is worth stating
  /// because the two things below it are separate switches and neither of them
  /// is what turns the feature off.
  late final globeEnabled = propertyDefault('globeEnabled', true);

  /// Whether the server tab is currently showing the globe.
  ///
  /// A view over the list, stored the same way the sort order is and for the
  /// same reason: reopening the app on the grid after having chosen the globe
  /// reads as the choice not having taken. Distinct from [globeEnabled], which
  /// is whether the choice exists.
  late final serverPageGlobe = propertyDefault('serverPageGlobe', false);

  // `geoShards`, `geoShardEndpoint` and `geoCacheLimit` were all here and are
  // all retired below. Each existed because the data was fetched a shard at a
  // time: a switch to consent to those requests, an endpoint to send them
  // somewhere else, and a cap on what they could accumulate. One download
  // answers all three — having the file is the consent, there is nothing an
  // endpoint could improve about a request that discloses nothing, and one
  // copy that replaces itself cannot accumulate.

  /// Whether the guide pointing at the globe button has been shown.
  ///
  /// Once per install, like [navTabMenuGuided] — the globe is a way of viewing
  /// a list that already looks finished, so nothing on the server tab suggests
  /// the button changes anything until it is pressed.
  late final globeGuided = propertyDefault('globeGuided', false);

  /// Whether the remote desktop viewer's walkthrough has been shown.
  ///
  /// Once per install. On a touch screen the canvas is a touchpad — one
  /// finger moves the pointer rather than clicking where it lands — and
  /// nothing on screen says so, nor that two fingers right-click and scroll.
  late final remoteDesktopGuided = propertyDefault(
    'remoteDesktopGuided',
    false,
  );

  /// How long a remote session stays connected once it is off screen, in
  /// seconds; 0, the default, keeps it until it is closed. See
  /// `SessionKeepAlive`.
  ///
  /// Seconds rather than an index into the choices the settings row offers,
  /// so that changing those choices never changes what a stored value means.
  late final remoteSessionIdleTimeout = propertyDefault(
    'remoteSessionIdleTimeout',
    0,
    fromObj: (obj) => obj is int && obj >= 0 ? obj : null,
  );

  /// Copies pre-per-tag `serverPageSortBy` / `serverPageSortAsc` into
  /// `serverListSort['']` when absent, then removes the retired keys.
  ///
  /// Idempotent; called by both [removeRetiredKeys] at startup and backup
  /// restores so restored legacy sort choices take effect immediately.
  /// Returns true when `serverListSort` was updated.
  bool migrateLegacyServerSort() {
    final rawSortBy = get<Object>('serverPageSortBy');
    final rawSortAsc = get<Object>('serverPageSortAsc');
    if (rawSortBy == null && rawSortAsc == null) return false;
    var updated = false;
    final current = Map<String, String>.from(serverListSort.fetch());
    if (!current.containsKey('')) {
      final field = ServerSortField.fromStored(rawSortBy);
      final ascending = field.directional ? rawSortAsc != false : true;
      current[''] = '${field.name}:${ascending ? 'asc' : 'desc'}';
      set(serverListSort.key, current, updateLastUpdateTsOnSet: false);
      updated = true;
    }
    remove('serverPageSortBy', updateLastUpdateTsOnRemove: false);
    remove('serverPageSortAsc', updateLastUpdateTsOnRemove: false);
    return updated;
  }

  /// Removes settings for UI choices that no longer exist. Idempotent so old
  /// installs are cleaned without another migration flag becoming permanent
  /// state of its own.
  void removeRetiredKeys() {
    SqliteStore.transact(() {
      migrateLegacyServerSort();

      // Only ever after `Stores.init` has refused storage a newer build wrote.
      for (final key in const [
        'moveOutServerTabFuncBtns',
        'forceSinglePane',
        // These settings were removed without a schema step. They have no
        // reader now, so keeping them only inflates backups and raw dumps.
        'fgService',
        'featureIntroVer',
        'serverPageSortBy',
        'serverPageSortAsc',
        'noNotiPerm',
        'showDistIcon',
        // The platform now selects launcher icon appearances automatically.
        'appIconPreset',
        // The detail page no longer has a user-defined card order. Its remaining
        // optional cards follow the declaration order, so this row has no reader.
        'detailCardOrder',
        // The plain-key schema version. It moved to an internal key so that a
        // backup stops carrying it; this drops the copy a Hive import brought
        // across, which nothing reads and a backup would still export.
        'schemaVersion',
        // The three settings the sharded geo data needed. `geoShards` was
        // consent to a request per lookup, `geoShardEndpoint` sent those
        // requests elsewhere, and `geoCacheLimit` capped what they piled up.
        // One download answers all three, so all three are dead — and a backup
        // taken before this release would otherwise keep restoring them.
        'geoShards',
        'geoShardEndpoint',
        'geoCacheLimit',
        // Server page options the current cards and detail page no longer read
        // (the per-core CPU bars went with the last two).
        'netViewType',
        'serverTabPreferDiskAmount',
        'doubleColumnServersPage',
        'cpuViewAsProgress',
        'displayCpuIndex',
        // Opening a terminal in the system's own `ssh` instead of this app's:
        // the switch, the password copied for it, and the Linux emulator it ran
        // in. `SettingsFixupsMigration` still converts the first from an int,
        // which is harmless once this has dropped it.
        'sshConnectionMode',
        'desktopSshAutoCopyPassword',
        'desktopTerminal',
        // SMART health moved to the `serverbox.storage` plugin.
        'smartctlSudoServers',
      ]) {
        remove(key, updateLastUpdateTsOnRemove: false);
      }

      // The flags `SettingsFixupsMigration` reads, dropped once it has had its
      // pass. The version is what says so: this runs from `Stores.init`, before
      // `SchemaVersion.migrate`, so removing them unconditionally would delete
      // them in the very launch that has to read them. Past that version they
      // have no reader, and a restore of an older backup writes them back long
      // after the step could run again — which is why this is here rather than
      // at the end of the step.
      //
      // TODO: delete with the flag reads in `SettingsFixupsMigration` (appliedAt = 8).
      final currentSchema = schemaVersion.fetch();
      if (currentSchema > 8) {
        remove('sshConnectionModeMigrated', updateLastUpdateTsOnRemove: false);
        remove('homeTabsAgentMigrated', updateLastUpdateTsOnRemove: false);
      }

      // The switch `virtualKeyRows` replaced, for the same reason and on the same
      // terms: the step that reads it runs after this does, and a restore of an
      // older backup writes it back long after that step can run again.
      //
      // TODO: delete with the read in `VirtKeyRowsMigration` (appliedAt = 11).
      if (currentSchema > 11) {
        remove('horizonVirtKey', updateLastUpdateTsOnRemove: false);
      }
    });
  }
}

/// One floating panel's row, and the eight fields onto it.
///
/// Written once for the two panels that use it. Eight [FieldProp]s declared
/// twice is eight chances for the Agent's window and the terminal's to come to
/// mean different things by `pill.y`, and the whole reason they share
/// [FloatShellConfig] is that they do not.
///
/// [get] and [set] pass through to the row itself, so this reads like the
/// property it wraps for the migration that writes the grouped value.
final class FloatShellProps {
  FloatShellProps(this.config)
    : mode = FieldProp<FloatShellConfig, String>(
        config,
        'mode',
        // Empty for a panel never opened or closed.
        read: (c) => c.mode ?? '',
        write: (c, v) => c.copyWith(mode: v),
      ),
      left = FieldProp<FloatShellConfig, double>(
        config,
        'window.left',
        read: (c) => c.window.left,
        write: (c, v) => c.copyWith(window: c.window.copyWith(left: v)),
      ),
      top = FieldProp<FloatShellConfig, double>(
        config,
        'window.top',
        read: (c) => c.window.top,
        write: (c, v) => c.copyWith(window: c.window.copyWith(top: v)),
      ),
      width = FieldProp<FloatShellConfig, double>(
        config,
        'window.width',
        read: (c) => c.window.width,
        write: (c, v) => c.copyWith(window: c.window.copyWith(width: v)),
      ),
      height = FieldProp<FloatShellConfig, double>(
        config,
        'window.height',
        read: (c) => c.window.height,
        write: (c, v) => c.copyWith(window: c.window.copyWith(height: v)),
      ),
      pillOnRight = FieldProp<FloatShellConfig, bool>(
        config,
        'pill.onRight',
        read: (c) => c.pill.onRight,
        write: (c, v) => c.copyWith(pill: c.pill.copyWith(onRight: v)),
      ),
      pillY = FieldProp<FloatShellConfig, double>(
        config,
        'pill.y',
        read: (c) => c.pill.y,
        write: (c, v) => c.copyWith(pill: c.pill.copyWith(y: v)),
      ),
      sheetHeight = FieldProp<FloatShellConfig, double>(
        config,
        'pill.sheetHeight',
        read: (c) => c.pill.sheetHeight,
        write: (c, v) => c.copyWith(pill: c.pill.copyWith(sheetHeight: v)),
      );

  /// The `kv` row the eight fields are views onto.
  final StorePropDefault<FloatShellConfig> config;

  final FieldProp<FloatShellConfig, String> mode;

  final FieldProp<FloatShellConfig, double> left;
  final FieldProp<FloatShellConfig, double> top;
  final FieldProp<FloatShellConfig, double> width;
  final FieldProp<FloatShellConfig, double> height;

  final FieldProp<FloatShellConfig, bool> pillOnRight;
  final FieldProp<FloatShellConfig, double> pillY;
  final FieldProp<FloatShellConfig, double> sheetHeight;

  FloatShellConfig get() => config.get();
}
