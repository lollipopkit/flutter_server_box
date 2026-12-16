use std::time::{Duration, SystemTime, UNIX_EPOCH};

use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use aws_lc_rs::signature::{RSA_PKCS1_2048_8192_SHA256, RsaPublicKeyComponents};
use serde::Deserialize;
use url::Url;

use crate::token::decode_part;
use crate::{Client, Error};

const DOMAIN_SUFFIX: &str = ".cloudflareaccess.com";
const MAX_AGE: u64 = 24 * 60 * 60;
const CLOCK_SKEW: u64 = 5 * 60;
const MAX_CERTS: usize = 1 << 20;

/// The Access application in front of a hostname.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct App {
    /// The team's login domain, `<team>.cloudflareaccess.com`.
    pub auth_domain: String,
    /// The application's audience tag.
    pub aud: String,
    /// The hostname the application is defined with, wildcards included. A
    /// token works for all of it, so it is what to key stored tokens by.
    pub hostname: String,
}

#[derive(Deserialize)]
struct Header {
    alg: String,
    kid: Option<String>,
}

#[derive(Deserialize)]
struct Claims {
    #[serde(rename = "type")]
    kind: String,
    hostname: String,
    auth_domain: String,
    aud: String,
    #[serde(default)]
    app_hostname: String,
    iat: u64,
}

#[derive(Deserialize)]
struct Keys {
    keys: Vec<Key>,
}

#[derive(Deserialize)]
struct Key {
    kid: Option<String>,
    n: Option<String>,
    e: Option<String>,
}

impl Client {
    /// Asks Cloudflare which Access application protects `url`. `None` when
    /// there is none.
    ///
    /// The answer is a token signed by the team's keys, checked here: a server
    /// that is not Cloudflare cannot name another application.
    pub async fn discover(&self, url: &Url) -> Result<Option<App>, Error> {
        self.require_secure(url)?;
        let response = self
            .http
            .head(url.clone())
            .header("cf-access-metadata-request", "true")
            .timeout(Duration::from_secs(10))
            .send()
            .await?;
        let Some(jwt) = response.headers().get("cf-access-metadata") else {
            // Busy or failing is no answer about the application.
            let status = response.status();
            if status.is_server_error() || matches!(status.as_u16(), 408 | 429) {
                return Err(Error::Discovery(status.as_u16()));
            }
            return Ok(None);
        };
        let jwt = jwt.to_str().map_err(|_| Error::Metadata("not text"))?;
        self.verify(jwt, url).await.map(Some)
    }

    async fn verify(&self, jwt: &str, url: &Url) -> Result<App, Error> {
        let mut parts = jwt.split('.');
        let (Some(header), Some(payload), Some(signature), None) =
            (parts.next(), parts.next(), parts.next(), parts.next())
        else {
            return Err(Error::Metadata("not a signed token"));
        };
        let header: Header = decode_part(header).ok_or(Error::Metadata("bad header"))?;
        if header.alg != "RS256" {
            return Err(Error::Metadata("unexpected algorithm"));
        }
        // Unverified so far: only used to find the keys, and only under
        // Cloudflare's own domain.
        let claims: Claims = decode_part(payload).ok_or(Error::Metadata("bad claims"))?;
        let auth_domain = auth_domain(&claims.auth_domain)?;
        let signature = URL_SAFE_NO_PAD
            .decode(signature)
            .map_err(|_| Error::Metadata("bad signature encoding"))?;
        let signed = &jwt.as_bytes()[..jwt.rfind('.').unwrap_or_default()];

        let keys = self.keys(&auth_domain).await?;
        let verified = keys
            .keys
            .iter()
            .filter(|k| header.kid.is_none() || k.kid == header.kid)
            .any(|k| {
                let (Some(n), Some(e)) = (&k.n, &k.e) else {
                    return false;
                };
                let (Ok(n), Ok(e)) = (URL_SAFE_NO_PAD.decode(n), URL_SAFE_NO_PAD.decode(e)) else {
                    return false;
                };
                RsaPublicKeyComponents { n, e }
                    .verify(&RSA_PKCS1_2048_8192_SHA256, signed, &signature)
                    .is_ok()
            });
        if !verified {
            return Err(Error::Metadata("signature does not verify"));
        }

        let host = url.host_str().unwrap_or_default();
        if !claims.hostname.eq_ignore_ascii_case(host) {
            return Err(Error::Metadata("issued for another host"));
        }
        if claims.kind != "match" {
            return Err(Error::Metadata("unexpected type"));
        }
        if claims.aud.is_empty() {
            return Err(Error::Metadata("no audience"));
        }
        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();
        if claims.iat == 0
            || claims.iat < now.saturating_sub(MAX_AGE)
            || claims.iat > now.saturating_add(CLOCK_SKEW)
        {
            return Err(Error::Metadata("issued too long ago or in the future"));
        }
        Ok(App {
            auth_domain,
            aud: claims.aud,
            hostname: if claims.app_hostname.is_empty() {
                claims.hostname
            } else {
                claims.app_hostname
            },
        })
    }

    async fn keys(&self, auth_domain: &str) -> Result<Keys, Error> {
        let url = match &self.endpoints.certs {
            Some(url) => url.clone(),
            None => crate::origin(&format!("https://{auth_domain}/cdn-cgi/access/certs"))?,
        };
        let mut response = self
            .http
            .get(url)
            .timeout(Duration::from_secs(10))
            .send()
            .await?;
        if !response.status().is_success() {
            return Err(Error::Metadata("cannot fetch the signing keys"));
        }
        let mut body = Vec::new();
        while let Some(chunk) = response.chunk().await? {
            if body.len() + chunk.len() > MAX_CERTS {
                return Err(Error::Metadata("signing keys too large"));
            }
            body.extend_from_slice(&chunk);
        }
        serde_json::from_slice(&body).map_err(|_| Error::Metadata("unreadable signing keys"))
    }
}

fn auth_domain(claimed: &str) -> Result<String, Error> {
    let trimmed = claimed.trim();
    if trimmed.is_empty() {
        return Err(Error::Metadata("bad auth domain"));
    }
    let url = Url::parse(&format!("https://{trimmed}"))
        .map_err(|_| Error::Metadata("bad auth domain"))?;
    if !url.username().is_empty()
        || url.password().is_some()
        || url.port().is_some()
        || url.path() != "/"
        || url.query().is_some()
        || url.fragment().is_some()
    {
        return Err(Error::Metadata("bad auth domain"));
    }
    let Some(host) = url.host_str() else {
        return Err(Error::Metadata("bad auth domain"));
    };
    let Some(prefix) = host.strip_suffix(DOMAIN_SUFFIX) else {
        return Err(Error::Metadata("auth domain is not Cloudflare Access"));
    };
    if prefix.is_empty() || prefix.split('.').any(str::is_empty) {
        return Err(Error::Metadata("bad auth domain"));
    }
    Ok(host.to_owned())
}

#[cfg(test)]
mod tests {
    use super::auth_domain;

    #[test]
    fn only_cloudflare_names_the_keys() {
        assert_eq!(
            auth_domain("Team.cloudflareaccess.com").unwrap(),
            "team.cloudflareaccess.com"
        );
        assert_eq!(
            auth_domain("team.fed.cloudflareaccess.com").unwrap(),
            "team.fed.cloudflareaccess.com"
        );
        for bad in [
            "",
            ".cloudflareaccess.com",
            "..cloudflareaccess.com",
            "a..team.cloudflareaccess.com",
            "team.cloudflareaccess.com:8443",
            "team.cloudflareaccess.com/extra",
            "team.cloudflareaccess.com?a=1",
            "team.cloudflareaccess.com#frag",
            "user@team.cloudflareaccess.com",
            "evil.example",
            "cloudflareaccess.com.evil.example",
            "team.cloudflareaccess.com@evil.example",
            "evil.example/.cloudflareaccess.com",
            "evilcloudflareaccess.com",
        ] {
            assert!(auth_domain(bad).is_err(), "{bad}");
        }
    }
}
