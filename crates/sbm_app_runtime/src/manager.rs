//! Pluggable plugin registry with atomic generation-based hot reload,
//! explicit permission approval (preventing silent privilege escalation on
//! upgrade/reload), and non-blocking local development directory watching.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, SystemTime};

use serde::{Deserialize, Serialize};
use serde_json::Value;
use thiserror::Error;
use tokio::sync::{broadcast, watch};
use wasmtime::Engine;

use crate::engine::{atomic_write_unique, remove_cached_component, shared_engine};
use crate::hooks::{HookEvent, HookKind};
use crate::metrics::MetricStore;
use crate::package::{LoadedPackage, Manifest, PackageError, load_dev_dir, load_fsba};
use crate::probes::{
    ProbeDef, ProbePlan, ProbeResult, ProbeScheduler, RegisteredPluginProbes, validate_probe_defs,
};
use crate::runtime::{
    AppError, AppHost, ComponentBackend, ExportKind, ExportedMethod, InvokeError, PureSpecHost,
};

static ARCHIVE_SEQ: AtomicU64 = AtomicU64::new(1);

/// Aborts a spawned helper task when dropped.
pub struct AbortOnDrop(pub Option<tokio::task::JoinHandle<()>>);

impl Drop for AbortOnDrop {
    fn drop(&mut self) {
        if let Some(h) = self.0.take() {
            h.abort();
        }
    }
}

fn merge_cancel_receivers(
    mut scope_rx: watch::Receiver<bool>,
    caller_cancel: Option<watch::Receiver<bool>>,
) -> (watch::Receiver<bool>, AbortOnDrop) {
    match caller_cancel {
        None => (scope_rx, AbortOnDrop(None)),
        Some(mut ext_rx) => {
            let initially_cancelled = *scope_rx.borrow() || *ext_rx.borrow();
            let (tx, rx) = watch::channel(initially_cancelled);
            let guard = if !initially_cancelled {
                let handle = tokio::spawn(async move {
                    tokio::select! {
                        () = crate::runtime::wait_cancelled(&mut scope_rx) => { let _ = tx.send(true); }
                        () = crate::runtime::wait_cancelled(&mut ext_rx) => { let _ = tx.send(true); }
                    }
                });
                AbortOnDrop(Some(handle))
            } else {
                AbortOnDrop(None)
            };
            (rx, guard)
        }
    }
}

/// Source a plugin was loaded from.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "camelCase")]
pub enum PluginSource {
    /// Installed `.fsba` stored inside the manager's `packages/` directory.
    Installed { file: PathBuf },
    /// Mounted local development directory watched for live hot reload.
    DevDir { dir: PathBuf },
}

const CACHED_META_SCHEMA_VERSION: u32 = 1;
const CACHED_META_RUNTIME_ABI: &str = concat!(env!("CARGO_PKG_VERSION"), ":wit-app-0.1.0");

/// Cached manifest and export metadata persisted inside `registry.json` so
/// cold startup can list installed plugins immediately without deserializing
/// every `.cwasm` component up front.
#[derive(Debug, Clone, Serialize, Deserialize)]
struct CachedPluginMeta {
    #[serde(default)]
    schema_version: u32,
    #[serde(default)]
    runtime_abi: String,
    manifest: Manifest,
    wasm_digest: String,
    content_digest: String,
    has_web_ui: bool,
    has_native_ui: bool,
    has_server_card: bool,
    has_probes: bool,
    has_hooks: bool,
    methods: Vec<ExportedMethod>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    file_len: Option<u64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    file_mtime_ns: Option<u128>,
}

fn metadata_fingerprint(meta: &std::fs::Metadata) -> Option<(u64, u128)> {
    let mtime_ns = meta
        .modified()
        .ok()?
        .duration_since(SystemTime::UNIX_EPOCH)
        .ok()?
        .as_nanos();
    Some((meta.len(), mtime_ns))
}

fn file_fingerprint(path: &Path) -> Option<(u64, u128)> {
    let meta = std::fs::metadata(path).ok()?;
    metadata_fingerprint(&meta)
}

/// Reads an installed `.fsba` file and captures its `(len, mtime_ns)` from the
/// same open file descriptor so validation and fingerprinting have no TOCTOU gap.
fn read_fsba_with_fingerprint(path: &Path) -> Result<(LoadedPackage, Option<(u64, u128)>), PackageError> {
    use std::io::Read;
    let mut file = std::fs::File::open(path)?;
    let fp = file.metadata().ok().and_then(|m| metadata_fingerprint(&m));
    let mut bytes = Vec::new();
    file.read_to_end(&mut bytes)?;
    let pkg = load_fsba(&bytes)?;
    Ok((pkg, fp))
}

/// Tolerates schema evolution or corruption in a single record's `cached_meta`
/// by falling back to `None` (eager restore) instead of discarding `registry.json`.
fn deserialize_cached_meta_lenient<'de, D>(deserializer: D) -> Result<Option<CachedPluginMeta>, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let raw = Option::<Value>::deserialize(deserializer)?;
    Ok(raw.and_then(|v| serde_json::from_value::<CachedPluginMeta>(v).ok()))
}

/// Persisted index entry so installed plugins, dev mounts, and approved
/// permissions restore across restarts.
#[derive(Debug, Clone, Serialize, Deserialize)]
struct RegistryRecord {
    id: String,
    source: PluginSource,
    enabled: bool,
    #[serde(default)]
    approved_permissions: Vec<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    signer: Option<String>,
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        deserialize_with = "deserialize_cached_meta_lenient"
    )]
    cached_meta: Option<CachedPluginMeta>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
struct RegistryDisk {
    plugins: Vec<RegistryRecord>,
}

/// Preview metadata produced before installing a `.fsba` or mounting a dev dir,
/// allowing the UI to display signer and requested permissions for confirmation.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PackagePreview {
    pub id: String,
    pub version: String,
    pub title: String,
    pub description: Option<String>,
    pub glyph: String,
    pub tone: String,
    pub permissions: Vec<String>,
    /// Target OS families declared by the manifest (empty = all OSes).
    pub os: Vec<String>,
    pub card_slot: Option<String>,
    pub signer: Option<String>,
    pub has_web_ui: bool,
}

/// Public snapshot describing a loaded plugin.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginSnapshot {
    pub id: String,
    pub version: String,
    pub title: String,
    pub description: Option<String>,
    pub glyph: String,
    pub tone: String,
    /// Permissions declared by the current manifest.
    pub permissions: Vec<String>,
    /// Target OS families declared by the manifest (empty = all OSes).
    pub os: Vec<String>,
    /// Optional host card slot declared by the manifest (`compute`, `storage`,
    /// `network`, `hardware`, `system`, or `card`).
    pub card_slot: Option<String>,
    /// Subset of [permissions] explicitly approved by the user and granted at runtime.
    pub approved_permissions: Vec<String>,
    /// Newly requested permissions waiting for user approval after an upgrade or reload.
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
    pub subscribed_hooks: Vec<HookKind>,
    pub has_web_ui: bool,
    pub methods: Vec<ExportedMethod>,
    pub source_path: String,
}

/// Lifecycle notification pushed whenever plugins change or hot-reload.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PluginEvent {
    Installed { id: String, generation: u64 },
    Reloaded { id: String, generation: u64 },
    ReloadFailed { id: String, reason: String },
    PermissionsChanged { id: String, pending: Vec<String> },
    Toggled { id: String, enabled: bool },
    Removed { id: String },
}

#[derive(Debug, Error)]
pub enum ManagerError {
    #[error(transparent)]
    Package(#[from] PackageError),
    #[error("component compilation failed: {0}")]
    Compile(String),
    #[error("plugin not found: {0}")]
    NotFound(String),
    #[error("plugin is disabled: {0}")]
    Disabled(String),
    #[error("manifest id `{actual}` does not match `{expected}`")]
    IdMismatch { expected: String, actual: String },
    #[error("signed package cannot be replaced by a different publisher")]
    PublisherChanged,
    #[error("manifest permissions changed since review; review again before approving")]
    PermissionsChanged,
    #[error("reload superseded by a newer registration for `{0}`")]
    Superseded(String),
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
}

/// On-demand holder for a plugin's compiled [`ComponentBackend`].
///
/// Installed plugins restored from `registry.json` with a fresh
/// [`CachedPluginMeta`] start unloaded so `plugin_init()` and `list()` finish
/// in milliseconds without deserializing every `.cwasm` artifact up front. The
/// first invocation verifies the `.fsba` archive and loads the cached `.cwasm`
/// once, caching the result in `loaded`.
struct LazyBackend {
    loaded: OnceLock<Arc<ComponentBackend>>,
    load_lock: Mutex<()>,
    engine: Engine,
    cache_dir: PathBuf,
    source: PluginSource,
    expected_id: String,
    expected_signer: Option<String>,
    expected_wasm_digest: String,
    expected_content_digest: String,
    declared_permissions: Vec<String>,
}

impl LazyBackend {
    #[allow(clippy::too_many_arguments)]
    fn ready(
        backend: Arc<ComponentBackend>,
        engine: Engine,
        cache_dir: PathBuf,
        source: PluginSource,
        expected_id: String,
        expected_signer: Option<String>,
        expected_wasm_digest: String,
        expected_content_digest: String,
        declared_permissions: Vec<String>,
    ) -> Self {
        let loaded = OnceLock::new();
        let _ = loaded.set(backend);
        Self {
            loaded,
            load_lock: Mutex::new(()),
            engine,
            cache_dir,
            source,
            expected_id,
            expected_signer,
            expected_wasm_digest,
            expected_content_digest,
            declared_permissions,
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn deferred(
        engine: Engine,
        cache_dir: PathBuf,
        source: PluginSource,
        expected_id: String,
        expected_signer: Option<String>,
        expected_wasm_digest: String,
        expected_content_digest: String,
        declared_permissions: Vec<String>,
    ) -> Self {
        Self {
            loaded: OnceLock::new(),
            load_lock: Mutex::new(()),
            engine,
            cache_dir,
            source,
            expected_id,
            expected_signer,
            expected_wasm_digest,
            expected_content_digest,
            declared_permissions,
        }
    }

    fn get_loaded(&self) -> Option<Arc<ComponentBackend>> {
        self.loaded.get().cloned()
    }

    fn get_or_load(&self, scope_rx: &watch::Receiver<bool>) -> Result<Arc<ComponentBackend>, ManagerError> {
        if *scope_rx.borrow() {
            return Err(ManagerError::Superseded(self.expected_id.clone()));
        }
        if let Some(ready) = self.loaded.get() {
            return Ok(ready.clone());
        }
        let _guard = self.load_lock.lock().unwrap_or_else(|e| e.into_inner());
        if *scope_rx.borrow() {
            return Err(ManagerError::Superseded(self.expected_id.clone()));
        }
        if let Some(ready) = self.loaded.get() {
            return Ok(ready.clone());
        }
        let pkg = match &self.source {
            PluginSource::Installed { file } => {
                let bytes = std::fs::read(file)?;
                load_fsba(&bytes)?
            }
            PluginSource::DevDir { dir } => load_dev_dir(dir)?,
        };
        if pkg.manifest.id() != self.expected_id {
            return Err(ManagerError::IdMismatch {
                expected: self.expected_id.clone(),
                actual: pkg.manifest.id(),
            });
        }
        if pkg.signer != self.expected_signer {
            return Err(ManagerError::PublisherChanged);
        }
        if pkg.content_digest != self.expected_content_digest
            || pkg.wasm_digest != self.expected_wasm_digest
        {
            return Err(ManagerError::Compile(format!(
                "package digest changed on disk for `{}`",
                self.expected_id
            )));
        }
        if !permission_sets_equal(&pkg.manifest.permissions, &self.declared_permissions) {
            return Err(ManagerError::PermissionsChanged);
        }
        if *scope_rx.borrow() {
            return Err(ManagerError::Superseded(self.expected_id.clone()));
        }
        let backend = Arc::new(
            ComponentBackend::load_with_engine(
                self.engine.clone(),
                &pkg.wasm_bytes,
                &pkg.wasm_digest,
                &self.cache_dir,
            )
            .map_err(ManagerError::Compile)?,
        );
        let missing = backend.missing_permissions(&pkg.manifest.permissions);
        if !missing.is_empty() {
            return Err(ManagerError::Compile(format!(
                "component imports require undeclared permissions: {}",
                missing.join(", ")
            )));
        }
        if *scope_rx.borrow() {
            return Err(ManagerError::Superseded(self.expected_id.clone()));
        }
        let _ = self.loaded.set(backend.clone());
        Ok(backend)
    }
}

struct LivePlugin {
    reg_id: u64,
    manifest: Manifest,
    source: PluginSource,
    /// Verified `(file_len, file_mtime_ns)` captured at read/install time so
    /// unrelated `registry.json` writes never re-stat unverified files on disk.
    file_fingerprint: Option<(u64, u128)>,
    signer: Option<String>,
    wasm_digest: String,
    content_digest: String,
    has_web_ui: bool,
    has_native_ui: bool,
    has_server_card: bool,
    has_probes: bool,
    has_hooks: bool,
    methods: Vec<ExportedMethod>,
    enabled: bool,
    approved_permissions: Vec<String>,
    generation: u64,
    backend: Arc<LazyBackend>,
    /// Validated `probes.spec()` result cached once per plugin generation.
    probe_defs: Option<Vec<ProbeDef>>,
    /// Subscribed `sbm:app/hooks` kinds cached once per plugin generation.
    subscribed_hooks: Option<Vec<HookKind>>,
    /// Setting this watch channel to `true` cancels in-flight calls belonging
    /// to this generation when hot-reloaded, disabled, or unloaded.
    scope_cancel: watch::Sender<bool>,
}

impl LivePlugin {
    fn cached_meta(&self) -> Option<CachedPluginMeta> {
        if !matches!(self.source, PluginSource::Installed { .. }) {
            return None;
        }
        let (len, mtime) = self.file_fingerprint?;
        Some(CachedPluginMeta {
            schema_version: CACHED_META_SCHEMA_VERSION,
            runtime_abi: CACHED_META_RUNTIME_ABI.to_string(),
            manifest: self.manifest.clone(),
            wasm_digest: self.wasm_digest.clone(),
            content_digest: self.content_digest.clone(),
            has_web_ui: self.has_web_ui,
            has_native_ui: self.has_native_ui,
            has_server_card: self.has_server_card,
            has_probes: self.has_probes,
            has_hooks: self.has_hooks,
            methods: self.methods.clone(),
            file_len: Some(len),
            file_mtime_ns: Some(mtime),
        })
    }

    fn to_record(&self) -> RegistryRecord {
        RegistryRecord {
            id: self.manifest.id(),
            source: self.source.clone(),
            enabled: self.enabled,
            approved_permissions: self.approved_permissions.clone(),
            signer: self.signer.clone(),
            cached_meta: self.cached_meta(),
        }
    }

    fn pending_permissions(&self) -> Vec<String> {
        let approved: BTreeSet<&str> = self.approved_permissions.iter().map(String::as_str).collect();
        self.manifest
            .permissions
            .iter()
            .filter(|p| !approved.contains(p.as_str()))
            .cloned()
            .collect()
    }

    fn effective_permissions(&self) -> Vec<String> {
        let declared: BTreeSet<&str> = self.manifest.permissions.iter().map(String::as_str).collect();
        self.approved_permissions
            .iter()
            .filter(|p| declared.contains(p.as_str()))
            .cloned()
            .collect()
    }

    fn snapshot(&self, locale: &str) -> PluginSnapshot {
        let (is_dev, source_path) = match &self.source {
            PluginSource::Installed { file } => (false, file.display().to_string()),
            PluginSource::DevDir { dir } => (true, dir.display().to_string()),
        };
        PluginSnapshot {
            id: self.manifest.id(),
            version: self.manifest.version.clone(),
            title: self.manifest.title_for(locale),
            description: self.manifest.description_for(locale),
            glyph: self.manifest.glyph.clone(),
            tone: self.manifest.tone.clone(),
            permissions: self.manifest.permissions.clone(),
            os: self.manifest.os.clone(),
            card_slot: self.manifest.card_slot.clone(),
            approved_permissions: self.effective_permissions(),
            pending_permissions: self.pending_permissions(),
            signer: self.signer.clone(),
            wasm_digest: self.wasm_digest.clone(),
            generation: self.generation,
            enabled: self.enabled,
            is_dev,
            has_native_ui: self.has_native_ui,
            has_server_card: self.has_server_card,
            has_probes: self.has_probes,
            has_hooks: self.has_hooks,
            subscribed_hooks: self.subscribed_hooks.clone().unwrap_or_default(),
            has_web_ui: self.has_web_ui,
            methods: self.methods.clone(),
            source_path,
        }
    }
}

#[derive(Debug, Clone)]
struct UnresolvedRecord {
    record: RegistryRecord,
    /// True when [record.signer] was verified from the package or persisted
    /// metadata, allowing a same-publisher replacement to inherit prior
    /// `approved_permissions`.
    signer_verified: bool,
}

struct RegistryState {
    plugins: BTreeMap<String, LivePlugin>,
    /// Records from `registry.json` that could not be restored at startup
    /// (e.g. dev dir on an unmounted volume, or an installed `.fsba` whose WIT
    /// interface predates the current host). Preserved across subsequent
    /// registry writes until explicitly removed or replaced.
    unresolved: BTreeMap<String, UnresolvedRecord>,
    next_reg_id: u64,
}

impl RegistryState {
    fn new() -> Self {
        Self {
            plugins: BTreeMap::new(),
            unresolved: BTreeMap::new(),
            next_reg_id: 1,
        }
    }

    fn alloc_reg_id(&mut self) -> u64 {
        let id = self.next_reg_id;
        self.next_reg_id = self.next_reg_id.saturating_add(1);
        id
    }

    fn records(&self) -> Vec<RegistryRecord> {
        let mut by_id: BTreeMap<String, RegistryRecord> = self
            .unresolved
            .iter()
            .map(|(k, u)| (k.clone(), u.record.clone()))
            .collect();
        for (id, p) in &self.plugins {
            by_id.insert(id.clone(), p.to_record());
        }
        by_id.into_values().collect()
    }
}

fn permission_sets_equal(a: &[String], b: &[String]) -> bool {
    let sa: BTreeSet<&str> = a.iter().map(String::as_str).collect();
    let sb: BTreeSet<&str> = b.iter().map(String::as_str).collect();
    sa == sb
}

/// Manages plugin installation, dev-directory mounts, atomic hot reloads, and
/// isolated invocation.
pub struct PluginManager {
    root: PathBuf,
    engine: Engine,
    state: Mutex<RegistryState>,
    /// Serializes state commits and `registry.json` persistence so concurrent
    /// installs/reloads/removals never interleave archive ownership or overwrite
    /// newer registry snapshots.
    commit_lock: Mutex<()>,
    events: broadcast::Sender<PluginEvent>,
    metrics: Arc<MetricStore>,
    probe_scheduler: Mutex<ProbeScheduler>,
    dev_watch_notify: Arc<tokio::sync::Notify>,
}

impl PluginManager {
    pub fn new(root: PathBuf) -> Result<Self, ManagerError> {
        Self::with_engine(root, shared_engine().clone())
    }

    pub fn with_engine(root: PathBuf, engine: Engine) -> Result<Self, ManagerError> {
        Self::with_engine_and_metrics(root, engine, Arc::new(MetricStore::new()))
    }

    pub fn with_engine_and_metrics(
        root: PathBuf,
        engine: Engine,
        metrics: Arc<MetricStore>,
    ) -> Result<Self, ManagerError> {
        std::fs::create_dir_all(root.join("packages"))?;
        std::fs::create_dir_all(root.join("cache"))?;
        let (events, _) = broadcast::channel(64);
        let mgr = Self {
            root,
            engine,
            state: Mutex::new(RegistryState::new()),
            commit_lock: Mutex::new(()),
            events,
            metrics,
            probe_scheduler: Mutex::new(ProbeScheduler::new()),
            dev_watch_notify: Arc::new(tokio::sync::Notify::new()),
        };
        mgr.restore_from_disk();
        Ok(mgr)
    }

    /// Returns the shared host [`MetricStore`] backing `sbm:app/metrics`.
    pub fn metrics(&self) -> Arc<MetricStore> {
        self.metrics.clone()
    }

    pub fn subscribe(&self) -> broadcast::Receiver<PluginEvent> {
        self.events.subscribe()
    }

    fn cache_dir(&self) -> PathBuf {
        self.root.join("cache")
    }

    fn packages_dir(&self) -> PathBuf {
        self.root.join("packages")
    }

    fn registry_path(&self) -> PathBuf {
        self.root.join("registry.json")
    }

    fn write_registry_records(&self, records: Vec<RegistryRecord>) -> Result<(), ManagerError> {
        let bytes = serde_json::to_vec_pretty(&RegistryDisk { plugins: records })
            .map_err(|e| ManagerError::Io(std::io::Error::other(e)))?;
        atomic_write_unique(&self.registry_path(), &bytes)?;
        Ok(())
    }

    fn restore_from_disk(&self) {
        let Ok(raw) = std::fs::read(self.registry_path()) else { return };
        let Ok(disk) = serde_json::from_slice::<RegistryDisk>(&raw) else { return };

        let mut eager_records = Vec::new();
        let cache_dir = self.cache_dir();

        for rec in disk.plugins {
            if let PluginSource::Installed { ref file } = rec.source
                && let Some(meta) = rec.cached_meta.as_ref()
                && meta.schema_version == CACHED_META_SCHEMA_VERSION
                && meta.runtime_abi == CACHED_META_RUNTIME_ABI
                && meta.manifest.id() == rec.id
                && meta.manifest.validate(rec.signer.as_deref()).is_ok()
                && let (Some(expected_len), Some(expected_mtime)) = (meta.file_len, meta.file_mtime_ns)
                && file_fingerprint(file) == Some((expected_len, expected_mtime))
            {
                let lazy = Arc::new(LazyBackend::deferred(
                    self.engine.clone(),
                    cache_dir.clone(),
                    rec.source.clone(),
                    rec.id.clone(),
                    rec.signer.clone(),
                    meta.wasm_digest.clone(),
                    meta.content_digest.clone(),
                    meta.manifest.permissions.clone(),
                ));
                let (tx, _) = watch::channel(false);
                let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
                let reg_id = st.alloc_reg_id();
                st.unresolved.remove(&rec.id);
                st.plugins.insert(
                    rec.id,
                    LivePlugin {
                        reg_id,
                        manifest: meta.manifest.clone(),
                        source: rec.source,
                        file_fingerprint: Some((expected_len, expected_mtime)),
                        signer: rec.signer,
                        wasm_digest: meta.wasm_digest.clone(),
                        content_digest: meta.content_digest.clone(),
                        has_web_ui: meta.has_web_ui,
                        has_native_ui: meta.has_native_ui,
                        has_server_card: meta.has_server_card,
                        has_probes: meta.has_probes,
                        has_hooks: meta.has_hooks,
                        methods: meta.methods.clone(),
                        enabled: rec.enabled,
                        approved_permissions: rec.approved_permissions,
                        generation: 1,
                        backend: lazy,
                        probe_defs: None,
                        subscribed_hooks: None,
                        scope_cancel: tx,
                    },
                );
                continue;
            }
            eager_records.push(rec);
        }

        enum RestoreOutcome {
            Live {
                rec: Box<RegistryRecord>,
                pkg: Box<LoadedPackage>,
                file_fp: Option<(u64, u128)>,
                backend: Arc<ComponentBackend>,
            },
            Unresolved {
                rec: Box<RegistryRecord>,
                signer_verified: bool,
            },
        }

        let mut persist_upgraded_registry = false;
        if !eager_records.is_empty() {
            let worker_count = std::thread::available_parallelism()
                .map(|n| n.get())
                .unwrap_or(2)
                .clamp(1, 4)
                .min(eager_records.len());
            let queue = Mutex::new(eager_records.into_iter());
            let outcomes = Mutex::new(Vec::new());

            std::thread::scope(|scope| {
                for _ in 0..worker_count {
                    scope.spawn(|| {
                        loop {
                            let next = queue
                                .lock()
                                .unwrap_or_else(|e| e.into_inner())
                                .next();
                            let Some(mut rec) = next else { break };
                            let loaded = match &rec.source {
                                PluginSource::Installed { file } => {
                                    read_fsba_with_fingerprint(file)
                                }
                                PluginSource::DevDir { dir } => {
                                    load_dev_dir(dir).map(|pkg| (pkg, None))
                                }
                            };
                            let outcome = match loaded {
                                Err(_) => RestoreOutcome::Unresolved {
                                    signer_verified: rec.signer.is_some(),
                                    rec: Box::new(rec),
                                },
                                Ok((mut pkg, file_fp)) => {
                                    if pkg.manifest.id() != rec.id {
                                        RestoreOutcome::Unresolved {
                                            rec: Box::new(rec),
                                            signer_verified: false,
                                        }
                                    } else if let Some(expected) = rec.signer.as_deref()
                                        && pkg.signer.as_deref() != Some(expected)
                                    {
                                        RestoreOutcome::Unresolved {
                                            rec: Box::new(rec),
                                            signer_verified: false,
                                        }
                                    } else {
                                        if rec.signer.is_none() {
                                            rec.signer = pkg.signer.clone();
                                        }
                                        match ComponentBackend::load_with_engine(
                                            self.engine.clone(),
                                            &pkg.wasm_bytes,
                                            &pkg.wasm_digest,
                                            &cache_dir,
                                        ) {
                                            Ok(backend)
                                                if backend
                                                    .missing_permissions(&pkg.manifest.permissions)
                                                    .is_empty() =>
                                            {
                                                // Drop raw Wasm bytes immediately so parallel workers do
                                                // not retain every decoded archive in memory until merge.
                                                pkg.wasm_bytes = Vec::new();
                                                RestoreOutcome::Live {
                                                    rec: Box::new(rec),
                                                    pkg: Box::new(pkg),
                                                    file_fp,
                                                    backend: Arc::new(backend),
                                                }
                                            }
                                            _ => RestoreOutcome::Unresolved {
                                                rec: Box::new(rec),
                                                signer_verified: true,
                                            },
                                        }
                                    }
                                }
                            };
                            outcomes
                                .lock()
                                .unwrap_or_else(|e| e.into_inner())
                                .push(outcome);
                        }
                    });
                }
            });

            let outcomes = outcomes.into_inner().unwrap_or_else(|e| e.into_inner());
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            for outcome in outcomes {
                match outcome {
                    RestoreOutcome::Unresolved {
                        rec,
                        signer_verified,
                    } => {
                        let rec = *rec;
                        st.unresolved.insert(
                            rec.id.clone(),
                            UnresolvedRecord {
                                record: rec,
                                signer_verified,
                            },
                        );
                    }
                    RestoreOutcome::Live {
                        rec,
                        pkg,
                        file_fp,
                        backend,
                    } => {
                        let rec = *rec;
                        let pkg = *pkg;
                        if matches!(rec.source, PluginSource::Installed { .. }) {
                            persist_upgraded_registry = true;
                        }
                        let has_native_ui = backend.has_native_ui();
                        let has_server_card = backend.has_server_card();
                        let has_probes = backend.has_probes();
                        let has_hooks = backend.has_hooks();
                        let methods = backend.exported_methods();
                        let lazy = Arc::new(LazyBackend::ready(
                            backend,
                            self.engine.clone(),
                            cache_dir.clone(),
                            rec.source.clone(),
                            rec.id.clone(),
                            pkg.signer.clone(),
                            pkg.wasm_digest.clone(),
                            pkg.content_digest.clone(),
                            pkg.manifest.permissions.clone(),
                        ));
                        let (tx, _) = watch::channel(false);
                        let reg_id = st.alloc_reg_id();
                        st.unresolved.remove(&rec.id);
                        st.plugins.insert(
                            rec.id,
                            LivePlugin {
                                reg_id,
                                manifest: pkg.manifest,
                                source: rec.source,
                                file_fingerprint: file_fp,
                                signer: pkg.signer,
                                wasm_digest: pkg.wasm_digest,
                                content_digest: pkg.content_digest,
                                has_web_ui: pkg.has_web_ui,
                                has_native_ui,
                                has_server_card,
                                has_probes,
                                has_hooks,
                                methods,
                                enabled: rec.enabled,
                                approved_permissions: rec.approved_permissions,
                                generation: 1,
                                backend: lazy,
                                probe_defs: None,
                                subscribed_hooks: None,
                                scope_cancel: tx,
                            },
                        );
                    }
                }
            }
        }

        if persist_upgraded_registry {
            let records = self
                .state
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .records();
            let _ = self.write_registry_records(records);
        }

        self.prune_orphan_cache_files();
    }

    /// Removes orphaned `.cwasm` artifacts in `cache/` not referenced by any
    /// currently installed or unresolved plugin record.
    fn prune_orphan_cache_files(&self) {
        let active_digests: BTreeSet<String> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let mut set: BTreeSet<String> = st
                .plugins
                .values()
                .map(|p| p.wasm_digest.clone())
                .collect();
            for u in st.unresolved.values() {
                if let Some(meta) = u.record.cached_meta.as_ref() {
                    set.insert(meta.wasm_digest.clone());
                }
            }
            set
        };
        let Ok(entries) = std::fs::read_dir(self.cache_dir()) else { return };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.extension().and_then(|e| e.to_str()) != Some("cwasm") {
                continue;
            }
            let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
                continue;
            };
            let digest = stem.split('-').next().unwrap_or(stem);
            if !active_digests.contains(digest) {
                let _ = std::fs::remove_file(&path);
            }
        }
    }

    async fn resolve_backend(
        lazy: Arc<LazyBackend>,
        scope_rx: watch::Receiver<bool>,
    ) -> Result<Arc<ComponentBackend>, ManagerError> {
        if *scope_rx.borrow() {
            return Err(ManagerError::Superseded(lazy.expected_id.clone()));
        }
        if let Some(ready) = lazy.get_loaded() {
            return Ok(ready);
        }
        tokio::task::spawn_blocking(move || lazy.get_or_load(&scope_rx))
            .await
            .map_err(|e| ManagerError::Io(std::io::Error::other(e)))?
    }

    /// Resolves [lazy] while racing against [cancel_rx] so a cancelled caller
    /// returns [`AppError::Cancelled`] immediately without interrupting a shared
    /// in-progress backend load for other callers.
    async fn resolve_backend_cancellable(
        lazy: Arc<LazyBackend>,
        scope_rx: watch::Receiver<bool>,
        mut cancel_rx: watch::Receiver<bool>,
    ) -> Result<Arc<ComponentBackend>, InvokeFailure> {
        if *cancel_rx.borrow() {
            return Err(InvokeFailure::Invoke(InvokeError::App(AppError::Cancelled)));
        }
        if let Some(ready) = lazy.get_loaded() {
            return Ok(ready);
        }
        let load = Self::resolve_backend(lazy, scope_rx);
        tokio::pin!(load);
        tokio::select! {
            biased;
            () = crate::runtime::wait_cancelled(&mut cancel_rx) => {
                Err(InvokeFailure::Invoke(InvokeError::App(AppError::Cancelled)))
            }
            res = &mut load => match res {
                Ok(backend) => Ok(backend),
                Err(ManagerError::Superseded(_)) => {
                    Err(InvokeFailure::Invoke(InvokeError::App(AppError::Cancelled)))
                }
                Err(e) => Err(InvokeFailure::Manager(e)),
            }
        }
    }

    /// Inspects a `.fsba` archive without installing or compiling it.
    pub fn inspect_fsba(bytes: &[u8], locale: &str) -> Result<PackagePreview, ManagerError> {
        let pkg = load_fsba(bytes)?;
        Ok(preview_of(&pkg, locale))
    }

    /// Inspects a local development directory without mounting or compiling it.
    pub fn inspect_dev_dir(dir: &Path, locale: &str) -> Result<PackagePreview, ManagerError> {
        let pkg = load_dev_dir(dir)?;
        Ok(preview_of(&pkg, locale))
    }

    fn check_publisher_replacement(
        st: &RegistryState,
        id: &str,
        new_signer: &Option<String>,
    ) -> Result<(), ManagerError> {
        let prev_signer = st
            .plugins
            .get(id)
            .and_then(|p| p.signer.as_deref())
            .or_else(|| st.unresolved.get(id).and_then(|u| u.record.signer.as_deref()));
        if let Some(prev) = prev_signer
            && new_signer.as_deref() != Some(prev)
        {
            return Err(ManagerError::PublisherChanged);
        }
        Ok(())
    }

    fn check_import_permissions(
        backend: &ComponentBackend,
        declared: &[String],
    ) -> Result<(), ManagerError> {
        let missing = backend.missing_permissions(declared);
        if !missing.is_empty() {
            return Err(ManagerError::Package(PackageError::InvalidManifest(format!(
                "missing permissions required by component imports: {}",
                missing.join(", ")
            ))));
        }
        Ok(())
    }

    /// Installs or atomically upgrades a plugin from `.fsba` bytes.
    ///
    /// Pass [approve_permissions] = `true` only after the user explicitly
    /// reviewed and confirmed the requested permissions. When
    /// [reviewed_permissions] is supplied alongside `approve_permissions = true`,
    /// installation fails with [`ManagerError::PermissionsChanged`] if the
    /// package manifest does not match what the user reviewed.
    pub fn install_fsba(
        &self,
        bytes: &[u8],
        locale: &str,
        approve_permissions: bool,
    ) -> Result<PluginSnapshot, ManagerError> {
        self.install_fsba_checked(bytes, locale, approve_permissions, None)
    }

    pub fn install_fsba_checked(
        &self,
        bytes: &[u8],
        locale: &str,
        approve_permissions: bool,
        reviewed_permissions: Option<&[String]>,
    ) -> Result<PluginSnapshot, ManagerError> {
        self.install_fsba_with_grants(
            bytes,
            locale,
            approve_permissions,
            reviewed_permissions,
            None,
            None,
        )
    }

    /// Installs a `.fsba` package with optional [pre_approved_permissions] and
    /// [initial_enabled] honored only on genuinely fresh installs (no live or
    /// unresolved record for the same plugin ID); grants are intersected with
    /// the declared manifest permissions.
    pub fn install_fsba_with_grants(
        &self,
        bytes: &[u8],
        locale: &str,
        approve_permissions: bool,
        reviewed_permissions: Option<&[String]>,
        pre_approved_permissions: Option<&[String]>,
        initial_enabled: Option<bool>,
    ) -> Result<PluginSnapshot, ManagerError> {
        let pkg = load_fsba(bytes)?;
        if approve_permissions
            && let Some(reviewed) = reviewed_permissions
            && !permission_sets_equal(&pkg.manifest.permissions, reviewed)
        {
            return Err(ManagerError::PermissionsChanged);
        }
        let id = pkg.manifest.id();
        // Fast pre-check before compiling Wasm.
        {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            Self::check_publisher_replacement(&st, &id, &pkg.signer)?;
        }
        let backend = ComponentBackend::load_with_engine(
            self.engine.clone(),
            &pkg.wasm_bytes,
            &pkg.wasm_digest,
            &self.cache_dir(),
        )
        .map_err(ManagerError::Compile)?;
        Self::check_import_permissions(&backend, &pkg.manifest.permissions)?;

        // Write to an installation-unique archive filename so concurrent
        // installs or removals of the same ID can never clobber or unlink each
        // other's backing file.
        let seq = ARCHIVE_SEQ.fetch_add(1, Ordering::Relaxed);
        let short_digest = &pkg.content_digest[..pkg.content_digest.len().min(12)];
        let pkg_path = self.packages_dir().join(format!("{id}-{short_digest}-{seq}.fsba"));
        atomic_write_unique(&pkg_path, bytes)?;
        let file_fp = file_fingerprint(&pkg_path);

        match self.commit_install(
            pkg,
            PluginSource::Installed { file: pkg_path.clone() },
            file_fp,
            Arc::new(backend),
            locale,
            approve_permissions,
            pre_approved_permissions,
            initial_enabled,
        ) {
            Ok((snapshot, was_existing)) => {
                self.emit_post_commit(&snapshot, was_existing);
                Ok(snapshot)
            }
            Err(e) => {
                let _ = std::fs::remove_file(&pkg_path);
                Err(e)
            }
        }
    }

    /// Mounts a local development directory containing `manifest.json` + `backend.wasm`.
    pub fn mount_dev_dir(
        &self,
        dir: PathBuf,
        locale: &str,
        approve_permissions: bool,
    ) -> Result<PluginSnapshot, ManagerError> {
        self.mount_dev_dir_checked(dir, locale, approve_permissions, None)
    }

    pub fn mount_dev_dir_checked(
        &self,
        dir: PathBuf,
        locale: &str,
        approve_permissions: bool,
        reviewed_permissions: Option<&[String]>,
    ) -> Result<PluginSnapshot, ManagerError> {
        let pkg = load_dev_dir(&dir)?;
        if approve_permissions
            && let Some(reviewed) = reviewed_permissions
            && !permission_sets_equal(&pkg.manifest.permissions, reviewed)
        {
            return Err(ManagerError::PermissionsChanged);
        }
        let id = pkg.manifest.id();
        // Fast pre-check before compiling Wasm: unsigned dev dir cannot replace
        // a signed first-party plugin and inherit its approved permissions.
        {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            Self::check_publisher_replacement(&st, &id, &pkg.signer)?;
        }
        let backend = ComponentBackend::load_with_engine(
            self.engine.clone(),
            &pkg.wasm_bytes,
            &pkg.wasm_digest,
            &self.cache_dir(),
        )
        .map_err(ManagerError::Compile)?;
        Self::check_import_permissions(&backend, &pkg.manifest.permissions)?;

        let (snapshot, was_existing) = self.commit_install(
            pkg,
            PluginSource::DevDir { dir },
            None,
            Arc::new(backend),
            locale,
            approve_permissions,
            None,
            None,
        )?;
        self.emit_post_commit(&snapshot, was_existing);
        self.dev_watch_notify.notify_one();
        Ok(snapshot)
    }

    /// Atomically reloads [id] from its backing source. If compilation,
    /// validation, id verification, or registration identity check fails, the
    /// previous generation remains active untouched. Newly declared permissions
    /// are never granted silently.
    pub fn reload(&self, id: &str, locale: &str) -> Result<PluginSnapshot, ManagerError> {
        let (source, expected_reg_id) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .get(id)
                .map(|p| (p.source.clone(), p.reg_id))
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?
        };
        let loaded = match &source {
            PluginSource::Installed { file } => read_fsba_with_fingerprint(file),
            PluginSource::DevDir { dir } => load_dev_dir(dir).map(|pkg| (pkg, None)),
        };
        let (pkg, file_fp) = match loaded {
            Ok(pair) => pair,
            Err(e) => {
                let _ = self.events.send(PluginEvent::ReloadFailed {
                    id: id.to_string(),
                    reason: e.to_string(),
                });
                return Err(e.into());
            }
        };
        let actual_id = pkg.manifest.id();
        if actual_id != id {
            let err = ManagerError::IdMismatch {
                expected: id.to_string(),
                actual: actual_id,
            };
            let _ = self.events.send(PluginEvent::ReloadFailed {
                id: id.to_string(),
                reason: err.to_string(),
            });
            return Err(err);
        }

        let backend = match ComponentBackend::load_with_engine(
            self.engine.clone(),
            &pkg.wasm_bytes,
            &pkg.wasm_digest,
            &self.cache_dir(),
        ) {
            Ok(b) => Arc::new(b),
            Err(e) => {
                let _ = self.events.send(PluginEvent::ReloadFailed {
                    id: id.to_string(),
                    reason: e.clone(),
                });
                return Err(ManagerError::Compile(e));
            }
        };
        if let Err(err) = Self::check_import_permissions(&backend, &pkg.manifest.permissions) {
            let _ = self.events.send(PluginEvent::ReloadFailed {
                id: id.to_string(),
                reason: err.to_string(),
            });
            return Err(err);
        }

        let snapshot = self.commit_reload(id, expected_reg_id, pkg, source, file_fp, backend, locale)?;
        self.emit_post_commit(&snapshot, true);
        Ok(snapshot)
    }

    /// Explicitly approves all currently declared permissions for [id].
    ///
    /// When [expected_permissions] is provided, approval fails with
    /// [`ManagerError::PermissionsChanged`] if the live manifest changed after
    /// the user reviewed it. Persistence failures roll back the approval and
    /// return an error.
    pub fn approve_permissions(&self, id: &str, locale: &str) -> Result<PluginSnapshot, ManagerError> {
        self.approve_permissions_checked(id, None, locale)
    }

    pub fn approve_permissions_checked(
        &self,
        id: &str,
        expected_permissions: Option<&[String]>,
        locale: &str,
    ) -> Result<PluginSnapshot, ManagerError> {
        let _commit_guard = self.commit_lock.lock().unwrap_or_else(|e| e.into_inner());
        let (records, next_approved) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            if let Some(expected) = expected_permissions
                && !permission_sets_equal(&entry.manifest.permissions, expected)
            {
                return Err(ManagerError::PermissionsChanged);
            }
            let next_approved = entry.manifest.permissions.clone();
            let mut records = st.records();
            if let Some(rec) = records.iter_mut().find(|r| r.id == id) {
                rec.approved_permissions = next_approved.clone();
            }
            (records, next_approved)
        };
        // Persist BEFORE mutating live state or emitting PermissionsChanged.
        self.write_registry_records(records)?;

        let snapshot = {
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get_mut(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            entry.approved_permissions = next_approved;
            entry.snapshot(locale)
        };
        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove_plugin(id);
        let _ = self.events.send(PluginEvent::PermissionsChanged {
            id: id.to_string(),
            pending: vec![],
        });
        Ok(snapshot)
    }

    fn emit_post_commit(&self, snapshot: &PluginSnapshot, was_existing: bool) {
        let _ = self.events.send(if was_existing {
            PluginEvent::Reloaded {
                id: snapshot.id.clone(),
                generation: snapshot.generation,
            }
        } else {
            PluginEvent::Installed {
                id: snapshot.id.clone(),
                generation: snapshot.generation,
            }
        });
        if !snapshot.pending_permissions.is_empty() {
            let _ = self.events.send(PluginEvent::PermissionsChanged {
                id: snapshot.id.clone(),
                pending: snapshot.pending_permissions.clone(),
            });
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn commit_install(
        &self,
        pkg: LoadedPackage,
        source: PluginSource,
        file_fp: Option<(u64, u128)>,
        backend: Arc<ComponentBackend>,
        locale: &str,
        approve_permissions: bool,
        pre_approved_permissions: Option<&[String]>,
        initial_enabled: Option<bool>,
    ) -> Result<(PluginSnapshot, bool), ManagerError> {
        let _commit_guard = self.commit_lock.lock().unwrap_or_else(|e| e.into_inner());
        let id = pkg.manifest.id();
        let (records, generation, enabled, approved_permissions) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let prev = st.plugins.get(&id);
            Self::check_publisher_replacement(&st, &id, &pkg.signer)?;
            let (generation, enabled, prev_approved) = match prev {
                Some(p) => (p.generation + 1, p.enabled, p.approved_permissions.clone()),
                None => match st.unresolved.get(&id) {
                    Some(u) => (
                        1,
                        u.record.enabled,
                        if u.signer_verified {
                            u.record.approved_permissions.clone()
                        } else {
                            Vec::new()
                        },
                    ),
                    None => (
                        1,
                        initial_enabled.unwrap_or(true),
                        pre_approved_permissions
                            .map(|grants| grants.to_vec())
                            .unwrap_or_default(),
                    ),
                },
            };
            let approved_permissions = if approve_permissions {
                pkg.manifest.permissions.clone()
            } else {
                let declared: BTreeSet<&str> = pkg.manifest.permissions.iter().map(String::as_str).collect();
                let mut seen = BTreeSet::new();
                prev_approved
                    .into_iter()
                    .filter(|p| declared.contains(p.as_str()) && seen.insert(p.clone()))
                    .collect()
            };
            let mut by_id: BTreeMap<String, RegistryRecord> = st
                .unresolved
                .iter()
                .map(|(k, u)| (k.clone(), u.record.clone()))
                .collect();
            for (k, p) in &st.plugins {
                by_id.insert(k.clone(), p.to_record());
            }
            let has_native_ui = backend.has_native_ui();
            let has_server_card = backend.has_server_card();
            let has_probes = backend.has_probes();
            let has_hooks = backend.has_hooks();
            let methods = backend.exported_methods();
            let cached_meta = match &source {
                PluginSource::Installed { .. } => file_fp.map(|(len, mtime)| CachedPluginMeta {
                    schema_version: CACHED_META_SCHEMA_VERSION,
                    runtime_abi: CACHED_META_RUNTIME_ABI.to_string(),
                    manifest: pkg.manifest.clone(),
                    wasm_digest: pkg.wasm_digest.clone(),
                    content_digest: pkg.content_digest.clone(),
                    has_web_ui: pkg.has_web_ui,
                    has_native_ui,
                    has_server_card,
                    has_probes,
                    has_hooks,
                    methods: methods.clone(),
                    file_len: Some(len),
                    file_mtime_ns: Some(mtime),
                }),
                PluginSource::DevDir { .. } => None,
            };
            by_id.insert(
                id.clone(),
                RegistryRecord {
                    id: id.clone(),
                    source: source.clone(),
                    enabled,
                    approved_permissions: approved_permissions.clone(),
                    signer: pkg.signer.clone(),
                    cached_meta,
                },
            );
            (by_id.into_values().collect(), generation, enabled, approved_permissions)
        };

        // Persist registry BEFORE committing live state so failures leave the
        // previous registration and archive completely untouched.
        self.write_registry_records(records)?;

        let mut stale_fsba: Option<PathBuf> = None;
        let mut evict_digest: Option<String> = None;
        let old_cancel: Option<watch::Sender<bool>>;
        let old_backend: Option<Arc<ComponentBackend>>;
        let was_existing: bool;
        let snapshot: PluginSnapshot;

        {
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let prev_unresolved = st.unresolved.remove(&id);
            let prev = st.plugins.remove(&id);
            was_existing = prev.is_some();
            let old_digest = match prev {
                Some(p) => {
                    if let PluginSource::Installed { file } = p.source
                        && Some(&file)
                            != match &source {
                                PluginSource::Installed { file: f } => Some(f),
                                PluginSource::DevDir { .. } => None,
                            }
                    {
                        stale_fsba = Some(file);
                    }
                    old_cancel = Some(p.scope_cancel);
                    old_backend = p.backend.get_loaded();
                    Some(p.wasm_digest)
                }
                None => {
                    if let Some(u) = prev_unresolved
                        && let PluginSource::Installed { file } = u.record.source
                        && Some(&file)
                            != match &source {
                                PluginSource::Installed { file: f } => Some(f),
                                PluginSource::DevDir { .. } => None,
                            }
                    {
                        stale_fsba = Some(file);
                    }
                    old_cancel = None;
                    old_backend = None;
                    None
                }
            };

            let reg_id = st.alloc_reg_id();
            let (tx, _) = watch::channel(false);
            let has_native_ui = backend.has_native_ui();
            let has_server_card = backend.has_server_card();
            let has_probes = backend.has_probes();
            let has_hooks = backend.has_hooks();
            let methods = backend.exported_methods();
            let lazy = Arc::new(LazyBackend::ready(
                backend,
                self.engine.clone(),
                self.cache_dir(),
                source.clone(),
                id.clone(),
                pkg.signer.clone(),
                pkg.wasm_digest.clone(),
                pkg.content_digest.clone(),
                pkg.manifest.permissions.clone(),
            ));
            let entry = LivePlugin {
                reg_id,
                manifest: pkg.manifest,
                source,
                file_fingerprint: file_fp,
                signer: pkg.signer,
                wasm_digest: pkg.wasm_digest,
                content_digest: pkg.content_digest,
                has_web_ui: pkg.has_web_ui,
                has_native_ui,
                has_server_card,
                has_probes,
                has_hooks,
                methods,
                enabled,
                approved_permissions,
                generation,
                backend: lazy,
                probe_defs: None,
                subscribed_hooks: None,
                scope_cancel: tx,
            };
            snapshot = entry.snapshot(locale);
            st.plugins.insert(id, entry);

            if let Some(old) = old_digest
                && !st.plugins.values().any(|p| p.wasm_digest == old)
            {
                evict_digest = Some(old);
            }
        }

        if let Some(cancel_tx) = old_cancel {
            let _ = cancel_tx.send(true);
        }
        if let Some(old_be) = old_backend {
            old_be.trim_idle(std::time::Duration::ZERO);
        }
        if !snapshot.enabled || !snapshot.approved_permissions.iter().any(|p| p == "metrics") {
            self.metrics.remove_plugin(&snapshot.id);
        }
        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove_plugin(&snapshot.id);
        if let Some(old) = evict_digest {
            remove_cached_component(&old, &self.cache_dir());
        }
        if let Some(path) = stale_fsba {
            let _ = std::fs::remove_file(path);
        }
        Ok((snapshot, was_existing))
    }

    #[allow(clippy::too_many_arguments)]
    fn commit_reload(
        &self,
        id: &str,
        expected_reg_id: u64,
        pkg: LoadedPackage,
        source: PluginSource,
        file_fp: Option<(u64, u128)>,
        backend: Arc<ComponentBackend>,
        locale: &str,
    ) -> Result<PluginSnapshot, ManagerError> {
        let _commit_guard = self.commit_lock.lock().unwrap_or_else(|e| e.into_inner());
        let new_digest = pkg.wasm_digest.clone();

        let (records, approved_permissions) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let Some(prev) = st.plugins.get(id) else {
                let evict = !st.plugins.values().any(|p| p.wasm_digest == new_digest);
                drop(st);
                if evict {
                    remove_cached_component(&new_digest, &self.cache_dir());
                }
                return Err(ManagerError::NotFound(id.to_string()));
            };
            if prev.reg_id != expected_reg_id || prev.source != source {
                let evict = !st.plugins.values().any(|p| p.wasm_digest == new_digest);
                drop(st);
                if evict {
                    remove_cached_component(&new_digest, &self.cache_dir());
                }
                return Err(ManagerError::Superseded(id.to_string()));
            }
            Self::check_publisher_replacement(&st, id, &pkg.signer)?;

            // Never silently escalate permissions during a reload.
            let declared: BTreeSet<&str> = pkg.manifest.permissions.iter().map(String::as_str).collect();
            let approved_permissions: Vec<String> = prev
                .approved_permissions
                .iter()
                .filter(|p| declared.contains(p.as_str()))
                .cloned()
                .collect();
            let mut records = st.records();
            if let Some(rec) = records.iter_mut().find(|r| r.id == id) {
                rec.approved_permissions = approved_permissions.clone();
                rec.signer = pkg.signer.clone();
                rec.cached_meta = match &source {
                    PluginSource::Installed { .. } => file_fp.map(|(len, mtime)| CachedPluginMeta {
                        schema_version: CACHED_META_SCHEMA_VERSION,
                        runtime_abi: CACHED_META_RUNTIME_ABI.to_string(),
                        manifest: pkg.manifest.clone(),
                        wasm_digest: pkg.wasm_digest.clone(),
                        content_digest: pkg.content_digest.clone(),
                        has_web_ui: pkg.has_web_ui,
                        has_native_ui: backend.has_native_ui(),
                        has_server_card: backend.has_server_card(),
                        has_probes: backend.has_probes(),
                        has_hooks: backend.has_hooks(),
                        methods: backend.exported_methods(),
                        file_len: Some(len),
                        file_mtime_ns: Some(mtime),
                    }),
                    PluginSource::DevDir { .. } => None,
                };
            }
            (records, approved_permissions)
        };

        self.write_registry_records(records)?;

        let mut evict_digest: Option<String> = None;
        let old_cancel: watch::Sender<bool>;
        let old_backend: Option<Arc<ComponentBackend>>;
        let snapshot: PluginSnapshot;

        {
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let prev = st
                .plugins
                .remove(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            old_cancel = prev.scope_cancel;
            old_backend = prev.backend.get_loaded();
            let old_digest = prev.wasm_digest;

            let (tx, _) = watch::channel(false);
            let has_native_ui = backend.has_native_ui();
            let has_server_card = backend.has_server_card();
            let has_probes = backend.has_probes();
            let has_hooks = backend.has_hooks();
            let methods = backend.exported_methods();
            let lazy = Arc::new(LazyBackend::ready(
                backend,
                self.engine.clone(),
                self.cache_dir(),
                source.clone(),
                id.to_string(),
                pkg.signer.clone(),
                pkg.wasm_digest.clone(),
                pkg.content_digest.clone(),
                pkg.manifest.permissions.clone(),
            ));
            let entry = LivePlugin {
                reg_id: prev.reg_id,
                manifest: pkg.manifest,
                source,
                file_fingerprint: file_fp,
                signer: pkg.signer,
                wasm_digest: pkg.wasm_digest,
                content_digest: pkg.content_digest,
                has_web_ui: pkg.has_web_ui,
                has_native_ui,
                has_server_card,
                has_probes,
                has_hooks,
                methods,
                enabled: prev.enabled,
                approved_permissions,
                generation: prev.generation + 1,
                backend: lazy,
                probe_defs: None,
                subscribed_hooks: None,
                scope_cancel: tx,
            };
            snapshot = entry.snapshot(locale);
            st.plugins.insert(id.to_string(), entry);

            if !st.plugins.values().any(|p| p.wasm_digest == old_digest) {
                evict_digest = Some(old_digest);
            }
        }

        let _ = old_cancel.send(true);
        if let Some(old_be) = old_backend {
            old_be.trim_idle(std::time::Duration::ZERO);
        }
        if !snapshot.enabled || !snapshot.approved_permissions.iter().any(|p| p == "metrics") {
            self.metrics.remove_plugin(&snapshot.id);
        }
        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove_plugin(&snapshot.id);
        if let Some(old) = evict_digest {
            remove_cached_component(&old, &self.cache_dir());
        }
        Ok(snapshot)
    }

    pub fn set_enabled(&self, id: &str, enabled: bool) -> Result<(), ManagerError> {
        let _commit_guard = self.commit_lock.lock().unwrap_or_else(|e| e.into_inner());
        let records = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            if entry.enabled == enabled {
                return Ok(());
            }
            let mut records = st.records();
            if let Some(rec) = records.iter_mut().find(|r| r.id == id) {
                rec.enabled = enabled;
            }
            records
        };
        self.write_registry_records(records)?;

        let disabled_cleanup = {
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get_mut(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            entry.enabled = enabled;
            if !enabled {
                Some((entry.scope_cancel.clone(), entry.backend.get_loaded()))
            } else {
                entry.scope_cancel = watch::channel(false).0;
                None
            }
        };
        if let Some((tx, backend)) = disabled_cleanup {
            let _ = tx.send(true);
            if let Some(be) = backend {
                be.trim_idle(std::time::Duration::ZERO);
            }
            self.metrics.remove_plugin(id);
            self.probe_scheduler
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .remove_plugin(id);
        }
        let _ = self.events.send(PluginEvent::Toggled {
            id: id.to_string(),
            enabled,
        });
        Ok(())
    }

    pub fn remove(&self, id: &str) -> Result<(), ManagerError> {
        let _commit_guard = self.commit_lock.lock().unwrap_or_else(|e| e.into_inner());
        let (records, is_live) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let is_live = st.plugins.contains_key(id);
            let is_unresolved = st.unresolved.contains_key(id);
            if !is_live && !is_unresolved {
                return Err(ManagerError::NotFound(id.to_string()));
            }
            let mut records = st.records();
            records.retain(|r| r.id != id);
            (records, is_live)
        };
        self.write_registry_records(records)?;

        let (removed, evict_digest) = {
            let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let unresolved = st.unresolved.remove(id);
            if !is_live {
                if let Some(u) = unresolved
                    && let PluginSource::Installed { file } = u.record.source
                {
                    let _ = std::fs::remove_file(file);
                }
                return Ok(());
            }
            let removed = st
                .plugins
                .remove(id)
                .ok_or_else(|| ManagerError::NotFound(id.to_string()))?;
            let evict = if st.plugins.values().any(|p| p.wasm_digest == removed.wasm_digest) {
                None
            } else {
                Some(removed.wasm_digest.clone())
            };
            (removed, evict)
        };
        let _ = removed.scope_cancel.send(true);
        if let Some(be) = removed.backend.get_loaded() {
            be.trim_idle(std::time::Duration::ZERO);
        }
        self.metrics.remove_plugin(id);
        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove_plugin(id);
        if let Some(digest) = evict_digest {
            remove_cached_component(&digest, &self.cache_dir());
        }
        if let PluginSource::Installed { file } = removed.source {
            let _ = std::fs::remove_file(file);
        }
        let _ = self.events.send(PluginEvent::Removed { id: id.to_string() });
        Ok(())
    }

    /// Returns a snapshot of a single loaded plugin by [id], if present.
    pub fn get(&self, id: &str, locale: &str) -> Option<PluginSnapshot> {
        let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        st.plugins.get(id).map(|entry| entry.snapshot(locale))
    }

    pub fn list(&self, locale: &str) -> Vec<PluginSnapshot> {
        self.state
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .plugins
            .values()
            .map(|p| p.snapshot(locale))
            .collect()
    }

    /// Whether [id] is currently installed OR tracked as an unresolved record
    /// in the registry.
    pub fn has_known_id(&self, id: &str) -> bool {
        let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        st.plugins.contains_key(id) || st.unresolved.contains_key(id)
    }

    /// Whether [id] is currently loaded OR tracked as an unresolved local
    /// development directory (e.g. a dev mount on an unmounted volume).
    ///
    /// Unlike [`Self::has_known_id`], this returns `false` for broken or
    /// outdated `Installed` `.fsba` records so bundled plugin seeding can
    /// recover them across host WIT upgrades.
    pub fn has_live_or_unresolved_dev(&self, id: &str) -> bool {
        let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        st.plugins.contains_key(id)
            || matches!(
                st.unresolved.get(id),
                Some(u) if matches!(u.record.source, PluginSource::DevDir { .. })
            )
    }

    /// Returns whether [id] currently holds [permission] as an approved,
    /// manifest-declared permission.
    pub fn has_approved_permission(&self, id: &str, permission: &str) -> bool {
        let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        st.plugins
            .get(id)
            .is_some_and(|p| p.effective_permissions().iter().any(|x| x == permission))
    }

    /// Evicts idle resident Wasmtime Stores older than [max_age] across all
    /// loaded plugins (or all idle Stores when `max_age` is zero).
    pub fn trim_idle_instances(&self, max_age: std::time::Duration) -> usize {
        let backends: Vec<Arc<ComponentBackend>> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter_map(|p| p.backend.get_loaded())
                .collect()
        };
        backends.iter().map(|b| b.trim_idle(max_age)).sum()
    }

    pub async fn invoke(
        &self,
        id: &str,
        kind: ExportKind,
        method: &str,
        args: &Value,
        host: Arc<dyn AppHost>,
    ) -> Result<Value, InvokeFailure> {
        self.invoke_cancellable(id, kind, method, args, host, None).await
    }

    /// Invokes an exported method while cancelling immediately when either the
    /// plugin scope reloads/removes OR [caller_cancel] fires.
    pub async fn invoke_cancellable(
        &self,
        id: &str,
        kind: ExportKind,
        method: &str,
        args: &Value,
        host: Arc<dyn AppHost>,
        caller_cancel: Option<watch::Receiver<bool>>,
    ) -> Result<Value, InvokeFailure> {
        let (lazy_backend, permissions, scope_rx) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get(id)
                .ok_or_else(|| InvokeFailure::Manager(ManagerError::NotFound(id.to_string())))?;
            if !entry.enabled {
                return Err(InvokeFailure::Manager(ManagerError::Disabled(id.to_string())));
            }
            (
                entry.backend.clone(),
                entry.effective_permissions(),
                entry.scope_cancel.subscribe(),
            )
        };

        let (cancel_rx, _merge_guard) = merge_cancel_receivers(scope_rx.clone(), caller_cancel);
        let backend =
            Self::resolve_backend_cancellable(lazy_backend, scope_rx, cancel_rx.clone()).await?;

        backend
            .invoke(kind, method, args, permissions, host, Some(cancel_rx))
            .await
            .map_err(InvokeFailure::Invoke)
    }

    /// Maps a `hooks.subscribed()` error to either a deterministic cached empty
    /// list or `None` when the failure is transient and should be retried later.
    fn classify_hook_discovery_err(err: &InvokeError) -> Option<Vec<HookKind>> {
        match err {
            InvokeError::App(
                AppError::Unavailable(_) | AppError::DeadlineExceeded | AppError::Cancelled,
            ) => None,
            InvokeError::App(_) | InvokeError::Trap(_) | InvokeError::InvalidArguments(_) => {
                Some(Vec::new())
            }
            _ => None,
        }
    }

    fn cache_discovered_hooks(
        &self,
        id: &str,
        reg_id: u64,
        generation: u64,
        validated: Vec<HookKind>,
    ) {
        let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(entry) = st.plugins.get_mut(id)
            && entry.reg_id == reg_id
            && entry.generation == generation
        {
            entry.subscribed_hooks = Some(validated);
        }
    }

    async fn query_plugin_hooks(
        backend: &ComponentBackend,
        cancel_rx: watch::Receiver<bool>,
    ) -> Option<Vec<HookKind>> {
        let host: Arc<dyn AppHost> = Arc::new(PureSpecHost);
        match backend.hooks_subscribed(Vec::new(), host, Some(cancel_rx)).await {
            Ok(h) => Some(h),
            Err(ref e) => Self::classify_hook_discovery_err(e),
        }
    }

    /// Populates cached `sbm:app/hooks.subscribed()` declarations concurrently
    /// for every enabled hook-exporting plugin whose generation is uncached.
    pub async fn hydrate_hooks(&self) {
        let uncached: Vec<_> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter(|p| p.enabled && p.has_hooks && p.subscribed_hooks.is_none())
                .map(|p| {
                    (
                        p.manifest.id(),
                        p.reg_id,
                        p.generation,
                        p.backend.clone(),
                        p.scope_cancel.subscribe(),
                    )
                })
                .collect()
        };
        if uncached.is_empty() {
            return;
        }
        let mut join_set = tokio::task::JoinSet::new();
        for (id, reg_id, generation, lazy_backend, cancel_rx) in uncached {
            join_set.spawn(async move {
                let Ok(backend) = Self::resolve_backend(lazy_backend, cancel_rx.clone()).await else {
                    return (id, reg_id, generation, None);
                };
                let hooks = Self::query_plugin_hooks(&backend, cancel_rx).await;
                (id, reg_id, generation, hooks)
            });
        }
        while let Some(joined) = join_set.join_next().await {
            if let Ok((id, reg_id, generation, Some(validated))) = joined {
                self.cache_discovered_hooks(&id, reg_id, generation, validated);
            }
        }
    }

    /// Dispatches a typed lifecycle [`HookEvent`] concurrently to every enabled
    /// plugin that subscribed to `event.kind()`. Cached subscribers begin
    /// delivery immediately without waiting for unrelated uncached discovery,
    /// and failures or timeouts in one plugin never block others.
    pub async fn dispatch_hook<F>(&self, event: &HookEvent, host_for: F) -> Vec<(String, Result<(), InvokeFailure>)>
    where
        F: FnMut(&str) -> Arc<dyn AppHost>,
    {
        self.dispatch_hook_filtered(event, None, host_for).await
    }

    /// Same as [`dispatch_hook`], skipping any plugin IDs listed in [excluded_ids].
    pub async fn dispatch_hook_filtered<F>(
        &self,
        event: &HookEvent,
        excluded_ids: Option<&BTreeSet<String>>,
        mut host_for: F,
    ) -> Vec<(String, Result<(), InvokeFailure>)>
    where
        F: FnMut(&str) -> Arc<dyn AppHost>,
    {
        let kind = event.kind();
        let candidates: Vec<_> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter(|p| p.enabled && p.has_hooks)
                .filter(|p| match &p.subscribed_hooks {
                    Some(hooks) => hooks.contains(&kind),
                    None => true,
                })
                .filter_map(|p| {
                    let id = p.manifest.id();
                    if excluded_ids.is_some_and(|ex| ex.contains(&id)) {
                        return None;
                    }
                    Some((
                        id,
                        p.reg_id,
                        p.generation,
                        p.backend.clone(),
                        p.effective_permissions(),
                        p.subscribed_hooks.clone(),
                        p.scope_cancel.subscribe(),
                    ))
                })
                .collect()
        };
        if candidates.is_empty() {
            return Vec::new();
        }
        let mut join_set = tokio::task::JoinSet::new();
        for (idx, (id, reg_id, generation, lazy_backend, perms, cached, cancel_rx)) in
            candidates.into_iter().enumerate()
        {
            let host = host_for(&id);
            let ev = event.clone();
            join_set.spawn(async move {
                let backend = match Self::resolve_backend(lazy_backend, cancel_rx.clone()).await {
                    Ok(b) => b,
                    Err(e) => {
                        return (idx, id, reg_id, generation, None, Some(Err(InvokeFailure::Manager(e))));
                    }
                };
                let discovered = if cached.is_none() {
                    let hooks = Self::query_plugin_hooks(&backend, cancel_rx.clone()).await;
                    let should_run = hooks.as_ref().is_some_and(|list| list.contains(&kind));
                    if !should_run {
                        return (idx, id, reg_id, generation, hooks, None);
                    }
                    hooks
                } else {
                    None
                };
                let res = backend
                    .invoke_hook(&ev, perms, host, Some(cancel_rx))
                    .await
                    .map_err(InvokeFailure::Invoke);
                (idx, id, reg_id, generation, discovered, Some(res))
            });
        }
        let mut indexed = Vec::new();
        while let Some(joined) = join_set.join_next().await {
            if let Ok((idx, id, reg_id, generation, discovered, outcome)) = joined {
                if let Some(validated) = discovered {
                    self.cache_discovered_hooks(&id, reg_id, generation, validated);
                }
                if let Some(res) = outcome {
                    indexed.push((idx, id, res));
                }
            }
        }
        indexed.sort_by_key(|(idx, _, _)| *idx);
        indexed.into_iter().map(|(_, id, res)| (id, res)).collect()
    }

    /// Returns whether at least one enabled plugin exports `sbm:app/probes`.
    pub fn has_any_probe_plugins(&self) -> bool {
        let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
        st.plugins
            .values()
            .any(|p| p.enabled && p.has_probes)
    }

    /// Plans due background probes for [target_id] running [target_os] at
    /// [now_ms], lazily caching validated `probes.spec()` per plugin generation.
    pub async fn plan_probes(
        &self,
        target_id: &str,
        target_os: &str,
        focused: bool,
        now_ms: u64,
    ) -> ProbePlan {
        self.plan_probes_filtered(target_id, target_os, focused, now_ms, None)
            .await
    }

    /// Same as [`plan_probes`], skipping discovery and scheduling for plugin
    /// IDs listed in [excluded_ids] (e.g. disallowed by per-server scope).
    pub async fn plan_probes_filtered(
        &self,
        target_id: &str,
        target_os: &str,
        focused: bool,
        now_ms: u64,
        excluded_ids: Option<&BTreeSet<String>>,
    ) -> ProbePlan {
        // 1. Discover any enabled probe plugins whose `spec()` is not yet cached.
        let uncached: Vec<_> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter(|p| p.enabled && p.has_probes && p.probe_defs.is_none())
                .filter_map(|p| {
                    let id = p.manifest.id();
                    if excluded_ids.is_some_and(|ex| ex.contains(&id)) {
                        return None;
                    }
                    Some((
                        id,
                        p.reg_id,
                        p.generation,
                        p.backend.clone(),
                        p.scope_cancel.subscribe(),
                    ))
                })
                .collect()
        };

        if !uncached.is_empty() {
            let mut join_set = tokio::task::JoinSet::new();
            for (id, reg_id, generation, lazy_backend, cancel_rx) in uncached {
                join_set.spawn(async move {
                    let backend = match Self::resolve_backend(lazy_backend, cancel_rx.clone()).await {
                        Ok(b) => b,
                        Err(
                            ManagerError::Compile(_)
                            | ManagerError::IdMismatch { .. }
                            | ManagerError::PublisherChanged
                            | ManagerError::PermissionsChanged
                            | ManagerError::Package(_),
                        ) => {
                            // Deterministic verification/compilation failure: cache empty
                            // probe set for this generation so server polls do not loop-retry.
                            return (id, reg_id, generation, Some(Vec::new()));
                        }
                        Err(_) => return (id, reg_id, generation, None),
                    };
                    let host: Arc<dyn AppHost> = Arc::new(PureSpecHost);
                    // Leave `probe_defs` unset on runtime/transient failures so
                    // re-enabling or a later tick retries discovery. Cache
                    // `Vec::new()` only for deterministic spec validation errors.
                    let discovered = match backend.probe_spec(Vec::new(), host, Some(cancel_rx)).await {
                        Ok(raw) => Some(validate_probe_defs(&raw).unwrap_or_default()),
                        Err(_) => None,
                    };
                    (id, reg_id, generation, discovered)
                });
            }
            while let Some(joined) = join_set.join_next().await {
                if let Ok((id, reg_id, generation, Some(validated))) = joined {
                    let mut st = self.state.lock().unwrap_or_else(|e| e.into_inner());
                    if let Some(entry) = st.plugins.get_mut(&id)
                        && entry.reg_id == reg_id
                        && entry.generation == generation
                    {
                        entry.probe_defs = Some(validated);
                    }
                }
            }
        }

        // 2. Snapshot registered probes for all enabled plugins.
        let registered: Vec<RegisteredPluginProbes> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter(|p| p.enabled && p.has_probes)
                .filter_map(|p| {
                    let plugin_id = p.manifest.id();
                    if excluded_ids.is_some_and(|ex| ex.contains(&plugin_id)) {
                        return None;
                    }
                    let probes = p.probe_defs.as_ref()?;
                    if probes.is_empty() {
                        return None;
                    }
                    Some(RegisteredPluginProbes {
                        plugin_id,
                        reg_id: p.reg_id,
                        generation: p.generation,
                        approved_permissions: p.effective_permissions(),
                        probes: probes.clone(),
                    })
                })
                .collect()
        };

        if registered.is_empty() {
            return ProbePlan {
                target_id: target_id.to_string(),
                items: Vec::new(),
            };
        }

        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .plan_due(target_id, target_os, focused, now_ms, &registered)
    }

    /// Drops scheduled probe timing state for a removed or reconfigured target.
    pub fn remove_probe_target(&self, target_id: &str) {
        self.probe_scheduler
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove_target(target_id);
    }

    /// Delivers collected probe payloads to [id]'s `probes.parse()` export.
    /// When [expected_identity] (`(reg_id, generation)`) is provided and no
    /// longer matches the live plugin registration/generation (e.g. after a
    /// reload or remove+reinstall), returns [`ManagerError::Superseded`].
    pub async fn invoke_probe_parse(
        &self,
        id: &str,
        expected_identity: Option<(u64, u64)>,
        results: &[ProbeResult],
        host: Arc<dyn AppHost>,
        caller_cancel: Option<watch::Receiver<bool>>,
    ) -> Result<(), InvokeFailure> {
        let (lazy_backend, permissions, scope_rx) = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            let entry = st
                .plugins
                .get(id)
                .ok_or_else(|| InvokeFailure::Manager(ManagerError::NotFound(id.to_string())))?;
            if !entry.enabled {
                return Err(InvokeFailure::Manager(ManagerError::Disabled(id.to_string())));
            }
            if expected_identity
                .is_some_and(|(reg_id, generation)| entry.reg_id != reg_id || entry.generation != generation)
            {
                return Err(InvokeFailure::Manager(ManagerError::Superseded(id.to_string())));
            }
            (
                entry.backend.clone(),
                entry.effective_permissions(),
                entry.scope_cancel.subscribe(),
            )
        };

        let (cancel_rx, _merge_guard) = merge_cancel_receivers(scope_rx.clone(), caller_cancel);
        let backend =
            Self::resolve_backend_cancellable(lazy_backend, scope_rx, cancel_rx.clone()).await?;

        backend
            .probe_parse(results, permissions, host, Some(cancel_rx))
            .await
            .map_err(InvokeFailure::Invoke)
    }

    /// Scans all mounted dev directories and triggers atomic hot reload for
    /// any plugin whose `manifest.json` or `backend.wasm` changed on disk.
    pub fn poll_dev_reloads(&self, locale: &str) -> Vec<String> {
        let candidates: Vec<(String, PathBuf, String)> = {
            let st = self.state.lock().unwrap_or_else(|e| e.into_inner());
            st.plugins
                .values()
                .filter_map(|p| match &p.source {
                    PluginSource::DevDir { dir } => {
                        Some((p.manifest.id(), dir.clone(), p.content_digest.clone()))
                    }
                    PluginSource::Installed { .. } => None,
                })
                .collect()
        };
        let mut reloaded = Vec::new();
        for (id, dir, prev_digest) in candidates {
            let Ok(pkg) = load_dev_dir(&dir) else { continue };
            if pkg.content_digest != prev_digest && self.reload(&id, locale).is_ok() {
                reloaded.push(id);
            }
        }
        reloaded
    }

    /// Spawns a background dev-directory watcher that polls mounted plugin
    /// directories every [interval] and triggers atomic hot reloads off the
    /// Tokio worker threads (`spawn_blocking`). Sending `true` or dropping the
    /// returned sender stops the watcher cleanly.
    pub fn spawn_dev_watcher(self: &Arc<Self>, interval: Duration) -> watch::Sender<bool> {
        let (stop_tx, mut stop_rx) = watch::channel(false);
        let mgr = Arc::clone(self);
        tokio::spawn(async move {
            let mut last_mtimes: BTreeMap<String, (Option<SystemTime>, Option<SystemTime>)> = BTreeMap::new();
            let mut ticker = tokio::time::interval(interval);
            ticker.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
            loop {
                tokio::select! {
                    changed = stop_rx.changed() => {
                        if changed.is_err() || *stop_rx.borrow() {
                            break;
                        }
                    }
                    _ = ticker.tick() => {}
                }
                let dirs: Vec<(String, PathBuf)> = {
                    let st = mgr.state.lock().unwrap_or_else(|e| e.into_inner());
                    st.plugins
                        .values()
                        .filter_map(|p| match &p.source {
                            PluginSource::DevDir { dir } => Some((p.manifest.id(), dir.clone())),
                            PluginSource::Installed { .. } => None,
                        })
                        .collect()
                };
                if dirs.is_empty() {
                    last_mtimes.clear();
                    // Park with zero polling wakeups until a dev directory is mounted.
                    tokio::select! {
                        changed = stop_rx.changed() => {
                            if changed.is_err() || *stop_rx.borrow() {
                                break;
                            }
                        }
                        _ = mgr.dev_watch_notify.notified() => {}
                    }
                    continue;
                }
                let live_ids: BTreeSet<String> = dirs.iter().map(|(id, _)| id.clone()).collect();
                last_mtimes.retain(|id, _| live_ids.contains(id));

                let snapshot_prev = last_mtimes.clone();
                let mgr_bg = Arc::clone(&mgr);
                let updated = tokio::task::spawn_blocking(move || {
                    let mut next = snapshot_prev;
                    for (id, dir) in dirs {
                        let pair = (
                            std::fs::metadata(dir.join("manifest.json")).and_then(|m| m.modified()).ok(),
                            std::fs::metadata(dir.join("backend.wasm")).and_then(|m| m.modified()).ok(),
                        );
                        let changed = match next.get(&id) {
                            Some(prev) => *prev != pair,
                            None => false,
                        };
                        next.insert(id.clone(), pair);
                        if changed {
                            let _ = mgr_bg.reload(&id, "en");
                        }
                    }
                    next
                })
                .await;
                if let Ok(next) = updated {
                    last_mtimes = next;
                }
            }
        });
        stop_tx
    }
}

fn preview_of(pkg: &LoadedPackage, locale: &str) -> PackagePreview {
    PackagePreview {
        id: pkg.manifest.id(),
        version: pkg.manifest.version.clone(),
        title: pkg.manifest.title_for(locale),
        description: pkg.manifest.description_for(locale),
        glyph: pkg.manifest.glyph.clone(),
        tone: pkg.manifest.tone.clone(),
        permissions: pkg.manifest.permissions.clone(),
        os: pkg.manifest.os.clone(),
        card_slot: pkg.manifest.card_slot.clone(),
        signer: pkg.signer.clone(),
        has_web_ui: pkg.has_web_ui,
    }
}

#[derive(Debug)]
pub enum InvokeFailure {
    Manager(ManagerError),
    Invoke(InvokeError),
}
