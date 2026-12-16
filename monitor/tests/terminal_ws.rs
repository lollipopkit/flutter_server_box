//! End-to-end coverage for `GET /api/v1/terminal/ws`.
//!
//! The admission rules, the control protocol and the session machinery
//! (replay, takeover, the cap, the reaper) are exercised against the real app
//! and a real shell on a local PTY — the only kind of shell there is.

mod common;

use std::sync::{Arc, Once};
use std::time::Duration;

use ntex::io::{Io, Sealed};
use ntex::service::map_state_factory;
use ntex::time::timeout;
use ntex::time::Seconds;
use ntex::util::ByteString;
use ntex::web::test::{self as web_test, TestServer};
use ntex::web::{self, App};
use ntex::ws::error::WsClientError;
use ntex::ws::{self, WsClient, WsClientConfig, WsConnection};
use rustls::crypto::ring;
use server_box_monitor::api::authz::end_account;
use server_box_monitor::api::server::{Agent, AppState};
use server_box_monitor::api::ws::session::Replay;
use server_box_monitor::api::ws::terminal::terminal_ws;
use server_box_monitor::api::ws::ticket::Purpose;
use server_box_monitor::core::config::Config;
use server_box_monitor::core::remote_access::RemoteAccessConfig;

fn ensure_crypto_provider() {
    static ONCE: Once = Once::new();
    ONCE.call_once(|| {
        let _ = ring::default_provider().install_default();
    });
}

/// A state with [tune] applied to the remote-access section first (a cap, a
/// scrollback, a grace).
async fn state_with(tune: impl FnOnce(&mut RemoteAccessConfig)) -> Arc<AppState> {
    ensure_crypto_provider();
    let mut config = Config {
        jwt_secret: Some("test-secret-that-is-long-enough-32ch".to_string()),
        ..Default::default()
    };
    let mut remote = config.get_remote_access();
    tune(&mut remote);
    config.remote_access = Some(remote);

    let db = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
    sqlx::migrate!("./migrations").run(&db).await.unwrap();
    common::add_owner(&db).await;
    AppState::new(Arc::new(config), db)
}

async fn app_state() -> Arc<AppState> {
    state_with(|_| {}).await
}

async fn test_server(state: Arc<AppState>) -> TestServer {
    web_test::server(async move |_| {
        let state = state.clone();
        map_state_factory(Agent(state), App::<Agent>::new()
            .service(web::scope("/api/v1").route("/terminal/ws", web::get().to(terminal_ws))))
    })
}

/// Reads frames until a Text one arrives, and returns it parsed.
///
/// Skips the heartbeat and any binary the session might have produced, so a
/// test can assert on the reply it cares about without racing the pumps.
async fn next_control(io: &Io<Sealed>, codec: &ws::Codec) -> serde_json::Value {
    loop {
        let frame = timeout(Duration::from_secs(5), io.recv(codec))
            .await
            .expect("a control frame should arrive")
            .unwrap()
            .expect("the connection should stay open");
        if let ws::Frame::Text(data) = frame {
            let value: serde_json::Value = serde_json::from_slice(&data).unwrap();
            if value["type"] == "hb" {
                continue;
            }
            return value;
        }
    }
}

async fn open_terminal(srv: &TestServer, ticket: &str) -> (Io<Sealed>, ws::Codec) {
    let conn = terminal_connection(srv, ticket)
        .await
        .expect("upgrade should succeed");
    let (io, codec, _) = conn.into_inner();
    (io, codec)
}

async fn terminal_connection(
    srv: &TestServer,
    ticket: &str,
) -> Result<WsConnection<Sealed>, ntex::Error<WsClientError>> {
    WsClient::new(
        srv.url("/api/v1/terminal/ws"),
        WsClientConfig::new()
            .set_address(srv.addr())
            .set_handshake_timeout(Seconds(60))
            .set_protocols([format!("sbm-ticket.{ticket}")])
            .unwrap(),
    )
    .connect()
    .await
    .map(WsConnection::seal)
}

#[ntex::test]
async fn a_missing_or_forged_ticket_is_refused() {
    let state = app_state().await;
    let srv = test_server(state).await;

    assert!(srv.ws_at("/api/v1/terminal/ws").await.is_err());
    assert!(terminal_connection(&srv, "dead.beef").await.is_err());
}

#[ntex::test]
async fn a_ticket_works_only_once() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    assert!(terminal_connection(&srv, &ticket).await.is_ok());
    assert!(terminal_connection(&srv, &ticket).await.is_err());
}

#[ntex::test]
async fn a_failed_upgrade_does_not_burn_the_ticket() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let response = srv.get("/api/v1/terminal/ws").send().await.unwrap();
    assert!(!response.status().is_success());
    assert!(terminal_connection(&srv, &ticket).await.is_ok());
}

#[ntex::test]
async fn a_plaintext_listener_still_serves_a_loopback_client() {
    // The test client connects over loopback, which counts as secure even
    // without TLS — that is the reverse-proxy case, and it must keep working
    let state = app_state().await;
    assert!(!state.tls_active);
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    assert!(terminal_connection(&srv, &ticket).await.is_ok());
}

#[ntex::test]
async fn an_unparseable_control_message_is_reported_not_ignored() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static("{\"type\":\"nope\"}")),
        &codec,
    )
    .await
    .unwrap();

    assert_eq!(next_control(&io, &codec).await["code"], "bad_request");
}

/// The SSH logins this endpoint once offered are refused at the frame, never
/// opened as the agent's own user instead: with a target or without.
#[ntex::test]
async fn an_open_with_an_ssh_credential_is_refused() {
    let state = app_state().await;
    let sessions = state.sessions.clone();
    let tickets = state.tickets.clone();
    let srv = test_server(state).await;

    for open in [
        r#"{"type":"open","user":"ops","auth":{"kind":"password","password":"x"}}"#,
        r#"{"type":"open","user":"ops","auth":{"kind":"key","pem":"-----","passphrase":null}}"#,
        r#"{"type":"open","user":"ops","auth":{"kind":"interactive"}}"#,
        r#"{"type":"open","user":"ops","auth":{"kind":"password","password":"x"},"target":{"kind":"container","id":"abc"}}"#,
        r#"{"type":"answer","answers":["x"]}"#,
    ] {
        let ticket = tickets.issue(Purpose::Terminal).unwrap();
        let (io, codec) = open_terminal(&srv, &ticket).await;
        io.send(ws::Message::Text(ByteString::from(open)), &codec)
            .await
            .unwrap();
        assert_eq!(next_control(&io, &codec).await["code"], "bad_request", "{open}");
    }
    assert!(sessions.is_empty(), "nothing should have been opened");
}

#[ntex::test]
async fn attaching_to_an_unknown_session_says_it_is_gone() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from(
            r#"{"type":"attach","session":"dead.beef","since":0}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let reply = next_control(&io, &codec).await;
    assert_eq!(reply["type"], "error");
    assert_eq!(
        reply["code"], "session_gone",
        "unknown, wrong-owner and wrong-secret must be indistinguishable"
    );
}

#[ntex::test]
async fn a_ping_is_answered() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Ping(ntex::util::Bytes::from_static(b"ka")),
        &codec,
    )
    .await
    .unwrap();

    let frame = timeout(Duration::from_secs(5), io.recv(&codec))
        .await
        .unwrap()
        .unwrap()
        .unwrap();
    assert_eq!(
        frame,
        ws::Frame::Pong(ntex::util::Bytes::from_static(b"ka"))
    );
}

/// Opens a shell and returns the connection plus the session handle from
/// `ready`, once the shell has run a command (so its start-up output is
/// behind it).
async fn open_shell(srv: &TestServer, ticket: &str) -> (Io<Sealed>, ws::Codec, String) {
    let (io, codec) = open_terminal(srv, ticket).await;
    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let ready = next_control(&io, &codec).await;
    assert_eq!(ready["type"], "ready", "expected a shell, got {ready}");
    let handle = ready["session"].as_str().unwrap().to_string();
    answer_cursor_position_query(&io, &codec).await;
    (io, codec, handle)
}

/// Runs `echo` with [tag] split by quoting, so that only the command's output
/// (`<tag>-42`), not the echo of what was typed, matches; answers what was
/// read up to it.
async fn run_marker(io: &Io<Sealed>, codec: &ws::Codec, tag: &str) -> Vec<u8> {
    // `''` joins in sh, bash, zsh and fish; `^` escapes in cmd.
    let command = if cfg!(windows) {
        format!("echo {tag}-4^2\r")
    } else {
        format!("echo {tag}-4''2\r")
    };
    io.send(ws::Message::Binary(ntex::util::Bytes::from(command)), codec)
        .await
        .unwrap();
    let marker = format!("{tag}-42");
    let seen = read_until(io, codec, marker.as_bytes()).await;
    assert!(
        seen.windows(marker.len()).any(|w| w == marker.as_bytes()),
        "the shell should run what it is sent; saw {:?}",
        String::from_utf8_lossy(&seen)
    );
    seen
}

/// Collects binary frames until `needle` shows up, or gives up.
///
/// Answers a primary device-attributes query on the way: some shells (fish)
/// send one at start-up and wait for the reply before reading input, as a real
/// terminal would give it.
async fn read_until(io: &Io<Sealed>, codec: &ws::Codec, needle: &[u8]) -> Vec<u8> {
    const DA1: [&[u8]; 2] = [b"\x1b[c", b"\x1b[0c"];
    let mut seen = Vec::new();
    let mut answered = 0;
    while seen.windows(needle.len()).all(|w| w != needle) {
        let Ok(Ok(Some(frame))) = timeout(Duration::from_secs(5), io.recv(codec)).await else {
            break;
        };
        if let ws::Frame::Binary(data) = frame {
            seen.extend_from_slice(&data);
            let asked = DA1
                .iter()
                .map(|q| seen.windows(q.len()).filter(|w| w == q).count())
                .sum::<usize>();
            while answered < asked {
                answered += 1;
                io.send(
                    ws::Message::Binary(ntex::util::Bytes::from_static(b"\x1b[?62;22c")),
                    codec,
                )
                .await
                .unwrap();
            }
        }
    }
    seen
}

/// Reads frames until the first Binary one — the replay, which the server
/// sends as one frame after `ready` — answering a device-attributes query on
/// the way as `read_until` does.
async fn next_output(io: &Io<Sealed>, codec: &ws::Codec) -> Vec<u8> {
    const DA1: [&[u8]; 2] = [b"\x1b[c", b"\x1b[0c"];
    loop {
        let frame = timeout(Duration::from_secs(5), io.recv(codec))
            .await
            .expect("a frame should arrive")
            .unwrap()
            .expect("the connection should stay open");
        match frame {
            ws::Frame::Binary(data) => {
                let seen = data.to_vec();
                for q in DA1 {
                    if seen.windows(q.len()).any(|w| w == q) {
                        io.send(
                            ws::Message::Binary(ntex::util::Bytes::from_static(b"\x1b[?62;22c")),
                            codec,
                        )
                        .await
                        .unwrap();
                    }
                }
                return seen;
            }
            ws::Frame::Text(data) => {
                let value: serde_json::Value = serde_json::from_slice(&data).unwrap();
                if value["type"] == "hb" {
                    continue;
                }
                panic!("unexpected control frame: {value}");
            }
            _ => continue,
        }
    }
}

/// Answers the cursor-position query a shell may have sent behind what has
/// been read: fish blocks reading input at a wrapped prompt until the reply.
/// ConPTY asks only at start-up, already answered by `open_shell`; staying
/// quiet a while means no query is pending.
async fn answer_pending_cursor_query(io: &Io<Sealed>, codec: &ws::Codec) {
    const DA1: [&[u8]; 2] = [b"\x1b[c", b"\x1b[0c"];
    const QUERY: &[u8] = b"\x1b[6n";
    let mut seen = Vec::new();
    let mut answered = 0;
    for _ in 0..5 {
        let frame = match timeout(Duration::from_millis(150), io.recv(codec)).await {
            Ok(Ok(Some(f))) => f,
            _ => break,
        };
        if let ws::Frame::Binary(data) = frame {
            seen.extend_from_slice(&data);
            let asked = DA1
                .iter()
                .map(|q| seen.windows(q.len()).filter(|w| w == q).count())
                .sum::<usize>();
            while answered < asked {
                answered += 1;
                io.send(
                    ws::Message::Binary(ntex::util::Bytes::from_static(b"\x1b[?62;22c")),
                    codec,
                )
                .await
                .unwrap();
            }
            if seen.windows(QUERY.len()).any(|w| w == QUERY) {
                io.send(
                    ws::Message::Binary(ntex::util::Bytes::from_static(b"\x1b[1;1R")),
                    codec,
                )
                .await
                .unwrap();
                return;
            }
        }
    }
}

#[cfg(windows)]
async fn answer_cursor_position_query(io: &Io<Sealed>, codec: &ws::Codec) {
    let query = b"\x1b[6n";
    let seen = read_until(io, codec, query).await;
    assert!(
        seen.windows(query.len()).any(|window| window == query),
        "ConPTY should ask for the cursor position; saw {seen:?}"
    );
    io.send(
        ws::Message::Binary(ntex::util::Bytes::from_static(b"\x1b[1;1R")),
        codec,
    )
    .await
    .unwrap();
}

#[cfg(not(windows))]
async fn answer_cursor_position_query(_io: &Io<Sealed>, _codec: &ws::Codec) {}

#[ntex::test]
async fn an_open_starts_a_working_shell() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    let (io, codec, handle) = open_shell(&srv, &ticket).await;
    assert!(handle.contains('.'), "the handle must carry its secret");
    run_marker(&io, &codec, "works").await;
}

/// A paste bigger than ntex's default 64 KiB frame limit arrives as one
/// frame: the shell gets all of it, and the connection stays up.
#[cfg(unix)]
#[ntex::test]
async fn a_paste_bigger_than_64_kib_reaches_the_shell() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec, _) = open_shell(&srv, &ticket).await;
    run_marker(&io, &codec, "start").await;

    // Raw and silent, so the bytes reach `head` exactly; `wc` counts them. The
    // `count-` prefix is added by `sed`, so the echo of the command line
    // cannot match it.
    io.send(
        ws::Message::Binary(ntex::util::Bytes::from_static(
            b"stty raw -echo; echo go-4''2; head -c 204800 | wc -c | sed 's/ //g; s/^/count-/'; stty sane\r",
        )),
        &codec,
    )
    .await
    .unwrap();
    // Sent once `head` is about to read, not into the line editor.
    read_until(&io, &codec, b"go-42").await;
    io.send(
        ws::Message::Binary(ntex::util::Bytes::from(vec![b'a'; 200 << 10])),
        &codec,
    )
    .await
    .unwrap();
    let count = b"count-204800";
    let seen = read_until(&io, &codec, count).await;
    assert!(
        seen.windows(count.len()).any(|w| w == count),
        "the whole paste should reach the shell; saw {:?}",
        String::from_utf8_lossy(&seen)
    );
}

#[ntex::test]
async fn concurrent_open_frames_create_only_one_session() {
    let state = app_state().await;
    let sessions = state.sessions.clone();
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;
    let open = r#"{"type":"open","auth":{"kind":"local"}}"#;

    io.send(ws::Message::Text(ByteString::from_static(open)), &codec)
        .await
        .unwrap();
    io.send(ws::Message::Text(ByteString::from_static(open)), &codec)
        .await
        .unwrap();

    let replies = [
        next_control(&io, &codec).await,
        next_control(&io, &codec).await,
    ];
    assert_eq!(
        replies
            .iter()
            .filter(|reply| reply["type"] == "ready")
            .count(),
        1
    );
    assert_eq!(
        replies
            .iter()
            .filter(|reply| reply["code"] == "bad_request")
            .count(),
        1
    );
    assert_eq!(sessions.len(), 1);
}

#[ntex::test]
async fn a_reconnect_replays_only_what_was_missed() {
    let state = app_state().await;
    let first = state.tickets.issue(Purpose::Terminal).unwrap();
    let second = state.tickets.issue(Purpose::Terminal).unwrap();
    let sessions = state.sessions.clone();
    let srv = test_server(state).await;

    let (io, codec, handle) = open_shell(&srv, &first).await;
    let mut seen = run_marker(&io, &codec, "before").await;
    let session = sessions.get(&handle).unwrap();

    // The filler scrolls `before-42` out of the viewport: a pty that renders
    // the screen rather than streaming it — ConPTY — can re-emit whatever is
    // on it, and what the replay must not contain is kept off the screen.
    // The last line's output never appears in its typed echo, which the
    // quoting splits, so reading to it waits for every command to have run.
    let echo = |tag: &str| if cfg!(windows) {
        format!("echo {tag}-4^2\r")
    } else {
        format!("echo {tag}-4''2\r")
    };
    let mut paste = String::new();
    for i in 0..30 {
        paste.push_str(&format!("echo filler-{i}\r"));
    }
    paste.push_str(&echo("filler"));
    io.send(
        ws::Message::Binary(ntex::util::Bytes::from(paste)),
        &codec,
    )
    .await
    .unwrap();
    let more = read_until(&io, &codec, b"filler-42").await;
    assert!(
        more.windows(9).any(|w| w == b"filler-42"),
        "the filler should run; saw {:?}",
        String::from_utf8_lossy(&more)
    );
    seen.extend_from_slice(&more);
    let rendered = seen.len() as u64;

    // Output the first connection will not see. An echo, as above: only its
    // output matches the marker below, not the typed line.
    const MISSED: &[u8] = b"missed-42";
    io.send(
        ws::Message::Binary(ntex::util::Bytes::from(echo("missed").into_bytes())),
        &codec,
    )
    .await
    .unwrap();
    let produced = |session: &server_box_monitor::api::ws::session::Session| {
        let sb = session.scrollback.lock().unwrap();
        matches!(&sb.replay_from(rendered), Replay::Gap(g)
            if g.windows(MISSED.len()).any(|w| w == MISSED))
    };
    // A shell may sit waiting for the cursor position it asked for behind
    // what has been read — fish does, at a wrapped prompt — and until the
    // reply the command above sits unprocessed in the pty's input buffer.
    // Answering again each round covers a query that arrived late.
    for _ in 0..10 {
        if produced(&session) {
            break;
        }
        answer_pending_cursor_query(&io, &codec).await;
        ntex::time::sleep(Duration::from_millis(100)).await;
    }
    assert!(
        produced(&session),
        "the missed output must reach scrollback before the connection is dropped"
    );

    // Drop the connection without a close frame, like a network drop
    drop(io);
    ntex::time::sleep(Duration::from_millis(200)).await;

    let (io2, codec2) = open_terminal(&srv, &second).await;
    let attach = serde_json::json!({
        "type": "attach",
        "session": handle,
        "since": rendered,
    });
    io2.send(
        ws::Message::Text(ByteString::from(attach.to_string())),
        &codec2,
    )
    .await
    .unwrap();

    let ready = next_control(&io2, &codec2).await;
    assert_eq!(ready["type"], "ready", "expected the session back, got {ready}");
    // A recoverable gap resumes at the client's own position: the
    // protocol's word that nothing before it is sent again.
    assert_eq!(ready["since"].as_u64(), Some(rendered));

    // The replay is one frame. What the shell paints after it is live
    // output — a repaint can re-emit the screen — and is not read here.
    let replayed = next_output(&io2, &codec2).await;
    assert!(
        replayed.windows(MISSED.len()).any(|w| w == MISSED),
        "output produced while disconnected must be replayed"
    );
    assert!(
        !replayed.starts_with(b"\x1bc"),
        "a recoverable gap must not clear the screen"
    );
    // What a replay must not contain — anything before `rendered` — is
    // `Scrollback::replay_from`'s unit tests; here the resume point above is
    // the protocol's word for it, and a pty can itself re-emit what it has
    // already shown (fish does, rarely, on a cursor-report confusion), which
    // would put those bytes in the scrollback as ordinary new output.
}

#[ntex::test]
async fn a_superseded_connection_is_told_rather_than_left_silent() {
    let state = app_state().await;
    let first = state.tickets.issue(Purpose::Terminal).unwrap();
    let second = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    let (io, codec, handle) = open_shell(&srv, &first).await;
    run_marker(&io, &codec, "ready").await;

    // Duplicating a tab copies sessionStorage, so two tabs can genuinely hold
    // the same handle. The one that loses must find out: a connection that
    // stays open, keeps its heartbeat and silently receives nothing would
    // look healthy and, once its own heartbeat lapsed, take the session back.
    let (io2, codec2) = open_terminal(&srv, &second).await;
    io2.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({"type":"attach","session":handle,"since":0}).to_string(),
        )),
        &codec2,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io2, &codec2).await["type"], "ready");

    let reply = next_control(&io, &codec).await;
    assert_eq!(
        reply["code"], "superseded",
        "the losing connection must be told, not just starved"
    );
}

#[ntex::test]
async fn reattaching_before_the_old_socket_is_noticed_still_works() {
    let state = app_state().await;
    let tickets = state.tickets.clone();
    let first = tickets.issue(Purpose::Terminal).unwrap();
    let second = tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    let (io, codec, handle) = open_shell(&srv, &first).await;
    run_marker(&io, &codec, "ready").await;

    // Reattach immediately, without giving the agent time to process the old
    // socket's death. This is the ordinary case, not a corner one: a phone
    // that changed networks reconnects long before the old TCP connection is
    // known to be gone, and the stale disconnect handler must not then tear
    // down the connection that replaced it.
    drop(io);
    let (io2, codec2) = open_terminal(&srv, &second).await;
    io2.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({"type":"attach","session":handle,"since":0}).to_string(),
        )),
        &codec2,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io2, &codec2).await["type"], "ready");

    io2.send(
        ws::Message::Binary(ntex::util::Bytes::from_static(b"afterreattach")),
        &codec2,
    )
    .await
    .unwrap();
    let echoed = read_until(&io2, &codec2, b"afterreattach").await;
    assert!(
        echoed.windows(13).any(|w| w == b"afterreattach"),
        "the reattached connection must keep receiving output"
    );
}

#[ntex::test]
async fn closing_explicitly_ends_the_session_for_good() {
    let state = app_state().await;
    let first = state.tickets.issue(Purpose::Terminal).unwrap();
    let second = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;

    let (io, codec, handle) = open_shell(&srv, &first).await;
    io.send(
        ws::Message::Text(ByteString::from_static(r#"{"type":"close"}"#)),
        &codec,
    )
    .await
    .unwrap();
    ntex::time::sleep(Duration::from_millis(200)).await;

    // Unlike a dropped connection, this must not leave a session to rejoin
    let (io2, codec2) = open_terminal(&srv, &second).await;
    let attach = serde_json::json!({"type": "attach", "session": handle, "since": 0});
    io2.send(
        ws::Message::Text(ByteString::from(attach.to_string())),
        &codec2,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io2, &codec2).await["code"], "session_gone");
}

#[ntex::test]
async fn the_session_cap_refuses_the_extra_terminal() {
    let state = state_with(|remote| remote.terminal.max_sessions = Some(1)).await;
    let first = state.tickets.issue(Purpose::Terminal).unwrap();
    let second = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    let (_io, _codec, _handle) = open_shell(&srv, &first).await;

    let (io2, codec2) = open_terminal(&srv, &second).await;
    io2.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"}}"#,
        )),
        &codec2,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io2, &codec2).await["code"], "at_capacity");
}

/// The account is read again at the frame, not trusted from the upgrade.
#[ntex::test]
async fn a_container_target_is_refused_after_the_password_changed() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    // Changed after the upgrade: before it the upgrade itself is refused.
    let (io, codec) = open_terminal(&srv, &ticket).await;
    change_password(&state).await;
    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"container","id":"abc"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    assert_eq!(next_control(&io, &codec).await["code"], "forbidden");
}

/// An id the runtime would read as an option is refused before the runtime is
/// even probed, let alone a shell spawned.
#[ntex::test]
async fn an_invalid_container_id_is_refused_before_anything_spawns() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"container","id":"-x"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "bad_request", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// A trailing newline in an id is refused too: `trim` would have hidden it,
/// and it is the untrimmed value that reaches the command.
#[ntex::test]
async fn a_container_id_with_a_control_character_is_refused() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"container","id":"abc\n"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "bad_request", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// An iperf host with a shell metacharacter is refused before the runtime is
/// reached, with the issue the panel phrases.
#[ntex::test]
async fn an_invalid_iperf_host_is_refused_before_anything_spawns() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"iperf","host":"host;echo","port":5201}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "invalid_input", "{frame}");
    assert_eq!(frame["issue"], "invalid_host", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// A port out of `1..=65535` is refused too.
#[ntex::test]
async fn an_iperf_port_out_of_range_is_refused_before_anything_spawns() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"iperf","host":"example.com","port":0}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "invalid_input", "{frame}");
    assert_eq!(frame["issue"], "invalid_port", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// A tmux session id that is not `$` and digits is refused before tmux is even
/// looked for, with the issue the panel phrases.
#[ntex::test]
async fn an_invalid_tmux_session_id_is_refused_before_anything_spawns() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"tmux","session":"$3;rm"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "invalid_input", "{frame}");
    assert_eq!(frame["issue"], "invalid_session_id", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// A new session's name is checked too, and the refusal names which rule it
/// broke: `:` is tmux's own session/window separator.
#[ntex::test]
async fn an_invalid_tmux_new_name_is_refused_before_anything_spawns() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"},"target":{"kind":"tmux_new","name":"a:b"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();

    let frame = next_control(&io, &codec).await;
    assert_eq!(frame["code"], "invalid_input", "{frame}");
    assert_eq!(frame["issue"], "name_separator", "{frame}");
    assert!(state.sessions.is_empty(), "nothing should have been registered");
}

/// Changes the password, as `/me/password` does.
async fn change_password(state: &Arc<AppState>) {
    let hash = bcrypt::hash("a-new-password", 4).unwrap();
    server_box_monitor::db::accounts::set_password_hash(&state.db, &hash).await.unwrap();
    end_account(state, "password_changed");
}

#[ntex::test]
async fn a_password_change_closes_an_existing_local_shell() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io, &codec).await["type"], "ready");

    change_password(&state).await;
    assert_eq!(next_control(&io, &codec).await["code"], "password_changed");
    assert!(state.sessions.is_empty());
}

/// `GET /live` lists an open shell; ending it from there tells the client
/// `ended` and leaves nothing behind.
#[ntex::test]
async fn a_listed_session_can_be_ended() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state.clone()).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;
    io.send(
        ws::Message::Text(ByteString::from_static(
            r#"{"type":"open","auth":{"kind":"local"}}"#,
        )),
        &codec,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io, &codec).await["type"], "ready");

    let listed = state.sessions.list();
    assert_eq!(listed.len(), 1);
    assert_eq!(listed[0].what, "shell");
    assert_eq!(listed[0].remote_ip.as_deref(), Some("127.0.0.1"));
    assert!(listed[0].attached);

    assert!(state.sessions.close(&listed[0].id, "ended"));
    assert_eq!(next_control(&io, &codec).await["code"], "ended");
    assert!(state.sessions.is_empty());
    assert!(!state.sessions.close(&listed[0].id, "ended"));
}

#[ntex::test]
async fn an_outage_longer_than_the_buffer_reports_and_replays() {
    // A scrollback small enough that a single command's output overruns it,
    // which is the only way to reach the truncated path end to end
    let state = state_with(|remote| remote.terminal.scrollback_bytes = Some(256)).await;
    let tickets = state.tickets.clone();
    let first = tickets.issue(Purpose::Terminal).unwrap();
    let second = tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;

    let (io, codec, handle) = open_shell(&srv, &first).await;
    run_marker(&io, &codec, "ready").await;

    // Detach at position 0, then push far more than 256 bytes through, so the
    // client's resume point falls out of the buffer entirely
    drop(io);
    ntex::time::sleep(Duration::from_millis(200)).await;

    let (io2, codec2) = open_terminal(&srv, &second).await;
    io2.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({"type":"attach","session":handle,"since":0}).to_string(),
        )),
        &codec2,
    )
    .await
    .unwrap();
    assert_eq!(next_control(&io2, &codec2).await["type"], "ready");

    // Fill past the buffer from the reattached connection, then reattach once
    // more from a stale position
    let filler = vec![b'x'; 2048];
    io2.send(
        ws::Message::Binary(ntex::util::Bytes::from(filler)),
        &codec2,
    )
    .await
    .unwrap();
    read_until(&io2, &codec2, b"xxxxxxxx").await;
    drop(io2);
    ntex::time::sleep(Duration::from_millis(200)).await;

    let third = tickets.issue(Purpose::Terminal).unwrap();
    let (io3, codec3) = open_terminal(&srv, &third).await;
    io3.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({"type":"attach","session":handle,"since":0}).to_string(),
        )),
        &codec3,
    )
    .await
    .unwrap();

    let mut saw_truncated = false;
    let mut saw_replay = false;
    for _ in 0..6 {
        match timeout(Duration::from_secs(5), io3.recv(&codec3)).await {
            Ok(Ok(Some(ws::Frame::Text(data)))) => {
                let v: serde_json::Value = serde_json::from_slice(&data).unwrap();
                if v["code"] == "gap_truncated" {
                    saw_truncated = true;
                }
            }
            Ok(Ok(Some(ws::Frame::Binary(data)))) => {
                assert!(
                    saw_truncated,
                    "the client must reset before rendering the truncated replay"
                );
                assert!(
                    !data.starts_with(b"\x1bc"),
                    "the frontend owns the reset so replay bytes stay unchanged"
                );
                saw_replay = true;
            }
            _ => break,
        }
        if saw_truncated && saw_replay {
            break;
        }
    }
    assert!(
        saw_truncated,
        "the client must be told that output was lost"
    );
    assert!(
        saw_replay,
        "the surviving scrollback must still be replayed"
    );
}

#[ntex::test]
async fn a_session_nobody_comes_back_for_is_reaped() {
    // One second of grace, so the reaper's own interval (a quarter of it,
    // floored at ten seconds elsewhere) isn't what the test waits on
    let state = state_with(|remote| remote.terminal.detached_timeout_secs = 1).await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let sessions = state.sessions.clone();
    let srv = test_server(state).await;

    let (io, codec, _handle) = open_shell(&srv, &ticket).await;
    run_marker(&io, &codec, "ready").await;
    assert_eq!(sessions.len(), 1);

    drop(io);
    ntex::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(
        sessions.reap(),
        1,
        "a session detached past its grace period must be collected"
    );
    assert_eq!(sessions.len(), 0);
}

#[ntex::test]
async fn ready_frame_reports_local_user_when_known() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({
                "type": "open",
                "user": "",
                "auth": {"kind": "local"}
            })
            .to_string(),
        )),
        &codec,
    )
    .await
    .unwrap();

    let ready = next_control(&io, &codec).await;
    assert_eq!(ready["type"], "ready");
    let expected = server_box_monitor::pty::current_account_name()
        .or_else(|| std::env::var("USER").ok().filter(|u| !u.is_empty()))
        .or_else(|| std::env::var("USERNAME").ok().filter(|u| !u.is_empty()))
        .filter(|u| u != "unknown");
    assert_eq!(ready.get("user").and_then(|v| v.as_str()), expected.as_deref());

    io.send(
        ws::Message::Text(ByteString::from(r#"{"type":"close"}"#)),
        &codec,
    )
    .await
    .unwrap();
}

#[ntex::test]
async fn tmux_window_selection_requires_control_mode() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Terminal).unwrap();
    let srv = test_server(state).await;
    let (io, codec) = open_terminal(&srv, &ticket).await;

    io.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({
                "type": "open",
                "user": "",
                "auth": {"kind": "local"},
                "target": {
                    "kind": "tmux",
                    "session": "$0",
                    "window": 1
                }
            })
            .to_string(),
        )),
        &codec,
    )
    .await
    .unwrap();

    let err = next_control(&io, &codec).await;
    assert_eq!(err["type"], "error");
    assert_eq!(err["code"], "bad_request");
}

#[ntex::test]
async fn tmux_control_targets_validate_inputs_end_to_end() {
    let state = app_state().await;
    let tickets = state.tickets.clone();
    let srv = test_server(state).await;

    // `control: true` with `window` passes the control-mode gate and reaches
    // session id validation (`invalid_input` / `invalid_session_id`).
    let t1 = tickets.issue(Purpose::Terminal).unwrap();
    let (io1, codec1) = open_terminal(&srv, &t1).await;
    io1.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({
                "type": "open",
                "user": "",
                "auth": {"kind": "local"},
                "target": {
                    "kind": "tmux",
                    "session": "not-an-id",
                    "window": 0,
                    "control": true
                }
            })
            .to_string(),
        )),
        &codec1,
    )
    .await
    .unwrap();
    let err1 = next_control(&io1, &codec1).await;
    assert_eq!(err1["type"], "error");
    assert_eq!(err1["code"], "invalid_input");
    assert_eq!(err1["issue"], "invalid_session_id");

    // `tmux_new` with `control: true` validates the session name.
    let t2 = tickets.issue(Purpose::Terminal).unwrap();
    let (io2, codec2) = open_terminal(&srv, &t2).await;
    io2.send(
        ws::Message::Text(ByteString::from(
            serde_json::json!({
                "type": "open",
                "user": "",
                "auth": {"kind": "local"},
                "target": {
                    "kind": "tmux_new",
                    "name": "bad:name",
                    "control": true
                }
            })
            .to_string(),
        )),
        &codec2,
    )
    .await
    .unwrap();
    let err2 = next_control(&io2, &codec2).await;
    assert_eq!(err2["type"], "error");
    assert_eq!(err2["code"], "invalid_input");
    assert_eq!(err2["issue"], "name_separator");
}
