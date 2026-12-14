//! Self-contained iPerf3/iPerf host & port validation, probe parser, and safe
//! shell command builders for `lk.iperf`.
//!
//! Zero host crate dependencies and zero `regex` dependency.

use std::net::IpAddr;

use serde::{Deserialize, Serialize};

pub fn shell_quote_unix(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('\'');
    for ch in s.chars() {
        if ch == '\'' {
            out.push_str("'\\''");
        } else {
            out.push(ch);
        }
    }
    out.push('\'');
    out
}

pub const PROBE_COMMAND: &str = r#"if command -v iperf3 >/dev/null 2>&1; then
  echo '### bin'
  echo 'iperf3'
  echo '### version'
  iperf3 --version 2>&1 | head -n 1
elif command -v iperf >/dev/null 2>&1; then
  echo '### bin'
  echo 'iperf'
  echo '### version'
  iperf --version 2>&1 | head -n 1
else
  echo '### bin'
  echo 'none'
fi
true"#;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct IperfProbe {
    pub binary: Option<String>,
    pub version: Option<String>,
}

pub fn parse_probe(stdout: &str) -> IperfProbe {
    let mut bin = None;
    let mut version = None;
    let mut section = "";
    for raw in stdout.lines() {
        let line = raw.trim();
        if let Some(s) = line.strip_prefix("### ") {
            section = s.trim();
            continue;
        }
        if line.is_empty() {
            continue;
        }
        match section {
            "bin" if line != "none" => bin = Some(line.to_string()),
            "version" if version.is_none() => version = Some(line.to_string()),
            _ => {}
        }
    }
    IperfProbe {
        binary: bin,
        version,
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum IperfError {
    EmptyHost,
    InvalidHost,
    InvalidPort,
    InvalidProtocol,
    InvalidDuration,
    InvalidStreams,
    InvalidBitrate,
}

impl IperfError {
    pub fn message(self) -> &'static str {
        match self {
            Self::EmptyHost => "Target host is required",
            Self::InvalidHost => "Invalid hostname or IP address",
            Self::InvalidPort => "Port must be between 1 and 65535",
            Self::InvalidProtocol => "Protocol must be tcp or udp",
            Self::InvalidDuration => "Duration must be between 1 and 300 seconds",
            Self::InvalidStreams => "Parallel streams must be between 1 and 64",
            Self::InvalidBitrate => "Invalid bitrate (e.g. 100M, 1G, 500K, or 0 for unlimited)",
        }
    }
}

/// Validates and normalizes an IPv4/IPv6 literal (with optional `[...]`) or DNS hostname.
pub fn normalize_host(raw: &str) -> Result<String, IperfError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Err(IperfError::EmptyHost);
    }
    if trimmed.len() > 253 {
        return Err(IperfError::InvalidHost);
    }
    let unbracketed = if let Some(inner) = trimmed.strip_prefix('[').and_then(|s| s.strip_suffix(']')) {
        inner
    } else {
        trimmed
    };
    if let Ok(ip) = unbracketed.parse::<IpAddr>() {
        return Ok(ip.to_string());
    }
    if unbracketed.bytes().all(|b| b.is_ascii_digit() || b == b'.') {
        return Err(IperfError::InvalidHost);
    }
    let host = unbracketed.strip_suffix('.').unwrap_or(unbracketed);
    if host.is_empty() || host.len() > 253 {
        return Err(IperfError::InvalidHost);
    }
    for label in host.split('.') {
        if label.is_empty() || label.len() > 63 {
            return Err(IperfError::InvalidHost);
        }
        let bytes = label.as_bytes();
        if bytes[0] == b'-' || bytes[bytes.len() - 1] == b'-' {
            return Err(IperfError::InvalidHost);
        }
        if !bytes.iter().all(|b| b.is_ascii_alphanumeric() || *b == b'-') {
            return Err(IperfError::InvalidHost);
        }
    }
    Ok(unbracketed.to_string())
}

pub fn parse_port(raw: &str) -> Result<u32, IperfError> {
    let trimmed = raw.trim();
    if trimmed.is_empty()
        || trimmed.len() > 5
        || !trimmed.bytes().all(|b| b.is_ascii_digit())
    {
        return Err(IperfError::InvalidPort);
    }
    let port: u32 = trimmed.parse().map_err(|_| IperfError::InvalidPort)?;
    if (1..=65535).contains(&port) {
        Ok(port)
    } else {
        Err(IperfError::InvalidPort)
    }
}

pub fn validate_bitrate(raw: &str) -> Result<Option<String>, IperfError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok(None);
    }
    if trimmed.len() > 16 {
        return Err(IperfError::InvalidBitrate);
    }
    let (num, suffix) = match trimmed.as_bytes().last() {
        Some(b'k' | b'K' | b'm' | b'M' | b'g' | b'G') => (&trimmed[..trimmed.len() - 1], &trimmed[trimmed.len() - 1..]),
        _ => (trimmed, ""),
    };
    if num.is_empty() || !num.bytes().all(|b| b.is_ascii_digit()) {
        return Err(IperfError::InvalidBitrate);
    }
    Ok(Some(format!("{num}{suffix}")))
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ClientArgs {
    pub host: String,
    pub port: u32,
    pub protocol: String,
    pub duration: u32,
    pub streams: u32,
    pub reverse: bool,
    pub bitrate: Option<String>,
}

pub fn validate_client(
    host: &str,
    port: u32,
    protocol: &str,
    duration: u32,
    streams: u32,
    reverse: bool,
    bitrate: &str,
) -> Result<ClientArgs, IperfError> {
    let host = normalize_host(host)?;
    if !(1..=65535).contains(&port) {
        return Err(IperfError::InvalidPort);
    }
    let proto = protocol.trim().to_ascii_lowercase();
    if proto != "tcp" && proto != "udp" {
        return Err(IperfError::InvalidProtocol);
    }
    if !(1..=300).contains(&duration) {
        return Err(IperfError::InvalidDuration);
    }
    if !(1..=64).contains(&streams) {
        return Err(IperfError::InvalidStreams);
    }
    let bitrate = validate_bitrate(bitrate)?;
    Ok(ClientArgs {
        host,
        port,
        protocol: proto,
        duration,
        streams,
        reverse,
        bitrate,
    })
}

pub fn client_command(args: &ClientArgs) -> String {
    let h = shell_quote_unix(&args.host);
    let mut flags = format!("-c {h} -p {} -t {} -P {}", args.port, args.duration, args.streams);
    if args.protocol == "udp" {
        flags.push_str(" -u");
    }
    if args.reverse {
        flags.push_str(" -R");
    }
    if let Some(ref b) = args.bitrate {
        flags.push_str(&format!(" -b {}", shell_quote_unix(b)));
    }
    let mut v2_flags = format!("-c {h} -p {} -t {} -P {}", args.port, args.duration, args.streams);
    if args.protocol == "udp" {
        v2_flags.push_str(" -u");
    }
    if let Some(ref b) = args.bitrate {
        v2_flags.push_str(&format!(" -b {}", shell_quote_unix(b)));
    }
    let v2_branch = if args.reverse {
        "echo 'reverse mode (-R) requires iperf3, only iperf v2 is installed' >&2; exit 2".to_string()
    } else {
        format!("exec iperf {v2_flags}")
    };
    format!(
        "if command -v iperf3 >/dev/null 2>&1; then exec iperf3 --forceflush {flags}; \
         elif command -v iperf >/dev/null 2>&1; then {v2_branch}; \
         else echo 'iperf3 is not installed on this host' >&2; exit 127; fi"
    )
}

pub fn server_command(port: u32, bind_addr: &str, one_off: bool) -> Result<String, IperfError> {
    if !(1..=65535).contains(&port) {
        return Err(IperfError::InvalidPort);
    }
    let bind = if bind_addr.trim().is_empty() {
        String::new()
    } else {
        let norm = normalize_host(bind_addr)?;
        format!(" -B {}", shell_quote_unix(&norm))
    };
    let one = if one_off { " -1" } else { "" };
    Ok(format!(
        "if command -v iperf3 >/dev/null 2>&1; then exec iperf3 -s --forceflush -p {port}{bind}{one}; \
         elif command -v iperf >/dev/null 2>&1; then exec iperf -s -p {port}{bind}; \
         else echo 'iperf3 is not installed on this host' >&2; exit 127; fi"
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn host_port_and_bitrate_validation_blocks_injection() {
        assert_eq!(normalize_host("  192.168.1.10 "), Ok("192.168.1.10".into()));
        assert_eq!(normalize_host("[2001:db8::1]"), Ok("2001:db8::1".into()));
        assert_eq!(normalize_host("speed.example.com"), Ok("speed.example.com".into()));
        assert_eq!(normalize_host(""), Err(IperfError::EmptyHost));
        assert_eq!(normalize_host("1.2.3.999"), Err(IperfError::InvalidHost));
        assert_eq!(normalize_host("a; rm -rf /"), Err(IperfError::InvalidHost));
        assert_eq!(normalize_host("-bad.host"), Err(IperfError::InvalidHost));

        assert_eq!(parse_port("5201"), Ok(5201));
        assert_eq!(parse_port("0"), Err(IperfError::InvalidPort));
        assert_eq!(parse_port("70000"), Err(IperfError::InvalidPort));
        assert_eq!(parse_port("5201;id"), Err(IperfError::InvalidPort));

        assert_eq!(validate_bitrate(""), Ok(None));
        assert_eq!(validate_bitrate("100M"), Ok(Some("100M".into())));
        assert_eq!(validate_bitrate("0"), Ok(Some("0".into())));
        assert_eq!(validate_bitrate("100M;id"), Err(IperfError::InvalidBitrate));
    }

    #[test]
    fn command_generation_includes_all_flags() {
        let args = validate_client("10.0.0.5", 5201, "udp", 15, 4, true, "500M").unwrap();
        let cmd = client_command(&args);
        assert!(cmd.contains("iperf3 --forceflush -c '10.0.0.5' -p 5201 -t 15 -P 4 -u -R -b '500M'"), "{cmd}");

        let srv = server_command(5202, "[::1]", true).unwrap();
        assert!(srv.contains("iperf3 -s --forceflush -p 5202 -B '::1' -1"), "{srv}");
    }

    #[test]
    fn probe_parses_iperf3_and_missing() {
        let p = parse_probe("### bin\niper f3\n### version\niperf 3.16\n");
        assert!(p.binary.is_some());
        assert_eq!(p.version.as_deref(), Some("iperf 3.16"));
        let none = parse_probe("### bin\nnone\n");
        assert!(none.binary.is_none());
    }
}
