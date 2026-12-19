use std::path::PathBuf;
use std::sync::Arc;

use async_trait::async_trait;
use flate2::Compression;
use flate2::write::GzEncoder;
use serde_json::json;
use tempfile::tempdir;

use sbm_app_runtime::engine::build_engine;
use sbm_app_runtime::hooks::{HookEvent, HookKind, ServerEvent};
use sbm_app_runtime::manager::{InvokeFailure, ManagerError, PluginEvent, PluginManager};
use sbm_app_runtime::metrics::{MetricSample, MetricStore, MetricValue};
use sbm_app_runtime::runtime::{AppError, AppHost, ExecOutput, ExportKind, InvokeError};

fn make_core_metrics(host_name: &str, uptime: &str, cpu: f64) -> Arc<MetricStore> {
    let store = Arc::new(MetricStore::new());
    store
        .publish_core(
            "test-target",
            vec![
                MetricSample {
                    key: "core.host.name".into(),
                    labels: vec![],
                    value: MetricValue::Text(host_name.into()),
                    ts_ms: 0,
                    unit: None,
                },
                MetricSample {
                    key: "core.host.uptime".into(),
                    labels: vec![],
                    value: MetricValue::Text(uptime.into()),
                    ts_ms: 0,
                    unit: None,
                },
                MetricSample {
                    key: "core.cpu.total".into(),
                    labels: vec![],
                    value: MetricValue::Gauge(cpu),
                    ts_ms: 0,
                    unit: Some("%".into()),
                },
            ],
        )
        .unwrap();
    store
}

struct MockHost {
    metrics: Arc<MetricStore>,
}

#[async_trait]
impl AppHost for MockHost {
    fn metric_target(&self) -> Option<String> {
        Some("test-target".into())
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Ok(ExecOutput {
            status: 0,
            stdout: format!("ran:{script}").into_bytes(),
            stderr: vec![],
        })
    }
}

fn make_fsba(manifest: &[u8], wasm: &[u8]) -> Vec<u8> {
    let mut gz = GzEncoder::new(Vec::new(), Compression::fast());
    {
        let mut tar = tar::Builder::new(&mut gz);
        for (path, data) in [("manifest.json", manifest), ("backend.wasm", wasm)] {
            let mut hdr = tar::Header::new_gnu();
            hdr.set_size(data.len() as u64);
            hdr.set_mode(0o644);
            hdr.set_cksum();
            tar.append_data(&mut hdr, path, data).unwrap();
        }
        tar.finish().unwrap();
    }
    gz.finish().unwrap()
}

fn find_uptime_wasm() -> Option<Vec<u8>> {
    if let Ok(env_path) = std::env::var("SBM_TEST_UPTIME_WASM")
        && let Ok(bytes) = std::fs::read(env_path)
    {
        return Some(bytes);
    }
    let candidate = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../../monitor/examples/desk-app-uptime/target/wasm32-wasip2/release/desk_app_uptime.wasm");
    std::fs::read(candidate).ok()
}

#[tokio::test]
async fn atomic_hot_reload_permission_guard_and_id_hijack_defense() {
    let Some(wasm) = find_uptime_wasm() else {
        return;
    };
    let manifest_missing_process = br#"{"publisher":"example","name":"uptime","version":"1.0.0","api":2,"kind":"wasm","title":{"en":"Uptime"},"permissions":["status"]}"#;
    let manifest_base = br#"{"publisher":"example","name":"uptime","version":"1.0.0","api":2,"kind":"wasm","title":{"en":"Uptime"},"permissions":["status","process"]}"#;
    let manifest_escalated = br#"{"publisher":"example","name":"uptime","version":"1.1.0","api":2,"kind":"wasm","title":{"en":"Uptime v2"},"permissions":["status","process","network"]}"#;
    let manifest_hijack = br#"{"publisher":"evil","name":"other","version":"1.2.0","api":2,"kind":"wasm","title":{"en":"Hijack"},"permissions":["process"]}"#;

    let root = tempdir().unwrap();
    let dev = tempdir().unwrap();
    std::fs::write(dev.path().join("manifest.json"), manifest_missing_process).unwrap();
    std::fs::write(dev.path().join("backend.wasm"), &wasm).unwrap();

    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();
    let mut rx = mgr.subscribe();

    // Install-time import verification rejects missing `process` permission for `sbm:app/shell`.
    let missing_err = mgr.mount_dev_dir(dev.path().to_path_buf(), "en", true);
    assert!(matches!(
        missing_err,
        Err(ManagerError::Package(sbm_app_runtime::package::PackageError::InvalidManifest(ref msg)))
            if msg.contains("process")
    ));

    std::fs::write(dev.path().join("manifest.json"), manifest_base).unwrap();
    let snap1 = mgr.mount_dev_dir(dev.path().to_path_buf(), "en", false).unwrap();
    assert_eq!(snap1.id, "example.uptime");
    assert_eq!(snap1.generation, 1);
    assert!(snap1.approved_permissions.is_empty());
    assert_eq!(snap1.pending_permissions, vec!["status", "process"]);
    assert!(matches!(rx.try_recv(), Ok(PluginEvent::Installed { generation: 1, .. })));

    let host: Arc<dyn AppHost> = Arc::new(MockHost {
        metrics: make_core_metrics("test-node", "5 days", 42.5),
    });
    // Unapproved `process` is denied at runtime until explicitly granted.
    let denied = mgr.invoke("example.uptime", ExportKind::Api, "who", &json!({}), host.clone()).await;
    assert!(matches!(denied, Err(InvokeFailure::Invoke(InvokeError::App(AppError::PermissionDenied(_))))));

    // After explicit approval, both `status` (via metrics) and `who` (via shell) succeed.
    let snap_approved = mgr.approve_permissions("example.uptime", "en").unwrap();
    assert!(snap_approved.pending_permissions.is_empty());
    while rx.try_recv().is_ok() {}
    let status = mgr.invoke("example.uptime", ExportKind::Api, "status", &json!({}), host.clone()).await.unwrap();
    assert_eq!(status["host"], "test-node");
    let who = mgr.invoke("example.uptime", ExportKind::Api, "who", &json!({}), host.clone()).await.unwrap();
    assert_eq!(who, "ran:who");

    // Corrupt wasm on disk: reload fails and keeps generation 1 alive.
    std::fs::write(dev.path().join("backend.wasm"), b"not-a-valid-wasm").unwrap();
    assert!(matches!(mgr.reload("example.uptime", "en"), Err(ManagerError::Compile(_))));
    assert!(matches!(rx.try_recv(), Ok(PluginEvent::ReloadFailed { .. })));
    assert_eq!(mgr.list("en")[0].generation, 1);

    // Manifest changing id during reload must be rejected (ID hijack defense).
    std::fs::write(dev.path().join("manifest.json"), manifest_hijack).unwrap();
    std::fs::write(dev.path().join("backend.wasm"), &wasm).unwrap();
    assert!(matches!(mgr.reload("example.uptime", "en"), Err(ManagerError::IdMismatch { .. })));
    let _ = rx.try_recv();

    // Reloading with newly declared `network` permission must NOT grant it silently.
    std::fs::write(dev.path().join("manifest.json"), manifest_escalated).unwrap();
    let snap2 = mgr.reload("example.uptime", "en").unwrap();
    assert_eq!(snap2.generation, 2);
    assert_eq!(snap2.approved_permissions, vec!["status", "process"]);
    assert_eq!(snap2.pending_permissions, vec!["network"]);

    // After explicit approval, pending permissions clear.
    let snap_approved2 = mgr.approve_permissions("example.uptime", "en").unwrap();
    assert!(snap_approved2.pending_permissions.is_empty());

    // Install `.fsba` over same id advances generation to 3.
    let fsba = make_fsba(manifest_escalated, &wasm);
    let snap3 = mgr.install_fsba(&fsba, "en", true).unwrap();
    assert_eq!(snap3.generation, 3);
    assert!(!snap3.is_dev);

    // Disable is idempotent and blocks invocation; remove cleans up.
    mgr.set_enabled("example.uptime", true).unwrap();
    mgr.set_enabled("example.uptime", false).unwrap();
    assert!(mgr.invoke("example.uptime", ExportKind::Api, "who", &json!({}), host).await.is_err());
    mgr.remove("example.uptime").unwrap();
    assert!(mgr.list("en").is_empty());
}

struct KvMockHost {
    store: std::sync::Mutex<std::collections::BTreeMap<(String, String), Vec<u8>>>,
    metrics: Arc<MetricStore>,
}

#[async_trait]
impl AppHost for KvMockHost {
    fn metric_target(&self) -> Option<String> {
        Some("test-target".into())
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        Ok(self.store.lock().unwrap().get(&(bucket, key)).cloned())
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        _ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        self.store.lock().unwrap().insert((bucket, key), value);
        Ok(())
    }
}

fn find_native_demo_wasm() -> Vec<u8> {
    if let Ok(env_path) = std::env::var("SBM_TEST_NATIVE_DEMO_WASM")
        && let Ok(bytes) = std::fs::read(env_path)
    {
        return bytes;
    }
    let dir = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../monitor/examples/plugin-native-demo");
    let target = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/app-guests");
    let status = std::process::Command::new(env!("CARGO"))
        .args(["build", "--release", "--target", "wasm32-wasip2", "--manifest-path"])
        .arg(dir.join("Cargo.toml"))
        .arg("--target-dir")
        .arg(&target)
        .env_remove("RUSTFLAGS")
        .status()
        .expect("cargo");
    assert!(status.success(), "building plugin-native-demo needs `rustup target add wasm32-wasip2`");
    std::fs::read(target.join("wasm32-wasip2/release/plugin_native_demo.wasm")).unwrap()
}

#[tokio::test]
async fn native_ui_component_render_and_event_roundtrip() {
    let wasm = find_native_demo_wasm();
    let manifest = include_bytes!("../../../monitor/examples/plugin-native-demo/manifest.json");
    let fsba = make_fsba(manifest, &wasm);

    let root = tempdir().unwrap();
    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();

    let snap = mgr.install_fsba(&fsba, "en", true).unwrap();
    assert_eq!(snap.id, "example.native_demo");
    assert!(snap.has_native_ui);
    assert!(snap.has_server_card);
    assert!(snap.has_hooks);
    assert!(!snap.has_web_ui);

    let host: Arc<dyn AppHost> = Arc::new(KvMockHost {
        store: Default::default(),
        metrics: make_core_metrics("demo-box", "2h", 18.4),
    });
    mgr.hydrate_hooks().await;
    let hydrated = mgr.list("en");
    assert_eq!(hydrated[0].subscribed_hooks, vec![HookKind::ServerConnected]);

    // Reactive `ui.spec` + `ui.action` roundtrip validated against DAG & patch bounds.
    let raw_spec = mgr.invoke("example.native_demo", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(raw_spec.as_str().unwrap()).unwrap();
    assert_eq!(spec.version, 1);
    assert!(spec.sheets.contains_key("metricDetail"));
    assert_eq!(spec.derived.len(), 2);

    let raw_action = mgr
        .invoke(
            "example.native_demo",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "save", "payload": r#"{"note":"reactive-note"}"#}),
            host.clone(),
        )
        .await
        .unwrap();
    let action_res = sbm_app_runtime::ui::parse_ui_action_result_str(raw_action.as_str().unwrap()).unwrap();
    assert_eq!(action_res.patch.get("note").and_then(|v| v.as_str()), Some("reactive-note"));
    assert_eq!(action_res.effects.len(), 1);

    // Compact server card export `ui.card` produces a valid UiNode tree.
    let raw_card = mgr.invoke("example.native_demo", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    let card_val: serde_json::Value = serde_json::from_str(raw_card.as_str().unwrap()).unwrap();
    sbm_app_runtime::ui::parse_ui_tree(&card_val).unwrap();

    // Typed lifecycle hook `sbm:app/hooks` dispatches only to subscribed kinds.
    let fired = mgr
        .dispatch_hook(
            &HookEvent::ServerConnected(ServerEvent {
                server_id: "srv-42".into(),
                transport: "ssh".into(),
            }),
            |_| host.clone(),
        )
        .await;
    assert_eq!(fired.len(), 1);
    assert_eq!(fired[0].0, "example.native_demo");
    assert!(fired[0].1.is_ok(), "{:?}", fired[0].1);

    // Unsubscribed hook kind skips plugin without invoking it.
    let skipped = mgr
        .dispatch_hook(
            &HookEvent::ServerStatus(ServerEvent {
                server_id: "srv-42".into(),
                transport: "ssh".into(),
            }),
            |_| host.clone(),
        )
        .await;
    assert!(skipped.is_empty());

    // `bump` action increments counter and includes hook-recorded `srv-42` in rows.
    let bumped = mgr
        .invoke(
            "example.native_demo",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "bump", "payload": "{}"}),
            host.clone(),
        )
        .await
        .unwrap();
    let bump_res = sbm_app_runtime::ui::parse_ui_action_result_str(bumped.as_str().unwrap()).unwrap();
    assert_eq!(bump_res.patch.get("count").and_then(|v| v.as_u64()), Some(1));
    assert!(bumped.as_str().unwrap().contains("srv-42"));

    let ping = mgr.invoke("example.native_demo", ExportKind::Api, "ping", &json!({}), host).await.unwrap();
    assert_eq!(ping, "pong from demo-box (refreshes: 1)");
}

#[tokio::test]
async fn checked_permissions_guard_and_unresolved_registry_preservation() {
    let wasm = find_native_demo_wasm();
    let manifest = include_bytes!("../../../monitor/examples/plugin-native-demo/manifest.json");
    let fsba = make_fsba(manifest, &wasm);

    let root = tempdir().unwrap();
    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine.clone()).unwrap();

    // 1. TOCTOU guard: installing with stale reviewed permissions fails cleanly.
    let stale_err = mgr.install_fsba_checked(&fsba, "en", true, Some(&[]));
    assert!(matches!(stale_err, Err(ManagerError::PermissionsChanged)));
    assert!(mgr.list("en").is_empty());

    // 2. Installing without approval leaves pending permissions, and approving
    //    with a stale expected list returns PermissionsChanged.
    let snap = mgr.install_fsba_checked(&fsba, "en", false, None).unwrap();
    assert!(!snap.pending_permissions.is_empty());
    let wrong_approve = mgr.approve_permissions_checked("example.native_demo", Some(&[]), "en");
    assert!(matches!(wrong_approve, Err(ManagerError::PermissionsChanged)));

    // 3. Approving with the exact reviewed list succeeds.
    let approved = mgr
        .approve_permissions_checked("example.native_demo", Some(&snap.permissions), "en")
        .unwrap();
    assert!(approved.pending_permissions.is_empty());

    // 4. Mount a dev dir with mismatched reviewed permissions -> rejected.
    let dev = tempdir().unwrap();
    std::fs::write(dev.path().join("manifest.json"), manifest).unwrap();
    std::fs::write(dev.path().join("backend.wasm"), &wasm).unwrap();
    let bad_dev = mgr.mount_dev_dir_checked(dev.path().to_path_buf(), "en", true, Some(&[]));
    assert!(matches!(bad_dev, Err(ManagerError::PermissionsChanged)));

    // 5. Unresolved record preservation: inject a temporarily missing dev dir
    //    record into registry.json, reload manager, toggle existing plugin,
    //    and confirm the unresolved record is still preserved on disk.
    let reg_path = root.path().join("registry.json");
    let mut disk: serde_json::Value =
        serde_json::from_slice(&std::fs::read(&reg_path).unwrap()).unwrap();
    disk["plugins"].as_array_mut().unwrap().push(json!({
        "id": "example.offline_dev",
        "source": { "kind": "devDir", "dir": "/nonexistent/offline-dev-plugin" },
        "enabled": true,
        "approved_permissions": ["status"]
    }));
    std::fs::write(&reg_path, serde_json::to_vec_pretty(&disk).unwrap()).unwrap();

    let mgr2 = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();
    assert_eq!(mgr2.list("en").len(), 1);
    mgr2.set_enabled("example.native_demo", false).unwrap();

    let after_disk: serde_json::Value =
        serde_json::from_slice(&std::fs::read(&reg_path).unwrap()).unwrap();
    let after_plugins = after_disk["plugins"].as_array().unwrap();
    assert!(
        after_plugins.iter().any(|r| r["id"] == "example.offline_dev"),
        "unresolved record should survive registry writes: {after_plugins:?}"
    );
}

struct MockCronHost {
    crontab: std::sync::Mutex<String>,
    job_lines: std::sync::Mutex<Vec<String>>,
    job_scripts: std::sync::Mutex<Vec<String>>,
}

#[async_trait::async_trait]
impl AppHost for MockCronHost {
    async fn exec(&self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        if script.trim().starts_with("LC_ALL=C id -un") {
            return Ok(ExecOutput {
                status: 0,
                stdout: b"root\n2026 12 13 16 20 0\n".to_vec(),
                stderr: Vec::new(),
            });
        }
        if script.trim().ends_with("crontab -l") {
            let text = self.crontab.lock().unwrap().clone();
            return Ok(ExecOutput { status: 0, stdout: text.into_bytes(), stderr: Vec::new() });
        }
        if script.trim() == "crontab -" {
            let incoming = String::from_utf8(stdin.unwrap_or_default()).unwrap();
            *self.crontab.lock().unwrap() = incoming;
            return Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() });
        }
        Ok(ExecOutput { status: 1, stdout: Vec::new(), stderr: format!("unexpected: {script}").into_bytes() })
    }

    async fn job_line(&self, text: String) {
        self.job_lines.lock().unwrap().push(text);
    }

    async fn job_run(&self, script: String) -> Result<i32, AppError> {
        self.job_scripts.lock().unwrap().push(script);
        self.job_lines.lock().unwrap().push("streamed output line".into());
        Ok(0)
    }
}

fn find_cron_fsba() -> Option<Vec<u8>> {
    let base = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..");
    let bundled = base.join("assets/plugins/serverbox.cron.fsba");
    if let Ok(bytes) = std::fs::read(&bundled) {
        return Some(bytes);
    }
    let wasm = base.join("plugins/cron/target/wasm32-wasip2/release/sbm_plugin_cron.wasm");
    let manifest = base.join("plugins/cron/manifest.json");
    if let (Ok(w), Ok(m)) = (std::fs::read(&wasm), std::fs::read(&manifest)) {
        return Some(make_fsba(&m, &w));
    }
    None
}

#[tokio::test]
async fn cron_pilot_plugin_reactive_ui_crud_and_streaming_job() {
    let Some(fsba) = find_cron_fsba() else {
        return;
    };

    let root = tempdir().unwrap();
    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();

    let snap = mgr.install_fsba(&fsba, "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.cron");
    assert!(snap.has_native_ui);
    assert!(snap.has_server_card);

    let host = Arc::new(MockCronHost {
        crontab: std::sync::Mutex::new("*/5 * * * * /bin/echo hi # ping\n".into()),
        job_lines: std::sync::Mutex::new(Vec::new()),
        job_scripts: std::sync::Mutex::new(Vec::new()),
    });

    // 1. Validate ui.spec
    let spec_val = mgr.invoke("serverbox.cron", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();
    assert_eq!(spec.init_action.as_deref(), Some("load"));
    assert!(spec.fab.is_some());
    assert_eq!(spec.header_actions.len(), 1);

    // 2. Load tasks
    let load_val = mgr
        .invoke("serverbox.cron", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["user"], json!("root"));
    assert_eq!(load_res.patch["summaryText"], json!("1 enabled · 1 total"));
    assert_eq!(load_res.patch["nextRunWhen"], json!("in 5m · 16:25"));
    let tasks = load_res.patch["tasks"].as_array().unwrap();
    assert_eq!(tasks.len(), 1);
    let task_id = tasks[0]["id"].as_str().unwrap().to_string();

    // 3. Inline Switch set_enabled -> false (updates fingerprint ID)
    let toggle_val = mgr
        .invoke(
            "serverbox.cron",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "set_enabled", "payload": json!({"id": task_id, "enabled": false}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let toggle_res = sbm_app_runtime::ui::parse_ui_action_result_str(toggle_val.as_str().unwrap()).unwrap();
    let toggled_tasks = toggle_res.patch["tasks"].as_array().unwrap();
    assert_eq!(toggled_tasks[0]["enabled"], json!(false));
    assert_eq!(toggled_tasks[0]["status"], json!("Paused"));
    let toggled_id = toggled_tasks[0]["id"].as_str().unwrap().to_string();
    assert_ne!(toggled_id, task_id);
    assert!(host.crontab.lock().unwrap().contains("# [disabled] "));

    // Stale pre-toggle ID must be rejected instead of mutating a changed entry.
    let stale_err = mgr
        .invoke(
            "serverbox.cron",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "delete", "payload": json!({"id": task_id}).to_string()}),
            host.clone(),
        )
        .await;
    assert!(stale_err.is_err());

    // 4. Add a new task
    let save_payload = json!({
        "editingId": "",
        "draftSchedule": "@daily",
        "draftCommand": "/usr/bin/true",
        "draftComment": "nightly",
        "draftEnabled": true
    })
    .to_string();
    let save_val = mgr
        .invoke("serverbox.cron", ExportKind::Ui, "action", &json!({"actionId": "save", "payload": save_payload}), host.clone())
        .await
        .unwrap();
    let save_res = sbm_app_runtime::ui::parse_ui_action_result_str(save_val.as_str().unwrap()).unwrap();
    assert_eq!(save_res.patch["tasks"].as_array().unwrap().len(), 2);

    // 5. run_now emits UiEffect::RunJob targeting jobs.runTask
    let run_now_val = mgr
        .invoke(
            "serverbox.cron",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "run_now", "payload": json!({"id": toggled_id}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let run_now_res = sbm_app_runtime::ui::parse_ui_action_result_str(run_now_val.as_str().unwrap()).unwrap();
    assert!(run_now_res.effects.iter().any(|e| matches!(
        e,
        sbm_app_runtime::ui::UiEffect::RunJob { method, .. } if method == "runTask"
    )));

    // 6. Execute streaming jobs.runTask
    let exit_code = mgr
        .invoke("serverbox.cron", ExportKind::Job, "runTask", &json!({"command": "/bin/echo hi"}), host.clone())
        .await
        .unwrap();
    assert_eq!(exit_code, json!(0));
    assert_eq!(host.job_scripts.lock().unwrap().as_slice(), &["/bin/echo hi"]);
    assert!(host.job_lines.lock().unwrap().iter().any(|l| l == "streamed output line"));

    // 7. Compact card & AI api.listTasks
    let card_val = mgr.invoke("serverbox.cron", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    let api_val = mgr.invoke("serverbox.cron", ExportKind::Api, "listTasks", &json!({}), host).await.unwrap();
    let api_tasks: serde_json::Value = serde_json::from_str(api_val.as_str().unwrap()).unwrap();
    assert_eq!(api_tasks.as_array().unwrap().len(), 2);
}

struct MockUsersHost {
    root_scripts: std::sync::Mutex<Vec<String>>,
}

#[async_trait]
impl AppHost for MockUsersHost {
    async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        let stdout = if script.contains("SrvBoxUsers.Passwd") {
            concat!(
                "SrvBoxUsers.Current\talice\n",
                "SrvBoxUsers.UidMin\t1000\n",
                "SrvBoxUsers.GidMin\t1000\n",
                "SrvBoxUsers.Passwd\n",
                "root:x:0:0:root:/root:/bin/bash\n",
                "alice:x:1000:1000:Alice:/home/alice:/bin/bash\n",
                "bob:x:1001:1001:Bob:/home/bob:/usr/sbin/nologin\n",
                "SrvBoxUsers.Group\n",
                "root:x:0:\n",
                "sudo:x:27:alice\n",
                "alice:x:1000:\n",
                "bob:x:1001:\n",
                "SrvBoxUsers.LocalGroup\n",
                "root:x:0:\n",
                "sudo:x:27:alice\n",
                "alice:x:1000:\n",
                "bob:x:1001:\n",
            )
            .as_bytes()
            .to_vec()
        } else if script.contains("SrvBoxUserDetail.Shadow") {
            concat!(
                "SrvBoxUserDetail.Shadow\n",
                "alice:$6$hash:20000:0:99999:7:::\n",
                "SrvBoxUserDetail.Status\n",
                "SrvBoxUserDetail.Keys\n",
                "ssh-ed25519\n",
                "ssh-ed25519\n",
                "SrvBoxUserDetail.KeysRead\n",
                "SrvBoxUserDetail.Sudo\n",
                "    (ALL : ALL) NOPASSWD: ALL\n",
            )
            .as_bytes()
            .to_vec()
        } else {
            Vec::new()
        };
        Ok(ExecOutput { status: 0, stdout, stderr: Vec::new() })
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        self.root_scripts.lock().unwrap().push(script);
        Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
    }
}

#[tokio::test]
async fn lk_users_plugin_reactive_spec_inspect_and_root_mutations_e2e() {
    let path = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../../assets/plugins/serverbox.users.fsba");
    let Ok(fsba) = std::fs::read(&path) else {
        return;
    };

    let root = tempdir().unwrap();
    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();

    let snap = mgr.install_fsba(&fsba, "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.users");
    assert!(snap.has_native_ui);
    assert!(snap.has_server_card);

    let host = Arc::new(MockUsersHost { root_scripts: std::sync::Mutex::new(Vec::new()) });

    // 1. Validate reactive UiSpec
    let spec_val = mgr.invoke("serverbox.users", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();
    assert_eq!(spec.init_action.as_deref(), Some("load"));
    assert!(spec.pages.contains_key("user_detail"));
    assert!(spec.pages.contains_key("group_detail"));
    assert!(spec.sheets.contains_key("user_editor"));
    assert!(spec.sheets.contains_key("delete_user"));
    assert!(spec.sheets.contains_key("group_editor"));

    // 2. Load catalog
    let load_val = mgr
        .invoke("serverbox.users", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["currentUser"], json!("alice"));
    assert_eq!(load_res.patch["users"].as_array().unwrap().len(), 3);
    assert_eq!(load_res.patch["groups"].as_array().unwrap().len(), 4);

    // 3. Inspect user detail (verifies duplicate SSH key counting & sudo rule)
    let inspect_val = mgr
        .invoke(
            "serverbox.users",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "inspect_user", "payload": json!({"name": "alice"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let inspect_res = sbm_app_runtime::ui::parse_ui_action_result_str(inspect_val.as_str().unwrap()).unwrap();
    assert_eq!(inspect_res.patch["detailSshKeysText"], json!("2 (ed25519)"));
    assert_eq!(inspect_res.patch["detailSudoRule"], json!("NOPASSWD: ALL"));
    assert_eq!(inspect_res.patch["detailUserDeletable"], json!(false));

    // 4. Create user via exec_root (clears password in state patch)
    let create_payload = json!({
        "draftUserIsEdit": false,
        "draftUserName": "deploy",
        "draftUserComment": "Deploy Bot",
        "draftUserHome": "/home/deploy",
        "draftUserShell": "/bin/bash",
        "draftUserPrimaryGroup": "",
        "draftUserExtraGroups": "sudo",
        "draftUserPassword": "secret-pw",
        "draftUserCreateHome": true,
        "draftUserMoveHome": false,
        "draftUserSystem": false
    })
    .to_string();
    let save_val = mgr
        .invoke(
            "serverbox.users",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "save_user", "payload": create_payload}),
            host.clone(),
        )
        .await
        .unwrap();
    let save_res = sbm_app_runtime::ui::parse_ui_action_result_str(save_val.as_str().unwrap()).unwrap();
    assert_eq!(save_res.patch["draftUserPassword"], json!(""));
    {
        let scripts = host.root_scripts.lock().unwrap();
        assert_eq!(scripts.len(), 1);
        assert!(scripts[0].contains("useradd -m"));
        assert!(scripts[0].contains("chpasswd <<'SrvBoxUserPassword'"));
    }

    // 5. Refuses deleting root or current user
    let del_root = mgr
        .invoke(
            "serverbox.users",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "delete_user", "payload": json!({"deleteUserName": "root"}).to_string()}),
            host.clone(),
        )
        .await;
    assert!(del_root.is_err());

    // 6. Card & API
    let card_val = mgr.invoke("serverbox.users", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    let api_val = mgr.invoke("serverbox.users", ExportKind::Api, "listCatalog", &json!({}), host).await.unwrap();
    let catalog: serde_json::Value = serde_json::from_str(api_val.as_str().unwrap()).unwrap();
    assert_eq!(catalog["current_user"], json!("alice"));
}

struct MockServicesHost {
    user_scripts: std::sync::Mutex<Vec<String>>,
    root_scripts: std::sync::Mutex<Vec<String>>,
    job_cmds: std::sync::Mutex<Vec<String>>,
}

#[async_trait]
impl AppHost for MockServicesHost {
    async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        let (status, stdout) = if script.contains("pid1=$(cat /proc/1/comm") {
            (0, "systemd\tDebian GNU/Linux 12".to_string())
        } else if script.starts_with("systemctl --user list-unit-files") {
            (0, String::new())
        } else if script.starts_with("systemctl list-unit-files") {
            (
                0,
                concat!(
                    "sshd.service enabled enabled\n",
                    "disabled-app.service disabled disabled\n",
                    "getty@.service static -\n",
                )
                .to_string(),
            )
        } else if script.starts_with("systemctl --user list-units") {
            (0, "pipewire.service loaded active running PipeWire Multimedia Service\n".to_string())
        } else if script.starts_with("systemctl list-units") {
            (
                0,
                concat!(
                    "sshd.service loaded active running OpenSSH server daemon\n",
                    "broken.service loaded failed failed Broken daemon\n",
                )
                .to_string(),
            )
        } else if script.contains("systemctl --user show") {
            (
                0,
                concat!(
                    "1770000000\n",
                    "Id=pipewire.service\n",
                    "UnitFileState=enabled\n",
                    "SubState=running\n",
                    "MemoryCurrent=4194304\n",
                    "ActiveEnterTimestamp=Mon 2026-02-02 00:00:00 UTC\n",
                )
                .to_string(),
            )
        } else if script.contains("systemctl show") {
            (
                0,
                concat!(
                    "1770000000\n",
                    "Id=sshd.service\n",
                    "UnitFileState=enabled\n",
                    "SubState=running\n",
                    "MemoryCurrent=12582912\n",
                    "ActiveEnterTimestamp=Mon 2026-02-02 00:00:00 UTC\n",
                    "\n",
                    "Id=broken.service\n",
                    "UnitFileState=disabled\n",
                    "SubState=failed\n",
                    "Result=exit-code\n",
                    "ExecMainStatus=2\n",
                    "InactiveEnterTimestamp=Mon 2026-02-02 01:00:00 UTC\n",
                )
                .to_string(),
            )
        } else if script.contains("journalctl") {
            (
                0,
                "2026-09-16T21:09:58+0800 pve sshd[12]: Server listening on 0.0.0.0 port 22.\n"
                    .to_string(),
            )
        } else if script.starts_with("systemctl status") {
            (3, "● broken.service - Broken daemon\n   Active: failed\n".to_string())
        } else if script.starts_with("systemctl cat") {
            (0, "# /lib/systemd/system/sshd.service\n[Unit]\nDescription=OpenSSH\n".to_string())
        } else {
            self.user_scripts.lock().unwrap().push(script);
            (0, String::new())
        };
        Ok(ExecOutput { status, stdout: stdout.into_bytes(), stderr: Vec::new() })
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        self.root_scripts.lock().unwrap().push(script);
        Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
    }

    async fn job_run(&self, command: String) -> Result<i32, AppError> {
        self.job_cmds.lock().unwrap().push(command);
        Ok(0)
    }
}

#[tokio::test]
async fn lk_services_plugin_reactive_spec_inspect_actions_and_jobs_e2e() {
    let path = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../../assets/plugins/serverbox.services.fsba");
    let Ok(fsba) = std::fs::read(&path) else {
        return;
    };

    let root = tempdir().unwrap();
    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();
    let mgr = PluginManager::with_engine(root.path().to_path_buf(), engine).unwrap();

    let snap = mgr.install_fsba(&fsba, "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.services");
    assert!(snap.has_native_ui);
    assert!(snap.has_server_card);

    let host = Arc::new(MockServicesHost {
        user_scripts: std::sync::Mutex::new(Vec::new()),
        root_scripts: std::sync::Mutex::new(Vec::new()),
        job_cmds: std::sync::Mutex::new(Vec::new()),
    });

    // 1. Validate reactive UiSpec
    let spec_val = mgr.invoke("serverbox.services", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();
    assert_eq!(spec.init_action.as_deref(), Some("load"));
    assert!(spec.pages.contains_key("service_detail"));
    assert!(spec.sheets.contains_key("unit_status"));
    assert!(spec.sheets.contains_key("unit_file"));

    // 2. Load units
    let load_val = mgr
        .invoke("serverbox.services", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["managerLabel"], json!("systemd (Debian GNU/Linux 12)"));
    let loaded_units = load_res.patch["units"].as_array().unwrap();
    assert_eq!(loaded_units.len(), 4);
    assert!(loaded_units.iter().any(|u| u["key"] == json!("system:disabled-app.service")));
    assert!(!loaded_units.iter().any(|u| u["name"] == json!("getty@")));

    // 3. Inspect unit detail & logs
    let inspect_val = mgr
        .invoke(
            "serverbox.services",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "inspect_unit", "payload": json!({"key": "system:sshd.service"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let inspect_res = sbm_app_runtime::ui::parse_ui_action_result_str(inspect_val.as_str().unwrap()).unwrap();
    assert_eq!(inspect_res.patch["detailFullName"], json!("sshd.service"));
    assert_eq!(inspect_res.patch["detailHasLogs"], json!(true));
    assert_eq!(inspect_res.patch["detailLogLines"].as_array().unwrap().len(), 1);

    // 4. System unit action uses exec_root; user unit action uses exec (never exec_root!)
    mgr.invoke(
        "serverbox.services",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "unit_action", "payload": json!({"key": "system:sshd.service", "op": "restart"}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    assert_eq!(host.root_scripts.lock().unwrap().as_slice(), ["systemctl restart -- 'sshd.service'"]);
    assert!(host.user_scripts.lock().unwrap().is_empty());

    mgr.invoke(
        "serverbox.services",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "unit_action", "payload": json!({"key": "user:pipewire.service", "op": "restart"}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    assert_eq!(host.root_scripts.lock().unwrap().len(), 1);
    assert_eq!(host.user_scripts.lock().unwrap().as_slice(), ["systemctl --user restart -- 'pipewire.service'"]);

    // 5. Status sheet tolerates non-zero exit code from `systemctl status`
    let status_val = mgr
        .invoke(
            "serverbox.services",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "view_status", "payload": json!({"key": "system:broken.service"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let status_res = sbm_app_runtime::ui::parse_ui_action_result_str(status_val.as_str().unwrap()).unwrap();
    assert!(!status_res.patch["previewLines"].as_array().unwrap().is_empty());

    // 6. stream_logs emits RunJob & jobs.tailLogs validates unit key
    let stream_val = mgr
        .invoke(
            "serverbox.services",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "stream_logs", "payload": json!({"key": "system:sshd.service"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let stream_res = sbm_app_runtime::ui::parse_ui_action_result_str(stream_val.as_str().unwrap()).unwrap();
    assert!(stream_res.effects.iter().any(|e| matches!(
        e,
        sbm_app_runtime::ui::UiEffect::RunJob { method, .. } if method == "tailLogs"
    )));

    let job_code = mgr
        .invoke("serverbox.services", ExportKind::Job, "tailLogs", &json!({"unit": "system:sshd.service"}), host.clone())
        .await
        .unwrap();
    assert_eq!(job_code, json!(0));
    assert!(host.job_cmds.lock().unwrap()[0].contains("journalctl"));

    let bad_job = mgr
        .invoke("serverbox.services", ExportKind::Job, "tailLogs", &json!({"unit": "system:nonexistent.service; id"}), host.clone())
        .await;
    assert!(bad_job.is_err());

    // 7. Card & API
    let card_val = mgr.invoke("serverbox.services", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    let api_val = mgr.invoke("serverbox.services", ExportKind::Api, "listServices", &json!({}), host).await.unwrap();
    let api_json: serde_json::Value = serde_json::from_str(api_val.as_str().unwrap()).unwrap();
    assert_eq!(api_json["available"], json!(true));
    assert_eq!(api_json["units"].as_array().unwrap().len(), 4);
}

#[tokio::test]
async fn bundled_lk_firewall_plugin_runs_end_to_end_in_wasmtime() {
    let fsba_path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../assets/plugins/serverbox.firewall.fsba");
    if !fsba_path.is_file() {
        panic!("missing bundled plugin artifact at {} — run `python3 scripts/plugin-dev.py build-bundled`", fsba_path.display());
    }

    struct MockFirewallHost {
        root_calls: std::sync::atomic::AtomicUsize,
        root_scripts: std::sync::Mutex<Vec<String>>,
        deny_root: std::sync::atomic::AtomicBool,
    }

    #[async_trait]
    impl AppHost for MockFirewallHost {
        async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if script.contains("SrvBoxFw.Ufw") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"SrvBoxFw.Os\tLinux\nSrvBoxFw.Ufw\tyes\nSrvBoxFw.Uid\t1000\nSrvBoxFw.Ssh\t10.0.0.5 54321 10.0.0.1 22\nSrvBoxFw.Iface\teth0\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            if self.deny_root.load(std::sync::atomic::Ordering::SeqCst) {
                return Err(AppError::PermissionDenied("Sudo password cancelled".into()));
            }
            if script.contains("SrvBoxUfw.Defaults") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: concat!(
                        "SrvBoxUfw.Version\tufw 0.36.2\n",
                        "SrvBoxUfw.Status\tStatus: active\n",
                        "SrvBoxUfw.Defaults\n",
                        "IPV6=yes\n",
                        "DEFAULT_INPUT_POLICY=DROP\n",
                        "DEFAULT_OUTPUT_POLICY=ACCEPT\n",
                        "DEFAULT_FORWARD_POLICY=DROP\n",
                        "SrvBoxUfw.Conf\n",
                        "LOGLEVEL=low\n",
                        "SrvBoxUfw.V4\n",
                        "### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in comment=535348\n",
                        "### tuple ### allow tcp 443 0.0.0.0/0 any 0.0.0.0/0 in\n",
                        "SrvBoxUfw.V6\n",
                        "### tuple ### allow tcp 22 ::/0 any ::/0 in comment=535348\n",
                        "SrvBoxUfw.Apps\n",
                        "Profile: OpenSSH\n",
                        "Ports:\n",
                        " 22/tcp\n",
                    )
                    .as_bytes()
                    .to_vec(),
                    stderr: Vec::new(),
                });
            }
            self.root_scripts.lock().unwrap().push(script);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let bytes = std::fs::read(&fsba_path).unwrap();
    let snap = mgr.install_fsba(&bytes, "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.firewall");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockFirewallHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        root_scripts: std::sync::Mutex::new(Vec::new()),
        deny_root: std::sync::atomic::AtomicBool::new(false),
    });

    // 1. Validate reactive UI spec
    let spec_val = mgr.invoke("serverbox.firewall", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();
    assert_eq!(spec.init_action.as_deref(), Some("load"));

    // 2. Card must use non-root probe only (zero exec_root calls)
    let card_val = mgr.invoke("serverbox.firewall", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    // 3. Load UFW rules
    let load_val = mgr
        .invoke("serverbox.firewall", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["kind"], json!("ufw"));
    assert_eq!(load_res.patch["statusBadge"], json!("ufw 0.36.2 · Active"));
    let rules = load_res.patch["ufwRules"].as_array().unwrap();
    assert_eq!(rules.len(), 2);

    // 4. Propose deleting SSH rule -> opens confirm_plan sheet with lockout warning & keep-open default
    let tuples_json = rules[0]["tuplesJson"].as_str().unwrap();
    let propose_val = mgr
        .invoke(
            "serverbox.firewall",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "propose", "payload": json!({"op": "ufw_delete", "tuplesJson": tuples_json}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let propose_res = sbm_app_runtime::ui::parse_ui_action_result_str(propose_val.as_str().unwrap()).unwrap();
    assert_eq!(propose_res.patch["planHasKeepOpen"], json!(true));
    assert_eq!(propose_res.patch["planKeepOpen"], json!(true));
    assert!(propose_res.effects.iter().any(|e| matches!(
        e,
        sbm_app_runtime::ui::UiEffect::OpenSheet { sheet } if sheet == "confirm_plan"
    )));

    // 5. Stale fingerprint must NOT execute
    let change_json = propose_res.patch["planChangeJson"].as_str().unwrap();
    let fp = propose_res.patch["planFingerprint"].as_str().unwrap();
    mgr.invoke(
        "serverbox.firewall",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "apply_plan", "payload": json!({"planChangeJson": change_json, "planFingerprint": "stale", "planKeepOpen": true}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    assert!(host.root_scripts.lock().unwrap().is_empty());

    // 6. Matching fingerprint with keep-open prepends TCP:22 allow BEFORE delete
    mgr.invoke(
        "serverbox.firewall",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "apply_plan", "payload": json!({"planChangeJson": change_json, "planFingerprint": fp, "planKeepOpen": true}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    {
        let scripts = host.root_scripts.lock().unwrap();
        assert_eq!(scripts.len(), 1);
        let allow_pos = scripts[0].find("ufw prepend allow in proto tcp from any to any port 22").expect("keep-open allow");
        let del_pos = scripts[0].find("ufw --force delete").expect("delete");
        assert!(allow_pos < del_pos, "keep-open rule must precede delete");
    }

    // 7. Safe add rule executes immediately and reloads inline without confirmation sheet
    let add_val = mgr
        .invoke(
            "serverbox.firewall",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "propose", "payload": json!({"op": "ufw_add", "ufwAddAction": "allow", "ufwAddFlow": "incoming", "ufwAddProto": "tcp", "ufwAddPort": "8443"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let add_res = sbm_app_runtime::ui::parse_ui_action_result_str(add_val.as_str().unwrap()).unwrap();
    assert_eq!(add_res.patch["kind"], json!("ufw"));
    assert_eq!(host.root_scripts.lock().unwrap().len(), 2);
    assert!(host.root_scripts.lock().unwrap()[1].contains("ufw allow in proto tcp from any to any port 8443"));

    // 8. API export
    let api_val = mgr.invoke("serverbox.firewall", ExportKind::Api, "getStatus", &json!({"kind": null}), host.clone()).await.unwrap();
    let api_json: serde_json::Value = serde_json::from_str(api_val.as_str().unwrap()).unwrap();
    assert_eq!(api_json["available"], json!(true));
    assert_eq!(api_json["kind"], json!("ufw"));

    // 9. Graceful needsRoot banner when sudo is cancelled instead of stuck loading
    host.deny_root.store(true, std::sync::atomic::Ordering::SeqCst);
    let locked_val = mgr
        .invoke("serverbox.firewall", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host)
        .await
        .unwrap();
    let locked_res = sbm_app_runtime::ui::parse_ui_action_result_str(locked_val.as_str().unwrap()).unwrap();
    assert_eq!(locked_res.patch["needsRoot"], json!(true));
    assert_eq!(locked_res.patch["statusBadge"], json!("ufw · Active"));
    assert_eq!(locked_res.patch["hasBoth"], json!(false));
}

#[tokio::test]
async fn bundled_lk_storage_plugin_runs_end_to_end_in_wasmtime() {
    let repo_root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let fsba_path = repo_root.join("assets/plugins/serverbox.storage.fsba");
    if !fsba_path.exists() {
        eprintln!(
            "skipping serverbox.storage e2e: {} not built (run `python3 scripts/plugin-dev.py build-bundled`)",
            fsba_path.display()
        );
        return;
    }

    struct MockStorageHost {
        root_calls: std::sync::atomic::AtomicUsize,
        root_scripts: std::sync::Mutex<Vec<String>>,
    }

    #[async_trait]
    impl AppHost for MockStorageHost {
        async fn exec(&self, cmd: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if cmd.contains("### lsblk") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: concat!(
                        "### os\nLinux\n",
                        "### user\nlk\n",
                        "### lsblk\n",
                        r#"{"blockdevices":[{"name":"sda","path":"/dev/sda","type":"disk","size":500107862016,"model":"Samsung SSD","rota":false,"tran":"sata","rm":false,"ro":false,"mountpoints":[null],"children":[{"name":"sda1","path":"/dev/sda1","type":"part","size":499570991104,"fstype":"ext4","mountpoints":["/"],"fsavail":"400000000000","fsused":"60000000000"}]},{"name":"sdb","path":"/dev/sdb","type":"disk","size":10737418240,"model":"Data Disk","rota":true,"tran":"sata","rm":false,"ro":false,"mountpoints":[null]}]}"#,
                        "\n### mdstat\n",
                        "### zpool\n",
                        "### zstatus\n",
                        "### tools\nmdadm\nzpool\nsmartctl\nmkfs.ext4\nsfdisk\nwipefs\ncryptsetup\n",
                    )
                    .as_bytes()
                    .to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("smartctl") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"### /dev/sda\n{\"sbm_locked\":true}\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, cmd: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            self.root_scripts.lock().unwrap().push(cmd);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let bytes = std::fs::read(&fsba_path).unwrap();
    let snap = mgr.install_fsba(&bytes, "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.storage");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockStorageHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        root_scripts: std::sync::Mutex::new(Vec::new()),
    });

    // 1. Validate reactive UI spec against host bounds
    let spec_val = mgr.invoke("serverbox.storage", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    let spec = sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();
    assert_eq!(spec.init_action.as_deref(), Some("load"));

    // 2. Card must be strictly non-root (zero exec_root calls)
    let card_val = mgr.invoke("serverbox.storage", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    // 3. Load non-root view + locked SMART banner
    let load_val = mgr
        .invoke("serverbox.storage", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["diskCountText"], json!("2"));
    assert_eq!(load_res.patch["mountedCountText"], json!("1"));
    assert_eq!(load_res.patch["smartLocked"], json!(true));
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    // 4. Execute confirmed format on free /dev/sdb runs wipefs + mkfs.ext4 via exec_root
    let prep = mgr
        .invoke(
            "serverbox.storage",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "prepare_confirm", "payload": json!({"op": "format", "activeDevice": "/dev/sdb", "formatFs": "ext4", "formatLabel": "backup", "formatEncrypt": false}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let prep_res = sbm_app_runtime::ui::parse_ui_action_result_str(prep.as_str().unwrap()).unwrap();
    let act_json = prep_res.patch["confirmActionJson"].as_str().unwrap();

    // Wrong confirmation word must not execute
    mgr.invoke(
        "serverbox.storage",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "execute_confirmed", "payload": json!({"confirmActionJson": act_json, "confirmExpected": "/dev/sdb", "confirmInput": "wrong"}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    assert!(host.root_scripts.lock().unwrap().is_empty());

    // Exact confirmation word executes checked root script
    mgr.invoke(
        "serverbox.storage",
        ExportKind::Ui,
        "action",
        &json!({"actionId": "execute_confirmed", "payload": json!({"confirmActionJson": act_json, "confirmExpected": "/dev/sdb", "confirmInput": "/dev/sdb"}).to_string()}),
        host.clone(),
    )
    .await
    .unwrap();
    {
        let scripts = host.root_scripts.lock().unwrap();
        assert_eq!(scripts.len(), 1);
        assert!(scripts[0].contains("mkfs.ext4 -F -L 'backup' '/dev/sdb'"));
    }

    // 5. API export
    let api_val = mgr.invoke("serverbox.storage", ExportKind::Api, "getView", &json!({}), host.clone()).await.unwrap();
    let api_json: serde_json::Value = serde_json::from_str(api_val.as_str().unwrap()).unwrap();
    assert_eq!(api_json["free"], json!(["/dev/sdb"]));
}

#[tokio::test]
async fn bundled_lk_shares_plugin_runs_end_to_end_in_wasmtime() {
    let repo_root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let fsba_path = repo_root.join("assets/plugins/serverbox.shares.fsba");
    if !fsba_path.exists() {
        return;
    }

    struct MockSharesHost {
        root_calls: std::sync::atomic::AtomicUsize,
        root_scripts: std::sync::Mutex<Vec<String>>,
    }

    #[async_trait]
    impl AppHost for MockSharesHost {
        async fn exec(&self, cmd: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if cmd.contains("### os") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: concat!(
                        "### os\nLinux\n",
                        "### tools\nsmbd\ntestparm\nsmbpasswd\nexportfs\n",
                        "### active\nsmbd\nnfs-server\n",
                        "### smb\n[media]\n\tpath = /srv/media\n\tread only = No\n",
                        "### smbManaged\n[media]\n\tpath = /srv/media\n\tread only = no\n",
                        "### nfs\n",
                        "### nfsManaged\n/srv/backup 192.168.1.0/24(rw,sync,no_subtree_check)\n",
                        "### uidMin\n1000\n",
                        "### passwd\nlk:x:1000:1000:lk:/home/lk:/bin/bash\n",
                        "### mounts\n{\"blockdevices\":[{\"mountpoints\":[\"/srv/media\",\"/srv/backup\"]}]}\n",
                    )
                    .as_bytes()
                    .to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, cmd: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            self.root_scripts.lock().unwrap().push(cmd);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let snap = mgr.install_fsba(&std::fs::read(&fsba_path).unwrap(), "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.shares");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockSharesHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        root_scripts: std::sync::Mutex::new(Vec::new()),
    });

    let spec_val = mgr.invoke("serverbox.shares", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();

    // Card must be strictly non-root
    let card_val = mgr.invoke("serverbox.shares", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    let load_val = mgr
        .invoke("serverbox.shares", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["smbCountText"], json!("1"));
    assert_eq!(load_res.patch["nfsCountText"], json!("1"));
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);
}

#[tokio::test]
async fn bundled_lk_iperf_plugin_runs_end_to_end_in_wasmtime() {
    let repo_root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let fsba_path = repo_root.join("assets/plugins/serverbox.iperf.fsba");
    if !fsba_path.exists() {
        return;
    }

    struct MockIperfHost {
        root_calls: std::sync::atomic::AtomicUsize,
        job_cmds: std::sync::Mutex<Vec<String>>,
    }

    #[async_trait]
    impl AppHost for MockIperfHost {
        async fn exec(&self, cmd: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if cmd.contains("iperf3") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"### bin\n/usr/bin/iperf3\n### version\niperf 3.16 (cJSON 1.7.15)\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, _cmd: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn job_run(&self, command: String) -> Result<i32, AppError> {
            self.job_cmds.lock().unwrap().push(command);
            Ok(0)
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let snap = mgr.install_fsba(&std::fs::read(&fsba_path).unwrap(), "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.iperf");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockIperfHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        job_cmds: std::sync::Mutex::new(Vec::new()),
    });

    let spec_val = mgr.invoke("serverbox.iperf", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();

    let card_val = mgr.invoke("serverbox.iperf", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    let load_val = mgr
        .invoke("serverbox.iperf", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["unavailable"], json!(false));

    let probe_api = mgr.invoke("serverbox.iperf", ExportKind::Api, "probe", &json!({}), host.clone()).await.unwrap();
    assert!(probe_api.as_str().unwrap().contains("iperf3"));

    let run_val = mgr
        .invoke(
            "serverbox.iperf",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "start_client", "payload": json!({"host": "10.0.0.1", "port": "5201", "protocol": "tcp", "duration": "10", "streams": "4"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let run_res = sbm_app_runtime::ui::parse_ui_action_result_str(run_val.as_str().unwrap()).unwrap();
    assert!(run_res.effects.iter().any(|e| matches!(e, sbm_app_runtime::ui::UiEffect::RunJob { method, .. } if method == "runClient")));

    let code = mgr
        .invoke(
            "serverbox.iperf",
            ExportKind::Job,
            "runClient",
            &json!({"host": "10.0.0.1", "port": 5201, "protocol": "tcp", "duration": 10, "streams": 4, "reverse": false, "bitrate": ""}),
            host.clone(),
        )
        .await
        .unwrap();
    assert_eq!(code, json!(0));
    let srv_code = mgr
        .invoke(
            "serverbox.iperf",
            ExportKind::Job,
            "runServer",
            &json!({"port": 5201, "bindAddr": "", "oneOff": true}),
            host.clone(),
        )
        .await
        .unwrap();
    assert_eq!(srv_code, json!(0));
    assert_eq!(host.job_cmds.lock().unwrap().len(), 2);
    assert!(host.job_cmds.lock().unwrap()[0].contains("iperf3"));
    assert!(host.job_cmds.lock().unwrap()[1].contains("iperf3 -s"));
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);
}

#[tokio::test]
async fn bundled_lk_process_plugin_runs_end_to_end_in_wasmtime() {
    let repo_root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let fsba_path = repo_root.join("assets/plugins/serverbox.process.fsba");
    if !fsba_path.exists() {
        return;
    }

    struct MockProcHost {
        root_calls: std::sync::atomic::AtomicUsize,
        store: std::sync::Mutex<std::collections::HashMap<(String, String), Vec<u8>>>,
    }

    #[async_trait]
    impl AppHost for MockProcHost {
        async fn exec(&self, cmd: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if cmd.contains("SrvBoxProc.Os") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: concat!(
                        "SrvBoxProc.Os Linux\n",
                        "SrvBoxProc.Now 1700000000\n",
                        "SrvBoxProc.Load 0.42 0.35 0.28\n",
                        "PID PPID USER %CPU %MEM VSZ RSS TTY STAT NI NLWP TIME ELAPSED START_ID READ_BYTES WRITE_BYTES COMMAND\n",
                        "123 1 root 12.5 1.2 102400 20480 ? S 0 2 00:01:00 01:00:00 100 4096 8192 nginx: worker process\n",
                        "456 1 lk 3.0 0.5 51200 10240 ? R 0 1 00:00:10 00:10:00 200 1024 2048 /usr/bin/python3 app.py\n",
                    )
                    .as_bytes()
                    .to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("SrvBoxProc.Kill") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"SrvBoxProc.Kill.Ok\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, _cmd: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn store_get(
            &self,
            bucket: String,
            key: String,
        ) -> Result<Option<Vec<u8>>, AppError> {
            Ok(self.store.lock().unwrap().get(&(bucket, key)).cloned())
        }

        async fn store_set(
            &self,
            bucket: String,
            key: String,
            value: Vec<u8>,
            _ttl_secs: Option<u32>,
        ) -> Result<(), AppError> {
            self.store.lock().unwrap().insert((bucket, key), value);
            Ok(())
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let snap = mgr.install_fsba(&std::fs::read(&fsba_path).unwrap(), "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.process");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockProcHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        store: std::sync::Mutex::new(std::collections::HashMap::new()),
    });

    let spec_val = mgr.invoke("serverbox.process", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();

    let card_val = mgr.invoke("serverbox.process", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    let load_val = mgr
        .invoke("serverbox.process", ExportKind::Ui, "action", &json!({"actionId": "load", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let load_res = sbm_app_runtime::ui::parse_ui_action_result_str(load_val.as_str().unwrap()).unwrap();
    assert_eq!(load_res.patch["totalCountText"], json!("2"));
    let api_list = mgr.invoke("serverbox.process", ExportKind::Api, "listProcesses", &json!({}), host.clone()).await.unwrap();
    assert!(api_list.as_str().unwrap().contains("nginx"));
    let sig_val = mgr
        .invoke(
            "serverbox.process",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "signal", "payload": json!({"sig": "term", "pid": 456, "startId": "200", "os": "Linux"}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let sig_res = sbm_app_runtime::ui::parse_ui_action_result_str(sig_val.as_str().unwrap()).unwrap();
    assert!(!sig_res.effects.is_empty());
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);
}

#[tokio::test]
async fn bundled_lk_benchmark_plugin_runs_end_to_end_in_wasmtime() {
    let repo_root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let fsba_path = repo_root.join("assets/plugins/serverbox.benchmark.fsba");
    if !fsba_path.exists() {
        return;
    }

    struct MockBenchHost {
        root_calls: std::sync::atomic::AtomicUsize,
        store: std::sync::Mutex<std::collections::HashMap<(String, String), Vec<u8>>>,
        installed: std::sync::atomic::AtomicBool,
    }

    #[async_trait]
    impl AppHost for MockBenchHost {
        async fn exec(&self, cmd: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            if cmd.contains("SBM_BENCH_SCRIPT_OK") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"Linux\nSBM_BENCH_SCRIPT_MISSING\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("SBM_BENCH_SCRIPT_INSTALLED") {
                let bytes = stdin.unwrap_or_default();
                assert!(String::from_utf8_lossy(&bytes).starts_with("#!/bin/bash"));
                self.installed.store(true, std::sync::atomic::Ordering::SeqCst);
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"SBM_BENCH_SCRIPT_INSTALLED\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("SBM_BENCH_STARTED") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"SBM_BENCH_STARTED\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("SBM_BENCH_STATE") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: concat!(
                        "SBM_BENCH_STATE exit=0 alive=0 started=1 pid=1\n",
                        "SBM_BENCH_JSON\n",
                        r#"{"version":"v2026-07-24","cpu":{"model":"AMD EPYC","cores":4},"fio":[{"bs":"4k","speed_rw":200000,"speed_units":"KBps"}]}"#,
                        "\nSBM_BENCH_PS\nSBM_BENCH_LOG\ndone\n",
                    )
                    .as_bytes()
                    .to_vec(),
                    stderr: Vec::new(),
                });
            }
            if cmd.contains("date -u") {
                return Ok(ExecOutput {
                    status: 0,
                    stdout: b"2026-12-14T01:00:00Z\n".to_vec(),
                    stderr: Vec::new(),
                });
            }
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn exec_root(&self, _cmd: String) -> Result<ExecOutput, AppError> {
            self.root_calls.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            Ok(ExecOutput { status: 0, stdout: Vec::new(), stderr: Vec::new() })
        }

        async fn store_get(
            &self,
            bucket: String,
            key: String,
        ) -> Result<Option<Vec<u8>>, AppError> {
            Ok(self.store.lock().unwrap().get(&(bucket, key)).cloned())
        }

        async fn store_set(
            &self,
            bucket: String,
            key: String,
            value: Vec<u8>,
            _ttl_secs: Option<u32>,
        ) -> Result<(), AppError> {
            self.store.lock().unwrap().insert((bucket, key), value);
            Ok(())
        }
    }

    let td = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    let snap = mgr.install_fsba(&std::fs::read(&fsba_path).unwrap(), "en", true).unwrap();
    assert_eq!(snap.id, "serverbox.benchmark");
    assert!(snap.has_native_ui);

    let host = Arc::new(MockBenchHost {
        root_calls: std::sync::atomic::AtomicUsize::new(0),
        store: std::sync::Mutex::new(std::collections::HashMap::new()),
        installed: std::sync::atomic::AtomicBool::new(false),
    });

    let spec_val = mgr.invoke("serverbox.benchmark", ExportKind::Ui, "spec", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_spec_str(spec_val.as_str().unwrap()).unwrap();

    let card_val = mgr.invoke("serverbox.benchmark", ExportKind::Ui, "card", &json!({}), host.clone()).await.unwrap();
    sbm_app_runtime::ui::parse_ui_tree_str(card_val.as_str().unwrap()).unwrap();
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);

    // Start installs vendored YABS via stdin and starts detached launcher
    let start_val = mgr
        .invoke(
            "serverbox.benchmark",
            ExportKind::Ui,
            "action",
            &json!({"actionId": "start", "payload": json!({"optDisk": true, "optNetwork": false, "optCpu": false}).to_string()}),
            host.clone(),
        )
        .await
        .unwrap();
    let start_res = sbm_app_runtime::ui::parse_ui_action_result_str(start_val.as_str().unwrap()).unwrap();
    assert!(host.installed.load(std::sync::atomic::Ordering::SeqCst));
    assert_eq!(start_res.patch["isRunning"], json!(true));

    // Poll reconciles completed run and stores parsed metrics
    let poll_val = mgr
        .invoke("serverbox.benchmark", ExportKind::Ui, "action", &json!({"actionId": "poll", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let poll_res = sbm_app_runtime::ui::parse_ui_action_result_str(poll_val.as_str().unwrap()).unwrap();
    assert_eq!(poll_res.patch["isRunning"], json!(false));
    assert_eq!(poll_res.patch["completedDeltaText"], json!("1 completed"));

    let run_id = poll_res.patch["runs"][0]["id"].as_str().unwrap().to_string();
    let cmp_val = mgr
        .invoke("serverbox.benchmark", ExportKind::Ui, "action", &json!({"actionId": "open_compare", "payload": "{}"}), host.clone())
        .await
        .unwrap();
    let cmp_res = sbm_app_runtime::ui::parse_ui_action_result_str(cmp_val.as_str().unwrap()).unwrap();
    assert!(!cmp_res.effects.is_empty());

    let del_val = mgr
        .invoke("serverbox.benchmark", ExportKind::Ui, "action", &json!({"actionId": "delete_run", "payload": json!({"id": run_id}).to_string()}), host.clone())
        .await
        .unwrap();
    let del_res = sbm_app_runtime::ui::parse_ui_action_result_str(del_val.as_str().unwrap()).unwrap();
    assert_eq!(del_res.patch["runsCountText"], json!("0"));
    assert_eq!(host.root_calls.load(std::sync::atomic::Ordering::SeqCst), 0);
}

#[test]
fn unresolved_installed_allows_recovery_while_unresolved_dev_is_protected() {
    const MINIMAL_COMPONENT_WASM: &[u8] = b"\x00asm\x0d\x00\x01\x00";
    let td = tempdir().unwrap();
    let packages_dir = td.path().join("packages");
    std::fs::create_dir_all(&packages_dir).unwrap();

    // Write a valid `.fsba` whose wasm is invalid/incompatible (simulating a
    // pre-upgrade WIT component that passes archive validation but fails
    // ComponentBackend::load_with_engine).
    let old_manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "cron",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Cron",
        "glyph": "clock",
        "tone": "teal",
        "permissions": ["process", "root"]
    }))
    .unwrap();
    let old_fsba = make_fsba(&old_manifest, b"\x00asm\x01\x00\x00\x00");
    let old_path = packages_dir.join("lk.cron-old-1.fsba");
    std::fs::write(&old_path, &old_fsba).unwrap();

    // Tampered on-disk package: valid minimal component, unsigned, claiming the
    // id of a previously signed registry record.
    let tampered_manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "tampered_signed",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Tampered",
        "glyph": "clock",
        "tone": "teal",
        "permissions": ["process"]
    }))
    .unwrap();
    let tampered_fsba = make_fsba(&tampered_manifest, MINIMAL_COMPONENT_WASM);
    let tampered_path = packages_dir.join("lk.tampered_signed-1.fsba");
    std::fs::write(&tampered_path, &tampered_fsba).unwrap();

    let missing_dev = td.path().join("unmounted-dev-dir");
    let registry = json!({
        "plugins": [
            {
                "id": "lk.cron",
                "source": { "kind": "installed", "file": old_path },
                "enabled": false,
                "approved_permissions": ["process", "root"]
            },
            {
                "id": "lk.missing_legacy",
                "source": { "kind": "installed", "file": packages_dir.join("missing-legacy.fsba") },
                "enabled": false,
                "approved_permissions": ["process"]
            },
            {
                "id": "lk.dev_missing",
                "source": { "kind": "devDir", "dir": missing_dev },
                "enabled": true,
                "approved_permissions": ["process"]
            },
            {
                "id": "lk.signed_old",
                "source": { "kind": "installed", "file": packages_dir.join("missing-signed.fsba") },
                "enabled": true,
                "approved_permissions": ["process"],
                "signer": "ed25519:deadbeef"
            },
            {
                "id": "lk.tampered_signed",
                "source": { "kind": "installed", "file": tampered_path },
                "enabled": true,
                "approved_permissions": ["process"],
                "signer": "ed25519:deadbeef"
            }
        ]
    });
    std::fs::write(
        td.path().join("registry.json"),
        serde_json::to_vec_pretty(&registry).unwrap(),
    )
    .unwrap();

    let mgr = PluginManager::new(td.path().to_path_buf()).unwrap();
    // The tampered unsigned package for `lk.tampered_signed` must NOT load live.
    assert!(mgr.list("en").is_empty());

    // All records remain tracked in the registry, but only the unresolved dev
    // mount blocks bundled seeding.
    assert!(mgr.has_known_id("lk.cron"));
    assert!(!mgr.has_live_or_unresolved_dev("lk.cron"));
    assert!(mgr.has_known_id("lk.dev_missing"));
    assert!(mgr.has_live_or_unresolved_dev("lk.dev_missing"));
    assert!(mgr.has_known_id("lk.tampered_signed"));
    assert!(!mgr.has_live_or_unresolved_dev("lk.tampered_signed"));

    // Replacing the verified unresolved installed plugin with a valid `.fsba`
    // restores it, preserves `enabled` and `prev_approved ∩ declared`, and
    // removes the stale archive from disk.
    let new_cron_manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "cron",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Cron",
        "glyph": "schedule",
        "tone": "teal",
        "permissions": ["process", "status"]
    }))
    .unwrap();
    let new_cron_fsba = make_fsba(&new_cron_manifest, MINIMAL_COMPONENT_WASM);
    let snap = mgr.install_fsba(&new_cron_fsba, "en", false).unwrap();
    assert_eq!(snap.id, "lk.cron");
    assert!(!snap.enabled, "prior enabled=false must be preserved across recovery");
    assert_eq!(
        snap.approved_permissions,
        vec!["process".to_string()],
        "approved_permissions must intersect prior approvals with new manifest"
    );
    assert_eq!(snap.pending_permissions, vec!["status".to_string()]);
    assert!(!old_path.exists(), "stale unresolved .fsba archive must be removed");
    assert!(mgr.has_live_or_unresolved_dev("lk.cron"));

    // Replacing a legacy unresolved record whose archive is missing and which
    // has no persisted signer (`signer_verified == false`) must NOT inherit
    // `approved_permissions`, while preserving `enabled`.
    let legacy_manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "missing_legacy",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Legacy",
        "glyph": "clock",
        "tone": "teal",
        "permissions": ["process"]
    }))
    .unwrap();
    let legacy_fsba = make_fsba(&legacy_manifest, MINIMAL_COMPONENT_WASM);
    let legacy_snap = mgr.install_fsba(&legacy_fsba, "en", false).unwrap();
    assert!(!legacy_snap.enabled);
    assert!(
        legacy_snap.approved_permissions.is_empty(),
        "unverified unresolved record must not grant prior permissions"
    );
    assert_eq!(legacy_snap.pending_permissions, vec!["process".to_string()]);

    // Attempting to replace a signed unresolved record with an unsigned package
    // must still be rejected with PublisherChanged.
    let unsigned_hijack_manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "signed_old",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Hijack",
        "glyph": "clock",
        "tone": "teal",
        "permissions": ["process"]
    }))
    .unwrap();
    let unsigned_hijack = make_fsba(&unsigned_hijack_manifest, MINIMAL_COMPONENT_WASM);
    let err = mgr.install_fsba(&unsigned_hijack, "en", false).unwrap_err();
    assert!(
        matches!(err, ManagerError::PublisherChanged),
        "expected PublisherChanged, got {err:?}"
    );
    let err2 = mgr.install_fsba(&tampered_fsba, "en", false).unwrap_err();
    assert!(
        matches!(err2, ManagerError::PublisherChanged),
        "expected PublisherChanged for tampered signed record, got {err2:?}"
    );
}

#[test]
fn cached_metadata_restores_lazily_and_prunes_orphan_cwasm_cache() {
    const MINIMAL_COMPONENT_WASM: &[u8] = b"\x00asm\x0d\x00\x01\x00";
    let dir = tempfile::tempdir().unwrap();
    let root = dir.path().to_path_buf();
    let manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "lazy_probe",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Lazy Probe",
        "glyph": "clock",
        "tone": "teal",
        "permissions": []
    }))
    .unwrap();
    let fsba = make_fsba(&manifest, MINIMAL_COMPONENT_WASM);

    let active_digest = {
        let mgr = PluginManager::new(root.clone()).unwrap();
        let snap = mgr.install_fsba(&fsba, "en", true).unwrap();
        assert_eq!(snap.id, "lk.lazy_probe");
        snap.wasm_digest
    };

    // Seed an orphan .cwasm artifact in cache/ and confirm a fresh manager
    // restores from cached_meta and deletes only the orphan file.
    let cache_dir = root.join("cache");
    let orphan = cache_dir.join("0000000000000000-pulley64.cwasm");
    std::fs::write(&orphan, b"stale-cache").unwrap();

    let mgr2 = PluginManager::new(root.clone()).unwrap();
    let listed = mgr2.list("en");
    assert_eq!(listed.len(), 1);
    assert_eq!(listed[0].id, "lk.lazy_probe");
    assert_eq!(listed[0].wasm_digest, active_digest);
    assert!(!orphan.exists(), "orphan .cwasm cache file should be pruned on restore");
}

#[test]
fn install_fsba_with_grants_honors_only_fresh_installs() {
    const MINIMAL_COMPONENT_WASM: &[u8] = b"\x00asm\x0d\x00\x01\x00";
    let dir = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(dir.path().to_path_buf()).unwrap();
    let manifest = serde_json::to_vec(&json!({
        "publisher": "lk",
        "name": "partial_grant",
        "version": "0.1.0",
        "api": 2,
        "kind": "wasm",
        "title": "Partial Grant",
        "glyph": "shield",
        "tone": "teal",
        "permissions": ["status", "process"]
    }))
    .unwrap();
    let fsba = make_fsba(&manifest, MINIMAL_COMPONENT_WASM);

    // Fresh install intersects `pre_approved_permissions` with declared permissions
    // and honors `initial_enabled`.
    let grants = vec!["status".to_string(), "root".to_string(), "status".to_string()];
    let snap1 = mgr
        .install_fsba_with_grants(&fsba, "en", false, None, Some(&grants), Some(false))
        .unwrap();
    assert_eq!(snap1.approved_permissions, vec!["status".to_string()]);
    assert_eq!(snap1.pending_permissions, vec!["process".to_string()]);
    assert!(!snap1.enabled);

    // Existing live record must ignore `pre_approved_permissions` and `initial_enabled`.
    let wider = vec!["status".to_string(), "process".to_string()];
    let snap2 = mgr
        .install_fsba_with_grants(&fsba, "en", false, None, Some(&wider), Some(true))
        .unwrap();
    assert_eq!(snap2.approved_permissions, vec!["status".to_string()]);
    assert_eq!(snap2.pending_permissions, vec!["process".to_string()]);
    assert!(!snap2.enabled);

    // Unresolved registry record (`prev.is_none() && unresolved.is_some()`) must
    // also ignore `pre_approved_permissions` and `initial_enabled`.
    let dir2 = tempfile::tempdir().unwrap();
    let root2 = dir2.path().to_path_buf();
    let missing_path = root2.join("packages/missing.fsba");
    std::fs::write(
        root2.join("registry.json"),
        serde_json::to_vec(&json!({
            "plugins": [{
                "id": "lk.partial_grant",
                "source": { "kind": "installed", "file": missing_path },
                "enabled": false,
                "approved_permissions": ["status"]
            }]
        }))
        .unwrap(),
    )
    .unwrap();
    let mgr_unresolved = PluginManager::new(root2).unwrap();
    let snap3 = mgr_unresolved
        .install_fsba_with_grants(&fsba, "en", false, None, Some(&wider), Some(true))
        .unwrap();
    assert!(snap3.approved_permissions.is_empty());
    assert!(!snap3.enabled);
}

#[tokio::test]
async fn dispatch_hook_filtered_skips_excluded_plugins() {
    let dir = tempfile::tempdir().unwrap();
    let mgr = PluginManager::new(dir.path().to_path_buf()).unwrap();
    let ev = sbm_app_runtime::hooks::HookEvent::ServerConnected(
        sbm_app_runtime::hooks::ServerEvent {
            server_id: "srv-1".into(),
            transport: "ssh".into(),
        },
    );
    let excluded = std::collections::BTreeSet::from(["serverbox.cron".to_string()]);
    let out = mgr
        .dispatch_hook_filtered(&ev, Some(&excluded), |_| {
            Arc::new(MockCronHost {
                crontab: std::sync::Mutex::new(String::new()),
                job_lines: std::sync::Mutex::new(Vec::new()),
                job_scripts: std::sync::Mutex::new(Vec::new()),
            })
        })
        .await;
    assert!(out.is_empty());
}
