//! Flutter Rust Bridge bindings for the unified WebAssembly Component Model
//! plugin runtime (`sbm_app_runtime`).

use std::path::PathBuf;
use std::sync::{Arc, OnceLock};
use std::time::Duration;

use async_trait::async_trait;
use flutter_rust_bridge::{frb, DartFnFuture};
use sbm_app_runtime::background::{TaskCadence, TaskSchedule};
use sbm_app_runtime::engine::shared_engine;
use sbm_app_runtime::hooks::{HookEvent, HookKind, ServerEvent};
use sbm_app_runtime::manager::{
    InvokeFailure, ManagerError, PackagePreview, PluginEvent, PluginManager, PluginSnapshot,
};
use sbm_app_runtime::metrics::{MetricSample, MetricStore, MetricValue, SeriesPoint};
use sbm_app_runtime::package::PackageError;
use sbm_app_runtime::probes::{
    CompiledSshBatch, MAX_CMD_OUTPUT_BYTES, MIN_PROBE_TIMEOUT_MS, ProbeCmdOutput, ProbePayload,
    ProbePlan, ProbeSource, compile_ssh_batch, monotonic_ms, parse_ssh_batch_output,
    read_files_local,
};
use sbm_app_runtime::runtime::{
    wit, AppError, AppHost, ExecOutput, ExportKind, ExportedMethod, InvokeError, StoreEntry,
    StoreUsage,
};
use sbm_app_runtime::ui::{
    parse_ui_action_result, parse_ui_action_result_str, parse_ui_spec, parse_ui_spec_str,
    parse_ui_tree, parse_ui_tree_str, validate_spec_metric_permissions,
    validate_tree_metric_permissions,
};
use tokio::sync::{broadcast, watch, Mutex};

const DEV_WATCH_INTERVAL: Duration = Duration::from_millis(600);

struct RuntimeSlot {
    manager: Arc<PluginManager>,
    _watcher_stop: watch::Sender<bool>,
}

static RUNTIME: OnceLock<Mutex<Option<RuntimeSlot>>> = OnceLock::new();
static SHARED_METRICS: OnceLock<Arc<MetricStore>> = OnceLock::new();

fn slot_lock() -> &'static Mutex<Option<RuntimeSlot>> {
    RUNTIME.get_or_init(|| Mutex::new(None))
}

fn shared_metrics() -> Arc<MetricStore> {
    SHARED_METRICS
        .get_or_init(|| Arc::new(MetricStore::new()))
        .clone()
}

async fn get_manager() -> Result<Arc<PluginManager>, PluginBridgeError> {
    let guard = slot_lock().lock().await;
    guard
        .as_ref()
        .map(|s| s.manager.clone())
        .ok_or(PluginBridgeError::NotInitialized)
}

/// Typed FFI error enum so Dart branches exhaustively without string matching.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PluginBridgeError {
    NotInitialized,
    PackageTooLarge,
    InvalidArchive { detail: String },
    UnsafePath { path: String },
    DuplicateEntry { path: String },
    MissingFile { name: String },
    InvalidManifest { detail: String },
    UnsupportedKind { kind: String },
    UnsupportedApi { version: u32 },
    BadSignature,
    ReservedPublisher,
    PublisherChanged,
    IdMismatch { expected: String, actual: String },
    CompileFailed { detail: String },
    NotFound { id: String },
    Disabled { id: String },
    UnknownMethod { method: String },
    InvalidArguments { detail: String },
    PermissionDenied { permission: String },
    AppError { code: String, message: String },
    Trap { detail: String },
    DeadlineExceeded,
    Cancelled,
    InvalidUiTree { detail: String },
    PermissionsChanged,
    Superseded { id: String },
    Io { detail: String },
}

impl From<PackageError> for PluginBridgeError {
    fn from(e: PackageError) -> Self {
        match e {
            PackageError::TooLarge => Self::PackageTooLarge,
            PackageError::InvalidArchive(detail) => Self::InvalidArchive { detail },
            PackageError::UnsafePath(path) => Self::UnsafePath { path },
            PackageError::DuplicateEntry(path) => Self::DuplicateEntry { path },
            PackageError::MissingFile(name) => Self::MissingFile { name: name.to_string() },
            PackageError::InvalidManifest(detail) => Self::InvalidManifest { detail },
            PackageError::UnsupportedKind(kind) => Self::UnsupportedKind { kind },
            PackageError::UnsupportedHost(host) => Self::InvalidManifest {
                detail: format!("package does not support host `{host}`"),
            },
            PackageError::UnsupportedApi(version) => Self::UnsupportedApi { version },
            PackageError::BadSignature => Self::BadSignature,
            PackageError::ReservedPublisher => Self::ReservedPublisher,
            PackageError::Io(e) => Self::Io { detail: e.to_string() },
        }
    }
}

impl From<ManagerError> for PluginBridgeError {
    fn from(e: ManagerError) -> Self {
        match e {
            ManagerError::Package(p) => p.into(),
            ManagerError::Compile(detail) => Self::CompileFailed { detail },
            ManagerError::NotFound(id) => Self::NotFound { id },
            ManagerError::Disabled(id) => Self::Disabled { id },
            ManagerError::IdMismatch { expected, actual } => Self::IdMismatch { expected, actual },
            ManagerError::PublisherChanged => Self::PublisherChanged,
            ManagerError::PermissionsChanged => Self::PermissionsChanged,
            ManagerError::Superseded(id) => Self::Superseded { id },
            ManagerError::Io(e) => Self::Io { detail: e.to_string() },
        }
    }
}

impl From<InvokeFailure> for PluginBridgeError {
    fn from(f: InvokeFailure) -> Self {
        match f {
            InvokeFailure::Manager(m) => m.into(),
            InvokeFailure::Invoke(i) => match i {
                InvokeError::UnknownMethod => Self::UnknownMethod { method: String::new() },
                InvokeError::InvalidArguments(detail) => Self::InvalidArguments { detail },
                InvokeError::App(AppError::PermissionDenied(permission)) => {
                    Self::PermissionDenied { permission }
                }
                InvokeError::App(app_err) => {
                    let (code, message) = InvokeError::app_error_code(&app_err);
                    Self::AppError { code: code.to_string(), message }
                }
                InvokeError::Trap(detail) => Self::Trap { detail },
                InvokeError::CpuLimitExceeded | InvokeError::DeadlineExceeded => {
                    Self::DeadlineExceeded
                }
                InvokeError::Cancelled => Self::Cancelled,
            },
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PluginExportKind {
    Api,
    Job,
    Ui,
    Hook,
    Probe,
    Background,
}

impl From<ExportKind> for PluginExportKind {
    fn from(k: ExportKind) -> Self {
        match k {
            ExportKind::Api => Self::Api,
            ExportKind::Job => Self::Job,
            ExportKind::Ui => Self::Ui,
            ExportKind::Hook => Self::Hook,
            ExportKind::Probe => Self::Probe,
            ExportKind::Background => Self::Background,
        }
    }
}

impl From<PluginExportKind> for ExportKind {
    fn from(k: PluginExportKind) -> Self {
        match k {
            PluginExportKind::Api => Self::Api,
            PluginExportKind::Job => Self::Job,
            PluginExportKind::Ui => Self::Ui,
            PluginExportKind::Hook => Self::Hook,
            PluginExportKind::Probe => Self::Probe,
            PluginExportKind::Background => Self::Background,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginMethodInfo {
    pub kind: PluginExportKind,
    pub name: String,
    pub params: Vec<String>,
}

impl From<ExportedMethod> for PluginMethodInfo {
    fn from(m: ExportedMethod) -> Self {
        Self { kind: m.kind.into(), name: m.name, params: m.params }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginPreview {
    pub id: String,
    pub version: String,
    pub title: String,
    pub description: Option<String>,
    pub glyph: String,
    pub tone: String,
    pub permissions: Vec<String>,
    pub os: Vec<String>,
    pub card_slot: Option<String>,
    pub signer: Option<String>,
    pub has_web_ui: bool,
}

impl From<PackagePreview> for PluginPreview {
    fn from(p: PackagePreview) -> Self {
        Self {
            id: p.id,
            version: p.version,
            title: p.title,
            description: p.description,
            glyph: p.glyph,
            tone: p.tone,
            permissions: p.permissions,
            os: p.os,
            card_slot: p.card_slot,
            signer: p.signer,
            has_web_ui: p.has_web_ui,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PluginHookKind {
    ServerConnected,
    ServerStatus,
}

impl From<HookKind> for PluginHookKind {
    fn from(k: HookKind) -> Self {
        match k {
            HookKind::ServerConnected => Self::ServerConnected,
            HookKind::ServerStatus => Self::ServerStatus,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PluginHookEvent {
    ServerConnected { server_id: String, transport: String },
    ServerStatus { server_id: String, transport: String },
}

impl From<PluginHookEvent> for HookEvent {
    fn from(e: PluginHookEvent) -> Self {
        match e {
            PluginHookEvent::ServerConnected { server_id, transport } => {
                Self::ServerConnected(ServerEvent { server_id, transport })
            }
            PluginHookEvent::ServerStatus { server_id, transport } => {
                Self::ServerStatus(ServerEvent { server_id, transport })
            }
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PluginScheduleCadence {
    Weekly { weekday: u8, hour: u8, minute: u8 },
    Monthly { day: u8, hour: u8, minute: u8 },
}

impl From<TaskCadence> for PluginScheduleCadence {
    fn from(c: TaskCadence) -> Self {
        match c {
            TaskCadence::Weekly { weekday, hour, minute } => Self::Weekly { weekday, hour, minute },
            TaskCadence::Monthly { day, hour, minute } => Self::Monthly { day, hour, minute },
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginInfo {
    pub id: String,
    pub version: String,
    pub title: String,
    pub description: Option<String>,
    pub glyph: String,
    pub tone: String,
    pub permissions: Vec<String>,
    pub os: Vec<String>,
    pub card_slot: Option<String>,
    pub approved_permissions: Vec<String>,
    pub pending_permissions: Vec<String>,
    pub signer: Option<String>,
    pub wasm_digest: String,
    pub generation: u64,
    pub enabled: bool,
    pub is_dev: bool,
    pub has_native_ui: bool,
    pub has_server_card: bool,
    pub has_probes: bool,
    pub has_hooks: bool,
    pub subscribed_hooks: Vec<PluginHookKind>,
    pub has_web_ui: bool,
    pub methods: Vec<PluginMethodInfo>,
    pub source_path: String,
}

impl From<PluginSnapshot> for PluginInfo {
    fn from(s: PluginSnapshot) -> Self {
        Self {
            id: s.id,
            version: s.version,
            title: s.title,
            description: s.description,
            glyph: s.glyph,
            tone: s.tone,
            permissions: s.permissions,
            os: s.os,
            card_slot: s.card_slot,
            approved_permissions: s.approved_permissions,
            pending_permissions: s.pending_permissions,
            signer: s.signer,
            wasm_digest: s.wasm_digest,
            generation: s.generation,
            enabled: s.enabled,
            is_dev: s.is_dev,
            has_native_ui: s.has_native_ui,
            has_server_card: s.has_server_card,
            has_probes: s.has_probes,
            has_hooks: s.has_hooks,
            subscribed_hooks: s.subscribed_hooks.into_iter().map(Into::into).collect(),
            has_web_ui: s.has_web_ui,
            methods: s.methods.into_iter().map(Into::into).collect(),
            source_path: s.source_path,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PluginWatchEvent {
    Installed { id: String, generation: u64 },
    Reloaded { id: String, generation: u64 },
    ReloadFailed { id: String, reason: String },
    PermissionsChanged { id: String, pending: Vec<String> },
    Toggled { id: String, enabled: bool },
    Removed { id: String },
}

impl From<PluginEvent> for PluginWatchEvent {
    fn from(e: PluginEvent) -> Self {
        match e {
            PluginEvent::Installed { id, generation } => Self::Installed { id, generation },
            PluginEvent::Reloaded { id, generation } => Self::Reloaded { id, generation },
            PluginEvent::ReloadFailed { id, reason } => Self::ReloadFailed { id, reason },
            PluginEvent::PermissionsChanged { id, pending } => Self::PermissionsChanged { id, pending },
            PluginEvent::Toggled { id, enabled } => Self::Toggled { id, enabled },
            PluginEvent::Removed { id } => Self::Removed { id },
        }
    }
}

/// Lifecycle event cursor held by Dart; call [`close`] before disposing so any
/// in-flight [`next_event`] future wakes immediately without leaking tasks.
#[frb(opaque)]
pub struct PluginEventCursor {
    rx: Mutex<broadcast::Receiver<PluginEvent>>,
    closed: watch::Sender<bool>,
}

impl PluginEventCursor {
    /// Signals any awaiting [`next_event`] call to terminate immediately.
    #[frb(sync)]
    pub fn close(&self) {
        let _ = self.closed.send(true);
    }

    /// Awaits the next plugin lifecycle or hot-reload event; returns `None` when closed.
    pub async fn next_event(&self) -> Option<PluginWatchEvent> {
        let mut closed_rx = self.closed.subscribe();
        if *closed_rx.borrow() {
            return None;
        }
        let mut rx = self.rx.lock().await;
        loop {
            tokio::select! {
                _ = closed_rx.changed() => return None,
                msg = rx.recv() => match msg {
                    Ok(ev) => return Some(ev.into()),
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(broadcast::error::RecvError::Closed) => return None,
                }
            }
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PluginLogLevel {
    Debug,
    Info,
    Warn,
    Error,
}

impl From<wit::sbm::app::host::Level> for PluginLogLevel {
    fn from(l: wit::sbm::app::host::Level) -> Self {
        match l {
            wit::sbm::app::host::Level::Debug => Self::Debug,
            wit::sbm::app::host::Level::Info => Self::Info,
            wit::sbm::app::host::Level::Warn => Self::Warn,
            wit::sbm::app::host::Level::Error => Self::Error,
        }
    }
}

/// Cooperative cancellation handle passed into [`plugin_invoke_cancellable`].
#[frb(opaque)]
pub struct PluginCancelToken {
    tx: watch::Sender<bool>,
}

impl PluginCancelToken {
    /// Signals any in-flight or future invocation bound to this token to cancel
    /// immediately, retaining `true` even before any receiver subscribes.
    #[frb(sync)]
    pub fn cancel(&self) {
        self.tx.send_replace(true);
    }

    #[frb(sync)]
    pub fn is_cancelled(&self) -> bool {
        *self.tx.borrow()
    }
}

/// Allocates a fresh cancellation token for [`plugin_invoke_cancellable`].
#[frb(sync)]
pub fn plugin_cancel_token() -> PluginCancelToken {
    let (tx, _) = watch::channel(false);
    PluginCancelToken { tx }
}

/// Single key-value entry returned by `sbm:app/store.list-entries`.
#[derive(Debug, Clone)]
pub struct PluginStoreEntry {
    pub key: String,
    pub value: Vec<u8>,
    pub updated_at_ms: u64,
    pub expires_at_ms: Option<u64>,
}

/// Host call forwarded from a Wasm plugin to the Flutter host layer.
#[derive(Debug, Clone)]
pub enum PluginHostCall {
    Log { level: PluginLogLevel, message: String },
    Exec { script: String, stdin: Option<Vec<u8>> },
    ExecRoot { script: String },
    JobLine { text: String },
    JobRun { script: String },
    JobRunRoot { script: String },
    StoreGet { bucket: String, key: String },
    StoreSet { bucket: String, key: String, value: Vec<u8>, ttl_secs: Option<u32> },
    StoreDelete { bucket: String, key: String },
    StoreClearBucket { bucket: String },
    StoreList { bucket: String, prefix: Option<String>, limit: u32 },
    StoreUsage,
    HttpFetch {
        method: String,
        url: String,
        headers: Vec<(String, String)>,
        body: Option<Vec<u8>>,
        timeout_secs: u32,
    },
    ScheduleList,
    ScheduleSet {
        task_id: String,
        cadence: Option<PluginScheduleCadence>,
    },
    ScheduleRunNow {
        task_id: String,
    },
}

/// Typed reply returned by Dart for a [`PluginHostCall`].
#[derive(Debug, Clone)]
pub enum PluginHostReply {
    Unit,
    Exec { status: i32, stdout: Vec<u8>, stderr: Vec<u8> },
    ExitCode { status: i32 },
    Text { value: String },
    OptionalBytes { value: Option<Vec<u8>> },
    Count { value: u64 },
    StoreEntries { entries: Vec<PluginStoreEntry> },
    StoreUsage { used_bytes: u64, max_bytes: u64 },
    HttpResponse { status: u16, body: Vec<u8> },
    DeadlineExceeded,
    Cancelled,
    PermissionDenied { detail: String },
    FailedPrecondition { detail: String },
    ResourceExhausted { detail: String },
    Unimplemented { detail: String },
    Unavailable { detail: String },
    InvalidArgument { detail: String },
    Internal { detail: String },
}

#[derive(Debug, Clone)]
pub struct PluginInvokeRequest {
    pub plugin_id: String,
    pub kind: PluginExportKind,
    pub method: String,
    pub args_json: String,
    /// Optional isolation scope (e.g. server ID + target fingerprint) enabling
    /// resident Wasmtime instance reuse across calls targeting the same server.
    pub scope: Option<String>,
    /// Optional canonical target server ID used to partition `sbm:app/metrics`.
    pub target_id: Option<String>,
    /// Optional BCP 47 UI locale tag returned by `sbm:app/host.locale`.
    pub locale: Option<String>,
}

type HostCallback = dyn Fn(PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync;

#[frb(ignore)]
struct DartHostBridge {
    callback: Arc<HostCallback>,
    plugin_id: String,
    scope: Option<String>,
    target_id: Option<String>,
    locale: Option<String>,
    metrics: Arc<MetricStore>,
}

fn reply_err(r: PluginHostReply) -> AppError {
    match r {
        PluginHostReply::DeadlineExceeded => AppError::DeadlineExceeded,
        PluginHostReply::Cancelled => AppError::Cancelled,
        PluginHostReply::PermissionDenied { detail } => AppError::PermissionDenied(detail),
        PluginHostReply::FailedPrecondition { detail } => AppError::FailedPrecondition(detail),
        PluginHostReply::ResourceExhausted { detail } => AppError::ResourceExhausted(detail),
        PluginHostReply::Unimplemented { detail } => AppError::Unimplemented(detail),
        PluginHostReply::Unavailable { detail } => AppError::Unavailable(detail),
        PluginHostReply::InvalidArgument { detail } => AppError::InvalidArgument(detail),
        PluginHostReply::Internal { detail } => AppError::Internal(detail),
        _ => AppError::Internal("unexpected host reply".into()),
    }
}

async fn host_store_get(
    callback: &HostCallback,
    bucket: String,
    key: String,
) -> Result<Option<Vec<u8>>, AppError> {
    match (callback)(PluginHostCall::StoreGet { bucket, key }).await {
        PluginHostReply::OptionalBytes { value } => Ok(value),
        other => Err(reply_err(other)),
    }
}

async fn host_store_set(
    callback: &HostCallback,
    bucket: String,
    key: String,
    value: Vec<u8>,
    ttl_secs: Option<u32>,
) -> Result<(), AppError> {
    match (callback)(PluginHostCall::StoreSet { bucket, key, value, ttl_secs }).await {
        PluginHostReply::Unit => Ok(()),
        other => Err(reply_err(other)),
    }
}

async fn host_store_delete(
    callback: &HostCallback,
    bucket: String,
    key: String,
) -> Result<(), AppError> {
    match (callback)(PluginHostCall::StoreDelete { bucket, key }).await {
        PluginHostReply::Unit => Ok(()),
        other => Err(reply_err(other)),
    }
}

async fn host_store_clear_bucket(
    callback: &HostCallback,
    bucket: String,
) -> Result<u64, AppError> {
    match (callback)(PluginHostCall::StoreClearBucket { bucket }).await {
        PluginHostReply::Count { value } => Ok(value),
        other => Err(reply_err(other)),
    }
}

async fn host_store_list(
    callback: &HostCallback,
    bucket: String,
    prefix: Option<String>,
    limit: u32,
) -> Result<Vec<StoreEntry>, AppError> {
    match (callback)(PluginHostCall::StoreList { bucket, prefix, limit }).await {
        PluginHostReply::StoreEntries { entries } => Ok(entries
            .into_iter()
            .map(|e| StoreEntry {
                key: e.key,
                value: e.value,
                updated_at_ms: e.updated_at_ms,
                expires_at_ms: e.expires_at_ms,
            })
            .collect()),
        other => Err(reply_err(other)),
    }
}

async fn host_store_usage(callback: &HostCallback) -> Result<StoreUsage, AppError> {
    match (callback)(PluginHostCall::StoreUsage).await {
        PluginHostReply::StoreUsage { used_bytes, max_bytes } => {
            Ok(StoreUsage { used_bytes, max_bytes })
        }
        other => Err(reply_err(other)),
    }
}

#[async_trait]
impl AppHost for DartHostBridge {
    fn resident_key(&self) -> Option<String> {
        self.scope.clone()
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(self.plugin_id.as_str())
    }

    fn metric_target(&self) -> Option<String> {
        self.target_id.clone()
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn log(&self, level: wit::sbm::app::host::Level, message: String) {
        let _ = (self.callback)(PluginHostCall::Log { level: level.into(), message }).await;
    }

    fn locale(&self) -> String {
        self.locale
            .as_deref()
            .filter(|s| !s.trim().is_empty())
            .unwrap_or("en")
            .to_string()
    }

    async fn exec(&self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        match (self.callback)(PluginHostCall::Exec { script, stdin }).await {
            PluginHostReply::Exec { status, stdout, stderr } => Ok(ExecOutput { status, stdout, stderr }),
            other => Err(reply_err(other)),
        }
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        match (self.callback)(PluginHostCall::ExecRoot { script }).await {
            PluginHostReply::Exec { status, stdout, stderr } => Ok(ExecOutput { status, stdout, stderr }),
            other => Err(reply_err(other)),
        }
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        host_store_get(self.callback.as_ref(), bucket, key).await
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        host_store_set(self.callback.as_ref(), bucket, key, value, ttl_secs).await
    }

    async fn store_delete(&self, bucket: String, key: String) -> Result<(), AppError> {
        host_store_delete(self.callback.as_ref(), bucket, key).await
    }

    async fn store_clear_bucket(&self, bucket: String) -> Result<u64, AppError> {
        host_store_clear_bucket(self.callback.as_ref(), bucket).await
    }

    async fn store_list(
        &self,
        bucket: String,
        prefix: Option<String>,
        limit: u32,
    ) -> Result<Vec<StoreEntry>, AppError> {
        host_store_list(self.callback.as_ref(), bucket, prefix, limit).await
    }

    async fn store_usage(&self) -> Result<StoreUsage, AppError> {
        host_store_usage(self.callback.as_ref()).await
    }

    async fn http_fetch(
        &self,
        req: wit::sbm::app::http::Request,
    ) -> Result<wit::sbm::app::http::Response, AppError> {
        match (self.callback)(PluginHostCall::HttpFetch {
            method: req.method,
            url: req.url,
            headers: req.headers,
            body: req.body,
            timeout_secs: req.timeout_secs,
        })
        .await
        {
            PluginHostReply::HttpResponse { status, body } => {
                Ok(wit::sbm::app::http::Response { status, body })
            }
            other => Err(reply_err(other)),
        }
    }

    async fn job_line(&self, text: String) {
        let _ = (self.callback)(PluginHostCall::JobLine { text }).await;
    }

    async fn job_run(&self, script: String) -> Result<i32, AppError> {
        match (self.callback)(PluginHostCall::JobRun { script }).await {
            PluginHostReply::ExitCode { status } => Ok(status),
            other => Err(reply_err(other)),
        }
    }

    async fn job_run_root(&self, script: String) -> Result<i32, AppError> {
        match (self.callback)(PluginHostCall::JobRunRoot { script }).await {
            PluginHostReply::ExitCode { status } => Ok(status),
            other => Err(reply_err(other)),
        }
    }

    async fn schedule_list(&self) -> Result<Vec<TaskSchedule>, AppError> {
        match (self.callback)(PluginHostCall::ScheduleList).await {
            PluginHostReply::Text { value } => serde_json::from_str(&value)
                .map_err(|e| AppError::Internal(format!("invalid schedule payload: {e}"))),
            other => Err(reply_err(other)),
        }
    }

    async fn schedule_set(
        &self,
        task_id: String,
        cadence: Option<TaskCadence>,
    ) -> Result<Vec<TaskSchedule>, AppError> {
        match (self.callback)(PluginHostCall::ScheduleSet {
            task_id,
            cadence: cadence.map(Into::into),
        })
        .await
        {
            PluginHostReply::Text { value } => serde_json::from_str(&value)
                .map_err(|e| AppError::Internal(format!("invalid schedule payload: {e}"))),
            other => Err(reply_err(other)),
        }
    }

    async fn schedule_run_now(&self, task_id: String) -> Result<(), AppError> {
        match (self.callback)(PluginHostCall::ScheduleRunNow { task_id }).await {
            PluginHostReply::Unit => Ok(()),
            other => Err(reply_err(other)),
        }
    }
}

/// Initializes the global plugin manager rooted at [root_dir] and starts the
/// local dev-directory hot-reload watcher. Safe to call repeatedly.
pub async fn plugin_init(root_dir: String) -> Result<(), PluginBridgeError> {
    let mut guard = slot_lock().lock().await;
    if guard.is_some() {
        return Ok(());
    }
    let root = PathBuf::from(root_dir);
    let metrics = shared_metrics();
    let mgr = tokio::task::spawn_blocking(move || {
        PluginManager::with_engine_and_metrics(root, shared_engine().clone(), metrics)
    })
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    let mgr = Arc::new(mgr);
    let watcher_stop = mgr.spawn_dev_watcher(DEV_WATCH_INTERVAL);
    *guard = Some(RuntimeSlot { manager: mgr, _watcher_stop: watcher_stop });
    Ok(())
}

/// Subscribes to plugin installation, hot-reload, permission, toggle, and removal events.
pub async fn plugin_subscribe_events() -> Result<PluginEventCursor, PluginBridgeError> {
    let mgr = get_manager().await?;
    let (closed, _) = watch::channel(false);
    Ok(PluginEventCursor { rx: Mutex::new(mgr.subscribe()), closed })
}

/// Inspects a `.fsba` package without installing or compiling it.
pub async fn plugin_inspect_fsba(bytes: Vec<u8>, locale: String) -> Result<PluginPreview, PluginBridgeError> {
    let preview = tokio::task::spawn_blocking(move || PluginManager::inspect_fsba(&bytes, &locale))
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    Ok(preview.into())
}

/// Inspects a local dev directory without mounting or compiling it.
pub async fn plugin_inspect_dev_dir(dir: String, locale: String) -> Result<PluginPreview, PluginBridgeError> {
    let preview = tokio::task::spawn_blocking(move || PluginManager::inspect_dev_dir(&PathBuf::from(dir), &locale))
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    Ok(preview.into())
}

/// Installs or atomically upgrades a `.fsba` plugin package.
pub async fn plugin_install_fsba(
    bytes: Vec<u8>,
    locale: String,
    approve_permissions: bool,
    reviewed_permissions: Option<Vec<String>>,
    pre_approved_permissions: Option<Vec<String>>,
    initial_enabled: Option<bool>,
) -> Result<PluginInfo, PluginBridgeError> {
    let mgr = get_manager().await?;
    let mgr_install = mgr.clone();
    let loc = locale.clone();
    let snap = tokio::task::spawn_blocking(move || {
        mgr_install.install_fsba_with_grants(
            &bytes,
            &loc,
            approve_permissions,
            reviewed_permissions.as_deref(),
            pre_approved_permissions.as_deref(),
            initial_enabled,
        )
    })
    .await
    .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    if snap.has_hooks {
        mgr.hydrate_hooks().await;
        if let Some(updated) = mgr.get(&snap.id, &locale) {
            return Ok(updated.into());
        }
    }
    Ok(snap.into())
}

/// Mounts a local development directory (`manifest.json` + `backend.wasm`)
/// with automatic hot reload on file changes.
pub async fn plugin_mount_dev_dir(
    dir: String,
    locale: String,
    approve_permissions: bool,
    reviewed_permissions: Option<Vec<String>>,
) -> Result<PluginInfo, PluginBridgeError> {
    let mgr = get_manager().await?;
    let mgr_mount = mgr.clone();
    let loc = locale.clone();
    let snap = tokio::task::spawn_blocking(move || {
        mgr_mount.mount_dev_dir_checked(
            PathBuf::from(dir),
            &loc,
            approve_permissions,
            reviewed_permissions.as_deref(),
        )
    })
    .await
    .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    if snap.has_hooks {
        mgr.hydrate_hooks().await;
        if let Some(updated) = mgr.get(&snap.id, &locale) {
            return Ok(updated.into());
        }
    }
    Ok(snap.into())
}

/// Atomically reloads [id] from disk; keeps the previous generation active if
/// compilation or validation fails and never silently grants new permissions.
pub async fn plugin_reload(id: String, locale: String) -> Result<PluginInfo, PluginBridgeError> {
    let mgr = get_manager().await?;
    let mgr_reload = mgr.clone();
    let loc = locale.clone();
    let snap = tokio::task::spawn_blocking(move || mgr_reload.reload(&id, &loc))
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    if snap.has_hooks {
        mgr.hydrate_hooks().await;
        if let Some(updated) = mgr.get(&snap.id, &locale) {
            return Ok(updated.into());
        }
    }
    Ok(snap.into())
}

/// Explicitly approves permissions for [id], rejecting if the manifest changed
/// since [expected_permissions] was reviewed by the user.
pub async fn plugin_approve_permissions(
    id: String,
    locale: String,
    expected_permissions: Option<Vec<String>>,
) -> Result<PluginInfo, PluginBridgeError> {
    let mgr = get_manager().await?;
    let snap = tokio::task::spawn_blocking(move || {
        mgr.approve_permissions_checked(&id, expected_permissions.as_deref(), &locale)
    })
    .await
    .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    Ok(snap.into())
}

pub async fn plugin_set_enabled(id: String, enabled: bool) -> Result<(), PluginBridgeError> {
    let mgr = get_manager().await?;
    tokio::task::spawn_blocking(move || mgr.set_enabled(&id, enabled))
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    Ok(())
}

pub async fn plugin_remove(id: String) -> Result<(), PluginBridgeError> {
    let mgr = get_manager().await?;
    tokio::task::spawn_blocking(move || mgr.remove(&id))
        .await
        .map_err(|e| PluginBridgeError::Io { detail: e.to_string() })??;
    Ok(())
}

pub async fn plugin_list(locale: String) -> Result<Vec<PluginInfo>, PluginBridgeError> {
    let mgr = get_manager().await?;
    mgr.hydrate_hooks().await;
    Ok(mgr.list(&locale).into_iter().map(Into::into).collect())
}

/// Returns true if [id] is loaded OR tracked as any unresolved registry record.
///
/// Used by bundled seeders to distinguish genuinely fresh installations from
/// recoveries of existing pre-ledger records so prior permission revocations
/// are never overwritten with silent auto-approval.
pub async fn plugin_has_known_id(id: String) -> Result<bool, PluginBridgeError> {
    let mgr = get_manager().await?;
    Ok(mgr.has_known_id(&id))
}

/// Returns true if [id] is loaded OR tracked as an unresolved local dev mount
/// (e.g. a temporarily unmounted dev directory), preventing bundled seeders
/// from clobbering user dev mounts while still allowing recovery of broken or
/// WIT-incompatible installed `.fsba` archives.
pub async fn plugin_has_live_or_unresolved_dev(id: String) -> Result<bool, PluginBridgeError> {
    let mgr = get_manager().await?;
    Ok(mgr.has_live_or_unresolved_dev(&id))
}

async fn invoke_inner(
    req: PluginInvokeRequest,
    cancel: Option<watch::Receiver<bool>>,
    host_call: impl Fn(PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<String, PluginBridgeError> {
    let mgr = get_manager().await?;
    let args: serde_json::Value = if req.args_json.trim().is_empty() {
        serde_json::json!({})
    } else {
        serde_json::from_str(&req.args_json)
            .map_err(|e| PluginBridgeError::InvalidArguments { detail: e.to_string() })?
    };
    let host: Arc<dyn AppHost> = Arc::new(DartHostBridge {
        callback: Arc::new(host_call),
        plugin_id: req.plugin_id.clone(),
        scope: req.scope.clone(),
        target_id: req.target_id.clone(),
        locale: req.locale.clone(),
        metrics: mgr.metrics(),
    });
    let val = mgr
        .invoke_cancellable(&req.plugin_id, req.kind.into(), &req.method, &args, host, cancel)
        .await
        .map_err(|err| match err {
            InvokeFailure::Invoke(InvokeError::UnknownMethod) => {
                PluginBridgeError::UnknownMethod { method: req.method.clone() }
            }
            other => other.into(),
        })?;
    if req.kind == PluginExportKind::Ui {
        let has_status = mgr.has_approved_permission(&req.plugin_id, "status");
        let canonical = match req.method.as_str() {
            "spec" => {
                let spec = match &val {
                    serde_json::Value::String(s) => parse_ui_spec_str(s),
                    other => parse_ui_spec(other),
                }
                .map_err(|detail| PluginBridgeError::InvalidUiTree { detail })?;
                validate_spec_metric_permissions(&spec, &req.plugin_id, has_status)
                    .map_err(|_| PluginBridgeError::PermissionDenied { permission: "status".into() })?;
                serde_json::to_string(&spec)
                    .map_err(|e| PluginBridgeError::InvalidUiTree { detail: e.to_string() })?
            }
            "action" => {
                let res = match &val {
                    serde_json::Value::String(s) => parse_ui_action_result_str(s),
                    other => parse_ui_action_result(other),
                }
                .map_err(|detail| PluginBridgeError::InvalidUiTree { detail })?;
                serde_json::to_string(&res)
                    .map_err(|e| PluginBridgeError::InvalidUiTree { detail: e.to_string() })?
            }
            "card" => {
                let tree = match &val {
                    serde_json::Value::String(s) => parse_ui_tree_str(s),
                    other => parse_ui_tree(other),
                }
                .map_err(|detail| PluginBridgeError::InvalidUiTree { detail })?;
                validate_tree_metric_permissions(&tree, &req.plugin_id, has_status)
                    .map_err(|_| PluginBridgeError::PermissionDenied { permission: "status".into() })?;
                serde_json::to_string(&tree)
                    .map_err(|e| PluginBridgeError::InvalidUiTree { detail: e.to_string() })?
            }
            _ => {
                return Err(PluginBridgeError::UnknownMethod {
                    method: req.method,
                });
            }
        };
        return Ok(canonical);
    }
    Ok(val.to_string())
}

/// Invokes a plugin's exported `api`, `jobs`, or `ui` method and returns the
/// JSON-encoded answer.
pub async fn plugin_invoke(
    req: PluginInvokeRequest,
    host_call: impl Fn(PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<String, PluginBridgeError> {
    invoke_inner(req, None, host_call).await
}

/// Invokes a plugin's exported method with cooperative cancellation via [cancel].
pub async fn plugin_invoke_cancellable(
    req: PluginInvokeRequest,
    cancel: &PluginCancelToken,
    host_call: impl Fn(PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<String, PluginBridgeError> {
    invoke_inner(req, Some(cancel.tx.subscribe()), host_call).await
}

/// Dispatches a typed lifecycle hook event to every enabled plugin subscribed
/// to `event`'s kind. Returns the list of plugin IDs that succeeded.
pub async fn plugin_dispatch_hook(
    event: PluginHookEvent,
    target_id: Option<String>,
    excluded_plugins: Option<Vec<String>>,
    host_call: impl Fn(String, PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<Vec<String>, PluginBridgeError> {
    let mgr = get_manager().await?;
    let hook_event: HookEvent = event.into();
    let kind = hook_event.kind();
    let shared_cb = Arc::new(host_call);
    let metrics = mgr.metrics();
    let excluded_set = excluded_plugins.map(|v| v.into_iter().collect::<std::collections::BTreeSet<_>>());
    let results = mgr
        .dispatch_hook_filtered(&hook_event, excluded_set.as_ref(), |plugin_id| {
            let pid = plugin_id.to_string();
            let cb = shared_cb.clone();
            let cb_pid = pid.clone();
            Arc::new(DartHostBridge {
                callback: Arc::new(move |call| cb(cb_pid.clone(), call)),
                plugin_id: pid,
                scope: target_id.as_ref().map(|t| format!("hook:{t}")),
                target_id: target_id.clone(),
                locale: None,
                metrics: metrics.clone(),
            })
        })
        .await;
    Ok(results
        .into_iter()
        .filter_map(|(id, res)| match res {
            Ok(_) => Some(id),
            Err(err) => {
                log::warn!("plugin hook {kind:?} failed for {id}: {err:?}");
                None
            }
        })
        .collect())
}

/// Evicts idle resident Wasmtime Stores older than [max_age_secs] (or all idle
/// Stores when `0`), returning the number of Stores released.
pub async fn plugin_trim_idle_instances(max_age_secs: u64) -> Result<u64, PluginBridgeError> {
    let mgr = get_manager().await?;
    Ok(mgr.trim_idle_instances(std::time::Duration::from_secs(max_age_secs)) as u64)
}

/// Typed metric value mirrored from `sbm:app/metrics`.
#[derive(Debug, Clone, PartialEq)]
pub enum PluginMetricValue {
    Gauge { value: f64 },
    Counter { value: u64 },
    Ratio { value: f64 },
    Text { value: String },
    State { value: String },
}

impl From<PluginMetricValue> for MetricValue {
    fn from(v: PluginMetricValue) -> Self {
        match v {
            PluginMetricValue::Gauge { value } => Self::Gauge(value),
            PluginMetricValue::Counter { value } => Self::Counter(value),
            PluginMetricValue::Ratio { value } => Self::Ratio(value),
            PluginMetricValue::Text { value } => Self::Text(value),
            PluginMetricValue::State { value } => Self::State(value),
        }
    }
}

impl From<MetricValue> for PluginMetricValue {
    fn from(v: MetricValue) -> Self {
        match v {
            MetricValue::Gauge(value) => Self::Gauge { value },
            MetricValue::Counter(value) => Self::Counter { value },
            MetricValue::Ratio(value) => Self::Ratio { value },
            MetricValue::Text(value) => Self::Text { value },
            MetricValue::State(value) => Self::State { value },
        }
    }
}

/// Single metric sample mirrored from `sbm:app/metrics`.
#[derive(Debug, Clone, PartialEq)]
pub struct PluginMetricSample {
    pub key: String,
    pub labels: Vec<(String, String)>,
    pub value: PluginMetricValue,
    pub ts_ms: u64,
    pub unit: Option<String>,
}

impl From<PluginMetricSample> for MetricSample {
    fn from(s: PluginMetricSample) -> Self {
        Self {
            key: s.key,
            labels: s.labels,
            value: s.value.into(),
            ts_ms: s.ts_ms,
            unit: s.unit,
        }
    }
}

impl From<MetricSample> for PluginMetricSample {
    fn from(s: MetricSample) -> Self {
        Self {
            key: s.key,
            labels: s.labels,
            value: s.value.into(),
            ts_ms: s.ts_ms,
            unit: s.unit,
        }
    }
}

/// Single point in a numeric metric's time-series ring buffer.
#[derive(Debug, Clone, PartialEq)]
pub struct PluginSeriesPoint {
    pub ts_ms: u64,
    pub value: f64,
}

impl From<SeriesPoint> for PluginSeriesPoint {
    fn from(p: SeriesPoint) -> Self {
        Self { ts_ms: p.ts_ms, value: p.value }
    }
}

/// Publishes host-owned `core.*` metric samples for [target_id] and returns the
/// target's updated monotonic revision.
#[frb(sync)]
pub fn plugin_metrics_publish_core(
    target_id: String,
    samples: Vec<PluginMetricSample>,
) -> Result<u64, PluginBridgeError> {
    let store = shared_metrics();
    let converted: Vec<MetricSample> = samples.into_iter().map(Into::into).collect();
    store
        .publish_core(&target_id, converted)
        .map_err(|err| match err {
            AppError::PermissionDenied(permission) => PluginBridgeError::PermissionDenied { permission },
            other => {
                let (code, message) = InvokeError::app_error_code(&other);
                PluginBridgeError::AppError { code: code.to_string(), message }
            }
        })
}

/// Synchronously reads latest metric samples matching [prefix] for [target_id].
#[frb(sync)]
pub fn plugin_metrics_query_latest(
    target_id: String,
    prefix: String,
) -> Vec<PluginMetricSample> {
    shared_metrics()
        .host_query_latest(&target_id, &prefix)
        .into_iter()
        .map(Into::into)
        .collect()
}

/// Synchronously reads ring-buffer points for exact `(key, labels)` within
/// [window_secs] (`0` returns all buffered points).
#[frb(sync)]
pub fn plugin_metrics_query_series(
    target_id: String,
    key: String,
    labels: Vec<(String, String)>,
    window_secs: u32,
) -> Vec<PluginSeriesPoint> {
    shared_metrics()
        .host_query_series(&target_id, &key, labels, window_secs)
        .into_iter()
        .map(Into::into)
        .collect()
}

/// Returns the monotonic metric revision counter for [target_id].
#[frb(sync)]
pub fn plugin_metrics_revision(target_id: String) -> u64 {
    shared_metrics().revision(&target_id)
}

/// Releases all metric state buffered for [target_id].
#[frb(sync)]
pub fn plugin_metrics_remove_target(target_id: String) {
    shared_metrics().remove_target(&target_id);
}

/// Opaque compiled SSH probe batch holding framing metadata and subscribers
/// until the single-RTT SSH stdout returns to [`plugin_complete_ssh_probes`].
#[frb(opaque)]
pub struct PluginProbeBatch {
    plan: ProbePlan,
    compiled: CompiledSshBatch,
}

impl PluginProbeBatch {
    #[frb(sync)]
    pub fn script(&self) -> String {
        self.compiled.script.clone()
    }

    #[frb(sync)]
    pub fn probe_count(&self) -> u32 {
        self.plan.items.len() as u32
    }

    #[frb(sync)]
    pub fn plugin_ids(&self) -> Vec<String> {
        self.plan.plugin_ids()
    }
}

/// Per-plugin timing and outcome captured during `probes.parse()`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginProbeTiming {
    pub plugin_id: String,
    pub duration_ms: u64,
    pub ok: bool,
}

/// Summary returned after delivering probe payloads to subscribing plugins.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginProbeRunSummary {
    pub parsed_plugins: Vec<String>,
    pub failed_plugins: Vec<String>,
    pub timings: Vec<PluginProbeTiming>,
    pub metrics_revision: u64,
}

#[frb(ignore)]
struct ProbeParseHost {
    callback: Arc<HostCallback>,
    plugin_id: String,
    target_id: String,
    metrics: Arc<MetricStore>,
}

#[async_trait]
impl AppHost for ProbeParseHost {
    fn resident_key(&self) -> Option<String> {
        Some(format!("probe:{}", self.target_id))
    }

    fn plugin_id(&self) -> Option<&str> {
        Some(self.plugin_id.as_str())
    }

    fn metric_target(&self) -> Option<String> {
        Some(self.target_id.clone())
    }

    fn metric_store(&self) -> Option<Arc<MetricStore>> {
        Some(self.metrics.clone())
    }

    async fn log(&self, level: wit::sbm::app::host::Level, message: String) {
        let _ = (self.callback)(PluginHostCall::Log { level: level.into(), message }).await;
    }

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("probeParseNoExec".into()))
    }

    async fn exec_root(&self, _script: String) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("probeParseNoExec".into()))
    }

    async fn store_get(&self, bucket: String, key: String) -> Result<Option<Vec<u8>>, AppError> {
        host_store_get(self.callback.as_ref(), bucket, key).await
    }

    async fn store_set(
        &self,
        bucket: String,
        key: String,
        value: Vec<u8>,
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        host_store_set(self.callback.as_ref(), bucket, key, value, ttl_secs).await
    }

    async fn store_delete(&self, bucket: String, key: String) -> Result<(), AppError> {
        host_store_delete(self.callback.as_ref(), bucket, key).await
    }

    async fn store_clear_bucket(&self, bucket: String) -> Result<u64, AppError> {
        host_store_clear_bucket(self.callback.as_ref(), bucket).await
    }

    async fn store_list(
        &self,
        bucket: String,
        prefix: Option<String>,
        limit: u32,
    ) -> Result<Vec<StoreEntry>, AppError> {
        host_store_list(self.callback.as_ref(), bucket, prefix, limit).await
    }

    async fn store_usage(&self) -> Result<StoreUsage, AppError> {
        host_store_usage(self.callback.as_ref()).await
    }

    async fn http_fetch(
        &self,
        _req: wit::sbm::app::http::Request,
    ) -> Result<wit::sbm::app::http::Response, AppError> {
        Err(AppError::PermissionDenied("probeParseNoNetwork".into()))
    }
}

async fn run_local_probe_cmd(cmd: &str, timeout: Duration) -> ProbePayload {
    #[cfg(not(unix))]
    {
        let _ = (cmd, timeout);
        return ProbePayload::Failed(AppError::Unimplemented("unsupportedOs".into()));
    }
    #[cfg(unix)]
    {
        use std::process::Stdio;
        use tokio::io::AsyncReadExt;

        let mut child = match tokio::process::Command::new("sh")
            .arg("-c")
            .arg(cmd)
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .process_group(0)
            .kill_on_drop(true)
            .spawn()
        {
            Ok(c) => c,
            Err(e) => return ProbePayload::Failed(AppError::Unavailable(e.to_string())),
        };
        let pgid = child.id().map(|p| p as libc::pid_t);

        let mut out_pipe = child.stdout.take();
        let mut err_pipe = child.stderr.take();
        let read_bounded = |pipe: Option<tokio::process::ChildStdout>| async move {
            let mut buf = Vec::new();
            if let Some(p) = pipe {
                let _ = p.take(MAX_CMD_OUTPUT_BYTES as u64).read_to_end(&mut buf).await;
            }
            buf
        };
        let read_err = |pipe: Option<tokio::process::ChildStderr>| async move {
            let mut buf = Vec::new();
            if let Some(p) = pipe {
                let _ = p.take(MAX_CMD_OUTPUT_BYTES as u64).read_to_end(&mut buf).await;
            }
            buf
        };

        struct KillPgidOnDrop(Option<libc::pid_t>);
        impl Drop for KillPgidOnDrop {
            fn drop(&mut self) {
                if let Some(pgid) = self.0.take().filter(|&p| p > 0) {
                    unsafe {
                        libc::killpg(pgid, libc::SIGKILL);
                    }
                }
            }
        }
        let mut pgid_guard = KillPgidOnDrop(pgid);

        // Drain pipes before waiting so the leader stays unreaped (holding its
        // PGID) if a grandchild keeps pipes open until timeout or cancellation.
        match tokio::time::timeout(timeout, async {
            let (stdout, stderr) = tokio::join!(
                read_bounded(out_pipe.take()),
                read_err(err_pipe.take()),
            );
            let waited = child.wait().await;
            pgid_guard.0 = None;
            match waited {
                Ok(st) => ProbePayload::CmdOutput(ProbeCmdOutput {
                    status: st.code().unwrap_or(-1),
                    stdout,
                    stderr,
                }),
                Err(e) => ProbePayload::Failed(AppError::Unavailable(e.to_string())),
            }
        })
        .await
        {
            Ok(payload) => payload,
            Err(_) => {
                // Leader is unreaped, so `pgid` still uniquely names this group.
                drop(pgid_guard);
                let _ = child.start_kill();
                // Do not await reaping here: a child stuck in uninterruptible
                // I/O would stall the batch and hold a probe permit past its
                // deadline. Dropping `child` delegates reaping to Tokio's
                // orphan queue (with `kill_on_drop(true)` already enabled).
                ProbePayload::Failed(AppError::DeadlineExceeded)
            }
        }
    }
}

async fn fan_out_and_parse(
    mgr: Arc<PluginManager>,
    plan: &ProbePlan,
    slot_payloads: &std::collections::HashMap<String, ProbePayload>,
    target_id: &str,
    excluded_plugins: Option<&std::collections::BTreeSet<String>>,
    host_call: Arc<dyn Fn(String, PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync>,
) -> PluginProbeRunSummary {
    let grouped = plan.fan_out(slot_payloads);
    let metrics = shared_metrics();
    let mut join_set = tokio::task::JoinSet::new();

    for ((plugin_id, reg_id, generation), results) in grouped {
        if excluded_plugins.is_some_and(|ex| ex.contains(&plugin_id)) {
            continue;
        }
        let mgr_c = mgr.clone();
        let cb = host_call.clone();
        let pid_cb = plugin_id.clone();
        let host: Arc<dyn AppHost> = Arc::new(ProbeParseHost {
            callback: Arc::new(move |call| (cb)(pid_cb.clone(), call)),
            plugin_id: plugin_id.clone(),
            target_id: target_id.to_string(),
            metrics: metrics.clone(),
        });
        join_set.spawn(async move {
            let started = std::time::Instant::now();
            let res = mgr_c
                .invoke_probe_parse(&plugin_id, Some((reg_id, generation)), &results, host, None)
                .await;
            let duration_ms = started.elapsed().as_millis().min(u64::MAX as u128) as u64;
            (plugin_id, duration_ms, res)
        });
    }

    let mut parsed_plugins = Vec::new();
    let mut failed_plugins = Vec::new();
    let mut timings = Vec::new();
    while let Some(joined) = join_set.join_next().await {
        if let Ok((plugin_id, duration_ms, res)) = joined {
            let ok = res.is_ok();
            match res {
                Ok(()) => parsed_plugins.push(plugin_id.clone()),
                Err(err) => {
                    log::warn!("probe parse failed for {plugin_id}: {err:?}");
                    failed_plugins.push(plugin_id.clone());
                }
            }
            timings.push(PluginProbeTiming {
                plugin_id,
                duration_ms,
                ok,
            });
        }
    }
    parsed_plugins.sort();
    failed_plugins.sort();
    timings.sort_by(|a, b| a.plugin_id.cmp(&b.plugin_id));

    PluginProbeRunSummary {
        parsed_plugins,
        failed_plugins,
        timings,
        metrics_revision: metrics.revision(target_id),
    }
}

/// Fast check returning whether at least one enabled plugin declares probes.
pub async fn plugin_has_probe_plugins() -> bool {
    match get_manager().await {
        Ok(mgr) => mgr.has_any_probe_plugins(),
        Err(_) => false,
    }
}

/// Plans due probes for an SSH server and compiles them into one single-RTT
/// POSIX shell script. Returns `None` when no probes are due.
pub async fn plugin_plan_ssh_probes(
    target_id: String,
    target_os: String,
    focused: bool,
    excluded_plugins: Option<Vec<String>>,
) -> Result<Option<PluginProbeBatch>, PluginBridgeError> {
    let mgr = get_manager().await?;
    if !mgr.has_any_probe_plugins() {
        return Ok(None);
    }
    let excluded_set = excluded_plugins.map(|v| v.into_iter().collect::<std::collections::BTreeSet<_>>());
    let plan = mgr
        .plan_probes_filtered(&target_id, &target_os, focused, monotonic_ms(), excluded_set.as_ref())
        .await;
    if plan.is_empty() {
        return Ok(None);
    }
    let compiled = compile_ssh_batch(&plan).map_err(|detail| PluginBridgeError::Io { detail })?;
    Ok(Some(PluginProbeBatch { plan, compiled }))
}

/// Parses raw stdout from a [`PluginProbeBatch`] SSH execution and dispatches
/// each plugin's `probes.parse()` concurrently via the resident instance pool.
pub async fn plugin_complete_ssh_probes(
    batch: &PluginProbeBatch,
    stdout: Vec<u8>,
    target_id: String,
    excluded_plugins: Option<Vec<String>>,
    host_call: impl Fn(String, PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<PluginProbeRunSummary, PluginBridgeError> {
    if target_id != batch.plan.target_id {
        return Err(PluginBridgeError::InvalidArguments {
            detail: format!(
                "probe target mismatch: expected '{}', got '{target_id}'",
                batch.plan.target_id
            ),
        });
    }
    let mgr = get_manager().await?;
    let slot_payloads = parse_ssh_batch_output(&batch.compiled, &stdout);
    let excluded_set = excluded_plugins.map(|v| v.into_iter().collect::<std::collections::BTreeSet<_>>());
    Ok(fan_out_and_parse(
        mgr,
        &batch.plan,
        &slot_payloads,
        &target_id,
        excluded_set.as_ref(),
        Arc::new(host_call),
    )
    .await)
}

/// Local probes (child processes and blocking reads) running at once.
const MAX_LOCAL_PROBE_CONCURRENCY: usize = 4;

/// Plans and runs due probes for the local host (`ServerTransport.local`):
/// `read-files` executes via 0-fork `std::fs::read` while `exec-cmd` runs
/// directly via local `sh -c` in an isolated process group.
pub async fn plugin_run_local_probes(
    target_id: String,
    target_os: String,
    focused: bool,
    excluded_plugins: Option<Vec<String>>,
    host_call: impl Fn(String, PluginHostCall) -> DartFnFuture<PluginHostReply> + Send + Sync + 'static,
) -> Result<PluginProbeRunSummary, PluginBridgeError> {
    let mgr = get_manager().await?;
    let metrics = shared_metrics();
    if !mgr.has_any_probe_plugins() {
        return Ok(PluginProbeRunSummary {
            parsed_plugins: Vec::new(),
            failed_plugins: Vec::new(),
            timings: Vec::new(),
            metrics_revision: metrics.revision(&target_id),
        });
    }
    let excluded_set = excluded_plugins.map(|v| v.into_iter().collect::<std::collections::BTreeSet<_>>());
    let plan = mgr
        .plan_probes_filtered(&target_id, &target_os, focused, monotonic_ms(), excluded_set.as_ref())
        .await;
    if plan.is_empty() {
        return Ok(PluginProbeRunSummary {
            parsed_plugins: Vec::new(),
            failed_plugins: Vec::new(),
            timings: Vec::new(),
            metrics_revision: metrics.revision(&target_id),
        });
    }

    let host_cb = Arc::new(host_call);
    static LOCAL_PROBE_PERMITS: std::sync::LazyLock<Arc<tokio::sync::Semaphore>> =
        std::sync::LazyLock::new(|| Arc::new(tokio::sync::Semaphore::new(MAX_LOCAL_PROBE_CONCURRENCY)));
    let permits = LOCAL_PROBE_PERMITS.clone();
    let mut join_set = tokio::task::JoinSet::new();
    for item in &plan.items {
        let slot_id = item.slot_id.clone();
        let source = item.source.clone();
        let perms = item.required_permissions.clone();
        let timeout = Duration::from_millis(u64::from(
            item.timeout_ms.max(MIN_PROBE_TIMEOUT_MS),
        ));
        let permits = permits.clone();
        join_set.spawn(async move {
            let Ok(permit) = permits.acquire_owned().await else {
                return (slot_id, ProbePayload::Failed(AppError::Cancelled));
            };
            let payload = match source {
                ProbeSource::ReadFiles(paths) => {
                    match tokio::task::spawn_blocking(move || {
                        let _permit = permit;
                        read_files_local(&paths, &perms)
                    })
                    .await
                    {
                        Ok(blobs) => ProbePayload::Files(blobs),
                        Err(e) => ProbePayload::Failed(AppError::Internal(e.to_string())),
                    }
                }
                ProbeSource::ExecCmd(cmd) => {
                    let _permit = permit;
                    run_local_probe_cmd(&cmd, timeout).await
                }
            };
            (slot_id, payload)
        });
    }
    let mut slot_payloads = std::collections::HashMap::with_capacity(plan.items.len());
    while let Some(joined) = join_set.join_next().await {
        if let Ok((slot_id, payload)) = joined {
            slot_payloads.insert(slot_id, payload);
        }
    }

    Ok(fan_out_and_parse(
        mgr,
        &plan,
        &slot_payloads,
        &target_id,
        excluded_set.as_ref(),
        host_cb,
    )
    .await)
}

/// Drops probe scheduler timing state for a removed or reconfigured target.
pub async fn plugin_probes_remove_target(target_id: String) {
    if let Ok(mgr) = get_manager().await {
        mgr.remove_probe_target(&target_id);
    }
}

/// Validates a declarative native UI JSON tree against `sbm_app_runtime::ui`
/// depth, node-count, and payload-size bounds, returning canonical JSON.
#[frb(sync)]
pub fn plugin_validate_ui_json(json_str: String) -> Result<String, PluginBridgeError> {
    let tree = parse_ui_tree_str(&json_str)
        .map_err(|detail| PluginBridgeError::InvalidUiTree { detail })?;
    serde_json::to_string(&tree).map_err(|e| PluginBridgeError::InvalidUiTree { detail: e.to_string() })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_declarative_ui_json() {
        let ok = plugin_validate_ui_json(
            r#"{"type":"column","children":[{"type":"stat","label":"CPU","value":"10%"},{"type":"listTile","title":"Go","leadingIcon":"refresh","actionId":"go"}]}"#.into(),
        );
        assert!(ok.is_ok());
        assert!(ok.unwrap().contains("leadingIcon"));
        let bad = plugin_validate_ui_json(r#"{"type":"unknownWidget"}"#.into());
        assert!(matches!(bad, Err(PluginBridgeError::InvalidUiTree { .. })));
    }
}
