//! HTTP clients that reach this machine directly.
//!
//! reqwest takes the system's proxy, and on macOS it reads the proxy without
//! its exceptions (hyper-util's `Matcher::from_system`): a request to
//! 127.0.0.1 went to the proxy, which answered for the service itself — a 503
//! once it was busy. A service on this machine is never one to reach through
//! a proxy, so each client is built twice and the address picks.
//!
//! TODO: remove the cause once hyper-util reads macOS's bypass list
//! (`kSCPropNetProxiesExceptionsList`, as it reads Windows' `ProxyOverride`);
//! until then the rest of that list (LAN addresses, `*.local`) still goes to
//! the proxy.

use reqwest::{Client, ClientBuilder, Method, RequestBuilder};

/// The agent's rustls crypto provider (ring).
///
/// TODO: remove allow once monitor migrates from ring to aws-lc-rs.
#[allow(deprecated)]
pub fn crypto_provider() -> rustls::crypto::CryptoProvider {
    rustls::crypto::ring::default_provider()
}

/// reqwest is built without a crypto provider; the agent's is ring, made the
/// process default before any client is built (two rustls providers cannot
/// both be). An error says it is installed already.
pub fn install_crypto() {
    let _ = crypto_provider().install_default();
}

/// Whether [url] names this machine: `localhost`, a loopback address, or the
/// unspecified one (`0.0.0.0`, `::`), which a connection takes for this host.
pub fn is_loopback(url: &url::Url) -> bool {
    match url.host() {
        Some(url::Host::Domain(d)) => d.eq_ignore_ascii_case("localhost"),
        Some(url::Host::Ipv4(ip)) => ip.is_loopback() || ip.is_unspecified(),
        Some(url::Host::Ipv6(ip)) => {
            crate::core::trusted_proxies::is_loopback_ip(std::net::IpAddr::V6(ip))
                || ip.is_unspecified()
                || ip.to_ipv4_mapped().is_some_and(|v4| v4.is_unspecified())
        }
        None => false,
    }
}

/// One client recipe, built for this machine (no proxy) and for the rest.
#[derive(Clone)]
pub struct Clients {
    local: Client,
    remote: Client,
}

impl Clients {
    pub fn build(recipe: impl Fn() -> ClientBuilder) -> reqwest::Result<Self> {
        install_crypto();
        Ok(Self { local: recipe().no_proxy().build()?, remote: recipe().build()? })
    }

    pub fn local(&self) -> &Client {
        &self.local
    }

    pub fn remote(&self) -> &Client {
        &self.remote
    }

    pub fn for_url(&self, url: &url::Url) -> &Client {
        if is_loopback(url) { &self.local } else { &self.remote }
    }

    /// A request to [url]; one that does not parse fails when sent.
    pub fn request(&self, method: Method, url: impl AsRef<str>) -> RequestBuilder {
        let url = url.as_ref();
        let client = match url::Url::parse(url) {
            Ok(u) => self.for_url(&u),
            Err(_) => &self.remote,
        };
        client.request(method, url)
    }

    pub fn get(&self, url: impl AsRef<str>) -> RequestBuilder {
        self.request(Method::GET, url)
    }

    pub fn post(&self, url: impl AsRef<str>) -> RequestBuilder {
        self.request(Method::POST, url)
    }

    pub fn put(&self, url: impl AsRef<str>) -> RequestBuilder {
        self.request(Method::PUT, url)
    }

    pub fn patch(&self, url: impl AsRef<str>) -> RequestBuilder {
        self.request(Method::PATCH, url)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn this_machine_is_named_by_localhost_or_a_loopback_address() {
        let loopback = |s: &str| is_loopback(&url::Url::parse(s).unwrap());
        for url in ["http://localhost:1/", "http://LOCALHOST/", "http://127.0.0.1:8080/", "http://127.9.9.9/", "http://[::1]:3/", "http://0.0.0.0:8080/"] {
            assert!(loopback(url), "{url}");
        }
        for url in ["http://localhost.example/", "http://10.0.0.1/", "https://example.com/", "http://[::2]/"] {
            assert!(!loopback(url), "{url}");
        }
    }

    #[tokio::test]
    async fn a_proxy_never_answers_for_this_machine() {
        use tokio::io::{AsyncReadExt, AsyncWriteExt};
        // A "proxy" that answers 503 to anything, and a service that answers
        // 200: the recipe names the proxy, as the system's would.
        async fn answer(status: &'static str) -> String {
            let l = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
            let addr = l.local_addr().unwrap();
            tokio::spawn(async move {
                while let Ok((mut s, _)) = l.accept().await {
                    let mut buf = [0; 1024];
                    let _ = s.read(&mut buf).await;
                    let _ = s.write_all(format!("HTTP/1.1 {status}\r\ncontent-length: 0\r\n\r\n").as_bytes()).await;
                }
            });
            format!("http://{addr}/")
        }
        let proxy = answer("503 Service Unavailable").await;
        let service = answer("200 OK").await;
        let clients = Clients::build(|| Client::builder().proxy(reqwest::Proxy::all(&proxy).unwrap())).unwrap();
        assert_eq!(clients.get(&service).send().await.unwrap().status(), 200);
        // Elsewhere, the proxy is what is reached.
        assert_eq!(clients.get("http://example.invalid/").send().await.unwrap().status(), 503);
    }
}
