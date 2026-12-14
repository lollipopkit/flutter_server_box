//! Standalone `lk.battery` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency. Exports:
//! - `probes.spec` / `probes.parse`: Slow-tier battery probes across Linux,
//!   macOS, and Windows publishing `plugin.lk.battery.*` metrics.
//! - `ui.card`: Compact battery level & state summary card with sparkline;
//!   automatically returns `UiNode::Hidden` when the host has no batteries.
//! - `ui.spec` / `ui.action`: Reactive battery detail page with charge history
//!   chart and per-battery status list.

pub mod model;

use model::{BatteryItem, BatteryStatus};
#[cfg(target_arch = "wasm32")]
use model::summarize;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiChartSeries, UiDerived, UiDerivedOp, UiHeaderAction, UiNode,
    UiSpec, UiTone,
};
use serde_json::{Value, json};

const MAX_UI_BATTERIES: usize = 32;
#[cfg(target_arch = "wasm32")]
const MAX_METRIC_BATTERIES: usize = 16;
#[cfg(target_arch = "wasm32")]
const MAX_LABEL_BYTES: usize = 64;

fn patch_from(obj: Value) -> UiActionResult {
    let mut res = UiActionResult::new();
    if let Value::Object(map) = obj {
        for (k, v) in map {
            res.patch.insert(k, v);
        }
    }
    res
}

pub fn truncate_utf8(s: &str, max_bytes: usize) -> String {
    if s.len() <= max_bytes {
        return s.to_string();
    }
    let mut end = max_bytes.min(s.len());
    while end > 0 && !s.is_char_boundary(end) {
        end -= 1;
    }
    s[..end].to_string()
}

pub fn build_spec() -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::TimeSeriesChart {
                title: Some("Battery Charge".into()),
                series: vec![UiChartSeries {
                    label: "Charge".into(),
                    values: Vec::new(),
                    values_key: None,
                    metric_key: Some("plugin.lk.battery.percent".into()),
                    labels: Vec::new(),
                    tone: Some(UiTone::Success),
                }],
                window_secs: Some(3600),
                unit: Some("%".into()),
                y_max: Some(100.0),
                height: Some(150.0),
                area_fill: true,
            },
            UiNode::SectionHeader {
                label: "Batteries".into(),
                count_key: Some("rowCount".into()),
            },
            UiNode::ItemList {
                id: "battery_list".into(),
                items_key: "rows".into(),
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
                empty_text: Some("No batteries detected on this host".into()),
                empty_icon: Some("battery_full".into()),
            },
        ],
    );

    let mut spec = UiSpec::new(root);
    spec.init_action = Some("refresh".into());
    spec.refresh_action = Some("refresh".into());
    spec.header_actions = vec![UiHeaderAction {
        id: "refresh".into(),
        icon: "refresh".into(),
        label: "Refresh".into(),
        action: UiActionSpec::remote("refresh"),
    }];
    spec.initial_state.insert("rows".into(), json!([]));
    spec.initial_state.insert("rowCount".into(), json!("0"));
    spec.derived = vec![UiDerived {
        id: "rowCount".into(),
        source: "rows".into(),
        ops: vec![UiDerivedOp::Count],
    }];
    spec
}

pub fn battery_tone(pct: Option<f64>, status: Option<BatteryStatus>) -> UiTone {
    if matches!(status, Some(BatteryStatus::Charging | BatteryStatus::Full)) {
        return UiTone::Success;
    }
    match pct {
        Some(p) if p <= 15.0 => UiTone::Danger,
        Some(p) if p <= 30.0 => UiTone::Warning,
        Some(_) => UiTone::Success,
        None => UiTone::Neutral,
    }
}

pub fn build_rows(batteries: &[BatteryItem]) -> Vec<Value> {
    batteries
        .iter()
        .take(MAX_UI_BATTERIES)
        .enumerate()
        .map(|(i, b)| {
            let mut sub_parts = vec![b.status.label().to_string()];
            if let Some(c) = b.cycle {
                sub_parts.push(format!("{c} cycles"));
            }
            if let Some(t) = &b.tech {
                sub_parts.push(t.clone());
            }
            let badge = b
                .percent
                .map(|p| format!("{p}%"))
                .unwrap_or_else(|| "--".into());
            json!({
                "id": format!("bat:{i}"),
                "title": truncate_utf8(&b.name, 96),
                "subtitle": truncate_utf8(&sub_parts.join(" · "), 160),
                "badge": badge,
                "tag": b.status.label(),
                "meta": b.tech.clone().unwrap_or_default(),
            })
        })
        .collect()
}

pub fn build_refresh_patch(batteries: &[BatteryItem]) -> UiActionResult {
    patch_from(json!({
        "rows": build_rows(batteries),
    }))
}

pub fn build_card_node(
    count: usize,
    percent: Option<f64>,
    state_label: Option<&str>,
) -> UiNode {
    if count == 0 {
        return UiNode::Hidden;
    }
    let status = state_label.map(|s| BatteryStatus::parse_linux(Some(s)));
    let mut row = Vec::new();
    if let Some(p) = percent.filter(|v| v.is_finite()) {
        row.push(UiNode::Badge {
            text: format!("{p:.0}%"),
            text_key: None,
            icon: Some("battery_full".into()),
            tone: Some(battery_tone(Some(p), status)),
        });
    }
    let caption = match (count, state_label) {
        (1, Some(st)) if !st.is_empty() => st.to_string(),
        (n, Some(st)) if n > 1 && !st.is_empty() => format!("{n} batteries · {st}"),
        (1, _) => "1 battery".to_string(),
        (n, _) => format!("{n} batteries"),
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
                label: Some("Charge".into()),
                values: Vec::new(),
                values_key: None,
                metric_key: Some("plugin.lk.battery.percent".into()),
                labels: Vec::new(),
                window_secs: Some(3600),
                tone: Some(battery_tone(percent, status)),
                height: Some(28.0),
            },
        ],
    )
}

#[cfg(target_arch = "wasm32")]
mod guest {
    use super::*;

    wit_bindgen::generate!({
        world: "lk:battery/battery@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::lk::battery::{api, ui};
    use exports::sbm::app::probes;
    use sbm::app::{host, metrics};
    use sbm::app::types::Error;

    struct BatteryPlugin;

    fn probe_live_batteries() -> Result<Vec<BatteryItem>, Error> {
        let out = host::exec(model::LIVE_BATTERY_CMD, None)?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        let trimmed = stdout.trim();
        if trimmed.is_empty() {
            if out.status != 0 {
                // Fallback for native Windows hosts (`cmd.exe` rejects POSIX syntax).
                let win_out = host::exec(model::WINDOWS_BATTERY_CMD, None)?;
                let win_stdout = String::from_utf8_lossy(&win_out.stdout);
                let win_trimmed = win_stdout.trim();
                if win_trimmed.is_empty() {
                    if win_out.status != 0 {
                        return Err(Error::Internal("battery live probe failed".into()));
                    }
                    return Ok(Vec::new());
                }
                return Ok(model::parse_windows_batteries(win_trimmed));
            }
            return Ok(Vec::new());
        }
        if trimmed.starts_with('{') || trimmed.starts_with('[') {
            return Ok(model::parse_windows_batteries(trimmed));
        }
        if trimmed.contains("POWER_SUPPLY_") {
            return Ok(model::parse_linux_batteries(&stdout));
        }
        Ok(model::parse_darwin_pmset(&stdout))
    }

    fn publish_batteries(batteries: &[BatteryItem]) -> Result<(), Error> {
        let (count, pct, status) = summarize(batteries);
        let mut samples = Vec::new();
        samples.push(metrics::MetricSample {
            key: "plugin.lk.battery.count".into(),
            labels: Vec::new(),
            value: metrics::MetricValue::Gauge(count as f64),
            ts_ms: 0,
            unit: None,
        });
        if let Some(p) = pct {
            samples.push(metrics::MetricSample {
                key: "plugin.lk.battery.percent".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::Gauge(p),
                ts_ms: 0,
                unit: Some("%".into()),
            });
        }
        if let Some(st) = status {
            samples.push(metrics::MetricSample {
                key: "plugin.lk.battery.state".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::State(st.label().into()),
                ts_ms: 0,
                unit: None,
            });
        }
        for (i, b) in batteries.iter().take(MAX_METRIC_BATTERIES).enumerate() {
            if let Some(p) = b.percent {
                let name = if b.name.is_empty() {
                    format!("bat{i}")
                } else {
                    truncate_utf8(&b.name, MAX_LABEL_BYTES)
                };
                samples.push(metrics::MetricSample {
                    key: "plugin.lk.battery.charge".into(),
                    labels: vec![("name".into(), name)],
                    value: metrics::MetricValue::Gauge(p as f64),
                    ts_ms: 0,
                    unit: Some("%".into()),
                });
            }
        }
        metrics::publish(&samples)
    }

    impl api::Guest for BatteryPlugin {
        fn get_batteries() -> Result<String, Error> {
            let bats = probe_live_batteries()?;
            let _ = publish_batteries(&bats);
            serde_json::to_string(&bats).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl ui::Guest for BatteryPlugin {
        fn spec() -> Result<String, Error> {
            build_spec()
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, _payload: String) -> Result<String, Error> {
            let res = match action_id.as_str() {
                "refresh" => {
                    let bats = probe_live_batteries()?;
                    let _ = publish_batteries(&bats);
                    build_refresh_patch(&bats)
                }
                _ => UiActionResult::new(),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            if let Ok(samples) = metrics::query_latest("plugin.lk.battery.") {
                let count_sample = samples.iter().find_map(|s| {
                    if s.key == "plugin.lk.battery.count"
                        && let metrics::MetricValue::Gauge(v) = s.value
                    {
                        Some((v.max(0.0).round() as usize, s.ts_ms))
                    } else {
                        None
                    }
                });
                if let Some((count, batch_ts)) = count_sample {
                    if count == 0 {
                        return serde_json::to_string(&UiNode::Hidden)
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let mut percent: Option<f64> = None;
                    let mut state_label: Option<String> = None;
                    for s in &samples {
                        if s.ts_ms < batch_ts {
                            continue;
                        }
                        match (&s.key[..], &s.value) {
                            ("plugin.lk.battery.percent", metrics::MetricValue::Gauge(v))
                                if v.is_finite() =>
                            {
                                percent = Some(*v);
                            }
                            ("plugin.lk.battery.state", metrics::MetricValue::State(st)) => {
                                state_label = Some(st.clone());
                            }
                            _ => {}
                        }
                    }
                    let node = build_card_node(count, percent, state_label.as_deref());
                    return serde_json::to_string(&node)
                        .map_err(|e| Error::Internal(e.to_string()));
                }
            }

            let Ok(bats) = probe_live_batteries() else {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };
            let _ = publish_batteries(&bats);
            let (count, pct, status) = summarize(&bats);
            let node = build_card_node(count, pct, status.map(BatteryStatus::label));
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl probes::Guest for BatteryPlugin {
        fn spec() -> Result<Vec<probes::ProbeDef>, Error> {
            Ok(vec![
                probes::ProbeDef {
                    id: "battery-linux".into(),
                    os: vec!["linux".into()],
                    source: probes::ProbeSource::ExecCmd(model::LINUX_BATTERY_CMD.into()),
                    tier: probes::ProbeTier::Slow,
                    priority: 75,
                    dedup_key: Some("linux:power-supply".into()),
                    requires_root: false,
                    timeout_ms: 3000,
                },
                probes::ProbeDef {
                    id: "battery-darwin".into(),
                    os: vec!["darwin".into()],
                    source: probes::ProbeSource::ExecCmd(model::DARWIN_BATTERY_CMD.into()),
                    tier: probes::ProbeTier::Slow,
                    priority: 75,
                    dedup_key: Some("darwin:pmset-batt".into()),
                    requires_root: false,
                    timeout_ms: 3000,
                },
                probes::ProbeDef {
                    id: "battery-win".into(),
                    os: vec!["windows".into()],
                    source: probes::ProbeSource::ExecCmd(model::WINDOWS_BATTERY_CMD.into()),
                    tier: probes::ProbeTier::Slow,
                    priority: 75,
                    dedup_key: Some("windows:wmi-battery".into()),
                    requires_root: false,
                    timeout_ms: 4000,
                },
            ])
        }

        fn parse(results: Vec<probes::ProbeResult>) -> Result<(), Error> {
            let mut bats = Vec::new();
            let mut saw_ok = false;
            let mut saw_failed = false;
            for item in results {
                match item.payload {
                    probes::ProbePayload::CmdOutput(out) => {
                        saw_ok = true;
                        let stdout = String::from_utf8_lossy(&out.stdout);
                        match item.probe_id.as_str() {
                            "battery-linux" => bats.extend(model::parse_linux_batteries(&stdout)),
                            "battery-darwin" => bats.extend(model::parse_darwin_pmset(&stdout)),
                            "battery-win" => bats.extend(model::parse_windows_batteries(&stdout)),
                            _ => {}
                        }
                    }
                    probes::ProbePayload::Failed(_) => saw_failed = true,
                    probes::ProbePayload::Files(_) => {}
                }
            }
            if !saw_ok || saw_failed {
                return Ok(());
            }
            publish_batteries(&bats)
        }
    }

    export!(BatteryPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spec_roundtrips_and_card_hides_when_absent() {
        let json_str = build_spec().to_json().expect("spec json");
        let parsed: Value = serde_json::from_str(&json_str).expect("valid json");
        assert_eq!(parsed["initAction"], "refresh");
        assert_eq!(build_card_node(0, Some(80.0), Some("Charging")), UiNode::Hidden);
        assert_ne!(build_card_node(1, Some(80.0), Some("Charging")), UiNode::Hidden);
    }
}
