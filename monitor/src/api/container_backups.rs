//! `/api/v1/container-backups*` — backups of containers' volumes and bound
//! folders (`container_backups`). Restoring and removing re-ask the
//! password.
//!
//! - `GET /container-backups`: every finished backup, newest first.
//! - `POST /container-backups`: `{containers: [id], project, stop}` backs up
//!   those containers (with `project`, their whole compose project); answers
//!   the job (202).
//! - `GET /container-backups/job?since=<seq>`, `POST …/job/cancel`.
//! - `POST /container-backups/{id}/restore` (password): written back.
//! - `DELETE /container-backups/{id}` (password).
//! - `PUT /container-backups/settings`: `{destination, keep}`, the folder
//!   backups go to (a backup disk's mount; null beside the database) and how
//!   many of each are kept.
//! - `POST /container-backups/schedules`: `{containers: [name], project, stop,
//!   every, at, weekday, keep}`; `DELETE /container-backups/schedules/{id}`.
//!
//! The list answers the settings, the free space where backups go, the
//! schedules and the job too.

use crate::api::WebError;
use std::sync::Arc;

use ntex::web::{self, HttpRequest, HttpResponse};
use serde::Deserialize;
use serde_json::json;

use super::admin::reauth;
use super::authz;
use super::server::AppState;
use super::ws::audit::{Action, Event, Kind, Outcome};
use crate::container_backups;
use crate::stacks::Refusal;

fn refused(r: Refusal) -> HttpResponse {
    let status = ntex::http::StatusCode::from_u16(r.status).unwrap_or(ntex::http::StatusCode::BAD_REQUEST);
    HttpResponse::builder(status).json(&r)
}

pub async fn list(req: HttpRequest, state: Arc<AppState>) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    let job = state.container_backups.job().map(|j| j.view(u64::MAX));
    Ok(HttpResponse::Ok().json(&json!({
        "backups": container_backups::list(&state).await,
        "job": job,
        "settings": container_backups::settings(&state.db).await,
        "folder": state.container_backups.root(),
        "default_folder": state.container_backups.default_root(),
        "free_bytes": container_backups::free_bytes(&state).await,
        "schedules": container_backups::schedules(&state.db).await,
    })))
}

#[derive(Deserialize)]
pub struct CreateBody {
    containers: Vec<String>,
    #[serde(default)]
    project: bool,
    #[serde(default = "yes")]
    stop: bool,
}

fn yes() -> bool {
    true
}

pub async fn create(
    req: HttpRequest,
    body: web::types::Json<CreateBody>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    if body.containers.is_empty() || body.containers.len() > 64 {
        return Ok(HttpResponse::BadRequest().json(&json!({ "error": "invalidContainer" })));
    }
    match container_backups::back_up(&state, &body.containers, body.project, body.stop, None).await {
        Ok(job) => Ok(HttpResponse::Accepted().json(&job.view(0))),
        Err(r) => Ok(refused(r)),
    }
}

#[derive(Deserialize)]
pub struct JobQuery {
    #[serde(default)]
    since: u64,
}

pub async fn job(
    req: HttpRequest,
    query: web::types::Query<JobQuery>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    match state.container_backups.job() {
        Some(job) => Ok(HttpResponse::Ok().json(&job.view(query.since))),
        None => Ok(HttpResponse::NotFound().json(&json!({ "error": "notFound" }))),
    }
}

pub async fn cancel(req: HttpRequest, state: Arc<AppState>) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    if let Some(job) = state.container_backups.job() {
        job.cancel();
    }
    Ok(HttpResponse::NoContent().build())
}

#[derive(Deserialize, Default)]
pub struct PasswordBody {
    current_password: Option<String>,
}

pub async fn restore(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Option<web::types::Json<PasswordBody>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    let body = body.map(|b| b.into_inner()).unwrap_or_default();
    require!(reauth(&req, &state, body.current_password.as_deref()).await);
    match container_backups::restore(&state, &id).await {
        Ok(job) => Ok(HttpResponse::Accepted().json(&job.view(0))),
        Err(r) => Ok(refused(r)),
    }
}

#[derive(serde::Serialize)]
struct BackupDestination {
    path: String,
    free: Option<u64>,
}

const BACKUP_SYSTEM_DIRS: &[&str] = &[
    "/", "/bin", "/boot", "/dev", "/etc", "/home", "/lib", "/lib32", "/lib64", "/opt", "/proc",
    "/root", "/run", "/sbin", "/srv", "/sys", "/tmp", "/usr", "/var",
];
const BACKUP_SYSTEM_TREES: &[&str] = &[
    "/bin/", "/boot/", "/dev/", "/etc/", "/lib/", "/lib32/", "/lib64/", "/proc/", "/run/",
    "/sbin/", "/sys/", "/usr/",
];

fn collect_backup_destinations(v: &serde_json::Value, out: &mut Vec<BackupDestination>) {
    let free = v["fsavail"]
        .as_u64()
        .or_else(|| v["fsavail"].as_str().and_then(|s| s.trim().parse().ok()));
    let mut mounts: Vec<&str> = Vec::new();
    match &v["mountpoints"] {
        serde_json::Value::Array(items) => {
            mounts.extend(items.iter().filter_map(|m| m.as_str()).map(str::trim));
        }
        _ => {
            if let Some(m) = v["mountpoint"].as_str().map(str::trim) {
                mounts.push(m);
            }
        }
    }
    for m in mounts {
        if !m.starts_with('/') {
            continue;
        }
        let trimmed = m.trim_end_matches('/');
        let system = trimmed.is_empty()
            || BACKUP_SYSTEM_DIRS.contains(&trimmed)
            || (BACKUP_SYSTEM_TREES.iter().any(|t| trimmed.starts_with(t))
                && !trimmed.starts_with("/run/media/"));
        if !system && !out.iter().any(|d| d.path == m) {
            out.push(BackupDestination { path: m.to_string(), free });
        }
    }
    if let Some(children) = v["children"].as_array() {
        for child in children {
            collect_backup_destinations(child, out);
        }
    }
}

/// `GET /container-backups/destinations`: the mounted filesystems backups
/// may go to, with what is free on each. Empty where disks cannot be read
/// (not Linux, no lsblk).
pub async fn destinations(req: HttpRequest, state: Arc<AppState>) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    let limits = super::machine::at_least(&state.remote_access.exec, 8 << 20);
    let mut found = Vec::new();
    if let Ok(out) = super::exec::run(
        "lsblk -J -b -o MOUNTPOINTS,FSAVAIL 2>/dev/null || lsblk -J -b -o MOUNTPOINT,FSAVAIL 2>/dev/null",
        None,
        None,
        &limits,
    )
    .await
        && !out.timed_out
        && let Ok(json) = serde_json::from_str::<serde_json::Value>(&out.stdout)
        && let Some(devs) = json["blockdevices"].as_array()
    {
        for dev in devs {
            collect_backup_destinations(dev, &mut found);
        }
    }
    Ok(HttpResponse::Ok().json(&json!({ "destinations": found })))
}

pub async fn remove(
    req: HttpRequest,
    id: web::types::Path<String>,
    body: Option<web::types::Json<PasswordBody>>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    let body = body.map(|b| b.into_inner()).unwrap_or_default();
    require!(reauth(&req, &state, body.current_password.as_deref()).await);
    match container_backups::remove(&state, &id).await {
        Ok(()) => {
            Event::new(Kind::Machine, Action::Write, Outcome::Ok)
                .detail(format!("container backup {id} removed"))
                .record(&state.db)
                .await;
            Ok(HttpResponse::NoContent().build())
        }
        Err(r) => Ok(refused(r)),
    }
}

pub async fn put_settings(
    req: HttpRequest,
    body: web::types::Json<container_backups::Settings>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    match container_backups::set_settings(&state, body.into_inner()).await {
        Ok(settings) => {
            Event::new(Kind::Machine, Action::Write, Outcome::Ok)
                .detail(format!("container backups go to {}", settings.destination.as_deref().unwrap_or("the default folder")))
                .record(&state.db)
                .await;
            Ok(HttpResponse::Ok().json(&settings))
        }
        Err(r) => Ok(refused(r)),
    }
}

pub async fn add_schedule(
    req: HttpRequest,
    body: web::types::Json<container_backups::NewSchedule>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    match container_backups::add_schedule(&state, body.into_inner()).await {
        Ok(schedule) => Ok(HttpResponse::Created().json(&schedule)),
        Err(r) => Ok(refused(r)),
    }
}

pub async fn remove_schedule(
    req: HttpRequest,
    id: web::types::Path<String>,
    state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    require!(authz::acting_caller(&req, &state).await);
    match container_backups::remove_schedule(&state, &id).await {
        Ok(()) => Ok(HttpResponse::NoContent().build()),
        Err(r) => Ok(refused(r)),
    }
}
