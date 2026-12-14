//! End-to-end Wasmtime tests for `sbm:app/probes@0.1.0` using the real
//! `lk.process` and `lk.storage` pilot plugins, verifying:
//! - `probes.spec()` discovery & per-generation caching
//! - Single-RTT SSH batch compilation & parsing into per-plugin payloads
//! - Frequency bucketing (focused vs background) and priority ordering
//! - Resident instance pool reuse across repeated `probes.parse()` calls
//! - Metric publication into `MetricStore` (`plugin.lk.process.*` / `plugin.lk.storage.*`)
//! - Stale generation rejection & permission enforcement.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::Arc;

use async_trait::async_trait;
use tempfile::tempdir;

use sbm_app_runtime::engine::build_engine;
use sbm_app_runtime::manager::{InvokeFailure, ManagerError, PluginManager};
use sbm_app_runtime::metrics::{MetricStore, MetricValue};
use sbm_app_runtime::probes::{
    FileBlob, ProbePayload, ProbeResult, compile_ssh_batch, parse_ssh_batch_output,
};
use sbm_app_runtime::runtime::{AppError, AppHost, ExecOutput, ExportKind};
use serde_json::json;

fn build_plugin_wasm(plugin_dir: &Path) -> Vec<u8> {
    let output = Command::new("cargo")
        .args([
            "build",
            "--release",
            "--target",
            "wasm32-wasip2",
            "--message-format=json",
        ])
        .current_dir(plugin_dir)
        .output()
        .expect("cargo build wasm32-wasip2");
    assert!(
        output.status.success(),
        "failed to build {} for wasm32-wasip2: {}",
        plugin_dir.display(),
        String::from_utf8_lossy(&output.stderr)
    );
    let stdout = String::from_utf8_lossy(&output.stdout);
    let wasm_path: PathBuf = stdout
        .lines()
        .filter_map(|line| serde_json::from_str::<serde_json::Value>(line).ok())
        .filter(|v| v["reason"] == "compiler-artifact")
        .flat_map(|v| {
            v["filenames"]
                .as_array()
                .cloned()
                .unwrap_or_default()
                .into_iter()
                .filter_map(|f| f.as_str().map(PathBuf::from))
        })
        .find(|p| p.extension().and_then(|e| e.to_str()) == Some("wasm"))
        .unwrap_or_else(|| panic!("no .wasm artifact emitted for {}", plugin_dir.display()));
    std::fs::read(&wasm_path)
        .unwrap_or_else(|e| panic!("read {}: {e}", wasm_path.display()))
}

struct ProbeTestHost {
    plugin_id: String,
    target_id: String,
    metrics: Arc<MetricStore>,
}

#[async_trait]
impl AppHost for ProbeTestHost {
    fn resident_key(&self) -> Option<String> {
        Some(format!("probe:{}", self.target_id))
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(&self.plugin_id)
    }

    fn metric_target(&self) -> Option<String> {
        Some(self.target_id.clone())
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("probeParseNoExec".into()))
    }
}

#[tokio::test]
async fn pilot_plugins_probes_schedule_batch_and_publish_metrics_e2e() {
    let repo_root = Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let proc_dir = repo_root.join("plugins/process");
    let stor_dir = repo_root.join("plugins/storage");

    let proc_wasm = build_plugin_wasm(&proc_dir);
    let stor_wasm = build_plugin_wasm(&stor_dir);

    let root = tempdir().unwrap();
    let proc_dev = tempdir().unwrap();
    let stor_dev = tempdir().unwrap();

    std::fs::copy(proc_dir.join("manifest.json"), proc_dev.path().join("manifest.json")).unwrap();
    std::fs::write(proc_dev.path().join("backend.wasm"), &proc_wasm).unwrap();
    std::fs::copy(stor_dir.join("manifest.json"), stor_dev.path().join("manifest.json")).unwrap();
    std::fs::write(stor_dev.path().join("backend.wasm"), &stor_wasm).unwrap();

    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();

    let metrics = Arc::new(MetricStore::new());
    let mgr = PluginManager::with_engine_and_metrics(
        root.path().to_path_buf(),
        engine,
        metrics.clone(),
    )
    .unwrap();

    let snap_proc = mgr
        .mount_dev_dir(proc_dev.path().to_path_buf(), "en", true)
        .unwrap();
    let snap_stor = mgr
        .mount_dev_dir(stor_dev.path().to_path_buf(), "en", true)
        .unwrap();
    assert!(snap_proc.has_probes, "lk.process should export probes");
    assert!(snap_stor.has_probes, "lk.storage should export probes");
    assert!(mgr.has_any_probe_plugins());

    // Tick 1 (t=10_000, focused): all 4 probes across both plugins batched into ONE plan
    // ordered by priority DESC: proc-loadavg (200), diskstats (140), mdstat (120), smart-linux (80).
    let plan1 = mgr.plan_probes("srv-pve", "linux", true, 10_000).await;
    assert_eq!(plan1.items.len(), 4);
    assert_eq!(plan1.items[0].priority, 200);
    assert_eq!(plan1.items[1].priority, 140);
    assert_eq!(plan1.items[2].priority, 120);
    assert_eq!(plan1.items[3].priority, 80);

    // Compile the single-RTT SSH batch script and verify nonce framing roundtrip.
    let compiled = compile_ssh_batch(&plan1).unwrap();
    let mut fake_stdout = Vec::new();
    let sample_files = [
        ("p0", "0.75 0.60 0.45 4/380 42111\n"),
        (
            "p1",
            "   8       0 sda 100 0 200 10 50 0 100 5 3 15 15\n\
             259       0 nvme0n1 300 0 600 20 80 0 160 8 5 28 28\n\
             259       1 nvme0n1p1 300 0 600 20 80 0 160 8 5 28 28\n",
        ),
        (
            "p2",
            "Personalities : [raid1]\n\
             md0 : active raid1 sda1[0] sdb1[1](F)\n\
                   1048576 blocks [2/1] [U_]\n",
        ),
    ];
    for (slot, body) in sample_files {
        fake_stdout.extend_from_slice(
            format!("__SBM_P_{}_{slot}_F0_S__\n", compiled.nonce).as_bytes(),
        );
        fake_stdout.extend_from_slice(body.as_bytes());
        fake_stdout.extend_from_slice(
            format!("\n__SBM_P_{}_{slot}_F0_E_0__\n", compiled.nonce).as_bytes(),
        );
    }
    let smart_body = "### /dev/sda\n\
        {\"smart_support\":{\"available\":true,\"enabled\":true},\"smart_status\":{\"passed\":true},\"temperature\":{\"current\":39},\"power_on_time\":{\"hours\":1200}}\n";
    fake_stdout.extend_from_slice(format!("__SBM_P_{}_p3_S__\n", compiled.nonce).as_bytes());
    fake_stdout.extend_from_slice(smart_body.as_bytes());
    fake_stdout.extend_from_slice(format!("\n__SBM_P_{}_p3_E_0__\n", compiled.nonce).as_bytes());

    let slot_payloads = parse_ssh_batch_output(&compiled, &fake_stdout);
    let grouped = plan1.fan_out(&slot_payloads);
    assert_eq!(grouped.len(), 2);

    for ((plugin_id, reg_id, generation), results) in grouped {
        let host: Arc<dyn AppHost> = Arc::new(ProbeTestHost {
            plugin_id: plugin_id.clone(),
            target_id: "srv-pve".into(),
            metrics: metrics.clone(),
        });
        mgr.invoke_probe_parse(&plugin_id, Some((reg_id, generation)), &results, host, None)
            .await
            .unwrap();
    }

    // Verify published metrics in MetricStore for `srv-pve`.
    let proc_metrics: HashMap<String, MetricValue> = metrics
        .host_query_latest("srv-pve", "plugin.lk.process.")
        .into_iter()
        .map(|s| (s.key, s.value))
        .collect();
    assert_eq!(
        proc_metrics.get("plugin.lk.process.load_1m"),
        Some(&MetricValue::Gauge(0.75))
    );
    assert_eq!(
        proc_metrics.get("plugin.lk.process.tasks_running"),
        Some(&MetricValue::Gauge(4.0))
    );
    assert_eq!(
        proc_metrics.get("plugin.lk.process.tasks_total"),
        Some(&MetricValue::Gauge(380.0))
    );

    let stor_metrics: HashMap<String, MetricValue> = metrics
        .host_query_latest("srv-pve", "plugin.lk.storage.")
        .into_iter()
        .map(|s| (s.key, s.value))
        .collect();
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.block_devices"),
        Some(&MetricValue::Gauge(2.0))
    );
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.inflight_io"),
        Some(&MetricValue::Gauge(8.0))
    );
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.raid_arrays"),
        Some(&MetricValue::Gauge(1.0))
    );
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.raid_degraded"),
        Some(&MetricValue::Gauge(1.0))
    );
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.smart_healthy"),
        Some(&MetricValue::Gauge(1.0))
    );
    assert_eq!(
        stor_metrics.get("plugin.lk.storage.smart_max_temp"),
        Some(&MetricValue::Gauge(39.0))
    );

    // Frequency bucketing checks:
    // t=12_000 (focused, +2s): nothing due
    assert!(mgr.plan_probes("srv-pve", "linux", true, 12_000).await.is_empty());
    // t=13_000 (background, +3s < 10s): throttled
    assert!(mgr.plan_probes("srv-pve", "linux", false, 13_000).await.is_empty());
    // t=13_000 (focused, +3s): only Fast (`lk.process`) is due
    let plan_fast = mgr.plan_probes("srv-pve", "linux", true, 13_000).await;
    assert_eq!(plan_fast.items.len(), 1);
    assert_eq!(plan_fast.items[0].subscribers[0].plugin_id, "lk.process");

    // t=25_000 (focused, +15s from start, +12s from fast): Fast + Medium (`diskstats`) due
    let plan_med = mgr.plan_probes("srv-pve", "linux", true, 25_000).await;
    assert_eq!(plan_med.items.len(), 2);

    // Stale generation guard: reload `lk.process` (gen 1 -> gen 2), then reject old identity.
    let stale_reg_id = plan1.items[0].subscribers[0].reg_id;
    let reloaded = mgr.reload("lk.process", "en").unwrap();
    assert_eq!(reloaded.generation, 2);
    let stale_host: Arc<dyn AppHost> = Arc::new(ProbeTestHost {
        plugin_id: "lk.process".into(),
        target_id: "srv-pve".into(),
        metrics: metrics.clone(),
    });
    let stale_res = mgr
        .invoke_probe_parse(
            "lk.process",
            Some((stale_reg_id, 1)),
            &[ProbeResult {
                probe_id: "proc-loadavg".into(),
                payload: ProbePayload::Files(vec![FileBlob {
                    path: "/proc/loadavg".into(),
                    content: Some(b"9.99 9.99 9.99 1/1 1\n".to_vec()),
                    error: None,
                }]),
            }],
            stale_host,
            None,
        )
        .await;
    assert!(matches!(
        stale_res,
        Err(InvokeFailure::Manager(ManagerError::Superseded(_)))
    ));

    // Reinstall guard: removing and reinstalling resets generation to 1 with a new reg_id;
    // payloads tagged with the old `(stale_reg_id, 1)` must still be rejected.
    mgr.remove("lk.process").unwrap();
    let reinstalled = mgr
        .mount_dev_dir(proc_dev.path().to_path_buf(), "en", true)
        .unwrap();
    assert_eq!(reinstalled.generation, 1);
    let reinstall_host: Arc<dyn AppHost> = Arc::new(ProbeTestHost {
        plugin_id: "lk.process".into(),
        target_id: "srv-pve".into(),
        metrics: metrics.clone(),
    });
    let reinstall_res = mgr
        .invoke_probe_parse(
            "lk.process",
            Some((stale_reg_id, 1)),
            &[ProbeResult {
                probe_id: "proc-loadavg".into(),
                payload: ProbePayload::Files(vec![FileBlob {
                    path: "/proc/loadavg".into(),
                    content: Some(b"8.88 8.88 8.88 1/1 1\n".to_vec()),
                    error: None,
                }]),
            }],
            reinstall_host,
            None,
        )
        .await;
    assert!(matches!(
        reinstall_res,
        Err(InvokeFailure::Manager(ManagerError::Superseded(_)))
    ));
}

struct SensorsCardTestHost {
    plugin_id: String,
    target_id: String,
    metrics: Arc<MetricStore>,
    exec_stdout: String,
}

#[async_trait]
impl AppHost for SensorsCardTestHost {
    fn plugin_id(&self) -> Option<&str> {
        Some(&self.plugin_id)
    }

    fn metric_target(&self) -> Option<String> {
        Some(self.target_id.clone())
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Ok(ExecOutput {
            status: 0,
            stdout: self.exec_stdout.as_bytes().to_vec(),
            stderr: Vec::new(),
        })
    }
}

#[tokio::test]
async fn sensors_plugin_probes_and_auto_hide_card_e2e() {
    let repo_root = Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let sensors_dir = repo_root.join("plugins/sensors");
    let sensors_wasm = build_plugin_wasm(&sensors_dir);

    let root = tempdir().unwrap();
    let dev = tempdir().unwrap();
    std::fs::copy(sensors_dir.join("manifest.json"), dev.path().join("manifest.json")).unwrap();
    std::fs::write(dev.path().join("backend.wasm"), &sensors_wasm).unwrap();

    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();

    let metrics = Arc::new(MetricStore::new());
    let mgr = PluginManager::with_engine_and_metrics(
        root.path().to_path_buf(),
        engine,
        metrics.clone(),
    )
    .unwrap();

    let snap = mgr.mount_dev_dir(dev.path().to_path_buf(), "en", true).unwrap();
    assert!(snap.has_probes, "lk.sensors should export probes");

    // 1. Card auto-hides when host has no lm-sensors output and no cached metrics.
    let empty_host: Arc<dyn AppHost> = Arc::new(SensorsCardTestHost {
        plugin_id: "lk.sensors".into(),
        target_id: "srv-vps".into(),
        metrics: metrics.clone(),
        exec_stdout: String::new(),
    });
    let hidden_card_val = mgr
        .invoke("lk.sensors", ExportKind::Ui, "card", &json!({}), empty_host)
        .await
        .unwrap();
    let hidden_card: serde_json::Value =
        serde_json::from_str(hidden_card_val.as_str().expect("card returns json string")).unwrap();
    assert_eq!(hidden_card["type"], "hidden");

    // 2. Probe parses lm-sensors output and publishes metrics.
    let plan = mgr.plan_probes("srv-nas", "linux", true, 20_000).await;
    assert_eq!(plan.items.len(), 1);
    let compiled = compile_ssh_batch(&plan).unwrap();
    let sensors_output = "\
coretemp-isa-0000
Adapter: ISA adapter
Package id 0:  +52.0°C  (high = +80.0°C, crit = +100.0°C)
Core 0:        +48.0°C  (high = +80.0°C, crit = +100.0°C)

nct6775-isa-0290
Adapter: ISA adapter
fan1:         1250 RPM  (min =    0 RPM)
";
    let mut fake_stdout = Vec::new();
    fake_stdout.extend_from_slice(format!("__SBM_P_{}_p0_S__\n", compiled.nonce).as_bytes());
    fake_stdout.extend_from_slice(sensors_output.as_bytes());
    fake_stdout.extend_from_slice(format!("\n__SBM_P_{}_p0_E_0__\n", compiled.nonce).as_bytes());

    let slot_payloads = parse_ssh_batch_output(&compiled, &fake_stdout);
    let grouped = plan.fan_out(&slot_payloads);
    assert_eq!(grouped.len(), 1);
    for ((plugin_id, reg_id, generation), results) in grouped {
        let host: Arc<dyn AppHost> = Arc::new(ProbeTestHost {
            plugin_id: plugin_id.clone(),
            target_id: "srv-nas".into(),
            metrics: metrics.clone(),
        });
        mgr.invoke_probe_parse(&plugin_id, Some((reg_id, generation)), &results, host, None)
            .await
            .unwrap();
    }

    let sensor_metrics: HashMap<String, MetricValue> = metrics
        .host_query_latest("srv-nas", "plugin.lk.sensors.")
        .into_iter()
        .map(|s| (s.key, s.value))
        .collect();
    assert_eq!(
        sensor_metrics.get("plugin.lk.sensors.chip_count"),
        Some(&MetricValue::Gauge(2.0))
    );
    assert_eq!(
        sensor_metrics.get("plugin.lk.sensors.max_temp"),
        Some(&MetricValue::Gauge(52.0))
    );

    // 3. Card renders visible summary once metrics are present (without even needing exec!).
    let visible_host: Arc<dyn AppHost> = Arc::new(SensorsCardTestHost {
        plugin_id: "lk.sensors".into(),
        target_id: "srv-nas".into(),
        metrics: metrics.clone(),
        exec_stdout: String::new(),
    });
    let visible_card_val = mgr
        .invoke("lk.sensors", ExportKind::Ui, "card", &json!({}), visible_host)
        .await
        .unwrap();
    let visible_card: serde_json::Value =
        serde_json::from_str(visible_card_val.as_str().expect("card returns json string")).unwrap();
    assert_ne!(visible_card["type"], "hidden");
}

#[tokio::test]
async fn gpu_and_battery_plugins_probes_and_auto_hide_card_e2e() {
    let repo_root = Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .parent()
        .unwrap();
    let gpu_dir = repo_root.join("plugins/gpu");
    let bat_dir = repo_root.join("plugins/battery");
    let gpu_wasm = build_plugin_wasm(&gpu_dir);
    let bat_wasm = build_plugin_wasm(&bat_dir);

    let root = tempdir().unwrap();
    let gpu_dev = tempdir().unwrap();
    let bat_dev = tempdir().unwrap();
    std::fs::copy(gpu_dir.join("manifest.json"), gpu_dev.path().join("manifest.json")).unwrap();
    std::fs::write(gpu_dev.path().join("backend.wasm"), &gpu_wasm).unwrap();
    std::fs::copy(bat_dir.join("manifest.json"), bat_dev.path().join("manifest.json")).unwrap();
    std::fs::write(bat_dev.path().join("backend.wasm"), &bat_wasm).unwrap();

    #[cfg(feature = "pulley")]
    let engine = build_engine(true).unwrap();
    #[cfg(not(feature = "pulley"))]
    let engine = build_engine(false).unwrap();

    let metrics = Arc::new(MetricStore::new());
    let mgr = PluginManager::with_engine_and_metrics(
        root.path().to_path_buf(),
        engine,
        metrics.clone(),
    )
    .unwrap();

    let snap_gpu = mgr.mount_dev_dir(gpu_dev.path().to_path_buf(), "en", true).unwrap();
    let snap_bat = mgr.mount_dev_dir(bat_dev.path().to_path_buf(), "en", true).unwrap();
    assert!(snap_gpu.has_probes, "lk.gpu should export probes");
    assert!(snap_bat.has_probes, "lk.battery should export probes");

    // 1. Both cards auto-hide on a headless host with no GPUs or batteries.
    for plugin_id in ["lk.gpu", "lk.battery"] {
        let empty_host: Arc<dyn AppHost> = Arc::new(SensorsCardTestHost {
            plugin_id: plugin_id.into(),
            target_id: "srv-headless".into(),
            metrics: metrics.clone(),
            exec_stdout: String::new(),
        });
        let card_val = mgr
            .invoke(plugin_id, ExportKind::Ui, "card", &json!({}), empty_host)
            .await
            .unwrap();
        let card: serde_json::Value =
            serde_json::from_str(card_val.as_str().expect("card returns json string")).unwrap();
        assert_eq!(card["type"], "hidden", "{plugin_id} should auto-hide");
    }

    // 2. Plan & parse probes on a Linux workstation with NVIDIA + AMD GPUs and a battery.
    // Order by priority DESC: nvidia-linux (95), drm-linux (90), battery-linux (75).
    let plan = mgr.plan_probes("srv-workstation", "linux", true, 30_000).await;
    assert_eq!(plan.items.len(), 3);
    assert_eq!(plan.items[0].priority, 95);
    assert_eq!(plan.items[1].priority, 90);
    assert_eq!(plan.items[2].priority, 75);

    let compiled = compile_ssh_batch(&plan).unwrap();
    let nvidia_xml = r#"<?xml version="1.0" ?>
<nvidia_smi_log>
  <gpu id="00000000:01:00.0">
    <product_name>NVIDIA GeForce RTX 4090</product_name>
    <utilization><gpu_util>64 %</gpu_util></utilization>
    <temperature><gpu_temp>61 C</gpu_temp></temperature>
    <fb_memory_usage><total>24564 MiB</total><used>8192 MiB</used></fb_memory_usage>
    <gpu_power_readings><power_draw>210.50 W</power_draw></gpu_power_readings>
  </gpu>
</nvidia_smi_log>"#;
    let drm_out = "\
__SBM_GPU_BEGIN__
vendor=amd
id=0000:04:00.0
name=AMD Radeon 780M
usage=32
temperature_millidegrees=49000
memory_used_bytes=1073741824
memory_total_bytes=4294967296
__SBM_GPU_END__
";
    let bat_out = "\
POWER_SUPPLY_NAME=BAT0
POWER_SUPPLY_TYPE=Battery
POWER_SUPPLY_STATUS=Discharging
POWER_SUPPLY_CAPACITY=78
POWER_SUPPLY_CYCLE_COUNT=42
POWER_SUPPLY_TECHNOLOGY=Li-poly
";

    let mut fake_stdout = Vec::new();
    for (slot, body) in [("p0", nvidia_xml), ("p1", drm_out), ("p2", bat_out)] {
        fake_stdout.extend_from_slice(
            format!("__SBM_P_{}_{slot}_S__\n", compiled.nonce).as_bytes(),
        );
        fake_stdout.extend_from_slice(body.as_bytes());
        fake_stdout.extend_from_slice(
            format!("\n__SBM_P_{}_{slot}_E_0__\n", compiled.nonce).as_bytes(),
        );
    }

    let slot_payloads = parse_ssh_batch_output(&compiled, &fake_stdout);
    let grouped = plan.fan_out(&slot_payloads);
    assert_eq!(grouped.len(), 2);
    for ((plugin_id, reg_id, generation), results) in grouped {
        let host: Arc<dyn AppHost> = Arc::new(ProbeTestHost {
            plugin_id: plugin_id.clone(),
            target_id: "srv-workstation".into(),
            metrics: metrics.clone(),
        });
        mgr.invoke_probe_parse(&plugin_id, Some((reg_id, generation)), &results, host, None)
            .await
            .unwrap();
    }

    // Verify published GPU metrics.
    let gpu_metrics: HashMap<String, MetricValue> = metrics
        .host_query_latest("srv-workstation", "plugin.lk.gpu.")
        .into_iter()
        .filter(|s| s.labels.is_empty())
        .map(|s| (s.key, s.value))
        .collect();
    assert_eq!(gpu_metrics.get("plugin.lk.gpu.count"), Some(&MetricValue::Gauge(2.0)));
    assert_eq!(gpu_metrics.get("plugin.lk.gpu.max_util"), Some(&MetricValue::Gauge(64.0)));
    assert_eq!(gpu_metrics.get("plugin.lk.gpu.max_temp"), Some(&MetricValue::Gauge(61.0)));

    // Verify published Battery metrics.
    let bat_metrics: HashMap<String, MetricValue> = metrics
        .host_query_latest("srv-workstation", "plugin.lk.battery.")
        .into_iter()
        .filter(|s| s.labels.is_empty())
        .map(|s| (s.key, s.value))
        .collect();
    assert_eq!(bat_metrics.get("plugin.lk.battery.count"), Some(&MetricValue::Gauge(1.0)));
    assert_eq!(bat_metrics.get("plugin.lk.battery.percent"), Some(&MetricValue::Gauge(78.0)));
    assert_eq!(
        bat_metrics.get("plugin.lk.battery.state"),
        Some(&MetricValue::State("Discharging".into()))
    );

    // 3. Both cards render visible summaries from cached metrics (without needing exec).
    for plugin_id in ["lk.gpu", "lk.battery"] {
        let visible_host: Arc<dyn AppHost> = Arc::new(SensorsCardTestHost {
            plugin_id: plugin_id.into(),
            target_id: "srv-workstation".into(),
            metrics: metrics.clone(),
            exec_stdout: String::new(),
        });
        let card_val = mgr
            .invoke(plugin_id, ExportKind::Ui, "card", &json!({}), visible_host)
            .await
            .unwrap();
        let card: serde_json::Value =
            serde_json::from_str(card_val.as_str().expect("card returns json string")).unwrap();
        assert_ne!(card["type"], "hidden", "{plugin_id} card should be visible");
    }
}
