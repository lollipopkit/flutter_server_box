//! `POST /api/v1/exec` — run one command and hand back what it printed.
//!
//! The pages that list processes, units and containers, and the ones that run
//! a snippet or power the machine down, all want the same thing: a command
//! goes out, its output comes back. Over SSH that is a second channel on an
//! existing connection; here it is a request, which is the shape those callers
//! wanted anyway — none of them streams, and none of them types.
//!
//! Not the terminal endpoint with an `exec` message bolted on. A PTY is one
//! stream shared with whatever the user is typing, so a command written into
//! it lands in their shell and its output is indistinguishable from theirs.
//! That is why `terminal.rs` refuses an `exec` frame, and why this is a
//! separate door rather than a wider one.
//!
//! Gated on the transport rule, the same one the terminal is and for the
//! same reason: anyone who can open a shell can run anything in it, so
//! there is one decision here, not two.

use crate::api::WebError;
use crate::api::json::{ExecLimit, Json};
use std::collections::HashMap;
use std::process::Stdio;
use std::sync::Arc;

use ntex::web::{HttpRequest, HttpResponse};
use serde::{Deserialize, Serialize};
use tokio::io::{AsyncRead, AsyncReadExt, AsyncWriteExt};
use tokio::process::Command;

use super::server::AppState;
use crate::utils::process_group::Group;
use super::ws::audit::{Action, Event, Kind, Outcome};

/// The bounds on one command — how long it may run and how much of it is kept.
///
/// Resolved from `[remote_access.exec]` at startup (`core::remote_access`)
/// rather than being constants here: 60 seconds and a megabyte fit the pages
/// this endpoint was built for, and fit nothing that takes minutes or prints
/// more than that. They are the agent's decision and never the caller's — a
/// request cannot ask for more, so raising either is an operator editing the
/// config file.
pub use crate::core::remote_access::Exec as Limits;

#[derive(Deserialize)]
pub struct ExecRequest {
    /// Handed to a shell as the command to run, so it may be a pipeline or
    /// several lines. This is what the audit log records.
    cmd: String,
    /// Written to the command's own stdin — how a sudo password gets in
    /// without a terminal to type it into.
    ///
    /// Never logged, which is the point of it being a separate field: a
    /// password written into [`ExecRequest::cmd`] would land in the audit row
    /// below and in the machine's process list.
    #[serde(default)]
    stdin: Option<String>,
    /// Added to the command's environment. A field rather than `export` lines
    /// the caller prepends, so a value with a quote or a newline in it does
    /// not have to survive a round of shell quoting.
    #[serde(default)]
    env: Option<HashMap<String, String>>,
}

#[derive(Serialize)]
pub(crate) struct ExecResponse {
    /// Null when the process was killed rather than exiting.
    pub(crate) exit_code: Option<i32>,
    pub(crate) stdout: String,
    pub(crate) stderr: String,
    /// Whether either stream hit the configured output cap, so a caller knows
    /// the output it is parsing is a prefix.
    pub(crate) truncated: bool,
    /// Whether the configured timeout elapsed. The process is killed and both streams
    /// come back empty: they are read as one future together with the wait, so
    /// abandoning it abandons what was buffered too. A caller gets the fact
    /// that it timed out rather than a partial answer it might parse.
    pub(crate) timed_out: bool,
}

pub async fn exec(
    req: HttpRequest,
    body: Json<ExecRequest, ExecLimit>,
    app_state: Arc<AppState>,
) -> Result<HttpResponse, WebError> {
    let remote_ip = require!(super::machine::gate_as(Kind::Exec, &req, &app_state, "exec").await).remote_ip;

    let cmd = body.cmd.clone();
    if cmd.trim().is_empty() {
        return Ok(HttpResponse::BadRequest().build());
    }

    // Logged before it runs and by what it was asked to do, not by what it
    // did: a command that hangs or kills the agent still has to appear here.
    Event::new(Kind::Exec, Action::Open, Outcome::Ok)
        .remote_ip(remote_ip.clone())
        .subject(command_summary(&cmd))
        .record(&app_state.db)
        .await;

    match run(
        &cmd,
        body.stdin.as_deref(),
        body.env.as_ref(),
        &app_state.remote_access.exec,
    )
    .await
    {
        Ok(resp) => Ok(HttpResponse::Ok().json(&resp)),
        Err(e) => {
            Event::new(Kind::Exec, Action::Close, Outcome::Error)
                .remote_ip(remote_ip)
                .detail(e.to_string())
                .record(&app_state.db)
                .await;
            Ok(HttpResponse::InternalServerError().build())
        }
    }
}

pub(crate) use sbm_mcp::machine::command_summary;

/// Runs [cmd] in a shell under [limits]. Also what the machine-management
/// endpoints (`api::machine`) run their commands through, so a command they
/// build is bounded exactly as one sent to `/exec` is.
pub(crate) async fn run(
    cmd: &str,
    stdin: Option<&str>,
    env: Option<&HashMap<String, String>>,
    limits: &Limits,
) -> std::io::Result<ExecResponse> {
    let (shell, flag) = shell();
    let mut command = Command::new(shell);
    command
        .arg(flag)
        .arg(cmd)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    // Added to the agent's own environment rather than replacing it: the
    // command still needs a `PATH`, and the caller is naming a few variables,
    // not describing the whole environment it wants.
    if let Some(env) = env {
        command.envs(env);
    }
    // A timeout ends what the shell started too, not the shell alone.
    let mut group = Group::spawn(&mut command)?;
    let child = group.child();

    let pipe = child.stdin.take();
    let feed = async move {
        if let Some(mut pipe) = pipe {
            if let Some(data) = stdin {
                // A command that exits without reading closes the pipe, and
                // writing to a closed pipe is that command's answer, not a
                // failure of this request: the output it did produce is still
                // worth returning.
                if let Err(e) = pipe.write_all(data.as_bytes()).await
                    && e.kind() != std::io::ErrorKind::BrokenPipe
                {
                    tracing::debug!("exec stdin: {e}");
                }
            }
            // Closed either way: a command reading stdin would otherwise wait
            // for input that is never coming, and take the timeout to find out.
            drop(pipe);
        }
    };

    let stdout = child.stdout.take().expect("piped stdout");
    let stderr = child.stderr.take().expect("piped stderr");
    // All pipes must make progress together. Feeding stdin first can deadlock
    // with a child that fills stdout before consuming its input. Reap the
    // leader only after stdout/stderr close so a shell that exits early while
    // a background child holds the pipes open cannot clear `child.id()` before
    // `group.stop()` kills the process group on timeout.
    let output = match tokio::time::timeout(limits.timeout, async {
        let (_, out, err) = tokio::try_join!(
            async {
                feed.await;
                Ok::<_, std::io::Error>(())
            },
            read_capped(stdout, limits.max_output_bytes),
            read_capped(stderr, limits.max_output_bytes),
        )?;
        let status = child.wait().await?;
        Ok::<_, std::io::Error>((out, err, status))
    })
    .await
    {
        Ok(Ok(output)) => {
            group.reaped();
            output
        }
        Ok(Err(e)) => {
            group.stop().await;
            return Err(e);
        }
        Err(_) => {
            // What is lost is whatever it had buffered, which is the price of
            // not waiting forever.
            group.stop().await;
            return Ok(ExecResponse {
                exit_code: None,
                stdout: String::new(),
                stderr: String::new(),
                truncated: false,
                timed_out: true,
            });
        }
    };

    let ((stdout, out_cut), (stderr, err_cut), status) = output;
    Ok(ExecResponse {
        exit_code: status.code(),
        stdout,
        stderr,
        truncated: out_cut || err_cut,
        timed_out: false,
    })
}

/// Keep only a prefix, but drain the rest so the child can still exit.
async fn read_capped(
    mut reader: impl AsyncRead + Unpin,
    max: usize,
) -> std::io::Result<(String, bool)> {
    // One lookahead byte preserves cap's UTF-8 boundary behavior.
    let limit = max.saturating_add(1);
    let mut kept = Vec::new();
    let mut chunk = [0u8; 8192];
    loop {
        let count = reader.read(&mut chunk).await?;
        if count == 0 {
            break;
        }
        let take = count.min(limit.saturating_sub(kept.len()));
        kept.extend_from_slice(&chunk[..take]);
    }
    Ok(cap(kept, max))
}

/// Lossy on purpose: a command's output is bytes, and refusing to report
/// anything because one of them is not UTF-8 helps nobody.
fn cap(bytes: Vec<u8>, max: usize) -> (String, bool) {
    if bytes.len() <= max {
        return (String::from_utf8_lossy(&bytes).into_owned(), false);
    }
    let mut end = max;
    while end > 0 && (bytes[end] & 0b1100_0000) == 0b1000_0000 {
        end -= 1;
    }
    (String::from_utf8_lossy(&bytes[..end]).into_owned(), true)
}

/// The shell to hand the command to, and the switch that means "this is the
/// command" — `cmd.exe` spells it `/C`, and given `-c` it looks for a file by
/// that name and fails without running anything.
///
/// `/bin/sh` rather than the account's login shell: this runs one command and
/// reads its output, so what matters is that the syntax is the one callers
/// write, not that it matches an interactive session.
fn shell() -> (&'static str, &'static str) {
    if cfg!(windows) {
        ("cmd", "/C")
    } else {
        ("/bin/sh", "-c")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio::io::AsyncWriteExt;

    #[tokio::test]
    async fn capped_reads_preserve_utf8_and_lossy_boundaries() {
        let bytes = b"a\xe4\xb8\xad\xffz";
        for max in 0..=bytes.len() + 1 {
            assert_eq!(
                read_capped(bytes.as_slice(), max).await.unwrap(),
                cap(bytes.to_vec(), max)
            );
        }
    }

    #[tokio::test]
    async fn capped_reads_drain_output_beyond_the_pipe_capacity() {
        let (mut writer, reader) = tokio::io::duplex(128);
        let writing = async move {
            for _ in 0..1024 {
                writer.write_all(&[b'x'; 1024]).await.unwrap();
            }
        };
        let reading = read_capped(reader, 32);
        let ((), result) = tokio::time::timeout(std::time::Duration::from_secs(5), async {
            tokio::join!(writing, reading)
        })
        .await
        .unwrap();
        assert_eq!(result.unwrap(), ("x".repeat(32), true));
    }

    #[cfg(unix)]
    #[tokio::test]
    async fn a_timeout_stops_what_the_shell_started() {
        use crate::utils::process_group::test_support::DescendantProbe;
        use std::time::Duration;

        let mut probe = DescendantProbe::new();
        let cmd = format!("{} sleep 30", probe.spawn_snippet(false));
        let limits = Limits { timeout: Duration::from_millis(1200), max_output_bytes: 1024, max_request_bytes: 1024 };
        let resp = run(&cmd, None, None, &limits).await.unwrap();
        assert!(resp.timed_out);
        probe.assert_terminated(Duration::from_secs(2)).await;
    }

    #[cfg(unix)]
    #[tokio::test]
    async fn a_timeout_stops_background_child_after_shell_exits() {
        use crate::utils::process_group::test_support::DescendantProbe;
        use std::time::Duration;

        let mut probe = DescendantProbe::new();
        let cmd = probe.spawn_snippet(false);
        let limits = Limits { timeout: Duration::from_millis(1200), max_output_bytes: 1024, max_request_bytes: 1024 };
        let resp = run(&cmd, None, None, &limits).await.unwrap();
        assert!(resp.timed_out);
        probe.assert_terminated(Duration::from_secs(2)).await;
    }

    #[cfg(unix)]
    #[tokio::test]
    async fn a_timeout_escalates_to_sigkill_for_sigterm_resistant_descendant() {
        use crate::utils::process_group::test_support::{DescendantProbe, is_alive};
        use std::time::Duration;

        let mut probe = DescendantProbe::new();
        let cmd = format!("{} sleep 30", probe.spawn_snippet(true));
        let limits = Limits { timeout: Duration::from_millis(1200), max_output_bytes: 1024, max_request_bytes: 1024 };
        let resp = run(&cmd, None, None, &limits).await.unwrap();
        assert!(resp.timed_out);
        let pid = probe.wait_for_pid(Duration::from_secs(2)).await;
        tokio::time::sleep(Duration::from_millis(200)).await;
        assert!(is_alive(pid), "SIGTERM-resistant descendant {pid} died before SIGKILL escalation");
        // Group::stop waits 3s before escalating to SIGKILL.
        probe.assert_terminated(Duration::from_secs(6)).await;
    }
}
