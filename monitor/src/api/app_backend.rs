//! A `wasm` app's backend (`apps::runtime`), as its frame reaches it through
//! the desk's bridge:
//!
//! - `POST /apps/{id}/call {function, args, sudo?}`: one of its `api`
//!   functions → `200 {value}`, or `{error, message}` (4xx).
//! - `POST /apps/{id}/jobs {function, args, sudo?}`: one of its `jobs` as the
//!   app's job (one at a time) → `202` its view.
//! - `GET /apps/{id}/jobs?since=`: the job running or the last: state, lines
//!   after `since`, and once ended `value` or `error`.
//! - `POST /apps/{id}/jobs/cancel`.
//! - `GET /apps/sudo`: whether a sudo password is remembered for the account.
//!
//! `sudo` is `{password, remember}`, sent by the desk after its own dialog
//! (the frame never sees the password): tried first (`sudo_rejected`), held
//! for that call or job only, or kept in memory with Agent mode's for 15
//! minutes when `remember`; an empty one uses the remembered one, else tries
//! without (root, `NOPASSWD`). What reaches the machine also needs the app's
//! approved permission and the transport rule, checked at the moment of use.

use crate::api::WebError;
use crate::api::json::{Json, Max};
use std::sync::Arc;

use ntex::web::{self, HttpRequest, HttpResponse};
use serde::Deserialize;
use serde_json::{Value, json};
use zeroize::Zeroizing;

use super::authz;
use super::server::AppState;
use super::ws::audit::{Action, Event, Kind as AuditKind, Outcome as AuditOutcome, peer_ip};
use crate::apps::runtime::{Ctx, Failure, Grant, Kind, LoadError, error_code};
use crate::apps::{Outcome, Refusal};
use crate::stacks::job::JobState;

async fn as_root(state: &AppState, script: &str, password: Option<&str>) -> Result<(), HttpResponse> {
    let exec = &state.remote_access.exec;
    let out = super::machine::as_root(script, password, exec).await;
    match out {
        Ok(out) if out.exit_code == Some(0) => Ok(()),
        Ok(out) if sbm_parser::script::sudo_password_rejected(&out.stderr) => Err(super::respond::error_u16(403, "sudo_rejected")),
        Ok(out) => {
            let detail: String = out.stderr.lines().rev().find(|l| !l.trim().is_empty()).unwrap_or("").trim().chars().take(300).collect();
            tracing::warn!(exit = ?out.exit_code, %detail, "a change as root failed");
            Err(HttpResponse::Conflict().json(&json!({ "error": "failed", "detail": detail })))
        }
        Err(e) => {
            tracing::warn!("a change as root did not run: {e}");
            Err(super::respond::error_u16(403, "sudo_unavailable"))
        }
    }
}

fn record(req: &HttpRequest, state: &AppState, detail: String) -> impl std::future::Future<Output = ()> {
    let event = Event::new(AuditKind::Machine, Action::Write, AuditOutcome::Ok).remote_ip(peer_ip(req)).detail(detail);
    let db = state.db.clone();
    async move {
        event.record(&db).await;
    }
}

/// A request's body: the parameters are the function's, bounded with it.
pub const MAX_REQUEST: usize = 1 << 20;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Sudo {
    #[serde(default)]
    password: Option<String>,
    #[serde(default)]
    remember: bool,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CallBody {
    function: String,
    #[serde(default)]
    args: Value,
    #[serde(default)]
    sudo: Option<Sudo>,
}

fn refusal(status: u16, error: &str, message: impl Into<String>) -> HttpResponse {
    let message: String = message.into();
    let mut body = json!({ "error": error });
    if !message.is_empty() {
        body["message"] = Value::String(message);
    }
    HttpResponse::builder(ntex::http::StatusCode::from_u16(status).unwrap_or(ntex::http::StatusCode::BAD_REQUEST)).json(&body)
}

fn failure(f: Failure) -> (u16, Refusal) {
    let r = |error: &str, message: String| Refusal { error: error.into(), message };
    match f {
        Failure::Unknown => (404, r("unknownFunction", String::new())),
        Failure::Arguments(m) => (400, r("invalidArgument", m)),
        Failure::App(e) => {
            let (code, message) = error_code(&e);
            let status = match code {
                "invalidArgument" => 400,
                "notFound" => 404,
                "alreadyExists" | "failedPrecondition" => 409,
                "permissionDenied" => 403,
                "resourceExhausted" => 429,
                "unimplemented" => 501,
                "unavailable" => 503,
                "deadlineExceeded" => 504,
                "cancelled" => 499,
                _ => 500,
            };
            (status, r(code, message))
        }
        Failure::Trap(m) => {
            tracing::debug!("app trap: {m}");
            (422, r("trap", String::new()))
        }
        Failure::Deadline => (504, r("deadlineExceeded", String::new())),
        Failure::Cancelled => (499, r("cancelled", String::new())),
    }
}

/// An approved `wasm` app's backend digest and approved permissions.
async fn approved(state: &AppState, id: &str) -> Result<Option<(String, Vec<String>)>, sqlx::Error> {
    let row: Option<(Option<String>, String)> = sqlx::query_as(
        "SELECT p.approved_permissions, f.sha256 FROM desk_app_package p \
         JOIN desk_app_file f ON f.app_id = p.app_id AND f.path = 'backend.wasm' WHERE p.app_id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    Ok(row.and_then(|(approved, sha)| Some((sha, serde_json::from_str(&approved?).unwrap_or_default()))))
}

/// The sudo password a request may use: tried before anything runs.
async fn password(state: &AppState, user: i64, sudo: Option<Sudo>) -> Result<Option<Zeroizing<String>>, HttpResponse> {
    let Some(sudo) = sudo else { return Ok(None) };
    let given = sudo.password.filter(|p| !p.is_empty()).map(Zeroizing::new);
    let password = given.clone().or_else(|| state.agent.sudo_password(user));
    as_root(state, "true", password.as_deref().map(String::as_str)).await?;
    if sudo.remember && given.is_some() {
        state.agent.remember_sudo(user, given);
    }
    Ok(Some(password.unwrap_or_default()))
}

/// What a request runs with: the app, the account, the permissions, the
/// link it came by, and the sudo password it was given.
async fn prepare(req: &HttpRequest, state: &Arc<AppState>, id: &str, body: &mut CallBody) -> Result<(Arc<crate::apps::runtime::Backend>, Ctx), HttpResponse> {
    let caller = authz::jwt_caller(req, state).await?;
    if !(1..=64).contains(&body.function.len()) {
        return Err(refusal(400, "invalidArgument", "function"));
    }
    let (sha, permissions) = match approved(state, id).await {
        Ok(Some(v)) => v,
        Ok(None) => return Err(refusal(404, "notFound", "")),
        Err(e) => return Err(super::respond::internal(&e)),
    };
    let blobs = state.blobs.clone();
    let blob = sha.clone();
    let backend = state.apps.backend(&sha, move || blobs.read_blocking(&blob).ok().flatten()).await.map_err(|e| {
        tracing::warn!(app = %id, "app backend: {e}");
        match e {
            // A `wasm` package of API 1 (a core module) is not run any more.
            // TODO: remove once no agent has one installed.
            LoadError::CoreModule => refusal(422, "unsupportedApi", ""),
            LoadError::Invalid(_) => refusal(500, "internal", ""),
        }
    })?;
    let reach = caller.check(state, authz::is_secure(req, state)).map_err(|why| why.as_str().to_string());
    if body.sudo.is_some() {
        if let Err(ref why) = reach {
            return Err(refusal(403, "permissionDenied", why.clone()));
        }
        if !permissions.iter().any(|p| p == "root") {
            return Err(refusal(403, "permissionDenied", "root"));
        }
    }
    let password = password(state, caller.id, body.sudo.take()).await?;
    let grant = Grant { state: state.clone(), app: id.to_string(), user: caller.id, permissions, reach };
    Ok((backend, Ctx::new(grant, password, None)))
}

pub async fn call(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Json<CallBody, Max<MAX_REQUEST>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    let mut body = body.into_inner();
    let Ok(_slot) = state.apps.calls.clone().try_acquire_owned() else {
        return Ok(refusal(429, "unavailable", "busy"));
    };
    let sudo = body.sudo.is_some();
    let (backend, ctx) = match prepare(&req, &state, &id, &mut body).await {
        Ok(v) => v,
        Err(r) => return Ok(r),
    };
    if sudo {
        record(&req, &state, format!("app {} {} as root", id.as_str(), body.function)).await;
    }
    tracing::info!(app = %id.as_str(), "app call {}", body.function);
    match backend.invoke(Kind::Call, &body.function, &body.args, ctx).await {
        Ok(value) => Ok(HttpResponse::Ok().json(&json!({ "value": value }))),
        Err(f) => {
            let (status, r) = failure(f);
            Ok(refusal(status, &r.error, r.message))
        }
    }
}

/// Invokes a native UI function (`sbm:app/ui`: `spec`, `action`, `card`) on an
/// approved `wasm` app and validates the resulting [`sbm_app_runtime::ui`]
/// payload against shared depth, node-count, and metric permission bounds.
pub async fn ui(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Json<CallBody, Max<MAX_REQUEST>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    let mut body = body.into_inner();
    let Ok(_slot) = state.apps.calls.clone().try_acquire_owned() else {
        return Ok(refusal(429, "unavailable", "busy"));
    };
    let sudo = body.sudo.is_some();
    let (backend, ctx) = match prepare(&req, &state, &id, &mut body).await {
        Ok(v) => v,
        Err(r) => return Ok(r),
    };
    if sudo {
        record(&req, &state, format!("app {} ui.{} as root", id.as_str(), body.function)).await;
    }
    let has_status = ctx.has_status_access();
    match backend.invoke(Kind::Ui, &body.function, &body.args, ctx).await {
        Ok(value) => match body.function.as_str() {
            "spec" => {
                let parsed = match &value {
                    Value::String(s) => sbm_app_runtime::ui::parse_ui_spec_str(s),
                    other => sbm_app_runtime::ui::parse_ui_spec(other),
                };
                match parsed {
                    Ok(spec) => {
                        if let Err(msg) = sbm_app_runtime::ui::validate_spec_metric_permissions(
                            &spec,
                            &id,
                            has_status,
                        ) {
                            return Ok(refusal(403, "permissionDenied", msg));
                        }
                        Ok(HttpResponse::Ok().json(&json!({ "spec": spec })))
                    }
                    Err(e) => Ok(refusal(422, "invalidUiTree", e)),
                }
            }
            "action" => {
                let parsed = match &value {
                    Value::String(s) => sbm_app_runtime::ui::parse_ui_action_result_str(s),
                    other => sbm_app_runtime::ui::parse_ui_action_result(other),
                };
                match parsed {
                    Ok(result) => Ok(HttpResponse::Ok().json(&json!({ "result": result }))),
                    Err(e) => Ok(refusal(422, "invalidUiTree", e)),
                }
            }
            "card" => {
                if value.is_null() {
                    return Ok(HttpResponse::Ok().json(&json!({ "node": Value::Null })));
                }
                let parsed = match &value {
                    Value::String(s) => sbm_app_runtime::ui::parse_ui_tree_str(s),
                    other => sbm_app_runtime::ui::parse_ui_tree(other),
                };
                match parsed {
                    Ok(node) => {
                        if let Err(msg) = sbm_app_runtime::ui::validate_tree_metric_permissions(
                            &node,
                            &id,
                            has_status,
                        ) {
                            return Ok(refusal(403, "permissionDenied", msg));
                        }
                        Ok(HttpResponse::Ok().json(&json!({ "node": node })))
                    }
                    Err(e) => Ok(refusal(422, "invalidUiTree", e)),
                }
            }
            _ => Ok(refusal(404, "unknownFunction", "")),
        },
        Err(f) => {
            let (status, r) = failure(f);
            Ok(refusal(status, &r.error, r.message))
        }
    }
}

pub async fn start_job(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Json<CallBody, Max<MAX_REQUEST>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    let mut body = body.into_inner();
    let sudo = body.sudo.is_some();
    let (backend, ctx) = match prepare(&req, &state, &id, &mut body).await {
        Ok(v) => v,
        Err(r) => return Ok(r),
    };
    if !backend.names(Kind::Job).contains(&body.function.as_str()) {
        return Ok(refusal(404, "unknownFunction", ""));
    }
    let Ok(slot) = state.apps.job_slots.clone().try_acquire_owned() else {
        return Ok(refusal(429, "unavailable", "busy"));
    };
    let Some(app_job) = state.apps.begin(&id, &body.function) else { return Ok(refusal(409, "unavailable", "busy")) };
    record(&req, &state, format!("app {} job {}{}", id.as_str(), body.function, if sudo { " as root" } else { "" })).await;
    let ctx = ctx.with_job(app_job.job.clone());
    let (run, args, function) = (app_job.clone(), body.args, body.function);
    tokio::spawn(async move {
        let _slot = slot;
        let answer = backend.invoke(Kind::Job, &function, &args, ctx).await;
        let (state, outcome) = match answer {
            Ok(value) => (JobState::Succeeded, Outcome { value: Some(value), error: None }),
            Err(f) => {
                let cancelled = matches!(f, Failure::Cancelled);
                let (_, r) = failure(f);
                run.job.push(format!("✕ {}{}", r.error, if r.message.is_empty() { String::new() } else { format!(": {}", r.message) }));
                (if cancelled { JobState::Cancelled } else { JobState::Failed }, Outcome { value: None, error: Some(r) })
            }
        };
        let error = outcome.error.as_ref().map(|e| e.error.clone());
        *run.outcome.lock().unwrap_or_else(|p| p.into_inner()) = Some(outcome);
        run.job.finish(state, error);
    });
    Ok(HttpResponse::Accepted().json(&app_job.view(0)))
}

#[derive(Deserialize)]
pub struct JobQuery {
    #[serde(default)]
    since: u64,
}

pub async fn job(
    req: HttpRequest,
    id: web::types::Path<String>,
    query: web::types::Query<JobQuery>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::jwt_caller(&req, &state).await);
    match state.apps.job(&id) {
        Some(j) => Ok(HttpResponse::Ok().json(&j.view(query.since))),
        None => Ok(refusal(404, "notFound", "")),
    }
}

pub async fn cancel_job(req: HttpRequest, id: web::types::Path<String>, state: Arc<AppState>) -> Result<HttpResponse, WebError> {
    // Ending a job (one running as root, mid-way) acts on the machine.
    require!(authz::acting_caller(&req, &state).await);
    match state.apps.job(&id) {
        Some(j) => {
            j.job.cancel();
            Ok(HttpResponse::Accepted().json(&j.view(0)))
        }
        None => Ok(refusal(404, "notFound", "")),
    }
}

pub async fn sudo(req: HttpRequest, state: Arc<AppState>) -> Result<HttpResponse, WebError> {
    let caller = match authz::jwt_caller(&req, &state).await {
        Ok(c) => c,
        Err(r) => return Ok(r),
    };
    Ok(HttpResponse::Ok().json(&json!({ "remembered": state.agent.sudo_password(caller.id).is_some() })))
}

#[derive(Deserialize)]
pub struct MetricsLatestQuery {
    #[serde(default)]
    prefix: String,
}

#[derive(Deserialize)]
pub struct MetricsSeriesQuery {
    key: String,
    #[serde(default)]
    window_secs: u32,
    #[serde(default)]
    labels: Option<String>,
}

fn parse_label_query(raw: Option<&str>) -> Result<Vec<(String, String)>, String> {
    let Some(raw) = raw.map(str::trim).filter(|s| !s.is_empty()) else {
        return Ok(Vec::new());
    };
    if raw.starts_with('[') {
        return serde_json::from_str::<Vec<(String, String)>>(raw)
            .map_err(|e| format!("invalid labels json array: {e}"));
    }
    if raw.starts_with('{') {
        let map = serde_json::from_str::<std::collections::BTreeMap<String, String>>(raw)
            .map_err(|e| format!("invalid labels json object: {e}"))?;
        return Ok(map.into_iter().collect());
    }
    let mut out = Vec::new();
    for part in raw.split(',') {
        let Some((k, v)) = part.split_once('=') else {
            return Err(format!("expected key=value label pair, got `{part}`"));
        };
        out.push((k.trim().to_string(), v.trim().to_string()));
    }
    Ok(out)
}

/// `GET /api/v1/apps/metrics?prefix=` — returns latest metric samples from the
/// shared plugin + core `MetricStore`.
pub async fn metrics_latest(
    req: HttpRequest,
    query: web::types::Query<MetricsLatestQuery>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::jwt_caller(&req, &state).await);
    let (revision, samples) = state
        .apps
        .metrics
        .host_query_latest_with_revision("local", &query.prefix);
    Ok(HttpResponse::Ok().json(&json!({
        "revision": revision,
        "samples": samples,
    })))
}

/// `GET /api/v1/apps/metrics/series?key=&window_secs=&labels=` — returns
/// ring-buffer time-series points for one exact `(key, labels)` series.
pub async fn metrics_series(
    req: HttpRequest,
    query: web::types::Query<MetricsSeriesQuery>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::jwt_caller(&req, &state).await);
    if query.key.trim().is_empty() {
        return Ok(refusal(400, "invalidArgument", "key"));
    }
    let labels = match parse_label_query(query.labels.as_deref()) {
        Ok(l) => l,
        Err(msg) => return Ok(refusal(400, "invalidArgument", msg)),
    };
    let (revision, mem_points) = match state.apps.metrics.host_query_series_with_revision(
        "local",
        &query.key,
        labels.clone(),
        query.window_secs,
    ) {
        Ok(res) => res,
        Err(err) => {
            let (code, message) = error_code(&err);
            return Ok(refusal(400, code, message));
        }
    };
    let points = if query.key.starts_with("plugin.") {
        match crate::apps::store::extract_plugin_id(&query.key) {
            Some(plugin_id) => {
                let (installed, has_metrics) =
                    crate::api::apps::app_metrics_state(&state.db, plugin_id).await;
                if !installed || !has_metrics {
                    Vec::new()
                } else {
                    let now_ms = std::time::SystemTime::now()
                        .duration_since(std::time::UNIX_EPOCH)
                        .map_or(0, |d| d.as_millis() as u64);
                    let needs_db = query.window_secs == 0
                        || query.window_secs > 900
                        || mem_points.is_empty()
                        || mem_points.first().is_some_and(|p| {
                            p.ts_ms
                                > now_ms
                                    .saturating_sub(u64::from(query.window_secs) * 1000)
                                    .saturating_add(60_000)
                        });
                    if needs_db {
                        match state
                            .apps
                            .stores
                            .query_metric_series_window(
                                plugin_id,
                                &query.key,
                                &labels,
                                query.window_secs,
                                crate::apps::store::DEFAULT_MAX_POINTS,
                            )
                            .await
                        {
                            Ok(persisted) if !persisted.is_empty() => {
                                crate::apps::store::merge_series(
                                    persisted,
                                    mem_points,
                                    crate::apps::store::DEFAULT_MAX_POINTS,
                                )
                            }
                            Ok(_) => mem_points,
                            Err(e) => {
                                tracing::warn!(
                                    key = %query.key,
                                    "query plugin store series failed: {e:?}"
                                );
                                mem_points
                            }
                        }
                    } else {
                        mem_points
                    }
                }
            }
            None => mem_points,
        }
    } else {
        mem_points
    };
    Ok(HttpResponse::Ok().json(&json!({
        "revision": revision,
        "points": points,
    })))
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct SetScheduleBody {
    task_id: String,
    #[serde(default)]
    cadence: Option<sbm_app_runtime::background::TaskCadence>,
}

async fn require_background_app(state: &AppState, id: &str) -> Result<(), HttpResponse> {
    let (_, permissions) = match approved(state, id).await {
        Ok(Some(v)) => v,
        Ok(None) => return Err(refusal(404, "notFound", "")),
        Err(e) => return Err(super::respond::internal(&e)),
    };
    if !permissions.iter().any(|p| p == "background") {
        return Err(refusal(403, "permissionDenied", "background"));
    }
    Ok(())
}

fn app_err_response(e: sbm_app_runtime::runtime::AppError) -> HttpResponse {
    let (status, r) = failure(Failure::App(e));
    refusal(status, &r.error, r.message)
}

/// `GET /api/v1/apps/{id}/schedules`: lists persisted background task schedules
/// for an approved plugin holding the `background` permission.
pub async fn list_schedules(
    req: HttpRequest,
    id: web::types::Path<String>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    require!(require_background_app(&state, &id).await);
    match crate::apps::background::list_schedules(&state.db, &id).await {
        Ok(schedules) => Ok(HttpResponse::Ok().json(&json!({ "schedules": schedules }))),
        Err(e) => Ok(app_err_response(e)),
    }
}

/// `PUT /api/v1/apps/{id}/schedules`: creates, updates, or disables a plugin
/// background task schedule on this Monitor.
pub async fn set_schedule(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Json<SetScheduleBody, Max<4096>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    require!(require_background_app(&state, &id).await);
    let body = body.into_inner();
    match crate::apps::background::set_schedule(&state, &id, &body.task_id, body.cadence).await {
        Ok(schedules) => {
            let mode = match body.cadence {
                Some(sbm_app_runtime::background::TaskCadence::Weekly { .. }) => "weekly",
                Some(sbm_app_runtime::background::TaskCadence::Monthly { .. }) => "monthly",
                None => "off",
            };
            record(
                &req,
                &state,
                format!("app schedule {} {} {mode}", id.as_str(), body.task_id),
            )
            .await;
            Ok(HttpResponse::Ok().json(&json!({ "schedules": schedules })))
        }
        Err(e) => Ok(app_err_response(e)),
    }
}

/// `POST /api/v1/apps/{id}/schedules/{task_id}/run`: triggers a declared
/// background task asynchronously on this Monitor in unattended mode.
pub async fn run_schedule_now(
    req: HttpRequest,
    path: web::types::Path<(String, String)>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    let (id, task_id) = path.into_inner();
    require!(require_background_app(&state, &id).await);
    match crate::apps::background::run_task_now_with_ip(&state, &id, &task_id, peer_ip(&req)).await {
        Ok(()) => Ok(HttpResponse::Accepted().json(&json!({ "started": true }))),
        Err(e) => Ok(app_err_response(e)),
    }
}
