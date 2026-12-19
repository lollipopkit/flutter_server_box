//! Standalone `serverbox.iperf` plugin for ServerBox App & Monitor.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero `regex`
//! dependency: iPerf3/iPerf environment probing, strict input validation,
//! streaming client/server `jobs`, and reactive UI live entirely inside this
//! `wasm32-wasip2` plugin.

pub mod model;

use model::IperfProbe;
use sbm_plugin_sdk::{
    UiActionResult, UiActionSpec, UiHeaderAction, UiNode, UiOption, UiSpec, UiTone,
    i18n::{Lang, pick_zh_tw},
};
use serde_json::{Value, json};

fn patch_from(obj: Value) -> UiActionResult {
    UiActionResult::from_object(obj)
}

pub fn build_spec(lang: Lang) -> UiSpec {
    let client_tab = UiNode::Card {
        title: Some(pick_zh_tw(lang, "Client test", "客户端测试", "用戶端測試").into()),
        subtitle: None,
        children: vec![
            UiNode::Input {
                id: "iperf_host".into(),
                label: Some(pick_zh_tw(lang, "Target host", "目标主机", "目標主機").into()),
                placeholder: Some(
                    pick_zh_tw(
                        lang,
                        "IP or hostname (e.g. 192.168.1.10)",
                        "IP 或主机名（例如 192.168.1.10）",
                        "IP 或主機名稱（例如 192.168.1.10）",
                    )
                    .into(),
                ),
                value: String::new(),
                bind: Some("host".into()),
                obscure: false,
            },
            UiNode::Grid {
                columns: 2,
                spacing: Some(8.0),
                children: vec![
                    UiNode::Input {
                        id: "iperf_port".into(),
                        label: Some(pick_zh_tw(lang, "Port", "端口", "連接埠").into()),
                        placeholder: Some("5201".into()),
                        value: "5201".into(),
                        bind: Some("port".into()),
                        obscure: false,
                    },
                    UiNode::Select {
                        id: "iperf_protocol".into(),
                        label: Some(pick_zh_tw(lang, "Protocol", "协议", "通訊協定").into()),
                        value: "tcp".into(),
                        bind: Some("protocol".into()),
                        options: vec![
                            UiOption::new("tcp", "TCP"),
                            UiOption::new("udp", "UDP"),
                        ],
                        action: None,
                    },
                    UiNode::Select {
                        id: "iperf_duration".into(),
                        label: Some(pick_zh_tw(lang, "Duration", "时长", "持續時間").into()),
                        value: "10".into(),
                        bind: Some("duration".into()),
                        options: vec![
                            UiOption::new("5", pick_zh_tw(lang, "5 seconds", "5 秒", "5 秒")),
                            UiOption::new("10", pick_zh_tw(lang, "10 seconds", "10 秒", "10 秒")),
                            UiOption::new("20", pick_zh_tw(lang, "20 seconds", "20 秒", "20 秒")),
                            UiOption::new("30", pick_zh_tw(lang, "30 seconds", "30 秒", "30 秒")),
                            UiOption::new("60", pick_zh_tw(lang, "60 seconds", "60 秒", "60 秒")),
                        ],
                        action: None,
                    },
                    UiNode::Select {
                        id: "iperf_streams".into(),
                        label: Some(
                            pick_zh_tw(
                                lang,
                                "Parallel streams (-P)",
                                "并发流 (-P)",
                                "並行串流 (-P)",
                            )
                            .into(),
                        ),
                        value: "1".into(),
                        bind: Some("streams".into()),
                        options: vec![
                            UiOption::new("1", pick_zh_tw(lang, "1 stream", "1 流", "1 串流")),
                            UiOption::new("2", pick_zh_tw(lang, "2 streams", "2 流", "2 串流")),
                            UiOption::new("4", pick_zh_tw(lang, "4 streams", "4 流", "4 串流")),
                            UiOption::new("8", pick_zh_tw(lang, "8 streams", "8 流", "8 串流")),
                        ],
                        action: None,
                    },
                ],
            },
            UiNode::Input {
                id: "iperf_bitrate".into(),
                label: Some(
                    pick_zh_tw(
                        lang,
                        "Target bitrate (optional, e.g. 100M, 1G, 0 = unlimited)",
                        "目标速率（可选，如 100M、1G，0 表示不限）",
                        "目標速率（選填，如 100M、1G，0 表示不限）",
                    )
                    .into(),
                ),
                placeholder: Some(
                    pick_zh_tw(lang, "Leave empty for default", "留空使用默认值", "留空使用預設值")
                        .into(),
                ),
                value: String::new(),
                bind: Some("bitrate".into()),
                obscure: false,
            },
            UiNode::Switch {
                id: "iperf_reverse".into(),
                label: pick_zh_tw(lang, "Reverse mode (-R)", "反向模式 (-R)", "反向模式 (-R)").into(),
                subtitle: Some(
                    pick_zh_tw(
                        lang,
                        "Server sends, client receives (download test)",
                        "服务端发送、客户端接收（下行测试）",
                        "伺服端傳送、用戶端接收（下載測試）",
                    )
                    .into(),
                ),
                value: false,
                bind: Some("reverse".into()),
                action: None,
            },
            UiNode::Button {
                id: "iperf_start_client".into(),
                label: pick_zh_tw(lang, "Start client test", "开始客户端测试", "開始用戶端測試")
                    .into(),
                icon: Some("play_arrow".into()),
                primary: true,
                destructive: false,
                disabled: false,
                disabled_key: Some("unavailable".into()),
                action: Some(UiActionSpec::remote("start_client").with_send_keys([
                    "host",
                    "port",
                    "protocol",
                    "duration",
                    "streams",
                    "reverse",
                    "bitrate",
                ])),
            },
        ],
    };

    let server_tab = UiNode::Card {
        title: Some(pick_zh_tw(lang, "Server listener", "服务端监听", "伺服端監聽").into()),
        subtitle: None,
        children: vec![
            UiNode::Grid {
                columns: 2,
                spacing: Some(8.0),
                children: vec![
                    UiNode::Input {
                        id: "iperf_srv_port".into(),
                        label: Some(pick_zh_tw(lang, "Listen port", "监听端口", "監聽連接埠").into()),
                        placeholder: Some("5201".into()),
                        value: "5201".into(),
                        bind: Some("serverPort".into()),
                        obscure: false,
                    },
                    UiNode::Input {
                        id: "iperf_srv_bind".into(),
                        label: Some(
                            pick_zh_tw(
                                lang,
                                "Bind address (optional)",
                                "绑定地址（可选）",
                                "繫結位址（選填）",
                            )
                            .into(),
                        ),
                        placeholder: Some(
                            pick_zh_tw(lang, "All interfaces", "所有网卡", "所有介面").into(),
                        ),
                        value: String::new(),
                        bind: Some("bindAddr".into()),
                        obscure: false,
                    },
                ],
            },
            UiNode::Switch {
                id: "iperf_srv_oneoff".into(),
                label: pick_zh_tw(
                    lang,
                    "Exit after one client test (-1)",
                    "单次测试后退出 (-1)",
                    "單次測試後退出 (-1)",
                )
                .into(),
                subtitle: Some(
                    pick_zh_tw(
                        lang,
                        "Stops server automatically after a single run",
                        "完成一次测试后自动停止服务端",
                        "完成一次測試後自動停止伺服端",
                    )
                    .into(),
                ),
                value: true,
                bind: Some("oneOff".into()),
                action: None,
            },
            UiNode::Button {
                id: "iperf_start_server".into(),
                label: pick_zh_tw(lang, "Start iPerf3 server", "启动 iPerf3 服务端", "啟動 iPerf3 伺服端")
                    .into(),
                icon: Some("play_arrow".into()),
                primary: true,
                destructive: false,
                disabled: false,
                disabled_key: Some("unavailable".into()),
                action: Some(UiActionSpec::remote("start_server").with_send_keys([
                    "serverPort",
                    "bindAddr",
                    "oneOff",
                ])),
            },
        ],
    };

    let root = UiNode::column(
        10.0,
        vec![
            UiNode::Cond {
                key: "unavailable".into(),
                equals: None,
                truthy: Some(true),
                then: vec![UiNode::Empty {
                    title: pick_zh_tw(
                        lang,
                        "iperf3 not installed",
                        "未安装 iperf3",
                        "未安裝 iperf3",
                    )
                    .into(),
                    subtitle: Some(
                        pick_zh_tw(
                            lang,
                            "Install iperf3 on this host via apt, dnf, apk, or brew.",
                            "请通过 apt、dnf、apk 或 brew 在此主机上安装 iperf3。",
                            "請透過 apt、dnf、apk 或 brew 在此主機上安裝 iperf3。",
                        )
                        .into(),
                    ),
                    subtitle_key: None,
                    icon: Some("speed".into()),
                    action_label: None,
                    action: None,
                }],
                otherwise: vec![
                    UiNode::Cond {
                        key: "versionText".into(),
                        equals: None,
                        truthy: Some(true),
                        then: vec![UiNode::Badge {
                            text: String::new(),
                            text_key: Some("versionText".into()),
                            icon: Some("speed".into()),
                            tone: Some(UiTone::Success),
                        }],
                        otherwise: Vec::new(),
                    },
                    UiNode::Tabs {
                        id: "iperf_mode_tabs".into(),
                        selected: "client".into(),
                        bind: Some("mode".into()),
                        options: vec![
                            UiOption::new("client", pick_zh_tw(lang, "Client", "客户端", "用戶端")),
                            UiOption::new("server", pick_zh_tw(lang, "Server", "服务端", "伺服端")),
                        ],
                        action: None,
                    },
                    UiNode::Cond {
                        key: "mode".into(),
                        equals: Some(json!("client")),
                        truthy: None,
                        then: vec![client_tab],
                        otherwise: vec![server_tab],
                    },
                ],
            },
        ],
    );

    UiSpec::new(root)
        .state("mode", json!("client"))
        .state("unavailable", json!(false))
        .state("versionText", json!(""))
        .state("host", json!(""))
        .state("port", json!("5201"))
        .state("protocol", json!("tcp"))
        .state("duration", json!("10"))
        .state("streams", json!("1"))
        .state("bitrate", json!(""))
        .state("reverse", json!(false))
        .state("serverPort", json!("5201"))
        .state("bindAddr", json!(""))
        .state("oneOff", json!(true))
        .header_action(UiHeaderAction {
            id: "refresh".into(),
            label: pick_zh_tw(lang, "Refresh", "刷新", "重新整理").into(),
            icon: "refresh".into(),
            action: UiActionSpec::remote("load"),
        })
        .init_action("load")
        .refresh_action("load")
}

pub fn build_probe_patch(probe: &IperfProbe) -> UiActionResult {
    let available = probe.binary.is_some();
    let version = probe
        .version
        .clone()
        .or_else(|| probe.binary.clone())
        .unwrap_or_default();
    patch_from(json!({
        "unavailable": !available,
        "versionText": version,
    }))
}

#[cfg(target_arch = "wasm32")]
mod wasm_entry {
    use super::*;

    wit_bindgen::generate!({
        world: "serverbox:iperf/iperf@0.1.0",
        path: ["../../crates/sbm_app_runtime/wit", "wit"],
        generate_all,
    });

    use exports::serverbox::iperf::{api, jobs};
    use exports::sbm::app::ui;
    use sbm::app::{job, shell, types::Error};

    struct IperfPlugin;

    fn probe_live() -> Result<IperfProbe, Error> {
        let out = shell::exec(model::PROBE_COMMAND, None)?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        Ok(model::parse_probe(&stdout))
    }

    fn str_field<'a>(payload: &'a Value, key: &str) -> &'a str {
        payload.get(key).and_then(Value::as_str).unwrap_or("")
    }

    fn bool_field(payload: &Value, key: &str) -> bool {
        payload.get(key).and_then(Value::as_bool).unwrap_or(false)
    }

    impl api::Guest for IperfPlugin {
        fn probe() -> Result<String, Error> {
            let p = probe_live()?;
            serde_json::to_string(&p).map_err(|e| Error::Internal(e.to_string()))
        }
    }

    impl jobs::Guest for IperfPlugin {
        fn run_client(
            host_raw: String,
            port: u32,
            protocol: String,
            duration: u32,
            streams: u32,
            reverse: bool,
            bitrate: String,
        ) -> Result<i32, Error> {
            let args = model::validate_client(
                &host_raw,
                port,
                &protocol,
                duration,
                streams,
                reverse,
                &bitrate,
            )
            .map_err(|e| Error::InvalidArgument(e.message().into()))?;
            let cmd = model::client_command(&args);
            job::line(&format!(
                "Starting iPerf client -> {}:{} ({}, {}s, {} streams{})",
                args.host,
                args.port,
                args.protocol.to_ascii_uppercase(),
                args.duration,
                args.streams,
                if args.reverse { ", reverse" } else { "" }
            ));
            job::run(&cmd)
        }

        fn run_server(port: u32, bind_addr: String, one_off: bool) -> Result<i32, Error> {
            let cmd = model::server_command(port, &bind_addr, one_off)
                .map_err(|e| Error::InvalidArgument(e.message().into()))?;
            job::line(&format!(
                "Starting iPerf3 server on port {port}{}",
                if one_off { " (one-off)" } else { "" }
            ));
            job::run(&cmd)
        }
    }

    impl ui::Guest for IperfPlugin {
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
                    let probe = probe_live()?;
                    build_probe_patch(&probe)
                }
                "start_client" => {
                    let port = match model::parse_port(str_field(&payload, "port")) {
                        Ok(p) => p,
                        Err(e) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, e.message())
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    let duration: u32 = str_field(&payload, "duration").parse().unwrap_or(10);
                    let streams: u32 = str_field(&payload, "streams").parse().unwrap_or(1);
                    let protocol = str_field(&payload, "protocol");
                    let reverse = bool_field(&payload, "reverse");
                    let bitrate = str_field(&payload, "bitrate");
                    match model::validate_client(
                        str_field(&payload, "host"),
                        port,
                        protocol,
                        duration,
                        streams,
                        reverse,
                        bitrate,
                    ) {
                        Ok(args) => UiActionResult::new().run_job(
                            "runClient",
                            Some(json!({
                                "host": args.host,
                                "port": args.port,
                                "protocol": args.protocol,
                                "duration": args.duration,
                                "streams": args.streams,
                                "reverse": args.reverse,
                                "bitrate": args.bitrate.unwrap_or_default(),
                            })),
                            Some(format!("iPerf → {}:{}", args.host, args.port)),
                        ),
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
                    }
                }
                "start_server" => {
                    let port = match model::parse_port(str_field(&payload, "serverPort")) {
                        Ok(p) => p,
                        Err(e) => {
                            return UiActionResult::new()
                                .toast(UiTone::Danger, e.message())
                                .to_json()
                                .map_err(|e| Error::Internal(e.to_string()));
                        }
                    };
                    let bind_addr = str_field(&payload, "bindAddr");
                    let one_off = bool_field(&payload, "oneOff");
                    match model::server_command(port, bind_addr, one_off) {
                        Ok(_) => UiActionResult::new().run_job(
                            "runServer",
                            Some(json!({
                                "port": port,
                                "bindAddr": bind_addr.trim(),
                                "oneOff": one_off,
                            })),
                            Some(format!("iPerf3 Server :{port}")),
                        ),
                        Err(e) => UiActionResult::new().toast(UiTone::Danger, e.message()),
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
            let probe = probe_live()?;
            let Some(binary) = probe.binary else {
                return serde_json::to_string(&UiNode::Hidden)
                    .map_err(|e| Error::Internal(e.to_string()));
            };
            let node = UiNode::row(
                8.0,
                vec![
                    UiNode::Badge {
                        text: binary,
                        text_key: None,
                        icon: Some("network".into()),
                        tone: Some(UiTone::Success),
                    },
                    UiNode::Text {
                        text: probe.version.unwrap_or_default(),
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

    export!(IperfPlugin);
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
        assert!(build_spec(Lang::Zh).to_json().unwrap().contains("客户端测试"));
    }
}
