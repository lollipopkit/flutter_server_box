//! Pure NVIDIA / AMD / Intel GPU parsers for the standalone `serverbox.gpu` plugin.
//!
//! Zero host crate dependencies and zero `regex` dependency.

use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Linux NVIDIA probe (supports both standard `PATH` and WSL2 `/usr/lib/wsl/lib/nvidia-smi`).
pub const LINUX_NVIDIA_CMD: &str = "if command -v nvidia-smi >/dev/null 2>&1; then nvidia-smi -q -x 2>/dev/null; elif [ -x /usr/lib/wsl/lib/nvidia-smi ]; then /usr/lib/wsl/lib/nvidia-smi -q -x 2>/dev/null; fi";

/// Linux DRM probe for AMD sysfs and Intel `intel_gpu_top`.
pub const LINUX_DRM_CMD: &str = r#"for card in /sys/class/drm/card[0-9]*; do card_name=${card##*/}; case "$card_name" in *-*) continue;; esac; device="$card/device"; [ -r "$device/vendor" ] || continue; vendor=$(cat "$device/vendor" 2>/dev/null); pci=$(basename "$(readlink -f "$device" 2>/dev/null)"); name=$(lspci -s "$pci" 2>/dev/null | sed 's/^[^ ]* [^:]*: //'); case "$vendor" in 0x1002) [ -n "$name" ] || name="AMD GPU"; printf '__SBM_GPU_BEGIN__\nvendor=amd\nid=%s\nname=%s\n' "$pci" "$name"; [ -r "$device/gpu_busy_percent" ] && printf 'usage=%s\n' "$(cat "$device/gpu_busy_percent" 2>/dev/null)"; for f in "$device"/hwmon/hwmon*/temp1_input; do [ -r "$f" ] && { printf 'temperature_millidegrees=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; for f in "$device"/hwmon/hwmon*/power1_average; do [ -r "$f" ] && { printf 'power_microwatts=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; for f in "$device"/hwmon/hwmon*/fan1_input; do [ -r "$f" ] && { printf 'fan_rpm=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; [ -r "$device/mem_info_vram_used" ] && printf 'memory_used_bytes=%s\n' "$(cat "$device/mem_info_vram_used" 2>/dev/null)"; [ -r "$device/mem_info_vram_total" ] && printf 'memory_total_bytes=%s\n' "$(cat "$device/mem_info_vram_total" 2>/dev/null)"; printf '__SBM_GPU_END__\n';; 0x8086) command -v intel_gpu_top >/dev/null 2>&1 || continue; [ -n "$name" ] || name="Intel GPU"; printf '__SBM_GPU_BEGIN__\nvendor=intel\nid=%s\nname=%s\nsource=intel_gpu_top\n' "$pci" "$name"; timeout 3s intel_gpu_top -d "drm:/dev/dri/$card_name" -J -s 500 -o - 2>/dev/null || true; printf '\n__SBM_GPU_END__\n';; esac; done"#;

/// Single-RTT combined Linux/WSL live refresh script.
pub const LIVE_GPU_CMD: &str = r#"printf '__SBM_NV_BEGIN__\n'; if command -v nvidia-smi >/dev/null 2>&1; then nvidia-smi -q -x 2>/dev/null; elif [ -x /usr/lib/wsl/lib/nvidia-smi ]; then /usr/lib/wsl/lib/nvidia-smi -q -x 2>/dev/null; fi; printf '\n__SBM_NV_END__\n'; for card in /sys/class/drm/card[0-9]*; do card_name=${card##*/}; case "$card_name" in *-*) continue;; esac; device="$card/device"; [ -r "$device/vendor" ] || continue; vendor=$(cat "$device/vendor" 2>/dev/null); pci=$(basename "$(readlink -f "$device" 2>/dev/null)"); name=$(lspci -s "$pci" 2>/dev/null | sed 's/^[^ ]* [^:]*: //'); case "$vendor" in 0x1002) [ -n "$name" ] || name="AMD GPU"; printf '__SBM_GPU_BEGIN__\nvendor=amd\nid=%s\nname=%s\n' "$pci" "$name"; [ -r "$device/gpu_busy_percent" ] && printf 'usage=%s\n' "$(cat "$device/gpu_busy_percent" 2>/dev/null)"; for f in "$device"/hwmon/hwmon*/temp1_input; do [ -r "$f" ] && { printf 'temperature_millidegrees=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; for f in "$device"/hwmon/hwmon*/power1_average; do [ -r "$f" ] && { printf 'power_microwatts=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; for f in "$device"/hwmon/hwmon*/fan1_input; do [ -r "$f" ] && { printf 'fan_rpm=%s\n' "$(cat "$f" 2>/dev/null)"; break; }; done; [ -r "$device/mem_info_vram_used" ] && printf 'memory_used_bytes=%s\n' "$(cat "$device/mem_info_vram_used" 2>/dev/null)"; [ -r "$device/mem_info_vram_total" ] && printf 'memory_total_bytes=%s\n' "$(cat "$device/mem_info_vram_total" 2>/dev/null)"; printf '__SBM_GPU_END__\n';; 0x8086) command -v intel_gpu_top >/dev/null 2>&1 || continue; [ -n "$name" ] || name="Intel GPU"; printf '__SBM_GPU_BEGIN__\nvendor=intel\nid=%s\nname=%s\nsource=intel_gpu_top\n' "$pci" "$name"; timeout 3s intel_gpu_top -d "drm:/dev/dri/$card_name" -J -s 500 -o - 2>/dev/null || true; printf '\n__SBM_GPU_END__\n';; esac; done"#;

/// Windows NVIDIA probe (wrapped in PowerShell so Monitor `cmd /C` executes cleanly).
pub const WINDOWS_NVIDIA_CMD: &str = r#"powershell -NoProfile -NonInteractive -Command "if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { nvidia-smi -q -x }""#;

/// Windows AMD probe (`amd-smi list --json`).
pub const WINDOWS_AMD_CMD: &str = r#"powershell -NoProfile -NonInteractive -Command "if (Get-Command amd-smi -ErrorAction SilentlyContinue) { amd-smi list --json }""#;

/// Single-RTT combined Windows PowerShell live refresh command (NVIDIA + AMD).
pub const WINDOWS_LIVE_GPU_CMD: &str = r#"powershell -NoProfile -NonInteractive -Command "Write-Output '__SBM_NV_BEGIN__'; if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { nvidia-smi -q -x }; Write-Output '__SBM_NV_END__'; Write-Output '__SBM_AMD_BEGIN__'; if (Get-Command amd-smi -ErrorAction SilentlyContinue) { amd-smi list --json }; Write-Output '__SBM_AMD_END__'""#;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GpuProcess {
    pub pid: i64,
    pub name: String,
    pub memory: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GpuMem {
    pub total: i64,
    pub used: i64,
    pub unit: String,
    #[serde(default)]
    pub processes: Vec<GpuProcess>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GpuItem {
    pub id: String,
    pub vendor: String,
    pub name: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub utilization: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub temperature: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub power: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub memory: Option<GpuMem>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fan_speed: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub clock_speed: Option<i64>,
}

fn parse_first_int(s: Option<&str>) -> Option<i64> {
    s.and_then(|s| s.split(' ').next())
        .and_then(|s| s.parse().ok())
}

fn first_power_field(parent: roxmltree::Node, tags: &[&str]) -> Option<String> {
    tags.iter().find_map(|tag| {
        let text = parent
            .children()
            .find(|c| c.has_tag_name(*tag))
            .and_then(|c| c.text())
            .map(str::trim)?;
        if text.is_empty()
            || text.eq_ignore_ascii_case("N/A")
            || text.eq_ignore_ascii_case("[N/A]")
            || text.eq_ignore_ascii_case("Not Supported")
            || text.eq_ignore_ascii_case("[Not Supported]")
        {
            None
        } else {
            Some(text.to_string())
        }
    })
}

/// Parses `nvidia-smi -q -x` XML output.
pub fn parse_nvidia_xml(raw: &str) -> Vec<GpuItem> {
    let cleaned: String = raw
        .lines()
        .filter(|l| !l.trim_start().starts_with("<!DOCTYPE"))
        .collect::<Vec<_>>()
        .join("\n");
    let Ok(doc) = roxmltree::Document::parse(cleaned.trim_start()) else {
        return Vec::new();
    };

    doc.descendants()
        .filter(|n| n.has_tag_name("gpu"))
        .enumerate()
        .filter_map(|(index, gpu)| {
            let child_text = |parent: roxmltree::Node, tag: &str| -> Option<String> {
                parent
                    .children()
                    .find(|c| c.has_tag_name(tag))
                    .map(|c| c.text().unwrap_or("").trim().to_string())
            };
            let name = child_text(gpu, "product_name").filter(|s| !s.is_empty())?;
            let temp = gpu
                .children()
                .find(|c| c.has_tag_name("temperature"))
                .and_then(|t| child_text(t, "gpu_temp"))?;

            let power = gpu
                .children()
                .find(|c| c.has_tag_name("gpu_power_readings"))
                .or_else(|| gpu.children().find(|c| c.has_tag_name("power_readings")));
            let power_draw = power.and_then(|p| {
                first_power_field(p, &["average_power_draw", "instant_power_draw", "power_draw"])
            });
            let power_limit =
                power.and_then(|p| first_power_field(p, &["current_power_limit", "power_limit"]));

            let memory = gpu.children().find(|c| c.has_tag_name("fb_memory_usage"));
            let mem_used = memory.and_then(|m| child_text(m, "used"));
            let mem_total = memory.and_then(|m| child_text(m, "total"));

            let processes = gpu
                .children()
                .find(|c| c.has_tag_name("processes"))
                .map(|p| {
                    p.children()
                        .filter(|c| c.has_tag_name("process_info"))
                        .filter_map(|proc| {
                            let pid = child_text(proc, "pid")?;
                            Some(GpuProcess {
                                pid: pid.parse().ok()?,
                                name: child_text(proc, "process_name").unwrap_or_default(),
                                memory: parse_first_int(child_text(proc, "used_memory").as_deref())
                                    .unwrap_or(0),
                            })
                        })
                        .collect()
                })
                .unwrap_or_default();

            let percent = gpu
                .children()
                .find(|c| c.has_tag_name("utilization"))
                .and_then(|u| child_text(u, "gpu_util"));
            let fan_speed = child_text(gpu, "fan_speed");
            let clock_speed = gpu
                .children()
                .find(|c| c.has_tag_name("clocks"))
                .and_then(|c| child_text(c, "graphics_clock"));

            Some(GpuItem {
                id: format!("nvidia:{index}"),
                vendor: "nvidia".to_string(),
                name,
                utilization: parse_first_int(percent.as_deref()).map(|v| v as f64),
                temperature: parse_first_int(Some(&temp)),
                power: match (power_draw, power_limit) {
                    (None, None) => None,
                    (draw, limit) => Some(format!(
                        "{} / {}",
                        draw.as_deref().unwrap_or("--"),
                        limit.as_deref().unwrap_or("--")
                    )),
                },
                memory: match (
                    parse_first_int(mem_total.as_deref()),
                    parse_first_int(mem_used.as_deref()),
                ) {
                    (Some(total), Some(used)) => Some(GpuMem {
                        total,
                        used,
                        unit: "MiB".to_string(),
                        processes,
                    }),
                    _ => None,
                },
                fan_speed: parse_first_int(fan_speed.as_deref()),
                clock_speed: parse_first_int(clock_speed.as_deref()),
            })
        })
        .collect()
}

/// Parses `amd-smi list --json` / `rocm-smi` JSON array output.
pub fn parse_amd_json(raw: &str) -> Vec<GpuItem> {
    let Ok(Value::Array(gpus)) = serde_json::from_str::<Value>(raw.trim()) else {
        return Vec::new();
    };
    gpus.iter()
        .enumerate()
        .map(|(index, gpu)| {
            let pick = |keys: &[&str]| keys.iter().find_map(|k| gpu.get(*k)).cloned();
            let name = pick(&["name", "card_model", "device_name"])
                .and_then(|v| v.as_str().map(str::to_string))
                .unwrap_or_else(|| "Unknown AMD GPU".to_string());
            let temp = amd_int(pick(&["temperature", "temp", "gpu_temp"]).as_ref());
            let power_draw = amd_int(pick(&["power_draw", "current_power"]).as_ref());
            let power_cap = amd_int(pick(&["power_cap", "power_limit", "max_power"]).as_ref());
            let power = match (power_draw, power_cap) {
                (None, None) => None,
                (Some(d), None) => Some(format!("{d}W")),
                (draw, cap) => Some(format!(
                    "{}W / {}W",
                    draw.map_or_else(|| "N/A".to_string(), |v| v.to_string()),
                    cap.map_or_else(|| "N/A".to_string(), |v| v.to_string()),
                )),
            };
            let mem = pick(&["memory", "vram"]).unwrap_or_else(|| Value::Object(Default::default()));
            let memory = match (
                amd_int(mem.get("total").or_else(|| mem.get("total_memory"))),
                amd_int(mem.get("used").or_else(|| mem.get("used_memory"))),
            ) {
                (Some(total), Some(used)) => Some(GpuMem {
                    total,
                    used,
                    unit: mem.get("unit").and_then(|v| v.as_str()).unwrap_or("MB").to_string(),
                    processes: mem
                        .get("processes")
                        .and_then(|v| v.as_array())
                        .map(|list| {
                            list.iter()
                                .filter_map(|proc| {
                                    let pid = amd_int(proc.get("pid"))?;
                                    let memory = amd_int(
                                        proc.get("memory").or_else(|| proc.get("used_memory")),
                                    )?;
                                    Some(GpuProcess {
                                        pid,
                                        name: proc
                                            .get("name")
                                            .or_else(|| proc.get("process_name"))
                                            .and_then(|v| v.as_str())
                                            .unwrap_or("Unknown")
                                            .to_string(),
                                        memory,
                                    })
                                })
                                .collect()
                        })
                        .unwrap_or_default(),
                }),
                _ => None,
            };
            GpuItem {
                id: format!("amd:{index}"),
                vendor: "amd".to_string(),
                name,
                utilization: amd_int(pick(&["utilization", "gpu_util", "activity"]).as_ref())
                    .map(|v| v as f64),
                temperature: temp,
                power,
                memory,
                fan_speed: amd_int(pick(&["fan_speed", "fan_rpm"]).as_ref()),
                clock_speed: amd_int(pick(&["clock_speed", "gpu_clock", "sclk"]).as_ref()),
            }
        })
        .collect()
}

fn amd_int(value: Option<&Value>) -> Option<i64> {
    match value {
        Some(Value::Number(n)) => n.as_i64().or_else(|| n.as_f64().map(|v| v as i64)),
        Some(Value::String(s)) => {
            let digits: String = s.chars().filter(|c| c.is_ascii_digit()).collect();
            (!digits.is_empty()).then(|| digits.parse().ok()).flatten()
        }
        _ => None,
    }
}

/// Parses Linux DRM sysfs (AMD) and `intel_gpu_top` (Intel) marker-delimited blocks.
pub fn parse_linux_drm(raw: &str) -> Vec<GpuItem> {
    raw.split("__SBM_GPU_BEGIN__")
        .skip(1)
        .filter_map(|block| block.split("__SBM_GPU_END__").next())
        .filter_map(parse_drm_block)
        .collect()
}

/// Parses combined output emitted by `LIVE_GPU_CMD` or `WINDOWS_LIVE_GPU_CMD`.
pub fn parse_combined_live(raw: &str) -> Vec<GpuItem> {
    let mut gpus = Vec::new();
    if let Some((_, rest)) = raw.split_once("__SBM_NV_BEGIN__") {
        let nv_body = rest.split("__SBM_NV_END__").next().unwrap_or("");
        gpus.extend(parse_nvidia_xml(nv_body));
    }
    if let Some((_, rest)) = raw.split_once("__SBM_AMD_BEGIN__") {
        let amd_body = rest.split("__SBM_AMD_END__").next().unwrap_or("");
        gpus.extend(parse_amd_json(amd_body));
    }
    gpus.extend(parse_linux_drm(raw));
    gpus
}

fn parse_drm_block(block: &str) -> Option<GpuItem> {
    let mut fields = HashMap::new();
    let mut payload = Vec::new();
    let mut in_payload = false;
    for line in block.lines().map(str::trim).filter(|l| !l.is_empty()) {
        if !in_payload {
            if line.starts_with('[') || line.starts_with('{') {
                in_payload = true;
            } else if let Some((k, v)) = line.split_once('=') {
                fields.insert(k, v);
                continue;
            }
        }
        if in_payload {
            payload.push(line);
        }
    }

    let vendor = fields.get("vendor")?.to_string();
    let id = fields.get("id").copied().unwrap_or("unknown").to_string();
    let name = fields
        .get("name")
        .copied()
        .filter(|n| !n.is_empty())
        .unwrap_or("Unknown GPU")
        .to_string();

    match vendor.as_str() {
        "amd" => Some(GpuItem {
            id,
            vendor,
            name,
            utilization: fields
                .get("usage")
                .and_then(|v| v.parse::<f64>().ok())
                .filter(|v| v.is_finite()),
            temperature: fields
                .get("temperature_millidegrees")
                .and_then(|v| v.parse::<i64>().ok())
                .map(|v| v / 1000),
            power: fields
                .get("power_microwatts")
                .and_then(|v| v.parse::<f64>().ok())
                .filter(|v| v.is_finite() && *v >= 0.0)
                .map(|v| format!("{:.2} W", v / 1_000_000.0)),
            memory: drm_memory(&fields),
            fan_speed: fields.get("fan_rpm").and_then(|v| v.parse().ok()),
            clock_speed: None,
        }),
        "intel" => {
            let sample = last_intel_sample(&payload.join("\n"));
            let utilization = sample
                .as_ref()
                .and_then(|s| s.get("engines"))
                .and_then(Value::as_object)
                .and_then(|engines| {
                    engines
                        .values()
                        .filter_map(|e| e.get("busy").and_then(Value::as_f64))
                        .filter(|v| v.is_finite())
                        .reduce(f64::max)
                });
            let power = sample
                .as_ref()
                .and_then(|s| s.get("power"))
                .and_then(|v| v.get("GPU"))
                .and_then(Value::as_f64)
                .map(|v| format!("{v:.2} W"));
            let clock_speed = sample
                .as_ref()
                .and_then(|s| s.get("frequency"))
                .and_then(|v| v.get("actual"))
                .and_then(Value::as_f64)
                .map(|v| v.round() as i64);
            Some(GpuItem {
                id,
                vendor,
                name,
                utilization,
                temperature: None,
                power,
                memory: None,
                fan_speed: None,
                clock_speed,
            })
        }
        _ => None,
    }
}

fn drm_memory(fields: &HashMap<&str, &str>) -> Option<GpuMem> {
    let used = fields.get("memory_used_bytes").and_then(|v| v.parse::<i64>().ok())?;
    let total = fields.get("memory_total_bytes").and_then(|v| v.parse::<i64>().ok())?;
    Some(GpuMem {
        used: used / 1_048_576,
        total: total / 1_048_576,
        unit: "MiB".to_string(),
        processes: Vec::new(),
    })
}

fn last_intel_sample(raw: &str) -> Option<Value> {
    if let Ok(value) = serde_json::from_str::<Value>(raw) {
        return match value {
            Value::Array(values) => values.into_iter().rev().find(Value::is_object),
            Value::Object(_) => Some(value),
            _ => None,
        };
    }
    json_objects(raw)
        .into_iter()
        .filter_map(|obj| serde_json::from_str::<Value>(obj).ok())
        .next_back()
}

fn json_objects(raw: &str) -> Vec<&str> {
    let mut result = Vec::new();
    let mut start = None;
    let mut depth = 0usize;
    let mut in_string = false;
    let mut escaped = false;
    for (index, ch) in raw.char_indices() {
        if in_string {
            if escaped {
                escaped = false;
            } else if ch == '\\' {
                escaped = true;
            } else if ch == '"' {
                in_string = false;
            }
            continue;
        }
        if ch == '"' {
            in_string = true;
            continue;
        }
        match ch {
            '{' => {
                if depth == 0 {
                    start = Some(index);
                }
                depth += 1;
            }
            '}' if depth > 0 => {
                depth -= 1;
                if depth == 0
                    && let Some(s) = start.take()
                {
                    result.push(&raw[s..=index]);
                }
            }
            _ => {}
        }
    }
    result
}

/// Extracts live power draw in watts from strings like `24.55 W / 350.00 W`.
pub fn power_draw_watts(power: &str) -> Option<f64> {
    let draw = power.rsplit_once(" / ").map_or(power, |(d, _)| d).trim();
    let number: String = draw
        .chars()
        .take_while(|c| c.is_ascii_digit() || *c == '.')
        .collect();
    number.parse::<f64>().ok().filter(|w| w.is_finite() && *w >= 0.0)
}

pub fn summarize(gpus: &[GpuItem]) -> (usize, Option<f64>, Option<f64>, Option<f64>) {
    let count = gpus.len();
    let mut max_util: Option<f64> = None;
    let mut max_temp: Option<f64> = None;
    let mut max_vram_pct: Option<f64> = None;
    for g in gpus {
        if let Some(u) = g.utilization.filter(|v| v.is_finite()) {
            max_util = Some(max_util.map_or(u, |m| m.max(u)));
        }
        if let Some(t) = g.temperature {
            let tf = t as f64;
            max_temp = Some(max_temp.map_or(tf, |m| m.max(tf)));
        }
        if let Some(mem) = &g.memory
            && mem.total > 0
        {
            let pct = (mem.used as f64 / mem.total as f64 * 100.0).clamp(0.0, 100.0);
            max_vram_pct = Some(max_vram_pct.map_or(pct, |m| m.max(pct)));
        }
    }
    (count, max_util, max_temp, max_vram_pct)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_nvidia_575_xml_and_power() {
        let xml = r#"<!DOCTYPE nvidia_smi_log SYSTEM "nvsmi_device_v12.dtd">
<nvidia_smi_log>
  <gpu id="00000000:01:00.0">
    <product_name>NVIDIA GeForce RTX 4090</product_name>
    <fan_speed>35 %</fan_speed>
    <fb_memory_usage>
      <total>24564 MiB</total>
      <used>8192 MiB</used>
    </fb_memory_usage>
    <utilization>
      <gpu_util>68 %</gpu_util>
    </utilization>
    <temperature>
      <gpu_temp>64 C</gpu_temp>
    </temperature>
    <gpu_power_readings>
      <average_power_draw>210.50 W</average_power_draw>
      <current_power_limit>450.00 W</current_power_limit>
    </gpu_power_readings>
    <processes>
      <process_info>
        <pid>1234</pid>
        <process_name>/usr/bin/python3</process_name>
        <used_memory>7500 MiB</used_memory>
      </process_info>
    </processes>
  </gpu>
</nvidia_smi_log>"#;
        let gpus = parse_nvidia_xml(xml);
        assert_eq!(gpus.len(), 1);
        assert_eq!(gpus[0].vendor, "nvidia");
        assert_eq!(gpus[0].utilization, Some(68.0));
        assert_eq!(gpus[0].temperature, Some(64));
        assert_eq!(gpus[0].fan_speed, Some(35));
        assert_eq!(gpus[0].power.as_deref(), Some("210.50 W / 450.00 W"));
        assert_eq!(power_draw_watts(gpus[0].power.as_deref().unwrap()), Some(210.5));
        let mem = gpus[0].memory.as_ref().unwrap();
        assert_eq!((mem.used, mem.total), (8192, 24564));
        assert_eq!(mem.processes.len(), 1);
        assert_eq!(mem.processes[0].pid, 1234);
    }

    #[test]
    fn parses_linux_drm_amd_and_intel() {
        let raw = "\
__SBM_GPU_BEGIN__
vendor=amd
id=0000:04:00.0
name=AMD Radeon 780M
usage=42
temperature_millidegrees=51000
power_microwatts=18500000
fan_rpm=1200
memory_used_bytes=1073741824
memory_total_bytes=4294967296
__SBM_GPU_END__
__SBM_GPU_BEGIN__
vendor=intel
id=0000:00:02.0
name=Intel UHD Graphics
source=intel_gpu_top
[{\"engines\":{\"Render/3D\":{\"busy\":12.5}},\"power\":{\"GPU\":4.2},\"frequency\":{\"actual\":850.0}}
__SBM_GPU_END__";
        let gpus = parse_linux_drm(raw);
        assert_eq!(gpus.len(), 2);
        assert_eq!(gpus[0].vendor, "amd");
        assert_eq!(gpus[0].utilization, Some(42.0));
        assert_eq!(gpus[0].temperature, Some(51));
        assert_eq!(gpus[0].memory.as_ref().unwrap().used, 1024);
        assert_eq!(gpus[1].vendor, "intel");
        assert_eq!(gpus[1].utilization, Some(12.5));
        assert_eq!(gpus[1].clock_speed, Some(850));
    }

    #[test]
    fn parses_amd_smi_json() {
        let raw = r#"[{"name":"RX 7900 XTX","temperature":"55 C","utilization":"70%","power_draw":240,"power_cap":355,"memory":{"total":24576,"used":6144,"unit":"MB"}}]"#;
        let gpus = parse_amd_json(raw);
        assert_eq!(gpus.len(), 1);
        assert_eq!(gpus[0].name, "RX 7900 XTX");
        assert_eq!(gpus[0].temperature, Some(55));
        assert_eq!(gpus[0].utilization, Some(70.0));
        assert_eq!(gpus[0].power.as_deref(), Some("240W / 355W"));
    }

    #[test]
    fn filters_non_finite_drm_values() {
        let raw = "__SBM_GPU_BEGIN__\nvendor=amd\nid=0\nname=AMD\nusage=NaN\npower_microwatts=inf\n__SBM_GPU_END__";
        let gpus = parse_linux_drm(raw);
        assert_eq!(gpus.len(), 1);
        assert_eq!(gpus[0].utilization, None);
        assert_eq!(gpus[0].power, None);
    }
}
