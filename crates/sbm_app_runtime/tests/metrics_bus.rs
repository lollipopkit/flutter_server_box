use std::path::PathBuf;
use std::process::Command;
use std::sync::{Arc, OnceLock};

use async_trait::async_trait;
use serde_json::json;
use tempfile::tempdir;

use sbm_app_runtime::engine::build_engine;
use sbm_app_runtime::metrics::{MetricSample, MetricStore, MetricValue};
use sbm_app_runtime::runtime::{
    AppError, AppHost, ComponentBackend, ExportKind, InvokeError, ResidentPoolConfig,
};

fn build_probe_wasm() -> &'static [u8] {
    static BYTES: OnceLock<Vec<u8>> = OnceLock::new();
    BYTES.get_or_init(|| {
        let probe_dir =
            PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../monitor/tests/apps/probe");
        let status = Command::new("cargo")
            .args(["build", "--release", "--target", "wasm32-wasip2"])
            .current_dir(&probe_dir)
            .status()
            .expect("cargo build probe wasm");
        assert!(status.success(), "building sbm_app_probe failed");
        let wasm_path = probe_dir.join("target/wasm32-wasip2/release/sbm_app_probe.wasm");
        std::fs::read(&wasm_path).expect("read sbm_app_probe.wasm")
    })
}

struct MetricsTestHost {
    plugin_id: String,
    target_id: Option<String>,
    store: Arc<MetricStore>,
}

#[async_trait]
impl AppHost for MetricsTestHost {
    fn resident_key(&self) -> Option<String> {
        self.target_id.clone()
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(self.plugin_id.as_str())
    }

    fn metric_target(&self) -> Option<String> {
        self.target_id.clone()
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.store.clone())
    }
}

#[tokio::test]
async fn wasm_metrics_bus_enforces_permissions_namespaces_and_target_isolation() {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let engine = build_engine(false).unwrap();
    let backend = ComponentBackend::load_with_engine_and_pool(
        engine,
        wasm,
        "probe-metrics-test",
        cache.path(),
        ResidentPoolConfig::default(),
    )
    .unwrap();

    let store = Arc::new(MetricStore::new());
    store
        .publish_core(
            "srv-a",
            vec![MetricSample {
                key: "core.cpu.total".into(),
                labels: vec![],
                value: MetricValue::Gauge(37.5),
                ts_ms: 0,
                unit: Some("%".into()),
            }],
        )
        .unwrap();

    let host_a = Arc::new(MetricsTestHost {
        plugin_id: "acme.probe".into(),
        target_id: Some("srv-a".into()),
        store: store.clone(),
    });
    let host_b = Arc::new(MetricsTestHost {
        plugin_id: "acme.probe".into(),
        target_id: Some("srv-b".into()),
        store: store.clone(),
    });

    // 1. Publishing without `metrics` permission is denied.
    let err = backend
        .invoke(
            ExportKind::Api,
            "publishMetric",
            &json!({
                "key": "plugin.acme.probe.temp",
                "labelKey": null,
                "labelVal": null,
                "value": 42.0,
                "unit": "C",
            }),
            vec![],
            host_a.clone(),
            None,
        )
        .await
        .unwrap_err();
    assert!(matches!(err, InvokeError::App(AppError::PermissionDenied(ref p)) if p == "metrics"));

    // 2. Spoofing `core.*` or another plugin's namespace is denied even with `metrics`.
    for spoofed in ["core.cpu.total", "plugin.other.cpu.temp"] {
        let err = backend
            .invoke(
                ExportKind::Api,
                "publishMetric",
                &json!({
                    "key": spoofed,
                    "labelKey": null,
                    "labelVal": null,
                    "value": 99.0,
                    "unit": null,
                }),
                vec!["metrics".into()],
                host_a.clone(),
                None,
            )
            .await
            .unwrap_err();
        assert!(
            matches!(err, InvokeError::App(AppError::PermissionDenied(_))),
            "expected PermissionDenied for {spoofed}, got {err:?}"
        );
    }

    // 3. Publishing own namespace metrics succeeds and populates the ring buffer.
    for val in [41.5, 43.0] {
        backend
            .invoke(
                ExportKind::Api,
                "publishMetric",
                &json!({
                    "key": "plugin.acme.probe.temp",
                    "labelKey": "dev",
                    "labelVal": "nvme0",
                    "value": val,
                    "unit": "C",
                }),
                vec!["metrics".into()],
                host_a.clone(),
                None,
            )
            .await
            .unwrap();
    }

    // 4. Plugin can read its own namespace without `status`, but reading `core.` fails.
    let own = backend
        .invoke(
            ExportKind::Api,
            "queryMetrics",
            &json!({ "prefix": "plugin.acme.probe." }),
            vec!["metrics".into()],
            host_a.clone(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(own.as_array().unwrap().len(), 1);
    assert_eq!(own[0][0], "plugin.acme.probe.temp");
    assert_eq!(own[0][1], 43.0);

    let core_denied = backend
        .invoke(
            ExportKind::Api,
            "queryMetrics",
            &json!({ "prefix": "core." }),
            vec!["metrics".into()],
            host_a.clone(),
            None,
        )
        .await
        .unwrap_err();
    assert!(
        matches!(core_denied, InvokeError::App(AppError::PermissionDenied(ref p)) if p == "status")
    );

    // 5. With `status`, plugin reads `core.cpu.total` and its own series history.
    let core_ok = backend
        .invoke(
            ExportKind::Api,
            "queryMetrics",
            &json!({ "prefix": "core." }),
            vec!["status".into()],
            host_a.clone(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(core_ok[0][0], "core.cpu.total");
    assert_eq!(core_ok[0][1], 37.5);

    let series = backend
        .invoke(
            ExportKind::Api,
            "queryMetricSeries",
            &json!({
                "key": "plugin.acme.probe.temp",
                "labelKey": "dev",
                "labelVal": "nvme0",
                "windowSecs": 300,
            }),
            vec![],
            host_a.clone(),
            None,
        )
        .await
        .unwrap();
    let pts = series.as_array().unwrap();
    assert_eq!(pts.len(), 2);
    assert_eq!(pts[0][1], 41.5);
    assert_eq!(pts[1][1], 43.0);

    // 6. Target isolation: srv-b sees none of srv-a's metrics.
    let b_metrics = backend
        .invoke(
            ExportKind::Api,
            "queryMetrics",
            &json!({ "prefix": "" }),
            vec!["status".into()],
            host_b,
            None,
        )
        .await
        .unwrap();
    assert!(b_metrics.as_array().unwrap().is_empty());

    // 7. Removing plugin cleans its series while preserving core metrics.
    store.remove_plugin("acme.probe");
    assert!(store.host_query_latest("srv-a", "plugin.").is_empty());
    assert_eq!(store.host_query_latest("srv-a", "core.").len(), 1);
}
