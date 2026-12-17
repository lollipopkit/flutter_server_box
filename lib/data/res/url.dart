abstract final class Urls {
  static const myGithub = 'https://github.com/lollipopkit';
  static const myX = 'https://x.com/lollipopkit';
  static const discord = 'https://discord.gg/SsVNbRhK7w';
  static const telegram = 'https://t.me/lpktg';
  static const githubApi = 'https://api.github.com/repos/lollipopkit';
  static const thisRepo = '$myGithub/ServerBox';

  /// One file out of this repository's default branch.
  ///
  /// `raw.githubusercontent.com`, not the API: the catalog is a file in a
  /// public repository and the API would spend a rate limit on reading it.
  static const rawRepo =
      'https://raw.githubusercontent.com/lollipopkit/ServerBox/main';

  /// The theme catalog this build ships a copy of.
  ///
  /// Read rather than compiled in, because it lists other people's
  /// repositories and a new one should not need an app release. The copy in
  /// `assets/catalog/repos.toml` is what a first run with no network uses.
  static const themeCatalog = '$rawRepo/assets/catalog/repos.toml';
  static const githubReleasesApi = '$githubApi/ServerBox/releases';
  static const appStore = 'https://apps.apple.com/app/id1586449703';
  static const appHelp = '$thisRepo#help';

  /// Where a crash report goes.
  ///
  /// The body is not prefilled through the query string: a report carries the
  /// previous run's log, which is far past what a URL can hold, and a truncated
  /// one would be a report missing the end — the part nearest the crash. It is
  /// put on the clipboard instead and this page is opened to paste it into.
  static const newIssue = '$thisRepo/issues/new';

  static const site = 'https://serverbox.lollipopkit.com';
  static const docs = '$site/docs';

  /// Primary CDN index for first-party Wasm plugins (`.fsba`).
  ///
  /// Backed by Cloudflare R2 under `/plugins/`: immutable `<id>-<version>.fsba`
  /// packages are uploaded before `index.json` so clients never see a broken
  /// entry during a release.
  static const pluginCatalog = '$site/plugins/index.json';

  /// Fallback catalog index on GitHub Releases when the primary CDN endpoint
  /// is unreachable.
  static const pluginCatalogFallback =
      '$thisRepo/releases/download/plugins-latest/index.json';

  static const officialPluginCatalogUrls = <String>[
    pluginCatalog,
    pluginCatalogFallback,
  ];

  /// What `{DIST}` and `{BRIGHT}` mean, and what a usable image URL looks
  /// like.
  static const customLogoDoc = '$docs/advanced/custom-logo/';

  /// How custom commands are defined and parsed per server.
  static const customCmdDoc = '$docs/advanced/custom-commands/';

  /// How to author and publish a `.fsbt`, including the manifest format.
  ///
  /// Linked from the end of the theme store's list rather than restated: the
  /// store is where somebody who wants to make a theme is already looking.
  static const themePackageDoc = '$docs/development/theme-authoring/';

  /// What a `monitor` agent is, and how to get one onto a server.
  ///
  /// Linked from the server editor, because the switch offers a way of
  /// reaching a server that does not exist until something is installed on it
  /// — not a thing a switch can convey on its own.
  static const monitorAgentDoc = '$docs/advanced/monitor-agent/';

  /// Why an agent refuses a plaintext connection, and how to allow it.
  ///
  /// Linked from the server page of an agent that refuses — the one place the
  /// absence of the whole function bar needs explaining.
  static const monitorAccessDoc = '$monitorAgentDoc#plaintext-http';

  /// How an agent installed by `install.sh` is upgraded, and what the
  /// upgrade of one from before it had a single account carries over.
  static const monitorInstallDoc = '$monitorAgentDoc#upgrade';
  static const monitorUpgradeDoc =
      '$monitorAgentDoc#upgrading-from-a-monitor-with-several-accounts';

  /// How an alert rule is written: what a metric, a matcher and a threshold
  /// are, which combinations the agent actually evaluates, and when a rule
  /// stays quiet.
  ///
  /// Linked rather than restated in the form, because the parts worth knowing
  /// are exactly the ones a form cannot show: a threshold with no comparator
  /// means `<`, and a unit that does not fit its metric never fires.
  static const monitorRulesDoc = '$monitorAgentDoc#alert-rules';

  /// What is collected at each diagnostics level, and what is not.
  ///
  /// Linked from the intro page that asks the question and from the setting
  /// that revisits it. Three sentences on a radio tile can say what a level
  /// sends; they cannot say where it goes or how long it is kept, and consent
  /// given without somewhere to read that is consent to a summary.
  static const privacyPolicy = '$docs/privacy/';

  /// Where the city-level geo data is downloaded from.
  ///
  /// A manifest and two archives, fetched once; every individual lookup after
  /// that is local. The download is itself an ordinary HTTPS request, so it
  /// exposes whatever any request does — the caller's address, TLS metadata,
  /// timing — but it never says which address is being looked up, because the
  /// lookups happen on the device against the downloaded data. That is why
  /// there is no setting to point it elsewhere: there would be nothing for it
  /// to improve.
  static const geoData = 'https://ipgeo.lollipopkit.com';

  /// The second endpoint, for a network where the first will not answer.
  ///
  /// `releases/latest/download/<file>` resolves without a tag being known, so
  /// the fallback needs no lookup of its own. It carries the same logical data,
  /// but independently produced gzip archives may have different bytes, so the
  /// installer uses each endpoint's manifest and assets as one set.
  static const geoDataFallback =
      '$myGithub/ipgeo-shards/releases/latest/download';

  /// How the data is built, and where the DB-IP attribution lives.
  static const geoDataRepo = '$myGithub/ipgeo-shards';
}
