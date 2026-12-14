use crate::core::remote_access::RemoteAccessConfig;
use crate::core::trusted_proxies::TrustedProxies;
use crate::core::config_file;
use crate::db::api_tokens::{CommandPolicy, Scope};
use anyhow::{Context, Result};
use serde::{Deserialize, Serialize};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    // Rust-specific fields
    #[serde(skip_serializing_if = "Option::is_none")]
    pub server: Option<ServerConfig>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub monitoring: Option<MonitoringConfig>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub database_url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub jwt_secret: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub push: Option<Vec<PushConfig>>,
    /// The machine side of remote access: sshd, the transport rule, limits.
    /// Absent in every config written before the feature existed, hence
    /// `Option`; see `core::remote_access`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub remote_access: Option<RemoteAccessConfig>,
    /// The web apps it deploys (`stacks`).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stacks: Option<StacksConfig>,
    /// What an MCP client may do (`/mcp`, #1681). Absent in every config
    /// written before the endpoint existed, hence `Option`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub mcp: Option<McpConfig>,
    /// LK Cloud (`crate::lkc`), off as the app's `Lkc.enabled` is: no
    /// `lkc` feature, no `/lkc*`, no sign-in renewed and no push through it.
    /// Only `SBM_LKC=1` turns it on, read at start: never from or into
    /// `config.toml`, which a first start writes with the environment in it.
    // TODO: rm once the LK Cloud account ships in ServerBox.
    #[serde(skip)]
    pub lkc: bool,

    /// The flat top-level keys the Go agent's `config.json` used.
    ///
    /// Read-only, and never written back: [`Self::normalize`] folds them into
    /// the sections above and then clears them, so the `config.toml` this
    /// agent writes on its first start is in the current shape and the next
    /// start takes the TOML branch of [`Self::load`]. `#[serde(skip)]` on the
    /// serialize side is what guarantees the second half of that.
    ///
    /// Flat on purpose: this is the *other program's* format, and it is only
    /// ever deserialized from a file that program wrote.
    // TODO: drop `legacy` and the `config.json` branch of `load` once no Go
    // agent is left to migrate from.
    #[serde(flatten)]
    pub legacy: LegacyGoConfig,
}

/// `[stacks]`: where web apps come from besides the catalog, and how their
/// windows are reached.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct StacksConfig {
    /// A folder of app folders (`<publisher>.<name>/manifest.toml` and its
    /// compose files) offered beside the catalog's: an app being written, or
    /// one of the operator's own. Read at start.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub local_apps: Option<String>,
    /// The folder every app shares (`{shared}` in a manifest): downloads,
    /// media, books, so a downloader's files are a media server's library.
    /// `shared/` beside the database when absent. Apps run as its owner
    /// (`SBM_UID`/`SBM_GID`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub shared_dir: Option<String>,
    /// Apps' windows by host rather than by port: `https://*.apps.example.com`
    /// (`stacks::proxy::Hosts`), for an agent behind a reverse proxy or a
    /// tunnel that sends that wildcard to [Self::apps_port].
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub apps_url: Option<String>,
    /// The listener [Self::apps_url] is served on; 3779 when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub apps_port: Option<u16>,
}

/// The Go agent's flat `config.json` keys — see [`Config::legacy`].
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct LegacyGoConfig {
    #[serde(default, skip_serializing)]
    pub version: Option<i32>,
    /// Go-style duration, e.g. `"7s"`.
    #[serde(default, skip_serializing)]
    pub interval: Option<String>,
    #[serde(default, skip_serializing)]
    pub rate: Option<String>,
    #[serde(default, skip_serializing)]
    pub name: Option<String>,
    #[serde(default, skip_serializing)]
    pub rules: Option<Vec<GoRule>>,
    #[serde(default, skip_serializing)]
    pub pushes: Option<Vec<GoPush>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerConfig {
    pub host: String,
    pub port: u16,
    pub tls: Option<TlsConfig>,
    /// What this machine is called in the app and in pushes. `None` = derive
    /// it from the host — see [`Config::get_server_name`].
    ///
    /// Here rather than at the top level, where the Go agent put it: it names
    /// the thing `host`/`port` also describe.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Origins allowed to call the API cross-origin (e.g. a panel hosted on
    /// Cloudflare Pages). Empty = same-origin only (no CORS headers).
    #[serde(default)]
    pub cors_allowed_origins: Vec<String>,
    /// Reverse proxy IPs or CIDRs whose `X-Forwarded-Proto: https` (or
    /// `Forwarded: proto=https`) header is trusted to mark a request as secure
    /// (e.g. `["172.17.0.0/16"]` for a Docker bridge proxy on the same host).
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub trusted_proxies: Vec<String>,
    /// Home-grid card display order (StatCard keys, e.g. "cpu"/"memory"/...),
    /// persisted server-side (not per-browser localStorage) so every client
    /// viewing this agent sees the same arrangement. Empty = default order;
    /// never read by the backend itself, purely a sync point for the panel.
    #[serde(default)]
    pub card_order: Vec<String>,
}

/// Operator ceiling on what MCP clients may do (`config.toml` `[mcp]`),
/// intersected with the UI-managed `mcp_policy` table and each token's own
/// permissions. Everything defaults open: all scopes enabled and every
/// command allowed unless denied.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct McpConfig {
    /// Scopes disabled in `config.toml`; empty leaves every scope enabled.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub disabled_scopes: Vec<String>,
    /// Shorthand for disabling `power` (`false` turns `power` off; `true` or
    /// absent leaves it enabled unless listed in `disabled_scopes`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub allow_power: Option<bool>,
    /// Command rules at the `config.toml` layer (`allow_all` by default).
    #[serde(default)]
    pub commands: CommandPolicy,
}

impl McpConfig {
    pub fn allows_scope(&self, scope: Scope) -> bool {
        if scope == Scope::Power && self.allow_power == Some(false) {
            return false;
        }
        !self.disabled_scopes.iter().any(|s| s == scope.as_str())
    }

    pub fn allowed_scopes(&self) -> Vec<Scope> {
        Scope::MONITOR
            .iter()
            .copied()
            .filter(|&s| self.allows_scope(s))
            .collect()
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TlsConfig {
    pub cert_path: String,
    pub key_path: String,
}

#[derive(Default)]
struct EnvOverrides {
    database_url: Option<String>,
    host: Option<String>,
    port: Option<String>,
    tls_cert: Option<String>,
    tls_key: Option<String>,
    jwt_secret: Option<String>,
    cors_origins: Option<String>,
    trusted_proxies: Option<String>,
    lkc: Option<String>,
}

impl EnvOverrides {
    fn read() -> Self {
        let value = |name| env::var(name).ok().filter(|s| !s.is_empty());
        Self {
            database_url: value("DATABASE_URL"),
            host: value("SBM_HOST"),
            port: value("SBM_PORT"),
            tls_cert: value("SBM_TLS_CERT"),
            tls_key: value("SBM_TLS_KEY"),
            jwt_secret: value("JWT_SECRET"),
            cors_origins: value("SBM_CORS_ORIGINS"),
            trusted_proxies: value("SBM_TRUSTED_PROXIES"),
            lkc: value("SBM_LKC"),
        }
    }
}

/// Stated once, here, rather than at each of the places that used to build a
/// `ServerConfig` by hand — they had drifted apart on whether the environment
/// is read at all.
impl Default for ServerConfig {
    fn default() -> Self {
        Self {
            host: env::var("SBM_HOST").unwrap_or_else(|_| "0.0.0.0".to_string()),
            port: env::var("SBM_PORT")
                .unwrap_or_else(|_| "3770".to_string())
                .parse()
                .unwrap_or(3770),
            tls: env::var("SBM_TLS_CERT")
                .ok()
                .zip(env::var("SBM_TLS_KEY").ok())
                .map(|(cert, key)| TlsConfig {
                    cert_path: cert,
                    key_path: key,
                }),
            name: None,
            cors_allowed_origins: Vec::new(),
            trusted_proxies: Vec::new(),
            card_order: Vec::new(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MonitoringConfig {
    pub interval_seconds: u64,
    /// Absent means none: a `[monitoring]` written by hand to set the interval
    /// was refused outright ("missing field `rules`"), and the agent did not
    /// start.
    #[serde(default)]
    pub rules: Vec<MonitoringRule>,
    pub data_retention: Option<DataRetentionConfig>,

    /// Push rate limit for what the rules above trigger, formatted
    /// "N/duration" (e.g. "1/1m"). `None` = once per minute.
    ///
    /// Here rather than next to `[[push]]`: it bounds how often a *rule* may
    /// fire, not how a channel delivers, and a TOML array-of-tables has
    /// nowhere to put a scalar that applies to all of them.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub push_rate: Option<String>,

    #[serde(default)]
    pub extended: ExtendedConfig,

    /// Whether NFS, SMB and the like count in the disk total — the figure
    /// history stores and disk rules check. Listed either way; their capacity
    /// is another machine's (#1669).
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub disk_counts_network: bool,
}

/// `[monitoring.extended]` — the slower cycle that collects
/// battery/sensors/SMART/AMD-GPU data, the only fields still bound to CLI
/// tools after monitor's native collection cutover.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct ExtendedConfig {
    /// `None` (the default, and what an unset/absent config value resolves
    /// to) does *not* mean "same as `interval_seconds`" — resolve via
    /// [`MonitoringConfig::effective_extended_interval_secs`], which defaults
    /// to a much slower cadence. Running `smartctl`/`sensors`/`amd-smi` every
    /// core cycle (e.g. every few seconds) is real, avoidable
    /// CPU/power/battery-drain cost for data that essentially never changes
    /// that fast; SMART reads themselves are negligible flash wear (a
    /// diagnostic log read, not a write), so the slower default here is about
    /// host resource use, not disk lifespan.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub interval_secs: Option<u64>,

    #[serde(default)]
    pub idle_pause: IdlePauseConfig,
}

/// `[monitoring.extended.idle_pause]` — skipping the extended cycle while
/// nobody is looking.
///
/// A subsection of `extended` rather than of `monitoring`, because that is the
/// only cycle it can pause: core metrics and alert rule checks run either way.
/// Nesting says so; the flat name `monitoring.idle_pause_enabled` read as
/// though monitoring itself stopped.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct IdlePauseConfig {
    /// Pause while no authenticated client has polled `/metrics` or `/status`
    /// recently. Approximates "nobody has the panel open," not a real browser
    /// visibility signal — see `AppState.last_viewer_seen`.
    #[serde(default = "default_idle_pause_enabled")]
    pub enabled: bool,

    /// How long without a poll before the extended cycle is considered idle.
    /// `None` (default) resolves to `interval_seconds * 4` — long enough to
    /// tolerate a couple of missed/slow polls without flapping.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub threshold_secs: Option<u64>,
}

impl Default for IdlePauseConfig {
    fn default() -> Self {
        Self {
            enabled: default_idle_pause_enabled(),
            threshold_secs: None,
        }
    }
}

fn default_idle_pause_enabled() -> bool {
    true
}

impl MonitoringConfig {
    /// Unset defaults to 10x the core interval, floored at 120s — running
    /// smartctl/sensors/amd-smi on every core cycle (previously: literally
    /// every cycle, since this defaulted to `interval_seconds` itself) burns
    /// CPU/power for data that doesn't change meaningfully faster than a
    /// couple of minutes. An explicit `[monitoring.extended] interval_secs`
    /// in config.toml (or the settings page) always overrides this.
    pub fn effective_extended_interval_secs(&self) -> u64 {
        self.extended
            .interval_secs
            .unwrap_or_else(|| self.interval_seconds.saturating_mul(10).max(120))
    }

    pub fn effective_idle_pause_threshold_secs(&self) -> u64 {
        self.extended
            .idle_pause
            .threshold_secs
            .unwrap_or(self.interval_seconds.saturating_mul(4))
    }
}

fn default_max_db_size_mb() -> u64 {
    256
}

/// The interval every construction site used to repeat.
const DEFAULT_INTERVAL_SECONDS: u64 = 7;

impl Default for MonitoringConfig {
    fn default() -> Self {
        Self {
            interval_seconds: DEFAULT_INTERVAL_SECONDS,
            rules: Vec::new(),
            data_retention: Some(DataRetentionConfig::default()),
            push_rate: None,
            extended: ExtendedConfig::default(),
            disk_counts_network: false,
        }
    }
}

impl Default for DataRetentionConfig {
    fn default() -> Self {
        Self {
            metrics_days: 30,
            alerts_days: 90,
            cleanup_interval_hours: 24,
            max_db_size_mb: default_max_db_size_mb(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DataRetentionConfig {
    pub metrics_days: u32,
    pub alerts_days: u32,
    pub cleanup_interval_hours: u32,
    /// Hard cap on live SQLite pages; oldest time-series rows are dropped
    /// until the live data fits (0 disables the cap)
    #[serde(default = "default_max_db_size_mb")]
    pub max_db_size_mb: u64,
}

impl DataRetentionConfig {
    /// A zero duration makes Tokio's interval tick continuously, turning
    /// retention into a database-consuming busy loop.
    pub fn validate(&self) -> std::result::Result<(), String> {
        if self.metrics_days < 1 {
            Err("data_retention.metrics_days must be at least 1".to_string())
        } else if self.alerts_days < 1 {
            Err("data_retention.alerts_days must be at least 1".to_string())
        } else if self.cleanup_interval_hours < 1 {
            Err("data_retention.cleanup_interval_hours must be at least 1".to_string())
        } else {
            Ok(())
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MonitoringRule {
    pub name: String,
    pub monitor_type: String,
    pub threshold: String,
    pub matcher: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PushConfig {
    pub name: String,
    pub push_type: String,
    #[serde(flatten)]
    pub config: toml::Table,
}

// Go-compatible structures
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GoRule {
    #[serde(rename = "type")]
    pub monitor_type: String,
    pub threshold: String,
    pub matcher: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GoPush {
    #[serde(rename = "type")]
    pub push_type: String,
    pub name: String,
    pub iface: serde_json::Value,
}

/// The `.env` file the agent read its environment from, if it found one.
static LOADED_DOTENV: std::sync::OnceLock<std::path::PathBuf> = std::sync::OnceLock::new();

/// Loads `.env` — from the working directory or the nearest parent that has
/// one, as `dotenvy` searches — and remembers which file that was, so the
/// file API can keep it out of reach: it holds whatever the operator put in
/// the environment, credentials included.
pub fn load_dotenv() {
    if let Ok(path) = dotenvy::dotenv() {
        let _ = LOADED_DOTENV.set(path);
    }
}

/// See [`load_dotenv`].
pub fn loaded_dotenv() -> Option<&'static Path> {
    LOADED_DOTENV.get().map(|p| p.as_path())
}

impl Config {
    pub async fn load() -> Result<Self> {
        // Environment variables are the primary configuration channel for
        // container and systemd deployments.
        load_dotenv();

        if Path::new("config.toml").exists() {
            let content =
                fs::read_to_string("config.toml").context("Failed to read config.toml")?;
            let mut config: Self = toml::from_str(&content).context("Failed to parse config.toml")?;
            
            config.normalize()?;
            config.apply_env_overrides()?;
            config.validate()?;
            return Ok(config);
        } else if let Some(json_path) = legacy_json_path() {
            let content = fs::read_to_string(&json_path)
                .with_context(|| format!("Failed to read {}", json_path.display()))?;
            let mut config: Self = serde_json::from_str(&content).context("Failed to parse config.json")?;

            config.normalize()?;
            config.apply_env_overrides()?;
            config.validate()?;

            // One-way migration to config.toml so subsequent starts take the
            // config.toml branch above instead of re-parsing JSON every time.
            // The original file is renamed (kept, not deleted) as a safety
            // net rather than silently discarded — if the TOML write fails,
            // config.json is left untouched and this run still succeeds off
            // the in-memory config.
            let toml_content =
                toml::to_string_pretty(&config).context("Failed to serialize migrated config")?;
            config_file::write_atomic(Path::new("config.toml"), toml_content.as_bytes())
                .context("Failed to write migrated config.toml")?;
            let migrated_path = json_path.with_extension("json.migrated");
            match fs::rename(&json_path, &migrated_path) {
                Ok(()) => tracing::info!(
                    "Migrated {} to config.toml (old file kept as {})",
                    json_path.display(),
                    migrated_path.display(),
                ),
                Err(e) => tracing::warn!(
                    "Migrated {} to config.toml but couldn't rename it: {e}",
                    json_path.display(),
                ),
            }

            return Ok(config);
        }

        let mut config = Self::default();
        config.apply_env_overrides()?;
        config.validate()?;

        let content =
            toml::to_string_pretty(&config).context("Failed to serialize default config")?;
        config_file::write_atomic(Path::new("config.toml"), content.as_bytes())
            .context("Failed to write default config.toml")?;

        Ok(config)
    }

    /// Validates values that would otherwise be accepted by serde but make a
    /// runtime task unsafe or unusable.
    pub fn validate(&self) -> Result<()> {
        if let Some(server) = self.server.as_ref()
            && !server.trusted_proxies.is_empty()
        {
            TrustedProxies::parse(&server.trusted_proxies)
                .map_err(|e| anyhow::anyhow!("server.trusted_proxies: {e}"))?;
        }
        if let Some(monitoring) = self.monitoring.as_ref() {
            if monitoring.interval_seconds == 0 {
                anyhow::bail!("monitoring.interval_seconds must be >= 1");
            }
            if let Some(retention) = monitoring.data_retention.as_ref() {
                retention.validate().map_err(anyhow::Error::msg)?;
            }
        }
        if let Some(mcp) = self.mcp.as_ref() {
            for scope in &mcp.disabled_scopes {
                if Scope::parse(Scope::MONITOR, scope).is_none() {
                    if Scope::is_retired(scope) {
                        tracing::warn!("mcp.disabled_scopes: ignoring retired scope {scope:?}");
                        continue;
                    }
                    anyhow::bail!("mcp.disabled_scopes: unknown scope {scope:?}");
                }
            }
            mcp.commands
                .validate()
                .map_err(|e| anyhow::anyhow!("mcp.commands: {e}"))?;
        }
        Ok(())
    }

    /// Folds the Go agent's flat keys into the sections this agent uses, then
    /// clears them so nothing downstream — including the `config.toml` written
    /// straight after — carries the old shape.
    pub fn normalize(&mut self) -> Result<()> {
        if self.server.is_none() && self.monitoring.is_none() {
            let server = ServerConfig {
                host: env::var("SBM_HOST").unwrap_or_else(|_| "0.0.0.0".to_string()),
                port: env::var("SBM_PORT")
                    .unwrap_or_else(|_| "3770".to_string())
                    .parse()
                    .unwrap_or(3770),
                tls: env::var("SBM_TLS_CERT")
                    .ok()
                    .zip(env::var("SBM_TLS_KEY").ok())
                    .map(|(cert, key)| TlsConfig {
                        cert_path: cert,
                        key_path: key,
                    }),
                name: self.legacy.name.clone(),
                cors_allowed_origins: Vec::new(),
                trusted_proxies: Vec::new(),
                card_order: Vec::new(),
            };

            let interval_seconds = if let Some(interval_str) = &self.legacy.interval {
                // Legacy intervals use a compact duration such as `7s`.
                if interval_str.ends_with('s') {
                    interval_str[..interval_str.len()-1].parse().unwrap_or(7)
                } else {
                    7
                }
            } else {
                7
            };

            let monitoring = MonitoringConfig {
                interval_seconds,
                rules: self.legacy.rules.as_ref().map(|go_rules| {
                    go_rules.iter().map(|gr| MonitoringRule {
                        name: format!("{} {}", gr.monitor_type, gr.threshold),
                        monitor_type: gr.monitor_type.clone(),
                        threshold: gr.threshold.clone(),
                        matcher: gr.matcher.clone(),
                    }).collect()
                }).unwrap_or_default(),
                data_retention: Some(DataRetentionConfig {
                    metrics_days: 30,
                    alerts_days: 90,
                    cleanup_interval_hours: 24,
                    max_db_size_mb: default_max_db_size_mb(),
                }),
                push_rate: self.legacy.rate.clone(),
                extended: ExtendedConfig::default(),
                disk_counts_network: false,
            };

            let push = self
                .legacy
                .pushes
                .as_ref()
                .map(|pushes| pushes.iter().map(normalize_go_push).collect())
                .unwrap_or_default();

            self.server = Some(server);
            self.monitoring = Some(monitoring);
            self.database_url = Some(env::var("DATABASE_URL")
                .unwrap_or_else(|_| "sqlite:serverbox_monitor.db".to_string()));
            self.jwt_secret = env::var("JWT_SECRET").ok().filter(|s| !s.is_empty());
            self.push = Some(push);
        }

        // Everything the Go keys said now lives in a section. Cleared rather
        // than left in place: `skip_serializing` already keeps them out of the
        // file, and leaving them in memory would give every reader two places
        // to look for the same answer.
        self.legacy = LegacyGoConfig::default();

        // Older releases accepted zero here as "keep the shortest possible
        // history". Preserve their ability to start while keeping validation
        // strict for every other invalid duration.
        if let Some(retention) = self
            .monitoring
            .as_mut()
            .and_then(|monitoring| monitoring.data_retention.as_mut())
        {
            retention.metrics_days = retention.metrics_days.max(1);
            retention.alerts_days = retention.alerts_days.max(1);
        }

        Ok(())
    }

    /// The `[server]` section, or what an absent one means.
    ///
    /// Absent is not the same as "nothing configured": `SBM_HOST`/`SBM_PORT`/
    /// `SBM_TLS_*` still apply, which is what [`ServerConfig::default`] reads.
    /// This used to hard-code `0.0.0.0:3770` here and read the env only in
    /// [`Config::default`], so a file with a `[monitoring]` section and no
    /// `[server]` one silently ignored `SBM_HOST`.
    pub fn get_server(&self) -> ServerConfig {
        self.server.clone().unwrap_or_default()
    }

    pub fn get_mcp(&self) -> McpConfig {
        self.mcp.clone().unwrap_or_default()
    }

    pub fn get_stacks(&self) -> StacksConfig {
        self.stacks.clone().unwrap_or_default()
    }

    pub fn get_monitoring(&self) -> MonitoringConfig {
        self.monitoring.clone().unwrap_or_default()
    }

    pub fn get_database_url(&self) -> String {
        self.database_url.clone().unwrap_or_else(|| "sqlite:serverbox_monitor.db".to_string())
    }

    /// Environment variable overrides (take precedence over config files);
    /// empty values count as unset.
    fn apply_env_overrides(&mut self) -> Result<()> {
        self.apply_overrides(EnvOverrides::read())
    }

    fn apply_overrides(&mut self, overrides: EnvOverrides) -> Result<()> {
        if let Some(database_url) = overrides.database_url {
            self.database_url = Some(database_url);
        }
        if let Some(secret) = overrides.jwt_secret {
            self.jwt_secret = Some(secret);
        }
        if let Some(lkc) = overrides.lkc {
            self.lkc = match lkc.to_ascii_lowercase().as_str() {
                "1" | "true" => true,
                "0" | "false" => false,
                _ => anyhow::bail!("Invalid SBM_LKC value {lkc:?}: 1 or 0"),
            };
        }

        let mut server = self.get_server();
        let mut server_changed = false;
        if let Some(host) = overrides.host {
            server.host = host;
            server_changed = true;
        }
        if let Some(port) = overrides.port {
            server.port = port
                .parse()
                .with_context(|| format!("Invalid SBM_PORT value {port:?}"))?;
            server_changed = true;
        }
        match (overrides.tls_cert, overrides.tls_key) {
            (Some(cert_path), Some(key_path)) => {
                server.tls = Some(TlsConfig { cert_path, key_path });
                server_changed = true;
            }
            (None, None) => {}
            _ => anyhow::bail!("SBM_TLS_CERT and SBM_TLS_KEY must be provided together"),
        }
        if let Some(origins) = overrides.cors_origins {
            server.cors_allowed_origins = origins
                .split(',')
                .map(|o| o.trim().trim_end_matches('/').to_string())
                .filter(|o| !o.is_empty())
                .collect();
            server_changed = true;
        }
        if let Some(proxies) = overrides.trusted_proxies {
            server.trusted_proxies = proxies
                .split(',')
                .map(|p| p.trim().to_string())
                .filter(|p| !p.is_empty())
                .collect();
            server_changed = true;
        }
        if server_changed {
            self.server = Some(server);
        }
        Ok(())
    }

    /// JWT secret resolution; must be called once at serve startup:
    /// - explicitly configured (env/config file): example values and short keys rejected
    /// - unset: a randomly generated secret is persisted next to the database (0600)
    pub fn resolve_jwt_secret(&mut self) -> Result<()> {
        const MIN_LEN: usize = 32;
        const KNOWN_DEFAULTS: &[&str] = &[
            "your-secret-key-change-this",
            "your-secret-key-change-this-in-production",
        ];

        if let Some(secret) = &self.jwt_secret {
            if KNOWN_DEFAULTS.contains(&secret.as_str()) {
                anyhow::bail!(
                    "JWT_SECRET is set to a publicly known example value; remove it to auto-generate a random secret, or set a unique one"
                );
            }
            if secret.len() < MIN_LEN {
                anyhow::bail!("JWT_SECRET must be at least {MIN_LEN} characters");
            }
            return Ok(());
        }

        let path = self.jwt_secret_path();
        if path.exists() {
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;

                let permissions = fs::metadata(&path)
                    .with_context(|| format!("Failed to inspect {}", path.display()))?
                    .permissions();
                if permissions.mode() & 0o077 != 0 {
                    fs::set_permissions(&path, fs::Permissions::from_mode(0o600))
                        .with_context(|| format!("Failed to chmod {}", path.display()))?;
                }
            }
            let secret = fs::read_to_string(&path)
                .with_context(|| format!("Failed to read {}", path.display()))?
                .trim()
                .to_string();
            // Empty: a first start cut off before the write reached the disk.
            // Nothing was ever signed with it that outlived that start, so it
            // is made again below.
            if !secret.is_empty() {
                if secret.len() < MIN_LEN {
                    anyhow::bail!(
                        "Persisted JWT secret at {} is invalid; delete it to regenerate",
                        path.display()
                    );
                }
                self.jwt_secret = Some(secret);
                return Ok(());
            }
        }

        let secret = crate::utils::secrets::random_hex(48)
            .map_err(|e| anyhow::anyhow!("Failed to generate JWT secret: {e}"))?;
        if let Some(dir) = path.parent().filter(|d| !d.as_os_str().is_empty()) {
            fs::create_dir_all(dir)
                .with_context(|| format!("Failed to create {}", dir.display()))?;
        }
        // 0600 from the start, on the disk before the agent signs anything.
        crate::core::config_file::write_atomic(&path, secret.as_bytes())
            .map_err(|e| anyhow::anyhow!("Failed to write {}: {e}", path.display()))?;
        tracing::info!("Generated new JWT secret at {}", path.display());
        self.jwt_secret = Some(secret);
        Ok(())
    }

    /// The secret file lives next to the SQLite database (persisted with the data under Docker volume mounts)
    pub fn jwt_secret_path(&self) -> std::path::PathBuf {
        let db = self.get_database_url();
        let db_path = db
            .trim_start_matches("sqlite://")
            .trim_start_matches("sqlite:");
        let dir = Path::new(db_path).parent().unwrap_or_else(|| Path::new("."));
        dir.join("jwt.secret")
    }

    pub fn get_jwt_secret(&self) -> String {
        self.jwt_secret
            .clone()
            .expect("JWT secret not resolved; call resolve_jwt_secret at startup")
    }

    pub fn get_push(&self) -> Vec<PushConfig> {
        self.push.clone().unwrap_or_default()
    }

    /// The raw section as written (or its all-off defaults when absent).
    /// Call `.resolve(..)` on it to fill in the memory-derived capacities.
    pub fn get_remote_access(&self) -> RemoteAccessConfig {
        self.remote_access.clone().unwrap_or_default()
    }

    /// CLI/env overrides of the serve subcommand (--addr/--cert/--key), taking precedence over config files
    pub fn apply_cli_overrides(
        &mut self,
        addr: Option<&str>,
        cert: Option<&str>,
        key: Option<&str>,
    ) -> Result<()> {
        let mut server = self.get_server();
        if let Some(addr) = addr {
            let (host, port) = addr
                .rsplit_once(':')
                .ok_or_else(|| anyhow::anyhow!("Invalid --addr '{addr}', expected host:port"))?;
            server.host = host.to_string();
            server.port = port
                .parse()
                .with_context(|| format!("Invalid port in --addr '{addr}'"))?;
        }
        match (cert, key) {
            (Some(cert), Some(key)) => {
                server.tls = Some(TlsConfig {
                    cert_path: cert.to_string(),
                    key_path: key.to_string(),
                });
            }
            (None, None) => {}
            _ => anyhow::bail!("--cert and --key must be provided together"),
        }
        self.server = Some(server);
        Ok(())
    }

    /// Falls back, in order, to: `SBM_HOSTNAME` env (explicit override) ->
    /// `/etc/host_hostname` (the host's real /etc/hostname, bind-mounted
    /// read-only by docker-compose — inside a container, `hostname::get()`
    /// would otherwise return the container's own random hostname, not the
    /// machine actually being monitored) -> the local OS hostname (bare-metal
    /// installs) -> a generic label as the last resort. `[server] name`
    /// defaults to None everywhere (see all `Config` construction sites).
    pub fn get_server_name(&self) -> String {
        self.get_server().name.unwrap_or_else(|| {
            env::var("SBM_HOSTNAME")
                .ok()
                .filter(|h| !h.is_empty())
                .or_else(|| {
                    fs::read_to_string("/etc/host_hostname")
                        .ok()
                        .map(|h| h.trim().to_string())
                        .filter(|h| !h.is_empty())
                })
                .or_else(|| {
                    hostname::get()
                        .ok()
                        .and_then(|h| h.into_string().ok())
                        .filter(|h| !h.is_empty())
                })
                .unwrap_or_else(|| "Server 1".to_string())
        })
    }

    /// Push rate limit, formatted "N/duration" (e.g. "1/1m"), default once per
    /// minute. See `[monitoring] push_rate`.
    pub fn get_push_rate(&self) -> (usize, std::time::Duration) {
        const DEFAULT: (usize, std::time::Duration) = (1, std::time::Duration::from_secs(60));
        let Some(rate) = self.get_monitoring().push_rate else { return DEFAULT };
        let rate = rate.as_str();
        let Some((times, duration)) = rate.split_once('/') else {
            tracing::warn!("Invalid rate format: {}", rate);
            return DEFAULT;
        };
        let Ok(times) = times.parse::<usize>() else {
            tracing::warn!("Invalid rate times: {}", rate);
            return DEFAULT;
        };
        match parse_go_duration(duration) {
            Some(d) => (times, d),
            None => {
                tracing::warn!("Invalid rate duration: {}", rate);
                DEFAULT
            }
        }
    }
}

/// Whether [`Config::get_push_rate`] would read `rate` as written, rather than
/// warn and fall back to its default.
///
/// Kept beside that function so the API cannot come to accept a string the
/// loader silently discards — a rate the user set and the agent ignores is
/// invisible until an alert storm. A file that already holds one still loads;
/// this only stops a new one being written through `PUT /api/v1/push`.
pub fn validate_push_rate(rate: &str) -> std::result::Result<(), String> {
    let Some((times, duration)) = rate.split_once('/') else {
        return Err(format!("Invalid push rate '{rate}', expected N/duration (e.g. 1/1m)"));
    };
    match times.parse::<usize>() {
        Ok(0) => return Err("Push rate must allow at least one notification".to_string()),
        Ok(_) => {}
        Err(_) => return Err(format!("Invalid push rate count in '{rate}'")),
    }
    match parse_go_duration(duration) {
        Some(d) if d.is_zero() => {
            Err(format!("Push rate window in '{rate}' must be longer than zero"))
        }
        Some(_) => Ok(()),
        None => Err(format!(
            "Invalid push rate window in '{rate}', expected a count of s/m/h (e.g. 1m)"
        )),
    }
}

/// Finds the JSON source from a pre-Rust monitor installation. The current
/// directory wins for the short-lived Rust JSON format; Go wrote exclusively
/// to `$HOME/.config/server_box/config.json`, while the current installer runs
/// from a different application directory.
fn legacy_json_path() -> Option<PathBuf> {
    let local = PathBuf::from("config.json");
    if local.is_file() {
        return Some(local);
    }

    let go = env::var_os("HOME")
        .map(PathBuf::from)?
        .join(".config")
        .join("server_box")
        .join("config.json");
    go.is_file().then_some(go)
}

/// Maps Go's per-channel JSON shape to the current flattened TOML table.
/// Keep the fields the old implementations actually consumed rather than
/// dropping them on import: an upgrade gets one chance to carry notification
/// credentials and templates forward.
fn normalize_go_push(push: &GoPush) -> PushConfig {
    let mut config = match &push.iface {
        serde_json::Value::Object(object) => object
            .iter()
            .map(|(key, value)| {
                (
                    key.clone(),
                    toml::Value::try_from(value.clone())
                        .unwrap_or_else(|_| toml::Value::String(value.to_string())),
                )
            })
            .collect(),
        _ => toml::Table::new(),
    };
    let push_type = match push.push_type.as_str() {
        "server_chan" => "serverchan".to_string(),
        other => other.to_string(),
    };
    // The current ServerChan/Bark encodings differ from the Go agent's. Keep
    // this marker in the migrated file so each channel can preserve its old
    // request shape instead of accepting the credentials then notifying a
    // different endpoint format.
    config.insert("legacy_go_format".to_string(), toml::Value::Boolean(true));

    if push_type == "serverchan"
        && let Some(key) = config.remove("sckey")
    {
        config.insert("sc_key".to_string(), key);
    }
    // Go's `code` was the expected HTTP status for these three channels.
    // `code` means the same thing for iOS in the current format, so leave it
    // there for that channel.
    if matches!(push_type.as_str(), "webhook" | "serverchan" | "bark")
        && let Some(code) = config.remove("code").filter(|code| code.as_integer() != Some(0))
    {
        config.insert("expected_http_status".to_string(), code);
    }
    if push_type == "ios" && config.get("code").and_then(|code| code.as_integer()) == Some(0) {
        config.remove("code");
    }

    PushConfig {
        name: push.name.clone(),
        push_type,
        config,
    }
}

/// Parse Go-style durations, e.g. "10s", "1m", "1h"
fn parse_go_duration(s: &str) -> Option<std::time::Duration> {
    let s = s.trim();
    let (num, unit) = s.split_at(s.len().checked_sub(1)?);
    let num: u64 = num.parse().ok()?;
    let secs = match unit {
        "s" => num,
        "m" => num.checked_mul(60)?,
        "h" => num.checked_mul(3600)?,
        _ => return None,
    };
    Some(std::time::Duration::from_secs(secs))
}

impl Default for Config {
    fn default() -> Self {
        Self {
            server: Some(ServerConfig::default()),
            mcp: None,
            monitoring: Some(MonitoringConfig {
                rules: vec![
                    MonitoringRule {
                        name: "High CPU Usage".to_string(),
                        monitor_type: "cpu".to_string(),
                        threshold: ">=77%".to_string(),
                        matcher: "cpu".to_string(),
                    },
                    MonitoringRule {
                        name: "High Memory Usage".to_string(),
                        monitor_type: "memory".to_string(),
                        threshold: ">=85%".to_string(),
                        matcher: "memory".to_string(),
                    },
                    MonitoringRule {
                        name: "High Disk Usage".to_string(),
                        monitor_type: "disk".to_string(),
                        threshold: ">=90%".to_string(),
                        matcher: "disk".to_string(),
                    },
                ],
                // The rules are the only thing a first run wants that the
                // defaults can't state: everything else here is what
                // `MonitoringConfig::default` already says.
                ..MonitoringConfig::default()
            }),
            database_url: Some(env::var("DATABASE_URL")
                .unwrap_or_else(|_| "sqlite:serverbox_monitor.db".to_string())),
            jwt_secret: None, // auto-generated on first start when unset, see resolve_jwt_secret
            // Written out so a generated config.toml shows the section and
            // its switches; every switch in it defaults to off
            remote_access: Some(RemoteAccessConfig::default()),
            stacks: None,
            lkc: false,
            // No channel until the operator adds one: a placeholder would
            // send each alert to a third party with an empty key.
            push: Some(Vec::new()),
            legacy: LegacyGoConfig::default(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_monitoring_section_without_rules_parses() {
        let config: Config = toml::from_str(
            "[monitoring]\ninterval_seconds = 30\n",
        )
        .unwrap();
        let monitoring = config.monitoring.unwrap();
        assert_eq!(monitoring.interval_seconds, 30);
        assert!(monitoring.rules.is_empty());
    }

    #[test]
    fn oversized_go_durations_are_rejected_without_overflowing() {
        assert_eq!(parse_go_duration("18446744073709551615h"), None);
        assert_eq!(parse_go_duration("18446744073709551615m"), None);
    }

    // TODO: rm with `lkc`.
    #[test]
    fn sbm_lkc_turns_lk_cloud_on() {
        let mut config = Config::default();
        assert!(!config.lkc, "off unless asked");
        config.apply_overrides(EnvOverrides { lkc: Some("1".into()), ..Default::default() }).unwrap();
        assert!(config.lkc);
        config.apply_overrides(EnvOverrides { lkc: Some("TRUE".into()), ..Default::default() }).unwrap();
        assert!(config.lkc);
        assert!(config.apply_overrides(EnvOverrides { lkc: Some("yes".into()), ..Default::default() }).is_err());
        assert!(config.lkc, "a value it cannot read changes nothing");
        config.apply_overrides(EnvOverrides { lkc: Some("0".into()), ..Default::default() }).unwrap();
        assert!(!config.lkc);

        let on = Config { lkc: true, ..Config::default() };
        let written = toml::to_string(&on).unwrap();
        assert!(!written.contains("lkc"), "the environment's, not the file's: {written}");
        let read: Config = toml::from_str(&format!("{written}\nlkc = true\n")).unwrap();
        assert!(!read.lkc, "not taken from the file either");
    }

    #[test]
    fn environment_overrides_file_database_and_server_settings() {
        let mut config = Config {
            database_url: Some("sqlite:file.db".to_string()),
            server: Some(ServerConfig {
                host: "file-host".to_string(),
                port: 3770,
                tls: None,
                name: None,
                cors_allowed_origins: Vec::new(),
                trusted_proxies: Vec::new(),
                card_order: Vec::new(),
            }),
            ..Default::default()
        };

        config
            .apply_overrides(EnvOverrides {
                database_url: Some("sqlite:env.db".to_string()),
                host: Some("127.0.0.1".to_string()),
                port: Some("4770".to_string()),
                tls_cert: Some("cert.pem".to_string()),
                tls_key: Some("key.pem".to_string()),
                trusted_proxies: Some(" 172.17.0.0/16 , 10.0.0.2 ".to_string()),
                ..Default::default()
            })
            .unwrap();

        assert_eq!(config.get_database_url(), "sqlite:env.db");
        let server = config.get_server();
        assert_eq!(server.host, "127.0.0.1");
        assert_eq!(server.port, 4770);
        assert_eq!(server.trusted_proxies, vec!["172.17.0.0/16", "10.0.0.2"]);
        config.validate().unwrap();
        let tls = server.tls.unwrap();
        assert_eq!(tls.cert_path, "cert.pem");
        assert_eq!(tls.key_path, "key.pem");
    }

    #[test]
    fn validate_rejects_invalid_or_wildcard_trusted_proxies() {
        let bad: Config = toml::from_str(
            r#"
[server]
host = "0.0.0.0"
port = 3770
trusted_proxies = ["0.0.0.0/0"]
"#,
        )
        .unwrap();
        assert!(bad.validate().is_err());
    }

    #[test]
    fn legacy_zero_retention_days_are_normalized() {
        let mut config = Config::default();
        let retention = config
            .monitoring
            .as_mut()
            .and_then(|monitoring| monitoring.data_retention.as_mut())
            .unwrap();
        retention.metrics_days = 0;
        retention.alerts_days = 0;

        config.normalize().unwrap();

        let retention = config
            .monitoring
            .as_ref()
            .and_then(|monitoring| monitoring.data_retention.as_ref())
            .unwrap();
        assert_eq!(retention.metrics_days, 1);
        assert_eq!(retention.alerts_days, 1);
        config.validate().unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn an_existing_jwt_secret_is_restricted_before_use() {
        use std::os::unix::fs::PermissionsExt;

        let dir = tempfile::tempdir().unwrap();
        let db = dir.path().join("monitor.db");
        let secret_path = dir.path().join("jwt.secret");
        fs::write(&secret_path, "a".repeat(96)).unwrap();
        fs::set_permissions(&secret_path, fs::Permissions::from_mode(0o644)).unwrap();

        let mut config = Config {
            database_url: Some(format!("sqlite:{}", db.display())),
            jwt_secret: None,
            ..Default::default()
        };
        config.resolve_jwt_secret().unwrap();

        let mode = fs::metadata(secret_path).unwrap().permissions().mode();
        assert_eq!(mode & 0o777, 0o600);
    }

    /// A first start cut off by a power loss leaves the file empty: the next
    /// one makes a secret again instead of refusing to start. One too short
    /// but not empty was edited by someone, and is still refused.
    #[cfg(unix)]
    #[test]
    fn an_empty_jwt_secret_file_is_made_again_privately() {
        use std::os::unix::fs::PermissionsExt;

        let dir = tempfile::tempdir().unwrap();
        let secret_path = dir.path().join("jwt.secret");
        let config_for = || Config {
            database_url: Some(format!("sqlite:{}", dir.path().join("monitor.db").display())),
            jwt_secret: None,
            ..Default::default()
        };
        fs::write(&secret_path, "").unwrap();

        let mut config = config_for();
        config.resolve_jwt_secret().unwrap();
        let written = fs::read_to_string(&secret_path).unwrap();
        assert_eq!(config.jwt_secret.as_deref(), Some(written.as_str()));
        assert!(written.len() >= 32);
        let mode = fs::metadata(&secret_path).unwrap().permissions().mode();
        assert_eq!(mode & 0o777, 0o600);

        fs::write(&secret_path, "short").unwrap();
        assert!(config_for().resolve_jwt_secret().is_err());
    }
}
