//! End-to-end integration tests for plugin background scheduled tasks, periodic
//! watch hooks, notification dispatch, rate limiting, and migration 046 (#2162).

mod common;

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Instant;

use chrono::TimeZone;
use ntex::http::Method;
use ntex::service::map_state_factory;
use ntex::web::test::{self as web_test, TestServer};
use ntex::web::{self, App};
use sbm_app_runtime::background::{DEFAULT_NOTICE_MAX_PER_WINDOW, Notice, NoticeSeverity, TaskCadence};
use sbm_app_runtime::runtime::AppError;
use serde_json::json;
use server_box_monitor::api::auth::generate_token;
use server_box_monitor::api::server::{Agent, AppState};
use server_box_monitor::api::{app_backend, apps};
use server_box_monitor::apps::background;
use server_box_monitor::apps::runtime::dispatch_plugin_notice;
use server_box_monitor::core::config::Config;
use server_box_monitor::utils::http::install_crypto;

const SECRET: &str = "test-secret-that-is-long-enough-32ch";

async fn server_and_state() -> (TestServer, Arc<AppState>) {
    install_crypto();
    let db = common::database().await;
    common::add_owner(&db).await;
    let config = Config {
        jwt_secret: Some(SECRET.to_string()),
        ..Default::default()
    };
    let state = AppState::new(Arc::new(config), db);
    let kept = state.clone();
    let srv = web_test::server(async move |_| {
        let state = state.clone();
        map_state_factory(
            Agent(state),
            App::<Agent>::new().service(
                web::scope("/api/v1")
                    .service(
                        web::resource("/apps")
                            .route(web::get().to(apps::list))
                            .route(web::post().to(apps::install)),
                    )
                    .service(web::resource("/apps/{id}").route(web::delete().to(apps::remove)))
                    .service(web::resource("/apps/{id}/approval").route(web::put().to(apps::approve)))
                    .service(web::resource("/apps/{id}/ui").route(web::post().to(app_backend::ui)))
                    .service(
                        web::resource("/apps/{id}/schedules")
                            .route(web::get().to(app_backend::list_schedules))
                            .route(web::put().to(app_backend::set_schedule)),
                    )
                    .service(
                        web::resource("/apps/{id}/schedules/{task_id}/run")
                            .route(web::post().to(app_backend::run_schedule_now)),
                    ),
            ),
        )
    });
    (srv, kept)
}

async fn api_call(
    srv: &TestServer,
    method: Method,
    path: &str,
    body: Option<(Vec<u8>, &str)>,
) -> (u16, serde_json::Value) {
    let req = srv
        .request(method, srv.url(path))
        .header(sbm_parser::protocol::HEADER, sbm_parser::protocol::PROTOCOL.to_string())
        .header("Authorization", format!("Bearer {}", generate_token(SECRET).unwrap()))
        .timeout(std::time::Duration::from_secs(30));
    let resp = match body {
        Some((b, ct)) => req.header("content-type", ct).send_body(b).await,
        None => req.send().await,
    }
    .expect("http request");
    let status = resp.status().as_u16();
    let bytes = resp.body().limit(16 << 20).await.unwrap_or_default();
    let json = serde_json::from_slice(&bytes).unwrap_or(serde_json::Value::Null);
    (status, json)
}

fn storage_fsba_bytes() -> Vec<u8> {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../assets/plugins/serverbox.storage.fsba");
    std::fs::read(&path).unwrap_or_else(|e| panic!("read {}: {e}", path.display()))
}

async fn install_and_approve_storage(srv: &TestServer) -> String {
    let bytes = storage_fsba_bytes();
    let (st, installed) = api_call(
        srv,
        Method::POST,
        "/api/v1/apps",
        Some((bytes, "application/octet-stream")),
    )
    .await;
    assert_eq!(st, 200, "install failed: {installed}");
    let sha = installed["sha256"].as_str().unwrap().to_string();
    let perms: Vec<String> = installed["manifest"]["permissions"]
        .as_array()
        .unwrap()
        .iter()
        .filter_map(|v| v.as_str().map(str::to_string))
        .collect();
    assert!(perms.contains(&"background".to_string()));
    assert!(perms.contains(&"notifications".to_string()));

    let approval = serde_json::to_vec(&json!({
        "sha256": sha,
        "permissions": perms,
        "current_password": common::PASSWORD,
    }))
    .unwrap();
    let (st, approved) = api_call(
        srv,
        Method::PUT,
        "/api/v1/apps/serverbox.storage/approval",
        Some((approval, "application/json")),
    )
    .await;
    assert_eq!(st, 200, "approve failed: {approved}");
    sha
}

#[ntex::test]
async fn lk_storage_background_spec_schedule_crud_and_removal_cleanup() {
    let (srv, state) = server_and_state().await;
    let _sha = install_and_approve_storage(&srv).await;

    // 1. Validate background.spec() from real compiled serverbox.storage.fsba.
    let sha: String = sqlx::query_scalar(
        "SELECT sha256 FROM desk_app_file WHERE app_id = 'serverbox.storage' AND path = 'backend.wasm'",
    )
    .fetch_one(&state.db)
    .await
    .unwrap();
    let blobs = state.blobs.clone();
    let sha_c = sha.clone();
    let backend = state
        .apps
        .backend(&sha, move || blobs.read_blocking(&sha_c).ok().flatten())
        .await
        .unwrap();
    assert!(backend.has_background());
    let spec = backend.background_spec().await.unwrap();
    let watch_ids: Vec<&str> = spec.watches.iter().map(|w| w.id.as_str()).collect();
    let task_ids: Vec<&str> = spec.tasks.iter().map(|t| t.id.as_str()).collect();
    assert_eq!(watch_ids, vec!["arrays-pools", "smart"]);
    assert_eq!(task_ids, vec!["scrub", "smartShort", "smartLong"]);

    // 2. Schedule CRUD via Monitor backend + OS and invalid input guards.
    assert!(matches!(
        background::set_schedule_for_os(
            &state,
            "serverbox.storage",
            "scrub",
            Some(TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 }),
            "macos",
        ).await,
        Err(AppError::FailedPrecondition(ref m)) if m == "unsupportedOs"
    ));

    let rows = background::set_schedule_for_os(
        &state,
        "serverbox.storage",
        "scrub",
        Some(TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 }),
        "linux",
    )
    .await
    .unwrap();
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0].task_id, "scrub");
    assert_eq!(rows[0].cadence, TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 });

    let rows = background::set_schedule_for_os(
        &state,
        "serverbox.storage",
        "smartShort",
        Some(TaskCadence::Monthly { day: 15, hour: 2, minute: 30 }),
        "linux",
    )
    .await
    .unwrap();
    assert_eq!(rows.len(), 2);

    assert!(matches!(
        background::set_schedule_for_os(
            &state,
            "serverbox.storage",
            "unknownTask",
            Some(TaskCadence::Weekly { weekday: 1, hour: 3, minute: 0 }),
            "linux",
        ).await,
        Err(AppError::InvalidArgument(_))
    ));
    assert!(matches!(
        background::set_schedule_for_os(
            &state,
            "serverbox.storage",
            "scrub",
            Some(TaskCadence::Weekly { weekday: 9, hour: 3, minute: 0 }),
            "linux",
        ).await,
        Err(AppError::InvalidArgument(_))
    ));
    assert!(matches!(
        background::set_schedule_for_os(
            &state,
            "serverbox.storage",
            "scrub",
            Some(TaskCadence::Monthly { day: 1, hour: 99, minute: 99 }),
            "linux",
        ).await,
        Err(AppError::InvalidArgument(_))
    ));

    // Disable smartShort.
    let rows = background::set_schedule_for_os(&state, "serverbox.storage", "smartShort", None, "linux")
        .await
        .unwrap();
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0].task_id, "scrub");

    // 3. Removing the app must delete its persisted schedule rows.
    let reauth = serde_json::to_vec(&json!({ "current_password": common::PASSWORD })).unwrap();
    let (st, _) = api_call(
        &srv,
        Method::DELETE,
        "/api/v1/apps/serverbox.storage",
        Some((reauth, "application/json")),
    )
    .await;
    assert_eq!(st, 204);
    let remaining = background::list_schedules(&state.db, "serverbox.storage").await.unwrap();
    assert!(remaining.is_empty());
}

#[ntex::test]
async fn plugin_notify_writes_desk_notification_and_enforces_rate_limit() {
    let (_srv, state) = server_and_state().await;

    dispatch_plugin_notice(
        &state,
        "serverbox.storage",
        Notice {
            key: "md:md0".into(),
            level: NoticeSeverity::Warning,
            subject: "RAID array md0 is degraded".into(),
            body: "Check array members.".into(),
            kind: Some("storage.arrayDegraded".into()),
            params_json: Some(r#"{"array":"md0"}"#.into()),
            push: false,
        },
    )
    .await
    .unwrap();

    let row: (String, String, String, Option<String>, Option<String>) = sqlx::query_as(
        "SELECT level, source, subject, kind, params FROM desk_notification ORDER BY id DESC LIMIT 1",
    )
    .fetch_one(&state.db)
    .await
    .unwrap();
    assert_eq!(row.0, "warning");
    assert_eq!(row.1, "app:serverbox.storage");
    assert_eq!(row.2, "RAID array md0 is degraded");
    assert_eq!(row.3.as_deref(), Some("storage.arrayDegraded"));
    assert_eq!(row.4.as_deref(), Some(r#"{"array":"md0"}"#));

    // Fill the remainder of the sliding window, then verify rate limiting.
    for i in 1..DEFAULT_NOTICE_MAX_PER_WINDOW {
        dispatch_plugin_notice(
            &state,
            "serverbox.storage",
            Notice {
                key: format!("k:{i}"),
                level: NoticeSeverity::Info,
                subject: format!("Event {i}"),
                body: String::new(),
                kind: None,
                params_json: None,
                push: false,
            },
        )
        .await
        .unwrap();
    }
    let blocked = dispatch_plugin_notice(
        &state,
        "serverbox.storage",
        Notice {
            key: "k:overflow".into(),
            level: NoticeSeverity::Info,
            subject: "Overflow".into(),
            body: String::new(),
            kind: None,
            params_json: None,
            push: false,
        },
    )
    .await;
    assert!(matches!(blocked, Err(AppError::ResourceExhausted(ref m)) if m == "rateLimited"));
}

#[ntex::test]
async fn scheduler_runs_due_task_once_per_slot_and_records_last_run() {
    let (srv, state) = server_and_state().await;
    let _sha = install_and_approve_storage(&srv).await;

    // Schedule `scrub` for Wednesday 03:00.
    background::set_schedule_for_os(
        &state,
        "serverbox.storage",
        "scrub",
        Some(TaskCadence::Weekly { weekday: 2, hour: 3, minute: 0 }),
        "linux",
    )
    .await
    .unwrap();

    // A slot that predates `updated_at` must NOT fire immediately on creation.
    let before_creation = chrono::Local
        .with_ymd_and_hms(2026, 10, 14, 10, 0, 0)
        .unwrap();
    let t0 = Instant::now();
    background::run_tick_at(&state, before_creation, t0, "linux").await;
    let rows0 = background::list_schedules(&state.db, "serverbox.storage").await.unwrap();
    assert!(
        rows0[0].last_run.is_none(),
        "newly created schedule must not retroactively fire a past slot"
    );

    // Backdate `updated_at` to before the Wednesday 03:00 slot and tick at 10:00.
    sqlx::query("UPDATE plugin_task_schedule SET updated_at = '2026-10-01T00:00:00Z' WHERE app_id = 'serverbox.storage'")
        .execute(&state.db)
        .await
        .unwrap();
    background::run_tick_at(&state, before_creation, t0 + std::time::Duration::from_secs(10), "linux").await;

    let rows = background::list_schedules(&state.db, "serverbox.storage").await.unwrap();
    assert_eq!(rows.len(), 1);
    let first_run = rows[0]
        .last_run
        .clone()
        .expect("due scheduled task must record last_run");

    // Second tick within the same weekly slot (1 minute later) must NOT rerun.
    let now_later = chrono::Local
        .with_ymd_and_hms(2026, 10, 14, 10, 1, 0)
        .unwrap();
    background::run_tick_at(&state, now_later, t0 + std::time::Duration::from_secs(60), "linux").await;

    let rows2 = background::list_schedules(&state.db, "serverbox.storage").await.unwrap();
    assert_eq!(rows2[0].last_run.as_deref(), Some(first_run.as_str()));
}

#[tokio::test]
async fn migration_046_moves_legacy_storage_maintenance_rows() {
    let pool = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
    // Apply migrations 001..045, insert a legacy `storage_maintenance` row,
    // then run the full migrator (including 046).
    let migrator = &server_box_monitor::db::database::MIGRATOR;
    for m in migrator.iter().filter(|m| m.version < 46) {
        sqlx::raw_sql(m.sql.as_ref()).execute(&pool).await.unwrap();
        sqlx::query(
            "CREATE TABLE IF NOT EXISTS _sqlx_migrations (
                version BIGINT PRIMARY KEY,
                description TEXT NOT NULL,
                installed_on TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
                success BOOLEAN NOT NULL,
                checksum BLOB NOT NULL,
                execution_time BIGINT NOT NULL
            )",
        )
        .execute(&pool)
        .await
        .unwrap();
        sqlx::query(
            "INSERT INTO _sqlx_migrations (version, description, success, checksum, execution_time) VALUES (?, ?, 1, ?, 0)",
        )
        .bind(m.version)
        .bind(m.description.as_ref())
        .bind(m.checksum.as_ref())
        .execute(&pool)
        .await
        .unwrap();
    }

    sqlx::query(
        "INSERT INTO storage_maintenance (task, every, at, day, last_run, last_error, updated_at) \
         VALUES ('scrub', 'weekly', '03:00', 6, '2026-10-11T03:00:00+00:00', NULL, '2026-10-01T00:00:00Z')",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator.run(&pool).await.unwrap();

    let legacy_exists: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM sqlite_master WHERE type = 'table' AND name = 'storage_maintenance'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(legacy_exists, 0);

    let migrated = background::list_schedules(&pool, "serverbox.storage").await.unwrap();
    assert_eq!(migrated.len(), 1);
    assert_eq!(migrated[0].task_id, "scrub");
    assert_eq!(migrated[0].cadence, TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 });
    assert_eq!(
        migrated[0].last_run.as_deref(),
        Some("2026-10-11T03:00:00+00:00")
    );
}

#[ntex::test]
async fn http_schedules_endpoints_enforce_permissions_and_roundtrip() {
    let (srv, state) = server_and_state().await;

    // 1. Uninstalled app returns 404.
    let (st, _) = api_call(&srv, Method::GET, "/api/v1/apps/serverbox.storage/schedules", None).await;
    assert_eq!(st, 404);

    // 2. Install & approve, then strip `background` permission -> 403 permissionDenied.
    let _sha = install_and_approve_storage(&srv).await;
    sqlx::query("UPDATE desk_app_package SET approved_permissions = '[\"process\",\"status\"]' WHERE app_id = 'serverbox.storage'")
        .execute(&state.db)
        .await
        .unwrap();

    let (st, body) = api_call(&srv, Method::GET, "/api/v1/apps/serverbox.storage/schedules", None).await;
    assert_eq!(st, 403);
    assert_eq!(body["error"], "permissionDenied");

    // 3. Grant `background` (intentionally omitting `root` so even on a Linux
    //    test host running as root, the spawned scrub task is refused at the
    //    Wasmtime permission boundary and never executes host maintenance).
    sqlx::query("UPDATE desk_app_package SET approved_permissions = '[\"process\",\"status\",\"metrics\",\"background\",\"notifications\"]' WHERE app_id = 'serverbox.storage'")
        .execute(&state.db)
        .await
        .unwrap();

    // Pre-populate a schedule row to test GET serialization regardless of host OS.
    background::set_schedule_for_os(
        &state,
        "serverbox.storage",
        "scrub",
        Some(TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 }),
        "linux",
    )
    .await
    .unwrap();
    let (st, body) = api_call(&srv, Method::GET, "/api/v1/apps/serverbox.storage/schedules", None).await;
    assert_eq!(st, 200, "GET schedules failed: {body}");
    let schedules = body["schedules"].as_array().unwrap();
    assert_eq!(schedules.len(), 1);
    assert_eq!(schedules[0]["taskId"], "scrub");
    assert_eq!(schedules[0]["cadence"], json!({ "every": "weekly", "weekday": 6, "hour": 3, "minute": 0 }));

    // 4. PUT invalid schedule -> 400.
    let bad = serde_json::to_vec(&json!({
        "taskId": "scrub",
        "cadence": { "every": "weekly", "weekday": 6, "hour": 99, "minute": 99 },
    }))
    .unwrap();
    let (st, body) = api_call(
        &srv,
        Method::PUT,
        "/api/v1/apps/serverbox.storage/schedules",
        Some((bad, "application/json")),
    )
    .await;
    assert_eq!(st, 400);
    assert_eq!(body["error"], "invalidArgument");

    // 5. PUT disable (`cadence: null`) works on every OS.
    let disable = serde_json::to_vec(&json!({
        "taskId": "scrub",
        "cadence": null,
    }))
    .unwrap();
    let (st, body) = api_call(
        &srv,
        Method::PUT,
        "/api/v1/apps/serverbox.storage/schedules",
        Some((disable, "application/json")),
    )
    .await;
    assert_eq!(st, 200, "disable failed: {body}");
    assert_eq!(body["schedules"].as_array().unwrap().len(), 0);

    let audit_count: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM access_log WHERE detail = 'app schedule serverbox.storage scrub off'",
    )
    .fetch_one(&state.db)
    .await
    .unwrap();
    assert_eq!(audit_count, 1, "expected PUT disable to record an audit log entry");

    // 6. POST unknown task_id returns 400 invalidTask.
    let (st, body) = api_call(
        &srv,
        Method::POST,
        "/api/v1/apps/serverbox.storage/schedules/nonexistent/run",
        None,
    )
    .await;
    assert_eq!(st, 400, "unknown task should fail with 400: {body}");
    assert_eq!(body["message"], "invalidTask");

    // 7. POST run on non-Linux returns 409 unsupportedOs; on Linux returns 202.
    let (st, body) = api_call(
        &srv,
        Method::POST,
        "/api/v1/apps/serverbox.storage/schedules/scrub/run",
        None,
    )
    .await;
    if cfg!(target_os = "linux") {
        assert_eq!(st, 202, "run failed: {body}");
        assert_eq!(body["started"], true);
    } else {
        assert_eq!(st, 409, "expected unsupportedOs on non-linux: {body}");
        assert_eq!(body["message"], "unsupportedOs");
    }
}
