//! Standalone `serverbox.firewall` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency: UFW and firewalld probing, parsing, validation, lockout reachability
//! analysis, change planning with keep-open rescue rules, and reactive UI live
//! entirely inside this `wasm32-wasip2` plugin.

pub mod model;

use model::change::{
    FirewallChange, FirewalldChange, Plan, PlanNote, UfwChange,
};
use model::firewalld::{
    self, FirewalldItem, FirewalldSnapshot, FirewalldTarget, FirewalldZone,
};
use model::ufw::{
    UfwAction, UfwChain, UfwDirection, UfwLog, UfwLogLevel, UfwPolicy, UfwRule,
    UfwRuleDraft, UfwSnapshot,
};
use model::{FirewallAccess, FirewallProbeResult, FirewallReach};
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiDerived, UiDerivedOp, UiEffect, UiHeaderAction,
    UiItemMenuAction, UiNode, UiOption, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

const MAX_ITEMS_IN_UI: usize = 2000;

/// Truncates a string to at most `max_bytes` UTF-8 bytes with an ellipsis so
/// host validation caps (Toast <= 1024 B) are never exceeded.
pub use sbm_plugin_sdk::text::truncate_utf8_unicode_ellipsis as truncate_utf8;

pub fn build_spec(lang: Lang) -> UiSpec {
    let ufw_section = UiNode::column(
        10.0,
        vec![
            UiNode::row(
                8.0,
                vec![
                    UiNode::Cond {
                        key: "isActive".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![UiNode::Button {
                            id: "ufw_disable".into(),
                            label: pick_zh_tw(lang, "Disable", "禁用", "停用").into(),
                            icon: Some("stop".into()),
                            primary: false,
                            destructive: true,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("propose")
                                    .with_arg("op", "ufw_disable"),
                            ),
                        }],
                        otherwise: vec![UiNode::Button {
                            id: "ufw_enable".into(),
                            label: pick_zh_tw(lang, "Enable", "启用", "啟用").into(),
                            icon: Some("play_arrow".into()),
                            primary: true,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("propose")
                                    .with_arg("op", "ufw_enable"),
                            ),
                        }],
                    },
                    UiNode::Button {
                        id: "ufw_reload".into(),
                        label: pick_zh_tw(lang, "Reload", "重载", "重載").into(),
                        icon: Some("refresh".into()),
                        primary: false,
                        destructive: false,
                        disabled: false,
                        disabled_key: None,
                        action: Some(
                            UiActionSpec::remote("propose")
                                .with_arg("op", "ufw_reload"),
                        ),
                    },
                    UiNode::Button {
                        id: "ufw_settings_btn".into(),
                        label: pick_zh_tw(lang, "Policies", "策略", "原則").into(),
                        icon: Some("tune".into()),
                        primary: false,
                        destructive: false,
                        disabled: false,
                        disabled_key: None,
                        action: Some(UiActionSpec::open_sheet("ufw_settings")),
                    },
                    UiNode::Button {
                        id: "ufw_add_btn".into(),
                        label: pick_zh_tw(lang, "Add rule", "添加规则", "新增規則").into(),
                        icon: Some("add".into()),
                        primary: false,
                        destructive: false,
                        disabled: false,
                        disabled_key: None,
                        action: Some(UiActionSpec::open_sheet("ufw_add")),
                    },
                ],
            ),
            UiNode::SearchBar {
                id: "ufw_search".into(),
                bind: "query".into(),
                placeholder: Some(pick_zh_tw(lang, "Filter rules by port, address, app, comment...", "按端口、地址、应用或备注筛选规则...", "依連接埠、位址、應用程式或備註篩選規則...").into()),
            },
            UiNode::ChipGroup {
                id: "ufw_filter".into(),
                selected: vec!["all".into()],
                bind: Some("actionFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("allow", pick_zh_tw(lang, "Allow", "允许", "允許")),
                    UiOption::new("deny", pick_zh_tw(lang, "Deny", "拒绝", "拒絕")),
                    UiOption::new("reject", pick_zh_tw(lang, "Reject", "驳回", "駁回")),
                    UiOption::new("limit", pick_zh_tw(lang, "Limit", "限流", "限流")),
                ],
                action: None,
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "Rules", "规则", "規則").into(),
                count_key: Some("filteredUfwCount".into()),
            },
            UiNode::ItemList {
                id: "ufw_rules_list".into(),
                items_key: "filteredUfwRules".into(),
                item_key: "key".into(),
                title_field: "title".into(),
                subtitle_field: Some("subtitle".into()),
                subtitle_prefix: None,
                subtitle_monospace: false,
                badge_field: Some("actionBadge".into()),
                tag_field: Some("tag".into()),
                meta_field: Some("meta".into()),
                enabled_field: None,
                toggle_action: None,
                row_action: Some(
                    UiActionSpec::open_sheet("rule_detail")
                        .with_from_row("detailTitle", "title")
                        .with_from_row("detailBody", "detail"),
                ),
                menu_actions: vec![
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Details", "详情", "詳情").into(),
                        icon: Some("visibility".into()),
                        destructive: false,
                        action: UiActionSpec::open_sheet("rule_detail")
                            .with_from_row("detailTitle", "title")
                            .with_from_row("detailBody", "detail"),
                    },
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
                        icon: Some("delete".into()),
                        destructive: true,
                        action: UiActionSpec::remote("propose")
                            .with_arg("op", "ufw_delete")
                            .with_from_row("tuplesJson", "tuplesJson"),
                    },
                ],
                empty_text: Some(pick_zh_tw(lang, "No firewall rules", "暂无防火墙规则", "尚無防火牆規則").into()),
                empty_icon: Some("shield".into()),
            },
        ],
    );

    let fwd_section = UiNode::column(
        10.0,
        vec![
            UiNode::Cond {
                key: "fwdPanic".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Banner {
                    icon: Some("warning".into()),
                    label: pick_zh_tw(lang, "PANIC MODE", "紧急模式", "緊急模式").into(),
                    title: pick_zh_tw(lang, "All packets are currently dropped", "当前已丢弃所有数据包", "目前已捨棄所有封包").into(),
                    title_key: None,
                    trailing: Some(pick_zh_tw(lang, "Disable", "禁用", "停用").into()),
                    trailing_key: None,
                    monospace: false,
                    tone: Some(UiTone::Danger),
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_panic_off"),
                    ),
                }],
                otherwise: vec![],
            },
            UiNode::Cond {
                key: "fwdDrifted".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Banner {
                    icon: Some("info".into()),
                    label: pick_zh_tw(lang, "UNSAVED RUNTIME CHANGES", "运行时变更未保存", "執行期變更未儲存").into(),
                    title: pick_zh_tw(lang, "Runtime differs from permanent config", "运行时配置与永久配置不一致", "執行期設定與永久設定不一致").into(),
                    title_key: None,
                    trailing: Some(pick_zh_tw(lang, "Save", "保存", "儲存").into()),
                    trailing_key: None,
                    monospace: false,
                    tone: Some(UiTone::Warning),
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_save_runtime"),
                    ),
                }],
                otherwise: vec![],
            },
            UiNode::Banner {
                icon: Some("layers".into()),
                label: pick_zh_tw(lang, "ZONE", "区域", "區域").into(),
                title: String::new(),
                title_key: Some("fwdZoneBanner".into()),
                trailing: Some(pick_zh_tw(lang, "Switch", "切换", "切換").into()),
                trailing_key: None,
                monospace: false,
                tone: Some(UiTone::Primary),
                action: Some(UiActionSpec::open_sheet("fwd_zones")),
            },
            UiNode::row(
                8.0,
                vec![
                    UiNode::Cond {
                        key: "isActive".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![UiNode::Button {
                            id: "fwd_stop".into(),
                            label: pick_zh_tw(lang, "Stop", "停止", "停止").into(),
                            icon: Some("stop".into()),
                            primary: false,
                            destructive: true,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("propose")
                                    .with_arg("op", "fwd_stop"),
                            ),
                        }],
                        otherwise: vec![UiNode::Button {
                            id: "fwd_start".into(),
                            label: pick_zh_tw(lang, "Start", "启动", "啟動").into(),
                            icon: Some("play_arrow".into()),
                            primary: true,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("propose")
                                    .with_arg("op", "fwd_start"),
                            ),
                        }],
                    },
                    UiNode::Cond {
                        key: "isActive".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![UiNode::Button {
                            id: "fwd_reload".into(),
                            label: pick_zh_tw(lang, "Reload", "重载", "重載").into(),
                            icon: Some("refresh".into()),
                            primary: false,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(
                                UiActionSpec::remote("propose")
                                    .with_arg("op", "fwd_reload"),
                            ),
                        }],
                        otherwise: vec![],
                    },
                    UiNode::Button {
                        id: "fwd_zone_settings_btn".into(),
                        label: pick_zh_tw(lang, "Zone", "区域", "區域").into(),
                        icon: Some("tune".into()),
                        primary: false,
                        destructive: false,
                        disabled: false,
                        disabled_key: None,
                        action: Some(UiActionSpec::open_sheet("fwd_zone_settings")),
                    },
                    UiNode::Button {
                        id: "fwd_add_btn".into(),
                        label: pick_zh_tw(lang, "Add", "添加", "新增").into(),
                        icon: Some("add".into()),
                        primary: false,
                        destructive: false,
                        disabled: false,
                        disabled_key: None,
                        action: Some(UiActionSpec::open_sheet("fwd_add")),
                    },
                ],
            ),
            UiNode::SearchBar {
                id: "fwd_search".into(),
                bind: "query".into(),
                placeholder: Some(pick_zh_tw(lang, "Filter zone entries...", "筛选区域条目...", "篩選區域項目...").into()),
            },
            UiNode::ChipGroup {
                id: "fwd_category".into(),
                selected: vec!["all".into()],
                bind: Some("fwdCategory".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("service", pick_zh_tw(lang, "Services", "服务", "服務")),
                    UiOption::new("port", pick_zh_tw(lang, "Ports", "端口", "連接埠")),
                    UiOption::new("rich_rule", pick_zh_tw(lang, "Rich rules", "富规则", "進階規則")),
                    UiOption::new("source", pick_zh_tw(lang, "Sources", "来源", "來源")),
                    UiOption::new("interface", pick_zh_tw(lang, "Interfaces", "接口", "介面")),
                    UiOption::new("forward_port", pick_zh_tw(lang, "Forward", "转发", "轉發")),
                ],
                action: None,
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "Zone entries", "区域条目", "區域項目").into(),
                count_key: Some("filteredFwdCount".into()),
            },
            UiNode::ItemList {
                id: "fwd_entries_list".into(),
                items_key: "filteredFwdEntries".into(),
                item_key: "key".into(),
                title_field: "title".into(),
                subtitle_field: Some("subtitle".into()),
                subtitle_prefix: None,
                subtitle_monospace: false,
                badge_field: Some("kindBadge".into()),
                tag_field: Some("scopeTag".into()),
                meta_field: Some("meta".into()),
                enabled_field: None,
                toggle_action: None,
                row_action: Some(
                    UiActionSpec::open_sheet("rule_detail")
                        .with_from_row("detailTitle", "title")
                        .with_from_row("detailBody", "detail"),
                ),
                menu_actions: vec![
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Details", "详情", "詳情").into(),
                        icon: Some("visibility".into()),
                        destructive: false,
                        action: UiActionSpec::open_sheet("rule_detail")
                            .with_from_row("detailTitle", "title")
                            .with_from_row("detailBody", "detail"),
                    },
                    UiItemMenuAction {
                        label: pick_zh_tw(lang, "Remove", "移除", "移除").into(),
                        icon: Some("delete".into()),
                        destructive: true,
                        action: UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_remove")
                            .with_from_row("zone", "zone")
                            .with_from_row("itemKind", "category")
                            .with_from_row("value", "rawValue"),
                    },
                ],
                empty_text: Some(pick_zh_tw(lang, "No entries in this zone", "此区域暂无条目", "此區域尚無項目").into()),
                empty_icon: Some("shield".into()),
            },
        ],
    );

    let root = UiNode::column(
        10.0,
        vec![
            UiNode::row_between(
                8.0,
                vec![
                    UiNode::Badge {
                        text: String::new(),
                        text_key: Some("statusBadge".into()),
                        icon: Some("shield".into()),
                        tone: Some(UiTone::Neutral),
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
                key: "hasBoth".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Tabs {
                    id: "fw_kind_tabs".into(),
                    selected: "ufw".into(),
                    bind: Some("kind".into()),
                    options: vec![
                        UiOption::new("ufw", "ufw"),
                        UiOption::new("firewalld", "firewalld"),
                    ],
                    action: Some(UiActionSpec::remote("switch_kind").with_send_keys(["kind"])),
                }],
                otherwise: vec![],
            },
            UiNode::Cond {
                key: "noticeTitle".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Banner {
                    icon: Some("warning".into()),
                    label: pick_zh_tw(lang, "NOTICE", "提示", "提示").into(),
                    title: String::new(),
                    title_key: Some("noticeTitle".into()),
                    trailing: None,
                    trailing_key: Some("noticeDetail".into()),
                    monospace: false,
                    tone: Some(UiTone::Warning),
                    action: None,
                }],
                otherwise: vec![],
            },
            UiNode::Cond {
                key: "accessBadge".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::KvRow {
                    label: pick_zh_tw(lang, "Access", "权限", "權限").into(),
                    value: String::new(),
                    value_key: Some("accessBadge".into()),
                    monospace: true,
                }],
                otherwise: vec![],
            },
            UiNode::Cond {
                key: "needsRoot".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(lang, "Root required", "需要 root 权限", "需要 root 權限").into(),
                    subtitle: Some(pick_zh_tw(lang, "Root privileges are required to read firewall rules.", "读取防火墙规则需要 root 权限。", "讀取防火牆規則需要 root 權限。").into()),
                    subtitle_key: None,
                    icon: Some("lock".into()),
                    action_label: Some(pick_zh_tw(lang, "Unlock", "解锁", "解鎖").into()),
                    action: Some(
                        UiActionSpec::remote("load")
                            .with_send_keys(["requestedKind", "fwdZone"]),
                    ),
                }],
                otherwise: vec![UiNode::Cond {
                    key: "unsupportedText".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Empty {
                        title: pick_zh_tw(lang, "Unavailable", "不可用", "無法使用").into(),
                        subtitle: None,
                        subtitle_key: Some("unsupportedText".into()),
                        icon: Some("shield".into()),
                        action_label: None,
                        action: None,
                    }],
                    otherwise: vec![
                        UiNode::Cond {
                            key: "kind".into(),
                            equals: Some(json!("ufw")),
                            truthy: None,
                            then: vec![ufw_section],
                            otherwise: vec![],
                        },
                        UiNode::Cond {
                            key: "kind".into(),
                            equals: Some(json!("firewalld")),
                            truthy: None,
                            then: vec![fwd_section],
                            otherwise: vec![],
                        },
                    ],
                }],
            },
        ],
    );

    let ufw_add_sheet = UiSheetSpec {
        title: "Add ufw rule".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Tabs {
                    id: "ufw_add_action".into(),
                    selected: "allow".into(),
                    bind: Some("ufwAddAction".into()),
                    options: vec![
                        UiOption::new("allow", "Allow"),
                        UiOption::new("deny", "Deny"),
                        UiOption::new("reject", "Reject"),
                        UiOption::new("limit", "Limit"),
                    ],
                    action: None,
                },
                UiNode::Tabs {
                    id: "ufw_add_flow".into(),
                    selected: "incoming".into(),
                    bind: Some("ufwAddFlow".into()),
                    options: vec![
                        UiOption::new("incoming", "In"),
                        UiOption::new("outgoing", "Out"),
                        UiOption::new("routed", "Routed"),
                    ],
                    action: None,
                },
                UiNode::Select {
                    id: "ufw_add_proto".into(),
                    label: Some("Protocol".into()),
                    value: "tcp".into(),
                    bind: Some("ufwAddProto".into()),
                    options: vec![
                        UiOption::new("any", "Any"),
                        UiOption::new("tcp", "TCP"),
                        UiOption::new("udp", "UDP"),
                    ],
                    action: None,
                },
                UiNode::Input {
                    id: "ufw_add_port".into(),
                    label: Some("Destination port".into()),
                    placeholder: Some("e.g. 443, 80,443, 6000:6010".into()),
                    value: String::new(),
                    bind: Some("ufwAddPort".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "ufw_add_app".into(),
                    label: Some("App profile (optional, overrides port)".into()),
                    placeholder: Some("e.g. OpenSSH, Nginx Full".into()),
                    value: String::new(),
                    bind: Some("ufwAddApp".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "ufw_add_from".into(),
                    label: Some("From address / CIDR (optional)".into()),
                    placeholder: Some("Any (e.g. 10.0.0.0/24)".into()),
                    value: String::new(),
                    bind: Some("ufwAddFrom".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "ufw_add_to".into(),
                    label: Some("To address / CIDR (optional)".into()),
                    placeholder: Some("Any".into()),
                    value: String::new(),
                    bind: Some("ufwAddTo".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "ufw_add_iface_in".into(),
                    label: Some("Interface in (optional)".into()),
                    placeholder: Some("e.g. eth0, tailscale0".into()),
                    value: String::new(),
                    bind: Some("ufwAddIfaceIn".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "ufw_add_iface_out".into(),
                    label: Some("Interface out (optional)".into()),
                    placeholder: Some("e.g. eth0".into()),
                    value: String::new(),
                    bind: Some("ufwAddIfaceOut".into()),
                    obscure: false,
                },
                UiNode::Select {
                    id: "ufw_add_log".into(),
                    label: Some("Rule logging".into()),
                    value: "none".into(),
                    bind: Some("ufwAddLog".into()),
                    options: vec![
                        UiOption::new("none", "None"),
                        UiOption::new("log", "New connections (log)"),
                        UiOption::new("log-all", "All packets (log-all)"),
                    ],
                    action: None,
                },
                UiNode::Input {
                    id: "ufw_add_comment".into(),
                    label: Some("Comment (optional)".into()),
                    placeholder: Some("Label for this rule".into()),
                    value: String::new(),
                    bind: Some("ufwAddComment".into()),
                    obscure: false,
                },
                UiNode::Switch {
                    id: "ufw_add_prepend".into(),
                    label: "Insert at top (prepend)".into(),
                    subtitle: Some("Evaluated before existing rules".into()),
                    value: false,
                    bind: Some("ufwAddPrepend".into()),
                    action: None,
                },
            ],
        ),
        submit_label: Some("Add rule".into()),
        submit_action: Some(
            UiActionSpec::remote("propose")
                .with_arg("op", "ufw_add")
                .with_arg("fromSheet", true)
                .with_send_keys([
                    "ufwAddAction",
                    "ufwAddFlow",
                    "ufwAddProto",
                    "ufwAddPort",
                    "ufwAddApp",
                    "ufwAddFrom",
                    "ufwAddTo",
                    "ufwAddIfaceIn",
                    "ufwAddIfaceOut",
                    "ufwAddLog",
                    "ufwAddComment",
                    "ufwAddPrepend",
                ]),
        ),
        destructive: false,
    };

    let ufw_settings_sheet = UiSheetSpec {
        title: "ufw policies & logging".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Select {
                    id: "ufw_pol_in".into(),
                    label: Some("Incoming policy".into()),
                    value: "deny".into(),
                    bind: Some("ufwIncoming".into()),
                    options: vec![
                        UiOption::new("allow", "Allow"),
                        UiOption::new("deny", "Deny"),
                        UiOption::new("reject", "Reject"),
                    ],
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "ufw_policy")
                            .with_arg("chain", "incoming")
                            .with_arg("fromSheet", true)
                            .with_send_keys(["ufwIncoming"]),
                    ),
                },
                UiNode::Select {
                    id: "ufw_pol_out".into(),
                    label: Some("Outgoing policy".into()),
                    value: "allow".into(),
                    bind: Some("ufwOutgoing".into()),
                    options: vec![
                        UiOption::new("allow", "Allow"),
                        UiOption::new("deny", "Deny"),
                        UiOption::new("reject", "Reject"),
                    ],
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "ufw_policy")
                            .with_arg("chain", "outgoing")
                            .with_arg("fromSheet", true)
                            .with_send_keys(["ufwOutgoing"]),
                    ),
                },
                UiNode::Select {
                    id: "ufw_pol_routed".into(),
                    label: Some("Routed policy".into()),
                    value: "deny".into(),
                    bind: Some("ufwRouted".into()),
                    options: vec![
                        UiOption::new("allow", "Allow"),
                        UiOption::new("deny", "Deny"),
                        UiOption::new("reject", "Reject"),
                    ],
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "ufw_policy")
                            .with_arg("chain", "routed")
                            .with_arg("fromSheet", true)
                            .with_send_keys(["ufwRouted"]),
                    ),
                },
                UiNode::Select {
                    id: "ufw_logging".into(),
                    label: Some("Logging level".into()),
                    value: "low".into(),
                    bind: Some("ufwLogging".into()),
                    options: vec![
                        UiOption::new("off", "Off"),
                        UiOption::new("low", "Low"),
                        UiOption::new("medium", "Medium"),
                        UiOption::new("high", "High"),
                        UiOption::new("full", "Full"),
                    ],
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "ufw_logging")
                            .with_arg("keepSheet", true)
                            .with_send_keys(["ufwLogging"]),
                    ),
                },
            ],
        ),
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    let fwd_zones_sheet = UiSheetSpec {
        title: "Select zone".into(),
        body: UiNode::ItemList {
            id: "fwd_zones_list".into(),
            items_key: "fwdZones".into(),
            item_key: "name".into(),
            title_field: "name".into(),
            subtitle_field: Some("subtitle".into()),
            subtitle_prefix: None,
            subtitle_monospace: false,
            badge_field: Some("badge".into()),
            tag_field: Some("tag".into()),
            meta_field: Some("meta".into()),
            enabled_field: None,
            toggle_action: None,
            row_action: Some(
                UiActionSpec::remote("select_zone")
                    .with_from_row("zone", "name")
                    .with_from_row("banner", "banner")
                    .with_from_row("targetKey", "targetKey")
                    .with_from_row("masquerade", "masquerade")
                    .with_from_row("needsReload", "needsReload"),
            ),
            menu_actions: vec![],
            empty_text: Some("No zones".into()),
            empty_icon: Some("layers".into()),
        },
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    let fwd_zone_settings_sheet = UiSheetSpec {
        title: "Zone settings".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::KvRow {
                    label: "Zone".into(),
                    value: String::new(),
                    value_key: Some("fwdZone".into()),
                    monospace: true,
                },
                UiNode::KvRow {
                    label: "Default zone".into(),
                    value: String::new(),
                    value_key: Some("fwdDefaultZone".into()),
                    monospace: true,
                },
                UiNode::Button {
                    id: "fwd_set_default".into(),
                    label: "Set as default zone".into(),
                    icon: Some("check_circle".into()),
                    primary: false,
                    destructive: false,
                    disabled: false,
                    disabled_key: None,
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_default_zone")
                            .with_arg("fromSheet", true)
                            .with_send_keys(["fwdZone"]),
                    ),
                },
                UiNode::Select {
                    id: "fwd_target_select".into(),
                    label: Some("Zone target".into()),
                    value: "default_target".into(),
                    bind: Some("fwdZoneTarget".into()),
                    options: vec![
                        UiOption::new("default_target", "default (reject)"),
                        UiOption::new("accept", "ACCEPT"),
                        UiOption::new("drop", "DROP"),
                        UiOption::new("reject", "%%REJECT%%"),
                    ],
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_target")
                            .with_arg("fromSheet", true)
                            .with_send_keys(["fwdZone", "fwdZoneTarget"]),
                    ),
                },
                UiNode::Switch {
                    id: "fwd_masquerade_switch".into(),
                    label: "Masquerade (NAT)".into(),
                    subtitle: None,
                    value: false,
                    bind: Some("fwdZoneMasquerade".into()),
                    action: Some(
                        UiActionSpec::remote("propose")
                            .with_arg("op", "fwd_masquerade")
                            .with_arg("keepSheet", true)
                            .with_send_keys(["fwdZone", "fwdZoneMasquerade"]),
                    ),
                },
            ],
        ),
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    let fwd_add_sheet = UiSheetSpec {
        title: "Add zone entry".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::KvRow {
                    label: "Zone".into(),
                    value: String::new(),
                    value_key: Some("fwdZone".into()),
                    monospace: true,
                },
                UiNode::Select {
                    id: "fwd_add_kind".into(),
                    label: Some("Entry type".into()),
                    value: "port".into(),
                    bind: Some("fwdAddKind".into()),
                    options: vec![
                        UiOption::new("port", "Port (e.g. 8080/tcp)"),
                        UiOption::new("service", "Service (e.g. http, ssh)"),
                        UiOption::new("source", "Source (CIDR, MAC, ipset:)"),
                        UiOption::new("interface", "Interface (e.g. eth0)"),
                        UiOption::new("rich_rule", "Rich rule"),
                        UiOption::new("forward_port", "Forward port"),
                    ],
                    action: None,
                },
                UiNode::Input {
                    id: "fwd_add_value".into(),
                    label: Some("Value".into()),
                    placeholder: Some("e.g. 8080/tcp, http, 10.0.0.0/24, eth0".into()),
                    value: String::new(),
                    bind: Some("fwdAddValue".into()),
                    obscure: false,
                },
                UiNode::Cond {
                    key: "fwdServicesHint".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("fwdServicesHint".into()),
                        style: Some("caption".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![],
                },
            ],
        ),
        submit_label: Some("Add".into()),
        submit_action: Some(
            UiActionSpec::remote("propose")
                .with_arg("op", "fwd_add")
                .with_arg("fromSheet", true)
                .with_send_keys(["fwdZone", "fwdAddKind", "fwdAddValue"]),
        ),
        destructive: false,
    };

    let confirm_plan_sheet = UiSheetSpec {
        title: "Confirm firewall change".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("planTitle".into()),
                    style: Some("title".into()),
                    monospace: false,
                    tone: None,
                },
                UiNode::Cond {
                    key: "planWarningTitle".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![
                        UiNode::Banner {
                            icon: Some("warning".into()),
                            label: "LOCKOUT RISK".into(),
                            title: String::new(),
                            title_key: Some("planWarningTitle".into()),
                            trailing: None,
                            trailing_key: None,
                            monospace: false,
                            tone: Some(UiTone::Danger),
                            action: None,
                        },
                        UiNode::Text {
                            text: String::new(),
                            text_key: Some("planWarningDetail".into()),
                            style: Some("caption".into()),
                            monospace: true,
                            tone: Some(UiTone::Danger),
                        },
                    ],
                    otherwise: vec![],
                },
                UiNode::Cond {
                    key: "planNote".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("info".into()),
                        label: "NOTE".into(),
                        title: String::new(),
                        title_key: Some("planNote".into()),
                        trailing: None,
                        trailing_key: None,
                        monospace: false,
                        tone: Some(UiTone::Warning),
                        action: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Cond {
                    key: "planHasKeepOpen".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Switch {
                        id: "plan_keep_open".into(),
                        label: "Add keep-open rule(s) first".into(),
                        subtitle: Some("Prevents locking out your current SSH access".into()),
                        value: true,
                        bind: Some("planKeepOpen".into()),
                        action: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::SectionHeader {
                    label: "Commands".into(),
                    count_key: None,
                },
                UiNode::Cond {
                    key: "planKeepOpen".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("planCommandsWithKeepOpen".into()),
                        style: Some("body".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("planCommandsWithoutKeepOpen".into()),
                        style: Some("body".into()),
                        monospace: true,
                        tone: None,
                    }],
                },
            ],
        ),
        submit_label: Some("Apply".into()),
        submit_action: Some(
            UiActionSpec::remote("apply_plan").with_send_keys([
                "planChangeJson",
                "planFingerprint",
                "planKeepOpen",
                "fwdZone",
            ]),
        ),
        destructive: true,
    };

    let rule_detail_sheet = UiSheetSpec {
        title: "Details".into(),
        body: UiNode::column(
            8.0,
            vec![
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("detailTitle".into()),
                    style: Some("title".into()),
                    monospace: true,
                    tone: None,
                },
                UiNode::Text {
                    text: String::new(),
                    text_key: Some("detailBody".into()),
                    style: Some("body".into()),
                    monospace: true,
                    tone: None,
                },
            ],
        ),
        submit_label: None,
        submit_action: None,
        destructive: false,
    };

    UiSpec::new(root)
        .state("kind", "")
        .state("requestedKind", "")
        .state("hasBoth", false)
        .state("statusBadge", "Loading...")
        .state("summaryText", "")
        .state("accessBadge", "")
        .state("noticeTitle", "")
        .state("noticeDetail", "")
        .state("unsupportedText", "")
        .state("needsRoot", false)
        .state("isActive", false)
        .state("query", "")
        .state("actionFilter", "all")
        .state("ufwIncoming", "deny")
        .state("ufwOutgoing", "allow")
        .state("ufwRouted", "deny")
        .state("ufwLogging", "low")
        .state("ufwRules", json!([]))
        .state("ufwAddAction", "allow")
        .state("ufwAddFlow", "incoming")
        .state("ufwAddProto", "tcp")
        .state("ufwAddPort", "")
        .state("ufwAddApp", "")
        .state("ufwAddFrom", "")
        .state("ufwAddTo", "")
        .state("ufwAddIfaceIn", "")
        .state("ufwAddIfaceOut", "")
        .state("ufwAddLog", "none")
        .state("ufwAddComment", "")
        .state("ufwAddPrepend", false)
        .state("fwdPanic", false)
        .state("fwdDrifted", false)
        .state("fwdDefaultZone", "")
        .state("fwdZone", "")
        .state("fwdZoneBanner", "")
        .state("fwdZoneTarget", "default_target")
        .state("fwdZoneMasquerade", false)
        .state("fwdZones", json!([]))
        .state("fwdCategory", "all")
        .state("fwdEntries", json!([]))
        .state("fwdAddKind", "port")
        .state("fwdAddValue", "")
        .state("fwdServicesHint", "")
        .state("planTitle", "")
        .state("planWarningTitle", "")
        .state("planWarningDetail", "")
        .state("planNote", "")
        .state("planHasKeepOpen", false)
        .state("planKeepOpen", false)
        .state("planCommandsWithKeepOpen", "")
        .state("planCommandsWithoutKeepOpen", "")
        .state("planChangeJson", "")
        .state("planFingerprint", "")
        .state("detailTitle", "")
        .state("detailBody", "")
        .derived(UiDerived {
            id: "filteredUfwRules".into(),
            source: "ufwRules".into(),
            ops: vec![
                UiDerivedOp::FilterEq {
                    field: "action".into(),
                    value: None,
                    value_key: Some("actionFilter".into()),
                    ignore_values: vec!["all".into()],
                },
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec![
                        "title".into(),
                        "subtitle".into(),
                        "actionBadge".into(),
                        "tag".into(),
                        "meta".into(),
                    ],
                },
            ],
        })
        .derived(UiDerived {
            id: "filteredUfwCount".into(),
            source: "filteredUfwRules".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "filteredFwdEntries".into(),
            source: "fwdEntries".into(),
            ops: vec![
                UiDerivedOp::FilterEq {
                    field: "zone".into(),
                    value: None,
                    value_key: Some("fwdZone".into()),
                    ignore_values: vec![],
                },
                UiDerivedOp::FilterEq {
                    field: "category".into(),
                    value: None,
                    value_key: Some("fwdCategory".into()),
                    ignore_values: vec!["all".into()],
                },
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec![
                        "title".into(),
                        "subtitle".into(),
                        "kindBadge".into(),
                        "scopeTag".into(),
                    ],
                },
            ],
        })
        .derived(UiDerived {
            id: "filteredFwdCount".into(),
            source: "filteredFwdEntries".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .sheet("ufw_add", ufw_add_sheet)
        .sheet("ufw_settings", ufw_settings_sheet)
        .sheet("fwd_zones", fwd_zones_sheet)
        .sheet("fwd_zone_settings", fwd_zone_settings_sheet)
        .sheet("fwd_add", fwd_add_sheet)
        .sheet("confirm_plan", confirm_plan_sheet)
        .sheet("rule_detail", rule_detail_sheet)
        .header_action(UiHeaderAction {
            id: "fw_header_add".into(),
            label: pick_zh_tw(lang, "Add", "添加", "新增").into(),
            icon: "add".into(),
            action: UiActionSpec::remote("open_add").with_send_keys(["kind", "needsRoot"]),
        })
        .init_action("load")
        .refresh_action("load")
}

fn format_ufw_rule_title(r: &UfwRule) -> String {
    let target = if let Some(app) = &r.to.app {
        app.clone()
    } else if let Some(port) = &r.to.port {
        match &r.protocol {
            Some(p) => format!("{port}/{p}"),
            None => port.clone(),
        }
    } else if let Some(proto) = &r.protocol {
        proto.clone()
    } else {
        "Any".into()
    };
    let flow = if r.routed {
        "ROUTE"
    } else {
        match r.direction {
            UfwDirection::Incoming => "IN",
            UfwDirection::Outgoing => "OUT",
        }
    };
    format!("{target} · {flow}")
}

fn format_ufw_rule_subtitle(r: &UfwRule) -> String {
    let mut parts = Vec::new();
    let from = match (&r.from.address, &r.from.port) {
        (Some(a), Some(p)) => format!("from {a}:{p}"),
        (Some(a), None) => format!("from {a}"),
        (None, Some(p)) => format!("from :{p}"),
        (None, None) => "from any".into(),
    };
    parts.push(from);
    if let Some(to) = &r.to.address {
        parts.push(format!("to {to}"));
    }
    if let Some(iface) = &r.interface_in {
        parts.push(format!("in on {iface}"));
    }
    if let Some(iface) = &r.interface_out {
        parts.push(format!("out on {iface}"));
    }
    if let Some(log) = r.log {
        parts.push(log.token().into());
    }
    if let Some(comment) = &r.comment {
        parts.push(format!("# {comment}"));
    }
    parts.join(" · ")
}

fn format_ufw_rule_detail(r: &UfwRule) -> String {
    let mut lines = vec![
        format!("Action: {}", r.action.name()),
        format!(
            "Direction: {}",
            if r.routed { "routed" } else { r.direction.token() }
        ),
        format!("IP version: {}", r.ip_version.badge()),
    ];
    if let Some(p) = &r.protocol {
        lines.push(format!("Protocol: {p}"));
    }
    if let Some(a) = &r.to.app {
        lines.push(format!("App profile: {a}"));
    }
    if let Some(p) = &r.to.port {
        lines.push(format!("To port: {p}"));
    }
    if let Some(a) = &r.to.address {
        lines.push(format!("To address: {a}"));
    }
    if let Some(a) = &r.from.address {
        lines.push(format!("From address: {a}"));
    }
    if let Some(p) = &r.from.port {
        lines.push(format!("From port: {p}"));
    }
    if let Some(i) = &r.interface_in {
        lines.push(format!("Interface in: {i}"));
    }
    if let Some(i) = &r.interface_out {
        lines.push(format!("Interface out: {i}"));
    }
    if let Some(c) = &r.comment {
        lines.push(format!("Comment: {c}"));
    }
    if !r.tuples.is_empty() {
        lines.push(String::new());
        lines.push("Tuples:".into());
        for t in &r.tuples {
            lines.push(t.clone());
        }
    }
    lines.join("\n")
}

fn format_access_summary(accesses: &[FirewallAccess], reaches: &[FirewallReach]) -> String {
    accesses
        .iter()
        .zip(reaches.iter())
        .map(|(a, r)| format!("{} · {}", a.label(), r.label()))
        .collect::<Vec<_>>()
        .join(" | ")
}

pub fn build_ufw_patch(
    probe: &FirewallProbeResult,
    snap: &UfwSnapshot,
    accesses: &[FirewallAccess],
) -> UiActionResult {
    let active = snap.active == Some(true);
    let ver = snap
        .version
        .as_deref()
        .filter(|v| !v.is_empty())
        .map(|v| format!("ufw {v}"))
        .unwrap_or_else(|| "ufw".into());
    let state_word = match snap.active {
        Some(true) => "Active",
        Some(false) => "Inactive",
        None => "Unknown",
    };
    let status_badge = format!("{ver} · {state_word}");
    let incoming = snap
        .policies
        .get(&UfwChain::Incoming)
        .copied()
        .unwrap_or(UfwPolicy::Deny);
    let outgoing = snap
        .policies
        .get(&UfwChain::Outgoing)
        .copied()
        .unwrap_or(UfwPolicy::Allow);
    let routed = snap
        .policies
        .get(&UfwChain::Routed)
        .copied()
        .unwrap_or(UfwPolicy::Deny);
    let logging = snap.log_level.unwrap_or(UfwLogLevel::Low);

    let summary = format!(
        "{} rules · in {} / out {}",
        snap.rules.len(),
        incoming.name(),
        outgoing.name()
    );

    let reaches: Vec<FirewallReach> = accesses
        .iter()
        .map(|a| snap.reach(a, None, None, None))
        .collect();
    let access_badge = format_access_summary(accesses, &reaches);

    let (notice_title, notice_detail) = if probe.both_active() {
        (
            "Both ufw and firewalld are active".to_string(),
            "Two firewalls active at once can conflict.".to_string(),
        )
    } else if snap.active.is_none() {
        (
            snap.status_line
                .clone()
                .unwrap_or_else(|| "Unable to determine ufw status".into()),
            String::new(),
        )
    } else {
        (String::new(), String::new())
    };

    let rows: Vec<Value> = snap
        .rules
        .iter()
        .take(MAX_ITEMS_IN_UI)
        .enumerate()
        .map(|(idx, r)| {
            let tuples_json = serde_json::to_string(&r.tuples).unwrap_or_else(|_| "[]".into());
            json!({
                "key": format!("ufw:{idx}:{}", r.tuples.first().map(String::as_str).unwrap_or("")),
                "action": r.action.name(),
                "actionBadge": r.action.name().to_ascii_uppercase(),
                "title": format_ufw_rule_title(r),
                "subtitle": format_ufw_rule_subtitle(r),
                "tag": r.ip_version.badge(),
                "meta": r.comment.clone().unwrap_or_default(),
                "detail": format_ufw_rule_detail(r),
                "tuplesJson": tuples_json,
            })
        })
        .collect();

    UiActionResult::new()
        .set("kind", "ufw")
        .set("hasBoth", probe.has_both())
        .set("statusBadge", status_badge)
        .set("summaryText", summary)
        .set("accessBadge", access_badge)
        .set("noticeTitle", notice_title)
        .set("noticeDetail", notice_detail)
        .set("unsupportedText", "")
        .set("needsRoot", false)
        .set("isActive", active)
        .set("ufwIncoming", incoming.name())
        .set("ufwOutgoing", outgoing.name())
        .set("ufwRouted", routed.name())
        .set("ufwLogging", logging.name())
        .set("ufwRules", Value::Array(rows))
}

fn zone_entries_for(
    zone_name: &str,
    rt: Option<&FirewalldZone>,
    perm: Option<&FirewalldZone>,
    services: &std::collections::HashMap<String, Vec<firewalld::FirewalldPort>>,
) -> Vec<Value> {
    let mut out = Vec::new();

    let scope_tag = |in_rt: bool, in_perm: bool| -> &'static str {
        match (in_rt, in_perm) {
            (true, true) => "",
            (true, false) => "runtime only",
            (false, true) => "permanent only",
            (false, false) => "",
        }
    };

    let collect_union = |get: &dyn Fn(&FirewalldZone) -> Vec<String>| -> Vec<(String, bool, bool)> {
        let rt_list = rt.map(get).unwrap_or_default();
        let perm_list = perm.map(get).unwrap_or_default();
        let mut seen = Vec::new();
        for v in rt_list.iter().chain(perm_list.iter()) {
            if !seen.contains(v) {
                seen.push(v.clone());
            }
        }
        seen.into_iter()
            .map(|v| {
                let r = rt_list.contains(&v);
                let p = perm_list.contains(&v);
                (v, r, p)
            })
            .collect()
    };

    let mut push = |category: &str, badge: &str, title: String, subtitle: String, raw: String, in_rt: bool, in_perm: bool| {
        let tag = if rt.is_some() { scope_tag(in_rt, in_perm) } else { "" };
        let detail = format!("Zone: {zone_name}\nType: {badge}\nValue: {raw}\nRuntime: {in_rt}\nPermanent: {in_perm}");
        out.push(json!({
            "key": format!("{zone_name}:{category}:{raw}"),
            "zone": zone_name,
            "category": category,
            "kindBadge": badge,
            "title": title,
            "subtitle": subtitle,
            "scopeTag": tag,
            "meta": "",
            "rawValue": raw,
            "detail": detail,
        }));
    };

    for (svc, in_rt, in_perm) in collect_union(&|z| z.services.clone()) {
        let ports_str = services
            .get(&svc)
            .map(|ps| {
                ps.iter()
                    .map(|p| p.to_string())
                    .collect::<Vec<_>>()
                    .join(", ")
            })
            .unwrap_or_default();
        push("service", "SERVICE", svc.clone(), ports_str, svc, in_rt, in_perm);
    }

    for (port, in_rt, in_perm) in collect_union(&|z| z.ports.iter().map(|p| p.to_string()).collect())
    {
        push("port", "PORT", port.clone(), "Allowed port".into(), port, in_rt, in_perm);
    }

    for (rule, in_rt, in_perm) in
        collect_union(&|z| z.rich_rules.iter().map(|r| r.raw.clone()).collect())
    {
        push("rich_rule", "RICH", rule.clone(), "Rich rule".into(), rule, in_rt, in_perm);
    }

    for (src, in_rt, in_perm) in collect_union(&|z| z.sources.clone()) {
        push("source", "SOURCE", src.clone(), "Source binding".into(), src, in_rt, in_perm);
    }

    for (iface, in_rt, in_perm) in collect_union(&|z| z.interfaces.clone()) {
        push("interface", "IFACE", iface.clone(), "Bound interface".into(), iface, in_rt, in_perm);
    }

    for (fp, in_rt, in_perm) in collect_union(&|z| z.forward_ports.clone()) {
        push("forward_port", "FORWARD", fp.clone(), "Port forwarding".into(), fp, in_rt, in_perm);
    }

    out
}

pub fn build_firewalld_patch(
    probe: &FirewallProbeResult,
    snap: &FirewalldSnapshot,
    accesses: &[FirewallAccess],
    preferred_zone: Option<&str>,
) -> UiActionResult {
    let ver = snap
        .version
        .as_deref()
        .filter(|v| !v.is_empty())
        .map(|v| format!("firewalld {v}"))
        .unwrap_or_else(|| "firewalld".into());
    let state_word = if snap.running { "Running" } else { "Stopped" };
    let status_badge = format!("{ver} · {state_word}");
    let zones = snap.zones();
    let active_count = zones.iter().filter(|z| z.active).count();
    let summary = format!("{} zones · {} active", zones.len(), active_count);

    let reaches: Vec<FirewallReach> = accesses
        .iter()
        .map(|a| snap.reach(a, None, None, None, None))
        .collect();
    let access_badge = format_access_summary(accesses, &reaches);

    let access_zones: Vec<String> = accesses
        .iter()
        .filter_map(|a| match &snap.zones_for(a, None, None)[..] {
            [one] => Some(one.name.clone()),
            _ => None,
        })
        .collect();

    let selected_zone_name = preferred_zone
        .filter(|z| !z.is_empty() && snap.zone(z, false).is_some())
        .map(str::to_owned)
        .or_else(|| access_zones.first().cloned())
        .or_else(|| snap.default_zone.clone())
        .or_else(|| zones.first().map(|z| z.name.clone()))
        .unwrap_or_default();

    let selected_zone = snap.zone(&selected_zone_name, false);
    let zone_target = selected_zone
        .map(|z| z.target.key())
        .unwrap_or("default_target");
    let zone_masq = selected_zone.is_some_and(|z| z.masquerade);
    let zone_banner_for = |z: &FirewalldZone| -> String {
        let mut tags = Vec::new();
        if snap.default_zone.as_deref() == Some(z.name.as_str()) {
            tags.push("default");
        }
        if z.active {
            tags.push("active");
        }
        if access_zones.contains(&z.name) {
            tags.push("this connection");
        }
        if tags.is_empty() {
            format!("{} · target {}", z.name, z.target.token())
        } else {
            format!("{} ({}) · target {}", z.name, tags.join(", "), z.target.token())
        }
    };

    let zone_banner = selected_zone
        .map(zone_banner_for)
        .unwrap_or_else(|| selected_zone_name.clone());

    // Put selected zone first so its entries are never crowded out by other zones.
    let mut all_zone_names: Vec<String> = Vec::new();
    if !selected_zone_name.is_empty() {
        all_zone_names.push(selected_zone_name.clone());
    }
    for z in zones {
        if !all_zone_names.contains(&z.name) {
            all_zone_names.push(z.name.clone());
        }
    }
    for pz in &snap.permanent {
        if !all_zone_names.contains(&pz.name) {
            all_zone_names.push(pz.name.clone());
        }
    }
    let mut entries = Vec::new();
    let mut loaded_zones = std::collections::HashSet::new();
    let mut selected_truncated = false;
    for zname in &all_zone_names {
        let rt = snap
            .runtime
            .as_deref()
            .and_then(|zs| zs.iter().find(|z| z.name == *zname));
        let perm = snap.permanent.iter().find(|z| z.name == *zname);
        let z_entries = zone_entries_for(zname, rt, perm, &snap.services);
        if *zname == selected_zone_name {
            if z_entries.len() > MAX_ITEMS_IN_UI {
                selected_truncated = true;
            }
            entries.extend(z_entries.into_iter().take(MAX_ITEMS_IN_UI));
            loaded_zones.insert(zname.clone());
        } else if entries.len() + z_entries.len() <= MAX_ITEMS_IN_UI {
            entries.extend(z_entries);
            loaded_zones.insert(zname.clone());
        }
    }

    let zone_rows: Vec<Value> = zones
        .iter()
        .map(|z| {
            let is_default = snap.default_zone.as_deref() == Some(z.name.as_str());
            let is_conn = access_zones.contains(&z.name);
            let badge = if is_default {
                "DEFAULT"
            } else if z.active {
                "ACTIVE"
            } else {
                ""
            };
            let tag = if is_conn { "this connection" } else { "" };
            let subtitle = format!(
                "target {} · {} services · {} ports · {} rules",
                z.target.token(),
                z.services.len(),
                z.ports.len(),
                z.rich_rules.len()
            );
            let meta = if z.interfaces.is_empty() {
                String::new()
            } else {
                z.interfaces.join(", ")
            };
            json!({
                "name": z.name,
                "subtitle": subtitle,
                "badge": badge,
                "tag": tag,
                "meta": meta,
                "banner": zone_banner_for(z),
                "targetKey": z.target.key(),
                "masquerade": z.masquerade,
                "needsReload": !loaded_zones.contains(&z.name),
            })
        })
        .collect();

    let services_hint = if snap.service_names.is_empty() {
        String::new()
    } else {
        let sample: Vec<&str> = snap
            .service_names
            .iter()
            .take(12)
            .map(String::as_str)
            .collect();
        format!(
            "Known services ({}): {}{}",
            snap.service_names.len(),
            sample.join(", "),
            if snap.service_names.len() > 12 { ", …" } else { "" }
        )
    };

    let (notice_title, notice_detail) = if probe.both_active() {
        (
            "Both ufw and firewalld are active".to_string(),
            "Two firewalls active at once can conflict.".to_string(),
        )
    } else if accesses.iter().any(|a| snap.shut_by_reload(a)) {
        (
            "Reload would block current access".to_string(),
            "Save runtime to permanent before reloading.".to_string(),
        )
    } else if selected_truncated {
        (
            format!("Showing first {MAX_ITEMS_IN_UI} entries in {selected_zone_name}"),
            String::new(),
        )
    } else {
        (String::new(), String::new())
    };

    UiActionResult::new()
        .set("kind", "firewalld")
        .set("hasBoth", probe.has_both())
        .set("statusBadge", status_badge)
        .set("summaryText", summary)
        .set("accessBadge", access_badge)
        .set("noticeTitle", notice_title)
        .set("noticeDetail", notice_detail)
        .set("unsupportedText", "")
        .set("needsRoot", false)
        .set("isActive", snap.running)
        .set("fwdPanic", snap.panic)
        .set("fwdDrifted", snap.drifted())
        .set("fwdDefaultZone", snap.default_zone.clone().unwrap_or_default())
        .set("fwdZone", selected_zone_name)
        .set("fwdZoneBanner", zone_banner)
        .set("fwdZoneTarget", zone_target)
        .set("fwdZoneMasquerade", zone_masq)
        .set("fwdZones", Value::Array(zone_rows))
        .set("fwdEntries", Value::Array(entries))
        .set("fwdServicesHint", services_hint)
}

pub fn build_plan_sheet_patch(
    change: &FirewallChange,
    plan: &Plan,
    close_existing: bool,
    open_sheet: bool,
) -> UiActionResult {
    let warnings: Vec<String> = plan
        .warnings()
        .map(|e| {
            let timing = if e.later { " (after reload)" } else { "" };
            format!(
                "{}: {} -> {}{timing}",
                e.access.label(),
                e.before.label(),
                e.after.label()
            )
        })
        .collect();
    let (warn_title, warn_detail) = if warnings.is_empty() {
        (String::new(), String::new())
    } else if plan.countdown {
        (
            "This change will block an active connection".to_string(),
            warnings.join("\n"),
        )
    } else {
        (
            "This change may restrict an active connection".to_string(),
            warnings.join("\n"),
        )
    };
    let note = if plan.notes.contains(&PlanNote::ReloadLoses) {
        "Reload will discard unsaved runtime-only changes.".to_string()
    } else {
        String::new()
    };
    let has_keep_open = !plan.keep_open.is_empty();
    let cmds_with_keep = plan.script_commands(true).join("\n");
    let cmds_without_keep = plan.script_commands(false).join("\n");
    let change_json = serde_json::to_string(change).unwrap_or_default();

    let mut res = UiActionResult::new()
        .set("planTitle", change.summary_title())
        .set("planWarningTitle", warn_title)
        .set("planWarningDetail", warn_detail)
        .set("planNote", note)
        .set("planHasKeepOpen", has_keep_open)
        .set("planKeepOpen", plan.keep_open_default)
        .set("planCommandsWithKeepOpen", cmds_with_keep)
        .set("planCommandsWithoutKeepOpen", cmds_without_keep)
        .set("planChangeJson", change_json)
        .set("planFingerprint", plan.fingerprint());
    if close_existing {
        res = res.close_sheet();
    }
    if open_sheet {
        res = res.effect(UiEffect::OpenSheet {
            sheet: "confirm_plan".into(),
        });
    }
    res
}

pub fn parse_propose_change(payload: &Value) -> Result<FirewallChange, String> {
    let op = payload
        .get("op")
        .and_then(Value::as_str)
        .ok_or_else(|| "missing op".to_string())?;
    let str_field = |k: &str| payload.get(k).and_then(Value::as_str).unwrap_or("").trim().to_string();

    match op {
        "ufw_enable" => Ok(FirewallChange::Ufw(UfwChange::Enable)),
        "ufw_disable" => Ok(FirewallChange::Ufw(UfwChange::Disable)),
        "ufw_reload" => Ok(FirewallChange::Ufw(UfwChange::Reload)),
        "ufw_policy" => {
            let chain_s = str_field("chain");
            let chain = UfwChain::from_name(&chain_s)
                .ok_or_else(|| format!("invalid chain: {chain_s}"))?;
            let pol_key = match chain {
                UfwChain::Incoming => "ufwIncoming",
                UfwChain::Outgoing => "ufwOutgoing",
                UfwChain::Routed => "ufwRouted",
            };
            let pol_s = str_field(pol_key);
            let policy = UfwPolicy::from_name(&pol_s)
                .ok_or_else(|| format!("invalid policy: {pol_s}"))?;
            Ok(FirewallChange::Ufw(UfwChange::Policy { chain, policy }))
        }
        "ufw_logging" => {
            let lvl_s = str_field("ufwLogging");
            let level = UfwLogLevel::from_name(&lvl_s)
                .ok_or_else(|| format!("invalid log level: {lvl_s}"))?;
            Ok(FirewallChange::Ufw(UfwChange::Logging { level }))
        }
        "ufw_delete" => {
            let tuples_json = str_field("tuplesJson");
            let tuples: Vec<String> = serde_json::from_str(&tuples_json)
                .map_err(|_| "invalid rule tuple payload".to_string())?;
            if tuples.is_empty() {
                return Err("missing rule tuples".into());
            }
            Ok(FirewallChange::Ufw(UfwChange::DeleteRule { tuples }))
        }
        "ufw_add" => {
            let action = UfwAction::from_name(&str_field("ufwAddAction")).unwrap_or(UfwAction::Allow);
            let flow = str_field("ufwAddFlow");
            let (routed, direction) = match flow.as_str() {
                "outgoing" => (false, UfwDirection::Outgoing),
                "routed" => (true, UfwDirection::Incoming),
                _ => (false, UfwDirection::Incoming),
            };
            let proto_s = str_field("ufwAddProto");
            let protocol = if proto_s.is_empty() || proto_s == "any" {
                None
            } else {
                Some(proto_s)
            };
            let app_s = str_field("ufwAddApp");
            let app = if app_s.is_empty() { None } else { Some(app_s) };
            let log_s = str_field("ufwAddLog");
            let log = if log_s.is_empty() || log_s == "none" {
                None
            } else {
                UfwLog::from_token(&log_s)
            };
            let draft = UfwRuleDraft {
                action,
                direction,
                routed,
                protocol,
                port: str_field("ufwAddPort"),
                source_port: String::new(),
                app,
                from: str_field("ufwAddFrom"),
                to: str_field("ufwAddTo"),
                interface_in: str_field("ufwAddIfaceIn"),
                interface_out: str_field("ufwAddIfaceOut"),
                log,
                comment: str_field("ufwAddComment"),
                prepend: payload
                    .get("ufwAddPrepend")
                    .and_then(Value::as_bool)
                    .unwrap_or(false),
            };
            Ok(FirewallChange::Ufw(UfwChange::AddRule { draft }))
        }
        "fwd_start" => Ok(FirewallChange::Firewalld(FirewalldChange::Start)),
        "fwd_stop" => Ok(FirewallChange::Firewalld(FirewalldChange::Stop)),
        "fwd_reload" => Ok(FirewallChange::Firewalld(FirewalldChange::Reload)),
        "fwd_save_runtime" => Ok(FirewallChange::Firewalld(
            FirewalldChange::RuntimeToPermanent,
        )),
        "fwd_panic_off" => Ok(FirewallChange::Firewalld(FirewalldChange::PanicOff)),
        "fwd_default_zone" => {
            let zone = str_field("fwdZone");
            if zone.is_empty() {
                return Err("no zone selected".into());
            }
            Ok(FirewallChange::Firewalld(FirewalldChange::DefaultZone {
                zone,
            }))
        }
        "fwd_target" => {
            let zone = str_field("fwdZone");
            let target_s = str_field("fwdZoneTarget");
            let target = FirewalldTarget::from_key(&target_s)
                .ok_or_else(|| format!("invalid target: {target_s}"))?;
            Ok(FirewallChange::Firewalld(FirewalldChange::Target {
                zone,
                target,
            }))
        }
        "fwd_masquerade" => {
            let zone = str_field("fwdZone");
            let enabled = payload
                .get("fwdZoneMasquerade")
                .and_then(Value::as_bool)
                .unwrap_or(false);
            Ok(FirewallChange::Firewalld(FirewalldChange::Masquerade {
                zone,
                enabled,
            }))
        }
        "fwd_add" => {
            let zone = str_field("fwdZone");
            let kind_s = str_field("fwdAddKind");
            let value = str_field("fwdAddValue");
            if zone.is_empty() {
                return Err("no zone selected".into());
            }
            if kind_s == "interface" {
                return Ok(FirewallChange::Firewalld(FirewalldChange::ChangeInterface {
                    zone,
                    iface: value,
                }));
            }
            let item = FirewalldItem::from_str_opt(&kind_s)
                .ok_or_else(|| format!("invalid entry type: {kind_s}"))?;
            Ok(FirewallChange::Firewalld(FirewalldChange::Add {
                zone,
                item,
                value,
            }))
        }
        "fwd_remove" => {
            let zone = str_field("zone");
            let kind_s = str_field("itemKind");
            let value = str_field("value");
            if zone.is_empty() {
                return Err("missing zone".into());
            }
            if kind_s == "interface" {
                return Ok(FirewallChange::Firewalld(FirewalldChange::RemoveInterface {
                    zone,
                    iface: value,
                }));
            }
            let item = FirewalldItem::from_str_opt(&kind_s)
                .ok_or_else(|| format!("invalid entry type: {kind_s}"))?;
            Ok(FirewallChange::Firewalld(FirewalldChange::Remove {
                zone,
                item,
                value,
            }))
        }
        other => Err(format!("unknown operation: {other}")),
    }
}

#[cfg(target_arch = "wasm32")]
mod guest {
    use super::*;
    use model::change::{ChangeError, firewalld_plan, ufw_plan};
    use model::ufw;
    use model::{FirewallKind, PROBE_SCRIPT, parse_probe, script};

    wit_bindgen::generate!({
        world: "serverbox:firewall/firewall@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::firewall::api::Guest as ApiGuest;
    use exports::sbm::app::ui::Guest as UiGuest;
    use sbm::app::{root, shell};
    use sbm::app::types::Error;

    struct FirewallPlugin;

    struct CmdOut {
        stdout: String,
        stderr: String,
        status: i32,
    }

    impl CmdOut {
        fn ok(&self) -> bool {
            self.status == 0
        }

        fn combined(&self) -> String {
            let err = self.stderr.trim();
            if !err.is_empty() {
                return err.to_owned();
            }
            self.stdout.trim().to_owned()
        }
    }

    fn exec_self(cmd: &str) -> Result<CmdOut, Error> {
        let out = shell::exec(cmd, None)?;
        Ok(CmdOut {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            status: out.status,
        })
    }

    fn exec_privileged(cmd: &str, already_root: bool) -> Result<CmdOut, Error> {
        let out = if already_root {
            shell::exec(cmd, None)?
        } else {
            root::exec(cmd)?
        };
        Ok(CmdOut {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            status: out.status,
        })
    }

    fn probe_firewall() -> Result<FirewallProbeResult, Error> {
        let out = exec_self(PROBE_SCRIPT)?;
        if !out.ok() && out.stdout.trim().is_empty() {
            let msg = out.combined();
            return Err(Error::Internal(if msg.is_empty() {
                format!("firewall probe exited with {}", out.status)
            } else {
                msg
            }));
        }
        Ok(parse_probe(&out.stdout))
    }

    enum LoadedSnapshot {
        Ufw(UfwSnapshot),
        Firewalld(FirewalldSnapshot),
    }

    fn read_snapshot(
        probe: &FirewallProbeResult,
        requested: Option<FirewallKind>,
    ) -> Result<(FirewallKind, LoadedSnapshot), Error> {
        let chosen = match requested {
            Some(FirewallKind::Ufw) if probe.ufw.is_some() => FirewallKind::Ufw,
            Some(FirewallKind::Firewalld) if probe.firewalld.is_some() => FirewallKind::Firewalld,
            _ => probe
                .preferred()
                .ok_or_else(|| Error::FailedPrecondition("no supported firewall installed".into()))?,
        };
        let cmd = match chosen {
            FirewallKind::Ufw => ufw::read_script(),
            FirewallKind::Firewalld => firewalld::read_script(),
        };
        let out = exec_privileged(&cmd, probe.root)?;
        if !out.ok() {
            let msg = out.combined();
            return Err(Error::Internal(if msg.is_empty() {
                format!("failed to read {} (exit {})", chosen.as_str(), out.status)
            } else {
                msg
            }));
        }
        let parsed = match chosen {
            FirewallKind::Ufw => ufw::parse(&out.stdout)
                .map(LoadedSnapshot::Ufw)
                .map_err(Error::Internal)?,
            FirewallKind::Firewalld => firewalld::parse(&out.stdout)
                .map(LoadedSnapshot::Firewalld)
                .map_err(Error::Internal)?,
        };
        Ok((chosen, parsed))
    }

    fn make_plan(
        probe: &FirewallProbeResult,
        change: &FirewallChange,
    ) -> Result<Plan, Result<ChangeError, Error>> {
        let accesses = probe.accesses();
        match change {
            FirewallChange::Ufw(c) => {
                let (_, snap) = read_snapshot(probe, Some(FirewallKind::Ufw)).map_err(Err)?;
                let LoadedSnapshot::Ufw(s) = snap else {
                    return Err(Err(Error::Internal("expected ufw snapshot".into())));
                };
                ufw_plan(&s, c, &accesses).map_err(Ok)
            }
            FirewallChange::Firewalld(c) => {
                let (_, snap) =
                    read_snapshot(probe, Some(FirewallKind::Firewalld)).map_err(Err)?;
                let LoadedSnapshot::Firewalld(s) = snap else {
                    return Err(Err(Error::Internal("expected firewalld snapshot".into())));
                };
                firewalld_plan(&s, c, &accesses).map_err(Ok)
            }
        }
    }

    fn target_zone_of(change: &FirewallChange, fallback: Option<&str>) -> Option<String> {
        match change {
            FirewallChange::Firewalld(
                FirewalldChange::DefaultZone { zone }
                | FirewalldChange::Target { zone, .. }
                | FirewalldChange::Masquerade { zone, .. }
                | FirewalldChange::Add { zone, .. }
                | FirewalldChange::Remove { zone, .. }
                | FirewalldChange::ChangeInterface { zone, .. }
                | FirewalldChange::RemoveInterface { zone, .. },
            ) => Some(zone.clone()),
            _ => fallback.filter(|z| !z.is_empty()).map(str::to_owned),
        }
    }

    fn reload_inline(
        fallback_probe: &FirewallProbeResult,
        kind: FirewallKind,
        preferred_zone: Option<&str>,
    ) -> Option<UiActionResult> {
        let probe = probe_firewall().unwrap_or_else(|_| fallback_probe.clone());
        let accesses = probe.accesses();
        let (_, snap) = read_snapshot(&probe, Some(kind)).ok()?;
        Some(match snap {
            LoadedSnapshot::Ufw(s) => build_ufw_patch(&probe, &s, &accesses),
            LoadedSnapshot::Firewalld(s) => {
                build_firewalld_patch(&probe, &s, &accesses, preferred_zone)
            }
        })
    }

    fn execute_plan(
        probe: &FirewallProbeResult,
        change: &FirewallChange,
        plan: &Plan,
        keep_open: bool,
        close_sheet: bool,
        preferred_zone: Option<&str>,
    ) -> Result<UiActionResult, Error> {
        let kind = match change {
            FirewallChange::Ufw(_) => FirewallKind::Ufw,
            FirewallChange::Firewalld(_) => FirewallKind::Firewalld,
        };
        let reload_zone = target_zone_of(change, preferred_zone);
        let cmd = script(&plan.script_commands(keep_open));
        let out = exec_privileged(&cmd, probe.root)?;
        if !out.ok() {
            let msg = out.combined();
            // Even when a multi-step script fails partway (e.g. firewalld runtime succeeded
            // before --permanent failed), refresh state so the UI reflects live kernel state.
            let mut res = reload_inline(probe, kind, reload_zone.as_deref())
                .unwrap_or_default();
            res = res.toast(
                UiTone::Danger,
                truncate_utf8(
                    &if msg.is_empty() {
                        format!("Command exited with {}", out.status)
                    } else {
                        msg
                    },
                    800,
                ),
            );
            return Ok(res);
        }
        // Reload inline within the same request so Monitor never prompts for sudo twice
        // and the selected firewalld zone is preserved seamlessly.
        let mut res = match reload_inline(probe, kind, reload_zone.as_deref()) {
            Some(r) => r,
            None => {
                let reload_action = match kind {
                    FirewallKind::Ufw => "load_ufw",
                    FirewallKind::Firewalld => "load_firewalld",
                };
                UiActionResult::new().effect(UiEffect::Trigger {
                    action: reload_action.into(),
                })
            }
        };
        if close_sheet {
            res = res.close_sheet();
        }
        res = res.toast(
            UiTone::Success,
            truncate_utf8(&format!("Applied: {}", change.summary_title()), 240),
        );
        // Reset add-form inputs after a successful add.
        if matches!(change, FirewallChange::Ufw(UfwChange::AddRule { .. })) {
            res = res
                .set("ufwAddPort", "")
                .set("ufwAddApp", "")
                .set("ufwAddFrom", "")
                .set("ufwAddTo", "")
                .set("ufwAddIfaceIn", "")
                .set("ufwAddIfaceOut", "")
                .set("ufwAddComment", "")
                .set("ufwAddPrepend", false);
        } else if matches!(
            change,
            FirewallChange::Firewalld(
                FirewalldChange::Add { .. } | FirewalldChange::ChangeInterface { .. }
            )
        ) {
            res = res.set("fwdAddValue", "");
        }
        Ok(res)
    }

    fn handle_load(payload: &Value) -> Result<UiActionResult, Error> {
        let probe = probe_firewall()?;
        if !probe.is_linux() {
            return Ok(UiActionResult::new()
                .set("kind", "")
                .set("requestedKind", "")
                .set("hasBoth", false)
                .set("statusBadge", "Unsupported")
                .set("summaryText", "")
                .set("accessBadge", "")
                .set("noticeTitle", "")
                .set("noticeDetail", "")
                .set("needsRoot", false)
                .set("unsupportedText", "Firewall management is supported on Linux only."));
        }
        let Some(preferred) = probe.preferred() else {
            return Ok(UiActionResult::new()
                .set("kind", "")
                .set("requestedKind", "")
                .set("hasBoth", false)
                .set("statusBadge", "Not installed")
                .set("summaryText", "")
                .set("accessBadge", "")
                .set("noticeTitle", "")
                .set("noticeDetail", "")
                .set("needsRoot", false)
                .set(
                    "unsupportedText",
                    "Neither ufw nor firewalld is installed on this server.",
                ));
        };
        let requested = payload
            .get("kind")
            .and_then(Value::as_str)
            .filter(|s| !s.is_empty())
            .or_else(|| {
                payload
                    .get("requestedKind")
                    .and_then(Value::as_str)
                    .filter(|s| !s.is_empty())
            })
            .and_then(FirewallKind::from_str_opt);
        let chosen = match requested {
            Some(FirewallKind::Ufw) if probe.ufw.is_some() => FirewallKind::Ufw,
            Some(FirewallKind::Firewalld) if probe.firewalld.is_some() => FirewallKind::Firewalld,
            _ => preferred,
        };
        let preferred_zone = payload.get("fwdZone").and_then(Value::as_str);
        let accesses = probe.accesses();
        let snap = match read_snapshot(&probe, Some(chosen)) {
            Ok((_, snap)) => snap,
            // Monitor's NativeAppView relies on HTTP 403 PermissionDenied("sudo"|"root")
            // to open AppSudoDialog and retry; never swallow that sentinel!
            Err(Error::PermissionDenied(m))
                if m.eq_ignore_ascii_case("sudo") || m.eq_ignore_ascii_case("root") =>
            {
                return Err(Error::PermissionDenied(m));
            }
            Err(Error::PermissionDenied(_)) => {
                let active = match chosen {
                    FirewallKind::Ufw => probe.ufw == Some(true),
                    FirewallKind::Firewalld => probe.firewalld == Some(true),
                };
                let state_word = match (chosen, active) {
                    (FirewallKind::Ufw, true) => "Active",
                    (FirewallKind::Ufw, false) => "Inactive",
                    (FirewallKind::Firewalld, true) => "Running",
                    (FirewallKind::Firewalld, false) => "Stopped",
                };
                return Ok(UiActionResult::new()
                    .set("kind", "")
                    .set("requestedKind", chosen.as_str())
                    .set("hasBoth", false)
                    .set("statusBadge", format!("{} · {state_word}", chosen.as_str()))
                    .set("summaryText", "")
                    .set("accessBadge", "")
                    .set("noticeTitle", "")
                    .set("noticeDetail", "")
                    .set("unsupportedText", "")
                    .set("needsRoot", true));
            }
            Err(err) => return Err(err),
        };
        match snap {
            LoadedSnapshot::Ufw(s) => Ok(build_ufw_patch(&probe, &s, &accesses)),
            LoadedSnapshot::Firewalld(s) => {
                Ok(build_firewalld_patch(&probe, &s, &accesses, preferred_zone))
            }
        }
    }

    fn handle_propose(payload: &Value) -> Result<UiActionResult, Error> {
        let from_sheet = payload
            .get("fromSheet")
            .and_then(Value::as_bool)
            .unwrap_or(false);
        let keep_sheet = payload
            .get("keepSheet")
            .and_then(Value::as_bool)
            .unwrap_or(false);
        let preferred_zone = payload.get("fwdZone").and_then(Value::as_str);
        let change = match parse_propose_change(payload) {
            Ok(c) => c,
            Err(msg) => {
                return Ok(UiActionResult::new().toast(UiTone::Warning, truncate_utf8(&msg, 400)));
            }
        };
        let probe = probe_firewall()?;
        let plan = match make_plan(&probe, &change) {
            Ok(p) => p,
            Err(Ok(ce)) => {
                return Ok(UiActionResult::new().toast(UiTone::Warning, ce.message()));
            }
            Err(Err(err)) => return Err(err),
        };
        if !plan.confirm {
            return execute_plan(
                &probe,
                &change,
                &plan,
                false,
                from_sheet && !keep_sheet,
                preferred_zone,
            );
        }
        Ok(build_plan_sheet_patch(&change, &plan, from_sheet, true))
    }

    fn handle_apply_plan(payload: &Value) -> Result<UiActionResult, Error> {
        let change_json = payload
            .get("planChangeJson")
            .and_then(Value::as_str)
            .unwrap_or("");
        let expected_fp = payload
            .get("planFingerprint")
            .and_then(Value::as_str)
            .unwrap_or("");
        let keep_open = payload
            .get("planKeepOpen")
            .and_then(Value::as_bool)
            .unwrap_or(false);
        let preferred_zone = payload.get("fwdZone").and_then(Value::as_str);
        let change: FirewallChange = serde_json::from_str(change_json)
            .map_err(|e| Error::InvalidArgument(format!("invalid plan payload: {e}")))?;

        let probe = probe_firewall()?;
        let fresh = match make_plan(&probe, &change) {
            Ok(p) => p,
            Err(Ok(ce)) => {
                return Ok(UiActionResult::new()
                    .close_sheet()
                    .toast(UiTone::Warning, ce.message()));
            }
            Err(Err(err)) => return Err(err),
        };
        // Always compare fingerprints against fresh state before running commands;
        // update the already-open confirmation sheet in place without stacking another sheet.
        if fresh.fingerprint() != expected_fp {
            return Ok(build_plan_sheet_patch(&change, &fresh, false, false).toast(
                UiTone::Warning,
                "Firewall state changed — review updated plan before applying.",
            ));
        }
        execute_plan(&probe, &change, &fresh, keep_open, true, preferred_zone)
    }

    impl ApiGuest for FirewallPlugin {
        fn get_status(kind: Option<String>) -> Result<String, Error> {
            let probe = probe_firewall()?;
            if !probe.is_linux() {
                return serde_json::to_string(&json!({
                    "available": false,
                    "reason": "unsupported_platform",
                    "probe": probe,
                }))
                .map_err(|e| Error::Internal(e.to_string()));
            }
            if probe.preferred().is_none() {
                return serde_json::to_string(&json!({
                    "available": false,
                    "reason": "none_installed",
                    "probe": probe,
                }))
                .map_err(|e| Error::Internal(e.to_string()));
            }
            let requested = kind.as_deref().and_then(FirewallKind::from_str_opt);
            let accesses = probe.accesses();
            let (chosen, snap) = read_snapshot(&probe, requested)?;
            let body = match snap {
                LoadedSnapshot::Ufw(s) => json!({
                    "available": true,
                    "kind": chosen.as_str(),
                    "probe": probe,
                    "accesses": accesses,
                    "ufw": s,
                }),
                LoadedSnapshot::Firewalld(s) => json!({
                    "available": true,
                    "kind": chosen.as_str(),
                    "probe": probe,
                    "accesses": accesses,
                    "drifted": s.drifted(),
                    "firewalld": s,
                }),
            };
            serde_json::to_string(&body).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl UiGuest for FirewallPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(Lang::from_tag(&sbm::app::host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload: String) -> Result<String, Error> {
            let body: Value = if payload.trim().is_empty() {
                json!({})
            } else {
                serde_json::from_str(&payload)
                    .map_err(|e| Error::InvalidArgument(format!("invalid JSON payload: {e}")))?
            };

            let result = match action_id.as_str() {
                "load" | "switch_kind" => handle_load(&body)?,
                "load_ufw" => handle_load(&json!({ "kind": "ufw" }))?,
                "load_firewalld" => handle_load(&json!({ "kind": "firewalld" }))?,
                "select_zone" => {
                    let zone = body.get("zone").and_then(Value::as_str).unwrap_or("");
                    let needs_reload = body
                        .get("needsReload")
                        .and_then(Value::as_bool)
                        .unwrap_or(false);
                    if needs_reload {
                        let mut next =
                            handle_load(&json!({ "kind": "firewalld", "fwdZone": zone }))?;
                        next = next.close_sheet();
                        next
                    } else {
                        let banner = body
                            .get("banner")
                            .and_then(Value::as_str)
                            .unwrap_or(zone);
                        let target_key = body
                            .get("targetKey")
                            .and_then(Value::as_str)
                            .unwrap_or("default_target");
                        let masquerade = body
                            .get("masquerade")
                            .and_then(Value::as_bool)
                            .unwrap_or(false);
                        UiActionResult::new()
                            .set("fwdZone", zone)
                            .set("fwdZoneBanner", banner)
                            .set("fwdZoneTarget", target_key)
                            .set("fwdZoneMasquerade", masquerade)
                            .close_sheet()
                    }
                }
                "open_add" => {
                    let kind = body.get("kind").and_then(Value::as_str).unwrap_or("");
                    let needs_root = body
                        .get("needsRoot")
                        .and_then(Value::as_bool)
                        .unwrap_or(false);
                    if needs_root {
                        UiActionResult::new()
                            .toast(UiTone::Warning, "Authenticate as root first.")
                    } else {
                        match kind {
                            "ufw" => UiActionResult::new().effect(UiEffect::OpenSheet {
                                sheet: "ufw_add".into(),
                            }),
                            "firewalld" => UiActionResult::new().effect(UiEffect::OpenSheet {
                                sheet: "fwd_add".into(),
                            }),
                            _ => UiActionResult::new()
                                .toast(UiTone::Warning, "No supported firewall active."),
                        }
                    }
                }
                "propose" => handle_propose(&body)?,
                "apply_plan" => handle_apply_plan(&body)?,
                other => {
                    return Err(Error::InvalidArgument(format!("unknown action: {other}")));
                }
            };
            result.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let lang = Lang::from_tag(&sbm::app::host::locale());
            // Non-root probe only so server detail cards never trigger a sudo prompt.
            let probe = probe_firewall()?;
            if !probe.is_linux() {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            }
            let Some(kind) = probe.preferred() else {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };
            let active = match kind {
                FirewallKind::Ufw => probe.ufw == Some(true),
                FirewallKind::Firewalld => probe.firewalld == Some(true),
            };
            let mut children = vec![UiNode::row_between(
                8.0,
                vec![
                    UiNode::Badge {
                        text: format!(
                            "{} · {}",
                            kind.as_str(),
                            if active {
                                pick_zh_tw(lang, "Active", "已启用", "已啟用")
                            } else {
                                pick_zh_tw(lang, "Inactive", "未启用", "未啟用")
                            }
                        ),
                        text_key: None,
                        icon: Some("shield".into()),
                        tone: Some(if active { UiTone::Success } else { UiTone::Neutral }),
                    },
                    UiNode::Text {
                        text: if probe.has_both() {
                            "ufw + firewalld".into()
                        } else {
                            String::new()
                        },
                        text_key: None,
                        style: Some("caption".into()),
                        monospace: false,
                        tone: None,
                    },
                ],
            )];
            if probe.both_active() {
                children.push(UiNode::Banner {
                    icon: Some("warning".into()),
                    label: pick_zh_tw(lang, "CONFLICT", "冲突", "衝突").into(),
                    title: pick_zh_tw(
                        lang,
                        "Both ufw and firewalld are active",
                        "ufw 与 firewalld 同时处于启用状态",
                        "ufw 與 firewalld 同時處於啟用狀態",
                    )
                    .into(),
                    title_key: None,
                    trailing: None,
                    trailing_key: None,
                    monospace: false,
                    tone: Some(UiTone::Warning),
                    action: None,
                });
            }
            let node = UiNode::column(8.0, children);
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(FirewallPlugin);
}

#[cfg(test)]
mod tests {
    use super::*;
    use model::change::ufw_plan;
    use model::{parse_probe, ufw};

    #[test]
    fn spec_stays_within_host_limits() {
        let spec = build_spec(Lang::En);
        assert!(
            spec.initial_state.len() <= 64,
            "too many initial_state keys: {}",
            spec.initial_state.len()
        );
        assert!(
            spec.derived.len() <= 32,
            "too many derived nodes: {}",
            spec.derived.len()
        );
        let encoded = spec.to_json().expect("serialize spec");
        let roundtrip: UiSpec = serde_json::from_str(&encoded).expect("deserialize spec");
        assert_eq!(roundtrip, spec);
    }

    #[test]
    fn ufw_patch_and_plan_sheet_format_lockout_warnings() {
        let probe = parse_probe(
            "SrvBoxFw.Os\tLinux\nSrvBoxFw.Ufw\tyes\nSrvBoxFw.Uid\t0\nSrvBoxFw.Ssh\t10.0.0.5 54321 10.0.0.1 22\n",
        );
        let snap = ufw::parse(
            "SrvBoxUfw.Version\tufw 0.36.2\n\
             SrvBoxUfw.Status\tStatus: active\n\
             SrvBoxUfw.Defaults\n\
             IPV6=yes\n\
             DEFAULT_INPUT_POLICY=DROP\n\
             DEFAULT_OUTPUT_POLICY=ACCEPT\n\
             SrvBoxUfw.Conf\n\
             LOGLEVEL=low\n\
             SrvBoxUfw.V4\n\
             ### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in\n\
             SrvBoxUfw.V6\n\
             ### tuple ### allow tcp 22 ::/0 any ::/0 in\n\
             SrvBoxUfw.Apps\n",
        )
        .expect("parse ufw");
        let accesses = probe.accesses();
        let patch = build_ufw_patch(&probe, &snap, &accesses);
        assert_eq!(patch.patch["statusBadge"], json!("ufw 0.36.2 · Active"));
        assert_eq!(patch.patch["ufwRules"].as_array().unwrap().len(), 1);

        let change = FirewallChange::Ufw(UfwChange::DeleteRule {
            tuples: snap.rules[0].tuples.clone(),
        });
        let plan = ufw_plan(
            &snap,
            &UfwChange::DeleteRule {
                tuples: snap.rules[0].tuples.clone(),
            },
            &accesses,
        )
        .expect("plan");
        let sheet_patch = build_plan_sheet_patch(&change, &plan, false, true);
        assert_eq!(sheet_patch.patch["planHasKeepOpen"], json!(true));
        assert_eq!(sheet_patch.patch["planKeepOpen"], json!(true));
        assert!(
            sheet_patch.patch["planCommandsWithKeepOpen"]
                .as_str()
                .unwrap()
                .contains("ufw prepend allow")
        );
        assert!(
            !sheet_patch.patch["planCommandsWithoutKeepOpen"]
                .as_str()
                .unwrap()
                .contains("ufw prepend allow")
        );
        assert!(
            sheet_patch.patch["planWarningDetail"]
                .as_str()
                .unwrap()
                .contains("Blocked")
        );
    }
}
