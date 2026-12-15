use std::fmt;
use std::io;
use std::pin::Pin;
use std::task::{Context, Poll, ready};

use futures_util::{Sink, Stream};
use tokio::io::{AsyncRead, AsyncWrite, ReadBuf};
use tokio::net::TcpStream;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::http::{HeaderName, HeaderValue};
use tokio_tungstenite::tungstenite::protocol::WebSocketConfig;
use tokio_tungstenite::tungstenite::{Bytes, Error as WsError, Message};
use tokio_tungstenite::{Connector, MaybeTlsStream, WebSocketStream};
use url::Url;

use crate::client::USER_AGENT;
use crate::{Client, Error};

const MAX_MESSAGE: usize = 32 * 1024;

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

impl fmt::Debug for Auth {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Auth::None => "Auth::None",
            Auth::Token(_) => "Auth::Token(..)",
            Auth::Service { .. } => "Auth::Service(..)",
        })
    }
}

/// The TCP stream at the far end of the tunnel.
pub struct TunnelStream {
    socket: WebSocketStream<MaybeTlsStream<TcpStream>>,
    pending: Bytes,
}

impl Client {
    /// Opens a stream to the service published at `url`.
    ///
    /// Never starts a login: [`Error::LoginRequired`] says one is needed, so a
    /// background connection can fail quietly.
    pub async fn connect(&self, url: &Url, auth: &Auth) -> Result<TunnelStream, Error> {
        self.require_secure(url)?;
        let mut socket_url = url.clone();
        let scheme = if url.scheme() == "http" { "ws" } else { "wss" };
        socket_url
            .set_scheme(scheme)
            .map_err(|()| Error::Url("bad scheme"))?;
        let mut request = socket_url
            .as_str()
            .into_client_request()
            .map_err(websocket)?;

        let mut headers = vec![("user-agent", USER_AGENT)];
        match auth {
            Auth::None => {}
            Auth::Token(token) => headers.push(("cf-access-token", token)),
            Auth::Service { id, secret } => {
                headers.push(("cf-access-client-id", id));
                headers.push(("cf-access-client-secret", secret));
            }
        }
        for (name, value) in headers {
            let value = HeaderValue::from_str(value).map_err(|_| Error::Denied)?;
            request
                .headers_mut()
                .insert(HeaderName::from_static(name), value);
        }

        // Nothing held back: an interactive session sends a few bytes at a time.
        let config = WebSocketConfig::default().write_buffer_size(0);
        let connector = Connector::Rustls(self.tls.clone());
        let (socket, _) = tokio_tungstenite::connect_async_tls_with_config(
            request,
            Some(config),
            true,
            Some(connector),
        )
        .await
        .map_err(|error| match error {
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
        })?;
        Ok(TunnelStream {
            socket,
            pending: Bytes::new(),
        })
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
