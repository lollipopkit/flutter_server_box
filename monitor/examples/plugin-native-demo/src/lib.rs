//! Cross-client reactive + declarative native UI plugin example.
//!
//! Demonstrates the standalone `sbm_plugin_sdk` (zero host crate dependencies):
//! - `ui.spec` + `ui.action`: reactive Host-managed store (Riverpod / Svelte 5),
//!   0ms local search/sort/tab switching, virtualized `DataTable`, modal sheets,
//!   confirm dialogs, and sparse `patch` + `effects` updates.
//! - `ui.card` / `ui.render` / `ui.on-event`: compact server card & legacy fallback.
//! - `api.ping` & `hooks.on-server-connected`: AI Agent & lifecycle hooks.

wit_bindgen::generate!({
    path: ["../../wit", "wit"],
    world: "example:native-demo/native-demo",
    generate_all,
});

use exports::example::native_demo::api::Guest as ApiGuest;
use exports::example::native_demo::hooks::Guest as HooksGuest;
use exports::example::native_demo::ui::Guest as UiGuest;
use sbm::app::host;
use sbm::app::types::Error;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiChartSeries, UiConfirmSpec, UiDataColumn, UiDerived,
    UiDerivedOp, UiHeatCell, UiNode, UiOption, UiSheetSpec, UiSpec, UiTone,
};
use serde_json::{Value, json};

struct NativeDemo;

const KEY_NOTE: &str = "note";
const KEY_COUNT: &str = "refresh_count";
const KEY_TAB: &str = "active_tab";
const KEY_LAST_SERVER: &str = "last_server";

fn read_count() -> u64 {
    host::kv_get(KEY_COUNT)
        .and_then(|raw| serde_json::from_str::<u64>(&raw).ok())
        .unwrap_or(0)
}

fn read_string(key: &str, default: &str) -> String {
    host::kv_get(key)
        .and_then(|raw| serde_json::from_str::<String>(&raw).ok())
        .unwrap_or_else(|| default.to_string())
}

fn read_status() -> (String, String, String, f64) {
    let status_val: Value = match host::status() {
        Ok(raw) => serde_json::from_str(&raw).unwrap_or_else(|_| json!({})),
        Err(_) => json!({}),
    };
    let host_name = status_val
        .get("server_name")
        .and_then(Value::as_str)
        .unwrap_or("unknown")
        .to_string();
    let uptime = status_val
        .get("uptime")
        .and_then(Value::as_str)
        .unwrap_or("-")
        .to_string();
    let cpu_num = status_val
        .get("cpu_usage")
        .and_then(Value::as_f64)
        .unwrap_or(0.0);
    let cpu = status_val
        .get("cpu_usage")
        .and_then(Value::as_f64)
        .map(|v| format!("{v:.1}%"))
        .unwrap_or_else(|| "-".into());
    (host_name, uptime, cpu, cpu_num)
}

fn snapshot_rows(host_name: &str, uptime: &str, cpu_num: f64, last_server: &str, count: u64) -> Value {
    json!([
        { "id": "host", "name": "Host", "group": "system", "value": host_name, "load": (cpu_num / 100.0).clamp(0.0, 1.0) },
        { "id": "cpu", "name": "CPU Usage", "group": "perf", "value": format!("{cpu_num:.1}%"), "load": (cpu_num / 100.0).clamp(0.0, 1.0) },
        { "id": "uptime", "name": "Uptime", "group": "system", "value": uptime, "load": 0.25 },
        { "id": "hook", "name": "Last Hook Server", "group": "hook", "value": last_server, "load": 0.1 },
        { "id": "refreshes", "name": "Refresh Count", "group": "perf", "value": count.to_string(), "load": ((count % 10) as f64) / 10.0 }
    ])
}

fn build_reactive_spec() -> Result<String, Error> {
    let (host_name, uptime, cpu, cpu_num) = read_status();
    let count = read_count();
    let note = read_string(KEY_NOTE, "");
    let last_server = read_string(KEY_LAST_SERVER, "-");

    let spec = UiSpec::new(UiNode::column(
        12.0,
        vec![
            UiNode::Tabs {
                id: "tab".into(),
                selected: "overview".into(),
                bind: Some("tab".into()),
                options: vec![
                    UiOption::new("overview", "Overview"),
                    UiOption::new("metrics", "Metrics"),
                ],
                action: None,
            },
            UiNode::row(
                8.0,
                vec![
                    UiNode::stat_bound("CPU", "cpu", Some(UiTone::Primary)),
                    UiNode::stat_bound("Refreshes", "count", Some(UiTone::Success)),
                    UiNode::stat_bound("Visible", "visibleCount", Some(UiTone::Info)),
                ],
            ),
            UiNode::Cond {
                key: "tab".into(),
                equals: Some(json!("overview")),
                truthy: None,
                then: vec![UiNode::card(
                    Some("Host Summary"),
                    vec![
                        UiNode::kv_bound("Host", "hostName", true),
                        UiNode::kv_bound("Uptime", "uptime", true),
                        UiNode::Sparkline {
                            metric_key: Some("core.cpu.total".into()),
                            labels: vec![],
                            window_secs: Some(300),
                            values: vec![14.0, 22.0, 19.5, 31.0, cpu_num.clamp(0.0, 100.0)],
                            values_key: None,
                            tone: Some(UiTone::Primary),
                            height: Some(28.0),
                            label: Some("CPU Trend".into()),
                        },
                        UiNode::Divider,
                        UiNode::Input {
                            id: "note".into(),
                            label: Some("Note".into()),
                            placeholder: Some("Saved in plugin KV".into()),
                            value: String::new(),
                            bind: Some("note".into()),
                            obscure: false,
                        },
                        UiNode::row(
                            8.0,
                            vec![
                                UiNode::Button {
                                    id: "save".into(),
                                    label: "Save".into(),
                                    icon: Some("check".into()),
                                    primary: true,
                                    destructive: false,
                                    disabled: false,
                                    disabled_key: None,
                                    action: Some(
                                        UiActionSpec::remote("save").with_send_keys(["note"]),
                                    ),
                                },
                                UiNode::Button {
                                    id: "bump".into(),
                                    label: "Refresh".into(),
                                    icon: Some("refresh".into()),
                                    primary: false,
                                    destructive: false,
                                    disabled: false,
                                    disabled_key: None,
                                    action: Some(UiActionSpec::remote("bump")),
                                },
                            ],
                        ),
                    ],
                )],
                otherwise: vec![UiNode::column(
                    10.0,
                    vec![
                        UiNode::TimeSeriesChart {
                            title: Some("CPU Usage (%)".into()),
                            series: vec![UiChartSeries::metric("CPU", "core.cpu.total")
                                .with_tone(UiTone::Primary)
                                .with_fallback(vec![12.0, 18.5, 25.0, cpu_num.clamp(0.0, 100.0)])],
                            window_secs: Some(300),
                            unit: Some("%".into()),
                            y_max: Some(100.0),
                            height: Some(150.0),
                            area_fill: true,
                        },
                        UiNode::HeatGrid {
                            title: Some("Storage Utilization".into()),
                            cells: vec![
                                UiHeatCell::new("/", 0.42).with_display("42%"),
                                UiHeatCell::new("/var", 0.68).with_display("68%"),
                            ],
                            cells_key: None,
                            metric_prefix: Some("core.disk.usage".into()),
                            max_value: Some(1.0),
                            columns: Some(3),
                        },
                        UiNode::search_bar("search", "query", "Filter metrics (0ms local)"),
                        UiNode::DataTable {
                            id: "metrics_table".into(),
                            items_key: "visibleRows".into(),
                            item_key: "id".into(),
                            columns: vec![
                                UiDataColumn::new("name", "Metric").flex(2).sortable(),
                                UiDataColumn::new("group", "Group").badge().hide_on_narrow(),
                                UiDataColumn::new("value", "Value").flex(2).monospace().sortable(),
                                UiDataColumn::new("load", "Load").progress().numeric().sortable(),
                            ],
                            sort_key_bind: Some("sortKey".into()),
                            sort_desc_bind: Some("sortDesc".into()),
                            row_action: Some(
                                UiActionSpec::open_sheet("metricDetail")
                                    .with_from_row("selectedName", "name")
                                    .with_from_row("selectedValue", "value")
                                    .with_from_row("selectedGroup", "group"),
                            ),
                            empty_text: Some("No matching metrics".into()),
                            dense: false,
                        },
                    ],
                )],
            },
        ],
    ))
    .state("tab", "overview")
    .state("hostName", host_name.clone())
    .state("uptime", uptime.clone())
    .state("cpu", cpu)
    .state("count", count)
    .state("note", note)
    .state("query", "")
    .state("sortKey", "name")
    .state("sortDesc", false)
    .state("selectedName", "")
    .state("selectedValue", "")
    .state("selectedGroup", "")
    .state("rows", snapshot_rows(&host_name, &uptime, cpu_num, &last_server, count))
    .derived(UiDerived {
        id: "visibleRows".into(),
        source: "rows".into(),
        ops: vec![
            UiDerivedOp::Search {
                query_key: "query".into(),
                fields: vec!["name".into(), "group".into(), "value".into()],
            },
            UiDerivedOp::Sort {
                field: None,
                field_key: Some("sortKey".into()),
                desc: None,
                desc_key: Some("sortDesc".into()),
                numeric: false,
            },
        ],
    })
    .derived(UiDerived {
        id: "visibleCount".into(),
        source: "visibleRows".into(),
        ops: vec![UiDerivedOp::Count],
    })
    .sheet(
        "metricDetail",
        UiSheetSpec {
            title: "Metric Detail".into(),
            body: UiNode::column(
                8.0,
                vec![
                    UiNode::kv_bound("Metric", "selectedName", false),
                    UiNode::kv_bound("Group", "selectedGroup", false),
                    UiNode::kv_bound("Value", "selectedValue", true),
                ],
            ),
            submit_label: Some("Reset Counter".into()),
            submit_action: Some(UiActionSpec::remote("reset").with_confirm(UiConfirmSpec {
                title: "Reset counter?".into(),
                message: "Reset refresh count back to 0?".into(),
                confirm_label: Some("Reset".into()),
                destructive: true,
            })),
            destructive: true,
        },
    )
    .refresh_action("bump");

    spec.to_json().map_err(|e| Error::Internal(e.to_string()))
}

fn handle_reactive_action(action_id: &str, payload: &str) -> Result<String, Error> {
    let parsed: Value = serde_json::from_str(payload).unwrap_or_else(|_| json!({}));
    let mut res = UiActionResult::new();
    match action_id {
        "save" => {
            let text = parsed.get("note").and_then(Value::as_str).unwrap_or("");
            let encoded = serde_json::to_string(text).map_err(|e| Error::Internal(e.to_string()))?;
            host::kv_set(KEY_NOTE, &encoded)?;
            res = res.set("note", text).toast(UiTone::Success, "Note saved");
        }
        "bump" => {
            let next = read_count() + 1;
            host::kv_set(KEY_COUNT, &next.to_string())?;
            let (host_name, uptime, cpu, cpu_num) = read_status();
            let last_server = read_string(KEY_LAST_SERVER, "-");
            res = res
                .set("hostName", host_name.clone())
                .set("uptime", uptime.clone())
                .set("cpu", cpu)
                .set("count", next)
                .set("rows", snapshot_rows(&host_name, &uptime, cpu_num, &last_server, next));
        }
        "reset" => {
            host::kv_set(KEY_COUNT, "0")?;
            let (host_name, uptime, cpu, cpu_num) = read_status();
            let last_server = read_string(KEY_LAST_SERVER, "-");
            res = res
                .set("count", 0)
                .set("cpu", cpu)
                .set("rows", snapshot_rows(&host_name, &uptime, cpu_num, &last_server, 0))
                .close_sheet()
                .toast(UiTone::Info, "Counter reset");
        }
        _ => {}
    }
    res.to_json().map_err(|e| Error::Internal(e.to_string()))
}

fn build_ui_tree() -> Result<String, Error> {
    let (host_name, uptime, cpu, _) = read_status();
    let count = read_count();
    let note = read_string(KEY_NOTE, "");
    let tab = read_string(KEY_TAB, "overview");
    let last_server = read_string(KEY_LAST_SERVER, "-");

    let body = if tab == "metrics" {
        UiNode::card(
            Some("Snapshot"),
            vec![UiNode::Table {
                columns: vec!["Metric".into(), "Value".into()],
                rows: vec![
                    vec!["Host".into(), host_name],
                    vec!["CPU".into(), cpu.clone()],
                    vec!["Uptime".into(), uptime],
                    vec!["Last Hook Server".into(), last_server],
                    vec!["Refreshes".into(), count.to_string()],
                ],
            }],
        )
    } else {
        UiNode::card(
            Some(host_name),
            vec![
                UiNode::KvRow {
                    label: "Uptime".into(),
                    value: uptime,
                    value_key: None,
                    monospace: true,
                },
                UiNode::Divider,
                UiNode::Input {
                    id: "note".into(),
                    label: Some("Note".into()),
                    placeholder: Some("Saved in plugin KV".into()),
                    value: note,
                    bind: None,
                    obscure: false,
                },
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Button {
                            id: "save".into(),
                            label: "Save".into(),
                            icon: Some("check".into()),
                            primary: true,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: None,
                        },
                        UiNode::Button {
                            id: "bump".into(),
                            label: "Refresh".into(),
                            icon: Some("refresh".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: None,
                        },
                    ],
                ),
            ],
        )
    };

    let tree = UiNode::column(
        12.0,
        vec![
            UiNode::Tabs {
                id: "tab".into(),
                selected: tab,
                bind: None,
                options: vec![
                    UiOption::new("overview", "Overview"),
                    UiOption::new("metrics", "Metrics"),
                ],
                action: None,
            },
            UiNode::row(
                8.0,
                vec![
                    UiNode::Stat {
                        label: "CPU".into(),
                        value: cpu,
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Primary),
                    },
                    UiNode::Stat {
                        label: "Refreshes".into(),
                        value: count.to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Success),
                    },
                ],
            ),
            body,
        ],
    );
    serde_json::to_string(&tree).map_err(|e| Error::Internal(e.to_string()))
}

fn build_card_tree() -> Result<String, Error> {
    let (_, uptime, cpu, _) = read_status();
    let count = read_count();
    let tree = UiNode::row(
        8.0,
        vec![
            UiNode::Stat {
                label: "CPU".into(),
                value: cpu,
                value_key: None,
                delta: None,
                delta_key: None,
                tone: Some(UiTone::Primary),
            },
            UiNode::Stat {
                label: "Uptime".into(),
                value: uptime,
                value_key: None,
                delta: None,
                delta_key: None,
                tone: Some(UiTone::Info),
            },
            UiNode::Stat {
                label: "Refreshes".into(),
                value: count.to_string(),
                value_key: None,
                delta: None,
                delta_key: None,
                tone: Some(UiTone::Success),
            },
        ],
    );
    serde_json::to_string(&tree).map_err(|e| Error::Internal(e.to_string()))
}

impl ApiGuest for NativeDemo {
    fn ping() -> Result<String, Error> {
        let (name, _, _, _) = read_status();
        Ok(format!("pong from {name} (refreshes: {})", read_count()))
    }
}

impl UiGuest for NativeDemo {
    fn spec() -> Result<String, Error> {
        build_reactive_spec()
    }

    fn action(action_id: String, payload: String) -> Result<String, Error> {
        handle_reactive_action(&action_id, &payload)
    }

    fn render() -> Result<String, Error> {
        build_ui_tree()
    }

    fn card() -> Result<String, Error> {
        build_card_tree()
    }

    fn on_event(action_id: String, payload: String) -> Result<String, Error> {
        let parsed: Value = serde_json::from_str(&payload).unwrap_or_else(|_| json!({}));
        match action_id.as_str() {
            "save" | "note" => {
                let text = parsed
                    .pointer("/values/note")
                    .or_else(|| parsed.get("value"))
                    .and_then(Value::as_str)
                    .unwrap_or("");
                let encoded =
                    serde_json::to_string(text).map_err(|e| Error::Internal(e.to_string()))?;
                host::kv_set(KEY_NOTE, &encoded)?;
            }
            "tab" => {
                let raw = parsed.get("value").and_then(Value::as_str).unwrap_or("overview");
                let next = if matches!(raw, "overview" | "metrics") { raw } else { "overview" };
                let encoded =
                    serde_json::to_string(next).map_err(|e| Error::Internal(e.to_string()))?;
                host::kv_set(KEY_TAB, &encoded)?;
            }
            "bump" => {
                let next = read_count() + 1;
                host::kv_set(KEY_COUNT, &next.to_string())?;
            }
            _ => {}
        }
        build_ui_tree()
    }
}

impl HooksGuest for NativeDemo {
    fn on_server_connected(server_id: String) -> Result<(), Error> {
        let encoded =
            serde_json::to_string(&server_id).map_err(|e| Error::Internal(e.to_string()))?;
        host::kv_set(KEY_LAST_SERVER, &encoded)
    }
}

export!(NativeDemo);
