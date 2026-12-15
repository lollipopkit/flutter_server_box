use std::fmt;
use std::time::Duration;

use base64::Engine;
use base64::engine::general_purpose::{STANDARD, URL_SAFE};
use crypto_box::aead::Aead;
use crypto_box::{PublicKey, SalsaBox, SecretKey};
use serde::Deserialize;
use tokio::time::{Instant, sleep, timeout_at};
use url::Url;

use crate::{App, Client, Error};

const TRANSFER: &str = "https://login.cloudflareaccess.org/";
const FED_TRANSFER: &str = "https://login.fed.cloudflareaccess.org/";
/// The service holds a request open itself. This is for when it answers at once.
const POLL_PAUSE: Duration = Duration::from_secs(1);

/// What a login yields. Both are secrets.
#[derive(Clone, Deserialize)]
pub struct Tokens {
    /// For [`crate::Auth::Token`].
    pub app_token: String,
    /// The team-wide session.
    #[serde(default)]
    pub org_token: String,
}

impl fmt::Debug for Tokens {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Tokens(..)")
    }
}

/// A login waiting for the person to finish it in a browser.
pub struct Login {
    client: Client,
    url: Url,
    poll: Url,
    key: SecretKey,
}

impl Client {
    /// Starts a login to `app`, protecting `url`. Show [`Login::url`] to the
    /// person, then [`Login::wait`].
    pub fn login(&self, app: &App, url: &Url) -> Result<Login, Error> {
        self.require_secure(url)?;
        // Fresh for each login: the public half is what fetches the token.
        let mut secret = [0u8; 32];
        getrandom::fill(&mut secret).map_err(Error::Random)?;
        let key = SecretKey::from(secret);
        let public = URL_SAFE.encode(key.public_key().as_bytes());

        let mut base = url.clone();
        base.set_query(None);
        base.query_pairs_mut()
            .append_pair("aud", &app.aud)
            .append_pair("token", &public);
        let mut login = base.clone();
        login.set_path("cdn-cgi/access/cli");
        login
            .query_pairs_mut()
            .append_pair("redirect_url", base.as_str())
            .append_pair("send_org_token", "true")
            .append_pair("edge_token_transfer", "true")
            .append_pair("close_interstitial", "true");

        let store = match &self.endpoints.transfer {
            Some(url) => url.clone(),
            None if app.auth_domain.ends_with(".fed.cloudflareaccess.com") => {
                crate::origin(FED_TRANSFER)?
            }
            None => crate::origin(TRANSFER)?,
        };
        let poll = store
            .join(&format!("transfer/{public}"))
            .map_err(|_| Error::Url("bad transfer URL"))?;
        Ok(Login {
            client: self.clone(),
            url: login,
            poll,
            key,
        })
    }
}

impl Login {
    /// Where the person signs in.
    pub fn url(&self) -> &Url {
        &self.url
    }

    /// Waits for the person to sign in. Drop the future to give up.
    ///
    /// A failed request is tried again until the deadline: a phone drops them
    /// while its owner is in the browser.
    pub async fn wait(&self) -> Result<Tokens, Error> {
        let deadline = Instant::now() + self.client.login_timeout;
        timeout_at(deadline, self.poll())
            .await
            .map_err(|_| Error::LoginTimeout)?
    }

    async fn poll(&self) -> Result<Tokens, Error> {
        loop {
            let request = self
                .client
                .http
                .get(self.poll.clone())
                .timeout(Duration::from_secs(60));
            if let Ok(response) = request.send().await {
                let status = response.status();
                if status.is_server_error() {
                    return Err(Error::Transfer(status.as_u16()));
                }
                if status.as_u16() == 200 {
                    let sender = response
                        .headers()
                        .get("service-public-key")
                        .and_then(|v| v.to_str().ok())
                        .map(str::to_owned);
                    // A body cut short is read again on the next round.
                    if let Ok(body) = response.bytes().await
                        && !body.is_empty()
                    {
                        return self.open(&body, sender.as_deref());
                    }
                }
            }
            sleep(POLL_PAUSE).await;
        }
    }

    /// Opens the NaCl box the transfer service sealed to our key.
    fn open(&self, body: &[u8], sender: Option<&str>) -> Result<Tokens, Error> {
        let sender = sender.ok_or(Error::LoginResponse("no service key"))?;
        let sender: [u8; 32] = URL_SAFE
            .decode(sender)
            .ok()
            .and_then(|k| k.try_into().ok())
            .ok_or(Error::LoginResponse("bad service key"))?;
        let sealed = STANDARD
            .decode(body.trim_ascii())
            .map_err(|_| Error::LoginResponse("not base64"))?;
        let (nonce, cipher) = sealed
            .split_first_chunk::<24>()
            .ok_or(Error::LoginResponse("too short"))?;
        let plain = SalsaBox::new(&PublicKey::from(sender), &self.key)
            .decrypt(&(*nonce).into(), cipher)
            .map_err(|_| Error::LoginResponse("cannot decrypt"))?;
        let tokens: Tokens = serde_json::from_slice(&plain)
            .map_err(|_| Error::LoginResponse("unexpected content"))?;
        if tokens.app_token.is_empty() {
            return Err(Error::LoginResponse("no token"));
        }
        Ok(tokens)
    }
}
