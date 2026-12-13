//! Pure-Rust service manager model, parsers, and shell command builders for
//! systemd, Procd (OpenWrt), and OpenRC.
//!
//! Zero host crate dependencies and zero `regex` dependency to keep the
//! compiled `wasm32-wasip2` component small and fast.

use std::collections::{BTreeMap, BTreeSet, HashMap};

use serde::{Deserialize, Serialize};

/// Quotes an argument safely for POSIX `/bin/sh`.
pub fn shell_quote_unix(value: &str) -> String {
    if value.is_empty() {
        return "''".to_string();
    }
    let mut out = String::with_capacity(value.len() + 2);
    out.push('\'');
    for ch in value.chars() {
        if ch == '\'' {
            out.push_str("'\\''");
        } else {
            out.push(ch);
        }
    }
    out.push('\'');
    out
}

pub fn normalize_newlines(input: &str) -> String {
    if !input.contains('\r') {
        return input.to_string();
    }
    input.replace("\r\n", "\n").replace('\r', "\n")
}

/// Captured result of running one command on the target machine.
#[derive(Debug, Clone, Default)]
pub struct CommandOutput {
    pub stdout: String,
    pub stderr: String,
    pub status: i32,
}

impl CommandOutput {
    pub fn succeeded(&self) -> bool {
        self.status == 0
    }

    pub fn failed(message: impl Into<String>) -> Self {
        Self { stdout: String::new(), stderr: message.into(), status: 1 }
    }

    pub fn combined(&self) -> String {
        match (self.stdout.trim(), self.stderr.trim()) {
            ("", "") => String::new(),
            (out, "") => out.to_string(),
            ("", err) => err.to_string(),
            (out, err) => format!("{out}\n{err}"),
        }
    }

    pub fn detail(&self) -> Option<String> {
        let text = self.combined();
        (!text.is_empty()).then_some(text)
    }
}

/// Which service manager a machine runs.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ServiceManagerType {
    Systemd,
    Procd,
    Openrc,
}

impl ServiceManagerType {
    pub fn display_name(self) -> &'static str {
        match self {
            Self::Systemd => "systemd",
            Self::Procd => "procd",
            Self::Openrc => "OpenRC",
        }
    }

    pub fn supports_user_scope(self) -> bool {
        self == Self::Systemd
    }

    pub fn supports_logs(self) -> bool {
        matches!(self, Self::Systemd | Self::Procd)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ServiceUnitType {
    Service,
    Socket,
    Mount,
    Timer,
}

impl ServiceUnitType {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Service => "service",
            Self::Socket => "socket",
            Self::Mount => "mount",
            Self::Timer => "timer",
        }
    }

    pub fn parse(value: &str) -> Option<Self> {
        match value.to_ascii_lowercase().as_str() {
            "service" => Some(Self::Service),
            "socket" => Some(Self::Socket),
            "mount" => Some(Self::Mount),
            "timer" => Some(Self::Timer),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ServiceScope {
    System,
    User,
}

impl ServiceScope {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::System => "system",
            Self::User => "user",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ServiceState {
    Running,
    Stopped,
    Failed,
    Starting,
    Stopping,
    Unknown,
}

impl ServiceState {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Running => "running",
            Self::Stopped => "stopped",
            Self::Failed => "failed",
            Self::Starting => "starting",
            Self::Stopping => "stopping",
            Self::Unknown => "unknown",
        }
    }

    pub fn badge_label(self) -> &'static str {
        match self {
            Self::Running => "Running",
            Self::Stopped => "Stopped",
            Self::Failed => "Failed",
            Self::Starting => "Starting",
            Self::Stopping => "Stopping",
            Self::Unknown => "Unknown",
        }
    }

    pub fn needs_attention(self) -> bool {
        matches!(self, Self::Failed | Self::Starting | Self::Stopping)
    }

    fn from_systemd_active(active: &str) -> Option<Self> {
        match active {
            "" => None,
            "active" => Some(Self::Running),
            "inactive" => Some(Self::Stopped),
            "failed" => Some(Self::Failed),
            "activating" | "reloading" | "refreshing" => Some(Self::Starting),
            "deactivating" => Some(Self::Stopping),
            _ => Some(Self::Unknown),
        }
    }

    fn from_openrc(raw: &str) -> Self {
        let raw = raw.trim().to_ascii_lowercase();
        if raw.starts_with("started") {
            Self::Running
        } else if raw.starts_with("stopped") || raw.starts_with("inactive") {
            Self::Stopped
        } else if raw.starts_with("crashed") || raw.starts_with("failed") {
            Self::Failed
        } else if raw.starts_with("starting") {
            Self::Starting
        } else if raw.starts_with("stopping") {
            Self::Stopping
        } else {
            Self::Unknown
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ServiceAction {
    Start,
    Stop,
    Restart,
    Enable,
    Disable,
}

impl ServiceAction {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Start => "start",
            Self::Stop => "stop",
            Self::Restart => "restart",
            Self::Enable => "enable",
            Self::Disable => "disable",
        }
    }

    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "start" => Some(Self::Start),
            "stop" => Some(Self::Stop),
            "restart" => Some(Self::Restart),
            "enable" => Some(Self::Enable),
            "disable" => Some(Self::Disable),
            _ => None,
        }
    }

    pub fn past_tense(self) -> &'static str {
        match self {
            Self::Start => "Started",
            Self::Stop => "Stopped",
            Self::Restart => "Restarted",
            Self::Enable => "Enabled",
            Self::Disable => "Disabled",
        }
    }
}

pub fn service_actions(state: ServiceState, enabled: Option<bool>) -> Vec<ServiceAction> {
    let mut actions = match state {
        ServiceState::Running => vec![ServiceAction::Stop, ServiceAction::Restart],
        ServiceState::Stopped => vec![ServiceAction::Start],
        ServiceState::Failed => vec![ServiceAction::Restart],
        ServiceState::Starting => vec![ServiceAction::Stop],
        ServiceState::Stopping => vec![ServiceAction::Start],
        ServiceState::Unknown => vec![ServiceAction::Start, ServiceAction::Restart],
    };
    match enabled {
        Some(true) => actions.push(ServiceAction::Disable),
        Some(false) => actions.push(ServiceAction::Enable),
        None => {}
    }
    actions
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ServiceUnit {
    pub name: String,
    pub full_name: String,
    #[serde(rename = "type")]
    pub unit_type: ServiceUnitType,
    pub scope: ServiceScope,
    pub state: ServiceState,
    pub description: Option<String>,
    pub enabled: Option<bool>,
    pub unit_file_state: Option<String>,
    pub sub_state: Option<String>,
    pub result: Option<String>,
    pub exit_status: Option<i32>,
    pub memory_bytes: Option<i64>,
    pub since_millis: Option<i64>,
    pub next_elapse_millis: Option<i64>,
    pub actions: Vec<ServiceAction>,
    #[serde(default)]
    pub needs_attention: bool,
}

impl ServiceUnit {
    pub fn new(
        name: impl Into<String>,
        unit_type: ServiceUnitType,
        scope: ServiceScope,
        state: ServiceState,
    ) -> Self {
        let name = name.into();
        Self {
            full_name: format!("{name}.{}", unit_type.as_str()),
            name,
            unit_type,
            scope,
            state,
            description: None,
            enabled: None,
            unit_file_state: None,
            sub_state: None,
            result: None,
            exit_status: None,
            memory_bytes: None,
            since_millis: None,
            next_elapse_millis: None,
            actions: service_actions(state, None),
            needs_attention: state.needs_attention(),
        }
    }

    pub fn key(&self) -> String {
        format!("{}:{}", self.scope.as_str(), self.full_name)
    }

    pub fn startup(&self) -> Option<&str> {
        self.unit_file_state.as_deref().or(match self.enabled {
            Some(true) => Some("enabled"),
            Some(false) => Some("disabled"),
            None => None,
        })
    }

    pub fn set_enabled(&mut self, enabled: Option<bool>) {
        self.enabled = enabled;
        self.actions = service_actions(self.state, enabled);
    }

    pub fn problem_line(&self) -> Option<String> {
        if self.state != ServiceState::Failed {
            return None;
        }
        match (self.result.as_deref(), self.exit_status) {
            (Some("exit-code"), Some(code)) => Some(format!("Exited with status {code}")),
            (Some(res), _) if !res.is_empty() => Some(format!("Failed ({res})")),
            _ => Some("Failed".to_string()),
        }
    }
}

pub fn compare_services(a: &ServiceUnit, b: &ServiceUnit) -> std::cmp::Ordering {
    use std::cmp::Ordering;
    if a.scope != b.scope {
        return if a.scope == ServiceScope::User {
            Ordering::Less
        } else {
            Ordering::Greater
        };
    }
    if a.state != b.state {
        if a.state == ServiceState::Running {
            return Ordering::Less;
        }
        if b.state == ServiceState::Running {
            return Ordering::Greater;
        }
    }
    a.name.cmp(&b.name)
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ServiceLoadError {
    pub detail: String,
}

impl std::fmt::Display for ServiceLoadError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.detail)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ServiceListingNotice {
    UserScopeUnavailable,
    DetailsUnavailable,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct ServiceListing {
    pub units: Vec<ServiceUnit>,
    pub notice: Option<ServiceListingNotice>,
    pub detail: Option<String>,
    pub sampled_at_millis: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub system_sampled_at_millis: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub user_sampled_at_millis: Option<i64>,
}

impl ServiceListing {
    pub fn sampled_at_for(&self, scope: ServiceScope) -> Option<i64> {
        match scope {
            ServiceScope::System => self.system_sampled_at_millis.or(self.sampled_at_millis),
            ServiceScope::User => self.user_sampled_at_millis.or(self.sampled_at_millis),
        }
    }
}

// ---------------------------------------------------------------------------
// Detector
// ---------------------------------------------------------------------------

pub const DETECT_SCRIPT: &str = r#"
if [ -r /etc/os-release ]; then . /etc/os-release; fi
pid1=$(cat /proc/1/comm 2>/dev/null)
if [ -z "$pid1" ]; then pid1=$(ps -p 1 -o comm= 2>/dev/null); fi
pid1=$(printf '%s' "$pid1" | tr -d '[:space:]')

if command -v systemctl >/dev/null 2>&1 &&
   { [ "$pid1" = systemd ] || [ -d /run/systemd/system ]; }; then
  manager=systemd
elif [ "$pid1" = procd ] ||
     { [ -x /sbin/procd ] && command -v ubus >/dev/null 2>&1; }; then
  manager=procd
elif command -v rc-status >/dev/null 2>&1 &&
     command -v rc-service >/dev/null 2>&1; then
  manager=openrc
elif command -v s6-rc >/dev/null 2>&1; then manager=s6
elif command -v sv >/dev/null 2>&1 && [ -d /etc/service ]; then manager=runit
elif command -v initctl >/dev/null 2>&1; then manager=upstart
elif [ "$pid1" = launchd ]; then manager=launchd
elif [ -d /etc/init.d ]; then manager=sysvinit
else manager=${pid1:-unknown}
fi

printf '%s\t%s' "$manager" "${PRETTY_NAME:-}"
"#;

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ServiceManagerProbe {
    pub manager_type: Option<ServiceManagerType>,
    pub detected_name: String,
    pub os_name: String,
    pub raw: String,
}

impl ServiceManagerProbe {
    pub fn description(&self) -> String {
        if self.detected_name.is_empty() {
            return self.os_name.clone();
        }
        if self.os_name.is_empty() {
            return self.detected_name.clone();
        }
        format!("{} ({})", self.detected_name, self.os_name)
    }
}

pub fn parse_probe(raw: &str) -> ServiceManagerProbe {
    let trimmed = raw.trim();
    let (id, os) = match trimmed.split_once('\t') {
        Some((id, rest)) => (id.trim(), rest.trim()),
        None => (trimmed, ""),
    };
    let id = id.to_ascii_lowercase();
    let manager_type = match id.as_str() {
        "systemd" => Some(ServiceManagerType::Systemd),
        "procd" => Some(ServiceManagerType::Procd),
        "openrc" => Some(ServiceManagerType::Openrc),
        _ => None,
    };
    let detected_name = match id.as_str() {
        "openrc" => "OpenRC".to_string(),
        "unknown" | "" => String::new(),
        other => other.to_string(),
    };
    ServiceManagerProbe {
        manager_type,
        detected_name,
        os_name: os.to_string(),
        raw: raw.to_string(),
    }
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------

const SYSTEMD_TYPES: &str = "service,socket,mount,timer";

const SYSTEMD_DETAIL_PROPERTIES: &[&str] = &[
    "Id",
    "ActiveState",
    "UnitFileState",
    "SubState",
    "Result",
    "ExecMainStatus",
    "MemoryCurrent",
    "ActiveEnterTimestamp",
    "ActiveExitTimestamp",
    "InactiveEnterTimestamp",
    "InactiveExitTimestamp",
    "NextElapseUSecRealtime",
];

fn escape_posix_ere(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for ch in value.chars() {
        if matches!(
            ch,
            '\\' | '.' | '^' | '$' | '*' | '+' | '?' | '(' | ')' | '[' | ']' | '{' | '}' | '|'
        ) {
            out.push('\\');
        }
        out.push(ch);
    }
    out
}

impl ServiceManagerType {
    fn systemctl(scope: ServiceScope) -> &'static str {
        match scope {
            ServiceScope::System => "systemctl",
            ServiceScope::User => "systemctl --user",
        }
    }

    fn journalctl(scope: ServiceScope) -> &'static str {
        match scope {
            ServiceScope::System => "journalctl",
            ServiceScope::User => "journalctl --user",
        }
    }

    pub fn list_command(self, scope: ServiceScope) -> Option<String> {
        (self == Self::Systemd).then(|| {
            format!(
                "{} list-units --all --no-legend --no-pager --plain --type={SYSTEMD_TYPES}",
                Self::systemctl(scope)
            )
        })
    }

    pub fn unit_files_command(self, scope: ServiceScope) -> Option<String> {
        (self == Self::Systemd).then(|| {
            format!(
                "{} list-unit-files --no-legend --no-pager --plain --type={SYSTEMD_TYPES}",
                Self::systemctl(scope)
            )
        })
    }

    pub fn details_command(self, scope: ServiceScope) -> Option<String> {
        (self == Self::Systemd).then(|| {
            let patterns = SYSTEMD_TYPES
                .split(',')
                .map(|unit_type| format!("'*.{unit_type}'"))
                .collect::<Vec<_>>()
                .join(" ");
            format!(
                "env TZ=UTC LC_ALL=C {} show --no-pager --property={} -- {patterns}; rc=$?; printf '\\n__SBM_NOW__=%s\\n' \"$(date +%s)\"; exit $rc",
                Self::systemctl(scope),
                SYSTEMD_DETAIL_PROPERTIES.join(","),
            )
        })
    }

    pub fn command_for(self, unit: &ServiceUnit, action: ServiceAction) -> String {
        match self {
            Self::Systemd => format!(
                "{} {} -- {}",
                Self::systemctl(unit.scope),
                action.as_str(),
                shell_quote_unix(&unit.full_name)
            ),
            Self::Procd => format!(
                "{} {}",
                shell_quote_unix(&format!("/etc/init.d/{}", unit.name)),
                action.as_str()
            ),
            Self::Openrc => {
                let name = shell_quote_unix(&unit.name);
                match action {
                    ServiceAction::Enable => format!("rc-update add {name} default"),
                    ServiceAction::Disable => format!("rc-update --all delete {name}"),
                    _ => format!("rc-service {name} {}", action.as_str()),
                }
            }
        }
    }

    /// A systemd `--user` unit MUST run as the current user; running it through
    /// `sudo` would talk to root's user manager instead of the current account's.
    pub fn needs_root(self, unit: &ServiceUnit) -> bool {
        match self {
            Self::Systemd => unit.scope == ServiceScope::System,
            Self::Procd | Self::Openrc => true,
        }
    }

    pub fn recent_log_command(self, unit: &ServiceUnit, lines: u32) -> Option<String> {
        match self {
            Self::Systemd => Some(format!(
                "env LC_MESSAGES=C {} --no-pager --output=short-iso -n {lines} -u {}",
                Self::journalctl(unit.scope),
                shell_quote_unix(&unit.full_name)
            )),
            Self::Procd => {
                let pat = format!("(^|[[:space:]]){}(\\[[0-9]+\\])?:", escape_posix_ere(&unit.name));
                Some(format!(
                    "out=$(logread -e {}) || exit $?; [ -n \"$out\" ] && printf '%s\\n' \"$out\" | tail -n {lines} || true",
                    shell_quote_unix(&pat)
                ))
            }
            Self::Openrc => None,
        }
    }

    pub fn follow_log_command(self, unit: &ServiceUnit, lines: u32) -> Option<String> {
        match self {
            Self::Systemd => Some(format!(
                "{} --no-pager --output=short-iso -n {lines} -f -u {}",
                Self::journalctl(unit.scope),
                shell_quote_unix(&unit.full_name)
            )),
            Self::Procd => {
                let pat = format!("(^|[[:space:]]){}(\\[[0-9]+\\])?:", escape_posix_ere(&unit.name));
                Some(format!("logread -e {} -f", shell_quote_unix(&pat)))
            }
            Self::Openrc => None,
        }
    }

    pub fn definition_command(self, unit: &ServiceUnit) -> String {
        match self {
            Self::Systemd => format!(
                "{} cat --no-pager -- {}",
                Self::systemctl(unit.scope),
                shell_quote_unix(&unit.full_name)
            ),
            Self::Procd => {
                format!("cat {}", shell_quote_unix(&format!("/etc/init.d/{}", unit.name)))
            }
            Self::Openrc => {
                let etc = shell_quote_unix(&format!("/etc/init.d/{}", unit.name));
                let local = shell_quote_unix(&format!("/usr/local/etc/init.d/{}", unit.name));
                format!("if [ -r {etc} ]; then cat {etc}; else cat {local}; fi")
            }
        }
    }

    pub fn unit_status_command(self, unit: &ServiceUnit) -> String {
        match self {
            Self::Systemd => format!(
                "{} status --no-pager --full -- {}",
                Self::systemctl(unit.scope),
                shell_quote_unix(&unit.full_name)
            ),
            Self::Procd => format!(
                "{} status",
                shell_quote_unix(&format!("/etc/init.d/{}", unit.name))
            ),
            Self::Openrc => format!("rc-service {} status", shell_quote_unix(&unit.name)),
        }
    }
}

// ---------------------------------------------------------------------------
// systemd parsing
// ---------------------------------------------------------------------------

pub struct SystemdOutputs<'a> {
    pub system_list: &'a CommandOutput,
    pub system_unit_files: &'a CommandOutput,
    pub system_details: &'a CommandOutput,
    pub user_list: &'a CommandOutput,
    pub user_unit_files: &'a CommandOutput,
    pub user_details: &'a CommandOutput,
}

fn merge_scope_units(
    loaded: Vec<ServiceUnit>,
    installed_files: Vec<ServiceUnit>,
) -> Vec<ServiceUnit> {
    let mut index_by_key: HashMap<String, usize> = loaded
        .iter()
        .enumerate()
        .map(|(i, u)| (u.key(), i))
        .collect();
    let mut merged = loaded;
    for unit in installed_files {
        if let Some(&idx) = index_by_key.get(&unit.key()) {
            // Preserve startup metadata from `list-unit-files` on loaded units in
            // case `systemctl show` fails or omits `UnitFileState`.
            let target = &mut merged[idx];
            if target.unit_file_state.is_none() {
                target.unit_file_state = unit.unit_file_state;
            }
            if target.enabled.is_none() && unit.enabled.is_some() {
                target.set_enabled(unit.enabled);
            }
        } else {
            index_by_key.insert(unit.key(), merged.len());
            merged.push(unit);
        }
    }
    merged
}

pub fn parse_systemd_listing(
    outputs: &SystemdOutputs<'_>,
) -> Result<ServiceListing, ServiceLoadError> {
    if !outputs.system_list.succeeded() {
        return Err(ServiceLoadError {
            detail: outputs.system_list.combined().trim().to_string(),
        });
    }
    let system_loaded = parse_list_units(&outputs.system_list.stdout, ServiceScope::System);
    let sys_files_failed = !outputs.system_unit_files.succeeded();
    let system_files = if sys_files_failed {
        Vec::new()
    } else {
        parse_unit_files(&outputs.system_unit_files.stdout, ServiceScope::System)
    };
    let system_units = merge_scope_units(system_loaded, system_files);

    let user_failed = !outputs.user_list.succeeded();
    let user_files_failed = !user_failed && !outputs.user_unit_files.succeeded();
    let user_units = if user_failed {
        Vec::new()
    } else {
        let user_loaded = parse_list_units(&outputs.user_list.stdout, ServiceScope::User);
        let user_files = if user_files_failed {
            Vec::new()
        } else {
            parse_unit_files(&outputs.user_unit_files.stdout, ServiceScope::User)
        };
        merge_scope_units(user_loaded, user_files)
    };

    let mut details_failed = sys_files_failed || user_files_failed;
    let mut system_sampled_at_millis = None;
    let mut user_sampled_at_millis = None;
    let mut by_key: HashMap<String, SystemdUnitDetails> = HashMap::new();
    for (scope, output) in [
        (ServiceScope::System, outputs.system_details),
        (ServiceScope::User, outputs.user_details),
    ] {
        if !output.succeeded() {
            if scope == ServiceScope::System || !user_failed {
                details_failed = true;
            }
            continue;
        }
        let details = parse_details(&output.stdout);
        match scope {
            ServiceScope::System => {
                system_sampled_at_millis = system_sampled_at_millis.or(details.sampled_at_millis);
            }
            ServiceScope::User => {
                user_sampled_at_millis = user_sampled_at_millis.or(details.sampled_at_millis);
            }
        }
        for (id, detail) in details.units {
            by_key.insert(format!("{}:{id}", scope.as_str()), detail);
        }
    }

    let mut units: Vec<ServiceUnit> = user_units
        .iter()
        .chain(system_units.iter())
        .map(|unit| with_details(unit, by_key.get(&unit.key())))
        .collect();
    units.sort_by(compare_services);

    Ok(ServiceListing {
        units,
        notice: if user_failed {
            Some(ServiceListingNotice::UserScopeUnavailable)
        } else if details_failed {
            Some(ServiceListingNotice::DetailsUnavailable)
        } else {
            None
        },
        detail: if user_failed {
            outputs.user_list.detail()
        } else if details_failed {
            outputs
                .system_details
                .detail()
                .or_else(|| outputs.user_details.detail())
                .or_else(|| sys_files_failed.then(|| outputs.system_unit_files.detail()).flatten())
                .or_else(|| user_files_failed.then(|| outputs.user_unit_files.detail()).flatten())
        } else {
            None
        },
        sampled_at_millis: system_sampled_at_millis.or(user_sampled_at_millis),
        system_sampled_at_millis,
        user_sampled_at_millis,
    })
}

/// Parses `systemctl list-unit-files` rows (`UNIT_FILE STATE [PRESET]`), skipping
/// uninstantiated template files (`foo@.service`) so installed-but-unloaded
/// units remain discoverable and actionable.
pub fn parse_unit_files(output: &str, scope: ServiceScope) -> Vec<ServiceUnit> {
    let mut units = Vec::new();
    for line in output.split('\n') {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let parts: Vec<&str> = trimmed.split_whitespace().collect();
        if parts.len() < 2 {
            continue;
        }
        let full_name = parts[0];
        let Some(last_dot) = full_name.rfind('.').filter(|index| *index > 0) else {
            continue;
        };
        let base_name = &full_name[..last_dot];
        // Uninstantiated templates (`getty@.service`) cannot be started directly.
        if base_name.ends_with('@') {
            continue;
        }
        let Some(unit_type) = ServiceUnitType::parse(&full_name[last_dot + 1..]) else {
            continue;
        };
        let file_state = parts[1].to_string();
        let enabled = match file_state.as_str() {
            "enabled" | "enabled-runtime" => Some(true),
            "disabled" => Some(false),
            _ => None,
        };
        let mut unit = ServiceUnit::new(base_name, unit_type, scope, ServiceState::Stopped);
        unit.unit_file_state = Some(file_state);
        unit.set_enabled(enabled);
        units.push(unit);
    }
    units
}

pub fn parse_list_units(output: &str, scope: ServiceScope) -> Vec<ServiceUnit> {
    let mut units = Vec::new();
    for line in output.split('\n') {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let parts: Vec<&str> = trimmed.split_whitespace().collect();
        if parts.len() < 4 {
            continue;
        }
        let full_name = parts[0];
        let Some(last_dot) = full_name.rfind('.').filter(|index| *index > 0) else {
            continue;
        };
        let Some(unit_type) = ServiceUnitType::parse(&full_name[last_dot + 1..]) else {
            continue;
        };
        let Some(state) = ServiceState::from_systemd_active(&parts[2].to_ascii_lowercase()) else {
            continue;
        };

        let mut unit = ServiceUnit::new(&full_name[..last_dot], unit_type, scope, state);
        unit.sub_state = (!parts[3].is_empty()).then(|| parts[3].to_string());
        unit.description = (parts.len() > 4).then(|| parts[4..].join(" "));
        units.push(unit);
    }
    units
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct SystemdUnitDetails {
    pub active_state: Option<ServiceState>,
    pub unit_file_state: Option<String>,
    pub sub_state: Option<String>,
    pub result: Option<String>,
    pub exit_status: Option<i32>,
    pub memory_bytes: Option<i64>,
    pub active_enter_millis: Option<i64>,
    pub active_exit_millis: Option<i64>,
    pub inactive_enter_millis: Option<i64>,
    pub inactive_exit_millis: Option<i64>,
    pub next_elapse_millis: Option<i64>,
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct SystemdDetails {
    pub sampled_at_millis: Option<i64>,
    pub units: HashMap<String, SystemdUnitDetails>,
}

pub fn parse_details(output: &str) -> SystemdDetails {
    let lines: Vec<&str> = output.split('\n').collect();
    let (mut sampled_at_millis, start) = match lines.first() {
        Some(first) => match first.trim().parse::<i64>() {
            Ok(seconds) => (Some(seconds * 1000), 1),
            Err(_) => (None, 0),
        },
        None => (None, 0),
    };

    let mut details = SystemdDetails { sampled_at_millis: None, units: HashMap::new() };
    let mut block: HashMap<&str, &str> = HashMap::new();
    let mut flush = |block: &mut HashMap<&str, &str>| {
        let id = block.get("Id").filter(|id| !id.is_empty()).map(|id| (*id).to_string());
        if let Some(id) = id {
            details.units.insert(id, details_from_block(block));
        }
        block.clear();
    };

    for line in lines.into_iter().skip(start) {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            flush(&mut block);
            continue;
        }
        if let Some(ts_str) = trimmed.strip_prefix("__SBM_NOW__=") {
            if let Ok(seconds) = ts_str.trim().parse::<i64>() {
                sampled_at_millis = Some(seconds * 1000);
            }
            continue;
        }
        if let Some(eq) = line.find('=').filter(|index| *index > 0) {
            block.insert(&line[..eq], line[eq + 1..].trim());
        }
    }
    flush(&mut block);
    details.sampled_at_millis = sampled_at_millis;
    details
}

fn details_from_block(block: &HashMap<&str, &str>) -> SystemdUnitDetails {
    let text = |key: &str| -> Option<String> {
        block.get(key).map(|v| v.trim()).filter(|v| !v.is_empty()).map(str::to_string)
    };
    let time = |key: &str| -> Option<i64> { block.get(key).and_then(|v| parse_timestamp(v)) };

    let result = text("Result");
    let active_state = text("ActiveState")
        .and_then(|s| ServiceState::from_systemd_active(&s.to_ascii_lowercase()));
    SystemdUnitDetails {
        active_state,
        unit_file_state: text("UnitFileState"),
        sub_state: text("SubState"),
        result: result.filter(|value| value != "success"),
        exit_status: block.get("ExecMainStatus").and_then(|v| v.trim().parse::<i32>().ok()),
        memory_bytes: block.get("MemoryCurrent").and_then(|v| parse_memory(v)),
        active_enter_millis: time("ActiveEnterTimestamp"),
        active_exit_millis: time("ActiveExitTimestamp"),
        inactive_enter_millis: time("InactiveEnterTimestamp"),
        inactive_exit_millis: time("InactiveExitTimestamp"),
        next_elapse_millis: time("NextElapseUSecRealtime"),
    }
}

fn parse_ascii_digits<T: std::str::FromStr>(bytes: &[u8]) -> Option<T> {
    if bytes.is_empty() || !bytes.iter().all(u8::is_ascii_digit) {
        return None;
    }
    std::str::from_utf8(bytes).ok()?.parse::<T>().ok()
}

/// Parses `... YYYY-MM-DD HH:MM:SS UTC` into Unix milliseconds without regex.
pub fn parse_timestamp(value: &str) -> Option<i64> {
    let trimmed = value.trim();
    let without_tz = trimmed.strip_suffix(" UTC")?;
    let bytes = without_tz.as_bytes();
    if bytes.len() < 19 {
        return None;
    }
    let tail = &bytes[bytes.len() - 19..];
    if tail[4] != b'-'
        || tail[7] != b'-'
        || tail[10] != b' '
        || tail[13] != b':'
        || tail[16] != b':'
    {
        return None;
    }
    let year: i32 = parse_ascii_digits(&tail[0..4])?;
    let month: u32 = parse_ascii_digits(&tail[5..7])?;
    let day: u32 = parse_ascii_digits(&tail[8..10])?;
    let hour: u32 = parse_ascii_digits(&tail[11..13])?;
    let minute: u32 = parse_ascii_digits(&tail[14..16])?;
    let second: u32 = parse_ascii_digits(&tail[17..19])?;
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) || hour > 23 || minute > 59 || second > 60 {
        return None;
    }
    Some(utc_millis(year, month, day, hour, minute, second))
}

fn days_from_civil(year: i32, month: u32, day: u32) -> i64 {
    let y = if month <= 2 { year - 1 } else { year } as i64;
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let m = i64::from(month);
    let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + i64::from(day) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

fn utc_millis(year: i32, month: u32, day: u32, hour: u32, minute: u32, second: u32) -> i64 {
    days_from_civil(year, month, day) * 86_400_000
        + i64::from(hour) * 3_600_000
        + i64::from(minute) * 60_000
        + i64::from(second) * 1_000
}

pub fn parse_memory(value: &str) -> Option<i64> {
    value.trim().parse::<i64>().ok().filter(|bytes| *bytes >= 0)
}

pub fn with_details(unit: &ServiceUnit, details: Option<&SystemdUnitDetails>) -> ServiceUnit {
    let Some(details) = details else {
        return unit.clone();
    };
    let mut merged = unit.clone();
    if let Some(state) = details.active_state {
        merged.state = state;
        merged.needs_attention = state.needs_attention();
        merged.sub_state = details.sub_state.clone().or_else(|| unit.sub_state.clone());
        merged.since_millis = match state {
            ServiceState::Running => details.active_enter_millis,
            ServiceState::Stopped | ServiceState::Failed => details.inactive_enter_millis,
            ServiceState::Starting => details.inactive_exit_millis,
            ServiceState::Stopping => details.active_exit_millis,
            ServiceState::Unknown => None,
        };
    }
    if let Some(ref ufs) = details.unit_file_state {
        merged.unit_file_state = Some(ufs.clone());
    }
    let effective_enabled = match merged.unit_file_state.as_deref() {
        Some("enabled" | "enabled-runtime") => Some(true),
        Some("disabled") => Some(false),
        Some(_) => None,
        None => merged.enabled,
    };
    merged.set_enabled(effective_enabled);
    let failed = merged.state == ServiceState::Failed;
    merged.result = failed.then(|| details.result.clone()).flatten();
    merged.exit_status = (failed && details.result.as_deref() == Some("exit-code"))
        .then_some(details.exit_status)
        .flatten();
    merged.memory_bytes = details.memory_bytes;
    merged.next_elapse_millis = (merged.unit_type == ServiceUnitType::Timer)
        .then_some(details.next_elapse_millis)
        .flatten();
    merged
}

// ---------------------------------------------------------------------------
// Logs
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ServiceLogLine {
    pub time: Option<String>,
    pub text: String,
}

impl ServiceLogLine {
    pub fn format_display(&self) -> String {
        match &self.time {
            Some(t) => format!("[{t}] {}", self.text),
            None => self.text.clone(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Default, Serialize)]
pub struct ServiceLog {
    pub lines: Vec<ServiceLogLine>,
    pub unreadable: bool,
}

/// Parses `YYYY-MM-DDTHH:MM:SS<tz> <host> <message>` without regex.
fn parse_journal_line(line: &str) -> ServiceLogLine {
    let b = line.as_bytes();
    if b.len() >= 22
        && b[4] == b'-'
        && b[7] == b'-'
        && b[10] == b'T'
        && b[13] == b':'
        && b[16] == b':'
        && b[0..4].iter().all(u8::is_ascii_digit)
        && b[5..7].iter().all(u8::is_ascii_digit)
        && b[8..10].iter().all(u8::is_ascii_digit)
        && b[11..13].iter().all(u8::is_ascii_digit)
        && b[14..16].iter().all(u8::is_ascii_digit)
        && b[17..19].iter().all(u8::is_ascii_digit)
    {
        if let Some(sp1_rel) = line[19..].find(' ') {
            let after_ts = &line[19 + sp1_rel + 1..];
            if let Some(sp2) = after_ts.find(' ') {
                if sp2 > 0 {
                    return ServiceLogLine {
                        time: Some(line[11..19].to_string()),
                        text: after_ts[sp2 + 1..].to_string(),
                    };
                }
            }
        }
    }
    ServiceLogLine { time: None, text: line.to_string() }
}

pub fn parse_journal(stdout: &str, stderr: &str) -> ServiceLog {
    let normalized = normalize_newlines(stdout);
    let lines = normalized
        .split('\n')
        .filter(|line| !line.trim().is_empty() && !line.starts_with("-- "))
        .map(parse_journal_line)
        .collect::<Vec<_>>();

    let unreadable = lines.is_empty()
        && (stderr.contains("insufficient permissions")
            || stderr.contains("not seeing messages from other users"));
    ServiceLog { lines, unreadable }
}

// ---------------------------------------------------------------------------
// Procd
// ---------------------------------------------------------------------------

pub const PROCD_CATALOG_SCRIPT: &str = r#"
if [ ! -d /etc/init.d ]; then exit 1; fi
for path in /etc/init.d/*; do
  [ -f "$path" ] && [ -x "$path" ] || continue
  name=${path##*/}
  enabled=0
  for link in /etc/rc.d/S??"$name"; do
    if [ -e "$link" ]; then enabled=1; break; fi
  done
  printf '%s\t%s\n' "$name" "$enabled"
done
"#;

pub const PROCD_STATUS_COMMAND: &str = "ubus call service list";

pub struct ProcdOutputs<'a> {
    pub catalog: &'a CommandOutput,
    pub status: &'a CommandOutput,
}

pub fn parse_procd_listing(outputs: &ProcdOutputs<'_>) -> Result<ServiceListing, ServiceLoadError> {
    if !outputs.catalog.succeeded() {
        return Err(ServiceLoadError {
            detail: outputs.catalog.combined().trim().to_string(),
        });
    }
    let enabled_by_name = parse_procd_catalog(&outputs.catalog.stdout);

    let mut status_failed = false;
    let mut detail = None;
    let mut states = HashMap::new();
    if outputs.status.succeeded() {
        match parse_procd_states(&outputs.status.stdout) {
            Ok(parsed) => states = parsed,
            Err(error) => {
                status_failed = true;
                detail = Some(error.to_string());
            }
        }
    } else {
        status_failed = true;
        detail = outputs.status.detail();
    }

    let mut units = enabled_by_name
        .iter()
        .map(|(name, enabled)| {
            let state = states.get(name).copied().unwrap_or(ServiceState::Unknown);
            let mut unit = ServiceUnit::new(name, ServiceUnitType::Service, ServiceScope::System, state);
            unit.set_enabled(Some(*enabled));
            unit
        })
        .collect::<Vec<_>>();
    units.sort_by(compare_services);

    Ok(ServiceListing {
        units,
        notice: status_failed.then_some(ServiceListingNotice::DetailsUnavailable),
        detail,
        sampled_at_millis: None,
        system_sampled_at_millis: None,
        user_sampled_at_millis: None,
    })
}

pub fn parse_procd_catalog(output: &str) -> BTreeMap<String, bool> {
    let mut services = BTreeMap::new();
    for line in output.split('\n') {
        let parts: Vec<&str> = line.trim().split('\t').collect();
        if parts.len() != 2 || parts[0].is_empty() {
            continue;
        }
        services.insert(parts[0].to_string(), parts[1] == "1");
    }
    services
}

pub fn parse_procd_states(output: &str) -> Result<HashMap<String, ServiceState>, String> {
    let decoded: serde_json::Value = serde_json::from_str(output).map_err(|e| e.to_string())?;
    let Some(services) = decoded.as_object() else {
        return Err("procd service list is not an object".into());
    };
    let mut states = HashMap::new();
    for (name, service) in services {
        let Some(service) = service.as_object() else {
            states.insert(name.clone(), ServiceState::Unknown);
            continue;
        };
        let running = service
            .get("instances")
            .and_then(|v| v.as_object())
            .is_some_and(|instances| {
                instances
                    .values()
                    .any(|inst| inst.get("running") == Some(&serde_json::Value::Bool(true)))
            });
        states.insert(
            name.clone(),
            if running { ServiceState::Running } else { ServiceState::Stopped },
        );
    }
    Ok(states)
}

/// Parses `Wed Sep 16 21:09:58 2026 daemon.err dnsmasq[1234]: message` without regex.
fn parse_logread_line(line: &str) -> ServiceLogLine {
    let b = line.as_bytes();
    if b.len() >= 25
        && b[0..3].iter().all(u8::is_ascii_alphabetic)
        && b[3] == b' '
        && b[4..7].iter().all(u8::is_ascii_alphabetic)
        && b[7] == b' '
    {
        let mut idx = 8;
        while idx < b.len() && b[idx] == b' ' {
            idx += 1;
        }
        let day_start = idx;
        while idx < b.len() && b[idx].is_ascii_digit() {
            idx += 1;
        }
        if idx > day_start && idx + 15 < b.len() && b[idx] == b' ' {
            let time_start = idx + 1;
            let t = &b[time_start..time_start + 8];
            let yr_start = time_start + 9;
            if t[2] == b':'
                && t[5] == b':'
                && t[0..2].iter().all(u8::is_ascii_digit)
                && t[3..5].iter().all(u8::is_ascii_digit)
                && t[6..8].iter().all(u8::is_ascii_digit)
                && b[time_start + 8] == b' '
                && b[yr_start..yr_start + 4].iter().all(u8::is_ascii_digit)
                && b[yr_start + 4] == b' '
            {
                let after_year = &line[yr_start + 5..];
                if let Some(sp) = after_year.find(' ') {
                    if sp > 0 {
                        return ServiceLogLine {
                            time: Some(line[time_start..time_start + 8].to_string()),
                            text: after_year[sp + 1..].to_string(),
                        };
                    }
                }
            }
        }
    }
    ServiceLogLine { time: None, text: line.to_string() }
}

pub fn parse_logread(output: &str) -> Vec<ServiceLogLine> {
    let normalized = normalize_newlines(output);
    normalized
        .split('\n')
        .filter(|line| !line.trim().is_empty())
        .map(parse_logread_line)
        .collect()
}

// ---------------------------------------------------------------------------
// OpenRC
// ---------------------------------------------------------------------------

pub const OPENRC_CATALOG_SCRIPT: &str = r#"
for directory in /etc/init.d /usr/local/etc/init.d; do
  [ -d "$directory" ] || continue
  for path in "$directory"/*; do
    [ -f "$path" ] && [ -x "$path" ] || continue
    printf '%s\n' "${path##*/}"
  done
done
"#;

pub const OPENRC_STATUS_COMMAND: &str = "rc-status -s -C";
pub const OPENRC_STARTUP_COMMAND: &str = "rc-update show";

pub struct OpenRcOutputs<'a> {
    pub catalog: &'a CommandOutput,
    pub status: &'a CommandOutput,
    pub startup: &'a CommandOutput,
}

pub fn parse_openrc_listing(outputs: &OpenRcOutputs<'_>) -> Result<ServiceListing, ServiceLoadError> {
    if !outputs.status.succeeded() {
        return Err(ServiceLoadError {
            detail: outputs.status.combined().trim().to_string(),
        });
    }
    let states = parse_openrc_status(&outputs.status.stdout);

    let can_report_startup = outputs.startup.succeeded();
    let enabled_names = if can_report_startup {
        parse_openrc_enabled(&outputs.startup.stdout)
    } else {
        BTreeSet::new()
    };
    let catalog = if outputs.catalog.succeeded() {
        parse_openrc_catalog(&outputs.catalog.stdout)
    } else {
        BTreeSet::new()
    };

    let names: BTreeSet<&String> = catalog.iter().chain(states.keys()).collect();
    let detail = [
        (!outputs.catalog.succeeded()).then(|| outputs.catalog.combined().trim().to_string()),
        (!can_report_startup).then(|| outputs.startup.combined().trim().to_string()),
    ]
    .into_iter()
    .flatten()
    .filter(|part| !part.is_empty())
    .collect::<Vec<_>>()
    .join("\n");

    let mut units = names
        .into_iter()
        .map(|name| {
            let state = states.get(name).copied().unwrap_or(ServiceState::Unknown);
            let mut unit = ServiceUnit::new(name.as_str(), ServiceUnitType::Service, ServiceScope::System, state);
            unit.set_enabled(can_report_startup.then(|| enabled_names.contains(name)));
            unit
        })
        .collect::<Vec<_>>();
    units.sort_by(compare_services);

    let complete = can_report_startup && outputs.catalog.succeeded();
    Ok(ServiceListing {
        units,
        notice: (!complete).then_some(ServiceListingNotice::DetailsUnavailable),
        detail: (!detail.is_empty()).then_some(detail),
        sampled_at_millis: None,
        system_sampled_at_millis: None,
        user_sampled_at_millis: None,
    })
}

pub fn parse_openrc_catalog(output: &str) -> BTreeSet<String> {
    output
        .split('\n')
        .map(str::trim)
        .filter(|line| !line.is_empty())
        .map(str::to_string)
        .collect()
}

/// Parses `acpid  [  started  ]` without regex.
pub fn parse_openrc_status(output: &str) -> HashMap<String, ServiceState> {
    let normalized = normalize_newlines(output);
    let mut states = HashMap::new();
    for line in normalized.split('\n') {
        let trimmed = line.trim();
        let Some(without_end) = trimmed.strip_suffix(']') else {
            continue;
        };
        let Some((left, state_raw)) = without_end.rsplit_once('[') else {
            continue;
        };
        if !left.ends_with(char::is_whitespace) {
            continue;
        }
        let name = left.trim();
        if name.is_empty() || name.contains(char::is_whitespace) {
            continue;
        }
        let state_trimmed = state_raw.trim();
        if state_trimmed.is_empty() || state_trimmed.contains(']') {
            continue;
        }
        states.insert(name.to_string(), ServiceState::from_openrc(state_trimmed));
    }
    states
}

/// Parses `name | runlevel ...` without regex.
pub fn parse_openrc_enabled(output: &str) -> BTreeSet<String> {
    let normalized = normalize_newlines(output);
    let mut services = BTreeSet::new();
    for line in normalized.split('\n') {
        let Some((left, right)) = line.split_once('|') else {
            continue;
        };
        let name = left.trim();
        if name.is_empty()
            || name.contains(char::is_whitespace)
            || name.eq_ignore_ascii_case("service")
        {
            continue;
        }
        if !right.trim().is_empty() {
            services.insert(name.to_string());
        }
    }
    services
}

pub fn parse_recent_log(manager: ServiceManagerType, output: &CommandOutput) -> Option<ServiceLog> {
    match manager {
        ServiceManagerType::Systemd => {
            let log = parse_journal(&output.stdout, &output.stderr);
            (output.succeeded() || !log.lines.is_empty() || log.unreadable).then_some(log)
        }
        ServiceManagerType::Procd if !output.succeeded() && output.stdout.trim().is_empty() => None,
        ServiceManagerType::Procd => Some(ServiceLog { lines: parse_logread(&output.stdout), unreadable: false }),
        ServiceManagerType::Openrc => None,
    }
}

// ---------------------------------------------------------------------------
// Formatting helpers
// ---------------------------------------------------------------------------

pub fn format_bytes(bytes: i64) -> String {
    if bytes < 0 {
        return "—".into();
    }
    let b = bytes as f64;
    if b < 1024.0 {
        format!("{bytes} B")
    } else if b < 1024.0 * 1024.0 {
        format!("{:.1} KiB", b / 1024.0)
    } else if b < 1024.0 * 1024.0 * 1024.0 {
        format!("{:.1} MiB", b / (1024.0 * 1024.0))
    } else {
        format!("{:.2} GiB", b / (1024.0 * 1024.0 * 1024.0))
    }
}

pub fn format_short_duration(millis: i64) -> String {
    let secs = millis.unsigned_abs() / 1000;
    if secs < 60 {
        format!("{secs}s")
    } else if secs < 3600 {
        format!("{}m", secs / 60)
    } else if secs < 86_400 {
        let h = secs / 3600;
        let m = (secs % 3600) / 60;
        if m == 0 { format!("{h}h") } else { format!("{h}h {m}m") }
    } else {
        let d = secs / 86_400;
        let h = (secs % 86_400) / 3600;
        if h == 0 { format!("{d}d") } else { format!("{d}d {h}h") }
    }
}

pub fn format_since_label(unit: &ServiceUnit, sampled_at_millis: Option<i64>) -> Option<String> {
    let (since, now) = (unit.since_millis?, sampled_at_millis?);
    let diff = now.saturating_sub(since);
    if diff < 0 {
        return None;
    }
    let dur = format_short_duration(diff);
    match unit.state {
        ServiceState::Running => Some(format!("up {dur}")),
        ServiceState::Failed | ServiceState::Stopped => Some(format!("stopped {dur} ago")),
        ServiceState::Starting | ServiceState::Stopping => Some(dur),
        ServiceState::Unknown => None,
    }
}

pub fn format_next_elapse_label(unit: &ServiceUnit, sampled_at_millis: Option<i64>) -> Option<String> {
    let (next, now) = (unit.next_elapse_millis?, sampled_at_millis?);
    let diff = next.saturating_sub(now);
    if diff <= 0 {
        Some("due".into())
    } else {
        Some(format!("in {}", format_short_duration(diff)))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_probe_variants() {
        assert_eq!(parse_probe("systemd\tDebian GNU/Linux 12").manager_type, Some(ServiceManagerType::Systemd));
        assert_eq!(parse_probe("procd\tOpenWrt 24.10").manager_type, Some(ServiceManagerType::Procd));
        assert_eq!(parse_probe("openrc\tAlpine Linux").manager_type, Some(ServiceManagerType::Openrc));

        let unsupported = parse_probe("runit\tVoid Linux");
        assert_eq!(unsupported.manager_type, None);
        assert_eq!(unsupported.description(), "runit (Void Linux)");

        let unknown = parse_probe("unknown\t");
        assert_eq!(unknown.detected_name, "");
        assert_eq!(unknown.os_name, "");
    }

    #[test]
    fn parses_systemd_list_and_details_without_regex() {
        let list = "\
sshd.service loaded active running OpenSSH server daemon
broken.service loaded failed failed Broken daemon
backup.timer loaded active waiting Daily backup timer
ignored.target loaded active active Multi-User System
";
        let units = parse_list_units(list, ServiceScope::System);
        assert_eq!(units.len(), 3);
        assert_eq!(units[0].full_name, "sshd.service");
        assert_eq!(units[1].state, ServiceState::Failed);
        assert_eq!(units[2].unit_type, ServiceUnitType::Timer);

        let details_raw = "\
Id=sshd.service
ActiveState=active
UnitFileState=enabled
SubState=running
Result=success
ExecMainStatus=0
MemoryCurrent=12582912
ActiveEnterTimestamp=Mon 2026-02-02 00:00:00 UTC

Id=broken.service
ActiveState=failed
UnitFileState=disabled
SubState=failed
Result=exit-code
ExecMainStatus=127
MemoryCurrent=[not set]
InactiveEnterTimestamp=Mon 2026-02-02 01:00:00 UTC

__SBM_NOW__=1770000000
";
        let parsed = parse_details(details_raw);
        assert_eq!(parsed.sampled_at_millis, Some(1_770_000_000_000));
        let sshd = with_details(&units[0], parsed.units.get("sshd.service"));
        assert_eq!(sshd.enabled, Some(true));
        assert_eq!(sshd.memory_bytes, Some(12_582_912));
        assert!(sshd.since_millis.is_some());
        assert_eq!(sshd.result, None);

        let broken = with_details(&units[1], parsed.units.get("broken.service"));
        assert_eq!(broken.enabled, Some(false));
        assert_eq!(broken.result.as_deref(), Some("exit-code"));
        assert_eq!(broken.exit_status, Some(127));
        assert_eq!(broken.problem_line().as_deref(), Some("Exited with status 127"));
    }

    #[test]
    fn parses_timestamps_strictly() {
        assert_eq!(parse_timestamp("Thu 1970-01-01 00:00:00 UTC"), Some(0));
        assert_eq!(parse_timestamp("Wed 2026-09-16 04:04:31 UTC"), Some(1_789_531_471_000));
        assert_eq!(parse_timestamp("Wed 2026-09-16 04:04:31 CST"), None);
        assert_eq!(parse_timestamp("n/a"), None);
        assert_eq!(parse_timestamp(""), None);
    }

    #[test]
    fn parses_journal_and_logread_without_regex() {
        let j = parse_journal(
            "-- Boot abc --\n2026-09-16T21:09:58+0800 pve sshd[12]: Accepted key\r\nplain line\n",
            "",
        );
        assert!(!j.unreadable);
        assert_eq!(j.lines.len(), 2);
        assert_eq!(j.lines[0].time.as_deref(), Some("21:09:58"));
        assert_eq!(j.lines[0].text, "sshd[12]: Accepted key");
        assert_eq!(j.lines[1].time, None);
        assert_eq!(j.lines[1].text, "plain line");

        let denied = parse_journal("", "Hint: You are currently not seeing messages from other users and the system.");
        assert!(denied.unreadable);

        let lr = parse_logread("Wed Sep 16 21:09:58 2026 daemon.err dnsmasq[1234]: lease expired\n");
        assert_eq!(lr.len(), 1);
        assert_eq!(lr[0].time.as_deref(), Some("21:09:58"));
        assert_eq!(lr[0].text, "dnsmasq[1234]: lease expired");
    }

    #[test]
    fn parses_openrc_and_procd_without_regex() {
        let status = parse_openrc_status(" acpid     [  started  ]\n nginx [ crashed ]\n bad line\n");
        assert_eq!(status.get("acpid"), Some(&ServiceState::Running));
        assert_eq!(status.get("nginx"), Some(&ServiceState::Failed));
        assert_eq!(status.len(), 2);

        let enabled = parse_openrc_enabled("  service | runlevel\n   sshd | default\n  local | \n");
        assert!(enabled.contains("sshd"));
        assert!(!enabled.contains("service"));
        assert!(!enabled.contains("local"));

        let procd_cat = parse_procd_catalog("dnsmasq\t1\ndropbear\t0\n");
        assert_eq!(procd_cat.get("dnsmasq"), Some(&true));
        assert_eq!(procd_cat.get("dropbear"), Some(&false));

        let procd_st = parse_procd_states(r#"{"dnsmasq":{"instances":{"cfg":{"running":true}}},"dropbear":{"instances":{}}}"#).unwrap();
        assert_eq!(procd_st.get("dnsmasq"), Some(&ServiceState::Running));
        assert_eq!(procd_st.get("dropbear"), Some(&ServiceState::Stopped));
    }

    #[test]
    fn systemd_user_scope_never_requests_root() {
        let sys_u = ServiceUnit::new("sshd", ServiceUnitType::Service, ServiceScope::System, ServiceState::Running);
        let usr_u = ServiceUnit::new("pipewire", ServiceUnitType::Service, ServiceScope::User, ServiceState::Running);
        assert!(ServiceManagerType::Systemd.needs_root(&sys_u));
        assert!(!ServiceManagerType::Systemd.needs_root(&usr_u));
        assert!(ServiceManagerType::Procd.needs_root(&sys_u));
        assert!(ServiceManagerType::Openrc.needs_root(&sys_u));
    }

    #[test]
    fn leading_dash_mount_unit_uses_double_dash_separator() {
        let root_mount = ServiceUnit::new("-", ServiceUnitType::Mount, ServiceScope::System, ServiceState::Running);
        assert_eq!(root_mount.full_name, "-.mount");
        assert_eq!(
            ServiceManagerType::Systemd.command_for(&root_mount, ServiceAction::Restart),
            "systemctl restart -- '-.mount'"
        );
        assert_eq!(
            ServiceManagerType::Systemd.definition_command(&root_mount),
            "systemctl cat --no-pager -- '-.mount'"
        );
        assert_eq!(
            ServiceManagerType::Systemd.unit_status_command(&root_mount),
            "systemctl status --no-pager --full -- '-.mount'"
        );
    }

    #[test]
    fn preserves_reloading_maintenance_and_unloaded_unit_files() {
        let loaded_out = CommandOutput {
            stdout: "\
nginx.service loaded reloading reload Reloading nginx
db.service loaded maintenance dead Maintenance mode
"
            .into(),
            stderr: String::new(),
            status: 0,
        };
        let files_out = CommandOutput {
            stdout: "\
nginx.service enabled enabled
extra.service disabled disabled
getty@.service static -
"
            .into(),
            stderr: String::new(),
            status: 0,
        };
        let sys_details = CommandOutput {
            stdout: "1770000100\nId=nginx.service\nUnitFileState=enabled\nActiveEnterTimestamp=Mon 2026-02-02 00:00:00 UTC\n".into(),
            stderr: String::new(),
            status: 0,
        };
        let user_list = CommandOutput {
            stdout: "agent.service loaded active running User agent\n".into(),
            stderr: String::new(),
            status: 0,
        };
        let user_files = CommandOutput { stdout: String::new(), stderr: String::new(), status: 0 };
        let user_details = CommandOutput {
            stdout: "1770000200\nId=agent.service\nUnitFileState=enabled\nActiveEnterTimestamp=Mon 2026-02-02 00:01:00 UTC\n".into(),
            stderr: String::new(),
            status: 0,
        };

        let listing = parse_systemd_listing(&SystemdOutputs {
            system_list: &loaded_out,
            system_unit_files: &files_out,
            system_details: &sys_details,
            user_list: &user_list,
            user_unit_files: &user_files,
            user_details: &user_details,
        })
        .unwrap();

        assert_eq!(listing.sampled_at_for(ServiceScope::System), Some(1_770_000_100_000));
        assert_eq!(listing.sampled_at_for(ServiceScope::User), Some(1_770_000_200_000));
        assert!(listing.units.iter().any(|u| u.name == "nginx" && u.state == ServiceState::Starting));
        assert!(listing.units.iter().any(|u| u.name == "db" && u.state == ServiceState::Unknown));
        assert!(listing.units.iter().any(|u| u.name == "extra" && u.enabled == Some(false)));
        assert!(!listing.units.iter().any(|u| u.name == "getty@"));
    }
}
