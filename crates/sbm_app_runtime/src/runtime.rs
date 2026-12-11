//! Generic component backend built on `wasmtime` + `sbm:app/imports`.
//!
//! Both ServerBox App (`sbm_ffi`) and ServerBox Monitor implement [`AppHost`]
//! to service host calls while sharing compilation, validation, limits, and
//! JSON/WIT marshalling here.

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_trait::async_trait;
use serde_json::Value;
use tokio::sync::watch;
use wasmtime::component::types::ComponentItem;
use wasmtime::component::{ComponentExportIndex, HasSelf, InstancePre, Linker, Resource, ResourceTable, Type, Val};
use wasmtime::{CallHook, Engine, ResourceLimiter, Store, UpdateDeadline};
use wasmtime_wasi::{WasiCtx, WasiCtxView, WasiView};

use crate::clock::{Clock, Timed};
use crate::engine::{load_component_cached, shared_engine};
use crate::value;

pub mod wit {
    wasmtime::component::bindgen!({
        path: "wit",
        world: "sbm:app/imports",
        imports: { default: async },
        with: { "sbm:app/http.lines": super::HttpLines },
    });
}

pub use wit::sbm::app::types::{Error as AppError, Output as ExecOutput};

pub const MAX_MEMORY: usize = 64 << 20;
pub const MAX_TABLE_ELEMENTS: usize = 10_000;
pub const MAX_GUEST_TIME: Duration = Duration::from_secs(10);
pub const CALL_WALL: Duration = Duration::from_secs(60);
pub const HOOK_WALL: Duration = Duration::from_secs(10);
pub const MAX_LOG: usize = 1024;
const MAX_CORE_INSTANCES: usize = 16;
const MAX_HTTP_LINES: usize = 4;

/// Store-wide Wasmtime resource limiter enforcing a *combined* linear memory
/// budget across all memories in an invocation, plus a total table-element cap.
pub struct StoreBudgetLimiter {
    total_memory: usize,
    memory_limit: usize,
    total_table_elements: usize,
    table_limit: usize,
    instances_limit: usize,
}

impl StoreBudgetLimiter {
    pub fn new(memory_limit: usize, table_limit: usize, instances_limit: usize) -> Self {
        Self {
            total_memory: 0,
            memory_limit,
            total_table_elements: 0,
            table_limit,
            instances_limit,
        }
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
        _maximum: Option<usize>,
    ) -> wasmtime::Result<bool> {
        let delta = desired.saturating_sub(current);
        let Some(next) = self.total_memory.checked_add(delta) else {
            return Ok(false);
        };
        if next > self.memory_limit {
            return Ok(false);
        }
        self.total_memory = next;
        Ok(true)
    }

    fn table_growing(
        &mut self,
        current: usize,
        desired: usize,
        _maximum: Option<usize>,
    ) -> wasmtime::Result<bool> {
        let delta = desired.saturating_sub(current);
        let Some(next) = self.total_table_elements.checked_add(delta) else {
            return Ok(false);
        };
        if next > self.table_limit {
            return Ok(false);
        }
        self.total_table_elements = next;
        Ok(true)
    }

    fn instances(&self) -> usize {
        self.instances_limit
    }
}

/// Opaque streaming line reader backing `sbm:app/http.lines`.
pub struct HttpLines {
    lines: std::vec::IntoIter<String>,
}

impl HttpLines {
    pub fn from_vec(lines: Vec<String>) -> Self {
        Self { lines: lines.into_iter() }
    }
}

/// Export interface category supported by a component plugin.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum ExportKind {
    Api,
    Job,
    Ui,
    Hook,
}

/// Exported method metadata surfaced to hosts and developer tools.
#[derive(Debug, Clone, PartialEq, Eq)]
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
    async fn log(&self, _level: wit::sbm::app::host::Level, _message: String) {}

    async fn exec(&self, _script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("process".into()))
    }

    async fn exec_root(&self, _script: String) -> Result<ExecOutput, AppError> {
        Err(AppError::PermissionDenied("root".into()))
    }

    async fn kv_get(&self, _key: String) -> Option<String> {
        None
    }

    async fn kv_set(&self, _key: String, _value: String) -> Result<(), AppError> {
        Err(AppError::Unavailable("storage".into()))
    }

    async fn kv_remove(&self, _key: String) {}

    async fn home(&self) -> Option<String> {
        None
    }

    async fn status(&self) -> Result<String, AppError> {
        Err(AppError::PermissionDenied("status".into()))
    }

    async fn data_dir(&self) -> Result<String, AppError> {
        Err(AppError::Unavailable("dataDir".into()))
    }

    async fn http_fetch(
        &self,
        _req: wit::sbm::app::http::Request,
    ) -> Result<wit::sbm::app::http::Response, AppError> {
        Err(AppError::PermissionDenied("network".into()))
    }
}

struct StoreState {
    host: Arc<dyn AppHost>,
    permissions: Vec<String>,
    wasi: WasiCtx,
    table: ResourceTable,
    limits: StoreBudgetLimiter,
    clock: Arc<Mutex<Clock>>,
    open_http_lines: usize,
    cpu_timed_out: Arc<std::sync::atomic::AtomicBool>,
}

impl StoreState {
    fn require(&self, perm: &str) -> Result<(), AppError> {
        if self.permissions.iter().any(|p| p == perm) {
            Ok(())
        } else {
            Err(AppError::PermissionDenied(perm.into()))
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

    async fn exec(&mut self, script: String, stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        self.require("process")?;
        self.host.exec(script, stdin).await
    }

    async fn exec_root(&mut self, script: String) -> Result<ExecOutput, AppError> {
        self.require("root")?;
        self.host.exec_root(script).await
    }

    async fn kv_get(&mut self, key: String) -> Option<String> {
        self.host.kv_get(key).await
    }

    async fn kv_set(&mut self, key: String, value: String) -> Result<(), AppError> {
        self.host.kv_set(key, value).await
    }

    async fn kv_remove(&mut self, key: String) {
        self.host.kv_remove(key).await;
    }

    async fn home(&mut self) -> Option<String> {
        self.host.home().await
    }

    async fn status(&mut self) -> Result<String, AppError> {
        self.require("status")?;
        self.host.status().await
    }

    async fn data_dir(&mut self) -> Result<String, AppError> {
        self.host.data_dir().await
    }
}

impl wit::sbm::app::agent::Host for StoreState {
    async fn holds_state(&mut self, _path: String) -> bool {
        false
    }
    async fn stack_leftovers(&mut self) -> Vec<(String, String)> {
        vec![]
    }
    async fn web_apps(&mut self) -> Vec<wit::sbm::app::agent::WebApp> {
        vec![]
    }
    async fn shared_dir(&mut self) -> String {
        String::new()
    }
    async fn stacks(&mut self) -> Vec<wit::sbm::app::agent::StackState> {
        vec![]
    }
    async fn models_changed(&mut self) {}
    async fn providers(&mut self) -> Result<Vec<wit::sbm::app::agent::Provider>, AppError> {
        Err(AppError::PermissionDenied("providers".into()))
    }
    async fn endpoint(&mut self, _id: String) -> Result<Option<wit::sbm::app::agent::Address>, AppError> {
        Err(AppError::PermissionDenied("providers".into()))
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

    async fn fetch_lines(
        &mut self,
        request: wit::sbm::app::http::Request,
    ) -> Result<(u16, Resource<HttpLines>), AppError> {
        self.require("network")?;
        if self.open_http_lines >= MAX_HTTP_LINES {
            return Err(AppError::Unavailable("tooManyStreams".into()));
        }
        let resp = self.host.http_fetch(request).await?;
        let text = String::from_utf8_lossy(&resp.body);
        let lines: Vec<String> = text.lines().map(str::to_string).collect();
        let res = self
            .table
            .push(HttpLines::from_vec(lines))
            .map_err(|e| AppError::Internal(e.to_string()))?;
        self.open_http_lines += 1;
        Ok((resp.status, res))
    }

    async fn download(&mut self, _url: String, _sha256: String, _name: String) -> Result<String, AppError> {
        Err(AppError::Unavailable("download not supported on this host".into()))
    }
}

impl wit::sbm::app::http::HostLines for StoreState {
    async fn next(&mut self, lines: Resource<HttpLines>) -> Result<Option<String>, AppError> {
        let reader = self.table.get_mut(&lines).map_err(|e| AppError::Internal(e.to_string()))?;
        Ok(reader.lines.next())
    }

    async fn drop(&mut self, lines: Resource<HttpLines>) -> wasmtime::Result<()> {
        self.table.delete(lines)?;
        self.open_http_lines = self.open_http_lines.saturating_sub(1);
        Ok(())
    }
}

impl wit::sbm::app::job::Host for StoreState {
    async fn line(&mut self, text: String) {
        let trimmed: String = text.chars().take(4 * MAX_LOG).collect();
        self.host.log(wit::sbm::app::host::Level::Info, trimmed).await;
    }

    async fn run_root(&mut self, _script: String) -> Result<i32, AppError> {
        Err(AppError::FailedPrecondition("notAJob".into()))
    }

    async fn run(&mut self, _script: String) -> Result<i32, AppError> {
        Err(AppError::FailedPrecondition("notAJob".into()))
    }

    async fn private_file(&mut self, _contents: Vec<u8>) -> Result<String, AppError> {
        Err(AppError::FailedPrecondition("notAJob".into()))
    }
}

struct MethodEntry {
    index: ComponentExportIndex,
    params: Vec<(String, Type)>,
}

/// Compiled and linked WebAssembly component ready for isolated per-call instantiation.
pub struct ComponentBackend {
    engine: Engine,
    pre: InstancePre<StoreState>,
    methods: BTreeMap<(ExportKind, String), MethodEntry>,
}

fn build_linker(engine: &Engine) -> Result<Linker<StoreState>, String> {
    let mut linker = Linker::new(engine);
    wasmtime_wasi::p2::add_to_linker_async(&mut linker).map_err(|e| format!("wasi linker: {e}"))?;
    wit::Imports::add_to_linker::<_, HasSelf<_>>(&mut linker, |s| s).map_err(|e| format!("sbm:app linker: {e}"))?;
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
        let component = load_component_cached(&engine, wasm_bytes, digest, cache)?;
        let linker = build_linker(&engine)?;
        let pre = linker
            .instantiate_pre(&component)
            .map_err(|e| format!("component imports: {e}"))?;

        let mut methods = BTreeMap::new();
        for (name, item) in component.component_type().exports(&engine) {
            let kind = match name.split('@').next().unwrap_or(name).rsplit_once('/') {
                Some((_, "api")) => ExportKind::Api,
                Some((_, "jobs")) => ExportKind::Job,
                Some((_, "ui")) => ExportKind::Ui,
                Some((_, "hooks")) => ExportKind::Hook,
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
        Ok(Self { engine, pre, methods })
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

    pub fn has_reactive_ui(&self) -> bool {
        self.methods.contains_key(&(ExportKind::Ui, "spec".into()))
    }

    pub fn has_native_ui(&self) -> bool {
        self.has_reactive_ui() || self.methods.contains_key(&(ExportKind::Ui, "render".into()))
    }

    /// Whether the component exports a compact server-detail card (`ui.card`).
    pub fn has_server_card(&self) -> bool {
        self.methods.contains_key(&(ExportKind::Ui, "card".into()))
    }

    pub fn has_method(&self, kind: ExportKind, name: &str) -> bool {
        self.methods.contains_key(&(kind, name.to_string()))
    }

    /// Invokes an exported method in a fresh sandboxed instance with memory,
    /// guest-CPU, wall-clock, and optional scope-cancellation bounds.
    pub async fn invoke(
        &self,
        kind: ExportKind,
        name: &str,
        args: &Value,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        cancel: Option<watch::Receiver<bool>>,
    ) -> Result<Value, InvokeError> {
        let wall = if kind == ExportKind::Hook { HOOK_WALL } else { CALL_WALL };
        self.invoke_with_wall(kind, name, args, permissions, host, cancel, wall).await
    }

    pub async fn invoke_with_wall(
        &self,
        kind: ExportKind,
        name: &str,
        args: &Value,
        permissions: Vec<String>,
        host: Arc<dyn AppHost>,
        mut cancel: Option<watch::Receiver<bool>>,
        wall: Duration,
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

        let clock = Arc::new(Mutex::new(Clock::default()));
        let cpu_timed_out = Arc::new(std::sync::atomic::AtomicBool::new(false));
        let state = StoreState {
            host,
            permissions,
            wasi: WasiCtx::builder().build(),
            table: ResourceTable::new(),
            limits: StoreBudgetLimiter::default(),
            clock: clock.clone(),
            open_http_lines: 0,
            cpu_timed_out: cpu_timed_out.clone(),
        };

        let engine = self.engine.clone();
        let pre = self.pre.clone();
        let method_index = method.index;
        let cpu_flag = cpu_timed_out.clone();
        let run = async move {
            let mut store = Store::new(&engine, state);
            store.limiter(|s| &mut s.limits);
            store.call_hook(|s, hook| {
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
                    s.data()
                        .cpu_timed_out
                        .store(true, std::sync::atomic::Ordering::Release);
                    return Ok(UpdateDeadline::Interrupt);
                }
                Ok(UpdateDeadline::Yield(1))
            });
            let map_trap = |e: wasmtime::Error| {
                if cpu_flag.load(std::sync::atomic::Ordering::Acquire) {
                    InvokeError::DeadlineExceeded
                } else {
                    InvokeError::Trap(format!("{e:#}"))
                }
            };
            let instance = pre.instantiate_async(&mut store).await.map_err(&map_trap)?;
            let func = instance
                .get_func(&mut store, method_index)
                .ok_or(InvokeError::UnknownMethod)?;
            let mut results = [Val::Bool(false)];
            func.call_async(&mut store, &params, &mut results)
                .await
                .map_err(&map_trap)?;
            let [answer] = results;
            Ok::<_, InvokeError>(answer)
        };

        let timed = Timed { inner: Box::pin(run), clock };
        let answer = if let Some(ref mut rx) = cancel {
            if *rx.borrow() {
                return Err(InvokeError::Cancelled);
            }
            tokio::select! {
                res = tokio::time::timeout(wall, timed) => res.map_err(|_| InvokeError::DeadlineExceeded)??,
                _ = rx.changed() => return Err(InvokeError::Cancelled),
            }
        } else {
            tokio::time::timeout(wall, timed)
                .await
                .map_err(|_| InvokeError::DeadlineExceeded)??
        };

        match answer {
            Val::Result(Ok(v)) => Ok(v.as_deref().map_or(Value::Null, value::to_json)),
            Val::Result(Err(Some(e))) => Err(InvokeError::App(decode_app_error(&e))),
            _ => Err(InvokeError::Trap("not a result".into())),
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
    }
}
