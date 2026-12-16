use std::fmt;
use std::io;
use std::pin::Pin;
use std::task::{Context, Poll, ready};

use futures_util::{Sink, Stream};
use rustls::pki_types::ServerName;
use tokio::io::{AsyncRead, AsyncWrite, ReadBuf};
use tokio::net::TcpStream;
use tokio_rustls::TlsConnector;
use tokio_rustls::client::TlsStream;
use tokio_tungstenite::WebSocketStream;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::http::{HeaderName, HeaderValue};
use tokio_tungstenite::tungstenite::protocol::WebSocketConfig;
use tokio_tungstenite::tungstenite::{Bytes, Error as WsError, Message};
use url::{Host, Url};
use zeroize::Zeroize;

use crate::client::USER_AGENT;
use crate::{Client, Error};

const MAX_MESSAGE: usize = 32 * 1024;
const MAX_WS_BUFFER: usize = 4 * 1024 * 1024;

/// What to show Access.
#[derive(Clone, Default)]
pub enum Auth {
    /// Nothing: a tunnel with no Access application in front.
    #[default]
    None,
    /// An application token from [`crate::Login::wait`].
    Token(String),
    /// A service token.
    Service { id: String, secret: String },
}

impl Drop for Auth {
    fn drop(&mut self) {
        match self {
            Auth::None => {}
            Auth::Token(token) => token.zeroize(),
            Auth::Service { id, secret } => {
                id.zeroize();
                secret.zeroize();
            }
        }
    }
}

impl fmt::Debug for Auth {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Auth::None => "Auth::None",
            Auth::Token(_) => "Auth::Token(..)",
            Auth::Service { .. } => "Auth::Service(..)",
        })
    }
}

enum Transport {
    Plain(TcpStream),
    Tls(Box<TlsStream<TcpStream>>),
}

impl AsyncRead for Transport {
    fn poll_read(
        self: Pin<&mut Self>,
        cx: &mut Context<'_>,
        buf: &mut ReadBuf<'_>,
    ) -> Poll<io::Result<()>> {
        match self.get_mut() {
            Transport::Plain(stream) => Pin::new(stream).poll_read(cx, buf),
            Transport::Tls(stream) => Pin::new(stream.as_mut()).poll_read(cx, buf),
        }
    }
}

impl AsyncWrite for Transport {
    fn poll_write(
        self: Pin<&mut Self>,
        cx: &mut Context<'_>,
        buf: &[u8],
    ) -> Poll<io::Result<usize>> {
        match self.get_mut() {
            Transport::Plain(stream) => Pin::new(stream).poll_write(cx, buf),
            Transport::Tls(stream) => Pin::new(stream.as_mut()).poll_write(cx, buf),
        }
    }

    fn poll_flush(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<io::Result<()>> {
        match self.get_mut() {
            Transport::Plain(stream) => Pin::new(stream).poll_flush(cx),
            Transport::Tls(stream) => Pin::new(stream.as_mut()).poll_flush(cx),
        }
    }

    fn poll_shutdown(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<io::Result<()>> {
        match self.get_mut() {
            Transport::Plain(stream) => Pin::new(stream).poll_shutdown(cx),
            Transport::Tls(stream) => Pin::new(stream.as_mut()).poll_shutdown(cx),
        }
    }
}

/// The TCP stream at the far end of the tunnel.
pub struct TunnelStream {
    socket: WebSocketStream<Transport>,
    pending: Bytes,
}

impl Client {
    /// Opens a stream to the service published at `url`.
    ///
    /// Never starts a login: [`Error::LoginRequired`] says one is needed, so a
    /// background connection can fail quietly.
    pub async fn connect(&self, url: &Url, auth: &Auth) -> Result<TunnelStream, Error> {
        self.require_secure(url)?;
        let use_tls = url.scheme() != "http";
        let host = url.host().ok_or(Error::Url("no host"))?;
        let port = url.port_or_known_default().ok_or(Error::Url("no port"))?;

        let mut socket_url = url.clone();
        let scheme = if use_tls { "wss" } else { "ws" };
        socket_url
            .set_scheme(scheme)
            .map_err(|()| Error::Url("bad scheme"))?;
        let mut request = socket_url
            .as_str()
            .into_client_request()
            .map_err(websocket)?;

        let mut headers: Vec<(&'static str, &str, bool)> = vec![("user-agent", USER_AGENT, false)];
        match auth {
            Auth::None => {}
            Auth::Token(token) => headers.push(("cf-access-token", token, true)),
            Auth::Service { id, secret } => {
                headers.push(("cf-access-client-id", id, true));
                headers.push(("cf-access-client-secret", secret, true));
            }
        }
        for (name, value, sensitive) in headers {
            let mut value = HeaderValue::from_str(value).map_err(|_| Error::InvalidCredential)?;
            if sensitive {
                value.set_sensitive(true);
            }
            request
                .headers_mut()
                .insert(HeaderName::from_static(name), value);
        }

        // Nothing held back: an interactive session sends a few bytes at a time,
        // while frame/buffer ceilings prevent unbounded memory growth.
        let config = WebSocketConfig::default()
            .write_buffer_size(0)
            .max_write_buffer_size(MAX_WS_BUFFER)
            .max_message_size(Some(MAX_WS_BUFFER))
            .max_frame_size(Some(MAX_WS_BUFFER));

        let tls = self.tls.clone();
        let connect_fut = async move {
            let tcp = match &host {
                Host::Domain(domain) => TcpStream::connect((*domain, port)).await,
                Host::Ipv4(ip) => TcpStream::connect((*ip, port)).await,
                Host::Ipv6(ip) => TcpStream::connect((*ip, port)).await,
            }
            .map_err(|e| websocket(WsError::Io(e)))?;
            let _ = tcp.set_nodelay(true);

            let transport = if use_tls {
                let server_name = match &host {
                    Host::Domain(domain) => ServerName::try_from((*domain).to_owned())
                        .map_err(|_| Error::Url("invalid TLS host name"))?,
                    Host::Ipv4(ip) => ServerName::IpAddress((*ip).into()),
                    Host::Ipv6(ip) => ServerName::IpAddress((*ip).into()),
                };
                let tls_stream = TlsConnector::from(tls)
                    .connect(server_name, tcp)
                    .await
                    .map_err(|e| websocket(WsError::Io(e)))?;
                Transport::Tls(Box::new(tls_stream))
            } else {
                Transport::Plain(tcp)
            };

            let (socket, _) =
                tokio_tungstenite::client_async_with_config(request, transport, Some(config))
                    .await
                    .map_err(|error| map_ws_handshake_error(url, error))?;
            Ok(TunnelStream {
                socket,
                pending: Bytes::new(),
            })
        };

        tokio::time::timeout(self.connect_timeout, connect_fut)
            .await
            .map_err(|_| {
                websocket(WsError::Io(io::Error::new(
                    io::ErrorKind::TimedOut,
                    "timed out connecting to Cloudflare tunnel",
                )))
            })?
    }
}

fn map_ws_handshake_error(url: &Url, error: WsError) -> Error {
    match error {
        WsError::Http(response) => {
            let status = response.status().as_u16();
            let to_login = response
                .headers()
                .get("location")
                .and_then(|v| v.to_str().ok())
                .and_then(|v| url.join(v).ok())
                .is_some_and(|to| to.path().starts_with("/cdn-cgi/access/login"));
            match status {
                302 if to_login => Error::LoginRequired,
                401 | 403 => Error::Denied,
                _ => Error::Upgrade(status),
            }
        }
        other => websocket(other),
    }
}

fn websocket(error: WsError) -> Error {
    Error::WebSocket(Box::new(error))
}

fn io_error(error: WsError) -> io::Error {
    match error {
        WsError::Io(error) => error,
        WsError::ConnectionClosed | WsError::AlreadyClosed => io::ErrorKind::BrokenPipe.into(),
        other => io::Error::other(other),
    }
}

impl AsyncRead for TunnelStream {
    fn poll_read(
        mut self: Pin<&mut Self>,
        cx: &mut Context<'_>,
        buf: &mut ReadBuf<'_>,
    ) -> Poll<io::Result<()>> {
        while self.pending.is_empty() {
            match ready!(Pin::new(&mut self.socket).poll_next(cx)) {
                Some(Ok(Message::Binary(data))) => self.pending = data,
                Some(Ok(Message::Close(_))) | None => return Poll::Ready(Ok(())),
                // Pings are answered by tungstenite.
                Some(Ok(_)) => {}
                Some(Err(WsError::ConnectionClosed)) => return Poll::Ready(Ok(())),
                Some(Err(error)) => return Poll::Ready(Err(io_error(error))),
            }
        }
        let n = self.pending.len().min(buf.remaining());
        buf.put_slice(&self.pending.split_to(n));
        Poll::Ready(Ok(()))
    }
}

impl AsyncWrite for TunnelStream {
    /// Queues a binary WebSocket frame and attempts an immediate flush.
    ///
    /// Under TCP backpressure `poll_flush` may return `Poll::Pending`; callers
    /// must follow writes with `flush().await` to guarantee delivery.
    fn poll_write(
        mut self: Pin<&mut Self>,
        cx: &mut Context<'_>,
        data: &[u8],
    ) -> Poll<io::Result<usize>> {
        if data.is_empty() {
            return Poll::Ready(Ok(0));
        }
        ready!(Pin::new(&mut self.socket).poll_ready(cx)).map_err(io_error)?;
        let n = data.len().min(MAX_MESSAGE);
        Pin::new(&mut self.socket)
            .start_send(Message::Binary(Bytes::copy_from_slice(&data[..n])))
            .map_err(io_error)?;
        // Push it out now; what does not fit goes with the next flush.
        if let Poll::Ready(Err(error)) = Pin::new(&mut self.socket).poll_flush(cx) {
            return Poll::Ready(Err(io_error(error)));
        }
        Poll::Ready(Ok(n))
    }

    fn poll_flush(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<io::Result<()>> {
        Pin::new(&mut self.socket).poll_flush(cx).map_err(io_error)
    }

    fn poll_shutdown(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<io::Result<()>> {
        match ready!(Pin::new(&mut self.socket).poll_close(cx)) {
            Ok(()) | Err(WsError::ConnectionClosed | WsError::AlreadyClosed) => {
                Poll::Ready(Ok(()))
            }
            Err(error) => Poll::Ready(Err(io_error(error))),
        }
    }
}
