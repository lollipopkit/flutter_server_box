//! Standalone UFW and firewalld probe, parser, validator, reachability analyzer,
//! and lockout-safe change planner.
//!
//! Zero host crate dependencies and zero `regex` dependency so the `wasm32-wasip2`
//! component stays tiny and fast to compile.

use std::net::IpAddr;

use serde::{Deserialize, Serialize};

/// Where firewall binaries live: `/usr/sbin` is omitted from non-root `PATH` on Debian.
pub const ENV: &str = r#"export LC_ALL=C PATH="$PATH:/usr/sbin:/sbin""#;

/// POSIX single-quoted shell escaping for Unix shells.
pub fn shell_quote_unix(value: &str) -> String {
    if value.is_empty() {
        return "''".to_owned();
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

pub fn normalize_newlines(s: &str) -> String {
    if !s.contains('\r') {
        return s.to_owned();
    }
    s.replace("\r\n", "\n").replace('\r', "\n")
}

/// Runs `commands` sequentially, stopping at the first failure.
/// Normalizes exit code 2 to 1 so usage errors are not confused with sudo rejection.
pub fn script<S: AsRef<str>>(commands: &[S]) -> String {
    let mut lines = vec![ENV.to_owned(), "(".into(), "set -e".into()];
    lines.extend(commands.iter().map(|c| c.as_ref().to_owned()));
    lines.extend([
        ")".into(),
        "rc=$?".into(),
        r#"[ "$rc" -ne 2 ] || rc=1"#.into(),
        r#"exit "$rc""#.into(),
        String::new(),
    ]);
    lines.join("\n")
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FirewallKind {
    Ufw,
    Firewalld,
}

impl FirewallKind {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Ufw => "ufw",
            Self::Firewalld => "firewalld",
        }
    }

    pub fn from_str_opt(value: &str) -> Option<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "ufw" => Some(Self::Ufw),
            "firewalld" => Some(Self::Firewalld),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FirewallAccessVia {
    Ssh,
    Monitor,
}

impl FirewallAccessVia {
    pub fn label(self) -> &'static str {
        match self {
            Self::Ssh => "SSH",
            Self::Monitor => "Monitor",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct FirewallAccess {
    pub via: FirewallAccessVia,
    pub port: u16,
    pub client: Option<String>,
    pub server: Option<String>,
    pub iface: Option<String>,
}

impl FirewallAccess {
    /// Parses `SSH_CONNECTION` (`client_ip client_port server_ip server_port`).
    pub fn from_ssh_connection(value: &str) -> Option<FirewallAccess> {
        let fields: Vec<&str> = value.split_whitespace().collect();
        let [client, _, server, port] = fields[..] else {
            return None;
        };
        let client = address(unscoped(client))?;
        let server = address(unscoped(server))?;
        let port: u16 = port.parse().ok().filter(|p| *p >= 1)?;
        Some(FirewallAccess {
            via: FirewallAccessVia::Ssh,
            port,
            client: Some(client.to_string()),
            server: Some(server.to_string()),
            iface: None,
        })
    }

    pub fn label(&self) -> String {
        match (&self.client, &self.iface) {
            (Some(client), Some(iface)) => {
                format!("{} :{} ({} via {})", self.via.label(), self.port, client, iface)
            }
            (Some(client), None) => format!("{} :{} ({})", self.via.label(), self.port, client),
            (None, Some(iface)) => format!("{} :{} (via {})", self.via.label(), self.port, iface),
            (None, None) => format!("{} :{}", self.via.label(), self.port),
        }
    }

    fn client_ip(&self) -> Option<IpAddr> {
        self.client.as_deref().and_then(address)
    }

    fn server_ip(&self) -> Option<IpAddr> {
        self.server.as_deref().and_then(address)
    }
}

fn unscoped(addr: &str) -> &str {
    addr.split('%').next().unwrap_or(addr)
}

fn address(value: &str) -> Option<IpAddr> {
    value.parse().ok()
}

/// Whether a new connection like `FirewallAccess` would get through.
/// Ordered best-to-worst so `after > before` signals degradation.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FirewallReach {
    Open,
    Limited,
    Unknown,
    Blocked,
}

impl FirewallReach {
    pub fn admits(self) -> bool {
        matches!(self, Self::Open | Self::Limited)
    }

    pub fn worse_than(self, before: FirewallReach) -> bool {
        self > before
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Open => "Open",
            Self::Limited => "Limited",
            Self::Unknown => "Unknown",
            Self::Blocked => "Blocked",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct Judged {
    verdict: FirewallReach,
    sure: bool,
}

fn decide(checks: impl IntoIterator<Item = Judged>, fallback: FirewallReach) -> FirewallReach {
    let mut maybes = Vec::new();
    let mut decided = None;
    for check in checks {
        if !check.sure {
            maybes.push(check.verdict);
            continue;
        }
        decided = Some(check.verdict);
        break;
    }
    let verdict = decided.unwrap_or(fallback);
    if maybes.iter().any(|m| m.admits() != verdict.admits()) {
        return FirewallReach::Unknown;
    }
    verdict
}

/// Whether `spec` (`22`, `80,443`, `6000:6010`, `6000-6010`) covers `port`.
pub fn port_spec_covers(spec: Option<&str>, port: u16) -> bool {
    let Some(spec) = spec else { return true };
    let port = i64::from(port);
    spec.split(',').any(|part| {
        let range: Vec<&str> = part.trim().split([':', '-']).collect();
        match (
            range.first().and_then(|s| s.parse::<i64>().ok()),
            range.last().and_then(|s| s.parse::<i64>().ok()),
        ) {
            (Some(start), Some(end)) => port >= start && port <= end,
            _ => false,
        }
    })
}

/// Whether `network` (IP or CIDR) contains `addr`.
pub fn network_contains(network: &str, addr: IpAddr) -> Option<bool> {
    let (base, prefix) = match network.split_once('/') {
        Some((base, prefix)) => (base, Some(prefix)),
        None => (network, None),
    };
    let base: IpAddr = base.parse().ok()?;
    let (a, b): (Vec<u8>, Vec<u8>) = match (base, addr) {
        (IpAddr::V4(a), IpAddr::V4(b)) => (a.octets().to_vec(), b.octets().to_vec()),
        (IpAddr::V6(a), IpAddr::V6(b)) => (a.octets().to_vec(), b.octets().to_vec()),
        _ => return Some(false),
    };
    let bits = a.len() * 8;
    let prefix = match prefix {
        None => bits,
        Some(p) => p.parse::<usize>().ok().filter(|p| *p <= bits)?,
    };
    Some((0..prefix).all(|bit| {
        let mask = 0x80u8 >> (bit % 8);
        a[bit / 8] & mask == b[bit / 8] & mask
    }))
}

fn holds(network: &str, client: Option<IpAddr>) -> Option<bool> {
    network_contains(network, client?)
}

fn valid_interface(name: &str) -> bool {
    (1..=15).contains(&name.len())
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"_.+-".contains(&b))
}

fn has_control(value: &str) -> bool {
    value.chars().any(|c| c.is_control() && (c as u32) < 0x80)
}

/// Returns `Some(true)` for IPv6, `Some(false)` for IPv4, `None` for invalid.
pub fn family_of(value: &str) -> Option<bool> {
    let (host, prefix) = match value.split_once('/') {
        Some((host, prefix)) => (host, Some(prefix)),
        None => (value, None),
    };
    let v6 = address(host)?.is_ipv6();
    if let Some(prefix) = prefix {
        let bits = if v6 { 128 } else { 32 };
        prefix.parse::<u32>().ok().filter(|p| *p <= bits)?;
    }
    Some(v6)
}

#[derive(Debug, Clone, PartialEq, Eq, Default, Serialize, Deserialize)]
pub struct FirewallProbeResult {
    /// OS name from `uname -s`, e.g. `Linux`.
    pub os: Option<String>,
    pub ufw: Option<bool>,
    pub firewalld: Option<bool>,
    pub root: bool,
    pub ssh: Option<FirewallAccess>,
    /// Fallback SSH listening port discovered from `sshd_config` when `SSH_CONNECTION` is absent.
    pub ssh_config_port: Option<u16>,
    /// Listening port of `server-box-monitor` when observable (protects Monitor-managed hosts).
    pub monitor_port: Option<u16>,
}

impl FirewallProbeResult {
    pub fn is_linux(&self) -> bool {
        self.os.as_deref().is_none_or(|o| o.eq_ignore_ascii_case("linux"))
    }

    pub fn preferred(&self) -> Option<FirewallKind> {
        match (self.ufw, self.firewalld) {
            (None, None) => None,
            (Some(_), None) => Some(FirewallKind::Ufw),
            (None, Some(_)) => Some(FirewallKind::Firewalld),
            (Some(_), Some(true)) => Some(FirewallKind::Firewalld),
            (Some(_), Some(false)) => Some(FirewallKind::Ufw),
        }
    }

    pub fn has_both(&self) -> bool {
        self.ufw.is_some() && self.firewalld.is_some()
    }

    pub fn both_active(&self) -> bool {
        self.ufw == Some(true) && self.firewalld == Some(true)
    }

    /// Accesses used for lockout checking: exact `SSH_CONNECTION` (or configured SSH port)
    /// plus detected `server-box-monitor` listening port if present.
    pub fn accesses(&self) -> Vec<FirewallAccess> {
        let mut out = Vec::new();
        if let Some(ssh) = &self.ssh {
            out.push(ssh.clone());
        } else {
            out.push(FirewallAccess {
                via: FirewallAccessVia::Ssh,
                port: self.ssh_config_port.unwrap_or(22),
                client: None,
                server: None,
                iface: None,
            });
        }
        if let Some(mp) = self.monitor_port {
            out.push(FirewallAccess {
                via: FirewallAccessVia::Monitor,
                port: mp,
                client: None,
                server: None,
                iface: None,
            });
        }
        out
    }
}

pub const PROBE_OS: &str = "SrvBoxFw.Os\t";
pub const PROBE_UFW: &str = "SrvBoxFw.Ufw\t";
pub const PROBE_FIREWALLD: &str = "SrvBoxFw.Firewalld\t";
pub const PROBE_UID: &str = "SrvBoxFw.Uid\t";
pub const PROBE_SSH: &str = "SrvBoxFw.Ssh\t";
pub const PROBE_IFACE: &str = "SrvBoxFw.Iface\t";
pub const PROBE_SSH_PORT: &str = "SrvBoxFw.SshPort\t";
pub const PROBE_MONITOR_PORT: &str = "SrvBoxFw.MonitorPort\t";

/// Non-root probe script: detects OS, ufw, firewalld, uid, SSH, and Monitor access.
pub const PROBE_SCRIPT: &str = concat!(
    r#"export LC_ALL=C PATH="$PATH:/usr/sbin:/sbin""#,
    "\n",
    r#"printf 'SrvBoxFw.Os\t%s\n' "$(uname -s 2>/dev/null)"
if command -v ufw >/dev/null 2>&1; then
  printf 'SrvBoxFw.Ufw\t%s\n' "$(grep -E '^ENABLED=' /etc/ufw/ufw.conf 2>/dev/null | cut -d= -f2)"
fi
if command -v firewall-cmd >/dev/null 2>&1; then
  s=$(systemctl is-active firewalld 2>/dev/null)
  [ -n "$s" ] || s=$(firewall-cmd --state 2>&1)
  printf 'SrvBoxFw.Firewalld\t%s\n' "$s"
fi
printf 'SrvBoxFw.Uid\t%s\n' "$(id -u)"
printf 'SrvBoxFw.Ssh\t%s\n' "$SSH_CONNECTION"
if [ -n "$SSH_CONNECTION" ]; then
  set -- $SSH_CONNECTION
  printf 'SrvBoxFw.Iface\t%s\n' "$(ip -o addr show to "${3%%\%*}" 2>/dev/null | awk '{ print $2; exit }')"
else
  sp=$(grep -ihE '^[[:space:]]*Port[[:space:]]+[0-9]+' /etc/ssh/sshd_config.d/*.conf /etc/ssh/sshd_config 2>/dev/null | head -n 1 | awk '{ print $2 }')
  [ -n "$sp" ] && printf 'SrvBoxFw.SshPort\t%s\n' "$sp"
fi
mp="${SBM_LISTEN_PORT:-}"
if [ -z "$mp" ] && command -v ss >/dev/null 2>&1; then
  mp=$(ss -tlnp 2>/dev/null | awk '/server-box-mon/ { n=split($4,a,":"); if (a[n] ~ /^[0-9]+$/) { print a[n]; exit } }')
fi
[ -n "$mp" ] && printf 'SrvBoxFw.MonitorPort\t%s\n' "$mp"
"#
);

pub fn parse_probe(output: &str) -> FirewallProbeResult {
    let mut result = FirewallProbeResult::default();
    let mut iface = None;
    for raw in normalize_newlines(output).split('\n') {
        // Keep trailing tabs so markers with an empty value (`SrvBoxFw.Ufw\t`) still match.
        let line = raw.trim_end_matches('\r');
        let value = |marker: &str| line.strip_prefix(marker).map(str::trim);
        if let Some(v) = value(PROBE_OS).filter(|v| !v.is_empty()) {
            result.os = Some(v.to_owned());
        } else if let Some(v) = value(PROBE_UFW) {
            result.ufw = Some(v.replace('"', "").eq_ignore_ascii_case("yes"));
        } else if let Some(v) = value(PROBE_FIREWALLD) {
            result.firewalld = Some(v == "active" || v == "running");
        } else if let Some(v) = value(PROBE_UID) {
            result.root = v == "0";
        } else if let Some(v) = value(PROBE_SSH) {
            result.ssh = FirewallAccess::from_ssh_connection(v);
        } else if let Some(v) = value(PROBE_IFACE).filter(|v| !v.is_empty()) {
            iface = Some(v.to_owned());
        } else if let Some(v) = value(PROBE_SSH_PORT) {
            result.ssh_config_port = v.parse::<u16>().ok().filter(|p| *p >= 1);
        } else if let Some(v) = value(PROBE_MONITOR_PORT) {
            result.monitor_port = v.parse::<u16>().ok().filter(|p| *p >= 1);
        }
    }
    if let Some(ssh) = &mut result.ssh {
        ssh.iface = iface;
    }
    result
}

// ============================================================================
// UFW
// ============================================================================

pub mod ufw {
    use super::{
        ENV, FirewallAccess, FirewallReach, Judged, decide, family_of, has_control, holds,
        normalize_newlines, port_spec_covers, shell_quote_unix as quote, valid_interface,
    };
    use serde::{Deserialize, Serialize};
    use std::collections::{HashMap, HashSet};

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwAction {
        Allow,
        Deny,
        Reject,
        Limit,
    }

    impl UfwAction {
        pub fn name(self) -> &'static str {
            match self {
                Self::Allow => "allow",
                Self::Deny => "deny",
                Self::Reject => "reject",
                Self::Limit => "limit",
            }
        }

        pub fn from_name(value: &str) -> Option<Self> {
            [Self::Allow, Self::Deny, Self::Reject, Self::Limit]
                .into_iter()
                .find(|a| a.name().eq_ignore_ascii_case(value.trim()))
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwDirection {
        Incoming,
        Outgoing,
    }

    impl UfwDirection {
        pub fn token(self) -> &'static str {
            match self {
                Self::Incoming => "in",
                Self::Outgoing => "out",
            }
        }

        fn from_token(value: &str) -> Option<Self> {
            [Self::Incoming, Self::Outgoing]
                .into_iter()
                .find(|d| d.token() == value)
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwPolicy {
        Allow,
        Deny,
        Reject,
    }

    impl UfwPolicy {
        pub fn name(self) -> &'static str {
            match self {
                Self::Allow => "allow",
                Self::Deny => "deny",
                Self::Reject => "reject",
            }
        }

        pub fn from_name(value: &str) -> Option<Self> {
            [Self::Allow, Self::Deny, Self::Reject]
                .into_iter()
                .find(|p| p.name().eq_ignore_ascii_case(value.trim()))
        }

        fn from_target(value: &str) -> Option<Self> {
            match value.to_ascii_uppercase().as_str() {
                "ACCEPT" => Some(Self::Allow),
                "DROP" => Some(Self::Deny),
                "REJECT" => Some(Self::Reject),
                _ => None,
            }
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwChain {
        Incoming,
        Outgoing,
        Routed,
    }

    impl UfwChain {
        pub const ALL: [UfwChain; 3] = [Self::Incoming, Self::Outgoing, Self::Routed];

        pub fn name(self) -> &'static str {
            match self {
                Self::Incoming => "incoming",
                Self::Outgoing => "outgoing",
                Self::Routed => "routed",
            }
        }

        pub fn from_name(value: &str) -> Option<Self> {
            Self::ALL
                .into_iter()
                .find(|c| c.name().eq_ignore_ascii_case(value.trim()))
        }

        fn key(self) -> &'static str {
            match self {
                Self::Incoming => "INPUT",
                Self::Outgoing => "OUTPUT",
                Self::Routed => "FORWARD",
            }
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwLogLevel {
        Off,
        Low,
        Medium,
        High,
        Full,
    }

    impl UfwLogLevel {
        pub const ALL: [UfwLogLevel; 5] = [Self::Off, Self::Low, Self::Medium, Self::High, Self::Full];

        pub fn name(self) -> &'static str {
            match self {
                Self::Off => "off",
                Self::Low => "low",
                Self::Medium => "medium",
                Self::High => "high",
                Self::Full => "full",
            }
        }

        pub fn from_name(value: &str) -> Option<Self> {
            Self::ALL
                .into_iter()
                .find(|v| v.name().eq_ignore_ascii_case(value.trim()))
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwIpVersion {
        V4,
        V6,
        Both,
    }

    impl UfwIpVersion {
        pub fn badge(self) -> &'static str {
            match self {
                Self::V4 => "IPv4",
                Self::V6 => "IPv6",
                Self::Both => "IPv4/6",
            }
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwLog {
        Log,
        LogAll,
    }

    impl UfwLog {
        pub fn token(self) -> &'static str {
            match self {
                Self::Log => "log",
                Self::LogAll => "log-all",
            }
        }

        pub fn from_token(value: &str) -> Option<Self> {
            [Self::Log, Self::LogAll]
                .into_iter()
                .find(|l| l.token().eq_ignore_ascii_case(value.trim()))
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Default, Serialize, Deserialize)]
    pub struct UfwEndpoint {
        pub address: Option<String>,
        pub port: Option<String>,
        pub app: Option<String>,
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct UfwRule {
        pub action: UfwAction,
        pub direction: UfwDirection,
        pub routed: bool,
        pub log: Option<UfwLog>,
        pub protocol: Option<String>,
        pub to: UfwEndpoint,
        pub from: UfwEndpoint,
        pub interface_in: Option<String>,
        pub interface_out: Option<String>,
        pub comment: Option<String>,
        pub ip_version: UfwIpVersion,
        pub tuples: Vec<String>,
    }

    impl UfwRule {
        fn judge(&self, access: &FirewallAccess) -> Option<Judged> {
            if self.routed || self.direction != UfwDirection::Incoming {
                return None;
            }
            if self.protocol.as_deref().is_some_and(|p| p != "tcp") {
                return None;
            }
            if !port_spec_covers(self.to.port.as_deref(), access.port) {
                return None;
            }
            let client = access.client_ip();
            if let Some(client) = client {
                let other = if client.is_ipv6() {
                    UfwIpVersion::V4
                } else {
                    UfwIpVersion::V6
                };
                if self.ip_version == other {
                    return None;
                }
            }
            let mut sure = self.interface_in.is_none() && self.from.port.is_none();
            for (network, addr) in [(&self.from.address, client), (&self.to.address, access.server_ip())] {
                let Some(network) = network else { continue };
                match holds(network, addr) {
                    Some(false) => return None,
                    None => sure = false,
                    Some(true) => {}
                }
            }
            let verdict = match self.action {
                UfwAction::Allow => FirewallReach::Open,
                UfwAction::Limit => FirewallReach::Limited,
                UfwAction::Deny | UfwAction::Reject => FirewallReach::Blocked,
            };
            Some(Judged { verdict, sure })
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct UfwAppPort {
        pub port: String,
        pub protocol: Option<String>,
    }

    impl UfwAppPort {
        fn parse(spec: &str) -> Option<Self> {
            let value = spec.trim();
            if value.is_empty() {
                return None;
            }
            Some(match value.split_once('/') {
                Some((port, protocol)) => UfwAppPort {
                    port: port.to_owned(),
                    protocol: Some(protocol.to_owned()),
                },
                None => UfwAppPort {
                    port: value.to_owned(),
                    protocol: None,
                },
            })
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct UfwApp {
        pub name: String,
        pub ports: Vec<UfwAppPort>,
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    pub struct UfwSnapshot {
        pub active: Option<bool>,
        pub status_line: Option<String>,
        pub version: Option<String>,
        pub log_level: Option<UfwLogLevel>,
        pub ipv6: bool,
        pub policies: HashMap<UfwChain, UfwPolicy>,
        pub rules: Vec<UfwRule>,
        /// Native `user6.rules` order preserved separately so IPv6 reachability checks
        /// never evaluate in IPv4 merged order.
        #[serde(default)]
        pub v6_rules: Vec<UfwRule>,
        pub apps: Vec<UfwApp>,
    }

    impl UfwSnapshot {
        pub fn reach(
            &self,
            access: &FirewallAccess,
            active: Option<bool>,
            rules: Option<&[UfwRule]>,
            incoming: Option<UfwPolicy>,
        ) -> FirewallReach {
            if active.or(self.active) == Some(false) {
                return FirewallReach::Open;
            }
            let is_v6 = access.client_ip().is_some_and(|c| c.is_ipv6());
            if !self.ipv6 && is_v6 {
                return FirewallReach::Open;
            }
            let rules = match rules {
                Some(r) => r,
                None if is_v6 && !self.v6_rules.is_empty() => &self.v6_rules,
                None => &self.rules,
            };
            let fallback = match incoming.or_else(|| self.policies.get(&UfwChain::Incoming).copied()) {
                Some(UfwPolicy::Allow) => FirewallReach::Open,
                Some(UfwPolicy::Deny | UfwPolicy::Reject) => FirewallReach::Blocked,
                None => FirewallReach::Unknown,
            };
            decide(rules.iter().filter_map(|r| r.judge(access)), fallback)
        }

        pub fn rules_for(&self, access: &FirewallAccess) -> &[UfwRule] {
            if access.client_ip().is_some_and(|c| c.is_ipv6()) && !self.v6_rules.is_empty() {
                &self.v6_rules
            } else {
                &self.rules
            }
        }

        pub fn with_rules_for(&self, access: &FirewallAccess, added: &[UfwRule], prepend: bool) -> Vec<UfwRule> {
            let base = self.rules_for(access);
            if prepend {
                added.iter().chain(base).cloned().collect()
            } else {
                base.iter().chain(added).cloned().collect()
            }
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    pub struct UfwRuleDraft {
        pub action: UfwAction,
        pub direction: UfwDirection,
        pub routed: bool,
        pub protocol: Option<String>,
        pub port: String,
        pub source_port: String,
        pub app: Option<String>,
        pub from: String,
        pub to: String,
        pub interface_in: String,
        pub interface_out: String,
        pub log: Option<UfwLog>,
        pub comment: String,
        pub prepend: bool,
    }

    impl UfwRuleDraft {
        pub fn new(action: UfwAction, direction: UfwDirection) -> Self {
            Self {
                action,
                direction,
                routed: false,
                protocol: None,
                port: String::new(),
                source_port: String::new(),
                app: None,
                from: String::new(),
                to: String::new(),
                interface_in: String::new(),
                interface_out: String::new(),
                log: None,
                comment: String::new(),
                prepend: false,
            }
        }

        fn effective_interface_in(&self) -> &str {
            if self.routed || self.direction == UfwDirection::Incoming {
                self.interface_in.trim()
            } else {
                ""
            }
        }

        fn effective_interface_out(&self) -> &str {
            if self.routed || self.direction == UfwDirection::Outgoing {
                self.interface_out.trim()
            } else {
                ""
            }
        }

        pub fn as_rules(&self, apps: &[UfwApp]) -> Vec<UfwRule> {
            let or_none = |v: &str| (!v.trim().is_empty()).then(|| v.trim().to_owned());
            let ports = match &self.app {
                None => vec![UfwAppPort {
                    port: self.port.trim().to_owned(),
                    protocol: self.protocol.clone(),
                }],
                Some(app) => apps
                    .iter()
                    .find(|a| &a.name == app)
                    .map(|a| a.ports.clone())
                    .unwrap_or_default(),
            };
            let family = if [&self.from, &self.to].iter().any(|a| a.contains(':')) {
                UfwIpVersion::V6
            } else if [&self.from, &self.to].iter().any(|a| !a.trim().is_empty()) {
                UfwIpVersion::V4
            } else {
                UfwIpVersion::Both
            };
            ports
                .into_iter()
                .map(|spec| UfwRule {
                    action: self.action,
                    direction: self.direction,
                    routed: self.routed,
                    log: None,
                    protocol: spec.protocol,
                    to: UfwEndpoint {
                        address: or_none(&self.to),
                        port: or_none(&spec.port),
                        app: self.app.clone(),
                    },
                    from: UfwEndpoint {
                        address: or_none(&self.from),
                        port: or_none(&self.source_port),
                        app: None,
                    },
                    interface_in: or_none(self.effective_interface_in()),
                    interface_out: or_none(self.effective_interface_out()),
                    comment: None,
                    ip_version: family,
                    tuples: Vec::new(),
                })
                .collect()
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum UfwDraftIssue {
        NothingMatched,
        InvalidPort,
        TooManyPorts,
        PortsNeedProtocol,
        InvalidAddress,
        MixedIpVersions,
        InvalidInterface,
        InvalidComment,
        InvalidProtocol,
        InvalidApp,
    }

    impl UfwDraftIssue {
        pub fn message(self) -> &'static str {
            match self {
                Self::NothingMatched => "Specify a port, app profile, address, or interface.",
                Self::InvalidPort => "Invalid port or range (use 1-65535, e.g. 443 or 6000:6010).",
                Self::TooManyPorts => "Too many ports (iptables multiport allows at most 15).",
                Self::PortsNeedProtocol => "Multiple ports or ranges require a protocol (tcp or udp).",
                Self::InvalidAddress => "Invalid IP address or CIDR network.",
                Self::MixedIpVersions => "Source and destination addresses cannot mix IPv4 and IPv6.",
                Self::InvalidInterface => "Invalid network interface name.",
                Self::InvalidComment => "Comment cannot contain single quotes or control characters.",
                Self::InvalidProtocol => "Unsupported protocol.",
                Self::InvalidApp => "Invalid application profile name.",
            }
        }
    }

    const PROTOCOLS: [&str; 8] = ["tcp", "udp", "ah", "esp", "gre", "ipv6", "igmp", "vrrp"];

    pub const VERSION_MARKER: &str = "SrvBoxUfw.Version\t";
    pub const STATUS_MARKER: &str = "SrvBoxUfw.Status\t";
    const DEFAULTS_MARKER: &str = "SrvBoxUfw.Defaults";
    const CONF_MARKER: &str = "SrvBoxUfw.Conf";
    const V4_MARKER: &str = "SrvBoxUfw.V4";
    const V6_MARKER: &str = "SrvBoxUfw.V6";
    const APPS_MARKER: &str = "SrvBoxUfw.Apps";
    const V6_UNREADABLE: &str = "SrvBoxUfw.V6Unreadable";

    const RULES4: &str = "/etc/ufw/user.rules";
    const RULES6: &str = "/etc/ufw/user6.rules";
    const TUPLE_PREFIX: &str = "### tuple ### ";
    const ANY4: &str = "0.0.0.0/0";
    const ANY6: &str = "::/0";

    pub fn read_script() -> String {
        format!(
            "{ENV}\n\
             [ -r {RULES4} ] || {{ echo 'Cannot read {RULES4}' >&2; exit 1; }}\n\
             v=$(ufw version 2>/dev/null | head -n 1)\n\
             s=$(ufw status 2>&1 | grep -v '^WARN' | head -n 1)\n\
             printf '{VERSION_MARKER}%s\\n' \"$v\"\n\
             printf '{STATUS_MARKER}%s\\n' \"$s\"\n\
             echo {DEFAULTS_MARKER}\n\
             grep -E '^(IPV6|DEFAULT_[A-Z]+_POLICY)=' /etc/default/ufw 2>/dev/null\n\
             echo {CONF_MARKER}\n\
             grep -E '^LOGLEVEL=' /etc/ufw/ufw.conf 2>/dev/null\n\
             echo {V4_MARKER}\n\
             grep '^{TUPLE_PREFIX}' {RULES4} 2>/dev/null\n\
             echo {V6_MARKER}\n\
             grep '^{TUPLE_PREFIX}' {RULES6} 2>/dev/null; [ $? -le 1 ] || echo {V6_UNREADABLE}\n\
             echo {APPS_MARKER}\n\
             ufw app info all 2>/dev/null\n\
             exit 0\n"
        )
    }

    pub fn parse(output: &str) -> Result<UfwSnapshot, String> {
        let markers = [DEFAULTS_MARKER, CONF_MARKER, V4_MARKER, V6_MARKER, APPS_MARKER];
        let mut version = None;
        let mut status = None;
        let mut sections: HashMap<&str, Vec<String>> = HashMap::new();
        let mut section: Option<&str> = None;
        let mut v6_unreadable = false;
        let normalized = normalize_newlines(output);
        for raw in normalized.split('\n') {
            let line = raw.trim_end();
            if let Some(v) = line.strip_prefix(VERSION_MARKER) {
                version = Some(v.trim().to_owned());
                continue;
            }
            if let Some(s) = line.strip_prefix(STATUS_MARKER) {
                status = Some(s.trim().to_owned());
                continue;
            }
            if line == V6_UNREADABLE {
                v6_unreadable = true;
                continue;
            }
            if let Some(marker) = markers.iter().find(|m| **m == line) {
                section = Some(marker);
                sections.insert(marker, Vec::new());
                continue;
            }
            if let Some(s) = section
                && !line.is_empty()
            {
                sections.get_mut(s).expect("opened").push(line.to_owned());
            }
        }
        let status = status.ok_or("Unable to read the ufw status")?;
        let empty = Vec::new();
        let defaults = key_values(sections.get(DEFAULTS_MARKER).unwrap_or(&empty));
        let conf = key_values(sections.get(CONF_MARKER).unwrap_or(&empty));
        let ipv6 = defaults
            .get("IPV6")
            .is_none_or(|v| !v.eq_ignore_ascii_case("no"));
        if ipv6 && v6_unreadable {
            return Err(format!("Cannot read {RULES6}"));
        }
        let policies = UfwChain::ALL
            .into_iter()
            .filter_map(|chain| {
                let policy =
                    UfwPolicy::from_target(defaults.get(&format!("DEFAULT_{}_POLICY", chain.key()))?)?;
                Some((chain, policy))
            })
            .collect();
        Ok(UfwSnapshot {
            active: match status.as_str() {
                "Status: active" => Some(true),
                "Status: inactive" => Some(false),
                _ => None,
            },
            status_line: Some(status),
            version: version.map(|v| match v.strip_prefix("ufw") {
                Some(rest) if rest.starts_with(char::is_whitespace) => rest.trim_start().to_string(),
                _ => v,
            }),
            log_level: conf.get("LOGLEVEL").and_then(|l| UfwLogLevel::from_name(l)),
            ipv6,
            policies,
            rules: merge_rules(
                sections.get(V4_MARKER).unwrap_or(&empty),
                if ipv6 {
                    sections.get(V6_MARKER).unwrap_or(&empty)
                } else {
                    &empty
                },
            ),
            v6_rules: if ipv6 {
                sections
                    .get(V6_MARKER)
                    .unwrap_or(&empty)
                    .iter()
                    .filter_map(|t| parse_tuple(&[t.as_str()], UfwIpVersion::V6))
                    .collect()
            } else {
                Vec::new()
            },
            apps: parse_apps(sections.get(APPS_MARKER).unwrap_or(&empty)),
        })
    }

    pub fn parse_apps<S: AsRef<str>>(lines: &[S]) -> Vec<UfwApp> {
        let mut apps = Vec::new();
        let mut current: Option<UfwApp> = None;
        let mut in_ports = false;
        for line in lines {
            let line = line.as_ref();
            if let Some(name) = line.strip_prefix("Profile: ") {
                apps.extend(current.take());
                current = Some(UfwApp {
                    name: name.trim().to_owned(),
                    ports: Vec::new(),
                });
                in_ports = false;
            } else if line == "Ports:" || line == "Port:" {
                in_ports = true;
            } else if in_ports && line.starts_with(' ') {
                if let (Some(app), Some(port)) = (current.as_mut(), UfwAppPort::parse(line)) {
                    app.ports.push(port);
                }
            } else {
                in_ports = false;
            }
        }
        apps.extend(current);
        apps
    }

    fn key_values(lines: &[String]) -> HashMap<String, String> {
        let mut map = HashMap::new();
        for line in lines {
            let Some(eq) = line.find('=').filter(|eq| *eq > 0) else {
                continue;
            };
            let value = line[eq + 1..].trim();
            let value = value.strip_prefix(['"', '\'']).unwrap_or(value);
            let value = value.strip_suffix(['"', '\'']).unwrap_or(value);
            map.insert(line[..eq].trim().to_owned(), value.to_owned());
        }
        map
    }

    pub fn merge_rules<S: AsRef<str>>(v4: &[S], v6: &[S]) -> Vec<UfwRule> {
        let twins: HashMap<String, &str> = v6
            .iter()
            .map(|t| (v4_twin(t.as_ref()), t.as_ref()))
            .collect();
        let mut merged = HashSet::new();
        let mut rules = Vec::new();
        for tuple in v4 {
            let tuple = tuple.as_ref();
            let twin = twins.get(tuple).copied();
            let rule = match twin {
                Some(twin) => parse_tuple(&[tuple, twin], UfwIpVersion::Both),
                None => parse_tuple(&[tuple], UfwIpVersion::V4),
            };
            let Some(rule) = rule else { continue };
            merged.extend(twin);
            rules.push(rule);
        }
        for tuple in v6 {
            let tuple = tuple.as_ref();
            if merged.contains(tuple) {
                continue;
            }
            rules.extend(parse_tuple(&[tuple], UfwIpVersion::V6));
        }
        rules
    }

    fn v4_twin(v6_tuple: &str) -> String {
        let Some(rest) = v6_tuple.strip_prefix(TUPLE_PREFIX) else {
            return v6_tuple.to_owned();
        };
        let mut fields: Vec<&str> = rest.split(' ').collect();
        if fields.len() < 7 {
            return v6_tuple.to_owned();
        }
        for i in [3, 5] {
            if fields[i] == ANY6 {
                fields[i] = ANY4;
            }
        }
        format!("{TUPLE_PREFIX}{}", fields.join(" "))
    }

    pub fn parse_tuple(tuples: &[&str], ip_version: UfwIpVersion) -> Option<UfwRule> {
        let line = tuples.first()?;
        let rest = line.strip_prefix(TUPLE_PREFIX)?;
        let mut fields: Vec<&str> = rest.trim().split(' ').collect();
        let mut comment = None;
        if let Some(hex) = fields.last().and_then(|f| f.strip_prefix("comment=")) {
            comment = decode_comment(hex);
            fields.pop();
        }
        // UFW accepts both current 7/9-field tuples (with direction token) and legacy
        // 6/8-field tuples (which default direction to incoming).
        let has_direction = match fields.len() {
            6 | 8 => false,
            7 | 9 => true,
            _ => return None,
        };

        let (routed, head) = match fields[0].strip_prefix("route:") {
            Some(head) => (true, head),
            None => (false, fields[0]),
        };
        let (action, log) = match head.split_once('_') {
            Some((action, log)) => (action, Some(log)),
            None => (head, None),
        };
        let action = UfwAction::from_name(action)?;
        let log = match log {
            Some(token) => Some(UfwLog::from_token(token)?),
            None => None,
        };

        let mut direction = if has_direction {
            None
        } else {
            Some(UfwDirection::Incoming)
        };
        let mut interface_in = None;
        let mut interface_out = None;
        if has_direction {
            for part in fields[fields.len() - 1].split('!') {
                let (dir, interface) = match part.split_once('_') {
                    Some((dir, interface)) => (dir, Some(interface.to_owned())),
                    None => (part, None),
                };
                let dir = UfwDirection::from_token(dir)?;
                direction.get_or_insert(dir);
                match dir {
                    UfwDirection::Incoming => interface_in = interface,
                    UfwDirection::Outgoing => interface_out = interface,
                }
            }
        }

        let apps = fields.len() == 8 || fields.len() == 9;
        let or_none = |v: &str| (v != "any").then(|| v.to_owned());
        let addr = |v: &str| (v != ANY4 && v != ANY6).then(|| v.to_owned());
        let app = |v: &str| (v != "-").then(|| v.replace("%20", " "));
        Some(UfwRule {
            action,
            log,
            routed,
            direction: direction?,
            protocol: or_none(fields[1]),
            to: UfwEndpoint {
                port: or_none(fields[2]),
                address: addr(fields[3]),
                app: if apps { app(fields[6]) } else { None },
            },
            from: UfwEndpoint {
                port: or_none(fields[4]),
                address: addr(fields[5]),
                app: if apps { app(fields[7]) } else { None },
            },
            interface_in,
            interface_out,
            comment,
            ip_version,
            tuples: tuples.iter().map(|t| (*t).to_owned()).collect(),
        })
    }

    fn decode_comment(hex: &str) -> Option<String> {
        if hex.is_empty() || !hex.len().is_multiple_of(2) || !hex.is_ascii() {
            return None;
        }
        let bytes: Option<Vec<u8>> = (0..hex.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).ok())
            .collect();
        Some(String::from_utf8_lossy(&bytes?).into_owned())
    }

    pub const ENABLE_COMMAND: &str = "ufw --force enable";
    pub const DISABLE_COMMAND: &str = "ufw disable";
    pub const RELOAD_COMMAND: &str = "ufw reload";

    pub fn policy_command(chain: UfwChain, policy: UfwPolicy) -> String {
        format!("ufw default {} {}", policy.name(), chain.name())
    }

    pub fn logging_command(level: UfwLogLevel) -> String {
        format!("ufw logging {}", level.name())
    }

    pub fn allow_tcp_command(port: u16) -> String {
        format!("ufw prepend allow in proto tcp from any to any port {port}")
    }

    pub fn delete_commands(rule: &UfwRule) -> Vec<String> {
        rule.tuples
            .iter()
            .flat_map(|tuple| {
                [
                    format!("t={}", quote(tuple)),
                    format!(
                        "n=$(grep -h '^{TUPLE_PREFIX}' {RULES4} {RULES6} 2>/dev/null | grep -nxF -e \"$t\" | head -n 1 | cut -d: -f1)"
                    ),
                    r#"[ -n "$n" ] || { echo "Rule not found: $t" >&2; exit 3; }"#.to_owned(),
                    r#"ufw --force delete "$n""#.to_owned(),
                ]
            })
            .collect()
    }

    pub fn add_command(draft: &UfwRuleDraft) -> Result<String, UfwDraftIssue> {
        add_command_mode(draft, AddMode::FromDraft)
    }

    #[derive(Clone, Copy)]
    enum AddMode<'a> {
        FromDraft,
        Append,
        InsertExpr(&'a str),
    }

    fn add_command_mode(
        draft: &UfwRuleDraft,
        mode: AddMode<'_>,
    ) -> Result<String, UfwDraftIssue> {
        if let Some(issue) = validate_draft(draft) {
            return Err(issue);
        }
        let port = draft.port.trim();
        let source_port = draft.source_port.trim();
        let from = draft.from.trim();
        let to = draft.to.trim();
        let interface_in = draft.effective_interface_in();
        let interface_out = draft.effective_interface_out();
        let interface = if interface_in.is_empty() {
            interface_out
        } else {
            interface_in
        };
        let comment = draft.comment.trim();
        let mut words: Vec<String> = vec!["ufw".into()];
        if draft.routed {
            words.push("route".into());
        }
        match mode {
            AddMode::FromDraft => {
                if draft.prepend {
                    words.push("prepend".into());
                }
            }
            AddMode::Append => {}
            AddMode::InsertExpr(expr) => {
                words.extend(["insert".into(), expr.to_owned()]);
            }
        }
        words.push(draft.action.name().into());
        if draft.routed {
            if !interface_in.is_empty() {
                words.extend(["in".into(), "on".into(), quote(interface_in)]);
            }
            if !interface_out.is_empty() {
                words.extend(["out".into(), "on".into(), quote(interface_out)]);
            }
        } else {
            words.push(draft.direction.token().into());
            if !interface.is_empty() {
                words.extend(["on".into(), quote(interface)]);
            }
        }
        if let Some(log) = draft.log {
            words.push(log.token().into());
        }
        if let (None, Some(protocol)) = (&draft.app, &draft.protocol) {
            words.extend(["proto".into(), protocol.clone()]);
        }
        words.push("from".into());
        words.push(if from.is_empty() { "any".into() } else { quote(from) });
        if !source_port.is_empty() {
            words.extend(["port".into(), source_port.into()]);
        }
        words.push("to".into());
        words.push(if to.is_empty() { "any".into() } else { quote(to) });
        if let Some(app) = &draft.app {
            words.extend(["app".into(), quote(app)]);
        } else if !port.is_empty() {
            words.extend(["port".into(), port.into()]);
        }
        if !comment.is_empty() {
            words.extend(["comment".into(), quote(comment)]);
        }
        Ok(words.join(" "))
    }

    /// Places a prepended rule immediately after the live positions of the keep-open
    /// allow rules in the target address family, accounting for any duplicate rescue
    /// rules UFW skipped and falling back to append when the rescue is the last rule.
    pub fn insert_after_keep_open_commands(
        draft: &UfwRuleDraft,
        ports: &[u16],
    ) -> Result<Vec<String>, UfwDraftIssue> {
        let append_cmd = add_command_mode(draft, AddMode::Append)?;
        let insert_cmd = add_command_mode(draft, AddMode::InsertExpr("\"$pos\""))?;
        let is_v6 = [&draft.from, &draft.to].iter().any(|a| a.contains(':'));
        let tuple_file = if is_v6 { RULES6 } else { RULES4 };
        let any_addr = if is_v6 { ANY6 } else { ANY4 };
        let mut cmds = vec!["r=0".to_owned()];
        for port in ports {
            let prefix = format!("{TUPLE_PREFIX}allow tcp {port} {any_addr} any {any_addr} in");
            cmds.push(format!(
                "l=$(grep '^{TUPLE_PREFIX}' {tuple_file} 2>/dev/null | awk -v p={} 'index($0,p)==1 && (length($0)==length(p) || substr($0,length(p)+1,1)==\" \") {{ print NR; exit }}')",
                quote(&prefix)
            ));
            cmds.push(r#"if [ -n "$l" ] && [ "$l" -gt "$r" ]; then r="$l"; fi"#.to_owned());
        }
        cmds.push(format!(
            "v4=$(grep -c '^{TUPLE_PREFIX}' {RULES4} 2>/dev/null || true); [ -n \"$v4\" ] || v4=0"
        ));
        cmds.push(format!(
            "fam=$(grep -c '^{TUPLE_PREFIX}' {tuple_file} 2>/dev/null || true); [ -n \"$fam\" ] || fam=0"
        ));
        let pos_expr = if is_v6 {
            "pos=$((v4 + r + 1))"
        } else {
            "pos=$((r + 1))"
        };
        cmds.push(format!(
            "if [ \"$r\" -gt 0 ] && [ \"$r\" -lt \"$fam\" ]; then {pos_expr}; {insert_cmd}; else {append_cmd}; fi"
        ));
        Ok(cmds)
    }

    pub fn validate_draft(draft: &UfwRuleDraft) -> Option<UfwDraftIssue> {
        let port = if draft.app.is_none() {
            draft.port.trim()
        } else {
            ""
        };
        let source_port = draft.source_port.trim();
        let from = draft.from.trim();
        let to = draft.to.trim();
        if draft.app.is_none()
            && port.is_empty()
            && source_port.is_empty()
            && from.is_empty()
            && to.is_empty()
            && draft.effective_interface_in().is_empty()
            && draft.effective_interface_out().is_empty()
        {
            return Some(UfwDraftIssue::NothingMatched);
        }
        let protocol = if draft.app.is_none() {
            draft.protocol.as_deref()
        } else {
            None
        };
        if protocol.is_some_and(|p| !PROTOCOLS.contains(&p)) {
            return Some(UfwDraftIssue::InvalidProtocol);
        }
        for spec in [port, source_port] {
            if spec.is_empty() {
                continue;
            }
            if let Some(issue) = port_issue(spec, protocol) {
                return Some(issue);
            }
        }
        let from_family = (!from.is_empty()).then(|| family_of(from));
        let to_family = (!to.is_empty()).then(|| family_of(to));
        if from_family == Some(None) || to_family == Some(None) {
            return Some(UfwDraftIssue::InvalidAddress);
        }
        if let (Some(Some(a)), Some(Some(b))) = (from_family, to_family)
            && a != b
        {
            return Some(UfwDraftIssue::MixedIpVersions);
        }
        for name in [draft.effective_interface_in(), draft.effective_interface_out()] {
            if !name.is_empty() && !valid_interface(name) {
                return Some(UfwDraftIssue::InvalidInterface);
            }
        }
        if let Some(app) = &draft.app {
            let trimmed = app.trim();
            if trimmed.is_empty() || has_control(trimmed) {
                return Some(UfwDraftIssue::InvalidApp);
            }
        }
        if draft.comment.contains('\'') || has_control(&draft.comment) {
            return Some(UfwDraftIssue::InvalidComment);
        }
        None
    }

    fn parse_port_digits(s: &str) -> Option<u32> {
        if s.is_empty() || s.len() > 5 || !s.bytes().all(|b| b.is_ascii_digit()) {
            return None;
        }
        s.parse().ok()
    }

    fn port_issue(spec: &str, protocol: Option<&str>) -> Option<UfwDraftIssue> {
        let mut weight = 0usize;
        for part in spec.split(',') {
            let (start_s, end_opt) = match part.split_once(':') {
                Some((a, b)) => (a, Some(b)),
                None => (part, None),
            };
            let Some(start) = parse_port_digits(start_s) else {
                return Some(UfwDraftIssue::InvalidPort);
            };
            if !(1..=65535).contains(&start) {
                return Some(UfwDraftIssue::InvalidPort);
            }
            if let Some(end_s) = end_opt {
                let Some(end) = parse_port_digits(end_s) else {
                    return Some(UfwDraftIssue::InvalidPort);
                };
                if end <= start || end > 65535 {
                    return Some(UfwDraftIssue::InvalidPort);
                }
                weight += 2;
            } else {
                weight += 1;
            }
        }
        if weight > 15 {
            return Some(UfwDraftIssue::TooManyPorts);
        }
        if weight > 1 && protocol.is_none() {
            return Some(UfwDraftIssue::PortsNeedProtocol);
        }
        None
    }
}

// ============================================================================
// firewalld
// ============================================================================

pub mod firewalld {
    use super::{
        ENV, FirewallAccess, FirewallReach, Judged, decide, family_of, has_control, holds,
        normalize_newlines, port_spec_covers, shell_quote_unix as quote, valid_interface,
    };
    use serde::{Deserialize, Serialize};
    use std::collections::{HashMap, HashSet};

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum FirewalldTarget {
        DefaultTarget,
        Accept,
        Drop,
        Reject,
    }

    impl FirewalldTarget {
        pub const ALL: [FirewalldTarget; 4] = [
            Self::DefaultTarget,
            Self::Accept,
            Self::Drop,
            Self::Reject,
        ];

        pub fn token(self) -> &'static str {
            match self {
                Self::DefaultTarget => "default",
                Self::Accept => "ACCEPT",
                Self::Drop => "DROP",
                Self::Reject => "%%REJECT%%",
            }
        }

        pub fn key(self) -> &'static str {
            match self {
                Self::DefaultTarget => "default_target",
                Self::Accept => "accept",
                Self::Drop => "drop",
                Self::Reject => "reject",
            }
        }

        pub fn from_key(value: &str) -> Option<Self> {
            match value.trim().to_ascii_lowercase().as_str() {
                "default_target" | "default" => Some(Self::DefaultTarget),
                "accept" => Some(Self::Accept),
                "drop" => Some(Self::Drop),
                "reject" | "%%reject%%" => Some(Self::Reject),
                _ => None,
            }
        }

        fn from_token(value: &str) -> Option<Self> {
            if value == "REJECT" {
                return Some(Self::Reject);
            }
            Self::ALL.into_iter().find(|t| t.token() == value)
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct FirewalldPort {
        pub port: String,
        pub protocol: String,
    }

    impl FirewalldPort {
        fn parse(spec: &str) -> Option<Self> {
            let (port, protocol) = spec.split_once('/')?;
            if port.is_empty() || protocol.is_empty() {
                return None;
            }
            Some(Self {
                port: port.to_owned(),
                protocol: protocol.to_owned(),
            })
        }

        fn covers(&self, port: u16, protocol: &str) -> bool {
            self.protocol == protocol && port_spec_covers(Some(&self.port), port)
        }
    }

    impl std::fmt::Display for FirewalldPort {
        fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
            write!(f, "{}/{}", self.port, self.protocol)
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct FirewalldRichRule {
        pub raw: String,
        pub priority: i32,
        pub family: Option<String>,
        pub source: Option<String>,
        pub source_not: bool,
        pub source_other: bool,
        pub destination: Option<String>,
        pub destination_not: bool,
        pub element: Option<String>,
        pub service: Option<String>,
        pub port: Option<String>,
        pub protocol: Option<String>,
        pub action: Option<String>,
        pub limited: bool,
    }

    const ELEMENTS: [&str; 9] = [
        "service",
        "port",
        "protocol",
        "icmp-block",
        "icmp-type",
        "masquerade",
        "forward-port",
        "source-port",
        "tcp-mss-clamp",
    ];
    const ACTIONS: [&str; 4] = ["accept", "reject", "drop", "mark"];

    enum RichToken<'a> {
        KeyValue(&'a str, &'a str),
        Word(&'a str),
    }

    fn scan_rich_tokens(raw: &str) -> Vec<RichToken<'_>> {
        let mut out = Vec::new();
        let bytes = raw.as_bytes();
        let mut i = 0;
        while i < bytes.len() {
            while i < bytes.len() && bytes[i].is_ascii_whitespace() {
                i += 1;
            }
            if i >= bytes.len() {
                break;
            }
            let start = i;
            let mut key_end = i;
            while key_end < bytes.len()
                && (bytes[key_end].is_ascii_alphanumeric()
                    || bytes[key_end] == b'_'
                    || bytes[key_end] == b'-')
            {
                key_end += 1;
            }
            if key_end > start
                && key_end + 1 < bytes.len()
                && bytes[key_end] == b'='
                && bytes[key_end + 1] == b'"'
            {
                let val_start = key_end + 2;
                let mut val_end = val_start;
                while val_end < bytes.len() && bytes[val_end] != b'"' {
                    val_end += 1;
                }
                if val_end < bytes.len() && bytes[val_end] == b'"' {
                    out.push(RichToken::KeyValue(&raw[start..key_end], &raw[val_start..val_end]));
                    i = val_end + 1;
                    continue;
                }
            }
            while i < bytes.len() && !bytes[i].is_ascii_whitespace() {
                i += 1;
            }
            out.push(RichToken::Word(&raw[start..i]));
        }
        out
    }

    impl FirewalldRichRule {
        pub fn parse(raw: &str) -> Self {
            let mut rule = FirewalldRichRule {
                raw: raw.to_owned(),
                priority: 0,
                family: None,
                source: None,
                source_not: false,
                source_other: false,
                destination: None,
                destination_not: false,
                element: None,
                service: None,
                port: None,
                protocol: None,
                action: None,
                limited: false,
            };
            let mut context: Option<String> = None;
            for tok in scan_rich_tokens(raw) {
                match tok {
                    RichToken::Word(word) => {
                        if word == "not" {
                            match context.as_deref() {
                                Some("source") => rule.source_not = true,
                                Some("destination") => rule.destination_not = true,
                                _ => {}
                            }
                        } else if word == "limit" {
                            if context.as_deref().is_some_and(|c| ACTIONS.contains(&c)) {
                                rule.limited = true;
                            }
                            context = Some("limit".into());
                        } else {
                            context = Some(word.to_owned());
                            if ELEMENTS.contains(&word) {
                                rule.element = Some(word.to_owned());
                            }
                            if ACTIONS.contains(&word) {
                                rule.action = Some(word.to_owned());
                            }
                        }
                    }
                    RichToken::KeyValue(key, val) => {
                        let value = val.to_owned();
                        match (context.as_deref(), key) {
                            (Some("rule"), "priority") => rule.priority = value.parse().unwrap_or(0),
                            (Some("rule"), "family") => rule.family = Some(value),
                            (Some("source"), "address") => rule.source = Some(value),
                            (Some("source"), "ipset" | "mac") => rule.source_other = true,
                            (Some("destination"), "address") => rule.destination = Some(value),
                            (Some("service"), "name") => rule.service = Some(value),
                            (Some("port" | "forward-port"), "port") => rule.port = Some(value),
                            (Some("port" | "forward-port"), "protocol")
                            | (Some("protocol"), "value") => rule.protocol = Some(value),
                            _ => {}
                        }
                    }
                }
            }
            rule
        }

        pub fn blocks_tcp(&self, access: &FirewallAccess, services: &HashMap<String, Vec<FirewalldPort>>) -> bool {
            self.judge(access, services)
                .is_some_and(|j| j.verdict == FirewallReach::Blocked)
        }

        fn judge(
            &self,
            access: &FirewallAccess,
            services: &HashMap<String, Vec<FirewalldPort>>,
        ) -> Option<Judged> {
            let is_forward_port = self.element.as_deref() == Some("forward-port");
            let verdict = if is_forward_port {
                FirewallReach::Blocked
            } else {
                match self.action.as_deref() {
                    Some("accept") if self.limited => FirewallReach::Limited,
                    Some("accept") => FirewallReach::Open,
                    Some("reject" | "drop") => FirewallReach::Blocked,
                    _ => return None,
                }
            };
            let mut sure = !is_forward_port;
            let client = access.client_ip();
            match (client, &self.family) {
                (Some(client), Some(family)) => {
                    if family != if client.is_ipv6() { "ipv6" } else { "ipv4" } {
                        return None;
                    }
                }
                (None, Some(_)) => sure = false,
                _ => {}
            }
            if self.source_other {
                sure = false;
            }
            for (network, addr, not) in [
                (&self.source, client, self.source_not),
                (&self.destination, access.server_ip(), self.destination_not),
            ] {
                let Some(network) = network else { continue };
                match holds(network, addr) {
                    None => sure = false,
                    Some(contains) if contains == not => return None,
                    Some(_) => {}
                }
            }
            match self.element.as_deref() {
                None => {}
                Some("service") => match self.service.as_ref().and_then(|s| services.get(s)) {
                    None => sure = false,
                    Some(ports) if !ports.iter().any(|p| p.covers(access.port, "tcp")) => {
                        return None;
                    }
                    Some(_) => {}
                },
                Some("port" | "forward-port") => {
                    if self.protocol.as_deref() != Some("tcp")
                        || !port_spec_covers(self.port.as_deref(), access.port)
                    {
                        return None;
                    }
                }
                Some("protocol") => {
                    if self.protocol.as_deref() != Some("tcp") {
                        return None;
                    }
                }
                Some("source-port") => sure = false,
                Some(_) => return None,
            }
            Some(Judged { verdict, sure })
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct FirewalldZone {
        pub name: String,
        pub target: FirewalldTarget,
        pub active: bool,
        pub interfaces: Vec<String>,
        pub sources: Vec<String>,
        pub services: Vec<String>,
        pub ports: Vec<FirewalldPort>,
        pub protocols: Vec<String>,
        pub source_ports: Vec<FirewalldPort>,
        pub forward_ports: Vec<String>,
        pub rich_rules: Vec<FirewalldRichRule>,
        pub masquerade: bool,
    }

    impl FirewalldZone {
        pub fn reach(
            &self,
            access: &FirewallAccess,
            services: &HashMap<String, Vec<FirewalldPort>>,
        ) -> FirewallReach {
            let mut checks: Vec<Judged> = Vec::new();
            for spec in &self.forward_ports {
                let fields: HashMap<&str, &str> = spec
                    .split(':')
                    .filter_map(|part| part.split_once('=').filter(|(k, _)| !k.is_empty()))
                    .collect();
                if fields.get("proto") == Some(&"tcp")
                    && port_spec_covers(fields.get("port").copied(), access.port)
                {
                    checks.push(Judged {
                        verdict: FirewallReach::Blocked,
                        sure: false,
                    });
                }
            }
            let mut rich: Vec<&FirewalldRichRule> = self.rich_rules.iter().collect();
            rich.sort_by_key(|r| r.priority);
            let judged = |pick: &dyn Fn(i32) -> bool| -> Vec<Judged> {
                rich.iter()
                    .filter(|r| pick(r.priority))
                    .filter_map(|r| r.judge(access, services))
                    .collect()
            };
            checks.extend(judged(&|p| p < 0));
            let at_zero = judged(&|p| p == 0);
            checks.extend(at_zero.iter().filter(|c| c.verdict == FirewallReach::Blocked));
            let admitted = self.protocols.iter().any(|p| p == "tcp")
                || self.ports.iter().any(|p| p.covers(access.port, "tcp"))
                || services.iter().any(|(name, ports)| {
                    self.services.contains(name)
                        && ports.iter().any(|p| p.covers(access.port, "tcp"))
                });
            if admitted {
                checks.push(Judged {
                    verdict: FirewallReach::Open,
                    sure: true,
                });
            }
            if self.services.iter().any(|s| !services.contains_key(s)) {
                checks.push(Judged {
                    verdict: FirewallReach::Open,
                    sure: false,
                });
            }
            if self.source_ports.iter().any(|p| p.protocol == "tcp") {
                checks.push(Judged {
                    verdict: FirewallReach::Open,
                    sure: false,
                });
            }
            checks.extend(at_zero.iter().filter(|c| c.verdict != FirewallReach::Blocked));
            checks.extend(judged(&|p| p > 0));
            let fallback = if self.target == FirewalldTarget::Accept {
                FirewallReach::Open
            } else {
                FirewallReach::Blocked
            };
            decide(checks, fallback)
        }

        fn digest(&self) -> String {
            let sorted = |items: &[String]| {
                let mut v = items.to_vec();
                v.sort();
                v.join(" ")
            };
            let ports: Vec<String> = self.ports.iter().map(|p| p.to_string()).collect();
            let source_ports: Vec<String> = self.source_ports.iter().map(|p| p.to_string()).collect();
            let rules: Vec<String> = self.rich_rules.iter().map(|r| r.raw.clone()).collect();
            [
                self.target.token().to_owned(),
                sorted(&self.sources),
                sorted(&self.services),
                sorted(&ports),
                sorted(&source_ports),
                sorted(&self.protocols),
                sorted(&self.forward_ports),
                sorted(&rules),
                self.masquerade.to_string(),
            ]
            .join(" | ")
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
    pub struct FirewalldPolicy {
        pub name: String,
        pub target: String,
        pub egress_host: bool,
        pub decides: bool,
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    pub struct FirewalldSnapshot {
        pub running: bool,
        pub version: Option<String>,
        pub default_zone: Option<String>,
        pub panic: bool,
        pub runtime: Option<Vec<FirewalldZone>>,
        pub permanent: Vec<FirewalldZone>,
        pub services: HashMap<String, Vec<FirewalldPort>>,
        pub service_names: Vec<String>,
        pub policies: Vec<FirewalldPolicy>,
        #[serde(default)]
        pub permanent_policies: Vec<FirewalldPolicy>,
    }

    impl FirewalldSnapshot {
        pub fn zones(&self) -> &[FirewalldZone] {
            self.runtime.as_deref().unwrap_or(&self.permanent)
        }

        pub fn zone(&self, name: &str, permanent: bool) -> Option<&FirewalldZone> {
            let zones = if permanent {
                &self.permanent[..]
            } else {
                self.zones()
            };
            zones.iter().find(|z| z.name == name)
        }

        pub fn drifted(&self) -> bool {
            let Some(runtime) = &self.runtime else {
                return false;
            };
            let saved: HashMap<&str, String> = self
                .permanent
                .iter()
                .map(|z| (z.name.as_str(), z.digest()))
                .collect();
            let loaded: HashSet<&str> = runtime.iter().map(|z| z.name.as_str()).collect();
            runtime
                .iter()
                .any(|z| saved.get(z.name.as_str()) != Some(&z.digest()))
                || self
                    .permanent
                    .iter()
                    .any(|z| !loaded.contains(z.name.as_str()))
        }

        pub fn shut_by_reload(&self, access: &FirewallAccess) -> bool {
            self.drifted()
                && self.reach(access, None, None, None, None).admits()
                && !self
                    .reach_with_policies(
                        access,
                        Some(true),
                        None,
                        Some(&self.permanent),
                        None,
                        &self.permanent_policies,
                    )
                    .admits()
        }

        pub fn zones_for(
            &self,
            access: &FirewallAccess,
            zones: Option<&[FirewalldZone]>,
            default_zone: Option<&str>,
        ) -> Vec<FirewalldZone> {
            let interface = access.iface.as_deref();
            let list = zones.unwrap_or_else(|| self.zones());
            let default_zone = default_zone.or(self.default_zone.as_deref());
            let fallback = list
                .iter()
                .position(|z| Some(z.name.as_str()) == default_zone);
            let client = access.client_ip();
            let mut by_source = Vec::new();
            let mut source_unknown = false;
            for (i, zone) in list.iter().enumerate() {
                for source in &zone.sources {
                    match holds(source, client) {
                        Some(true) => by_source.push(i),
                        None => source_unknown = true,
                        Some(false) => {}
                    }
                }
            }
            let mut candidates: Vec<usize> = Vec::new();
            let mut add = |i: usize| {
                if !candidates.contains(&i) {
                    candidates.push(i);
                }
            };
            if !by_source.is_empty() && !source_unknown {
                by_source.into_iter().for_each(&mut add);
                return candidates.into_iter().map(|i| list[i].clone()).collect();
            }
            let by_interface: Vec<usize> = list
                .iter()
                .enumerate()
                .filter(|(_, z)| match interface {
                    None => !z.interfaces.is_empty(),
                    Some(name) => z.interfaces.iter().any(|i| i == name),
                })
                .map(|(i, _)| i)
                .collect();
            by_source.iter().copied().for_each(&mut add);
            if source_unknown {
                list.iter()
                    .enumerate()
                    .filter(|(_, z)| !z.sources.is_empty())
                    .for_each(|(i, _)| add(i));
            }
            by_interface.iter().copied().for_each(&mut add);
            if interface.is_none() || by_interface.is_empty() {
                fallback.into_iter().for_each(&mut add);
            }
            candidates.into_iter().map(|i| list[i].clone()).collect()
        }

        pub fn reach(
            &self,
            access: &FirewallAccess,
            running: Option<bool>,
            panic: Option<bool>,
            zones: Option<&[FirewalldZone]>,
            default_zone: Option<&str>,
        ) -> FirewallReach {
            self.reach_with_policies(access, running, panic, zones, default_zone, &self.policies)
        }

        pub fn reach_with_policies(
            &self,
            access: &FirewallAccess,
            running: Option<bool>,
            panic: Option<bool>,
            zones: Option<&[FirewalldZone]>,
            default_zone: Option<&str>,
            policies: &[FirewalldPolicy],
        ) -> FirewallReach {
            if !running.unwrap_or(self.running) {
                return FirewallReach::Open;
            }
            if panic.unwrap_or(self.panic) {
                return FirewallReach::Blocked;
            }
            let candidates = self.zones_for(access, zones, default_zone);
            if candidates.is_empty() {
                return FirewallReach::Unknown;
            }
            let reaches: HashSet<FirewallReach> = candidates
                .iter()
                .map(|z| z.reach(access, &self.services))
                .collect();
            let reach = if reaches.len() == 1 {
                *reaches.iter().next().expect("one")
            } else if reaches.iter().all(|r| r.admits()) {
                FirewallReach::Limited
            } else {
                FirewallReach::Unknown
            };
            if reach.admits() && policies.iter().any(|p| p.egress_host && p.decides) {
                return FirewallReach::Unknown;
            }
            reach
        }
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum FirewalldInputIssue {
        InvalidPort,
        InvalidSource,
        InvalidInterface,
        InvalidRichRule,
        InvalidForwardPort,
        InvalidService,
    }

    impl FirewalldInputIssue {
        pub fn message(self) -> &'static str {
            match self {
                Self::InvalidPort => "Invalid port (use e.g. 8080/tcp or 6000-6010/udp).",
                Self::InvalidSource => "Invalid source (IP, CIDR, MAC address, or ipset:<name>).",
                Self::InvalidInterface => "Invalid network interface name.",
                Self::InvalidRichRule => "Rich rule must start with `rule` and contain no control characters.",
                Self::InvalidForwardPort => "Invalid forward port (e.g. port=80:proto=tcp:toport=8080).",
                Self::InvalidService => "Invalid service name.",
            }
        }
    }

    const RUNNING_MARKER: &str = "SrvBoxFwd.Running";
    const VERSION_MARKER: &str = "SrvBoxFwd.Version\t";
    const DEFAULT_MARKER: &str = "SrvBoxFwd.Default\t";
    const PANIC_MARKER: &str = "SrvBoxFwd.Panic\t";
    const RUNTIME_MARKER: &str = "SrvBoxFwd.Runtime";
    const PERMANENT_MARKER: &str = "SrvBoxFwd.Permanent";
    const POLICIES_MARKER: &str = "SrvBoxFwd.Policies";
    const POLICIES_PERM_MARKER: &str = "SrvBoxFwd.PoliciesPerm";
    const SERVICES_MARKER: &str = "SrvBoxFwd.Services";
    const SERVICE_NAMES_MARKER: &str = "SrvBoxFwd.ServiceNames";
    const INCOMPLETE_MARKER: &str = "SrvBoxFwd.Incomplete";
    const SERVICE_DIRS: &str = "/usr/lib/firewalld/services /etc/firewalld/services";

    pub fn read_script() -> String {
        format!(
            "{ENV}\n\
             if firewall-cmd --state >/dev/null 2>&1; then\n\
             \x20 echo {RUNNING_MARKER}\n\
             \x20 printf '{VERSION_MARKER}%s\\n' \"$(firewall-cmd --version 2>/dev/null)\"\n\
             \x20 printf '{DEFAULT_MARKER}%s\\n' \"$(firewall-cmd --get-default-zone 2>/dev/null)\"\n\
             \x20 printf '{PANIC_MARKER}%s\\n' \"$(firewall-cmd --query-panic 2>/dev/null)\"\n\
             \x20 echo {RUNTIME_MARKER}\n\
             \x20 firewall-cmd --list-all-zones 2>/dev/null || echo {INCOMPLETE_MARKER}\n\
             \x20 echo {PERMANENT_MARKER}\n\
             \x20 firewall-cmd --permanent --list-all-zones 2>/dev/null || echo {INCOMPLETE_MARKER}\n\
             \x20 echo {POLICIES_MARKER}\n\
             \x20 firewall-cmd --list-all-policies 2>/dev/null || echo {INCOMPLETE_MARKER}\n\
             \x20 echo {POLICIES_PERM_MARKER}\n\
             \x20 firewall-cmd --permanent --list-all-policies 2>/dev/null || true\n\
             else\n\
             \x20 printf '{VERSION_MARKER}%s\\n' \"$(firewall-offline-cmd --version 2>/dev/null)\"\n\
             \x20 printf '{DEFAULT_MARKER}%s\\n' \"$(firewall-offline-cmd --get-default-zone 2>/dev/null)\"\n\
             \x20 echo {PERMANENT_MARKER}\n\
             \x20 firewall-offline-cmd --list-all-zones 2>/dev/null || echo {INCOMPLETE_MARKER}\n\
             \x20 echo {POLICIES_PERM_MARKER}\n\
             \x20 firewall-offline-cmd --list-all-policies 2>/dev/null || true\n\
             fi\n\
             echo {SERVICES_MARKER}\n\
             for d in {SERVICE_DIRS}; do\n\
             \x20 for f in \"$d\"/*.xml; do\n\
             \x20\x20\x20 [ -f \"$f\" ] || continue\n\
             \x20\x20\x20 printf '%s:<service/>\\n' \"$f\"\n\
             \x20\x20\x20 grep -H -o -E '<(port|include) [^>]*>' \"$f\" </dev/null 2>/dev/null || true\n\
             \x20 done\n\
             done\n\
             echo {SERVICE_NAMES_MARKER}\n\
             for d in {SERVICE_DIRS}; do ls \"$d\" 2>/dev/null; done\n\
             exit 0\n"
        )
    }

    pub fn parse(output: &str) -> Result<FirewalldSnapshot, String> {
        let markers = [
            RUNTIME_MARKER,
            PERMANENT_MARKER,
            POLICIES_MARKER,
            POLICIES_PERM_MARKER,
            SERVICES_MARKER,
            SERVICE_NAMES_MARKER,
        ];
        let mut running = false;
        let mut version = None;
        let mut default_zone = None;
        let mut panic = false;
        let mut sections: HashMap<&str, Vec<String>> = HashMap::new();
        let mut section: Option<&str> = None;
        let normalized = normalize_newlines(output);
        for raw in normalized.split('\n') {
            let line = raw.trim_end();
            if line == INCOMPLETE_MARKER {
                return Err("firewalld did not list its zones and policies".to_owned());
            }
            if line == RUNNING_MARKER {
                running = true;
            } else if let Some(v) = line.strip_prefix(VERSION_MARKER) {
                version = Some(v.trim().to_owned());
            } else if let Some(v) = line.strip_prefix(DEFAULT_MARKER) {
                default_zone = Some(v.trim().to_owned());
            } else if let Some(v) = line.strip_prefix(PANIC_MARKER) {
                panic = v.trim() == "yes";
            } else if let Some(marker) = markers.iter().find(|m| **m == line) {
                section = Some(marker);
                sections.insert(marker, Vec::new());
            } else if let Some(s) = section {
                sections.get_mut(s).expect("opened").push(raw.replace('\r', ""));
            }
        }
        let permanent = sections
            .get(PERMANENT_MARKER)
            .ok_or("Unable to read firewalld zones")?;
        let empty = Vec::new();
        let mut names: Vec<String> = sections
            .get(SERVICE_NAMES_MARKER)
            .unwrap_or(&empty)
            .iter()
            .filter_map(|line| line.trim().strip_suffix(".xml").map(str::to_owned))
            .collect::<HashSet<_>>()
            .into_iter()
            .collect();
        names.sort();
        let permanent = parse_zones(permanent);
        let runtime = running.then(|| parse_zones(sections.get(RUNTIME_MARKER).unwrap_or(&empty)));
        if permanent.is_empty() || runtime.as_ref().is_some_and(Vec::is_empty) {
            return Err("Unable to read firewalld zones".to_owned());
        }
        Ok(FirewalldSnapshot {
            running,
            version: version.filter(|v| !v.is_empty()),
            default_zone: default_zone.filter(|z| !z.is_empty()),
            panic,
            runtime,
            permanent,
            policies: parse_policies(sections.get(POLICIES_MARKER).unwrap_or(&empty)),
            permanent_policies: match sections.get(POLICIES_PERM_MARKER) {
                Some(lines) => parse_permanent_policies(lines),
                None => parse_policies(sections.get(POLICIES_MARKER).unwrap_or(&empty)),
            },
            services: parse_services(sections.get(SERVICES_MARKER).unwrap_or(&empty)),
            service_names: names,
        })
    }

    struct Block {
        header: String,
        fields: HashMap<String, Vec<String>>,
        items: HashMap<String, Vec<String>>,
    }

    impl Block {
        fn first(&self, key: &str) -> Option<&str> {
            self.fields.get(key).and_then(|f| f.first()).map(String::as_str)
        }

        /// Extracts parenthesized comma-separated flags from `name (default, active)`.
        fn flags(&self) -> HashSet<&str> {
            let trimmed = self.header.trim();
            let Some(rest) = trimmed.strip_suffix(')') else {
                return HashSet::new();
            };
            let Some((head, inside)) = rest.split_once('(') else {
                return HashSet::new();
            };
            if head.is_empty() || !head.ends_with(char::is_whitespace) || head.trim().contains(char::is_whitespace) {
                return HashSet::new();
            }
            inside.split(',').map(str::trim).filter(|s| !s.is_empty()).collect()
        }
    }

    fn blocks<S: AsRef<str>>(lines: &[S]) -> Vec<Block> {
        let mut blocks: Vec<Block> = Vec::new();
        let mut key: Option<String> = None;
        for line in lines {
            let line = line.as_ref();
            if line.trim().is_empty() {
                continue;
            }
            if line.starts_with('\t') {
                if let (Some(block), Some(key)) = (blocks.last_mut(), &key) {
                    block
                        .items
                        .entry(key.clone())
                        .or_default()
                        .push(line.trim().to_owned());
                }
            } else if line.starts_with(' ') {
                let (Some(block), Some(colon)) = (blocks.last_mut(), line.find(':')) else {
                    continue;
                };
                let k = line[..colon].trim().to_owned();
                let words = line[colon + 1..]
                    .trim()
                    .split(' ')
                    .filter(|w| !w.is_empty())
                    .map(str::to_owned)
                    .collect();
                block.fields.insert(k.clone(), words);
                key = Some(k);
            } else {
                key = None;
                blocks.push(Block {
                    header: line.trim().to_owned(),
                    fields: HashMap::new(),
                    items: HashMap::new(),
                });
            }
        }
        blocks
    }

    pub fn parse_zones<S: AsRef<str>>(lines: &[S]) -> Vec<FirewalldZone> {
        blocks(lines)
            .into_iter()
            .filter_map(|block| {
                let name = block.header.split(' ').next().unwrap_or_default().to_owned();
                if name.is_empty() {
                    return None;
                }
                let list = |key: &str| block.fields.get(key).cloned().unwrap_or_default();
                let ports = |key: &str| {
                    block
                        .fields
                        .get(key)
                        .map(|f| f.iter().filter_map(|s| FirewalldPort::parse(s)).collect())
                        .unwrap_or_default()
                };
                Some(FirewalldZone {
                    active: block.flags().contains("active"),
                    target: block
                        .first("target")
                        .and_then(FirewalldTarget::from_token)
                        .unwrap_or(FirewalldTarget::DefaultTarget),
                    interfaces: list("interfaces"),
                    sources: list("sources"),
                    services: list("services"),
                    ports: ports("ports"),
                    protocols: list("protocols"),
                    source_ports: ports("source-ports"),
                    forward_ports: block
                        .items
                        .get("forward-ports")
                        .cloned()
                        .unwrap_or_default(),
                    rich_rules: block
                        .items
                        .get("rich rules")
                        .map(|r| r.iter().map(|r| FirewalldRichRule::parse(r)).collect())
                        .unwrap_or_default(),
                    masquerade: block.first("masquerade") == Some("yes"),
                    name,
                })
            })
            .collect()
    }

    pub fn parse_policies<S: AsRef<str>>(lines: &[S]) -> Vec<FirewalldPolicy> {
        parse_policies_impl(lines, true)
    }

    /// Permanent policy listings omit the runtime `(active)` flag, so retain all
    /// parsed saved policies for post-reload / Start lockout checks.
    pub fn parse_permanent_policies<S: AsRef<str>>(lines: &[S]) -> Vec<FirewalldPolicy> {
        parse_policies_impl(lines, false)
    }

    fn parse_policies_impl<S: AsRef<str>>(lines: &[S], require_active: bool) -> Vec<FirewalldPolicy> {
        blocks(lines)
            .into_iter()
            .filter(|block| !require_active || block.flags().contains("active"))
            .map(|block| {
                let target = block.first("target").unwrap_or("CONTINUE").to_owned();
                let decides = target != "CONTINUE"
                    || ["services", "ports", "protocols", "forward-ports"]
                        .iter()
                        .any(|k| block.fields.get(*k).is_some_and(|f| !f.is_empty()))
                    || block
                        .items
                        .get("rich rules")
                        .is_some_and(|r| r.iter().any(|r| !r.contains("icmp-type")));
                FirewalldPolicy {
                    name: block.header.split(' ').next().unwrap_or_default().to_owned(),
                    egress_host: block
                        .fields
                        .get("egress-zones")
                        .is_some_and(|z| z.iter().any(|z| z == "HOST")),
                    target,
                    decides,
                }
            })
            .collect()
    }

    fn extract_xml_attr<'a>(element: &'a str, attr: &str) -> Option<&'a str> {
        let needle = format!(r#"{attr}=""#);
        let mut offset = 0;
        while let Some(rel) = element[offset..].find(&needle) {
            let idx = offset + rel;
            let preceded_by_ws = idx == 0 || element.as_bytes()[idx - 1].is_ascii_whitespace();
            let val_start = idx + needle.len();
            if preceded_by_ws {
                let rest = &element[val_start..];
                let end = rest.find('"')?;
                return Some(&rest[..end]);
            }
            offset = val_start;
        }
        None
    }

    pub fn parse_services<S: AsRef<str>>(lines: &[S]) -> HashMap<String, Vec<FirewalldPort>> {
        #[derive(Default, Clone)]
        struct Own {
            ports: Vec<FirewalldPort>,
            includes: Vec<String>,
        }
        let mut paths: Vec<String> = Vec::new();
        let mut by_file: HashMap<String, Own> = HashMap::new();
        for line in lines {
            let line = line.as_ref();
            let Some(tag) = line.find(":<") else { continue };
            let path = &line[..tag];
            if !by_file.contains_key(path) {
                paths.push(path.to_owned());
            }
            let entry = by_file.entry(path.to_owned()).or_default();
            let element = &line[tag + 1..];
            if element.starts_with("<service") {
                continue;
            }
            if element.starts_with("<include") {
                if let Some(svc) = extract_xml_attr(element, "service") {
                    entry.includes.push(svc.to_owned());
                }
                continue;
            }
            let protocol = extract_xml_attr(element, "protocol");
            let port = extract_xml_attr(element, "port").filter(|p| !p.is_empty());
            if let (Some(protocol), Some(port)) = (protocol, port) {
                entry.ports.push(FirewalldPort {
                    port: port.to_owned(),
                    protocol: protocol.to_owned(),
                });
            }
        }
        paths.sort_by_key(|p| p.starts_with("/etc/"));
        let mut own: HashMap<String, Own> = HashMap::new();
        for path in &paths {
            let file = path.rsplit('/').next().unwrap_or(path);
            let name = file.strip_suffix(".xml").unwrap_or(file);
            own.insert(name.to_owned(), by_file[path].clone());
        }
        fn resolve(
            own: &HashMap<String, Own>,
            name: &str,
            seen: &mut HashSet<String>,
        ) -> Vec<FirewalldPort> {
            let Some(entry) = own.get(name) else {
                return Vec::new();
            };
            if !seen.insert(name.to_owned()) {
                return Vec::new();
            }
            let mut ports = entry.ports.clone();
            for include in &entry.includes {
                ports.extend(resolve(own, include, seen));
            }
            ports
        }
        own.keys()
            .map(|name| (name.clone(), resolve(&own, name, &mut HashSet::new())))
            .collect()
    }

    fn both(running: bool, args: &str) -> Vec<String> {
        if running {
            vec![
                format!("firewall-cmd {args}"),
                format!("firewall-cmd --permanent {args}"),
            ]
        } else {
            vec![format!("firewall-offline-cmd {args}")]
        }
    }

    fn zone_arg(zone: &str) -> String {
        format!("--zone={}", quote(zone))
    }

    fn item(zone: &str, add: bool, kind: &str, value: &str) -> String {
        format!(
            "{} --{}-{kind}={}",
            zone_arg(zone),
            if add { "add" } else { "remove" },
            quote(value)
        )
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum FirewalldItem {
        Service,
        Port,
        RichRule,
        Source,
        ForwardPort,
    }

    impl FirewalldItem {
        pub fn kind(self) -> &'static str {
            match self {
                Self::Service => "service",
                Self::Port => "port",
                Self::RichRule => "rich-rule",
                Self::Source => "source",
                Self::ForwardPort => "forward-port",
            }
        }

        pub fn from_str_opt(value: &str) -> Option<Self> {
            match value.trim().to_ascii_lowercase().as_str() {
                "service" => Some(Self::Service),
                "port" => Some(Self::Port),
                "rich_rule" | "rich-rule" => Some(Self::RichRule),
                "source" => Some(Self::Source),
                "forward_port" | "forward-port" => Some(Self::ForwardPort),
                _ => None,
            }
        }
    }

    pub fn item_commands(
        running: bool,
        zone: &str,
        item_kind: FirewalldItem,
        value: &str,
        add: bool,
    ) -> Vec<String> {
        both(running, &item(zone, add, item_kind.kind(), value))
    }

    pub fn item_command_in(
        running: bool,
        permanent: bool,
        zone: &str,
        item_kind: FirewalldItem,
        value: &str,
    ) -> String {
        let args = item(zone, true, item_kind.kind(), value);
        match (running, permanent) {
            (false, _) => format!("firewall-offline-cmd {args}"),
            (true, false) => format!("firewall-cmd {args}"),
            (true, true) => format!("firewall-cmd --permanent {args}"),
        }
    }

    pub fn keep_open_rule(port: u16) -> String {
        format!(r#"rule priority="-32768" port port="{port}" protocol="tcp" accept"#)
    }

    pub fn change_interface(running: bool, zone: &str, interface: &str) -> Vec<String> {
        both(
            running,
            &format!("{} --change-interface={}", zone_arg(zone), quote(interface)),
        )
    }

    pub fn remove_interface(running: bool, zone: &str, interface: &str) -> Vec<String> {
        both(running, &item(zone, false, "interface", interface))
    }

    pub fn masquerade(running: bool, zone: &str, add: bool) -> Vec<String> {
        both(
            running,
            &format!(
                "{} --{}-masquerade",
                zone_arg(zone),
                if add { "add" } else { "remove" }
            ),
        )
    }

    pub fn target(running: bool, zone: &str, target: FirewalldTarget) -> Vec<String> {
        let set = format!("{} --set-target={}", zone_arg(zone), quote(target.token()));
        if running {
            vec![
                format!("firewall-cmd --permanent {set}"),
                RELOAD_COMMAND.to_owned(),
            ]
        } else {
            vec![format!("firewall-offline-cmd {set}")]
        }
    }

    pub fn default_zone(running: bool, zone: &str) -> String {
        format!(
            "{} --set-default-zone={}",
            if running {
                "firewall-cmd"
            } else {
                "firewall-offline-cmd"
            },
            quote(zone)
        )
    }

    pub const RELOAD_COMMAND: &str = "firewall-cmd --reload";
    pub const RUNTIME_TO_PERMANENT_COMMAND: &str = "firewall-cmd --runtime-to-permanent";
    pub const PANIC_OFF_COMMAND: &str = "firewall-cmd --panic-off";
    pub const START_COMMAND: &str = "if [ -d /run/systemd/system ]; then systemctl enable --now firewalld; else rc-update add firewalld default && rc-service firewalld start; fi";
    pub const STOP_COMMAND: &str = "if [ -d /run/systemd/system ]; then systemctl disable --now firewalld; else rc-update del firewalld default >/dev/null 2>&1 || true; rc-service firewalld stop; fi";

    fn parse_port_range(s: &str) -> Option<(u32, Option<u32>)> {
        let parse_num = |p: &str| -> Option<u32> {
            if p.is_empty() || p.len() > 5 || !p.bytes().all(|b| b.is_ascii_digit()) {
                return None;
            }
            p.parse().ok()
        };
        let (start_s, end_opt) = match s.split_once('-') {
            Some((a, b)) => (a, Some(b)),
            None => (s, None),
        };
        let start = parse_num(start_s)?;
        if !(1..=65535).contains(&start) {
            return None;
        }
        if let Some(end_s) = end_opt {
            let end = parse_num(end_s)?;
            if end <= start || end > 65535 {
                return None;
            }
            Some((start, Some(end)))
        } else {
            Some((start, None))
        }
    }

    pub fn parse_port(value: &str) -> Option<FirewalldPort> {
        let (ports, proto) = value.trim().split_once('/')?;
        if !matches!(proto, "tcp" | "udp" | "sctp" | "dccp") {
            return None;
        }
        let (start, end) = parse_port_range(ports)?;
        Some(FirewalldPort {
            port: end.map_or_else(|| start.to_string(), |end| format!("{start}-{end}")),
            protocol: proto.to_owned(),
        })
    }

    fn is_mac(v: &str) -> bool {
        let parts: Vec<&str> = v.split(':').collect();
        parts.len() == 6
            && parts
                .iter()
                .all(|p| p.len() == 2 && p.bytes().all(|b| b.is_ascii_hexdigit()))
    }

    fn is_ipset(v: &str) -> bool {
        let Some(name) = v.strip_prefix("ipset:") else {
            return false;
        };
        !name.is_empty()
            && name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"_.-".contains(&b))
    }

    pub fn check_source(value: &str) -> Option<FirewalldInputIssue> {
        let v = value.trim();
        if is_mac(v) || is_ipset(v) || family_of(v).is_some() {
            None
        } else {
            Some(FirewalldInputIssue::InvalidSource)
        }
    }

    pub fn check_interface(value: &str) -> Option<FirewalldInputIssue> {
        (!valid_interface(value.trim())).then_some(FirewalldInputIssue::InvalidInterface)
    }

    pub fn check_rich_rule(value: &str) -> Option<FirewalldInputIssue> {
        let v = value.trim();
        (!v.starts_with("rule") || has_control(v)).then_some(FirewalldInputIssue::InvalidRichRule)
    }

    pub fn check_forward_port(value: &str) -> Option<FirewalldInputIssue> {
        let v = value.trim();
        let Some(rest) = v.strip_prefix("port=") else {
            return Some(FirewalldInputIssue::InvalidForwardPort);
        };
        let Some((port_val, rest)) = rest.split_once(":proto=") else {
            return Some(FirewalldInputIssue::InvalidForwardPort);
        };
        if parse_port_range(port_val).is_none() {
            return Some(FirewalldInputIssue::InvalidForwardPort);
        }
        let (proto_val, mut rest) = match rest.split_once(':') {
            Some((p, r)) => (p, Some(r)),
            None => (rest, None),
        };
        if !matches!(proto_val, "tcp" | "udp" | "sctp" | "dccp") {
            return Some(FirewalldInputIssue::InvalidForwardPort);
        }
        let mut has_target = false;
        if let Some(after_proto) = rest
            && let Some(after_toport) = after_proto.strip_prefix("toport=")
        {
            let (toport, next) = match after_toport.split_once(":toaddr=") {
                Some((tp, addr_rest)) => (tp, Some(addr_rest)),
                None => (after_toport, None),
            };
            if !toport.is_empty() {
                if parse_port_range(toport).is_none() {
                    return Some(FirewalldInputIssue::InvalidForwardPort);
                }
                has_target = true;
            }
            if let Some(toaddr) = next {
                if !toaddr.is_empty() {
                    if super::address(toaddr).is_none() {
                        return Some(FirewalldInputIssue::InvalidForwardPort);
                    }
                    has_target = true;
                }
                rest = None;
            } else {
                rest = None;
            }
        } else if let Some(after_proto) = rest
            && let Some(toaddr) = after_proto.strip_prefix("toaddr=")
        {
            if !toaddr.is_empty() {
                if super::address(toaddr).is_none() {
                    return Some(FirewalldInputIssue::InvalidForwardPort);
                }
                has_target = true;
            }
            rest = None;
        }
        if rest.is_some() || !has_target {
            return Some(FirewalldInputIssue::InvalidForwardPort);
        }
        None
    }
}

// ============================================================================
// Change Planner
// ============================================================================

pub mod change {
    use super::firewalld::{
        self, FirewalldInputIssue, FirewalldItem, FirewalldSnapshot, FirewalldTarget, FirewalldZone,
    };
    use super::ufw::{
        self, UfwChain, UfwDraftIssue, UfwLogLevel, UfwPolicy, UfwRule, UfwRuleDraft, UfwSnapshot,
    };
    use super::{FirewallAccess, FirewallReach};
    use serde::{Deserialize, Serialize};

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    #[serde(tag = "type", rename_all = "snake_case")]
    pub enum UfwChange {
        Enable,
        Disable,
        Reload,
        Policy { chain: UfwChain, policy: UfwPolicy },
        Logging { level: UfwLogLevel },
        AddRule { draft: UfwRuleDraft },
        DeleteRule { tuples: Vec<String> },
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    #[serde(tag = "type", rename_all = "snake_case")]
    pub enum FirewalldChange {
        Start,
        Stop,
        Reload,
        RuntimeToPermanent,
        PanicOff,
        DefaultZone { zone: String },
        Target { zone: String, target: FirewalldTarget },
        Masquerade { zone: String, enabled: bool },
        Add { zone: String, item: FirewalldItem, value: String },
        Remove { zone: String, item: FirewalldItem, value: String },
        ChangeInterface { zone: String, iface: String },
        RemoveInterface { zone: String, iface: String },
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    #[serde(tag = "kind", content = "change", rename_all = "snake_case")]
    pub enum FirewallChange {
        Ufw(UfwChange),
        Firewalld(FirewalldChange),
    }

    impl FirewallChange {
        pub fn summary_title(&self) -> String {
            match self {
                Self::Ufw(c) => match c {
                    UfwChange::Enable => "Enable ufw".into(),
                    UfwChange::Disable => "Disable ufw".into(),
                    UfwChange::Reload => "Reload ufw".into(),
                    UfwChange::Policy { chain, policy } => {
                        format!("Set ufw {} policy to {}", chain.name(), policy.name())
                    }
                    UfwChange::Logging { level } => format!("Set ufw logging to {}", level.name()),
                    UfwChange::AddRule { .. } => "Add ufw rule".into(),
                    UfwChange::DeleteRule { .. } => "Delete ufw rule".into(),
                },
                Self::Firewalld(c) => match c {
                    FirewalldChange::Start => "Start firewalld".into(),
                    FirewalldChange::Stop => "Stop firewalld".into(),
                    FirewalldChange::Reload => "Reload firewalld".into(),
                    FirewalldChange::RuntimeToPermanent => "Save runtime to permanent".into(),
                    FirewalldChange::PanicOff => "Disable panic mode".into(),
                    FirewalldChange::DefaultZone { zone } => {
                        format!("Set default zone to {zone}")
                    }
                    FirewalldChange::Target { zone, target } => {
                        format!("Set zone {zone} target to {}", target.token())
                    }
                    FirewalldChange::Masquerade { zone, enabled } => {
                        if *enabled {
                            format!("Enable masquerade on {zone}")
                        } else {
                            format!("Disable masquerade on {zone}")
                        }
                    }
                    FirewalldChange::Add { zone, item, value } => {
                        format!("Add {} `{value}` to {zone}", item.kind())
                    }
                    FirewalldChange::Remove { zone, item, value } => {
                        format!("Remove {} `{value}` from {zone}", item.kind())
                    }
                    FirewalldChange::ChangeInterface { zone, iface } => {
                        format!("Move interface `{iface}` to {zone}")
                    }
                    FirewalldChange::RemoveInterface { zone, iface } => {
                        format!("Remove interface `{iface}` from {zone}")
                    }
                },
            }
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    pub struct Effect {
        pub access: FirewallAccess,
        pub before: FirewallReach,
        pub after: FirewallReach,
        pub later: bool,
        pub worse: bool,
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
    #[serde(rename_all = "snake_case")]
    pub enum PlanNote {
        ReloadLoses,
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    pub struct Plan {
        pub commands: Vec<String>,
        /// Optional replacement commands when `keep_open` is enabled (e.g. `ufw insert <N>`
        /// so a prepended deny rule lands behind the keep-open allow rule).
        #[serde(default, skip_serializing_if = "Option::is_none")]
        pub commands_with_keep_open: Option<Vec<String>>,
        pub effects: Vec<Effect>,
        pub notes: Vec<PlanNote>,
        pub destructive: bool,
        pub confirm: bool,
        pub keep_open: Vec<String>,
        pub keep_open_default: bool,
        pub countdown: bool,
    }

    impl Plan {
        pub fn warnings(&self) -> impl Iterator<Item = &Effect> {
            self.effects.iter().filter(|e| e.worse)
        }

        pub fn script_commands(&self, keep_open: bool) -> Vec<String> {
            if keep_open && !self.keep_open.is_empty() {
                let mut commands = self.keep_open.clone();
                let tail = self
                    .commands_with_keep_open
                    .as_deref()
                    .unwrap_or(&self.commands);
                commands.extend(tail.iter().cloned());
                commands
            } else {
                self.commands.clone()
            }
        }

        pub fn fingerprint(&self) -> String {
            serde_json::to_string(self).unwrap_or_default()
        }
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    #[serde(tag = "code", content = "issue", rename_all = "snake_case")]
    pub enum ChangeError {
        Unchanged,
        Draft(UfwDraftIssue),
        Input(FirewalldInputIssue),
        NoSuchRule,
        NoSuchZone,
    }

    impl ChangeError {
        pub fn message(&self) -> &'static str {
            match self {
                Self::Unchanged => "No change required.",
                Self::Draft(i) => i.message(),
                Self::Input(i) => i.message(),
                Self::NoSuchRule => "Rule no longer exists.",
                Self::NoSuchZone => "Zone does not exist.",
            }
        }
    }

    fn effects(
        accesses: &[FirewallAccess],
        before: impl Fn(&FirewallAccess) -> FirewallReach,
        after: impl Fn(&FirewallAccess) -> FirewallReach,
        later: bool,
    ) -> Vec<Effect> {
        accesses
            .iter()
            .map(|a| {
                let (b, af) = (before(a), after(a));
                Effect {
                    access: a.clone(),
                    before: b,
                    after: af,
                    later,
                    worse: af.worse_than(b),
                }
            })
            .collect()
    }

    fn plan(
        commands: Vec<String>,
        effects: Vec<Effect>,
        notes: Vec<PlanNote>,
        destructive: bool,
        always_confirm: bool,
        keep_open: impl Fn(&[FirewallAccess]) -> Vec<String>,
    ) -> Plan {
        let worse: Vec<&Effect> = effects.iter().filter(|e| e.worse).collect();
        let mut shut: Vec<FirewallAccess> = Vec::new();
        for e in &worse {
            if !e.after.admits() && !shut.contains(&e.access) {
                shut.push(e.access.clone());
            }
        }
        let rescue = if shut.is_empty() {
            Vec::new()
        } else {
            keep_open(&shut)
        };
        let countdown = worse.iter().any(|e| e.after == FirewallReach::Blocked);
        let confirm = always_confirm || !worse.is_empty();
        Plan {
            keep_open_default: !rescue.is_empty() && countdown,
            keep_open: rescue,
            countdown,
            confirm,
            destructive: destructive || (!always_confirm && !worse.is_empty()),
            commands,
            commands_with_keep_open: None,
            effects,
            notes,
        }
    }

    fn ufw_keep_open(accesses: &[FirewallAccess]) -> Vec<String> {
        let mut ports: Vec<u16> = Vec::new();
        for a in accesses {
            if !ports.contains(&a.port) {
                ports.push(a.port);
            }
        }
        ports.into_iter().map(ufw::allow_tcp_command).collect()
    }

    pub fn ufw_plan(
        s: &UfwSnapshot,
        change: &UfwChange,
        accesses: &[FirewallAccess],
    ) -> Result<Plan, ChangeError> {
        let now = |a: &FirewallAccess| s.reach(a, None, None, None);
        Ok(match change {
            UfwChange::Enable => {
                let e = effects(
                    accesses,
                    |a| s.reach(a, Some(false), None, None),
                    |a| s.reach(a, Some(true), None, None),
                    false,
                );
                plan(
                    vec![ufw::ENABLE_COMMAND.into()],
                    e,
                    vec![],
                    true,
                    true,
                    ufw_keep_open,
                )
            }
            UfwChange::Disable => plan(
                vec![ufw::DISABLE_COMMAND.into()],
                vec![],
                vec![],
                true,
                true,
                ufw_keep_open,
            ),
            UfwChange::Reload => plan(
                vec![ufw::RELOAD_COMMAND.into()],
                vec![],
                vec![],
                false,
                false,
                ufw_keep_open,
            ),
            UfwChange::Logging { level } => plan(
                vec![ufw::logging_command(*level)],
                vec![],
                vec![],
                false,
                false,
                ufw_keep_open,
            ),
            UfwChange::Policy { chain, policy } => {
                if s.policies.get(chain) == Some(policy) {
                    return Err(ChangeError::Unchanged);
                }
                let e = if *chain == UfwChain::Incoming {
                    effects(accesses, now, |a| s.reach(a, None, None, Some(*policy)), false)
                } else {
                    Vec::new()
                };
                plan(
                    vec![ufw::policy_command(*chain, *policy)],
                    e,
                    vec![],
                    *policy != UfwPolicy::Allow,
                    true,
                    ufw_keep_open,
                )
            }
            UfwChange::DeleteRule { tuples } => {
                let rule = s
                    .rules
                    .iter()
                    .find(|r| &r.tuples == tuples)
                    .ok_or(ChangeError::NoSuchRule)?;
                let e = effects(
                    accesses,
                    now,
                    |a| {
                        let rest: Vec<UfwRule> = s
                            .rules_for(a)
                            .iter()
                            .filter(|r| !r.tuples.iter().any(|t| rule.tuples.contains(t)))
                            .cloned()
                            .collect();
                        s.reach(a, None, Some(&rest), None)
                    },
                    false,
                );
                plan(ufw::delete_commands(rule), e, vec![], true, true, ufw_keep_open)
            }
            UfwChange::AddRule { draft } => {
                let command = ufw::add_command(draft).map_err(ChangeError::Draft)?;
                let added = draft.as_rules(&s.apps);
                let e = effects(
                    accesses,
                    now,
                    |a| {
                        let rules = s.with_rules_for(a, &added, draft.prepend);
                        s.reach(a, None, Some(&rules), None)
                    },
                    false,
                );
                let mut p = plan(vec![command], e, vec![], false, false, ufw_keep_open);
                if draft.prepend && !p.keep_open.is_empty() {
                    let mut ports: Vec<u16> = Vec::new();
                    for ef in p.effects.iter().filter(|e| e.worse && !e.after.admits()) {
                        if !ports.contains(&ef.access.port) {
                            ports.push(ef.access.port);
                        }
                    }
                    if let Ok(cmds) = ufw::insert_after_keep_open_commands(draft, &ports) {
                        p.commands_with_keep_open = Some(cmds);
                    }
                }
                p
            }
        })
    }

    struct Fwd<'a> {
        s: &'a FirewalldSnapshot,
        accesses: &'a [FirewallAccess],
    }

    impl Fwd<'_> {
        fn now(
            &self,
            a: &FirewallAccess,
            zones: Option<&[FirewalldZone]>,
            default_zone: Option<&str>,
            running: Option<bool>,
        ) -> FirewallReach {
            self.s.reach(a, running, None, zones, default_zone)
        }

        fn saved(
            &self,
            a: &FirewallAccess,
            zones: Option<&[FirewalldZone]>,
            default_zone: Option<&str>,
        ) -> FirewallReach {
            self.s.reach_with_policies(
                a,
                Some(true),
                None,
                Some(zones.unwrap_or(&self.s.permanent)),
                default_zone,
                &self.s.permanent_policies,
            )
        }

        fn zone_effects(
            &self,
            runtime: Option<&[FirewalldZone]>,
            permanent: &[FirewalldZone],
            default_zone: Option<&str>,
        ) -> Vec<Effect> {
            let mut out = Vec::new();
            if self.s.running {
                out.extend(effects(
                    self.accesses,
                    |a| self.now(a, None, None, None),
                    |a| self.now(a, runtime, default_zone, None),
                    false,
                ));
            }
            out.extend(effects(
                self.accesses,
                |a| self.saved(a, None, None),
                |a| self.saved(a, Some(permanent), default_zone),
                true,
            ));
            out
        }

        fn keep_open(
            &self,
            shut: &[FirewallAccess],
            runtime: Option<&[FirewalldZone]>,
            permanent: &[FirewalldZone],
            default_zone: Option<&str>,
            running: bool,
        ) -> Vec<String> {
            let mut commands: Vec<String> = Vec::new();
            let mut add = |zones: Vec<FirewalldZone>, saved: bool, port: u16| {
                for zone in zones {
                    let c = firewalld::item_command_in(
                        running,
                        saved,
                        &zone.name,
                        FirewalldItem::RichRule,
                        &firewalld::keep_open_rule(port),
                    );
                    if !commands.contains(&c) {
                        commands.push(c);
                    }
                }
            };
            for a in shut {
                if running && let Some(runtime) = runtime {
                    add(self.s.zones_for(a, Some(runtime), default_zone), false, a.port);
                }
                add(self.s.zones_for(a, Some(permanent), default_zone), true, a.port);
            }
            commands
        }

        fn reload_notes(&self) -> Vec<PlanNote> {
            if self.s.drifted() {
                vec![PlanNote::ReloadLoses]
            } else {
                Vec::new()
            }
        }

        fn applied(
            zones: &[FirewalldZone],
            name: &str,
            change: impl Fn(&mut FirewalldZone),
        ) -> Vec<FirewalldZone> {
            zones
                .iter()
                .map(|z| {
                    let mut z = z.clone();
                    if z.name == name {
                        change(&mut z);
                    }
                    z
                })
                .collect()
        }

        fn zone_change(
            &self,
            commands: Vec<String>,
            change: impl Fn(&[FirewalldZone]) -> Vec<FirewalldZone>,
            always: bool,
        ) -> Plan {
            let permanent = change(&self.s.permanent);
            let runtime = self.s.runtime.as_deref().map(&change);
            let e = self.zone_effects(runtime.as_deref(), &permanent, None);
            plan(commands, e, vec![], always, always, |shut| {
                self.keep_open(shut, runtime.as_deref(), &permanent, None, self.s.running)
            })
        }
    }

    fn check(issue: Option<FirewalldInputIssue>) -> Result<(), ChangeError> {
        match issue {
            Some(i) => Err(ChangeError::Input(i)),
            None => Ok(()),
        }
    }

    pub fn firewalld_plan(
        s: &FirewalldSnapshot,
        change: &FirewalldChange,
        accesses: &[FirewallAccess],
    ) -> Result<Plan, ChangeError> {
        let f = Fwd { s, accesses };
        let running = s.running;
        let zone_known = |zone: &str| {
            if s.zone(zone, false).is_some() || s.zone(zone, true).is_some() {
                Ok(())
            } else {
                Err(ChangeError::NoSuchZone)
            }
        };
        let quiet = |commands: Vec<String>| {
            plan(commands, Vec::new(), Vec::new(), false, false, |_| Vec::new())
        };
        Ok(match change {
            FirewalldChange::Start => {
                let e = effects(
                    accesses,
                    |_| FirewallReach::Open,
                    |a| f.saved(a, None, None),
                    false,
                );
                plan(
                    vec![firewalld::START_COMMAND.into()],
                    e,
                    vec![],
                    true,
                    true,
                    |shut| f.keep_open(shut, None, &s.permanent, None, false),
                )
            }
            FirewalldChange::Stop => plan(
                vec![firewalld::STOP_COMMAND.into()],
                vec![],
                vec![],
                true,
                true,
                |_| Vec::new(),
            ),
            FirewalldChange::PanicOff => quiet(vec![firewalld::PANIC_OFF_COMMAND.into()]),
            FirewalldChange::Reload => {
                let e = f.zone_effects(Some(&s.permanent), &s.permanent, None);
                plan(
                    vec![firewalld::RELOAD_COMMAND.into()],
                    e,
                    f.reload_notes(),
                    s.drifted(),
                    true,
                    |shut| f.keep_open(shut, None, &s.permanent, None, running),
                )
            }
            FirewalldChange::RuntimeToPermanent => {
                let Some(runtime) = &s.runtime else {
                    return Err(ChangeError::Unchanged);
                };
                let e = f.zone_effects(Some(runtime), runtime, None);
                plan(
                    vec![firewalld::RUNTIME_TO_PERMANENT_COMMAND.into()],
                    e,
                    vec![],
                    false,
                    true,
                    |_| Vec::new(),
                )
            }
            FirewalldChange::DefaultZone { zone } => {
                zone_known(zone)?;
                if s.default_zone.as_deref() == Some(zone) {
                    return Err(ChangeError::Unchanged);
                }
                let e = f.zone_effects(s.runtime.as_deref(), &s.permanent, Some(zone));
                plan(
                    vec![firewalld::default_zone(running, zone)],
                    e,
                    vec![],
                    false,
                    true,
                    |shut| {
                        f.keep_open(
                            shut,
                            s.runtime.as_deref(),
                            &s.permanent,
                            Some(zone),
                            running,
                        )
                    },
                )
            }
            FirewalldChange::Target { zone, target } => {
                zone_known(zone)?;
                let permanent = Fwd::applied(&s.permanent, zone, |z| z.target = *target);
                let e = f.zone_effects(Some(&permanent), &permanent, None);
                plan(
                    firewalld::target(running, zone, *target),
                    e,
                    f.reload_notes(),
                    *target != FirewalldTarget::Accept,
                    true,
                    |shut| f.keep_open(shut, None, &permanent, None, running),
                )
            }
            FirewalldChange::Masquerade { zone, enabled } => {
                zone_known(zone)?;
                quiet(firewalld::masquerade(running, zone, *enabled))
            }
            FirewalldChange::Add { zone, item, value } => {
                zone_known(zone)?;
                let value = value.trim();
                match item {
                    FirewalldItem::Service => {
                        if value.is_empty() || super::has_control(value) {
                            return Err(ChangeError::Input(FirewalldInputIssue::InvalidService));
                        }
                        quiet(firewalld::item_commands(running, zone, *item, value, true))
                    }
                    FirewalldItem::Port => {
                        let port = firewalld::parse_port(value)
                            .ok_or(ChangeError::Input(FirewalldInputIssue::InvalidPort))?;
                        quiet(firewalld::item_commands(
                            running,
                            zone,
                            *item,
                            &port.to_string(),
                            true,
                        ))
                    }
                    FirewalldItem::Source => {
                        check(firewalld::check_source(value))?;
                        let v = value.to_owned();
                        f.zone_change(
                            firewalld::item_commands(running, zone, *item, value, true),
                            |zs| Fwd::applied(zs, zone, |z| z.sources.push(v.clone())),
                            false,
                        )
                    }
                    FirewalldItem::RichRule => {
                        check(firewalld::check_rich_rule(value))?;
                        let rule = firewalld::FirewalldRichRule::parse(value);
                        let mut p = f.zone_change(
                            firewalld::item_commands(running, zone, *item, value, true),
                            |zs| Fwd::applied(zs, zone, |z| z.rich_rules.push(rule.clone())),
                            false,
                        );
                        // At priority -32768 firewalld does not guarantee order among equal-priority
                        // rules, so a -32768 keep-open rule cannot reliably override this drop/reject.
                        if rule.priority == -32768
                            && accesses.iter().any(|a| rule.blocks_tcp(a, &s.services))
                        {
                            p.keep_open.clear();
                            p.keep_open_default = false;
                        }
                        p
                    }
                    FirewalldItem::ForwardPort => {
                        check(firewalld::check_forward_port(value))?;
                        let v = value.to_owned();
                        f.zone_change(
                            firewalld::item_commands(running, zone, *item, value, true),
                            |zs| Fwd::applied(zs, zone, |z| z.forward_ports.push(v.clone())),
                            false,
                        )
                    }
                }
            }
            FirewalldChange::Remove { zone, item, value } => {
                zone_known(zone)?;
                let value = value.as_str();
                let commands = firewalld::item_commands(running, zone, *item, value, false);
                let item = *item;
                f.zone_change(
                    commands,
                    |zs| {
                        Fwd::applied(zs, zone, |z| match item {
                            FirewalldItem::Service => z.services.retain(|v| v != value),
                            FirewalldItem::Source => z.sources.retain(|v| v != value),
                            FirewalldItem::ForwardPort => z.forward_ports.retain(|v| v != value),
                            FirewalldItem::RichRule => z.rich_rules.retain(|r| r.raw != value),
                            FirewalldItem::Port => z.ports.retain(|p| p.to_string() != value),
                        })
                    },
                    true,
                )
            }
            FirewalldChange::ChangeInterface { zone, iface } => {
                zone_known(zone)?;
                check(firewalld::check_interface(iface))?;
                let iface = iface.trim().to_owned();
                f.zone_change(
                    firewalld::change_interface(running, zone, &iface),
                    |zs| {
                        zs.iter()
                            .map(|z| {
                                let mut z = z.clone();
                                z.interfaces.retain(|i| i != &iface);
                                if z.name == *zone {
                                    z.interfaces.push(iface.clone());
                                }
                                z
                            })
                            .collect()
                    },
                    false,
                )
            }
            FirewalldChange::RemoveInterface { zone, iface } => {
                zone_known(zone)?;
                check(firewalld::check_interface(iface))?;
                let iface = iface.trim().to_owned();
                f.zone_change(
                    firewalld::remove_interface(running, zone, &iface),
                    |zs| Fwd::applied(zs, zone, |z| z.interfaces.retain(|i| i != &iface)),
                    true,
                )
            }
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use change::*;
    use firewalld::*;
    use ufw::*;

    #[test]
    fn probe_parses_os_ufw_firewalld_ssh_and_fallback_port() {
        let p = parse_probe(
            "SrvBoxFw.Os\tLinux\n\
             SrvBoxFw.Ufw\tyes\n\
             SrvBoxFw.Firewalld\tactive\n\
             SrvBoxFw.Uid\t0\n\
             SrvBoxFw.Ssh\t10.0.0.5 54321 10.0.0.1 2222\n\
             SrvBoxFw.Iface\teth0\n",
        );
        assert!(p.is_linux());
        assert_eq!(p.ufw, Some(true));
        assert_eq!(p.firewalld, Some(true));
        assert_eq!(p.preferred(), Some(FirewallKind::Firewalld));
        assert!(p.root);
        let ssh = p.ssh.unwrap();
        assert_eq!(ssh.port, 2222);
        assert_eq!(ssh.client.as_deref(), Some("10.0.0.5"));
        assert_eq!(ssh.iface.as_deref(), Some("eth0"));

        let fallback = parse_probe("SrvBoxFw.Os\tLinux\nSrvBoxFw.SshPort\t2200\n");
        assert_eq!(fallback.accesses()[0].port, 2200);
    }

    #[test]
    fn ufw_parse_and_lockout_plan() {
        let raw = "\
SrvBoxUfw.Version\tufw 0.36.2
SrvBoxUfw.Status\tStatus: active
SrvBoxUfw.Defaults
IPV6=yes
DEFAULT_INPUT_POLICY=\"DROP\"
DEFAULT_OUTPUT_POLICY=\"ACCEPT\"
DEFAULT_FORWARD_POLICY=\"DROP\"
SrvBoxUfw.Conf
LOGLEVEL=low
SrvBoxUfw.V4
### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in comment=535348
### tuple ### allow tcp 443 0.0.0.0/0 any 0.0.0.0/0 in
SrvBoxUfw.V6
### tuple ### allow tcp 22 ::/0 any ::/0 in comment=535348
SrvBoxUfw.Apps
Profile: OpenSSH
Ports:
 22/tcp
";
        let snap = ufw::parse(raw).expect("parse ufw");
        assert_eq!(snap.active, Some(true));
        assert_eq!(snap.version.as_deref(), Some("0.36.2"));
        assert_eq!(snap.rules.len(), 2);
        assert_eq!(snap.rules[0].ip_version, UfwIpVersion::Both);
        assert_eq!(snap.rules[0].comment.as_deref(), Some("SSH"));
        assert_eq!(snap.apps.len(), 1);

        let ssh = FirewallAccess {
            via: FirewallAccessVia::Ssh,
            port: 22,
            client: Some("10.0.0.5".into()),
            server: Some("10.0.0.1".into()),
            iface: None,
        };
        assert_eq!(snap.reach(&ssh, None, None, None), FirewallReach::Open);

        // Deleting SSH rule must warn and generate a keep-open rescue command!
        let plan = ufw_plan(
            &snap,
            &UfwChange::DeleteRule {
                tuples: snap.rules[0].tuples.clone(),
            },
            &[ssh.clone()],
        )
        .expect("plan delete");
        assert!(plan.confirm);
        assert!(plan.countdown);
        assert!(plan.keep_open_default);
        assert_eq!(
            plan.keep_open,
            vec!["ufw prepend allow in proto tcp from any to any port 22"]
        );

        // Prepending an IPv4 deny vs IPv6 deny with keep-open enabled resolves live rescue positions
        // in the target family (falling back to append when the rescue is the last rule).
        let mut deny_v4 = UfwRuleDraft::new(UfwAction::Deny, UfwDirection::Incoming);
        deny_v4.protocol = Some("tcp".into());
        deny_v4.port = "22".into();
        deny_v4.prepend = true;
        let p_v4 = ufw_plan(&snap, &UfwChange::AddRule { draft: deny_v4 }, &[ssh]).expect("v4");
        let v4_cmds = p_v4.script_commands(true);
        assert_eq!(
            v4_cmds[0],
            "ufw prepend allow in proto tcp from any to any port 22"
        );
        assert!(v4_cmds.last().unwrap().contains("pos=$((r + 1)); ufw insert \"$pos\" deny in proto tcp"));
        assert!(v4_cmds.last().unwrap().contains("else ufw deny in proto tcp"));

        let ssh_v6 = FirewallAccess {
            via: FirewallAccessVia::Ssh,
            port: 22,
            client: Some("2001:db8::5".into()),
            server: Some("2001:db8::1".into()),
            iface: None,
        };
        let mut deny_v6 = UfwRuleDraft::new(UfwAction::Deny, UfwDirection::Incoming);
        deny_v6.protocol = Some("tcp".into());
        deny_v6.port = "22".into();
        deny_v6.from = "2001:db8::/32".into();
        deny_v6.prepend = true;
        let p_v6 = ufw_plan(&snap, &UfwChange::AddRule { draft: deny_v6 }, &[ssh_v6]).expect("v6");
        let v6_cmds = p_v6.script_commands(true);
        assert_eq!(
            v6_cmds[0],
            "ufw prepend allow in proto tcp from any to any port 22"
        );
        assert!(v6_cmds.iter().any(|c| c.contains("/etc/ufw/user6.rules")));
        assert!(v6_cmds.last().unwrap().contains("pos=$((v4 + r + 1)); ufw insert \"$pos\" deny in proto tcp"));
    }

    #[test]
    fn ufw_draft_validation_without_regex() {
        let mut d = UfwRuleDraft::new(UfwAction::Allow, UfwDirection::Incoming);
        assert_eq!(validate_draft(&d), Some(UfwDraftIssue::NothingMatched));

        d.port = "6000:6010".into();
        assert_eq!(validate_draft(&d), Some(UfwDraftIssue::PortsNeedProtocol));

        d.protocol = Some("tcp".into());
        assert_eq!(validate_draft(&d), None);
        assert_eq!(
            add_command(&d).unwrap(),
            "ufw allow in proto tcp from any to any port 6000:6010"
        );

        d.port = "70000".into();
        assert_eq!(validate_draft(&d), Some(UfwDraftIssue::InvalidPort));
    }

    #[test]
    fn firewalld_parse_rich_rule_and_lockout_plan() {
        let raw = "\
SrvBoxFwd.Running
SrvBoxFwd.Version\t2.1.2
SrvBoxFwd.Default\tpublic
SrvBoxFwd.Panic\tno
SrvBoxFwd.Runtime
public (default, active)
  target: default
  interfaces: eth0
  sources:
  services: ssh dhcpv6-client
  ports: 8080/tcp
  protocols:
  forward: yes
  masquerade: no
  forward-ports:
  source-ports:
  icmp-blocks:
  rich rules:
\trule family=\"ipv4\" source address=\"10.0.0.0/8\" port port=\"9090\" protocol=\"tcp\" accept
SrvBoxFwd.Permanent
public (default)
  target: default
  interfaces: eth0
  sources:
  services: ssh dhcpv6-client
  ports: 8080/tcp
  protocols:
  masquerade: no
  rich rules:
\trule family=\"ipv4\" source address=\"10.0.0.0/8\" port port=\"9090\" protocol=\"tcp\" accept
SrvBoxFwd.Policies
allow-host-ipv6 (active)
  priority: -15000
  target: CONTINUE
  ingress-zones: ANY
  egress-zones: HOST
  rich rules:
\trule family=\"ipv6\" icmp-type name=\"neighbour-advertisement\" accept
SrvBoxFwd.Services
/usr/lib/firewalld/services/ssh.xml:<port protocol=\"tcp\" port=\"22\"/>
/usr/lib/firewalld/services/dhcpv6-client.xml:<port protocol=\"udp\" port=\"546\"/>
SrvBoxFwd.ServiceNames
ssh.xml
http.xml
";
        let snap = firewalld::parse(raw).expect("parse firewalld");
        assert!(snap.running);
        assert!(!snap.drifted());
        assert_eq!(snap.default_zone.as_deref(), Some("public"));
        assert_eq!(snap.zones().len(), 1);
        assert_eq!(snap.zones()[0].rich_rules.len(), 1);
        assert_eq!(
            snap.zones()[0].rich_rules[0].source.as_deref(),
            Some("10.0.0.0/8")
        );
        assert_eq!(snap.zones()[0].rich_rules[0].port.as_deref(), Some("9090"));

        let ssh = FirewallAccess {
            via: FirewallAccessVia::Ssh,
            port: 22,
            client: Some("192.168.1.5".into()),
            server: Some("192.168.1.10".into()),
            iface: Some("eth0".into()),
        };
        assert_eq!(
            snap.reach(&ssh, None, None, None, None),
            FirewallReach::Open
        );

        // Removing `ssh` service from `public` must trigger lockout warning & keep-open rule!
        let plan = firewalld_plan(
            &snap,
            &FirewalldChange::Remove {
                zone: "public".into(),
                item: FirewalldItem::Service,
                value: "ssh".into(),
            },
            &[ssh],
        )
        .expect("plan remove ssh");
        assert!(plan.confirm);
        assert!(plan.countdown);
        assert!(plan.keep_open_default);
        assert!(plan.keep_open.iter().any(|c| c.contains("priority=\"-32768\"")));
    }

    #[test]
    fn firewalld_validators_without_regex() {
        assert_eq!(
            parse_port("8080/tcp"),
            Some(FirewalldPort {
                port: "8080".into(),
                protocol: "tcp".into()
            })
        );
        assert_eq!(
            parse_port("6000-6010/udp"),
            Some(FirewalldPort {
                port: "6000-6010".into(),
                protocol: "udp".into()
            })
        );
        assert_eq!(parse_port("6010-6000/tcp"), None);
        assert_eq!(check_source("10.0.0.0/24"), None);
        assert_eq!(check_source("aa:bb:cc:dd:ee:ff"), None);
        assert_eq!(check_source("ipset:trusted"), None);
        assert_eq!(check_source("not-a-source"), Some(FirewalldInputIssue::InvalidSource));
        assert_eq!(check_forward_port("port=80:proto=tcp:toport=8080"), None);
        assert_eq!(
            check_forward_port("port=80:proto=tcp:toaddr=10.0.0.2"),
            None
        );
        assert_eq!(
            check_forward_port("port=80:proto=tcp:toaddr=fd00::1"),
            None
        );
        assert_eq!(
            check_forward_port("port=80:proto=tcp:toport=8080:toaddr=2001:db8::1"),
            None
        );
        assert_eq!(
            check_forward_port("port=80:proto=tcp"),
            Some(FirewalldInputIssue::InvalidForwardPort)
        );
        assert_eq!(
            check_forward_port("port=80:proto=tcp:toaddr=not-an-ip"),
            Some(FirewalldInputIssue::InvalidForwardPort)
        );

        let svcs = parse_services(&[
            r#"/usr/lib/firewalld/services/custom.xml:<port source-port="1024" protocol="tcp" port="8443"/>"#,
        ]);
        assert_eq!(
            svcs.get("custom"),
            Some(&vec![FirewalldPort {
                port: "8443".into(),
                protocol: "tcp".into()
            }])
        );
    }
}
