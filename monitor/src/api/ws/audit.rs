//! Append-only record of remote-access activity.
//!
//! Shell access reached through an HTTP API is exactly the kind of thing
//! someone needs to reconstruct after the fact — who connected, from where,
//! as which system user, and whether it was refused. `tracing` alone isn't
//! enough: log files rotate away and are usually not what an operator still
//! has weeks later, whereas the database is already being retained and
//! cleaned on a schedule.
//!
//! Nothing here ever touches a credential. `ssh_user` is an account name; the
//! password, key and passphrase that authenticated it never leave the
//! terminal handler's memory.
//!
//! Writes are best-effort: failing to record an event must not tear down a
//! working session, so errors are logged and swallowed. That makes the log a
//! diagnostic aid rather than a tamper-evident audit trail, which is the
//! right trade for a single-agent monitoring tool.

use ntex::web::HttpRequest;
use sqlx::SqlitePool;

/// Which subsystem the event came from.
#[derive(Debug, Clone, Copy)]
pub enum Kind {
    /// Issuing a WebSocket ticket
    Ticket,
    Terminal,
    /// A one-off command run through `api::exec`.
    Exec,
    /// A raw TCP connection relayed through `api::ws::stream` — a remote
    /// desktop session or a forwarded port. The detail is the address, which
    /// is the operator's own network rather than anything a client sent.
    Stream,
    /// A port listened on through `api::ws::listen`, for a remote forward.
    /// The detail is the address bound; each connection it hands over is
    /// recorded as a `Stream` connect, with the peer as the detail.
    Listen,
    /// A file operation through `api::fs`. The subject is the verb and the
    /// path, never the contents.
    Fs,
    /// A change to the custom commands the status script runs. Recorded like
    /// `Exec` because it amounts to the same thing on the next cycle; the
    /// subject is the names, never the command bodies.
    CustomCmd,
    /// A change to the notification channels, or a test sent through one. The
    /// subject is the channel names and types, plus the host a test webhook
    /// went to — never a key, a token or a header value.
    Push,
    /// A change to the account: its password set or changed, or the
    /// LK Cloud account signed in to or out of (`api::lkc`). The
    /// detail says what changed — never a password or a token.
    Admin,
    /// The machine-management endpoints (`api::machine`): power, processes,
    /// services and the rest. The subject is the account; the detail starts
    /// with the feature and verb and its target (`power reboot`,
    /// `process stop 1234`), and never carries a password or a command's
    /// output.
    Machine,
    /// A blob of the hosted backup store written or removed, which the agent
    /// no longer has: past events, still filtered by. TODO: remove once the
    /// audit log's retention has aged them out.
    Backup,
    /// Agent mode (`agent_mode`): a task started, a command it ran, an answer
    /// given, the configuration changed. The subject is the account; the
    /// detail the verb and the command's first line — never a password, an
    /// API key, what was typed or what a command printed.
    Agent,
    /// A web app the agent deploys (`stacks`): deployed, updated, started,
    /// stopped, removed, or a window entered through its proxy. The subject
    /// is the account; the detail the verb and the app — never a setting's
    /// value or a secret.
    Stack,
    /// A tool an MCP client ran through `POST /mcp` (#1681). The subject is
    /// the credential kind (an API token); the detail is the tool's name —
    /// never its arguments, which are a caller's to keep to itself.
    Mcp,
    /// A sign-in with the password, let in or refused. The detail says
    /// whether the device was one that signed in before (`device known`) —
    /// never the password or the device token.
    Login,
}

impl Kind {
    /// Every kind, as `GET /audit?kind=` takes them.
    pub const ALL: [Kind; 15] = [
        Kind::Ticket,
        Kind::Terminal,
        Kind::Exec,
        Kind::Stream,
        Kind::Listen,
        Kind::Fs,
        Kind::CustomCmd,
        Kind::Push,
        Kind::Admin,
        Kind::Machine,
        Kind::Backup,
        Kind::Agent,
        Kind::Stack,
        Kind::Login,
        Kind::Mcp,
    ];

    pub fn as_str(self) -> &'static str {
        match self {
            Kind::Ticket => "ticket",
            Kind::Terminal => "terminal",
            Kind::Exec => "exec",
            Kind::Stream => "stream",
            Kind::Listen => "listen",
            Kind::Fs => "fs",
            Kind::CustomCmd => "custom_cmd",
            Kind::Push => "push",
            Kind::Admin => "admin",
            Kind::Machine => "machine",
            Kind::Backup => "backup",
            Kind::Agent => "agent",
            Kind::Stack => "stack",
            Kind::Login => "login",
            Kind::Mcp => "mcp",
        }
    }
}

/// What happened. `Attach`/`Detach` only apply to terminals, where a session
/// outlives the connection driving it.
#[derive(Debug, Clone, Copy)]
pub enum Action {
    Open,
    Attach,
    Detach,
    Close,
    Denied,
    /// This endpoint's own verb: a connection to an address the caller named
    /// was made. Its own action rather than `Open`, which for a terminal means
    /// a shell and is answered with a session handle this has none of.
    Connect,
    /// Something stored was replaced or removed.
    Write,
    /// A secret was shown to the caller.
    Reveal,
}

impl Action {
    fn as_str(self) -> &'static str {
        match self {
            Action::Open => "open",
            Action::Attach => "attach",
            Action::Detach => "detach",
            Action::Close => "close",
            Action::Denied => "denied",
            Action::Connect => "connect",
            Action::Write => "write",
            Action::Reveal => "reveal",
        }
    }
}

#[derive(Debug, Clone, Copy)]
pub enum Outcome {
    Ok,
    Denied,
    Error,
}

impl Outcome {
    pub const ALL: [Outcome; 3] = [Outcome::Ok, Outcome::Denied, Outcome::Error];

    pub fn as_str(self) -> &'static str {
        match self {
            Outcome::Ok => "ok",
            Outcome::Denied => "denied",
            Outcome::Error => "error",
        }
    }
}

/// One row to be written. Built with the fluent setters so call sites only
/// mention the fields that apply to them — a denied ticket has no `subject`.
pub struct Event {
    kind: Kind,
    action: Action,
    outcome: Outcome,
    subject: Option<String>,
    remote_ip: Option<String>,
    ssh_user: Option<String>,
    detail: Option<String>,
}

impl Event {
    pub fn new(kind: Kind, action: Action, outcome: Outcome) -> Self {
        Self {
            kind,
            action,
            outcome,
            subject: None,
            remote_ip: None,
            ssh_user: None,
            detail: None,
        }
    }

    pub fn subject(mut self, subject: impl Into<String>) -> Self {
        self.subject = Some(subject.into());
        self
    }

    pub fn remote_ip(mut self, ip: Option<String>) -> Self {
        self.remote_ip = ip;
        self
    }

    pub fn ssh_user(mut self, user: impl Into<String>) -> Self {
        self.ssh_user = Some(user.into());
        self
    }

    /// Free-text context — a refusal reason, a close code. Must never carry
    /// anything secret; callers pass error categories, not raw error strings
    /// that might quote a credential back.
    pub fn detail(mut self, detail: impl Into<String>) -> Self {
        self.detail = Some(detail.into());
        self
    }

    /// Whether the row was written.
    pub async fn record(self, pool: &SqlitePool) -> bool {
        let kind = self.kind.as_str();
        let action = self.action.as_str();
        let result = self.outcome.as_str();
        // Supplied rather than defaulted. The column used to carry
        // `CURRENT_TIMESTAMP`, whose `YYYY-MM-DD HH:MM:SS` does not compare
        // against the RFC 3339 every other timestamp in this database is
        // written as, and retention compares this one — see migration 009.
        let write = sqlx::query(
            "INSERT INTO access_log \
             (timestamp, kind, action, subject, remote_ip, ssh_user, result, detail) \
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(chrono::Utc::now())
        .bind(kind)
        .bind(action)
        .bind(&self.subject)
        .bind(&self.remote_ip)
        .bind(&self.ssh_user)
        .bind(result)
        .bind(&self.detail)
        .execute(pool)
        .await;

        if let Err(e) = &write {
            tracing::warn!("Failed to record {kind}/{action} in access_log: {e}");
        }
        write.is_ok()
    }
}

/// The peer address as a string, for [`Event::remote_ip`].
///
/// The port is dropped: it identifies one connection, not a client, and
/// keeping it would only make the column harder to group by.
pub fn peer_ip(req: &HttpRequest) -> Option<String> {
    req.peer_addr().map(|addr| addr.ip().to_canonical().to_string())
}
