//! The whole flow against a stand-in for Cloudflare on loopback.

use std::convert::Infallible;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, OnceLock};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use base64::Engine;
use base64::engine::general_purpose::{STANDARD, URL_SAFE, URL_SAFE_NO_PAD};
use bytes::Bytes;
use crypto_box::aead::Aead;
use crypto_box::{PublicKey, SalsaBox, SecretKey};
use futures_util::{SinkExt, StreamExt};
use http_body_util::Full;
use hyper::body::Incoming;
use hyper::server::conn::http1;
use hyper::service::service_fn;
use hyper::{Method, Request, Response, StatusCode, header};
use hyper_util::rt::TokioIo;
use aws_lc_rs::rand::SystemRandom;
use aws_lc_rs::signature::{KeyPair, RSA_PKCS1_SHA256, RsaKeyPair};
use sbm_cloudflare::{App, Auth, Client, Error, Url};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio_tungstenite::WebSocketStream;
use tokio_tungstenite::tungstenite::{Message, handshake::derive_accept_key, protocol::Role};

const GOOD: &str = "good-token";

/// Throwaway 2048-bit RSA PKCS#8 DER test key generated solely for these unit tests.
const TEST_RSA_PKCS8_B64: &str = "\
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCYtorwXKF/hB8n\
UqvXFjsNiOqAM+2//s98iXJmOSAcFT++grkWZhcA1xBim7W+Y51dT+YTimokOdts\
qx25YRzAt0dBpNaEMt71009mADw+0ZhrD2BHxxTemn9maPajPKQPghL1eMVLlHo8\
o/KfzEL9CVVkRPB2a9acMeuLX2LnfO+6QtX4nXRaJeQgtUgWm8CZzu6F3P68hTZ4\
FJ6k3lTAydkRpDw+7W5RBWcCdVNdPkX/aA9g4dVX5uLClJMEFJJs/mKkCtgscUXb\
fOgyk19gO2Byfo2azetXiav0AdIrNKkKWe4mlJvHJAfJ1CNe+5MUlLeI0XZZB+fD\
HRDagjsLAgMBAAECggEAAN5vIqVwgzSxxK7cf43KiFdbu9se1zz9ng1ACCU3ajNf\
VpfcKsrAnXWby/aoIh/yYgfTs1rDBV7Nuevo9+oq46d2XNttxUPYXI867005oR1m\
aUFLUVtZYmbahHp5O1wucDJEnmfen4FJw1jMoZmnvr3hJbwjJpWS18lBKU2rGq/U\
oRU5zsQb0p6ltdRjtyF53aiIK66Lo00pspUrmZcCfmtjft2MYUhl2bfdzbBeKHNv\
UcB7qHtBVHKGHMeFjoiV31eArhx8b51IXzqbe0XEcLAwjTkK1V1LDEBuJk268XZ5\
hHX35wO37qWUxMlwyXNgnCblhJ5HNHInAAvlwjT8AQKBgQDL39Jn1EFYDlGOLIGZ\
EfP+DrAB/bfuz46FXPFINLhpUwNu89xkek5cp1Ac/9Ny9Crtd9k+ghOUpX8sA0S7\
CWV6ASb6175bsK1QzdBywVp2sN2hSlus9lUDdLC5mgB1ldcHoHV+D5058dC1FcNg\
ZF0IuCHnNciOsofp3MHjHkfCAQKBgQC/whDAscOyjZOS+J25SD/aE4z4GMGTmtYa\
FF0AyOZBhHimrknBEQVFwrLpZElgjhr5iYLISu9qx799ZPrN91sEmhEkDg1u4rKk\
NwrBIBRlccApXl6HHNAtYMMvt6je0D4k1H+CRlDACve6PW609ZRcueo3WzYYi0cQ\
3YqvGOLlCwKBgBxi5KPqTNLa44YdMkpC0qssFlugnQyWP6zX/QxlssuPcGnxcF1Z\
HjIOZbwz7pgR4SxBRLFMYTeQN33EUryMGWH8aRYCFhIkLm2SypQ/0b228JT1ioAx\
qDKb+8NL6wZ0P4VjVRihSe34emvMRPDV6JI/ORE9Tth3iS8JusFJxQoBAoGANoKu\
THi8DtfcKZ1vCKqXLCD+o9A1xwXu8v7y6TQy8FD+EzPcV3vFKe2M+ne9vCrpVCJZ\
ASL8KDicIMNB4Kb+QrKhSMSN4QWkjrXu4rOB2MybOadP68yvCRdGpRvqb1x3LfUS\
QjBG6DC190VbYSmmgS2AfTf6isOc8hhoQhoq9b0CgYEAyVB9geXv9kH9Wf3smGiZ\
wRza1gM5paJM1xNMq/S9n/Anr75zjZFo6/77YNDfZWXH5SMRs5qELjPw+gGt2oPK\
RKBACoa9KAP57Bcc7puJq0HO7IFqVzx9I2gKaRUPUHib1WnfhvZdbILmMu0epi7n\
1WYRULaSEwc5OnEluxa91p0=";

fn key() -> &'static RsaKeyPair {
    static KEY: OnceLock<RsaKeyPair> = OnceLock::new();
    KEY.get_or_init(|| {
        let der = STANDARD.decode(TEST_RSA_PKCS8_B64).unwrap();
        RsaKeyPair::from_pkcs8(&der).unwrap()
    })
}

#[derive(Clone)]
struct Fake {
    claims: serde_json::Value,
    alg: &'static str,
    tamper: bool,
    polls: Arc<AtomicUsize>,
    transfer_mode: TransferMode,
    /// Answers discovery with this status and no metadata.
    no_metadata: Option<StatusCode>,
}

#[derive(Clone)]
enum TransferMode {
    Normal,
    Transient503ThenOk,
    OversizedBody,
    ClientError403,
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_secs()
}

impl Fake {
    fn new() -> Self {
        Fake {
            claims: serde_json::json!({
                "type": "match",
                "hostname": "127.0.0.1",
                "auth_domain": "team.cloudflareaccess.com",
                "aud": "abc",
                "app_hostname": "*.example.com",
                "iat": now(),
            }),
            alg: "RS256",
            tamper: false,
            polls: Arc::default(),
            transfer_mode: TransferMode::Normal,
            no_metadata: None,
        }
    }

    fn jwt(&self) -> String {
        let encode = |v: &serde_json::Value| URL_SAFE_NO_PAD.encode(v.to_string());
        let head = encode(&serde_json::json!({ "alg": self.alg, "kid": "k1" }));
        let body = encode(&self.claims);
        let signed = format!("{head}.{body}");
        let mut signature = vec![0u8; key().public_key().modulus_len()];
        key()
            .sign(
                &RSA_PKCS1_SHA256,
                &SystemRandom::new(),
                signed.as_bytes(),
                &mut signature,
            )
            .unwrap();
        let body = if self.tamper {
            let mut claims = self.claims.clone();
            claims["aud"] = "other".into();
            encode(&claims)
        } else {
            body
        };
        format!("{head}.{body}.{}", URL_SAFE_NO_PAD.encode(&signature))
    }

    async fn start(self) -> (Client, Url) {
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let base = Url::parse(&format!("http://{}", listener.local_addr().unwrap())).unwrap();
        tokio::spawn(async move {
            loop {
                let Ok((tcp, _)) = listener.accept().await else {
                    return;
                };
                let fake = self.clone();
                tokio::spawn(async move {
                    let svc = service_fn(move |req| handle(req, fake.clone()));
                    let _ = http1::Builder::new()
                        .serve_connection(TokioIo::new(tcp), svc)
                        .with_upgrades()
                        .await;
                });
            }
        });
        let client = Client::builder()
            .test_endpoints(base.join("certs").unwrap(), base.clone())
            .login_timeout(Duration::from_secs(10))
            .build()
            .unwrap();
        (client, base)
    }
}

async fn handle(req: Request<Incoming>, fake: Fake) -> Result<Response<Full<Bytes>>, Infallible> {
    let resp = match (req.method(), req.uri().path()) {
        (&Method::HEAD, "/") => match fake.no_metadata {
            Some(status) => empty(status),
            None => metadata(&fake),
        },
        (&Method::GET, "/certs") => certs(),
        (&Method::GET, path) if path.starts_with("/transfer/") => {
            let public = path.trim_start_matches("/transfer/");
            transfer(&fake, public)
        }
        (&Method::GET, "/") => tunnel(req),
        _ => empty(StatusCode::NOT_FOUND),
    };
    Ok(resp)
}

fn empty(status: StatusCode) -> Response<Full<Bytes>> {
    Response::builder()
        .status(status)
        .body(Full::new(Bytes::new()))
        .unwrap()
}

fn metadata(fake: &Fake) -> Response<Full<Bytes>> {
    Response::builder()
        .status(StatusCode::OK)
        .header("cf-access-metadata", fake.jwt())
        .body(Full::new(Bytes::new()))
        .unwrap()
}

fn rsa_n_e(public: &[u8]) -> (&[u8], &[u8]) {
    fn read_tlv(buf: &[u8], expected_tag: u8) -> (&[u8], &[u8]) {
        assert_eq!(buf[0], expected_tag);
        let (len, rest) = if buf[1] & 0x80 == 0 {
            (buf[1] as usize, &buf[2..])
        } else {
            let count = (buf[1] & 0x7f) as usize;
            let mut len = 0usize;
            for &b in &buf[2..2 + count] {
                len = (len << 8) | (b as usize);
            }
            (len, &buf[2 + count..])
        };
        (&rest[..len], &rest[len..])
    }
    fn trim_leading_zero(bytes: &[u8]) -> &[u8] {
        bytes.strip_prefix(&[0]).unwrap_or(bytes)
    }
    let (seq, tail) = read_tlv(public, 0x30);
    assert!(tail.is_empty());
    let (n, rest) = read_tlv(seq, 0x02);
    let (e, tail) = read_tlv(rest, 0x02);
    assert!(tail.is_empty());
    (trim_leading_zero(n), trim_leading_zero(e))
}

fn certs() -> Response<Full<Bytes>> {
    let (n, e) = rsa_n_e(key().public_key().as_ref());
    let body = serde_json::json!({ "keys": [{
        "kid": "k1",
        "n": URL_SAFE_NO_PAD.encode(n),
        "e": URL_SAFE_NO_PAD.encode(e),
    }]})
    .to_string();
    Response::new(Full::new(Bytes::from(body)))
}

fn tunnel(req: Request<Incoming>) -> Response<Full<Bytes>> {
    let value = |name| req.headers().get(name).and_then(|v| v.to_str().ok());
    if value("cf-access-client-id") == Some("id") {
        return match value("cf-access-client-secret") {
            Some("secret") => upgrade_echo(req),
            _ => empty(StatusCode::FORBIDDEN),
        };
    }
    if value("cf-access-token") != Some(GOOD) {
        return Response::builder()
            .status(StatusCode::FOUND)
            .header(header::LOCATION, "/cdn-cgi/access/login/127.0.0.1?x=1")
            .body(Full::new(Bytes::new()))
            .unwrap();
    }
    upgrade_echo(req)
}

fn upgrade_echo(mut req: Request<Incoming>) -> Response<Full<Bytes>> {
    let key = req.headers()["sec-websocket-key"].as_bytes().to_vec();
    let upgrade = hyper::upgrade::on(&mut req);
    tokio::spawn(async move {
        let io = TokioIo::new(upgrade.await.unwrap());
        let mut socket = WebSocketStream::from_raw_socket(io, Role::Server, None).await;
        while let Some(Ok(message)) = socket.next().await {
            if let Message::Binary(data) = message {
                let _ = socket.send(Message::Ping(Default::default())).await;
                if socket.send(Message::Binary(data)).await.is_err() {
                    break;
                }
            }
        }
    });
    Response::builder()
        .status(StatusCode::SWITCHING_PROTOCOLS)
        .header(header::CONNECTION, "Upgrade")
        .header(header::UPGRADE, "websocket")
        .header(header::SEC_WEBSOCKET_ACCEPT, derive_accept_key(&key))
        .body(Full::new(Bytes::new()))
        .unwrap()
}

/// Not ready on the first poll, then the tokens sealed to the caller's key.
fn transfer(fake: &Fake, public: &str) -> Response<Full<Bytes>> {
    let attempt = fake.polls.fetch_add(1, Ordering::SeqCst);
    match fake.transfer_mode {
        TransferMode::Normal => {
            if attempt == 0 {
                return empty(StatusCode::NOT_FOUND);
            }
        }
        TransferMode::Transient503ThenOk => {
            if attempt == 0 {
                return empty(StatusCode::SERVICE_UNAVAILABLE);
            }
        }
        TransferMode::ClientError403 => {
            return empty(StatusCode::FORBIDDEN);
        }
        TransferMode::OversizedBody => {
            return Response::builder()
                .status(StatusCode::OK)
                .header("service-public-key", URL_SAFE.encode([7u8; 32]))
                .body(Full::new(Bytes::from(vec![b'A'; 300 * 1024])))
                .unwrap();
        }
    }
    let public: [u8; 32] = URL_SAFE.decode(public).unwrap().try_into().unwrap();
    let service = SecretKey::from([7u8; 32]);
    let nonce = [9u8; 24];
    let plain = serde_json::json!({ "app_token": GOOD, "org_token": "org" }).to_string();
    let mut sealed = nonce.to_vec();
    sealed.extend(
        SalsaBox::new(&PublicKey::from(public), &service)
            .encrypt(&nonce.into(), plain.as_bytes())
            .unwrap(),
    );
    Response::builder()
        .status(StatusCode::OK)
        .header(
            "service-public-key",
            URL_SAFE.encode(service.public_key().as_bytes()),
        )
        .body(Full::new(Bytes::from(STANDARD.encode(sealed))))
        .unwrap()
}

#[tokio::test]
async fn signs_in_and_carries_bytes_both_ways() {
    let (client, url) = Fake::new().start().await;
    assert!(matches!(
        client.connect(&url, &Auth::None).await,
        Err(Error::LoginRequired)
    ));

    let app = client.discover(&url).await.unwrap().unwrap();
    assert_eq!(app.aud, "abc");
    assert_eq!(app.hostname, "*.example.com");
    assert_eq!(app.auth_domain, "team.cloudflareaccess.com");

    let login = client.login(&app, &url).unwrap();
    let page = login.url();
    assert_eq!(page.path(), "/cdn-cgi/access/cli");
    let query: std::collections::HashMap<_, _> = page.query_pairs().collect();
    assert_eq!(query["aud"], "abc");
    assert!(!query.contains_key("send_org_token"));
    assert_eq!(query["edge_token_transfer"], "true");
    assert!(query["redirect_url"].contains(query["token"].trim_end_matches('=')));

    let tokens = login.wait().await.unwrap();
    assert_eq!(format!("{tokens:?}"), "Tokens(..)");

    let mut stream = client
        .connect(&url, &Auth::Token(tokens.app_token.clone()))
        .await
        .unwrap();
    // Larger than one message, so it is split and read back in pieces.
    let sent: Vec<u8> = (0..200_000u32).map(|i| i as u8).collect();
    let (mut read, mut write) = tokio::io::split(&mut stream);
    let mut received = vec![0; sent.len()];
    tokio::join!(
        async {
            write.write_all(&sent).await.unwrap();
            write.flush().await.unwrap();
        },
        async { read.read_exact(&mut received).await.unwrap() },
    );
    assert_eq!(sent, received);
}

#[tokio::test]
async fn service_token() {
    let (client, url) = Fake::new().start().await;
    let auth = |secret: &str| Auth::Service {
        id: "id".into(),
        secret: secret.into(),
    };
    assert!(client.connect(&url, &auth("secret")).await.is_ok());
    assert!(matches!(
        client.connect(&url, &auth("wrong")).await,
        Err(Error::Denied)
    ));
    assert!(matches!(
        client.connect(&url, &auth("sec\nret")).await,
        Err(Error::InvalidCredential)
    ));
}

async fn rejected(fake: Fake) {
    let (client, url) = fake.start().await;
    let result: Result<Option<App>, Error> = client.discover(&url).await;
    assert!(matches!(result, Err(Error::Metadata(_))), "{result:?}");
}

#[tokio::test]
async fn forged_metadata_is_refused() {
    let mut tampered = Fake::new();
    tampered.tamper = true;
    rejected(tampered).await;

    let mut unsigned = Fake::new();
    unsigned.alg = "none";
    rejected(unsigned).await;

    for (claim, value) in [
        ("hostname", serde_json::json!("elsewhere.example")),
        ("type", "other".into()),
        ("aud", "".into()),
        ("auth_domain", "evil.example".into()),
        ("iat", (now() - 2 * 24 * 60 * 60).into()),
        ("iat", (now() + 60 * 60).into()),
    ] {
        let mut fake = Fake::new();
        fake.claims[claim] = value;
        rejected(fake).await;
    }
}

#[tokio::test]
async fn refuses_to_send_a_token_in_the_clear() {
    let client = Client::new().unwrap();
    let url = Url::parse("http://example.com").unwrap();
    assert!(matches!(
        client.connect(&url, &Auth::Token("t".into())).await,
        Err(Error::Url(_))
    ));
}

#[tokio::test]
async fn login_retries_transient_503_and_rejects_oversized_or_403() {
    let mut transient = Fake::new();
    transient.transfer_mode = TransferMode::Transient503ThenOk;
    let (client, url) = transient.start().await;
    let app = client.discover(&url).await.unwrap().unwrap();
    let login = client.login(&app, &url).unwrap();
    let tokens = login.wait().await.unwrap();
    assert_eq!(tokens.app_token, GOOD);

    let mut oversized = Fake::new();
    oversized.transfer_mode = TransferMode::OversizedBody;
    let (client, url) = oversized.start().await;
    let app = client.discover(&url).await.unwrap().unwrap();
    let login = client.login(&app, &url).unwrap();
    assert!(matches!(
        login.wait().await,
        Err(Error::LoginResponse("response too large"))
    ));

    let mut forbidden = Fake::new();
    forbidden.transfer_mode = TransferMode::ClientError403;
    let (client, url) = forbidden.start().await;
    let app = client.discover(&url).await.unwrap().unwrap();
    let login = client.login(&app, &url).unwrap();
    assert!(matches!(login.wait().await, Err(Error::Transfer(403))));
}

#[tokio::test]
async fn discovery_failing_for_now_is_no_answer() {
    for (status, transient) in [
        (StatusCode::SERVICE_UNAVAILABLE, true),
        (StatusCode::TOO_MANY_REQUESTS, true),
        (StatusCode::NOT_FOUND, false),
    ] {
        let mut fake = Fake::new();
        fake.no_metadata = Some(status);
        let (client, url) = fake.start().await;
        let result = client.discover(&url).await;
        if transient {
            assert!(
                matches!(result, Err(Error::Discovery(code)) if code == status.as_u16()),
                "{result:?}"
            );
        } else {
            assert!(matches!(result, Ok(None)), "{result:?}");
        }
    }
}
