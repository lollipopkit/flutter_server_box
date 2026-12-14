//! Pure hardware sensor parsers (`lm-sensors` on Linux, `Win32_TemperatureProbe` on Windows).
//!
//! Zero host crate dependencies and zero `regex` dependency.

use serde::{Deserialize, Serialize};
use serde_json::Value;

pub const LINUX_SENSORS_CMD: &str = "sensors 2>/dev/null";
pub const WINDOWS_SENSORS_CMD: &str = r#"powershell -NoProfile -NonInteractive -Command "Get-CimInstance Win32_TemperatureProbe -ErrorAction SilentlyContinue | Select-Object Name,CurrentReading | ConvertTo-Json -Compress""#;
/// Single-RTT POSIX shell command for live refresh: runs `sensors` when
/// available, or falls back to `powershell.exe` only when present (Windows/WSL).
pub const LIVE_SENSORS_CMD: &str = r#"if command -v sensors >/dev/null 2>&1; then sensors 2>/dev/null; elif command -v powershell.exe >/dev/null 2>&1; then powershell.exe -NoProfile -NonInteractive -Command "Get-CimInstance Win32_TemperatureProbe -ErrorAction SilentlyContinue | Select-Object Name,CurrentReading | ConvertTo-Json -Compress" 2>/dev/null; fi"#;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum SensorKind {
    Temp,
    Fan,
    Voltage,
    Power,
    Other,
}

impl SensorKind {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Temp => "temp",
            Self::Fan => "fan",
            Self::Voltage => "voltage",
            Self::Power => "power",
            Self::Other => "other",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SensorReading {
    pub label: String,
    pub raw_value: String,
    pub kind: SensorKind,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub celsius: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub numeric: Option<f64>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SensorChip {
    pub device: String,
    pub adapter: String,
    pub readings: Vec<SensorReading>,
}

/// Parses Linux `lm-sensors` (`sensors`) text output into structured chips.
///
/// Format: blank-line separated blocks where line 0 is the chip name, line 1
/// starts with `Adapter:`, and lines 2.. are `label: value` readings.
pub fn parse_lm_sensors(raw: &str) -> Vec<SensorChip> {
    let normalized = raw.replace("\r\n", "\n").replace('\r', "\n");
    let mut groups: Vec<Vec<&str>> = Vec::new();
    let mut current: Vec<&str> = Vec::new();
    for line in normalized.lines() {
        if line.trim().is_empty() {
            if !current.is_empty() {
                groups.push(std::mem::take(&mut current));
            }
        } else {
            current.push(line);
        }
    }
    if !current.is_empty() {
        groups.push(current);
    }

    groups
        .into_iter()
        .filter(|lines| lines.len() >= 3 && lines[1].trim_start().starts_with("Adapter:"))
        .map(|lines| {
            let adapter = lines[1]
                .split_once(':')
                .map(|(_, v)| v.trim())
                .unwrap_or("")
                .to_string();
            let mut readings = Vec::new();
            for line in &lines[2..] {
                let Some((label, val)) = line.split_once(':') else {
                    continue;
                };
                let label = label.trim();
                let raw_value = val.trim();
                if label.is_empty() || raw_value.is_empty() {
                    continue;
                }
                let (kind, celsius, numeric) = classify_reading(raw_value);
                readings.push(SensorReading {
                    label: label.to_string(),
                    raw_value: raw_value.to_string(),
                    kind,
                    celsius,
                    numeric,
                });
            }
            SensorChip {
                device: lines[0].trim().to_string(),
                adapter,
                readings,
            }
        })
        .filter(|c| !c.readings.is_empty())
        .collect()
}

/// Parses Windows `Get-CimInstance Win32_TemperatureProbe` JSON output.
///
/// `CurrentReading` is reported in tenths of Kelvin per WMI specification.
pub fn parse_windows_probes(raw: &str) -> Vec<SensorChip> {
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
        .filter_map(|p| {
            let reading = p["CurrentReading"].as_f64()?;
            if !reading.is_finite() {
                return None;
            }
            let celsius = reading / 10.0 - 273.15;
            if !(-100.0..=300.0).contains(&celsius) {
                return None;
            }
            let name = p["Name"]
                .as_str()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .unwrap_or("Temperature Probe");
            Some(SensorChip {
                device: name.to_string(),
                adapter: "WMI".to_string(),
                readings: vec![SensorReading {
                    label: "temp1".to_string(),
                    raw_value: format!("{celsius:.1}°C"),
                    kind: SensorKind::Temp,
                    celsius: Some(celsius),
                    numeric: Some(celsius),
                }],
            })
        })
        .collect()
}

/// Classifies a sensor value string and extracts the leading numeric reading.
///
/// Examples:
/// - `+45.2°C  (high = +80.0°C, crit = +100.0°C)` -> `(Temp, Some(45.2), Some(45.2))`
/// - `1240 RPM  (min =  600 RPM)` -> `(Fan, None, Some(1240.0))`
/// - `+3.31 V  (min =  +2.97 V, max =  +3.63 V)` -> `(Voltage, None, Some(3.31))`
/// - `18.42 W  (cap = 65.00 W)` -> `(Power, None, Some(18.42))`
pub fn classify_reading(raw_value: &str) -> (SensorKind, Option<f64>, Option<f64>) {
    let primary = raw_value.split('(').next().unwrap_or(raw_value).trim();
    let (num, unit) = split_leading_number(primary);
    let unit_trimmed = unit.trim();
    if unit_trimmed.starts_with("°C") || unit_trimmed == "C" || unit_trimmed.starts_with("C ") {
        let c = num.filter(|v| v.is_finite() && *v > -100.0 && *v < 300.0);
        return (SensorKind::Temp, c, c);
    }
    if unit_trimmed.starts_with("°F") || unit_trimmed == "F" {
        let c = num
            .filter(|v| v.is_finite())
            .map(|f| (f - 32.0) * 5.0 / 9.0)
            .filter(|v| *v > -100.0 && *v < 300.0);
        return (SensorKind::Temp, c, c);
    }
    let upper = unit_trimmed.to_ascii_uppercase();
    if upper.starts_with("RPM") {
        return (SensorKind::Fan, None, num);
    }
    if upper.starts_with("MV") || upper == "V" || upper.starts_with("V ") {
        return (SensorKind::Voltage, None, num);
    }
    if upper.starts_with("UW")
        || upper.starts_with("MW")
        || upper == "W"
        || upper.starts_with("W ")
    {
        return (SensorKind::Power, None, num);
    }
    (SensorKind::Other, None, num)
}

fn split_leading_number(s: &str) -> (Option<f64>, &str) {
    let bytes = s.as_bytes();
    let mut i = 0;
    if i < bytes.len() && matches!(bytes[i], b'+' | b'-') {
        i += 1;
    }
    let mut saw_digit = false;
    let mut saw_dot = false;
    while i < bytes.len() {
        let b = bytes[i];
        if b.is_ascii_digit() {
            saw_digit = true;
            i += 1;
        } else if b == b'.' && !saw_dot {
            saw_dot = true;
            i += 1;
        } else {
            break;
        }
    }
    if !saw_digit {
        return (None, s);
    }
    let num = s[..i].parse::<f64>().ok().filter(|v| v.is_finite());
    (num, &s[i..])
}

/// Computes `(chip_count, total_readings, hottest_celsius, hottest_label)`.
pub fn summarize(chips: &[SensorChip]) -> (usize, usize, Option<f64>, Option<String>) {
    let mut readings = 0usize;
    let mut max_c: Option<f64> = None;
    let mut max_label: Option<String> = None;
    for chip in chips {
        for r in &chip.readings {
            readings += 1;
            if let Some(c) = r.celsius
                && max_c.is_none_or(|m| c > m)
            {
                max_c = Some(c);
                max_label = Some(format!("{} · {}", chip.device, r.label));
            }
        }
    }
    (chips.len(), readings, max_c, max_label)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_linux_lm_sensors_blocks_and_ignores_no_sensors_stderr() {
        let raw = "\
No sensors found!
Make sure you loaded all the kernel drivers you need.
Try sensors-detect to find out which these are.

coretemp-isa-0000
Adapter: ISA adapter
Package id 0:  +52.0°C  (high = +80.0°C, crit = +100.0°C)
Core 0:        +48.5°C  (high = +80.0°C, crit = +100.0°C)

nct6775-isa-0290
Adapter: ISA adapter
fan1:         1240 RPM  (min =  600 RPM)
in0:          +0.88 V  (min =  +0.00 V, max =  +1.74 V)
PPT:          24.50 W  (cap = 65.00 W)
";
        let chips = parse_lm_sensors(raw);
        assert_eq!(chips.len(), 2);
        assert_eq!(chips[0].device, "coretemp-isa-0000");
        assert_eq!(chips[0].readings[0].kind, SensorKind::Temp);
        assert_eq!(chips[0].readings[0].celsius, Some(52.0));
        assert_eq!(chips[1].readings[0].kind, SensorKind::Fan);
        assert_eq!(chips[1].readings[0].numeric, Some(1240.0));
        assert_eq!(chips[1].readings[1].kind, SensorKind::Voltage);
        assert_eq!(chips[1].readings[2].kind, SensorKind::Power);

        let (cc, rc, max_c, label) = summarize(&chips);
        assert_eq!(cc, 2);
        assert_eq!(rc, 5);
        assert_eq!(max_c, Some(52.0));
        assert_eq!(label.as_deref(), Some("coretemp-isa-0000 · Package id 0"));
    }

    #[test]
    fn parses_windows_wmi_temperature_probes() {
        let raw = r#"[{"Name":"System Board","CurrentReading":3182},{"Name":"Bogus","CurrentReading":0}]"#;
        let chips = parse_windows_probes(raw);
        assert_eq!(chips.len(), 1);
        assert_eq!(chips[0].device, "System Board");
        let c = chips[0].readings[0].celsius.unwrap();
        assert!((c - 45.05).abs() < 0.05);
    }
}
