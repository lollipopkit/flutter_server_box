//! The busiest processes over the time between two polls.
//!
//! `ps -o pcpu` is each process's CPU time over its whole life, so a service
//! that has just started spinning ranks below one that was busy at boot. What
//! is happening now is the difference between two readings of the counters,
//! and holding the earlier one is the caller's, as with the CPU's own ticks.

use crate::common::PROCS_MARKER;
use crate::types::{Memory, ProcSample, ProcTicks, TopProcess};

/// How many the card and the detail page show.
const TOP: usize = 5;

/// The Linux `CPU` segment: `/proc/stat`'s `cpu` lines, then [`PROCS_MARKER`]
/// with the page size, then `PID TICKS RSS_PAGES COMMAND` per process (the
/// script's `awk` over `/proc/<pid>/stat`). `None` when the segment carries no
/// process lines at all (a script predating them).
pub fn parse_sample(raw: &str) -> Option<ProcSample> {
    let (stat, tail) = raw.split_once(PROCS_MARKER)?;
    let mut lines = tail.lines();
    let page: u64 = lines
        .next()?
        .trim()
        .parse()
        .ok()
        .filter(|&p| p > 0)
        .unwrap_or(4096);

    let mut total_ticks = 0;
    let mut cores = 0;
    for line in stat.lines() {
        let mut fields = line.split_whitespace();
        match fields.next() {
            // user..steal: `guest` and `guest_nice` after them are already
            // inside `user` and `nice`, and summed again they count twice.
            Some("cpu") => total_ticks = fields.take(8).filter_map(|f| f.parse::<u64>().ok()).sum(),
            Some(id) if id.starts_with("cpu") => cores += 1,
            _ => {}
        }
    }

    let procs = lines
        .filter_map(|line| {
            let mut parts = line.trim().splitn(4, ' ');
            let pid = parts.next()?.parse().ok()?;
            let ticks = parts.next()?.parse().ok()?;
            let rss: u64 = parts.next()?.parse().ok()?;
            let command = parts.next()?.trim();
            (!command.is_empty()).then(|| ProcTicks {
                pid,
                command: command.to_string(),
                ticks,
                rss_bytes: rss.saturating_mul(page),
            })
        })
        .collect();
    Some(ProcSample { total_ticks, cores, procs })
}

/// The busiest processes between [prev] and [cur], as a percentage of one
/// core (as `ps` and `top` give it: four busy cores are 400). A process with no
/// reading in [prev] — started since, or a pid reused by another command — has
/// no figure yet and is left out until the next poll.
pub fn top_between(prev: &ProcSample, cur: &ProcSample, mem: Option<&Memory>) -> Vec<TopProcess> {
    let elapsed = cur.total_ticks.saturating_sub(prev.total_ticks);
    if elapsed == 0 || cur.cores == 0 {
        return Vec::new();
    }
    // `/proc/stat` counts every core: one core's worth of the window.
    let per_core = elapsed as f64 / f64::from(cur.cores);
    let mem_bytes = mem.map_or(0, |m| m.total.saturating_mul(1024)) as f64;
    let before: std::collections::HashMap<u32, &ProcTicks> = prev.procs.iter().map(|p| (p.pid, p)).collect();

    let mut out: Vec<TopProcess> = cur
        .procs
        .iter()
        .filter_map(|p| {
            let old = before.get(&p.pid).filter(|old| old.command == p.command)?;
            let used = p.ticks.checked_sub(old.ticks)?;
            Some(TopProcess {
                pid: p.pid,
                command: p.command.clone(),
                cpu_percent: used as f64 / per_core * 100.0,
                mem_percent: if mem_bytes > 0.0 {
                    p.rss_bytes as f64 / mem_bytes * 100.0
                } else {
                    0.0
                },
            })
        })
        .collect();
    out.sort_by(|a, b| b.cpu_percent.total_cmp(&a.cpu_percent));
    out.truncate(TOP);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn segment(total: [u64; 2], procs: &str) -> String {
        format!(
            "cpu  {} 0 0 {} 0 0 0 0 0 0\ncpu0 0 0 0 0\ncpu1 0 0 0 0\n{PROCS_MARKER} 4096\n{procs}",
            total[0], total[1]
        )
    }

    #[test]
    fn parses_ticks_rss_and_names_with_spaces() {
        let s = parse_sample(&segment([100, 300], "1 50 10 systemd\n812 7 3 Web Content\n")).unwrap();
        assert_eq!(s.total_ticks, 400);
        assert_eq!(s.cores, 2);
        assert_eq!(s.procs[1].command, "Web Content");
        assert_eq!(s.procs[1].rss_bytes, 3 * 4096);
        assert!(parse_sample("cpu 1 2 3\n").is_none());
    }

    #[test]
    fn ranks_by_what_happened_between_the_two() {
        // A process busy at boot and idle now, and one that has just started
        // spinning: `ps` would rank them the other way round.
        let prev = parse_sample(&segment([0, 1000], "10 900 0 old\n20 5 0 java\n30 1 0 gone\n")).unwrap();
        // 400 ticks over 2 cores: 200 per core.
        let cur = parse_sample(&segment([200, 1200], "10 900 0 old\n20 205 0 java\n40 50 0 new\n")).unwrap();
        let top = top_between(&prev, &cur, None);
        assert_eq!(top[0].command, "java");
        assert_eq!(top[0].cpu_percent, 100.0);
        assert_eq!(top[1].cpu_percent, 0.0);
        // Started since the earlier reading: no figure yet.
        assert!(top.iter().all(|p| p.pid != 40));
    }

    #[test]
    fn a_reused_pid_is_not_compared_with_its_predecessor() {
        let prev = parse_sample(&segment([0, 100], "10 900 0 old\n")).unwrap();
        let cur = parse_sample(&segment([100, 100], "10 950 0 other\n")).unwrap();
        assert!(top_between(&prev, &cur, None).is_empty());
    }
}
