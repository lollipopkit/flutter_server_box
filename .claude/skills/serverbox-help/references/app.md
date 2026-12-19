# Using the app

When a setting's place is not below, the settings page has a search field at
the top: tell the user what to search for rather than guessing a path.

## Getting it

| Platform | Where |
|---|---|
| iOS | App Store, or the unsigned `.ipa` from GitHub Releases to sign yourself |
| macOS | App Store, `brew install --cask server-box`, or the `.dmg` from GitHub Releases |
| Android | GitHub Releases, F-Droid (`tech.lolli.toolbox`) |
| Linux | AppImage from GitHub Releases |
| Windows | zip from GitHub Releases |
| watchOS | Comes with the iOS app |

Releases: <https://github.com/lollipopkit/ServerBox/releases>.
<https://serverbox.lollipopkit.com/docs/installation/> has the rest.

## Adding a server

**+** on the server list. **SSH**: name, host, port (22), user, and a password
or a private key (private keys are managed under **Settings → Private keys**).
**Monitor HTTP**: see `monitor.md`. Both can be on for one server. A jump
server or a `ProxyCommand` is set in the same form; test that route on its own
when the connection fails. Many servers at once: bulk import,
<https://serverbox.lollipopkit.com/docs/advanced/bulk-import/>.

## The Agent (you)

Under **Settings → App → AI**:

- **Providers** — the model services and their API keys, custom OpenAI-compatible, Anthropic or Google endpoints, and the
  default model. A custom provider at plain `http://` on another machine is
  refused unless **Allow plain HTTP** is on for it.
- **Tools** — which tool groups you may use, the tools allowed without asking,
  and **MCP servers**. An MCP server is edited on its own page: headers (for a
  key or token) and, for one using OAuth, **Log in**.
- **Skills** — instructions for particular tasks, installed from `owner/repo`,
  a GitHub or GitLab link, a site, a folder or a `.zip`, or a pasted
  `npx skills add …` command; **Check for updates** fetches them again.
- **Command permissions** — the mode (**Manual**, **Auto**, **Allow all**; also
  switched under the message box, for every chat), deny / ask / allow command
  rules and the auto mode judge's rules — the same page and logic as a
  Monitor's Agent mode. Every action goes by the mode, reads and MCP tools
  included; one that loses something for good asks unless all is allowed.
- **Run commands on this device** — off by default; such commands go by the
  mode.

A terminal's own chat (the AI button in a terminal) sees only that terminal:
it can read the screen and run commands in that session. The Agent tab
reaches every server. More: <https://serverbox.lollipopkit.com/docs/advanced/agent/>.

## Other things people ask about

- **Unlocking with Face ID, Touch ID or a fingerprint**, and on Android
  **Run in background** (keeps connections alive; also allow notifications and
  exempt the app from battery optimisation): **Settings → App → General**.
- **Backups**: the Backup page — a file, WebDAV or iCloud. A backup includes servers with their SSH passwords, private keys,
  snippets, remote desktop profiles with their passwords, app settings, Agent settings, sudo passwords,
  API keys, MCP headers, WebDAV settings and key passphrases, and is always encrypted. An exported
  backup (file, clipboard, WebDAV upload) is sealed with the backup password, which exporting asks
  for when none is set; the synced backup is sealed to a sync key, kept beside it as `identity.age`
  and sealed with that password. Chats are not included. **Synced
  data** on that page lets you toggle each category on or off; fonts,
  images, skills and benchmarks sync only through iCloud, WebDAV and LK Cloud.
  Versions from before the current sync format continue syncing to the legacy
  backup file and do not exchange changes with newer versions. If an older version cannot read a
  newer device's format, it stops importing remote changes and prompts you to update while still uploading local
  changes. Keep all synced devices updated. All synced devices share the same backup
  password—if the backup page reports a password mismatch,
  enter the password used on your other devices (when changing the password on one device, enter the new
  password on the others); sync remains paused on that device until the password matches.
- **Terminal keys** (Esc, Tab, Ctrl, arrows): the bar above the keyboard in a
  terminal; **IME** shows or hides the system keyboard. A third-party keyboard
  that sends odd input: try the system one.
- **Knowing when a program in a terminal needs you** (a dot before the
  terminal's name, a notification while it is out of sight): programs report
  it themselves (OSC 7501, OSC 9;4, OSC 133); the notification switch is
  **Settings → SSH → Notify when a program needs you**:
  <https://serverbox.lollipopkit.com/docs/advanced/program-status/>.
- **A shell on this phone or computer** without a server:
  <https://serverbox.lollipopkit.com/docs/advanced/local-terminal/>.
- **Plugins**: ServerBox ships with 12 built-in WebAssembly (`.fsba`) plugins
  (Cron Tasks, Users & Groups, Services, Firewall, Storage, Sensors, GPU,
  Battery, File Shares, iPerf, Processes, Benchmark) and supports third-party
  plugins from the catalog, a URL, a local `.fsba` file, or a mounted dev
  folder. Manage plugins, review or revoke permissions, and choose how each
  plugin's summary card appears on a server detail page (**Inline** inside the
  matching native card, **Card** standalone, or **Hide**) on the **Plugins**
  page. On a server detail page, tap the plugins button on the floating action
  bar to open the plugin picker with instant search and **Frequent / Installed /
  Name** sorting. More: <https://serverbox.lollipopkit.com/docs/advanced/plugins/>.
- **Extra status commands** shown on a server's page:
  <https://serverbox.lollipopkit.com/docs/advanced/custom-commands/>.

## Common problems

| Symptom | Try |
|---|---|
| SSH will not connect | Is sshd running? Does `ssh user@host -p port` work from elsewhere? Firewall, then the user and key or password. With a jump server, test that hop alone |
| Disconnects when idle or in the background | `ClientAliveInterval 60` and `ClientAliveCountMax 3` in the server's `sshd_config`; on Android, **Run in background**, notifications allowed, no battery optimisation (MIUI/HyperOS: **No restrictions**); iOS suspends background connections, and the app reconnects on return |
| A server page is missing a feature | See "The button is missing" in the skill, and `monitor.md` |
| Firewall says unsupported or asks for a password | The Firewall page manages **ufw** or **firewalld** on Linux, whichever the server has (both installed: a switch in the bar, and a warning when both are on). Neither installed: install one (`apt install ufw`, `dnf install firewalld`). Their rules are readable by root only, so an account that is not root needs sudo and its password. Every change is checked against how the app reaches the server — the SSH port and address as the server sees them, the Monitor's port: one that would refuse it says so, offers to keep the port open first, and makes OK count down. firewalld shows what is in force and what is saved, and warns when a reload or reboot would change what gets through |
| Widgets or the watch do not update | They need the Monitor, reachable from the phone's network; <https://serverbox.lollipopkit.com/docs/advanced/widgets/> |
| The app will not start after editing hidden settings | Restore a backup; clearing the app's data or reinstalling loses what was not backed up. <https://serverbox.lollipopkit.com/docs/advanced/json-settings/> |
| Slow, or heavy on the battery | A longer status refresh interval; servers or status cards not needed turned off; fewer terminals and transfers at once; background running off when not needed. <https://serverbox.lollipopkit.com/docs/advanced/troubleshooting/> |
