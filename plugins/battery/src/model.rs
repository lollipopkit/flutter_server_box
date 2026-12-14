//! Pure battery parsers across Linux (`/sys/class/power_supply`), macOS
//! (`pmset -g batt`), and Windows (`Win32_Battery`).
//!
//! Zero host crate dependencies and zero `regex` dependency.

use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

pub const LINUX_BATTERY_CMD: &str =
    r#"for f in /sys/class/power_supply/*/uevent; do [ -r "$f" ] && { cat "$f" 2>/dev/null; echo; }; done"#;

pub const DARWIN_BATTERY_CMD: &str = "pmset -g batt 2>/dev/null";

pub const WINDOWS_BATTERY_CMD: &str = r#"powershell -NoProfile -NonInteractive -Command "Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object Name,EstimatedChargeRemaining,BatteryStatus | ConvertTo-Json -Compress""#;

/// Single-RTT POSIX live command supporting Linux, macOS, and WSL/Windows.
pub const LIVE_BATTERY_CMD: &str = r#"if [ -d /sys/class/power_supply ]; then for f in /sys/class/power_supply/*/uevent; do [ -r "$f" ] && { cat "$f" 2>/dev/null; echo; }; done; elif command -v pmset >/dev/null 2>&1; then pmset -g batt 2>/dev/null; elif command -v powershell.exe >/dev/null 2>&1; then powershell.exe -NoProfile -NonInteractive -Command "Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object Name,EstimatedChargeRemaining,BatteryStatus | ConvertTo-Json -Compress" 2>/dev/null; fi"#;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum BatteryStatus {
    Charging,
    Discharging,
    Full,
    NotCharging,
    Unknown,
}

impl BatteryStatus {
    pub fn parse_linux(raw: Option<&str>) -> Self {
        match raw.map(str::trim) {
            Some(s) if s.eq_ignore_ascii_case("Charging") => Self::Charging,
            Some(s) if s.eq_ignore_ascii_case("Discharging") => Self::Discharging,
            Some(s) if s.eq_ignore_ascii_case("Full") => Self::Full,
            Some(s) if s.eq_ignore_ascii_case("Not charging") => Self::NotCharging,
            _ => Self::Unknown,
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Charging => "Charging",
            Self::Discharging => "Discharging",
            Self::Full => "Full",
            Self::NotCharging => "Not charging",
            Self::Unknown => "Unknown",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct BatteryItem {
    pub name: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub percent: Option<i64>,
    pub status: BatteryStatus,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cycle: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tech: Option<String>,
}

/// Parses Linux `/sys/class/power_supply/*/uevent` multi-block output.
///
/// Only power supplies reporting a capacity (actual batteries, not mains/AC
/// adapters) are kept.
pub fn parse_linux_batteries(raw: &str) -> Vec<BatteryItem> {
    let mut batteries = Vec::new();
    let mut block: Vec<&str> = Vec::new();
    for line in raw.lines() {
        if !line.trim().is_empty() {
            block.push(line);
            continue;
        }
        if let Some(b) = parse_linux_block(&block) {
            batteries.push(b);
        }
        block.clear();
    }
    if let Some(b) = parse_linux_block(&block) {
        batteries.push(b);
    }
    batteries
}

fn parse_linux_block(lines: &[&str]) -> Option<BatteryItem> {
    if lines.is_empty() {
        return None;
    }
    let mut map = HashMap::new();
    for line in lines {
        if let Some((k, v)) = line.split_once('=') {
            map.insert(k.trim(), v.trim());
        }
    }
    if let Some(kind) = map.get("POWER_SUPPLY_TYPE")
        && !kind.eq_ignore_ascii_case("Battery")
    {
        return None;
    }
    let percent = map
        .get("POWER_SUPPLY_CAPACITY")
        .and_then(|v| v.parse::<i64>().ok())
        .map(|v| v.clamp(0, 100));
    percent?;
    let name = map
        .get("POWER_SUPPLY_MODEL_NAME")
        .or_else(|| map.get("POWER_SUPPLY_NAME"))
        .filter(|s| !s.is_empty())
        .copied()
        .unwrap_or("Battery")
        .to_string();
    let cycle = map
        .get("POWER_SUPPLY_CYCLE_COUNT")
        .and_then(|v| v.parse::<i64>().ok())
        .filter(|&c| c > 0);
    let tech = map
        .get("POWER_SUPPLY_TECHNOLOGY")
        .filter(|s| !s.is_empty() && !s.eq_ignore_ascii_case("Unknown"))
        .map(|s| s.to_string());
    Some(BatteryItem {
        name,
        percent,
        status: BatteryStatus::parse_linux(map.get("POWER_SUPPLY_STATUS").copied()),
        cycle,
        tech,
    })
}

/// Parses macOS `pmset -g batt` output.
pub fn parse_darwin_pmset(raw: &str) -> Vec<BatteryItem> {
    let mut out = Vec::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('-') {
            continue;
        }
        let body = trimmed.trim_start_matches('-').trim();
        let (head, rest) = match body.split_once('\t') {
            Some(parts) => parts,
            None => continue,
        };
        let name = head.split('(').next().unwrap_or(head).trim();
        let mut fields = rest.split(';').map(str::trim);
        let pct_str = fields.next().unwrap_or("");
        let percent = pct_str
            .trim_end_matches('%')
            .trim()
            .parse::<i64>()
            .ok()
            .map(|v| v.clamp(0, 100));
        let state_str = fields.next().unwrap_or("").to_ascii_lowercase();
        let status = if state_str.contains("charged") || state_str == "finishing charge" {
            BatteryStatus::Full
        } else if state_str.contains("discharging") {
            BatteryStatus::Discharging
        } else if state_str.contains("not charging") || state_str.contains("ac attached") {
            BatteryStatus::NotCharging
        } else if state_str.contains("charging") {
            BatteryStatus::Charging
        } else {
            BatteryStatus::Unknown
        };
        if percent.is_some() {
            out.push(BatteryItem {
                name: if name.is_empty() {
                    "Battery".to_string()
                } else {
                    name.to_string()
                },
                percent,
                status,
                cycle: None,
                tech: None,
            });
        }
    }
    out
}

/// Parses Windows `Win32_Battery` JSON output.
pub fn parse_windows_batteries(raw: &str) -> Vec<BatteryItem> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }
    let Ok(val) = serde_json::from_str::<Value>(trimmed) else {
        return Vec::new();
    };
    let items: Vec<&Value> = match &val {
        Value::Array(arr) => arr.iter().collect(),
        Value::Object(_) => vec![&val],
        _ => return Vec::new(),
    };
    items
        .into_iter()
        .filter_map(|b| {
            let pct = b["EstimatedChargeRemaining"]
                .as_i64()
                .map(|v| v.clamp(0, 100))?;
            let status = match b["BatteryStatus"].as_i64().unwrap_or(0) {
                3 => BatteryStatus::Full,
                6..=9 => BatteryStatus::Charging,
                2 | 10 => BatteryStatus::Unknown,
                _ => BatteryStatus::Discharging,
            };
            let name = b["Name"]
                .as_str()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .unwrap_or("Battery")
                .to_string();
            Some(BatteryItem {
                name,
                percent: Some(pct),
                status,
                cycle: None,
                tech: None,
            })
        })
        .collect()
}

pub fn summarize(batteries: &[BatteryItem]) -> (usize, Option<f64>, Option<BatteryStatus>) {
    let count = batteries.len();
    let primary = batteries.first();
    let pct = primary.and_then(|b| b.percent).map(|v| v as f64);
    let status = primary.map(|b| b.status);
    (count, pct, status)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_linux_power_supply_and_skips_ac_adapter() {
        let raw = "\
POWER_SUPPLY_NAME=AC
POWER_SUPPLY_TYPE=Mains
POWER_SUPPLY_ONLINE=1

POWER_SUPPLY_NAME=BAT0
POWER_SUPPLY_TYPE=Battery
POWER_SUPPLY_STATUS=Discharging
POWER_SUPPLY_CAPACITY=73
POWER_SUPPLY_TECHNOLOGY=Li-poly
POWER_SUPPLY_CYCLE_COUNT=142
POWER_SUPPLY_MODEL_NAME=L19C4PF7
";
        let bats = parse_linux_batteries(raw);
        assert_eq!(bats.len(), 1);
        assert_eq!(bats[0].name, "L19C4PF7");
        assert_eq!(bats[0].percent, Some(73));
        assert_eq!(bats[0].status, BatteryStatus::Discharging);
        assert_eq!(bats[0].cycle, Some(142));
        assert_eq!(bats[0].tech.as_deref(), Some("Li-poly"));
    }

    #[test]
    fn parses_darwin_pmset_output() {
        let raw = "\
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=123456)\t87%; discharging; 5:12 remaining present: true
 -InternalBattery-1 (id=123457)\t80%; AC attached; not charging present: true
";
        let bats = parse_darwin_pmset(raw);
        assert_eq!(bats.len(), 2);
        assert_eq!(bats[0].name, "InternalBattery-0");
        assert_eq!(bats[0].percent, Some(87));
        assert_eq!(bats[0].status, BatteryStatus::Discharging);
        assert_eq!(bats[1].name, "InternalBattery-1");
        assert_eq!(bats[1].percent, Some(80));
        assert_eq!(bats[1].status, BatteryStatus::NotCharging);
    }

    #[test]
    fn parses_windows_wmi_battery() {
        let raw = r#"{"Name":"Primary","EstimatedChargeRemaining":100,"BatteryStatus":3}"#;
        let bats = parse_windows_batteries(raw);
        assert_eq!(bats.len(), 1);
        assert_eq!(bats[0].name, "Primary");
        assert_eq!(bats[0].percent, Some(100));
        assert_eq!(bats[0].status, BatteryStatus::Full);
    }
}
