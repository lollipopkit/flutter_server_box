//! Desk apps' backends run by the agent (`docs/src/content/docs/development/desk-app-reference.md`): the
//! compiled components by package, and each app's job.

pub mod background;
pub mod catalog;
pub mod probes;
pub mod runtime;
pub mod store;
pub use sbm_app_runtime::{sign, value};

use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Instant;

use serde::Serialize;
use serde_json::Value;

use crate::stacks::job::{Job, JobSlot, JobView};
use crate::utils::lock::LockExt;
use runtime::{Backend, LoadError};

/// Calls running at once, across apps: each holds an instance (up to
/// `runtime::MAX_MEMORY`) until it ends.
const MAX_CALLS: usize = 8;
/// Jobs running at once, across apps (one per app): each holds an instance
/// for as long as it runs, so apart from the calls'.
const MAX_JOBS: usize = 4;
/// Background watches/scheduled tasks running at once across apps.
const MAX_BACKGROUND_RUNS: usize = 4;

/// How a job ended, beside its lines: the function's value or its error.
#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Outcome {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub value: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<Refusal>,
}

/// An app's own error or the host's, as the frame gets it.
#[derive(Clone, Serialize)]
pub struct Refusal {
    pub error: String,
    #[serde(skip_serializing_if = "String::is_empty")]
    pub message: String,
}

/// An app's job: the job (lines, state, cancel), the function it runs and how
/// it ended.
pub struct AppJob {
    pub job: Arc<Job>,
    pub function: String,
    pub outcome: Mutex<Option<Outcome>>,
}

/// An app's job as the frame reads it: the job's lines and state, its
/// function, and how it ended (`error` the app's or the host's refusal, one
/// key, never the job's own text beside it).
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct AppJobView {
    pub id: u64,
    pub kind: crate::stacks::job::JobKind,
    pub state: crate::stacks::job::JobState,
    pub lines: Vec<crate::stacks::job::Line>,
    pub next: u64,
    pub function: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub value: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<Refusal>,
}

impl AppJob {
    pub fn view(&self, since: u64) -> AppJobView {
        let JobView { id, kind, state, error, lines, next } = self.job.view(since);
        let Outcome { value, error: refusal } = self.outcome.locked().clone().unwrap_or(Outcome { value: None, error: None });
        // Ended with no outcome of the app's (the host's own failure): the
        // job's words.
        let error = refusal.or_else(|| error.map(|e| Refusal { error: e, message: String::new() }));
        AppJobView { id, kind, state, lines, next, function: self.function.clone(), value, error }
    }
}

/// One app's job slot and the job it holds, with its function and outcome.
#[derive(Default)]
struct Slot {
    slot: JobSlot,
    last: Option<Arc<AppJob>>,
}

pub struct Apps {
    /// `<database dir>/apps/cache`: compiled components (a protected tree).
    cache: PathBuf,
    /// `<database dir>/apps/data/<app id>`: each app's own folder.
    data: PathBuf,
    /// One cell per component, so concurrent first calls compile it once.
    backends: Mutex<HashMap<String, Arc<tokio::sync::OnceCell<Arc<Backend>>>>>,
    jobs: Mutex<HashMap<String, Slot>>,
    pub calls: Arc<tokio::sync::Semaphore>,
    pub job_slots: Arc<tokio::sync::Semaphore>,
    /// Concurrency cap for background watches and scheduled maintenance tasks.
    pub background_slots: Arc<tokio::sync::Semaphore>,
    /// Shared per-host metric data plane (`sbm:app/metrics`).
    pub metrics: Arc<sbm_app_runtime::metrics::MetricStore>,
    /// Isolated per-plugin SQLite stores (`apps/stores/<app_id>/store.db`).
    pub stores: Arc<store::PluginStoreManager>,
    /// Unified probe scheduler for approved wasm apps.
    pub probe_scheduler: Mutex<sbm_app_runtime::probes::ProbeScheduler>,
    /// Validated `probes.spec()` cache keyed by component `sha256`.
    pub probe_specs: Mutex<HashMap<String, Vec<sbm_app_runtime::probes::ProbeDef>>>,
    /// Validated `background.spec()` cache keyed by component `sha256`.
    pub background_specs: Mutex<HashMap<String, sbm_app_runtime::background::BackgroundSpec>>,
    /// Last execution timestamp per `(app_id, watch_id)` for interval pacing.
    pub watch_last_run: Mutex<HashMap<(String, String), Instant>>,
    /// In-flight guard preventing overlapping executions of the same watch or task.
    pub background_in_flight: Mutex<HashSet<(String, String)>>,
    /// Sliding-window rate limiter for `sbm:monitor/notify`.
    pub notice_limiter: Mutex<sbm_app_runtime::background::NoticeRateLimiter>,
    /// Per-app monotonic epoch bumped on install/upgrade/remove/approval so
    /// in-flight probe/background runs never write orphan state.
    pub probe_app_epochs: Mutex<HashMap<String, u64>>,
    /// Per-app cancellation signal sent when an app is removed, replaced, or
    /// re-approved so in-flight background watches/tasks stop immediately.
    background_cancels: Mutex<HashMap<String, tokio::sync::watch::Sender<bool>>>,
    /// Guards the background probe worker so monitoring ticks never overlap
    /// or block core telemetry collection.
    pub probe_running: Arc<AtomicBool>,
    /// One pass over the shipped apps at a time (`api::apps::keep_first_party`).
    pub first_party: tokio::sync::Mutex<()>,
}

impl Apps {
    pub fn dir_beside(db: &Path) -> PathBuf {
        db.parent().unwrap_or_else(|| Path::new(".")).join("apps")
    }

    pub fn new(db_file: Option<&Path>) -> Self {
        let dir = match db_file {
            Some(f) => std::path::absolute(Self::dir_beside(f)).unwrap_or_else(|_| Self::dir_beside(f)),
            None => {
                static NEXT_EPHEMERAL_DIR: AtomicU64 = AtomicU64::new(0);
                let seq = NEXT_EPHEMERAL_DIR.fetch_add(1, Ordering::Relaxed);
                std::env::temp_dir().join(format!("sbm-apps-{}-{seq}", std::process::id()))
            }
        };
        Self {
            cache: dir.join("cache"),
            data: dir.join("data"),
            backends: Mutex::default(),
            jobs: Mutex::default(),
            calls: Arc::new(tokio::sync::Semaphore::new(MAX_CALLS)),
            job_slots: Arc::new(tokio::sync::Semaphore::new(MAX_JOBS)),
            background_slots: Arc::new(tokio::sync::Semaphore::new(MAX_BACKGROUND_RUNS)),
            metrics: Arc::new(sbm_app_runtime::metrics::MetricStore::new()),
            stores: Arc::new(store::PluginStoreManager::new(dir.join("stores"))),
            probe_scheduler: Mutex::new(sbm_app_runtime::probes::ProbeScheduler::new()),
            probe_specs: Mutex::default(),
            background_specs: Mutex::default(),
            watch_last_run: Mutex::default(),
            background_in_flight: Mutex::default(),
            notice_limiter: Mutex::default(),
            probe_app_epochs: Mutex::default(),
            background_cancels: Mutex::default(),
            probe_running: Arc::new(AtomicBool::new(false)),
            first_party: tokio::sync::Mutex::const_new(()),
        }
    }

    /// The backend whose component's digest is [sha256], compiled from
    /// [bytes] (read only when it is not loaded yet) off the executor.
    pub async fn backend(&self, sha256: &str, bytes: impl FnOnce() -> Option<Vec<u8>> + Send + 'static) -> Result<Arc<Backend>, LoadError> {
        let cell = self.backends.locked().entry(sha256.to_string()).or_default().clone();
        let (sha, cache) = (sha256.to_string(), self.cache.clone());
        let result = cell
            .get_or_try_init(|| async move {
                let backend = tokio::task::spawn_blocking(move || {
                    let bytes = bytes().ok_or_else(|| LoadError::Invalid("missing".into()))?;
                    Backend::load(&bytes, &sha, &cache)
                })
                .await
                .map_err(|e| LoadError::Invalid(e.to_string()))??;
                Ok(Arc::new(backend))
            })
            .await
            .cloned();
        if result.is_err() {
            // Avoid leaking an empty OnceCell entry after a failed load when no
            // other caller holds the same cell.
            let mut backends = self.backends.locked();
            if backends.get(sha256).is_some_and(|cur| {
                Arc::ptr_eq(cur, &cell) && !cell.initialized() && Arc::strong_count(&cell) == 2
            }) {
                backends.remove(sha256);
            }
        }
        result
    }

    /// A package went (removed or replaced): its compiled component too.
    pub fn forget(&self, sha256: &str) {
        let removed = self.backends.locked().remove(sha256);
        self.probe_specs.locked().remove(sha256);
        self.background_specs.locked().remove(sha256);
        if let Some(cell) = removed
            && let Some(backend) = cell.get()
        {
            backend.trim_idle(std::time::Duration::ZERO);
        }
        sbm_app_runtime::engine::remove_cached_component(sha256, &self.cache);
    }

    /// Evicts idle resident Wasmtime Stores older than [max_age] across all
    /// loaded app backends.
    pub fn trim_idle_instances(&self, max_age: std::time::Duration) -> usize {
        let backends: Vec<Arc<Backend>> = self
            .backends
            .locked()
            .values()
            .filter_map(|c| c.get().cloned())
            .collect();
        backends.iter().map(|b| b.trim_idle(max_age)).sum()
    }

    /// Removes all metric series published by [app_id].
    pub fn remove_plugin_metrics(&self, app_id: &str) {
        self.metrics.remove_plugin(app_id);
    }

    /// Closes and removes [app_id]'s isolated persistent store (`apps/stores/<app_id>`).
    pub async fn remove_plugin_store(&self, app_id: &str) {
        self.stores.remove_plugin(app_id).await;
    }

    /// Drops cached probe and background state for [app_id], cancels any
    /// in-flight background runs, and bumps its epoch so finishing runs never
    /// commit orphan state.
    pub fn remove_plugin_probes(&self, app_id: &str) {
        self.probe_scheduler.locked().remove_plugin(app_id);
        self.watch_last_run.locked().retain(|(id, _), _| id != app_id);
        self.notice_limiter.locked().remove_plugin(app_id);
        if let Some(tx) = self.background_cancels.locked().remove(app_id) {
            let _ = tx.send(true);
        }
        let mut epochs = self.probe_app_epochs.locked();
        let entry = epochs.entry(app_id.to_string()).or_insert(0);
        *entry = entry.wrapping_add(1);
    }

    /// Subscribes to the cancellation signal for [app_id]'s background runs.
    pub fn background_cancel_rx(&self, app_id: &str) -> tokio::sync::watch::Receiver<bool> {
        let mut map = self.background_cancels.locked();
        map.entry(app_id.to_string())
            .or_insert_with(|| tokio::sync::watch::channel(false).0)
            .subscribe()
    }

    /// Returns the current lifecycle epoch for [app_id]'s probes.
    pub fn probe_app_epoch(&self, app_id: &str) -> u64 {
        self.probe_app_epochs.locked().get(app_id).copied().unwrap_or(0)
    }

    /// [app]'s own folder, made (0700) when it is not there.
    pub fn data_dir(&self, app: &str) -> std::io::Result<PathBuf> {
        let dir = self.data.join(app);
        std::fs::create_dir_all(&dir)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            std::fs::set_permissions(&dir, std::fs::Permissions::from_mode(0o700))?;
        }
        Ok(dir)
    }

    /// [app] went: its job cancelled and forgotten, so neither outlives it
    /// nor shows to an app installed under its id later; the job, to wait
    /// for.
    pub fn end_jobs(&self, app: &str) -> Option<Arc<AppJob>> {
        let last = self.jobs.locked().remove(app).and_then(|s| s.last)?;
        if last.job.running() {
            last.job.cancel();
        }
        Some(last)
    }

    /// [app] went: its folder too.
    pub fn forget_data(&self, app: &str) {
        let dir = self.data.join(app);
        if dir.exists()
            && let Err(e) = std::fs::remove_dir_all(&dir)
        {
            tracing::warn!("app {app}: removing {}: {e}", dir.display());
        }
    }

    /// A new job for [app], unless one is running.
    pub fn begin(&self, app: &str, function: &str) -> Option<Arc<AppJob>> {
        let mut jobs = self.jobs.locked();
        let entry = jobs.entry(app.to_string()).or_default();
        let job = entry.slot.begin(crate::stacks::job::JobKind::App)?;
        let app_job = Arc::new(AppJob { job, function: function.to_string(), outcome: Mutex::new(None) });
        entry.last = Some(app_job.clone());
        Some(app_job)
    }

    /// [app]'s job running now, or its last.
    pub fn job(&self, app: &str) -> Option<Arc<AppJob>> {
        self.jobs.locked().get(app).and_then(|s| s.last.clone())
    }
}
