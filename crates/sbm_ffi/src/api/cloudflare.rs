//! Flutter Rust Bridge bindings for native Cloudflare Access SSH tunneling
//! powered by `sbm_cloudflare`.
//!
//! Exposes Access application discovery, cancellable browser login sessions,
//! JWT expiry inspection, and an opaque async WebSocket tunnel stream handle
//! with typed error variants.

use std::fmt;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;

use sbm_cloudflare::{App, Auth, Client, Error as CloudflareClientError, Login, TunnelStream};
use flutter_rust_bridge::frb;
use tokio::io::{split, AsyncReadExt, AsyncWriteExt, ReadHalf, WriteHalf};
use tokio::sync::{Mutex, Notify};

const READ_BUF_SIZE: usize = 32 * 1024;
const DEFAULT_CONNECT_TIMEOUT_MS: u32 = 15_000;
const DEFAULT_LOGIN_TIMEOUT_SECS: u64 = 600;

/// Structured error returned by Cloudflare Access FFI operations so Dart
/// classifies failures exhaustively without matching diagnostic strings.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CloudflareBridgeError {
    /// Cloudflare Access redirected to login: missing, expired, or revoked token.
    LoginRequired,
    /// Access denied the request (HTTP 401/403 or invalid auth header).
    Denied { message: String },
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
    /// Organization-wide session token (empty if omitted).
    pub org_token: String,
    /// Unix epoch seconds when `app_token` expires, if parseable from JWT claims.
    pub expires_at: Option<u64>,
}

impl fmt::Debug for CloudflareTokens {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("CloudflareTokens")
            .field("app_token", &"[REDACTED]")
            .field("org_token", &"[REDACTED]")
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
            Self::Service { id, .. } => f
                .debug_struct("CloudflareAuth::Service")
                .field("id", id)
                .field("secret", &"[REDACTED]")
                .finish(),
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
    let client = Client::new().map_err(CloudflareBridgeError::from)?;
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
    cancelled: AtomicBool,
    cancel_notify: Notify,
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
        let client = Client::builder()
            .login_timeout(timeout)
            .build()
            .map_err(CloudflareBridgeError::from)?;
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
        Ok(Some(Self {
            app: CloudflareAccessApp::from(&app),
            url: login_url,
            login: Mutex::new(Some(login)),
            cancelled: AtomicBool::new(false),
            cancel_notify: Notify::new(),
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
        if !self.cancelled.swap(true, Ordering::SeqCst) {
            self.cancel_notify.notify_waiters();
        }
    }

    /// Waits for the user to finish signing in in their browser, returning the
    /// decrypted Access tokens.
    pub async fn wait(&self) -> Result<CloudflareTokens, CloudflareBridgeError> {
        if self.cancelled.load(Ordering::SeqCst) {
            return Err(CloudflareBridgeError::Cancelled);
        }
        let login = {
            let mut guard = self.login.lock().await;
            guard.take().ok_or(CloudflareBridgeError::Cancelled)?
        };
        let result = tokio::select! {
            biased;
            _ = self.cancel_notify.notified() => return Err(CloudflareBridgeError::Cancelled),
            res = login.wait() => res,
        };
        let tokens = result.map_err(CloudflareBridgeError::from)?;
        let expires_at = sbm_cloudflare::expires_at(&tokens.app_token);
        Ok(CloudflareTokens {
            app_token: tokens.app_token,
            org_token: tokens.org_token,
            expires_at,
        })
    }
}

/// Opaque handle for an open Cloudflare Tunnel WebSocket byte stream.
#[frb(opaque)]
pub struct CloudflareTunnelSession {
    reader: Mutex<ReadHalf<TunnelStream>>,
    writer: Arc<Mutex<Option<WriteHalf<TunnelStream>>>>,
    closed: Arc<AtomicBool>,
    close_notify: Arc<Notify>,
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
        let client = Client::new().map_err(CloudflareBridgeError::from)?;
        let timeout = Duration::from_millis(u64::from(if timeout_ms == 0 {
            DEFAULT_CONNECT_TIMEOUT_MS
        } else {
            timeout_ms
        }));
        let client_auth = Auth::from(auth);
        let stream = tokio::time::timeout(timeout, client.connect(&url, &client_auth))
            .await
            .map_err(|_| CloudflareBridgeError::Transport {
                message: format!("timed out connecting to Cloudflare tunnel '{host}'"),
            })?
            .map_err(CloudflareBridgeError::from)?;
        let (reader, writer) = split(stream);
        Ok(Self {
            reader: Mutex::new(reader),
            writer: Arc::new(Mutex::new(Some(writer))),
            closed: Arc::new(AtomicBool::new(false)),
            close_notify: Arc::new(Notify::new()),
        })
    }

    /// Reads the next chunk of bytes from the tunnel stream.
    ///
    /// Returns `Ok(None)` on clean EOF or after `close()` has been called.
    pub async fn read_chunk(&self) -> Result<Option<Vec<u8>>, CloudflareBridgeError> {
        if self.closed.load(Ordering::SeqCst) {
            return Ok(None);
        }
        let mut reader = self.reader.lock().await;
        if self.closed.load(Ordering::SeqCst) {
            return Ok(None);
        }
        let mut buf = vec![0u8; READ_BUF_SIZE];
        let read_result = tokio::select! {
            biased;
            _ = self.close_notify.notified() => return Ok(None),
            res = reader.read(&mut buf) => res,
        };
        match read_result {
            Ok(0) => Ok(None),
            Ok(n) => {
                buf.truncate(n);
                Ok(Some(buf))
            }
            Err(err) => {
                if self.closed.load(Ordering::SeqCst) {
                    Ok(None)
                } else {
                    Err(CloudflareBridgeError::Transport {
                        message: err.to_string(),
                    })
                }
            }
        }
    }

    /// Writes bytes to the tunnel stream.
    pub async fn write(&self, data: Vec<u8>) -> Result<(), CloudflareBridgeError> {
        if self.closed.load(Ordering::SeqCst) {
            return Err(CloudflareBridgeError::Closed);
        }
        if data.is_empty() {
            return Ok(());
        }
        let mut guard = self.writer.lock().await;
        if self.closed.load(Ordering::SeqCst) {
            return Err(CloudflareBridgeError::Closed);
        }
        let Some(writer) = guard.as_mut() else {
            return Err(CloudflareBridgeError::Closed);
        };
        let write_result = tokio::select! {
            biased;
            _ = self.close_notify.notified() => return Err(CloudflareBridgeError::Closed),
            res = writer.write_all(&data) => res,
        };
        write_result.map_err(|err| CloudflareBridgeError::Transport {
            message: err.to_string(),
        })
    }

    /// Flushes any buffered outbound WebSocket frames.
    pub async fn flush(&self) -> Result<(), CloudflareBridgeError> {
        if self.closed.load(Ordering::SeqCst) {
            return Err(CloudflareBridgeError::Closed);
        }
        let mut guard = self.writer.lock().await;
        let Some(writer) = guard.as_mut() else {
            return Err(CloudflareBridgeError::Closed);
        };
        let flush_result = tokio::select! {
            biased;
            _ = self.close_notify.notified() => return Err(CloudflareBridgeError::Closed),
            res = writer.flush() => res,
        };
        flush_result.map_err(|err| CloudflareBridgeError::Transport {
            message: err.to_string(),
        })
    }

    /// Closes the tunnel stream idempotently and wakes any blocked readers or writers.
    #[frb(sync)]
    pub fn close(&self) {
        if self.closed.swap(true, Ordering::SeqCst) {
            return;
        }
        self.close_notify.notify_waiters();
        let writer = Arc::clone(&self.writer);
        if let Ok(handle) = tokio::runtime::Handle::try_current() {
            handle.spawn(async move {
                if let Some(mut w) = writer.lock().await.take() {
                    let _ = w.shutdown().await;
                }
            });
        }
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
            org_token: "super-secret-org-token".to_string(),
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
        assert!(svc_dbg.contains("svc-id.access"));
        assert!(!svc_dbg.contains("svc-secret-value"));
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
