//! Shared Wasmtime engine with platform-appropriate execution backend
//! (Pulley bytecode interpreter on iOS and 32-bit targets, Cranelift native
//! elsewhere) and race-free disk-backed `.cwasm` caching.

use std::path::{Path, PathBuf};
use std::sync::{Condvar, Mutex, OnceLock};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

use wasmtime::component::Component;
use wasmtime::{Config, Engine};

/// Epoch tick period used for cooperative guest preemption.
pub const EPOCH_TICK: Duration = Duration::from_millis(10);

static TMP_SEQ: AtomicU64 = AtomicU64::new(0);

/// Tracks active Wasmtime invocations so `sbm-wasm-epoch` parks with zero
/// background wakeups when no guest code is executing.
fn epoch_activity() -> &'static (Mutex<usize>, Condvar) {
    static ACTIVITY: OnceLock<(Mutex<usize>, Condvar)> = OnceLock::new();
    ACTIVITY.get_or_init(|| (Mutex::new(0), Condvar::new()))
}

/// RAII guard keeping the Wasmtime epoch ticker awake while guest code runs.
/// Each `Store` owns at most one, set and cleared from its call hook.
pub(crate) struct EpochActivityGuard;

pub(crate) fn enter_epoch_activity() -> EpochActivityGuard {
    let (lock, cvar) = epoch_activity();
    let mut active = lock.lock().unwrap_or_else(|e| e.into_inner());
    *active += 1;
    if *active == 1 {
        cvar.notify_all();
    }
    EpochActivityGuard
}

/// Number of stores currently executing guest code (diagnostics/tests).
#[doc(hidden)]
pub fn epoch_active_stores() -> usize {
    *epoch_activity().0.lock().unwrap_or_else(|e| e.into_inner())
}

impl Drop for EpochActivityGuard {
    fn drop(&mut self) {
        let (lock, _) = epoch_activity();
        let mut active = lock.lock().unwrap_or_else(|e| e.into_inner());
        *active = active.saturating_sub(1);
    }
}

/// Whether this target platform must run under the Pulley bytecode interpreter.
pub const fn platform_requires_pulley() -> bool {
    cfg!(target_os = "ios")
        || cfg!(target_pointer_width = "32")
        || cfg!(all(target_arch = "arm", target_os = "android"))
}

const fn pulley_target_name() -> &'static str {
    if cfg!(target_pointer_width = "32") { "pulley32" } else { "pulley64" }
}

/// Builds a fresh Wasmtime [`Engine`] configured for this platform.
pub fn build_engine(force_pulley: bool) -> wasmtime::Result<Engine> {
    let mut cfg = Config::new();
    cfg.wasm_component_model(true).epoch_interruption(true);
    let use_pulley = force_pulley || platform_requires_pulley();
    if use_pulley {
        #[cfg(feature = "pulley")]
        {
            cfg.target(pulley_target_name())?;
            cfg.signals_based_traps(false);
            cfg.memory_guard_size(0);
            cfg.memory_reservation(0);
            cfg.memory_reservation_for_growth(0);
        }
        #[cfg(not(feature = "pulley"))]
        {
            return Err(wasmtime::format_err!(
                "pulley target requested on a build without `sbm_app_runtime/pulley` feature"
            ));
        }
    } else if cfg!(target_os = "android") {
        // Avoid colliding with Android ART's SIGSEGV signal chain and conserve
        // virtual address space on mobile while keeping Cranelift native speed.
        cfg.signals_based_traps(false);
        cfg.memory_guard_size(0);
        cfg.memory_reservation(0);
        cfg.memory_reservation_for_growth(0);
    }
    let engine = Engine::new(&cfg)?;
    let ticker = engine.weak();
    std::thread::Builder::new()
        .name("sbm-wasm-epoch".into())
        .spawn(move || {
            let (lock, cvar) = epoch_activity();
            loop {
                {
                    let mut active = lock.lock().unwrap_or_else(|e| e.into_inner());
                    while *active == 0 {
                        if ticker.upgrade().is_none() {
                            return;
                        }
                        let (guard, _) = cvar
                            .wait_timeout(active, Duration::from_secs(30))
                            .unwrap_or_else(|e| e.into_inner());
                        active = guard;
                    }
                }
                let Some(engine) = ticker.upgrade() else {
                    return;
                };
                engine.increment_epoch();
                drop(engine);
                let active = lock.lock().unwrap_or_else(|e| e.into_inner());
                if *active > 0 {
                    let _ = cvar.wait_timeout(active, EPOCH_TICK);
                }
            }
        })
        .expect("spawn wasm epoch thread");
    Ok(engine)
}

/// Process-wide shared [`Engine`] for Monitor and App plugin execution.
pub fn shared_engine() -> &'static Engine {
    static ENGINE: OnceLock<Engine> = OnceLock::new();
    ENGINE.get_or_init(|| build_engine(false).expect("wasmtime engine"))
}

fn cache_path_for(engine: &Engine, digest: &str, cache: &Path) -> PathBuf {
    if engine.is_pulley() {
        cache.join(format!("{digest}-{}.cwasm", pulley_target_name()))
    } else {
        // Keep `<digest>.cwasm` on native hosts for full compatibility with
        // existing Monitor disk caches.
        cache.join(format!("{digest}.cwasm"))
    }
}

/// Atomically writes [bytes] to [dest] using a unique per-write temporary file
/// so concurrent writers never truncate or rename each other's partial file.
pub(crate) fn atomic_write_unique(dest: &Path, bytes: &[u8]) -> std::io::Result<()> {
    use std::io::Write;

    if let Some(parent) = dest.parent() {
        std::fs::create_dir_all(parent)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let _ = std::fs::set_permissions(parent, std::fs::Permissions::from_mode(0o700));
        }
    }
    let seq = TMP_SEQ.fetch_add(1, Ordering::Relaxed);
    let pid = std::process::id();
    let file_name = dest
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or("tmp");
    let tmp = dest.with_file_name(format!(".{file_name}.{pid}.{seq}.part"));
    let mut opts = std::fs::OpenOptions::new();
    opts.write(true).create_new(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        opts.mode(0o600);
    }
    let write_res = opts.open(&tmp).and_then(|mut f| {
        f.write_all(bytes)?;
        f.sync_all()
    });
    if let Err(e) = write_res {
        let _ = std::fs::remove_file(&tmp);
        return Err(e);
    }
    if let Err(e) = std::fs::rename(&tmp, dest) {
        let _ = std::fs::remove_file(&tmp);
        return Err(e);
    }
    Ok(())
}

/// Loads a component from disk cache when available, otherwise compiles
/// [wasm_bytes] and atomically caches the serialized artifact.
pub fn load_component_cached(
    engine: &Engine,
    wasm_bytes: &[u8],
    digest: &str,
    cache: &Path,
) -> Result<Component, String> {
    let cached = cache_path_for(engine, digest, cache);
    // SAFETY: cached files are written exclusively by this runtime using
    // unique temporary files + atomic rename under a content-addressed key;
    // incompatible wasmtime builds are rejected by `deserialize_file`.
    match unsafe { Component::deserialize_file(engine, &cached) } {
        Ok(c) => Ok(c),
        Err(_) => {
            let component = Component::from_binary(engine, wasm_bytes)
                .map_err(|e| format!("invalid component: {e}"))?;
            if let Ok(serialized) = component.serialize() {
                let _ = atomic_write_unique(&cached, &serialized);
            }
            Ok(component)
        }
    }
}

/// Removes cached `.cwasm` artifacts for [digest] across backend tags.
pub fn remove_cached_component(digest: &str, cache: &Path) {
    let _ = std::fs::remove_file(cache.join(format!("{digest}.cwasm")));
    for tag in ["native", "pulley64", "pulley32"] {
        let _ = std::fs::remove_file(cache.join(format!("{digest}-{tag}.cwasm")));
    }
}
