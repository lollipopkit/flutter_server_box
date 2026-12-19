//! Standalone `serverbox.users` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported): Linux passwd,
//! group, shadow, authorized_keys, and sudoers parsing plus useradd/usermod/
//! userdel/groupadd/gpasswd/groupdel command building live entirely inside this
//! `wasm32-wasip2` plugin.

pub mod model;

use sbm_plugin_sdk::{
    UiActionSpec, UiConfirmSpec, UiDerived, UiDerivedOp, UiFabSpec, UiHeaderAction,
    UiItemMenuAction, UiNode, UiOption, UiPageSpec, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::json;

fn open_user_editor_from_row() -> UiActionSpec {
    UiActionSpec::open_sheet("user_editor")
        .with_set("draftUserIsEdit", true)
        .with_set("draftUserPassword", "")
        .with_set("draftUserMoveHome", false)
        .with_set("draftUserCreateHome", true)
        .with_set("draftUserSystem", false)
        .with_from_row("draftUserName", "name")
        .with_from_row("draftUserComment", "comment")
        .with_from_row("draftUserHome", "home")
        .with_from_row("draftUserShell", "shell")
        .with_from_row("draftUserPrimaryGroup", "primaryGroup")
        .with_from_row("draftUserExtraGroups", "extraGroupsCsv")
        .with_from_row("origUserComment", "comment")
        .with_from_row("origUserHome", "home")
        .with_from_row("origUserShell", "shell")
        .with_from_row("origUserPrimaryGroup", "primaryGroup")
        .with_from_row("origUserExtraGroups", "extraGroupsCsv")
}

fn open_user_delete_from_row() -> UiActionSpec {
    UiActionSpec::open_sheet("delete_user")
        .with_set("deleteUserRemoveHome", false)
        .with_from_row("deleteUserName", "name")
}

fn user_menu_actions(lang: Lang) -> Vec<UiItemMenuAction> {
    vec![
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Details", "详情", "詳情").into(),
            icon: Some("visibility".into()),
            destructive: false,
            action: UiActionSpec::remote("inspect_user").with_from_row("name", "name"),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Edit", "编辑", "編輯").into(),
            icon: Some("edit".into()),
            destructive: false,
            action: open_user_editor_from_row(),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
            icon: Some("delete".into()),
            destructive: true,
            action: open_user_delete_from_row(),
        },
    ]
}

fn build_user_list(id: &str, items_key: &str, lang: Lang) -> UiNode {
    UiNode::ItemList {
        id: id.into(),
        items_key: items_key.into(),
        item_key: "name".into(),
        title_field: "name".into(),
        subtitle_field: Some("subtitle".into()),
        subtitle_prefix: None,
        subtitle_monospace: true,
        badge_field: Some("uidBadge".into()),
        tag_field: Some("tag".into()),
        meta_field: Some("meta".into()),
        enabled_field: None,
        toggle_action: None,
        row_action: Some(UiActionSpec::remote("inspect_user").with_from_row("name", "name")),
        menu_actions: user_menu_actions(lang),
        empty_text: None,
        empty_icon: None,
    }
}

fn open_group_editor_from_row() -> UiActionSpec {
    UiActionSpec::open_sheet("group_editor")
        .with_set("draftGroupIsEdit", true)
        .with_set("draftGroupSystem", false)
        .with_from_row("draftGroupName", "name")
        .with_from_row("draftGroupMembers", "membersCsv")
        .with_from_row("origGroupMembers", "membersCsv")
}

fn group_menu_actions(lang: Lang) -> Vec<UiItemMenuAction> {
    vec![
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Details", "详情", "詳情").into(),
            icon: Some("visibility".into()),
            destructive: false,
            action: UiActionSpec::remote("inspect_group").with_from_row("name", "name"),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Edit", "编辑", "編輯").into(),
            icon: Some("edit".into()),
            destructive: false,
            action: open_group_editor_from_row(),
        },
        UiItemMenuAction {
            label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
            icon: Some("delete".into()),
            destructive: true,
            action: UiActionSpec::remote("delete_group")
                .with_from_row("name", "name")
                .with_confirm(UiConfirmSpec {
                    title: pick_zh_tw(lang, "Delete group", "删除用户组", "刪除群組").into(),
                    message: pick_zh_tw(
                        lang,
                        "Remove local group `{{name}}` (GID {{gid}})?",
                        "移除本地用户组 `{{name}}` (GID {{gid}})？",
                        "移除本機群組 `{{name}}` (GID {{gid}})？",
                    ).into(),
                    confirm_label: Some(pick_zh_tw(lang, "Delete", "删除", "刪除").into()),
                    destructive: true,
                }),
        },
    ]
}

fn build_group_list(id: &str, items_key: &str, lang: Lang) -> UiNode {
    UiNode::ItemList {
        id: id.into(),
        items_key: items_key.into(),
        item_key: "name".into(),
        title_field: "name".into(),
        subtitle_field: Some("subtitle".into()),
        subtitle_prefix: None,
        subtitle_monospace: true,
        badge_field: Some("gidBadge".into()),
        tag_field: Some("tag".into()),
        meta_field: Some("meta".into()),
        enabled_field: None,
        toggle_action: None,
        row_action: Some(UiActionSpec::remote("inspect_group").with_from_row("name", "name")),
        menu_actions: group_menu_actions(lang),
        empty_text: None,
        empty_icon: None,
    }
}

/// Builds the reactive `UiSpec` matching ServerBox's native `UsersPage`,
/// `UserDetailPage`, and `GroupDetailPage`.
pub fn build_spec(lang: Lang) -> UiSpec {
    let users_section = UiNode::column(
        10.0,
        vec![
            UiNode::ChipGroup {
                id: "user_filter".into(),
                selected: vec!["all".into()],
                bind: Some("userFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("regular", pick_zh_tw(lang, "Regular", "普通", "一般")),
                    UiOption::new("system", pick_zh_tw(lang, "System", "系统", "系統")),
                    UiOption::new("disabled", pick_zh_tw(lang, "No login", "禁止登录", "禁止登入")),
                ],
                action: None,
            },
            UiNode::Cond {
                key: "visibleUsersCount".into(),
                equals: None,
                truthy: Some(false),
                then: vec![UiNode::empty(pick_zh_tw(lang, "No matching accounts", "无匹配账号", "無符合的帳號"), Some("person"))],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "regularUsersCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "Accounts", "账号", "帳號").into(),
                        count_key: Some("regularUsersCount".into()),
                    },
                    build_user_list("regular_users", "regularUsers", lang),
                ],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "systemUsersCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Cond {
                    key: "userFilter".into(),
                    equals: Some(json!("all")),
                    truthy: None,
                    then: vec![UiNode::Expand {
                        title: pick_zh_tw(lang, "System accounts", "系统账号", "系統帳號").into(),
                        subtitle: None,
                        subtitle_key: Some("systemUsersSubtitle".into()),
                        icon: Some("shield".into()),
                        children: vec![build_user_list("system_users_exp", "systemUsers", lang)],
                    }],
                    otherwise: vec![
                        UiNode::SectionHeader {
                            label: pick_zh_tw(lang, "System accounts", "系统账号", "系統帳號").into(),
                            count_key: Some("systemUsersCount".into()),
                        },
                        build_user_list("system_users", "systemUsers", lang),
                    ],
                }],
                otherwise: Vec::new(),
            },
        ],
    );

    let groups_section = UiNode::column(
        10.0,
        vec![
            UiNode::ChipGroup {
                id: "group_filter".into(),
                selected: vec!["all".into()],
                bind: Some("groupFilter".into()),
                multi: false,
                options: vec![
                    UiOption::new("all", pick_zh_tw(lang, "All", "全部", "全部")),
                    UiOption::new("regular", pick_zh_tw(lang, "Regular", "普通", "一般")),
                    UiOption::new("system", pick_zh_tw(lang, "System", "系统", "系統")),
                ],
                action: None,
            },
            UiNode::Cond {
                key: "visibleGroupsCount".into(),
                equals: None,
                truthy: Some(false),
                then: vec![UiNode::empty(pick_zh_tw(lang, "No matching groups", "无匹配用户组", "無符合的群組"), Some("group"))],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "regularGroupsCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "Groups", "用户组", "群組").into(),
                        count_key: Some("regularGroupsCount".into()),
                    },
                    build_group_list("regular_groups", "regularGroups", lang),
                ],
                otherwise: Vec::new(),
            },
            UiNode::Cond {
                key: "systemGroupsCount".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Cond {
                    key: "groupFilter".into(),
                    equals: Some(json!("all")),
                    truthy: None,
                    then: vec![UiNode::Expand {
                        title: pick_zh_tw(lang, "System groups", "系统用户组", "系統群組").into(),
                        subtitle: None,
                        subtitle_key: Some("systemGroupsSubtitle".into()),
                        icon: Some("shield".into()),
                        children: vec![build_group_list("system_groups_exp", "systemGroups", lang)],
                    }],
                    otherwise: vec![
                        UiNode::SectionHeader {
                            label: pick_zh_tw(lang, "System groups", "系统用户组", "系統群組").into(),
                            count_key: Some("systemGroupsCount".into()),
                        },
                        build_group_list("system_groups", "systemGroups", lang),
                    ],
                }],
                otherwise: Vec::new(),
            },
        ],
    );

    let root = UiNode::column(
        10.0,
        vec![
            UiNode::Cond {
                key: "unsupported".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(lang, "Linux only", "仅支持 Linux", "僅支援 Linux").into(),
                    subtitle: Some(pick_zh_tw(lang, "Account and group management requires a Linux host.", "账号与用户组管理需要 Linux 主机。", "帳號與群組管理需要 Linux 主機。").into()),
                    subtitle_key: None,
                    icon: Some("person".into()),
                    action_label: None,
                    action: None,
                }],
                otherwise: vec![
                    UiNode::row_between(
                        8.0,
                        vec![
                            UiNode::Badge {
                                text: String::new(),
                                text_key: Some("currentUser".into()),
                                icon: Some("person".into()),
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
                    UiNode::Tabs {
                        id: "subject".into(),
                        selected: "users".into(),
                        bind: Some("subject".into()),
                        options: vec![
                            UiOption::new("users", pick_zh_tw(lang, "Users", "用户", "使用者")),
                            UiOption::new("groups", pick_zh_tw(lang, "Groups", "用户组", "群組")),
                        ],
                        action: None,
                    },
                    UiNode::search_bar("search", "search", pick_zh_tw(lang, "Filter users or groups...", "筛选用户或用户组...", "篩選使用者或群組...")),
                    UiNode::Cond {
                        key: "subject".into(),
                        equals: Some(json!("users")),
                        truthy: None,
                        then: vec![users_section],
                        otherwise: vec![groups_section],
                    },
                ],
            },
        ],
    );

    let user_detail_page = UiPageSpec {
        title: "Account".into(),
        body: UiNode::column(
            12.0,
            vec![
                UiNode::row_between(
                    8.0,
                    vec![
                        UiNode::Badge {
                            text: String::new(),
                            text_key: Some("detailUserName".into()),
                            icon: Some("person".into()),
                            tone: Some(UiTone::Primary),
                        },
                        UiNode::Text {
                            text: String::new(),
                            text_key: Some("detailUserSubtitle".into()),
                            style: Some("caption".into()),
                            monospace: false,
                            tone: None,
                        },
                    ],
                ),
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Button {
                            id: "detail_user_edit".into(),
                            label: "Edit".into(),
                            icon: Some("edit".into()),
                            primary: true,
                            destructive: false,
                            disabled: false,
                            disabled_key: None,
                            action: Some(UiActionSpec::remote("prepare_edit_user").with_send_keys([
                                "detailUserName",
                            ])),
                        },
                        UiNode::Cond {
                            key: "detailUserDeletable".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::Button {
                                id: "detail_user_delete".into(),
                                label: "Delete".into(),
                                icon: Some("delete".into()),
                                primary: false,
                                destructive: true,
                                disabled: false,
                                disabled_key: None,
                                action: Some(
                                    UiActionSpec::open_sheet("delete_user")
                                        .with_set("deleteUserRemoveHome", false),
                                ),
                            }],
                            otherwise: Vec::new(),
                        },
                    ],
                ),
                UiNode::SettingsGroup {
                    title: Some("Account".into()),
                    children: vec![
                        UiNode::KvRow {
                            label: "UID".into(),
                            value: String::new(),
                            value_key: Some("detailUserUid".into()),
                            monospace: true,
                        },
                        UiNode::KvRow {
                            label: "Primary group".into(),
                            value: String::new(),
                            value_key: Some("detailUserPrimaryGroup".into()),
                            monospace: true,
                        },
                        UiNode::Cond {
                            key: "detailUserExtraGroups".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::KvRow {
                                label: "Supplementary groups".into(),
                                value: String::new(),
                                value_key: Some("detailUserExtraGroups".into()),
                                monospace: true,
                            }],
                            otherwise: Vec::new(),
                        },
                        UiNode::KvRow {
                            label: "Home directory".into(),
                            value: String::new(),
                            value_key: Some("detailUserHome".into()),
                            monospace: true,
                        },
                        UiNode::KvRow {
                            label: "Login shell".into(),
                            value: String::new(),
                            value_key: Some("detailUserShell".into()),
                            monospace: true,
                        },
                        UiNode::Cond {
                            key: "detailUserComment".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::KvRow {
                                label: "Comment".into(),
                                value: String::new(),
                                value_key: Some("detailUserComment".into()),
                                monospace: false,
                            }],
                            otherwise: Vec::new(),
                        },
                    ],
                },
                UiNode::Cond {
                    key: "detailSecurityVisible".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::SettingsGroup {
                        title: Some("Security".into()),
                        children: vec![
                            UiNode::Cond {
                                key: "detailPasswordText".into(),
                                equals: None,
                                truthy: Some(true),
                                then: vec![UiNode::KvRow {
                                    label: "Password".into(),
                                    value: String::new(),
                                    value_key: Some("detailPasswordText".into()),
                                    monospace: false,
                                }],
                                otherwise: Vec::new(),
                            },
                            UiNode::Cond {
                                key: "detailSshKeysText".into(),
                                equals: None,
                                truthy: Some(true),
                                then: vec![UiNode::KvRow {
                                    label: "SSH keys".into(),
                                    value: String::new(),
                                    value_key: Some("detailSshKeysText".into()),
                                    monospace: true,
                                }],
                                otherwise: Vec::new(),
                            },
                            UiNode::Cond {
                                key: "detailSudoRule".into(),
                                equals: None,
                                truthy: Some(true),
                                then: vec![UiNode::KvRow {
                                    label: "Sudo".into(),
                                    value: String::new(),
                                    value_key: Some("detailSudoRule".into()),
                                    monospace: true,
                                }],
                                otherwise: Vec::new(),
                            },
                            UiNode::Cond {
                                key: "detailExpiresText".into(),
                                equals: None,
                                truthy: Some(true),
                                then: vec![UiNode::KvRow {
                                    label: "Expires".into(),
                                    value: String::new(),
                                    value_key: Some("detailExpiresText".into()),
                                    monospace: false,
                                }],
                                otherwise: Vec::new(),
                            },
                        ],
                    }],
                    otherwise: Vec::new(),
                },
                UiNode::Cond {
                    key: "detailUserIsRoot".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("warning".into()),
                        label: "Superuser".into(),
                        title: "Changes to root affect administrative access across the host.".into(),
                        title_key: None,
                        trailing: None,
                        trailing_key: None,
                        monospace: false,
                        tone: Some(UiTone::Warning),
                        action: None,
                    }],
                    otherwise: Vec::new(),
                },
            ],
        ),
    };

    let group_detail_page = UiPageSpec {
        title: "Group".into(),
        body: UiNode::column(
            12.0,
            vec![
                UiNode::row_between(
                    8.0,
                    vec![
                        UiNode::Badge {
                            text: String::new(),
                            text_key: Some("detailGroupName".into()),
                            icon: Some("group".into()),
                            tone: Some(UiTone::Primary),
                        },
                        UiNode::Text {
                            text: String::new(),
                            text_key: Some("detailGroupSubtitle".into()),
                            style: Some("caption".into()),
                            monospace: false,
                            tone: None,
                        },
                    ],
                ),
                UiNode::row(
                    8.0,
                    vec![
                        UiNode::Cond {
                            key: "detailGroupEditable".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::Button {
                                id: "detail_group_edit".into(),
                                label: "Edit".into(),
                                icon: Some("edit".into()),
                                primary: true,
                                destructive: false,
                                disabled: false,
                                disabled_key: None,
                                action: Some(
                                    UiActionSpec::remote("prepare_edit_group")
                                        .with_send_keys(["detailGroupName"]),
                                ),
                            }],
                            otherwise: Vec::new(),
                        },
                        UiNode::Cond {
                            key: "detailGroupDeletable".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::Button {
                                id: "detail_group_delete".into(),
                                label: "Delete".into(),
                                icon: Some("delete".into()),
                                primary: false,
                                destructive: true,
                                disabled: false,
                                disabled_key: None,
                                action: Some(
                                    UiActionSpec::remote("delete_group")
                                        .with_send_keys(["detailGroupName"])
                                        .with_confirm(UiConfirmSpec {
                                            title: "Delete group".into(),
                                            message: "Remove local group `{{detailGroupName}}`?"
                                                .into(),
                                            confirm_label: Some("Delete".into()),
                                            destructive: true,
                                        }),
                                ),
                            }],
                            otherwise: Vec::new(),
                        },
                    ],
                ),
                UiNode::SettingsGroup {
                    title: Some("Group".into()),
                    children: vec![
                        UiNode::KvRow {
                            label: "GID".into(),
                            value: String::new(),
                            value_key: Some("detailGroupGid".into()),
                            monospace: true,
                        },
                        UiNode::KvRow {
                            label: "Source".into(),
                            value: String::new(),
                            value_key: Some("detailGroupSource".into()),
                            monospace: false,
                        },
                        UiNode::Cond {
                            key: "detailGroupPrimaryMembers".into(),
                            equals: None,
                            truthy: Some(true),
                            then: vec![UiNode::KvRow {
                                label: "Primary members".into(),
                                value: String::new(),
                                value_key: Some("detailGroupPrimaryMembers".into()),
                                monospace: true,
                            }],
                            otherwise: Vec::new(),
                        },
                        UiNode::KvRow {
                            label: "Members".into(),
                            value: String::new(),
                            value_key: Some("detailGroupMembers".into()),
                            monospace: true,
                        },
                    ],
                },
                UiNode::Cond {
                    key: "detailGroupIsRoot".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("warning".into()),
                        label: "Root group".into(),
                        title: "Changes to group root affect privileged permissions.".into(),
                        title_key: None,
                        trailing: None,
                        trailing_key: None,
                        monospace: false,
                        tone: Some(UiTone::Warning),
                        action: None,
                    }],
                    otherwise: Vec::new(),
                },
            ],
        ),
    };

    let user_editor_sheet = UiSheetSpec {
        title: "Account".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Cond {
                    key: "draftUserIsEdit".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::KvRow {
                        label: "Username".into(),
                        value: String::new(),
                        value_key: Some("draftUserName".into()),
                        monospace: true,
                    }],
                    otherwise: vec![UiNode::Input {
                        id: "draft_user_name".into(),
                        label: Some("Username".into()),
                        placeholder: Some("deploy".into()),
                        value: String::new(),
                        bind: Some("draftUserName".into()),
                        obscure: false,
                    }],
                },
                UiNode::Input {
                    id: "draft_user_comment".into(),
                    label: Some("Comment / Full name".into()),
                    placeholder: Some("Optional description".into()),
                    value: String::new(),
                    bind: Some("draftUserComment".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "draft_user_home".into(),
                    label: Some("Home directory".into()),
                    placeholder: Some("/home/deploy".into()),
                    value: String::new(),
                    bind: Some("draftUserHome".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "draft_user_shell".into(),
                    label: Some("Login shell".into()),
                    placeholder: Some("/bin/bash".into()),
                    value: String::new(),
                    bind: Some("draftUserShell".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "draft_user_primary_group".into(),
                    label: Some("Primary group".into()),
                    placeholder: Some("Leave blank for default".into()),
                    value: String::new(),
                    bind: Some("draftUserPrimaryGroup".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "draft_user_extra_groups".into(),
                    label: Some("Supplementary groups (comma-separated)".into()),
                    placeholder: Some("sudo, docker".into()),
                    value: String::new(),
                    bind: Some("draftUserExtraGroups".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "draft_user_password".into(),
                    label: Some("Password".into()),
                    placeholder: Some("Leave blank to keep unchanged".into()),
                    value: String::new(),
                    bind: Some("draftUserPassword".into()),
                    obscure: true,
                },
                UiNode::Cond {
                    key: "draftUserIsEdit".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Switch {
                        id: "draft_user_move_home".into(),
                        label: "Move existing home directory".into(),
                        subtitle: None,
                        value: false,
                        bind: Some("draftUserMoveHome".into()),
                        action: None,
                    }],
                    otherwise: vec![
                        UiNode::Switch {
                            id: "draft_user_create_home".into(),
                            label: "Create home directory".into(),
                            subtitle: None,
                            value: true,
                            bind: Some("draftUserCreateHome".into()),
                            action: None,
                        },
                        UiNode::Switch {
                            id: "draft_user_system".into(),
                            label: "System account".into(),
                            subtitle: Some("UID below UID_MIN".into()),
                            value: false,
                            bind: Some("draftUserSystem".into()),
                            action: None,
                        },
                    ],
                },
            ],
        ),
        submit_label: Some("Save".into()),
        submit_action: Some(UiActionSpec::remote("save_user").with_send_keys([
            "draftUserIsEdit",
            "draftUserName",
            "draftUserComment",
            "draftUserHome",
            "draftUserShell",
            "draftUserPrimaryGroup",
            "draftUserExtraGroups",
            "draftUserPassword",
            "draftUserCreateHome",
            "draftUserMoveHome",
            "draftUserSystem",
            "origUserComment",
            "origUserHome",
            "origUserShell",
            "origUserPrimaryGroup",
            "origUserExtraGroups",
        ])),
        destructive: false,
    };

    let delete_user_sheet = UiSheetSpec {
        title: "Delete account".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::KvRow {
                    label: "Account".into(),
                    value: String::new(),
                    value_key: Some("deleteUserName".into()),
                    monospace: true,
                },
                UiNode::Switch {
                    id: "delete_user_remove_home".into(),
                    label: "Remove home directory and mail spool".into(),
                    subtitle: Some("Runs userdel -r".into()),
                    value: false,
                    bind: Some("deleteUserRemoveHome".into()),
                    action: None,
                },
            ],
        ),
        submit_label: Some("Delete".into()),
        submit_action: Some(UiActionSpec::remote("delete_user").with_send_keys([
            "deleteUserName",
            "detailUserName",
            "deleteUserRemoveHome",
        ])),
        destructive: true,
    };

    let group_editor_sheet = UiSheetSpec {
        title: "Group".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Cond {
                    key: "draftGroupIsEdit".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::KvRow {
                        label: "Group name".into(),
                        value: String::new(),
                        value_key: Some("draftGroupName".into()),
                        monospace: true,
                    }],
                    otherwise: vec![
                        UiNode::Input {
                            id: "draft_group_name".into(),
                            label: Some("Group name".into()),
                            placeholder: Some("devs".into()),
                            value: String::new(),
                            bind: Some("draftGroupName".into()),
                            obscure: false,
                        },
                        UiNode::Switch {
                            id: "draft_group_system".into(),
                            label: "System group".into(),
                            subtitle: Some("GID below GID_MIN".into()),
                            value: false,
                            bind: Some("draftGroupSystem".into()),
                            action: None,
                        },
                    ],
                },
                UiNode::Input {
                    id: "draft_group_members".into(),
                    label: Some("Members (comma-separated)".into()),
                    placeholder: Some("alice, bob".into()),
                    value: String::new(),
                    bind: Some("draftGroupMembers".into()),
                    obscure: false,
                },
            ],
        ),
        submit_label: Some("Save".into()),
        submit_action: Some(UiActionSpec::remote("save_group").with_send_keys([
            "draftGroupIsEdit",
            "draftGroupName",
            "draftGroupMembers",
            "draftGroupSystem",
            "origGroupMembers",
        ])),
        destructive: false,
    };

    UiSpec::new(root)
        .state("unsupported", false)
        .state("currentUser", "users")
        .state("summaryText", "")
        .state("subject", "users")
        .state("search", "")
        .state("userFilter", "all")
        .state("groupFilter", "all")
        .state("users", json!([]))
        .state("groups", json!([]))
        .state("systemUsersSubtitle", "")
        .state("systemGroupsSubtitle", "")
        // User detail state
        .state("detailUserName", "")
        .state("detailUserSubtitle", "")
        .state("detailUserUid", "")
        .state("detailUserPrimaryGroup", "")
        .state("detailUserExtraGroups", "")
        .state("detailUserHome", "")
        .state("detailUserShell", "")
        .state("detailUserComment", "")
        .state("detailUserIsRoot", false)
        .state("detailUserDeletable", false)
        .state("detailSecurityVisible", false)
        .state("detailPasswordText", "")
        .state("detailSshKeysText", "")
        .state("detailSudoRule", "")
        .state("detailExpiresText", "")
        // Group detail state
        .state("detailGroupName", "")
        .state("detailGroupSubtitle", "")
        .state("detailGroupGid", "")
        .state("detailGroupSource", "")
        .state("detailGroupPrimaryMembers", "")
        .state("detailGroupMembers", "")
        .state("detailGroupIsRoot", false)
        .state("detailGroupEditable", false)
        .state("detailGroupDeletable", false)
        // Draft states
        .state("draftUserIsEdit", false)
        .state("draftUserName", "")
        .state("draftUserComment", "")
        .state("draftUserHome", "")
        .state("draftUserShell", "/bin/bash")
        .state("draftUserPrimaryGroup", "")
        .state("draftUserExtraGroups", "")
        .state("draftUserPassword", "")
        .state("draftUserCreateHome", true)
        .state("draftUserMoveHome", false)
        .state("draftUserSystem", false)
        .state("origUserComment", "")
        .state("origUserHome", "")
        .state("origUserShell", "")
        .state("origUserPrimaryGroup", "")
        .state("origUserExtraGroups", "")
        .state("deleteUserName", "")
        .state("deleteUserRemoveHome", false)
        .state("draftGroupIsEdit", false)
        .state("draftGroupName", "")
        .state("draftGroupMembers", "")
        .state("draftGroupSystem", false)
        .state("origGroupMembers", "")
        // Derived reactive pipelines (evaluated locally at 0ms in Riverpod / Svelte 5)
        .derived(UiDerived {
            id: "searchedUsers".into(),
            source: "users".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "search".into(),
                fields: vec![
                    "name".into(),
                    "uidBadge".into(),
                    "comment".into(),
                    "home".into(),
                    "shell".into(),
                    "extraGroupsCsv".into(),
                ],
            }],
        })
        .derived(UiDerived {
            id: "visibleUsers".into(),
            source: "searchedUsers".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: None,
                value_key: Some("userFilter".into()),
                ignore_values: vec!["all".into(), "disabled".into()],
            }, UiDerivedOp::FilterEq {
                field: "loginBucket".into(),
                value: None,
                value_key: Some("userFilter".into()),
                ignore_values: vec!["all".into(), "regular".into(), "system".into()],
            }],
        })
        .derived(UiDerived {
            id: "regularUsers".into(),
            source: "visibleUsers".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: Some("regular".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "systemUsers".into(),
            source: "visibleUsers".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: Some("system".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "visibleUsersCount".into(),
            source: "visibleUsers".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "regularUsersCount".into(),
            source: "regularUsers".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "systemUsersCount".into(),
            source: "systemUsers".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "searchedGroups".into(),
            source: "groups".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "search".into(),
                fields: vec![
                    "name".into(),
                    "gidBadge".into(),
                    "membersCsv".into(),
                    "primaryMembersCsv".into(),
                ],
            }],
        })
        .derived(UiDerived {
            id: "visibleGroups".into(),
            source: "searchedGroups".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: None,
                value_key: Some("groupFilter".into()),
                ignore_values: vec!["all".into()],
            }],
        })
        .derived(UiDerived {
            id: "regularGroups".into(),
            source: "visibleGroups".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: Some("regular".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "systemGroups".into(),
            source: "visibleGroups".into(),
            ops: vec![UiDerivedOp::FilterEq {
                field: "filterBucket".into(),
                value: Some("system".into()),
                value_key: None,
                ignore_values: Vec::new(),
            }],
        })
        .derived(UiDerived {
            id: "visibleGroupsCount".into(),
            source: "visibleGroups".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "regularGroupsCount".into(),
            source: "regularGroups".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "systemGroupsCount".into(),
            source: "systemGroups".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .page("user_detail", user_detail_page)
        .page("group_detail", group_detail_page)
        .sheet("user_editor", user_editor_sheet)
        .sheet("delete_user", delete_user_sheet)
        .sheet("group_editor", group_editor_sheet)
        .header_action(UiHeaderAction {
            id: "add_group".into(),
            label: pick_zh_tw(lang, "Add group", "添加用户组", "新增群組").into(),
            icon: "group_add".into(),
            action: UiActionSpec::open_sheet("group_editor")
                .with_set("draftGroupIsEdit", false)
                .with_set("draftGroupName", "")
                .with_set("draftGroupMembers", "")
                .with_set("draftGroupSystem", false),
        })
        .fab(UiFabSpec {
            label: pick_zh_tw(lang, "Add user", "添加用户", "新增使用者").into(),
            icon: "person_add".into(),
            action: UiActionSpec::open_sheet("user_editor")
                .with_set("draftUserIsEdit", false)
                .with_set("draftUserName", "")
                .with_set("draftUserComment", "")
                .with_set("draftUserHome", "")
                .with_set("draftUserShell", "/bin/bash")
                .with_set("draftUserPrimaryGroup", "")
                .with_set("draftUserExtraGroups", "")
                .with_set("draftUserPassword", "")
                .with_set("draftUserCreateHome", true)
                .with_set("draftUserMoveHome", false)
                .with_set("draftUserSystem", false),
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
        assert!(json.contains("\"user_detail\""));
        assert!(json.contains("\"group_detail\""));
        assert!(json.contains("\"user_editor\""));
        assert!(json.contains("\"group_editor\""));
        assert!(json.contains("\"delete_user\""));
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("系统账号"));
    }
}

#[cfg(target_arch = "wasm32")]
mod guest {
    wit_bindgen::generate!({
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        world: "serverbox:users/users",
        generate_all,
    });

    use crate::build_spec;
    use crate::model::{
        GroupDraft, LIST_SCRIPT, PasswordState, SystemGroup, SystemUser, UserCatalog, UserDraft,
        UserEditBaseline, UserError, create_command, delete_command, detail_script, edit_command,
        format_days_ymd, group_add_command, group_delete_command, group_edit_command,
        group_set_members_command, merge_group_edit, merge_user_edit, parse_csv_names,
        parse_detail, parse_list,
    };
    use exports::serverbox::users::api::Guest as ApiGuest;
    use exports::sbm::app::ui::Guest as UiGuest;
    use sbm::app::{root, shell};
    use sbm::app::types::Error;
    use sbm_plugin_sdk::{UiActionResult, UiEffect, UiNode, UiTone};
    use serde_json::{Value, json};

    struct UsersPlugin;

    fn map_user_err(err: UserError) -> Error {
        match err {
            UserError::UnsupportedOs => Error::Unavailable(err.message().into()),
            UserError::CurrentUserUnknown => Error::Internal(err.message().into()),
            _ => Error::InvalidArgument(err.message().into()),
        }
    }

    enum CatalogRead {
        Ok(UserCatalog),
        UnsupportedOs,
    }

    fn read_catalog() -> Result<CatalogRead, Error> {
        let out = shell::exec(LIST_SCRIPT, None)?;
        if out.status != 0 {
            let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
            return Err(Error::Internal(if stderr.is_empty() {
                format!("Failed to list users (exit {})", out.status)
            } else {
                stderr
            }));
        }
        let stdout = String::from_utf8_lossy(&out.stdout);
        match parse_list(&stdout) {
            Ok(cat) => Ok(CatalogRead::Ok(cat)),
            Err(UserError::UnsupportedOs) => Ok(CatalogRead::UnsupportedOs),
            Err(e) => Err(map_user_err(e)),
        }
    }

    fn finish_after_mutation(
        success_msg: String,
        close_sheet: bool,
        pop_page: bool,
        clear_password: bool,
    ) -> UiActionResult {
        let (mut out, toast_tone, toast_msg) = match load_snapshot() {
            Ok(snap) => (snap, UiTone::Success, success_msg),
            Err(err) => (
                UiActionResult::new(),
                UiTone::Warning,
                format!("{success_msg}, but refresh failed ({err:?}). Tap Refresh to reload."),
            ),
        };
        if clear_password {
            out = out.set("draftUserPassword", "");
        }
        if close_sheet {
            out = out.close_sheet();
        }
        if pop_page {
            out = out.effect(UiEffect::PopPage);
        }
        out.toast(toast_tone, toast_msg)
    }

    fn require_catalog() -> Result<UserCatalog, Error> {
        match read_catalog()? {
            CatalogRead::Ok(cat) => Ok(cat),
            CatalogRead::UnsupportedOs => Err(map_user_err(UserError::UnsupportedOs)),
        }
    }

    fn run_root_script(script: &str) -> Result<(), Error> {
        let out = root::exec(script)?;
        if out.status != 0 {
            let err = String::from_utf8_lossy(&out.stderr).trim().to_string();
            let fallback = String::from_utf8_lossy(&out.stdout).trim().to_string();
            let detail = if !err.is_empty() {
                err
            } else if !fallback.is_empty() {
                fallback
            } else {
                format!("Command exited with status {}", out.status)
            };
            return Err(Error::FailedPrecondition(detail));
        }
        Ok(())
    }

    fn user_row(user: &SystemUser, uid_min: u32) -> Value {
        let is_system = user.is_system(uid_min);
        let disabled = user.login_disabled();
        let tag = if user.is_root() {
            "Root"
        } else if user.is_admin() {
            "Admin"
        } else if disabled {
            "No login"
        } else {
            ""
        };
        let extra_csv = user.supplementary_groups.join(", ");
        let mut meta_parts = Vec::new();
        if let Some(pg) = &user.primary_group {
            meta_parts.push(pg.clone());
        }
        if !user.supplementary_groups.is_empty() {
            meta_parts.push(format!("+{}", user.supplementary_groups.len()));
        }
        if !user.comment.is_empty() {
            meta_parts.push(user.comment.clone());
        }
        json!({
            "name": user.name,
            "uid": user.uid,
            "uidBadge": format!("UID {}", user.uid),
            "comment": user.comment,
            "home": user.home,
            "shell": user.shell,
            "primaryGroup": user.primary_group.clone().unwrap_or_default(),
            "extraGroupsCsv": extra_csv,
            "subtitle": format!("{} · {}", user.home, user.shell),
            "tag": tag,
            "meta": meta_parts.join(" · "),
            "filterBucket": if is_system { "system" } else { "regular" },
            "loginBucket": if disabled { "disabled" } else { "enabled" },
        })
    }

    fn group_row(group: &SystemGroup, gid_min: u32) -> Value {
        let is_system = group.is_system(gid_min);
        let members_csv = group.members.join(", ");
        let primary_csv = group.primary_members.join(", ");
        let subtitle = if group.members.is_empty() {
            "No supplementary members".to_string()
        } else {
            group.members.join(", ")
        };
        let meta = if group.primary_members.is_empty() {
            String::new()
        } else {
            format!("Primary: {}", group.primary_members.join(", "))
        };
        let tag = if group.is_root() {
            "Root"
        } else if !group.local {
            "External"
        } else {
            ""
        };
        json!({
            "name": group.name,
            "gid": group.gid,
            "gidBadge": format!("GID {}", group.gid),
            "membersCsv": members_csv,
            "primaryMembersCsv": primary_csv,
            "subtitle": subtitle,
            "tag": tag,
            "meta": meta,
            "local": group.local,
            "filterBucket": if is_system { "system" } else { "regular" },
        })
    }

    fn build_snapshot(cat: &UserCatalog) -> UiActionResult {
        let user_rows: Vec<Value> = cat.users.iter().map(|u| user_row(u, cat.uid_min)).collect();
        let group_rows: Vec<Value> = cat.groups.iter().map(|g| group_row(g, cat.gid_min)).collect();
        let sys_users = cat.users.iter().filter(|u| u.is_system(cat.uid_min)).count();
        let sys_groups = cat.groups.iter().filter(|g| g.is_system(cat.gid_min)).count();
        let reg_users = cat.users.len().saturating_sub(sys_users);

        UiActionResult::new()
            .set("unsupported", false)
            .set("currentUser", cat.current_user.clone())
            .set(
                "summaryText",
                format!("{reg_users} regular · {} users · {} groups", cat.users.len(), cat.groups.len()),
            )
            .set("users", json!(user_rows))
            .set("groups", json!(group_rows))
            .set("systemUsersSubtitle", format!("{sys_users} accounts below UID {}", cat.uid_min))
            .set("systemGroupsSubtitle", format!("{sys_groups} groups below GID {}", cat.gid_min))
    }

    fn load_snapshot() -> Result<UiActionResult, Error> {
        match read_catalog()? {
            CatalogRead::Ok(cat) => Ok(build_snapshot(&cat)),
            CatalogRead::UnsupportedOs => Ok(UiActionResult::new().set("unsupported", true)),
        }
    }

    fn password_text(state: PasswordState, changed_days: Option<i64>) -> String {
        let label = match state {
            PasswordState::Set => "Set",
            PasswordState::Locked => "Locked",
            PasswordState::None => "No password",
        };
        match changed_days {
            Some(days) => format!("{label} · changed {}", format_days_ymd(days)),
            None => label.to_string(),
        }
    }

    impl ApiGuest for UsersPlugin {
        fn list_catalog() -> Result<String, Error> {
            let cat = require_catalog()?;
            serde_json::to_string(&cat).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl UiGuest for UsersPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(crate::Lang::from_tag(&sbm::app::host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload: String) -> Result<String, Error> {
            let args: Value = serde_json::from_str(&payload).unwrap_or_else(|_| json!({}));
            let res = match action_id.as_str() {
                "load" => load_snapshot()?,
                "inspect_user" => {
                    let name = args["name"].as_str().unwrap_or_default();
                    let cat = require_catalog()?;
                    let user = cat
                        .find(name)
                        .ok_or_else(|| Error::NotFound(format!("user '{name}' not found")))?;
                    let script = detail_script(user).map_err(map_user_err)?;
                    let detail = shell::exec(&script, None)
                        .ok()
                        .map(|o| parse_detail(&String::from_utf8_lossy(&o.stdout), &user.name));

                    let mut sub = Vec::new();
                    if user.is_root() {
                        sub.push("Superuser");
                    } else if user.is_system(cat.uid_min) {
                        sub.push("System");
                    }
                    sub.push(if user.login_disabled() { "No login" } else { "Login enabled" });

                    let primary_group = match &user.primary_group {
                        Some(pg) => format!("{pg} (GID {})", user.gid),
                        None => user.gid.to_string(),
                    };

                    let mut out = UiActionResult::new()
                        .set("detailUserName", user.name.clone())
                        .set("detailUserSubtitle", sub.join(" · "))
                        .set("detailUserUid", user.uid.to_string())
                        .set("detailUserPrimaryGroup", primary_group)
                        .set("detailUserExtraGroups", user.supplementary_groups.join(" · "))
                        .set("detailUserHome", user.home.clone())
                        .set("detailUserShell", user.shell.clone())
                        .set("detailUserComment", user.comment.clone())
                        .set("detailUserIsRoot", user.is_root())
                        .set(
                            "detailUserDeletable",
                            user.delete_refusal(Some(&cat.current_user)).is_none(),
                        )
                        .set("deleteUserName", user.name.clone());

                    if let Some(d) = detail.filter(|d| !d.is_empty()) {
                        let pw = d
                            .password_state
                            .map(|s| password_text(s, d.password_changed_days))
                            .unwrap_or_default();
                        let keys = d
                            .ssh_key_types
                            .map(|k| {
                                let total = d.ssh_key_count.unwrap_or(k.len());
                                if total == 0 {
                                    "0".to_string()
                                } else {
                                    format!("{total} ({})", k.join(", "))
                                }
                            })
                            .unwrap_or_default();
                        let expires = if d.never_expires {
                            "Never".to_string()
                        } else if let Some(days) = d.expires_days {
                            format_days_ymd(days)
                        } else {
                            String::new()
                        };
                        out = out
                            .set("detailSecurityVisible", true)
                            .set("detailPasswordText", pw)
                            .set("detailSshKeysText", keys)
                            .set("detailSudoRule", d.sudo_rule.unwrap_or_default())
                            .set("detailExpiresText", expires);
                    } else {
                        out = out
                            .set("detailSecurityVisible", false)
                            .set("detailPasswordText", "")
                            .set("detailSshKeysText", "")
                            .set("detailSudoRule", "")
                            .set("detailExpiresText", "");
                    }
                    out.effect(UiEffect::PushPage { page: "user_detail".into() })
                }
                "inspect_group" => {
                    let name = args["name"].as_str().unwrap_or_default();
                    let cat = require_catalog()?;
                    let group = cat
                        .find_group(name)
                        .ok_or_else(|| Error::NotFound(format!("group '{name}' not found")))?;
                    let mut sub = Vec::new();
                    if group.is_system(cat.gid_min) && !group.is_root() {
                        sub.push("System".to_string());
                    }
                    sub.push(format!("GID {}", group.gid));

                    UiActionResult::new()
                        .set("detailGroupName", group.name.clone())
                        .set("detailGroupSubtitle", sub.join(" · "))
                        .set("detailGroupGid", group.gid.to_string())
                        .set("detailGroupSource", if group.local { "Local (/etc/group)" } else { "External (NSS)" })
                        .set("detailGroupPrimaryMembers", group.primary_members.join(" · "))
                        .set(
                            "detailGroupMembers",
                            if group.members.is_empty() {
                                "—".to_string()
                            } else {
                                group.members.join(" · ")
                            },
                        )
                        .set("detailGroupIsRoot", group.is_root())
                        .set("detailGroupEditable", group.local)
                        .set("detailGroupDeletable", group.delete_refusal().is_none())
                        .effect(UiEffect::PushPage { page: "group_detail".into() })
                }
                "prepare_edit_user" => {
                    let name = args["detailUserName"].as_str().unwrap_or_default();
                    let cat = require_catalog()?;
                    let user = cat
                        .find(name)
                        .ok_or_else(|| Error::NotFound(format!("user '{name}' not found")))?;
                    let pg = user.primary_group.clone().unwrap_or_default();
                    let extra = user.supplementary_groups.join(", ");
                    UiActionResult::new()
                        .set("draftUserIsEdit", true)
                        .set("draftUserName", user.name.clone())
                        .set("draftUserComment", user.comment.clone())
                        .set("draftUserHome", user.home.clone())
                        .set("draftUserShell", user.shell.clone())
                        .set("draftUserPrimaryGroup", pg.clone())
                        .set("draftUserExtraGroups", extra.clone())
                        .set("origUserComment", user.comment.clone())
                        .set("origUserHome", user.home.clone())
                        .set("origUserShell", user.shell.clone())
                        .set("origUserPrimaryGroup", pg)
                        .set("origUserExtraGroups", extra)
                        .set("draftUserPassword", "")
                        .set("draftUserMoveHome", false)
                        .set("draftUserCreateHome", true)
                        .set("draftUserSystem", false)
                        .effect(UiEffect::OpenSheet { sheet: "user_editor".into() })
                }
                "prepare_edit_group" => {
                    let name = args["detailGroupName"].as_str().unwrap_or_default();
                    let cat = require_catalog()?;
                    let group = cat
                        .find_group(name)
                        .ok_or_else(|| Error::NotFound(format!("group '{name}' not found")))?;
                    if !group.local {
                        return Err(map_user_err(UserError::GroupNotLocal));
                    }
                    let members = group.members.join(", ");
                    UiActionResult::new()
                        .set("draftGroupIsEdit", true)
                        .set("draftGroupName", group.name.clone())
                        .set("draftGroupMembers", members.clone())
                        .set("origGroupMembers", members)
                        .set("draftGroupSystem", false)
                        .effect(UiEffect::OpenSheet { sheet: "group_editor".into() })
                }
                "save_user" => {
                    let is_edit = args["draftUserIsEdit"].as_bool().unwrap_or(false);
                    let pw_raw = args["draftUserPassword"].as_str().unwrap_or_default();
                    let draft = UserDraft {
                        name: args["draftUserName"].as_str().unwrap_or_default().trim().into(),
                        comment: args["draftUserComment"].as_str().unwrap_or_default().into(),
                        home: args["draftUserHome"].as_str().unwrap_or_default().trim().into(),
                        shell: args["draftUserShell"].as_str().unwrap_or_default().trim().into(),
                        primary_group: args["draftUserPrimaryGroup"]
                            .as_str()
                            .unwrap_or_default()
                            .trim()
                            .into(),
                        supplementary_groups: parse_csv_names(
                            args["draftUserExtraGroups"].as_str().unwrap_or_default(),
                        ),
                        create_home: args["draftUserCreateHome"].as_bool().unwrap_or(true),
                        move_home: args["draftUserMoveHome"].as_bool().unwrap_or(false),
                        system: args["draftUserSystem"].as_bool().unwrap_or(false),
                        password: if pw_raw.is_empty() { None } else { Some(pw_raw.to_string()) },
                    };
                    let cmd = if is_edit {
                        let cat = require_catalog()?;
                        let orig = cat.find(&draft.name).ok_or_else(|| {
                            Error::NotFound(format!("user '{}' not found", draft.name))
                        })?;
                        let baseline = UserEditBaseline {
                            comment: args["origUserComment"].as_str().unwrap_or_default().into(),
                            home: args["origUserHome"].as_str().unwrap_or_default().trim().into(),
                            shell: args["origUserShell"].as_str().unwrap_or_default().trim().into(),
                            primary_group: args["origUserPrimaryGroup"]
                                .as_str()
                                .unwrap_or_default()
                                .trim()
                                .into(),
                            supplementary_groups: parse_csv_names(
                                args["origUserExtraGroups"].as_str().unwrap_or_default(),
                            ),
                        };
                        let merged = merge_user_edit(orig, &baseline, &draft);
                        edit_command(orig, &merged).map_err(map_user_err)?
                    } else {
                        create_command(&draft).map_err(map_user_err)?
                    };
                    run_root_script(&cmd)?;
                    finish_after_mutation(
                        if is_edit {
                            format!("Updated account '{}'", draft.name)
                        } else {
                            format!("Created account '{}'", draft.name)
                        },
                        true,
                        is_edit,
                        true,
                    )
                }
                "delete_user" => {
                    let name = args["deleteUserName"]
                        .as_str()
                        .filter(|s| !s.is_empty())
                        .or_else(|| args["detailUserName"].as_str())
                        .unwrap_or_default();
                    let remove_home = args["deleteUserRemoveHome"].as_bool().unwrap_or(false);
                    let cat = require_catalog()?;
                    let user = cat
                        .find(name)
                        .ok_or_else(|| Error::NotFound(format!("user '{name}' not found")))?;
                    if let Some(refusal) = user.delete_refusal(Some(&cat.current_user)) {
                        return Err(map_user_err(refusal));
                    }
                    let cmd = delete_command(user, remove_home).map_err(map_user_err)?;
                    run_root_script(&cmd)?;
                    finish_after_mutation(format!("Deleted account '{name}'"), true, true, false)
                }
                "save_group" => {
                    let is_edit = args["draftGroupIsEdit"].as_bool().unwrap_or(false);
                    let draft = GroupDraft {
                        name: args["draftGroupName"].as_str().unwrap_or_default().trim().into(),
                        members: parse_csv_names(
                            args["draftGroupMembers"].as_str().unwrap_or_default(),
                        ),
                        system: args["draftGroupSystem"].as_bool().unwrap_or(false),
                    };
                    let cat = require_catalog()?;
                    let accounts = cat.account_names();
                    if is_edit {
                        let orig = cat.find_group(&draft.name).ok_or_else(|| {
                            Error::NotFound(format!("group '{}' not found", draft.name))
                        })?;
                        let baseline_members = parse_csv_names(
                            args["origGroupMembers"].as_str().unwrap_or_default(),
                        );
                        let merged = merge_group_edit(orig, &baseline_members, &draft);
                        let cmd =
                            group_edit_command(orig, &merged, &accounts).map_err(map_user_err)?;
                        run_root_script(&cmd)?;
                        finish_after_mutation(
                            format!("Updated group '{}'", draft.name),
                            true,
                            true,
                            false,
                        )
                    } else {
                        let add_cmd =
                            group_add_command(&draft, &accounts).map_err(map_user_err)?;
                        run_root_script(&add_cmd)?;
                        if !draft.members.is_empty() {
                            let members_cmd =
                                group_set_members_command(&draft.name, &draft.members)
                                    .map_err(map_user_err)?;
                            if let Err(err) = run_root_script(&members_cmd) {
                                // Group was already created; switch sheet into edit mode so
                                // retrying Save applies members without failing on groupadd.
                                let base = load_snapshot().unwrap_or_default();
                                return base
                                    .set("draftGroupIsEdit", true)
                                    .set("origGroupMembers", "")
                                    .toast(
                                        UiTone::Warning,
                                        format!(
                                            "Created group '{}', but setting members failed ({err:?}). Retry Save to apply members.",
                                            draft.name
                                        ),
                                    )
                                    .to_json()
                                    .map_err(|e| Error::Internal(e.to_string()));
                            }
                        }
                        finish_after_mutation(
                            format!("Created group '{}'", draft.name),
                            true,
                            false,
                            false,
                        )
                    }
                }
                "delete_group" => {
                    let name = args["name"]
                        .as_str()
                        .filter(|s| !s.is_empty())
                        .or_else(|| args["detailGroupName"].as_str())
                        .unwrap_or_default();
                    let cat = require_catalog()?;
                    let group = cat
                        .find_group(name)
                        .ok_or_else(|| Error::NotFound(format!("group '{name}' not found")))?;
                    let cmd = group_delete_command(group).map_err(map_user_err)?;
                    run_root_script(&cmd)?;
                    finish_after_mutation(format!("Deleted group '{name}'"), false, true, false)
                }
                other => return Err(Error::InvalidArgument(format!("unknown action: {other}"))),
            };
            res.to_json().map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let lang = crate::Lang::from_tag(&sbm::app::host::locale());
            let node = match read_catalog() {
                Ok(CatalogRead::Ok(cat)) => {
                    let regular = cat.users.iter().filter(|u| !u.is_system(cat.uid_min)).count();
                    let admins = cat.users.iter().filter(|u| u.is_admin()).count();
                    UiNode::column(
                        6.0,
                        vec![UiNode::Grid {
                            columns: 3,
                            spacing: Some(8.0),
                            children: vec![
                                UiNode::Stat {
                                    label: crate::pick_zh_tw(lang, "Regular", "普通", "一般").into(),
                                    value: regular.to_string(),
                                    value_key: None,
                                    delta: None,
                                    delta_key: None,
                                    tone: Some(UiTone::Primary),
                                },
                                UiNode::Stat {
                                    label: crate::pick_zh_tw(lang, "Admins", "管理员", "管理員").into(),
                                    value: admins.to_string(),
                                    value_key: None,
                                    delta: None,
                                    delta_key: None,
                                    tone: Some(UiTone::Warning),
                                },
                                UiNode::Stat {
                                    label: crate::pick_zh_tw(lang, "Groups", "用户组", "群組").into(),
                                    value: cat.groups.len().to_string(),
                                    value_key: None,
                                    delta: None,
                                    delta_key: None,
                                    tone: Some(UiTone::Neutral),
                                },
                            ],
                        }],
                    )
                }
                Ok(CatalogRead::UnsupportedOs) => UiNode::Hidden,
                Err(e) => return Err(e),
            };
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(UsersPlugin);
}
