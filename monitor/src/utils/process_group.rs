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
