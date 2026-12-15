//! Connect to services behind a Cloudflare Tunnel without running `cloudflared`.
//!
//! Vendored from `rock2z/flarepass` under the Apache-2.0 license; see
//! `LICENSE` and `NOTICE`.
//!
//! This is the client half of `cloudflared access`: finding the Access
//! application in front of a hostname, signing a person in through their
//! browser, and carrying a TCP stream (SSH, usually) over a WebSocket.
//!
//! The library opens no browser, writes no file and keeps no state: the caller
//! shows [`Login::url`] and stores the [`Tokens`].
//!
//! ```no_run
//! # async fn run() -> Result<(), sbm_cloudflare::Error> {
//! use sbm_cloudflare::{Auth, Client, Error};
//!
//! let client = Client::new()?;
//! let url = sbm_cloudflare::origin("ssh.example.com")?;
//! let stream = match client.connect(&url, &Auth::None).await {
//!     Err(Error::LoginRequired) => {
//!         let app = client.discover(&url).await?.ok_or(Error::LoginRequired)?;
//!         let login = client.login(&app, &url)?;
//!         println!("Open {}", login.url());
//!         let tokens = login.wait().await?;
//!         client.connect(&url, &Auth::Token(tokens.app_token)).await?
//!     }
//!     other => other?,
//! };
//! # let _ = stream; Ok(())
//! # }
//! ```
//!
//! This project is not affiliated with Cloudflare.

mod client;
mod discover;
mod error;
mod login;
mod stream;
mod token;

pub use client::{Client, ClientBuilder, origin};
pub use discover::App;
pub use error::Error;
pub use login::{Login, Tokens};
pub use stream::{Auth, TunnelStream};
pub use token::expires_at;
pub use url::Url;
