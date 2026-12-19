//! Standalone `serverbox.sensors` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies: collects Linux `lm-sensors` and Windows WMI
//! `Win32_TemperatureProbe` readings via host-orchestrated probes, publishes
//! numeric temperature series (`plugin.serverbox.sensors.*`), auto-hides `card()` on
//! hosts without hardware sensors, and renders a reactive sensor explorer with
//! multi-day history charts on Monitor-backed hosts.

pub mod model;

use model::SensorChip;
#[cfg(target_arch = "wasm32")]
use model::{SensorKind, summarize};
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiChartSeries, UiDerived, UiDerivedOp, UiHeaderAction, UiNode,
    UiOption, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

#[cfg(target_arch = "wasm32")]
const MAX_METRIC_SENSORS: usize = 32;
#[cfg(target_arch = "wasm32")]
const SENSORS_PROBE_VER: f64 = 2.0;

fn patch_from(obj: Value) -> UiActionResult {
    UiActionResult::from_object(obj)
}

pub fn build_spec(lang: Lang) -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::TimeSeriesChart {
                title: Some(
                    pick_zh_tw(lang, "Peak Sensor Temperature", "最高传感器温度", "最高感測器溫度")
                        .into(),
                ),
                series: vec![UiChartSeries {
                    label: pick_zh_tw(lang, "Peak", "最高", "最高").into(),
                    values: Vec::new(),
                    values_key: None,
                    metric_key: Some("plugin.serverbox.sensors.max_temp".into()),
                    labels: Vec::new(),
                    tone: Some(UiTone::Warning),
                }],
                window_secs: Some(300),
                unit: Some("°C".into()),
                y_max: None,
                height: Some(150.0),
                area_fill: true,
            },
            UiNode::SearchBar {
                id: "sensors_search".into(),
                bind: "query".into(),
                placeholder: Some(
                    pick_zh_tw(
                        lang,
                        "Filter chips, adapters, or sensor labels...",
                        "筛选芯片、适配器或传感器名称...",
                        "篩選晶片、介面卡或感測器名稱...",
                    )
                    .into(),
                ),
            },
            UiNode::ChipGroup {
                id: "kind_filter".into(),
                selected: vec!["all".into()],
                bind: Some("kindFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("temp", pick_zh_tw(lang, "Temp", "温度", "溫度")),
                    UiOption::new("fan", pick_zh_tw(lang, "Fan", "风扇", "風扇")),
                    UiOption::new("power", pick_zh_tw(lang, "Power", "功耗", "功耗")),
                    UiOption::new("voltage", pick_zh_tw(lang, "Voltage", "电压", "電壓")),
                ],
                action: None,
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "Readings", "读数", "讀數").into(),
                count_key: Some("filteredCount".into()),
            },
            UiNode::ItemList {
                id: "sensors_list".into(),
                items_key: "filteredRows".into(),
                item_key: "id".into(),
                title_field: "title".into(),
                subtitle_field: Some("subtitle".into()),
                subtitle_prefix: None,
                subtitle_monospace: true,
                badge_field: Some("badge".into()),
                tag_field: Some("tag".into()),
                meta_field: Some("meta".into()),
                enabled_field: None,
                toggle_action: None,
                row_action: None,
                menu_actions: Vec::new(),
                empty_text: Some(
                    pick_zh_tw(
                        lang,
                        "No hardware sensors detected",
                        "未检测到硬件传感器",
                        "未偵測到硬體感測器",
                    )
                    .into(),
                ),
                empty_icon: Some("thermostat".into()),
            },
        ],
    );

    let mut spec = UiSpec::new(root);
    spec.init_action = Some("refresh".into());
    spec.refresh_action = Some("refresh".into());
    spec.header_actions = vec![UiHeaderAction {
        id: "refresh".into(),
        label: pick_zh_tw(lang, "Refresh", "刷新", "重新整理").into(),
        icon: "refresh".into(),
        action: UiActionSpec::remote("refresh"),
    }];
    spec.initial_state.insert("query".into(), json!(""));
    spec.initial_state.insert("kindFilter".into(), json!("all"));
    spec.initial_state.insert("rows".into(), json!([]));

    spec.derived = vec![
        UiDerived {
            id: "filteredRows".into(),
            source: "rows".into(),
            ops: vec![
                UiDerivedOp::FilterEq {
                    field: "kind".into(),
                    value: None,
                    value_key: Some("kindFilter".into()),
                    ignore_values: vec!["all".into()],
                },
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec![
                        "title".into(),
                        "subtitle".into(),
                        "tag".into(),
                        "meta".into(),
                    ],
                },
            ],
        },
        UiDerived {
            id: "filteredCount".into(),
            source: "filteredRows".into(),
            ops: vec![UiDerivedOp::Count],
        },
    ];
    spec
}

const MAX_UI_ROWS: usize = 500;
#[cfg(target_arch = "wasm32")]
const MAX_LABEL_BYTES: usize = 64;

/// Truncates a string to at most `max_bytes` UTF-8 bytes on a valid char boundary.
pub use sbm_plugin_sdk::text::truncate_utf8;

pub fn build_rows(chips: &[SensorChip]) -> Vec<Value> {
    let mut rows = Vec::new();
    for (ci, chip) in chips.iter().enumerate() {
        for (ri, r) in chip.readings.iter().enumerate() {
            if rows.len() >= MAX_UI_ROWS {
                return rows;
            }
            let primary = r.raw_value.split('(').next().unwrap_or(&r.raw_value).trim();
            let extra = r
                .raw_value
                .split_once('(')
                .map(|(_, rest)| format!("({rest}"))
                .unwrap_or_default();
            let subtitle = if extra.is_empty() {
                format!("{} · {}", chip.device, chip.adapter)
            } else {
                format!("{} · {extra}", chip.device)
            };
            rows.push(json!({
                "id": format!("{ci}:{ri}"),
                "title": truncate_utf8(&r.label, 96),
                "subtitle": truncate_utf8(&subtitle, 160),
                "badge": truncate_utf8(primary, 48),
                "tag": truncate_utf8(&chip.device, 64),
                "meta": r.kind.as_str(),
                "kind": r.kind.as_str(),
            }));
        }
    }
    rows
}

pub fn build_refresh_patch(chips: &[SensorChip]) -> UiActionResult {
    let rows = build_rows(chips);
    patch_from(json!({
        "rows": rows,
    }))
}

pub fn temp_tone(celsius: f64) -> UiTone {
    if celsius >= 85.0 {
        UiTone::Danger
    } else if celsius >= 70.0 {
        UiTone::Warning
    } else {
        UiTone::Success
    }
}

pub fn build_card_node(
    chip_count: usize,
    max_temp: Option<f64>,
    hottest_label: Option<&str>,
    lang: Lang,
) -> UiNode {
    if chip_count == 0 {
        return UiNode::Hidden;
    }
    let mut row = Vec::new();
    if let Some(t) = max_temp.filter(|v| v.is_finite()) {
        row.push(UiNode::Badge {
            text: format!("{t:.1}°C"),
            text_key: None,
            icon: Some("thermostat".into()),
            tone: Some(temp_tone(t)),
        });
    }
    let caption = match (chip_count, hottest_label) {
        (n, Some(lbl)) if n > 0 => match lang {
            Lang::Zh => format!("{n} 个芯片 · {lbl}"),
            Lang::ZhTw => format!("{n} 個晶片 · {lbl}"),
            _ => format!("{n} chips · {lbl}"),
        },
        (n, None) if n > 0 => match lang {
            Lang::Zh => format!("{n} 个传感器芯片"),
            Lang::ZhTw => format!("{n} 個感測器晶片"),
            _ => format!("{n} sensor chips"),
        },
        (_, Some(lbl)) => lbl.to_string(),
        _ => pick_zh_tw(lang, "Hardware sensors", "硬件传感器", "硬體感測器").to_string(),
    };
    row.push(UiNode::Text {
        text: caption,
        text_key: None,
        style: Some("caption".into()),
        monospace: false,
        tone: None,
    });
    UiNode::column(
        6.0,
        vec![
            UiNode::row(8.0, row),
            UiNode::Sparkline {
                label: Some(pick_zh_tw(lang, "Peak", "最高", "最高").into()),
                values: Vec::new(),
                values_key: None,
                metric_key: Some("plugin.serverbox.sensors.max_temp".into()),
                labels: Vec::new(),
                window_secs: Some(300),
                tone: max_temp.map(temp_tone),
                height: Some(28.0),
            },
        ],
    )
}

#[cfg(target_arch = "wasm32")]
mod guest {
    use super::*;

    wit_bindgen::generate!({
        world: "serverbox:sensors/sensors@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::sensors::api;
    use exports::sbm::app::{probes, ui};
    use sbm::app::{host, metrics, shell};
    use sbm::app::types::{Error, Os};

    fn current_lang() -> Lang {
        Lang::from_tag(&host::locale())
    }

    struct SensorsPlugin;

    fn probe_live_chips() -> Result<Vec<SensorChip>, Error> {
        let out = shell::exec(model::LIVE_SENSORS_CMD, None)?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        let trimmed = stdout.trim();
        if trimmed.is_empty() {
            return Ok(Vec::new());
        }
        if trimmed.starts_with('{') || trimmed.starts_with('[') {
            return Ok(model::parse_windows_probes(trimmed));
        }
        Ok(model::parse_lm_sensors(&stdout))
    }

    fn publish_chips(chips: &[SensorChip]) -> Result<(), Error> {
        let (chip_count, _, max_temp, _) = summarize(chips);
        let mut samples = Vec::new();
        samples.push(metrics::MetricSample {
            key: "plugin.serverbox.sensors.chip_count".into(),
            labels: Vec::new(),
            value: metrics::MetricValue::Gauge(chip_count as f64),
            ts_ms: 0,
            unit: None,
        });
        samples.push(metrics::MetricSample {
            key: "plugin.serverbox.sensors.probe_ver".into(),
            labels: Vec::new(),
            value: metrics::MetricValue::Gauge(SENSORS_PROBE_VER),
            ts_ms: 0,
            unit: None,
        });
        if let Some(mt) = max_temp {
            samples.push(metrics::MetricSample {
                key: "plugin.serverbox.sensors.max_temp".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::Gauge(mt),
                ts_ms: 0,
                unit: Some("°C".into()),
            });
        }
        let mut temp_readings: Vec<(&str, &str, f64)> = Vec::new();
        for chip in chips {
            for r in &chip.readings {
                if r.kind == SensorKind::Temp
                    && let Some(c) = r.celsius
                {
                    temp_readings.push((&chip.device, &r.label, c));
                }
            }
        }
        // Keep hottest sensors first so cardinality stays bounded.
        temp_readings.sort_by(|a, b| b.2.total_cmp(&a.2));
        for (chip, label, c) in temp_readings.into_iter().take(MAX_METRIC_SENSORS) {
            samples.push(metrics::MetricSample {
                key: "plugin.serverbox.sensors.temp".into(),
                labels: vec![
                    ("chip".into(), truncate_utf8(chip, MAX_LABEL_BYTES)),
                    ("sensor".into(), truncate_utf8(label, MAX_LABEL_BYTES)),
                ],
                value: metrics::MetricValue::Gauge(c),
                ts_ms: 0,
                unit: Some("°C".into()),
            });
        }
        metrics::publish(&samples)
    }

    impl api::Guest for SensorsPlugin {
        fn get_chips() -> Result<String, Error> {
            let chips = probe_live_chips()?;
            let _ = publish_chips(&chips);
            serde_json::to_string(&chips).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl ui::Guest for SensorsPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(current_lang())
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, _payload: String) -> Result<String, Error> {
            let res = match action_id.as_str() {
                "refresh" => {
                    let chips = probe_live_chips()?;
                    let _ = publish_chips(&chips);
                    build_refresh_patch(&chips)
                }
                _ => UiActionResult::new(),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            if let Ok(samples) = metrics::query_latest("plugin.serverbox.sensors.") {
                let chip_count_sample = samples.iter().find_map(|s| {
                    if s.key == "plugin.serverbox.sensors.chip_count"
                        && let metrics::MetricValue::Gauge(v) = s.value
                    {
                        Some((v.max(0.0).round() as usize, s.ts_ms))
                    } else {
                        None
                    }
                });
                if let Some((chip_count, batch_ts)) = chip_count_sample {
                    if chip_count == 0 {
                        // Only honor a cached 0 when it was written by the current probe
                        // version (which includes sysfs fallback), avoiding stale 0.2.0
                        // caches without repeatedly re-probing hosts that truly lack sensors.
                        let has_current_ver = samples.iter().any(|s| {
                            s.key == "plugin.serverbox.sensors.probe_ver"
                                && s.ts_ms >= batch_ts
                                && matches!(
                                    s.value,
                                    metrics::MetricValue::Gauge(v) if v >= SENSORS_PROBE_VER
                                )
                        });
                        if has_current_ver {
                            let node = UiNode::Hidden;
                            return serde_json::to_string(&node)
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    } else {
                        let mut max_temp: Option<f64> = None;
                        let mut hottest_label: Option<String> = None;
                        let mut hottest_temp = f64::NEG_INFINITY;
                        for s in &samples {
                            if s.ts_ms < batch_ts {
                                continue;
                            }
                            let val = match s.value {
                                metrics::MetricValue::Gauge(v) => v,
                                _ => continue,
                            };
                            match s.key.as_str() {
                                "plugin.serverbox.sensors.max_temp" if val.is_finite() => {
                                    max_temp = Some(val);
                                }
                                "plugin.serverbox.sensors.temp" if val.is_finite() && val > hottest_temp => {
                                    hottest_temp = val;
                                    let chip = s
                                        .labels
                                        .iter()
                                        .find(|(k, _)| k == "chip")
                                        .map(|(_, v)| v.as_str())
                                        .unwrap_or("");
                                    let sensor = s
                                        .labels
                                        .iter()
                                        .find(|(k, _)| k == "sensor")
                                        .map(|(_, v)| v.as_str())
                                        .unwrap_or("");
                                    if !chip.is_empty() && !sensor.is_empty() {
                                        hottest_label = Some(format!("{chip} · {sensor}"));
                                    }
                                }
                                _ => {}
                            }
                        }
                        let node = build_card_node(
                chip_count,
                max_temp,
                hottest_label.as_deref(),
                current_lang(),
            );
                        return serde_json::to_string(&node)
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                }
            }

            let Ok(chips) = probe_live_chips() else {
                // Do not cache transient SSH/exec errors as chip_count = 0.
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };
            let _ = publish_chips(&chips);
            let (chip_count, _, max_temp, hottest_label) = summarize(&chips);
            let node = build_card_node(
                chip_count,
                max_temp,
                hottest_label.as_deref(),
                current_lang(),
            );
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl probes::Guest for SensorsPlugin {
        fn spec() -> Result<Vec<probes::ProbeDef>, Error> {
            Ok(vec![
                probes::ProbeDef {
                    id: "lm-sensors".into(),
                    os: vec![Os::Linux],
                    source: probes::ProbeSource::ExecCmd(model::LINUX_SENSORS_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 90,
                    dedup_key: Some("linux:lm-sensors".into()),
                    requires_root: false,
                    timeout_ms: 4000,
                },
                probes::ProbeDef {
                    id: "win-sensors".into(),
                    os: vec![Os::Windows],
                    source: probes::ProbeSource::ExecCmd(model::WINDOWS_SENSORS_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 90,
                    dedup_key: Some("windows:wmi-temp-probe".into()),
                    requires_root: false,
                    timeout_ms: 5000,
                },
            ])
        }

        fn parse(results: Vec<probes::ProbeResult>) -> Result<(), Error> {
            for item in results {
                let probes::ProbePayload::CmdOutput(out) = item.payload else {
                    continue;
                };
                let stdout = String::from_utf8_lossy(&out.stdout);
                let chips = match item.probe_id.as_str() {
                    "lm-sensors" => model::parse_lm_sensors(&stdout),
                    "win-sensors" => model::parse_windows_probes(&stdout),
                    _ => continue,
                };
                publish_chips(&chips)?;
            }
            Ok(())
        }
    }

    export!(SensorsPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spec_roundtrips_and_card_hides_when_absent() {
        let spec = build_spec(Lang::En);
        let encoded = spec.to_json().unwrap();
        let decoded: UiSpec = serde_json::from_str(&encoded).unwrap();
        assert_eq!(decoded, spec);

        assert_eq!(build_card_node(0, None, None, Lang::En), UiNode::Hidden);
        assert_ne!(
            build_card_node(2, Some(54.0), Some("coretemp · Package id 0"), Lang::En),
            UiNode::Hidden
        );
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("最高传感器温度"));
        assert!(build_spec(Lang::ZhTw).to_json().unwrap().contains("最高感測器溫度"));
    }
}
