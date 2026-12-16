//! `GET /api/v1/stream/ws` — a TCP connection to an address the caller names.
//!
//! This is what a monitor-only server has instead of an SSH channel: RDP, VNC
//! and port forwarding are one TCP connection each, and without this the app
//! has no way to reach either on a machine whose only door is an agent.
//!
//! # Authority
//!
//! The transport rule, for `open` and `accept` alike; the address is any the
//! system account can reach. Checked when the ticket is minted, when the
//! socket opens, when the frame arrives, and again on a password change while
//! bytes are flowing (`AppState.password_changed`).
//!
//! # Wire format
//!
//! - **Text** — the request first: `{"type":"open","host":..,"port":..}`, or
//!   `{"type":"accept","id":..}` to take a connection a remote forward's
//!   listener is holding (see `api::ws::listen`). Then control JSON, see
//!   [`ClientMsg`] and [`ServerMsg`].
//! - **Binary** — the bytes of that connection, both directions.
//!
//! One socket is one connection, and it ends when either side ends it — or,
//! opened with `"halfClose": true` (feature `stream_half_close`), when both
//! have: `{"type":"eof"}` from the client shuts down the write half towards
//! the target while its answer keeps coming back, and the target's own EOF is
//! said as `{"type":"eof"}` while the client may still write. `exit` and Close
//! follow once both directions are done. Unlike
//! the terminal there is no session store and no replay: RDP and VNC have
//! their own reconnect above this, and a resumed byte stream is not something
//! a protocol like VNC can make sense of anyway — a gap is a corrupted stream,
//! not a shorter one.
//!
//! The endpoint dials and relays; it understands neither protocol. That is what
//! makes it one endpoint for both, and for anything else that needs a socket.

use crate::api::WebError;
use std::cell::RefCell;
use std::rc::Rc;
use std::sync::Arc;

use ntex::rt::spawn;
use ntex::service::{BindCtx, Ctx, Service};
use ntex::util::Bytes;
use ntex::web::ws::{CloseCode, Frame, Message};

use super::upgrade::{QueueGate, WsSink};
use super::WsCallerCtx;
use ntex::web::{HttpRequest, HttpResponse};
use ntex::ws::Item;
use serde::{Deserialize, Serialize};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tokio::sync::{broadcast, mpsc, oneshot};

use super::audit::{Action, Event, Kind, Outcome};
use super::live::{Ending, LiveKind};
use super::ticket::Purpose;
use crate::api::server::AppState;

/// How many of the client's frames may wait for a target slower than the
/// client — a disk behind an upload — before the socket stops being read
/// (see [`Relay::ready`]), which is what holds the client back.
const TARGET_QUEUE: usize = 256;

/// A remote desktop session's screen is megabytes and one of them may be
/// dragged around while the other is used, so the read buffer is a frame's
/// worth rather than a line's.
const READ_BUFFER: usize = 32 * 1024;

#[derive(Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
enum ClientMsg {
    /// Dial this address and start relaying.
    Open {
        host: String,
        port: u16,
        /// Each direction ends on its own (`eof`) rather than the first end
        /// closing both.
        #[serde(default, rename = "halfClose")]
        half_close: bool,
    },
    /// Relay a connection a remote forward accepted, by the id its listener
    /// announced. The other way round from `open`: the connection came in
    /// rather than going out, and everything after it is the same.
    Accept {
        id: String,
        #[serde(default, rename = "halfClose")]
        half_close: bool,
    },
    /// The client has nothing more to send: the write half towards the target
    /// is shut down once what is queued is written. Half-close relays only.
    Eof,
    /// Ask the agent to say whether it is still there.
    ///
    /// The app has its own watchdog; this is for a caller that would rather
    /// ask than time out.
    Ping,
}

#[derive(Serialize)]
#[serde(tag = "type", rename_all = "lowercase")]
enum ServerMsg<'a> {
    /// The connection is up and bytes may flow.
    Ready,
    /// The target has nothing more to send; the client may still write.
    /// Half-close relays only.
    Eof,
    Error {
        code: &'a str,
        message: &'a str,
    },
    Exit,
}

impl ServerMsg<'_> {
    fn frame(&self) -> Message {
        super::json_frame(self)
    }
}

pub async fn stream_ws(
    req: HttpRequest,
    app_state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    let admitted = match super::admit_ws(&req, &app_state, Purpose::Stream, Kind::Stream, None).await {
        Ok(a) => a,
        Err(resp) => return Ok(resp),
    };
    let tickets = app_state.tickets.clone();
    let protocol = admitted.protocol.clone();
    let reservation = admitted.reservation;
    let ctx = Rc::new(WsCallerCtx {
        state: app_state,
        remote_ip: admitted.remote_ip,
        secure: admitted.secure,
        since: admitted.since,
    });

    super::upgrade_with_ticket(&req, &tickets, &protocol, reservation, move |sink: WsSink| {
        handler(ctx, sink)
    })
    .await
}

/// What the connection is doing. One `open` per socket, like the terminal's
/// `open` — a relay that could be re-pointed mid-stream would be a way to
/// reuse a ticket for a second address.
enum Phase {
    Idle,
    Opening,
    Running { input: mpsc::Sender<Input>, half_close: bool },
    /// The client said `eof`: nothing more is taken from it.
    WriteClosed,
    Done,
}

/// What the client sends towards the target, in order: an `eof` is written
/// after the bytes queued before it.
enum Input {
    Data(Vec<u8>),
    Eof,
}

fn handler(ctx: Rc<WsCallerCtx>, sink: WsSink) -> Relay {
    let phase = Rc::new(RefCell::new(Phase::Idle));

    // The socket going away is what closes the connection: there is no session
    // to keep, so the reader loop is stopped by dropping the sender it holds.
    {
        let phase = phase.clone();
        let disconnect = sink.on_disconnect();
        spawn(async move {
            disconnect.await;
            *phase.borrow_mut() = Phase::Done;
        });
    }

    Relay { ctx, sink, phase, gate: QueueGate::default() }
}

/// One socket's frames: control, and bytes for the target.
struct Relay {
    ctx: Rc<WsCallerCtx>,
    sink: WsSink,
    phase: Rc<RefCell<Phase>>,
    gate: QueueGate,
}

impl Service<WsSink, Frame> for Relay {
    type Res = Option<Message>;
    type Error = WebError;

    fn bind(&self, ctx: BindCtx<'_>) {
        self.gate.bind(ctx);
    }

    /// Not ready while the queue towards the target is full.
    async fn ready(&self, _: Ctx<'_, Self, WsSink>) -> Result<(), Self::Error> {
        self.gate.ready(running(&self.phase)).await;
        Ok(())
    }

    async fn call(
        &self,
        frame: Frame,
        _: Ctx<'_, Self, WsSink>,
    ) -> Result<Self::Res, Self::Error> {
        let phase = &self.phase;
        match frame {
            Frame::Text(data) => {
                Ok(on_control(&self.ctx, &self.sink, &self.gate, phase, &data).await)
            }
            Frame::Binary(data) => Ok(on_input(&self.gate, phase, data.to_vec()).await),
            Frame::Continuation(
                Item::FirstBinary(data) | Item::Continue(data) | Item::Last(data),
            ) => Ok(on_input(&self.gate, phase, data.to_vec()).await),
            Frame::Ping(payload) => Ok(Some(Message::Pong(payload))),
            Frame::Pong(_) => Ok(None),
            Frame::Close(_) => {
                *phase.borrow_mut() = Phase::Done;
                Ok(Some(Message::Close(Some(CloseCode::Normal.into()))))
            }
            Frame::Continuation(Item::FirstText(_)) => {
                Ok(Some(Message::Close(Some(CloseCode::Unsupported.into()))))
            }
        }
    }
}

/// The queue towards the target, while one is open.
fn running(phase: &RefCell<Phase>) -> Option<mpsc::Sender<Input>> {
    match &*phase.borrow() {
        Phase::Running { input, .. } => Some(input.clone()),
        _ => None,
    }
}

async fn on_input(gate: &QueueGate, phase: &Rc<RefCell<Phase>>, data: Vec<u8>) -> Option<Message> {
    if data.is_empty() {
        return None;
    }
    match running(phase) {
        Some(sender) => {
            // Room is what `ready` waited for; a failure is the target gone.
            if gate.send(&sender, Input::Data(data)).await.is_err() {
                return Some(ServerMsg::Error {
                    code: "closed",
                    message: "The connection ended",
                }
                .frame());
            }
            None
        }
        None if matches!(*phase.borrow(), Phase::WriteClosed) => {
            Some(error_frame("bad_request", "Nothing is taken after eof"))
        }
        None => Some(error_frame("bad_request", "No connection is open")),
    }
}

/// The client's `eof`: queued behind its bytes, and nothing taken after it.
async fn on_eof(gate: &QueueGate, phase: &Rc<RefCell<Phase>>) -> Option<Message> {
    let input = match &*phase.borrow() {
        Phase::Running { input, half_close: true } => input.clone(),
        Phase::Running { half_close: false, .. } => {
            return Some(error_frame("bad_request", "This relay was not opened with halfClose"));
        }
        _ => return Some(error_frame("bad_request", "No connection is open")),
    };
    *phase.borrow_mut() = Phase::WriteClosed;
    // Ordered behind the bytes before it as those are behind each other: calls
    // start in frame order and the queue's waiters are served first come.
    if gate.send(&input, Input::Eof).await.is_err() {
        return Some(error_frame("closed", "The connection ended"));
    }
    None
}

async fn on_control(
    ctx: &Rc<WsCallerCtx>,
    sink: &WsSink,
    gate: &QueueGate,
    phase: &Rc<RefCell<Phase>>,
    raw: &[u8],
) -> Option<Message> {
    let Ok(msg) = serde_json::from_slice::<ClientMsg>(raw) else {
        return Some(error_frame("bad_request", "Unrecognised control message"));
    };

    match msg {
        ClientMsg::Ping => Some(super::pong_frame()),
        ClientMsg::Open { host, port, half_close } => {
            if !claim_idle(phase) {
                return Some(error_frame("bad_request", "A connection is already open"));
            }
            open(ctx, sink, phase, &host, port, half_close).await
        }
        ClientMsg::Accept { id, half_close } => {
            if !claim_idle(phase) {
                return Some(error_frame("bad_request", "A connection is already open"));
            }
            accept(ctx, sink, phase, &id, half_close).await
        }
        ClientMsg::Eof => on_eof(gate, phase).await,
    }
}

fn claim_idle(phase: &Rc<RefCell<Phase>>) -> bool {
    let previous = std::mem::replace(&mut *phase.borrow_mut(), Phase::Opening);
    if matches!(previous, Phase::Idle) {
        true
    } else {
        *phase.borrow_mut() = previous;
        false
    }
}

fn is_opening(phase: &RefCell<Phase>) -> bool {
    matches!(&*phase.borrow(), Phase::Opening)
}

async fn open(
    ctx: &Rc<WsCallerCtx>,
    sink: &WsSink,
    phase: &Rc<RefCell<Phase>>,
    host: &str,
    port: u16,
    half_close: bool,
) -> Option<Message> {
    // Subscribed before anything else, so a password change landing anywhere
    // between this line and the relay task is still delivered: the broadcast
    // only reaches receivers that existed when it was sent, and the check
    // below is what a change racing the connect would otherwise slip past.
    let changes = ctx.state.password_changed.subscribe();

    // Re-checked at the moment of use rather than trusted from the handshake:
    // the password can change while a ticket is outstanding, and the capabilities a
    // client was told earlier are not a boundary.
    let target = format!("{host}:{port}");
    let caller_opt = ctx.caller().await;
    if !is_opening(phase) {
        return None;
    }
    let Some(caller) = caller_opt else {
        *phase.borrow_mut() = Phase::Done;
        audit_connect(ctx, &target, Outcome::Denied).await;
        return Some(error_frame("forbidden", "The password changed"));
    };
    if let Err(why) = caller.check(&ctx.state, ctx.secure) {
        *phase.borrow_mut() = Phase::Done;
        audit_connect(ctx, &target, Outcome::Denied).await;
        return Some(error_frame(
            "forbidden",
            &format!("This link may not connect ({})", why.as_str()),
        ));
    }

    // Resolved first, so a name that does not resolve is logged as that
    // rather than as an address that did not answer.
    let resolved = tokio::net::lookup_host((host, port)).await;
    if !is_opening(phase) {
        return None;
    }
    let addrs: Vec<std::net::SocketAddr> = match resolved {
        Ok(addrs) => addrs.collect(),
        Err(error) => {
            *phase.borrow_mut() = Phase::Done;
            audit_connect(ctx, &target, Outcome::Error).await;
            tracing::info!("Stream relay could not resolve {target}: {error}");
            return Some(error_frame("connect_failed", "Could not reach the target"));
        }
    };
    if addrs.is_empty() {
        *phase.borrow_mut() = Phase::Done;
        audit_connect(ctx, &target, Outcome::Error).await;
        return Some(error_frame("connect_failed", "Could not reach the target"));
    }

    let connected = TcpStream::connect(&addrs[..]).await;
    if !is_opening(phase) {
        return None;
    }
    let stream = match connected {
        Ok(stream) => stream,
        Err(error) => {
            *phase.borrow_mut() = Phase::Done;
            audit_connect(ctx, &target, Outcome::Error).await;
            tracing::info!("Stream relay could not reach {target}: {error}");
            return Some(error_frame("connect_failed", "Could not reach the target"));
        }
    };

    let ending = ctx.state.live.register(changes, LiveKind::Stream, target.clone(), ctx.remote_ip.clone());
    let (running, start) = relay(ctx, sink, stream, ending, half_close);
    *phase.borrow_mut() = running;
    // Before the audit's await, which an ending could otherwise slip into and
    // close the socket ahead of `ready`.
    ready(sink, start).await;
    audit_connect(ctx, &target, Outcome::Ok).await;
    None
}

/// Says `ready`, then lets the target's bytes through: the caller waits for
/// `ready` before treating the connection as usable (a relay that answers
/// `error` must not be raced by bytes the client already wrote into it), so a
/// target that speaks first — an sshd's banner — is not read before it.
async fn ready(sink: &WsSink, start: oneshot::Sender<()>) {
    let _ = sink.send(ServerMsg::Ready.frame()).await;
    let _ = start.send(());
}

/// Takes the connection a listener is holding under [id] and relays it.
///
/// Only for a caller that may act over this link: an id is not a credential.
/// Anything else — unknown, expired, already taken — is
/// the same answer, so the answer says nothing about which.
async fn accept(
    ctx: &Rc<WsCallerCtx>,
    sink: &WsSink,
    phase: &Rc<RefCell<Phase>>,
    id: &str,
    half_close: bool,
) -> Option<Message> {
    // Before the check, for the reason `open` gives.
    let changes = ctx.state.password_changed.subscribe();
    let admitted = ctx.still_admitted().await;
    if !is_opening(phase) {
        return None;
    }
    if !admitted {
        *phase.borrow_mut() = Phase::Done;
        return Some(error_frame("forbidden", "The password changed, or this link may not act"));
    }
    let Some((stream, peer)) = ctx.state.pending.claim(id) else {
        *phase.borrow_mut() = Phase::Done;
        return Some(error_frame("not_found", "No such connection is waiting"));
    };
    let ending = ctx.state.live.register(changes, LiveKind::Accepted, peer.to_string(), ctx.remote_ip.clone());
    let (running, start) = relay(ctx, sink, stream, ending, half_close);
    *phase.borrow_mut() = running;
    ready(sink, start).await;
    audit_connect(ctx, &peer.to_string(), Outcome::Ok).await;
    None
}

/// How the write half towards the target ended.
enum Written {
    /// The client's `eof`: the target was told with a shutdown.
    Eof,
    /// A write failed: the target is gone.
    Failed,
    /// The queue closed: the socket went away.
    Gone,
}

/// How the read half from the target ended.
enum Read {
    /// The target's EOF.
    Eof,
    /// A read failed: the target is gone.
    Failed,
    /// The socket went away.
    Gone,
}

/// Carries [stream] both ways over [sink] until either end closes — with
/// [half_close], until both have — the password changes or it is ended
/// (`api::ws::live`), and answers the phase the socket is now in. Nothing is
/// read from the target before the answered sender fires (see [`ready`]).
fn relay(
    ctx: &Rc<WsCallerCtx>,
    sink: &WsSink,
    stream: TcpStream,
    mut ending: Ending,
    half_close: bool,
) -> (Phase, oneshot::Sender<()>) {
    let (start, started) = oneshot::channel::<()>();
    let _ = stream.set_nodelay(true);
    let (mut reader, mut writer) = stream.into_split();
    let (tx, mut rx) = mpsc::channel::<Input>(TARGET_QUEUE);

    // Towards the target.
    let writing = async move {
        while let Some(input) = rx.recv().await {
            match input {
                Input::Data(data) => {
                    if writer.write_all(&data).await.is_err() {
                        return Written::Failed;
                    }
                }
                Input::Eof => {
                    let _ = writer.shutdown().await;
                    return Written::Eof;
                }
            }
        }
        let _ = writer.shutdown().await;
        Written::Gone
    };

    // Back from it.
    let reading_sink = sink.clone();
    let reading = async move {
        if started.await.is_err() {
            return Read::Gone;
        }
        let mut buffer = vec![0u8; READ_BUFFER];
        loop {
            match reader.read(&mut buffer).await {
                Ok(0) => return Read::Eof,
                Ok(read) => {
                    let frame = Message::Binary(Bytes::copy_from_slice(&buffer[..read]));
                    if reading_sink.send(frame).await.is_err() {
                        return Read::Gone;
                    }
                }
                Err(_) => return Read::Failed,
            }
        }
    };

    // The password this connection was opened under, which can change while
    // it runs. Without this the socket would keep carrying bytes after a
    // password change — the account is only consulted when something is
    // *started*. The receiver was taken by the caller before its own check,
    // so a change racing the connect is delivered rather than missed.
    let control_sink = sink.clone();
    // Watched here too: a half-closed relay whose client has gone would
    // otherwise wait on its target for as long as the target stays silent.
    let disconnect = sink.on_disconnect();
    let ctx = ctx.clone();

    spawn(async move {
        tokio::pin!(writing, reading, disconnect);
        let (mut written, mut read) = (false, false);
        loop {
            tokio::select! {
                end = &mut writing, if !written => match end {
                    Written::Eof if half_close => {
                        written = true;
                        if read {
                            finish(&control_sink).await;
                            break;
                        }
                    }
                    Written::Eof | Written::Gone => break,
                    Written::Failed => {
                        broken(&control_sink).await;
                        break;
                    }
                },
                end = &mut reading, if !read => match end {
                    Read::Eof if half_close => {
                        read = true;
                        let _ = control_sink.send(ServerMsg::Eof.frame()).await;
                        if written {
                            finish(&control_sink).await;
                            break;
                        }
                    }
                    Read::Eof => {
                        finish(&control_sink).await;
                        break;
                    }
                    Read::Failed => {
                        broken(&control_sink).await;
                        break;
                    }
                    Read::Gone => break,
                },
                _ = &mut disconnect => break,
                signal = ending.next() => {
                    // A notice that left this connection what it needs: carry on.
                    if signal.rechecks() && ctx.still_admitted().await {
                        continue;
                    }
                    // Said before closing, so the app reports why rather than
                    // reconnecting into a refusal it cannot see.
                    let _ = control_sink
                        .send(
                            ServerMsg::Error {
                                code: signal.code(),
                                message: signal.message(),
                            }
                            .frame(),
                        )
                        .await;
                    let _ = control_sink
                        .send(Message::Close(Some(CloseCode::Normal.into())))
                        .await;
                    break;
                }
            }
        }
    });
    (Phase::Running { input: tx, half_close }, start)
}

/// Both directions are over: `exit`, then Close. A send failure means the
/// socket is already gone.
async fn finish(sink: &WsSink) {
    let _ = sink.send(ServerMsg::Exit.frame()).await;
    let _ = sink.send(Message::Close(Some(CloseCode::Normal.into()))).await;
}

/// The target failed mid-stream: said as such, never as `exit`, so a client
/// waiting on an answer does not take a cut one for the whole.
async fn broken(sink: &WsSink) {
    let _ = sink.send(error_frame("closed", "The connection ended")).await;
    let _ = sink.send(Message::Close(Some(CloseCode::Normal.into()))).await;
}

/// The next password change, as the code a client it ends is told — or never.
///
/// A `broadcast` receiver answers `Err` once the sender is gone, and a `select!`
/// arm backed by a future that completes immediately would spin. Neither can
/// happen while the agent is running — the sender lives in `AppState` — but a
/// closed channel is treated as "no signal" rather than as a change, since
/// guessing here would re-check every relay the moment a state was dropped. A
/// receiver that fell behind missed changes, so it re-checks as for one.
pub(super) async fn next_change(changes: &mut broadcast::Receiver<&'static str>) -> &'static str {
    loop {
        match changes.recv().await {
            Ok(code) => return code,
            Err(broadcast::error::RecvError::Lagged(_)) => return "password_changed",
            Err(broadcast::error::RecvError::Closed) => std::future::pending().await,
        }
    }
}

/// [target] is the address dialled, or for a connection a listener accepted,
/// the peer it came from.
async fn audit_connect(ctx: &Rc<WsCallerCtx>, target: &str, outcome: Outcome) {
    Event::new(Kind::Stream, Action::Connect, outcome)
        .remote_ip(ctx.remote_ip.clone())
        // The address is the whole of what this endpoint was asked for, and it
        // is the operator's own network being dialled — worth recording, and
        // nothing a credential could be read out of.
        .detail(target)
        .record(&ctx.state.db)
        .await;
}

fn error_frame(code: &str, message: &str) -> Message {
    ServerMsg::Error { code, message }.frame()
}
