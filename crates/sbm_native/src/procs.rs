//! The busiest processes now: CPU over the time since the previous sample,
//! which `ps -o pcpu` cannot give (it is the average over each process's whole
//! life, so a service that has just started spinning ranks below one that was
//! busy at boot). One backend for every platform, through `sysinfo`.

use sbm_parser::types::TopProcess;
use sysinfo::{MemoryRefreshKind, ProcessRefreshKind, ProcessesToUpdate, RefreshKind, System};

/// How many the status carries, as the script's `head` does.
const TOP: usize = 5;

pub struct State {
    system: System,
    /// The first refresh has nothing to take a difference from.
    primed: bool,
}

impl State {
    pub fn new() -> Result<Self, sysinfo::Error> {
        let system = System::new_with_specifics(
            RefreshKind::nothing().with_memory(MemoryRefreshKind::nothing().with_ram()),
        )?;
        Ok(Self { system, primed: false })
    }
}

pub fn sample(state: &mut State) -> Vec<TopProcess> {
    state.system.refresh_memory_specifics(MemoryRefreshKind::nothing().with_ram());
    state.system.refresh_processes_specifics(
        ProcessesToUpdate::All,
        true,
        ProcessRefreshKind::nothing().with_cpu().with_memory(),
    );
    if !std::mem::replace(&mut state.primed, true) {
        return Vec::new();
    }
    let total = state.system.total_memory() as f64;
    let mut procs: Vec<TopProcess> = state
        .system
        .processes()
        .values()
        // Threads are listed as processes of their own on Linux.
        .filter(|p| p.thread_kind().is_none())
        .map(|p| TopProcess {
            pid: p.pid().as_u32(),
            command: p.name().to_string_lossy().into_owned(),
            cpu_percent: f64::from(p.cpu_usage()).max(0.0),
            mem_percent: if total > 0.0 {
                p.memory() as f64 / total * 100.0
            } else {
                0.0
            },
        })
        .filter(|p| p.cpu_percent.is_finite() && !p.command.is_empty())
        .collect();
    procs.sort_by(|a, b| b.cpu_percent.total_cmp(&a.cpu_percent));
    procs.truncate(TOP);
    procs
}
