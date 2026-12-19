use std::path::PathBuf;
use std::process::Command;
use std::sync::{Arc, OnceLock};
use std::time::{Duration, Instant};

use async_trait::async_trait;
use serde_json::json;
use tempfile::tempdir;
use tokio::sync::watch;

use sbm_app_runtime::engine::build_engine;
use sbm_app_runtime::runtime::{
    AppError, AppHost, ComponentBackend, ExecOutput, ExportKind, InvokeError, ResidentPoolConfig,
};

fn build_probe_wasm() -> &'static [u8] {
    static BYTES: OnceLock<Vec<u8>> = OnceLock::new();
    BYTES.get_or_init(|| {
        let probe_dir = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../monitor/tests/apps/probe");
        let wasm_path = probe_dir.join("target/wasm32-wasip2/release/sbm_app_probe.wasm");
        if !wasm_path.exists() {
            let status = Command::new("cargo")
                .args(["build", "--release", "--target", "wasm32-wasip2"])
                .current_dir(&probe_dir)
                .status()
                .expect("cargo build probe wasm");
            assert!(status.success(), "building sbm_app_probe failed");
        }
        std::fs::read(&wasm_path).expect("read sbm_app_probe.wasm")
    })
}

struct ScopedHost {
    key: Option<String>,
}

#[async_trait]
impl AppHost for ScopedHost {
    fn resident_key(&self) -> Option<String> {
        self.key.clone()
    }

    async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
        Ok(ExecOutput {
            status: 0,
            stdout: format!("ok:{script}").into_bytes(),
            stderr: vec![],
        })
    }

    async fn exec_root(&self, script: String) -> Result<ExecOutput, AppError> {
        Ok(ExecOutput {
            status: 0,
            stdout: format!("root:{script}").into_bytes(),
            stderr: vec![],
        })
    }
}

fn echo_args(text: &str, count: u32) -> serde_json::Value {
    json!({
        "text": text,
        "count": count,
        "tags": ["a", "b"],
        "maybeNote": "note",
        "shade": "light",
        "shape": { "tag": "circle", "val": 3 },
    })
}

#[tokio::test]
async fn resident_reuse_isolation_lru_and_detached_host() {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let engine = build_engine(false).unwrap();
    let backend = ComponentBackend::load_with_engine_and_pool(
        engine,
        wasm,
        "probe-resident-test",
        cache.path(),
        ResidentPoolConfig {
            max_slots: 2,
            ..ResidentPoolConfig::default()
        },
    )
    .unwrap();

    // 1. First call for srv-a is a miss; subsequent calls reuse the resident Store.
    let host_a = Arc::new(ScopedHost { key: Some("srv-a".into()) });
    let res = backend
        .invoke(ExportKind::Api, "echo", &echo_args("one", 1), vec![], host_a.clone(), None)
        .await
        .unwrap();
    assert_eq!(res["text"], "one");
    // DetachedHost invariant: idle Store must NOT retain the caller's Arc<AppHost>.
    assert_eq!(Arc::strong_count(&host_a), 1, "idle Store leaked caller host Arc");
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (0, 1, 0, 1));

    // 2. Same scope + same permissions hit the resident Store; shrinking or
    //    changing permissions isolates into a separate Store so prior privileged
    //    linear memory is never reused under lower permissions.
    let res2 = backend
        .invoke(ExportKind::Api, "echo", &echo_args("two", 2), vec![], host_a.clone(), None)
        .await
        .unwrap();
    assert_eq!(res2["text"], "two");
    assert_eq!(backend.pool_stats().hits, 1);

    let out = backend
        .invoke(
            ExportKind::Api,
            "run",
            &json!({ "script": "id" }),
            vec!["process".into()],
            host_a.clone(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(out, "ok:id");
    assert_eq!(backend.pool_stats().misses, 2);
    assert_eq!(backend.pool_stats().idle, 2);

    // Calling back with empty permissions hits the original `[]` Store (not the
    // `["process"]` Store), enforces permission denial, and discards the Store
    // because the WIT call returned `Err(PermissionDenied)`.
    let denied = backend
        .invoke(
            ExportKind::Api,
            "run",
            &json!({ "script": "id" }),
            vec![],
            host_a.clone(),
            None,
        )
        .await;
    assert!(matches!(denied, Err(InvokeError::App(AppError::PermissionDenied(ref p))) if p == "process"));
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (2, 2, 1, 1));

    // 3. Application errors (`Result::Err(AppError)`) discard the Store so any
    //    partial guest state (e.g. a busy flag) never leaks into retries.
    let refused = backend
        .invoke(ExportKind::Api, "refuse", &json!({}), vec![], host_a.clone(), None)
        .await;
    assert!(matches!(refused, Err(InvokeError::App(AppError::FailedPrecondition(_)))));
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (2, 3, 2, 1));

    // 4. Separate server scope fills slot 2, then a 3rd distinct scope evicts LRU.
    let host_b = Arc::new(ScopedHost { key: Some("srv-b".into()) });
    backend
        .invoke(ExportKind::Api, "echo", &echo_args("b", 2), vec![], host_b, None)
        .await
        .unwrap();
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (2, 4, 2, 2));

    let host_c = Arc::new(ScopedHost { key: Some("srv-c".into()) });
    backend
        .invoke(ExportKind::Api, "echo", &echo_args("c", 3), vec![], host_c, None)
        .await
        .unwrap();
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (2, 5, 3, 2));

    // 5. Any call that executes `exec_root` is evicted on return even when it succeeds.
    let root_out = backend
        .invoke(
            ExportKind::Api,
            "asRoot",
            &json!({ "script": "whoami" }),
            vec!["root".into()],
            host_a.clone(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(root_out, "root:whoami");
    let st = backend.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (2, 6, 4, 2));

    // 6. Unscoped calls (`resident_key() == None`) and Jobs bypass the resident pool.
    let host_none = Arc::new(ScopedHost { key: None });
    backend
        .invoke(ExportKind::Api, "echo", &echo_args("none", 4), vec![], host_none, None)
        .await
        .unwrap();
    backend
        .invoke(ExportKind::Job, "count", &json!({ "lines": 2 }), vec![], host_a.clone(), None)
        .await
        .unwrap();
    let st_after = backend.pool_stats();
    assert_eq!((st_after.hits, st_after.misses, st_after.evictions, st_after.idle), (2, 6, 4, 2));

    // 7. trim_idle(Duration::ZERO) drains all idle Stores.
    assert_eq!(backend.trim_idle(Duration::ZERO), 2);
    let st = backend.pool_stats();
    assert_eq!(st.idle, 0);
    assert_eq!(st.evictions, 6);
}

#[tokio::test]
async fn trap_timeout_cancel_and_memory_ceiling_evict_dirty_stores() {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let engine = build_engine(false).unwrap();
    let backend = ComponentBackend::load_with_engine_and_pool(
        engine.clone(),
        wasm,
        "probe-evict-test",
        cache.path(),
        ResidentPoolConfig::default(),
    )
    .unwrap();
    let host = Arc::new(ScopedHost { key: Some("srv-a".into()) });

    // Seed one idle Store.
    backend
        .invoke(ExportKind::Api, "echo", &echo_args("warm", 1), vec![], host.clone(), None)
        .await
        .unwrap();
    assert_eq!(backend.pool_stats().idle, 1);

    // Pre-cancelled token must NOT checkout or evict the idle Store.
    let (tx, rx) = watch::channel(true);
    let err = backend
        .invoke(ExportKind::Api, "echo", &echo_args("nope", 1), vec![], host.clone(), Some(rx))
        .await;
    drop(tx);
    assert!(matches!(err, Err(InvokeError::Cancelled)));
    assert_eq!(backend.pool_stats().idle, 1);
    assert_eq!(backend.pool_stats().evictions, 0);

    // OOM trap must evict the dirty Store instead of returning it to the pool.
    let err = backend
        .invoke(ExportKind::Api, "grow", &json!({}), vec![], host.clone(), None)
        .await;
    assert!(matches!(err, Err(InvokeError::Trap(_))));
    assert_eq!(backend.pool_stats().idle, 0);
    assert_eq!(backend.pool_stats().evictions, 1);

    // Next call gets a fresh working Store.
    let ok = backend
        .invoke(ExportKind::Api, "echo", &echo_args("recovered", 2), vec![], host.clone(), None)
        .await
        .unwrap();
    assert_eq!(ok["text"], "recovered");
    assert_eq!(backend.pool_stats().idle, 1);

    // Wall-clock timeout on spin must evict the timed-out Store.
    let err = backend
        .invoke_with_wall(
            ExportKind::Api,
            "spin",
            &json!({}),
            vec![],
            host.clone(),
            None,
            Duration::from_millis(60),
        )
        .await;
    assert!(matches!(err, Err(InvokeError::DeadlineExceeded)));
    assert_eq!(backend.pool_stats().idle, 0);
    assert_eq!(backend.pool_stats().evictions, 2);

    // Memory ceiling guard evicts even a successful call whose linear memory exceeds cap.
    let tight = ComponentBackend::load_with_engine_and_pool(
        engine.clone(),
        wasm,
        "probe-evict-test",
        cache.path(),
        ResidentPoolConfig {
            max_slots: 2,
            max_resident_memory: 1,
            ..ResidentPoolConfig::default()
        },
    )
    .unwrap();
    let ok = tight
        .invoke(ExportKind::Api, "echo", &echo_args("tight", 3), vec![], host.clone(), None)
        .await
        .unwrap();
    assert_eq!(ok["text"], "tight");
    let st = tight.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (0, 1, 1, 0));

    // The process-wide budget evicts a Store that fits its own pool's limits.
    let global = ComponentBackend::load_with_engine_and_pool(
        engine,
        wasm,
        "probe-global-budget-test",
        cache.path(),
        ResidentPoolConfig {
            max_slots: 2,
            max_global_resident_memory: 1,
            ..ResidentPoolConfig::default()
        },
    )
    .unwrap();
    global
        .invoke(ExportKind::Api, "echo", &echo_args("global", 4), vec![], host, None)
        .await
        .unwrap();
    let st = global.pool_stats();
    assert_eq!((st.hits, st.misses, st.evictions, st.idle), (0, 1, 1, 0));
}

#[tokio::test]
async fn trim_zero_prevents_in_flight_store_from_reentering_pool() {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let engine = build_engine(false).unwrap();
    let backend = Arc::new(
        ComponentBackend::load_with_engine_and_pool(
            engine,
            wasm,
            "probe-drain-epoch-test",
            cache.path(),
            ResidentPoolConfig::default(),
        )
        .unwrap(),
    );

    let (entered_tx, mut entered_rx) = watch::channel(false);
    let (release_tx, release_rx) = watch::channel(false);

    struct BlockingHost {
        entered: watch::Sender<bool>,
        release: watch::Receiver<bool>,
    }

    #[async_trait]
    impl AppHost for BlockingHost {
        fn resident_key(&self) -> Option<String> {
            Some("srv-drain".into())
        }

        async fn exec(&self, script: String, _stdin: Option<Vec<u8>>) -> Result<ExecOutput, AppError> {
            let _ = self.entered.send(true);
            let mut rx = self.release.clone();
            while !*rx.borrow() {
                if rx.changed().await.is_err() {
                    break;
                }
            }
            Ok(ExecOutput {
                status: 0,
                stdout: script.into_bytes(),
                stderr: vec![],
            })
        }
    }

    let host = Arc::new(BlockingHost {
        entered: entered_tx,
        release: release_rx,
    });
    let be = backend.clone();
    let task = tokio::spawn(async move {
        be.invoke(
            ExportKind::Api,
            "run",
            &json!({ "script": "hi" }),
            vec!["process".into()],
            host,
            None,
        )
        .await
    });

    while !*entered_rx.borrow() {
        entered_rx.changed().await.unwrap();
    }
    // Drain all idle Stores while the call is mid-flight; when the call finishes,
    // its Store must be evicted rather than checked back into the drained pool.
    backend.trim_idle(Duration::ZERO);
    let _ = release_tx.send(true);
    let out = task.await.unwrap().unwrap();
    assert_eq!(out, "hi");
    let st = backend.pool_stats();
    assert_eq!((st.idle, st.evictions), (0, 1));
}

async fn bench_mode(label: &str, force_pulley: bool, iterations: usize) {
    let wasm = build_probe_wasm();
    let cache = tempdir().unwrap();
    let engine = build_engine(force_pulley).unwrap();
    let args = echo_args("benchmark-payload-0123456789", 42);
    let host = Arc::new(ScopedHost { key: Some("bench-srv".into()) });

    let ephemeral = ComponentBackend::load_with_engine_and_pool(
        engine.clone(),
        wasm,
        "probe-bench",
        cache.path(),
        ResidentPoolConfig {
            max_slots: 0,
            ..ResidentPoolConfig::default()
        },
    )
    .unwrap();
    let resident = ComponentBackend::load_with_engine_and_pool(
        engine,
        wasm,
        "probe-bench",
        cache.path(),
        ResidentPoolConfig::default(),
    )
    .unwrap();

    // Warmup 1 call each so first-call instantiation is separated from steady-state.
    ephemeral
        .invoke(ExportKind::Api, "echo", &args, vec![], host.clone(), None)
        .await
        .unwrap();
    resident
        .invoke(ExportKind::Api, "echo", &args, vec![], host.clone(), None)
        .await
        .unwrap();

    let t0 = Instant::now();
    for _ in 0..iterations {
        ephemeral
            .invoke(ExportKind::Api, "echo", &args, vec![], host.clone(), None)
            .await
            .unwrap();
    }
    let ephemeral_us = t0.elapsed().as_micros() as f64 / iterations as f64;

    let t1 = Instant::now();
    for _ in 0..iterations {
        resident
            .invoke(ExportKind::Api, "echo", &args, vec![], host.clone(), None)
            .await
            .unwrap();
    }
    let resident_us = t1.elapsed().as_micros() as f64 / iterations as f64;

    let st = resident.pool_stats();
    assert_eq!(st.hits as usize, iterations);
    assert_eq!(st.misses, 1);
    assert_eq!(st.evictions, 0);
    assert_eq!(st.idle, 1);

    let speedup = ephemeral_us / resident_us.max(0.001);
    eprintln!(
        "[bench:{label}] n={iterations} ephemeral={ephemeral_us:.1}us resident={resident_us:.1}us speedup={speedup:.2}x"
    );
}

#[tokio::test]
async fn benchmark_ephemeral_vs_resident_native_and_pulley() {
    bench_mode("cranelift-native", false, 50).await;
    #[cfg(feature = "pulley")]
    bench_mode("pulley64-ios-interp", true, 50).await;
}
