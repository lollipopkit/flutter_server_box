use std::sync::{Arc, OnceLock};
use std::time::Duration;

use reqwest::redirect::Policy;
use rustls::crypto::aws_lc_rs::default_provider;
use rustls::{ClientConfig, RootCertStore};
use url::Url;

use crate::Error;

pub(crate) const USER_AGENT: &str = concat!("sbm_cloudflare/", env!("CARGO_PKG_VERSION"));
const DEFAULT_CONNECT_TIMEOUT: Duration = Duration::from_secs(15);

fn default_tls_config() -> Result<Arc<ClientConfig>, Error> {
    static DEFAULT_TLS: OnceLock<Arc<ClientConfig>> = OnceLock::new();
    if let Some(tls) = DEFAULT_TLS.get() {
        return Ok(Arc::clone(tls));
    }
    let roots = RootCertStore::from_iter(webpki_roots::TLS_SERVER_ROOTS.iter().cloned());
    // The provider is named, so no process-wide default is needed.
    let provider = default_provider();
    let tls = Arc::new(
        ClientConfig::builder_with_provider(Arc::new(provider))
            .with_safe_default_protocol_versions()?
            .with_root_certificates(roots)
            .with_no_client_auth(),
    );
    let _ = DEFAULT_TLS.set(Arc::clone(&tls));
    Ok(tls)
}

/// The `https` URL of a tunnel's public hostname. Takes a bare host name or a
/// URL.
pub fn origin(host: &str) -> Result<Url, Error> {
    let trimmed = host.trim();
    if trimmed.is_empty() {
        return Err(Error::Url("no host"));
    }
    let text = if trimmed.contains("://") {
        trimmed.to_owned()
    } else {
        format!("https://{trimmed}")
    };
    let mut url = Url::parse(&text).map_err(|_| Error::Url("not a host name"))?;
    if !url.username().is_empty() || url.password().is_some() {
        return Err(Error::Url("userinfo is not allowed"));
    }
    if url.host_str().is_none_or(str::is_empty) {
        return Err(Error::Url("no host"));
    }
    url.set_fragment(None);
    Ok(url)
}

/// Overrides of the Cloudflare services, for tests against a stand-in.
#[derive(Clone, Default)]
pub(crate) struct Endpoints {
    pub certs: Option<Url>,
    pub transfer: Option<Url>,
    pub plaintext: bool,
}

#[derive(Clone)]
pub struct Client {
    /// Follows no redirect: a redirect from Access is an answer.
    pub(crate) http: reqwest::Client,
    pub(crate) tls: Arc<ClientConfig>,
    pub(crate) endpoints: Endpoints,
    pub(crate) connect_timeout: Duration,
    pub(crate) login_timeout: Duration,
}

impl Client {
    pub fn new() -> Result<Self, Error> {
        Self::builder().build()
    }

    pub fn builder() -> ClientBuilder {
        ClientBuilder::default()
    }

    /// Returns a lightweight clone sharing the HTTP pool and TLS config, with
    /// an overridden login timeout.
    pub fn with_login_timeout(&self, timeout: Duration) -> Self {
        let mut cloned = self.clone();
        cloned.login_timeout = timeout;
        cloned
    }

    /// Returns a lightweight clone sharing the HTTP pool and TLS config, with
    /// an overridden tunnel connect timeout.
    pub fn with_connect_timeout(&self, timeout: Duration) -> Self {
        let mut cloned = self.clone();
        cloned.connect_timeout = timeout;
        cloned
    }

    pub(crate) fn require_secure(&self, url: &Url) -> Result<(), Error> {
        match url.scheme() {
            "https" => Ok(()),
            "http" if self.endpoints.plaintext => Ok(()),
            // A token must not travel in the clear.
            _ => Err(Error::Url("only https is supported")),
        }
    }
}

pub struct ClientBuilder {
    endpoints: Endpoints,
    connect_timeout: Duration,
    login_timeout: Duration,
    tls: Option<Arc<ClientConfig>>,
}

impl Default for ClientBuilder {
    fn default() -> Self {
        Self {
            endpoints: Endpoints::default(),
            connect_timeout: DEFAULT_CONNECT_TIMEOUT,
            login_timeout: Duration::from_secs(600),
            tls: None,
        }
    }
}

impl ClientBuilder {
    /// How long TCP/TLS/WebSocket connection establishment may take.
    pub fn connect_timeout(mut self, timeout: Duration) -> Self {
        self.connect_timeout = timeout;
        self
    }

    /// How long [`crate::Login::wait`] waits. Ten minutes by default.
    pub fn login_timeout(mut self, timeout: Duration) -> Self {
        self.login_timeout = timeout;
        self
    }

    /// TLS settings of your own, instead of the Mozilla roots.
    pub fn tls_config(mut self, config: ClientConfig) -> Self {
        self.tls = Some(Arc::new(config));
        self
    }

    #[cfg(any(test, feature = "test-utils"))]
    #[doc(hidden)]
    pub fn test_endpoints(mut self, certs: Url, transfer: Url) -> Self {
        self.endpoints = Endpoints {
            certs: Some(certs),
            transfer: Some(transfer),
            plaintext: true,
        };
        self
    }

    pub fn build(self) -> Result<Client, Error> {
        let tls = match self.tls {
            Some(tls) => tls,
            None => default_tls_config()?,
        };
        let mut builder = reqwest::Client::builder()
            .tls_backend_preconfigured((*tls).clone())
            .redirect(Policy::none())
            .user_agent(USER_AGENT)
            .connect_timeout(self.connect_timeout);
        if self.endpoints.plaintext {
            // Test stand-ins run on loopback and must not go through a system proxy.
            builder = builder.no_proxy();
        }
        let http = builder.build()?;
        Ok(Client {
            http,
            tls,
            endpoints: self.endpoints,
            connect_timeout: self.connect_timeout,
            login_timeout: self.login_timeout,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::origin;

    #[test]
    fn origin_rejects_userinfo_and_strips_fragment() {
        assert!(origin("user:pass@ssh.example.com").is_err());
        assert!(origin("https://user@ssh.example.com").is_err());
        assert!(origin("").is_err());
        assert!(origin("   ").is_err());
        let url = origin("https://ssh.example.com/path#frag").unwrap();
        assert_eq!(url.as_str(), "https://ssh.example.com/path");
    }
}
