//! Its own test binary: the epoch activity count is process-wide.

use std::path::PathBuf;
use std::process::Command;
use std::sync::Arc;
use std::time::Duration;

use async_trait::async_trait;
use serde_json::json;
use tempfile::tempdir;
use tokio::sync::Notify;

use sbm_app_runtime::engine::{build_engine, epoch_active_stores};
use sbm_app_runtime::runtime::{AppError, AppHost, ComponentBackend, ExecOutput, ExportKind, ResidentPoolConfig};

fn build_probe_wasm() -> Vec<u8> {
    let probe_dir = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../monitor/tests/apps/probe");
    let wasm_path = probe_dir.join("target/wasm32-wasip2/release/sbm_app_probe.wasm");
    if !wasm_path.exists() {
        let status = Command::new("cargo")
            .args(["build", "--release", "--target", "wasm32-wasip2"])
            .current_dir(&probe_dir)
            .status()
            .expect("cargo build probe wasm");
        assert!(status.success(), "building sbm_app_probe failed");
    }
    std::fs::read(&wasm_path).expect("read sbm_app_probe.wasm")
}

/// `exec` parks until released, like a long host await.
struct ParkedHost {
    entered: Notify,
    release: Notify,
}

#[async_trait]
impl AppHost for ParkedHost {
    fn resident_key(&self) -> Option<String> {
        Some("srv".into())
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        self.entered.notify_one();
        self.release.notified().await;
        Ok(ExecOutput {
            status: 0,
            stdout: b"done".to_vec(),
            stderr: vec![],
        })
    }
}

#[tokio::test]
async fn host_awaits_and_idle_resident_stores_release_the_epoch_ticker() {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let backend = Arc::new(
        ComponentBackend::load_with_engine_and_pool(
            build_engine(false).unwrap(),
            &wasm,
            "epoch-activity-test",
            cache.path(),
            ResidentPoolConfig::default(),
        )
        .unwrap(),
    );
    let host = Arc::new(ParkedHost {
        entered: Notify::new(),
        release: Notify::new(),
    });

    let call = tokio::spawn({
        let (backend, host) = (backend.clone(), host.clone());
        async move {
            backend
                .invoke(ExportKind::Api, "run", &json!({ "script": "id" }), vec!["process".into()], host, None)
                .await
        }
    });
    tokio::time::timeout(Duration::from_secs(30), host.entered.notified())
        .await
        .expect("guest reached the host call");
    assert_eq!(epoch_active_stores(), 0, "a store parked in a host await keeps the ticker awake");

    host.release.notify_one();
    let out = call.await.unwrap().unwrap();
    assert_eq!(out, "done");
    assert_eq!(backend.pool_stats().idle, 1);
    assert_eq!(epoch_active_stores(), 0, "an idle resident store keeps the ticker awake");
}
