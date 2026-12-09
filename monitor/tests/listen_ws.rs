//! End-to-end coverage for `GET /api/v1/listen/ws`, and the stream `accept`
//! that takes what it hands over.
//!
//! The connection being forwarded is a `TcpStream` this test opens against the
//! port the agent listened on, so the whole remote-forward path runs here:
//! bind, announce, claim, relay.

mod common;

use std::sync::{Arc, Once};
use std::time::Duration;

use ntex::io::{Io, Sealed};
use ntex::service::map_state_factory;
use ntex::time::{Seconds, timeout};
use ntex::util::{ByteString, Bytes};
use ntex::web::test::{self as web_test, TestServer};
use ntex::web::{self, App};
use ntex::ws::{self, WsClient, WsClientConfig, WsConnection};
use rustls::crypto::ring;
use server_box_monitor::api::server::{Agent, AppState};
use server_box_monitor::api::ws::listen::listen_ws;
use server_box_monitor::api::ws::stream::stream_ws;
use server_box_monitor::api::ws::ticket::Purpose;
use server_box_monitor::core::config::Config;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;

fn ensure_crypto_provider() {
    static ONCE: Once = Once::new();
    ONCE.call_once(|| {
        let _ = ring::default_provider().install_default();
    });
}

async fn app_state() -> Arc<AppState> {
    ensure_crypto_provider();
    let config = Config {
        jwt_secret: Some("test-secret-that-is-long-enough-32ch".to_string()),
        ..Default::default()
    };

    let db = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
    sqlx::migrate!("./migrations").run(&db).await.unwrap();

    common::add_owner(&db).await;
    AppState::new(Arc::new(config), db)
}

async fn test_server(state: Arc<AppState>) -> TestServer {
    web_test::server(async move |_| {
        let state = state.clone();
        map_state_factory(Agent(state), App::<Agent>::new().service(
            web::scope("/api/v1")
                .route("/stream/ws", web::get().to(stream_ws))
                .route("/listen/ws", web::get().to(listen_ws)),
        ))
    })
}

async fn connect(srv: &TestServer, path: &str, ticket: &str) -> (Io<Sealed>, ws::Codec) {
    let conn = WsClient::new(
        srv.url(path),
        WsClientConfig::new()
            .set_address(srv.addr())
            .set_handshake_timeout(Seconds(60))
            .set_protocols([format!("sbm-ticket.{ticket}")])
            .unwrap(),
    )
    .connect()
    .await
    .map(WsConnection::seal)
    .expect("upgrade should succeed");
    let (io, codec, _) = conn.into_inner();
    (io, codec)
}

async fn send_text(io: &Io<Sealed>, codec: &ws::Codec, json: String) {
    io.send(ws::Message::Text(ByteString::from(json)), codec)
        .await
        .unwrap();
}

/// Reads frames until a Text one arrives, and returns it parsed.
async fn next_control(io: &Io<Sealed>, codec: &ws::Codec) -> serde_json::Value {
    loop {
        let frame = timeout(Duration::from_secs(5), io.recv(codec))
            .await
            .expect("a control frame should arrive")
            .unwrap()
            .expect("the connection should stay open");
        if let ws::Frame::Text(data) = frame {
            return serde_json::from_slice(&data).unwrap();
        }
    }
}

/// Listens on an OS-chosen loopback port and answers it, with the control
/// socket that holds it.
async fn listen(srv: &TestServer, state: &AppState) -> (Io<Sealed>, ws::Codec, u16) {
    let ticket = state.tickets.issue(Purpose::Listen).unwrap();
    let (io, codec) = connect(srv, "/api/v1/listen/ws", &ticket).await;
    send_text(&io, &codec, r#"{"type":"listen","host":"127.0.0.1","port":0}"#.into()).await;
    let ready = next_control(&io, &codec).await;
    assert_eq!(ready["type"], "ready", "{ready}");
    let port = ready["port"].as_u64().unwrap() as u16;
    assert_ne!(port, 0);
    (io, codec, port)
}

/// Opens a stream as [subject] and sends `accept` for [id].
async fn accept(
    srv: &TestServer,
    state: &AppState,
    id: &str,
) -> (Io<Sealed>, ws::Codec, serde_json::Value) {
    let ticket = state.tickets.issue(Purpose::Stream).unwrap();
    let (io, codec) = connect(srv, "/api/v1/stream/ws", &ticket).await;
    send_text(&io, &codec, format!(r#"{{"type":"accept","id":"{id}"}}"#)).await;
    let reply = next_control(&io, &codec).await;
    (io, codec, reply)
}

#[ntex::test]
async fn a_connection_to_the_port_is_relayed_to_the_app() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (control, control_codec, port) = listen(&srv, &state).await;

    let mut client = TcpStream::connect(("127.0.0.1", port)).await.unwrap();
    let incoming = next_control(&control, &control_codec).await;
    assert_eq!(incoming["type"], "incoming");
    let id = incoming["id"].as_str().unwrap().to_string();
    assert_eq!(id.len(), 32);
    assert!(incoming["peer"].as_str().unwrap().starts_with("127.0.0.1:"));

    let (io, codec, reply) = accept(&srv, &state, &id).await;
    assert_eq!(reply["type"], "ready", "{reply}");

    // Towards the app.
    client.write_all(b"hello").await.unwrap();
    let frame = timeout(Duration::from_secs(5), io.recv(&codec))
        .await
        .expect("the bytes should arrive")
        .unwrap()
        .unwrap();
    match frame {
        ws::Frame::Binary(data) => assert_eq!(&data[..], b"hello"),
        other => panic!("expected the bytes, got {other:?}"),
    }

    // And back to whoever connected.
    io.send(ws::Message::Binary(Bytes::from_static(b"world")), &codec)
        .await
        .unwrap();
    let mut back = [0u8; 5];
    tokio::time::timeout(Duration::from_secs(5), client.read_exact(&mut back))
        .await
        .expect("the reply should arrive")
        .unwrap();
    assert_eq!(&back, b"world");
}

#[ntex::test]
async fn an_unknown_id_is_not_found() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (_, _, reply) = accept(&srv, &state, "00".repeat(16).as_str()).await;
    assert_eq!(reply["code"], "not_found");
}

#[ntex::test]
async fn closing_the_control_socket_drops_what_waits() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (control, control_codec, port) = listen(&srv, &state).await;
    let _client = TcpStream::connect(("127.0.0.1", port)).await.unwrap();
    let id = next_control(&control, &control_codec).await["id"]
        .as_str()
        .unwrap()
        .to_string();

    control.close();
    drop(control);
    // The agent sees the close on its own schedule.
    let mut reply = serde_json::Value::Null;
    for _ in 0..50 {
        reply = accept(&srv, &state, &id).await.2;
        if reply["code"] == "not_found" {
            break;
        }
        tokio::time::sleep(Duration::from_millis(20)).await;
    }
    assert_eq!(reply["code"], "not_found");
    // And the port is free again.
    assert!(TcpStream::connect(("127.0.0.1", port)).await.is_err());
}

#[ntex::test]
async fn a_public_address_is_bound_as_the_system_account_may() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let ticket = state.tickets.issue(Purpose::Listen).unwrap();
    let (io, codec) = connect(&srv, "/api/v1/listen/ws", &ticket).await;
    send_text(&io, &codec, r#"{"type":"listen","host":"0.0.0.0","port":0}"#.into()).await;
    assert_eq!(next_control(&io, &codec).await["type"], "ready");
}

#[ntex::test]
async fn a_second_listen_on_one_socket_is_refused() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (io, codec, _) = listen(&srv, &state).await;
    send_text(&io, &codec, r#"{"type":"listen","host":"127.0.0.1","port":0}"#.into()).await;
    assert_eq!(next_control(&io, &codec).await["code"], "bad_request");
}

#[ntex::test]
async fn a_stream_ticket_is_not_a_listen_ticket() {
    let state = app_state().await;
    let ticket = state.tickets.issue(Purpose::Stream).unwrap();
    let srv = test_server(state).await;
    let result = WsClient::new(
        srv.url("/api/v1/listen/ws"),
        WsClientConfig::new()
            .set_address(srv.addr())
            .set_protocols([format!("sbm-ticket.{ticket}")])
            .unwrap(),
    )
    .connect()
    .await;
    assert!(result.is_err());
}

#[ntex::test]
async fn a_password_change_closes_the_listener() {
    // What ends it is that the password moved on since it was opened — the
    // reason to change a password is that someone else may have it.
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (io, codec, _) = listen(&srv, &state).await;

    let hash = bcrypt::hash("a-new-password", 4).unwrap();
    server_box_monitor::db::accounts::set_password_hash(&state.db, &hash)
        .await
        .unwrap();
    server_box_monitor::api::authz::end_account(&state, "password_changed");

    assert_eq!(next_control(&io, &codec).await["code"], "password_changed");
}

#[ntex::test]
async fn an_accepted_connection_half_closes_each_way() {
    let state = app_state().await;
    let srv = test_server(state.clone()).await;
    let (control, control_codec, port) = listen(&srv, &state).await;

    let mut client = TcpStream::connect(("127.0.0.1", port)).await.unwrap();
    let incoming = next_control(&control, &control_codec).await;
    let id = incoming["id"].as_str().unwrap().to_string();

    let ticket = state.tickets.issue(Purpose::Stream).unwrap();
    let (io, codec) = connect(&srv, "/api/v1/stream/ws", &ticket).await;
    send_text(&io, &codec, format!(r#"{{"type":"accept","id":"{id}","halfClose":true}}"#)).await;
    assert_eq!(next_control(&io, &codec).await["type"], "ready");

    // The peer says its piece and shuts down its write half.
    client.write_all(b"hello").await.unwrap();
    client.shutdown().await.unwrap();
    let mut got = Vec::new();
    let eof = loop {
        let frame = timeout(Duration::from_secs(5), io.recv(&codec))
            .await
            .expect("a frame should arrive")
            .unwrap()
            .unwrap();
        match frame {
            ws::Frame::Binary(data) => got.extend_from_slice(&data),
            ws::Frame::Text(data) => break serde_json::from_slice::<serde_json::Value>(&data).unwrap(),
            other => panic!("unexpected frame {other:?}"),
        }
    };
    assert_eq!(got, b"hello");
    assert_eq!(eof["type"], "eof");

    // The app answers after it, then ends its own half.
    io.send(ws::Message::Binary(Bytes::from_static(b"world")), &codec)
        .await
        .unwrap();
    send_text(&io, &codec, r#"{"type":"eof"}"#.into()).await;
    let mut back = Vec::new();
    tokio::time::timeout(Duration::from_secs(5), client.read_to_end(&mut back))
        .await
        .expect("the answer and its EOF should arrive")
        .unwrap();
    assert_eq!(back, b"world");
    assert_eq!(next_control(&io, &codec).await["type"], "exit");
}
