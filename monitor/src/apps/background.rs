//! Unified background scheduler for Monitor-installed Wasm plugins (#2162).
//!
//! Drives two capabilities for approved plugins holding the `background`
//! permission and exporting `sbm:monitor/background@0.1.0`:
//! - **Scheduled tasks** (`plugin_task_schedule`): user-configured weekly or
//!   monthly calendar maintenance runs (e.g. ZFS scrub, mdadm check, SMART
//!   self-tests) with `last_run` / `last_error` tracking and unattended root
//!   execution (`root` or `NOPASSWD` sudoers).
//! - **Periodic watches** (`background.spec().watches`): interval-paced
//!   background health checks with persistent plugin store state and
//!   rate-limited Desk + push notification dispatch (`sbm:monitor/notify`).

use std::sync::Arc;
use std::time::{Duration, Instant};

use sbm_app_runtime::background::{
    BackgroundSpec, TaskCadence, TaskSchedule, os_matches, validate_background_spec,
    validate_schedule_input,
};
use sbm_app_runtime::runtime::AppError;
use sqlx::SqlitePool;

use crate::api::server::AppState;
use crate::api::ws::audit::{Action, Event, Kind as AuditKind, Outcome as AuditOutcome};
use crate::apps::runtime::{Backend, Failure};
use crate::utils::lock::LockExt;

const INITIAL_DELAY: Duration = Duration::from_secs(30);
const TICK_EVERY: Duration = Duration::from_secs(60);

struct InFlightGuard {
    state: Arc<AppState>,
    key: (String, String),
}

impl Drop for InFlightGuard {
    fn drop(&mut self) {
        self.state.apps.background_in_flight.locked().remove(&self.key);
    }
}

struct PersistedSchedule {
    schedule: TaskSchedule,
    updated_at: String,
}

/// Lists all persisted task schedules for [app_id].
pub async fn list_schedules(db: &SqlitePool, app_id: &str) -> Result<Vec<TaskSchedule>, AppError> {
    let rows = list_schedules_internal(db, app_id).await?;
    Ok(rows.into_iter().map(|r| r.schedule).collect())
}

async fn list_schedules_internal(
    db: &SqlitePool,
    app_id: &str,
) -> Result<Vec<PersistedSchedule>, AppError> {
    type Row = (String, String, String, i64, Option<String>, Option<String>, String);
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT task_id, every, at_time, day, last_run, last_error, updated_at \
         FROM plugin_task_schedule WHERE app_id = ? ORDER BY task_id",
    )
    .bind(app_id)
    .fetch_all(db)
    .await
    .map_err(|e| AppError::Internal(e.to_string()))?;

    Ok(rows
        .into_iter()
        .filter_map(
            |(task_id, every, at_time, day, last_run, last_error, updated_at)| {
                let day_u8 = u8::try_from(day).ok()?;
                let cadence = TaskCadence::from_db_parts(&every, &at_time, day_u8).ok()?;
                Some(PersistedSchedule {
                    schedule: TaskSchedule {
                        task_id,
                        cadence,
                        last_run,
                        last_error,
                    },
                    updated_at,
                })
            },
        )
        .collect())
}

/// Validates and saves (or removes when [cadence] is `None`) a task schedule for
/// [app_id], verifying that [task_id] is declared in the plugin's
/// `background.spec().tasks` and matches the host OS when enabling.
pub async fn set_schedule(
    state: &Arc<AppState>,
    app_id: &str,
    task_id: &str,
    cadence: Option<TaskCadence>,
) -> Result<Vec<TaskSchedule>, AppError> {
    set_schedule_for_os(state, app_id, task_id, cadence, std::env::consts::OS).await
}

/// Deterministic variant of [`set_schedule`] allowing tests to supply [target_os].
pub async fn set_schedule_for_os(
    state: &Arc<AppState>,
    app_id: &str,
    task_id: &str,
    cadence: Option<TaskCadence>,
    target_os: &str,
) -> Result<Vec<TaskSchedule>, AppError> {
    validate_schedule_input(task_id, cadence)?;

    let (_, spec, epoch) = load_approved_background(state, app_id)
        .await
        .ok_or_else(|| AppError::FailedPrecondition("backgroundNotSupported".into()))?;
    let task_def = spec
        .tasks
        .iter()
        .find(|t| t.id == task_id)
        .ok_or_else(|| AppError::InvalidArgument("invalidTask".into()))?;

    let mut tx = state
        .db
        .begin()
        .await
        .map_err(|e| AppError::Internal(e.to_string()))?;

    let still_installed: Option<i64> = sqlx::query_scalar(
        "SELECT 1 FROM desk_app_package WHERE app_id = ? AND approved_permissions IS NOT NULL",
    )
    .bind(app_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|e| AppError::Internal(e.to_string()))?;
    if still_installed.is_none() || state.apps.probe_app_epoch(app_id) != epoch {
        return Err(AppError::Cancelled);
    }

    match cadence {
        None => {
            sqlx::query("DELETE FROM plugin_task_schedule WHERE app_id = ? AND task_id = ?")
                .bind(app_id)
                .bind(task_id)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(e.to_string()))?;
        }
        Some(cadence) => {
            if !os_matches(&task_def.os, target_os) {
                return Err(AppError::FailedPrecondition("unsupportedOs".into()));
            }
            let (every, at_time, day) = cadence.to_db_parts();
            sqlx::query(
                "INSERT INTO plugin_task_schedule (app_id, task_id, every, at_time, day, updated_at) \
                 VALUES (?, ?, ?, ?, ?, ?) \
                 ON CONFLICT(app_id, task_id) DO UPDATE SET \
                   every = excluded.every, \
                   at_time = excluded.at_time, \
                   day = excluded.day, \
                   updated_at = excluded.updated_at",
            )
            .bind(app_id)
            .bind(task_id)
            .bind(every)
            .bind(&at_time)
            .bind(i64::from(day))
            .bind(chrono::Utc::now().to_rfc3339())
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(e.to_string()))?;
        }
    }

    if state.apps.probe_app_epoch(app_id) != epoch {
        return Err(AppError::Cancelled);
    }
    tx.commit()
        .await
        .map_err(|e| AppError::Internal(e.to_string()))?;

    list_schedules(&state.db, app_id).await
}

/// Resolves [naive] in local time, stepping forward in 15-minute increments
/// (up to 2 hours) if it lands in a DST spring-forward gap so the scheduled
/// slot is not silently skipped.
fn resolve_local_slot(naive: chrono::NaiveDateTime) -> Option<chrono::DateTime<chrono::Local>> {
    use chrono::{Duration as D, TimeZone};
    for step in 0..=8 {
        let candidate = naive + D::minutes(step * 15);
        if let Some(dt) = chrono::Local.from_local_datetime(&candidate).earliest() {
            return Some(dt);
        }
    }
    None
}

/// Returns the most recent scheduled local slot at or before [now].
pub fn due_since(
    cadence: TaskCadence,
    now: chrono::DateTime<chrono::Local>,
) -> Option<chrono::DateTime<chrono::Local>> {
    use chrono::{Datelike, Duration as D, NaiveTime};
    let (hour, minute) = match cadence {
        TaskCadence::Weekly { hour, minute, .. } | TaskCadence::Monthly { hour, minute, .. } => {
            (hour, minute)
        }
    };
    let time = NaiveTime::from_hms_opt(u32::from(hour), u32::from(minute), 0)?;
    let mut cursor = now.date_naive();
    for _ in 0..32 {
        let on = match cadence {
            TaskCadence::Weekly { weekday, .. } => {
                cursor.weekday().num_days_from_monday() == u32::from(weekday)
            }
            TaskCadence::Monthly { day, .. } => cursor.day() == u32::from(day),
        };
        if on
            && let Some(at) = resolve_local_slot(cursor.and_time(time))
            && at <= now
        {
            return Some(at);
        }
        cursor -= D::days(1);
    }
    None
}

/// Triggers a declared background task for [app_id] asynchronously in
/// unattended mode under the background concurrency semaphore so long tasks
/// (up to `MAX_TASK_TIMEOUT_SECS`) are never truncated by `CALL_WALL` (60s).
pub async fn run_task_now(
    state: &Arc<AppState>,
    app_id: &str,
    task_id: &str,
) -> Result<(), AppError> {
    run_task_now_with_ip(state, app_id, task_id, None).await
}

/// Same as [`run_task_now`], attaching an optional HTTP caller [remote_ip] to
/// the machine audit event.
pub async fn run_task_now_with_ip(
    state: &Arc<AppState>,
    app_id: &str,
    task_id: &str,
    remote_ip: Option<String>,
) -> Result<(), AppError> {
    if !sbm_app_runtime::background::valid_identifier(task_id) {
        return Err(AppError::InvalidArgument("invalidTask".into()));
    }
    let ((backend, perms), spec, epoch) = load_approved_background(state, app_id)
        .await
        .ok_or_else(|| AppError::FailedPrecondition("backgroundNotSupported".into()))?;
    let task_def = spec
        .tasks
        .iter()
        .find(|t| t.id == task_id)
        .ok_or_else(|| AppError::InvalidArgument("invalidTask".into()))?
        .clone();
    if !os_matches(&task_def.os, std::env::consts::OS) {
        return Err(AppError::FailedPrecondition("unsupportedOs".into()));
    }

    let flight_key = (app_id.to_string(), format!("task:{task_id}"));
    if !state
        .apps
        .background_in_flight
        .locked()
        .insert(flight_key.clone())
    {
        return Err(AppError::Unavailable("taskAlreadyRunning".into()));
    }
    let guard = InFlightGuard {
        state: state.clone(),
        key: flight_key,
    };
    let Ok(permit) = state.apps.background_slots.clone().try_acquire_owned() else {
        return Err(AppError::Unavailable("backgroundBusy".into()));
    };

    let cancel_rx = state.apps.background_cancel_rx(app_id);
    if state.apps.probe_app_epoch(app_id) != epoch {
        return Err(AppError::Cancelled);
    }

    let mut event = Event::new(AuditKind::Machine, Action::Write, AuditOutcome::Ok)
        .detail(format!("app background run {app_id} {task_id}"));
    if let Some(ip) = remote_ip {
        event = event.remote_ip(Some(ip));
    }
    event.record(&state.db).await;

    if state.apps.probe_app_epoch(app_id) != epoch {
        return Err(AppError::Cancelled);
    }

    let state_c = state.clone();
    let app_id_c = app_id.to_string();
    let task_id_c = task_id.to_string();
    let wall = Duration::from_secs(u64::from(task_def.timeout_secs));

    tokio::spawn(async move {
        let _permit = permit;
        let _guard = guard;
        if state_c.apps.probe_app_epoch(&app_id_c) != epoch {
            return;
        }
        let outcome = backend
            .background_run_task(
                app_id_c.clone(),
                perms,
                state_c.clone(),
                &task_id_c,
                wall,
                epoch,
                Some(cancel_rx),
            )
            .await;

        if state_c.apps.probe_app_epoch(&app_id_c) == epoch {
            let err_msg = outcome.as_ref().err().map(format_failure_short);
            if let Some(ref msg) = err_msg {
                tracing::warn!(app = %app_id_c, task = %task_id_c, "manual background task failed: {msg}");
            }
            let _ = sqlx::query(
                "UPDATE plugin_task_schedule SET last_run = ?, last_error = ? \
                 WHERE app_id = ? AND task_id = ?",
            )
            .bind(chrono::Local::now().to_rfc3339())
            .bind(err_msg.as_deref())
            .bind(&app_id_c)
            .bind(&task_id_c)
            .execute(&state_c.db)
            .await;
        }
    });

    Ok(())
}

/// Spawns due watches and due scheduled tasks for one tick without blocking
/// the caller on long-running tasks. Returns a [`tokio::task::JoinSet`] when
/// `track` is true (for deterministic tests); otherwise tasks run detached.
async fn dispatch_tick(
    state: &Arc<AppState>,
    now_local: chrono::DateTime<chrono::Local>,
    now_instant: Instant,
    target_os: &str,
    track: bool,
) -> Option<tokio::task::JoinSet<()>> {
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
            tracing::warn!("background scheduler db query failed: {e}");
            return None;
        }
    };

    if rows.is_empty() {
        return None;
    }

    let mut join_set = track.then(tokio::task::JoinSet::new);

    for (app_id, approved_json, sha) in rows {
        let permissions: Vec<String> = serde_json::from_str(&approved_json).unwrap_or_default();
        if !permissions.iter().any(|p| p == "background") {
            continue;
        }

        // Capture epoch and cancel handle BEFORE async backend load so any
        // concurrent uninstall/upgrade/re-approval invalidates this tick.
        let epoch = state.apps.probe_app_epoch(&app_id);
        let cancel_rx = state.apps.background_cancel_rx(&app_id);

        let Some((backend, spec)) = load_backend_and_spec(state, &app_id, &sha).await else {
            continue;
        };
        if state.apps.probe_app_epoch(&app_id) != epoch {
            continue;
        }

        // 1. Schedule due calendar tasks for this plugin.
        if !spec.tasks.is_empty()
            && let Ok(schedules) = list_schedules_internal(&state.db, &app_id).await
        {
            for entry in schedules {
                let sched = entry.schedule;
                let Some(task_def) = spec.tasks.iter().find(|t| t.id == sched.task_id) else {
                    continue;
                };
                if !os_matches(&task_def.os, target_os) {
                    continue;
                }
                let Some(slot) = due_since(sched.cadence, now_local) else {
                    continue;
                };
                let already_ran = sched
                    .last_run
                    .as_deref()
                    .and_then(|r| chrono::DateTime::parse_from_rfc3339(r).ok())
                    .is_some_and(|r| r >= slot);
                if already_ran {
                    continue;
                }
                // Avoid firing a heavy maintenance task immediately upon
                // creation when the previous calendar slot predates the
                // schedule's creation/update timestamp.
                if sched.last_run.is_none()
                    && let Ok(updated) = chrono::DateTime::parse_from_rfc3339(&entry.updated_at)
                    && slot < updated
                {
                    continue;
                }

                let flight_key = (app_id.clone(), format!("task:{}", sched.task_id));
                if !state
                    .apps
                    .background_in_flight
                    .locked()
                    .insert(flight_key.clone())
                {
                    continue;
                }
                let Ok(permit) = state.apps.background_slots.clone().try_acquire_owned() else {
                    state.apps.background_in_flight.locked().remove(&flight_key);
                    continue;
                };
                let state_c = state.clone();
                let backend_c = backend.clone();
                let app_id_c = app_id.clone();
                let perms_c = permissions.clone();
                let task_id_c = sched.task_id.clone();
                let cancel_c = cancel_rx.clone();
                let wall = Duration::from_secs(u64::from(task_def.timeout_secs));

                let fut = async move {
                    let _permit = permit;
                    let _guard = InFlightGuard {
                        state: state_c.clone(),
                        key: flight_key,
                    };
                    if state_c.apps.probe_app_epoch(&app_id_c) != epoch {
                        return;
                    }
                    let outcome = backend_c
                        .background_run_task(
                            app_id_c.clone(),
                            perms_c,
                            state_c.clone(),
                            &task_id_c,
                            wall,
                            epoch,
                            Some(cancel_c),
                        )
                        .await;
                    if state_c.apps.probe_app_epoch(&app_id_c) != epoch {
                        return;
                    }
                    let err_msg = outcome.as_ref().err().map(format_failure_short);
                    if let Some(ref msg) = err_msg {
                        tracing::warn!(app = %app_id_c, task = %task_id_c, "scheduled task failed: {msg}");
                    }
                    let _ = sqlx::query(
                        "UPDATE plugin_task_schedule SET last_run = ?, last_error = ? \
                         WHERE app_id = ? AND task_id = ?",
                    )
                    .bind(now_local.to_rfc3339())
                    .bind(err_msg.as_deref())
                    .bind(&app_id_c)
                    .bind(&task_id_c)
                    .execute(&state_c.db)
                    .await;
                };
                if let Some(set) = join_set.as_mut() {
                    set.spawn(fut);
                } else {
                    tokio::spawn(fut);
                }
            }
        }

        // 2. Schedule due periodic watches for this plugin.
        for watch_def in &spec.watches {
            if !os_matches(&watch_def.os, target_os) {
                continue;
            }
            let interval = Duration::from_secs(u64::from(watch_def.interval_secs));
            let watch_key = (app_id.clone(), watch_def.id.clone());
            let due = {
                let last = state.apps.watch_last_run.locked();
                last.get(&watch_key)
                    .is_none_or(|prev| now_instant.saturating_duration_since(*prev) >= interval)
            };
            if !due {
                continue;
            }
            let flight_key = (app_id.clone(), format!("watch:{}", watch_def.id));
            if !state
                .apps
                .background_in_flight
                .locked()
                .insert(flight_key.clone())
            {
                continue;
            }
            let Ok(permit) = state.apps.background_slots.clone().try_acquire_owned() else {
                state.apps.background_in_flight.locked().remove(&flight_key);
                continue;
            };
            if state.apps.probe_app_epoch(&app_id) != epoch {
                state.apps.background_in_flight.locked().remove(&flight_key);
                continue;
            }
            state
                .apps
                .watch_last_run
                .locked()
                .insert(watch_key, now_instant);

            let state_c = state.clone();
            let backend_c = backend.clone();
            let app_id_c = app_id.clone();
            let perms_c = permissions.clone();
            let watch_id_c = watch_def.id.clone();
            let cancel_c = cancel_rx.clone();
            let wall = Duration::from_secs(u64::from(watch_def.timeout_secs));

            let fut = async move {
                let _permit = permit;
                let _guard = InFlightGuard {
                    state: state_c.clone(),
                    key: flight_key,
                };
                if state_c.apps.probe_app_epoch(&app_id_c) != epoch {
                    return;
                }
                if let Err(e) = backend_c
                    .background_run_watch(
                        app_id_c.clone(),
                        perms_c,
                        state_c,
                        &watch_id_c,
                        wall,
                        epoch,
                        Some(cancel_c),
                    )
                    .await
                {
                    tracing::warn!(app = %app_id_c, watch = %watch_id_c, "background watch failed: {e:?}");
                }
            };
            if let Some(set) = join_set.as_mut() {
                set.spawn(fut);
            } else {
                tokio::spawn(fut);
            }
        }
    }

    join_set
}

/// Deterministic tick entry point used by tests: dispatches due watches and
/// tasks and awaits all work spawned during this tick.
pub async fn run_tick_at(
    state: &Arc<AppState>,
    now_local: chrono::DateTime<chrono::Local>,
    now_instant: Instant,
    target_os: &str,
) {
    if let Some(mut join_set) = dispatch_tick(state, now_local, now_instant, target_os, true).await
    {
        while join_set.join_next().await.is_some() {}
    }
}

/// Long-running scheduler loop started by the Monitor daemon. Spawns due tasks
/// and watches asynchronously so slow maintenance runs never stall the 60s
/// cadence of periodic watches or other plugins.
pub async fn start(state: Arc<AppState>) {
    tokio::time::sleep(INITIAL_DELAY).await;
    let mut tick = tokio::time::interval(TICK_EVERY);
    tick.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
    loop {
        tick.tick().await;
        let _ = dispatch_tick(
            &state,
            chrono::Local::now(),
            Instant::now(),
            std::env::consts::OS,
            false,
        )
        .await;
    }
}

async fn load_approved_background(
    state: &Arc<AppState>,
    app_id: &str,
) -> Option<((Arc<Backend>, Vec<String>), BackgroundSpec, u64)> {
    let epoch = state.apps.probe_app_epoch(app_id);
    let row: Option<(String, String)> = sqlx::query_as(
        "SELECT p.approved_permissions, f.sha256 \
         FROM desk_app_package p \
         JOIN desk_app_file f ON f.app_id = p.app_id AND f.path = 'backend.wasm' \
         WHERE p.app_id = ? AND p.approved_permissions IS NOT NULL",
    )
    .bind(app_id)
    .fetch_optional(&state.db)
    .await
    .ok()
    .flatten();

    let (approved_json, sha) = row?;
    let perms: Vec<String> = serde_json::from_str(&approved_json).unwrap_or_default();
    if !perms.iter().any(|p| p == "background") {
        return None;
    }
    let (backend, spec) = load_backend_and_spec(state, app_id, &sha).await?;
    if state.apps.probe_app_epoch(app_id) != epoch {
        return None;
    }
    Some(((backend, perms), spec, epoch))
}

async fn load_backend_and_spec(
    state: &Arc<AppState>,
    app_id: &str,
    sha: &str,
) -> Option<(Arc<Backend>, BackgroundSpec)> {
    let blobs = state.blobs.clone();
    let blob_sha = sha.to_string();
    let backend = state
        .apps
        .backend(sha, move || blobs.read_blocking(&blob_sha).ok().flatten())
        .await
        .ok()?;
    if !backend.has_background() {
        return None;
    }

    let cached = state.apps.background_specs.locked().get(sha).cloned();
    let spec = match cached {
        Some(s) => s,
        None => match backend.background_spec().await {
            Ok(raw) => {
                let valid = match validate_background_spec(&raw) {
                    Ok(v) => v,
                    Err(e) => {
                        tracing::warn!(app = %app_id, "invalid background spec: {e}");
                        BackgroundSpec::default()
                    }
                };
                state
                    .apps
                    .background_specs
                    .locked()
                    .insert(sha.to_string(), valid.clone());
                valid
            }
            Err(e) => {
                tracing::warn!(app = %app_id, "background.spec failed: {e:?}");
                return None;
            }
        },
    };
    Some((backend, spec))
}

fn format_failure_short(f: &Failure) -> String {
    let raw = match f {
        Failure::App(AppError::PermissionDenied(m))
        | Failure::App(AppError::InvalidArgument(m))
        | Failure::App(AppError::NotFound(m))
        | Failure::App(AppError::AlreadyExists(m))
        | Failure::App(AppError::FailedPrecondition(m))
        | Failure::App(AppError::ResourceExhausted(m))
        | Failure::App(AppError::Unimplemented(m))
        | Failure::App(AppError::Unavailable(m))
        | Failure::App(AppError::Internal(m)) => m.clone(),
        Failure::App(AppError::DeadlineExceeded) | Failure::Deadline => "timedOut".into(),
        Failure::App(AppError::Cancelled) | Failure::Cancelled => "cancelled".into(),
        Failure::Trap(m) | Failure::Arguments(m) => m.clone(),
        Failure::Unknown => "unknownTask".into(),
    };
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        "failed".into()
    } else {
        trimmed.chars().take(200).collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::TimeZone;

    #[test]
    fn due_since_matches_weekly_and_monthly_slots() {
        // Wednesday 2026-10-14 10:00 local.
        let now = chrono::Local
            .with_ymd_and_hms(2026, 10, 14, 10, 0, 0)
            .unwrap();
        let at = |y, m, d| chrono::Local.with_ymd_and_hms(y, m, d, 3, 0, 0).unwrap();
        assert_eq!(
            due_since(TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 }, now),
            Some(at(2026, 10, 11))
        );
        assert_eq!(
            due_since(TaskCadence::Weekly { weekday: 2, hour: 3, minute: 0 }, now),
            Some(at(2026, 10, 14))
        );
        assert_eq!(
            due_since(TaskCadence::Monthly { day: 1, hour: 3, minute: 0 }, now),
            Some(at(2026, 10, 1))
        );
        assert_eq!(
            due_since(TaskCadence::Monthly { day: 20, hour: 3, minute: 0 }, now),
            Some(at(2026, 9, 20))
        );
    }
}
