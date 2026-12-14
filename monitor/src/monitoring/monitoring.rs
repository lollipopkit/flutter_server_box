use crate::monitoring::push::{Alert, push_all};
use crate::{
    api::{desk::Level, server::AppState},
    core::config::Config,
    utils::error::{MonitorError, Result},
};
use sbm_app_runtime::metrics::{MAX_LABEL_LEN, MetricSample, MetricStore, MetricValue};
use sbm_parser::types::CpuCore;
use sbm_parser::{ServerStatus, SystemType};
use sqlx::SqlitePool;
use std::collections::HashMap;
use std::sync::Arc;
use tokio::process::Command as TokioCommand;
use tokio::time::{Duration, sleep};
use tracing::{error, info};
use super::{adapt::*, metrics::*, script::*};


/// Whether `cycle` (0-indexed, incrementing once per `interval_seconds`) is
/// due for the slower full-script collection. Cycle 0 is always extended so
/// battery/sensors/SMART/AMD data is populated from the very first sample
/// instead of waiting a full `extended_interval_secs`.
pub(super) fn is_extended_cycle(cycle: u64, interval_seconds: u64, extended_interval_secs: u64) -> bool {
    let extended_every = (extended_interval_secs / interval_seconds.max(1)).max(1);
    cycle.is_multiple_of(extended_every)
}

/// Whether the extended script should actually run this cycle: `extended_due`
/// (the schedule) AND-ed with the idle-pause check (skip if enabled and
/// nobody's polled `/metrics`/`/status` within the threshold). Core metrics
/// and alert rule checks are never affected — this only ever downgrades
/// `extended_due` from true to false, never the reverse.
pub(super) fn should_run_extended(extended_due: bool, live: &LiveSettings, idle_secs: i64) -> bool {
    if !extended_due || !live.idle_pause_enabled {
        return extended_due;
    }
    // Saturating, not `as i64`. The threshold is a `u64` a config file or a
    // `PUT /settings` supplies, and one above `i64::MAX` wraps to a negative
    // number — so the largest threshold anyone could ask for, meaning "almost
    // never pause", became a comparison nothing satisfies and paused the
    // extended cycle permanently.
    let threshold = i64::try_from(live.idle_pause_threshold_secs).unwrap_or(i64::MAX);
    idle_secs < threshold
}

pub async fn run_monitoring_loop(app_state: Arc<AppState>) -> Result<()> {
    let monitoring_config = app_state.config.get_monitoring();
    let interval = Duration::from_secs(monitoring_config.interval_seconds);

    info!(
        "Starting monitoring loop with {}s interval",
        monitoring_config.interval_seconds
    );

    // CPU summary sample from the previous cycle: cumulative ticks need a
    // cross-cycle delta to yield current usage
    let mut prev_cpu: Option<CpuCore> = None;
    let mut cycle: u64 = 0;
    let mut native = NativeSampler::default();

    loop {
        // Re-read every cycle (not captured once outside the loop) so a
        // `PUT /api/v1/settings` save takes effect on the very next cycle
        // instead of needing a restart — see `LiveSettings`.
        let live = app_state.live_settings.read().await.clone();
        let mut extended_due = is_extended_cycle(
            cycle,
            monitoring_config.interval_seconds,
            live.extended_interval_secs,
        );
        let idle_secs =
            (chrono::Utc::now() - *app_state.last_viewer_seen.read().await).num_seconds();
        extended_due = should_run_extended(extended_due, &live, idle_secs);
        let first_cycle = cycle == 0;
        cycle += 1;
        let prev_metrics = app_state.current_metrics.read().await.clone();

        match collect_metrics(
            &app_state.config,
            &mut prev_cpu,
            extended_due,
            prev_metrics.as_ref(),
            &mut native,
            first_cycle,
            live.disk_counts_network,
        )
        .await
        {
            Ok(metrics) => {
                // Store metrics in database. The cycle before it is what the
                // per-device rates are taken against; the aggregate row does
                // not need it.
                if let Err(e) = store_metrics(&app_state.db, &metrics, prev_metrics.as_ref()).await
                {
                    error!("Failed to store metrics: {}", e);
                }

                // Publish core telemetry into the shared plugin MetricStore.
                publish_core_metrics(&app_state.apps.metrics, &metrics, prev_metrics.as_ref());

                // Update the bounded in-memory velocity history used by the
                // rules engine and velocity API.
                app_state
                    .velocity_manager
                    .write()
                    .await
                    .update_server_metrics(
                        &metrics.server_name,
                        metrics.network.rx_bytes,
                        metrics.network.tx_bytes,
                        metrics.cpu_cores.clone(),
                        metrics.timestamp,
                    )
                    .await;

                // Check rules and send alerts with velocity data
                match crate::monitoring::rules::check_rules_with_velocity(
                    &metrics,
                    &app_state.config,
                    &*app_state.velocity_manager.read().await,
                )
                .await
                {
                    Ok(firing) => {
                        for fired in &firing {
                            let thread = format!("rule:{}", fired.rule);
                            push_all(&app_state, Alert { message: &fired.message, level: Level::Warning, thread: &thread }).await;
                        }
                        app_state.desk.rules_checked(&app_state.db, firing).await
                    }
                    Err(e) => error!("Failed to check enhanced rules: {}", e),
                }

                // Update current metrics in app state before spawning probes so
                // `host.status()` sees the latest sample on every cycle (including
                // cycle 0) and probes never delay the core monitoring loop.
                *app_state.current_metrics.write().await = Some(metrics);

                crate::apps::probes::spawn_scheduled_probes(app_state.clone(), idle_secs < 30);
            }
            Err(e) => {
                error!("Failed to collect metrics: {}", e);
            }
        }

        sleep(interval).await;
    }
}

pub fn system_type() -> SystemType {
    system_type_for(std::env::consts::OS)
}

fn truncate_label(value: &str) -> String {
    if value.len() <= MAX_LABEL_LEN {
        return value.to_string();
    }
    // Preserve identity for long identifiers sharing a prefix by appending a
    // deterministic 8-hex FNV-1a suffix (`~xxxxxxxx`, 9 bytes).
    let mut hash: u32 = 0x811c_9dc5;
    for b in value.as_bytes() {
        hash ^= u32::from(*b);
        hash = hash.wrapping_mul(0x0100_0193);
    }
    let suffix = format!("~{hash:08x}");
    let mut end = MAX_LABEL_LEN.saturating_sub(suffix.len());
    while end > 0 && !value.is_char_boundary(end) {
        end -= 1;
    }
    format!("{}{}", &value[..end], suffix)
}

fn push_gauge(
    samples: &mut Vec<MetricSample>,
    ts_ms: u64,
    key: &str,
    labels: Vec<(String, String)>,
    value: f64,
    unit: Option<&str>,
) {
    if value.is_finite() {
        samples.push(MetricSample {
            key: key.to_string(),
            labels,
            value: MetricValue::Gauge(value),
            ts_ms,
            unit: unit.map(str::to_string),
        });
    }
}

fn push_ratio(
    samples: &mut Vec<MetricSample>,
    ts_ms: u64,
    key: &str,
    labels: Vec<(String, String)>,
    pct: f64,
) {
    if pct.is_finite() {
        samples.push(MetricSample {
            key: key.to_string(),
            labels,
            value: MetricValue::Ratio((pct / 100.0).clamp(0.0, 1.0)),
            ts_ms,
            unit: None,
        });
    }
}

fn is_linux_whole_disk(dev: &str, all_named: &[&str]) -> bool {
    const PREFIXES: &[&str] = &["sd", "hd", "vd", "nvme", "mmcblk", "xvd", "md"];
    if !PREFIXES.iter().any(|p| dev.starts_with(p)) {
        return false;
    }
    !all_named.iter().any(|parent| {
        parent.len() < dev.len()
            && dev.starts_with(parent)
            && is_partition_suffix(&dev[parent.len()..])
    })
}

fn is_partition_suffix(suffix: &str) -> bool {
    let digits = suffix.strip_prefix('p').unwrap_or(suffix);
    !digits.is_empty() && digits.bytes().all(|b| b.is_ascii_digit())
}

/// Bridges one Monitor [`SystemMetrics`] sample into the shared plugin
/// [`MetricStore`] under the `core.*` namespace for target `"local"`.
pub(crate) fn publish_core_metrics(
    store: &MetricStore,
    metrics: &SystemMetrics,
    prev: Option<&SystemMetrics>,
) {
    let ts_ms = metrics.timestamp.timestamp_millis().max(0) as u64;
    let mut samples: Vec<MetricSample> = Vec::with_capacity(64);

    if prev.is_some() || system_type() != SystemType::Linux {
        push_gauge(&mut samples, ts_ms, "core.cpu.total", vec![], f64::from(metrics.cpu_usage), Some("%"));
    }
    if let Some(freq) = metrics.cpu_freq_mhz {
        push_gauge(&mut samples, ts_ms, "core.cpu.freq_mhz", vec![], freq, Some("MHz"));
    }
    if let Some([l1, l5, l15]) = metrics.load_avg {
        push_gauge(&mut samples, ts_ms, "core.load.1m", vec![], l1, None);
        push_gauge(&mut samples, ts_ms, "core.load.5m", vec![], l5, None);
        push_gauge(&mut samples, ts_ms, "core.load.15m", vec![], l15, None);
    }

    if metrics.memory.total > 0 {
        push_gauge(&mut samples, ts_ms, "core.mem.used_bytes", vec![], metrics.memory.used as f64, Some("B"));
        push_gauge(&mut samples, ts_ms, "core.mem.total_bytes", vec![], metrics.memory.total as f64, Some("B"));
        push_ratio(&mut samples, ts_ms, "core.mem.usage", vec![], f64::from(metrics.memory.usage_percent));
    }

    if metrics.swap.total > 0 {
        push_gauge(&mut samples, ts_ms, "core.swap.used_bytes", vec![], metrics.swap.used as f64, Some("B"));
        push_gauge(&mut samples, ts_ms, "core.swap.total_bytes", vec![], metrics.swap.total as f64, Some("B"));
        push_ratio(&mut samples, ts_ms, "core.swap.usage", vec![], f64::from(metrics.swap.usage_percent));
    }

    if metrics.disk.total > 0 {
        push_gauge(&mut samples, ts_ms, "core.disk.used_bytes", vec![], metrics.disk.used as f64, Some("B"));
        push_gauge(&mut samples, ts_ms, "core.disk.total_bytes", vec![], metrics.disk.total as f64, Some("B"));
        push_ratio(&mut samples, ts_ms, "core.disk.usage", vec![], f64::from(metrics.disk.usage_percent));
    }

    samples.push(MetricSample {
        key: "core.net.rx_bytes".into(),
        labels: vec![],
        value: MetricValue::Counter(metrics.network.rx_bytes),
        ts_ms,
        unit: Some("B".into()),
    });
    samples.push(MetricSample {
        key: "core.net.tx_bytes".into(),
        labels: vec![],
        value: MetricValue::Counter(metrics.network.tx_bytes),
        ts_ms,
        unit: Some("B".into()),
    });
    if let Some(prev) = prev {
        let dt_ms = (metrics.timestamp - prev.timestamp).num_milliseconds();
        if dt_ms > 0 {
            let dt_secs = dt_ms as f64 / 1000.0;
            if let Some(rx_delta) = metrics.network.rx_bytes.checked_sub(prev.network.rx_bytes) {
                push_gauge(&mut samples, ts_ms, "core.net.rx_bps", vec![], rx_delta as f64 / dt_secs, Some("B/s"));
            }
            if let Some(tx_delta) = metrics.network.tx_bytes.checked_sub(prev.network.tx_bytes) {
                push_gauge(&mut samples, ts_ms, "core.net.tx_bps", vec![], tx_delta as f64 / dt_secs, Some("B/s"));
            }
        }
    }

    if let Some(temp) = metrics.temperature {
        push_gauge(&mut samples, ts_ms, "core.temp.cpu", vec![], f64::from(temp), Some("C"));
    }

    let mut seen_mounts = std::collections::HashSet::new();
    for disk in metrics.disk_details.iter().filter(|d| !d.mount.is_empty()) {
        if seen_mounts.len() >= 32 {
            break;
        }
        let mount = truncate_label(&disk.mount);
        if !seen_mounts.insert(mount.clone()) {
            continue;
        }
        let labels = vec![("mount".into(), mount)];
        push_ratio(&mut samples, ts_ms, "core.disk.usage", labels.clone(), f64::from(disk.usage_percent));
        push_gauge(&mut samples, ts_ms, "core.disk.used_bytes", labels, disk.used as f64, Some("B"));
    }

    let is_linux = system_type() == SystemType::Linux;
    let linux_named: Vec<&str> = if is_linux {
        metrics.diskio_rate.iter().map(|io| io.dev.as_str()).collect()
    } else {
        Vec::new()
    };
    let mut seen_io = std::collections::HashSet::new();
    for io in &metrics.diskio_rate {
        if seen_io.len() >= 32 {
            break;
        }
        if io.dev.is_empty() || (is_linux && !is_linux_whole_disk(&io.dev, &linux_named)) {
            continue;
        }
        let dev = truncate_label(&io.dev);
        if !seen_io.insert(dev.clone()) {
            continue;
        }
        let labels = vec![("dev".into(), dev)];
        push_gauge(&mut samples, ts_ms, "core.disk.read_bps", labels.clone(), io.read_bytes_per_sec, Some("B/s"));
        push_gauge(&mut samples, ts_ms, "core.disk.write_bps", labels, io.write_bytes_per_sec, Some("B/s"));
    }

    let mut seen_smart = std::collections::HashSet::new();
    for smart in metrics.disk_smart.iter().filter(|s| !s.device.is_empty()) {
        if seen_smart.len() >= 32 {
            break;
        }
        let dev = truncate_label(&smart.device);
        if !seen_smart.insert(dev.clone()) {
            continue;
        }
        let labels = vec![("dev".into(), dev)];
        if let Some(healthy) = smart.healthy {
            samples.push(MetricSample {
                key: "core.smart.health".into(),
                labels: labels.clone(),
                value: MetricValue::State(if healthy { "ok" } else { "fail" }.into()),
                ts_ms,
                unit: None,
            });
        }
        if let Some(temp) = smart.temperature {
            push_gauge(&mut samples, ts_ms, "core.smart.temp", labels, temp, Some("C"));
        }
    }

    let mut seen_gpus = std::collections::HashSet::new();
    for gpu in metrics.gpus.iter().filter(|g| !g.id.is_empty()) {
        if seen_gpus.len() >= 16 {
            break;
        }
        let id = truncate_label(&gpu.id);
        if !seen_gpus.insert(id.clone()) {
            continue;
        }
        let labels = vec![("gpu".into(), id)];
        if let Some(usage) = gpu.usage_percent {
            push_gauge(&mut samples, ts_ms, "core.gpu.usage", labels.clone(), f64::from(usage), Some("%"));
        }
        if let Some(temp) = gpu.temperature {
            push_gauge(&mut samples, ts_ms, "core.gpu.temp", labels, temp as f64, Some("C"));
        }
    }

    if let Err(e) = store.publish_core("local", samples) {
        tracing::warn!("Failed to publish core metrics to plugin store: {e:?}");
    }
}

pub(super) fn system_type_for(os: &str) -> SystemType {
    match os {
        "windows" => SystemType::Windows,
        "macos" | "freebsd" | "openbsd" | "netbsd" | "dragonfly" => SystemType::Bsd,
        _ => SystemType::Linux,
    }
}

/// `sbm_parser::capabilities::capabilities` mechanically reflects the shared
/// SCRIPT manifest — correct for the app (script is its only path), but
/// stale for monitor's own native collection cutover (`sbm_native`), which
/// added coverage the script manifest never had on Bsd: `sysinfo` provides
/// swap/diskio/CPU-temperature there even though the old BSD shell command
/// table has no commands for them. Overridden here (not in `sbm_parser`,
/// which must stay script-truthful for the app) rather than changing the
/// shared crate for a monitor-only concern.
pub fn effective_capabilities(system: SystemType) -> sbm_parser::capabilities::Capabilities {
    let mut caps = sbm_parser::capabilities::capabilities(system);
    if native_status_available(system) {
        use sbm_parser::capabilities::FieldSupport;
        if matches!(system, SystemType::Bsd | SystemType::Windows) {
            caps.swap = FieldSupport::HardwareDependent;
        }
        if system == SystemType::Bsd {
            // HardwareDependent, not Supported: sysinfo returns empty/zero
            // when the platform exposes no thermal or disk-I/O data.
            caps.diskio = FieldSupport::HardwareDependent;
            caps.temps = FieldSupport::HardwareDependent;
        }
    }
    caps
}

pub(super) fn native_status_available(system: SystemType) -> bool {
    match system {
        SystemType::Linux | SystemType::Windows => true,
        SystemType::Bsd => cfg!(target_os = "macos"),
    }
}

/// The system, whether to read the block devices again first, and where the
/// sample goes.
pub(super) type SampleRequest = (SystemType, bool, tokio::sync::oneshot::Sender<ServerStatus>);

/// Where `sbm_native::sample` runs: one thread of its own, holding the
/// `NativeState` for that thread's whole life.
///
/// Off the reactor, because `sample` is synchronous and does real IO (procfs
/// and sysfs on Linux, a `statvfs` per mount on the sysinfo backends); a mount
/// that does not answer holds this thread, not a worker serving the API.
///
/// Always the same thread, because on Windows sysinfo's components are WMI
/// COM objects bound to the thread that made them. Moving the state through
/// the blocking pool ran each sample wherever a pooled thread was free, and
/// once the thread that made them had been retired an idle pool thread
/// refreshing them faulted the whole process (`ComponentInner::refresh`,
/// access violation).
///
/// A sample that panics ends the thread; the next one starts a new thread
/// with fresh state, which costs the CPU delta for one sample.
#[derive(Default)]
pub(super) struct NativeSampler {
    tx: Option<std::sync::mpsc::Sender<SampleRequest>>,
}

impl NativeSampler {
    fn start() -> std::io::Result<std::sync::mpsc::Sender<SampleRequest>> {
        let (tx, rx) = std::sync::mpsc::channel::<SampleRequest>();
        std::thread::Builder::new().name("native-sampler".into()).spawn(move || {
            let mut state = sbm_native::NativeState::new();
            for (system, refresh_devices, reply) in rx {
                if refresh_devices {
                    sbm_native::refresh_block_devices(&mut state);
                }
                let _ = reply.send(sbm_native::sample(&mut state, system));
            }
        })?;
        Ok(tx)
    }

    async fn sample(&mut self, system: SystemType, refresh_devices: bool) -> Result<ServerStatus> {
        let failed = |why: String| crate::utils::error::MonitorError::Monitoring(format!("Native sampling failed: {why}"));
        let tx = match &self.tx {
            Some(tx) => tx.clone(),
            None => {
                let tx = Self::start().map_err(|e| failed(e.to_string()))?;
                self.tx = Some(tx.clone());
                tx
            }
        };
        let (reply, answer) = tokio::sync::oneshot::channel();
        if tx.send((system, refresh_devices, reply)).is_err() {
            self.tx = None;
            return Err(failed("the sampler thread is gone".into()));
        }
        match answer.await {
            Ok(status) => Ok(status),
            // It panicked: a fresh thread next cycle.
            Err(_) => {
                self.tx = None;
                Err(failed("the sampler thread panicked".into()))
            }
        }
    }
}

pub(super) async fn collect_metrics(
    config: &Config,
    prev_cpu: &mut Option<CpuCore>,
    extended_due: bool,
    prev_metrics: Option<&SystemMetrics>,
    native: &mut NativeSampler,
    first_cycle: bool,
    disk_counts_network: bool,
) -> Result<SystemMetrics> {
    let system = system_type();
    // The device tree on the slower cycle, the one that pauses while nobody
    // looks; each sample merges it with a fresh `df`. And once at start, which
    // is idle by then: otherwise there is no tree until somebody opens a page.
    let mut status = native.sample(system, extended_due || first_cycle).await?;

    // Not part of sbm_native: neither a pure syscall nor worth bundling into
    // the shared script (a single targeted `nvidia-smi` call, same output
    // shape `gpu::nvidia_from_xml` already parses either way). Runs every
    // cycle, same cadence as before native sampling existed.
    let (nvidia, linux_gpus) = tokio::join!(sample_nvidia(), sample_linux_gpus(system));
    status.nvidia = nvidia;
    status.gpus = linux_gpus;
    status
        .gpus
        .extend(sbm_parser::gpu::nvidia_as_gpu(&status.nvidia));

    // sensors/batteries/disk_smart and legacy Windows AMD have no native path
    // (CLI-tool-bound — `sensors`, smartctl, platform battery queries, AMD
    // userspace tools) and only refresh on the slower extended cycle;
    // `adapt_status`'s carry_forward keeps the last known values on the cycles
    // in between. Linux AMD/Intel DRM readings above refresh every cycle.
    // Windows' `conn` also has no native implementation yet (would need
    // `GetExtendedTcpTable` FFI) so it rides along on the same schedule;
    // Linux/native already fills `status.conn` and this leaves it alone.
    let script_due = extended_due || !native_status_available(system);
    let mut custom_cmds = Vec::new();
    let mut extended_refreshed = false;
    let mut smart_no_perm = false;
    if script_due {
        let execution = match execute_commands(system, extended_due).await {
            Ok(execution) => execution,
            Err(error) if native_status_available(system) => {
                tracing::warn!("optional status script failed; keeping native sample: {error}");
                ScriptExecution::default()
            }
            Err(error) => return Err(error),
        };
        if !execution.status_succeeded && !native_status_available(system) {
            return Err(crate::utils::error::MonitorError::Monitoring(
                "Status script SbStatus failed".to_string(),
            ));
        }
        extended_refreshed = extended_due && execution.extended_succeeded;
        let segments = execution.segments;
        custom_cmds = custom_cmd_outputs(&segments);
        // Built-in probes run before custom commands. Keep the first value for
        // each section so custom output cannot forge a later built-in marker
        // and replace the real reading.
        let mut raw = HashMap::new();
        for (key, value) in segments {
            raw.entry(key).or_insert(value);
        }
        smart_no_perm = raw
            .get(sbm_parser::commands::DISK_SMART)
            .is_some_and(|s| sbm_parser::smart::is_no_perm(s));
        let scripted = sbm_parser::parse_status(system, &raw);
        if native_status_available(system) {
            status.amd = scripted.amd;
            status.sensors = scripted.sensors;
            status.batteries = scripted.batteries;
            status.disk_smart = scripted.disk_smart;
            status.ips = scripted.ips;
            if status.iface_addrs.is_empty() {
                status.iface_addrs = scripted.iface_addrs;
            }
            if status.conn.is_none() {
                status.conn = scripted.conn;
            }
        } else {
            let nvidia = std::mem::take(&mut status.nvidia);
            status = scripted;
            status.nvidia = nvidia;
            status.gpus.retain(|gpu| gpu.vendor != "nvidia");
            status
                .gpus
                .extend(sbm_parser::gpu::nvidia_as_gpu(&status.nvidia));
        }
    }

    let prev = prev_cpu.take();
    *prev_cpu = summary_core(&status.cpu).cloned();
    let mut metrics = adapt_status(
        system,
        status,
        config,
        prev.as_ref(),
        prev_metrics,
        extended_refreshed,
        disk_counts_network,
    );
    metrics.custom_cmds = refreshed_custom_cmds(custom_cmds, prev_metrics, extended_refreshed);
    metrics.disk_smart_no_perm = if extended_refreshed {
        smart_no_perm
    } else {
        prev_metrics.is_some_and(|p| p.disk_smart_no_perm)
    };
    Ok(metrics)
}

pub(super) fn refreshed_custom_cmds(
    custom_cmds: Vec<CustomCmdOutput>,
    prev_metrics: Option<&SystemMetrics>,
    extended_refreshed: bool,
) -> Vec<CustomCmdOutput> {
    // An empty successful extended result means the user deleted their
    // commands. A skipped or failed extended refresh keeps the previous set.
    if extended_refreshed {
        custom_cmds
    } else {
        prev_metrics
            .map(|p| p.custom_cmds.clone())
            .unwrap_or_default()
    }
}

/// The custom-command sections of the script's output, in the order it printed
/// them.
pub(super) fn custom_cmd_outputs(segments: &[(String, String)]) -> Vec<CustomCmdOutput> {
    let prefix = format!("{}.", sbm_parser::script::CUSTOM_CMD_SEPARATOR);
    segments
        .iter()
        .filter_map(|(key, value)| {
            let name = key.strip_prefix(&prefix)?;
            Some(CustomCmdOutput {
                name: name.to_string(),
                output: value.clone(),
            })
        })
        .collect()
}

/// Direct `nvidia-smi` invocation — no script generation/`SrvBoxSep`
/// splitting needed for a single command. Tries PATH resolution first (the
/// common case), then the WSL-mounted Windows driver path (absent from
/// non-interactive PATH under WSL), matching the shell command's fallback
/// this replaces (`commands::LINUX`'s `NVIDIA` entry).
pub(super) async fn sample_nvidia() -> Vec<sbm_parser::types::NvidiaSmiItem> {
    let mut primary = TokioCommand::new("nvidia-smi");
    primary.args(["-q", "-x"]);
    let output = match command_output(primary, "nvidia-smi").await {
        Ok(output) => output,
        // The WSL driver is not normally on a non-interactive service's PATH.
        // Only PATH lookup failure tries this second location; a process that
        // did start but failed its collection remains its own failure.
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
            let mut fallback = TokioCommand::new("/usr/lib/wsl/lib/nvidia-smi");
            fallback.args(["-q", "-x"]);
            command_output(fallback, "WSL nvidia-smi")
                .await
                .ok()
                .flatten()
        }
        Err(error) => {
            tracing::warn!("nvidia-smi collection failed: {error}");
            None
        }
    };
    let raw = output
        .filter(|output| output.status.success())
        .map(|output| String::from_utf8_lossy(&output.stdout).into_owned())
        .unwrap_or_default();
    sbm_parser::gpu::nvidia_from_xml(&raw)
}

/// Run the Linux DRM probe from the shared command manifest every cycle.
/// AMD uses kernel sysfs, while Intel delegates per device to `intel_gpu_top`.
/// Keeping the command here targeted avoids running sensors, batteries and
/// user custom commands at the fast monitoring cadence.
pub(super) async fn sample_linux_gpus(system: SystemType) -> Vec<sbm_parser::types::GpuItem> {
    if system != SystemType::Linux {
        return Vec::new();
    }
    let Some(spec) = sbm_parser::commands::commands(system)
        .iter()
        .find(|spec| spec.key == sbm_parser::commands::GPU)
    else {
        return Vec::new();
    };
    let mut command = TokioCommand::new("sh");
    command.args(["-c", spec.cmd]);
    let output = match command_output(command, "Linux GPU collection").await {
        Ok(Some(output)) if output.status.success() => output,
        Ok(_) => return Vec::new(),
        Err(error) => {
            tracing::warn!("Linux GPU collection failed: {error}");
            return Vec::new();
        }
    };
    sbm_parser::gpu::linux_drm_from_output(&String::from_utf8_lossy(&output.stdout))
}

/// Store the aggregate trend row used by history queries. Per-core samples
/// stay in the current in-memory snapshot; no database consumer queried them.
pub async fn store_metrics(
    db: &SqlitePool,
    metrics: &SystemMetrics,
    prev: Option<&SystemMetrics>,
) -> Result<()> {
    let checked = |name: &str, value: u64| {
        i64::try_from(value)
            .map_err(|_| MonitorError::Monitoring(format!("{name} exceeds SQLite INTEGER range")))
    };
    let memory_total = checked("memory_total", metrics.memory.total)?;
    let memory_used = checked("memory_used", metrics.memory.used)?;
    let memory_free = checked("memory_free", metrics.memory.free)?;
    let swap_total = checked("swap_total", metrics.swap.total)?;
    let swap_used = checked("swap_used", metrics.swap.used)?;
    let disk_total = checked("disk_total", metrics.disk.total)?;
    let disk_used = checked("disk_used", metrics.disk.used)?;
    let disk_free = checked("disk_free", metrics.disk.free)?;
    let network_rx_bytes = checked("network_rx_bytes", metrics.network.rx_bytes)?;
    let network_tx_bytes = checked("network_tx_bytes", metrics.network.tx_bytes)?;
    // Summed across all devices — same "one aggregate trend line" shape as
    // network_rx_bytes/network_tx_bytes, not per-device (diskio's per-device
    // detail is snapshot-only, matching disk_details/ifaces)
    let diskio_bytes = |read: bool| {
        metrics.diskio.iter().try_fold(0i64, |sum, disk| {
            let sectors = if read {
                disk.sectors_read
            } else {
                disk.sectors_write
            }
            .max(0);
            let bytes = sectors
                .checked_mul(512)
                .ok_or_else(|| MonitorError::Monitoring("disk I/O counter overflow".to_string()))?;
            sum.checked_add(bytes)
                .ok_or_else(|| MonitorError::Monitoring("disk I/O aggregate overflow".to_string()))
        })
    };
    let diskio_read_bytes = diskio_bytes(true)?;
    let diskio_write_bytes = diskio_bytes(false)?;
    // First battery only — matches the home page card's existing convention
    let battery_percent: Option<f64> = metrics
        .batteries
        .first()
        .and_then(|b| b.percent)
        .map(|p| p as f64);

    sqlx::query!(
        r#"
        INSERT INTO system_metrics (
            timestamp, server_name, cpu_usage, memory_total, memory_used, memory_free,
            swap_total, swap_used, disk_total, disk_used, disk_free,
            network_rx_bytes, network_tx_bytes, temperature,
            diskio_read_bytes, diskio_write_bytes, battery_percent
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        "#,
        metrics.timestamp,
        metrics.server_name,
        metrics.cpu_usage,
        memory_total,
        memory_used,
        memory_free,
        swap_total,
        swap_used,
        disk_total,
        disk_used,
        disk_free,
        network_rx_bytes,
        network_tx_bytes,
        metrics.temperature,
        diskio_read_bytes,
        diskio_write_bytes,
        battery_percent
    )
    .execute(db)
    .await?;

    super::detail::store(db, metrics, &super::detail::detail_of(metrics, prev)).await?;

    Ok(())
}

#[cfg(test)]
#[path = "service_tests.rs"]
mod tests;
