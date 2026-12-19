//! Standalone `serverbox.cron` pilot plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported): crontab parsing,
//! validation, schedule summarization, next-run calculation, and lossless
//! serialization live entirely inside this `wasm32-wasip2` plugin.

pub mod crontab;

use sbm_plugin_sdk::{
    UiActionSpec, UiConfirmSpec, UiDerived, UiDerivedOp, UiFabSpec, UiHeaderAction,
    UiItemMenuAction, UiNode, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::json;

fn open_editor_from_row() -> UiActionSpec {
    UiActionSpec::open_sheet("editor")
        .with_from_row("editingId", "id")
        .with_from_row("draftSchedule", "schedule")
        .with_from_row("draftCommand", "command")
        .with_from_row("draftComment", "comment")
        .with_from_row("draftEnabled", "enabled")
}

fn task_menu_actions(lang: Lang) -> Vec<UiItemMenuAction> {
    vec![
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Run now", "立即运行", "立即執行").into(),
            icon: Some("play_arrow".into()),
            destructive: false,
            action: UiActionSpec::remote("run_now").with_from_row("id", "id"),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Edit", "编辑", "編輯").into(),
            icon: Some("edit".into()),
            destructive: false,
            action: open_editor_from_row(),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
            icon: Some("delete".into()),
            destructive: true,
            action: UiActionSpec::remote("delete")
                .with_from_row("id", "id")
                .with_confirm(UiConfirmSpec {
                    title: pick_zh_tw(lang, "Delete task", "删除任务", "刪除工作").into(),
                    message: pick_zh_tw(
                        lang,
                        "Remove `{{schedule}} {{command}}` from crontab?",
                        "要从 crontab 中移除 `{{schedule}} {{command}}` 吗？",
                        "要從 crontab 中移除 `{{schedule}} {{command}}` 嗎？",
                    )
                    .into(),
                    confirm_label: Some(pick_zh_tw(lang, "Delete", "删除", "刪除").into()),
                    destructive: true,
                }),
        },
    ]
}

fn build_task_list(id: &str, items_key: &str, with_disabled_tag: bool, lang: Lang) -> UiNode {
    UiNode::ItemList {
        id: id.into(),
        items_key: items_key.into(),
        item_key: "id".into(),
        title_field: "summary".into(),
        subtitle_field: Some("command".into()),
        subtitle_prefix: Some("$".into()),
        subtitle_monospace: true,
        badge_field: Some("schedule".into()),
        tag_field: with_disabled_tag.then(|| "disabledTag".into()),
        meta_field: Some("nextRun".into()),
        enabled_field: Some("enabled".into()),
        toggle_action: Some(
            UiActionSpec::remote("set_enabled")
                .with_from_row("id", "id")
                .with_from_row("enabled", "__value"),
        ),
        row_action: Some(open_editor_from_row()),
        menu_actions: task_menu_actions(lang),
        empty_text: None,
        empty_icon: None,
    }
}

/// Builds the reactive `UiSpec` matching ServerBox's native `ScheduledTasksPage`:
/// compact user/summary bar, next-run highlight banner,
/// enabled/disabled grouped task cards with inline switch and context menu,
/// preserved-lines collapsible block, AppBar raw crontab preview, and primary add action.
pub fn build_spec(lang: Lang) -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::row_between(
                8.0,
                vec![
                    UiNode::Badge {
                        text: String::new(),
                        text_key: Some("user".into()),
                        icon: Some("person".into()),
                        tone: Some(UiTone::Primary),
                    },
                    UiNode::Text {
                        text: String::new(),
                        text_key: Some("summaryText".into()),
                        style: Some("caption".into()),
                        monospace: false,
                        tone: None,
                    },
                ],
            ),
            UiNode::Cond {
                key: "totalCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::search_bar(
                    "search",
                    "search",
                    pick_zh_tw(lang, "Filter tasks...", "筛选任务...", "篩選工作..."),
                )],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "nextRunTitle".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Banner {
                    icon: Some("alarm".into()),
                    label: pick_zh_tw(lang, "Next run", "下次运行", "下次執行").into(),
                    title: String::new(),
                    title_key: Some("nextRunTitle".into()),
                    trailing: None,
                    trailing_key: Some("nextRunWhen".into()),
                    monospace: true,
                    tone: Some(UiTone::Primary),
                    action: None,
                }],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "visibleCount".into(),
                equals: None,
                truthy: Some(false),
                then: vec![UiNode::empty(
                    pick_zh_tw(lang, "No scheduled tasks", "暂无定时任务", "尚無排程工作"),
                    Some("alarm_off"),
                )],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "enabledCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "Enabled", "已启用", "已啟用").into(),
                        count_key: Some("enabledCount".into()),
                    },
                    build_task_list("enabled_tasks", "enabledTasks", false, lang),
                ],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "disabledCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "Disabled", "已停用", "已停用").into(),
                        count_key: Some("disabledCount".into()),
                    },
                    build_task_list("disabled_tasks", "disabledTasks", true, lang),
                ],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "preservedCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Expand {
                    title: pick_zh_tw(lang, "Preserved lines", "保留行", "保留行").into(),
                    subtitle: None,
                    subtitle_key: Some("preservedSubtitle".into()),
                    icon: Some("notes".into()),
                    children: vec![UiNode::LogView {
                        lines: Vec::new(),
                        lines_key: Some("preservedLines".into()),
                    }],
                }],
                otherwise: Vec::new(),
            },
        ],
    );

    let editor_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "Scheduled task", "定时任务", "排程工作").into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Input {
                    id: "draft_schedule".into(),
                    label: Some(
                        pick_zh_tw(
                            lang,
                            "Schedule (5 fields or @daily / @reboot)",
                            "执行周期（5 个字段或 @daily / @reboot）",
                            "執行週期（5 個欄位或 @daily / @reboot）",
                        )
                        .into(),
                    ),
                    value: String::new(),
                    placeholder: Some("*/5 * * * *".into()),
                    obscure: false,
                    bind: Some("draftSchedule".into()),
                },
                UiNode::Input {
                    id: "draft_command".into(),
                    label: Some(pick_zh_tw(lang, "Command", "命令", "命令").into()),
                    value: String::new(),
                    placeholder: Some("/usr/local/bin/backup.sh".into()),
                    obscure: false,
                    bind: Some("draftCommand".into()),
                },
                UiNode::Input {
                    id: "draft_comment".into(),
                    label: Some(pick_zh_tw(lang, "Comment", "备注", "備註").into()),
                    value: String::new(),
                    placeholder: Some(
                        pick_zh_tw(lang, "Optional note", "可选备注", "選填備註").into(),
                    ),
                    obscure: false,
                    bind: Some("draftComment".into()),
                },
                UiNode::Switch {
                    id: "draft_enabled".into(),
                    label: pick_zh_tw(lang, "Enabled", "启用", "啟用").into(),
                    subtitle: None,
                    value: true,
                    action: None,
                    bind: Some("draftEnabled".into()),
                },
            ],
        ),
        submit_label: Some(pick_zh_tw(lang, "Save", "保存", "儲存").into()),
        submit_action: Some(UiActionSpec::remote("save").with_send_keys([
            "editingId",
            "draftSchedule",
            "draftCommand",
            "draftComment",
            "draftEnabled",
        ])),
        destructive: false,
    };

    let raw_sheet = UiSheetSpec {
        title: pick_zh_tw(lang, "Raw crontab", "原始 crontab", "原始 crontab").into(),
        body: UiNode::LogView { lines: Vec::new(), lines_key: Some("rawLines".into()) },
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    UiSpec::new(root)
        .state("user", "crontab")
        .state("summaryText", "")
        .state("tasks", json!([]))
        .state("search", "")
        .state("nextRunTitle", "")
        .state("nextRunWhen", "")
        .state("preservedLines", json!([]))
        .state("preservedSubtitle", "")
        .state("rawLines", json!(["#"]))
        .state("editingId", "")
        .state("draftSchedule", "0 * * * *")
        .state("draftCommand", "")
        .state("draftComment", "")
        .state("draftEnabled", true)
        .derived(UiDerived {
            id: "visibleTasks".into(),
            source: "tasks".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "search".into(),
                fields: vec![
                    "command".into(),
                    "schedule".into(),
                    "summary".into(),
                    "comment".into(),
                ],
            }],
        })
        .derived(UiDerived {
            id: "enabledTasks".into(),
            source: "visibleTasks".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "status".into(),
                value: Some("Active".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "disabledTasks".into(),
            source: "visibleTasks".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "status".into(),
                value: Some("Paused".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "totalCount".into(),
            source: "tasks".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "visibleCount".into(),
            source: "visibleTasks".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "enabledCount".into(),
            source: "enabledTasks".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "disabledCount".into(),
            source: "disabledTasks".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "preservedCount".into(),
            source: "preservedLines".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .sheet("editor", editor_sheet)
        .sheet("raw", raw_sheet)
        .header_action(UiHeaderAction {
            id: "raw".into(),
            label: pick_zh_tw(lang, "Raw", "原文", "原文").into(),
            icon: "code".into(),
            action: UiActionSpec::open_sheet("raw"),
        })
        .fab(UiFabSpec {
            label: pick_zh_tw(lang, "Add task", "添加任务", "新增工作").into(),
            icon: "alarm_add".into(),
            action: UiActionSpec::open_sheet("editor")
                .with_set("editingId", "")
                .with_set("draftSchedule", "0 * * * *")
                .with_set("draftCommand", "")
                .with_set("draftComment", "")
                .with_set("draftEnabled", true),
        })
        .init_action("load")
        .refresh_action("load")
}

#[cfg(test)]
mod spec_tests {
    use super::*;

    #[test]
    fn reactive_spec_serializes_cleanly() {
        let json = build_spec(Lang::En).to_json().expect("serialize spec");
        assert!(json.contains("\"initAction\":\"load\""));
        assert!(json.contains("\"itemList\""));
        assert!(json.contains("\"sectionHeader\""));
        assert!(json.contains("\"editor\""));
        assert!(json.contains("\"raw\""));
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("定时任务"));
    }
}

#[cfg(target_arch = "wasm32")]
mod guest {
    wit_bindgen::generate!({
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        world: "serverbox:cron/cron",
        generate_all,
    });

    use crate::build_spec;
    use crate::crontab::{
        CrontabDoc, WallClock, is_missing_crontab_error, render_crontab_command_for_sh,
    };
    use exports::serverbox::cron::api::Guest as ApiGuest;
    use exports::serverbox::cron::jobs::Guest as JobsGuest;
    use exports::sbm::app::ui::Guest as UiGuest;
    use sbm::app::types::Error;
    use sbm::app::{host, job, shell};
    use sbm_plugin_sdk::i18n::{Lang, pick_zh_tw};
    use sbm_plugin_sdk::{UiActionResult, UiEffect, UiNode, UiTone};
    use serde_json::{Value, json};

    struct CronPlugin;

    fn read_crontab() -> Result<CrontabDoc, Error> {
        let out = shell::exec("LC_ALL=C crontab -l", None)?;
        if out.status != 0 {
            let err = String::from_utf8_lossy(&out.stderr);
            if is_missing_crontab_error(&err) {
                return Ok(CrontabDoc::default());
            }
            let detail = err.trim();
            return Err(Error::Internal(if detail.is_empty() {
                format!("crontab -l exited with {}", out.status)
            } else {
                detail.to_string()
            }));
        }
        let text = String::from_utf8_lossy(&out.stdout);
        Ok(CrontabDoc::parse(&text))
    }

    fn read_host_meta() -> (String, Option<WallClock>) {
        let Ok(out) = shell::exec("LC_ALL=C id -un && date '+%Y %m %d %H %M %w'", None) else {
            return ("crontab".into(), None);
        };
        if out.status != 0 {
            return ("crontab".into(), None);
        }
        let text = String::from_utf8_lossy(&out.stdout);
        let mut lines = text.lines().map(str::trim).filter(|l| !l.is_empty());
        let user = lines.next().unwrap_or("crontab").to_string();
        let clock = lines.next().and_then(WallClock::parse);
        (user, clock)
    }

    fn write_crontab(doc: &CrontabDoc) -> Result<(), Error> {
        let serialized = doc.serialize();
        let out = shell::exec("crontab -", Some(serialized.as_bytes()))?;
        if out.status != 0 {
            let err = String::from_utf8_lossy(&out.stderr).trim().to_string();
            return Err(Error::Internal(if err.is_empty() {
                format!("crontab exited with {}", out.status)
            } else {
                err
            }));
        }
        Ok(())
    }

    fn build_snapshot(doc: &CrontabDoc) -> UiActionResult {
        let (user, clock) = read_host_meta();
        let tasks = doc.tasks_at(clock);
        let enabled_count = tasks.iter().filter(|t| t.enabled).count();
        let summary_text = format!("{enabled_count} enabled · {} total", tasks.len());

        let soonest = tasks
            .iter()
            .filter(|t| t.enabled)
            .filter_map(|t| t.next_epoch_min.map(|m| (m, t)))
            .min_by_key(|(m, _)| *m)
            .map(|(_, t)| t);
        let (next_title, next_when) = match soonest {
            Some(t) => (format!("{} · {}", t.schedule, t.command), t.next_run.clone()),
            None => (String::new(), String::new()),
        };

        let preserved = doc.preserved_lines();
        let preserved_sub = if preserved.is_empty() {
            String::new()
        } else {
            format!("{} preserved verbatim on save", preserved.len())
        };
        let raw_text = doc.serialize();
        let raw_lines: Vec<String> = if raw_text.trim().is_empty() {
            vec!["#".into()]
        } else {
            raw_text.lines().map(ToOwned::to_owned).collect()
        };

        UiActionResult::new()
            .set("user", user)
            .set("summaryText", summary_text)
            .set("tasks", serde_json::to_value(&tasks).unwrap_or_else(|_| json!([])))
            .set("nextRunTitle", next_title)
            .set("nextRunWhen", next_when)
            .set("preservedLines", json!(preserved))
            .set("preservedSubtitle", preserved_sub)
            .set("rawLines", json!(raw_lines))
    }

    fn arg_task_id(args: &Value) -> &str {
        args["id"]
            .as_str()
            .filter(|s| !s.is_empty())
            .or_else(|| args["selectedId"].as_str())
            .unwrap_or_default()
    }

    impl ApiGuest for CronPlugin {
        fn list_tasks() -> Result<String, Error> {
            let doc = read_crontab()?;
            let (_, clock) = read_host_meta();
            serde_json::to_string(&doc.tasks_at(clock)).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl JobsGuest for CronPlugin {
        fn run_task(command: String) -> Result<i32, Error> {
            let trimmed = command.trim();
            if trimmed.is_empty() {
                return Err(Error::InvalidArgument("command cannot be empty".into()));
            }
            let rendered = render_crontab_command_for_sh(trimmed);
            job::line(&format!("Running: {trimmed}"));
            let status = job::run(&rendered)?;
            job::line(&format!("Exited with status {status}"));
            Ok(status)
        }
    }

    impl UiGuest for CronPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(Lang::from_tag(&host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload: String) -> Result<String, Error> {
            let args: Value = serde_json::from_str(&payload).unwrap_or_else(|_| json!({}));
            let res = match action_id.as_str() {
                "load" => {
                    let doc = read_crontab()?;
                    build_snapshot(&doc)
                }
                "prepare_edit" => {
                    let id = arg_task_id(&args);
                    let doc = read_crontab()?;
                    let task = doc.find_task(id).map_err(Error::FailedPrecondition)?;
                    UiActionResult::new()
                        .set("editingId", task.id)
                        .set("draftSchedule", task.schedule)
                        .set("draftCommand", task.command)
                        .set("draftComment", task.comment)
                        .set("draftEnabled", task.enabled)
                        .close_sheet()
                        .effect(UiEffect::OpenSheet { sheet: "editor".into() })
                }
                "save" => {
                    let editing_id = args["editingId"].as_str().filter(|s| !s.is_empty());
                    let schedule = args["draftSchedule"].as_str().unwrap_or_default();
                    let command = args["draftCommand"].as_str().unwrap_or_default();
                    let comment = args["draftComment"].as_str().unwrap_or_default();
                    let enabled = args["draftEnabled"].as_bool().unwrap_or(true);
                    let mut doc = read_crontab()?;
                    doc.upsert(editing_id, schedule, command, comment, enabled)
                        .map_err(Error::InvalidArgument)?;
                    write_crontab(&doc)?;
                    build_snapshot(&doc).close_sheet().toast(UiTone::Success, "Saved")
                }
                "set_enabled" => {
                    let id = arg_task_id(&args);
                    let target = args["enabled"]
                        .as_bool()
                        .ok_or_else(|| Error::InvalidArgument("missing boolean 'enabled'".into()))?;
                    let mut doc = read_crontab()?;
                    let (enabled, _) =
                        doc.set_enabled(id, target).map_err(Error::FailedPrecondition)?;
                    write_crontab(&doc)?;
                    build_snapshot(&doc).toast(
                        UiTone::Success,
                        if enabled { "Enabled" } else { "Disabled" },
                    )
                }
                "toggle" => {
                    let id = arg_task_id(&args);
                    let mut doc = read_crontab()?;
                    let (enabled, _) = doc.toggle(id).map_err(Error::FailedPrecondition)?;
                    write_crontab(&doc)?;
                    build_snapshot(&doc).toast(
                        UiTone::Info,
                        if enabled { "Enabled" } else { "Disabled" },
                    )
                }
                "delete" => {
                    let id = arg_task_id(&args);
                    let mut doc = read_crontab()?;
                    doc.delete(id).map_err(Error::FailedPrecondition)?;
                    write_crontab(&doc)?;
                    build_snapshot(&doc).toast(UiTone::Warning, "Deleted")
                }
                "run_now" => {
                    let id = arg_task_id(&args);
                    let doc = read_crontab()?;
                    let task = doc.find_task(id).map_err(Error::FailedPrecondition)?;
                    UiActionResult::new().run_job(
                        "runTask",
                        Some(json!({ "command": task.command })),
                        Some(format!("Cron · {}", task.summary)),
                    )
                }
                other => return Err(Error::InvalidArgument(format!("unknown action: {other}"))),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let lang = Lang::from_tag(&host::locale());
            let doc = read_crontab()?;
            let (_, clock) = read_host_meta();
            let tasks = doc.tasks_at(clock);
            let active = tasks.iter().filter(|t| t.enabled).count();
            let soonest = tasks
                .iter()
                .filter(|t| t.enabled)
                .filter_map(|t| t.next_epoch_min.map(|m| (m, t)))
                .min_by_key(|(m, _)| *m)
                .map(|(_, t)| t);
            let mut children = vec![UiNode::row(
                10.0,
                vec![
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Enabled", "已启用", "已啟用").into(),
                        value: active.to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Success),
                    },
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Total", "总计", "總計").into(),
                        value: tasks.len().to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Neutral),
                    },
                ],
            )];
            if let Some(next) = soonest {
                children.push(UiNode::Banner {
                    icon: Some("alarm".into()),
                    label: pick_zh_tw(lang, "Next run", "下次运行", "下次執行").into(),
                    title: format!("{} · {}", next.schedule, next.command),
                    title_key: None,
                    trailing: Some(next.next_run.clone()),
                    trailing_key: None,
                    monospace: true,
                    tone: Some(UiTone::Primary),
                    action: None,
                });
            }
            let node = UiNode::column(8.0, children);
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(CronPlugin);
}
