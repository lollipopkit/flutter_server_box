//! Runs one command for a task: in a shell, as the agent's user (through
//! `sudo` when asked, the password on stdin), its output line by line as it
//! comes so a page can show it, and the whole process group stopped when the
//! task is.
//!
//! The shell is `/bin/sh` on Unix and Windows PowerShell on Windows, where
//! there is no `sudo` and the process tree is a job object (`utils::job`).

use std::process::Stdio;
use std::time::{Duration, Instant};

use fl_pi_llm::host::Cancel;
use tokio::io::{AsyncBufReadExt, AsyncRead, AsyncReadExt, AsyncWriteExt, BufReader};
use tokio::process::Command;
use tokio::sync::mpsc;

use crate::utils::process_group::Group;

/// The longest line kept; the rest of it is dropped.
const MAX_LINE: usize = 8 << 10;

/// Which stream a line came from.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Stream {
    Out,
    Err,
}

#[derive(Debug)]
pub struct Finished {
    /// `None` when it was killed.
    pub exit_code: Option<i32>,
    pub timed_out: bool,
    pub cancelled: bool,
    pub duration: Duration,
}

/// What [`run`] runs.
pub struct Spec<'a> {
    pub command: &'a str,
    /// Through `sudo -S` with this password on stdin.
    pub sudo_password: Option<&'a str>,
    pub timeout: Duration,
}

/// Runs [spec], sending each line to [lines] as it is read. Ends when the
/// command does, when [timeout] passes or when [cancel] fires; the latter two
/// stop the whole process group.
pub async fn run(spec: Spec<'_>, lines: mpsc::UnboundedSender<(Stream, String)>, cancel: &Cancel) -> std::io::Result<Finished> {
    let started = Instant::now();
    #[cfg(windows)]
    let mut command = match spec.sudo_password {
        Some(_) => return Err(std::io::Error::new(std::io::ErrorKind::Unsupported, "sudo does not exist on Windows")),
        None => powershell(spec.command),
    };
    #[cfg(not(windows))]
    let mut command = match spec.sudo_password {
        // `-k`: the password is checked now, never a cached credential; `-p ''`:
        // no prompt in the output; `--`: the rest is the command. The password
        // is sudo's stdin and never the command's: when sudo does not ask
        // (`NOPASSWD`), the line would otherwise be there for the command to
        // read and print, which is to say for the model.
        Some(_) => {
            let mut c = Command::new("sudo");
            c.args(["-S", "-k", "-p", "", "--", "/bin/sh", "-c"])
                .arg(format!("exec </dev/null\n{}", spec.command))
                .env("LC_ALL", "")
                .env("LC_MESSAGES", "C")
                .env("LANGUAGE", "");
            c
        }
        None => {
            let mut c = Command::new("/bin/sh");
            c.args(["-c", spec.command]);
            c
        }
    };
    command
        // Only sudo reads stdin; a command reading it gets end of file.
        .stdin(if spec.sudo_password.is_some() { Stdio::piped() } else { Stdio::null() })
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        // Non-interactive: a command waiting on a terminal would wait out the
        // timeout. `DEBIAN_FRONTEND` keeps apt from asking.
        .env("DEBIAN_FRONTEND", "noninteractive")
        .env("TERM", "dumb");
    // Dropped before the command ended (its caller's own timeout or cancel
    // dropped this future): the group goes too, not the leader alone.
    let mut group = Group::spawn(&mut command)?;
    let child = group.child();

    let stdin = child.stdin.take();
    let password = spec.sudo_password.map(|p| format!("{p}\n"));
    let feed = async move {
        if let (Some(mut stdin), Some(p)) = (stdin, password) {
            let _ = stdin.write_all(p.as_bytes()).await;
        }
    };
    let out = pump(child.stdout.take().expect("piped stdout"), Stream::Out, lines.clone());
    let err = pump(child.stderr.take().expect("piped stderr"), Stream::Err, lines);

    let work = async {
        feed.await;
        // Drain stdout/stderr before reaping the leader so a background child
        // holding the pipes open cannot leave `child.id()` cleared before
        // `group.stop()` kills the process group on timeout or cancellation.
        tokio::join!(out, err);
        child.wait().await
    };
    enum End {
        Exited(std::io::Result<std::process::ExitStatus>),
        TimedOut,
        Cancelled,
    }
    let end = tokio::select! {
        status = work => End::Exited(status),
        _ = tokio::time::sleep(spec.timeout) => End::TimedOut,
        _ = cancel.cancelled() => End::Cancelled,
    };
    let (timed_out, cancelled) = match end {
        End::Exited(status) => {
            // Ended on its own and reaped: nothing left to stop.
            group.reaped();
            let status = status?;
            return Ok(Finished { exit_code: status.code(), timed_out: false, cancelled: false, duration: started.elapsed() });
        }
        End::TimedOut => (true, false),
        End::Cancelled => (false, true),
    };
    group.stop().await;
    Ok(Finished { exit_code: None, timed_out, cancelled, duration: started.elapsed() })
}

/// Windows PowerShell running [script]: as `-EncodedCommand` (UTF-16LE,
/// base64), so no quoting reaches a command line; output as UTF-8, not the
/// console code page; no window. Like `sh`, the last statement decides the
/// exit code: a native command's own, 1 for a failed cmdlet, else 0. The
/// script runs as written, not in a block, or `$?` would only say whether
/// the block ran.
#[cfg(windows)]
fn powershell(script: &str) -> Command {
    use base64::Engine;
    let wrapped = format!(
        "$ProgressPreference = 'SilentlyContinue'\n\
         [Console]::OutputEncoding = [Text.Encoding]::UTF8\n\
         $OutputEncoding = [Text.Encoding]::UTF8\n\
         $LASTEXITCODE = 0\n\
         {script}\n\
         if (-not $?) {{ if ($LASTEXITCODE) {{ exit $LASTEXITCODE }} else {{ exit 1 }} }}\n\
         exit 0"
    );
    let utf16: Vec<u8> = wrapped.encode_utf16().flat_map(u16::to_le_bytes).collect();
    let mut c = Command::new("powershell.exe");
    c.args(["-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-EncodedCommand"])
        .arg(base64::engine::general_purpose::STANDARD.encode(utf16));
    c
}


async fn pump(reader: impl AsyncRead + Unpin, stream: Stream, tx: mpsc::UnboundedSender<(Stream, String)>) {
    let mut reader = BufReader::new(reader);
    let mut buf = Vec::new();
    loop {
        buf.clear();
        // Bounded: a line without an end is cut, not held whole.
        let mut taken = (&mut reader).take(MAX_LINE as u64 + 1);
        match taken.read_until(b'\n', &mut buf).await {
            Ok(0) | Err(_) => return,
            Ok(_) => {}
        }
        let ended = buf.last() == Some(&b'\n');
        let text = String::from_utf8_lossy(&buf[..buf.len().min(MAX_LINE)]);
        let text = text.trim_end_matches(['\n', '\r']);
        // A carriage return redraws a line (a progress bar): its last state.
        let text = text.rsplit('\r').next().unwrap_or_default();
        if tx.send((stream, text.to_string())).is_err() {
            return;
        }
        // Send the kept prefix before discarding the rest so an unterminated
        // stream still delivers its first MAX_LINE bytes before timing out.
        if !ended && buf.len() > MAX_LINE && skip_line(&mut reader).await.is_err() {
            return;
        }
    }
}

/// Drops the rest of the line [reader] is in, holding none of it: a line
/// with no end (a binary stream) would otherwise be read whole into memory.
async fn skip_line<R: AsyncRead + Unpin>(reader: &mut BufReader<R>) -> std::io::Result<()> {
    loop {
        let chunk = reader.fill_buf().await?;
        if chunk.is_empty() {
            return Ok(());
        }
        match chunk.iter().position(|&b| b == b'\n') {
            Some(at) => {
                reader.consume(at + 1);
                return Ok(());
            }
            None => {
                let n = chunk.len();
                reader.consume(n);
            }
        }
    }
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;

    async fn collect(command: &str, timeout: Duration, cancel: &Cancel) -> (Finished, Vec<(Stream, String)>) {
        let (tx, mut rx) = mpsc::unbounded_channel();
        let done = run(Spec { command, sudo_password: None, timeout }, tx, cancel).await.unwrap();
        let mut lines = Vec::new();
        while let Ok(l) = rx.try_recv() {
            lines.push(l);
        }
        (done, lines)
    }

    #[tokio::test]
    async fn lines_come_tagged_by_stream() {
        let (done, lines) = collect("echo out; echo err >&2; printf 'a\\rb\\n'; exit 3", Duration::from_secs(10), &Cancel::new()).await;
        assert_eq!(done.exit_code, Some(3));
        assert!(lines.contains(&(Stream::Out, "out".into())));
        assert!(lines.contains(&(Stream::Err, "err".into())));
        assert!(lines.contains(&(Stream::Out, "b".into())), "{lines:?}");
    }

    #[tokio::test]
    async fn an_overlong_line_is_cut_and_the_next_one_kept() {
        // Bigger than the reader's buffer, so the rest is dropped in chunks.
        let long = vec![b'x'; MAX_LINE * 64];
        let input = [long.as_slice(), b"\nnext\n"].concat();
        let (tx, mut rx) = mpsc::unbounded_channel();
        pump(input.as_slice(), Stream::Out, tx).await;
        let first = rx.recv().await.unwrap().1;
        assert_eq!(first.len(), MAX_LINE);
        assert_eq!(rx.recv().await.unwrap().1, "next");
        assert!(rx.recv().await.is_none());
    }

    #[tokio::test]
    async fn a_timeout_stops_the_whole_group() {
        use crate::utils::process_group::test_support::DescendantProbe;

        let mut probe = DescendantProbe::new();
        let cmd = format!("{} sleep 30", probe.spawn_snippet(false));
        let (done, _) = collect(&cmd, Duration::from_millis(1200), &Cancel::new()).await;
        assert!(done.timed_out);
        probe.assert_terminated(Duration::from_secs(2)).await;
    }

    #[tokio::test]
    async fn a_timeout_escalates_to_sigkill_for_sigterm_resistant_descendant() {
        use crate::utils::process_group::test_support::{DescendantProbe, is_alive};

        let mut probe = DescendantProbe::new();
        let cmd = format!("{} sleep 30", probe.spawn_snippet(true));
        let (done, _) = collect(&cmd, Duration::from_millis(1200), &Cancel::new()).await;
        assert!(done.timed_out);
        let pid = probe.wait_for_pid(Duration::from_secs(2)).await;
        tokio::time::sleep(Duration::from_millis(200)).await;
        assert!(is_alive(pid), "SIGTERM-resistant descendant {pid} died before SIGKILL escalation");
        // Group::stop waits 3s before escalating to SIGKILL.
        probe.assert_terminated(Duration::from_secs(6)).await;
    }

    #[tokio::test]
    async fn a_run_dropped_midway_stops_the_whole_group() {
        use crate::utils::process_group::test_support::{DescendantProbe, is_alive};

        let mut normal = DescendantProbe::new();
        let mut resistant = DescendantProbe::new();
        let cmd = format!(
            "{} {} sleep 30",
            normal.spawn_snippet(false),
            resistant.spawn_snippet(true),
        );
        let (tx, _rx) = mpsc::unbounded_channel();
        let cancel = Cancel::new();
        // The caller's own bound, as a desk app's call has: drop the run future
        // once both descendants are confirmed alive.
        let resistant_pid = {
            let fut = run(Spec { command: &cmd, sudo_password: None, timeout: Duration::from_secs(60) }, tx, &cancel);
            tokio::pin!(fut);
            let wait_ready = async {
                normal.wait_for_pid(Duration::from_secs(5)).await;
                resistant.wait_for_pid(Duration::from_secs(5)).await
            };
            tokio::select! {
                res = &mut fut => panic!("run finished unexpectedly before drop: {res:?}"),
                pid = wait_ready => pid,
            }
        };
        normal.assert_terminated(Duration::from_secs(2)).await;
        assert!(
            is_alive(resistant_pid),
            "SIGTERM-resistant descendant {resistant_pid} died before SIGKILL escalation"
        );
        resistant.assert_terminated(Duration::from_secs(6)).await;
    }

    #[tokio::test]
    async fn cancelling_stops_it() {
        let cancel = Cancel::new();
        let c = cancel.clone();
        tokio::spawn(async move {
            tokio::time::sleep(Duration::from_millis(200)).await;
            c.cancel();
        });
        let (done, _) = collect("sleep 30", Duration::from_secs(60), &cancel).await;
        assert!(done.cancelled);
        assert!(done.duration < Duration::from_secs(5));
    }

    #[tokio::test]
    async fn stdin_is_closed() {
        let (done, _) = collect("cat", Duration::from_secs(5), &Cancel::new()).await;
        assert_eq!(done.exit_code, Some(0));
    }
}

#[cfg(all(test, windows))]
mod windows_tests {
    use super::*;

    async fn collect(command: &str, timeout: Duration) -> (Finished, Vec<(Stream, String)>) {
        let (tx, mut rx) = mpsc::unbounded_channel();
        let done = run(Spec { command, sudo_password: None, timeout }, tx, &Cancel::new()).await.unwrap();
        let mut lines = Vec::new();
        while let Ok(l) = rx.try_recv() {
            lines.push(l);
        }
        (done, lines)
    }

    #[tokio::test]
    async fn powershell_runs_it_and_says_how_it_ended() {
        let (done, lines) = collect("Write-Output 'out'; [Console]::Error.WriteLine('err'); Write-Output '中文'; cmd /c exit 3", Duration::from_secs(60)).await;
        assert_eq!(done.exit_code, Some(3));
        assert!(lines.contains(&(Stream::Out, "out".into())), "{lines:?}");
        assert!(lines.contains(&(Stream::Err, "err".into())), "{lines:?}");
        assert!(lines.contains(&(Stream::Out, "中文".into())), "{lines:?}");
        let (done, _) = collect("Get-Item C:\\does-not-exist-sbm", Duration::from_secs(60)).await;
        assert_eq!(done.exit_code, Some(1));
    }

    #[tokio::test]
    async fn a_timeout_ends_the_whole_tree() {
        let marker = std::env::temp_dir().join(format!("sbm-tree-{}", std::process::id()));
        let script = format!("Start-Process -NoNewWindow -FilePath powershell.exe -ArgumentList '-NoProfile','-Command','Start-Sleep 30; New-Item {}'; Start-Sleep 30", marker.display());
        let (done, _) = collect(&script, Duration::from_secs(5)).await;
        assert!(done.timed_out);
        tokio::time::sleep(Duration::from_secs(30)).await;
        assert!(!marker.exists(), "a child outlived the task");
    }

    #[tokio::test]
    async fn sudo_is_refused() {
        let (tx, _rx) = mpsc::unbounded_channel();
        let r = run(Spec { command: "whoami", sudo_password: Some("x"), timeout: Duration::from_secs(5) }, tx, &Cancel::new()).await;
        assert_eq!(r.unwrap_err().kind(), std::io::ErrorKind::Unsupported);
    }
}
