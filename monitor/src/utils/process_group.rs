//! A command and every process it starts, stopped together: a process group
//! on Unix, a job object on Windows (`utils::job`). `kill_on_drop` reaches
//! the command alone (`sudo`, the shell), and what it started would keep
//! running.

use std::io;
#[cfg(unix)]
use std::time::Duration;

use tokio::process::{Child, Command};

/// The group [Group::spawn] started, stopped when dropped before it was
/// [Group::reaped].
pub struct Group(Option<Leader>);

struct Leader {
    child: Child,
    #[cfg(windows)]
    job: crate::utils::job::Job,
}

impl Group {
    /// Spawns [command] as the leader of a group of its own.
    pub fn spawn(command: &mut Command) -> io::Result<Self> {
        command.kill_on_drop(true);
        #[cfg(unix)]
        {
            command.process_group(0);
            Ok(Self(Some(Leader { child: command.spawn()? })))
        }
        #[cfg(windows)]
        {
            let (child, job) = crate::utils::job::spawn(command, crate::utils::job::CREATE_NO_WINDOW)?;
            Ok(Self(Some(Leader { child, job })))
        }
        #[cfg(not(any(unix, windows)))]
        Ok(Self(Some(Leader { child: command.spawn()? })))
    }

    /// The leader.
    pub fn child(&mut self) -> &mut Child {
        &mut self.0.as_mut().expect("a group not yet stopped").child
    }

    /// The leader exited and was waited for: nothing left to stop.
    pub fn reaped(mut self) {
        self.0 = None;
    }

    /// Ends the group: SIGTERM, then SIGKILL after a grace period (a job is
    /// ended at once).
    pub async fn stop(mut self) {
        if let Some(leader) = self.0.take() {
            stop(leader).await;
        }
    }
}

impl Drop for Group {
    fn drop(&mut self) {
        let Some(leader) = self.0.take() else { return };
        match tokio::runtime::Handle::try_current() {
            Ok(rt) => {
                rt.spawn(stop(leader));
            }
            // No runtime to wait on: the group goes now, and the leader is
            // reaped when dropped.
            Err(_) => {
                #[cfg(unix)]
                if let Some(pid) = leader.child.id() {
                    // SAFETY: a signal to the process group this process
                    // created; its leader is not reaped yet, so the id is
                    // still that group's.
                    unsafe {
                        libc::kill(-(pid as i32), libc::SIGKILL);
                    }
                }
                #[cfg(windows)]
                leader.job.kill();
                drop(leader);
            }
        }
    }
}

async fn stop(leader: Leader) {
    #[cfg(windows)]
    {
        leader.job.kill();
        let mut child = leader.child;
        let _ = child.wait().await;
    }
    #[cfg(unix)]
    {
        let mut child = leader.child;
        let Some(pid) = child.id() else { return };
        let pid = pid as i32;
        // SAFETY: a signal to the process group this process created.
        unsafe {
            libc::kill(-pid, libc::SIGTERM);
        }
        // The leader stays unreaped until the group is sent SIGKILL: a
        // process not yet waited for keeps its id, so the group's id cannot
        // have been given to another group meanwhile.
        tokio::spawn(async move {
            tokio::time::sleep(Duration::from_secs(3)).await;
            // SAFETY: as above; a group already gone answers ESRCH.
            unsafe {
                libc::kill(-pid, libc::SIGKILL);
            }
            let _ = child.wait().await;
        });
    }
    #[cfg(not(any(unix, windows)))]
    drop(leader);
}

#[cfg(all(test, unix))]
pub(crate) mod test_support {
    use std::fs;
    use std::io;
    use std::path::PathBuf;
    #[cfg(not(target_os = "linux"))]
    use std::process::Command;
    use std::time::{Duration, Instant};

    /// Records the PID of a controlled background descendant process so tests
    /// verify descendant termination directly instead of inferring from absent
    /// side effects.
    pub(crate) struct DescendantProbe {
        _dir: tempfile::TempDir,
        pid_file: PathBuf,
        recorded_pid: Option<libc::pid_t>,
        terminated: bool,
    }

    impl DescendantProbe {
        pub(crate) fn new() -> Self {
            let dir = tempfile::tempdir().expect("tempdir for descendant probe");
            let pid_file = dir.path().join("descendant.pid");
            Self { _dir: dir, pid_file, recorded_pid: None, terminated: false }
        }

        /// Returns a POSIX shell snippet that launches a long-lived background
        /// descendant whose own PID is atomically written to `pid_file`.
        /// When `ignore_sigterm` is true, the descendant ignores SIGTERM so
        /// only SIGKILL escalation can terminate it.
        pub(crate) fn spawn_snippet(&self, ignore_sigterm: bool) -> String {
            let escaped = self.pid_file.display().to_string().replace('\'', "'\\''");
            let trap = if ignore_sigterm { "trap \"\" TERM; " } else { "" };
            format!(
                "sh -c '{trap}printf \"%s\\n\" \"$$\" > \"$1.tmp\" && mv \"$1.tmp\" \"$1\"; exec sleep 30' _ '{escaped}' &"
            )
        }

        fn read_pid_from_file(&self) -> Option<libc::pid_t> {
            let text = fs::read_to_string(&self.pid_file).ok()?;
            let pid: libc::pid_t = text.trim().parse().ok()?;
            (pid > 0).then_some(pid)
        }

        /// Waits until the descendant publishes its PID.
        pub(crate) async fn wait_for_pid(&mut self, timeout: Duration) -> libc::pid_t {
            if let Some(pid) = self.recorded_pid {
                return pid;
            }
            let deadline = Instant::now() + timeout;
            loop {
                if let Some(pid) = self.read_pid_from_file() {
                    self.recorded_pid = Some(pid);
                    return pid;
                }
                assert!(
                    Instant::now() < deadline,
                    "descendant did not record its PID within {timeout:?}"
                );
                tokio::time::sleep(Duration::from_millis(20)).await;
            }
        }

        /// Waits until the recorded descendant PID is no longer executing
        /// (gone or zombie).
        pub(crate) async fn assert_terminated(&mut self, timeout: Duration) {
            let pid = self.wait_for_pid(Duration::from_secs(2)).await;
            let deadline = Instant::now() + timeout;
            loop {
                if !is_alive(pid) {
                    self.terminated = true;
                    return;
                }
                assert!(
                    Instant::now() < deadline,
                    "descendant pid {pid} was still executing after {timeout:?}"
                );
                tokio::time::sleep(Duration::from_millis(50)).await;
            }
        }
    }

    impl Drop for DescendantProbe {
        fn drop(&mut self) {
            if self.terminated {
                return;
            }
            if let Some(pid) = self.recorded_pid.or_else(|| self.read_pid_from_file())
                && is_alive(pid)
            {
                // SAFETY: best-effort cleanup of the test's own descendant if
                // an assertion panicked before the process group was stopped.
                unsafe {
                    libc::kill(pid, libc::SIGKILL);
                }
            }
        }
    }

    /// Returns true only while `pid` exists and is still executing (not gone
    /// and not a zombie).
    pub(crate) fn is_alive(pid: libc::pid_t) -> bool {
        // SAFETY: signal 0 probes process existence without delivering a signal.
        let rc = unsafe { libc::kill(pid, 0) };
        if rc != 0 && io::Error::last_os_error().raw_os_error() == Some(libc::ESRCH) {
            return false;
        }
        !is_zombie_or_gone(pid)
    }

    #[cfg(target_os = "linux")]
    fn is_zombie_or_gone(pid: libc::pid_t) -> bool {
        let Ok(stat) = fs::read_to_string(format!("/proc/{pid}/stat")) else {
            return true;
        };
        let Some(close) = stat.rfind(')') else {
            return false;
        };
        let state = stat[close + 1..].split_whitespace().next();
        matches!(state, Some("Z" | "X" | "x"))
    }

    #[cfg(not(target_os = "linux"))]
    fn is_zombie_or_gone(pid: libc::pid_t) -> bool {
        let Ok(output) = Command::new("ps")
            .args(["-o", "stat=", "-p", &pid.to_string()])
            .output()
        else {
            return false;
        };
        if !output.status.success() {
            return String::from_utf8_lossy(&output.stderr).trim().is_empty();
        }
        let stat = String::from_utf8_lossy(&output.stdout);
        let stat = stat.trim();
        stat.is_empty() || stat.starts_with('Z')
    }
}
