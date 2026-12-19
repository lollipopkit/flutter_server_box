//! Standalone `serverbox.gpu` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency. Exports:
//! - `probes.spec` / `probes.parse`: Medium-tier NVIDIA, AMD, and Intel GPU
//!   probes publishing `plugin.serverbox.gpu.*` metrics (persisted in per-plugin store
//!   on Monitor; live-only on SSH).
//! - `ui.card`: Compact GPU utilization & temperature summary card with
//!   sparkline; automatically returns `UiNode::Hidden` when the host has no GPUs.
//! - `ui.spec` / `ui.action`: Reactive GPU detail page with history charts,
//!   vendor filters, GPU list, and per-GPU detail/process inspector sheet.

pub mod model;

use model::GpuItem;
#[cfg(target_arch = "wasm32")]
use model::summarize;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiChartSeries, UiDerived, UiDerivedOp, UiEffect, UiHeaderAction,
    UiNode, UiOption, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

const MAX_UI_GPUS: usize = 64;
const MAX_UI_PROCS: usize = 64;
#[cfg(target_arch = "wasm32")]
const MAX_METRIC_GPUS: usize = 16;
#[cfg(target_arch = "wasm32")]
const MAX_LABEL_BYTES: usize = 64;

fn patch_from(obj: Value) -> UiActionResult {
    UiActionResult::from_object(obj)
}

pub use sbm_plugin_sdk::text::truncate_utf8;

pub fn build_spec(lang: Lang) -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::TimeSeriesChart {
                title: Some(pick_zh_tw(lang, "GPU Utilization", "GPU 利用率", "GPU 使用率").into()),
                series: vec![UiChartSeries {
                    label: pick_zh_tw(lang, "Peak Load", "峰值负载", "峰值負載").into(),
                    values: Vec::new(),
                    values_key: None,
                    metric_key: Some("plugin.serverbox.gpu.max_util".into()),
                    labels: Vec::new(),
                    tone: Some(UiTone::Info),
                }],
                window_secs: Some(3600),
                unit: Some("%".into()),
                y_max: Some(100.0),
                height: Some(150.0),
                area_fill: true,
            },
            UiNode::TimeSeriesChart {
                title: Some(pick_zh_tw(lang, "GPU Temperature", "GPU 温度", "GPU 溫度").into()),
                series: vec![UiChartSeries {
                    label: pick_zh_tw(lang, "Peak Temp", "最高温度", "最高溫度").into(),
                    values: Vec::new(),
                    values_key: None,
                    metric_key: Some("plugin.serverbox.gpu.max_temp".into()),
                    labels: Vec::new(),
                    tone: Some(UiTone::Warning),
                }],
                window_secs: Some(3600),
                unit: Some("°C".into()),
                y_max: None,
                height: Some(140.0),
                area_fill: true,
            },
            UiNode::SearchBar {
                id: "gpu_search".into(),
                bind: "query".into(),
                placeholder: Some(
                    pick_zh_tw(
                        lang,
                        "Filter GPUs by name, vendor, or PCI id...",
                        "按名称、厂商或 PCI ID 筛选 GPU...",
                        "依名稱、廠商或 PCI ID 篩選 GPU...",
                    )
                    .into(),
                ),
            },
            UiNode::ChipGroup {
                id: "gpu_vendor".into(),
                selected: vec!["all".into()],
                bind: Some("vendorFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("nvidia", "NVIDIA"),
                    UiOption::new("amd", "AMD"),
                    UiOption::new("intel", "Intel"),
                ],
                action: None,
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "Accelerators", "加速器", "加速器").into(),
                count_key: Some("filteredCount".into()),
            },
            UiNode::ItemList {
                id: "gpu_list".into(),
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
                row_action: Some(
                    UiActionSpec::remote("inspect_gpu")
                        .with_from_row("id", "id")
                        .with_send_keys(["rawGpusJson"]),
                ),
                menu_actions: Vec::new(),
                empty_text: Some(
                    pick_zh_tw(
                        lang,
                        "No GPUs detected on this host",
                        "此主机未检测到 GPU",
                        "此主機未偵測到 GPU",
                    )
                    .into(),
                ),
                empty_icon: Some("memory".into()),
            },
        ],
    );

    let inspect_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "GPU Details", "GPU 详情", "GPU 詳情").into(),
        body: UiNode::column(
            8.0,
            vec![
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("sheetTitle".into()),
                    style: Some("title".into()),
                    monospace: false,
                    tone: None,
                },
                UiNode::ItemList {
                    id: "gpu_facts".into(),
                    items_key: "sheetFacts".into(),
                    item_key: "id".into(),
                    title_field: "k".into(),
                    subtitle_field: None,
                    subtitle_prefix: None,
                    subtitle_monospace: false,
                    badge_field: Some("v".into()),
                    tag_field: None,
                    meta_field: None,
                    enabled_field: None,
                    toggle_action: None,
                    row_action: None,
                    menu_actions: Vec::new(),
                    empty_text: Some(
                        pick_zh_tw(
                            lang,
                            "No telemetry available",
                            "暂无遥测数据",
                            "暫無遙測資料",
                        )
                        .into(),
                    ),
                    empty_icon: None,
                },
                UiNode::SectionHeader {
                    label: pick_zh_tw(lang, "GPU Processes", "GPU 进程", "GPU 處理程序").into(),
                    count_key: Some("sheetProcCount".into()),
                },
                UiNode::ItemList {
                    id: "gpu_procs".into(),
                    items_key: "sheetProcs".into(),
                    item_key: "id".into(),
                    title_field: "title".into(),
                    subtitle_field: Some("subtitle".into()),
                    subtitle_prefix: None,
                    subtitle_monospace: true,
                    badge_field: Some("badge".into()),
                    tag_field: None,
                    meta_field: None,
                    enabled_field: None,
                    toggle_action: None,
                    row_action: None,
                    menu_actions: Vec::new(),
                    empty_text: Some(
                        pick_zh_tw(
                            lang,
                            "No active GPU processes",
                            "暂无活跃 GPU 进程",
                            "暫無作用中 GPU 處理程序",
                        )
                        .into(),
                    ),
                    empty_icon: None,
                },
            ],
        ),
        submit_action: None,
        submit_label: None,
        destructive: false,
    };

    let mut spec = UiSpec::new(root);
    spec.init_action = Some("refresh".into());
    spec.refresh_action = Some("refresh".into());
    spec.header_actions = vec![UiHeaderAction {
        id: "refresh".into(),
        icon: "refresh".into(),
        label: pick_zh_tw(lang, "Refresh", "刷新", "重新整理").into(),
        action: UiActionSpec::remote("refresh"),
    }];
    spec.initial_state.insert("query".into(), json!(""));
    spec.initial_state.insert("vendorFilter".into(), json!("all"));
    spec.initial_state.insert("rows".into(), json!([]));
    spec.initial_state.insert("rawGpusJson".into(), json!("[]"));
    spec.initial_state.insert("sheetTitle".into(), json!(""));
    spec.initial_state.insert("sheetFacts".into(), json!([]));
    spec.initial_state.insert("sheetProcs".into(), json!([]));
    spec.initial_state.insert("sheetProcCount".into(), json!("0"));
    spec.sheets.insert("gpu_detail".into(), inspect_sheet);
    spec.derived = vec![
        UiDerived {
            id: "filteredRows".into(),
            source: "rows".into(),
            ops: vec![
                UiDerivedOp::FilterEq {
                    field: "vendor".into(),
                    value: None,
                    value_key: Some("vendorFilter".into()),
                    ignore_values: vec!["all".into()],
                },
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec!["title".into(), "subtitle".into(), "tag".into(), "vendor".into()],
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

pub fn gpu_tone(util: Option<f64>, temp: Option<i64>) -> UiTone {
    if temp.is_some_and(|t| t >= 85) || util.is_some_and(|u| u >= 95.0) {
        UiTone::Danger
    } else if temp.is_some_and(|t| t >= 75) || util.is_some_and(|u| u >= 80.0) {
        UiTone::Warning
    } else {
        UiTone::Success
    }
}

pub fn build_rows(gpus: &[GpuItem]) -> Vec<Value> {
    gpus.iter()
        .take(MAX_UI_GPUS)
        .map(|g| {
            let mut parts = Vec::new();
            if let Some(m) = &g.memory {
                parts.push(format!("VRAM {} / {} {}", m.used, m.total, m.unit));
            }
            if let Some(p) = &g.power {
                parts.push(p.clone());
            }
            if let Some(f) = g.fan_speed {
                let unit = if g.vendor == "nvidia" { "%" } else { " RPM" };
                parts.push(format!("Fan {f}{unit}"));
            }
            if let Some(c) = g.clock_speed {
                parts.push(format!("{c} MHz"));
            }
            let badge = match (g.utilization, g.temperature) {
                (Some(u), Some(t)) => format!("{u:.0}% · {t}°C"),
                (Some(u), None) => format!("{u:.0}%"),
                (None, Some(t)) => format!("{t}°C"),
                (None, None) => g.vendor.to_uppercase(),
            };
            json!({
                "id": truncate_utf8(&g.id, 64),
                "title": truncate_utf8(&g.name, 96),
                "subtitle": truncate_utf8(&parts.join(" · "), 160),
                "badge": truncate_utf8(&badge, 48),
                "tag": truncate_utf8(&g.vendor.to_uppercase(), 16),
                "meta": truncate_utf8(&g.id, 48),
                "vendor": g.vendor.to_ascii_lowercase(),
            })
        })
        .collect()
}

pub fn build_refresh_patch(gpus: &[GpuItem]) -> UiActionResult {
    let bounded: Vec<GpuItem> = gpus
        .iter()
        .take(MAX_UI_GPUS)
        .map(|g| {
            let mut item = g.clone();
            if let Some(mem) = &mut item.memory
                && mem.processes.len() > MAX_UI_PROCS
            {
                mem.processes.truncate(MAX_UI_PROCS);
            }
            item
        })
        .collect();
    let raw_json = serde_json::to_string(&bounded).unwrap_or_else(|_| "[]".into());
    patch_from(json!({
        "rows": build_rows(&bounded),
        "rawGpusJson": raw_json,
    }))
}

pub fn build_inspect_patch(payload: &Value) -> UiActionResult {
    let target_id = payload
        .get("id")
        .and_then(Value::as_str)
        .or_else(|| {
            payload
                .get("item")
                .and_then(|i| i.get("id"))
                .and_then(Value::as_str)
        })
        .unwrap_or("");
    let gpus: Vec<GpuItem> = payload
        .get("rawGpusJson")
        .and_then(Value::as_str)
        .or_else(|| {
            payload
                .get("state")
                .and_then(|s| s.get("rawGpusJson"))
                .and_then(Value::as_str)
        })
        .and_then(|raw| serde_json::from_str(raw).ok())
        .unwrap_or_default();
    let Some(gpu) = gpus
        .iter()
        .find(|g| g.id == target_id || truncate_utf8(&g.id, 64) == target_id)
        .or_else(|| gpus.first())
    else {
        return UiActionResult::new();
    };
    let mut facts = Vec::new();
    let mut push_fact = |idx: usize, k: &str, v: String| {
        facts.push(json!({
            "id": format!("f{idx}"),
            "k": k,
            "v": truncate_utf8(&v, 96),
        }));
    };
    push_fact(0, "Vendor", gpu.vendor.to_uppercase());
    push_fact(1, "ID", gpu.id.clone());
    if let Some(u) = gpu.utilization {
        push_fact(2, "Utilization", format!("{u:.1}%"));
    }
    if let Some(t) = gpu.temperature {
        push_fact(3, "Temperature", format!("{t}°C"));
    }
    if let Some(m) = &gpu.memory {
        push_fact(4, "Memory", format!("{} / {} {}", m.used, m.total, m.unit));
    }
    if let Some(p) = &gpu.power {
        push_fact(5, "Power", p.clone());
    }
    if let Some(f) = gpu.fan_speed {
        let unit = if gpu.vendor == "nvidia" { "%" } else { " RPM" };
        push_fact(6, "Fan", format!("{f}{unit}"));
    }
    if let Some(c) = gpu.clock_speed {
        push_fact(7, "Clock", format!("{c} MHz"));
    }

    let procs: Vec<Value> = gpu
        .memory
        .as_ref()
        .map(|m| {
            m.processes
                .iter()
                .take(MAX_UI_PROCS)
                .enumerate()
                .map(|(i, p)| {
                    let title = if p.name.is_empty() {
                        format!("PID {}", p.pid)
                    } else {
                        p.name.clone()
                    };
                    let subtitle = if p.name.is_empty() {
                        String::new()
                    } else {
                        format!("PID {}", p.pid)
                    };
                    let badge = if p.memory > 0 {
                        format!("{} {}", p.memory, m.unit)
                    } else {
                        "--".into()
                    };
                    json!({
                        "id": format!("p{i}:{}", p.pid),
                        "title": truncate_utf8(&title, 96),
                        "subtitle": subtitle,
                        "badge": badge,
                    })
                })
                .collect()
        })
        .unwrap_or_default();

    patch_from(json!({
        "sheetTitle": truncate_utf8(&gpu.name, 96),
        "sheetFacts": facts,
        "sheetProcCount": procs.len().to_string(),
        "sheetProcs": procs,
    }))
    .effect(UiEffect::OpenSheet {
        sheet: "gpu_detail".into(),
    })
}

pub fn build_card_node(
    count: usize,
    max_util: Option<f64>,
    max_temp: Option<f64>,
    vram_pct: Option<f64>,
    lang: Lang,
) -> UiNode {
    if count == 0 {
        return UiNode::Hidden;
    }
    let mut row = Vec::new();
    if let Some(u) = max_util.filter(|v| v.is_finite()) {
        row.push(UiNode::Badge {
            text: format!("{u:.0}%"),
            text_key: None,
            icon: Some("memory".into()),
            tone: Some(gpu_tone(Some(u), max_temp.map(|t| t.round() as i64))),
        });
    }
    if let Some(t) = max_temp.filter(|v| v.is_finite()) {
        row.push(UiNode::Badge {
            text: format!("{t:.0}°C"),
            text_key: None,
            icon: Some("thermostat".into()),
            tone: Some(gpu_tone(None, Some(t.round() as i64))),
        });
    }
    let mut caption = if count == 1 {
        "1 GPU".to_string()
    } else {
        format!("{count} GPUs")
    };
    if let Some(vp) = vram_pct.filter(|v| v.is_finite()) {
        caption.push_str(&format!(" · VRAM {vp:.0}%"));
    }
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
                label: Some(pick_zh_tw(lang, "Load", "负载", "負載").into()),
                values: Vec::new(),
                values_key: None,
                metric_key: Some("plugin.serverbox.gpu.max_util".into()),
                labels: Vec::new(),
                window_secs: Some(300),
                tone: Some(gpu_tone(max_util, max_temp.map(|t| t.round() as i64))),
                height: Some(28.0),
            },
        ],
    )
}

#[cfg(target_arch = "wasm32")]
mod guest {
    use super::*;

    wit_bindgen::generate!({
        world: "serverbox:gpu/gpu@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::gpu::api;
    use exports::sbm::app::{probes, ui};
    use sbm::app::{metrics, shell};
    use sbm::app::types::{Error, Os};

    struct GpuPlugin;

    fn probe_live_gpus() -> Result<Vec<GpuItem>, Error> {
        let out = shell::exec(model::LIVE_GPU_CMD, None)?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        if stdout.contains("__SBM_NV_BEGIN__") {
            return Ok(model::parse_combined_live(&stdout));
        }
        // Fallback for native Windows hosts (`cmd.exe` rejects POSIX syntax).
        let win_out = shell::exec(model::WINDOWS_LIVE_GPU_CMD, None)?;
        let win_stdout = String::from_utf8_lossy(&win_out.stdout);
        if !win_stdout.contains("__SBM_NV_BEGIN__") {
            return Err(Error::Internal("gpu live probe failed".into()));
        }
        Ok(model::parse_combined_live(&win_stdout))
    }

    fn publish_gpus(gpus: &[GpuItem]) -> Result<(), Error> {
        let (count, max_util, max_temp, vram_pct) = summarize(gpus);
        let mut samples = Vec::new();
        samples.push(metrics::MetricSample {
            key: "plugin.serverbox.gpu.count".into(),
            labels: Vec::new(),
            value: metrics::MetricValue::Gauge(count as f64),
            ts_ms: 0,
            unit: None,
        });
        if let Some(u) = max_util {
            samples.push(metrics::MetricSample {
                key: "plugin.serverbox.gpu.max_util".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::Gauge(u),
                ts_ms: 0,
                unit: Some("%".into()),
            });
        }
        if let Some(t) = max_temp {
            samples.push(metrics::MetricSample {
                key: "plugin.serverbox.gpu.max_temp".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::Gauge(t),
                ts_ms: 0,
                unit: Some("°C".into()),
            });
        }
        if let Some(vp) = vram_pct {
            samples.push(metrics::MetricSample {
                key: "plugin.serverbox.gpu.vram_used_pct".into(),
                labels: Vec::new(),
                value: metrics::MetricValue::Gauge(vp),
                ts_ms: 0,
                unit: Some("%".into()),
            });
        }
        for gpu in gpus.iter().take(MAX_METRIC_GPUS) {
            let gid = truncate_utf8(&gpu.id, MAX_LABEL_BYTES);
            if let Some(u) = gpu.utilization.filter(|v| v.is_finite()) {
                samples.push(metrics::MetricSample {
                    key: "plugin.serverbox.gpu.util".into(),
                    labels: vec![("gpu".into(), gid.clone())],
                    value: metrics::MetricValue::Gauge(u),
                    ts_ms: 0,
                    unit: Some("%".into()),
                });
            }
            if let Some(t) = gpu.temperature {
                samples.push(metrics::MetricSample {
                    key: "plugin.serverbox.gpu.temp".into(),
                    labels: vec![("gpu".into(), gid.clone())],
                    value: metrics::MetricValue::Gauge(t as f64),
                    ts_ms: 0,
                    unit: Some("°C".into()),
                });
            }
            if let Some(w) = gpu.power.as_deref().and_then(model::power_draw_watts) {
                samples.push(metrics::MetricSample {
                    key: "plugin.serverbox.gpu.power_w".into(),
                    labels: vec![("gpu".into(), gid)],
                    value: metrics::MetricValue::Gauge(w),
                    ts_ms: 0,
                    unit: Some("W".into()),
                });
            }
        }
        metrics::publish(&samples)
    }

    impl api::Guest for GpuPlugin {
        fn get_gpus() -> Result<String, Error> {
            let gpus = probe_live_gpus()?;
            let _ = publish_gpus(&gpus);
            serde_json::to_string(&gpus).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl ui::Guest for GpuPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(Lang::from_tag(&sbm::app::host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload_json: String) -> Result<String, Error> {
            let payload: Value =
                serde_json::from_str(&payload_json).unwrap_or(Value::Object(Default::default()));
            let res = match action_id.as_str() {
                "refresh" => {
                    let gpus = probe_live_gpus()?;
                    let _ = publish_gpus(&gpus);
                    build_refresh_patch(&gpus)
                }
                "inspect_gpu" => build_inspect_patch(&payload),
                _ => UiActionResult::new(),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            if let Ok(samples) = metrics::query_latest("plugin.serverbox.gpu.") {
                let count_sample = samples.iter().find_map(|s| {
                    if s.key == "plugin.serverbox.gpu.count"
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
                    let mut max_util: Option<f64> = None;
                    let mut max_temp: Option<f64> = None;
                    let mut vram_pct: Option<f64> = None;
                    for s in &samples {
                        if s.ts_ms < batch_ts {
                            continue;
                        }
                        let metrics::MetricValue::Gauge(v) = s.value else {
                            continue;
                        };
                        if !v.is_finite() {
                            continue;
                        }
                        match s.key.as_str() {
                            "plugin.serverbox.gpu.max_util" => max_util = Some(v),
                            "plugin.serverbox.gpu.max_temp" => max_temp = Some(v),
                            "plugin.serverbox.gpu.vram_used_pct" => vram_pct = Some(v),
                            _ => {}
                        }
                    }
                    let node = build_card_node(
                count,
                max_util,
                max_temp,
                vram_pct,
                Lang::from_tag(&sbm::app::host::locale()),
            );
                    return serde_json::to_string(&node)
                        .map_err(|e| Error::Internal(e.to_string()));
                }
            }

            let Ok(gpus) = probe_live_gpus() else {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };
            let _ = publish_gpus(&gpus);
            let (count, max_util, max_temp, vram_pct) = summarize(&gpus);
            let node = build_card_node(
                count,
                max_util,
                max_temp,
                vram_pct,
                Lang::from_tag(&sbm::app::host::locale()),
            );
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl probes::Guest for GpuPlugin {
        fn spec() -> Result<Vec<probes::ProbeDef>, Error> {
            Ok(vec![
                probes::ProbeDef {
                    id: "nvidia-linux".into(),
                    os: vec![Os::Linux],
                    source: probes::ProbeSource::ExecCmd(model::LINUX_NVIDIA_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 95,
                    dedup_key: Some("linux:nvidia-smi".into()),
                    requires_root: false,
                    timeout_ms: 4000,
                },
                probes::ProbeDef {
                    id: "drm-linux".into(),
                    os: vec![Os::Linux],
                    source: probes::ProbeSource::ExecCmd(model::LINUX_DRM_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 90,
                    dedup_key: Some("linux:drm-gpu".into()),
                    requires_root: false,
                    timeout_ms: 5000,
                },
                probes::ProbeDef {
                    id: "nvidia-win".into(),
                    os: vec![Os::Windows],
                    source: probes::ProbeSource::ExecCmd(model::WINDOWS_NVIDIA_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 95,
                    dedup_key: Some("windows:nvidia-smi".into()),
                    requires_root: false,
                    timeout_ms: 5000,
                },
                probes::ProbeDef {
                    id: "amd-win".into(),
                    os: vec![Os::Windows],
                    source: probes::ProbeSource::ExecCmd(model::WINDOWS_AMD_CMD.into()),
                    tier: probes::ProbeTier::Medium,
                    priority: 90,
                    dedup_key: Some("windows:amd-smi".into()),
                    requires_root: false,
                    timeout_ms: 5000,
                },
            ])
        }

        fn parse(results: Vec<probes::ProbeResult>) -> Result<(), Error> {
            let mut gpus = Vec::new();
            let mut saw_ok = false;
            let mut saw_failed = false;
            for item in results {
                match item.payload {
                    probes::ProbePayload::CmdOutput(out) => {
                        saw_ok = true;
                        let stdout = String::from_utf8_lossy(&out.stdout);
                        match item.probe_id.as_str() {
                            "nvidia-linux" | "nvidia-win" => {
                                gpus.extend(model::parse_nvidia_xml(&stdout));
                            }
                            "drm-linux" => gpus.extend(model::parse_linux_drm(&stdout)),
                            "amd-win" => gpus.extend(model::parse_amd_json(&stdout)),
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
            publish_gpus(&gpus)
        }
    }

    export!(GpuPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spec_roundtrips_and_card_hides_when_absent() {
        let json_str = build_spec(Lang::En).to_json().expect("spec json");
        let parsed: Value = serde_json::from_str(&json_str).expect("valid json");
        assert_eq!(parsed["initAction"], "refresh");
        assert_eq!(build_card_node(0, Some(90.0), Some(70.0), None, Lang::En), UiNode::Hidden);
        assert_ne!(build_card_node(1, Some(45.0), Some(60.0), Some(30.0), Lang::En), UiNode::Hidden);
        assert!(build_spec(Lang::Zh).to_json().expect("zh spec").contains("GPU 利用率"));
        assert!(build_spec(Lang::ZhTw).to_json().expect("zh-tw spec").contains("GPU 使用率"));
    }

    #[test]
    fn inspect_gpu_reads_top_level_payload_and_opens_sheet() {
        let gpus = vec![GpuItem {
            id: "0000:01:00.0".into(),
            vendor: "nvidia".into(),
            name: "RTX 4090".into(),
            utilization: Some(50.0),
            temperature: Some(62),
            power: Some("220 W".into()),
            memory: None,
            fan_speed: Some(40),
            clock_speed: Some(2100),
        }];
        let refresh = build_refresh_patch(&gpus);
        let raw_json = refresh.patch.get("rawGpusJson").unwrap().clone();
        let inspect = build_inspect_patch(&json!({
            "id": "0000:01:00.0",
            "rawGpusJson": raw_json,
        }));
        assert_eq!(
            inspect.patch.get("sheetTitle").and_then(Value::as_str),
            Some("RTX 4090")
        );
        assert!(inspect
            .effects
            .iter()
            .any(|e| matches!(e, UiEffect::OpenSheet { sheet } if sheet == "gpu_detail")));
    }
}
