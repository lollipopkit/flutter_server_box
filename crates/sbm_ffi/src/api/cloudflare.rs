//! Flutter Rust Bridge bindings for native Cloudflare Access SSH tunneling
//! powered by `sbm_cloudflare`.
//!
//! Exposes Access application discovery, cancellable browser login sessions,
//! JWT expiry inspection, and an opaque async WebSocket tunnel stream handle
//! with typed error variants.

use std::fmt;
use std::sync::{Arc, OnceLock};
use std::time::Duration;

use flutter_rust_bridge::frb;
use sbm_cloudflare::{App, Auth, Client, Error as CloudflareClientError, Login, TunnelStream};
use tokio::io::{split, AsyncReadExt, AsyncWriteExt, ReadHalf, WriteHalf};
use tokio::runtime::Handle;
use tokio::sync::{watch, Mutex};

const READ_BUF_SIZE: usize = 32 * 1024;
const DEFAULT_CONNECT_TIMEOUT_MS: u32 = 15_000;
const DEFAULT_LOGIN_TIMEOUT_SECS: u64 = 600;
const CLOSE_SHUTDOWN_TIMEOUT: Duration = Duration::from_secs(2);

fn shared_client() -> Result<&'static Client, CloudflareBridgeError> {
    static CLIENT: OnceLock<Client> = OnceLock::new();
    if let Some(client) = CLIENT.get() {
        return Ok(client);
    }
    let client = Client::new().map_err(CloudflareBridgeError::from)?;
    let _ = CLIENT.set(client);
    Ok(CLIENT.get().expect("client initialized"))
}

/// Structured error returned by Cloudflare Access FFI operations so Dart
/// classifies failures exhaustively without matching diagnostic strings.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CloudflareBridgeError {
    /// Cloudflare Access redirected to login: missing, expired, or revoked token.
    LoginRequired,
    /// Access denied the request (HTTP 401/403).
    Denied { message: String },
    /// A credential holds characters an HTTP header cannot carry; nothing was sent.
    InvalidCredential { message: String },
    /// WebSocket upgrade returned an unexpected HTTP status.
    Upgrade { status: u16, message: String },
    /// Browser login did not complete before the deadline.
    LoginTimeout,
    /// Cloudflare token transfer service returned a server error.
    Transfer { status: u16, message: String },
    /// Login transfer payload could not be decrypted or parsed.
    LoginResponse { message: String },
    /// Signed Access application metadata failed cryptographic or claim checks.
    Metadata { message: String },
    /// Hostname or URL is invalid or not HTTPS.
    InvalidUrl { message: String },
    /// Network, TLS, HTTP, or WebSocket transport failure.
    Transport { message: String },
    /// Operation was cancelled locally.
    Cancelled,
    /// Tunnel stream has already been closed.
    Closed,
}

impl From<CloudflareClientError> for CloudflareBridgeError {
    fn from(err: CloudflareClientError) -> Self {
        match err {
            CloudflareClientError::LoginRequired => Self::LoginRequired,
            CloudflareClientError::Denied => Self::Denied {
                message: err.to_string(),
            },
            CloudflareClientError::InvalidCredential => Self::InvalidCredential {
                message: err.to_string(),
            },
            CloudflareClientError::Upgrade(status) => Self::Upgrade {
                status,
                message: err.to_string(),
            },
            CloudflareClientError::LoginTimeout => Self::LoginTimeout,
            CloudflareClientError::Transfer(status) => Self::Transfer {
                status,
                message: err.to_string(),
            },
            CloudflareClientError::LoginResponse(_) => Self::LoginResponse {
                message: err.to_string(),
            },
            CloudflareClientError::Metadata(_) => Self::Metadata {
                message: err.to_string(),
            },
            CloudflareClientError::Url(_) => Self::InvalidUrl {
                message: err.to_string(),
            },
            other => Self::Transport {
                message: other.to_string(),
            },
        }
    }
}

/// Verified Cloudflare Access application protecting a hostname.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CloudflareAccessApp {
    /// Team login domain (`<team>.cloudflareaccess.com`).
    pub auth_domain: String,
    /// Application audience tag (`aud`).
    pub aud: String,
    /// Application hostname (may include wildcards); used to key cached tokens.
    pub hostname: String,
}

impl From<&App> for CloudflareAccessApp {
    fn from(app: &App) -> Self {
        Self {
            auth_domain: app.auth_domain.clone(),
            aud: app.aud.clone(),
            hostname: app.hostname.clone(),
        }
    }
}

/// Tokens yielded by a completed Cloudflare Access browser login.
#[derive(Clone, PartialEq, Eq)]
pub struct CloudflareTokens {
    /// Application token (`CF-Access-Token`).
    pub app_token: String,
    /// Unix epoch seconds when `app_token` expires, if parseable from JWT claims.
    pub expires_at: Option<u64>,
}

impl fmt::Debug for CloudflareTokens {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("CloudflareTokens")
            .field("app_token", &"[REDACTED]")
            .field("expires_at", &self.expires_at)
            .finish()
    }
}

/// Authentication material presented when opening a Cloudflare Tunnel stream.
#[derive(Clone, PartialEq, Eq)]
pub enum CloudflareAuth {
    /// No Access credentials (public tunnel with no Access policy).
    None,
    /// User application token from browser sign-in.
    Token { token: String },
    /// Cloudflare Access service token (`CF-Access-Client-Id` / `Secret`).
    Service { id: String, secret: String },
}

impl fmt::Debug for CloudflareAuth {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::None => f.write_str("CloudflareAuth::None"),
            Self::Token { .. } => f.write_str("CloudflareAuth::Token([REDACTED])"),
            Self::Service { .. } => f.write_str("CloudflareAuth::Service([REDACTED])"),
        }
    }
}

impl From<CloudflareAuth> for Auth {
    fn from(value: CloudflareAuth) -> Self {
        match value {
            CloudflareAuth::None => Auth::None,
            CloudflareAuth::Token { token } => Auth::Token(token),
            CloudflareAuth::Service { id, secret } => Auth::Service { id, secret },
        }
    }
}

/// Extracts the JWT `exp` claim (Unix epoch seconds) from an Access token
/// without verifying its signature.
#[frb(sync)]
pub fn cloudflare_token_expires_at(token: String) -> Option<u64> {
    sbm_cloudflare::expires_at(&token)
}

/// Asks Cloudflare which Access application protects `host`, verifying the
/// signed metadata against the team's JWKS keys.
///
/// Returns `Ok(None)` when no Access application sits in front of `host`.
pub async fn cloudflare_discover(
    host: String,
) -> Result<Option<CloudflareAccessApp>, CloudflareBridgeError> {
    let url = sbm_cloudflare::origin(host.trim()).map_err(CloudflareBridgeError::from)?;
    let client = shared_client()?;
    let app = client
        .discover(&url)
        .await
        .map_err(CloudflareBridgeError::from)?;
    Ok(app.as_ref().map(CloudflareAccessApp::from))
}

/// Opaque handle for an in-flight Cloudflare Access browser sign-in.
#[frb(opaque)]
pub struct CloudflareLoginSession {
    app: CloudflareAccessApp,
    url: String,
    login: Mutex<Option<Login>>,
    cancel_tx: watch::Sender<bool>,
}

impl CloudflareLoginSession {
    /// Discovers the Access application for `host` and prepares a one-time
    /// browser login session. Returns `Ok(None)` if `host` is not protected by
    /// Cloudflare Access.
    pub async fn start(
        host: String,
        timeout_secs: u64,
    ) -> Result<Option<CloudflareLoginSession>, CloudflareBridgeError> {
        let url = sbm_cloudflare::origin(host.trim()).map_err(CloudflareBridgeError::from)?;
        let timeout = Duration::from_secs(if timeout_secs == 0 {
            DEFAULT_LOGIN_TIMEOUT_SECS
        } else {
            timeout_secs
        });
        let client = shared_client()?.with_login_timeout(timeout);
        let Some(app) = client
            .discover(&url)
            .await
            .map_err(CloudflareBridgeError::from)?
        else {
            return Ok(None);
        };
        let login = client
            .login(&app, &url)
            .map_err(CloudflareBridgeError::from)?;
        let login_url = login.url().to_string();
        let (cancel_tx, _cancel_rx) = watch::channel(false);
        Ok(Some(Self {
            app: CloudflareAccessApp::from(&app),
            url: login_url,
            login: Mutex::new(Some(login)),
            cancel_tx,
        }))
    }

    /// URL to open in the user's system browser.
    #[frb(sync)]
    pub fn login_url(&self) -> String {
        self.url.clone()
    }

    /// Verified Access application metadata.
    #[frb(sync)]
    pub fn app(&self) -> CloudflareAccessApp {
        self.app.clone()
    }

    /// Cancels `wait()` promptly and drops the underlying login poll future.
    #[frb(sync)]
    pub fn cancel(&self) {
        let _ = self.cancel_tx.send_replace(true);
    }

    /// Waits for the user to finish signing in in their browser, returning the
    /// decrypted Access tokens.
    pub async fn wait(&self) -> Result<CloudflareTokens, CloudflareBridgeError> {
        let mut cancel_rx = self.cancel_tx.subscribe();
        if *cancel_rx.borrow_and_update() {
            return Err(CloudflareBridgeError::Cancelled);
        }
        let login = {
            let mut guard = self.login.lock().await;
            if *cancel_rx.borrow_and_update() {
                return Err(CloudflareBridgeError::Cancelled);
            }
            guard.take().ok_or(CloudflareBridgeError::Cancelled)?
        };
        let result = tokio::select! {
            biased;
            _ = cancel_rx.wait_for(|&cancelled| cancelled) => return Err(CloudflareBridgeError::Cancelled),
            res = login.wait() => res,
        };
        let mut tokens = result.map_err(CloudflareBridgeError::from)?;
        let app_token = std::mem::take(&mut tokens.app_token);
        let expires_at = sbm_cloudflare::expires_at(&app_token);
        Ok(CloudflareTokens {
            app_token,
            expires_at,
        })
    }
}

/// Opaque handle for an open Cloudflare Tunnel WebSocket byte stream.
#[frb(opaque)]
pub struct CloudflareTunnelSession {
    runtime: Handle,
    reader: Arc<Mutex<Option<ReadHalf<TunnelStream>>>>,
    writer: Arc<Mutex<Option<WriteHalf<TunnelStream>>>>,
    close_tx: watch::Sender<bool>,
}

impl CloudflareTunnelSession {
    /// Opens a WebSocket tunnel stream to `host` using `auth`.
    ///
    /// Never starts a browser login: returns `CloudflareBridgeError::LoginRequired`
    /// when Cloudflare Access redirects to its login page.
    pub async fn connect(
        host: String,
        auth: CloudflareAuth,
        timeout_ms: u32,
    ) -> Result<CloudflareTunnelSession, CloudflareBridgeError> {
        let url = sbm_cloudflare::origin(host.trim()).map_err(CloudflareBridgeError::from)?;
        let timeout = Duration::from_millis(u64::from(if timeout_ms == 0 {
            DEFAULT_CONNECT_TIMEOUT_MS
        } else {
            timeout_ms
        }));
        let client = shared_client()?.with_connect_timeout(timeout);
        let client_auth = Auth::from(auth);
        let stream = tokio::time::timeout(timeout, client.connect(&url, &client_auth))
            .await
            .map_err(|_| CloudflareBridgeError::Transport {
                message: format!("timed out connecting to Cloudflare tunnel '{host}'"),
            })?
            .map_err(CloudflareBridgeError::from)?;
        Ok(Self::from_stream(stream))
    }

    fn from_stream(stream: TunnelStream) -> Self {
        let (reader, writer) = split(stream);
        let (close_tx, _close_rx) = watch::channel(false);
        Self {
            runtime: Handle::current(),
            reader: Arc::new(Mutex::new(Some(reader))),
            writer: Arc::new(Mutex::new(Some(writer))),
            close_tx,
        }
    }

    /// Reads the next chunk of bytes from the tunnel stream.
    ///
    /// Returns `Ok(None)` on clean EOF or after `close()` has been called.
    pub async fn read_chunk(&self) -> Result<Option<Vec<u8>>, CloudflareBridgeError> {
        let mut close_rx = self.close_tx.subscribe();
        if *close_rx.borrow_and_update() {
            return Ok(None);
        }
        let mut guard = self.reader.lock().await;
        if *close_rx.borrow_and_update() {
            return Ok(None);
        }
        let Some(reader) = guard.as_mut() else {
            return Ok(None);
        };
        let mut buf = vec![0u8; READ_BUF_SIZE];
        let read_result = tokio::select! {
            biased;
            _ = close_rx.wait_for(|&closed| closed) => return Ok(None),
            res = reader.read(&mut buf) => res,
        };
        match read_result {
            Ok(0) => Ok(None),
            Ok(n) => {
                buf.truncate(n);
                Ok(Some(buf))
            }
            Err(err) => {
                if *self.close_tx.borrow() {
                    Ok(None)
                } else {
                    Err(CloudflareBridgeError::Transport {
                        message: err.to_string(),
                    })
                }
            }
        }
    }

    /// Writes bytes to the tunnel stream and flushes outbound WebSocket frames.
    pub async fn write(&self, data: Vec<u8>) -> Result<(), CloudflareBridgeError> {
        let mut close_rx = self.close_tx.subscribe();
        if *close_rx.borrow_and_update() {
            return Err(CloudflareBridgeError::Closed);
        }
        if data.is_empty() {
            return Ok(());
        }
        let mut guard = self.writer.lock().await;
        if *close_rx.borrow_and_update() {
            return Err(CloudflareBridgeError::Closed);
        }
        let Some(writer) = guard.as_mut() else {
            return Err(CloudflareBridgeError::Closed);
        };
        let write_result = tokio::select! {
            biased;
            _ = close_rx.wait_for(|&closed| closed) => return Err(CloudflareBridgeError::Closed),
            res = async {
                writer.write_all(&data).await?;
                writer.flush().await
            } => res,
        };
        write_result.map_err(|err| CloudflareBridgeError::Transport {
            message: err.to_string(),
        })
    }

    /// Flushes any buffered outbound WebSocket frames.
    pub async fn flush(&self) -> Result<(), CloudflareBridgeError> {
        let mut close_rx = self.close_tx.subscribe();
        if *close_rx.borrow_and_update() {
            return Err(CloudflareBridgeError::Closed);
        }
        let mut guard = self.writer.lock().await;
        if *close_rx.borrow_and_update() {
            return Err(CloudflareBridgeError::Closed);
        }
        let Some(writer) = guard.as_mut() else {
            return Err(CloudflareBridgeError::Closed);
        };
        let flush_result = tokio::select! {
            biased;
            _ = close_rx.wait_for(|&closed| closed) => return Err(CloudflareBridgeError::Closed),
            res = writer.flush() => res,
        };
        flush_result.map_err(|err| CloudflareBridgeError::Transport {
            message: err.to_string(),
        })
    }

    /// Closes the tunnel stream idempotently and wakes any blocked readers or writers.
    #[frb(sync)]
    pub fn close(&self) {
        if self.close_tx.send_replace(true) {
            return;
        }
        let writer = Arc::clone(&self.writer);
        let reader = Arc::clone(&self.reader);
        self.runtime.spawn(async move {
            let w = writer.lock().await.take();
            if let Some(mut w) = w {
                let _ = tokio::time::timeout(CLOSE_SHUTDOWN_TIMEOUT, w.shutdown()).await;
            }
            // Drop the read half too so the underlying TCP socket closes
            // promptly rather than waiting for Dart GC to collect the session.
            let _ = reader.lock().await.take();
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn token_expires_at_reads_jwt_exp_claim() {
        // Header: {"alg":"RS256"}, Payload: {"exp":1893456000}
        let jwt = "eyJhbGciOiJSUzI1NiJ9.eyJleHAiOjE4OTM0NTYwMDB9.sig";
        assert_eq!(
            cloudflare_token_expires_at(jwt.to_string()),
            Some(1_893_456_000)
        );
        assert_eq!(cloudflare_token_expires_at("not-a-jwt".to_string()), None);
    }

    #[test]
    fn bridge_error_maps_client_error_variants() {
        assert_eq!(
            CloudflareBridgeError::from(CloudflareClientError::LoginRequired),
            CloudflareBridgeError::LoginRequired
        );
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::Denied),
            CloudflareBridgeError::Denied { .. }
        ));
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::InvalidCredential),
            CloudflareBridgeError::InvalidCredential { .. }
        ));
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::Upgrade(502)),
            CloudflareBridgeError::Upgrade { status: 502, .. }
        ));
        assert_eq!(
            CloudflareBridgeError::from(CloudflareClientError::LoginTimeout),
            CloudflareBridgeError::LoginTimeout
        );
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::Transfer(503)),
            CloudflareBridgeError::Transfer { status: 503, .. }
        ));
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::LoginResponse("bad")),
            CloudflareBridgeError::LoginResponse { .. }
        ));
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::Metadata("bad")),
            CloudflareBridgeError::Metadata { .. }
        ));
        assert!(matches!(
            CloudflareBridgeError::from(CloudflareClientError::Url("bad")),
            CloudflareBridgeError::InvalidUrl { .. }
        ));
    }

    #[test]
    fn debug_redacts_secrets() {
        let tokens = CloudflareTokens {
            app_token: "super-secret-app-token".to_string(),
            expires_at: Some(12345),
        };
        let tokens_dbg = format!("{tokens:?}");
        assert!(!tokens_dbg.contains("super-secret"));

        let auth_tok = CloudflareAuth::Token {
            token: "secret-jwt".to_string(),
        };
        assert!(!format!("{auth_tok:?}").contains("secret-jwt"));

        let auth_svc = CloudflareAuth::Service {
            id: "svc-id.access".to_string(),
            secret: "svc-secret-value".to_string(),
        };
        let svc_dbg = format!("{auth_svc:?}");
        assert!(!svc_dbg.contains("svc-id.access"));
        assert!(!svc_dbg.contains("svc-secret-value"));
    }

    #[tokio::test]
    async fn login_cancel_before_wait_returns_cancelled() {
        let app = App {
            auth_domain: "team.cloudflareaccess.com".into(),
            aud: "aud-1".into(),
            hostname: "ssh.example.com".into(),
        };
        let url = sbm_cloudflare::origin("ssh.example.com").unwrap();
        let login = shared_client().unwrap().login(&app, &url).unwrap();
        let (cancel_tx, _) = watch::channel(false);
        let session = CloudflareLoginSession {
            app: CloudflareAccessApp::from(&app),
            url: login.url().to_string(),
            login: Mutex::new(Some(login)),
            cancel_tx,
        };
        // Simulate Dart isolate thread calling sync cancel() before wait().
        let session = Arc::new(session);
        let s2 = Arc::clone(&session);
        std::thread::spawn(move || s2.cancel()).join().unwrap();
        let err = session.wait().await.unwrap_err();
        assert_eq!(err, CloudflareBridgeError::Cancelled);
    }

    #[tokio::test]
    async fn tunnel_close_from_non_tokio_thread_wakes_reader_and_closes_socket() {
        use sha1::{Digest, Sha1};

        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        let (peer_closed_tx, peer_closed_rx) = tokio::sync::oneshot::channel::<()>();

        tokio::spawn(async move {
            let (mut tcp, _) = listener.accept().await.unwrap();
            // The whole request head: one read may stop before the key.
            let mut req_buf = Vec::with_capacity(4096);
            let mut chunk = [0u8; 1024];
            tokio::time::timeout(Duration::from_secs(5), async {
                while !req_buf.windows(4).any(|w| w == b"\r\n\r\n") {
                    let n = tcp.read(&mut chunk).await.unwrap();
                    assert!(n > 0 && req_buf.len() + n <= 16 * 1024, "bad request head");
                    req_buf.extend_from_slice(&chunk[..n]);
                }
            })
            .await
            .expect("request head in time");
            let req_text = String::from_utf8_lossy(&req_buf);
            let ws_key = req_text
                .lines()
                .find_map(|l| {
                    let (k, v) = l.split_once(':')?;
                    if k.eq_ignore_ascii_case("sec-websocket-key") {
                        Some(v.trim().to_string())
                    } else {
                        None
                    }
                })
                .unwrap();
            let mut sha = Sha1::new();
            sha.update(ws_key.as_bytes());
            sha.update(b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11");
            let digest = sha.finalize();
            let accept = encode_b64(&digest);
            let resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\r\n"
            );
            tcp.write_all(resp.as_bytes()).await.unwrap();
            let mut buf = [0u8; 256];
            loop {
                match tcp.read(&mut buf).await {
                    Ok(0) | Err(_) => break,
                    Ok(_) => {}
                }
            }
            let _ = peer_closed_tx.send(());
        });

        let url = sbm_cloudflare::origin(&format!("http://{addr}")).unwrap();
        let client = Client::builder()
            .test_endpoints(url.clone(), url.clone())
            .build()
            .unwrap();
        let stream = client.connect(&url, &Auth::None).await.unwrap();
        let session = Arc::new(CloudflareTunnelSession::from_stream(stream));

        let read_session = Arc::clone(&session);
        let reader_task = tokio::spawn(async move { read_session.read_chunk().await });
        tokio::task::yield_now().await;

        // Call sync close() from an OS thread without a Tokio runtime context.
        let close_session = Arc::clone(&session);
        std::thread::spawn(move || close_session.close())
            .join()
            .unwrap();

        let read_res = tokio::time::timeout(Duration::from_secs(2), reader_task)
            .await
            .expect("read_chunk did not wake after close()")
            .unwrap();
        assert_eq!(read_res, Ok(None));

        // Even while `session` is still alive, the underlying TCP socket must close.
        tokio::time::timeout(Duration::from_secs(3), peer_closed_rx)
            .await
            .expect("peer did not observe socket close")
            .unwrap();
        drop(session);
    }

    fn encode_b64(input: &[u8]) -> String {
        const TABLE: &[u8; 64] =
            b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let mut out = String::new();
        for chunk in input.chunks(3) {
            let b0 = chunk[0] as u32;
            let b1 = *chunk.get(1).unwrap_or(&0) as u32;
            let b2 = *chunk.get(2).unwrap_or(&0) as u32;
            let n = (b0 << 16) | (b1 << 8) | b2;
            out.push(TABLE[((n >> 18) & 0x3f) as usize] as char);
            out.push(TABLE[((n >> 12) & 0x3f) as usize] as char);
            out.push(if chunk.len() > 1 {
                TABLE[((n >> 6) & 0x3f) as usize] as char
            } else {
                '='
            });
            out.push(if chunk.len() > 2 {
                TABLE[(n & 0x3f) as usize] as char
            } else {
                '='
            });
        }
        out
    }

    #[tokio::test]
    async fn discover_rejects_plaintext_http_url() {
        let err = cloudflare_discover("http://ssh.example.com".to_string())
            .await
            .unwrap_err();
        assert!(matches!(err, CloudflareBridgeError::InvalidUrl { .. }));
    }

    #[tokio::test]
    async fn connect_rejects_plaintext_http_url() {
        let err = CloudflareTunnelSession::connect(
            "http://ssh.example.com".to_string(),
            CloudflareAuth::None,
            1000,
        )
        .await
        .err()
        .expect("should reject http://");
        assert!(matches!(err, CloudflareBridgeError::InvalidUrl { .. }));
    }
}
