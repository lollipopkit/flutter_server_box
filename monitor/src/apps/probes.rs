//! Unified background probe execution for Monitor-installed wasm apps.
//!
//! - Runs on a non-overlapping background worker spawned AFTER core
//!   `current_metrics` publication so slow probes never delay core monitoring
//!   cadence, velocity tracking, or alert rule checks.
//! - `read-files` probes execute via 0-fork `std::fs::read` against the shared
//!   two-tier allowlist (`status` vs `process`).
//! - `exec-cmd` probes execute via Monitor's bounded `api::exec::run` with
//!   per-probe timeout and output byte caps (never as root).
//! - App lifecycle epochs are verified before `probes.parse()` so removing or
//!   replacing an app mid-collection never republishes orphan metrics.

use std::collections::HashMap;
use std::sync::Arc;
use std::sync::atomic::Ordering;
use std::time::Duration;

use sbm_app_runtime::probes::{
    MAX_CMD_OUTPUT_BYTES, MIN_PROBE_TIMEOUT_MS, ProbeCmdOutput, ProbePayload, ProbeSource,
    RegisteredPluginProbes, monotonic_ms, read_files_local, validate_probe_defs,
};

use crate::api::server::AppState;
use crate::apps::runtime::Backend;
use crate::core::remote_access::Exec as ExecLimits;
use crate::utils::lock::LockExt;

const PROBE_TICK_TIMEOUT: Duration = Duration::from_secs(15);

struct RunningGuard(Arc<std::sync::atomic::AtomicBool>);

impl Drop for RunningGuard {
    fn drop(&mut self) {
        self.0.store(false, Ordering::Release);
    }
}

/// Spawns a non-overlapping background probe tick if no previous probe tick is
/// still running. Never blocks the core monitoring loop.
pub fn spawn_scheduled_probes(state: Arc<AppState>, focused: bool) {
    if state
        .apps
        .probe_running
        .compare_exchange(false, true, Ordering::AcqRel, Ordering::Acquire)
        .is_err()
    {
        return;
    }
    let running = state.apps.probe_running.clone();
    tokio::spawn(async move {
        let _guard = RunningGuard(running);
        if tokio::time::timeout(
            PROBE_TICK_TIMEOUT,
            run_scheduled_probes(&state, focused),
        )
        .await
        .is_err()
        {
            tracing::warn!("scheduled plugin probes timed out");
        }
    });
}

/// Runs one scheduled probe tick across all approved Monitor wasm apps.
pub async fn run_scheduled_probes(state: &Arc<AppState>, focused: bool) {
    run_scheduled_probes_at(state, focused, monotonic_ms(), std::env::consts::OS).await;
}

/// Deterministic entry point used by integration tests to control timestamp and OS.
pub async fn run_scheduled_probes_at(
    state: &Arc<AppState>,
    focused: bool,
    now_ms: u64,
    target_os: &str,
) {
    let rows: Vec<(String, String, String)> = match sqlx::query_as(
        "SELECT p.app_id, p.approved_permissions, f.sha256 \
         FROM desk_app_package p \
         JOIN desk_app_file f ON f.app_id = p.app_id AND f.path = 'backend.wasm' \
         WHERE p.approved_permissions IS NOT NULL",
    )
    .fetch_all(&state.db)
    .await
    {
        Ok(r) => r,
        Err(e) => {
            tracing::warn!("probe scheduler db query failed: {e}");
            return;
        }
    };

    if rows.is_empty() {
        return;
    }

    let mut registered: Vec<RegisteredPluginProbes> = Vec::new();
    let mut backends_by_app: HashMap<String, (Arc<Backend>, Vec<String>, u64)> = HashMap::new();

    for (app_id, approved_json, sha) in rows {
        let app_epoch = state.apps.probe_app_epoch(&app_id);
        let permissions: Vec<String> =
            serde_json::from_str(&approved_json).unwrap_or_default();
        let blobs = state.blobs.clone();
        let blob_sha = sha.clone();
        let Ok(backend) = state
            .apps
            .backend(&sha, move || blobs.read_blocking(&blob_sha).ok().flatten())
            .await
        else {
            continue;
        };
        if !backend.has_probes() {
            continue;
        }

        let cached_defs = state.apps.probe_specs.locked().get(&sha).cloned();
        let defs = match cached_defs {
            Some(d) => d,
            None => match backend.probe_spec().await {
                Ok(raw) => {
                    let validated = match validate_probe_defs(&raw) {
                        Ok(valid) => valid,
                        Err(e) => {
                            tracing::warn!(app = %app_id, "invalid probe spec: {e}");
                            Vec::new()
                        }
                    };
                    state
                        .apps
                        .probe_specs
                        .locked()
                        .insert(sha.clone(), validated.clone());
                    validated
                }
                Err(e) => {
                    // Do not poison the cache on transient runtime/timeout failures.
                    tracing::warn!(app = %app_id, "probe spec failed: {e:?}");
                    continue;
                }
            },
        };

        if defs.is_empty() {
            continue;
        }

        registered.push(RegisteredPluginProbes {
            plugin_id: app_id.clone(),
            reg_id: app_epoch,
            generation: 1,
            approved_permissions: permissions.clone(),
            probes: defs,
        });
        backends_by_app.insert(app_id, (backend, permissions, app_epoch));
    }

    if registered.is_empty() {
        return;
    }

    let plan = state.apps.probe_scheduler.locked().plan_due(
        "local",
        target_os,
        focused,
        now_ms,
        &registered,
    );
    if plan.is_empty() {
        return;
    }

    // Collect probe payloads concurrently so one slow `exec-cmd` does not
    // starve fast 0-fork `read-files` probes within the tick timeout.
    let mut collect_set = tokio::task::JoinSet::new();
    for item in plan.items.clone() {
        let base_limits = state.remote_access.exec.clone();
        collect_set.spawn(async move {
            let payload = match &item.source {
                ProbeSource::ReadFiles(paths) => {
                    let p = paths.clone();
                    let perms = item.required_permissions.clone();
                    match tokio::task::spawn_blocking(move || read_files_local(&p, &perms)).await {
                        Ok(blobs) => ProbePayload::Files(blobs),
                        Err(e) => ProbePayload::Failed(sbm_app_runtime::runtime::AppError::Internal(
                            e.to_string(),
                        )),
                    }
                }
                ProbeSource::ExecCmd(cmd) => {
                    let timeout_ms = item.timeout_ms.max(MIN_PROBE_TIMEOUT_MS);
                    let limits = ExecLimits {
                        timeout: Duration::from_millis(u64::from(timeout_ms))
                            .min(base_limits.timeout),
                        max_output_bytes: MAX_CMD_OUTPUT_BYTES.min(base_limits.max_output_bytes),
                        max_request_bytes: base_limits.max_request_bytes,
                    };
                    match crate::api::exec::run(cmd, None, None, &limits).await {
                        Ok(out) if out.timed_out => {
                            ProbePayload::Failed(sbm_app_runtime::runtime::AppError::DeadlineExceeded)
                        }
                        Ok(out) => ProbePayload::CmdOutput(ProbeCmdOutput {
                            status: out.exit_code.unwrap_or(-1),
                            stdout: out.stdout.into_bytes(),
                            stderr: out.stderr.into_bytes(),
                        }),
                        Err(e) => ProbePayload::Failed(
                            sbm_app_runtime::runtime::AppError::Unavailable(e.to_string()),
                        ),
                    }
                }
            };
            (item.slot_id, payload)
        });
    }

    let mut slot_payloads: HashMap<String, ProbePayload> = HashMap::with_capacity(plan.items.len());
    while let Some(joined) = collect_set.join_next().await {
        if let Ok((slot_id, payload)) = joined {
            slot_payloads.insert(slot_id, payload);
        }
    }

    let grouped = plan.fan_out(&slot_payloads);
    let mut parse_set = tokio::task::JoinSet::new();
    for ((app_id, planned_epoch, _gen), results) in grouped {
        let Some((backend, perms, _)) = backends_by_app.get(&app_id).cloned() else {
            continue;
        };
        // Reject stale payloads if the app was removed, replaced, or had its
        // permissions changed while collection was in flight.
        if state.apps.probe_app_epoch(&app_id) != planned_epoch {
            continue;
        }
        let Ok(permit) = state.apps.calls.clone().try_acquire_owned() else {
            tracing::debug!(app = %app_id, "skipping probe parse: call slots saturated");
            continue;
        };
        let state_c = state.clone();
        parse_set.spawn(async move {
            let _permit = permit;
            if state_c.apps.probe_app_epoch(&app_id) != planned_epoch {
                return;
            }
            if let Err(e) = backend.probe_parse(app_id.clone(), perms, state_c, &results).await {
                tracing::warn!(app = %app_id, "probe parse failed: {e:?}");
            }
        });
    }
    while parse_set.join_next().await.is_some() {}
}
