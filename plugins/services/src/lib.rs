//! Standalone `lk.services` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported): service manager
//! detection, unit listing/details parsing, log parsing, and privileged action
//! execution for systemd, Procd, and OpenRC live entirely inside this
//! `wasm32-wasip2` plugin.

pub mod model;

use model::{
    ServiceAction, ServiceListing, ServiceListingNotice, ServiceManagerProbe, ServiceManagerType,
    ServiceScope, ServiceState, ServiceUnit, format_bytes, format_next_elapse_label,
    format_since_label,
};
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiConfirmSpec, UiDerived, UiDerivedOp,
    UiItemMenuAction, UiNode, UiOption, UiPageSpec, UiSheetSpec, UiSpec, UiTone,
};
use serde_json::{Value, json};

const MAX_PREVIEW_LINES: usize = 500;
const MAX_UNITS_IN_UI: usize = 2000;

/// Truncates a string to at most `max_bytes` UTF-8 bytes with an ellipsis so
/// host validation caps (Toast <= 1024 B, RunJob.title <= 256 B) are never exceeded.
pub fn truncate_utf8(s: &str, max_bytes: usize) -> String {
    if s.len() <= max_bytes {
        return s.to_string();
    }
    let ellipsis = "…";
    let budget = max_bytes.saturating_sub(ellipsis.len());
    let mut end = budget.min(s.len());
    while end > 0 && !s.is_char_boundary(end) {
        end -= 1;
    }
    let mut out = String::with_capacity(end + ellipsis.len());
    out.push_str(&s[..end]);
    out.push_str(ellipsis);
    out
}

fn unit_menu_actions() -> Vec<UiItemMenuAction> {
    vec![
        UiItemMenuAction {
            label: "Details".into(),
            icon: Some("visibility".into()),
            destructive: false,
            action: UiActionSpec::remote("inspect_unit").with_from_row("key", "key"),
        },
        UiItemMenuAction {
            label: "Start".into(),
            icon: Some("play_arrow".into()),
            destructive: false,
            action: UiActionSpec::remote("unit_action")
                .with_arg("op", "start")
                .with_from_row("key", "key"),
        },
        UiItemMenuAction {
            label: "Restart".into(),
            icon: Some("refresh".into()),
            destructive: false,
            action: UiActionSpec::remote("unit_action")
                .with_arg("op", "restart")
                .with_from_row("key", "key")
                .with_confirm(UiConfirmSpec {
                    title: "Restart service".into(),
                    message: "Restart `{{fullName}}`?".into(),
                    confirm_label: Some("Restart".into()),
                    destructive: true,
                }),
        },
        UiItemMenuAction {
            label: "Stop".into(),
            icon: Some("stop".into()),
            destructive: true,
            action: UiActionSpec::remote("unit_action")
                .with_arg("op", "stop")
                .with_from_row("key", "key")
                .with_confirm(UiConfirmSpec {
                    title: "Stop service".into(),
                    message: "Stop `{{fullName}}`? Active connections or dependent services may be interrupted.".into(),
                    confirm_label: Some("Stop".into()),
                    destructive: true,
                }),
        },
        UiItemMenuAction {
            label: "Status".into(),
            icon: Some("info".into()),
            destructive: false,
            action: UiActionSpec::remote("view_status").with_from_row("key", "key"),
        },
        UiItemMenuAction {
            label: "Unit file".into(),
            icon: Some("description".into()),
            destructive: false,
            action: UiActionSpec::remote("view_definition").with_from_row("key", "key"),
        },
    ]
}

fn build_unit_list(id: &str, items_key: &str) -> UiNode {
    UiNode::ItemList {
        id: id.into(),
        items_key: items_key.into(),
        item_key: "key".into(),
        title_field: "name".into(),
        subtitle_field: Some("subtitle".into()),
        subtitle_prefix: None,
        subtitle_monospace: false,
        badge_field: Some("stateBadge".into()),
        tag_field: Some("tag".into()),
        meta_field: Some("meta".into()),
        enabled_field: None,
        toggle_action: None,
        row_action: Some(UiActionSpec::remote("inspect_unit").with_from_row("key", "key")),
        menu_actions: unit_menu_actions(),
        empty_text: None,
        empty_icon: None,
    }
}

fn detail_action_button(
    id: &str,
    label: &str,
    icon: &str,
    op: &str,
    primary: bool,
    destructive: bool,
    confirm: Option<UiConfirmSpec>,
) -> UiNode {
    let mut act = UiActionSpec::remote("unit_action")
        .with_arg("op", op)
        .with_arg("fromDetail", true)
        .with_send_keys(["detailKey"]);
    if let Some(c) = confirm {
        act = act.with_confirm(c);
    }
    UiNode::Button {
        id: id.into(),
        label: label.into(),
        icon: Some(icon.into()),
        primary,
        destructive,
        disabled: false,
        disabled_key: None,
        action: Some(act),
    }
}

pub fn build_spec() -> UiSpec {
    let root = UiNode::column(
        10.0,
        vec![
            UiNode::row_between(
                8.0,
                vec![
                    UiNode::Badge {
                        text: String::new(),
                        text_key: Some("managerLabel".into()),
                        icon: Some("settings_applications".into()),
                        tone: None,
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
            UiNode::Divider,
            UiNode::Cond {
                key: "unsupportedText".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Banner {
                    icon: Some("warning".into()),
                    label: "Service manager unsupported".into(),
                    title: String::new(),
                    title_key: Some("unsupportedText".into()),
                    trailing: None,
                    trailing_key: None,
                    monospace: false,
                    tone: Some(UiTone::Warning),
                    action: None,
                }],
                otherwise: vec![
                    UiNode::Cond {
                        key: "noticeTitle".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![UiNode::Banner {
                            icon: Some("info".into()),
                            label: "Notice".into(),
                            title: String::new(),
                            title_key: Some("noticeTitle".into()),
                            trailing: None,
                            trailing_key: Some("noticeDetail".into()),
                            monospace: false,
                            tone: Some(UiTone::Info),
                            action: None,
                        }],
                        otherwise: Vec::new(),
                    },
                    UiNode::Cond {
                        key: "hasUserScope".into(),
                        equals: Some(json!(true)),
                        truthy: None,
                        then: vec![UiNode::Tabs {
                            id: "scope_tabs".into(),
                            selected: "all".into(),
                            bind: Some("scopeFilter".into()),
                            options: vec![
                                UiOption::new("all", "All"),
                                UiOption::new("system", "System"),
                                UiOption::new("user", "User"),
                            ],
                            action: None,
                        }],
                        otherwise: Vec::new(),
                    },
                    UiNode::search_bar("search", "search", "Filter services..."),
                    UiNode::ChipGroup {
                        id: "status_filter".into(),
                        selected: vec!["all".into()],
                        bind: Some("statusFilter".into()),
                        multi: false,
                        options: vec![
                            UiOption::new("all", "All"),
                            UiOption::new("failed", "Failed"),
                            UiOption::new("running", "Running"),
                            UiOption::new("stopped", "Stopped"),
                            UiOption::new("disabled", "Disabled"),
                        ],
                        action: None,
                    },
                    UiNode::Cond {
                        key: "visibleCount".into(),
                        equals: None,
                        truthy: Some(false),
                        then: vec![UiNode::Empty {
                            title: "No matching services".into(),
                            icon: Some("settings_applications".into()),
                        }],
                        otherwise: Vec::new(),
                    },
                    UiNode::Cond {
                        key: "attentionCount".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![
                            UiNode::SectionHeader {
                                label: "Needs attention".into(),
                                count_key: Some("attentionCount".into()),
                            },
                            build_unit_list("attention_units", "attentionUnits"),
                        ],
                        otherwise: Vec::new(),
                    },
                    UiNode::Cond {
                        key: "normalCount".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![
                            UiNode::SectionHeader {
                                label: "Services".into(),
                                count_key: Some("normalCount".into()),
                            },
                            build_unit_list("normal_units", "normalUnits"),
                        ],
                        otherwise: Vec::new(),
                    },
                ],
            },
        ],
    );

    let detail_page = UiPageSpec {
        title: "Service".into(),
        body: UiNode::column(
            12.0,
            vec![
                UiNode::Card {
                    title: None,
                    subtitle: None,
                    children: vec![UiNode::column(
                        6.0,
                        vec![
                            UiNode::Text {
                                text: String::new(),
                                text_key: Some("detailFullName".into()),
                                style: Some("title".into()),
                                monospace: true,
                                tone: None,
                            },
                            UiNode::Cond {
                                key: "detailDescription".into(),
                                equals: None,
                                truthy: Some(true),
                                then: vec![UiNode::Text {
                                    text: String::new(),
                                    text_key: Some("detailDescription".into()),
                                    style: Some("caption".into()),
                                    monospace: false,
                                    tone: None,
                                }],
                                otherwise: Vec::new(),
                            },
                            UiNode::Text {
                                text: String::new(),
                                text_key: Some("detailStateLine".into()),
                                style: Some("caption".into()),
                                monospace: false,
                                tone: Some(UiTone::Primary),
                            },
                        ],
                    )],
                },
                UiNode::Cond {
                    key: "detailProblem".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("error".into()),
                        label: "Failed".into(),
                        title: String::new(),
                        title_key: Some("detailProblem".into()),
                        trailing: None,
                        trailing_key: Some("detailSince".into()),
                        monospace: false,
                        tone: Some(UiTone::Danger),
                        action: None,
                    }],
                    otherwise: Vec::new(),
                },
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Cond {
                            key: "detailCanStart".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![detail_action_button(
                                "btn_start",
                                "Start",
                                "play_arrow",
                                "start",
                                true,
                                false,
                                None,
                            )],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailCanRestart".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![detail_action_button(
                                "btn_restart",
                                "Restart",
                                "refresh",
                                "restart",
                                true,
                                false,
                                Some(UiConfirmSpec {
                                    title: "Restart service".into(),
                                    message: "Restart this service now?".into(),
                                    confirm_label: Some("Restart".into()),
                                    destructive: true,
                                }),
                            )],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailCanStop".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![detail_action_button(
                                "btn_stop",
                                "Stop",
                                "stop",
                                "stop",
                                false,
                                true,
                                Some(UiConfirmSpec {
                                    title: "Stop service".into(),
                                    message: "Stop this service? Dependent services or active connections may be interrupted.".into(),
                                    confirm_label: Some("Stop".into()),
                                    destructive: true,
                                }),
                            )],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailCanEnable".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![detail_action_button(
                                "btn_enable",
                                "Enable",
                                "check_circle",
                                "enable",
                                false,
                                false,
                                None,
                            )],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailCanDisable".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![detail_action_button(
                                "btn_disable",
                                "Disable",
                                "power_settings_new",
                                "disable",
                                false,
                                true,
                                Some(UiConfirmSpec {
                                    title: "Disable service".into(),
                                    message: "Disable automatic startup for this service?".into(),
                                    confirm_label: Some("Disable".into()),
                                    destructive: true,
                                }),
                            )],
                            otherwise: Vec::new(),
                        },
                    ],
                ),
                UiNode::Card {
                    title: None,
                    subtitle: None,
                    children: vec![
                        UiNode::kv_bound("Startup", "detailStartup", true),
                        UiNode::Divider,
                        UiNode::kv_bound("Type", "detailUnitType", true),
                        UiNode::Divider,
                        UiNode::kv_bound("Scope", "detailScope", true),
                        UiNode::Divider,
                        UiNode::kv_bound("Memory", "detailMemory", true),
                        UiNode::Cond {
                            key: "detailNextElapse".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![
                                UiNode::Divider,
                                UiNode::kv_bound("Next run", "detailNextElapse", true),
                            ],
                            otherwise: Vec::new(),
                        },
                    ],
                },
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Button {
                            id: "btn_view_status".into(),
                            label: "Status".into(),
                            icon: Some("info".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("view_status").with_send_keys(["detailKey"]),
                            ),
                        },
                        UiNode::Button {
                            id: "btn_view_def".into(),
                            label: "Unit file".into(),
                            icon: Some("description".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("view_definition")
                                    .with_send_keys(["detailKey"]),
                            ),
                        },
                        UiNode::Cond {
                            key: "detailHasLogs".into(),
                            equals: Some(json!(true)),
                            truthy: None,
                            then: vec![UiNode::Button {
                                id: "btn_stream_logs".into(),
                                label: "Live logs".into(),
                                icon: Some("terminal".into()),
                                primary: false,
                                destructive: false,
                                disabled: false,
                                disabled_key: None,
                                action: Some(
                                    UiActionSpec::remote("stream_logs")
                                        .with_send_keys(["detailKey"]),
                                ),
                            }],
                            otherwise: Vec::new(),
                        },
                    ],
                ),
                UiNode::Cond {
                    key: "detailHasLogs".into(),
                    equals: Some(json!(true)),
                    truthy: None,
                    then: vec![
                        UiNode::SectionHeader { label: "Recent logs".into(), count_key: None },
                        UiNode::Cond {
                            key: "detailLogNotice".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::Banner {
                                icon: Some("warning".into()),
                                label: "Log access".into(),
                                title: String::new(),
                                title_key: Some("detailLogNotice".into()),
                                trailing: None,
                                trailing_key: None,
                                monospace: false,
                                tone: Some(UiTone::Warning),
                                action: None,
                            }],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailLogLines".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::LogView {
                                lines: Vec::new(),
                                lines_key: Some("detailLogLines".into()),
                            }],
                            otherwise: vec![UiNode::Cond {
                                key: "detailLogEmpty".into(),
                                equals: Some(json!(true)),
                                truthy: None,
                                then: vec![UiNode::Empty {
                                    title: "No recent log entries".into(),
                                    icon: Some("notes".into()),
                                }],
                                otherwise: Vec::new(),
                            }],
                        },
                    ],
                    otherwise: Vec::new(),
                },
            ],
        ),
    };

    let status_sheet = UiSheetSpec {
        title: "Unit status".into(),
        body: UiNode::LogView { lines: Vec::new(), lines_key: Some("previewLines".into()) },
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    let definition_sheet = UiSheetSpec {
        title: "Unit file".into(),
        body: UiNode::LogView { lines: Vec::new(), lines_key: Some("previewLines".into()) },
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    UiSpec::new(root)
        .state("managerLabel", "Services")
        .state("summaryText", "")
        .state("unsupportedText", "")
        .state("noticeTitle", "")
        .state("noticeDetail", "")
        .state("hasUserScope", false)
        .state("scopeFilter", "all")
        .state("statusFilter", "all")
        .state("search", "")
        .state("units", json!([]))
        .state("detailKey", "")
        .state("detailFullName", "")
        .state("detailDescription", "")
        .state("detailStateLine", "")
        .state("detailProblem", "")
        .state("detailSince", "")
        .state("detailStartup", "—")
        .state("detailUnitType", "service")
        .state("detailScope", "system")
        .state("detailMemory", "—")
        .state("detailNextElapse", "")
        .state("detailCanStart", false)
        .state("detailCanStop", false)
        .state("detailCanRestart", false)
        .state("detailCanEnable", false)
        .state("detailCanDisable", false)
        .state("detailHasLogs", false)
        .state("detailLogNotice", "")
        .state("detailLogEmpty", true)
        .state("detailLogLines", json!([]))
        .state("previewLines", json!([]))
        .derived(UiDerived {
            id: "scopedUnits".into(),
            source: "units".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "scope".into(),
                value: None,
                value_key: Some("scopeFilter".into()),
                ignore_values: vec!["all".into()],
            }],
        })
        .derived(UiDerived {
            id: "searchedUnits".into(),
            source: "scopedUnits".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "search".into(),
                fields: vec![
                    "name".into(),
                    "fullName".into(),
                    "subtitle".into(),
                    "startup".into(),
                ],
            }],
        })
        .derived(UiDerived {
            id: "stateFilteredUnits".into(),
            source: "searchedUnits".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "state".into(),
                value: None,
                value_key: Some("statusFilter".into()),
                ignore_values: vec!["all".into(), "disabled".into()],
            }],
        })
        .derived(UiDerived {
            id: "visibleUnits".into(),
            source: "stateFilteredUnits".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "disabledFilter".into(),
                value: None,
                value_key: Some("statusFilter".into()),
                ignore_values: vec![
                    "all".into(),
                    "failed".into(),
                    "running".into(),
                    "stopped".into(),
                ],
            }],
        })
        .derived(UiDerived {
            id: "attentionUnits".into(),
            source: "visibleUnits".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "needsAttention".into(),
                value: Some("true".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "normalUnits".into(),
            source: "visibleUnits".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "needsAttention".into(),
                value: Some("false".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "attentionCount".into(),
            source: "attentionUnits".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "normalCount".into(),
            source: "normalUnits".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "visibleCount".into(),
            source: "visibleUnits".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .page("service_detail", detail_page)
        .sheet("unit_status", status_sheet)
        .sheet("unit_file", definition_sheet)
        .init_action("load")
        .refresh_action("load")
}

pub fn unit_to_row(unit: &ServiceUnit, sampled_at_millis: Option<i64>, show_scope: bool) -> Value {
    let subtitle = unit
        .problem_line()
        .or_else(|| unit.description.clone())
        .or_else(|| unit.sub_state.clone())
        .unwrap_or_else(|| unit.full_name.clone());

    let mut tag_parts = Vec::new();
    if show_scope && unit.scope == ServiceScope::User {
        tag_parts.push("user");
    }
    if unit.unit_type != model::ServiceUnitType::Service {
        tag_parts.push(unit.unit_type.as_str());
    }
    if let Some(startup) = unit.startup() {
        tag_parts.push(startup);
    }
    let tag = tag_parts.join(" · ");

    let mut meta_parts = Vec::new();
    if let Some(bytes) = unit.memory_bytes {
        meta_parts.push(format_bytes(bytes));
    }
    if let Some(next) = format_next_elapse_label(unit, sampled_at_millis) {
        meta_parts.push(next);
    } else if let Some(since) = format_since_label(unit, sampled_at_millis) {
        meta_parts.push(since);
    }
    let meta = meta_parts.join(" · ");

    json!({
        "key": unit.key(),
        "name": unit.name,
        "fullName": unit.full_name,
        "scope": unit.scope.as_str(),
        "state": unit.state.as_str(),
        "stateBadge": unit.state.badge_label(),
        "needsAttention": if unit.needs_attention { "true" } else { "false" },
        "disabledFilter": if unit.enabled == Some(false) { "disabled" } else { "" },
        "subtitle": subtitle,
        "tag": tag,
        "meta": meta,
        "startup": unit.startup().unwrap_or(""),
    })
}

pub fn build_listing_patch(
    probe: &ServiceManagerProbe,
    manager: ServiceManagerType,
    listing: &ServiceListing,
) -> UiActionResult {
    let total = listing.units.len();
    let running = listing.units.iter().filter(|u| u.state == ServiceState::Running).count();
    let failed = listing.units.iter().filter(|u| u.state == ServiceState::Failed).count();
    let summary = if failed > 0 {
        format!("{running} running · {failed} failed · {total} total")
    } else {
        format!("{running} running · {total} total")
    };

    let (mut notice_title, mut notice_detail) = match listing.notice {
        Some(ServiceListingNotice::UserScopeUnavailable) => (
            "User scope unavailable (system units shown)".to_string(),
            listing.detail.clone().unwrap_or_default(),
        ),
        Some(ServiceListingNotice::DetailsUnavailable) => (
            "Some service details are unavailable".to_string(),
            listing.detail.clone().unwrap_or_default(),
        ),
        None => (String::new(), String::new()),
    };

    if total > MAX_UNITS_IN_UI {
        let trunc = format!("Showing first {MAX_UNITS_IN_UI} of {total} units.");
        if notice_title.is_empty() {
            notice_title = trunc;
        } else if notice_detail.is_empty() {
            notice_detail = trunc;
        } else {
            notice_detail = format!("{notice_detail}\n{trunc}");
        }
    }

    let show_scope = manager.supports_user_scope();
    let rows: Vec<Value> = listing
        .units
        .iter()
        .take(MAX_UNITS_IN_UI)
        .map(|u| unit_to_row(u, listing.sampled_at_for(u.scope), show_scope))
        .collect();

    let manager_label = {
        let desc = probe.description();
        if desc.is_empty() { manager.display_name().to_string() } else { desc }
    };

    let mut res = UiActionResult::new()
        .set("managerLabel", manager_label)
        .set("summaryText", summary)
        .set("unsupportedText", "")
        .set("noticeTitle", notice_title)
        .set("noticeDetail", notice_detail)
        .set("hasUserScope", show_scope)
        .set("units", Value::Array(rows));

    if !show_scope {
        res = res.set("scopeFilter", "all");
    }
    res
}

pub fn apply_detail_patch(
    mut res: UiActionResult,
    manager: ServiceManagerType,
    unit: &ServiceUnit,
    sampled_at_millis: Option<i64>,
    log: Option<&model::ServiceLog>,
    log_error: Option<&str>,
) -> UiActionResult {
    let since_label = format_since_label(unit, sampled_at_millis).unwrap_or_default();
    let mut state_parts = vec![unit.state.badge_label().to_string()];
    if let Some(sub) = unit.sub_state.as_deref() {
        if !sub.is_empty() && !sub.eq_ignore_ascii_case(unit.state.badge_label()) {
            state_parts.push(sub.to_string());
        }
    }
    if !since_label.is_empty() {
        state_parts.push(since_label.clone());
    }

    let has_logs = manager.supports_logs() && (log.is_some() || log_error.is_some());
    let (log_lines, log_notice, log_empty) = if let Some(err) = log_error {
        (
            Vec::new(),
            truncate_utf8(&format!("Could not read recent logs: {err}"), 512),
            false,
        )
    } else {
        match log {
            Some(l) if l.unreadable => (
                Vec::new(),
                "Insufficient permissions to read journald logs for this unit.".to_string(),
                false,
            ),
            Some(l) => {
                let lines: Vec<String> = l
                    .lines
                    .iter()
                    .take(MAX_PREVIEW_LINES)
                    .map(|line| line.format_display())
                    .collect();
                let empty = lines.is_empty();
                (lines, String::new(), empty)
            }
            None => (Vec::new(), String::new(), false),
        }
    };

    res = res
        .set("detailKey", unit.key())
        .set("detailFullName", unit.full_name.clone())
        .set("detailDescription", unit.description.clone().unwrap_or_default())
        .set("detailStateLine", state_parts.join(" · "))
        .set("detailProblem", unit.problem_line().unwrap_or_default())
        .set("detailSince", since_label)
        .set("detailStartup", unit.startup().unwrap_or("—"))
        .set("detailUnitType", unit.unit_type.as_str())
        .set("detailScope", unit.scope.as_str())
        .set(
            "detailMemory",
            unit.memory_bytes.map(format_bytes).unwrap_or_else(|| "—".into()),
        )
        .set(
            "detailNextElapse",
            format_next_elapse_label(unit, sampled_at_millis).unwrap_or_default(),
        )
        .set("detailCanStart", unit.actions.contains(&ServiceAction::Start))
        .set("detailCanStop", unit.actions.contains(&ServiceAction::Stop))
        .set("detailCanRestart", unit.actions.contains(&ServiceAction::Restart))
        .set("detailCanEnable", unit.actions.contains(&ServiceAction::Enable))
        .set("detailCanDisable", unit.actions.contains(&ServiceAction::Disable))
        .set("detailHasLogs", has_logs)
        .set("detailLogNotice", log_notice)
        .set("detailLogEmpty", log_empty)
        .set("detailLogLines", json!(log_lines));
    res
}

#[cfg(target_arch = "wasm32")]
mod guest {
    use super::*;
    use sbm_plugin_sdk::UiEffect;
    use model::{
        CommandOutput, DETECT_SCRIPT, OPENRC_CATALOG_SCRIPT, OPENRC_STARTUP_COMMAND,
        OPENRC_STATUS_COMMAND, OpenRcOutputs, PROCD_CATALOG_SCRIPT, PROCD_STATUS_COMMAND,
        ProcdOutputs, ServiceLog, SystemdOutputs, parse_openrc_listing, parse_probe,
        parse_procd_listing, parse_recent_log, parse_systemd_listing,
    };

    const RECENT_LOG_LINES: u32 = 50;

    wit_bindgen::generate!({
        world: "lk:services/services@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::lk::services::api::Guest as ApiGuest;
    use exports::lk::services::jobs::Guest as JobsGuest;
    use exports::lk::services::ui::Guest as UiGuest;
    use sbm::app::host;
    use sbm::app::job;
    use sbm::app::types::Error;

    struct ServicesPlugin;

    fn exec_cmd(cmd: &str) -> Result<CommandOutput, Error> {
        let out = host::exec(cmd, None)?;
        Ok(CommandOutput {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            status: out.status,
        })
    }

    fn probe_manager() -> Result<ServiceManagerProbe, Error> {
        let out = exec_cmd(DETECT_SCRIPT)?;
        if !out.succeeded() && out.stdout.trim().is_empty() {
            let msg = out.combined();
            return Err(Error::Internal(if msg.is_empty() {
                format!("service manager detection exited with {}", out.status)
            } else {
                msg
            }));
        }
        Ok(parse_probe(&out.stdout))
    }

    fn exec_optional(cmd: &str) -> Result<CommandOutput, Error> {
        match exec_cmd(cmd) {
            Ok(out) => Ok(out),
            Err(err @ (Error::Cancelled | Error::PermissionDenied(_))) => Err(err),
            Err(err) => Ok(CommandOutput::failed(error_message(&err))),
        }
    }

    fn read_listing(manager: ServiceManagerType) -> Result<ServiceListing, Error> {
        match manager {
            ServiceManagerType::Systemd => {
                let sys_list = exec_cmd(&manager.list_command(ServiceScope::System).unwrap())?;
                if !sys_list.succeeded() {
                    let detail = sys_list.combined();
                    return Err(Error::Internal(if detail.is_empty() {
                        format!("systemctl list-units exited with {}", sys_list.status)
                    } else {
                        detail
                    }));
                }
                let sys_unit_files =
                    exec_optional(&manager.unit_files_command(ServiceScope::System).unwrap())?;
                let sys_details =
                    exec_optional(&manager.details_command(ServiceScope::System).unwrap())?;
                let user_list = exec_optional(&manager.list_command(ServiceScope::User).unwrap())?;
                let (user_unit_files, user_details) = if user_list.succeeded() {
                    (
                        exec_optional(&manager.unit_files_command(ServiceScope::User).unwrap())?,
                        exec_optional(&manager.details_command(ServiceScope::User).unwrap())?,
                    )
                } else {
                    (
                        CommandOutput::failed("user scope unavailable"),
                        CommandOutput::failed("user scope unavailable"),
                    )
                };
                parse_systemd_listing(&SystemdOutputs {
                    system_list: &sys_list,
                    system_unit_files: &sys_unit_files,
                    system_details: &sys_details,
                    user_list: &user_list,
                    user_unit_files: &user_unit_files,
                    user_details: &user_details,
                })
                .map_err(|e| Error::Internal(e.detail))
            }
            ServiceManagerType::Procd => {
                let catalog = exec_cmd(PROCD_CATALOG_SCRIPT)?;
                let status = exec_optional(PROCD_STATUS_COMMAND)?;
                parse_procd_listing(&ProcdOutputs { catalog: &catalog, status: &status })
                    .map_err(|e| Error::Internal(e.detail))
            }
            ServiceManagerType::Openrc => {
                let status = exec_cmd(OPENRC_STATUS_COMMAND)?;
                let catalog = exec_optional(OPENRC_CATALOG_SCRIPT)?;
                let startup = exec_optional(OPENRC_STARTUP_COMMAND)?;
                parse_openrc_listing(&OpenRcOutputs {
                    catalog: &catalog,
                    status: &status,
                    startup: &startup,
                })
                .map_err(|e| Error::Internal(e.detail))
            }
        }
    }

    fn load_supported() -> Result<(ServiceManagerProbe, Option<(ServiceManagerType, ServiceListing)>), Error> {
        let probe = probe_manager()?;
        let Some(manager) = probe.manager_type else {
            return Ok((probe, None));
        };
        let listing = read_listing(manager)?;
        Ok((probe, Some((manager, listing))))
    }

    fn require_unit<'a>(listing: &'a ServiceListing, key: &str) -> Result<&'a ServiceUnit, Error> {
        if key.is_empty() {
            return Err(Error::InvalidArgument("missing unit key".into()));
        }
        listing
            .units
            .iter()
            .find(|u| u.key() == key)
            .ok_or_else(|| Error::NotFound(format!("service unit `{key}` not found")))
    }

    fn fetch_recent_log(
        manager: ServiceManagerType,
        unit: &ServiceUnit,
    ) -> Result<(Option<ServiceLog>, Option<String>), Error> {
        let Some(cmd) = manager.recent_log_command(unit, RECENT_LOG_LINES) else {
            return Ok((None, None));
        };
        let out = match exec_cmd(&cmd) {
            Ok(out) => out,
            Err(err @ (Error::Cancelled | Error::PermissionDenied(_))) => return Err(err),
            Err(err) => return Ok((None, Some(error_message(&err)))),
        };
        match parse_recent_log(manager, &out) {
            Some(log) => Ok((Some(log), None)),
            None if !out.succeeded() => {
                let msg = out.combined();
                Ok((
                    None,
                    Some(if msg.is_empty() {
                        format!("log reader exited with {}", out.status)
                    } else {
                        msg
                    }),
                ))
            }
            None => Ok((None, None)),
        }
    }

    fn arg_key<'a>(args: &'a Value) -> &'a str {
        args["key"]
            .as_str()
            .filter(|s| !s.is_empty())
            .or_else(|| args["detailKey"].as_str().filter(|s| !s.is_empty()))
            .unwrap_or_default()
    }

    fn lines_from_output(text: &str, empty_fallback: &str) -> Vec<String> {
        let normalized = model::normalize_newlines(text);
        let lines: Vec<String> = normalized
            .lines()
            .take(MAX_PREVIEW_LINES)
            .map(ToOwned::to_owned)
            .collect();
        if lines.is_empty() { vec![empty_fallback.to_string()] } else { lines }
    }

    fn error_message(err: &Error) -> String {
        match err {
            Error::PermissionDenied(s)
            | Error::InvalidArgument(s)
            | Error::NotFound(s)
            | Error::AlreadyExists(s)
            | Error::FailedPrecondition(s)
            | Error::Unavailable(s)
            | Error::Internal(s) => s.clone(),
            Error::DeadlineExceeded => "timed out".into(),
            Error::Cancelled => "cancelled".into(),
        }
    }

    impl ApiGuest for ServicesPlugin {
        fn list_services() -> Result<String, Error> {
            let (probe, loaded) = load_supported()?;
            let body = match loaded {
                Some((manager, listing)) => json!({
                    "available": true,
                    "manager": manager.display_name(),
                    "description": probe.description(),
                    "supportsUserScope": manager.supports_user_scope(),
                    "notice": listing.notice,
                    "detail": listing.detail,
                    "sampledAtMillis": listing.sampled_at_millis,
                    "units": listing.units,
                }),
                None => json!({
                    "available": false,
                    "detectedManager": probe.detected_name,
                    "description": probe.description(),
                    "units": [],
                }),
            };
            serde_json::to_string(&body).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl JobsGuest for ServicesPlugin {
        fn tail_logs(unit_key: String) -> Result<i32, Error> {
            let (_, loaded) = load_supported()?;
            let Some((manager, listing)) = loaded else {
                return Err(Error::FailedPrecondition("unsupported service manager".into()));
            };
            let unit = require_unit(&listing, unit_key.trim())?;
            let cmd = manager
                .follow_log_command(unit, RECENT_LOG_LINES)
                .ok_or_else(|| {
                    Error::FailedPrecondition(format!(
                        "{} does not keep per-unit logs",
                        manager.display_name()
                    ))
                })?;
            job::line(&format!("Streaming logs for {}...", unit.full_name));
            let status = job::run(&cmd)?;
            job::line(&format!("Log stream exited with status {status}"));
            Ok(status)
        }
    }

    impl UiGuest for ServicesPlugin {
        fn spec() -> Result<String, Error> {
            build_spec().to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload: String) -> Result<String, Error> {
            let args: Value = serde_json::from_str(&payload).unwrap_or_else(|_| json!({}));
            let res = match action_id.as_str() {
                "load" => {
                    let (probe, loaded) = load_supported()?;
                    match loaded {
                        Some((manager, listing)) => build_listing_patch(&probe, manager, &listing),
                        None => {
                            let desc = probe.description();
                            let msg = if desc.is_empty() {
                                "No supported service manager (systemd, Procd, or OpenRC) was detected on this host.".to_string()
                            } else {
                                format!("Detected `{desc}`. Supported managers: systemd, Procd, OpenRC.")
                            };
                            UiActionResult::new()
                                .set("managerLabel", if probe.detected_name.is_empty() { "Unsupported" } else { probe.detected_name.as_str() })
                                .set("summaryText", "")
                                .set("unsupportedText", msg)
                                .set("noticeTitle", "")
                                .set("noticeDetail", "")
                                .set("hasUserScope", false)
                                .set("units", json!([]))
                        }
                    }
                }
                "inspect_unit" => {
                    let key = arg_key(&args);
                    let (probe, loaded) = load_supported()?;
                    let Some((manager, listing)) = loaded else {
                        return Err(Error::FailedPrecondition("unsupported service manager".into()));
                    };
                    let unit = require_unit(&listing, key)?.clone();
                    let (log, log_err) = fetch_recent_log(manager, &unit)?;
                    let res = build_listing_patch(&probe, manager, &listing);
                    apply_detail_patch(
                        res,
                        manager,
                        &unit,
                        listing.sampled_at_for(unit.scope),
                        log.as_ref(),
                        log_err.as_deref(),
                    )
                    .effect(UiEffect::PushPage { page: "service_detail".into() })
                }
                "unit_action" => {
                    let key = arg_key(&args);
                    let op_raw = args["op"].as_str().unwrap_or_default();
                    let op = ServiceAction::parse(op_raw).ok_or_else(|| {
                        Error::InvalidArgument(format!("unknown service action: {op_raw}"))
                    })?;
                    let from_detail = args["fromDetail"].as_bool().unwrap_or(false);

                    let (_, loaded) = load_supported()?;
                    let Some((manager, listing)) = loaded else {
                        return Err(Error::FailedPrecondition("unsupported service manager".into()));
                    };
                    let unit = require_unit(&listing, key)?.clone();
                    let cmd = manager.command_for(&unit, op);
                    let out = if manager.needs_root(&unit) {
                        host::exec_root(&cmd)?
                    } else {
                        host::exec(&cmd, None)?
                    };
                    if out.status != 0 {
                        let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
                        let stdout = String::from_utf8_lossy(&out.stdout).trim().to_string();
                        let msg = if !stderr.is_empty() {
                            stderr
                        } else if !stdout.is_empty() {
                            stdout
                        } else {
                            format!("{} {} exited with {}", op.as_str(), unit.full_name, out.status)
                        };
                        return Err(Error::Internal(msg));
                    }

                    // Mutation succeeded: decouple post-mutation refresh failures so a
                    // completed action is never misreported as failed.
                    let ok_msg = format!("{} {}", op.past_tense(), unit.full_name);
                    match load_supported() {
                        Ok((probe, Some((mgr, refreshed)))) => {
                            let mut patch = build_listing_patch(&probe, mgr, &refreshed);
                            if from_detail {
                                if let Some(updated) = refreshed.units.iter().find(|u| u.key() == key) {
                                    let (log, log_err) = match fetch_recent_log(mgr, updated) {
                                        Ok(pair) => pair,
                                        Err(err) => (None, Some(error_message(&err))),
                                    };
                                    patch = apply_detail_patch(
                                        patch,
                                        mgr,
                                        updated,
                                        refreshed.sampled_at_for(updated.scope),
                                        log.as_ref(),
                                        log_err.as_deref(),
                                    );
                                } else {
                                    patch = patch.effect(UiEffect::PopPage);
                                }
                            }
                            patch.toast(UiTone::Success, truncate_utf8(&ok_msg, 512))
                        }
                        Ok(_) => UiActionResult::new().toast(
                            UiTone::Warning,
                            truncate_utf8(&format!("{ok_msg}, but manager probe changed"), 512),
                        ),
                        Err(err) => UiActionResult::new().toast(
                            UiTone::Warning,
                            truncate_utf8(
                                &format!("{ok_msg}, but refresh failed: {}", error_message(&err)),
                                512,
                            ),
                        ),
                    }
                }
                "view_status" | "view_definition" => {
                    let key = arg_key(&args);
                    let is_def = action_id == "view_definition";
                    let (_, loaded) = load_supported()?;
                    let Some((manager, listing)) = loaded else {
                        return Err(Error::FailedPrecondition("unsupported service manager".into()));
                    };
                    let unit = require_unit(&listing, key)?;
                    let cmd = if is_def {
                        manager.definition_command(unit)
                    } else {
                        manager.unit_status_command(unit)
                    };
                    // `systemctl status` and `rc-service status` legitimately exit non-zero for
                    // stopped/failed units; combine stdout + stderr verbatim.
                    let out = exec_cmd(&cmd)?;
                    let text = out.combined();
                    let lines = lines_from_output(
                        &text,
                        if is_def { "(empty unit definition)" } else { "(no status output)" },
                    );
                    let sheet = if is_def { "unit_file" } else { "unit_status" };
                    UiActionResult::new()
                        .set("previewLines", json!(lines))
                        .effect(UiEffect::OpenSheet { sheet: sheet.into() })
                }
                "stream_logs" => {
                    let key = arg_key(&args);
                    let (_, loaded) = load_supported()?;
                    let Some((manager, listing)) = loaded else {
                        return Err(Error::FailedPrecondition("unsupported service manager".into()));
                    };
                    let unit = require_unit(&listing, key)?;
                    if !manager.supports_logs() {
                        return Err(Error::FailedPrecondition(format!(
                            "{} does not keep per-unit logs",
                            manager.display_name()
                        )));
                    }
                    UiActionResult::new().run_job(
                        "tailLogs",
                        Some(json!({ "unit": unit.key() })),
                        Some(truncate_utf8(&format!("Logs · {}", unit.full_name), 180)),
                    )
                }
                other => return Err(Error::InvalidArgument(format!("unknown action: {other}"))),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let (_, loaded) = load_supported()?;
            let Some((_, listing)) = loaded else {
                let node = UiNode::Empty {
                    title: "Unsupported service manager".into(),
                    icon: Some("settings_applications".into()),
                };
                return serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()));
            };
            let running = listing.units.iter().filter(|u| u.state == ServiceState::Running).count();
            let failed_units: Vec<&ServiceUnit> = listing
                .units
                .iter()
                .filter(|u| u.state == ServiceState::Failed)
                .collect();
            let mut children = vec![UiNode::row(
                10.0,
                vec![
                    UiNode::Stat {
                        label: "Running".into(),
                        value: running.to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Success),
                    },
                    UiNode::Stat {
                        label: "Failed".into(),
                        value: failed_units.len().to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(if failed_units.is_empty() {
                            UiTone::Neutral
                        } else {
                            UiTone::Danger
                        }),
                    },
                    UiNode::Stat {
                        label: "Total".into(),
                        value: listing.units.len().to_string(),
                        value_key: None,
                        delta: None,
                        delta_key: None,
                        tone: Some(UiTone::Neutral),
                    },
                ],
            )];
            if let Some(first_failed) = failed_units.first() {
                children.push(UiNode::Banner {
                    icon: Some("error".into()),
                    label: "Failed unit".into(),
                    title: first_failed.full_name.clone(),
                    title_key: None,
                    trailing: first_failed.problem_line(),
                    trailing_key: None,
                    monospace: true,
                    tone: Some(UiTone::Danger),
                    action: None,
                });
            }
            let node = UiNode::column(8.0, children);
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(ServicesPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;
    use model::{ServiceUnitType, parse_probe};

    #[test]
    fn spec_stays_well_within_host_limits() {
        let spec = build_spec();
        assert!(spec.initial_state.len() <= 64, "too many initial_state keys: {}", spec.initial_state.len());
        assert!(spec.derived.len() <= 32, "too many derived nodes: {}", spec.derived.len());
        let encoded = spec.to_json().expect("serialize spec");
        let roundtrip: UiSpec = serde_json::from_str(&encoded).expect("deserialize spec");
        assert_eq!(roundtrip, spec);
    }

    #[test]
    fn listing_patch_formats_counts_and_rows() {
        let probe = parse_probe("systemd\tDebian GNU/Linux 12");
        let mut sshd = ServiceUnit::new("sshd", ServiceUnitType::Service, ServiceScope::System, ServiceState::Running);
        sshd.set_enabled(Some(true));
        sshd.memory_bytes = Some(8 * 1024 * 1024);
        let mut broken = ServiceUnit::new("broken", ServiceUnitType::Service, ServiceScope::System, ServiceState::Failed);
        broken.set_enabled(Some(false));
        broken.result = Some("exit-code".into());
        broken.exit_status = Some(2);

        let listing = ServiceListing {
            units: vec![sshd, broken],
            notice: None,
            detail: None,
            sampled_at_millis: Some(1_770_000_000_000),
            system_sampled_at_millis: Some(1_770_000_000_000),
            user_sampled_at_millis: None,
        };
        let patch = build_listing_patch(&probe, ServiceManagerType::Systemd, &listing);
        assert_eq!(patch.patch["summaryText"], json!("1 running · 1 failed · 2 total"));
        let units = patch.patch["units"].as_array().unwrap();
        assert_eq!(units.len(), 2);
        assert_eq!(units[0]["disabledFilter"], json!(""));
        assert_eq!(units[1]["disabledFilter"], json!("disabled"));
        assert_eq!(units[1]["needsAttention"], json!("true"));
    }
}
