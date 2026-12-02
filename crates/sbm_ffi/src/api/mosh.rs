//! Flutter Rust Bridge bindings for the clean-room `mosh-rs` client library.
//!
//! Exposes shell-safe `mosh-server` bootstrap helpers and an opaque async
//! UDP session handle with non-blocking synchronous writes, cursor sync for
//! local echo prediction, and UDP socket rebinding for network roaming.

use std::fmt;
use std::net::{IpAddr, SocketAddr};
use std::time::{Duration, Instant};

use flutter_rust_bridge::frb;
use mosh_rs::bootstrap::{build_server_command, parse_mosh_connect, BootstrapOptions};
use mosh_rs::client::{CloseReason, MoshConfig, MoshEvent, MoshSession, MoshWriter};
use mosh_rs::crypto::SessionKey;
use mosh_rs::predict::{PredictionMode, PredictionOverlay, TerminalCursorState};
use tokio::sync::{mpsc, Mutex};
use zeroize::Zeroizing;

/// Controls when local echo predictions are displayed in the terminal overlay.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MoshPredictionMode {
    Never,
    Adaptive,
    Always,
}

impl From<MoshPredictionMode> for PredictionMode {
    fn from(value: MoshPredictionMode) -> Self {
        match value {
            MoshPredictionMode::Never => PredictionMode::Never,
            MoshPredictionMode::Adaptive => PredictionMode::Adaptive,
            MoshPredictionMode::Always => PredictionMode::Always,
        }
    }
}

/// Parsed credentials emitted by `mosh-server` (`MOSH CONNECT <port> <key>`).
#[derive(Clone, PartialEq, Eq)]
pub struct MoshConnectData {
    pub port: u16,
    pub key: String,
}

impl fmt::Debug for MoshConnectData {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("MoshConnectData")
            .field("port", &self.port)
            .field("key", &"[REDACTED]")
            .finish()
    }
}

/// A single speculative character cell to paint above the terminal buffer.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MoshPredictedCell {
    pub row: u16,
    pub col: u16,
    pub ch: String,
    pub underline: bool,
}

/// Immutable snapshot of predicted cells and optional predicted cursor position.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MoshPredictionOverlay {
    pub cells: Vec<MoshPredictedCell>,
    pub cursor_row: Option<u16>,
    pub cursor_col: Option<u16>,
}

impl From<PredictionOverlay> for MoshPredictionOverlay {
    fn from(overlay: PredictionOverlay) -> Self {
        let (cursor_row, cursor_col) = match overlay.cursor {
            Some((r, c)) => (Some(r), Some(c)),
            None => (None, None),
        };
        Self {
            cells: overlay
                .cells
                .into_iter()
                .map(|cell| MoshPredictedCell {
                    row: cell.row,
                    col: cell.col,
                    ch: cell.ch.to_string(),
                    underline: cell.underline,
                })
                .collect(),
            cursor_row,
            cursor_col,
        }
    }
}

/// Events emitted by an active [`MoshBridgeSession`].
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum MoshBridgeEvent {
    Output {
        data: Vec<u8>,
    },
    Resize {
        cols: u16,
        rows: u16,
    },
    Prediction {
        overlay: MoshPredictionOverlay,
    },
    Status {
        connected: bool,
        srtt_ms: Option<u32>,
        last_contact_ms: u64,
    },
    Closed {
        remote_exit: bool,
        error: Option<String>,
    },
}

/// Builds a shell-agnostic SSH command that starts `mosh-server`.
#[frb(sync)]
pub fn mosh_build_server_command(
    server_binary: Option<String>,
    udp_port: Option<String>,
    bind_ssh_ip: bool,
    colors: u16,
    locale: Option<String>,
) -> Result<String, String> {
    let mut opts = BootstrapOptions::default();
    if let Some(bin) = server_binary {
        let trimmed = bin.trim();
        if !trimmed.is_empty() {
            opts.server_binary = trimmed.to_string();
        }
    }
    opts.udp_port = udp_port.and_then(|s| {
        let trimmed = s.trim();
        if trimmed.is_empty() {
            None
        } else {
            Some(trimmed.to_string())
        }
    });
    opts.bind_ssh_ip = bind_ssh_ip;
    opts.colors = if colors == 0 { 256 } else { colors };
    if let Some(loc) = locale {
        opts.locale = loc;
    }
    build_server_command(&opts).map_err(|e| e.to_string())
}

/// Parses `MOSH CONNECT <port> <key>` from `mosh-server` bootstrap output.
#[frb(sync)]
pub fn mosh_parse_connect(output: String) -> Result<Option<MoshConnectData>, String> {
    let parsed = parse_mosh_connect(&output).map_err(|e| e.to_string())?;
    Ok(parsed.map(|info| MoshConnectData {
        port: info.port,
        key: info.key.to_base64(),
    }))
}

/// Opaque async Mosh UDP session handle owned by Dart.
#[frb(opaque)]
pub struct MoshBridgeSession {
    writer: MoshWriter,
    events: Mutex<mpsc::Receiver<MoshEvent>>,
}

impl MoshBridgeSession {
    /// Resolves `host` (IP literal or DNS hostname), connects over UDP, and completes the
    /// authenticated SSP handshake within `handshake_timeout_ms`.
    #[allow(clippy::too_many_arguments)]
    pub async fn connect(
        host: String,
        port: u16,
        key: String,
        cols: u16,
        rows: u16,
        prediction_mode: MoshPredictionMode,
        handshake_timeout_ms: u32,
    ) -> Result<MoshBridgeSession, String> {
        let key = Zeroizing::new(key);
        let session_key = SessionKey::from_base64(&key).map_err(|e| e.to_string())?;
        drop(key);

        let total_timeout = if handshake_timeout_ms > 0 {
            Duration::from_millis(u64::from(handshake_timeout_ms))
        } else {
            Duration::from_secs(5)
        };
        let started = Instant::now();
        let server_addr = tokio::time::timeout(total_timeout, resolve_udp_addr(&host, port))
            .await
            .map_err(|_| format!("timed out resolving Mosh host '{host}'"))??;

        let remaining = total_timeout.saturating_sub(started.elapsed());
        if remaining.is_zero() {
            return Err("Mosh handshake timed out".to_string());
        }

        let mut config = MoshConfig::new(server_addr, session_key, cols.max(1), rows.max(1));
        config.prediction_mode = prediction_mode.into();
        config.handshake_timeout = remaining;

        let session = MoshSession::connect(config)
            .await
            .map_err(|e| e.to_string())?;
        let (writer, events) = session.split();
        Ok(Self {
            writer,
            events: Mutex::new(events),
        })
    }

    /// Awaits the next event from the background UDP task (`None` once the task ends).
    pub async fn next_event(&self) -> Option<MoshBridgeEvent> {
        let ev = self.events.lock().await.recv().await?;
        Some(match ev {
            MoshEvent::Output(data) => MoshBridgeEvent::Output { data },
            MoshEvent::Resize { cols, rows } => MoshBridgeEvent::Resize { cols, rows },
            MoshEvent::Prediction(overlay) => MoshBridgeEvent::Prediction {
                overlay: overlay.into(),
            },
            MoshEvent::Status(status) => MoshBridgeEvent::Status {
                connected: status.connected,
                srtt_ms: status.srtt_ms,
                last_contact_ms: status.last_contact_ms,
            },
            MoshEvent::Closed(reason) => match reason {
                CloseReason::LocalClose => MoshBridgeEvent::Closed {
                    remote_exit: false,
                    error: None,
                },
                CloseReason::RemoteExit => MoshBridgeEvent::Closed {
                    remote_exit: true,
                    error: None,
                },
                CloseReason::Error(msg) => MoshBridgeEvent::Closed {
                    remote_exit: false,
                    error: Some(msg),
                },
            },
        })
    }

    /// Sends raw terminal input bytes (synchronous, non-blocking).
    #[frb(sync)]
    pub fn write(&self, data: Vec<u8>) -> Result<(), String> {
        self.writer.write(data).map_err(|e| e.to_string())
    }

    /// Sends a terminal viewport resize (synchronous, non-blocking).
    #[frb(sync)]
    pub fn resize(&self, cols: u16, rows: u16) -> Result<(), String> {
        self.writer
            .resize(cols.max(1), rows.max(1))
            .map_err(|e| e.to_string())
    }

    /// Synchronizes authoritative terminal cursor & alt-screen state for prediction alignment.
    #[frb(sync)]
    pub fn sync_cursor(
        &self,
        row: u16,
        col: u16,
        cols: u16,
        rows: u16,
        in_alt_screen: bool,
    ) -> Result<(), String> {
        self.writer
            .sync_cursor(TerminalCursorState {
                row,
                col,
                cols: cols.max(1),
                rows: rows.max(1),
                in_alt_screen,
            })
            .map_err(|e| e.to_string())
    }

    /// Updates local echo prediction mode at runtime.
    #[frb(sync)]
    pub fn set_prediction_mode(&self, mode: MoshPredictionMode) -> Result<(), String> {
        self.writer
            .set_prediction_mode(mode.into())
            .map_err(|e| e.to_string())
    }

    /// Rebinds the UDP socket and transmits an immediate sync packet (roaming / resume).
    #[frb(sync)]
    pub fn rebind(&self) -> Result<(), String> {
        self.writer.rebind().map_err(|e| e.to_string())
    }

    /// Requests graceful shutdown (non-blocking, never dropped under backpressure).
    #[frb(sync)]
    pub fn close(&self) {
        self.writer.close();
    }
}

async fn resolve_udp_addr(host: &str, port: u16) -> Result<SocketAddr, String> {
    let trimmed = host.trim().trim_start_matches('[').trim_end_matches(']');
    if trimmed.is_empty() {
        return Err("empty Mosh server host".to_string());
    }
    if let Ok(ip) = trimmed.parse::<IpAddr>() {
        return Ok(SocketAddr::new(ip, port));
    }
    let mut addrs = tokio::net::lookup_host((trimmed, port))
        .await
        .map_err(|e| format!("failed to resolve Mosh host '{trimmed}': {e}"))?;
    addrs
        .next()
        .ok_or_else(|| format!("no IP addresses resolved for Mosh host '{trimmed}'"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn command_and_parse_roundtrip() {
        let cmd = mosh_build_server_command(None, Some("60000:61000".into()), true, 256, None)
            .expect("valid command");
        assert!(cmd.contains("mosh-server new -s -c 256 -p 60000:61000"));

        let parsed = mosh_parse_connect(
            "Welcome\nMOSH CONNECT 60001 4NeCCgvZFe2RnPgrcU1PQw\n".to_string(),
        )
        .expect("parse ok")
        .expect("connect line found");
        assert_eq!(parsed.port, 60001);
        assert_eq!(parsed.key, "4NeCCgvZFe2RnPgrcU1PQw");
    }

    #[test]
    fn invalid_server_binary_is_rejected() {
        let err = mosh_build_server_command(Some("mosh;id".into()), None, true, 256, None);
        assert!(err.is_err());
    }
}
