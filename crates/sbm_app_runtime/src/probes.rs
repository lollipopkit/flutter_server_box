//! Unified declarative probe scheduler, two-tier local 0-fork file reader,
//! and single-RTT SSH batch compiler/parser for `sbm:app/probes@0.1.0`.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::fs::File;
use std::io::Read;
use std::path::{Component, Path, PathBuf};
use std::sync::OnceLock;
use std::time::Instant;

use aws_lc_rs::rand::{SecureRandom, SystemRandom};
use serde::{Deserialize, Serialize};
use wasmtime::component::Val;

use crate::TargetOs;
use crate::runtime::AppError;

pub const MAX_PROBES_PER_PLUGIN: usize = 16;
pub const MAX_FILES_PER_PROBE: usize = 16;
pub const MAX_PROBE_ID_LEN: usize = 64;
pub const MAX_DEDUP_KEY_LEN: usize = 128;
pub const MAX_CMD_LEN: usize = 4096;
pub const MAX_PATH_LEN: usize = 256;
pub const MAX_OS_ENTRIES: usize = 16;
pub const MAX_READ_FILE_BYTES: usize = 256 * 1024;
pub const MAX_PROBE_TOTAL_FILE_BYTES: usize = 1024 * 1024;
pub const MAX_CMD_OUTPUT_BYTES: usize = 512 * 1024;
pub const DEFAULT_EXEC_TIMEOUT_MS: u32 = 5_000;
pub const DEFAULT_READ_TIMEOUT_MS: u32 = 2_000;
pub const MIN_PROBE_TIMEOUT_MS: u32 = 500;
pub const MAX_PROBE_TIMEOUT_MS: u32 = 15_000;
pub const MAX_BATCH_PROBES: usize = 32;

/// Scheduling cadence bucket declared by a probe.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum ProbeTier {
    Fast,
    Medium,
    Slow,
    OnDemand,
}

impl ProbeTier {
    /// Minimum interval in milliseconds between automatic runs for this tier.
    /// Returns `None` for [`ProbeTier::OnDemand`] (never auto-scheduled).
    pub fn interval_ms(self, focused: bool) -> Option<u64> {
        match (self, focused) {
            (Self::Fast, true) => Some(3_000),
            (Self::Fast, false) => Some(10_000),
            (Self::Medium, true) => Some(15_000),
            (Self::Medium, false) => Some(30_000),
            (Self::Slow, true) => Some(60_000),
            (Self::Slow, false) => Some(120_000),
            (Self::OnDemand, _) => None,
        }
    }
}

/// Data acquisition source for a probe.
#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(tag = "kind", content = "value", rename_all = "kebab-case")]
pub enum ProbeSource {
    ReadFiles(Vec<String>),
    ExecCmd(String),
}

/// Declarative probe specification exported by a plugin's `probes.spec()`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ProbeDef {
    pub id: String,
    pub os: Vec<TargetOs>,
    pub source: ProbeSource,
    pub tier: ProbeTier,
    pub priority: u8,
    pub dedup_key: Option<String>,
    pub requires_root: bool,
    pub timeout_ms: u32,
}

/// Result of reading a single file in a `read-files` probe.
#[derive(Debug, Clone)]
pub struct FileBlob {
    pub path: String,
    pub content: Option<Vec<u8>>,
    pub error: Option<AppError>,
}

/// Output of a single `exec-cmd` probe.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ProbeCmdOutput {
    pub status: i32,
    pub stdout: Vec<u8>,
    pub stderr: Vec<u8>,
}

/// Raw payload delivered to a plugin's `probes.parse()`.
#[derive(Debug, Clone)]
pub enum ProbePayload {
    Files(Vec<FileBlob>),
    CmdOutput(ProbeCmdOutput),
    Failed(AppError),
}

/// Per-probe result item passed to a plugin's `probes.parse()`.
#[derive(Debug, Clone)]
pub struct ProbeResult {
    pub probe_id: String,
    pub payload: ProbePayload,
}

/// Permission tier required to read an allowlisted kernel/system file.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ReadPathTier {
    /// System-wide read-only kernel/OS telemetry (`status` permission).
    Status,
    /// Per-PID read-only procfs files (`process` permission).
    Process,
}

impl ReadPathTier {
    pub fn permission(self) -> &'static str {
        match self {
            Self::Status => "status",
            Self::Process => "process",
        }
    }
}

/// Monotonic process-local millisecond clock immune to wall-clock/NTP jumps.
pub fn monotonic_ms() -> u64 {
    static START: OnceLock<Instant> = OnceLock::new();
    START.get_or_init(Instant::now).elapsed().as_millis() as u64
}

/// Exact system-level `/proc` files readable with `status` permission.
const TIER1_PROC_EXACT: &[&str] = &[
    "/proc/stat",
    "/proc/meminfo",
    "/proc/loadavg",
    "/proc/uptime",
    "/proc/net/dev",
    "/proc/net/snmp",
    "/proc/net/snmp6",
    "/proc/net/sockstat",
    "/proc/net/sockstat6",
    "/proc/diskstats",
    "/proc/mounts",
    "/proc/swaps",
    "/proc/mdstat",
    "/proc/vmstat",
    "/proc/cpuinfo",
    "/proc/version",
    "/proc/sys/kernel/hostname",
    "/proc/sys/kernel/osrelease",
];

/// Subtrees under `/sys` readable with `status` permission.
const TIER1_SYS_PREFIXES: &[&str] = &[
    "/sys/class/thermal/",
    "/sys/class/hwmon/",
    "/sys/class/net/",
    "/sys/class/power_supply/",
    "/sys/block/",
    "/sys/devices/system/cpu/",
];

/// Maximum path segment depth permitted under `/sys/` (e.g. `/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq` = 7).
const MAX_SYS_DEPTH: usize = 7;

/// Directory segments under `/sys/` that traverse into arbitrary device/driver/PCI/firmware trees.
const BLOCKED_SYS_SEGMENTS: &[&str] = &[
    "device",
    "subsystem",
    "driver",
    "module",
    "firmware_node",
    "iommu",
    "iommu_group",
    "power",
    "holders",
    "slaves",
    "subsystem_device",
    "subsystem_vendor",
    "msi_irqs",
];

/// Dangerous sysfs leaf attribute names (PCI MMIO BARs, ROM, config space, control files).
const BLOCKED_SYS_LEAVES: &[&str] = &[
    "rom",
    "config",
    "vpd",
    "reset",
    "remove",
    "rescan",
    "enable",
    "d3cold_allowed",
    "boot_vga",
    "driver_override",
    "sriov_numvfs",
    "uevent",
    "modalias",
];

/// Canonical `/sys/` roots that must never be reached via symlink traversal.
const BLOCKED_SYS_CANONICAL_PREFIXES: &[&str] = &[
    "/sys/firmware/",
    "/sys/module/",
    "/sys/kernel/",
    "/sys/fs/",
    "/sys/bus/",
    "/sys/hypervisor/",
];

fn is_safe_sys_path(path: &str, enforce_depth: bool) -> bool {
    let segs: Vec<&str> = path.split('/').skip(1).collect();
    if segs.len() < 3 || segs[0] != "sys" {
        return false;
    }
    if enforce_depth && segs.len() > MAX_SYS_DEPTH {
        return false;
    }
    for &seg in &segs[1..] {
        if BLOCKED_SYS_SEGMENTS.contains(&seg) {
            return false;
        }
    }
    let leaf = segs[segs.len() - 1];
    !(BLOCKED_SYS_LEAVES.contains(&leaf)
        || leaf.starts_with("resource")
        || leaf.starts_with("reset"))
}

/// Exact per-PID `/proc/<pid>/<file>` leaves readable with `process` permission.
/// Sensitive procfs entries (`environ`, `mem`, `maps`, `smaps`, `fd*`, `root`,
/// `cwd`, `exe`, `auxv`, `stack`, `attr/*`) are strictly excluded.
const TIER2_PID_FILES: &[&str] = &["stat", "statm", "status", "cmdline", "comm", "io"];

fn has_valid_canonical_syntax(path: &str) -> bool {
    if path.is_empty()
        || path.len() > MAX_PATH_LEN
        || !path.starts_with('/')
        || path.ends_with('/')
        || path.contains("//")
        || path.bytes().any(|b| b < 0x20 || b == 0x7f)
    {
        return false;
    }
    // Reject `.` or `..` segments or whitespace/shell-unsafe control characters.
    for seg in path.split('/').skip(1) {
        if seg.is_empty() || seg == "." || seg == ".." {
            return false;
        }
        if !seg
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'-' | b'.' | b':' | b'@'))
        {
            return false;
        }
    }
    true
}

/// Classifies [path] against the two-tier `read-files` allowlist and hard
/// blocklist. Returns the required [`ReadPathTier`] or a refusal reason.
pub fn classify_read_path(path: &str) -> Result<ReadPathTier, String> {
    if !has_valid_canonical_syntax(path) {
        return Err(format!("invalid read path `{path}`"));
    }
    if path == "/etc/os-release" || TIER1_PROC_EXACT.contains(&path) {
        return Ok(ReadPathTier::Status);
    }
    if let Some(rest) = path.strip_prefix("/proc/pressure/") {
        if matches!(rest, "cpu" | "io" | "memory") {
            return Ok(ReadPathTier::Status);
        }
        return Err(format!("path not allowlisted: `{path}`"));
    }
    if TIER1_SYS_PREFIXES.iter().any(|p| path.starts_with(p)) {
        if is_safe_sys_path(path, true) {
            return Ok(ReadPathTier::Status);
        }
        return Err(format!("sysfs path blocked: `{path}`"));
    }
    if let Some(rest) = path.strip_prefix("/proc/") {
        // Strictly `/proc/<digits>/<allowlisted-leaf>` with no extra nesting.
        if let Some((pid, leaf)) = rest.split_once('/')
            && !leaf.contains('/')
            && !pid.is_empty()
            && !pid.starts_with('0')
            && pid.bytes().all(|b| b.is_ascii_digit())
            && pid.parse::<u32>().is_ok()
            && TIER2_PID_FILES.contains(&leaf)
        {
            return Ok(ReadPathTier::Process);
        }
    }
    Err(format!("path not allowlisted: `{path}`"))
}

fn is_valid_ident(s: &str, max_len: usize) -> bool {
    !s.is_empty()
        && s.len() <= max_len
        && s.bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-' | b':'))
}

/// Clamps [timeout_ms] to host bounds, supplying a source-appropriate default
/// when `0`.
pub fn effective_timeout_ms(source: &ProbeSource, timeout_ms: u32) -> u32 {
    if timeout_ms == 0 {
        match source {
            ProbeSource::ReadFiles(_) => DEFAULT_READ_TIMEOUT_MS,
            ProbeSource::ExecCmd(_) => DEFAULT_EXEC_TIMEOUT_MS,
        }
    } else {
        timeout_ms.clamp(MIN_PROBE_TIMEOUT_MS, MAX_PROBE_TIMEOUT_MS)
    }
}

/// Validates a single [`ProbeDef`] against structural and allowlist bounds.
pub fn validate_probe_def(def: &ProbeDef) -> Result<(), String> {
    if !is_valid_ident(&def.id, MAX_PROBE_ID_LEN) || def.id.contains(':') {
        return Err(format!("invalid probe id `{}`", def.id));
    }
    if def.os.len() > MAX_OS_ENTRIES {
        return Err(format!("probe `{}` declares too many OS entries", def.id));
    }
    if let Some(ref key) = def.dedup_key
        && !is_valid_ident(key, MAX_DEDUP_KEY_LEN)
    {
        return Err(format!("probe `{}` has invalid dedup key `{key}`", def.id));
    }
    match &def.source {
        ProbeSource::ReadFiles(paths) => {
            if paths.is_empty() || paths.len() > MAX_FILES_PER_PROBE {
                return Err(format!(
                    "probe `{}` must declare 1..={MAX_FILES_PER_PROBE} files",
                    def.id
                ));
            }
            for path in paths {
                classify_read_path(path)?;
            }
        }
        ProbeSource::ExecCmd(cmd) => {
            if cmd.trim().is_empty() || cmd.len() > MAX_CMD_LEN || cmd.contains('\0') {
                return Err(format!("probe `{}` has invalid exec command", def.id));
            }
        }
    }
    Ok(())
}

/// Validates a plugin's full probe list, enforcing count limits and unique IDs.
pub fn validate_probe_defs(defs: &[ProbeDef]) -> Result<Vec<ProbeDef>, String> {
    if defs.len() > MAX_PROBES_PER_PLUGIN {
        return Err(format!(
            "too many probes declared (max {MAX_PROBES_PER_PLUGIN})"
        ));
    }
    let mut seen = BTreeSet::new();
    let mut out = Vec::with_capacity(defs.len());
    for def in defs {
        validate_probe_def(def)?;
        if !seen.insert(def.id.as_str()) {
            return Err(format!("duplicate probe id `{}`", def.id));
        }
        out.push(def.clone());
    }
    Ok(out)
}

/// Verifies that [approved_permissions] cover all capabilities required by
/// [def].
pub fn check_probe_permissions(def: &ProbeDef, approved_permissions: &[String]) -> Result<(), String> {
    let has = |perm: &str| approved_permissions.iter().any(|p| p == perm);
    if def.requires_root && !has("root") {
        return Err("missing required permission `root`".into());
    }
    match &def.source {
        ProbeSource::ExecCmd(_) => {
            if !has("process") {
                return Err("missing required permission `process`".into());
            }
        }
        ProbeSource::ReadFiles(paths) => {
            for path in paths {
                let tier = classify_read_path(path)?;
                let perm = tier.permission();
                if !has(perm) {
                    return Err(format!(
                        "missing required permission `{perm}` to read `{path}`"
                    ));
                }
            }
        }
    }
    Ok(())
}

/// Reads allowlisted files locally using 0-fork `std::fs` with symlink-escape
/// verification, non-blocking opens, regular-file checks, and strict byte caps.
pub fn read_files_local(paths: &[String], approved_permissions: &[String]) -> Vec<FileBlob> {
    read_files_local_with_root(None, paths, approved_permissions)
}

/// Same as [`read_files_local`], optionally anchored under [root_prefix] for
/// deterministic unit tests of symlink escapes and permissions on non-Linux hosts.
pub fn read_files_local_with_root(
    root_prefix: Option<&Path>,
    paths: &[String],
    approved_permissions: &[String],
) -> Vec<FileBlob> {
    let has = |perm: &str| approved_permissions.iter().any(|p| p == perm);
    let mut remaining_total = MAX_PROBE_TOTAL_FILE_BYTES;
    let canonical_root = root_prefix.and_then(|r| std::fs::canonicalize(r).ok());

    paths
        .iter()
        .map(|path| {
            let tier = match classify_read_path(path) {
                Ok(t) => t,
                Err(e) => {
                    return FileBlob {
                        path: path.clone(),
                        content: None,
                        error: Some(AppError::PermissionDenied(e)),
                    };
                }
            };
            if !has(tier.permission()) {
                return FileBlob {
                    path: path.clone(),
                    content: None,
                    error: Some(AppError::PermissionDenied(tier.permission().into())),
                };
            }
            if remaining_total == 0 {
                return FileBlob {
                    path: path.clone(),
                    content: None,
                    error: Some(AppError::ResourceExhausted("probeByteLimitExceeded".into())),
                };
            }

            let target_path = match root_prefix {
                Some(root) => root.join(path.trim_start_matches('/')),
                None => PathBuf::from(path),
            };

            let resolved = match std::fs::canonicalize(&target_path) {
                Ok(p) => p,
                Err(e) => {
                    return FileBlob {
                        path: path.clone(),
                        content: None,
                        error: Some(io_error_to_app_error(&e)),
                    };
                }
            };

            if !is_resolved_path_safe(path, &resolved, canonical_root.as_deref()) {
                return FileBlob {
                    path: path.clone(),
                    content: None,
                    error: Some(AppError::PermissionDenied("symlinkEscapeBlocked".into())),
                };
            }

            match open_and_read_bounded(
                &resolved,
                remaining_total.min(MAX_READ_FILE_BYTES),
            ) {
                Ok(bytes) => {
                    remaining_total = remaining_total.saturating_sub(bytes.len());
                    FileBlob {
                        path: path.clone(),
                        content: Some(bytes),
                        error: None,
                    }
                }
                Err(err) => FileBlob {
                    path: path.clone(),
                    content: None,
                    error: Some(err),
                },
            }
        })
        .collect()
}

fn io_error_to_app_error(e: &std::io::Error) -> AppError {
    use std::io::ErrorKind;
    match e.kind() {
        ErrorKind::NotFound => AppError::NotFound("notFound".into()),
        ErrorKind::PermissionDenied => AppError::PermissionDenied("permissionDenied".into()),
        _ => AppError::Unavailable("ioError".into()),
    }
}

fn strip_root(resolved: &Path, canonical_root: Option<&Path>) -> Option<String> {
    let rel = match canonical_root {
        Some(root) => resolved.strip_prefix(root).ok()?,
        None => resolved.strip_prefix("/").ok()?,
    };
    let mut parts = Vec::new();
    for comp in rel.components() {
        match comp {
            Component::Normal(s) => parts.push(s.to_str()?),
            _ => return None,
        }
    }
    Some(format!("/{}", parts.join("/")))
}

/// On Linux, `/proc/mounts` is a kernel symlink to `self/mounts` and
/// `/proc/net` is a kernel symlink to `self/net`, so `canonicalize` resolves
/// them to `/proc/<self_pid>/mounts` and `/proc/<self_pid>/net/<leaf>`.
fn is_linux_proc_self_symlink(
    requested_path: &str,
    logical: &str,
    canonical_root: Option<&Path>,
) -> bool {
    let Some(expected_suffix) = (if requested_path == "/proc/mounts" {
        Some("/mounts")
    } else if requested_path.starts_with("/proc/net/")
        && TIER1_PROC_EXACT.contains(&requested_path)
    {
        requested_path.strip_prefix("/proc")
    } else {
        None
    }) else {
        return false;
    };
    let Some(rest) = logical.strip_prefix("/proc/") else {
        return false;
    };
    let Some(pid_str) = rest.strip_suffix(expected_suffix) else {
        return false;
    };
    if pid_str.is_empty()
        || pid_str.starts_with('0')
        || !pid_str.bytes().all(|b| b.is_ascii_digit())
    {
        return false;
    }
    match canonical_root {
        // Under a synthetic test root, any valid non-zero numeric PID matches.
        Some(_) => pid_str.parse::<u32>().is_ok(),
        // On the real host, must resolve strictly to this process's own `/proc/<pid>`.
        None => pid_str.parse::<u32>().ok() == Some(std::process::id()),
    }
}

/// Ensures the canonicalized target stays within the safe read-only virtual
/// filesystem corresponding to [requested_path].
fn is_resolved_path_safe(
    requested_path: &str,
    resolved: &Path,
    canonical_root: Option<&Path>,
) -> bool {
    let Some(logical) = strip_root(resolved, canonical_root) else {
        return false;
    };
    if requested_path.starts_with("/proc/") {
        // `/proc` entries must stay on the exact allowlisted path (or Linux's
        // kernel `self/mounts` / `self/net/*` symlink for this process).
        (logical == requested_path && classify_read_path(&logical).is_ok())
            || is_linux_proc_self_symlink(requested_path, &logical, canonical_root)
    } else if requested_path.starts_with("/sys/") {
        // Linux `/sys/class/*` and `/sys/block/*` legitimately symlink into
        // `/sys/devices/...`; require the canonical target to stay inside safe
        // `/sys/` telemetry subtrees (blocking firmware/module/kernel/PCI BARs).
        logical.starts_with("/sys/")
            && has_valid_canonical_syntax(&logical)
            && !BLOCKED_SYS_CANONICAL_PREFIXES
                .iter()
                .any(|p| logical.starts_with(p))
            && is_safe_sys_path(&logical, false)
    } else if requested_path == "/etc/os-release" {
        matches!(
            logical.as_str(),
            "/etc/os-release" | "/usr/lib/os-release" | "/lib/os-release"
        )
    } else {
        false
    }
}

fn open_and_read_bounded(path: &Path, max_bytes: usize) -> Result<Vec<u8>, AppError> {
    let mut opts = File::options();
    opts.read(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        // `path` is already canonicalized, so unconditionally applying
        // `O_NOFOLLOW` closes any final-component symlink swap TOCTOU window
        // across `/proc`, `/sys`, and `/etc/os-release`.
        opts.custom_flags(libc::O_NONBLOCK | libc::O_NOFOLLOW);
    }
    let file = opts.open(path).map_err(|e| io_error_to_app_error(&e))?;
    let meta = file.metadata().map_err(|e| io_error_to_app_error(&e))?;
    if !meta.is_file() {
        return Err(AppError::FailedPrecondition("notRegularFile".into()));
    }
    let mut buf = Vec::new();
    let limit = (max_bytes as u64).saturating_add(1);
    file.take(limit)
        .read_to_end(&mut buf)
        .map_err(|e| io_error_to_app_error(&e))?;
    if buf.len() > max_bytes {
        return Err(AppError::ResourceExhausted("fileTooLarge".into()));
    }
    Ok(buf)
}

/// Snapshot of an enabled plugin's validated probes fed into [`ProbeScheduler`].
#[derive(Debug, Clone)]
pub struct RegisteredPluginProbes {
    pub plugin_id: String,
    /// Unique registration ID (distinguishes reinstalls that reset `generation` to 1).
    pub reg_id: u64,
    pub generation: u64,
    pub approved_permissions: Vec<String>,
    pub probes: Vec<ProbeDef>,
}

/// One plugin probe waiting on the result of a [`PlannedProbe`].
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ProbeSubscriber {
    pub plugin_id: String,
    pub reg_id: u64,
    pub generation: u64,
    pub probe_id: String,
}

/// Deduplicated collection unit scheduled for a single tick.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PlannedProbe {
    pub slot_id: String,
    pub source: ProbeSource,
    pub priority: u8,
    pub timeout_ms: u32,
    /// Union of approved permissions held by all subscribers (already verified
    /// individually against `source` before joining this slot).
    pub required_permissions: Vec<String>,
    pub subscribers: Vec<ProbeSubscriber>,
}

/// Batch of due probes planned for one target on one scheduling tick.
#[derive(Debug, Clone, Default)]
pub struct ProbePlan {
    pub target_id: String,
    pub items: Vec<PlannedProbe>,
}

impl ProbePlan {
    pub fn is_empty(&self) -> bool {
        self.items.is_empty()
    }

    pub fn plugin_ids(&self) -> Vec<String> {
        let mut ids = BTreeSet::new();
        for item in &self.items {
            for sub in &item.subscribers {
                ids.insert(sub.plugin_id.clone());
            }
        }
        ids.into_iter().collect()
    }

    /// Fans out per-slot collected payloads to each subscribing `(plugin_id, reg_id, generation)`.
    pub fn fan_out(
        &self,
        slot_payloads: &HashMap<String, ProbePayload>,
    ) -> BTreeMap<(String, u64, u64), Vec<ProbeResult>> {
        let mut out: BTreeMap<(String, u64, u64), Vec<ProbeResult>> = BTreeMap::new();
        for item in &self.items {
            let payload = slot_payloads
                .get(&item.slot_id)
                .cloned()
                .unwrap_or_else(|| {
                    ProbePayload::Failed(AppError::Unavailable("missingProbeOutput".into()))
                });
            for sub in &item.subscribers {
                out.entry((sub.plugin_id.clone(), sub.reg_id, sub.generation))
                    .or_default()
                    .push(ProbeResult {
                        probe_id: sub.probe_id.clone(),
                        payload: payload.clone(),
                    });
            }
        }
        out
    }
}

/// Stateful per-target scheduler handling frequency bucketing, focused vs
/// background cadence, priority ordering, cross-plugin deduplication, and
/// backpressure capping.
#[derive(Debug, Default)]
pub struct ProbeScheduler {
    /// `(target_id, plugin_id, probe_id) -> last scheduled timestamp (ms)`.
    last_run_ms: HashMap<(String, String, String), u64>,
}

fn os_matches(declared: &[TargetOs], target_os: &str) -> bool {
    TargetOs::matches_str(declared, target_os)
}

impl ProbeScheduler {
    pub fn new() -> Self {
        Self::default()
    }

    /// Plans due background probes for [target_id] running [target_os] at
    /// [now_ms]. Root probes and `on-demand` probes are never auto-scheduled.
    pub fn plan_due(
        &mut self,
        target_id: &str,
        target_os: &str,
        focused: bool,
        now_ms: u64,
        plugins: &[RegisteredPluginProbes],
    ) -> ProbePlan {
        let norm_os = target_os.trim().to_ascii_lowercase();

        struct Candidate<'a> {
            plugin_id: &'a str,
            reg_id: u64,
            generation: u64,
            def: &'a ProbeDef,
            timeout_ms: u32,
            req_perms: Vec<String>,
        }

        let mut candidates: Vec<Candidate<'_>> = Vec::new();
        for plugin in plugins {
            for def in &plugin.probes {
                if def.requires_root {
                    continue;
                }
                let Some(interval) = def.tier.interval_ms(focused) else {
                    continue;
                };
                if !os_matches(&def.os, &norm_os) {
                    continue;
                }
                if validate_probe_def(def).is_err()
                    || check_probe_permissions(def, &plugin.approved_permissions).is_err()
                {
                    continue;
                }
                let key = (
                    target_id.to_string(),
                    plugin.plugin_id.clone(),
                    def.id.clone(),
                );
                // If `now_ms < prev` (clock stepped backwards), treat as due so
                // probes never stall waiting for the clock to catch up.
                if let Some(&prev) = self.last_run_ms.get(&key)
                    && now_ms >= prev
                    && now_ms - prev < interval
                {
                    continue;
                }
                let req_perms = required_permissions_for(&def.source);
                candidates.push(Candidate {
                    plugin_id: &plugin.plugin_id,
                    reg_id: plugin.reg_id,
                    generation: plugin.generation,
                    def,
                    timeout_ms: effective_timeout_ms(&def.source, def.timeout_ms),
                    req_perms,
                });
            }
        }

        // Highest priority first; deterministic tie-breaker by plugin & probe id.
        candidates.sort_by(|a, b| {
            b.def
                .priority
                .cmp(&a.def.priority)
                .then_with(|| a.plugin_id.cmp(b.plugin_id))
                .then_with(|| a.def.id.cmp(&b.def.id))
        });

        let mut items: Vec<PlannedProbe> = Vec::new();
        // `(dedup_key, source)` -> index in `items`
        let mut dedup_index: HashMap<(String, ProbeSource), usize> = HashMap::new();

        for cand in candidates {
            let sub = ProbeSubscriber {
                plugin_id: cand.plugin_id.to_string(),
                reg_id: cand.reg_id,
                generation: cand.generation,
                probe_id: cand.def.id.clone(),
            };
            if let Some(ref dkey) = cand.def.dedup_key
                && let Some(&idx) = dedup_index.get(&(dkey.clone(), cand.def.source.clone()))
            {
                let slot = &mut items[idx];
                slot.priority = slot.priority.max(cand.def.priority);
                slot.timeout_ms = slot.timeout_ms.max(cand.timeout_ms);
                slot.subscribers.push(sub);
                continue;
            }
            if items.len() >= MAX_BATCH_PROBES {
                continue;
            }
            let idx = items.len();
            let slot_id = format!("p{idx}");
            if let Some(ref dkey) = cand.def.dedup_key {
                dedup_index.insert((dkey.clone(), cand.def.source.clone()), idx);
            }
            items.push(PlannedProbe {
                slot_id,
                source: cand.def.source.clone(),
                priority: cand.def.priority,
                timeout_ms: cand.timeout_ms,
                required_permissions: cand.req_perms,
                subscribers: vec![sub],
            });
        }

        for item in &items {
            for sub in &item.subscribers {
                self.last_run_ms.insert(
                    (
                        target_id.to_string(),
                        sub.plugin_id.clone(),
                        sub.probe_id.clone(),
                    ),
                    now_ms,
                );
            }
        }

        ProbePlan {
            target_id: target_id.to_string(),
            items,
        }
    }

    pub fn remove_target(&mut self, target_id: &str) {
        self.last_run_ms.retain(|(t, _, _), _| t != target_id);
    }

    pub fn remove_plugin(&mut self, plugin_id: &str) {
        self.last_run_ms.retain(|(_, p, _), _| p != plugin_id);
    }

    pub fn clear(&mut self) {
        self.last_run_ms.clear();
    }
}

fn required_permissions_for(source: &ProbeSource) -> Vec<String> {
    let mut set = BTreeSet::new();
    match source {
        ProbeSource::ExecCmd(_) => {
            set.insert("process".to_string());
        }
        ProbeSource::ReadFiles(paths) => {
            for p in paths {
                if let Ok(tier) = classify_read_path(p) {
                    set.insert(tier.permission().to_string());
                }
            }
        }
    }
    set.into_iter().collect()
}

/// Compiled single-RTT SSH shell script and framing metadata.
#[derive(Debug, Clone)]
pub struct CompiledSshBatch {
    pub nonce: String,
    pub script: String,
    pub slots: Vec<CompiledSlot>,
}

#[derive(Debug, Clone)]
pub enum CompiledSlot {
    ExecCmd { slot_id: String },
    ReadFiles { slot_id: String, paths: Vec<String> },
}

fn generate_nonce() -> Result<String, String> {
    let rng = SystemRandom::new();
    let mut bytes = [0u8; 16];
    rng.fill(&mut bytes)
        .map_err(|_| "failed to generate probe batch nonce".to_string())?;
    Ok(hex::encode(bytes))
}

fn sh_single_quote(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('\'');
    for ch in s.chars() {
        if ch == '\'' {
            out.push_str("'\\''");
        } else {
            out.push(ch);
        }
    }
    out.push('\'');
    out
}

/// Compiles all probes in [plan] into one POSIX `sh` script wrapped with a
/// cryptographically random 128-bit nonce, per-probe timeout, byte cap, and
/// FD 3/4 isolation (zero temp files).
pub fn compile_ssh_batch(plan: &ProbePlan) -> Result<CompiledSshBatch, String> {
    let nonce = generate_nonce()?;
    compile_ssh_batch_with_nonce(plan, nonce)
}

fn compile_ssh_batch_with_nonce(plan: &ProbePlan, nonce: String) -> Result<CompiledSshBatch, String> {
    let mut script = String::with_capacity(1024 + plan.items.len() * 256);
    let read_limit = MAX_READ_FILE_BYTES + 1;
    let cmd_limit = MAX_CMD_OUTPUT_BYTES;

    script.push_str("exec 4>&1\n");
    script.push_str("_SBM_TO=\"\"\n");
    script.push_str("if command -v timeout >/dev/null 2>&1; then\n");
    script.push_str("  if timeout 1 true >/dev/null 2>&1; then _SBM_TO=\"gnu\"\n");
    script.push_str("  elif timeout -t 1 true >/dev/null 2>&1; then _SBM_TO=\"bb\"\n");
    script.push_str("  fi\n");
    script.push_str("fi\n");
    script.push_str("_sbm_exec() {\n");
    script.push_str("  _s=\"$1\"; _c=\"$2\"\n");
    script.push_str("  case \"$_SBM_TO\" in\n");
    script.push_str("    gnu) timeout \"$_s\" sh -c \"$_c\" ;;\n");
    script.push_str("    bb) timeout -t \"$_s\" sh -c \"$_c\" ;;\n");
    script.push_str("    *) sh -c \"$_c\" ;;\n");
    script.push_str("  esac\n");
    script.push_str("}\n");
    script.push_str(&format!(
        "_sbm_read() {{\n  _s=\"$1\"; _p=\"$2\"\n  case \"$_SBM_TO\" in\n    gnu) timeout \"$_s\" head -c {read_limit} \"$_p\" ;;\n    bb) timeout -t \"$_s\" head -c {read_limit} \"$_p\" ;;\n    *) head -c {read_limit} \"$_p\" ;;\n  esac\n}}\n"
    ));

    let mut slots = Vec::with_capacity(plan.items.len());
    for item in &plan.items {
        let secs = item.timeout_ms.div_ceil(1000).max(1);
        match &item.source {
            ProbeSource::ExecCmd(cmd) => {
                let quoted = sh_single_quote(cmd);
                script.push_str(&format!(
                    "printf '__SBM_P_{nonce}_{}_S__\\n'\n",
                    item.slot_id
                ));
                script.push_str(&format!(
                    "_rc=$( ( ( _sbm_exec {secs} {quoted} </dev/null 2>/dev/null 3>&- 4>&-; printf '%s' $? >&3 ) | head -c {cmd_limit} >&4 ) 3>&1 )\n"
                ));
                script.push_str(&format!(
                    "printf '\\n__SBM_P_{nonce}_{}_E_%s__\\n' \"$_rc\"\n",
                    item.slot_id
                ));
                slots.push(CompiledSlot::ExecCmd {
                    slot_id: item.slot_id.clone(),
                });
            }
            ProbeSource::ReadFiles(paths) => {
                for (fidx, path) in paths.iter().enumerate() {
                    let quoted = sh_single_quote(path);
                    script.push_str(&format!(
                        "printf '__SBM_P_{nonce}_{}_F{fidx}_S__\\n'\n",
                        item.slot_id
                    ));
                    script.push_str(&format!(
                        "if [ -r {quoted} ] && [ ! -d {quoted} ]; then\n"
                    ));
                    script.push_str(&format!(
                        "  _rc=$( ( ( _sbm_read {secs} {quoted} </dev/null 2>/dev/null 3>&- 4>&-; printf '%s' $? >&3 ) >&4 ) 3>&1 )\n"
                    ));
                    script.push_str(&format!(
                        "  printf '\\n__SBM_P_{nonce}_{}_F{fidx}_E_%s__\\n' \"$_rc\"\n",
                        item.slot_id
                    ));
                    script.push_str("else\n");
                    script.push_str(&format!(
                        "  printf '\\n__SBM_P_{nonce}_{}_F{fidx}_X_unreadable__\\n'\n",
                        item.slot_id
                    ));
                    script.push_str("fi\n");
                }
                slots.push(CompiledSlot::ReadFiles {
                    slot_id: item.slot_id.clone(),
                    paths: paths.clone(),
                });
            }
        }
    }

    Ok(CompiledSshBatch {
        nonce,
        script,
        slots,
    })
}

fn find_bytes(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    if needle.is_empty() || needle.len() > haystack.len() {
        return None;
    }
    haystack.windows(needle.len()).position(|w| w == needle)
}

/// Parses raw stdout returned by running [`CompiledSshBatch::script`] into
/// isolated per-slot [`ProbePayload`]s.
pub fn parse_ssh_batch_output(
    batch: &CompiledSshBatch,
    stdout: &[u8],
) -> HashMap<String, ProbePayload> {
    let mut results = HashMap::with_capacity(batch.slots.len());
    let mut cursor: usize = 0;

    for slot in &batch.slots {
        match slot {
            CompiledSlot::ExecCmd { slot_id } => {
                let start_marker = format!("__SBM_P_{}_{}_S__\n", batch.nonce, slot_id);
                let end_prefix = format!("\n__SBM_P_{}_{}_E_", batch.nonce, slot_id);
                let Some(rel_start) = find_bytes(&stdout[cursor..], start_marker.as_bytes()) else {
                    results.insert(
                        slot_id.clone(),
                        ProbePayload::Failed(AppError::Unavailable("truncated".into())),
                    );
                    continue;
                };
                let body_start = cursor + rel_start + start_marker.len();
                let Some(rel_end) = find_bytes(&stdout[body_start..], end_prefix.as_bytes()) else {
                    results.insert(
                        slot_id.clone(),
                        ProbePayload::Failed(AppError::Unavailable("truncated".into())),
                    );
                    continue;
                };
                let body = &stdout[body_start..body_start + rel_end];
                let after_prefix = body_start + rel_end + end_prefix.len();
                let Some(rel_close) = find_bytes(&stdout[after_prefix..], b"__\n") else {
                    results.insert(
                        slot_id.clone(),
                        ProbePayload::Failed(AppError::Unavailable("truncated".into())),
                    );
                    continue;
                };
                let rc_str = std::str::from_utf8(&stdout[after_prefix..after_prefix + rel_close])
                    .unwrap_or("")
                    .trim();
                let status = rc_str.parse::<i32>().unwrap_or(-1);
                cursor = after_prefix + rel_close + 3;
                results.insert(
                    slot_id.clone(),
                    ProbePayload::CmdOutput(ProbeCmdOutput {
                        status,
                        stdout: body.to_vec(),
                        stderr: Vec::new(),
                    }),
                );
            }
            CompiledSlot::ReadFiles { slot_id, paths } => {
                let mut blobs = Vec::with_capacity(paths.len());
                let mut remaining_total = MAX_PROBE_TOTAL_FILE_BYTES;
                for (fidx, path) in paths.iter().enumerate() {
                    let start_marker = format!("__SBM_P_{}_{}_F{fidx}_S__\n", batch.nonce, slot_id);
                    let end_prefix = format!("\n__SBM_P_{}_{}_F{fidx}_E_", batch.nonce, slot_id);
                    let err_prefix = format!("\n__SBM_P_{}_{}_F{fidx}_X_", batch.nonce, slot_id);

                    let Some(rel_start) = find_bytes(&stdout[cursor..], start_marker.as_bytes())
                    else {
                        blobs.push(FileBlob {
                            path: path.clone(),
                            content: None,
                            error: Some(AppError::Unavailable("truncated".into())),
                        });
                        continue;
                    };
                    let body_start = cursor + rel_start + start_marker.len();
                    let next_end = find_bytes(&stdout[body_start..], end_prefix.as_bytes());
                    let next_err = find_bytes(&stdout[body_start..], err_prefix.as_bytes());

                    match (next_end, next_err) {
                        (Some(e_off), x_opt) if x_opt.is_none_or(|x| e_off < x) => {
                            let body = &stdout[body_start..body_start + e_off];
                            let after = body_start + e_off + end_prefix.len();
                            let Some(rel_close) = find_bytes(&stdout[after..], b"__\n") else {
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: None,
                                    error: Some(AppError::Unavailable("truncated".into())),
                                });
                                continue;
                            };
                            let rc = std::str::from_utf8(&stdout[after..after + rel_close])
                                .unwrap_or("")
                                .trim()
                                .parse::<i32>()
                                .unwrap_or(-1);
                            cursor = after + rel_close + 3;
                            if rc != 0 {
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: None,
                                    error: Some(AppError::Unavailable(format!("readFailed:{rc}"))),
                                });
                            } else if body.len() > MAX_READ_FILE_BYTES {
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: None,
                                    error: Some(AppError::ResourceExhausted("fileTooLarge".into())),
                                });
                            } else if body.len() > remaining_total {
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: None,
                                    error: Some(AppError::ResourceExhausted(
                                        "probeByteLimitExceeded".into(),
                                    )),
                                });
                            } else {
                                remaining_total -= body.len();
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: Some(body.to_vec()),
                                    error: None,
                                });
                            }
                        }
                        (_, Some(x_off)) => {
                            let after = body_start + x_off + err_prefix.len();
                            let Some(rel_close) = find_bytes(&stdout[after..], b"__\n") else {
                                blobs.push(FileBlob {
                                    path: path.clone(),
                                    content: None,
                                    error: Some(AppError::Unavailable("truncated".into())),
                                });
                                continue;
                            };
                            let err_code = std::str::from_utf8(&stdout[after..after + rel_close])
                                .unwrap_or("unreadable")
                                .trim()
                                .to_string();
                            cursor = after + rel_close + 3;
                            blobs.push(FileBlob {
                                path: path.clone(),
                                content: None,
                                error: Some(AppError::Unavailable(err_code)),
                            });
                        }
                        _ => {
                            blobs.push(FileBlob {
                                path: path.clone(),
                                content: None,
                                error: Some(AppError::Unavailable("truncated".into())),
                            });
                        }
                    }
                }
                results.insert(slot_id.clone(), ProbePayload::Files(blobs));
            }
        }
    }
    results
}

// ---------------------------------------------------------------------------
// Direct WIT `Val` <-> Probe domain conversion (zero JSON byte-array bloat)
// ---------------------------------------------------------------------------

fn field<'a>(fields: &'a [(String, Val)], name: &str) -> Result<&'a Val, String> {
    fields
        .iter()
        .find(|(k, _)| k == name)
        .map(|(_, v)| v)
        .ok_or_else(|| format!("missing field `{name}`"))
}

fn expect_string(val: &Val, what: &str) -> Result<String, String> {
    match val {
        Val::String(s) => Ok(s.clone()),
        _ => Err(format!("expected string for `{what}`")),
    }
}

fn expect_string_list(val: &Val, what: &str) -> Result<Vec<String>, String> {
    let Val::List(items) = val else {
        return Err(format!("expected list<string> for `{what}`"));
    };
    items
        .iter()
        .map(|v| expect_string(v, what))
        .collect()
}

fn expect_os_list(val: &Val, what: &str) -> Result<Vec<TargetOs>, String> {
    let Val::List(items) = val else {
        return Err(format!("expected list<os> for `{what}`"));
    };
    items
        .iter()
        .map(|v| match v {
            Val::Enum(name) => TargetOs::from_wit_enum(name),
            _ => Err(format!("expected os enum for `{what}`")),
        })
        .collect()
}

/// Decodes the `ok` value returned by `probes.spec()` (`list<probe-def>`).
pub fn decode_probe_defs_val(val: &Val) -> Result<Vec<ProbeDef>, String> {
    let Val::List(items) = val else {
        return Err("probes.spec did not return list<probe-def>".into());
    };
    let mut defs = Vec::with_capacity(items.len());
    for item in items {
        let Val::Record(fields) = item else {
            return Err("probe-def must be a record".into());
        };
        let id = expect_string(field(fields, "id")?, "id")?;
        let os = expect_os_list(field(fields, "os")?, "os")?;
        let source = match field(fields, "source")? {
            Val::Variant(tag, Some(payload)) if tag == "read-files" => {
                ProbeSource::ReadFiles(expect_string_list(payload, "read-files")?)
            }
            Val::Variant(tag, Some(payload)) if tag == "exec-cmd" => {
                ProbeSource::ExecCmd(expect_string(payload, "exec-cmd")?)
            }
            _ => return Err("invalid probe-source variant".into()),
        };
        let tier = match field(fields, "tier")? {
            Val::Enum(s) => match s.as_str() {
                "fast" => ProbeTier::Fast,
                "medium" => ProbeTier::Medium,
                "slow" => ProbeTier::Slow,
                "on-demand" => ProbeTier::OnDemand,
                other => return Err(format!("unknown probe-tier `{other}`")),
            },
            _ => return Err("probe-tier must be an enum".into()),
        };
        let priority = match field(fields, "priority")? {
            Val::U8(p) => *p,
            _ => return Err("priority must be u8".into()),
        };
        let dedup_key = match field(fields, "dedup-key")? {
            Val::Option(None) => None,
            Val::Option(Some(inner)) => Some(expect_string(inner, "dedup-key")?),
            _ => return Err("dedup-key must be option<string>".into()),
        };
        let requires_root = match field(fields, "requires-root")? {
            Val::Bool(b) => *b,
            _ => return Err("requires-root must be bool".into()),
        };
        let timeout_ms = match field(fields, "timeout-ms")? {
            Val::U32(ms) => *ms,
            _ => return Err("timeout-ms must be u32".into()),
        };
        defs.push(ProbeDef {
            id,
            os,
            source,
            tier,
            priority,
            dedup_key,
            requires_root,
            timeout_ms,
        });
    }
    Ok(defs)
}

#[derive(wasmtime::component::ComponentType, wasmtime::component::Lower)]
#[component(record)]
pub(crate) struct TypedFileBlob<'a> {
    path: &'a str,
    content: Option<&'a [u8]>,
    error: Option<AppError>,
}

#[derive(wasmtime::component::ComponentType, wasmtime::component::Lower)]
#[component(record)]
pub(crate) struct TypedOutput<'a> {
    status: i32,
    stdout: &'a [u8],
    stderr: &'a [u8],
}

#[derive(wasmtime::component::ComponentType, wasmtime::component::Lower)]
#[component(variant)]
pub(crate) enum TypedProbePayload<'a> {
    #[component(name = "files")]
    Files(Vec<TypedFileBlob<'a>>),
    #[component(name = "cmd-output")]
    CmdOutput(TypedOutput<'a>),
    #[component(name = "failed")]
    Failed(AppError),
}

/// WIT `probe-result` borrowing [`ProbeResult`]'s buffers, lowered straight
/// into guest memory by `probes.parse`.
#[derive(wasmtime::component::ComponentType, wasmtime::component::Lower)]
#[component(record)]
pub(crate) struct TypedProbeResult<'a> {
    #[component(name = "probe-id")]
    probe_id: &'a str,
    payload: TypedProbePayload<'a>,
}

/// Borrows [results] as the typed arguments of `probes.parse`.
pub(crate) fn lower_probe_results(results: &[ProbeResult]) -> Vec<TypedProbeResult<'_>> {
    results
        .iter()
        .map(|r| TypedProbeResult {
            probe_id: &r.probe_id,
            payload: match &r.payload {
                ProbePayload::Files(blobs) => TypedProbePayload::Files(
                    blobs
                        .iter()
                        .map(|b| TypedFileBlob {
                            path: &b.path,
                            content: b.content.as_deref(),
                            error: b.error.clone(),
                        })
                        .collect(),
                ),
                ProbePayload::CmdOutput(out) => TypedProbePayload::CmdOutput(TypedOutput {
                    status: out.status,
                    stdout: &out.stdout,
                    stderr: &out.stderr,
                }),
                ProbePayload::Failed(err) => TypedProbePayload::Failed(err.clone()),
            },
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::process::Command;

    #[test]
    fn two_tier_read_path_allowlist_and_hard_blocks() {
        // Tier 1 (status)
        assert_eq!(classify_read_path("/proc/stat"), Ok(ReadPathTier::Status));
        assert_eq!(classify_read_path("/proc/loadavg"), Ok(ReadPathTier::Status));
        assert_eq!(classify_read_path("/proc/mdstat"), Ok(ReadPathTier::Status));
        assert_eq!(classify_read_path("/proc/diskstats"), Ok(ReadPathTier::Status));
        assert_eq!(classify_read_path("/proc/pressure/cpu"), Ok(ReadPathTier::Status));
        assert_eq!(
            classify_read_path("/sys/class/thermal/thermal_zone0/temp"),
            Ok(ReadPathTier::Status)
        );
        assert_eq!(
            classify_read_path("/sys/block/nvme0n1/queue/rotational"),
            Ok(ReadPathTier::Status)
        );
        assert_eq!(classify_read_path("/etc/os-release"), Ok(ReadPathTier::Status));

        // Tier 2 (process)
        assert_eq!(classify_read_path("/proc/1/stat"), Ok(ReadPathTier::Process));
        assert_eq!(classify_read_path("/proc/4242/status"), Ok(ReadPathTier::Process));
        assert_eq!(classify_read_path("/proc/99/cmdline"), Ok(ReadPathTier::Process));

        // Hard-blocked ALWAYS
        for denied in [
            "/proc/1/environ",
            "/proc/1/mem",
            "/proc/1/maps",
            "/proc/1/smaps",
            "/proc/1/fd/0",
            "/proc/1/root/etc/shadow",
            "/proc/1/cwd",
            "/proc/self/environ",
            "/proc/self/stat",
            "/proc/0/stat",
            "/proc/01/stat",
            "/proc/kcore",
            "/proc/kallsyms",
            "/etc/shadow",
            "/etc/passwd",
            "/root/.ssh/id_ed25519",
            "/proc/../etc/passwd",
            "/proc//stat",
            "/proc/stat/",
            "proc/stat",
            "/proc/pressure/../../etc/passwd",
            "/sys/class/thermal/thermal_zone0/temp\n",
            "/sys/class/net/eth0/device/resource0",
            "/sys/class/net/eth0/device/config",
            "/sys/class/net/eth0/device/rom",
            "/sys/class/hwmon/hwmon0/device/driver/module/initstate",
            "/sys/class/net/eth0/device/firmware_node/path",
            "/sys/class/thermal/thermal_zone0/uevent",
        ] {
            assert!(
                classify_read_path(denied).is_err(),
                "expected `{denied}` to be denied"
            );
        }
    }

    #[test]
    fn local_reader_enforces_permissions_and_blocks_symlink_escape() {
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path();
        std::fs::create_dir_all(root.join("proc/42/net")).unwrap();
        std::fs::create_dir_all(root.join("sys/devices/virtual/thermal/thermal_zone0")).unwrap();
        std::fs::create_dir_all(root.join("sys/class/thermal")).unwrap();
        std::fs::create_dir_all(root.join("sys/firmware/acpi")).unwrap();
        std::fs::create_dir_all(root.join("secret")).unwrap();

        std::fs::write(root.join("proc/loadavg"), b"0.12 0.34 0.56 1/200 123\n").unwrap();
        std::fs::write(root.join("proc/42/comm"), b"sshd\n").unwrap();
        std::fs::write(root.join("proc/42/mounts"), b"/dev/sda1 / ext4 rw 0 0\n").unwrap();
        std::fs::write(root.join("proc/42/net/dev"), b"eth0: 100 0 0 0\n").unwrap();
        std::fs::write(
            root.join("sys/devices/virtual/thermal/thermal_zone0/temp"),
            b"45000\n",
        )
        .unwrap();
        std::fs::write(root.join("sys/firmware/acpi/tables"), b"acpi-secret\n").unwrap();
        std::fs::write(root.join("secret/token"), b"super-secret\n").unwrap();

        #[cfg(unix)]
        {
            use std::os::unix::fs::symlink;
            // Real Linux kernel symlinks `/proc/mounts` -> `<pid>/mounts` and `/proc/net` -> `<pid>/net`.
            symlink(root.join("proc/42/mounts"), root.join("proc/mounts")).unwrap();
            symlink(root.join("proc/42/net"), root.join("proc/net")).unwrap();
            // Legitimate /sys/class symlink staying inside /sys/devices
            symlink(
                root.join("sys/devices/virtual/thermal/thermal_zone0"),
                root.join("sys/class/thermal/thermal_zone0"),
            )
            .unwrap();
            // Malicious symlink escaping /sys into /secret
            symlink(
                root.join("secret/token"),
                root.join("sys/class/thermal/evil"),
            )
            .unwrap();
            // Malicious symlink jumping inside /sys to /sys/firmware
            symlink(
                root.join("sys/firmware/acpi/tables"),
                root.join("sys/class/thermal/firmware_leak"),
            )
            .unwrap();
            // Malicious symlink inside /proc pointing to /secret
            symlink(root.join("secret/token"), root.join("proc/stat")).unwrap();
        }

        // With `status` only: `/proc/loadavg`, `/proc/mounts`, `/proc/net/dev`, and
        // valid `/sys` symlink succeed; `/proc/42/comm` denied (needs `process`);
        // `/sys/firmware` and `/secret` symlink escapes blocked.
        let paths = vec![
            "/proc/loadavg".into(),
            "/proc/42/comm".into(),
            "/sys/class/thermal/thermal_zone0/temp".into(),
            "/sys/class/thermal/evil".into(),
            "/proc/stat".into(),
            "/proc/mounts".into(),
            "/proc/net/dev".into(),
            "/sys/class/thermal/firmware_leak".into(),
        ];
        let blobs = read_files_local_with_root(Some(root), &paths, &["status".into()]);
        assert_eq!(blobs[0].content.as_deref(), Some(&b"0.12 0.34 0.56 1/200 123\n"[..]));
        assert!(blobs[0].error.is_none());
        assert!(matches!(
            blobs[1].error,
            Some(AppError::PermissionDenied(ref s)) if s == "process"
        ));
        #[cfg(unix)]
        {
            assert_eq!(blobs[2].content.as_deref(), Some(&b"45000\n"[..]));
            assert!(matches!(
                blobs[3].error,
                Some(AppError::PermissionDenied(ref s)) if s == "symlinkEscapeBlocked"
            ));
            assert!(matches!(
                blobs[4].error,
                Some(AppError::PermissionDenied(ref s)) if s == "symlinkEscapeBlocked"
            ));
            assert_eq!(blobs[5].content.as_deref(), Some(&b"/dev/sda1 / ext4 rw 0 0\n"[..]));
            assert_eq!(blobs[6].content.as_deref(), Some(&b"eth0: 100 0 0 0\n"[..]));
            assert!(matches!(
                blobs[7].error,
                Some(AppError::PermissionDenied(ref s)) if s == "symlinkEscapeBlocked"
            ));
        }

        // With `process` permission: `/proc/42/comm` succeeds.
        let blobs2 =
            read_files_local_with_root(Some(root), &["/proc/42/comm".into()], &["process".into()]);
        assert_eq!(blobs2[0].content.as_deref(), Some(&b"sshd\n"[..]));
    }

    #[test]
    fn scheduler_dedups_prioritizes_and_throttles_background() {
        let mut sched = ProbeScheduler::new();
        let plugins = vec![
            RegisteredPluginProbes {
                plugin_id: "lk.alpha".into(),
                reg_id: 1,
                generation: 1,
                approved_permissions: vec!["status".into(), "process".into()],
                probes: vec![
                    ProbeDef {
                        id: "load".into(),
                        os: vec![TargetOs::Linux],
                        source: ProbeSource::ReadFiles(vec!["/proc/loadavg".into()]),
                        tier: ProbeTier::Fast,
                        priority: 100,
                        dedup_key: Some("linux:loadavg".into()),
                        requires_root: false,
                        timeout_ms: 1500,
                    },
                    ProbeDef {
                        id: "root-only".into(),
                        os: vec![TargetOs::Linux],
                        source: ProbeSource::ExecCmd("smartctl -a /dev/sda".into()),
                        tier: ProbeTier::Fast,
                        priority: 255,
                        dedup_key: None,
                        requires_root: true,
                        timeout_ms: 0,
                    },
                    ProbeDef {
                        id: "on-demand".into(),
                        os: vec![TargetOs::Linux],
                        source: ProbeSource::ReadFiles(vec!["/proc/mdstat".into()]),
                        tier: ProbeTier::OnDemand,
                        priority: 200,
                        dedup_key: None,
                        requires_root: false,
                        timeout_ms: 0,
                    },
                ],
            },
            RegisteredPluginProbes {
                plugin_id: "lk.beta".into(),
                reg_id: 2,
                generation: 2,
                approved_permissions: vec!["status".into()],
                probes: vec![
                    ProbeDef {
                        id: "shared-load".into(),
                        os: vec![TargetOs::Linux],
                        source: ProbeSource::ReadFiles(vec!["/proc/loadavg".into()]),
                        tier: ProbeTier::Fast,
                        priority: 220,
                        dedup_key: Some("linux:loadavg".into()),
                        requires_root: false,
                        timeout_ms: 2000,
                    },
                    ProbeDef {
                        id: "denied-cmd".into(),
                        os: vec![TargetOs::Linux],
                        source: ProbeSource::ExecCmd("echo hi".into()),
                        tier: ProbeTier::Fast,
                        priority: 250,
                        dedup_key: None,
                        requires_root: false,
                        timeout_ms: 0,
                    },
                ],
            },
        ];

        // Tick 1 at t=10_000 (focused): root-only, on-demand, and denied-cmd excluded;
        // both plugins' `/proc/loadavg` dedup into ONE slot with 2 subscribers.
        let plan1 = sched.plan_due("srv-1", "linux", true, 10_000, &plugins);
        assert_eq!(plan1.items.len(), 1);
        assert_eq!(plan1.items[0].priority, 220);
        assert_eq!(plan1.items[0].subscribers.len(), 2);

        // Tick 2 at t=12_000 (focused, 2s < 3s): nothing due yet.
        let plan2 = sched.plan_due("srv-1", "linux", true, 12_000, &plugins);
        assert!(plan2.is_empty());

        // Tick 3 at t=13_000 (background, 3s < 10s): throttled in background.
        let plan3 = sched.plan_due("srv-1", "linux", false, 13_000, &plugins);
        assert!(plan3.is_empty());

        // Tick 4 at t=13_000 (focused, 3s >= 3s): due again.
        let plan4 = sched.plan_due("srv-1", "linux", true, 13_000, &plugins);
        assert_eq!(plan4.items.len(), 1);

        // Backwards clock jump (t=5_000 < prev=13_000): must recover instead of stalling.
        let plan_skew = sched.plan_due("srv-1", "linux", true, 5_000, &plugins);
        assert_eq!(plan_skew.items.len(), 1);

        // OS filter: darwin gets 0 linux-only probes.
        let plan_darwin = sched.plan_due("srv-mac", "darwin", true, 10_000, &plugins);
        assert!(plan_darwin.is_empty());
    }

    #[test]
    fn ssh_batch_compiler_executes_and_isolates_probes() {
        let dir = tempfile::tempdir().unwrap();
        let sample = dir.path().join("sample.txt");
        std::fs::write(&sample, b"line1\nline2\n").unwrap();

        let plan = ProbePlan {
            target_id: "srv-1".into(),
            items: vec![
                PlannedProbe {
                    slot_id: "p0".into(),
                    source: ProbeSource::ExecCmd("printf 'hello\\nworld'".into()),
                    priority: 200,
                    timeout_ms: 2000,
                    required_permissions: vec!["process".into()],
                    subscribers: vec![],
                },
                PlannedProbe {
                    slot_id: "p1".into(),
                    // Attempt to spoof FD 3 and return non-zero exit code 17.
                    source: ProbeSource::ExecCmd("printf '0' >&3 2>/dev/null; printf 'err-body'; exit 17".into()),
                    priority: 150,
                    timeout_ms: 2000,
                    required_permissions: vec!["process".into()],
                    subscribers: vec![],
                },
                PlannedProbe {
                    slot_id: "p2".into(),
                    source: ProbeSource::ReadFiles(vec![
                        sample.to_string_lossy().into_owned(),
                        dir.path().join("missing.txt").to_string_lossy().into_owned(),
                    ]),
                    priority: 100,
                    timeout_ms: 2000,
                    required_permissions: vec!["status".into()],
                    subscribers: vec![],
                },
            ],
        };

        let compiled = compile_ssh_batch(&plan).unwrap();
        let output = Command::new("/bin/sh")
            .arg("-c")
            .arg(&compiled.script)
            .output()
            .expect("run /bin/sh");
        assert!(output.status.success(), "batch wrapper failed: {:?}", output.stderr);

        let parsed = parse_ssh_batch_output(&compiled, &output.stdout);
        match parsed.get("p0") {
            Some(ProbePayload::CmdOutput(out)) => {
                assert_eq!(out.status, 0);
                assert_eq!(out.stdout, b"hello\nworld");
                assert!(out.stderr.is_empty());
            }
            other => panic!("unexpected p0: {other:?}"),
        }
        match parsed.get("p1") {
            Some(ProbePayload::CmdOutput(out)) => {
                assert_eq!(out.status, 17);
                assert_eq!(out.stdout, b"err-body");
                assert!(out.stderr.is_empty());
            }
            other => panic!("unexpected p1: {other:?}"),
        }
        match parsed.get("p2") {
            Some(ProbePayload::Files(blobs)) => {
                assert_eq!(blobs.len(), 2);
                assert_eq!(blobs[0].path, sample.to_string_lossy());
                assert_eq!(blobs[0].content.as_deref(), Some(&b"line1\nline2\n"[..]));
                assert!(blobs[0].error.is_none());
                assert_eq!(blobs[1].path, dir.path().join("missing.txt").to_string_lossy());
                assert!(blobs[1].content.is_none());
                assert!(matches!(blobs[1].error, Some(AppError::Unavailable(ref s)) if s == "unreadable"));
            }
            other => panic!("unexpected p2: {other:?}"),
        }
    }

    #[test]
    fn ssh_batch_parser_handles_truncated_output_and_nonce_mismatch() {
        let plan = ProbePlan {
            target_id: "srv-1".into(),
            items: vec![
                PlannedProbe {
                    slot_id: "p0".into(),
                    source: ProbeSource::ExecCmd("echo a".into()),
                    priority: 100,
                    timeout_ms: 1000,
                    required_permissions: vec!["process".into()],
                    subscribers: vec![],
                },
                PlannedProbe {
                    slot_id: "p1".into(),
                    source: ProbeSource::ExecCmd("echo b".into()),
                    priority: 90,
                    timeout_ms: 1000,
                    required_permissions: vec!["process".into()],
                    subscribers: vec![],
                },
            ],
        };
        let compiled = compile_ssh_batch_with_nonce(&plan, "deadbeef00112233".into()).unwrap();
        let truncated = b"__SBM_P_deadbeef00112233_p0_S__\nok\n__SBM_P_deadbeef00112233_p0_E_0__\n__SBM_P_deadbeef00112233_p1_S__\npartial";
        let parsed = parse_ssh_batch_output(&compiled, truncated);
        match parsed.get("p0") {
            Some(ProbePayload::CmdOutput(out)) => {
                assert_eq!(out.status, 0);
                assert_eq!(out.stdout, b"ok");
                assert!(out.stderr.is_empty());
            }
            other => panic!("unexpected p0: {other:?}"),
        }
        assert!(matches!(
            parsed.get("p1"),
            Some(ProbePayload::Failed(AppError::Unavailable(s))) if s == "truncated"
        ));
    }

    #[test]
    fn probe_def_val_decode_and_results_val_encode() {
        let defs_val = Val::List(vec![Val::Record(vec![
            ("id".into(), Val::String("load".into())),
            ("os".into(), Val::List(vec![Val::Enum("linux".into())])),
            (
                "source".into(),
                Val::Variant(
                    "read-files".into(),
                    Some(Box::new(Val::List(vec![Val::String("/proc/loadavg".into())]))),
                ),
            ),
            ("tier".into(), Val::Enum("fast".into())),
            ("priority".into(), Val::U8(200)),
            ("dedup-key".into(), Val::Option(Some(Box::new(Val::String("linux:loadavg".into()))))),
            ("requires-root".into(), Val::Bool(false)),
            ("timeout-ms".into(), Val::U32(2000)),
        ])]);
        let decoded = decode_probe_defs_val(&defs_val).unwrap();
        assert_eq!(decoded.len(), 1);
        assert_eq!(decoded[0].id, "load");
        assert_eq!(decoded[0].tier, ProbeTier::Fast);
        assert_eq!(decoded[0].priority, 200);

        let results = [
            ProbeResult {
                probe_id: "load".into(),
                payload: ProbePayload::Files(vec![FileBlob {
                    path: "/proc/loadavg".into(),
                    content: Some(b"0.10".to_vec()),
                    error: None,
                }]),
            },
            ProbeResult {
                probe_id: "uptime".into(),
                payload: ProbePayload::CmdOutput(ProbeCmdOutput {
                    status: 0,
                    stdout: b"up".to_vec(),
                    stderr: Vec::new(),
                }),
            },
        ];
        let lowered = lower_probe_results(&results);
        assert_eq!(lowered.len(), 2);
        assert_eq!(lowered[0].probe_id, "load");
        match &lowered[0].payload {
            TypedProbePayload::Files(blobs) => {
                assert_eq!(blobs[0].path, "/proc/loadavg");
                // Borrowed, not copied: the typed call lowers the caller's buffer.
                let ProbePayload::Files(src) = &results[0].payload else { unreachable!() };
                assert!(std::ptr::eq(blobs[0].content.unwrap(), src[0].content.as_deref().unwrap()));
            }
            _ => panic!("expected files"),
        }
        match &lowered[1].payload {
            TypedProbePayload::CmdOutput(out) => {
                assert_eq!((out.status, out.stdout), (0, &b"up"[..]));
            }
            _ => panic!("expected cmd-output"),
        }
    }
}
