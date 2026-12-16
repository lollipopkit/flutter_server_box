//! A desk app's backend: thin Monitor host adapter over the shared
//! [`sbm_app_runtime::runtime::ComponentBackend`].
//!
//! All Wasmtime compilation, caching, WIT marshalling, memory/table/CPU
//! budgeting, and isolation live in `sbm_app_runtime`; this module implements
//! [`AppHost`] against Monitor's local machine services (`exec`, `sudo`,
//! `desk_storage`, `stacks`, `agent`, `reqwest`, `Job`).

use std::path::Path;
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, Instant};

use async_trait::async_trait;
use sbm_app_runtime::background::{BackgroundSpec, Notice, NoticeSeverity, TaskSchedule};
use sbm_app_runtime::probes::{ProbeDef, ProbeResult};
use sbm_app_runtime::runtime::wit::sbm::app::{agent as wit_agent, host as wit_host, http as wit_http};
use sbm_app_runtime::runtime::{
    AppHost, ComponentBackend, ExecOutput, ExportKind, HttpLineStream, HttpLines, InvokeError,
    PureSpecHost,
};
use serde_json::Value;
use tokio::sync::{mpsc, watch};
use zeroize::Zeroizing;

use crate::agent_mode::command::{self, Spec, Stream};
use crate::api::server::AppState;
use crate::stacks::job::Job;
use crate::utils::http::Clients;
use crate::utils::lock::LockExt;

pub use sbm_app_runtime::runtime::{AppError, CALL_WALL, MAX_MEMORY};

/// A job's script's longest run: an install over a slow line.
const JOB_SCRIPT_TIMEOUT: Duration = Duration::from_secs(3 * 3600);
/// What a script's output may hold, each stream.
const MAX_OUTPUT: usize = 8 << 20;
/// A log line from an app.
const MAX_LOG: usize = sbm_app_runtime::runtime::MAX_LOG;
/// A private file's contents, and how many a job may hold.
const MAX_PRIVATE_FILE: usize = 64 << 10;
#[cfg(unix)]
const MAX_PRIVATE_FILES: usize = 8;
/// A JSON text an app keeps under one key (the app's whole storage is
/// bounded by `desk_storage`).
const MAX_KV_VALUE: usize = 256 << 10;
/// What `http.fetch` reads of a body.
const MAX_FETCH: usize = 8 << 20;
/// What `http.download` writes.
const MAX_DOWNLOAD: usize = 64 << 20;
/// One line of `http.fetch-lines`.
const MAX_LINE: usize = 1 << 20;
const FETCH_TIMEOUT: Duration = Duration::from_secs(30);

/// The service an app offers: its functions by kind.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum Kind {
    Call,
    Job,
    Ui,
    Hook,
    Probe,
    Background,
}

impl From<Kind> for ExportKind {
    fn from(k: Kind) -> Self {
        match k {
            Kind::Call => Self::Api,
            Kind::Job => Self::Job,
            Kind::Ui => Self::Ui,
            Kind::Hook => Self::Hook,
            Kind::Probe => Self::Probe,
            Kind::Background => Self::Background,
        }
    }
}

/// Why a call did not answer with the app's own value or error.
#[derive(Debug)]
pub enum Failure {
    /// No such function in the app's `api` or `jobs`.
    Unknown,
    /// The parameters do not fit its types.
    Arguments(String),
    /// Its own `error`.
    App(AppError),
    /// Out of CPU or memory, or a trap.
    Trap(String),
    Deadline,
    Cancelled,
}

impl From<InvokeError> for Failure {
    fn from(err: InvokeError) -> Self {
        match err {
            InvokeError::UnknownMethod => Self::Unknown,
            InvokeError::InvalidArguments(m) => Self::Arguments(m),
            InvokeError::App(e) => Self::App(e),
            InvokeError::Trap(m) => Self::Trap(m),
            InvokeError::CpuLimitExceeded => Self::Trap("cpu budget exceeded".into()),
            InvokeError::DeadlineExceeded => Self::Deadline,
            InvokeError::Cancelled => Self::Cancelled,
        }
    }
}

/// A package's backend, compiled and linked by `sbm_app_runtime`.
pub struct Backend {
    inner: ComponentBackend,
}

struct AbortOnDrop(Option<tokio::task::JoinHandle<()>>);

impl Drop for AbortOnDrop {
    fn drop(&mut self) {
        if let Some(handle) = self.0.take() {
            handle.abort();
        }
    }
}

impl Backend {
    /// From the component's bytes ([sha256] their digest), through [cache].
    pub fn load(bytes: &[u8], sha256: &str, cache: &Path) -> Result<Self, String> {
        let inner = ComponentBackend::load(bytes, sha256, cache)?;
        Ok(Self { inner })
    }

    /// The function names of [kind].
    pub fn names(&self, kind: Kind) -> Vec<&str> {
        self.inner.names(kind.into())
    }

    /// Whether the component exports reactive declarative UI (`ui.spec`).
    pub fn has_reactive_ui(&self) -> bool {
        self.inner.has_reactive_ui()
    }

    /// Whether the component exports declarative native UI (`ui.spec` or `ui.render`).
    pub fn has_native_ui(&self) -> bool {
        self.inner.has_native_ui()
    }

    /// Whether the component exports a compact server card (`ui.card`).
    pub fn has_server_card(&self) -> bool {
        self.inner.has_server_card()
    }

    /// Whether the component exports declarative probes (`probes.spec` & `probes.parse`).
    pub fn has_probes(&self) -> bool {
        self.inner.has_probes()
    }

    /// Queries the component's declared probe list with a zero-capability host.
    pub async fn probe_spec(&self) -> Result<Vec<ProbeDef>, Failure> {
        let host: Arc<dyn AppHost> = Arc::new(PureSpecHost);
        self.inner
            .probe_spec(Vec::new(), host, None)
            .await
            .map_err(Failure::from)
    }

    /// Delivers host-collected probe payloads to `probes.parse()` using a
    /// restricted background host (allows `log`, `status`, `metrics`; denies
    /// `exec`, `exec_root`, `http`, and per-user `kv`).
    pub async fn probe_parse(
        &self,
        app_id: String,
        permissions: Vec<String>,
        state: Arc<AppState>,
        results: &[ProbeResult],
    ) -> Result<(), Failure> {
        let host: Arc<dyn AppHost> = Arc::new(ProbeParseHost { app_id, state });
        self.inner
            .probe_parse(results, permissions, host, None)
            .await
            .map_err(Failure::from)
    }

    /// Whether the component exports `sbm:monitor/background` (`spec`, `run-watch`,
    /// `run-task`).
    pub fn has_background(&self) -> bool {
        self.inner.has_background()
    }

    /// Queries the component's declared background watches and tasks with a
    /// zero-capability host.
    pub async fn background_spec(&self) -> Result<BackgroundSpec, Failure> {
        let host: Arc<dyn AppHost> = Arc::new(PureSpecHost);
        self.inner
            .background_spec(Vec::new(), host, None)
            .await
            .map_err(Failure::from)
    }

    /// Runs a declared periodic watch hook (`background.run-watch`).
    #[allow(clippy::too_many_arguments)]
    pub async fn background_run_watch(
        &self,
        app_id: String,
        permissions: Vec<String>,
        state: Arc<AppState>,
        watch_id: &str,
        wall: Duration,
        expected_epoch: u64,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<(), Failure> {
        let host: Arc<dyn AppHost> = Arc::new(BackgroundHost {
            app_id,
            state,
            expected_epoch,
            deadline: Instant::now() + wall,
        });
        self.inner
            .background_run_watch(watch_id, permissions, host, cancel, wall)
            .await
            .map_err(Failure::from)
    }

    /// Runs a declared scheduled task (`background.run-task`) in unattended mode.
    #[allow(clippy::too_many_arguments)]
    pub async fn background_run_task(
        &self,
        app_id: String,
        permissions: Vec<String>,
        state: Arc<AppState>,
        task_id: &str,
        wall: Duration,
        expected_epoch: u64,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<(), Failure> {
        let host: Arc<dyn AppHost> = Arc::new(BackgroundHost {
            app_id,
            state,
            expected_epoch,
            deadline: Instant::now() + wall,
        });
        self.inner
            .background_run_task(task_id, permissions, host, cancel, wall)
            .await
            .map_err(Failure::from)
    }

    /// Evicts idle resident Wasmtime Stores older than [max_age] (or all idle
    /// Stores when `max_age` is zero).
    pub fn trim_idle(&self, max_age: Duration) -> usize {
        self.inner.trim_idle(max_age)
    }

    /// Runs [name] of [kind] with [args] (an object by parameter name, in
    /// camelCase) as [ctx] allows; its value as JSON. A job runs until it
    /// returns or its job is cancelled; a call runs for [`CALL_WALL`] at most.
    pub async fn invoke(&self, kind: Kind, name: &str, args: &Value, mut ctx: Ctx) -> Result<Value, Failure> {
        if kind == Kind::Hook {
            ctx.script_cap = Some(sbm_app_runtime::runtime::HOOK_WALL);
        }
        let permissions = ctx.grant.permissions.clone();
        let mut _cancel_guard = AbortOnDrop(None);
        let cancel_rx = if kind == Kind::Job
            && let Some(job) = &ctx.job
        {
            let token = job.cancel_token();
            let (tx, rx) = watch::channel(token.is_cancelled());
            let handle = tokio::spawn(async move {
                token.cancelled().await;
                let _ = tx.send(true);
            });
            _cancel_guard = AbortOnDrop(Some(handle));
            Some(rx)
        } else {
            None
        };

        let host: Arc<dyn AppHost> = Arc::new(ctx);
        let wall = match kind {
            Kind::Job => None,
            Kind::Hook => Some(sbm_app_runtime::runtime::HOOK_WALL),
            Kind::Probe => Some(sbm_app_runtime::runtime::PROBE_WALL),
            Kind::Background => Some(sbm_app_runtime::runtime::BACKGROUND_SPEC_WALL),
            Kind::Call | Kind::Ui => Some(CALL_WALL),
        };
        self.inner
            .invoke_with_timeout(kind.into(), name, args, permissions, host, cancel_rx, wall)
            .await
            .map_err(Failure::from)
    }
}

/// Restricted host for background `probes.parse()` invocations: permits `log`,
/// `status`, and `metrics` (`publish`/`query_*`) while refusing command
/// execution, network egress, and per-user storage.
struct ProbeParseHost {
    app_id: String,
    state: Arc<AppState>,
}

#[async_trait]
impl AppHost for ProbeParseHost {
    fn resident_key(&self) -> Option<String> {
        Some("probe:local".to_string())
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(&self.app_id)
    }

    fn metric_target(&self) -> Option<String> {
        Some("local".to_string())
    }

    fn metric_store(&self) -> Option<Arc<sbm_app_runtime::metrics::MetricStore>> {
        Some(self.state.apps.metrics.clone())
    }

    async fn on_metrics_published(
        &self,
        plugin_id: &str,
        expected_plugin_epoch: Option<u64>,
        samples: Vec<sbm_app_runtime::metrics::MetricSample>,
    ) {
        persist_checked(&self.state, plugin_id, expected_plugin_epoch, &samples).await;
    }

    async fn log(&self, level: wit_host::Level, message: String) {
        use wit_host::Level;
        let message: String = message.chars().filter(|c| !c.is_control()).take(MAX_LOG).collect();
        let app = &self.app_id;
        match level {
            Level::Debug => tracing::debug!(app = %app, "probe log: {message}"),
            Level::Info => tracing::info!(app = %app, "probe log: {message}"),
            Level::Warn => tracing::warn!(app = %app, "probe log: {message}"),
            Level::Error => tracing::error!(app = %app, "probe log: {message}"),
        }
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("probeParseNoExec".into()))
    }

    async fn exec_root(&self, _script: String) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("probeParseNoExec".into()))
    }

    async fn status(&self) -> Result<String, AppError> {
        let metrics = self.state.current_metrics.read().await;
        let m = metrics.as_ref().ok_or_else(|| AppError::Unavailable("noSample".into()))?;
        serde_json::to_string(m).map_err(|e| AppError::Internal(e.to_string()))
    }

    fn store_read_timeout(&self) -> Duration {
        self.state.apps.stores.config().read_timeout
    }

    fn store_write_timeout(&self) -> Duration {
        self.state.apps.stores.config().write_timeout
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        self.state.apps.stores.get(&self.app_id, &bucket, &key).await
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        self.state
            .apps
            .stores
            .set(&self.app_id, &bucket, &key, &value, ttl_secs)
            .await
    }

    async fn store_delete(&self, bucket: String, key: String) -> Result<(), AppError> {
        self.state.apps.stores.delete(&self.app_id, &bucket, &key).await
    }

    async fn store_clear_bucket(&self, bucket: String) -> Result<u64, AppError> {
        self.state.apps.stores.clear_bucket(&self.app_id, &bucket).await
    }

    async fn store_list(
        &self,
        bucket: String,
        prefix: Option<String>,
        limit: u32,
    ) -> Result<Vec<sbm_app_runtime::runtime::StoreEntry>, AppError> {
        self.state
            .apps
            .stores
            .list(&self.app_id, &bucket, prefix.as_deref(), limit)
            .await
    }

    async fn store_append_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        points: Vec<sbm_app_runtime::metrics::SeriesPoint>,
    ) -> Result<(), AppError> {
        self.state
            .apps
            .stores
            .append_series(&self.app_id, &series, &labels, &points)
            .await
    }

    async fn store_query_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        from_ms: u64,
        to_ms: u64,
        max_points: u32,
    ) -> Result<Vec<sbm_app_runtime::metrics::SeriesPoint>, AppError> {
        self.state
            .apps
            .stores
            .query_series(
                &self.app_id,
                &series,
                &labels,
                from_ms,
                to_ms,
                max_points as usize,
            )
            .await
    }

    async fn store_delete_series(&self, series: String) -> Result<u64, AppError> {
        self.state.apps.stores.delete_series(&self.app_id, &series).await
    }

    async fn store_usage(&self) -> Result<sbm_app_runtime::runtime::StoreUsage, AppError> {
        self.state.apps.stores.usage(&self.app_id).await
    }
}

/// Dispatches a validated plugin notification to Monitor's Desk feed and,
/// when `notice.push` is true, to all configured external push channels.
pub async fn dispatch_plugin_notice(
    state: &Arc<AppState>,
    app_id: &str,
    notice: Notice,
) -> Result<(), AppError> {
    if !state.apps.notice_limiter.locked().allow(app_id, Instant::now()) {
        return Err(AppError::Unavailable("rateLimited".into()));
    }
    let level = match notice.level {
        NoticeSeverity::Info => crate::api::desk::Level::Info,
        NoticeSeverity::Warning => crate::api::desk::Level::Warning,
        NoticeSeverity::Critical => crate::api::desk::Level::Critical,
    };
    let parsed_params = notice
        .params_json
        .as_deref()
        .and_then(|s| serde_json::from_str::<Value>(s).ok());
    let kind_ref = match (notice.kind.as_deref(), parsed_params.as_ref()) {
        (Some(k), Some(p)) => Some((k, p)),
        (Some(k), None) => Some((k, &Value::Null)),
        _ => None,
    };
    state
        .desk
        .notify(
            &state.db,
            level,
            crate::api::desk::Source::App(app_id.to_string()),
            &notice.subject,
            &notice.body,
            kind_ref,
        )
        .await
        .map_err(|e| AppError::Internal(e.to_string()))?;

    if notice.push {
        let message = if notice.body.is_empty() {
            notice.subject.clone()
        } else {
            format!("{}: {}", notice.subject, notice.body)
        };
        let thread = format!("app:{app_id}:{}", notice.key);
        crate::monitoring::push::push_all(
            state,
            crate::monitoring::push::Alert {
                message: &message,
                level,
                thread: &thread,
            },
        )
        .await;
    }
    Ok(())
}

/// Ensures the spawned child's entire Unix process group is terminated with
/// `SIGKILL` whenever the future is dropped early (outer deadline, app
/// cancellation, or inner timeout) even if the direct leader already exited.
#[cfg(unix)]
struct ProcessGroupGuard {
    pgid: Option<libc::pid_t>,
    armed: bool,
}

#[cfg(unix)]
impl Drop for ProcessGroupGuard {
    fn drop(&mut self) {
        if self.armed
            && let Some(pgid) = self.pgid
            && pgid > 0
        {
            unsafe {
                libc::killpg(pgid, libc::SIGKILL);
            }
        }
    }
}

/// Runs [script] as root without an interactive password prompt: directly as
/// `/bin/sh` when Monitor already runs as root, or through `sudo -n` when a
/// NOPASSWD sudoers rule exists. Returns `PermissionDenied("sudoNeedsPassword")`
/// if `sudo -n` requires a password.
async fn exec_root_unattended(script: &str, timeout: Duration) -> Result<ExecOutput, AppError> {
    #[cfg(not(unix))]
    {
        let _ = (script, timeout);
        return Err(AppError::Unavailable("notUnix".into()));
    }
    #[cfg(unix)]
    {
        use std::process::Stdio;
        use tokio::io::AsyncReadExt;
        use tokio::process::Command;

        if timeout.is_zero() {
            return Err(AppError::DeadlineExceeded);
        }

        let file = crate::api::machine::PrivateScript::write(script)
            .map_err(|e| AppError::Internal(e.to_string()))?;
        let path = file.path().to_string_lossy().into_owned();
        let is_root = unsafe { libc::geteuid() == 0 };

        let mut cmd = if is_root {
            let mut c = Command::new("/bin/sh");
            c.arg(&path);
            c
        } else {
            let mut c = Command::new("sudo");
            c.args(["-n", "--", "/bin/sh", &path])
                .env("LC_ALL", "")
                .env("LC_MESSAGES", "C")
                .env("LANGUAGE", "");
            c
        };
        cmd.stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .env("DEBIAN_FRONTEND", "noninteractive")
            .env("TERM", "dumb")
            .process_group(0)
            .kill_on_drop(true);

        let mut child = cmd.spawn().map_err(|e| AppError::Internal(e.to_string()))?;
        let mut pg_guard = ProcessGroupGuard {
            pgid: child.id().map(|p| p as libc::pid_t),
            armed: true,
        };
        let mut stdout_pipe = child.stdout.take();
        let mut stderr_pipe = child.stderr.take();

        // Retain at most MAX_OUTPUT bytes while draining any excess output to
        // EOF so closing the pipe never causes SIGPIPE/EPIPE in the child.
        async fn drain_capped<R: tokio::io::AsyncRead + Unpin>(pipe: Option<R>, cap: usize) -> Vec<u8> {
            let mut out = Vec::new();
            let Some(mut reader) = pipe else {
                return out;
            };
            let mut chunk = [0u8; 8192];
            loop {
                match reader.read(&mut chunk).await {
                    Ok(0) | Err(_) => break,
                    Ok(n) => {
                        let room = cap.saturating_sub(out.len());
                        if room > 0 {
                            out.extend_from_slice(&chunk[..n.min(room)]);
                        }
                    }
                }
            }
            out
        }

        let work = async {
            let (out, err, status) = tokio::join!(
                drain_capped(stdout_pipe.take(), MAX_OUTPUT),
                drain_capped(stderr_pipe.take(), MAX_OUTPUT),
                child.wait()
            );
            (out, err, status)
        };

        let (stdout, stderr, status) = match tokio::time::timeout(timeout, work).await {
            Ok(res) => {
                pg_guard.armed = false;
                res
            }
            Err(_) => {
                drop(pg_guard);
                let _ = child.kill().await;
                return Err(AppError::DeadlineExceeded);
            }
        };

        let status = status.map_err(|e| AppError::Internal(e.to_string()))?;
        let code = status.code().unwrap_or(-1);
        if !is_root && code != 0 {
            let stderr_text = String::from_utf8_lossy(&stderr);
            if sbm_parser::script::sudo_password_rejected(&stderr_text) {
                return Err(AppError::PermissionDenied("sudoNeedsPassword".into()));
            }
        }
        Ok(ExecOutput { status: code, stdout, stderr })
    }
}

/// Host backing background `run-watch` and `run-task` invocations:
/// allows `log`, `status`, `metrics`, `store`, bounded `exec`, unattended
/// `exec_root` (`root`/`sudo -n`), `notify`, and read-only `schedule.list-tasks`.
struct BackgroundHost {
    app_id: String,
    state: Arc<AppState>,
    expected_epoch: u64,
    deadline: Instant,
}

impl BackgroundHost {
    fn check_alive(&self) -> Result<(), AppError> {
        if self.state.apps.probe_app_epoch(&self.app_id) != self.expected_epoch {
            return Err(AppError::Cancelled);
        }
        Ok(())
    }

    fn remaining_timeout(&self) -> Result<Duration, AppError> {
        let left = self.deadline.saturating_duration_since(Instant::now());
        if left.is_zero() {
            return Err(AppError::DeadlineExceeded);
        }
        Ok(left)
    }
}

#[async_trait]
impl AppHost for BackgroundHost {
    fn resident_key(&self) -> Option<String> {
        None
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(&self.app_id)
    }

    fn metric_target(&self) -> Option<String> {
        Some("local".to_string())
    }

    fn metric_store(&self) -> Option<Arc<sbm_app_runtime::metrics::MetricStore>> {
        Some(self.state.apps.metrics.clone())
    }

    async fn on_metrics_published(
        &self,
        plugin_id: &str,
        expected_plugin_epoch: Option<u64>,
        samples: Vec<sbm_app_runtime::metrics::MetricSample>,
    ) {
        if self.check_alive().is_err() {
            return;
        }
        persist_checked(&self.state, plugin_id, expected_plugin_epoch, &samples).await;
    }

    async fn log(&self, level: wit_host::Level, message: String) {
        use wit_host::Level;
        let message: String = message.chars().filter(|c| !c.is_control()).take(MAX_LOG).collect();
        let app = &self.app_id;
        match level {
            Level::Debug => tracing::debug!(app = %app, "bg log: {message}"),
            Level::Info => tracing::info!(app = %app, "bg log: {message}"),
            Level::Warn => tracing::warn!(app = %app, "bg log: {message}"),
            Level::Error => tracing::error!(app = %app, "bg log: {message}"),
        }
    }

    async fn exec(&self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        self.check_alive()?;
        let left = self.remaining_timeout()?;
        let stdin = stdin
            .map(String::from_utf8)
            .transpose()
            .map_err(|_| AppError::InvalidArgument("stdin: UTF-8 text".into()))?;
        let mut limits = crate::api::machine::at_least(&self.state.remote_access.exec, MAX_OUTPUT);
        limits.timeout = limits.timeout.min(left);
        let out = crate::api::exec::run(&script, stdin.as_deref(), None, &limits)
            .await
            .map_err(|e| AppError::Internal(e.to_string()))?;
        if out.timed_out {
            return Err(AppError::DeadlineExceeded);
        }
        Ok(ExecOutput {
            status: out.exit_code.unwrap_or(-1),
            stdout: out.stdout.into_bytes(),
            stderr: out.stderr.into_bytes(),
        })
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        self.check_alive()?;
        // Bounded by the task/watch wall budget (up to MAX_TASK_TIMEOUT_SECS)
        // rather than the 60s interactive `/exec` default so scheduled
        // maintenance (scrub/SMART) can complete within its declared timeout.
        let left = self.remaining_timeout()?;
        exec_root_unattended(&script, left).await
    }

    async fn status(&self) -> Result<String, AppError> {
        self.check_alive()?;
        let metrics = self.state.current_metrics.read().await;
        let m = metrics.as_ref().ok_or_else(|| AppError::Unavailable("noSample".into()))?;
        serde_json::to_string(m).map_err(|e| AppError::Internal(e.to_string()))
    }

    fn store_read_timeout(&self) -> Duration {
        self.state.apps.stores.config().read_timeout
    }

    fn store_write_timeout(&self) -> Duration {
        self.state.apps.stores.config().write_timeout
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        self.check_alive()?;
        self.state.apps.stores.get(&self.app_id, &bucket, &key).await
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        self.check_alive()?;
        self.state
            .apps
            .stores
            .set(&self.app_id, &bucket, &key, &value, ttl_secs)
            .await
    }

    async fn store_delete(&self, bucket: String, key: String) -> Result<(), AppError> {
        self.check_alive()?;
        self.state.apps.stores.delete(&self.app_id, &bucket, &key).await
    }

    async fn store_clear_bucket(&self, bucket: String) -> Result<u64, AppError> {
        self.check_alive()?;
        self.state.apps.stores.clear_bucket(&self.app_id, &bucket).await
    }

    async fn store_list(
        &self,
        bucket: String,
        prefix: Option<String>,
        limit: u32,
    ) -> Result<Vec<sbm_app_runtime::runtime::StoreEntry>, AppError> {
        self.check_alive()?;
        self.state
            .apps
            .stores
            .list(&self.app_id, &bucket, prefix.as_deref(), limit)
            .await
    }

    async fn store_append_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        points: Vec<sbm_app_runtime::metrics::SeriesPoint>,
    ) -> Result<(), AppError> {
        self.check_alive()?;
        self.state
            .apps
            .stores
            .append_series(&self.app_id, &series, &labels, &points)
            .await
    }

    async fn store_query_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        from_ms: u64,
        to_ms: u64,
        max_points: u32,
    ) -> Result<Vec<sbm_app_runtime::metrics::SeriesPoint>, AppError> {
        self.check_alive()?;
        self.state
            .apps
            .stores
            .query_series(&self.app_id, &series, &labels, from_ms, to_ms, max_points as usize)
            .await
    }

    async fn store_delete_series(&self, series: String) -> Result<u64, AppError> {
        self.check_alive()?;
        self.state.apps.stores.delete_series(&self.app_id, &series).await
    }

    async fn store_usage(&self) -> Result<sbm_app_runtime::runtime::StoreUsage, AppError> {
        self.check_alive()?;
        self.state.apps.stores.usage(&self.app_id).await
    }

    async fn notify(&self, notice: Notice) -> Result<(), AppError> {
        self.check_alive()?;
        dispatch_plugin_notice(&self.state, &self.app_id, notice).await
    }

    async fn schedule_list(&self) -> Result<Vec<TaskSchedule>, AppError> {
        self.check_alive()?;
        crate::apps::background::list_schedules(&self.state.db, &self.app_id).await
    }
}

/// Persists accepted numeric plugin samples into the plugin's own isolated
/// SQLite store while guarding against uninstall/permission-revocation races
/// via the invocation's captured `expected_plugin_epoch`.
async fn persist_checked(
    state: &Arc<AppState>,
    plugin_id: &str,
    expected_plugin_epoch: Option<u64>,
    samples: &[sbm_app_runtime::metrics::MetricSample],
) {
    let epoch_before = expected_plugin_epoch.unwrap_or_else(|| state.apps.metrics.plugin_epoch(plugin_id));
    if state.apps.metrics.plugin_epoch(plugin_id) != epoch_before {
        return;
    }
    if let Err(e) = state.apps.stores.append_metric_samples(plugin_id, samples).await {
        tracing::warn!(app = %plugin_id, "persist plugin series failed: {e:?}");
        return;
    }
    // If the plugin was removed or lost `metrics` permission while the SQLite
    // transaction ran, purge any orphaned store dir or metric rows.
    if state.apps.metrics.plugin_epoch(plugin_id) != epoch_before {
        let (installed, has_metrics) = crate::api::apps::app_metrics_state(&state.db, plugin_id).await;
        if !installed {
            state.apps.remove_plugin_store(plugin_id).await;
        } else if !has_metrics {
            let _ = state.apps.stores.delete_metric_series(plugin_id).await;
        }
    }
}

/// [e]'s code and message, as the frame gets them.
pub fn error_code(e: &AppError) -> (&'static str, String) {
    InvokeError::app_error_code(e)
}

/// Who a call is for and what it may reach.
pub struct Grant {
    pub state: Arc<AppState>,
    pub app: String,
    /// The calling account (`users.id`): whose app storage.
    pub user: i64,
    /// What the admin approved for the app.
    pub permissions: Vec<String>,
    /// Whether the machine may be acted on over the link the call came by
    /// (`Caller::check`), and why not.
    pub reach: Result<(), String>,
}

impl Grant {
    /// What the agent knows of the machine's own state (its web apps, their
    /// folders, what it protects): for an app granted to act on the machine
    /// (`process` or `root`); another gets nothing of it.
    fn knows_machine(&self) -> bool {
        self.may("process").is_ok() || self.may("root").is_ok()
    }

    fn may(&self, permission: &str) -> Result<(), AppError> {
        if !self.permissions.iter().any(|p| p == permission) {
            return Err(AppError::PermissionDenied(permission.into()));
        }
        self.reach.clone().map_err(AppError::PermissionDenied)
    }
}

pub struct Ctx {
    grant: Grant,
    password: Option<Zeroizing<String>>,
    job: Option<Arc<Job>>,
    /// Optional override capping script execution wall time (e.g. for hooks).
    script_cap: Option<Duration>,
    /// The job's private files, removed automatically when `Ctx` drops.
    #[cfg(unix)]
    private: Mutex<Vec<crate::api::machine::PrivateScript>>,
}

impl Ctx {
    /// For a call ([job] none) or a job; [password] is sudo's, when the
    /// caller gave one.
    pub fn new(grant: Grant, password: Option<Zeroizing<String>>, job: Option<Arc<Job>>) -> Self {
        Self {
            grant,
            password,
            job,
            script_cap: None,
            #[cfg(unix)]
            private: Mutex::new(Vec::new()),
        }
    }

    /// The same, for [job]: its lines, its cancel.
    pub fn with_job(mut self, job: Arc<Job>) -> Self {
        self.job = Some(job);
        self
    }

    /// Whether this invocation has both approved `status` permission and an
    /// allowed transport link to read host-wide `core.*` / cross-plugin metrics.
    pub fn has_status_access(&self) -> bool {
        self.grant.permissions.iter().any(|p| p == "status") && self.grant.reach.is_ok()
    }

    fn script_timeout(&self) -> Duration {
        if let Some(cap) = self.script_cap {
            return cap;
        }
        if self.job.is_some() { JOB_SCRIPT_TIMEOUT } else { CALL_WALL }
    }

    fn cancel(&self) -> fl_pi_llm::host::Cancel {
        self.job.as_ref().map(|j| j.cancel_token()).unwrap_or_default()
    }
}

/// Runs [script] as the account, or as root with [password] (`sudo -S`, an
/// empty one for root and `NOPASSWD`); each line to [on_line].
async fn streamed(
    password: Option<Zeroizing<String>>,
    script: &str,
    timeout: Duration,
    cancel: fl_pi_llm::host::Cancel,
    mut on_line: impl FnMut(Stream, String) + Send,
) -> Result<i32, AppError> {
    let (tx, mut rx) = mpsc::unbounded_channel::<(Stream, String)>();
    let run = command::run(Spec { command: script, sudo_password: password.as_deref().map(String::as_str), timeout }, tx, &cancel);
    let drain = async {
        while let Some((stream, line)) = rx.recv().await {
            on_line(stream, line);
        }
    };
    let (finished, ()) = tokio::join!(run, drain);
    let f = finished.map_err(|e| AppError::Internal(e.to_string()))?;
    if f.cancelled {
        return Err(AppError::Cancelled);
    }
    if f.timed_out {
        return Err(AppError::DeadlineExceeded);
    }
    Ok(f.exit_code.unwrap_or(-1))
}

/// A response's body as `http.lines` reads it.
struct ReqwestLines {
    response: reqwest::Response,
    buf: Vec<u8>,
    done: bool,
}

#[async_trait]
impl HttpLineStream for ReqwestLines {
    async fn next_line(&mut self) -> Result<Option<String>, AppError> {
        loop {
            if let Some(end) = self.buf.iter().position(|b| *b == b'\n') {
                if end > MAX_LINE {
                    self.buf.clear();
                    self.done = true;
                    return Err(AppError::Unavailable("lineTooLong".into()));
                }
                let line: Vec<u8> = self.buf.drain(..=end).collect();
                let line = String::from_utf8_lossy(&line[..line.len() - 1]);
                return Ok(Some(line.trim_end_matches('\r').to_string()));
            }
            if self.done {
                if self.buf.is_empty() {
                    return Ok(None);
                }
                if self.buf.len() > MAX_LINE {
                    self.buf.clear();
                    return Err(AppError::Unavailable("lineTooLong".into()));
                }
                return Ok(Some(String::from_utf8_lossy(&std::mem::take(&mut self.buf)).into_owned()));
            }
            match self.response.chunk().await.map_err(|e| AppError::Unavailable(e.without_url().to_string()))? {
                Some(chunk) => {
                    let first_nl = chunk.iter().position(|b| *b == b'\n');
                    let line_len = self.buf.len().saturating_add(first_nl.unwrap_or(chunk.len()));
                    if line_len > MAX_LINE {
                        self.buf.clear();
                        self.done = true;
                        return Err(AppError::Unavailable("lineTooLong".into()));
                    }
                    self.buf.extend_from_slice(&chunk);
                }
                None => self.done = true,
            }
        }
    }
}

/// The clients a backend's requests go out on (`utils::http`: loopback
/// directly). No redirect is followed for it: [`download`] follows them by
/// hand, each hop on the client its own address picks.
fn http_clients() -> Result<&'static Clients, AppError> {
    static CLIENTS: OnceLock<Clients> = OnceLock::new();
    if let Some(c) = CLIENTS.get() {
        return Ok(c);
    }
    let c = Clients::build(|| {
        reqwest::Client::builder()
            .redirect(reqwest::redirect::Policy::none())
            .connect_timeout(Duration::from_secs(10))
            .user_agent(concat!("ServerBox-Monitor/", env!("CARGO_PKG_VERSION")))
    })
    .map_err(|e| AppError::Internal(e.to_string()))?;
    Ok(CLIENTS.get_or_init(|| c))
}

/// A GET of [url], following up to five redirects, within [limit].
async fn download(mut url: reqwest::Url, limit: Duration) -> Result<reqwest::Response, AppError> {
    let deadline = Instant::now() + limit;
    for _ in 0..=5 {
        let left = deadline.saturating_duration_since(Instant::now());
        let response = http_clients()?.for_url(&url).get(url.clone()).timeout(left).send().await.map_err(send_error)?;
        let next = response.headers().get(reqwest::header::LOCATION).and_then(|l| l.to_str().ok());
        match next {
            Some(location) if response.status().is_redirection() => {
                url = url.join(location).ok().and_then(|u| http_url(u.as_str()).ok()).ok_or_else(|| AppError::Unavailable("redirect".into()))?;
            }
            _ => return Ok(response),
        }
    }
    Err(AppError::Unavailable("redirects".into()))
}

fn send_error(e: reqwest::Error) -> AppError {
    if e.is_timeout() { AppError::DeadlineExceeded } else { AppError::Unavailable(e.without_url().to_string()) }
}

fn http_url(url: &str) -> Result<reqwest::Url, AppError> {
    let u = reqwest::Url::parse(url).map_err(|_| AppError::InvalidArgument("url".into()))?;
    if !matches!(u.scheme(), "http" | "https") || u.host().is_none() {
        return Err(AppError::InvalidArgument("url".into()));
    }
    Ok(u)
}

/// [r] sent, unless it is not one a backend may send.
async fn send(r: wit_http::Request, default_timeout: Option<Duration>) -> Result<reqwest::Response, AppError> {
    let url = http_url(&r.url)?;
    let method = reqwest::Method::from_bytes(r.method.to_ascii_uppercase().as_bytes()).map_err(|_| AppError::InvalidArgument("method".into()))?;
    let mut req = http_clients()?.for_url(&url).request(method, url);
    for (k, v) in &r.headers {
        let name = reqwest::header::HeaderName::from_bytes(k.as_bytes()).map_err(|_| AppError::InvalidArgument("header".into()))?;
        let value = reqwest::header::HeaderValue::from_str(v).map_err(|_| AppError::InvalidArgument("header".into()))?;
        req = req.header(name, value);
    }
    if let Some(body) = r.body {
        req = req.body(body);
    }
    match (r.timeout_secs, default_timeout) {
        (0, Some(t)) => req = req.timeout(t),
        (0, None) => {}
        (n, _) => req = req.timeout(Duration::from_secs(n.into())),
    }
    req.send().await.map_err(send_error)
}

/// [response]'s body, at most [max] bytes.
async fn body(mut response: reqwest::Response, max: usize) -> Result<Vec<u8>, AppError> {
    let mut out = Vec::new();
    while let Some(chunk) = response.chunk().await.map_err(|e| AppError::Unavailable(e.without_url().to_string()))? {
        if out.len() + chunk.len() > max {
            return Err(AppError::Unavailable("tooLarge".into()));
        }
        out.extend_from_slice(&chunk);
    }
    Ok(out)
}

#[async_trait]
impl AppHost for Ctx {
    fn resident_key(&self) -> Option<String> {
        if self.job.is_some() || self.password.is_some() || self.grant.reach.is_err() {
            None
        } else {
            Some(format!("{}\0{}", self.grant.app, self.grant.user))
        }
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(&self.grant.app)
    }

    fn metric_target(&self) -> Option<String> {
        Some("local".to_string())
    }

    fn metric_store(&self) -> Option<Arc<sbm_app_runtime::metrics::MetricStore>> {
        Some(self.grant.state.apps.metrics.clone())
    }

    async fn on_metrics_published(
        &self,
        plugin_id: &str,
        expected_plugin_epoch: Option<u64>,
        samples: Vec<sbm_app_runtime::metrics::MetricSample>,
    ) {
        persist_checked(&self.grant.state, plugin_id, expected_plugin_epoch, &samples).await;
    }

    fn check_permission(&self, _perm: &str) -> Result<(), AppError> {
        self.grant.reach.clone().map_err(AppError::PermissionDenied)
    }

    async fn log(&self, level: wit_host::Level, message: String) {
        use wit_host::Level;
        // One line of the agent's log, never one that passes for another.
        let message: String = message.chars().filter(|c| !c.is_control()).take(MAX_LOG).collect();
        let app = &self.grant.app;
        match level {
            Level::Debug => tracing::debug!(app = %app, "app log: {message}"),
            Level::Info => tracing::info!(app = %app, "app log: {message}"),
            Level::Warn => tracing::warn!(app = %app, "app log: {message}"),
            Level::Error => tracing::error!(app = %app, "app log: {message}"),
        }
    }

    async fn exec(&self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        let stdin = stdin.map(String::from_utf8).transpose().map_err(|_| AppError::InvalidArgument("stdin: UTF-8 text".into()))?;
        let state = self.grant.state.clone();
        // A listing (packages, kernels) is longer than `/exec`'s own cap.
        let limits = crate::api::machine::at_least(&state.remote_access.exec, MAX_OUTPUT);
        let out = crate::api::exec::run(&script, stdin.as_deref(), None, &limits)
            .await
            .map_err(|e| AppError::Internal(e.to_string()))?;
        if out.timed_out {
            return Err(AppError::DeadlineExceeded);
        }
        Ok(ExecOutput { status: out.exit_code.unwrap_or(-1), stdout: out.stdout.into_bytes(), stderr: out.stderr.into_bytes() })
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        let password = self.password.clone().ok_or_else(|| AppError::PermissionDenied("sudo".into()))?;
        #[cfg(unix)]
        let (_private, invocation) = {
            // Write script to a 0600 private file (auto-removed on drop) so secrets
            // (e.g. chpasswd heredocs) never appear in /proc/<pid>/cmdline or sudo logs.
            let file = crate::api::machine::PrivateScript::write(&script)
                .map_err(|e| AppError::Internal(e.to_string()))?;
            let path = file.path().to_string_lossy();
            let cmd = format!("sh {}", sbm_parser::script::shell_quote_unix(&path));
            (file, cmd)
        };
        #[cfg(not(unix))]
        let invocation = script;
        let (mut stdout, mut stderr) = (Vec::new(), Vec::new());
        let status = streamed(Some(password), &invocation, self.script_timeout(), self.cancel(), |stream, line| {
            let buf = if stream == Stream::Out { &mut stdout } else { &mut stderr };
            if buf.len() + line.len() < MAX_OUTPUT {
                buf.extend_from_slice(line.as_bytes());
                buf.push(b'\n');
            }
        })
        .await?;
        Ok(ExecOutput { status, stdout, stderr })
    }

    async fn kv_get(&self, key: String) -> Option<String> {
        if !crate::api::desk_storage::key_ok(&key) {
            return None;
        }
        let items = crate::api::desk_storage::items(&self.grant.state.db, self.grant.user, &self.grant.app).await.ok()?;
        items.get(&key).map(Value::to_string)
    }

    async fn kv_set(&self, key: String, value: String) -> Result<(), AppError> {
        if !crate::api::desk_storage::key_ok(&key) {
            return Err(AppError::InvalidArgument("key".into()));
        }
        if value.len() > MAX_KV_VALUE || serde_json::from_str::<Value>(&value).is_err() {
            return Err(AppError::InvalidArgument("value: a JSON text".into()));
        }
        match crate::api::desk_storage::store(&self.grant.state.db, self.grant.user, &self.grant.app, &key, &value).await {
            Ok(true) => Ok(()),
            Ok(false) => Err(AppError::Unavailable("storageFull".into())),
            Err(e) => {
                tracing::error!("app kv: {e}");
                Err(AppError::Internal("storage".into()))
            }
        }
    }

    async fn kv_remove(&self, key: String) {
        if crate::api::desk_storage::key_ok(&key) {
            let _ = crate::api::desk_storage::remove_key(&self.grant.state.db, self.grant.user, &self.grant.app, &key).await;
        }
    }

    fn store_read_timeout(&self) -> Duration {
        self.grant.state.apps.stores.config().read_timeout
    }

    fn store_write_timeout(&self) -> Duration {
        self.grant.state.apps.stores.config().write_timeout
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        self.grant
            .state
            .apps
            .stores
            .get(&self.grant.app, &bucket, &key)
            .await
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        self.grant
            .state
            .apps
            .stores
            .set(&self.grant.app, &bucket, &key, &value, ttl_secs)
            .await
    }

    async fn store_delete(&self, bucket: String, key: String) -> Result<(), AppError> {
        self.grant
            .state
            .apps
            .stores
            .delete(&self.grant.app, &bucket, &key)
            .await
    }

    async fn store_clear_bucket(&self, bucket: String) -> Result<u64, AppError> {
        self.grant
            .state
            .apps
            .stores
            .clear_bucket(&self.grant.app, &bucket)
            .await
    }

    async fn store_list(
        &self,
        bucket: String,
        prefix: Option<String>,
        limit: u32,
    ) -> Result<Vec<sbm_app_runtime::runtime::StoreEntry>, AppError> {
        self.grant
            .state
            .apps
            .stores
            .list(&self.grant.app, &bucket, prefix.as_deref(), limit)
            .await
    }

    async fn store_append_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        points: Vec<sbm_app_runtime::metrics::SeriesPoint>,
    ) -> Result<(), AppError> {
        self.grant
            .state
            .apps
            .stores
            .append_series(&self.grant.app, &series, &labels, &points)
            .await
    }

    async fn store_query_series(
        &self,
        series: String,
        labels: Vec<(String, String)>,
        from_ms: u64,
        to_ms: u64,
        max_points: u32,
    ) -> Result<Vec<sbm_app_runtime::metrics::SeriesPoint>, AppError> {
        self.grant
            .state
            .apps
            .stores
            .query_series(
                &self.grant.app,
                &series,
                &labels,
                from_ms,
                to_ms,
                max_points as usize,
            )
            .await
    }

    async fn store_delete_series(&self, series: String) -> Result<u64, AppError> {
        self.grant
            .state
            .apps
            .stores
            .delete_series(&self.grant.app, &series)
            .await
    }

    async fn store_usage(&self) -> Result<sbm_app_runtime::runtime::StoreUsage, AppError> {
        self.grant.state.apps.stores.usage(&self.grant.app).await
    }

    async fn home(&self) -> Option<String> {
        std::env::var("HOME").ok()
    }

    async fn status(&self) -> Result<String, AppError> {
        let metrics = self.grant.state.current_metrics.read().await;
        let m = metrics.as_ref().ok_or_else(|| AppError::Unavailable("noSample".into()))?;
        serde_json::to_string(m).map_err(|e| AppError::Internal(e.to_string()))
    }

    async fn data_dir(&self) -> Result<String, AppError> {
        let (apps, app) = (self.grant.state.apps.clone(), self.grant.app.clone());
        let dir = tokio::task::spawn_blocking(move || apps.data_dir(&app)).await.map_err(|e| AppError::Internal(e.to_string()))?;
        dir.map(|d| d.to_string_lossy().into_owned()).map_err(|e| AppError::Internal(e.to_string()))
    }

    async fn http_fetch(&self, request: wit_http::Request) -> Result<wit_http::Response, AppError> {
        let response = send(request, Some(FETCH_TIMEOUT)).await?;
        let status = response.status().as_u16();
        Ok(wit_http::Response { status, body: body(response, MAX_FETCH).await? })
    }

    async fn http_fetch_lines(&self, request: wit_http::Request) -> Result<(u16, HttpLines), AppError> {
        let response = send(request, None).await?;
        let status = response.status().as_u16();
        Ok((status, HttpLines::new(ReqwestLines { response, buf: Vec::new(), done: false })))
    }

    async fn http_download(&self, url: String, sha256: String, name: String) -> Result<String, AppError> {
        use sha2::{Digest, Sha256};
        let plain = |s: &str| !s.is_empty() && s.len() <= 128 && s.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-')) && !s.starts_with('.');
        if !plain(&name) {
            return Err(AppError::InvalidArgument("name".into()));
        }
        if sha256.len() != 64 || !sha256.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)) {
            return Err(AppError::InvalidArgument("sha256".into()));
        }
        let response = download(http_url(&url)?, Duration::from_secs(600)).await?;
        if !response.status().is_success() {
            return Err(AppError::Unavailable(format!("HTTP {}", response.status().as_u16())));
        }
        let bytes = body(response, MAX_DOWNLOAD).await?;
        let digest = hex::encode(Sha256::digest(&bytes));
        if digest != sha256 {
            return Err(AppError::FailedPrecondition(format!("sha256 {digest}")));
        }
        let (apps, app) = (self.grant.state.apps.clone(), self.grant.app.clone());
        let path = tokio::task::spawn_blocking(move || -> std::io::Result<std::path::PathBuf> {
            use std::sync::atomic::{AtomicU64, Ordering};
            static DOWNLOAD_SEQ: AtomicU64 = AtomicU64::new(1);
            let dir = apps.data_dir(&app)?;
            let seq = DOWNLOAD_SEQ.fetch_add(1, Ordering::Relaxed);
            let part = dir.join(format!(".{name}.part.{}.{seq}", std::process::id()));
            let path = dir.join(&name);
            if let Err(e) = std::fs::write(&part, &bytes) {
                let _ = std::fs::remove_file(&part);
                return Err(e);
            }
            if let Err(e) = std::fs::rename(&part, &path) {
                let _ = std::fs::remove_file(&part);
                return Err(e);
            }
            Ok(path)
        })
        .await
        .map_err(|e| AppError::Internal(e.to_string()))?
        .map_err(|e| AppError::Internal(e.to_string()))?;
        Ok(path.to_string_lossy().into_owned())
    }

    async fn agent_holds_state(&self, path: String) -> bool {
        if !self.grant.knows_machine() {
            return true;
        }
        let canonical = std::fs::canonicalize(&path).unwrap_or_else(|_| Path::new(&path).to_path_buf());
        self.grant.state.remote_access.fs.roots.check_mutable(&canonical).is_err()
    }

    async fn agent_web_apps(&self) -> Vec<wit_agent::WebApp> {
        if !self.grant.knows_machine() {
            return Vec::new();
        }
        let state = self.grant.state.clone();
        let rows = crate::stacks::store::all(&state.db).await.unwrap_or_default();
        rows.into_iter()
            .filter(|r| r.state == "installed")
            .filter_map(|r| {
                let package = state.stacks.package(&r.id)?;
                let port = package.manifest.web_port(&r.settings)?;
                Some(wit_agent::WebApp { id: r.id, title: package.manifest.title.clone().into_iter().collect(), port })
            })
            .collect()
    }

    async fn agent_shared_dir(&self) -> String {
        if !self.grant.knows_machine() {
            return String::new();
        }
        self.grant.state.stacks.shared().to_string_lossy().into_owned()
    }

    async fn agent_stacks(&self) -> Vec<wit_agent::StackState> {
        if !self.grant.knows_machine() {
            return Vec::new();
        }
        let state = self.grant.state.clone();
        let rows = crate::stacks::store::all(&state.db).await.unwrap_or_default();
        rows.into_iter()
            .map(|r| {
                let llm_port = state
                    .stacks
                    .package(&r.id)
                    .and_then(|p| p.manifest.llm.as_ref().and_then(|llm| r.settings.get(&llm.port)).and_then(Value::as_u64))
                    .and_then(|p| u16::try_from(p).ok());
                let health = state.stacks.health(&r.id).and_then(|h| serde_json::to_value(h.state).ok()).and_then(|v| v.as_str().map(str::to_string));
                wit_agent::StackState { id: r.id, state: r.state, stopped: r.stopped, health, llm_port }
            })
            .collect()
    }

    async fn agent_models_changed(&self) {
        if !self.grant.knows_machine() {
            return;
        }
        crate::inference::refresh_providers(&self.grant.state);
    }

    async fn agent_providers(&self) -> Result<Vec<wit_agent::Provider>, AppError> {
        let all = self.grant.state.agent.addressed_providers().await.map_err(|e| AppError::Internal(e.to_string()))?;
        Ok(all
            .into_iter()
            .map(|(p, models)| wit_agent::Provider { id: p.id, name: p.name, api: p.api, base_url: p.base_url, models })
            .collect())
    }

    async fn agent_endpoint(&self, id: String) -> Result<Option<wit_agent::Address>, AppError> {
        let found = self.grant.state.agent.endpoint(&id).await.map_err(|e| AppError::Internal(e.to_string()))?;
        Ok(found.map(|(p, key)| wit_agent::Address { api: p.api, base_url: p.base_url, key }))
    }

    async fn agent_stack_leftovers(&self) -> Vec<(String, String)> {
        if !self.grant.knows_machine() {
            return Vec::new();
        }
        let state = self.grant.state.clone();
        let installed: Vec<String> = crate::stacks::store::all(&state.db).await.map(|rows| rows.into_iter().map(|r| r.id).collect()).unwrap_or_default();
        state.stacks.leftovers(&installed).into_iter().map(|(id, path)| (id, path.to_string_lossy().into_owned())).collect()
    }

    async fn job_line(&self, text: String) {
        if let Some(job) = &self.job {
            job.push(text);
        }
    }

    async fn job_run_root(&self, script: String) -> Result<i32, AppError> {
        let job = self.job.clone().ok_or_else(|| AppError::FailedPrecondition("notAJob".into()))?;
        let password = self.password.clone().ok_or_else(|| AppError::PermissionDenied("sudo".into()))?;
        job.push(format!("# {script}"));
        streamed(Some(password), &script, JOB_SCRIPT_TIMEOUT, job.cancel_token(), |_, line| job.push(line)).await
    }

    async fn job_run(&self, script: String) -> Result<i32, AppError> {
        let job = self.job.clone().ok_or_else(|| AppError::FailedPrecondition("notAJob".into()))?;
        job.push(format!("# {script}"));
        streamed(None, &script, JOB_SCRIPT_TIMEOUT, job.cancel_token(), |_, line| job.push(line)).await
    }

    async fn job_private_file(&self, contents: Vec<u8>) -> Result<String, AppError> {
        if self.job.is_none() {
            return Err(AppError::FailedPrecondition("notAJob".into()));
        }
        if contents.len() > MAX_PRIVATE_FILE {
            return Err(AppError::InvalidArgument("tooLarge".into()));
        }
        #[cfg(unix)]
        {
            let mut private = self.private.locked();
            if private.len() >= MAX_PRIVATE_FILES {
                return Err(AppError::Unavailable("tooMany".into()));
            }
            let text = String::from_utf8(contents).map_err(|_| AppError::InvalidArgument("utf8".into()))?;
            let file = crate::api::machine::PrivateScript::write(&text).map_err(|e| AppError::Internal(e.to_string()))?;
            let path = file.path().to_string_lossy().into_owned();
            private.push(file);
            Ok(path)
        }
        #[cfg(not(unix))]
        {
            let _ = contents;
            Err(AppError::Unavailable("notUnix".into()))
        }
    }

    async fn notify(&self, notice: Notice) -> Result<(), AppError> {
        dispatch_plugin_notice(&self.grant.state, &self.grant.app, notice).await
    }

    async fn schedule_list(&self) -> Result<Vec<TaskSchedule>, AppError> {
        crate::apps::background::list_schedules(&self.grant.state.db, &self.grant.app).await
    }

    async fn schedule_set(
        &self,
        task_id: String,
        every: Option<String>,
        at_time: String,
        day: u8,
    ) -> Result<Vec<TaskSchedule>, AppError> {
        crate::apps::background::set_schedule(
            &self.grant.state,
            &self.grant.app,
            &task_id,
            every.as_deref(),
            &at_time,
            day,
        )
        .await
    }

    async fn schedule_run_now(&self, task_id: String) -> Result<(), AppError> {
        crate::apps::background::run_task_now(&self.grant.state, &self.grant.app, &task_id).await
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use sbm_app_runtime::clock::{Clock, Timed};

    #[tokio::test]
    async fn only_running_on_a_thread_counts_as_the_guests_time() {
        let clock = Arc::new(Mutex::new(Clock::default()));
        let c = clock.clone();
        Timed {
            inner: Box::pin(async move {
                // Running: counted.
                std::thread::sleep(Duration::from_millis(100));
                // Waiting to be polled again: not.
                tokio::time::sleep(Duration::from_millis(300)).await;
                // In a host call, even one that blocks the thread: not.
                c.locked().enter_host();
                std::thread::sleep(Duration::from_millis(300));
                c.locked().leave_host();
            }),
            clock: clock.clone(),
        }
        .await;
        let guest = clock.locked().guest();
        assert!(guest >= Duration::from_millis(100) && guest < Duration::from_millis(300), "{guest:?}");
    }
}
