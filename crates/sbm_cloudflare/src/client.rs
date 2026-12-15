use std::sync::Arc;
use std::time::Duration;

use reqwest::redirect::Policy;
use rustls::{ClientConfig, RootCertStore};
use url::Url;

use crate::Error;

pub(crate) const USER_AGENT: &str = concat!("sbm_cloudflare/", env!("CARGO_PKG_VERSION"));

/// The `https` URL of a tunnel's public hostname. Takes a bare host name or a
/// URL.
pub fn origin(host: &str) -> Result<Url, Error> {
    let text = if host.contains("://") {
        host.to_owned()
    } else {
        format!("https://{host}")
    };
    let url = Url::parse(&text).map_err(|_| Error::Url("not a host name"))?;
    if url.host_str().is_none() {
        return Err(Error::Url("no host"));
    }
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
    pub(crate) login_timeout: Duration,
}

impl Client {
    pub fn new() -> Result<Self, Error> {
        Self::builder().build()
    }

    pub fn builder() -> ClientBuilder {
        ClientBuilder::default()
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
    login_timeout: Duration,
    tls: Option<ClientConfig>,
}

impl Default for ClientBuilder {
    fn default() -> Self {
        Self {
            endpoints: Endpoints::default(),
            login_timeout: Duration::from_secs(600),
            tls: None,
        }
    }
}

impl ClientBuilder {
    /// How long [`crate::Login::wait`] waits. Ten minutes by default.
    pub fn login_timeout(mut self, timeout: Duration) -> Self {
        self.login_timeout = timeout;
        self
    }

    /// TLS settings of your own, instead of the Mozilla roots.
    pub fn tls_config(mut self, config: ClientConfig) -> Self {
        self.tls = Some(config);
        self
    }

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
            None => {
                let roots = RootCertStore::from_iter(webpki_roots::TLS_SERVER_ROOTS.iter().cloned());
                // The provider is named, so no process-wide default is needed.
                // `ring` has no post-quantum key exchange; a caller who wants
                // it passes `tls_config`.
                #[allow(deprecated)]
                let provider = rustls::crypto::ring::default_provider();
                ClientConfig::builder_with_provider(Arc::new(provider))
                    .with_safe_default_protocol_versions()?
                    .with_root_certificates(roots)
                    .with_no_client_auth()
            }
        };
        let http = reqwest::Client::builder()
            .tls_backend_preconfigured(tls.clone())
            .redirect(Policy::none())
            .user_agent(USER_AGENT)
            .connect_timeout(Duration::from_secs(15))
            .build()?;
        Ok(Client {
            http,
            tls: Arc::new(tls),
            endpoints: self.endpoints,
            login_timeout: self.login_timeout,
        })
    }
}
