//! Standalone `serverbox.shares` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency: SMB (Samba) & NFS probing, config rendering, atomic rollback
//! scripts, Samba password management, active connections, and reactive UI live
//! entirely inside this `wasm32-wasip2` plugin.

pub mod model;

#[cfg(target_arch = "wasm32")]
use model::{
    EXIT_NOT_A_FOLDER, EXIT_REFUSED, NfsExport, ProbeOutcome, SmbShare, format_clients_for_input,
    parse_client_input,
};
use model::{Connections, Shares};
#[cfg(target_arch = "wasm32")]
use sbm_plugin_sdk::UiEffect;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiConfirmSpec, UiDerived, UiDerivedOp, UiHeaderAction,
    UiItemMenuAction, UiNode, UiOption, UiSheetSpec, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

fn patch_from(obj: Value) -> UiActionResult {
    UiActionResult::from_object(obj)
}

pub use sbm_plugin_sdk::text::truncate_utf8_unicode_ellipsis as truncate_utf8;

pub fn build_spec(lang: Lang) -> UiSpec {
    let smb_tab = UiNode::column(
        10.0,
        vec![
            UiNode::Cond {
                key: "hasSmb".into(),
                equals: Some(json!("missing")),
                truthy: None,
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(lang, "Samba not installed", "未安装 Samba", "未安裝 Samba").into(),
                    subtitle: Some(pick_zh_tw(lang, "Samba (smbd) is not installed on this host.", "此主机未安装 Samba (smbd)。", "此主機未安裝 Samba (smbd)。").into()),
                    subtitle_key: None,
                    icon: Some("folder".into()),
                    action_label: Some(pick_zh_tw(lang, "Install", "安装", "安裝").into()),
                    action: Some(UiActionSpec::remote("install").with_arg("nfs", false)),
                }],
                otherwise: vec![
                    UiNode::Cond {
                        key: "hasSmb".into(),
                        equals: Some(json!("ready")),
                        truthy: None,
                        then: vec![UiNode::row(
                            8.0,
                            vec![
                                UiNode::Button {
                                    id: "smb_add_btn".into(),
                                    label: pick_zh_tw(lang, "Add SMB share", "添加 SMB 共享", "新增 SMB 共用").into(),
                                    icon: Some("add".into()),
                                    primary: true,
                                    destructive: false,
                                    disabled: false,
                                    disabled_key: None,
                                    action: Some(
                                        UiActionSpec::remote("open_smb_editor")
                                            .with_arg("isNew", true)
                                            .with_send_keys(["sharesJson"]),
                                    ),
                                },
                                UiNode::Button {
                                    id: "smb_pw_btn".into(),
                                    label: pick_zh_tw(lang, "Samba password", "Samba 密码", "Samba 密碼").into(),
                                    icon: Some("key".into()),
                                    primary: false,
                                    destructive: false,
                                    disabled: false,
                                    disabled_key: None,
                                    action: Some(
                                        UiActionSpec::remote("open_smb_password")
                                            .with_send_keys(["sharesJson"]),
                                    ),
                                },
                            ],
                        )],
                        otherwise: vec![],
                    },
                    UiNode::SearchBar {
                        id: "smb_search".into(),
                        bind: "query".into(),
                        placeholder: Some(pick_zh_tw(lang, "Filter SMB shares by name or path...", "按名称或路径筛选 SMB 共享...", "依名稱或路徑篩選 SMB 共用...").into()),
                    },
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "SMB Shares", "SMB 共享", "SMB 共用").into(),
                        count_key: Some("filteredSmbCount".into()),
                    },
                    UiNode::ItemList {
                        id: "smb_list".into(),
                        items_key: "filteredSmb".into(),
                        item_key: "name".into(),
                        title_field: "name".into(),
                        subtitle_field: Some("subtitle".into()),
                        subtitle_prefix: None,
                        subtitle_monospace: true,
                        badge_field: Some("badge".into()),
                        tag_field: Some("tag".into()),
                        meta_field: Some("meta".into()),
                        enabled_field: None,
                        toggle_action: None,
                        row_action: Some(
                            UiActionSpec::remote("open_smb_editor")
                                .with_arg("isNew", false)
                                .with_from_row("name", "name")
                                .with_send_keys(["sharesJson"]),
                        ),
                        menu_actions: vec![
                            UiItemMenuAction {
                                label: pick_zh_tw(lang, "Edit / Inspect", "编辑 / 详情", "編輯 / 詳情").into(),
                                icon: Some("edit".into()),
                                destructive: false,
                                action: UiActionSpec::remote("open_smb_editor")
                                    .with_arg("isNew", false)
                                    .with_from_row("name", "name")
                                    .with_send_keys(["sharesJson"]),
                            },
                            UiItemMenuAction {
                                label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
                                icon: Some("delete".into()),
                                destructive: true,
                                action: UiActionSpec::remote("delete_smb")
                                    .with_from_row("name", "name")
                                    .with_confirm(UiConfirmSpec {
                                        title: pick_zh_tw(lang, "Delete SMB share?", "删除 SMB 共享？", "刪除 SMB 共用？").into(),
                                        message: pick_zh_tw(
                                            lang,
                                            "Removes this ServerBox-managed Samba share and reloads smbd. Files on disk are not deleted.",
                                            "移除此由 ServerBox 管理的 Samba 共享并重载 smbd，不会删除磁盘上的文件。",
                                            "移除此由 ServerBox 管理的 Samba 共用並重載 smbd，不會刪除磁碟上的檔案。",
                                        ).into(),
                                        confirm_label: Some(pick_zh_tw(lang, "Delete", "删除", "刪除").into()),
                                        destructive: true,
                                    }),
                            },
                        ],
                        empty_text: Some(pick_zh_tw(lang, "No SMB shares configured", "尚未配置 SMB 共享", "尚未設定 SMB 共用").into()),
                        empty_icon: Some("folder".into()),
                    },
                ],
            },
        ],
    );

    let nfs_tab = UiNode::column(
        10.0,
        vec![
            UiNode::Cond {
                key: "hasNfs".into(),
                equals: Some(json!("missing")),
                truthy: None,
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(lang, "NFS server not installed", "未安装 NFS 服务端", "未安裝 NFS 伺服端").into(),
                    subtitle: Some(pick_zh_tw(lang, "NFS server (exportfs) is not installed on this host.", "此主机未安装 NFS 服务端 (exportfs)。", "此主機未安裝 NFS 伺服端 (exportfs)。").into()),
                    subtitle_key: None,
                    icon: Some("folder".into()),
                    action_label: Some(pick_zh_tw(lang, "Install", "安装", "安裝").into()),
                    action: Some(UiActionSpec::remote("install").with_arg("nfs", true)),
                }],
                otherwise: vec![
                    UiNode::Cond {
                        key: "hasNfs".into(),
                        equals: Some(json!("ready")),
                        truthy: None,
                        then: vec![UiNode::row(
                            8.0,
                            vec![UiNode::Button {
                                id: "nfs_add_btn".into(),
                                label: pick_zh_tw(lang, "Add NFS export", "添加 NFS 导出", "新增 NFS 匯出").into(),
                                icon: Some("add".into()),
                                primary: true,
                                destructive: false,
                                disabled: false,
                                disabled_key: None,
                                action: Some(
                                    UiActionSpec::remote("open_nfs_editor")
                                        .with_arg("isNew", true)
                                        .with_send_keys(["sharesJson"]),
                                ),
                            }],
                        )],
                        otherwise: vec![],
                    },
                    UiNode::SearchBar {
                        id: "nfs_search".into(),
                        bind: "query".into(),
                        placeholder: Some(pick_zh_tw(lang, "Filter NFS exports by path or client...", "按路径或客户端筛选 NFS 导出...", "依路徑或用戶端篩選 NFS 匯出...").into()),
                    },
                    UiNode::SectionHeader {
                        label: pick_zh_tw(lang, "NFS Exports", "NFS 导出", "NFS 匯出").into(),
                        count_key: Some("filteredNfsCount".into()),
                    },
                    UiNode::ItemList {
                        id: "nfs_list".into(),
                        items_key: "filteredNfs".into(),
                        item_key: "path".into(),
                        title_field: "path".into(),
                        subtitle_field: Some("subtitle".into()),
                        subtitle_prefix: None,
                        subtitle_monospace: true,
                        badge_field: Some("badge".into()),
                        tag_field: Some("tag".into()),
                        meta_field: Some("meta".into()),
                        enabled_field: None,
                        toggle_action: None,
                        row_action: Some(
                            UiActionSpec::remote("open_nfs_editor")
                                .with_arg("isNew", false)
                                .with_from_row("path", "path")
                                .with_send_keys(["sharesJson"]),
                        ),
                        menu_actions: vec![
                            UiItemMenuAction {
                                label: pick_zh_tw(lang, "Edit / Inspect", "编辑 / 详情", "編輯 / 詳情").into(),
                                icon: Some("edit".into()),
                                destructive: false,
                                action: UiActionSpec::remote("open_nfs_editor")
                                    .with_arg("isNew", false)
                                    .with_from_row("path", "path")
                                    .with_send_keys(["sharesJson"]),
                            },
                            UiItemMenuAction {
                                label: pick_zh_tw(lang, "Delete", "删除", "刪除").into(),
                                icon: Some("delete".into()),
                                destructive: true,
                                action: UiActionSpec::remote("delete_nfs")
                                    .with_from_row("path", "path")
                                    .with_confirm(UiConfirmSpec {
                                        title: pick_zh_tw(lang, "Delete NFS export?", "删除 NFS 导出？", "刪除 NFS 匯出？").into(),
                                        message: pick_zh_tw(
                                            lang,
                                            "Removes this ServerBox-managed NFS export and runs exportfs -ra. Files on disk are not deleted.",
                                            "移除此由 ServerBox 管理的 NFS 导出并运行 exportfs -ra，不会删除磁盘上的文件。",
                                            "移除此由 ServerBox 管理的 NFS 匯出並執行 exportfs -ra，不會刪除磁碟上的檔案。",
                                        ).into(),
                                        confirm_label: Some(pick_zh_tw(lang, "Delete", "删除", "刪除").into()),
                                        destructive: true,
                                    }),
                            },
                        ],
                        empty_text: Some(pick_zh_tw(lang, "No NFS exports configured", "尚未配置 NFS 导出", "尚未設定 NFS 匯出").into()),
                        empty_icon: Some("folder".into()),
                    },
                ],
            },
        ],
    );

    let connections_tab = UiNode::column(
        10.0,
        vec![
            UiNode::row(
                8.0,
                vec![UiNode::Button {
                    id: "load_conn_btn".into(),
                    label: pick_zh_tw(lang, "Refresh connections (root)", "刷新连接 (root)", "重新整理連線 (root)").into(),
                    icon: Some("refresh".into()),
                    primary: false,
                    destructive: false,
                    disabled: false,
                    disabled_key: None,
                    action: Some(UiActionSpec::remote("load_connections")),
                }],
            ),
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "SMB Sessions", "SMB 会话", "SMB 工作階段").into(),
                count_key: Some("smbConnCount".into()),
            },
            UiNode::ItemList {
                id: "smb_conn_list".into(),
                items_key: "smbConnections".into(),
                item_key: "key".into(),
                title_field: "share".into(),
                subtitle_field: Some("subtitle".into()),
                subtitle_prefix: None,
                subtitle_monospace: true,
                badge_field: Some("user".into()),
                tag_field: None,
                meta_field: Some("since".into()),
                enabled_field: None,
                toggle_action: None,
                row_action: None,
                menu_actions: vec![],
                empty_text: Some(pick_zh_tw(lang, "No active SMB sessions", "暂无活跃 SMB 会话", "暫無作用中 SMB 工作階段").into()),
                empty_icon: Some("folder".into()),
            },
            UiNode::SectionHeader {
                label: pick_zh_tw(lang, "NFS Clients", "NFS 客户端", "NFS 用戶端").into(),
                count_key: Some("nfsConnCount".into()),
            },
            UiNode::ItemList {
                id: "nfs_conn_list".into(),
                items_key: "nfsConnections".into(),
                item_key: "host".into(),
                title_field: "host".into(),
                subtitle_field: None,
                subtitle_prefix: None,
                subtitle_monospace: true,
                badge_field: Some("badge".into()),
                tag_field: None,
                meta_field: None,
                enabled_field: None,
                toggle_action: None,
                row_action: None,
                menu_actions: vec![],
                empty_text: Some(pick_zh_tw(lang, "No active NFS clients", "暂无活跃 NFS 客户端", "暫無作用中 NFS 用戶端").into()),
                empty_icon: Some("network".into()),
            },
        ],
    );

    let root = UiNode::column(
        12.0,
        vec![
            UiNode::Grid {
                columns: 3,
                spacing: Some(8.0),
                children: vec![
                    UiNode::Stat {
                        label: "SMB".into(),
                        value: String::new(),
                        value_key: Some("smbCountText".into()),
                        delta: None,
                        delta_key: Some("smbStatusText".into()),
                        tone: None,
                    },
                    UiNode::Stat {
                        label: "NFS".into(),
                        value: String::new(),
                        value_key: Some("nfsCountText".into()),
                        delta: None,
                        delta_key: Some("nfsStatusText".into()),
                        tone: None,
                    },
                    UiNode::Stat {
                        label: pick_zh_tw(lang, "Connections", "连接", "連線").into(),
                        value: String::new(),
                        value_key: Some("connCountText".into()),
                        delta: None,
                        delta_key: Some("connDeltaText".into()),
                        tone: None,
                    },
                ],
            },
            UiNode::Cond {
                key: "unsupportedText".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(lang, "Unavailable", "不可用", "無法使用").into(),
                    subtitle: None,
                    subtitle_key: Some("unsupportedText".into()),
                    icon: Some("folder".into()),
                    action_label: None,
                    action: None,
                }],
                otherwise: vec![
                    UiNode::Tabs {
                        id: "shares_tabs".into(),
                        selected: "smb".into(),
                        bind: Some("tab".into()),
                        options: vec![
                            UiOption::new("smb", "SMB"),
                            UiOption::new("nfs", "NFS"),
                            UiOption::new("connections", pick_zh_tw(lang, "Connections", "连接", "連線")),
                        ],
                        action: None,
                    },
                    UiNode::Cond {
                        key: "tab".into(),
                        equals: Some(json!("smb")),
                        truthy: None,
                        then: vec![smb_tab],
                        otherwise: vec![],
                    },
                    UiNode::Cond {
                        key: "tab".into(),
                        equals: Some(json!("nfs")),
                        truthy: None,
                        then: vec![nfs_tab],
                        otherwise: vec![],
                    },
                    UiNode::Cond {
                        key: "tab".into(),
                        equals: Some(json!("connections")),
                        truthy: None,
                        then: vec![connections_tab],
                        otherwise: vec![],
                    },
                ],
            },
        ],
    );

    let smb_editor_sheet = UiSheetSpec {
        title: "{{editorTitle}}".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Cond {
                    key: "editorReadOnly".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("info".into()),
                        label: "EXTERNAL".into(),
                        title: "Defined outside /etc/samba/serverbox.conf (read-only)".into(),
                        title_key: None,
                        trailing: None,
                        trailing_key: None,
                        monospace: false,
                        tone: Some(UiTone::Neutral),
                        action: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Input {
                    id: "smb_name_in".into(),
                    label: Some("Share name".into()),
                    placeholder: Some("e.g. media".into()),
                    value: String::new(),
                    bind: Some("smbName".into()),
                    obscure: false,
                },
                UiNode::Input {
                    id: "smb_path_in".into(),
                    label: Some("Folder path".into()),
                    placeholder: Some("/mnt/data".into()),
                    value: String::new(),
                    bind: Some("smbPath".into()),
                    obscure: false,
                },
                UiNode::Cond {
                    key: "foldersHint".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("foldersHint".into()),
                        style: Some("caption".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Input {
                    id: "smb_comment_in".into(),
                    label: Some("Description (optional)".into()),
                    placeholder: Some("Short description".into()),
                    value: String::new(),
                    bind: Some("smbComment".into()),
                    obscure: false,
                },
                UiNode::Switch {
                    id: "smb_ro_sw".into(),
                    label: "Read-only".into(),
                    subtitle: None,
                    value: false,
                    bind: Some("smbReadOnly".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "smb_guest_sw".into(),
                    label: "Allow guest access".into(),
                    subtitle: None,
                    value: false,
                    bind: Some("smbGuest".into()),
                    action: None,
                },
                UiNode::Input {
                    id: "smb_users_in".into(),
                    label: Some("Allowed users (space/comma separated, blank = all)".into()),
                    placeholder: Some("e.g. alice bob".into()),
                    value: String::new(),
                    bind: Some("smbUsers".into()),
                    obscure: false,
                },
                UiNode::Cond {
                    key: "accountsHint".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("accountsHint".into()),
                        style: Some("caption".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Switch {
                    id: "smb_tm_sw".into(),
                    label: "Time Machine (macOS)".into(),
                    subtitle: Some("Enables Samba fruit VFS modules".into()),
                    value: false,
                    bind: Some("smbTimeMachine".into()),
                    action: None,
                },
                UiNode::Switch {
                    id: "smb_recycle_sw".into(),
                    label: "Recycle bin (.recycle)".into(),
                    subtitle: Some("Moves deleted files into .recycle".into()),
                    value: false,
                    bind: Some("smbRecycle".into()),
                    action: None,
                },
            ],
        ),
        submit_label: Some("Save SMB share".into()),
        submit_action: Some(UiActionSpec::remote("save_smb").with_send_keys([
            "editorReadOnly",
            "editorOriginalKey",
            "smbName",
            "smbPath",
            "smbComment",
            "smbReadOnly",
            "smbGuest",
            "smbUsers",
            "smbTimeMachine",
            "smbRecycle",
            "sharesJson",
        ])),
        destructive: false,
    };

    let nfs_editor_sheet = UiSheetSpec {
        title: "{{editorTitle}}".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Cond {
                    key: "editorReadOnly".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Banner {
                        icon: Some("info".into()),
                        label: "EXTERNAL".into(),
                        title: "Defined outside /etc/exports.d/serverbox.exports (read-only)".into(),
                        title_key: None,
                        trailing: None,
                        trailing_key: None,
                        monospace: false,
                        tone: Some(UiTone::Neutral),
                        action: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Input {
                    id: "nfs_path_in".into(),
                    label: Some("Export folder path".into()),
                    placeholder: Some("/mnt/data".into()),
                    value: String::new(),
                    bind: Some("nfsPath".into()),
                    obscure: false,
                },
                UiNode::Cond {
                    key: "foldersHint".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("foldersHint".into()),
                        style: Some("caption".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Input {
                    id: "nfs_clients_in".into(),
                    label: Some("Clients (space-separated: host or host(rw,root))".into()),
                    placeholder: Some("192.168.1.0/24(rw,root) *(ro,all)".into()),
                    value: String::new(),
                    bind: Some("nfsClients".into()),
                    obscure: false,
                },
                UiNode::Switch {
                    id: "nfs_ro_sw".into(),
                    label: "Default read-only (for plain hosts)".into(),
                    subtitle: None,
                    value: false,
                    bind: Some("nfsDefaultRo".into()),
                    action: None,
                },
                UiNode::Select {
                    id: "nfs_squash_sel".into(),
                    label: Some("Default squash (for plain hosts)".into()),
                    value: "root".into(),
                    bind: Some("nfsDefaultSquash".into()),
                    options: vec![
                        UiOption::new("root", "root_squash (default)"),
                        UiOption::new("all", "all_squash"),
                        UiOption::new("none", "no_root_squash"),
                    ],
                    action: None,
                },
            ],
        ),
        submit_label: Some("Save NFS export".into()),
        submit_action: Some(UiActionSpec::remote("save_nfs").with_send_keys([
            "editorReadOnly",
            "editorOriginalKey",
            "nfsPath",
            "nfsClients",
            "nfsDefaultRo",
            "nfsDefaultSquash",
            "sharesJson",
        ])),
        destructive: false,
    };

    let smb_password_sheet = UiSheetSpec {
        title: "Set Samba Password".into(),
        body: UiNode::column(
            10.0,
            vec![
                UiNode::Input {
                    id: "pw_user_in".into(),
                    label: Some("Linux account".into()),
                    placeholder: Some("e.g. alice".into()),
                    value: String::new(),
                    bind: Some("pwUser".into()),
                    obscure: false,
                },
                UiNode::Cond {
                    key: "accountsHint".into(),
                    equals: None,
                    truthy: Some(true),
                    then: vec![UiNode::Text {
                        text: String::new(),
                        text_key: Some("accountsHint".into()),
                        style: Some("caption".into()),
                        monospace: true,
                        tone: None,
                    }],
                    otherwise: vec![],
                },
                UiNode::Input {
                    id: "pw_pass_in".into(),
                    label: Some("New Samba password".into()),
                    placeholder: Some("Enter password".into()),
                    value: String::new(),
                    bind: Some("pwPass".into()),
                    obscure: true,
                },
                UiNode::Input {
                    id: "pw_confirm_in".into(),
                    label: Some("Confirm password".into()),
                    placeholder: Some("Re-enter password".into()),
                    value: String::new(),
                    bind: Some("pwConfirm".into()),
                    obscure: true,
                },
            ],
        ),
        submit_label: Some("Set password".into()),
        submit_action: Some(
            UiActionSpec::remote("set_smb_password").with_send_keys([
                "pwUser",
                "pwPass",
                "pwConfirm",
            ]),
        ),
        destructive: false,
    };

    UiSpec::new(root)
        .state("tab", json!("smb"))
        .state("query", json!(""))
        .state("unsupportedText", json!(""))
        .state("hasSmb", json!("loading"))
        .state("hasNfs", json!("loading"))
        .state("smbCountText", json!("0"))
        .state("smbStatusText", json!(""))
        .state("nfsCountText", json!("0"))
        .state("nfsStatusText", json!(""))
        .state("connCountText", json!("—"))
        .state("connDeltaText", json!("Tap to inspect"))
        .state("sharesJson", json!(""))
        .state("smbShares", json!([]))
        .state("nfsExports", json!([]))
        .state("smbConnections", json!([]))
        .state("nfsConnections", json!([]))
        .state("foldersHint", json!(""))
        .state("accountsHint", json!(""))
        .state("editorTitle", json!(""))
        .state("editorReadOnly", json!(false))
        .state("editorOriginalKey", json!(""))
        .state("smbName", json!(""))
        .state("smbPath", json!(""))
        .state("smbComment", json!(""))
        .state("smbReadOnly", json!(false))
        .state("smbGuest", json!(false))
        .state("smbUsers", json!(""))
        .state("smbTimeMachine", json!(false))
        .state("smbRecycle", json!(false))
        .state("nfsPath", json!(""))
        .state("nfsClients", json!(""))
        .state("nfsDefaultRo", json!(false))
        .state("nfsDefaultSquash", json!("root"))
        .state("pwUser", json!(""))
        .state("pwPass", json!(""))
        .state("pwConfirm", json!(""))
        .derived(UiDerived {
            id: "filteredSmb".into(),
            source: "smbShares".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "query".into(),
                fields: vec!["name".into(), "subtitle".into(), "tag".into()],
            }],
        })
        .derived(UiDerived {
            id: "filteredSmbCount".into(),
            source: "filteredSmb".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "filteredNfs".into(),
            source: "nfsExports".into(),
            ops: vec![UiDerivedOp::Search {
                query_key: "query".into(),
                fields: vec!["path".into(), "subtitle".into()],
            }],
        })
        .derived(UiDerived {
            id: "filteredNfsCount".into(),
            source: "filteredNfs".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "smbConnCount".into(),
            source: "smbConnections".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .derived(UiDerived {
            id: "nfsConnCount".into(),
            source: "nfsConnections".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .sheet("smb_editor", smb_editor_sheet)
        .sheet("nfs_editor", nfs_editor_sheet)
        .sheet("smb_password", smb_password_sheet)
        .header_action(UiHeaderAction {
            id: "refresh".into(),
            label: pick_zh_tw(lang, "Refresh", "刷新", "重新整理").into(),
            icon: "refresh".into(),
            action: UiActionSpec::remote("load"),
        })
        .init_action("load")
        .refresh_action("load")
}

pub fn build_shares_patch(shares: &Shares) -> UiActionResult {
    let smb_rows: Vec<Value> = shares
        .smb
        .iter()
        .map(|s| {
            let mut flags = Vec::new();
            flags.push(if s.read_only { "RO" } else { "RW" });
            if s.guest {
                flags.push("Guest");
            }
            if s.time_machine {
                flags.push("Time Machine");
            }
            if s.recycle {
                flags.push("Recycle");
            }
            let meta = if s.users.is_empty() {
                flags.join(" · ")
            } else {
                format!("{} · users: {}", flags.join(" · "), s.users.join(", "))
            };
            let subtitle = match &s.comment {
                Some(c) => format!("{} — {c}", s.path),
                None => s.path.clone(),
            };
            json!({
                "name": s.name,
                "subtitle": subtitle,
                "badge": if s.managed { "Managed" } else { "External" },
                "tag": if s.read_only { "RO" } else { "RW" },
                "meta": meta,
            })
        })
        .collect();

    let nfs_rows: Vec<Value> = shares
        .nfs
        .iter()
        .map(|e| {
            let summary = e
                .clients
                .iter()
                .map(|c| {
                    format!(
                        "{}({},{})",
                        c.host,
                        if c.read_only { "ro" } else { "rw" },
                        c.squash
                    )
                })
                .collect::<Vec<_>>()
                .join(" ");
            json!({
                "path": e.path,
                "subtitle": summary,
                "badge": if e.managed { "Managed" } else { "External" },
                "tag": format!("{} client(s)", e.clients.len()),
                "meta": "",
            })
        })
        .collect();

    let folders_hint = if shares.folders.is_empty() {
        String::new()
    } else {
        format!("Mounted folders: {}", shares.folders.join(", "))
    };
    let accounts_hint = if shares.accounts.is_empty() {
        String::new()
    } else {
        format!("Accounts: {}", shares.accounts.join(", "))
    };
    let shares_json = serde_json::to_string(shares).unwrap_or_default();

    let has_smb_tool = shares.has_tool("smbd") || shares.has_tool("testparm");
    let has_nfs_tool = shares.has_tool("exportfs");
    let smb_mode = if has_smb_tool {
        "ready"
    } else if shares.smb.is_empty() {
        "missing"
    } else {
        "readonly"
    };
    let nfs_mode = if has_nfs_tool {
        "ready"
    } else if shares.nfs.is_empty() {
        "missing"
    } else {
        "readonly"
    };

    patch_from(json!({
        "unsupportedText": "",
        "hasSmb": smb_mode,
        "hasNfs": nfs_mode,
        "smbCountText": shares.smb.len().to_string(),
        "smbStatusText": if shares.smb_active { "Running" } else { "Stopped" },
        "nfsCountText": shares.nfs.len().to_string(),
        "nfsStatusText": if shares.nfs_active { "Running" } else { "Stopped" },
        "sharesJson": shares_json,
        "smbShares": smb_rows,
        "nfsExports": nfs_rows,
        "foldersHint": folders_hint,
        "accountsHint": accounts_hint,
    }))
}

pub fn build_connections_patch(conn: &Connections) -> UiActionResult {
    let smb_rows: Vec<Value> = conn
        .smb
        .iter()
        .enumerate()
        .map(|(i, c)| {
            json!({
                "key": format!("{i}-{}-{}", c.share, c.machine),
                "share": c.share,
                "subtitle": c.machine,
                "user": c.user.clone().unwrap_or_else(|| "guest".into()),
                "since": c.since.clone().unwrap_or_default(),
            })
        })
        .collect();
    let nfs_rows: Vec<Value> = conn
        .nfs
        .iter()
        .map(|h| json!({ "host": h, "badge": "NFS" }))
        .collect();
    let total = conn.smb.len() + conn.nfs.len();
    patch_from(json!({
        "connCountText": total.to_string(),
        "connDeltaText": format!("{} SMB · {} NFS", conn.smb.len(), conn.nfs.len()),
        "smbConnections": smb_rows,
        "nfsConnections": nfs_rows,
    }))
}

#[cfg(target_arch = "wasm32")]
fn str_field<'a>(payload: &'a Value, key: &str) -> &'a str {
    payload.get(key).and_then(Value::as_str).unwrap_or("")
}

#[cfg(target_arch = "wasm32")]
fn bool_field(payload: &Value, key: &str) -> bool {
    payload.get(key).and_then(Value::as_bool).unwrap_or(false)
}

#[cfg(target_arch = "wasm32")]
fn parse_cached_shares(payload: &Value) -> Shares {
    serde_json::from_str::<Shares>(str_field(payload, "sharesJson")).unwrap_or_default()
}

#[cfg(target_arch = "wasm32")]
mod wasm_entry {
    use super::*;

    wit_bindgen::generate!({
        world: "serverbox:shares/shares@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::shares::{api, jobs};
    use exports::sbm::app::ui;
    use sbm::app::{job, root, shell, types::Error};

    struct SharesPlugin;

    struct CmdOut {
        stdout: String,
        stderr: String,
        code: i32,
    }

    fn exec_shell(cmd: &str) -> Result<CmdOut, Error> {
        let out = shell::exec(cmd, None)?;
        Ok(CmdOut {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            code: out.status,
        })
    }

    fn exec_root_shell(cmd: &str) -> Result<CmdOut, Error> {
        let out = root::exec(cmd)?;
        Ok(CmdOut {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            code: out.status,
        })
    }

    fn is_monitor_sudo_error(err: &Error) -> bool {
        matches!(err, Error::PermissionDenied(m) if sbm_plugin_sdk::is_monitor_sudo_denied(m))
    }

    fn probe_live() -> Result<ProbeOutcome, Error> {
        let out = exec_shell(model::READ_COMMAND)?;
        Ok(model::parse_probe(&out.stdout))
    }

    fn load_full_ui() -> Result<UiActionResult, Error> {
        match probe_live()? {
            ProbeOutcome::UnsupportedOs(os) => Ok(patch_from(json!({
                "unsupportedText": format!("File shares are only supported on Linux (detected: {os})."),
                "smbShares": [],
                "nfsExports": [],
            }))),
            ProbeOutcome::Ready(shares) => Ok(build_shares_patch(&shares)),
        }
    }

    fn run_write_script(script: &str, ok_msg: &str, close_sheet: bool) -> Result<UiActionResult, Error> {
        let out = match exec_root_shell(script) {
            Ok(o) => o,
            Err(err) if is_monitor_sudo_error(&err) => return Err(err),
            Err(err) => {
                return Ok(UiActionResult::new().toast(
                    UiTone::Danger,
                    truncate_utf8(&format!("Operation failed: {err:?}"), 512),
                ));
            }
        };
        if out.code != 0 {
            let msg = if out.code == EXIT_NOT_A_FOLDER {
                format!("Folder does not exist: {}", out.stderr.trim())
            } else if out.code == EXIT_REFUSED {
                "Configuration was refused; previous config restored".into()
            } else if !out.stderr.trim().is_empty() {
                out.stderr.trim().to_string()
            } else {
                format!("Command exited with code {}", out.code)
            };
            return Ok(UiActionResult::new().toast(UiTone::Danger, truncate_utf8(&msg, 512)));
        }
        let mut res = load_full_ui()?;
        if close_sheet {
            res = res.effect(UiEffect::CloseSheet);
        }
        Ok(res.toast(UiTone::Success, ok_msg))
    }

    impl api::Guest for SharesPlugin {
        fn get_shares() -> Result<String, Error> {
            match probe_live()? {
                ProbeOutcome::Ready(shares) => {
                    serde_json::to_string(&shares).map_err(|e| Error::Internal(e.to_string()))
                }
                ProbeOutcome::UnsupportedOs(os) => {
                    Err(Error::Unavailable(format!("shares require Linux (detected: {os})")))
                }
            }
        }

        fn get_connections() -> Result<String, Error> {
            let out = exec_root_shell(model::CONNECTIONS_COMMAND)?;
            let conn = model::parse_connections(&out.stdout);
            serde_json::to_string(&conn).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl jobs::Guest for SharesPlugin {
        fn install_samba() -> Result<i32, Error> {
            job::line("Installing Samba...");
            job::run_root(&model::install_script(false))
        }

        fn install_nfs() -> Result<i32, Error> {
            job::line("Installing NFS server...");
            job::run_root(&model::install_script(true))
        }
    }

    impl ui::Guest for SharesPlugin {
        fn spec() -> Result<String, Error> {
            build_spec(Lang::from_tag(&sbm::app::host::locale()))
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn action(action_id: String, payload_json: String) -> Result<String, Error> {
            let payload: Value =
                serde_json::from_str(&payload_json).unwrap_or(Value::Object(Default::default()));
            let result = match action_id.as_str() {
                "load" => load_full_ui()?,
                "install" => {
                    let nfs = bool_field(&payload, "nfs");
                    let (method, title) = if nfs {
                        ("installNfs", "Install NFS Server")
                    } else {
                        ("installSamba", "Install Samba")
                    };
                    UiActionResult::new().run_job(method, None, Some(title.into()))
                }
                "load_connections" => {
                    let out = match exec_root_shell(model::CONNECTIONS_COMMAND) {
                        Ok(o) => o,
                        Err(err) if is_monitor_sudo_error(&err) => return Err(err),
                        Err(err) => {
                            return UiActionResult::new()
                                .toast(
                                    UiTone::Warning,
                                    truncate_utf8(&format!("Connections unavailable: {err:?}"), 512),
                                )
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    let conn = model::parse_connections(&out.stdout);
                    build_connections_patch(&conn).toast(UiTone::Success, "Connections updated")
                }
                "open_smb_editor" => {
                    let is_new = bool_field(&payload, "isNew");
                    let shares = parse_cached_shares(&payload);
                    if is_new {
                        let default_path = shares.folders.first().cloned().unwrap_or_default();
                        patch_from(json!({
                            "editorTitle": "New SMB Share",
                            "editorReadOnly": false,
                            "editorOriginalKey": "",
                            "smbName": "",
                            "smbPath": default_path,
                            "smbComment": "",
                            "smbReadOnly": false,
                            "smbGuest": false,
                            "smbUsers": "",
                            "smbTimeMachine": false,
                            "smbRecycle": false,
                        }))
                        .effect(UiEffect::OpenSheet {
                            sheet: "smb_editor".into(),
                        })
                    } else {
                        let name = str_field(&payload, "name");
                        let Some(s) = shares.smb.iter().find(|x| x.name == name) else {
                            return UiActionResult::new()
                                .toast(UiTone::Warning, format!("Share {name} not found"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        };
                        patch_from(json!({
                            "editorTitle": format!("SMB · {}", s.name),
                            "editorReadOnly": !s.managed,
                            "editorOriginalKey": s.name,
                            "smbName": s.name,
                            "smbPath": s.path,
                            "smbComment": s.comment.clone().unwrap_or_default(),
                            "smbReadOnly": s.read_only,
                            "smbGuest": s.guest,
                            "smbUsers": s.users.join(" "),
                            "smbTimeMachine": s.time_machine,
                            "smbRecycle": s.recycle,
                        }))
                        .effect(UiEffect::OpenSheet {
                            sheet: "smb_editor".into(),
                        })
                    }
                }
                "save_smb" => {
                    if bool_field(&payload, "editorReadOnly") {
                        return UiActionResult::new()
                            .toast(UiTone::Warning, "External SMB shares are read-only")
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let shares = match probe_live()? {
                        ProbeOutcome::Ready(s) => s,
                        ProbeOutcome::UnsupportedOs(os) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, format!("Shares require Linux (host: {os})"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    let orig = str_field(&payload, "editorOriginalKey");
                    let name = str_field(&payload, "smbName").trim().to_string();
                    if shares
                        .smb
                        .iter()
                        .any(|s| !s.managed && s.name.eq_ignore_ascii_case(&name))
                    {
                        return UiActionResult::new()
                            .toast(
                                UiTone::Danger,
                                format!("Share name '{name}' conflicts with an unmanaged Samba share"),
                            )
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let comment = str_field(&payload, "smbComment").trim();
                    let users: Vec<String> = str_field(&payload, "smbUsers")
                        .split([',', ' '])
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .map(String::from)
                        .collect();
                    let next_item = SmbShare {
                        name,
                        path: str_field(&payload, "smbPath").trim().to_string(),
                        comment: (!comment.is_empty()).then(|| comment.to_string()),
                        read_only: bool_field(&payload, "smbReadOnly"),
                        guest: bool_field(&payload, "smbGuest"),
                        users,
                        time_machine: bool_field(&payload, "smbTimeMachine"),
                        recycle: bool_field(&payload, "smbRecycle"),
                        managed: true,
                    };
                    let mut managed: Vec<SmbShare> = shares
                        .smb
                        .into_iter()
                        .filter(|s| s.managed && (orig.is_empty() || !s.name.eq_ignore_ascii_case(orig)))
                        .collect();
                    managed.push(next_item);
                    match model::smb_script(&managed) {
                        Ok(script) => run_write_script(&script, "SMB shares saved", true)?,
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
                    }
                }
                "delete_smb" => {
                    let name = str_field(&payload, "name");
                    let shares = match probe_live()? {
                        ProbeOutcome::Ready(s) => s,
                        ProbeOutcome::UnsupportedOs(os) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, format!("Shares require Linux (host: {os})"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    if !shares.smb.iter().any(|s| s.managed && s.name.eq_ignore_ascii_case(name)) {
                        return UiActionResult::new()
                            .toast(UiTone::Warning, "Only ServerBox-managed SMB shares can be deleted")
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let remaining: Vec<SmbShare> = shares
                        .smb
                        .into_iter()
                        .filter(|s| s.managed && !s.name.eq_ignore_ascii_case(name))
                        .collect();
                    match model::smb_script(&remaining) {
                        Ok(script) => {
                            run_write_script(&script, &format!("Deleted SMB share {name}"), false)?
                        }
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
                    }
                }
                "open_nfs_editor" => {
                    let is_new = bool_field(&payload, "isNew");
                    let shares = parse_cached_shares(&payload);
                    if is_new {
                        let default_path = shares.folders.first().cloned().unwrap_or_default();
                        patch_from(json!({
                            "editorTitle": "New NFS Export",
                            "editorReadOnly": false,
                            "editorOriginalKey": "",
                            "nfsPath": default_path,
                            "nfsClients": "*",
                            "nfsDefaultRo": false,
                            "nfsDefaultSquash": "root",
                        }))
                        .effect(UiEffect::OpenSheet {
                            sheet: "nfs_editor".into(),
                        })
                    } else {
                        let path = str_field(&payload, "path");
                        let Some(e) = shares.nfs.iter().find(|x| x.path == path) else {
                            return UiActionResult::new()
                                .toast(UiTone::Warning, format!("Export {path} not found"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        };
                        patch_from(json!({
                            "editorTitle": format!("NFS · {}", e.path),
                            "editorReadOnly": !e.managed,
                            "editorOriginalKey": e.path,
                            "nfsPath": e.path,
                            "nfsClients": format_clients_for_input(&e.clients),
                            "nfsDefaultRo": e.clients.first().is_some_and(|c| c.read_only),
                            "nfsDefaultSquash": e.clients.first().map(|c| c.squash.as_str()).unwrap_or("root"),
                        }))
                        .effect(UiEffect::OpenSheet {
                            sheet: "nfs_editor".into(),
                        })
                    }
                }
                "save_nfs" => {
                    if bool_field(&payload, "editorReadOnly") {
                        return UiActionResult::new()
                            .toast(UiTone::Warning, "External NFS exports are read-only")
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let shares = match probe_live()? {
                        ProbeOutcome::Ready(s) => s,
                        ProbeOutcome::UnsupportedOs(os) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, format!("Shares require Linux (host: {os})"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    let orig = str_field(&payload, "editorOriginalKey");
                    let clients = parse_client_input(
                        str_field(&payload, "nfsClients"),
                        bool_field(&payload, "nfsDefaultRo"),
                        str_field(&payload, "nfsDefaultSquash"),
                    );
                    let next_item = NfsExport {
                        path: str_field(&payload, "nfsPath").trim().to_string(),
                        clients,
                        managed: true,
                    };
                    let mut managed: Vec<NfsExport> = shares
                        .nfs
                        .into_iter()
                        .filter(|e| e.managed && (orig.is_empty() || e.path != orig))
                        .collect();
                    managed.push(next_item);
                    match model::nfs_script(&managed) {
                        Ok(script) => run_write_script(&script, "NFS exports saved", true)?,
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
                    }
                }
                "delete_nfs" => {
                    let path = str_field(&payload, "path");
                    let shares = match probe_live()? {
                        ProbeOutcome::Ready(s) => s,
                        ProbeOutcome::UnsupportedOs(os) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, format!("Shares require Linux (host: {os})"))
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    if !shares.nfs.iter().any(|e| e.managed && e.path == path) {
                        return UiActionResult::new()
                            .toast(UiTone::Warning, "Only ServerBox-managed NFS exports can be deleted")
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    let remaining: Vec<NfsExport> = shares
                        .nfs
                        .into_iter()
                        .filter(|e| e.managed && e.path != path)
                        .collect();
                    match model::nfs_script(&remaining) {
                        Ok(script) => {
                            run_write_script(&script, &format!("Deleted NFS export {path}"), false)?
                        }
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
                    }
                }
                "open_smb_password" => {
                    let shares = parse_cached_shares(&payload);
                    let default_user = shares.accounts.first().cloned().unwrap_or_default();
                    patch_from(json!({
                        "pwUser": default_user,
                        "pwPass": "",
                        "pwConfirm": "",
                    }))
                    .effect(UiEffect::OpenSheet {
                        sheet: "smb_password".into(),
                    })
                }
                "set_smb_password" => {
                    let user = str_field(&payload, "pwUser").trim();
                    let p1 = str_field(&payload, "pwPass");
                    let p2 = str_field(&payload, "pwConfirm");
                    if p1 != p2 {
                        return patch_from(json!({ "pwPass": "", "pwConfirm": "" }))
                            .toast(UiTone::Danger, "Passwords do not match")
                            .to_json()
                            .map_err(|e| Error::Internal(e.to_string()));
                    }
                    match model::smb_password_script(user, p1) {
                        Ok(script) => {
                            let mut res = run_write_script(
                                &script,
                                &format!("Updated Samba password for {user}"),
                                true,
                            )?;
                            res.patch.insert("pwPass".into(), json!(""));
                            res.patch.insert("pwConfirm".into(), json!(""));
                            res
                        }
                        Err(e) => patch_from(json!({ "pwPass": "", "pwConfirm": "" }))
                            .toast(UiTone::Danger, e.message()),
                    }
                }
                _ => UiActionResult::new()
                    .toast(UiTone::Warning, format!("Unknown action: {action_id}")),
            };
            result
                .to_json()
                .map_err(|e| Error::Internal(e.to_string()))
        }

        fn card() -> Result<String, Error> {
            let lang = Lang::from_tag(&sbm::app::host::locale());
            let node = match probe_live()? {
                ProbeOutcome::Ready(s)
                    if !s.smb.is_empty() || !s.nfs.is_empty() || s.smb_active || s.nfs_active =>
                {
                    let on = pick_zh_tw(lang, "active", "运行中", "執行中");
                    let off = pick_zh_tw(lang, "off", "未启动", "未啟動");
                    UiNode::row(
                        8.0,
                        vec![
                            UiNode::Badge {
                                text: format!("{} SMB · {} NFS", s.smb.len(), s.nfs.len()),
                                text_key: None,
                                icon: Some("folder".into()),
                                tone: Some(if s.smb_active || s.nfs_active {
                                    UiTone::Success
                                } else {
                                    UiTone::Neutral
                                }),
                            },
                            UiNode::Text {
                                text: format!(
                                    "SMB {} · NFS {}",
                                    if s.smb_active { on } else { off },
                                    if s.nfs_active { on } else { off }
                                ),
                                text_key: None,
                                style: Some("caption".into()),
                                monospace: false,
                                tone: None,
                            },
                        ],
                    )
                }
                ProbeOutcome::Ready(_) | ProbeOutcome::UnsupportedOs(_) => UiNode::Hidden,
            };
            serde_json::to_string(&node).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    export!(SharesPlugin);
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
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("SMB 共享"));
    }
}
