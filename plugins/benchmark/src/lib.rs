//! Standalone `serverbox.benchmark` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency: vendored YABS script decoding, detached `setsid` execution,
//! PID-start-time identity polling, KV-persisted run history, Markdown/JSON
//! export, and side-by-side comparison live inside this `wasm32-wasip2` plugin.

pub mod model;

use model::{
    BenchPollState, BenchRunRecord, LOG_TAIL_BYTES, MAX_LOG_LINES_UI, UPSTREAM_URL,
    UPSTREAM_VERSION, format_decimal_bytes, format_delta, last_lines_capped,
};
#[cfg(target_arch = "wasm32")]
use model::{BenchOptions, GeekbenchVersion, estimate, format_bytes};
#[cfg(target_arch = "wasm32")]
use sbm_plugin_sdk::UiEffect;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiConfirmSpec, UiDerived, UiDerivedOp, UiFabSpec,
    UiHeaderAction, UiItemMenuAction, UiNode, UiOption, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

#[cfg(target_arch = "wasm32")]
const KV_RUNS: &str = "runs_v1";

fn patch_from(obj: Value) -> UiActionResult {
    UiActionResult::from_object(obj)
}

pub fn build_spec(lang: Lang) -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::Grid {
                columns: 3,
                spacing: Some(8.0),
                children: vec![
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Status", "状态", "狀態").into(),
                        value: String::new(),
                        value_key: Some("statusText".into()),
                        delta: None,
                        delta_key: Some("statusSubText".into()),
                        tone: None,
                    },
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Runs", "运行次数", "執行次數").into(),
                        value: String::new(),
                        value_key: Some("runsCountText".into()),
                        delta: None,
                        delta_key: Some("completedDeltaText".into()),
                        tone: None,
                    },
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Latest", "最新", "最新").into(),
                        value: String::new(),
                        value_key: Some("latestMetricText".into()),
                        delta: None,
                        delta_key: Some("latestSubText".into()),
                        tone: None,
                    },
                ],
            },
            UiNode::Cond {
                key: "isRunning".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Card {
                    title: Some(pick_zh_tw(lang, "Active Benchmark", "正在运行的测试", "執行中的測試").into()),
                    subtitle: Some(pick_zh_tw(lang, "Detached YABS run (polling every 5s)", "YABS 后台运行中（每 5 秒轮询）", "YABS 背景執行中（每 5 秒輪詢）").into()),
                    children: vec![
                        UiNode::kv_bound(pick_zh_tw(lang, "Run ID", "运行 ID", "執行 ID"), "activeRunId", true),
                        UiNode::kv_bound(pick_zh_tw(lang, "Options", "选项", "選項"), "activeOptionsText", false),
                        UiNode::kv_bound(pick_zh_tw(lang, "Processes", "进程", "處理程序"), "activeProcessesText", true),
                        UiNode::LogView {
                            lines: Vec::new(),
                            lines_key: Some("activeLogLines".into()),
                        },
                        UiNode::row(
                            8.0,
                            vec![
                                UiNode::Button {
                                    id: "poll_now_btn".into(),
                                    label: pick_zh_tw(lang, "Poll Now", "立即刷新", "立即更新").into(),
                                    icon: Some("refresh".into()),
                                    primary: false,
                                    destructive: false,
                                    disabled: false,
                                    disabled_key: Some("busy".into()),
                                    action: Some(UiActionSpec::remote("poll")),
                                },
                                UiNode::Button {
                                    id: "cancel_run_btn".into(),
                                    label: pick_zh_tw(lang, "Stop Benchmark", "停止测试", "停止測試").into(),
                                    icon: Some("stop".into()),
                                    primary: false,
                                    destructive: true,
                                    disabled: false,
                                    disabled_key: Some("busy".into()),
                                    action: Some(
                                        UiActionSpec::remote("cancel").with_confirm(
                                            UiConfirmSpec {
                                                title: pick_zh_tw(lang, "Stop Benchmark", "停止测试", "停止測試").into(),
                                                message: pick_zh_tw(
                                                    lang,
                                                    "Stop the running benchmark and discard incomplete results?",
                                                    "停止正在运行的基准测试并丢弃未完成的结果？",
                                                    "停止執行中的基準測試並捨棄未完成的結果？",
                                                ).into(),
                                                confirm_label: Some(pick_zh_tw(lang, "Stop", "停止", "停止").into()),
                                                destructive: true,
                                            },
                                        ),
                                    ),
                                },
                            ],
                        ),
                    ],
                }],
                otherwise: Vec::new(),
            },
            UiNode::SearchBar {
                id: "bench_search".into(),
                bind: "query".into(),
                placeholder: Some(pick_zh_tw(lang, "Filter history by date, status, CPU, or metric...", "按日期、状态、CPU 或指标筛选历史...", "依日期、狀態、CPU 或指標篩選歷史...").into()),
            },
            UiNode::ChipGroup {
                id: "bench_filter".into(),
                selected: vec!["all".into()],
                bind: Some("statusFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("completed", pick_zh_tw(lang, "Completed", "已完成", "已完成")),
                    UiOption::new("failed", pick_zh_tw(lang, "Failed", "失败", "失敗")),
                    UiOption::new("cancelled", pick_zh_tw(lang, "Cancelled", "已取消", "已取消")),
                ],
                action: None,
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "History", "历史记录", "歷史紀錄").into(),
                count_key: Some("filteredCount".into()),
            },
            UiNode::ItemList {
                id: "bench_runs_list".into(),
                items_key: "filteredRuns".into(),
                item_key: "id".into(),
                title_field: "title".into(),
                subtitle_field: Some("subtitle".into()),
                subtitle_prefix: None,
                subtitle_monospace: false,
                badge_field: Some("badge".into()),
                tag_field: Some("trailing".into()),
                meta_field: Some("meta".into()),
                enabled_field: None,
                toggle_action: None,
                row_action: Some(
                    UiActionSpec::remote("open_detail").with_from_row("id", "id"),
                ),
                menu_actions: vec![
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Details", "详情", "詳情").into(),
                        icon: Some("info".into()),
                        destructive: false,
                        action: UiActionSpec::remote("open_detail").with_from_row("id", "id"),
                    },
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Copy Markdown", "复制 Markdown", "複製 Markdown").into(),
                        icon: Some("copy".into()),
                        destructive: false,
                        action: UiActionSpec::remote("copy_markdown").with_from_row("id", "id"),
                    },
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
                        icon: Some("delete".into()),
                        destructive: true,
                        action: UiActionSpec::remote("delete_run")
                            .with_from_row("id", "id")
                            .with_confirm(UiConfirmSpec {
                                title: pick_zh_tw(lang, "Delete Run", "删除记录", "刪除紀錄").into(),
                                message: pick_zh_tw(lang, "Delete this benchmark run from history?", "从历史记录中删除此次基准测试？", "從歷史紀錄中刪除此基準測試？").into(),
                                confirm_label: Some(pick_zh_tw(lang, "Delete", "删除", "刪除").into()),
                                destructive: true,
                            }),
                    },
                ],
                empty_text: Some(
                    pick_zh_tw(
                        lang,
                        "No benchmark runs yet. Tap New Run to start a detached YABS benchmark.",
                        "暂无基准测试记录，点击新建运行开始后台 YABS 测试。",
                        "尚無基準測試紀錄，點選新增執行開始背景 YABS 測試。",
                    ).into(),
                ),
                empty_icon: Some("speed".into()),
            },
        ],
    );

    let start_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "New Benchmark Run", "新建基准测试", "新增基準測試").into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Switch {
                    id: "opt_disk".into(),
                    label: pick_zh_tw(lang, "Disk performance (fio)", "磁盘性能 (fio)", "磁碟效能 (fio)").into(),
                    subtitle: Some(pick_zh_tw(lang, "4k/64k/512k/1m mixed read/write, requires ~2 GB free", "4k/64k/512k/1m 混合读写，约需 2 GB 可用空间", "4k/64k/512k/1m 混合讀寫，約需 2 GB 可用空間").into()),
                    value: true,
                    bind: Some("optDisk".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "opt_network".into(),
                    label: pick_zh_tw(lang, "Network speed (iperf3)", "网络速度 (iperf3)", "網路速度 (iperf3)").into(),
                    subtitle: Some(pick_zh_tw(lang, "Bandwidth tests against public iperf3 servers", "对公共 iperf3 节点进行带宽测试", "對公共 iperf3 節點進行頻寬測試").into()),
                    value: true,
                    bind: Some("optNetwork".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "opt_reduced".into(),
                    label: pick_zh_tw(lang, "Reduced network (3 locations)", "精简网络测试（3 个节点）", "精簡網路測試（3 個節點）").into(),
                    subtitle: Some(pick_zh_tw(lang, "Tests 3 locations instead of 7 to save egress traffic", "仅测试 3 个节点（而非 7 个）以节省流量", "僅測試 3 個節點（而非 7 個）以節省流量").into()),
                    value: true,
                    bind: Some("optReducedNetwork".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "opt_cpu".into(),
                    label: pick_zh_tw(lang, "CPU Geekbench", "CPU Geekbench", "CPU Geekbench").into(),
                    subtitle: Some(pick_zh_tw(lang, "Downloads proprietary binary and publishes to browser.geekbench.com", "下载闭源测试程序并发布结果至 browser.geekbench.com", "下載閉源測試程式並發布結果至 browser.geekbench.com").into()),
                    value: false,
                    bind: Some("optCpu".into()),
                    action: None,
                },
                UiNode::Select {
                    id: "opt_gb_ver".into(),
                    label: Some(pick_zh_tw(lang, "Geekbench version", "Geekbench 版本", "Geekbench 版本").into()),
                    value: "v6".into(),
                    bind: Some("optGbVersion".into()),
                    options: vec![
                        UiOption::new("v6", "Geekbench 6"),
                        UiOption::new("v5", "Geekbench 5"),
                        UiOption::new("v4", "Geekbench 4"),
                        UiOption::new("v7", "Geekbench 7"),
                    ],
                    action: None,
                },
                UiNode::Switch {
                    id: "opt_ip_info".into(),
                    label: pick_zh_tw(lang, "IP lookup (ip-api.com)", "IP 查询 (ip-api.com)", "IP 查詢 (ip-api.com)").into(),
                    subtitle: Some(pick_zh_tw(lang, "Sends host public IP over plaintext HTTP", "通过明文 HTTP 发送主机公网 IP", "透過明文 HTTP 傳送主機公網 IP").into()),
                    value: false,
                    bind: Some("optIpInfo".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "opt_precompiled".into(),
                    label: pick_zh_tw(lang, "Prefer precompiled binaries (-b)", "优先使用预编译程序 (-b)", "優先使用預編譯程式 (-b)").into(),
                    subtitle: Some(pick_zh_tw(lang, "Fetch fio/iperf3 binaries from GitHub instead of system packages", "从 GitHub 获取 fio/iperf3 而非系统软件包", "從 GitHub 取得 fio/iperf3 而非系統套件").into()),
                    value: false,
                    bind: Some("optPrecompiled".into()),
                    action: None,
                },
                UiNode::Input {
                    id: "opt_work_dir".into(),
                    label: Some(pick_zh_tw(lang, "Working directory (optional)", "工作目录（可选）", "工作目錄（選填）").into()),
                    placeholder: Some(pick_zh_tw(lang, "$HOME (or e.g. /mnt/data to test another disk)", "$HOME（或如 /mnt/data 以测试其他磁盘）", "$HOME（或如 /mnt/data 以測試其他磁碟）").into()),
                    value: String::new(),
                    bind: Some("optWorkDir".into()),
                    obscure: false,
                },
                UiNode::Text {
                    text: match lang {
                        Lang::Zh => format!("内置 YABS {UPSTREAM_VERSION} ({UPSTREAM_URL})。通过 setsid 后台运行，关闭页面不会中断。"),
                        Lang::ZhTw => format!("內建 YABS {UPSTREAM_VERSION} ({UPSTREAM_URL})。透過 setsid 背景執行，關閉頁面不會中斷。"),
                        _ => format!("Vendored YABS {UPSTREAM_VERSION} ({UPSTREAM_URL}). Runs detached via setsid so closing this page will not interrupt it."),
                    },
                    text_key: None,
                    style: Some("caption".into()),
                    monospace: false,
                    tone: Some(UiTone::Neutral),
                },
            ],
        ),
        submit_label: Some(pick_zh_tw(lang, "Start YABS", "启动 YABS", "啟動 YABS").into()),
        submit_action: Some(UiActionSpec::remote("start").with_send_keys([
            "optDisk",
            "optNetwork",
            "optReducedNetwork",
            "optCpu",
            "optGbVersion",
            "optIpInfo",
            "optPrecompiled",
            "optWorkDir",
        ])),
        destructive: false,
    };

    let detail_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "Benchmark Result", "测试结果", "測試結果").into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::kv_bound(pick_zh_tw(lang, "Run ID", "运行 ID", "執行 ID"), "detailId", true),
                UiNode::kv_bound(pick_zh_tw(lang, "Status", "状态", "狀態"), "detailStatus", false),
                UiNode::kv_bound(pick_zh_tw(lang, "Started", "开始时间", "開始時間"), "detailStarted", false),
                UiNode::kv_bound(pick_zh_tw(lang, "System", "系统", "系統"), "detailSystem", false),
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("detailMarkdown".into()),
                    style: Some("body".into()),
                    monospace: true,
                    tone: None,
                },
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Button {
                            id: "copy_md_btn".into(),
                            label: pick_zh_tw(lang, "Copy Markdown", "复制 Markdown", "複製 Markdown").into(),
                            icon: Some("copy".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(UiActionSpec::copy("{{detailMarkdown}}")),
                        },
                        UiNode::Button {
                            id: "copy_json_btn".into(),
                            label: pick_zh_tw(lang, "Copy JSON", "复制 JSON", "複製 JSON").into(),
                            icon: Some("code".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("copy_detail_json")
                                    .with_send_keys(["detailJson"]),
                            ),
                        },
                    ],
                ),
                UiNode::LogView {
                    lines: Vec::new(),
                    lines_key: Some("detailLogLines".into()),
                },
            ],
        ),
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    let compare_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "Compare Runs", "结果对比", "結果對比").into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("compareMarkdown".into()),
                    style: Some("body".into()),
                    monospace: true,
                    tone: None,
                },
                UiNode::Button {
                    id: "copy_cmp_btn".into(),
                    label: pick_zh_tw(lang, "Copy Comparison", "复制对比结果", "複製對比結果").into(),
                    icon: Some("copy".into()),
                    primary: false,
                    destructive: false,
                    disabled: false,
                    disabled_key: None,
                    action: Some(UiActionSpec::copy("{{compareMarkdown}}")),
                },
            ],
        ),
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    UiSpec::new(root)
        .state("runs", json!([]))
        .state("query", json!(""))
        .state("statusFilter", json!("all"))
        .state("busy", json!(false))
        .state("isRunning", json!(false))
        .state("statusText", json!("Idle"))
        .state("statusSubText", json!(format!("YABS {UPSTREAM_VERSION}")))
        .state("runsCountText", json!("0"))
        .state("completedDeltaText", json!("0 completed"))
        .state("latestMetricText", json!("—"))
        .state("latestSubText", json!("No completed runs"))
        .state("activeRunId", json!(""))
        .state("activeOptionsText", json!(""))
        .state("activeProcessesText", json!(""))
        .state("activeLogLines", json!([]))
        .state("optDisk", json!(true))
        .state("optNetwork", json!(true))
        .state("optReducedNetwork", json!(true))
        .state("optCpu", json!(false))
        .state("optGbVersion", json!("v6"))
        .state("optIpInfo", json!(false))
        .state("optPrecompiled", json!(false))
        .state("optWorkDir", json!(""))
        .state("detailId", json!(""))
        .state("detailStatus", json!(""))
        .state("detailStarted", json!(""))
        .state("detailSystem", json!(""))
        .state("detailMarkdown", json!(""))
        .state("detailJson", json!(""))
        .state("detailLogLines", json!([]))
        .state(
            "compareMarkdown",
            json!("Run at least two completed benchmarks to compare them."),
        )
        .derived(UiDerived {
            id: "filteredRuns".into(),
            source: "runs".into(),
            ops: vec![
                UiDerivedOp::FilterEq {
                    field: "status".into(),
                    value: None,
                    value_key: Some("statusFilter".into()),
                    ignore_values: vec!["all".into()],
                },
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec![
                        "title".into(),
                        "subtitle".into(),
                        "badge".into(),
                        "meta".into(),
                        "searchText".into(),
                    ],
                },
            ],
        })
        .derived(UiDerived {
            id: "filteredCount".into(),
            source: "filteredRuns".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .sheet("start_sheet", start_sheet)
        .sheet("detail_sheet", detail_sheet)
        .sheet("compare_sheet", compare_sheet)
        .header_action(UiHeaderAction {
            id: "compare".into(),
            label: pick_zh_tw(lang, "Compare Latest Two", "对比最近两次", "對比最近兩次").into(),
            icon: "compare".into(),
            action: UiActionSpec::remote("open_compare"),
        })
        .header_action(UiHeaderAction {
            id: "refresh".into(),
            label: pick_zh_tw(lang, "Refresh", "刷新", "重新整理").into(),
            icon: "refresh".into(),
            action: UiActionSpec::remote("load"),
        })
        .fab(UiFabSpec {
            label: pick_zh_tw(lang, "New Run", "新建运行", "新增執行").into(),
            icon: "add".into(),
            action: UiActionSpec::remote("open_start"),
        })
        .init_action("load")
        .refresh_action("load")
        .poll(5_000, "poll")
}

pub fn build_compare_markdown(a: &BenchRunRecord, b: &BenchRunRecord) -> String {
    let (Some(pa), Some(pb)) = (a.parsed(), b.parsed()) else {
        return "Both selected runs must have parsed YABS results.".to_string();
    };
    let mut md = format!("Baseline: {}\nTarget:   {}\n\n", a.started_at, b.started_at);
    if !pa.fio.is_empty() || !pb.fio.is_empty() {
        md.push_str("Disk (fio Total)\n");
        for fa in &pa.fio {
            if let Some(fb) = pb.fio.iter().find(|x| x.bs.eq_ignore_ascii_case(&fa.bs)) {
                let va = fa.total_bytes_per_sec();
                let vb = fb.total_bytes_per_sec();
                let sa = va.map(format_decimal_bytes).unwrap_or_else(|| "—".into());
                let sb = vb.map(format_decimal_bytes).unwrap_or_else(|| "—".into());
                let delta = match (va, vb) {
                    (Some(x), Some(y)) => format_delta(x, y),
                    _ => "—".into(),
                };
                md.push_str(&format!("  {:<4}  {sa} -> {sb} ({delta})\n", fa.bs));
            }
        }
        md.push('\n');
    }
    if let (Some(ga), Some(gb)) = (pa.geekbench.first(), pb.geekbench.first()) {
        md.push_str("CPU (Geekbench)\n");
        if let (Some(sa), Some(sb)) = (ga.single, gb.single) {
            md.push_str(&format!(
                "  Single: {sa} -> {sb} ({})\n",
                format_delta(sa as f64, sb as f64)
            ));
        }
        if let (Some(ma), Some(mb)) = (ga.multi, gb.multi) {
            md.push_str(&format!(
                "  Multi:  {ma} -> {mb} ({})\n",
                format_delta(ma as f64, mb as f64)
            ));
        }
    }
    md
}

pub fn build_state_patch(runs: &[BenchRunRecord], live: Option<&BenchPollState>) -> UiActionResult {
    let active = runs.iter().find(|r| r.status == "running");
    let completed: Vec<&BenchRunRecord> = runs.iter().filter(|r| r.status == "completed").collect();

    let (status_text, status_sub) = if let Some(r) = active {
        ("Running".to_string(), r.options.summary())
    } else {
        ("Idle".to_string(), format!("YABS {UPSTREAM_VERSION}"))
    };

    let (latest_metric, latest_sub) = if let Some(r) = completed.first() {
        (r.summary_line(), r.started_at.clone())
    } else {
        ("—".to_string(), "No completed runs".to_string())
    };

    let items: Vec<Value> = runs
        .iter()
        .map(|r| {
            let parsed = r.parsed();
            let cpu = parsed.as_ref().map(|p| p.cpu_model.as_str()).unwrap_or("");
            json!({
                "id": r.id,
                "title": r.summary_line(),
                "subtitle": format!("{} · {}", r.started_at, r.options.summary()),
                "badge": r.status,
                "trailing": r.exit_code.map(|c| format!("exit {c}")).unwrap_or_default(),
                "meta": cpu,
                "status": r.status,
                "searchText": format!("{} {} {} {}", r.id, r.started_at, cpu, r.error),
            })
        })
        .collect();

    let active_log_lines: Vec<String> = live
        .map(|l| last_lines_capped(&l.log, LOG_TAIL_BYTES, MAX_LOG_LINES_UI))
        .or_else(|| {
            active.map(|r| last_lines_capped(&r.log, LOG_TAIL_BYTES, MAX_LOG_LINES_UI))
        })
        .unwrap_or_default();

    let active_procs = live
        .map(|l| l.processes.lines().collect::<Vec<_>>().join(" | "))
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "Starting...".to_string());

    patch_from(json!({
        "runs": items,
        "isRunning": active.is_some(),
        "statusText": status_text,
        "statusSubText": status_sub,
        "runsCountText": runs.len().to_string(),
        "completedDeltaText": format!("{} completed", completed.len()),
        "latestMetricText": latest_metric,
        "latestSubText": latest_sub,
        "activeRunId": active.map(|r| r.id.as_str()).unwrap_or(""),
        "activeOptionsText": active.map(|r| r.options.summary()).unwrap_or_default(),
        "activeProcessesText": active_procs,
        "activeLogLines": active_log_lines,
        "busy": false,
    }))
}

#[cfg(target_arch = "wasm32")]
mod wasm {
    use super::*;
    use model::{
        CANCELLED_EXIT_CODE, LOG_STORE_BYTES, MAX_COPY_BYTES, MAX_KV_BUDGET_BYTES,
        MAX_LOG_LINES_UI, SCRIPT_ASSET_B64, SCRIPT_INSTALLED, SCRIPT_PRESENT, STARTED,
        cancel_script, cap_log, cleanup_script, decode_asset, fit_runs_to_budget, install_script,
        last_lines_capped, launcher, now_iso_script, poll_script, probe_script, run_dir,
        start_script, validate_work_dir,
    };

    wit_bindgen::generate!({
        world: "serverbox:benchmark/benchmark@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::benchmark::api;
    use exports::sbm::app::ui;
    use sbm::app::shell;
    use sbm::app::types::Error;

    sbm_plugin_sdk::define_store!(mod kv, super::sbm::app::store, super::sbm::app::types::Error);

    struct BenchmarkPlugin;

    fn load_runs() -> Vec<BenchRunRecord> {
        kv::get_json::<Vec<BenchRunRecord>>(KV_RUNS)
            .ok()
            .flatten()
            .unwrap_or_default()
    }

    fn save_runs(runs: &mut Vec<BenchRunRecord>) -> Result<(), Error> {
        let encoded = fit_runs_to_budget(runs, MAX_KV_BUDGET_BYTES)
            .map_err(Error::Internal)?;
        kv::set_string(KV_RUNS, &encoded)
    }

    fn now_iso() -> String {
        shell::exec(now_iso_script(), None)
            .ok()
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| "unknown".to_string())
    }

    fn exec_stdout(script: &str, stdin: Option<&[u8]>) -> Result<String, Error> {
        let out = shell::exec(script, stdin)?;
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    }

    fn sync_active_run(runs: &mut Vec<BenchRunRecord>) -> Option<BenchPollState> {
        let idx = runs.iter().position(|r| r.status == "running")?;
        let dir = runs[idx].run_dir.clone();
        let run_id = runs[idx].id.clone();

        let out = shell::exec(&poll_script(&dir), None).ok()?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        let state = BenchPollState::parse(&stdout);
        if !state.answered {
            return Some(state);
        }

        if !state.log.is_empty() {
            runs[idx].log = cap_log(&state.log, LOG_STORE_BYTES);
        }
        if state.result_json.is_some() {
            runs[idx].result_json = state.result_json.clone();
        }

        let mut terminal = false;
        if state.finished() {
            let code = state.exit_code.unwrap_or(1);
            runs[idx].exit_code = Some(code);
            runs[idx].finished_at = Some(now_iso());
            if code == CANCELLED_EXIT_CODE {
                runs[idx].status = "cancelled".into();
            } else if code == 0 {
                runs[idx].status = "completed".into();
            } else {
                runs[idx].status = "failed".into();
                runs[idx].error = "nonzero_exit".into();
            }
            terminal = true;
        } else if state.died_without_reporting() {
            runs[idx].finished_at = Some(now_iso());
            runs[idx].status = "failed".into();
            runs[idx].error = "no_exit_code".into();
            terminal = true;
        }

        let saved = save_runs(runs).is_ok();
        if terminal
            && saved
            && let Some(clean_cmd) = cleanup_script(&dir, &run_id)
        {
            let _ = shell::exec(&clean_cmd, None);
        }
        Some(state)
    }

    fn bool_field(p: &Value, k: &str, default: bool) -> bool {
        p.get(k).and_then(Value::as_bool).unwrap_or(default)
    }

    fn str_field<'a>(p: &'a Value, k: &str) -> &'a str {
        p.get(k).and_then(Value::as_str).unwrap_or("")
    }

    fn detail_patch(run: &BenchRunRecord) -> UiActionResult {
        let parsed = run.parsed();
        let system = parsed
            .as_ref()
            .map(|p| {
                let mut parts = Vec::new();
                if !p.distro.is_empty() {
                    parts.push(p.distro.clone());
                }
                if !p.cpu_model.is_empty() {
                    parts.push(p.cpu_model.clone());
                }
                if let Some(ram) = p.ram_bytes {
                    parts.push(format_bytes(ram));
                }
                parts.join(" · ")
            })
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| run.options.summary());

        let md = parsed
            .as_ref()
            .map(|p| p.to_markdown(&run.started_at))
            .unwrap_or_else(|| {
                if !run.error.is_empty() {
                    format!("Run ended with error: `{}`.", run.error)
                } else {
                    "No structured YABS JSON output recorded.".to_string()
                }
            });

        let log_lines: Vec<String> =
            last_lines_capped(&run.log, LOG_TAIL_BYTES, MAX_LOG_LINES_UI);

        patch_from(json!({
            "detailId": run.id,
            "detailStatus": run.status,
            "detailStarted": run.started_at,
            "detailSystem": system,
            "detailMarkdown": md,
            "detailJson": run.result_json.as_deref().unwrap_or(""),
            "detailLogLines": log_lines,
        }))
        .effect(UiEffect::OpenSheet {
            sheet: "detail_sheet".into(),
        })
    }

    impl api::Guest for BenchmarkPlugin {
        fn get_state() -> Result<String, Error> {
            let mut runs = load_runs();
            let live = sync_active_run(&mut runs);
            serde_json::to_string(&json!({
                "runs": runs,
                "live": live,
            }))
            .map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl ui::Guest for BenchmarkPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(Lang::from_tag(&sbm::app::host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload_json: String) -> Result<String, Error> {
            let payload: Value =
                serde_json::from_str(&payload_json).unwrap_or(Value::Object(Default::default()));
            let result = match action_id.as_str() {
                "load" => {
                    let mut runs = load_runs();
                    let live = sync_active_run(&mut runs);
                    build_state_patch(&runs, live.as_ref())
                }
                "poll" => {
                    let mut runs = load_runs();
                    if runs.iter().any(|r| r.status == "running") {
                        let live = sync_active_run(&mut runs);
                        build_state_patch(&runs, live.as_ref())
                    } else {
                        UiActionResult::new()
                    }
                }
                "open_start" => {
                    let runs = load_runs();
                    if runs.iter().any(|r| r.status == "running") {
                        UiActionResult::new().toast(
                            UiTone::Warning,
                            "A benchmark is already running on this server.",
                        )
                    } else {
                        UiActionResult::new().effect(UiEffect::OpenSheet {
                            sheet: "start_sheet".into(),
                        })
                    }
                }
                "start" => {
                    let mut runs = load_runs();
                    if runs.iter().any(|r| r.status == "running") {
                        return UiActionResult::new()
                            .toast(
                                UiTone::Warning,
                                "A benchmark is already running on this server.",
                            )
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let opts = BenchOptions {
                        disk: bool_field(&payload, "optDisk", true),
                        network: bool_field(&payload, "optNetwork", true),
                        reduced_network: bool_field(&payload, "optReducedNetwork", true),
                        cpu: bool_field(&payload, "optCpu", false),
                        geekbench_version: GeekbenchVersion::from_str_lenient(str_field(
                            &payload,
                            "optGbVersion",
                        )),
                        ip_info: bool_field(&payload, "optIpInfo", false),
                        prefer_precompiled_binaries: bool_field(
                            &payload,
                            "optPrecompiled",
                            false,
                        ),
                        work_dir: str_field(&payload, "optWorkDir").trim().to_string(),
                    };
                    if let Err(msg) = validate_work_dir(&opts.work_dir) {
                        return UiActionResult::new()
                            .toast(UiTone::Danger, msg)
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }

                    let probe = exec_stdout(&probe_script(), None)?;
                    let os_line = probe.lines().next().unwrap_or("").trim();
                    if !os_line.eq_ignore_ascii_case("Linux") {
                        return UiActionResult::new()
                            .toast(
                                UiTone::Danger,
                                format!("YABS requires Linux (host reported '{os_line}')."),
                            )
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }

                    if !probe.contains(SCRIPT_PRESENT) {
                        let decoded = decode_asset(SCRIPT_ASSET_B64).ok_or_else(|| {
                            Error::Internal("Failed to decode bundled YABS script.".into())
                        })?;
                        let inst = exec_stdout(&install_script(), Some(decoded.as_bytes()))?;
                        if !inst.contains(SCRIPT_INSTALLED) {
                            return Err(Error::Internal("Failed to install YABS script.".into()));
                        }
                    }

                    let started_at = now_iso();
                    let run_id = format!(
                        "bench_{}_{}",
                        started_at
                            .chars()
                            .filter(|c| c.is_ascii_alphanumeric())
                            .collect::<String>(),
                        runs.len() + 1
                    );
                    let dir = run_dir(&opts.work_dir);
                    let record = BenchRunRecord {
                        id: run_id.clone(),
                        started_at,
                        finished_at: None,
                        status: "running".into(),
                        options: opts.clone(),
                        run_dir: dir,
                        exit_code: None,
                        error: String::new(),
                        result_json: None,
                        log: String::new(),
                    };
                    // Pre-fit KV budget before spawning the remote process so
                    // we never leave an untracked orphan process if KV fails.
                    let mut next_runs = runs.clone();
                    next_runs.insert(0, record);
                    save_runs(&mut next_runs)?;

                    let launcher_sh = launcher(&opts);
                    let start_out = match exec_stdout(
                        &start_script(&opts, &run_id),
                        Some(launcher_sh.as_bytes()),
                    ) {
                        Ok(out) if out.contains(STARTED) => out,
                        Ok(_) => {
                            let _ = save_runs(&mut runs);
                            return Err(Error::Internal(
                                "Failed to detach YABS benchmark launcher.".into(),
                            ));
                        }
                        Err(e) => {
                            let _ = save_runs(&mut runs);
                            return Err(e);
                        }
                    };
                    let _ = start_out;
                    let est = estimate(&opts);
                    build_state_patch(&next_runs, None)
                        .close_sheet()
                        .toast(
                            UiTone::Success,
                            format!("Benchmark started (~{} min)", est.minutes),
                        )
                }
                "cancel" => {
                    let mut runs = load_runs();
                    if let Some(idx) = runs.iter().position(|r| r.status == "running") {
                        let dir = runs[idx].run_dir.clone();
                        let run_id = runs[idx].id.clone();
                        let _ = shell::exec(&cancel_script(&dir), None);
                        if let Some(clean_cmd) = cleanup_script(&dir, &run_id) {
                            let _ = shell::exec(&clean_cmd, None);
                        }
                        runs[idx].status = "cancelled".into();
                        runs[idx].exit_code = Some(CANCELLED_EXIT_CODE);
                        runs[idx].finished_at = Some(now_iso());
                        save_runs(&mut runs)?;
                        build_state_patch(&runs, None).toast(UiTone::Warning, "Benchmark stopped.")
                    } else {
                        build_state_patch(&runs, None)
                    }
                }
                "open_detail" => {
                    let id = str_field(&payload, "id");
                    let runs = load_runs();
                    let run = runs
                        .iter()
                        .find(|r| r.id == id)
                        .ok_or_else(|| Error::NotFound(format!("Run '{id}' not found")))?;
                    detail_patch(run)
                }
                "copy_markdown" => {
                    let id = str_field(&payload, "id");
                    let runs = load_runs();
                    let run = runs
                        .iter()
                        .find(|r| r.id == id)
                        .ok_or_else(|| Error::NotFound(format!("Run '{id}' not found")))?;
                    let md = cap_log(
                        &run.parsed()
                            .map(|p| p.to_markdown(&run.started_at))
                            .unwrap_or_else(|| run.log.clone()),
                        MAX_COPY_BYTES,
                    );
                    UiActionResult::new()
                        .effect(UiEffect::Copy { text: md })
                        .toast(UiTone::Success, "Markdown copied to clipboard.")
                }
                "copy_detail_json" => {
                    let raw = str_field(&payload, "detailJson");
                    if raw.is_empty() {
                        UiActionResult::new().toast(UiTone::Warning, "No JSON output available.")
                    } else {
                        UiActionResult::new()
                            .effect(UiEffect::Copy {
                                text: cap_log(raw, MAX_COPY_BYTES),
                            })
                            .toast(UiTone::Success, "Raw YABS JSON copied to clipboard.")
                    }
                }
                "delete_run" => {
                    let id = str_field(&payload, "id");
                    let mut runs = load_runs();
                    if let Some(pos) = runs.iter().position(|r| r.id == id) {
                        if runs[pos].status == "running" {
                            return Err(Error::FailedPrecondition(
                                "Stop the running benchmark before deleting it.".into(),
                            ));
                        }
                        let run = runs.remove(pos);
                        if let Some(clean_cmd) = cleanup_script(&run.run_dir, &run.id) {
                            let _ = shell::exec(&clean_cmd, None);
                        }
                        save_runs(&mut runs)?;
                    }
                    build_state_patch(&runs, None).toast(UiTone::Success, "Benchmark run deleted.")
                }
                "open_compare" => {
                    let runs = load_runs();
                    let completed: Vec<&BenchRunRecord> = runs
                        .iter()
                        .filter(|r| r.status == "completed" && r.result_json.is_some())
                        .collect();
                    if completed.len() < 2 {
                        UiActionResult::new().toast(
                            UiTone::Info,
                            "At least two completed runs are required to compare.",
                        )
                    } else {
                        let a = completed[1];
                        let b = completed[0];
                        let md = build_compare_markdown(a, b);
                        patch_from(json!({ "compareMarkdown": md })).effect(UiEffect::OpenSheet {
                            sheet: "compare_sheet".into(),
                        })
                    }
                }
                other => return Err(Error::InvalidArgument(format!("unknown action '{other}'"))),
            };

            serde_json::to_string(&result).map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let lang = Lang::from_tag(&sbm::app::host::locale());
            let runs = load_runs();
            let active = runs.iter().find(|r| r.status == "running");
            let latest = runs.iter().find(|r| r.status == "completed");
            let (badge, tone, detail) = if let Some(r) = active {
                (
                    pick_zh_tw(lang, "Running", "运行中", "執行中").to_string(),
                    UiTone::Warning,
                    match lang {
                        Lang::Zh => format!("运行中: {}", r.options.summary()),
                        Lang::ZhTw => format!("執行中: {}", r.options.summary()),
                        _ => format!("Active: {}", r.options.summary()),
                    },
                )
            } else if let Some(r) = latest {
                (
                    match lang {
                        Lang::Zh => format!("{} 次运行", runs.len()),
                        Lang::ZhTw => format!("{} 次執行", runs.len()),
                        _ => format!("{} runs", runs.len()),
                    },
                    UiTone::Success,
                    match lang {
                        Lang::Zh => format!("最新: {}", r.summary_line()),
                        Lang::ZhTw => format!("最新: {}", r.summary_line()),
                        _ => format!("Latest: {}", r.summary_line()),
                    },
                )
            } else {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };

            let node = UiNode::column(
                6.0,
                vec![
                    UiNode::row(
                        8.0,
                        vec![
                            UiNode::Badge {
                                text: badge,
                                text_key: None,
                                icon: Some("speed".into()),
                                tone: Some(tone),
                            },
                            UiNode::Text {
                                text: format!("YABS {UPSTREAM_VERSION}"),
                                text_key: None,
                                style: Some("caption".into()),
                                monospace: true,
                                tone: None,
                            },
                        ],
                    ),
                    UiNode::Text {
                        text: detail,
                        text_key: None,
                        style: Some("caption".into()),
                        monospace: false,
                        tone: None,
                    },
                ],
            );
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(BenchmarkPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spec_stays_within_host_limits() {
        let spec = build_spec(Lang::En);
        assert!(spec.initial_state.len() <= 64);
        assert!(spec.derived.len() <= 32);
        assert!(spec.sheets.len() <= 16);
        let json = spec.to_json().expect("serialize");
        let rt: UiSpec = serde_json::from_str(&json).expect("deserialize");
        assert_eq!(rt, spec);
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("历史记录"));
    }
}
