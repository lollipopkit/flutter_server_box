//! Generic component backend built on `wasmtime` + `sbm:app/imports`.
//!
//! Both ServerBox App (`sbm_ffi`) and ServerBox Monitor implement [`AppHost`]
//! to service host calls while sharing compilation, validation, limits, and
//! JSON/WIT marshalling here.

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use async_trait::async_trait;
use serde_json::Value;
use tokio::sync::watch;
use wasmtime::component::types::ComponentItem;
use wasmtime::component::{ComponentExportIndex, HasSelf, Instance, InstancePre, Linker, Resource, ResourceTable, Type, Val};
use wasmtime::{CallHook, Engine, ResourceLimiter, Store, UpdateDeadline};
use wasmtime_wasi::{WasiCtx, WasiCtxView, WasiView};

use crate::background::{
    BackgroundSpec, Notice, NoticeSeverity, TaskCadence, TaskSchedule, decode_background_spec_val,
    valid_identifier, validate_notice, validate_schedule_input,
};
use crate::clock::{Clock, Timed};
use crate::engine::{load_component_cached, shared_engine};
use crate::hooks::{HookEvent, HookKind, decode_subscribed_hooks_val, encode_hook_event_val};
use crate::metrics::{MetricSample, MetricStore, MetricValue, SeriesPoint};
use crate::probes::{ProbeDef, ProbeResult, TypedProbeResult, decode_probe_defs_val, lower_probe_results};
use crate::value;

pub mod wit {
    wasmtime::component::bindgen!({
        path: ["wit", "wit-monitor"],
        world: "sbm:monitor/host-imports",
        imports: { default: async },
        with: { "sbm:monitor/http.lines": super::HttpLines },
    });
}

pub use wit::sbm::app::store::{StoreEntry, StoreUsage};
pub use wit::sbm::app::types::{Error as AppError, Output as ExecOutput};

pub const MAX_MEMORY: usize = 64 << 20;
pub const MAX_TABLE_ELEMENTS: usize = 10_000;
pub const MAX_GUEST_TIME: Duration = Duration::from_secs(10);
pub const CALL_WALL: Duration = Duration::from_secs(60);
pub const HOOK_WALL: Duration = Duration::from_secs(10);
pub const PROBE_WALL: Duration = Duration::from_secs(10);
pub const BACKGROUND_SPEC_WALL: Duration = Duration::from_secs(10);
pub const STORE_READ_TIMEOUT: Duration = Duration::from_secs(2);
pub const STORE_WRITE_TIMEOUT: Duration = Duration::from_secs(2);
pub const MAX_LOG: usize = 1024;
/// Maximum combined linear memory a resident Store may retain between calls
/// before it is evicted instead of returned to the pool.
pub const MAX_RESIDENT_MEMORY: usize = 16 << 20;
/// Maximum combined table elements a resident Store may retain between calls.
pub const MAX_RESIDENT_TABLE_ELEMENTS: usize = 4_096;
/// Default maximum number of idle resident Stores retained per component.
pub const DEFAULT_MAX_RESIDENT_SLOTS: usize = 4;
/// Process-wide cap on linear memory retained by idle resident Stores across
/// every component and scope, so per-target scopes cannot multiply idle memory.
pub const MAX_GLOBAL_RESIDENT_MEMORY: usize = if cfg!(any(target_os = "ios", target_os = "android")) {
    48 << 20
} else {
    256 << 20
};
/// Linear memory currently retained by idle resident Stores, process-wide.
static GLOBAL_RESIDENT_MEMORY: AtomicUsize = AtomicUsize::new(0);
const MAX_CORE_INSTANCES: usize = 16;
const MAX_HTTP_LINES: usize = 16;
const MAX_RESOURCE_TABLE_ENTRIES: usize = 128;
const MAX_RESIDENT_RESOURCES: usize = 8;

/// Configuration bounding resident Wasmtime instance reuse per component.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ResidentPoolConfig {
    pub max_slots: usize,
    pub max_resident_memory: usize,
    pub max_resident_table_elements: usize,
    /// Cap on the process-wide memory of idle resident Stores this pool may
    /// retain into (see [`MAX_GLOBAL_RESIDENT_MEMORY`]).
    pub max_global_resident_memory: usize,
}

impl Default for ResidentPoolConfig {
    fn default() -> Self {
        Self {
            max_slots: DEFAULT_MAX_RESIDENT_SLOTS,
            max_resident_memory: MAX_RESIDENT_MEMORY,
            max_resident_table_elements: MAX_RESIDENT_TABLE_ELEMENTS,
            max_global_resident_memory: MAX_GLOBAL_RESIDENT_MEMORY,
        }
    }
}

/// Runtime telemetry for a component's resident instance pool.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct PoolStats {
    pub hits: u64,
    pub misses: u64,
    pub evictions: u64,
    pub idle: usize,
}

/// Store-wide Wasmtime resource limiter enforcing a *combined* linear memory
/// budget across all memories in an invocation, plus a total table-element cap.
pub struct StoreBudgetLimiter {
    total_memory: usize,
    memory_limit: usize,
    last_memory_delta: usize,
    total_table_elements: usize,
    table_limit: usize,
    last_table_delta: usize,
    instances_limit: usize,
}

impl StoreBudgetLimiter {
    pub fn new(memory_limit: usize, table_limit: usize, instances_limit: usize) -> Self {
        Self {
            total_memory: 0,
            memory_limit,
            last_memory_delta: 0,
            total_table_elements: 0,
            table_limit,
            last_table_delta: 0,
            instances_limit,
        }
    }

    pub fn total_memory(&self) -> usize {
        self.total_memory
    }

    pub fn total_table_elements(&self) -> usize {
        self.total_table_elements
    }
}

impl Default for StoreBudgetLimiter {
    fn default() -> Self {
        Self::new(MAX_MEMORY, MAX_TABLE_ELEMENTS, MAX_CORE_INSTANCES)
    }
}

impl ResourceLimiter for StoreBudgetLimiter {
    fn memory_growing(
        &mut self,
        current: usize,
        desired: usize,
        maximum: Option<usize>,
    ) -> wasmtime::Result<bool> {
        self.last_memory_delta = 0;
        if maximum.is_some_and(|max| desired > max) {
            return Ok(false);
        }
        let delta = desired.saturating_sub(current);
        let Some(next) = self.total_memory.checked_add(delta) else {
            return Ok(false);
        };
        if next > self.memory_limit {
            return Ok(false);
        }
        self.total_memory = next;
        self.last_memory_delta = delta;
        Ok(true)
    }

    fn memory_grow_failed(&mut self, _error: wasmtime::Error) -> wasmtime::Result<()> {
        self.total_memory = self.total_memory.saturating_sub(self.last_memory_delta);
        self.last_memory_delta = 0;
        Ok(())
    }

    fn table_growing(
        &mut self,
        current: usize,
        desired: usize,
        maximum: Option<usize>,
    ) -> wasmtime::Result<bool> {
        self.last_table_delta = 0;
        if maximum.is_some_and(|max| desired > max) {
            return Ok(false);
        }
        let delta = desired.saturating_sub(current);
        let Some(next) = self.total_table_elements.checked_add(delta) else {
            return Ok(false);
        };
        if next > self.table_limit {
            return Ok(false);
        }
        self.total_table_elements = next;
        self.last_table_delta = delta;
        Ok(true)
    }

    fn table_grow_failed(&mut self, _error: wasmtime::Error) -> wasmtime::Result<()> {
        self.total_table_elements = self.total_table_elements.saturating_sub(self.last_table_delta);
        self.last_table_delta = 0;
        Ok(())
    }

    fn instances(&self) -> usize {
        self.instances_limit
    }
}

/// Streaming line reader trait backing `sbm:monitor/http.lines`.
#[async_trait]
pub trait HttpLineStream: Send + 'static {
    async fn next_line(&mut self) -> Result<Option<String>, AppError>;
}

struct VecHttpLineStream {
    lines: std::vec::IntoIter<String>,
}

#[async_trait]
impl HttpLineStream for VecHttpLineStream {
    async fn next_line(&mut self) -> Result<Option<String>, AppError> {
        Ok(self.lines.next())
    }
}

/// Opaque streaming line reader backing `sbm:monitor/http.lines`.
pub struct HttpLines {
    stream: Box<dyn HttpLineStream>,
}

impl HttpLines {
    pub fn new(stream: impl HttpLineStream) -> Self {
        Self { stream: Box::new(stream) }
    }

    pub fn from_vec(lines: Vec<String>) -> Self {
        Self::new(VecHttpLineStream { lines: lines.into_iter() })
    }
}

/// Export interface category supported by a component plugin.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub enum ExportKind {
    Api,
    Job,
    Ui,
    Hook,
    Probe,
    Background,
}

/// Exported method metadata surfaced to hosts and developer tools.
#[derive(Debug, Clone, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct ExportedMethod {
    pub kind: ExportKind,
    pub name: String,
    pub params: Vec<String>,
}

/// Execution failure returned by [`ComponentBackend::invoke`].
#[derive(Debug)]
pub enum InvokeError {
    UnknownMethod,
    InvalidArguments(String),
    App(AppError),
    Trap(String),
    /// Guest exhausted its per-invocation CPU budget (`MAX_GUEST_TIME`).
    CpuLimitExceeded,
    /// Wall-clock deadline elapsed.
    DeadlineExceeded,
    Cancelled,
}

impl InvokeError {
    pub fn app_error_code(e: &AppError) -> (&'static str, String) {
        match e {
            AppError::InvalidArgument(m) => ("invalidArgument", m.clone()),
            AppError::NotFound(m) => ("notFound", m.clone()),
            AppError::AlreadyExists(m) => ("alreadyExists", m.clone()),
            AppError::PermissionDenied(m) => ("permissionDenied", m.clone()),
            AppError::FailedPrecondition(m) => ("failedPrecondition", m.clone()),
            AppError::ResourceExhausted(m) => ("resourceExhausted", m.clone()),
            AppError::Unimplemented(m) => ("unimplemented", m.clone()),
            AppError::Unavailable(m) => ("unavailable", m.clone()),
            AppError::DeadlineExceeded => ("deadlineExceeded", String::new()),
            AppError::Cancelled => ("cancelled", String::new()),
            AppError::Internal(m) => ("internal", m.clone()),
        }
    }
}

/// Host capabilities delegated by the embedding client (App or Monitor).
#[async_trait]
pub trait AppHost: Send + Sync + 'static {
    /// Optional isolation key enabling resident Wasmtime instance reuse for
    /// non-job calls sharing the same tenant/server scope (e.g. a server ID in
    /// the App or an account ID in Monitor). Returning `None` runs the call in
    /// a fresh ephemeral Store.
    fn resident_key(&self) -> Option<String> {
        None
    }

    /// Optional plugin identifier (`<publisher>.<name>`) used to enforce metric
    /// namespace ownership (`plugin.<id>.*`).
    fn plugin_id(&self) -> Option<&str> {
        None
    }

    /// Optional logical target server ID scoping `sbm:app/metrics` reads/writes.
    fn metric_target(&self) -> Option<String> {
        None
    }

    /// Optional shared host [`MetricStore`] backing `sbm:app/metrics`.
    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        None
    }

    /// Optional hook called after a plugin batch is validated and accepted into
    /// [`MetricStore`], allowing hosts such as Monitor to persist multi-day
    /// numeric series into the plugin's isolated store. `expected_plugin_epoch`
    /// is the `MetricStore::plugin_epoch` captured at invocation start.
    async fn on_metrics_published(
        &self,
        _plugin_id: &str,
        _expected_plugin_epoch: Option<u64>,
        _samples: Vec<MetricSample>,
    ) {
    }

    /// Additional host-side authorization check layered on top of manifest
    /// permissions (e.g. Monitor's transport/caller reach check).
    fn check_permission(&self, _perm: &str) -> Result<(), AppError> {
        Ok(())
    }

    async fn log(&self, _level: wit::sbm::app::host::Level, _message: String) {}

    /// Current host UI locale as a BCP 47 tag (defaults to `"en"`).
    fn locale(&self) -> String {
        "en".into()
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("process".into()))
    }

    async fn exec_root(&self, _script: String) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("root".into()))
    }

    async fn home(&self) -> Option<String> {
        None
    }

    async fn data_dir(&self) -> Result<String, AppError> {
        Err(AppError::Unimplemented("dataDir".into()))
    }

    async fn http_fetch(
        &self,
        _req: wit::sbm::app::http::Request,
    ) -> Result<wit::sbm::app::http::Response, AppError> {
        Err(AppError::PermissionDenied("network".into()))
    }

    /// Streaming line-oriented HTTP fetch (`sbm:monitor/http`).
    async fn http_fetch_lines(
        &self,
        _req: wit::sbm::app::http::Request,
    ) -> Result<(u16, HttpLines), AppError> {
        Err(AppError::Unimplemented("monitorHttp".into()))
    }

    async fn http_download(&self, _url: String, _sha256: String, _name: String) -> Result<String, AppError> {
        Err(AppError::Unimplemented("monitorHttp".into()))
    }

    // --- `sbm:monitor/agent` (Monitor host overrides; unimplemented on App) ---

    async fn agent_holds_state(&self, _path: String) -> bool {
        false
    }

    async fn agent_stack_leftovers(&self) -> Vec<(String, String)> {
        Vec::new()
    }

    async fn agent_web_apps(&self) -> Vec<wit::sbm::monitor::agent::WebApp> {
        Vec::new()
    }

    async fn agent_shared_dir(&self) -> String {
        String::new()
    }

    async fn agent_stacks(&self) -> Vec<wit::sbm::monitor::agent::StackState> {
        Vec::new()
    }

    async fn agent_models_changed(&self) {}

    async fn agent_providers(&self) -> Result<Vec<wit::sbm::monitor::agent::Provider>, AppError> {
        Err(AppError::Unimplemented("monitorAgent".into()))
    }

    async fn agent_endpoint(&self, _id: String) -> Result<Option<wit::sbm::monitor::agent::Address>, AppError> {
        Err(AppError::Unimplemented("monitorAgent".into()))
    }

    // --- `sbm:app/job` (streaming job operations; only invoked when `ExportKind::Job`) ---

    async fn job_line(&self, text: String) {
        self.log(wit::sbm::app::host::Level::Info, text).await;
    }

    async fn job_run(&self, _script: String) -> Result<i32, AppError> {
        Err(AppError::FailedPrecondition("notAJob".into()))
    }

    async fn job_run_root(&self, _script: String) -> Result<i32, AppError> {
        Err(AppError::FailedPrecondition("notAJob".into()))
    }

    async fn job_private_file(&self, _contents: Vec<u8>) -> Result<String, AppError> {
        Err(AppError::Unimplemented("monitorAgent".into()))
    }

    // --- `sbm:app/store` (isolated per-plugin persistent KV store; bounded & timed) ---

    fn store_read_timeout(&self) -> Duration {
        STORE_READ_TIMEOUT
    }

    fn store_write_timeout(&self) -> Duration {
        STORE_WRITE_TIMEOUT
    }

    async fn store_get(&self, _bucket: String, _key: String) -> Result<Option<Vec<u8>>, AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    async fn store_set(
        &self,
        _bucket: String,
        _key: String,
        _value: Vec<u8>,
        _ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    async fn store_delete(&self, _bucket: String, _key: String) -> Result<(), AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    async fn store_clear_bucket(&self, _bucket: String) -> Result<u64, AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    async fn store_list(
        &self,
        _bucket: String,
        _prefix: Option<String>,
        _limit: u32,
    ) -> Result<Vec<StoreEntry>, AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    async fn store_usage(&self) -> Result<StoreUsage, AppError> {
        Err(AppError::Unimplemented("store".into()))
    }

    // --- `sbm:monitor/series` (Monitor-only persistent SQLite time-series) ---

    async fn series_append(
        &self,
        _series: String,
        _labels: Vec<(String, String)>,
        _points: Vec<SeriesPoint>,
    ) -> Result<(), AppError> {
        Err(AppError::Unimplemented("monitorSeries".into()))
    }

    async fn series_query(
        &self,
        _series: String,
        _labels: Vec<(String, String)>,
        _from_ms: u64,
        _to_ms: u64,
        _max_points: u32,
    ) -> Result<Vec<SeriesPoint>, AppError> {
        Err(AppError::Unimplemented("monitorSeries".into()))
    }

    async fn series_delete(&self, _series: String) -> Result<u64, AppError> {
        Err(AppError::Unimplemented("monitorSeries".into()))
    }

    // --- `sbm:monitor/notify` (structured Monitor notifications; requires `notifications`) ---

    async fn notify(&self, _notice: Notice) -> Result<(), AppError> {
        Err(AppError::Unimplemented("notifications".into()))
    }

    // --- `sbm:monitor/schedule` (Monitor-managed task schedules; requires `background`) ---

    async fn schedule_list(&self) -> Result<Vec<TaskSchedule>, AppError> {
        Err(AppError::Unimplemented("schedules".into()))
    }

    async fn schedule_set(
        &self,
        _task_id: String,
        _cadence: Option<TaskCadence>,
    ) -> Result<Vec<TaskSchedule>, AppError> {
        Err(AppError::Unimplemented("schedules".into()))
    }

    async fn schedule_run_now(&self, _task_id: String) -> Result<(), AppError> {
        Err(AppError::Unimplemented("schedules".into()))
    }
}

/// Inert placeholder host swapped into idle resident Stores so cached
/// instances never retain caller callbacks, credentials, or server handles.
/// Zero-capability host used for pure declarative exports such as
/// `probes.spec()`, which must never execute commands or touch host state.
pub struct PureSpecHost;

#[async_trait]
impl AppHost for PureSpecHost {}

struct DetachedHost;

#[async_trait]
impl AppHost for DetachedHost {}

struct StoreState {
    host: Arc<dyn AppHost>,
    permissions: Vec<String>,
    is_job: bool,
    used_root: bool,
    wasi: WasiCtx,
    table: ResourceTable,
    limits: StoreBudgetLimiter,
    clock: Arc<Mutex<Clock>>,
    open_http_lines: usize,
    cpu_timed_out: Arc<AtomicBool>,
    metric_epochs: Option<(u64, u64)>,
    /// Held only while guest code runs, so stores parked in host awaits or in
    /// the resident pool never keep the epoch ticker awake.
    epoch_activity: Option<crate::engine::EpochActivityGuard>,
}

impl StoreState {
    fn set_guest_running(&mut self, running: bool) {
        if !running {
            self.epoch_activity = None;
        } else if self.epoch_activity.is_none() {
            self.epoch_activity = Some(crate::engine::enter_epoch_activity());
        }
    }

    fn rebind(
        &mut self,
        host: Arc<dyn AppHost>,
        permissions: Vec<String>,
        clock: Arc<Mutex<Clock>>,
        cpu_timed_out: Arc<AtomicBool>,
        metric_epochs: Option<(u64, u64)>,
    ) {
        self.host = host;
        self.permissions = permissions;
        self.is_job = false;
        self.used_root = false;
        self.clock = clock;
        self.cpu_timed_out = cpu_timed_out;
        self.metric_epochs = metric_epochs;
    }

    fn detach(&mut self) {
        self.host = Arc::new(DetachedHost);
        self.permissions.clear();
        self.clock = Arc::new(Mutex::new(Clock::default()));
        self.cpu_timed_out = Arc::new(AtomicBool::new(false));
        self.metric_epochs = None;
        self.epoch_activity = None;
    }

    fn require(&self, perm: &str) -> Result<(), AppError> {
        if !self.permissions.iter().any(|p| p == perm) {
            return Err(AppError::PermissionDenied(perm.into()));
        }
        self.host.check_permission(perm)
    }

    fn require_job(&self) -> Result<(), AppError> {
        if self.is_job {
            Ok(())
        } else {
            Err(AppError::FailedPrecondition("notAJob".into()))
        }
    }
}

impl WasiView for StoreState {
    fn ctx(&mut self) -> WasiCtxView<'_> {
        WasiCtxView {
            ctx: &mut self.wasi,
            table: &mut self.table,
        }
    }
}

impl wit::sbm::app::types::Host for StoreState {}

impl wit::sbm::app::host::Host for StoreState {
    async fn log(&mut self, level: wit::sbm::app::host::Level, message: String) {
        let trimmed: String = message.chars().take(MAX_LOG).collect();
        self.host.log(level, trimmed).await;
    }

    async fn locale(&mut self) -> String {
        self.host.locale()
    }
}

impl wit::sbm::app::shell::Host for StoreState {
    async fn exec(&mut self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        self.require("process")?;
        self.host.exec(script, stdin).await
    }
}

impl wit::sbm::app::root::Host for StoreState {
    async fn exec(&mut self, script: String) -> Result<ExecOutput, AppError> {
        self.require("root")?;
        self.used_root = true;
        self.host.exec_root(script).await
    }
}

impl wit::sbm::app::http::Host for StoreState {
    async fn fetch(
        &mut self,
        request: wit::sbm::app::http::Request,
    ) -> Result<wit::sbm::app::http::Response, AppError> {
        self.require("network")?;
        self.host.http_fetch(request).await
    }
}

impl wit::sbm::app::job::Host for StoreState {
    async fn line(&mut self, text: String) {
        if !self.is_job {
            return;
        }
        let trimmed: String = text.chars().take(4 * MAX_LOG).collect();
        self.host.job_line(trimmed).await;
    }

    async fn run_root(&mut self, script: String) -> Result<i32, AppError> {
        self.require_job()?;
        self.require("root")?;
        self.used_root = true;
        self.host.job_run_root(script).await
    }

    async fn run(&mut self, script: String) -> Result<i32, AppError> {
        self.require_job()?;
        self.require("process")?;
        self.host.job_run(script).await
    }
}

impl wit::sbm::monitor::agent::Host for StoreState {
    async fn home(&mut self) -> Option<String> {
        self.host.home().await
    }

    async fn data_dir(&mut self) -> Result<String, AppError> {
        self.host.data_dir().await
    }

    async fn private_file(&mut self, contents: Vec<u8>) -> Result<String, AppError> {
        self.require_job()?;
        if self.require("process").is_err() {
            self.require("root")?;
        }
        self.host.job_private_file(contents).await
    }

    async fn holds_state(&mut self, path: String) -> bool {
        self.host.agent_holds_state(path).await
    }

    async fn stack_leftovers(&mut self) -> Vec<(String, String)> {
        self.host.agent_stack_leftovers().await
    }

    async fn web_apps(&mut self) -> Vec<wit::sbm::monitor::agent::WebApp> {
        self.host.agent_web_apps().await
    }

    async fn shared_dir(&mut self) -> String {
        self.host.agent_shared_dir().await
    }

    async fn stacks(&mut self) -> Vec<wit::sbm::monitor::agent::StackState> {
        self.host.agent_stacks().await
    }

    async fn models_changed(&mut self) {
        self.host.agent_models_changed().await;
    }

    async fn providers(&mut self) -> Result<Vec<wit::sbm::monitor::agent::Provider>, AppError> {
        self.require("providers")?;
        self.host.agent_providers().await
    }

    async fn endpoint(&mut self, id: String) -> Result<Option<wit::sbm::monitor::agent::Address>, AppError> {
        self.require("providers")?;
        self.host.agent_endpoint(id).await
    }
}

impl wit::sbm::monitor::http::Host for StoreState {
    async fn fetch_lines(
        &mut self,
        request: wit::sbm::app::http::Request,
    ) -> Result<(u16, Resource<HttpLines>), AppError> {
        self.require("network")?;
        if self.open_http_lines >= MAX_HTTP_LINES {
            return Err(AppError::ResourceExhausted("tooManyStreams".into()));
        }
        let (status, lines) = self.host.http_fetch_lines(request).await?;
        let res = self
            .table
            .push(lines)
            .map_err(|e| AppError::Internal(e.to_string()))?;
        self.open_http_lines += 1;
        Ok((status, res))
    }

    async fn download(&mut self, url: String, sha256: String, name: String) -> Result<String, AppError> {
        self.require("network")?;
        self.host.http_download(url, sha256, name).await
    }
}

impl wit::sbm::monitor::http::HostLines for StoreState {
    async fn next(&mut self, lines: Resource<HttpLines>) -> Result<Option<String>, AppError> {
        let reader = self.table.get_mut(&lines).map_err(|e| AppError::Internal(e.to_string()))?;
        reader.stream.next_line().await
    }

    async fn drop(&mut self, lines: Resource<HttpLines>) -> wasmtime::Result<()> {
        self.table.delete(lines)?;
        self.open_http_lines = self.open_http_lines.saturating_sub(1);
        Ok(())
    }
}

fn from_wit_metric_value(v: wit::sbm::app::metrics::MetricValue) -> MetricValue {
    use wit::sbm::app::metrics::MetricValue as WitVal;
    match v {
        WitVal::Gauge(x) => MetricValue::Gauge(x),
        WitVal::Counter(x) => MetricValue::Counter(x),
        WitVal::Ratio(x) => MetricValue::Ratio(x),
        WitVal::Text(x) => MetricValue::Text(x),
        WitVal::State(x) => MetricValue::State(x),
    }
}

fn to_wit_metric_value(v: MetricValue) -> wit::sbm::app::metrics::MetricValue {
    use wit::sbm::app::metrics::MetricValue as WitVal;
    match v {
        MetricValue::Gauge(x) => WitVal::Gauge(x),
        MetricValue::Counter(x) => WitVal::Counter(x),
        MetricValue::Ratio(x) => WitVal::Ratio(x),
        MetricValue::Text(x) => WitVal::Text(x),
        MetricValue::State(x) => WitVal::State(x),
    }
}

fn from_wit_sample(s: wit::sbm::app::metrics::MetricSample) -> MetricSample {
    MetricSample {
        key: s.key,
        labels: s.labels,
        value: from_wit_metric_value(s.value),
        ts_ms: s.ts_ms,
        unit: s.unit,
    }
}

fn to_wit_sample(s: MetricSample) -> wit::sbm::app::metrics::MetricSample {
    wit::sbm::app::metrics::MetricSample {
        key: s.key,
        labels: s.labels,
        value: to_wit_metric_value(s.value),
        ts_ms: s.ts_ms,
        unit: s.unit,
    }
}

fn to_wit_series_point(p: SeriesPoint) -> wit::sbm::app::metrics::SeriesPoint {
    wit::sbm::app::metrics::SeriesPoint {
        ts_ms: p.ts_ms,
        value: p.value,
    }
}

impl wit::sbm::app::metrics::Host for StoreState {
    async fn publish(
        &mut self,
        samples: Vec<wit::sbm::app::metrics::MetricSample>,
    ) -> Result<(), AppError> {
        self.require("metrics")?;
        let store = self
            .host
            .metric_store()
            .ok_or_else(|| AppError::Unavailable("metricsUnavailable".into()))?;
        let target = self
            .host
            .metric_target()
            .filter(|t| !t.is_empty())
            .ok_or_else(|| AppError::FailedPrecondition("noTarget".into()))?;
        let plugin_id = self
            .host
            .plugin_id()
            .filter(|id| !id.is_empty())
            .ok_or_else(|| AppError::PermissionDenied("unknownPlugin".into()))?;
        let converted: Vec<MetricSample> = samples.into_iter().map(from_wit_sample).collect();
        let (expected_plugin_epoch, accepted) = match self.metric_epochs {
            Some((exp_target, exp_plugin)) => {
                let (_, acc) = store.publish_plugin_checked_with_accepted(
                    &target,
                    plugin_id,
                    exp_target,
                    exp_plugin,
                    converted,
                )?;
                (exp_plugin, acc)
            }
            None => {
                let before_epoch = store.plugin_epoch(plugin_id);
                let (_, acc) = store.publish_plugin_with_accepted(&target, plugin_id, converted)?;
                (before_epoch, acc)
            }
        };
        if !accepted.is_empty() {
            let limit = self.host.store_write_timeout();
            let _ = tokio::time::timeout(
                limit,
                self.host
                    .on_metrics_published(plugin_id, Some(expected_plugin_epoch), accepted),
            )
            .await;
        }
        Ok(())
    }

    async fn query_latest(
        &mut self,
        prefix: String,
    ) -> Result<Vec<wit::sbm::app::metrics::MetricSample>, AppError> {
        let store = self
            .host
            .metric_store()
            .ok_or_else(|| AppError::Unavailable("metricsUnavailable".into()))?;
        let Some(target) = self.host.metric_target().filter(|t| !t.is_empty()) else {
            return Ok(Vec::new());
        };
        let plugin_id = self.host.plugin_id().unwrap_or("");
        let own_prefix = format!("plugin.{plugin_id}.");
        let has_status = if !prefix.starts_with(&own_prefix)
            && self.permissions.iter().any(|p| p == "status")
        {
            // Preserve host-level transport errors (e.g. Monitor's `insecure_transport`)
            // when the plugin has been granted `status` and reads outside its own namespace.
            self.host.check_permission("status")?;
            true
        } else {
            false
        };
        let samples = store.query_latest_for_plugin(&target, &prefix, plugin_id, has_status)?;
        Ok(samples.into_iter().map(to_wit_sample).collect())
    }

    async fn query_series(
        &mut self,
        key: String,
        label_filter: Vec<(String, String)>,
        window_secs: u32,
    ) -> Result<Vec<wit::sbm::app::metrics::SeriesPoint>, AppError> {
        let store = self
            .host
            .metric_store()
            .ok_or_else(|| AppError::Unavailable("metricsUnavailable".into()))?;
        let Some(target) = self.host.metric_target().filter(|t| !t.is_empty()) else {
            return Ok(Vec::new());
        };
        let plugin_id = self.host.plugin_id().unwrap_or("");
        let own_prefix = format!("plugin.{plugin_id}.");
        let has_status = if key.starts_with(&own_prefix) {
            false
        } else {
            self.require("status")?;
            true
        };
        let points = store.query_series_for_plugin(
            &target,
            &key,
            label_filter,
            window_secs,
            plugin_id,
            has_status,
        )?;
        Ok(points.into_iter().map(to_wit_series_point).collect())
    }
}

impl wit::sbm::app::store::Host for StoreState {
    async fn get(&mut self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        let limit = self.host.store_read_timeout();
        tokio::time::timeout(limit, self.host.store_get(bucket, key))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn set(
        &mut self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        let limit = self.host.store_write_timeout();
        tokio::time::timeout(limit, self.host.store_set(bucket, key, value, ttl_secs))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn delete(&mut self, bucket: String, key: String) -> Result<(), AppError> {
        let limit = self.host.store_write_timeout();
        tokio::time::timeout(limit, self.host.store_delete(bucket, key))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn clear_bucket(&mut self, bucket: String) -> Result<u64, AppError> {
        let limit = self.host.store_write_timeout();
        tokio::time::timeout(limit, self.host.store_clear_bucket(bucket))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn list_entries(
        &mut self,
        bucket: String,
        prefix: Option<String>,
        limit_rows: u32,
    ) -> Result<Vec<StoreEntry>, AppError> {
        let limit = self.host.store_read_timeout();
        tokio::time::timeout(limit, self.host.store_list(bucket, prefix, limit_rows))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn usage(&mut self) -> Result<StoreUsage, AppError> {
        let limit = self.host.store_read_timeout();
        tokio::time::timeout(limit, self.host.store_usage())
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }
}

impl wit::sbm::monitor::series::Host for StoreState {
    async fn append(
        &mut self,
        series: String,
        labels: Vec<(String, String)>,
        points: Vec<wit::sbm::app::metrics::SeriesPoint>,
    ) -> Result<(), AppError> {
        let limit = self.host.store_write_timeout();
        let converted: Vec<SeriesPoint> = points
            .into_iter()
            .map(|p| SeriesPoint {
                ts_ms: p.ts_ms,
                value: p.value,
            })
            .collect();
        tokio::time::timeout(limit, self.host.series_append(series, labels, converted))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn query(
        &mut self,
        series: String,
        labels: Vec<(String, String)>,
        from_ms: u64,
        to_ms: u64,
        max_points: u32,
    ) -> Result<Vec<wit::sbm::app::metrics::SeriesPoint>, AppError> {
        let limit = self.host.store_read_timeout();
        let points = tokio::time::timeout(
            limit,
            self.host
                .series_query(series, labels, from_ms, to_ms, max_points),
        )
        .await
        .map_err(|_| AppError::DeadlineExceeded)??;
        Ok(points.into_iter().map(to_wit_series_point).collect())
    }

    async fn delete(&mut self, series: String) -> Result<u64, AppError> {
        let limit = self.host.store_write_timeout();
        tokio::time::timeout(limit, self.host.series_delete(series))
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }
}

impl wit::sbm::monitor::notify::Host for StoreState {
    async fn send(&mut self, notice: wit::sbm::monitor::notify::Notice) -> Result<(), AppError> {
        self.require("notifications")?;
        let level = match notice.level {
            wit::sbm::monitor::notify::Severity::Info => NoticeSeverity::Info,
            wit::sbm::monitor::notify::Severity::Warning => NoticeSeverity::Warning,
            wit::sbm::monitor::notify::Severity::Critical => NoticeSeverity::Critical,
        };
        let validated = validate_notice(Notice {
            key: notice.key,
            level,
            subject: notice.subject,
            body: notice.body,
            kind: notice.kind,
            params_json: notice.params_json,
            push: notice.push,
        })?;
        self.host.notify(validated).await
    }
}

fn from_wit_cadence(c: wit::sbm::monitor::schedule::Cadence) -> TaskCadence {
    use wit::sbm::monitor::schedule::Cadence as WitCadence;
    match c {
        WitCadence::Weekly(w) => TaskCadence::Weekly {
            weekday: w.weekday,
            hour: w.hour,
            minute: w.minute,
        },
        WitCadence::Monthly(m) => TaskCadence::Monthly {
            day: m.day,
            hour: m.hour,
            minute: m.minute,
        },
    }
}

fn to_wit_cadence(c: TaskCadence) -> wit::sbm::monitor::schedule::Cadence {
    use wit::sbm::monitor::schedule::{Cadence as WitCadence, MonthlyCadence, WeeklyCadence};
    match c {
        TaskCadence::Weekly { weekday, hour, minute } => {
            WitCadence::Weekly(WeeklyCadence { weekday, hour, minute })
        }
        TaskCadence::Monthly { day, hour, minute } => {
            WitCadence::Monthly(MonthlyCadence { day, hour, minute })
        }
    }
}

fn to_wit_task_schedule(s: TaskSchedule) -> wit::sbm::monitor::schedule::TaskSchedule {
    wit::sbm::monitor::schedule::TaskSchedule {
        task_id: s.task_id,
        cadence: to_wit_cadence(s.cadence),
        last_run: s.last_run,
        last_error: s.last_error,
    }
}

impl wit::sbm::monitor::schedule::Host for StoreState {
    async fn list_tasks(&mut self) -> Result<Vec<wit::sbm::monitor::schedule::TaskSchedule>, AppError> {
        self.require("background")?;
        let rows = self.host.schedule_list().await?;
        Ok(rows.into_iter().map(to_wit_task_schedule).collect())
    }

    async fn set(
        &mut self,
        task_id: String,
        cadence: Option<wit::sbm::monitor::schedule::Cadence>,
    ) -> Result<Vec<wit::sbm::monitor::schedule::TaskSchedule>, AppError> {
        self.require("background")?;
        let converted = cadence.map(from_wit_cadence);
        validate_schedule_input(&task_id, converted)?;
        let rows = self.host.schedule_set(task_id, converted).await?;
        Ok(rows.into_iter().map(to_wit_task_schedule).collect())
    }

    async fn run_now(&mut self, task_id: String) -> Result<(), AppError> {
        self.require("background")?;
        if !valid_identifier(&task_id) {
            return Err(AppError::InvalidArgument("invalidTask".into()));
        }
        self.host.schedule_run_now(task_id).await
    }
}

struct MethodEntry {
    index: ComponentExportIndex,
    params: Vec<(String, Type)>,
}

fn canonical_permissions(permissions: &[String]) -> Vec<String> {
    let mut sorted = permissions.to_vec();
    sorted.sort();
    sorted.dedup();
    sorted
}

struct ResidentSlot {
    key: String,
    permissions: Vec<String>,
    store: Store<StoreState>,
    instance: Instance,
    last_used: Instant,
    /// Share of [`MAX_GLOBAL_RESIDENT_MEMORY`] held while the slot is idle.
    charge: Option<ResidentCharge>,
}

/// A reservation of `.0` bytes against [`GLOBAL_RESIDENT_MEMORY`], released
/// on drop.
struct ResidentCharge(usize);

impl ResidentCharge {
    fn try_reserve(bytes: usize, cap: usize) -> Option<Self> {
        let mut used = GLOBAL_RESIDENT_MEMORY.load(Ordering::Acquire);
        loop {
            let total = used.checked_add(bytes).filter(|&total| total <= cap)?;
            match GLOBAL_RESIDENT_MEMORY.compare_exchange_weak(used, total, Ordering::AcqRel, Ordering::Acquire) {
                Ok(_) => return Some(Self(bytes)),
                Err(current) => used = current,
            }
        }
    }
}

impl Drop for ResidentCharge {
    fn drop(&mut self) {
        GLOBAL_RESIDENT_MEMORY.fetch_sub(self.0, Ordering::AcqRel);
    }
}

struct ResidentPoolInner {
    idle: Vec<ResidentSlot>,
    drain_epoch: u64,
}

struct ResidentPool {
    config: ResidentPoolConfig,
    inner: Mutex<ResidentPoolInner>,
    hits: AtomicU64,
    misses: AtomicU64,
    evictions: AtomicU64,
}

impl ResidentPool {
    fn new(config: ResidentPoolConfig) -> Self {
        Self {
            config,
            inner: Mutex::new(ResidentPoolInner {
                idle: Vec::new(),
                drain_epoch: 0,
            }),
            hits: AtomicU64::new(0),
            misses: AtomicU64::new(0),
            evictions: AtomicU64::new(0),
        }
    }

    fn checkout(&self, key: &str, permissions: &[String]) -> (Option<ResidentSlot>, u64) {
        if self.config.max_slots == 0 {
            return (None, 0);
        }
        let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        let epoch = inner.drain_epoch;
        if let Some(pos) = inner
            .idle
            .iter()
            .rposition(|s| s.key == key && s.permissions == permissions)
        {
            let mut slot = inner.idle.remove(pos);
            slot.charge = None;
            self.hits.fetch_add(1, Ordering::Relaxed);
            return (Some(slot), epoch);
        }
        self.misses.fetch_add(1, Ordering::Relaxed);
        (None, epoch)
    }

    fn checkin(&self, mut slot: ResidentSlot, start_epoch: u64) {
        slot.store.data_mut().detach();
        let resource_count = slot.store.data_mut().table.iter_mut().count();
        let data = slot.store.data();
        let retain = self.config.max_slots > 0
            && !data.used_root
            && data.open_http_lines == 0
            && resource_count <= MAX_RESIDENT_RESOURCES
            && data.limits.total_memory() <= self.config.max_resident_memory
            && data.limits.total_table_elements() <= self.config.max_resident_table_elements;
        let bytes = data.limits.total_memory();
        if !retain {
            drop(slot);
            self.evictions.fetch_add(1, Ordering::Relaxed);
            return;
        }
        slot.last_used = Instant::now();
        let mut evicted = Vec::new();
        {
            let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
            if inner.drain_epoch != start_epoch {
                evicted.push(slot);
            } else {
                while inner.idle.len() >= self.config.max_slots {
                    let mut lru = inner.idle.remove(0);
                    // Release its global budget share before reserving for the
                    // incoming slot so we don't over-evict near the cap.
                    lru.charge = None;
                    evicted.push(lru);
                }
                // Over the process-wide budget: give up this pool's own LRU
                // slots first, then the incoming one.
                loop {
                    if let Some(charge) = ResidentCharge::try_reserve(bytes, self.config.max_global_resident_memory) {
                        slot.charge = Some(charge);
                        inner.idle.push(slot);
                        break;
                    }
                    if inner.idle.is_empty() {
                        evicted.push(slot);
                        break;
                    }
                    let mut lru = inner.idle.remove(0);
                    lru.charge = None;
                    evicted.push(lru);
                }
            }
        }
        if !evicted.is_empty() {
            self.evictions.fetch_add(evicted.len() as u64, Ordering::Relaxed);
            drop(evicted);
        }
    }

    fn record_eviction(&self) {
        self.evictions.fetch_add(1, Ordering::Relaxed);
    }

    fn trim_idle(&self, max_age: Duration) -> usize {
        let evicted = {
            let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
            if max_age.is_zero() {
                inner.drain_epoch = inner.drain_epoch.wrapping_add(1);
                std::mem::take(&mut inner.idle)
            } else {
                let mut keep = Vec::with_capacity(inner.idle.len());
                let mut drop_list = Vec::new();
                for slot in inner.idle.drain(..) {
                    if slot.last_used.elapsed() < max_age {
                        keep.push(slot);
                    } else {
                        drop_list.push(slot);
                    }
                }
                inner.idle = keep;
                drop_list
            }
        };
        let removed = evicted.len();
        if removed > 0 {
            self.evictions.fetch_add(removed as u64, Ordering::Relaxed);
            drop(evicted);
        }
        removed
    }

    fn stats(&self) -> PoolStats {
        let idle = self.inner.lock().unwrap_or_else(|e| e.into_inner()).idle.len();
        PoolStats {
            hits: self.hits.load(Ordering::Relaxed),
            misses: self.misses.load(Ordering::Relaxed),
            evictions: self.evictions.load(Ordering::Relaxed),
            idle,
        }
    }
}

/// Ensures any resident instance that traps, times out, or is cancelled mid-call
/// is dropped and accounted as evicted rather than returned to the pool.
struct ResidentGuard<'a> {
    pool: &'a ResidentPool,
    slot: Option<ResidentSlot>,
}

impl Drop for ResidentGuard<'_> {
    fn drop(&mut self) {
        if self.slot.take().is_some() {
            self.pool.record_eviction();
        }
    }
}

/// Compiled and linked WebAssembly component with optional per-scope resident
/// instance reuse and strict trap/memory/resource eviction guards.
pub struct ComponentBackend {
    engine: Engine,
    pre: InstancePre<StoreState>,
    methods: BTreeMap<(ExportKind, String), MethodEntry>,
    required_permissions: BTreeSet<String>,
    pool: ResidentPool,
}

fn required_permission_for_import(name: &str) -> Option<&'static str> {
    match name.split('@').next().unwrap_or(name) {
        "sbm:app/shell" => Some("process"),
        "sbm:app/root" => Some("root"),
        "sbm:app/http" | "sbm:monitor/http" => Some("network"),
        "sbm:monitor/notify" => Some("notifications"),
        "sbm:monitor/schedule" => Some("background"),
        _ => None,
    }
}

fn build_linker(engine: &Engine) -> Result<Linker<StoreState>, String> {
    let mut linker = Linker::new(engine);
    wasmtime_wasi::p2::add_to_linker_async(&mut linker).map_err(|e| format!("wasi linker: {e}"))?;
    wit::HostImports::add_to_linker::<_, HasSelf<_>>(&mut linker, |s| s)
        .map_err(|e| format!("sbm host linker: {e}"))?;
    Ok(linker)
}

fn answers_app_result(ty: &Type) -> bool {
    let Type::Result(r) = ty else { return false };
    let Some(Type::Variant(v)) = r.err() else { return false };
    let cases: Vec<&str> = v.cases().map(|c| c.name).collect();
    cases
        == [
            "invalid-argument",
            "not-found",
            "already-exists",
            "permission-denied",
            "failed-precondition",
            "resource-exhausted",
            "unimplemented",
            "unavailable",
            "deadline-exceeded",
            "cancelled",
            "internal",
        ]
}

fn decode_app_error(v: &Val) -> AppError {
    let Val::Variant(case, payload) = v else {
        return AppError::Internal("malformed error".into());
    };
    let text = match payload.as_deref() {
        Some(Val::String(s)) => s.chars().take(MAX_LOG).collect(),
        _ => String::new(),
    };
    match case.as_str() {
        "invalid-argument" => AppError::InvalidArgument(text),
        "not-found" => AppError::NotFound(text),
        "already-exists" => AppError::AlreadyExists(text),
        "permission-denied" => AppError::PermissionDenied(text),
        "failed-precondition" => AppError::FailedPrecondition(text),
        "resource-exhausted" => AppError::ResourceExhausted(text),
        "unimplemented" => AppError::Unimplemented(text),
        "unavailable" => AppError::Unavailable(text),
        "deadline-exceeded" => AppError::DeadlineExceeded,
        "cancelled" => AppError::Cancelled,
        _ => AppError::Internal(text),
    }
}

impl ComponentBackend {
    /// Compiles (or loads from [cache]) [wasm_bytes] using the shared platform engine.
    pub fn load(wasm_bytes: &[u8], digest: &str, cache: &Path) -> Result<Self, String> {
        Self::load_with_engine(shared_engine().clone(), wasm_bytes, digest, cache)
    }

    /// Compiles (or loads from [cache]) [wasm_bytes] with an explicit [engine]
    /// (useful for forcing Pulley64 in desktop tests).
    pub fn load_with_engine(
        engine: Engine,
        wasm_bytes: &[u8],
        digest: &str,
        cache: &Path,
    ) -> Result<Self, String> {
        Self::load_with_engine_and_pool(engine, wasm_bytes, digest, cache, ResidentPoolConfig::default())
    }

    /// Compiles (or loads from [cache]) [wasm_bytes] with explicit [engine] and
    /// [pool_config].
    pub fn load_with_engine_and_pool(
        engine: Engine,
        wasm_bytes: &[u8],
        digest: &str,
        cache: &Path,
        pool_config: ResidentPoolConfig,
    ) -> Result<Self, String> {
        let component = load_component_cached(&engine, wasm_bytes, digest, cache)?;
        let linker = build_linker(&engine)?;
        let pre = linker
            .instantiate_pre(&component)
            .map_err(|e| format!("component imports: {e}"))?;

        let mut required_permissions = BTreeSet::new();
        for (name, _) in component.component_type().imports(&engine) {
            if let Some(perm) = required_permission_for_import(name) {
                required_permissions.insert(perm.to_string());
            }
        }

        let mut methods = BTreeMap::new();
        for (name, item) in component.component_type().exports(&engine) {
            let kind = match name.split('@').next().unwrap_or(name).rsplit_once('/') {
                Some((_, "api")) => ExportKind::Api,
                Some((_, "jobs")) => ExportKind::Job,
                Some(("sbm:app", "ui")) => ExportKind::Ui,
                Some((_, "ui")) => {
                    return Err(format!(
                        "unsupported legacy export `{name}`: migrate to `sbm:app/ui@0.1.0`"
                    ));
                }
                Some(("sbm:app", "hooks")) => ExportKind::Hook,
                Some((_, "hooks")) => {
                    return Err(format!(
                        "unsupported legacy export `{name}`: migrate to `sbm:app/hooks@0.1.0`"
                    ));
                }
                Some(("sbm:app", "probes")) => ExportKind::Probe,
                Some(("sbm:app", "background")) => {
                    return Err(format!(
                        "unsupported legacy export `{name}`: migrate to `sbm:monitor/background@0.1.0`"
                    ));
                }
                Some(("sbm:monitor", "background")) => {
                    required_permissions.insert("background".to_string());
                    ExportKind::Background
                }
                _ => continue,
            };
            let ComponentItem::ComponentInstance(instance) = item.ty else {
                continue;
            };
            let instance_index = component.get_export_index(None, name).ok_or("export index")?;
            for (fname, item) in instance.exports(&engine) {
                let ComponentItem::ComponentFunc(func) = item.ty else {
                    continue;
                };
                let params: Vec<(String, Type)> = func.params().map(|(n, t)| (n.to_string(), t)).collect();
                let results: Vec<Type> = func.results().collect();
                if results.len() != 1 || !answers_app_result(&results[0]) {
                    return Err(format!("{fname}: does not answer result<_, error>"));
                }
                for (_, t) in &params {
                    value::check(t).map_err(|e| format!("{fname}: {e}"))?;
                }
                value::check(&results[0]).map_err(|e| format!("{fname}: {e}"))?;
                let index = component.get_export_index(Some(&instance_index), fname).ok_or("export index")?;
                methods.insert((kind, value::camel(fname)), MethodEntry { index, params });
            }
        }
        Ok(Self {
            engine,
            pre,
            methods,
            required_permissions,
            pool: ResidentPool::new(pool_config),
        })
    }

    /// Permissions statically required by the component's imported WIT interfaces.
    pub fn required_permissions(&self) -> &BTreeSet<String> {
        &self.required_permissions
    }

    /// Returns any permissions required by the component's imports that are
    /// absent from [declared].
    pub fn missing_permissions(&self, declared: &[String]) -> Vec<String> {
        self.required_permissions
            .iter()
            .filter(|req| !declared.iter().any(|d| d == *req))
            .cloned()
            .collect()
    }

    /// Evicts idle resident Stores older than [max_age] (or all idle Stores when
    /// `max_age` is zero), returning the number of Stores dropped.
    pub fn trim_idle(&self, max_age: Duration) -> usize {
        self.pool.trim_idle(max_age)
    }

    /// Returns hit/miss/eviction counters for this component's resident pool.
    pub fn pool_stats(&self) -> PoolStats {
        self.pool.stats()
    }

    pub fn exported_methods(&self) -> Vec<ExportedMethod> {
        self.methods
            .iter()
            .map(|((kind, name), m)| ExportedMethod {
                kind: *kind,
                name: name.clone(),
                params: m.params.iter().map(|(p, _)| value::camel(p)).collect(),
            })
            .collect()
    }

    pub fn names(&self, kind: ExportKind) -> Vec<&str> {
        self.methods
            .keys()
            .filter(|(k, _)| *k == kind)
            .map(|(_, n)| n.as_str())
            .collect()
    }

    pub fn has_native_ui(&self) -> bool {
        self.methods.contains_key(&(ExportKind::Ui, "spec".into()))
    }

    /// Whether the component exports a compact server-detail card (`sbm:app/ui.card`).
    pub fn has_server_card(&self) -> bool {
        self.methods.contains_key(&(ExportKind::Ui, "card".into()))
    }

    /// Whether the component exports typed lifecycle hooks (`sbm:app/hooks`).
    pub fn has_hooks(&self) -> bool {
        self.methods
            .get(&(ExportKind::Hook, "subscribed".into()))
            .is_some_and(|m| m.params.is_empty())
            && self
                .methods
                .get(&(ExportKind::Hook, "onEvent".into()))
                .is_some_and(|m| m.params.len() == 1)
    }

    /// Queries the component's subscribed hook kinds (`hooks.subscribed()`)
    /// using a zero-capability host.
    pub async fn hooks_subscribed(
        &self,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<Vec<HookKind>, InvokeError> {
        let answer = self
            .invoke_raw_vals(
                ExportKind::Hook,
                "subscribed",
                &[],
                permissions,
                host,
                cancel,
                Some(HOOK_WALL),
            )
            .await?;
        match answer {
            Some(val) => decode_subscribed_hooks_val(&val).map_err(InvokeError::Trap),
            None => Ok(Vec::new()),
        }
    }

    /// Delivers a typed lifecycle [`HookEvent`] to `sbm:app/hooks.on-event`.
    pub async fn invoke_hook(
        &self,
        event: &HookEvent,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<(), InvokeError> {
        let param = encode_hook_event_val(event);
        self.invoke_raw_vals(
            ExportKind::Hook,
            "onEvent",
            &[param],
            permissions,
            host,
            cancel,
            Some(HOOK_WALL),
        )
        .await?;
        Ok(())
    }

    /// Whether the component exports declarative probes (`sbm:app/probes`
    /// with 0-arg `spec` and 1-arg `parse`).
    pub fn has_probes(&self) -> bool {
        self.methods
            .get(&(ExportKind::Probe, "spec".into()))
            .is_some_and(|m| m.params.is_empty())
            && self
                .methods
                .get(&(ExportKind::Probe, "parse".into()))
                .is_some_and(|m| m.params.len() == 1)
    }

    pub fn has_method(&self, kind: ExportKind, name: &str) -> bool {
        self.methods.contains_key(&(kind, name.to_string()))
    }

    /// Queries the component's declared probe list (`probes.spec()`) directly
    /// via WIT `Val`s without JSON roundtripping.
    pub async fn probe_spec(
        &self,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<Vec<ProbeDef>, InvokeError> {
        let answer = self
            .invoke_raw_vals(
                ExportKind::Probe,
                "spec",
                &[],
                permissions,
                host,
                cancel,
                Some(PROBE_WALL),
            )
            .await?;
        match answer {
            Some(val) => decode_probe_defs_val(&val).map_err(InvokeError::Trap),
            None => Ok(Vec::new()),
        }
    }

    /// Delivers host-collected probe payloads to `probes.parse(results)` using
    /// a zero-copy `TypedFunc` (avoiding 32-40x `Val::U8` heap amplification
    /// on probe stdout/file blobs) and the resident instance pool.
    pub async fn probe_parse(
        &self,
        results: &[ProbeResult],
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<(), InvokeError> {
        let method = self
            .methods
            .get(&(ExportKind::Probe, "parse".to_string()))
            .ok_or(InvokeError::UnknownMethod)?;
        let call = ProbeParseCall {
            index: method.index,
            results: lower_probe_results(results),
        };
        self.run_guest(call, false, permissions, host, cancel, Some(PROBE_WALL))
            .await
    }

    /// Whether the component exports `sbm:monitor/background` (`spec`, `run-watch`,
    /// `run-task`).
    pub fn has_background(&self) -> bool {
        self.methods
            .get(&(ExportKind::Background, "spec".into()))
            .is_some_and(|m| m.params.is_empty())
            && self
                .methods
                .get(&(ExportKind::Background, "runWatch".into()))
                .is_some_and(|m| m.params.len() == 1)
            && self
                .methods
                .get(&(ExportKind::Background, "runTask".into()))
                .is_some_and(|m| m.params.len() == 1)
    }

    /// Queries the component's declared background watches and scheduled tasks
    /// using a zero-capability host.
    pub async fn background_spec(
        &self,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<BackgroundSpec, InvokeError> {
        let answer = self
            .invoke_raw_vals(
                ExportKind::Background,
                "spec",
                &[],
                permissions,
                host,
                cancel,
                Some(BACKGROUND_SPEC_WALL),
            )
            .await?;
        match answer {
            Some(val) => decode_background_spec_val(&val).map_err(InvokeError::Trap),
            None => Ok(BackgroundSpec::default()),
        }
    }

    /// Runs a periodic background watch hook (`background.run-watch`).
    pub async fn background_run_watch(
        &self,
        watch_id: &str,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
        wall: Duration,
    ) -> Result<(), InvokeError> {
        self.invoke_raw_vals(
            ExportKind::Background,
            "runWatch",
            &[Val::String(watch_id.to_string())],
            permissions,
            host,
            cancel,
            Some(wall),
        )
        .await?;
        Ok(())
    }

    /// Runs a scheduled maintenance task (`background.run-task`).
    pub async fn background_run_task(
        &self,
        task_id: &str,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
        wall: Duration,
    ) -> Result<(), InvokeError> {
        self.invoke_raw_vals(
            ExportKind::Background,
            "runTask",
            &[Val::String(task_id.to_string())],
            permissions,
            host,
            cancel,
            Some(wall),
        )
        .await?;
        Ok(())
    }

    /// Invokes an exported method in a fresh sandboxed instance with memory,
    /// guest-CPU, wall-clock, and optional scope-cancellation bounds.
    ///
    /// `ExportKind::Job` runs without a fixed wall-clock cap (bounded by guest
    /// CPU time and [cancel]); `ExportKind::Hook` uses [`HOOK_WALL`];
    /// `ExportKind::Probe` uses [`PROBE_WALL`]; all other kinds use [`CALL_WALL`].
    pub async fn invoke(
        &self,
        kind: ExportKind,
        name: &str,
        args: &Value,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<Value, InvokeError> {
        let wall = match kind {
            ExportKind::Job => None,
            ExportKind::Hook => Some(HOOK_WALL),
            ExportKind::Probe => Some(PROBE_WALL),
            ExportKind::Background => Some(BACKGROUND_SPEC_WALL),
            ExportKind::Api | ExportKind::Ui => Some(CALL_WALL),
        };
        self.invoke_with_timeout(kind, name, args, permissions, host, cancel, wall).await
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn invoke_with_wall(
        &self,
        kind: ExportKind,
        name: &str,
        args: &Value,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
        wall: Duration,
    ) -> Result<Value, InvokeError> {
        self.invoke_with_timeout(kind, name, args, permissions, host, cancel, Some(wall)).await
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn invoke_with_timeout(
        &self,
        kind: ExportKind,
        name: &str,
        args: &Value,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
        wall: Option<Duration>,
    ) -> Result<Value, InvokeError> {
        let method = self
            .methods
            .get(&(kind, name.to_string()))
            .ok_or(InvokeError::UnknownMethod)?;

        let empty = serde_json::Map::new();
        let obj = match args {
            Value::Null => &empty,
            Value::Object(o) => o,
            _ => return Err(InvokeError::InvalidArguments("$: expected an object".into())),
        };
        // Lifecycle hooks ignore extra host-supplied fields so adding new event
        // metadata remains backward-compatible with older plugins.
        if kind != ExportKind::Hook
            && let Some(extra) = obj.keys().find(|k| !method.params.iter().any(|(n, _)| value::camel(n) == **k))
        {
            return Err(InvokeError::InvalidArguments(format!("$: unknown parameter {extra}")));
        }
        let params: Vec<Val> = method
            .params
            .iter()
            .map(|(n, t)| {
                let key = value::camel(n);
                value::from_json_at_param(t, obj.get(&key).unwrap_or(&Value::Null), &key)
            })
            .collect::<Result<_, _>>()
            .map_err(InvokeError::InvalidArguments)?;

        let ok_val = self
            .invoke_raw_vals(kind, name, &params, permissions, host, cancel, wall)
            .await?;
        Ok(ok_val.as_ref().map_or(Value::Null, value::to_json))
    }

    #[allow(clippy::too_many_arguments)]
    async fn invoke_raw_vals(
        &self,
        kind: ExportKind,
        name: &str,
        params: &[Val],
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
        wall: Option<Duration>,
    ) -> Result<Option<Val>, InvokeError> {
        let method = self
            .methods
            .get(&(kind, name.to_string()))
            .ok_or(InvokeError::UnknownMethod)?;
        if params.len() != method.params.len() {
            return Err(InvokeError::InvalidArguments(format!(
                "expected {} parameters, got {}",
                method.params.len(),
                params.len()
            )));
        }
        let call = ValCall {
            index: method.index,
            params,
        };
        self.run_guest(call, kind == ExportKind::Job, permissions, host, cancel, wall)
            .await
    }

    /// Runs [call] on a resident instance for the host's scope (jobs never
    /// reuse one) or a fresh instance, under the CPU budget, the optional
    /// [wall] deadline, and [cancel]. A resident instance is returned to the
    /// pool only after a successful, uncancelled call.
    async fn run_guest<C: GuestCall>(
        &self,
        call: C,
        is_job: bool,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        mut cancel: Option<watch::Receiver<bool>>,
        wall: Option<Duration>,
    ) -> Result<C::Output, InvokeError> {
        if cancel.as_ref().is_some_and(|rx| *rx.borrow()) {
            return Err(InvokeError::Cancelled);
        }

        let clock = Arc::new(Mutex::new(Clock::default()));
        let cpu_timed_out = Arc::new(AtomicBool::new(false));
        let resident_key = if is_job || self.pool.config.max_slots == 0 {
            None
        } else {
            host.resident_key().filter(|k| !k.is_empty())
        };
        let trap = TrapMap(cpu_timed_out.clone());
        let run_clock = clock.clone();
        let pool = &self.pool;
        let canonical_perms = canonical_permissions(&permissions);
        let metric_epochs = host.metric_store().map(|s| {
            let t_epoch = host.metric_target().as_deref().map_or(0, |t| s.target_epoch(t));
            let p_epoch = host.plugin_id().map_or(0, |p| s.plugin_epoch(p));
            (t_epoch, p_epoch)
        });

        let run = async move {
            let (checked_out, start_epoch) = match resident_key.as_deref() {
                Some(k) => pool.checkout(k, &canonical_perms),
                None => (None, 0),
            };
            let mut guard = ResidentGuard { pool, slot: None };
            let (mut store, instance) = if let Some(mut slot) = checked_out {
                slot.store
                    .data_mut()
                    .rebind(host, permissions, run_clock, cpu_timed_out, metric_epochs);
                slot.store.set_epoch_deadline(1);
                (slot.store, slot.instance)
            } else {
                let mut table = ResourceTable::new();
                table.set_max_capacity(MAX_RESOURCE_TABLE_ENTRIES);
                let state = StoreState {
                    host,
                    permissions,
                    is_job,
                    used_root: false,
                    wasi: WasiCtx::builder().build(),
                    table,
                    limits: StoreBudgetLimiter::default(),
                    clock: run_clock,
                    open_http_lines: 0,
                    cpu_timed_out,
                    metric_epochs,
                    epoch_activity: None,
                };
                let mut store = new_store(&self.engine, state);
                let instance = self.pre.instantiate_async(&mut store).await.map_err(|e| trap.map(e))?;
                (store, instance)
            };

            let Some(key) = resident_key else {
                return Ok::<_, InvokeError>((call.call(&mut store, instance, &trap).await, None));
            };
            let slot = guard.slot.insert(ResidentSlot {
                key,
                permissions: canonical_perms,
                store,
                instance,
                last_used: Instant::now(),
                charge: None,
            });
            let outcome = call.call(&mut slot.store, slot.instance, &trap).await;
            let slot = guard.slot.take().expect("resident slot is set above");
            Ok((outcome, Some((slot, start_epoch))))
        };

        let timed = Timed { inner: Box::pin(run), clock };
        let (outcome, clean_slot) = match (wall, cancel.as_mut()) {
            (Some(limit), Some(rx)) => tokio::select! {
                res = tokio::time::timeout(limit, timed) => res.map_err(|_| InvokeError::DeadlineExceeded)??,
                () = wait_cancelled(rx) => return Err(InvokeError::Cancelled),
            },
            (Some(limit), None) => tokio::time::timeout(limit, timed)
                .await
                .map_err(|_| InvokeError::DeadlineExceeded)??,
            (None, Some(rx)) => tokio::select! {
                res = timed => res?,
                () = wait_cancelled(rx) => return Err(InvokeError::Cancelled),
            },
            (None, None) => timed.await?,
        };

        if let Some((slot, start_epoch)) = clean_slot {
            if outcome.is_ok() && !cancel.as_ref().is_some_and(|rx| *rx.borrow()) {
                self.pool.checkin(slot, start_epoch);
            } else {
                drop(slot);
                self.pool.record_eviction();
            }
        }
        outcome
    }
}

/// Builds a [`Store`] with the shared budget limiter, call hook, and epoch
/// deadline policy.
fn new_store(engine: &Engine, state: StoreState) -> Store<StoreState> {
    let mut store = Store::new(engine, state);
    store.limiter(|s| &mut s.limits);
    store.call_hook(|mut s, hook| {
        // Host calls may await for a long time (watchers, jobs, downloads):
        // only guest execution needs epoch ticks.
        s.data_mut()
            .set_guest_running(matches!(hook, CallHook::CallingWasm | CallHook::ReturningFromHost));
        let mut clock = s.data().clock.lock().unwrap_or_else(|e| e.into_inner());
        match hook {
            CallHook::CallingHost => clock.enter_host(),
            CallHook::ReturningFromHost => clock.leave_host(),
            _ => {}
        }
        Ok(())
    });
    store.set_epoch_deadline(1);
    store.epoch_deadline_callback(|s| {
        if s.data().clock.lock().unwrap_or_else(|e| e.into_inner()).guest() > MAX_GUEST_TIME {
            s.data().cpu_timed_out.store(true, Ordering::Release);
            return Ok(UpdateDeadline::Interrupt);
        }
        Ok(UpdateDeadline::Yield(1))
    });
    store
}

/// Maps Wasmtime errors, reporting traps raised by the CPU budget as such.
struct TrapMap(Arc<AtomicBool>);

impl TrapMap {
    fn map(&self, e: wasmtime::Error) -> InvokeError {
        if self.0.load(Ordering::Acquire) {
            InvokeError::CpuLimitExceeded
        } else {
            InvokeError::Trap(format!("{e:#}"))
        }
    }
}

/// One guest export call made by [`ComponentBackend::run_guest`].
trait GuestCall: Send {
    type Output: Send;

    fn call(
        self,
        store: &mut Store<StoreState>,
        instance: Instance,
        trap: &TrapMap,
    ) -> impl Future<Output = Result<Self::Output, InvokeError>> + Send;
}

/// A dynamically typed call with lifted `Val` parameters.
struct ValCall<'p> {
    index: ComponentExportIndex,
    params: &'p [Val],
}

impl GuestCall for ValCall<'_> {
    type Output = Option<Val>;

    async fn call(self, store: &mut Store<StoreState>, instance: Instance, trap: &TrapMap) -> Result<Option<Val>, InvokeError> {
        let func = instance
            .get_func(&mut *store, self.index)
            .ok_or(InvokeError::UnknownMethod)?;
        let mut results = [Val::Bool(false)];
        func.call_async(&mut *store, self.params, &mut results)
            .await
            .map_err(|e| trap.map(e))?;
        let [answer] = results;
        match answer {
            Val::Result(Ok(v)) => Ok(v.map(|b| *b)),
            Val::Result(Err(Some(e))) => Err(InvokeError::App(decode_app_error(&e))),
            _ => Err(InvokeError::Trap("not a result".into())),
        }
    }
}

/// `probes.parse(results)` through a `TypedFunc`.
struct ProbeParseCall<'r> {
    index: ComponentExportIndex,
    results: Vec<TypedProbeResult<'r>>,
}

impl GuestCall for ProbeParseCall<'_> {
    type Output = ();

    async fn call(self, store: &mut Store<StoreState>, instance: Instance, trap: &TrapMap) -> Result<(), InvokeError> {
        let func = instance
            .get_typed_func::<(&[TypedProbeResult<'_>],), (Result<(), AppError>,)>(&mut *store, self.index)
            .map_err(|e| trap.map(e))?;
        let (res,) = func
            .call_async(&mut *store, (self.results.as_slice(),))
            .await
            .map_err(|e| trap.map(e))?;
        res.map_err(InvokeError::App)
    }
}

/// Resolves only when [rx] explicitly transitions to `true`.
///
/// If the sender is dropped (`Err(RecvError)`), this pends forever instead of
/// misclassifying a dropped handle as an explicit cancellation.
pub async fn wait_cancelled(rx: &mut watch::Receiver<bool>) {
    loop {
        if *rx.borrow() {
            return;
        }
        if rx.changed().await.is_err() {
            std::future::pending::<()>().await;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use wasmtime::ResourceLimiter;

    #[test]
    fn store_budget_limiter_enforces_combined_memory_and_table_caps() {
        let mut lim = StoreBudgetLimiter::new(1024, 100, 4);
        // First memory grows to 600 bytes -> allowed.
        assert!(lim.memory_growing(0, 600, None).unwrap());
        // Second memory grows to 500 bytes -> combined 1100 > 1024 -> denied.
        assert!(!lim.memory_growing(0, 500, None).unwrap());
        // Second memory grows to 424 bytes -> combined 1024 == 1024 -> allowed.
        assert!(lim.memory_growing(0, 424, None).unwrap());
        // Growing first memory further by 1 byte -> denied.
        assert!(!lim.memory_growing(600, 601, None).unwrap());

        // Table elements share a combined cap.
        assert!(lim.table_growing(0, 60, None).unwrap());
        assert!(!lim.table_growing(0, 41, None).unwrap());
        assert!(lim.table_growing(0, 40, None).unwrap());

        // Instance cap is exposed to Wasmtime.
        assert_eq!(lim.instances(), 4);

        // `maximum` rejection and grow_failed rollback keep totals accurate.
        let mut lim2 = StoreBudgetLimiter::new(1024, 100, 4);
        assert!(!lim2.memory_growing(0, 200, Some(100)).unwrap());
        assert_eq!(lim2.total_memory(), 0);
        assert!(lim2.memory_growing(0, 500, Some(1024)).unwrap());
        assert_eq!(lim2.total_memory(), 500);
        lim2.memory_grow_failed(wasmtime::Error::msg("oom")).unwrap();
        assert_eq!(lim2.total_memory(), 0);

        assert!(!lim2.table_growing(0, 50, Some(10)).unwrap());
        assert_eq!(lim2.total_table_elements(), 0);
        assert!(lim2.table_growing(0, 50, Some(100)).unwrap());
        assert_eq!(lim2.total_table_elements(), 50);
        lim2.table_grow_failed(wasmtime::Error::msg("table oom")).unwrap();
        assert_eq!(lim2.total_table_elements(), 0);
    }
}
