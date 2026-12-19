//! `PUT /api/v1/fs/write` — writing under the roots, and the optional
//! `if_version` that lets the panel's editor refuse to overwrite someone
//! else's change.
//!
//! The roots themselves, and every escape route out of them, are `fs_roots.rs`
//! and `fs_protected.rs`; this is only the write handler's own contract.

mod common;

use ntex::http::Method;
use ntex::service::map_state_factory;
use ntex::web::test::{self as web_test, TestServer};
use ntex::web::{self, App};
use server_box_monitor::api::auth::generate_token;
use server_box_monitor::api::server::Agent;
use server_box_monitor::core::config::Config;
use server_box_monitor::utils::http::install_crypto;

const SECRET: &str = "test-secret-that-is-long-enough-32ch";

/// An agent with its account.
async fn server() -> TestServer {
    install_crypto();
    let config = Config {
        jwt_secret: Some(SECRET.to_string()),
        ..Default::default()
    };
    let state = common::owned_state(config).await;
    web_test::server(async move |_| {
        let state = state.clone();
        map_state_factory(Agent(state), App::<Agent>::new().service(
            web::scope("/api/v1")
                .route(
                    "/fs/write",
                    web::put().to(server_box_monitor::api::fs::write),
                )
                .route("/fs/stat", web::get().to(server_box_monitor::api::fs::stat))
                .route(
                    "/fs/rename",
                    web::post().to(server_box_monitor::api::fs::rename),
                ),
        ))
    })
}

/// One request with a bearer token, and its status and JSON body.
async fn call(
    srv: &TestServer,
    method: Method,
    path: &str,
    body: Option<&str>,
) -> (u16, serde_json::Value) {
    let req = srv
        .request(method, srv.url(path))
        .header(sbm_parser::protocol::HEADER, sbm_parser::protocol::PROTOCOL.to_string())
        .timeout(std::time::Duration::from_secs(30))
        .header(
            "Authorization",
            format!("Bearer {}", generate_token(SECRET).unwrap()),
        );
    let resp = match body {
        Some(body) => req.send_body(body.as_bytes().to_vec()).await.unwrap(),
        None => req.send().await.unwrap(),
    };
    let status = resp.status().as_u16();
    let bytes = resp.body().limit(1 << 20).await.unwrap_or_default();
    (
        status,
        serde_json::from_slice(&bytes).unwrap_or(serde_json::Value::Null),
    )
}

/// One write, and its status and body.
async fn write(
    srv: &TestServer,
    path: &str,
    if_version: Option<&str>,
    body: &str,
) -> (u16, serde_json::Value) {
    let mut target = format!("/api/v1/fs/write?path={}", urlencode(path));
    if let Some(version) = if_version {
        target.push_str(&format!("&if_version={}", urlencode(version)));
    }
    call(srv, Method::PUT, &target, Some(body)).await
}

/// The `version` the listing reports for a path — what an editor saves back.
async fn version_of(srv: &TestServer, path: &str) -> String {
    let (status, body) = call(
        srv,
        Method::GET,
        &format!("/api/v1/fs/stat?path={}", urlencode(path)),
        None,
    )
    .await;
    assert_eq!(status, 200, "{body}");
    body["version"]
        .as_str()
        .unwrap_or_else(|| panic!("no version in {body}"))
        .to_owned()
}

/// Enough of percent-encoding for a path or a token in a query string: a temp
/// path carries `/` (legal unencoded) and the token carries `-`.
/// Every byte but RFC 3986's unreserved ones: a Windows path's `\` is not
/// allowed in a request target, and ntex 4 refuses it.
fn urlencode(value: &str) -> String {
    value
        .bytes()
        .map(|b| match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => (b as char).to_string(),
            _ => format!("%{b:02X}"),
        })
        .collect()
}

#[ntex::test]
async fn a_matching_version_writes() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "before").unwrap();
    let srv = server().await;
    let version = version_of(&srv, path.to_str().unwrap()).await;

    let (status, _) = write(&srv, path.to_str().unwrap(), Some(&version), "after").await;

    assert_eq!(status, 200);
    assert_eq!(std::fs::read_to_string(&path).unwrap(), "after");
}

#[ntex::test]
async fn a_write_answers_with_the_version_it_left() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "before").unwrap();
    let srv = server().await;
    let first = version_of(&srv, path.to_str().unwrap()).await;

    let (status, body) = write(&srv, path.to_str().unwrap(), Some(&first), "after, longer").await;
    assert_eq!(status, 200, "{body}");
    let next = body["version"].as_str().expect("a version").to_owned();

    // What the editor saves with next time, and the file as it now is.
    assert_eq!(next, version_of(&srv, path.to_str().unwrap()).await);
    let (status, _) = write(&srv, path.to_str().unwrap(), Some(&next), "again").await;
    assert_eq!(status, 200);
}

#[ntex::test]
async fn a_mismatched_version_is_refused_and_leaves_the_file_alone() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "before").unwrap();
    let srv = server().await;

    let (status, body) = write(&srv, path.to_str().unwrap(), Some("1-1"), "after").await;

    assert_eq!(status, 409);
    assert_eq!(body["error"], "modified");
    assert_eq!(std::fs::read_to_string(&path).unwrap(), "before");
}

/// The reason the token is not the second-resolution time: two writes inside
/// one second are the ordinary case for an editor, and the second one — sent
/// with what the caller read before the first — must still be refused.
#[ntex::test]
async fn a_second_write_in_the_same_second_is_refused() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "x").unwrap();
    let srv = server().await;
    let version = version_of(&srv, path.to_str().unwrap()).await;

    // The larger body makes this deterministic even on a filesystem whose
    // clock has no sub-second resolution: the size alone changes the token.
    let (status, _) = write(&srv, path.to_str().unwrap(), Some(&version), "aaaa").await;
    assert_eq!(status, 200);

    let (status, body) = write(&srv, path.to_str().unwrap(), Some(&version), "bbbb").await;
    assert_eq!(status, 409, "{body}");
    assert_eq!(std::fs::read_to_string(&path).unwrap(), "aaaa");
}

#[ntex::test]
async fn no_parameter_writes_as_before() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "before").unwrap();
    let srv = server().await;

    let (status, _) = write(&srv, path.to_str().unwrap(), None, "after").await;

    assert_eq!(status, 200);
    assert_eq!(std::fs::read_to_string(&path).unwrap(), "after");
}

#[ntex::test]
async fn a_deleted_file_with_the_parameter_is_refused() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("gone.txt");
    let srv = server().await;

    let (status, body) = write(&srv, path.to_str().unwrap(), Some("1-1"), "new").await;

    assert_eq!(status, 409);
    assert_eq!(body["error"], "modified");
    // Not recreated: the point of the check is that a save cannot bring back a
    // file someone removed while it was open.
    assert!(!path.exists());
}

/// What a listing reports is what the guard takes: the two are one token, and
/// a client never composes one.
#[ntex::test]
async fn the_version_changes_when_the_file_does() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "one").unwrap();
    let srv = server().await;

    let first = version_of(&srv, path.to_str().unwrap()).await;
    let (status, _) = write(&srv, path.to_str().unwrap(), Some(&first), "one!").await;
    assert_eq!(status, 200);
    let second = version_of(&srv, path.to_str().unwrap()).await;

    assert_ne!(first, second);
    // And the new one is what the next save needs.
    let (status, _) = write(&srv, path.to_str().unwrap(), Some(&second), "one!!").await;
    assert_eq!(status, 200);
}

/// Two saves of one file carrying the same version: exactly one lands. The
/// check and the rename are one step for the agent's writers, so the second
/// sees the first's file and is refused instead of replacing it. Repeated,
/// since without that step the two interleave only some of the time.
#[ntex::test]
async fn two_saves_of_one_version_land_once() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("note.txt");
    std::fs::write(&path, "start").unwrap();
    let srv = server().await;
    let p = path.to_str().unwrap();

    for round in 0..20 {
        let version = version_of(&srv, p).await;
        let (first, second) = (format!("first {round}"), format!("second write {round}"));
        let (a, b) = futures::join!(
            write(&srv, p, Some(&version), &first),
            write(&srv, p, Some(&version), &second),
        );
        let mut statuses = [a.0, b.0];
        statuses.sort_unstable();
        assert_eq!(statuses, [200, 409], "round {round}: {a:?} {b:?}");
    }
}

/// A client that goes away halfway through an upload leaves nothing behind:
/// the handler is dropped mid-stream, and the staged copy goes with it.
#[ntex::test]
async fn an_abandoned_upload_leaves_no_staged_file() {
    use std::io::Write;

    let dir = tempfile::tempdir().unwrap();
    let root = std::fs::canonicalize(dir.path()).unwrap();
    let srv = server().await;
    let target = root.join("big.bin");

    let mut socket = std::net::TcpStream::connect(srv.addr()).unwrap();
    let token = generate_token(SECRET).unwrap();
    write!(
        socket,
        "PUT /api/v1/fs/write?path={} HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer {token}\r\nContent-Length: 1000000\r\n\r\n",
        urlencode(target.to_str().unwrap())
    )
    .unwrap();
    socket.write_all(&[b'x'; 4096]).unwrap();
    socket.flush().unwrap();

    // The staged copy exists while the upload is in flight...
    let staged = || {
        std::fs::read_dir(&root)
            .unwrap()
            .filter_map(Result::ok)
            .filter(|e| e.file_name().to_string_lossy().contains(".sbm-part-"))
            .count()
    };
    let mut seen = false;
    for _ in 0..50 {
        if staged() > 0 {
            seen = true;
            break;
        }
        ntex::time::sleep(std::time::Duration::from_millis(20)).await;
    }
    assert!(seen, "the upload should have started staging");

    // ...and is gone once the client hangs up.
    drop(socket);
    let mut gone = false;
    for _ in 0..100 {
        if staged() == 0 {
            gone = true;
            break;
        }
        ntex::time::sleep(std::time::Duration::from_millis(20)).await;
    }
    assert!(gone, "an abandoned upload left its staged file");
    assert!(!target.exists());
}

#[ntex::test]
async fn no_replace_refuses_an_occupied_name_and_creates_a_free_one() {
    let dir = tempfile::tempdir().unwrap();
    let taken = dir.path().join("taken.txt");
    let free = dir.path().join("free.txt");
    std::fs::write(&taken, "theirs").unwrap();
    let srv = server().await;

    let target = format!("/api/v1/fs/write?path={}&no_replace=true", urlencode(taken.to_str().unwrap()));
    let (status, body) = call(&srv, Method::PUT, &target, Some("mine")).await;
    assert_eq!(status, 409, "{body}");
    assert_eq!(body["error"], "exists");
    assert_eq!(std::fs::read_to_string(&taken).unwrap(), "theirs");

    let target = format!("/api/v1/fs/write?path={}&no_replace=true", urlencode(free.to_str().unwrap()));
    let (status, body) = call(&srv, Method::PUT, &target, Some("mine")).await;
    assert_eq!(status, 200, "{body}");
    assert_eq!(std::fs::read_to_string(&free).unwrap(), "mine");
    assert_eq!(std::fs::read_dir(dir.path()).unwrap().count(), 2, "a staged or reserved file was left");
}

#[ntex::test]
async fn a_rename_with_no_replace_keeps_what_is_there() {
    let dir = tempfile::tempdir().unwrap();
    let from = dir.path().join("from.txt");
    let taken = dir.path().join("taken.txt");
    std::fs::write(&from, "mine").unwrap();
    std::fs::write(&taken, "theirs").unwrap();
    let srv = server().await;

    let rename = |to: &std::path::Path| {
        serde_json::json!({ "from": from.to_str().unwrap(), "to": to.to_str().unwrap(), "no_replace": true })
            .to_string()
    };
    let req = |body: String| {
        let srv = &srv;
        async move {
            let resp = srv
                .request(Method::POST, srv.url("/api/v1/fs/rename"))
                .header(sbm_parser::protocol::HEADER, sbm_parser::protocol::PROTOCOL.to_string())
                .header("Authorization", format!("Bearer {}", generate_token(SECRET).unwrap()))
                .header("content-type", "application/json")
                .send_body(body.into_bytes())
                .await
                .unwrap();
            resp.status().as_u16()
        }
    };

    assert_eq!(req(rename(&taken)).await, 409);
    assert_eq!(std::fs::read_to_string(&taken).unwrap(), "theirs");
    assert_eq!(std::fs::read_to_string(&from).unwrap(), "mine");

    let free = dir.path().join("free.txt");
    assert_eq!(req(rename(&free)).await, 200);
    assert_eq!(std::fs::read_to_string(&free).unwrap(), "mine");
    assert!(!from.exists());
}
