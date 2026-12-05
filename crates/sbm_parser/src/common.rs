//! Cross-platform lightweight text parsing (Dart reference: server_status_update_req.dart)

use std::collections::{BTreeMap, HashMap};
use crate::types::TopProcess;

/// Marker separating OS release text from trailing `uname -rm` output.
pub const UNAME_MARKER: &str = "__SBM_UNAME__";
/// Marker separating CPU stats from trailing top-process `ps` output.
pub const PROCS_MARKER: &str = "__SBM_PROCS__";
/// Marker separating `/proc/net/snmp` from trailing `ss` TCP state counts.
pub const TCP_STATES_MARKER: &str = "__SBM_TCP_STATES__";
/// Marker separating CPU brand output from trailing frequency output.
pub const FREQ_MARKER: &str = "__SBM_FREQ__";
/// Marker separating `/proc/net/dev` from trailing `/sys/class/net/*/speed` lines.
pub const LINK_SPEED_MARKER: &str = "__SBM_LINK_SPEED__";

/// `uptime` output (Dart `_parseUpTime`):
/// "up 61 days, 18:16, 1 user, ..." → "61 days, 18:16";"up 34 min, ..." → "34 min"
pub fn parse_uptime(raw: &str) -> Option<String> {
    let mut parts = raw.splitn(2, "up ");
    let (_, uptime_part) = (parts.next()?, parts.next()?);
    // Dart split semantics: exactly one "up " required
    if uptime_part.contains("up ") {
        return None;
    }
    let segments: Vec<&str> = uptime_part.split(", ").collect();
    let first = segments.first()?.trim();

    if first.contains("day") {
        if let Some(time_part) = segments.get(1).map(|s| s.trim())
            && is_uptime_remainder(time_part)
        {
            return Some(format!("{}, {}", first, time_part));
        }
        return Some(first.to_string());
    }
    Some(first.to_string())
}

/// [text] with every line ending a `\n`: Windows' `\r\n` and a lone `\r`
/// alike, before it is split into lines.
pub fn normalize_newlines(text: &str) -> String {
    text.replace("\r\n", "\n").replace('\r', "\n")
}

/// Splits `### <name>` delimited script output into a map of section name to
/// non-empty body lines.
pub(crate) fn parse_sections(out: &str) -> HashMap<&str, String> {
    let mut map: HashMap<&str, String> = HashMap::new();
    let mut current = "";
    for line in out.lines() {
        if let Some(name) = line.strip_prefix("### ") {
            current = name.trim();
            map.entry(current).or_default();
        } else if !line.trim().is_empty() {
            let s = map.entry(current).or_default();
            s.push_str(line);
            s.push('\n');
        }
    }
    map
}

/// The seconds a [`parse_uptime`] string (or the monitor agent's
/// `format_uptime`, the same shape) says the machine has been up: an
/// optional day count, then `H:MM` or one unit (`min[s]`, `hr[s]`,
/// `sec[s]`). `None` for anything else: a sort puts an unknown last rather
/// than guessing a number for it.
pub fn uptime_seconds(formatted: &str) -> Option<u64> {
    const DAY: u64 = 86_400;
    let rest = formatted.trim();
    let (days, rest) = match rest.split_once(' ') {
        Some((n, after)) if n.bytes().all(|b| b.is_ascii_digit()) && !n.is_empty() => {
            let after = after.trim_start();
            match after.strip_prefix("days").or_else(|| after.strip_prefix("day")) {
                Some("") => return n.parse::<u64>().ok().map(|d| d * DAY),
                // A day count followed by anything but `, <time>` is not read.
                Some(tail) => (n.parse::<u64>().ok()?, tail.strip_prefix(',')?.trim_start()),
                None => (0, rest),
            }
        }
        _ => (0, rest),
    };
    let digits = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit());
    if let Some((h, m)) = rest.split_once(':') {
        if !(digits(h) && digits(m) && m.len() == 2) {
            return None;
        }
        return Some(days * DAY + h.parse::<u64>().ok()? * 3600 + m.parse::<u64>().ok()? * 60);
    }
    let split = rest.find(|c: char| !c.is_ascii_digit())?;
    let (count, unit) = rest.split_at(split);
    let per = match unit.trim_start() {
        "hr" | "hrs" => 3600,
        "min" | "mins" => 60,
        "sec" | "secs" => 1,
        _ => return None,
    };
    if !digits(count) {
        return None;
    }
    Some(days * DAY + count.parse::<u64>().ok()? * per)
}

/// What `uptime(1)` prints after the day count: `H:MM`, or a single unit when
/// the other is zero — `10 min` (procps, busybox), `3 hrs` / `14 mins` /
/// `30 secs` (BSD and macOS `w.c`). Dropping the unit form lost the hours and
/// minutes of any machine whose uptime had a zero in one of them.
fn is_uptime_remainder(part: &str) -> bool {
    if part.contains(':') {
        return !part.contains("user") && !part.contains("load");
    }
    let Some((count, unit)) = part.split_once(' ') else {
        return false;
    };
    !count.is_empty()
        && count.bytes().all(|b| b.is_ascii_digit())
        && matches!(unit, "min" | "mins" | "hr" | "hrs" | "sec" | "secs")
}

/// One `KEY=value` line's value out of an os-release block, unquoted.
///
/// Key-based rather than "the only `=` in the input", which is what this used
/// to be: the `sys` command now prints `ID`, `ID_LIKE` and `PRETTY_NAME`
/// together, and a system whose `/etc/os-release` is a symlink to
/// `/usr/lib/os-release` prints each of them twice. The first wins, which is
/// also the precedence os-release itself specifies — `/etc` before `/usr/lib`.
///
/// The `=` is checked separately from the key so that `ID_LIKE=debian` is not
/// read as `ID` with the value `_LIKE=debian`.
fn before_marker<'a>(raw: &'a str, marker: &str) -> &'a str {
    raw.split_once(marker).map_or(raw, |(head, _)| head)
}

fn os_release_value(raw: &str, key: &str) -> Option<String> {
    before_marker(raw, UNAME_MARKER)
        .lines()
        .map(str::trim)
        .find_map(|line| line.strip_prefix(key)?.strip_prefix('='))
        .map(unquote)
}

/// os-release quotes a value only when it has to, and either quote character
/// is allowed. Anything else in the line is part of the value.
///
/// A double-quoted value is shell-quoted, which os-release says in so many
/// words, so `PRETTY_NAME="Foo \"Bar\" Linux"` carries backslashes that are
/// not part of the name. They used to reach the status card as written. A
/// single-quoted value has no escapes in shell and gets none here.
fn unquote(value: &str) -> String {
    let value = value.trim();
    if let Some(inner) = value.strip_prefix('"').and_then(|v| v.strip_suffix('"')) {
        return unescape_double_quoted(inner);
    }
    if let Some(inner) = value.strip_prefix('\'').and_then(|v| v.strip_suffix('\'')) {
        return inner.to_string();
    }
    value.to_string()
}

/// The four characters a backslash escapes inside shell double quotes.
///
/// Every other `\x` keeps its backslash, which is what the shell does too — so
/// a Windows path in a value is left alone rather than quietly mangled.
fn unescape_double_quoted(value: &str) -> String {
    if !value.contains('\\') {
        return value.to_string();
    }
    let mut out = String::with_capacity(value.len());
    let mut chars = value.chars();
    while let Some(c) = chars.next() {
        if c != '\\' {
            out.push(c);
            continue;
        }
        match chars.next() {
            Some(next @ ('"' | '\\' | '$' | '`')) => out.push(next),
            // A trailing backslash is not an escape of anything.
            Some(next) => {
                out.push('\\');
                out.push(next);
            }
            None => out.push('\\'),
        }
    }
    out
}

/// `PRETTY_NAME` — the line written for a person to read (Dart `_parseSysVer`).
///
/// This is what the status page's "system" card shows, so it stays prose and
/// keeps its capitalisation. [`parse_os_id`] is the half meant for matching.
pub fn parse_sys_version(raw: &str) -> Option<String> {
    os_release_value(raw, "PRETTY_NAME").filter(|v| !v.is_empty())
}

/// `ID` — os-release's machine-readable identifier for the distribution.
///
/// Lower-cased because the spec restricts it to lower-case already and a
/// caller matching against it should not have to trust that. Absent on a
/// remote with no `/etc/os-release` at all, where [`parse_sys_version`] is the
/// only thing to go on.
pub fn parse_os_id(raw: &str) -> Option<String> {
    os_release_value(raw, "ID")
        .map(|v| v.to_ascii_lowercase())
        .filter(|v| !v.is_empty())
}

/// `ID_LIKE` — the distributions this one is derived from, closest first.
///
/// Space-separated in the file. Useful as a last resort: a derivative nothing
/// here knows by name still says which base it is built on, and the base's
/// mark is a better answer than none.
pub fn parse_os_id_like(raw: &str) -> Vec<String> {
    os_release_value(raw, "ID_LIKE")
        .map(|v| v.to_ascii_lowercase().split_whitespace().map(str::to_string).collect())
        .unwrap_or_default()
}

/// hostname output (Dart `_parseHostName`): non-empty after trim
pub fn parse_hostname(raw: &str) -> Option<String> {
    let trimmed = before_marker(raw, UNAME_MARKER).trim();
    if trimmed.is_empty() {
        None
    } else {
        Some(trimmed.to_string())
    }
}

/// Trailing `uname -rm` line after [`UNAME_MARKER`]: `(kernel_release, machine_arch)`.
pub fn parse_kernel_arch(raw: &str) -> (Option<String>, Option<String>) {
    let Some((_, tail)) = raw.split_once(UNAME_MARKER) else {
        return (None, None);
    };
    let Some(line) = tail.lines().map(str::trim).find(|l| !l.is_empty()) else {
        return (None, None);
    };
    let mut parts = line.split_whitespace();
    let kernel = parts.next().map(str::to_string).filter(|s| !s.is_empty());
    let arch = parts.next().map(str::to_string).filter(|s| !s.is_empty());
    (kernel, arch)
}

/// 1m / 5m / 15m load averages from `uptime` (`load average: 1.23, 0.45, 0.67`
/// on Linux, `load averages: 1.23 0.45 0.67` on BSD/macOS) or `/proc/loadavg`.
pub fn parse_load_avg(raw: &str) -> Option<[f64; 3]> {
    let segment = if let Some((_, tail)) = raw.split_once("load average:") {
        tail
    } else if let Some((_, tail)) = raw.split_once("load averages:") {
        tail
    } else {
        raw
    };
    let nums: Vec<f64> = segment
        .split(|c: char| c.is_whitespace() || c == ',')
        .filter(|t| !t.is_empty())
        .take(3)
        .filter_map(|t| t.parse::<f64>().ok().filter(|v| v.is_finite() && *v >= 0.0))
        .collect();
    if nums.len() == 3 {
        Some([nums[0], nums[1], nums[2]])
    } else {
        None
    }
}

/// Top processes after [`PROCS_MARKER`], formatted as `PID PCPU PMEM COMMAND...`.
pub fn parse_top_procs(raw: &str) -> Vec<TopProcess> {
    let body = raw.split_once(PROCS_MARKER).map_or("", |(_, tail)| tail);
    parse_top_procs_lines(body)
}

/// Parses `PID PCPU PMEM COMMAND...` lines directly (used by both script and
/// native samplers). Drops the probe's own `ps` invocation and keeps up to 5
/// entries.
pub fn parse_top_procs_lines(raw: &str) -> Vec<TopProcess> {
    let mut out = Vec::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let mut tokens = trimmed.split_whitespace();
        let Some(pid_s) = tokens.next() else { continue };
        let Ok(pid) = pid_s.parse::<u32>() else { continue };
        let Some(cpu_s) = tokens.next() else { continue };
        let Some(mem_s) = tokens.next() else { continue };
        let (Ok(cpu), Ok(mem)) = (cpu_s.parse::<f64>(), mem_s.parse::<f64>()) else {
            continue;
        };
        if !cpu.is_finite() || !mem.is_finite() {
            continue;
        }
        // Locate command start right after the 3rd whitespace-separated token.
        let cmd = nth_tail(trimmed, 3).trim();
        if cmd.is_empty() || is_self_probe_cmd(cmd) {
            continue;
        }
        out.push(TopProcess {
            pid,
            command: cmd.to_string(),
            cpu_percent: cpu.max(0.0),
            mem_percent: mem.max(0.0),
        });
        if out.len() >= 5 {
            break;
        }
    }
    out
}

fn nth_tail(s: &str, skip_tokens: usize) -> &str {
    let bytes = s.as_bytes();
    let mut i = 0;
    let mut skipped = 0;
    while i < bytes.len() && skipped < skip_tokens {
        while i < bytes.len() && bytes[i].is_ascii_whitespace() {
            i += 1;
        }
        while i < bytes.len() && !bytes[i].is_ascii_whitespace() {
            i += 1;
        }
        skipped += 1;
    }
    &s[i..]
}

fn is_self_probe_cmd(cmd: &str) -> bool {
    cmd == "ps" || cmd.starts_with("ps -") || cmd.starts_with("/bin/ps ") || cmd.starts_with("/usr/bin/ps ")
}

/// Interface → primary IP/CIDR pairs parsed from `ip -o addr show` or
/// `ifconfig` output (the same `IP` segment already collected).
pub fn parse_iface_addrs(raw: &str) -> Vec<(String, String)> {
    let mut map: BTreeMap<String, String> = BTreeMap::new();
    // 1. Linux `ip -o addr show`: `2: ens3f0np0    inet 10.24.0.12/24 ...`
    for line in raw.lines() {
        let fields: Vec<&str> = line.split_whitespace().collect();
        if fields.len() >= 4
            && fields[0].ends_with(':')
            && fields[0].trim_end_matches(':').bytes().all(|b| b.is_ascii_digit())
            && (fields[2] == "inet" || fields[2] == "inet6")
        {
            let iface = fields[1].split('@').next().unwrap_or(fields[1]);
            let cidr = fields[3];
            let ip_part = cidr.split('/').next().unwrap_or(cidr).split('%').next().unwrap_or("");
            if ip_part.parse::<std::net::IpAddr>().is_ok() {
                // Keep the first (primary) IPv4 address per interface; fall back
                // to the first IPv6 address when no IPv4 is assigned.
                let is_v4 = fields[2] == "inet";
                let replace = match map.get(iface) {
                    None => true,
                    Some(prev) => is_v4 && !prev.contains('.'),
                };
                if replace {
                    map.insert(iface.to_string(), cidr.to_string());
                }
            }
        }
    }
    if !map.is_empty() {
        return map.into_iter().collect();
    }
    // 2. BSD/macOS `ifconfig`: interface headers start at column 0 (`en0: flags=...`)
    let mut current: Option<String> = None;
    for line in raw.lines() {
        if !line.starts_with(char::is_whitespace) {
            if let Some((name, _)) = line.split_once(':') {
                let name = name.trim();
                if !name.is_empty() && !name.contains(' ') {
                    current = Some(name.to_string());
                }
            }
            continue;
        }
        let Some(ref iface) = current else { continue };
        let fields: Vec<&str> = line.split_whitespace().collect();
        if fields.len() >= 2 && (fields[0] == "inet" || fields[0] == "inet6") {
            let addr = fields[1].split('%').next().unwrap_or(fields[1]);
            if addr.parse::<std::net::IpAddr>().is_ok() && !addr.starts_with("fe80:") {
                let is_v4 = fields[0] == "inet";
                let replace = match map.get(iface) {
                    None => true,
                    Some(prev) => is_v4 && !prev.contains('.'),
                };
                if replace {
                    map.insert(iface.clone(), addr.to_string());
                }
            }
        }
    }
    map.into_iter().collect()
}

/// Interface → link speed in Mbps after [`LINK_SPEED_MARKER`].
pub fn parse_iface_speeds(raw: &str) -> Vec<(String, u64)> {
    iface_speeds_reported(raw).unwrap_or_default()
}

/// [`parse_iface_speeds`], or `None` when the segment has no speed probe at
/// all (a script predating it): no reading, as against no link with a speed.
pub fn iface_speeds_reported(raw: &str) -> Option<Vec<(String, u64)>> {
    let (_, tail) = raw.split_once(LINK_SPEED_MARKER)?;
    let mut map: BTreeMap<String, u64> = BTreeMap::new();
    for line in tail.lines() {
        let mut parts = line.split_whitespace();
        let (Some(iface), Some(speed_s)) = (parts.next(), parts.next()) else {
            continue;
        };
        if let Ok(mbps) = speed_s.parse::<u64>()
            && parts.next().is_none()
            && mbps > 0
            && mbps <= 1_000_000
        {
            map.insert(iface.to_string(), mbps);
        }
    }
    Some(map.into_iter().collect())
}

/// TCP socket state counts after [`TCP_STATES_MARKER`] (`ss -tanH` aggregated).
pub fn parse_tcp_states(raw: &str) -> Vec<(String, u64)> {
    let Some((_, tail)) = raw.split_once(TCP_STATES_MARKER) else {
        return Vec::new();
    };
    let mut counts: HashMap<String, u64> = HashMap::new();
    for line in tail.lines() {
        let mut fields = line.split_whitespace();
        let Some(state) = fields.next() else { continue };
        let Some(count_s) = fields.next() else { continue };
        let Ok(count) = count_s.parse::<u64>() else { continue };
        if count == 0 {
            continue;
        }
        let norm = normalize_tcp_state(state);
        *counts.entry(norm.to_string()).or_default() += count;
    }
    order_tcp_states(counts)
}

/// Pure procfs TCP state parser from `/proc/net/tcp` and `/proc/net/tcp6`
/// (zero subprocesses for native Linux sampling).
pub fn parse_proc_net_tcp_states(tcp: &str, tcp6: &str) -> Vec<(String, u64)> {
    let mut counts: HashMap<String, u64> = HashMap::new();
    for text in [tcp, tcp6] {
        for line in text.lines().skip(1) {
            let mut fields = line.split_whitespace();
            // Columns: sl local_address rem_address st ...
            let Some(st_hex) = fields.nth(3) else { continue };
            let name = match st_hex {
                "01" => "ESTAB",
                "02" => "SYN_SENT",
                "03" => "SYN_RECV",
                "04" => "FIN_WAIT1",
                "05" => "FIN_WAIT2",
                "06" => "TIME_WAIT",
                "07" => "CLOSE",
                "08" => "CLOSE_WAIT",
                "09" => "LAST_ACK",
                "0A" | "0a" => "LISTEN",
                "0B" | "0b" => "CLOSING",
                _ => continue,
            };
            *counts.entry(name.to_string()).or_default() += 1;
        }
    }
    order_tcp_states(counts)
}

fn normalize_tcp_state(raw: &str) -> &str {
    match raw {
        "ESTAB" | "ESTABLISHED" => "ESTAB",
        "LISTEN" => "LISTEN",
        "TIME-WAIT" | "TIME_WAIT" => "TIME_WAIT",
        "CLOSE-WAIT" | "CLOSE_WAIT" => "CLOSE_WAIT",
        "SYN-SENT" | "SYN_SENT" => "SYN_SENT",
        "SYN-RECV" | "SYN_RECV" => "SYN_RECV",
        "FIN-WAIT-1" | "FIN_WAIT1" => "FIN_WAIT1",
        "FIN-WAIT-2" | "FIN_WAIT2" => "FIN_WAIT2",
        "LAST-ACK" | "LAST_ACK" => "LAST_ACK",
        other => other,
    }
}

fn order_tcp_states(counts: HashMap<String, u64>) -> Vec<(String, u64)> {
    const ORDER: [&str; 6] = ["ESTAB", "LISTEN", "TIME_WAIT", "CLOSE_WAIT", "SYN_RECV", "SYN_SENT"];
    let mut out = Vec::new();
    for key in ORDER {
        if let Some(&v) = counts.get(key)
            && v > 0
        {
            out.push((key.to_string(), v));
        }
    }
    let mut rest: Vec<(String, u64)> = counts
        .into_iter()
        .filter(|(k, v)| *v > 0 && !ORDER.contains(&k.as_str()))
        .collect();
    rest.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    out.extend(rest);
    out
}

/// Every address a machine printed about its own interfaces.
///
/// **Tolerant on purpose.** Three commands on three platforms produce three
/// unrelated formats — `inet 1.2.3.4/24 brd ...`, `inet 1.2.3.4 netmask
/// 0xffffff00`, a bare column — and a parser per format is three things to
/// keep right for one question. This pulls out anything shaped like an address
/// and keeps whatever actually parses as one, in the order it appeared.
///
/// **Public/private is not decided here.** The caller classifies: the app has
/// one careful table of the fifteen ranges that count as private
/// (`isPrivateHost`), and a second, looser copy on this side would be a second
/// answer to a question with one right answer. So a netmask that reads as
/// `255.255.255.0` and a loopback address both survive this function and are
/// discarded a layer up.
///
/// A MAC address needs no special handling: six groups of two hex digits is
/// not an IPv6 address and `IpAddr` refuses it.
pub fn parse_ips(raw: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for token in ip_tokens(raw) {
        // A zone index is not part of the address — `fe80::1%en0`. A prefix
        // length is not either, but `/` is absent from the token charset, so
        // `1.2.3.4/24` has already arrived here as two separate tokens.
        let text = token.split('%').next().unwrap_or("");
        let Ok(addr) = text.parse::<std::net::IpAddr>() else {
            continue;
        };
        let normalised = addr.to_string();
        if !out.contains(&normalised) {
            out.push(normalised);
        }
    }
    out
}

/// Substrings of [`parse_ips`]'s input that could be an address.
///
/// Hand-rolled rather than a regex: `sbm_parser` has no regex dependency and
/// adding one for this would be the largest thing in the crate. A candidate is
/// a maximal run of characters an address can contain, which is then handed to
/// `IpAddr` — the only judge of whether it is one.
fn ip_tokens(raw: &str) -> Vec<&str> {
    let is_part = |c: char| c.is_ascii_hexdigit() || c == '.' || c == ':' || c == '%';
    let mut tokens = Vec::new();
    let mut start: Option<usize> = None;
    for (i, c) in raw.char_indices() {
        match (is_part(c), start) {
            (true, None) => start = Some(i),
            (false, Some(from)) => {
                tokens.push(&raw[from..i]);
                start = None;
            }
            _ => {}
        }
    }
    if let Some(from) = start {
        tokens.push(&raw[from..]);
    }
    tokens
}

#[cfg(test)]
mod ip_tests {
    use super::parse_ips;

    #[test]
    fn iproute2_with_prefixes() {
        let out = parse_ips(
            "2: eth0    inet 45.32.10.20/23 brd 45.32.11.255 scope global eth0",
        );
        // The prefix is not an address, and the broadcast is - discarding it
        // is the caller's job, and it answers the same place anyway.
        assert_eq!(out, vec!["45.32.10.20", "45.32.11.255"]);
    }

    #[test]
    fn ifconfig_keeps_netmasks_and_drops_macs() {
        let out = parse_ips(
            "en0: flags=8863<UP,BROADCAST> mtu 1500
             	ether ac:de:48:00:11:22
             	inet 192.168.1.42 netmask 0xffffff00 broadcast 192.168.1.255
             	inet6 fe80::1cde:48ff:fe00:1122%en0 prefixlen 64 scopeid 0x6
             	inet6 2606:4700:4700::1111 prefixlen 64
",
        );
        // A MAC is six groups of two hex digits and is not an IPv6 address, so
        // it never reaches the caller. A dotted netmask *does*, and is
        // discarded there as reserved space - see this function's docs.
        assert_eq!(
            out,
            vec![
                "192.168.1.42",
                "192.168.1.255",
                "fe80::1cde:48ff:fe00:1122",
                "2606:4700:4700::1111",
            ]
        );
    }

    #[test]
    fn powershell_one_per_line() {
        let out = parse_ips("127.0.0.1
::1
fe80::9c1f%12
10.0.0.7
45.32.10.20
");
        assert_eq!(out, vec!["127.0.0.1", "::1", "fe80::9c1f", "10.0.0.7", "45.32.10.20"]);
    }

    #[test]
    fn the_same_address_twice_is_one() {
        let out = parse_ips("inet 45.32.10.20/23 eth0
inet 45.32.10.20/23 eth0:1");
        assert_eq!(out, vec!["45.32.10.20"]);
    }

    #[test]
    fn nothing_shaped_like_an_address_is_nothing() {
        assert!(parse_ips("").is_empty());
        assert!(parse_ips("sh: ip: not found").is_empty());
        // Words made only of hex letters are candidates and must still fail.
        assert!(parse_ips("deadbeef cafe face").is_empty());
    }
}

#[cfg(test)]
mod uptime_tests {
    use super::*;

    /// Moved from the app's sort (`ServerSortOrder.uptimeSeconds`), which
    /// read the same strings in Dart.
    #[test]
    fn uptime_seconds_reads_every_shape_parse_uptime_keeps() {
        let (day, hour, minute) = (86_400, 3600, 60);
        assert_eq!(uptime_seconds("61 days, 18:16"), Some(61 * day + 18 * hour + 16 * minute));
        assert_eq!(uptime_seconds("1 day, 2:34"), Some(day + 2 * hour + 34 * minute));
        assert_eq!(uptime_seconds("5 days"), Some(5 * day));
        assert_eq!(uptime_seconds("2:34"), Some(2 * hour + 34 * minute));
        assert_eq!(uptime_seconds("34 min"), Some(34 * minute));
        // A zero hour or minute prints a unit instead of H:MM: procps and
        // busybox `min`, BSD and macOS `hr[s]`, `min[s]` and `sec[s]`.
        assert_eq!(uptime_seconds("5 days, 10 min"), Some(5 * day + 10 * minute));
        assert_eq!(uptime_seconds("2 days, 3 hrs"), Some(2 * day + 3 * hour));
        assert_eq!(uptime_seconds("1 day, 1 hr"), Some(day + hour));
        assert_eq!(uptime_seconds("3 days, 14 mins"), Some(3 * day + 14 * minute));
        assert_eq!(uptime_seconds("14 mins"), Some(14 * minute));
        assert_eq!(uptime_seconds("30 secs"), Some(30));
        assert_eq!(uptime_seconds("1 sec"), Some(1));
        // The monitor agent's `format_uptime`, which pluralises every count.
        assert_eq!(uptime_seconds("1 days, 1:00"), Some(day + hour));
        // What `parse_uptime` gives for real lines.
        assert_eq!(uptime_seconds(&parse_uptime(" 10:00:00 up 61 days, 18:16,  1 user,  load average: 0.1").unwrap()), Some(61 * day + 18 * hour + 16 * minute));
    }

    #[test]
    fn uptime_seconds_refuses_what_it_cannot_read() {
        for raw in ["invalid uptime format", "", "   ", "18:16:30", "5 days, garbled", "5 days, 3 weeks", "2:3", "days"] {
            assert_eq!(uptime_seconds(raw), None, "{raw}");
        }
    }

    #[test]
    fn extended_detail_parsers_cover_linux_and_bsd() {
        assert_eq!(
            parse_load_avg(" 13:28:54 up 42 days,  6:18,  2 users,  load average: 14.28, 12.84, 11.42"),
            Some([14.28, 12.84, 11.42])
        );
        assert_eq!(
            parse_load_avg("13:28  up 3 days,  1:12, 2 users, load averages: 2.15 1.80 1.44"),
            Some([2.15, 1.80, 1.44])
        );
        assert_eq!(
            parse_kernel_arch("PRETTY_NAME=\"Ubuntu 24.04\"\n__SBM_UNAME__\n6.8.0-51-generic x86_64\n"),
            (Some("6.8.0-51-generic".to_string()), Some("x86_64".to_string()))
        );
        let procs = parse_top_procs(
            "cpu 1 2 3 4 5 6 7\n__SBM_PROCS__\n41822 412.0 28.4 python3\n99999 0.5 0.1 ps\n902 1.2 0.2 server_box_moni\n",
        );
        assert_eq!(procs.len(), 2);
        assert_eq!(procs[0].pid, 41822);
        assert_eq!(procs[0].cpu_percent, 412.0);
        assert_eq!(procs[0].mem_percent, 28.4);
        assert_eq!(procs[0].command, "python3");
        assert_eq!(procs[1].command, "server_box_moni");

        let addrs = parse_iface_addrs(
            "2: ens3f0np0    inet 10.24.0.12/24 brd 10.24.0.255 scope global ens3f0np0\n3: tailscale0   inet 100.88.14.9/32 scope global tailscale0\n",
        );
        assert_eq!(
            addrs,
            vec![
                ("ens3f0np0".to_string(), "10.24.0.12/24".to_string()),
                ("tailscale0".to_string(), "100.88.14.9/32".to_string()),
            ]
        );

        let tcp = parse_tcp_states("Tcp: 1 2\n__SBM_TCP_STATES__\nTIME-WAIT 19\nESTAB 248\nLISTEN 22\nCLOSE-WAIT 2\n");
        assert_eq!(
            tcp,
            vec![
                ("ESTAB".to_string(), 248),
                ("LISTEN".to_string(), 22),
                ("TIME_WAIT".to_string(), 19),
                ("CLOSE_WAIT".to_string(), 2),
            ]
        );
        let proc_tcp = parse_proc_net_tcp_states(
            "  sl  local_address rem_address   st tx_queue rx_queue\n   0: 0100007F:0EBA 00000000:0000 0A 0:0\n   1: 0100007F:0EBA 0100007F:9999 01 0:0\n",
            "",
        );
        assert_eq!(
            proc_tcp,
            vec![("ESTAB".to_string(), 1), ("LISTEN".to_string(), 1)]
        );

        let speeds = parse_iface_speeds(
            "Inter-| Receive\n__SBM_LINK_SPEED__\nnic0 2500\nvmbr0 -1\nlo 0\ntap100i0 4294967295\nsh: 100 trailing error\nens3f0np0 10000\n",
        );
        assert_eq!(
            speeds,
            vec![
                ("ens3f0np0".to_string(), 10_000),
                ("nic0".to_string(), 2500),
            ]
        );
    }
}
