//! RDP and VNC client sessions exposed to Flutter.
//!
//! The Dart side owns the SSH tunnel and passes its loopback endpoint here.
//! Protocol tasks own their sockets and keep only the newest complete frame,
//! so a slow Flutter image conversion cannot grow a native frame queue.

use std::io::Cursor;
use std::collections::{HashSet, VecDeque};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use ironrdp::client::config::{ClipboardType, ConfigBuilder, Destination};
use ironrdp::client::output_channel::output_channel;
use ironrdp::client::rdp::{RdpClient, RdpInputEvent, RdpInputSender, RdpOutputEvent};
use ironrdp::cliprdr::backend::{ClipboardMessage, CliprdrBackend};
use ironrdp::cliprdr::pdu::{
    ClipboardFormat, ClipboardFormatId, ClipboardGeneralCapabilityFlags,
    FileContentsRequest, FileContentsResponse, FormatDataRequest,
    FormatDataResponse, LockDataId, OwnedFormatDataResponse,
};
use ironrdp::connector::sspi::{self, credssp::NStatusCode};
use ironrdp::connector::{ConnectorError, ConnectorErrorKind};
use ironrdp::core::impl_as_any;
use ironrdp::input::{Database as RdpInputDatabase, MouseButton, MousePosition, Operation, Scancode, WheelRotations};
use ironrdp::pdu::input::fast_path::{FastPathInputEvent, KeyboardFlags};
use ironrdp::pdu::nego::FailureCode;
use ironrdp::pdu::rdp::capability_sets::MajorPlatformType;
use ironrdp::pdu::rdp::server_error_info::{ErrorInfo, ProtocolIndependentCode, ProtocolIndependentLicensingCode};
use ironrdp::session::GracefulDisconnectReason;
use jpeg_decoder::PixelFormat as JpegPixelFormat;
use sha2::{Digest as _, Sha256};
use smallvec::SmallVec;
use tokio::net::TcpStream;
use tokio::runtime::Builder;
use tokio::sync::{watch, Notify};
use vnc::{ClientKeyEvent, ClientMouseEvent, PixelFormat, Rect, VncConnector, VncEncoding, VncEvent, X11Event};

const MAX_WIDTH: u32 = 8192;
const MAX_HEIGHT: u32 = 8192;
const MAX_FRAME_BYTES: usize = 64 * 1024 * 1024;
const FRAME_INTERVAL: Duration = Duration::from_millis(33);
const CHANNEL_CAPACITY: usize = 64;

/// How far past [CHANNEL_CAPACITY] commands that cannot be folded may queue
/// before the queue refuses them. Reached only when the session has stopped
/// draining — a stalled connection — and it bounds the memory that costs.
const COMMAND_QUEUE_LIMIT: usize = CHANNEL_CAPACITY * 16;

#[derive(Clone, Debug)]
pub struct RdpSessionParams {
    /// Loopback address of the SSH local tunnel.
    pub connect_host: String,
    pub connect_port: u16,
    /// The tunnel's one-time token, written before anything else on the
    /// connection: the local listener carries only a connection that
    /// presents it, so another process on this device racing for the port
    /// gets nothing. Never logged.
    pub access_token: Option<Vec<u8>>,
    /// Hostname as seen by the SSH server and used for certificate checks.
    pub server_name: String,
    pub server_port: u16,
    pub username: String,
    pub password: String,
    pub domain: Option<String>,
    pub trusted_cert_sha256: Option<String>,
    pub width: u16,
    pub height: u16,
    pub scale_factor: u32,
}

#[derive(Clone, Debug)]
pub struct VncSessionParams {
    /// Loopback address of the SSH local tunnel.
    pub connect_host: String,
    pub connect_port: u16,
    /// See [`RdpSessionParams::access_token`].
    pub access_token: Option<Vec<u8>>,
    pub password: Option<String>,
    pub shared: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RemoteDesktopConnectionState {
    Connecting,
    Connected,
    Reconnecting,
    Disconnected,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RemoteDesktopEndReason {
    ClosedByUser,
    AuthenticationFailed,
    CertificateRejected,
    ConfigurationError,
    TransportError,
    ServerDisconnected,
}

/// Why a session failed or ended, where the protocol says so in a code the
/// app can put in its own words. None is retried on its own: an immediate
/// retry gets the same answer, and a session another connection took over
/// would take it back. A server restarting outlasts the retry delays.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RemoteDesktopFailure {
    /// Standard RDP Security only (RC4, no server authentication): xrdp with
    /// `security_layer=rdp`, or `negotiate` without a readable certificate.
    StandardRdpSecurityOnly,
    ServerCertificateMissing,
    ClientCertificateRequired,
    WrongCredentials,
    AccountLockedOut,
    AccountDisabled,
    AccountExpired,
    PasswordExpired,
    /// Logon hours, workstation, or an account restriction such as a blank
    /// password.
    LogonRestricted,
    /// Not allowed to log on through Remote Desktop.
    RemoteLogonDenied,
    FreshCredentialsRequired,
    IdleTimeout,
    SessionTimeLimit,
    ReplacedByOtherConnection,
    DisconnectedOnServer,
    LoggedOffByAdministrator,
    LoggedOff,
    ServerShutdown,
    ServerReboot,
    ServerDeniedConnection,
    LicensingFailed,
    /// A VNC server offering none of the security types supported (VNC
    /// password or none), such as only VeNCrypt or RA2.
    VncSecurityUnsupported,
    PasswordRequired,
}

#[derive(Clone, Debug)]
pub enum RemoteDesktopEvent {
    ConnectionState {
        state: RemoteDesktopConnectionState,
        attempt: u8,
    },
    Frame {
        bgra: Vec<u8>,
        width: u32,
        height: u32,
        sequence: u64,
    },
    Resolution {
        width: u32,
        height: u32,
    },
    CursorDefault,
    CursorHidden,
    CursorPosition {
        x: u32,
        y: u32,
    },
    CursorBitmap {
        rgba: Vec<u8>,
        width: u32,
        height: u32,
        hotspot_x: u32,
        hotspot_y: u32,
    },
    ClipboardText {
        text: String,
    },
    CertificateRequest {
        sha256: String,
        subject: String,
        issuer: String,
        valid_from: String,
        valid_to: String,
        previous_sha256: Option<String>,
    },
    Error {
        message: String,
        retryable: bool,
    },
    Ended {
        reason: RemoteDesktopEndReason,
        failure: Option<RemoteDesktopFailure>,
        message: Option<String>,
    },
}

#[derive(Clone, Debug)]
enum SessionCommand {
    Close,
    SetVisible(bool),
    Key {
        code: u32,
        down: bool,
        extended: bool,
    },
    UnicodeText(String),
    Pointer {
        x: u16,
        y: u16,
        buttons: u8,
    },
    Wheel {
        x: u16,
        y: u16,
        delta_x: i16,
        delta_y: i16,
    },
    Clipboard(String),
    Resize {
        width: u16,
        height: u16,
        scale_factor: u32,
        physical_width_mm: Option<u32>,
        physical_height_mm: Option<u32>,
    },
    ReleaseAll,
}

struct CommandQueue {
    queue: Mutex<VecDeque<SessionCommand>>,
    notify: Notify,
    closed: Mutex<bool>,
}

/// Folds [command] into the last queued command of its kind, when doing so
/// keeps everything [command] would have said. See [CommandQueue::send].
fn fold_into(queue: &mut VecDeque<SessionCommand>, command: &SessionCommand) -> bool {
    match command {
        SessionCommand::Pointer {
            x: new_x,
            y: new_y,
            buttons: new_buttons,
        } => {
            // Only into the newest command, and only when that is a move: a
            // pointer whose buttons are the same as the pointer before it.
            // Folding into a press or a release would move where the button
            // changed — a drag would start where it was meant to end — and
            // folding past a key would move the pointer before a key that was
            // pressed first.
            let before = queue.iter().rev().skip(1).find_map(|item| match item {
                SessionCommand::Pointer { buttons, .. } => Some(*buttons),
                _ => None,
            });
            let Some(SessionCommand::Pointer { x, y, buttons }) = queue.back_mut() else {
                return false;
            };
            if before != Some(*buttons) || *buttons != *new_buttons {
                return false;
            }
            *x = *new_x;
            *y = *new_y;
            true
        }
        SessionCommand::Wheel {
            x: new_x,
            y: new_y,
            delta_x: new_dx,
            delta_y: new_dy,
        } => {
            // Only into the newest command. Scrolling summed past a key would
            // happen before it: Ctrl held, then scrolled, is a zoom.
            let Some(SessionCommand::Wheel {
                x,
                y,
                delta_x,
                delta_y,
            }) = queue.back_mut()
            else {
                return false;
            };
            *x = *new_x;
            *y = *new_y;
            *delta_x = delta_x.saturating_add(*new_dx);
            *delta_y = delta_y.saturating_add(*new_dy);
            true
        }
        SessionCommand::Resize { .. } | SessionCommand::SetVisible(_) => {
            let kind = std::mem::discriminant(command);
            let Some(last) = queue
                .iter_mut()
                .rev()
                .find(|item| std::mem::discriminant(*item) == kind)
            else {
                return false;
            };
            *last = command.clone();
            true
        }
        _ => false,
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum CommandSendError {
    Closed,
    QueueFull,
    Poisoned,
}

impl CommandQueue {
    fn new() -> Arc<Self> {
        Arc::new(Self {
            queue: Mutex::new(VecDeque::with_capacity(CHANNEL_CAPACITY)),
            notify: Notify::new(),
            closed: Mutex::new(false),
        })
    }

    /// Queues [command], folding it into one already waiting when that loses
    /// nothing.
    ///
    /// Past [CHANNEL_CAPACITY] only commands that say the same thing twice are
    /// folded: a move with the same buttons held, scrolling (summed), and a
    /// resize or visibility change (the latest wins). A button going down or
    /// up, a key, text and clipboard are never dropped or replaced, and may
    /// take the queue past its capacity — up to [COMMAND_QUEUE_LIMIT], past
    /// which a session that has stopped draining refuses more.
    ///
    /// It used to replace the newest pointer-ish command with whatever came
    /// next, whatever its kind, and drop the oldest to make room for a key. On
    /// a slow link a fast drag filled the queue, and then a release could be
    /// replaced by a scroll or dropped for a keystroke — leaving the remote
    /// button held, so every later touch dragged.
    fn send(&self, command: SessionCommand) -> Result<(), CommandSendError> {
        let mut queue = self.queue.lock().map_err(|_| CommandSendError::Poisoned)?;
        if *self.closed.lock().map_err(|_| CommandSendError::Poisoned)? {
            return Err(CommandSendError::Closed);
        }
        if queue.len() >= CHANNEL_CAPACITY {
            if matches!(&command, SessionCommand::Close) {
                queue.clear();
            } else if fold_into(&mut queue, &command) {
                self.notify.notify_one();
                return Ok(());
            } else if queue.len() >= COMMAND_QUEUE_LIMIT {
                return Err(CommandSendError::QueueFull);
            }
        }
        queue.push_back(command);
        self.notify.notify_one();
        Ok(())
    }

    async fn recv(&self) -> Option<SessionCommand> {
        loop {
            let notified = self.notify.notified();
            if let Ok(mut queue) = self.queue.lock() {
                if let Some(command) = queue.pop_front() {
                    return Some(command);
                }
                if self.closed.lock().map(|closed| *closed).unwrap_or(true) {
                    return None;
                }
            } else {
                return None;
            }
            notified.await;
        }
    }

    fn try_recv(&self) -> Option<SessionCommand> {
        self.queue.lock().ok()?.pop_front()
    }

    fn close(&self) {
        if let Ok(mut closed) = self.closed.lock() {
            *closed = true;
        }
        self.notify.notify_waiters();
    }

}

struct EventReceiver {
    events: Arc<EventQueue>,
    frames: watch::Receiver<Option<Arc<Frame>>>,
}

#[derive(Debug)]
struct EventQueue {
    queue: Mutex<VecDeque<RemoteDesktopEvent>>,
    notify: Notify,
    closed: Mutex<bool>,
}

/// Events that say how a session goes; see [`EventQueue::send`].
fn is_lifecycle(event: &RemoteDesktopEvent) -> bool {
    matches!(
        event,
        RemoteDesktopEvent::ConnectionState { .. }
            | RemoteDesktopEvent::CertificateRequest { .. }
            | RemoteDesktopEvent::Error { .. }
            | RemoteDesktopEvent::Ended { .. }
    )
}

impl EventQueue {
    fn new() -> Arc<Self> {
        Arc::new(Self {
            queue: Mutex::new(VecDeque::with_capacity(CHANNEL_CAPACITY)),
            notify: Notify::new(),
            closed: Mutex::new(false),
        })
    }

    fn send(&self, event: RemoteDesktopEvent) {
        let Ok(mut queue) = self.queue.lock() else { return };
        if self.closed.lock().map(|closed| *closed).unwrap_or(true) {
            return;
        }
        let replaceable = matches!(&event, RemoteDesktopEvent::CursorPosition { .. });
        if queue.len() >= CHANNEL_CAPACITY {
            if replaceable {
                if let Some(existing) = queue.iter_mut().rev().find(|item| matches!(item, RemoteDesktopEvent::CursorPosition { .. })) {
                    *existing = event;
                }
                return;
            }
            // How the session goes is not dropped, or the reader would see the
            // stream end without why: room is made from a routine event, else
            // from the oldest error — a server can send errors without end, so
            // the queue stays at its capacity either way.
            let cursor = queue.iter().position(|item| matches!(item, RemoteDesktopEvent::CursorPosition { .. }));
            let room = if cursor.is_some() || !is_lifecycle(&event) {
                cursor
            } else {
                let routine = queue.iter().position(|item| !is_lifecycle(item));
                routine.or_else(|| queue.iter().position(|item| matches!(item, RemoteDesktopEvent::Error { .. })))
            };
            let Some(index) = room else { return };
            queue.remove(index);
        }
        queue.push_back(event);
        self.notify.notify_one();
    }

    async fn recv(&self) -> Option<RemoteDesktopEvent> {
        loop {
            let notified = self.notify.notified();
            if let Ok(mut queue) = self.queue.lock() {
                if let Some(event) = queue.pop_front() {
                    return Some(event);
                }
                if self.closed.lock().map(|closed| *closed).unwrap_or(true) {
                    return None;
                }
            } else {
                return None;
            }
            notified.await;
        }
    }

    fn close(&self) {
        if let Ok(mut closed) = self.closed.lock() {
            *closed = true;
        }
        self.notify.notify_waiters();
    }

}

#[derive(Debug)]
struct Frame {
    bgra: std::sync::Mutex<Option<Arc<Vec<u8>>>>,
    width: u32,
    height: u32,
    sequence: u64,
}

impl Frame {
    /// Moves the frame buffer out without cloning when uniquely owned, falling
    /// back to cloning only if another holder still shares the `Arc`.
    fn take_bgra(&self) -> Option<Vec<u8>> {
        let arc = self.bgra.lock().unwrap_or_else(|e| e.into_inner()).take()?;
        Some(Arc::try_unwrap(arc).unwrap_or_else(|shared| shared.as_ref().clone()))
    }
}

#[derive(Clone, Debug)]
struct EventSender {
    events: Arc<EventQueue>,
    frames: watch::Sender<Option<Arc<Frame>>>,
    sequence: Arc<std::sync::atomic::AtomicU64>,
}

impl EventSender {
    fn event(&self, event: RemoteDesktopEvent) {
        self.events.send(event);
    }

    fn frame(&self, bgra: Vec<u8>, width: u32, height: u32) {
        self.frame_shared(Arc::new(bgra), width, height);
    }

    fn frame_shared(&self, bgra: Arc<Vec<u8>>, width: u32, height: u32) {
        let sequence = self
            .sequence
            .fetch_add(1, std::sync::atomic::Ordering::Relaxed)
            .saturating_add(1);
        self.frames.send_replace(Some(Arc::new(Frame {
            bgra: std::sync::Mutex::new(Some(bgra)),
            width,
            height,
            sequence,
        })));
    }
}

/// Structured error returned by [`RemoteDesktopSessionHandle`] FFI calls so
/// Dart distinguishes closed-session races, backpressure saturation, and
/// permanent configuration errors without matching strings.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RemoteDesktopBridgeError {
    /// The background worker thread has already closed its command channel.
    SessionClosed,
    /// The command queue reached its capacity limit because the session is not draining.
    QueueFull,
    /// Permanent session parameter validation error (do not auto-retry).
    InvalidConfig { message: String },
    /// Failed to spawn the background worker thread.
    WorkerSpawnFailed { message: String },
    /// Internal bridge failure (such as a poisoned mutex).
    Internal { message: String },
}

impl From<CommandSendError> for RemoteDesktopBridgeError {
    fn from(err: CommandSendError) -> Self {
        match err {
            CommandSendError::Closed => Self::SessionClosed,
            CommandSendError::QueueFull => Self::QueueFull,
            CommandSendError::Poisoned => Self::Internal {
                message: "remote desktop command queue lock poisoned".to_owned(),
            },
        }
    }
}

/// Opaque native session. Only commands and one-at-a-time event reads cross FFI.
#[flutter_rust_bridge::frb(opaque)]
pub struct RemoteDesktopSessionHandle {
    commands: Arc<CommandQueue>,
    receiver: tokio::sync::Mutex<EventReceiver>,
}

impl RemoteDesktopSessionHandle {
    #[flutter_rust_bridge::frb(sync)]
    pub fn start_rdp(params: RdpSessionParams) -> Result<Self, RemoteDesktopBridgeError> {
        validate_endpoint(&params.connect_host, params.connect_port)
            .map_err(|message| RemoteDesktopBridgeError::InvalidConfig { message })?;
        validate_size(u32::from(params.width), u32::from(params.height))
            .map_err(|message| RemoteDesktopBridgeError::InvalidConfig { message })?;
        if params.server_name.trim().is_empty() {
            return Err(RemoteDesktopBridgeError::InvalidConfig {
                message: "RDP server name is empty".to_owned(),
            });
        }
        if params.server_port == 0 {
            return Err(RemoteDesktopBridgeError::InvalidConfig {
                message: "RDP server port must be non-zero".to_owned(),
            });
        }
        if params.username.is_empty() {
            return Err(RemoteDesktopBridgeError::InvalidConfig {
                message: "RDP username is empty".to_owned(),
            });
        }
        Self::spawn(move |commands, events| run_rdp(params, commands, events))
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn start_vnc(params: VncSessionParams) -> Result<Self, RemoteDesktopBridgeError> {
        validate_endpoint(&params.connect_host, params.connect_port)
            .map_err(|message| RemoteDesktopBridgeError::InvalidConfig { message })?;
        if let Some(password) = &params.password {
            if sbm_parser::desktop::validate_vnc_password(password).is_err() {
                return Err(RemoteDesktopBridgeError::InvalidConfig {
                    message: "VNC passwords must be ASCII".to_owned(),
                });
            }
        }
        Self::spawn(move |commands, events| run_vnc(params, commands, events))
    }

    fn spawn<F, Fut>(run: F) -> Result<Self, RemoteDesktopBridgeError>
    where
        F: FnOnce(Arc<CommandQueue>, EventSender) -> Fut + Send + 'static,
        Fut: std::future::Future<Output = ()> + 'static,
    {
        let command_tx = CommandQueue::new();
        let event_queue = EventQueue::new();
        let (frame_tx, frame_rx) = watch::channel(None);
        let events = EventSender {
            events: event_queue.clone(),
            frames: frame_tx,
            sequence: Arc::new(std::sync::atomic::AtomicU64::new(0)),
        };
        let worker_commands = command_tx.clone();
        let worker_events = event_queue.clone();
        std::thread::Builder::new()
            .name("server-box-remote-desktop".to_owned())
            .spawn(move || {
                let runtime = Builder::new_current_thread()
                    .enable_all()
                    .build()
                    .expect("remote desktop runtime");
                runtime.block_on(run(worker_commands.clone(), events));
                worker_commands.close();
                worker_events.close();
            })
            .map_err(|error| RemoteDesktopBridgeError::WorkerSpawnFailed {
                message: format!("failed to start remote desktop worker: {error}"),
            })?;
        Ok(Self {
            commands: command_tx,
            receiver: tokio::sync::Mutex::new(EventReceiver {
                events: event_queue,
                frames: frame_rx,
            }),
        })
    }

    /// Wait for the next state/input event or the newest complete frame.
    pub async fn next_event(&self) -> Option<RemoteDesktopEvent> {
        let mut receiver = self.receiver.lock().await;
        let EventReceiver { events, frames } = &mut *receiver;
        loop {
            tokio::select! {
                    event = events.recv() => return event,
                changed = frames.changed() => {
                    if changed.is_err() {
                        // The session is over, but what it said last — its
                        // error, how it ended — may still be queued: `recv`
                        // hands that over before it reports the end. Returning
                        // None here lost the end reason whenever the frames
                        // closed first (an authentication failure read as a
                        // silent drop), and waiting on the closed frames again
                        // would spin.
                        return events.recv().await;
                    }
                    let frame = frames.borrow_and_update().clone();
                    if let Some(frame) = frame {
                        if let Some(bgra) = frame.take_bgra() {
                            return Some(RemoteDesktopEvent::Frame {
                                bgra,
                                width: frame.width,
                                height: frame.height,
                                sequence: frame.sequence,
                            });
                        }
                    }
                }
            }
        }
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn close(&self) {
        self.send(SessionCommand::Close);
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn set_visible(&self, visible: bool) {
        self.send(SessionCommand::SetVisible(visible));
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn send_key(&self, code: u32, down: bool, extended: bool) {
        self.send(SessionCommand::Key {
            code,
            down,
            extended,
        });
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn send_unicode_text(&self, text: String) {
        self.send(SessionCommand::UnicodeText(text));
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn send_pointer(&self, x: u16, y: u16, buttons: u8) {
        self.send(SessionCommand::Pointer { x, y, buttons });
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn send_wheel(&self, x: u16, y: u16, delta_x: i16, delta_y: i16) {
        self.send(SessionCommand::Wheel {
            x,
            y,
            delta_x,
            delta_y,
        });
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn send_clipboard_text(&self, text: String) -> Result<(), RemoteDesktopBridgeError> {
        self.commands
            .send(SessionCommand::Clipboard(text))
            .map_err(RemoteDesktopBridgeError::from)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn resize(
        &self,
        width: u16,
        height: u16,
        scale_factor: u32,
        physical_width_mm: Option<u32>,
        physical_height_mm: Option<u32>,
    ) -> Result<(), RemoteDesktopBridgeError> {
        validate_size(u32::from(width), u32::from(height))
            .map_err(|message| RemoteDesktopBridgeError::InvalidConfig { message })?;
        self.commands
            .send(SessionCommand::Resize {
                width,
                height,
                scale_factor,
                physical_width_mm,
                physical_height_mm,
            })
            .map_err(RemoteDesktopBridgeError::from)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn release_all_keys(&self) {
        self.send(SessionCommand::ReleaseAll);
    }

    fn send(&self, command: SessionCommand) {
        let _ = self.commands.send(command);
    }
}

impl Drop for RemoteDesktopSessionHandle {
    fn drop(&mut self) {
        let _ = self.commands.send(SessionCommand::Close);
    }
}

fn validate_endpoint(host: &str, port: u16) -> Result<(), String> {
    if host.trim().is_empty() {
        return Err("remote desktop tunnel host is empty".to_owned());
    }
    if port == 0 {
        return Err("remote desktop tunnel port must be non-zero".to_owned());
    }
    Ok(())
}

fn validate_size(width: u32, height: u32) -> Result<(), String> {
    let frame_bytes = usize::try_from(width)
        .ok()
        .and_then(|width| usize::try_from(height).ok().and_then(|height| width.checked_mul(height)))
        .and_then(|pixels| pixels.checked_mul(4));
    if width == 0
        || height == 0
        || width > MAX_WIDTH
        || height > MAX_HEIGHT
        || frame_bytes.is_none_or(|bytes| bytes > MAX_FRAME_BYTES)
    {
        return Err(format!(
            "remote desktop size must be between 1x1 and {MAX_WIDTH}x{MAX_HEIGHT}, with at most {MAX_FRAME_BYTES} framebuffer bytes"
        ));
    }
    Ok(())
}

async fn run_rdp(
    params: RdpSessionParams,
    commands: Arc<CommandQueue>,
    events: EventSender,
) {
    events.event(RemoteDesktopEvent::ConnectionState {
        state: RemoteDesktopConnectionState::Connecting,
        attempt: 0,
    });

    let destination = Destination::from_parts(params.server_name.clone(), params.server_port);
    let tcp_destination = Destination::from_parts(params.connect_host.clone(), params.connect_port);
    // With the password given, log on with it: without the flag xrdp shows its
    // own login screen and asks for it again.
    let autologon = !params.password.is_empty();
    let mut builder = ConfigBuilder::new()
        .with_destination(destination)
        .with_tcp_destination(tcp_destination)
        .with_autologon(autologon)
        .with_username(params.username)
        .with_password(params.password)
        .with_client_build(0)
        .with_client_dir("ServerBox")
        .with_client_name("ServerBox")
        .with_platform(MajorPlatformType::UNSPECIFIED)
        .with_desktop_width(params.width)
        .with_desktop_height(params.height)
        .with_desktop_scale_factor(params.scale_factor.clamp(100, 500))
        .with_credssp(true)
        .with_tls(true)
        .with_server_pointer(true)
        .with_pointer_software_rendering(false)
        // EGFX: krdp (KDE) and gnome-remote-desktop send graphics only over it
        // and disconnect a client that does not advertise it (#1644). A server
        // without it keeps the bitmap path.
        .with_graphics_pipeline(true)
        .with_clipboard(ClipboardType::Disable);
    let pinned = match params.trusted_cert_sha256.as_deref().map(parse_sha256_fingerprint).transpose() {
        Ok(pinned) => pinned,
        Err(message) => {
                events.event(RemoteDesktopEvent::Error {
                    message: message.clone(),
                    retryable: false,
                });
                events.event(RemoteDesktopEvent::Ended {
                    failure: None,
                    reason: RemoteDesktopEndReason::ConfigurationError,
                    message: Some(message),
                });
                return;
        }
    };
    let (validate, rejected_cert) = pinned_certificate(pinned);
    builder = builder
        .with_certificate_validation(ironrdp_tls::CertificateValidation::Strict)
        .with_certificate_validation_callback(validate);
    if let Some(domain) = params.domain.filter(|value| !value.is_empty()) {
        builder = builder.with_domain(domain);
    }
    if let Some(token) = params.access_token {
        builder = builder.with_tcp_preamble(token);
    }

    let clipboard_state = Arc::new(Mutex::new(RdpClipboardState::default()));
    let clipboard_events = events.clone();
    let clipboard_state_for_factory = clipboard_state.clone();
    builder = builder.with_static_channel(move |_| {
        Some(ironrdp::cliprdr::Cliprdr::new(Box::new(RdpClipboardBackend {
            state: clipboard_state_for_factory.clone(),
            events: clipboard_events.clone(),
        })))
    });

    let config = match builder.build() {
        Ok(config) => config,
        Err(error) => {
            let message = error.to_string();
            events.event(RemoteDesktopEvent::Error {
                message: message.clone(),
                retryable: false,
            });
            events.event(RemoteDesktopEvent::Ended {
                failure: None,
                reason: RemoteDesktopEndReason::ConfigurationError,
                message: Some(message),
            });
            return;
        }
    };

    let (rdp_output_tx, mut rdp_output_rx) = output_channel(2);
    let client = RdpClient::new(config, rdp_output_tx);
    let rdp_input = client.input_sender();
    if let Ok(mut state) = clipboard_state.lock() {
        state.input = Some(rdp_input.clone());
    }
    let client_run = client.run();
    tokio::pin!(client_run);
    let mut input = RdpInputDatabase::new();
    let mut visible = true;
    let mut latest_frame: Option<(Arc<Vec<u8>>, u32, u32)> = None;
    let mut frame_dirty = false;
    let mut connected_sent = false;
    let mut client_done = false;
    let mut last_frame_sent = tokio::time::Instant::now() - FRAME_INTERVAL;
    let mut ticker = tokio::time::interval(FRAME_INTERVAL);
    ticker.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);

    loop {
        tokio::select! {
            output = rdp_output_rx.recv() => {
                match output {
                    Some(RdpOutputEvent::Image { buffer, width, height }) => {
                        let width = u32::from(width.get());
                        let height = u32::from(height.get());
                        if let Err(message) = validate_size(width, height) {
                            events.event(RemoteDesktopEvent::Error {
                                message: message.clone(),
                                retryable: false,
                            });
                            events.event(RemoteDesktopEvent::Ended {
                                failure: None,
                                reason: RemoteDesktopEndReason::ConfigurationError,
                                message: Some(message),
                            });
                            break;
                        }
                        let expected_pixels = usize::try_from(width)
                            .ok()
                            .and_then(|width| usize::try_from(height).ok().and_then(|height| width.checked_mul(height)));
                        if expected_pixels != Some(buffer.len()) {
                            let message = "RDP frame dimensions do not match its pixel buffer".to_owned();
                            events.event(RemoteDesktopEvent::Error {
                                message: message.clone(),
                                retryable: false,
                            });
                            events.event(RemoteDesktopEvent::Ended {
                                failure: None,
                                reason: RemoteDesktopEndReason::ConfigurationError,
                                message: Some(message),
                            });
                            break;
                        }
                        latest_frame = Some((Arc::new(rdp_pixels_to_bgra(&buffer)), width, height));
                        frame_dirty = true;
                        if !connected_sent {
                            events.event(RemoteDesktopEvent::ConnectionState {
                                state: RemoteDesktopConnectionState::Connected,
                                attempt: 0,
                            });
                            events.event(RemoteDesktopEvent::Resolution { width, height });
                            connected_sent = true;
                        }
                        if visible && last_frame_sent.elapsed() >= FRAME_INTERVAL {
                            publish_latest_frame(&events, &latest_frame);
                            frame_dirty = false;
                            last_frame_sent = tokio::time::Instant::now();
                        }
                    }
                    Some(RdpOutputEvent::PointerDefault) => events.event(RemoteDesktopEvent::CursorDefault),
                    Some(RdpOutputEvent::PointerHidden) => events.event(RemoteDesktopEvent::CursorHidden),
                    Some(RdpOutputEvent::PointerPosition { x, y }) => events.event(RemoteDesktopEvent::CursorPosition {
                        x: u32::from(x),
                        y: u32::from(y),
                    }),
                    Some(RdpOutputEvent::PointerBitmap(pointer)) => events.event(RemoteDesktopEvent::CursorBitmap {
                        rgba: pointer.bitmap_data.clone(),
                        width: u32::from(pointer.width),
                        height: u32::from(pointer.height),
                        hotspot_x: u32::from(pointer.hotspot_x),
                        hotspot_y: u32::from(pointer.hotspot_y),
                    }),
                    Some(RdpOutputEvent::ConnectionFailure(error)) => {
                        let rejected = rejected_cert.lock().ok().and_then(|mut rejected| rejected.take());
                        if let Some(der) = rejected {
                            match certificate_event(&der, pinned) {
                                Ok(event) => events.event(event),
                                Err(message) => events.event(RemoteDesktopEvent::Error {
                                    message,
                                    retryable: false,
                                }),
                            }
                        }
                        let message = error.report().to_string();
                        let failure = rdp_connect_failure(&error);
                        let reason = match failure {
                            Some(failure) => failure_end_reason(failure),
                            // Another protocol than asked for: the server answers the same way
                            // every time.
                            None if matches!(error.kind(), ConnectorErrorKind::SecurityProtocolMismatch { .. }) => {
                                RemoteDesktopEndReason::ConfigurationError
                            }
                            None => classify_rdp_failure(&message),
                        };
                        events.event(RemoteDesktopEvent::Error {
                            message: message.clone(),
                            retryable: failure.is_none() && reason == RemoteDesktopEndReason::TransportError,
                        });
                        events.event(RemoteDesktopEvent::Ended { reason, failure, message: Some(message) });
                        break;
                    }
                    Some(RdpOutputEvent::Terminated(Err(error))) => {
                        events.event(RemoteDesktopEvent::Ended {
                            reason: RemoteDesktopEndReason::TransportError,
                            failure: None,
                            message: Some(error.to_string()),
                        });
                        break;
                    }
                    Some(RdpOutputEvent::Terminated(Ok(graceful))) => {
                        let failure = match &graceful {
                            GracefulDisconnectReason::ErrorInfo(info) => rdp_session_end_failure(*info),
                            _ => None,
                        };
                        let message = match graceful {
                            GracefulDisconnectReason::ErrorInfo(_) | GracefulDisconnectReason::Other(_) => {
                                Some(graceful.description())
                            }
                            GracefulDisconnectReason::UserInitiated | GracefulDisconnectReason::ServerInitiated => None,
                        };
                        events.event(RemoteDesktopEvent::Ended {
                            reason: failure.map_or(RemoteDesktopEndReason::ServerDisconnected, failure_end_reason),
                            failure,
                            message,
                        });
                        break;
                    }
                    None => {
                        events.event(RemoteDesktopEvent::Ended {
                            failure: None,
                            reason: RemoteDesktopEndReason::ServerDisconnected,
                            message: None,
                        });
                        break;
                    }
                    // RemoteApp, monitor layout, reconnect (never enabled here) and the
                    // like: nothing a full-desktop session shows.
                    Some(_) => {}
                }
            }
            command = commands.recv() => {
                match command {
                    Some(SessionCommand::Close) | None => {
                        rdp_input.request_close();
                        events.event(RemoteDesktopEvent::Ended {
                            failure: None,
                            reason: RemoteDesktopEndReason::ClosedByUser,
                            message: None,
                        });
                        break;
                    }
                    Some(SessionCommand::SetVisible(value)) => {
                        visible = value;
                        if visible {
                            publish_latest_frame(&events, &latest_frame);
                            frame_dirty = false;
                            last_frame_sent = tokio::time::Instant::now();
                        }
                    }
                    Some(command) => handle_rdp_command(command, &rdp_input, &mut input, &clipboard_state),
                }
            }
            _ = ticker.tick(), if visible && frame_dirty => {
                if last_frame_sent.elapsed() >= FRAME_INTERVAL {
                    publish_latest_frame(&events, &latest_frame);
                    frame_dirty = false;
                    last_frame_sent = tokio::time::Instant::now();
                }
            }
            _ = &mut client_run, if !client_done => {
                client_done = true;
            }
        }
    }
}

fn publish_latest_frame(events: &EventSender, latest: &Option<(Arc<Vec<u8>>, u32, u32)>) {
    if let Some((bgra, width, height)) = latest {
        events.frame_shared(Arc::clone(bgra), *width, *height);
    }
}

fn handle_rdp_command(
    command: SessionCommand,
    sender: &RdpInputSender,
    input: &mut RdpInputDatabase,
    clipboard_state: &Arc<Mutex<RdpClipboardState>>,
) {
    match command {
        SessionCommand::Key {
            code,
            down,
            extended,
        } => {
            let Ok(code) = u8::try_from(code) else { return };
            let operation = if down {
                Operation::KeyPressed(Scancode::from_u8(extended, code))
            } else {
                Operation::KeyReleased(Scancode::from_u8(extended, code))
            };
            send_rdp_fast_path(sender, input.apply([operation]));
        }
        SessionCommand::UnicodeText(text) => {
            let mut events = Vec::new();
            for unit in text.encode_utf16() {
                events.push(FastPathInputEvent::UnicodeKeyboardEvent(KeyboardFlags::empty(), unit));
                events.push(FastPathInputEvent::UnicodeKeyboardEvent(KeyboardFlags::RELEASE, unit));
            }
            send_rdp_fast_path(sender, events);
        }
        SessionCommand::Pointer { x, y, buttons } => {
            let mut operations = vec![Operation::MouseMove(MousePosition { x, y })];
            for (index, button) in [MouseButton::Left, MouseButton::Middle, MouseButton::Right]
                .into_iter()
                .enumerate()
            {
                let down = buttons & (1 << index) != 0;
                if down != input.is_mouse_button_pressed(button) {
                    operations.push(if down {
                        Operation::MouseButtonPressed(button)
                    } else {
                        Operation::MouseButtonReleased(button)
                    });
                }
            }
            send_rdp_fast_path(sender, input.apply(operations));
        }
        SessionCommand::Wheel {
            x,
            y,
            delta_x,
            delta_y,
        } => {
            let mut operations = vec![Operation::MouseMove(MousePosition { x, y })];
            if delta_y != 0 {
                operations.push(Operation::WheelRotations(WheelRotations {
                    is_vertical: true,
                    rotation_units: delta_y,
                }));
            }
            if delta_x != 0 {
                operations.push(Operation::WheelRotations(WheelRotations {
                    is_vertical: false,
                    rotation_units: delta_x,
                }));
            }
            send_rdp_fast_path(sender, input.apply(operations));
        }
        SessionCommand::Clipboard(text) => {
            if let Ok(mut state) = clipboard_state.lock() {
                state.local_text = text;
            }
            let _ = sender.send_clipboard(ClipboardMessage::SendInitiateCopy(vec![ClipboardFormat::new(
                ClipboardFormatId::CF_UNICODETEXT,
            )]));
        }
        SessionCommand::Resize {
            width,
            height,
            scale_factor,
            physical_width_mm,
            physical_height_mm,
        } => {
            let physical_size = physical_width_mm.zip(physical_height_mm);
            let _ = sender.try_send(RdpInputEvent::Resize {
                width,
                height,
                scale_factor,
                physical_size,
            });
        }
        SessionCommand::ReleaseAll => {
            send_rdp_fast_path(sender, input.release_all());
        }
        SessionCommand::Close | SessionCommand::SetVisible(_) => {}
    }
}

fn send_rdp_fast_path(
    sender: &RdpInputSender,
    events: impl IntoIterator<Item = FastPathInputEvent>,
) {
    let events: SmallVec<[FastPathInputEvent; 2]> = events.into_iter().collect();
    if !events.is_empty() {
        let _ = sender.try_send(RdpInputEvent::FastPath(events));
    }
}

/// What a connection failure is, where IronRDP carries it as a code.
fn rdp_connect_failure(error: &ConnectorError) -> Option<RemoteDesktopFailure> {
    use RemoteDesktopFailure as F;
    match error.kind() {
        ConnectorErrorKind::Negotiation(failure) => match failure.code() {
            FailureCode::SSL_NOT_ALLOWED_BY_SERVER => Some(F::StandardRdpSecurityOnly),
            FailureCode::SSL_CERT_NOT_ON_SERVER => Some(F::ServerCertificateMissing),
            FailureCode::SSL_WITH_USER_AUTH_REQUIRED_BY_SERVER => Some(F::ClientCertificateRequired),
            _ => None,
        },
        // The server answered the TLS and CredSSP the client asked for with
        // PROTOCOL_RDP.
        ConnectorErrorKind::SecurityProtocolMismatch { selected, .. } if selected.is_standard_rdp_security() => {
            Some(F::StandardRdpSecurityOnly)
        }
        ConnectorErrorKind::Credssp(error) => match error.nstatus {
            Some(status) => credssp_failure(status),
            None if error.error_type == sspi::ErrorKind::LogonDenied => Some(F::WrongCredentials),
            None => None,
        },
        // The Early User Authorization Result: the credentials are good, the
        // account may not log on remotely.
        ConnectorErrorKind::AccessDenied => Some(F::RemoteLogonDenied),
        _ => None,
    }
}

/// The NTSTATUS a server puts in its CredSSP error.
fn credssp_failure(status: NStatusCode) -> Option<RemoteDesktopFailure> {
    use RemoteDesktopFailure as F;
    // Not among sspi's constants.
    const ACCOUNT_EXPIRED: NStatusCode = NStatusCode(0xc000_0193);
    match status {
        NStatusCode::LOGON_FAILURE | NStatusCode::WRONG_PASSWORD | NStatusCode::NO_SUCH_USER => {
            Some(F::WrongCredentials)
        }
        NStatusCode::ACCOUNT_LOCKED_OUT => Some(F::AccountLockedOut),
        NStatusCode::ACCOUNT_DISABLED => Some(F::AccountDisabled),
        ACCOUNT_EXPIRED => Some(F::AccountExpired),
        NStatusCode::PASSWORD_EXPIRED | NStatusCode::PASSWORD_MUST_CHANGE => Some(F::PasswordExpired),
        NStatusCode::ACCOUNT_RESTRICTION | NStatusCode::INVALID_LOGON_HOURS | NStatusCode::INVALID_WORKSTATION => {
            Some(F::LogonRestricted)
        }
        NStatusCode::LOGON_TYPE_NOT_GRANTED | NStatusCode::LOGON_NOT_GRANTED => Some(F::RemoteLogonDenied),
        NStatusCode::SMARTCARD_LOGON_REQUIRED => Some(F::ClientCertificateRequired),
        _ => None,
    }
}

/// The server's Set Error Info code a session ended with.
fn rdp_session_end_failure(info: ErrorInfo) -> Option<RemoteDesktopFailure> {
    use ProtocolIndependentCode as C;
    use ProtocolIndependentLicensingCode as L;
    use RemoteDesktopFailure as F;
    match info {
        ErrorInfo::ProtocolIndependentCode(code) => match code {
            C::IdleTimeout => Some(F::IdleTimeout),
            C::LogonTimeout => Some(F::SessionTimeLimit),
            C::DisconnectedByOtherconnection => Some(F::ReplacedByOtherConnection),
            C::RpcInitiatedDisconnect | C::RpcInitiatedDisconnectByuser => Some(F::DisconnectedOnServer),
            C::RpcInitiatedLogoff => Some(F::LoggedOffByAdministrator),
            C::LogoffByUser => Some(F::LoggedOff),
            C::ServerShutdown => Some(F::ServerShutdown),
            C::ServerReboot => Some(F::ServerReboot),
            C::ServerDeniedConnection => Some(F::ServerDeniedConnection),
            C::ServerInsufficientPrivileges => Some(F::RemoteLogonDenied),
            C::ServerFreshCredentialsRequired => Some(F::FreshCredentialsRequired),
            _ => None,
        },
        // What the server's licences are, not a fault in the exchange itself
        // (`Internal`, `BadClientMsg`, `CantFinishProtocol`, ...).
        ErrorInfo::ProtocolIndependentLicensingCode(
            L::NoLicenseServer
            | L::NoLicense
            | L::BadClientLicense
            | L::HwidDoesntMatchLicense
            | L::CantUpgradeLicense
            | L::NoRemoteConnections,
        ) => Some(F::LicensingFailed),
        _ => None,
    }
}

fn failure_end_reason(failure: RemoteDesktopFailure) -> RemoteDesktopEndReason {
    use RemoteDesktopFailure as F;
    match failure {
        F::WrongCredentials
        | F::AccountLockedOut
        | F::AccountDisabled
        | F::AccountExpired
        | F::PasswordExpired
        | F::LogonRestricted
        | F::RemoteLogonDenied
        | F::FreshCredentialsRequired
        | F::PasswordRequired => RemoteDesktopEndReason::AuthenticationFailed,
        F::StandardRdpSecurityOnly
        | F::ServerCertificateMissing
        | F::ClientCertificateRequired
        | F::LicensingFailed
        | F::VncSecurityUnsupported => RemoteDesktopEndReason::ConfigurationError,
        F::IdleTimeout
        | F::SessionTimeLimit
        | F::ReplacedByOtherConnection
        | F::DisconnectedOnServer
        | F::LoggedOffByAdministrator
        | F::LoggedOff
        | F::ServerShutdown
        | F::ServerReboot
        | F::ServerDeniedConnection => RemoteDesktopEndReason::ServerDisconnected,
    }
}

fn classify_rdp_failure(message: &str) -> RemoteDesktopEndReason {
    let lower = message.to_ascii_lowercase();
    if lower.contains("credential") || lower.contains("logon") || lower.contains("authentication") {
        RemoteDesktopEndReason::AuthenticationFailed
    } else if lower.contains("certificate") {
        RemoteDesktopEndReason::CertificateRejected
    } else {
        RemoteDesktopEndReason::TransportError
    }
}

/// Decides on a certificate the platform does not trust, which IronRDP asks
/// about only once strict validation has failed: it passes when it is the one
/// [pinned]. Any other is kept in the slot returned, for the user to be asked
/// about once the connection has failed on it.
fn pinned_certificate(
    pinned: Option<[u8; 32]>,
) -> (ironrdp_tls::CertificateValidationCallback, Arc<Mutex<Option<Vec<u8>>>>) {
    let rejected: Arc<Mutex<Option<Vec<u8>>>> = Arc::default();
    let slot = Arc::clone(&rejected);
    let validate: ironrdp_tls::CertificateValidationCallback = Arc::new(move |der: &[u8], _endpoint: &str, _reason: &str| {
        let fingerprint: [u8; 32] = Sha256::digest(der).into();
        if pinned == Some(fingerprint) {
            return true;
        }
        if let Ok(mut slot) = slot.lock() {
            *slot = Some(der.to_vec());
        }
        false
    });
    (validate, rejected)
}

fn parse_sha256_fingerprint(value: &str) -> Result<[u8; 32], String> {
    let compact: String = value.chars().filter(|character| *character != ':').collect();
    if compact.len() != 64 || !compact.is_ascii() {
        return Err("RDP certificate fingerprint must contain 64 hexadecimal digits".to_owned());
    }
    let mut fingerprint = [0_u8; 32];
    for (index, byte) in fingerprint.iter_mut().enumerate() {
        *byte = u8::from_str_radix(&compact[index * 2..index * 2 + 2], 16)
            .map_err(|_| "RDP certificate fingerprint is not hexadecimal".to_owned())?;
    }
    Ok(fingerprint)
}

fn format_sha256(fingerprint: &[u8; 32]) -> String {
    fingerprint
        .iter()
        .map(|byte| format!("{byte:02X}"))
        .collect::<Vec<_>>()
        .join(":")
}

fn certificate_event(
    der: &[u8],
    previous_sha256: Option<[u8; 32]>,
) -> Result<RemoteDesktopEvent, String> {
    use x509_cert::der::Decode as _;

    let certificate = x509_cert::Certificate::from_der(der)
        .map_err(|error| format!("RDP certificate could not be decoded: {error}"))?;
    let fingerprint: [u8; 32] = Sha256::digest(der).into();
    let tbs = certificate.tbs_certificate();
    Ok(RemoteDesktopEvent::CertificateRequest {
        sha256: format_sha256(&fingerprint),
        subject: tbs.subject().to_string(),
        issuer: tbs.issuer().to_string(),
        valid_from: tbs.validity().not_before.to_string(),
        valid_to: tbs.validity().not_after.to_string(),
        previous_sha256: previous_sha256.as_ref().map(format_sha256),
    })
}

fn rdp_pixels_to_bgra(pixels: &[u32]) -> Vec<u8> {
    let mut bgra = Vec::with_capacity(pixels.len().saturating_mul(4));
    for pixel in pixels {
        bgra.push((pixel & 0xff) as u8);
        bgra.push(((pixel >> 8) & 0xff) as u8);
        bgra.push(((pixel >> 16) & 0xff) as u8);
        bgra.push(0xff);
    }
    bgra
}

#[derive(Debug, Default)]
#[flutter_rust_bridge::frb(ignore)]
struct RdpClipboardState {
    local_text: String,
    input: Option<RdpInputSender>,
}

#[derive(Debug)]
struct RdpClipboardBackend {
    state: Arc<Mutex<RdpClipboardState>>,
    events: EventSender,
}

impl_as_any!(RdpClipboardBackend);

impl CliprdrBackend for RdpClipboardBackend {
    fn temporary_directory(&self) -> &str {
        ".serverbox-cliprdr"
    }

    fn client_capabilities(&self) -> ClipboardGeneralCapabilityFlags {
        ClipboardGeneralCapabilityFlags::empty()
    }

    fn on_ready(&mut self) {}

    fn on_request_format_list(&mut self) {}

    fn on_process_negotiated_capabilities(&mut self, _: ClipboardGeneralCapabilityFlags) {}

    fn on_remote_copy(&mut self, formats: &[ClipboardFormat]) {
        if formats.iter().any(|format| format.id() == ClipboardFormatId::CF_UNICODETEXT) {
            if let Ok(state) = self.state.lock() {
                if let Some(input) = &state.input {
                    let _ = input.send_clipboard(ClipboardMessage::SendInitiatePaste(
                        ClipboardFormatId::CF_UNICODETEXT,
                    ));
                }
            }
        }
    }

    fn on_format_data_request(&mut self, request: FormatDataRequest) {
        let response = if request.format == ClipboardFormatId::CF_UNICODETEXT {
            self.state
                .lock()
                .map(|state| OwnedFormatDataResponse::new_unicode_string(&state.local_text))
                .unwrap_or_else(|_| OwnedFormatDataResponse::new_error())
        } else {
            OwnedFormatDataResponse::new_error()
        };
        if let Ok(state) = self.state.lock() {
            if let Some(input) = &state.input {
                let _ = input.send_clipboard(ClipboardMessage::SendFormatData(response));
            }
        }
    }

    fn on_format_data_response(&mut self, response: FormatDataResponse<'_>) {
        if let Ok(text) = response.to_unicode_string() {
            self.events.event(RemoteDesktopEvent::ClipboardText { text });
        }
    }

    fn on_file_contents_request(&mut self, _: FileContentsRequest) {}

    fn on_file_contents_response(&mut self, _: FileContentsResponse<'_>) {}

    fn on_lock(&mut self, _: LockDataId) {}

    fn on_unlock(&mut self, _: LockDataId) {}
}

async fn run_vnc(
    params: VncSessionParams,
    commands: Arc<CommandQueue>,
    events: EventSender,
) {
    const CONNECT_TIMEOUT: Duration = Duration::from_secs(10);
    const HANDSHAKE_TIMEOUT: Duration = Duration::from_secs(15);
    events.event(RemoteDesktopEvent::ConnectionState {
        state: RemoteDesktopConnectionState::Connecting,
        attempt: 0,
    });
    let endpoint = format_endpoint(&params.connect_host, params.connect_port);
    let mut pending_commands = VecDeque::new();
    let connect = TcpStream::connect(endpoint.as_str());
    tokio::pin!(connect);
    let connect_timeout = tokio::time::sleep(CONNECT_TIMEOUT);
    tokio::pin!(connect_timeout);
    let stream = loop {
        tokio::select! {
            result = &mut connect => {
                match result {
                    Ok(stream) => break stream,
                    Err(error) => {
                        finish_vnc_error(&events, error.to_string(), true, None);
                        return;
                    }
                }
            }
            _ = &mut connect_timeout => {
                finish_vnc_error(&events, "VNC TCP connection timed out".to_owned(), true, None);
                return;
            }
            command = commands.recv() => match command {
                Some(SessionCommand::Close) | None => {
                    events.event(RemoteDesktopEvent::Ended {
                        failure: None,
                        reason: RemoteDesktopEndReason::ClosedByUser,
                        message: None,
                    });
                    return;
                }
                Some(command) => pending_commands.push_back(command),
            }
        }
    };
    let mut stream = stream;
    if let Some(token) = params.access_token.as_deref() {
        use tokio::io::AsyncWriteExt;
        if let Err(error) = stream.write_all(token).await {
            finish_vnc_error(&events, error.to_string(), true, None);
            return;
        }
    }
    // Keyed by its first eight bytes only, as every classic VNC client does;
    // said here rather than left to the library's own key derivation.
    let password = params
        .password
        .as_deref()
        .map(sbm_parser::desktop::vnc_auth_password)
        .unwrap_or_default()
        .to_owned();
    let shared = params.shared;
    let handshake = async move {
        let state = VncConnector::new(stream)
            .set_auth_method(async move { Ok(password) })
            .add_encoding(VncEncoding::Tight)
            .add_encoding(VncEncoding::Zrle)
            .add_encoding(VncEncoding::CopyRect)
            .add_encoding(VncEncoding::Raw)
            .add_encoding(VncEncoding::CursorPseudo)
            .add_encoding(VncEncoding::DesktopSizePseudo)
            .allow_shared(shared)
            .set_pixel_format(PixelFormat::bgra())
            .build()
            .map_err(|error| (error.to_string(), false, None))?;
        let state = state.try_start().await.map_err(|error| {
            let failure = vnc_failure(&error);
            (error.to_string(), failure.is_none(), failure)
        })?;
        state.finish().map_err(|error| (error.to_string(), false, None))
    };
    tokio::pin!(handshake);
    let handshake_timeout = tokio::time::sleep(HANDSHAKE_TIMEOUT);
    tokio::pin!(handshake_timeout);
    let client = loop {
        tokio::select! {
            result = &mut handshake => match result {
                Ok(client) => break client,
                Err((message, retryable, failure)) => {
                    finish_vnc_error(&events, message, retryable, failure);
                    return;
                }
            },
            command = commands.recv() => match command {
                Some(SessionCommand::Close) | None => {
                    events.event(RemoteDesktopEvent::Ended {
                        failure: None,
                        reason: RemoteDesktopEndReason::ClosedByUser,
                        message: None,
                    });
                    return;
                }
                Some(command) => pending_commands.push_back(command),
            },
            _ = &mut handshake_timeout => {
                finish_vnc_error(&events, "VNC handshake timed out".to_owned(), true, None);
                return;
            }
        }
    };

    events.event(RemoteDesktopEvent::ConnectionState {
        state: RemoteDesktopConnectionState::Connected,
        attempt: 0,
    });
    let mut framebuffer = Framebuffer::default();
    let mut pressed_keys = HashSet::new();
    let mut visible = true;
    let mut dirty = false;
    let mut last_frame_sent = tokio::time::Instant::now() - FRAME_INTERVAL;
    let mut ticker = tokio::time::interval(Duration::from_millis(5));
    ticker.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);

    while let Some(command) = pending_commands.pop_front() {
        match command {
            SessionCommand::Close => {
                let _ = client.close().await;
                events.event(RemoteDesktopEvent::Ended {
                    failure: None,
                    reason: RemoteDesktopEndReason::ClosedByUser,
                    message: None,
                });
                return;
            }
            SessionCommand::SetVisible(value) => visible = value,
            command => handle_vnc_command(command, &client, &events, &mut pressed_keys).await,
        }
    }

    'session: loop {
        while let Some(command) = commands.try_recv() {
            match command {
                SessionCommand::Close => {
                    let _ = client.close().await;
                    events.event(RemoteDesktopEvent::Ended {
                        failure: None,
                        reason: RemoteDesktopEndReason::ClosedByUser,
                        message: None,
                    });
                    break 'session;
                }
                SessionCommand::SetVisible(value) => {
                    visible = value;
                    if visible {
                        let _ = client.input(X11Event::FullRefresh).await;
                        if framebuffer.is_ready() {
                            events.frame(framebuffer.data.clone(), framebuffer.width, framebuffer.height);
                            dirty = false;
                            last_frame_sent = tokio::time::Instant::now();
                        }
                    }
                }
                command => handle_vnc_command(command, &client, &events, &mut pressed_keys).await,
            }
        }

        loop {
            match client.poll_event().await {
                Ok(Some(event)) => match framebuffer.apply_vnc_event(event, &events) {
                    Ok(changed) => dirty |= changed,
                    Err(message) => events.event(RemoteDesktopEvent::Error {
                        message,
                        retryable: false,
                    }),
                },
                Ok(None) => break,
                Err(error) => {
                    finish_vnc_error(&events, error.to_string(), true, None);
                    break 'session;
                }
            }
        }

        if visible && dirty && last_frame_sent.elapsed() >= FRAME_INTERVAL {
            events.frame(framebuffer.data.clone(), framebuffer.width, framebuffer.height);
            dirty = false;
            last_frame_sent = tokio::time::Instant::now();
        }
        let _ = client.input(X11Event::Refresh).await;
        ticker.tick().await;
    }
}

async fn handle_vnc_command(
    command: SessionCommand,
    client: &vnc::VncClient,
    events: &EventSender,
    pressed_keys: &mut HashSet<u32>,
) {
    let input = match command {
        SessionCommand::Key { code, down, .. } => {
            if down {
                pressed_keys.insert(code);
            } else {
                pressed_keys.remove(&code);
            }
            Some(X11Event::KeyEvent(ClientKeyEvent { keycode: code, down }))
        }
        SessionCommand::UnicodeText(text) => {
            for character in text.chars() {
                let keycode = character as u32;
                let _ = client.input(X11Event::KeyEvent(ClientKeyEvent { keycode, down: true })).await;
                let _ = client.input(X11Event::KeyEvent(ClientKeyEvent { keycode, down: false })).await;
            }
            None
        }
        SessionCommand::Pointer { x, y, buttons } => Some(X11Event::PointerEvent(ClientMouseEvent {
            position_x: x,
            position_y: y,
            bottons: buttons,
        })),
        SessionCommand::Wheel {
            x,
            y,
            delta_x,
            delta_y,
        } => {
            send_vnc_wheel(client, x, y, delta_x, delta_y).await;
            None
        }
        SessionCommand::Clipboard(text) => {
            if text.chars().any(|character| u32::from(character) > 0xff) {
                events.event(RemoteDesktopEvent::Error {
                    message: "VNC clipboard only supports Latin-1 text".to_owned(),
                    retryable: false,
                });
                None
            } else {
                Some(X11Event::CopyText(text))
            }
        }
        SessionCommand::ReleaseAll => {
            for code in pressed_keys.drain() {
                let _ = client
                    .input(X11Event::KeyEvent(ClientKeyEvent { keycode: code, down: false }))
                    .await;
            }
            None
        }
        SessionCommand::Resize { .. } | SessionCommand::Close | SessionCommand::SetVisible(_) => None,
    };
    if let Some(input) = input {
        if let Err(error) = client.input(input).await {
            events.event(RemoteDesktopEvent::Error {
                message: error.to_string(),
                retryable: true,
            });
        }
    }
}

async fn send_vnc_wheel(client: &vnc::VncClient, x: u16, y: u16, delta_x: i16, delta_y: i16) {
    async fn pulse(client: &vnc::VncClient, x: u16, y: u16, button: u8, count: u16) {
        for _ in 0..count.min(32) {
            let _ = client.input(X11Event::PointerEvent(ClientMouseEvent {
                position_x: x,
                position_y: y,
                bottons: button,
            })).await;
            let _ = client.input(X11Event::PointerEvent(ClientMouseEvent {
                position_x: x,
                position_y: y,
                bottons: 0,
            })).await;
        }
    }
    if delta_y != 0 {
        pulse(client, x, y, if delta_y > 0 { 8 } else { 16 }, delta_y.unsigned_abs()).await;
    }
    if delta_x != 0 {
        pulse(client, x, y, if delta_x > 0 { 32 } else { 64 }, delta_x.unsigned_abs()).await;
    }
}

/// What a VNC handshake failure is, where vnc-rs says so.
fn vnc_failure(error: &vnc::VncError) -> Option<RemoteDesktopFailure> {
    match error {
        vnc::VncError::WrongPassword => Some(RemoteDesktopFailure::WrongCredentials),
        vnc::VncError::NoPassword => Some(RemoteDesktopFailure::PasswordRequired),
        // Types vnc-rs knows but cannot do (VeNCrypt, RA2, TLS), which it
        // reports as text. One it does not know, such as Apple Remote
        // Desktop's 30, it drops; a server offering only those ends as a
        // `ConnectError` that says nothing more.
        vnc::VncError::General(message) if message == VNC_SECURITY_UNIMPLEMENTED => {
            Some(RemoteDesktopFailure::VncSecurityUnsupported)
        }
        _ => None,
    }
}

/// vnc-rs 0.6's message for a server offering no type but VNC password or none.
const VNC_SECURITY_UNIMPLEMENTED: &str = "Security type apart from Vnc Auth has not been implemented";

fn finish_vnc_error(events: &EventSender, message: String, retryable: bool, failure: Option<RemoteDesktopFailure>) {
    let lower = message.to_ascii_lowercase();
    let reason = if let Some(failure) = failure {
        failure_end_reason(failure)
    } else if lower.contains("password") || lower.contains("auth") {
        RemoteDesktopEndReason::AuthenticationFailed
    } else if retryable {
        RemoteDesktopEndReason::TransportError
    } else {
        RemoteDesktopEndReason::ConfigurationError
    };
    // Only the link is worth connecting again for: a server that refused this
    // password answers the same way to the next attempt, and retrying it is
    // three more failed sign-ins against the same account. `run_rdp` decides
    // this the same way, and `RemoteDesktopFailure` says why.
    let retryable = retryable && reason == RemoteDesktopEndReason::TransportError;
    events.event(RemoteDesktopEvent::Error {
        message: message.clone(),
        retryable,
    });
    events.event(RemoteDesktopEvent::Ended {
        reason,
        failure,
        message: Some(message),
    });
}

fn format_endpoint(host: &str, port: u16) -> String {
    if host.parse::<std::net::Ipv6Addr>().is_ok() {
        format!("[{host}]:{port}")
    } else {
        format!("{host}:{port}")
    }
}

#[derive(Default)]
#[flutter_rust_bridge::frb(ignore)]
struct Framebuffer {
    width: u32,
    height: u32,
    data: Vec<u8>,
}

impl Framebuffer {
    fn is_ready(&self) -> bool {
        self.width > 0 && self.height > 0 && !self.data.is_empty()
    }

    fn resize(&mut self, width: u32, height: u32) -> Result<(), String> {
        validate_size(width, height)?;
        let len = frame_len(width, height)?;
        self.width = width;
        self.height = height;
        self.data.clear();
        self.data.resize(len, 0);
        Ok(())
    }

    fn apply_vnc_event(&mut self, event: VncEvent, events: &EventSender) -> Result<bool, String> {
        match event {
            VncEvent::SetResolution(screen) => {
                self.resize(u32::from(screen.width), u32::from(screen.height))?;
                events.event(RemoteDesktopEvent::Resolution {
                    width: self.width,
                    height: self.height,
                });
                Ok(true)
            }
            VncEvent::RawImage(rect, data) => {
                self.draw_bgra(rect, &data)?;
                Ok(true)
            }
            VncEvent::Copy(destination, source) => {
                self.copy_rect(destination, source)?;
                Ok(true)
            }
            VncEvent::JpegImage(rect, data) => {
                self.draw_jpeg(rect, &data)?;
                Ok(true)
            }
            VncEvent::SetCursor(rect, data) => {
                events.event(RemoteDesktopEvent::CursorBitmap {
                    rgba: bgra_to_rgba(&data),
                    width: u32::from(rect.width),
                    height: u32::from(rect.height),
                    hotspot_x: u32::from(rect.x),
                    hotspot_y: u32::from(rect.y),
                });
                Ok(false)
            }
            VncEvent::Text(text) => {
                events.event(RemoteDesktopEvent::ClipboardText { text });
                Ok(false)
            }
            VncEvent::Error(message) => Err(message),
            VncEvent::Bell | VncEvent::SetPixelFormat(_) => Ok(false),
            _ => Ok(false),
        }
    }

    fn draw_bgra(&mut self, rect: Rect, pixels: &[u8]) -> Result<(), String> {
        self.ensure_rect(rect)?;
        let row_len = usize::from(rect.width).checked_mul(4).ok_or("rectangle row is too wide")?;
        let expected = row_len
            .checked_mul(usize::from(rect.height))
            .ok_or("rectangle is too large")?;
        if pixels.len() != expected {
            return Err(format!("invalid raw rectangle length: expected {expected}, got {}", pixels.len()));
        }
        for row in 0..usize::from(rect.height) {
            let source = row * row_len;
            let destination = ((usize::from(rect.y) + row) * self.width as usize + usize::from(rect.x)) * 4;
            self.data[destination..destination + row_len]
                .copy_from_slice(&pixels[source..source + row_len]);
            for alpha in (destination + 3..destination + row_len).step_by(4) {
                self.data[alpha] = 0xff;
            }
        }
        Ok(())
    }

    fn copy_rect(&mut self, destination: Rect, source: Rect) -> Result<(), String> {
        self.ensure_rect(destination)?;
        self.ensure_rect(source)?;
        if destination.width != source.width || destination.height != source.height {
            return Err("CopyRect source and destination sizes differ".to_owned());
        }
        let row_len = usize::from(source.width) * 4;
        let mut copied = vec![0; row_len * usize::from(source.height)];
        for row in 0..usize::from(source.height) {
            let start = ((usize::from(source.y) + row) * self.width as usize + usize::from(source.x)) * 4;
            copied[row * row_len..(row + 1) * row_len]
                .copy_from_slice(&self.data[start..start + row_len]);
        }
        for row in 0..usize::from(destination.height) {
            let start = ((usize::from(destination.y) + row) * self.width as usize + usize::from(destination.x)) * 4;
            self.data[start..start + row_len]
                .copy_from_slice(&copied[row * row_len..(row + 1) * row_len]);
        }
        Ok(())
    }

    fn draw_jpeg(&mut self, rect: Rect, encoded: &[u8]) -> Result<(), String> {
        self.ensure_rect(rect)?;
        let mut decoder = jpeg_decoder::Decoder::new(Cursor::new(encoded));
        let decoded = decoder.decode().map_err(|error| format!("Tight JPEG decode failed: {error}"))?;
        let info = decoder.info().ok_or("Tight JPEG has no image metadata")?;
        if info.width != rect.width || info.height != rect.height {
            return Err("Tight JPEG dimensions do not match its rectangle".to_owned());
        }
        let mut bgra = Vec::with_capacity(usize::from(rect.width) * usize::from(rect.height) * 4);
        match info.pixel_format {
            JpegPixelFormat::RGB24 => {
                for pixel in decoded.as_chunks::<3>().0 {
                    bgra.extend_from_slice(&[pixel[2], pixel[1], pixel[0], 0xff]);
                }
            }
            JpegPixelFormat::L8 => {
                for value in decoded {
                    bgra.extend_from_slice(&[value, value, value, 0xff]);
                }
            }
            JpegPixelFormat::CMYK32 => {
                for pixel in decoded.as_chunks::<4>().0 {
                    let convert = |component: u8, black: u8| {
                        255_u16.saturating_sub(u16::from(component).saturating_add(u16::from(black)).min(255)) as u8
                    };
                    bgra.extend_from_slice(&[
                        convert(pixel[2], pixel[3]),
                        convert(pixel[1], pixel[3]),
                        convert(pixel[0], pixel[3]),
                        0xff,
                    ]);
                }
            }
            _ => return Err("unsupported Tight JPEG pixel format".to_owned()),
        }
        self.draw_bgra(rect, &bgra)
    }

    fn ensure_rect(&self, rect: Rect) -> Result<(), String> {
        if !self.is_ready() {
            return Err("framebuffer size is not initialized".to_owned());
        }
        let right = u32::from(rect.x).saturating_add(u32::from(rect.width));
        let bottom = u32::from(rect.y).saturating_add(u32::from(rect.height));
        if rect.width == 0 || rect.height == 0 || right > self.width || bottom > self.height {
            return Err("rectangle is outside the framebuffer".to_owned());
        }
        Ok(())
    }
}

fn frame_len(width: u32, height: u32) -> Result<usize, String> {
    usize::try_from(width)
        .ok()
        .and_then(|width| usize::try_from(height).ok().and_then(|height| width.checked_mul(height)))
        .and_then(|pixels| pixels.checked_mul(4))
        .ok_or_else(|| "framebuffer size overflows memory limits".to_owned())
}

fn bgra_to_rgba(data: &[u8]) -> Vec<u8> {
    let mut rgba = Vec::with_capacity(data.len());
    for pixel in data.as_chunks::<4>().0 {
        rgba.extend_from_slice(&[pixel[2], pixel[1], pixel[0], pixel[3]]);
    }
    rgba
}

#[cfg(test)]
mod tests {
    use super::*;
    use ironrdp::pdu::nego::SecurityProtocol;

    fn rect(x: u16, y: u16, width: u16, height: u16) -> Rect {
        Rect { x, y, width, height }
    }

    fn pointer(x: u16, buttons: u8) -> SessionCommand {
        SessionCommand::Pointer { x, y: 0, buttons }
    }

    /// The queue's contents, as the pointer and wheel commands in it.
    fn drain(queue: &CommandQueue) -> Vec<String> {
        let mut out = Vec::new();
        while let Some(command) = queue.try_recv() {
            out.push(match command {
                SessionCommand::Pointer { x, buttons, .. } => format!("p{x}:{buttons}"),
                SessionCommand::Wheel { delta_y, .. } => format!("w{delta_y}"),
                SessionCommand::Key { code, .. } => format!("k{code}"),
                other => format!("{other:?}"),
            });
        }
        out
    }

    /// A queue at capacity with plain moves, no button held.
    fn full_of_moves() -> Arc<CommandQueue> {
        let queue = CommandQueue::new();
        for x in 0..CHANNEL_CAPACITY as u16 {
            queue.send(pointer(x, 0)).unwrap();
        }
        queue
    }

    #[test]
    fn only_the_pinned_certificate_passes_and_any_other_is_kept_to_ask_about() {
        let der = b"a certificate".as_slice();
        let pin: [u8; 32] = Sha256::digest(der).into();

        let (validate, rejected) = pinned_certificate(Some(pin));
        assert!(validate(der, "host:3389", "UnknownIssuer"));
        assert!(rejected.lock().unwrap().is_none());

        assert!(!validate(b"another one", "host:3389", "UnknownIssuer"));
        assert_eq!(rejected.lock().unwrap().as_deref(), Some(b"another one".as_slice()));

        let (validate, rejected) = pinned_certificate(None);
        assert!(!validate(der, "host:3389", "UnknownIssuer"), "nothing pinned, nothing passes");
        assert_eq!(rejected.lock().unwrap().as_deref(), Some(der));
    }

    fn connector_error(kind: ConnectorErrorKind) -> ConnectorError {
        ConnectorError::new("test", kind)
    }

    // #1835: xrdp with `security_layer=rdp`, or `negotiate` without a usable
    // certificate.
    #[test]
    fn a_server_offering_only_standard_rdp_security_is_named() {
        let selected = connector_error(ConnectorErrorKind::SecurityProtocolMismatch {
            requested: SecurityProtocol::SSL | SecurityProtocol::HYBRID | SecurityProtocol::HYBRID_EX,
            selected: SecurityProtocol::empty(),
        });
        assert_eq!(rdp_connect_failure(&selected), Some(RemoteDesktopFailure::StandardRdpSecurityOnly));
        let refused = connector_error(ConnectorErrorKind::Negotiation(FailureCode::SSL_NOT_ALLOWED_BY_SERVER.into()));
        assert_eq!(rdp_connect_failure(&refused), Some(RemoteDesktopFailure::StandardRdpSecurityOnly));
        assert_eq!(failure_end_reason(RemoteDesktopFailure::StandardRdpSecurityOnly), RemoteDesktopEndReason::ConfigurationError);
        assert_eq!(rdp_connect_failure(&connector_error(ConnectorErrorKind::Reason("other".to_owned()))), None);
    }

    #[test]
    fn a_credssp_status_is_named_and_asks_for_credentials() {
        let credssp = |status| {
            connector_error(ConnectorErrorKind::Credssp(sspi::Error::new_with_nstatus(
                sspi::ErrorKind::InternalError,
                "test",
                NStatusCode(status),
            )))
        };
        for (status, failure) in [
            (0xc000_006d, RemoteDesktopFailure::WrongCredentials),
            (0xc000_0234, RemoteDesktopFailure::AccountLockedOut),
            (0xc000_0072, RemoteDesktopFailure::AccountDisabled),
            (0xc000_0193, RemoteDesktopFailure::AccountExpired),
            (0xc000_0224, RemoteDesktopFailure::PasswordExpired),
            (0xc000_006e, RemoteDesktopFailure::LogonRestricted),
            (0xc000_015b, RemoteDesktopFailure::RemoteLogonDenied),
            (0xc000_0155, RemoteDesktopFailure::RemoteLogonDenied),
        ] {
            assert_eq!(rdp_connect_failure(&credssp(status)), Some(failure), "{status:#x}");
            assert_eq!(failure_end_reason(failure), RemoteDesktopEndReason::AuthenticationFailed);
        }
        // Not the password: a smart card, which is not supported.
        assert_eq!(
            rdp_connect_failure(&credssp(0xc000_02fa)),
            Some(RemoteDesktopFailure::ClientCertificateRequired),
        );
        assert_eq!(rdp_connect_failure(&credssp(0xc000_00b5)), None);
        assert_eq!(
            rdp_connect_failure(&connector_error(ConnectorErrorKind::AccessDenied)),
            Some(RemoteDesktopFailure::RemoteLogonDenied),
        );
    }

    // Each of these used to end as a plain disconnect and be retried: a
    // session taken over by another connection took it back.
    #[test]
    fn a_session_ended_by_the_server_says_why() {
        use ProtocolIndependentCode as C;
        for (code, failure) in [
            (C::IdleTimeout, RemoteDesktopFailure::IdleTimeout),
            (C::DisconnectedByOtherconnection, RemoteDesktopFailure::ReplacedByOtherConnection),
            (C::LogoffByUser, RemoteDesktopFailure::LoggedOff),
            (C::ServerReboot, RemoteDesktopFailure::ServerReboot),
        ] {
            assert_eq!(rdp_session_end_failure(ErrorInfo::ProtocolIndependentCode(code)), Some(failure));
        }
        assert_eq!(rdp_session_end_failure(ErrorInfo::ProtocolIndependentCode(C::OutOfMemory)), None);
        assert_eq!(
            rdp_session_end_failure(ErrorInfo::ProtocolIndependentLicensingCode(
                ProtocolIndependentLicensingCode::NoLicense,
            )),
            Some(RemoteDesktopFailure::LicensingFailed),
        );
        // A fault in the licensing exchange says nothing about the licences.
        assert_eq!(
            rdp_session_end_failure(ErrorInfo::ProtocolIndependentLicensingCode(
                ProtocolIndependentLicensingCode::Internal,
            )),
            None,
        );
    }

    #[test]
    fn a_vnc_server_without_a_supported_security_type_is_named() {
        assert_eq!(
            vnc_failure(&vnc::VncError::General(VNC_SECURITY_UNIMPLEMENTED.to_owned())),
            Some(RemoteDesktopFailure::VncSecurityUnsupported),
        );
        assert_eq!(vnc_failure(&vnc::VncError::NoPassword), Some(RemoteDesktopFailure::PasswordRequired));
        assert_eq!(vnc_failure(&vnc::VncError::General("Authentication failure".to_owned())), None);
    }

    #[test]
    fn a_full_queue_folds_moves_into_the_last_move() {
        let queue = full_of_moves();
        queue.send(pointer(500, 0)).unwrap();
        let out = drain(&queue);
        assert_eq!(out.len(), CHANNEL_CAPACITY);
        assert_eq!(out.last().unwrap(), "p500:0");
    }

    // A release replaced or dropped leaves the remote button held, and every
    // later touch drags.
    #[test]
    fn a_full_queue_keeps_every_press_and_release() {
        let queue = full_of_moves();
        queue.send(pointer(100, 1)).unwrap();
        queue.send(pointer(110, 1)).unwrap();
        queue.send(pointer(120, 1)).unwrap();
        queue.send(pointer(120, 0)).unwrap();
        queue
            .send(SessionCommand::Wheel {
                x: 0,
                y: 0,
                delta_x: 0,
                delta_y: 3,
            })
            .unwrap();
        queue
            .send(SessionCommand::Key {
                code: 30,
                down: true,
                extended: false,
            })
            .unwrap();
        let out = drain(&queue);
        let tail: Vec<_> = out[CHANNEL_CAPACITY..].iter().map(String::as_str).collect();
        // The press stays where it was made; the drag's moves fold together.
        assert_eq!(tail, ["p100:1", "p120:1", "p120:0", "w3", "k30"]);
    }

    #[test]
    fn a_full_queue_sums_scrolling() {
        let queue = full_of_moves();
        for _ in 0..3 {
            queue
                .send(SessionCommand::Wheel {
                    x: 0,
                    y: 0,
                    delta_x: 0,
                    delta_y: 2,
                })
                .unwrap();
        }
        let out = drain(&queue);
        assert_eq!(out.len(), CHANNEL_CAPACITY + 1);
        assert_eq!(out.last().unwrap(), "w6");
    }

    fn wheel(delta_y: i16) -> SessionCommand {
        SessionCommand::Wheel {
            x: 0,
            y: 0,
            delta_x: 0,
            delta_y,
        }
    }

    // Summed into the first, the second scroll would happen before the key.
    #[test]
    fn a_full_queue_does_not_fold_past_a_key() {
        let queue = full_of_moves();
        queue.send(wheel(2)).unwrap();
        queue
            .send(SessionCommand::Key {
                code: 29,
                down: true,
                extended: false,
            })
            .unwrap();
        queue.send(wheel(3)).unwrap();
        queue.send(pointer(700, 0)).unwrap();
        let out = drain(&queue);
        let tail: Vec<_> = out[CHANNEL_CAPACITY..].iter().map(String::as_str).collect();
        assert_eq!(tail, ["w2", "k29", "w3", "p700:0"]);
    }

    #[test]
    fn a_stalled_queue_stops_growing() {
        let queue = full_of_moves();
        let key = |code| SessionCommand::Key {
            code,
            down: true,
            extended: false,
        };
        for code in 0..(COMMAND_QUEUE_LIMIT - CHANNEL_CAPACITY) as u32 {
            queue.send(key(code)).unwrap();
        }
        assert!(queue.send(key(0)).is_err());
        assert_eq!(drain(&queue).len(), COMMAND_QUEUE_LIMIT);
    }

    #[test]
    fn close_on_a_full_queue_clears_it() {
        let queue = full_of_moves();
        queue.send(SessionCommand::Close).unwrap();
        assert_eq!(drain(&queue), ["Close"]);
    }

    #[test]
    fn rdp_pixels_are_converted_to_bgra() {
        assert_eq!(rdp_pixels_to_bgra(&[0x0011_2233]), vec![0x33, 0x22, 0x11, 0xff]);
    }

    #[test]
    fn raw_and_copy_rect_compose_a_complete_frame() {
        let mut framebuffer = Framebuffer::default();
        framebuffer.resize(3, 2).unwrap();
        framebuffer
            .draw_bgra(rect(0, 0, 2, 1), &[1, 2, 3, 4, 5, 6, 7, 8])
            .unwrap();
        framebuffer.copy_rect(rect(1, 1, 2, 1), rect(0, 0, 2, 1)).unwrap();
        assert_eq!(&framebuffer.data[16..24], &[1, 2, 3, 0xff, 5, 6, 7, 0xff]);
    }

    #[test]
    fn overlapping_copy_rect_uses_a_snapshot() {
        let mut framebuffer = Framebuffer::default();
        framebuffer.resize(3, 1).unwrap();
        framebuffer
            .draw_bgra(
                rect(0, 0, 3, 1),
                &[1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0],
            )
            .unwrap();
        framebuffer.copy_rect(rect(1, 0, 2, 1), rect(0, 0, 2, 1)).unwrap();
        assert_eq!(framebuffer.data[0], 1);
        assert_eq!(framebuffer.data[4], 1);
        assert_eq!(framebuffer.data[8], 2);
    }

    #[test]
    fn rectangles_are_bounds_checked() {
        let mut framebuffer = Framebuffer::default();
        framebuffer.resize(2, 2).unwrap();
        assert!(framebuffer.draw_bgra(rect(1, 1, 2, 1), &[0; 8]).is_err());
    }

    #[test]
    fn framebuffer_size_is_limited_by_total_bytes() {
        assert!(validate_size(8192, 8192).is_err());
        assert!(validate_size(4096, 4096).is_ok());
    }

    /// The tunnel's token is the first thing on the wire, before anything the
    /// server sends is waited for: the local tunnel carries nothing until it
    /// has it.
    #[test]
    fn vnc_writes_the_access_token_first() {
        use std::io::Read;
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        let token: Vec<u8> = (0..32u8).map(|b| b.wrapping_mul(7)).collect();
        let handle = RemoteDesktopSessionHandle::start_vnc(VncSessionParams {
            connect_host: "127.0.0.1".to_owned(),
            connect_port: port,
            access_token: Some(token.clone()),
            password: None,
            shared: true,
        })
        .unwrap();
        let (mut socket, _) = listener.accept().unwrap();
        socket
            .set_read_timeout(Some(Duration::from_secs(5)))
            .unwrap();
        let mut got = vec![0u8; token.len()];
        socket.read_exact(&mut got).unwrap();
        assert_eq!(got, token);
        handle.close();
    }

    /// RDP's token too, ahead of the X.224 connection request IronRDP sends
    /// first — through its `with_tcp_preamble`.
    #[test]
    fn rdp_writes_the_access_token_first() {
        use std::io::Read;
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        let token: Vec<u8> = (0..32u8).map(|b| b.wrapping_add(101)).collect();
        let handle = RemoteDesktopSessionHandle::start_rdp(RdpSessionParams {
            connect_host: "127.0.0.1".to_owned(),
            connect_port: port,
            access_token: Some(token.clone()),
            server_name: "desktop".to_owned(),
            server_port: 3389,
            username: "u".to_owned(),
            password: "p".to_owned(),
            domain: None,
            trusted_cert_sha256: None,
            width: 800,
            height: 600,
            scale_factor: 100,
        })
        .unwrap();
        let (mut socket, _) = listener.accept().unwrap();
        socket
            .set_read_timeout(Some(Duration::from_secs(5)))
            .unwrap();
        let mut got = vec![0u8; token.len()];
        socket.read_exact(&mut got).unwrap();
        assert_eq!(got, token);
        // Then RDP itself: a TPKT header (version 3).
        let mut tpkt = [0u8; 1];
        socket.read_exact(&mut tpkt).unwrap();
        assert_eq!(tpkt[0], 3);
        handle.close();
    }

    /// A session that fails right away still reports how it ended before
    /// its events stop: the frames closing first used to drop the queued end,
    /// and a refused password read as a silent drop.
    #[test]
    fn a_refused_password_is_reported_before_the_end() {
        use std::io::{Read, Write};
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        let server = std::thread::spawn(move || {
            let (mut socket, _) = listener.accept().unwrap();
            let mut buf = [0u8; 16];
            socket.write_all(b"RFB 003.008\n").unwrap();
            socket.read_exact(&mut buf[..12]).unwrap();
            // One security type: VNC authentication.
            socket.write_all(&[1, 2]).unwrap();
            socket.read_exact(&mut buf[..1]).unwrap();
            socket.write_all(&[7u8; 16]).unwrap();
            socket.read_exact(&mut buf).unwrap();
            // Failed, with a reason.
            let reason = b"Authentication failed";
            socket.write_all(&1u32.to_be_bytes()).unwrap();
            socket.write_all(&(reason.len() as u32).to_be_bytes()).unwrap();
            socket.write_all(reason).unwrap();
        });
        let handle = RemoteDesktopSessionHandle::start_vnc(VncSessionParams {
            connect_host: "127.0.0.1".to_owned(),
            connect_port: port,
            access_token: None,
            password: Some("nope".to_owned()),
            shared: true,
        })
        .unwrap();
        let runtime = tokio::runtime::Runtime::new().unwrap();
        let mut ended = None;
        let mut retryable = None;
        runtime.block_on(async {
            while let Some(event) =
                tokio::time::timeout(Duration::from_secs(10), handle.next_event())
                    .await
                    .unwrap()
            {
                match event {
                    RemoteDesktopEvent::Error { retryable: r, .. } => retryable = Some(r),
                    RemoteDesktopEvent::Ended { reason, .. } => ended = Some(reason),
                    _ => {}
                }
            }
        });
        server.join().unwrap();
        assert_eq!(ended, Some(RemoteDesktopEndReason::AuthenticationFailed));
        // The same password gets the same answer, so this is not worth three
        // more attempts against the account.
        assert_eq!(retryable, Some(false));
    }

    #[test]
    fn a_non_ascii_vnc_password_is_refused_before_spawning() {
        let result = RemoteDesktopSessionHandle::start_vnc(VncSessionParams {
            connect_host: "127.0.0.1".to_owned(),
            connect_port: 5900,
            access_token: None,
            password: Some("密码".to_owned()),
            shared: true,
        });
        assert!(matches!(
            result,
            Err(RemoteDesktopBridgeError::InvalidConfig { .. })
        ));
    }

    #[test]
    fn closed_handle_reports_typed_session_closed_error() {
        let commands = CommandQueue::new();
        let events = EventQueue::new();
        let (_frame_tx, frame_rx) = watch::channel(None);
        commands.close();
        let handle = RemoteDesktopSessionHandle {
            commands,
            receiver: tokio::sync::Mutex::new(EventReceiver {
                events,
                frames: frame_rx,
            }),
        };
        assert_eq!(
            handle.send_clipboard_text("hello".to_owned()),
            Err(RemoteDesktopBridgeError::SessionClosed)
        );
        assert_eq!(
            handle.resize(800, 600, 100, None, None),
            Err(RemoteDesktopBridgeError::SessionClosed)
        );
        assert!(matches!(
            handle.resize(0, 600, 100, None, None),
            Err(RemoteDesktopBridgeError::InvalidConfig { .. })
        ));
    }

    #[test]
    fn saturated_and_poisoned_command_queues_do_not_report_session_closed() {
        let commands = CommandQueue::new();
        let events = EventQueue::new();
        let (_frame_tx, frame_rx) = watch::channel(None);
        for i in 0..COMMAND_QUEUE_LIMIT {
            assert_eq!(
                commands.send(SessionCommand::Key {
                    code: i as u32,
                    down: true,
                    extended: false,
                }),
                Ok(())
            );
        }
        let handle = RemoteDesktopSessionHandle {
            commands: commands.clone(),
            receiver: tokio::sync::Mutex::new(EventReceiver {
                events,
                frames: frame_rx,
            }),
        };
        assert_eq!(
            handle.send_clipboard_text("overflow".to_owned()),
            Err(RemoteDesktopBridgeError::QueueFull)
        );
        assert_eq!(
            handle.resize(800, 600, 100, None, None),
            Err(RemoteDesktopBridgeError::QueueFull)
        );

        let poisoned = CommandQueue::new();
        let poisoned_clone = poisoned.clone();
        let _ = std::thread::spawn(move || {
            let _guard = poisoned_clone.queue.lock().unwrap();
            panic!("intentional poison");
        })
        .join();
        let (_frame_tx2, frame_rx2) = watch::channel(None);
        let poisoned_handle = RemoteDesktopSessionHandle {
            commands: poisoned,
            receiver: tokio::sync::Mutex::new(EventReceiver {
                events: EventQueue::new(),
                frames: frame_rx2,
            }),
        };
        assert!(matches!(
            poisoned_handle.send_clipboard_text("x".to_owned()),
            Err(RemoteDesktopBridgeError::Internal { .. })
        ));
        assert!(matches!(
            poisoned_handle.resize(800, 600, 100, None, None),
            Err(RemoteDesktopBridgeError::Internal { .. })
        ));
    }

    #[test]
    fn certificate_fingerprints_accept_colons_and_mixed_case() {
        let parsed = parse_sha256_fingerprint(
            "00:11:22:33:44:55:66:77:88:99:aa:bb:cc:dd:ee:ff:\
             00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF",
        )
        .unwrap();
        assert_eq!(format_sha256(&parsed), "00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF");
    }

    #[test]
    fn invalid_certificate_fingerprint_is_rejected() {
        assert!(parse_sha256_fingerprint("not-a-fingerprint").is_err());
    }

    #[tokio::test]
    async fn a_full_queue_still_takes_how_the_session_ends() {
        let queue = EventQueue::new();
        for _ in 0..CHANNEL_CAPACITY {
            queue.send(RemoteDesktopEvent::CursorDefault);
        }
        queue.send(RemoteDesktopEvent::CursorHidden);
        queue.send(RemoteDesktopEvent::Error { message: "lost".to_owned(), retryable: false });
        queue.send(RemoteDesktopEvent::Ended { reason: RemoteDesktopEndReason::TransportError, failure: None, message: None });
        queue.close();

        let mut events = Vec::new();
        while let Some(event) = queue.recv().await {
            events.push(event);
        }
        assert_eq!(events.len(), CHANNEL_CAPACITY, "room is made, the queue does not grow");
        assert!(!events.iter().any(|e| matches!(e, RemoteDesktopEvent::CursorHidden)), "a routine event is dropped");
        assert!(matches!(events[CHANNEL_CAPACITY - 2], RemoteDesktopEvent::Error { .. }));
        assert!(matches!(events[CHANNEL_CAPACITY - 1], RemoteDesktopEvent::Ended { .. }));
    }

    #[tokio::test]
    async fn errors_without_end_keep_the_queue_bounded_and_the_end_in_it() {
        let queue = EventQueue::new();
        for i in 0..CHANNEL_CAPACITY * 4 {
            queue.send(RemoteDesktopEvent::Error { message: format!("bad rect {i}"), retryable: false });
        }
        queue.send(RemoteDesktopEvent::Ended { reason: RemoteDesktopEndReason::TransportError, failure: None, message: None });
        queue.close();

        let mut events = Vec::new();
        while let Some(event) = queue.recv().await {
            events.push(event);
        }
        assert_eq!(events.len(), CHANNEL_CAPACITY);
        assert!(matches!(events.last(), Some(RemoteDesktopEvent::Ended { .. })));
        let RemoteDesktopEvent::Error { message, .. } = &events[CHANNEL_CAPACITY - 2] else { panic!() };
        assert_eq!(message, &format!("bad rect {}", CHANNEL_CAPACITY * 4 - 1), "the newest errors are the ones kept");
    }

    #[tokio::test]
    async fn latest_frame_replaces_an_unread_frame() {
        let event_tx = EventQueue::new();
        let (frame_tx, mut frame_rx) = watch::channel(None);
        let sender = EventSender {
            events: event_tx,
            frames: frame_tx,
            sequence: Arc::new(std::sync::atomic::AtomicU64::new(0)),
        };
        sender.frame(vec![1; 4], 1, 1);
        sender.frame(vec![2; 4], 1, 1);
        frame_rx.changed().await.unwrap();
        let frame = frame_rx.borrow_and_update().clone().unwrap();
        assert_eq!(frame.take_bgra().unwrap(), vec![2; 4]);
        assert_eq!(frame.sequence, 2);
    }

    #[tokio::test]
    #[ignore = "60-second 1080p frame-queue stress test"]
    async fn synthetic_thirty_fps_frames_keep_one_native_buffer() {
        let event_tx = EventQueue::new();
        let (frame_tx, mut frame_rx) = watch::channel(None);
        let sender = EventSender {
            events: event_tx,
            frames: frame_tx,
            sequence: Arc::new(std::sync::atomic::AtomicU64::new(0)),
        };
        let frame = vec![0_u8; 1920 * 1080 * 4];
        let start = tokio::time::Instant::now();
        let mut ticker = tokio::time::interval(FRAME_INTERVAL);
        let mut value = 0_u64;
        while start.elapsed() < Duration::from_secs(60) {
            ticker.tick().await;
            sender.frame(frame.clone(), 1920, 1080);
            value += 1;
            assert_eq!(sender.frames.receiver_count(), 1);
            assert_eq!(sender.sequence.load(std::sync::atomic::Ordering::Relaxed), value);
        }
        frame_rx.changed().await.unwrap();
        let latest = frame_rx.borrow_and_update().clone().unwrap();
        assert!(latest.sequence >= 1800);
        assert_eq!(latest.take_bgra().unwrap().len(), 1920 * 1080 * 4);
    }

    /// Opt-in against a real server: `SBM_E2E_RDP_HOST` (and `_PORT`, `_USER`,
    /// `_PASSWORD`). The certificate is pinned from the first attempt's
    /// request, then a frame with more than one colour has to arrive.
    /// `SBM_E2E_RDP_DUMP` writes the latest frame two seconds later as a PPM.
    #[test]
    #[ignore]
    fn rdp_e2e_draws_a_desktop() {
        let Ok(host) = std::env::var("SBM_E2E_RDP_HOST") else {
            return;
        };
        let port = std::env::var("SBM_E2E_RDP_PORT").map_or(3389, |p| p.parse().unwrap());
        let params = |pin: Option<String>| RdpSessionParams {
            connect_host: host.clone(),
            connect_port: port,
            access_token: None,
            server_name: host.clone(),
            server_port: port,
            username: std::env::var("SBM_E2E_RDP_USER").unwrap(),
            password: std::env::var("SBM_E2E_RDP_PASSWORD").unwrap(),
            domain: None,
            trusted_cert_sha256: pin,
            width: 1024,
            height: 768,
            scale_factor: 100,
        };
        let runtime = Builder::new_current_thread().enable_all().build().unwrap();
        runtime.block_on(async {
            let first = RemoteDesktopSessionHandle::start_rdp(params(None)).unwrap();
            let pin = loop {
                match first.next_event().await.expect("ended before a certificate request") {
                    RemoteDesktopEvent::CertificateRequest { sha256, .. } => break sha256,
                    RemoteDesktopEvent::Ended { reason, message, .. } => panic!("ended: {reason:?} {message:?}"),
                    _ => {}
                }
            };
            first.close();

            let session = RemoteDesktopSessionHandle::start_rdp(params(Some(pin))).unwrap();
            let drawn = tokio::time::timeout(Duration::from_secs(30), async {
                loop {
                    match session.next_event().await.expect("ended before a frame") {
                        RemoteDesktopEvent::Frame { bgra, width, height, .. } => {
                            let pixels = bgra.as_chunks::<4>().0;
                            if pixels.iter().any(|px| px != &pixels[0]) {
                                return (bgra, width, height);
                            }
                        }
                        RemoteDesktopEvent::Ended { reason, message, .. } => panic!("ended: {reason:?} {message:?}"),
                        _ => {}
                    }
                }
            })
            .await;
            let drawn = drawn.expect("no desktop drawn within 30 s");

            if let Ok(path) = std::env::var("SBM_E2E_RDP_DUMP") {
                let mut last = Some(drawn);
                let _ = tokio::time::timeout(Duration::from_secs(2), async {
                    while let Some(event) = session.next_event().await {
                        if let RemoteDesktopEvent::Frame { bgra, width, height, .. } = event {
                            last = Some((bgra, width, height));
                        }
                    }
                })
                .await;
                if let Some((bgra, width, height)) = last {
                    let mut ppm = format!("P6 {width} {height} 255\n").into_bytes();
                    for px in bgra.as_chunks::<4>().0 {
                        ppm.extend_from_slice(&[px[2], px[1], px[0]]);
                    }
                    std::fs::write(path, ppm).unwrap();
                }
            }
            session.close();
        });
    }
}
