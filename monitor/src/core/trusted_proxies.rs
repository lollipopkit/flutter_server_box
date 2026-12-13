//! Canonical loopback checks, reverse-proxy trust list (`[server] trusted_proxies`),
//! and forwarded-scheme parsing.
//!
//! Why this exists:
//! - Dual-stack listeners (`::`) deliver local IPv4 peers as IPv4-mapped IPv6
//!   addresses (`::ffff:127.0.0.1`), for which `Ipv6Addr::is_loopback()` returns
//!   `false`. Always canonicalise before checking loopback or proxy CIDRs.
//! - Containerised or gateway reverse proxies (Docker bridge, 1Panel, NPM,
//!   Caddy, Traefik, cloudflared) connect from a non-loopback peer IP. Rather
//!   than trusting `X-Forwarded-Proto` from arbitrary peers or forcing users to
//!   disable transport checks globally with `allow_insecure`, operators may list
//!   their proxy IPs/CIDRs in `[server] trusted_proxies`.

use std::net::IpAddr;

use ntex::http::HeaderMap;

/// Whether [ip] is a loopback address, canonicalising IPv4-mapped IPv6
/// addresses (`::ffff:127.0.0.1`) so dual-stack listeners treat local IPv4
/// peers identically to `127.0.0.1`.
pub fn is_loopback_ip(ip: IpAddr) -> bool {
    ip.to_canonical().is_loopback()
}

/// One IP address or CIDR prefix in `[server] trusted_proxies`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum IpNet {
    V4 { network: u32, mask: u32 },
    V6 { network: u128, mask: u128 },
}

impl IpNet {
    fn parse(raw: &str) -> Result<Self, String> {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            return Err("empty entry".to_string());
        }

        let (addr_part, prefix_part) = match trimmed.split_once('/') {
            Some((addr, prefix)) => (addr.trim(), Some(prefix.trim())),
            None => (trimmed, None),
        };

        let bracketed = addr_part.starts_with('[') || addr_part.ends_with(']');
        let unbracketed = if bracketed {
            if !(addr_part.starts_with('[') && addr_part.ends_with(']') && addr_part.len() > 2) {
                return Err(format!("invalid bracketed IPv6 address {trimmed:?}"));
            }
            &addr_part[1..addr_part.len() - 1]
        } else {
            addr_part
        };

        let addr: IpAddr = unbracketed
            .parse()
            .map_err(|_| format!("invalid IP address {trimmed:?}"))?;
        if bracketed && !addr.is_ipv6() {
            return Err(format!("brackets are only valid around IPv6 addresses in {trimmed:?}"));
        }

        match prefix_part {
            None => Ok(match addr.to_canonical() {
                IpAddr::V4(v4) => Self::V4 { network: u32::from(v4), mask: !0u32 },
                IpAddr::V6(v6) => Self::V6 { network: u128::from(v6), mask: !0u128 },
            }),
            Some(prefix_str) => {
                if prefix_str.is_empty() || !prefix_str.bytes().all(|b| b.is_ascii_digit()) {
                    return Err(format!("invalid CIDR prefix in {trimmed:?}"));
                }
                let prefix: u8 = prefix_str
                    .parse()
                    .map_err(|_| format!("invalid CIDR prefix in {trimmed:?}"))?;
                if prefix == 0 {
                    return Err(format!(
                        "CIDR prefix in {trimmed:?} must be >= 1; refusing to trust all addresses as proxies"
                    ));
                }
                match addr {
                    IpAddr::V4(v4) => {
                        if prefix > 32 {
                            return Err(format!("IPv4 CIDR prefix must be <= 32 in {trimmed:?}"));
                        }
                        let mask = !0u32 << (32 - prefix);
                        Ok(Self::V4 { network: u32::from(v4) & mask, mask })
                    }
                    IpAddr::V6(v6) => {
                        if prefix > 128 {
                            return Err(format!("IPv6 CIDR prefix must be <= 128 in {trimmed:?}"));
                        }
                        if let Some(v4) = v6.to_ipv4_mapped() {
                            if prefix < 96 {
                                return Err(format!(
                                    "IPv4-mapped IPv6 CIDR {trimmed:?} requires prefix >= 97 (or use an IPv4 CIDR)"
                                ));
                            }
                            let v4_prefix = prefix - 96;
                            if v4_prefix == 0 {
                                return Err(format!(
                                    "CIDR {trimmed:?} matches all IPv4 addresses; refusing to trust all addresses as proxies"
                                ));
                            }
                            let mask = !0u32 << (32 - v4_prefix);
                            return Ok(Self::V4 { network: u32::from(v4) & mask, mask });
                        }
                        let mask = !0u128 << (128 - prefix);
                        Ok(Self::V6 { network: u128::from(v6) & mask, mask })
                    }
                }
            }
        }
    }

    fn contains(&self, canonical: IpAddr) -> bool {
        match (self, canonical) {
            (Self::V4 { network, mask }, IpAddr::V4(v4)) => (u32::from(v4) & *mask) == *network,
            (Self::V6 { network, mask }, IpAddr::V6(v6)) => (u128::from(v6) & *mask) == *network,
            _ => false,
        }
    }
}

/// Parsed list of reverse-proxy IPs / CIDRs from `[server] trusted_proxies`.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct TrustedProxies {
    nets: Vec<IpNet>,
}

impl TrustedProxies {
    pub fn parse(entries: &[String]) -> Result<Self, String> {
        let mut nets = Vec::with_capacity(entries.len());
        for entry in entries {
            nets.push(IpNet::parse(entry)?);
        }
        Ok(Self { nets })
    }

    /// Parses valid entries and logs a warning for any invalid ones (used only
    /// when constructing `AppState` directly in tests without `Config::validate`).
    pub fn parse_lossy(entries: &[String]) -> Self {
        let mut nets = Vec::with_capacity(entries.len());
        for entry in entries {
            match IpNet::parse(entry) {
                Ok(net) => nets.push(net),
                Err(e) => tracing::warn!("Ignoring invalid [server] trusted_proxies entry: {e}"),
            }
        }
        Self { nets }
    }

    pub fn is_empty(&self) -> bool {
        self.nets.is_empty()
    }

    pub fn contains(&self, ip: IpAddr) -> bool {
        if self.nets.is_empty() {
            return false;
        }
        let canonical = ip.to_canonical();
        self.nets.iter().any(|net| net.contains(canonical))
    }
}

/// Whether a trusted proxy indicated that the client-facing hop used HTTPS.
///
/// Spoofing defences:
/// - Both `X-Forwarded-Proto` and RFC 7239 `Forwarded` are inspected. If both
///   are present, **both** must agree on `https` so neither a proxy that only
///   sets `X-Forwarded-Proto` nor one that only sets `Forwarded` can be
///   bypassed by a spoofed peer header.
/// - Only the truly rightmost comma-separated hop of the last header is
///   trusted (trailing empty segments fail closed instead of falling back to
///   an earlier client-supplied hop).
/// - Unclosed quotes, dangling escapes, duplicate `proto` parameters, and
///   non-UTF-8 header values all fail closed (`false`).
pub fn forwarded_https(headers: &HeaderMap) -> bool {
    let xfp = parse_x_forwarded_proto(headers);
    let fwd = parse_forwarded_proto(headers);
    matches!(
        (xfp, fwd),
        (Some(true), None) | (None, Some(true)) | (Some(true), Some(true))
    )
}

/// `None` if absent; `Some(true)` if valid and rightmost hop is `https`;
/// `Some(false)` if malformed, non-UTF-8, trailing-empty, or non-https.
fn parse_x_forwarded_proto(headers: &HeaderMap) -> Option<bool> {
    let mut last: Option<&str> = None;
    for value in headers.get_all("x-forwarded-proto") {
        let Ok(s) = value.to_str() else {
            return Some(false);
        };
        last = Some(s);
    }
    let raw = last?;
    let rightmost = raw.rsplit(',').next().map(str::trim).unwrap_or("");
    Some(rightmost.eq_ignore_ascii_case("https"))
}

/// `None` if absent; `Some(true)` if valid and rightmost hop has `proto=https`;
/// `Some(false)` if malformed, unclosed quote, non-UTF-8, or non-https.
fn parse_forwarded_proto(headers: &HeaderMap) -> Option<bool> {
    let mut last: Option<&str> = None;
    for value in headers.get_all("forwarded") {
        let Ok(s) = value.to_str() else {
            return Some(false);
        };
        last = Some(s);
    }
    let raw = last?;
    Some(forwarded_element_is_https(raw))
}

fn forwarded_element_is_https(raw: &str) -> bool {
    let Some(elements) = split_unquoted(raw, ',') else {
        return false;
    };
    let Some(last) = elements.last().map(|s| s.trim()) else {
        return false;
    };
    if last.is_empty() {
        return false;
    }
    let Some(params) = split_unquoted(last, ';') else {
        return false;
    };

    let mut proto_value: Option<&str> = None;
    for param in params {
        let param = param.trim();
        if param.is_empty() {
            continue;
        }
        let Some((key, val)) = param.split_once('=') else {
            continue;
        };
        if key.trim().eq_ignore_ascii_case("proto") {
            // Multiple `proto` params in the same hop element are ambiguous: fail closed.
            if proto_value.is_some() {
                return false;
            }
            let val = val.trim();
            let parsed = if val.starts_with('"') {
                if val.len() < 2 || !val.ends_with('"') {
                    return false;
                }
                let inner = &val[1..val.len() - 1];
                if inner.contains(['"', '\\']) {
                    return false;
                }
                inner
            } else {
                if val.is_empty() || val.contains(['"', '\\']) || val.chars().any(char::is_whitespace) {
                    return false;
                }
                val
            };
            proto_value = Some(parsed);
        }
    }
    proto_value.is_some_and(|v| v.eq_ignore_ascii_case("https"))
}

/// Splits [input] on unquoted occurrences of [delim]. Returns `None` if a
/// quoted string or backslash escape is left unclosed at end of input.
fn split_unquoted(input: &str, delim: char) -> Option<Vec<&str>> {
    let mut parts = Vec::new();
    let mut start = 0;
    let mut in_quotes = false;
    let mut escaped = false;
    for (idx, ch) in input.char_indices() {
        if in_quotes {
            if escaped {
                escaped = false;
            } else if ch == '\\' {
                escaped = true;
            } else if ch == '"' {
                in_quotes = false;
            }
        } else if ch == '"' {
            in_quotes = true;
        } else if ch == delim {
            parts.push(&input[start..idx]);
            start = idx + ch.len_utf8();
        }
    }
    if in_quotes || escaped {
        return None;
    }
    parts.push(&input[start..]);
    Some(parts)
}

#[cfg(test)]
mod tests {
    use super::*;
    use ntex::http::header::{HeaderName, HeaderValue};

    fn ip(s: &str) -> IpAddr {
        s.parse().unwrap()
    }

    #[test]
    fn canonical_loopback_recognises_ipv4_ipv6_and_ipv4_mapped() {
        assert!(is_loopback_ip(ip("127.0.0.1")));
        assert!(is_loopback_ip(ip("127.0.1.5")));
        assert!(is_loopback_ip(ip("::1")));
        assert!(is_loopback_ip(ip("::ffff:127.0.0.1")));
        assert!(is_loopback_ip(ip("::ffff:127.255.255.254")));
        assert!(!is_loopback_ip(ip("192.168.1.10")));
        assert!(!is_loopback_ip(ip("::ffff:192.168.1.10")));
        assert!(!is_loopback_ip(ip("2001:db8::1")));
    }

    #[test]
    fn trusted_proxies_matches_single_ips_cidrs_and_ipv4_mapped() {
        let proxies = TrustedProxies::parse(&[
            "172.17.0.0/16".to_string(),
            "10.0.0.2".to_string(),
            "fd00:1::/64".to_string(),
            "[::ffff:192.168.50.10]".to_string(),
            "::ffff:10.99.0.0/112".to_string(),
        ])
        .unwrap();

        assert!(proxies.contains(ip("172.17.0.1")));
        assert!(proxies.contains(ip("::ffff:172.17.0.1")));
        assert!(!proxies.contains(ip("172.18.0.1")));
        assert!(proxies.contains(ip("10.0.0.2")));
        assert!(!proxies.contains(ip("10.0.0.3")));
        assert!(proxies.contains(ip("fd00:1::42")));
        assert!(!proxies.contains(ip("fd00:2::42")));
        assert!(proxies.contains(ip("192.168.50.10")));
        assert!(proxies.contains(ip("10.99.1.5")));
        assert!(!proxies.contains(ip("10.100.1.5")));
    }

    #[test]
    fn trusted_proxies_rejects_invalid_and_wildcard_entries() {
        for bad in [
            "",
            "not-an-ip",
            "172.17.0.0/33",
            "fd00::/129",
            "0.0.0.0/0",
            "::/0",
            "::ffff:0.0.0.0/96",
            "::ffff:172.17.0.0/16",
            "[127.0.0.1]",
            "[172.17.0.0]/16",
            "172.17.0.0/+16",
            "10.0.0.1/abc",
        ] {
            assert!(
                TrustedProxies::parse(&[bad.to_string()]).is_err(),
                "expected {bad:?} to be rejected"
            );
        }
    }

    #[test]
    fn forwarded_https_checks_rightmost_hop_and_blocks_spoofing() {
        let mut h = HeaderMap::new();
        assert!(!forwarded_https(&h));

        h.insert(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("https"),
        );
        assert!(forwarded_https(&h));

        // Client spoofed `https`, proxy appended `http` -> rightmost is `http`.
        h.insert(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("https, http"),
        );
        assert!(!forwarded_https(&h));

        // Trailing empty comma segment fails closed instead of falling back.
        h.insert(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("https, "),
        );
        assert!(!forwarded_https(&h));

        // Proxy appended a second header with `http` -> last header wins.
        h.clear();
        h.append(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("https"),
        );
        h.append(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("http"),
        );
        assert!(!forwarded_https(&h));

        // Cross-header spoof (direction 1): client sends Forwarded: https, proxy sets X-Forwarded-Proto: http.
        h.clear();
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=https"),
        );
        h.insert(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("http"),
        );
        assert!(!forwarded_https(&h));

        // Cross-header spoof (direction 2): client sends X-Forwarded-Proto: https, proxy sets Forwarded: http.
        h.clear();
        h.insert(
            HeaderName::from_static("x-forwarded-proto"),
            HeaderValue::from_static("https"),
        );
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=http"),
        );
        assert!(!forwarded_https(&h));

        // Both present and both agree on https -> accepted.
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=https"),
        );
        assert!(forwarded_https(&h));

        // Pure RFC 7239 Forwarded header without X-Forwarded-Proto.
        h.clear();
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=http, for=5.6.7.8;proto=\"HTTPS\";host=\"a,b\""),
        );
        assert!(forwarded_https(&h));

        // Unclosed quote injection before proxy's appended `, for=...;proto=http` -> fail closed.
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("proto=https;x=\", for=1.2.3.4;proto=http"),
        );
        assert!(!forwarded_https(&h));

        // Trailing empty element in Forwarded -> fail closed.
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=https, "),
        );
        assert!(!forwarded_https(&h));

        // Rightmost element is http -> rejected.
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=https, for=5.6.7.8;proto=http"),
        );
        assert!(!forwarded_https(&h));

        // Duplicate proto in same hop -> fail closed.
        h.insert(
            HeaderName::from_static("forwarded"),
            HeaderValue::from_static("for=1.2.3.4;proto=http;proto=https"),
        );
        assert!(!forwarded_https(&h));
    }
}
