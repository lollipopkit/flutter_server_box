/// Why an operation failed. Branch on the variant, never on the text.
#[derive(Debug, thiserror::Error)]
#[non_exhaustive]
pub enum Error {
    /// Cloudflare Access redirected to its login page: there is no token, or
    /// the one given has expired or been revoked.
    #[error("Cloudflare Access requires a login")]
    LoginRequired,
    /// Access refused the credentials, usually a service token.
    #[error("Cloudflare Access denied the request")]
    Denied,
    /// A credential holds characters an HTTP header cannot carry; nothing was sent.
    #[error("credential is not a valid header value")]
    InvalidCredential,
    /// Asking which application protects a host failed for now.
    #[error("Access discovery answered with HTTP status {0}")]
    Discovery(u16),
    /// The server answered the WebSocket upgrade with something else.
    #[error("WebSocket upgrade failed with HTTP status {0}")]
    Upgrade(u16),
    /// Nobody finished signing in before the deadline.
    #[error("timed out waiting for the login")]
    LoginTimeout,
    /// The token transfer service failed.
    #[error("token transfer service answered with HTTP status {0}")]
    Transfer(u16),
    /// What came back from the transfer service could not be read.
    #[error("invalid login response: {0}")]
    LoginResponse(&'static str),
    /// The application's signed metadata did not hold up.
    #[error("invalid Access metadata: {0}")]
    Metadata(&'static str),
    #[error("invalid URL: {0}")]
    Url(&'static str),
    #[error(transparent)]
    Http(#[from] reqwest::Error),
    #[error(transparent)]
    WebSocket(Box<tokio_tungstenite::tungstenite::Error>),
    #[error("TLS setup failed: {0}")]
    Tls(#[from] rustls::Error),
    #[error("no secure random numbers: {0}")]
    Random(getrandom::Error),
}
