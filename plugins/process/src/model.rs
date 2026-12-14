//! Self-contained cross-platform (Linux procps/BusyBox + macOS/BSD) process
//! table probe, parser, I/O rate calculator, and PID-reuse-safe signal sender.
//!
//! Zero host crate dependencies and zero `regex` dependency.

use std::collections::HashMap;

use serde::{Deserialize, Serialize};

pub fn shell_quote_unix(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('\'');
    for ch in s.chars() {
        if ch == '\'' {
            out.push_str("'\\''");
        } else {
            out.push(ch);
        }
    }
    out.push('\'');
    out
}

pub const PROBE_SCRIPT: &str = r#"LC_ALL=C; export LC_ALL
srvbox_tail() {
	srvbox_rest=$1
	srvbox_count=$2
	while [ "$srvbox_count" -gt 0 ]; do
		srvbox_rest=${srvbox_rest#"${srvbox_rest%%[![:space:]]*}"}
		srvbox_rest=${srvbox_rest#"${srvbox_rest%%[[:space:]]*}"}
		srvbox_count=$((srvbox_count - 1))
	done
	srvbox_rest=${srvbox_rest#"${srvbox_rest%%[![:space:]]*}"}
}
srvbox_proc_extra() {
	ppid='-'; nice='-'; threads='-'; start_id='-'; read_bytes='-'; write_bytes='-'
	srvbox_io=/proc/$1/io
	srvbox_stat=
	[ -r "/proc/$1/stat" ] && IFS= read -r srvbox_stat < "/proc/$1/stat"
	if [ -n "$srvbox_stat" ]; then
		set -f
		set -- ${srvbox_stat##*") "}
		set +f
		if [ "$#" -ge 20 ]; then
			ppid=$2; nice=${17}; threads=${18}; start_id=${20}
		fi
	fi
	if [ -r "$srvbox_io" ]; then
		while read -r srvbox_key srvbox_value; do
			case $srvbox_key in
			read_bytes:) read_bytes=$srvbox_value ;;
			write_bytes:) write_bytes=$srvbox_value ;;
			esac
		done < "$srvbox_io"
	fi
}

srvbox_os=$(uname -s 2>/dev/null || echo Linux)
printf 'SrvBoxProc.Os %s\n' "$srvbox_os"
printf 'SrvBoxProc.Now %s\n' "$(date +%s 2>/dev/null || echo 0)"

case "$srvbox_os" in
Linux)
	if [ -r /proc/loadavg ] && read -r srvbox_l1 srvbox_l5 srvbox_l15 srvbox_rest < /proc/loadavg; then
		printf 'SrvBoxProc.Load %s %s %s\n' "$srvbox_l1" "$srvbox_l5" "$srvbox_l15"
	fi
	if ! ps -o %cpu= -p $$ >/dev/null 2>&1; then
		ps w | {
			IFS= read -r srvbox_header
			set -f
			set -- $srvbox_header
			set +f
			srvbox_cols=$(($# - 1))
			printf '%s PPID NI NLWP START_ID READ_BYTES WRITE_BYTES COMMAND\n' "${srvbox_header%COMMAND*}"
			while IFS= read -r line; do
				set -f
				set -- $line
				set +f
				[ "$#" -gt "$srvbox_cols" ] || continue
				pid=$1
				srvbox_tail "$line" "$srvbox_cols"
				srvbox_head=${line%"$srvbox_rest"}
				srvbox_proc_extra "$pid"
				printf '%s %s %s %s %s %s %s %s\n' "$srvbox_head" "$ppid" "$nice" "$threads" "$start_id" "$read_bytes" "$write_bytes" "$srvbox_rest"
			done
		}
	else
		printf 'PID PPID USER %%CPU %%MEM VSZ RSS TTY STAT NI NLWP TIME ELAPSED START_ID READ_BYTES WRITE_BYTES COMMAND\n'
		ps -axo pid=,user=,%cpu=,%mem=,vsz=,rss=,tty=,stat=,time=,etime=,args= | while IFS= read -r line; do
			set -f
			set -- $line
			set +f
			[ "$#" -ge 11 ] || continue
			pid=$1; user=$2; cpu=$3; mem=$4; vsz=$5; rss=$6; tty=$7; stat=$8; time=$9; elapsed=${10}
			srvbox_tail "$line" 10
			srvbox_proc_extra "$pid"
			printf '%s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s\n' "$pid" "$ppid" "$user" "$cpu" "$mem" "$vsz" "$rss" "$tty" "$stat" "$nice" "$threads" "$time" "$elapsed" "$start_id" "$read_bytes" "$write_bytes" "$srvbox_rest"
		done
	fi
	;;
*)
	if srvbox_load=$(sysctl -n vm.loadavg 2>/dev/null); then
		set -f
		set -- $srvbox_load
		set +f
		[ "$1" = "{" ] && shift
		[ "$#" -ge 3 ] && printf 'SrvBoxProc.Load %s %s %s\n' "$1" "$2" "$3"
	fi
	printf 'PID PPID USER %%CPU %%MEM VSZ RSS TTY STAT NI TIME ELAPSED START_ID COMMAND\n'
	ps -axo pid=,ppid=,user=,%cpu=,%mem=,vsz=,rss=,tty=,state=,nice=,time=,etime=,lstart=,command= | while IFS= read -r line; do
		set -f
		set -- $line
		set +f
		[ "$#" -ge 18 ] || continue
		srvbox_tail "$line" 17
		printf '%s %s %s %s %s %s %s %s %s %s %s %s %s_%s_%s_%s_%s %s\n' "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" "${10}" "${11}" "${12}" "${13}" "${14}" "${15}" "${16}" "${17}" "$srvbox_rest"
	done
	;;
esac"#;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ProcLoad {
    pub one: f64,
    pub five: f64,
    pub fifteen: f64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Proc {
    pub pid: i64,
    pub ppid: Option<i64>,
    pub user: Option<String>,
    pub cpu: Option<f64>,
    pub mem: Option<f64>,
    pub vsz_kb: Option<i64>,
    pub rss_kb: Option<i64>,
    pub tty: Option<String>,
    pub stat: Option<String>,
    pub nice: Option<i64>,
    pub threads: Option<i64>,
    pub time: Option<String>,
    pub elapsed: Option<String>,
    pub start_id: Option<String>,
    pub read_bytes: Option<i64>,
    pub write_bytes: Option<i64>,
    pub read_speed: Option<f64>,
    pub write_speed: Option<f64>,
    pub command: String,
    pub name: String,
    pub is_kernel_thread: bool,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ProcessTable {
    pub os: String,
    pub now_secs: i64,
    pub load: Option<ProcLoad>,
    pub procs: Vec<Proc>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct IoSnapshot {
    pub now_secs: i64,
    /// Map of `"<pid>:<start_id>"` -> `[read_bytes, write_bytes]`.
    pub entries: HashMap<String, (Option<i64>, Option<i64>)>,
}

fn opt_str(s: &str) -> Option<String> {
    let t = s.trim();
    if t.is_empty() || t == "-" || t == "?" {
        None
    } else {
        Some(t.to_string())
    }
}

fn opt_i64(s: &str) -> Option<i64> {
    let t = s.trim();
    if t.is_empty() || t == "-" {
        None
    } else {
        t.parse().ok()
    }
}

fn opt_f64(s: &str) -> Option<f64> {
    let t = s.trim();
    if t.is_empty() || t == "-" {
        None
    } else {
        t.parse::<f64>().ok().filter(|v| v.is_finite())
    }
}

pub fn proc_display_name(command: &str) -> String {
    let trimmed = command.trim();
    if trimmed.starts_with('[') && trimmed.ends_with(']') {
        return trimmed.to_string();
    }
    let first = trimmed.split_whitespace().next().unwrap_or(trimmed);
    let base = first.rsplit('/').next().unwrap_or(first);
    base.trim_end_matches(':').to_string()
}

pub fn stat_description(stat: Option<&str>) -> String {
    let Some(s) = stat else {
        return "Unknown".into();
    };
    let desc = match s.chars().next() {
        Some('R') => "Running",
        Some('S') => "Sleeping",
        Some('D') => "Disk sleep",
        Some('I') => "Idle",
        Some('T') => "Stopped",
        Some('t') => "Tracing stop",
        Some('Z') => "Zombie",
        Some('X') => "Dead",
        Some('W') => "Paging",
        _ => return s.to_string(),
    };
    format!("{s} ({desc})")
}

pub fn format_kib(kb: i64) -> String {
    if kb < 0 {
        return "-".into();
    }
    let bytes = (kb as u64).saturating_mul(1024);
    format_bytes(bytes)
}

pub fn format_bytes(bytes: u64) -> String {
    const UNITS: &[&str] = &["B", "KiB", "MiB", "GiB", "TiB"];
    let mut val = bytes as f64;
    let mut u = 0usize;
    while val >= 1024.0 && u + 1 < UNITS.len() {
        val /= 1024.0;
        u += 1;
    }
    if u == 0 {
        format!("{bytes} B")
    } else if val >= 100.0 {
        format!("{val:.0} {}", UNITS[u])
    } else {
        format!("{val:.1} {}", UNITS[u])
    }
}

pub fn parse_probe(stdout: &str, prev_io: Option<&IoSnapshot>) -> ProcessTable {
    let mut os = "Linux".to_string();
    let mut now_secs: i64 = 0;
    let mut load = None;
    let mut lines: Vec<&str> = Vec::new();

    for raw in stdout.lines() {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            continue;
        }
        if let Some(rest) = trimmed.strip_prefix("SrvBoxProc.Os ") {
            os = rest.trim().to_string();
            continue;
        }
        if let Some(rest) = trimmed.strip_prefix("SrvBoxProc.Now ") {
            now_secs = rest.trim().parse().unwrap_or(0);
            continue;
        }
        if let Some(rest) = trimmed.strip_prefix("SrvBoxProc.Load ") {
            let vals: Vec<f64> = rest
                .split_whitespace()
                .filter_map(|v| v.parse::<f64>().ok())
                .filter(|v| v.is_finite() && *v >= 0.0)
                .collect();
            if vals.len() >= 3 {
                load = Some(ProcLoad {
                    one: vals[0],
                    five: vals[1],
                    fifteen: vals[2],
                });
            }
            continue;
        }
        lines.push(trimmed);
    }

    let Some((header_line, data_lines)) = lines.split_first() else {
        return ProcessTable {
            os,
            now_secs,
            load,
            procs: Vec::new(),
        };
    };

    let cols: Vec<String> = header_line
        .split_whitespace()
        .map(|c| c.to_ascii_uppercase())
        .collect();
    if cols.is_empty() || !cols.iter().any(|c| c == "PID") {
        return ProcessTable {
            os,
            now_secs,
            load,
            procs: Vec::new(),
        };
    }

    let fixed_cols = cols.len().saturating_sub(1);
    let idx = |name: &str| cols.iter().position(|c| c == name);
    let i_pid = idx("PID");
    let i_ppid = idx("PPID");
    let i_user = idx("USER");
    let i_cpu = idx("%CPU").or_else(|| idx("CPU"));
    let i_mem = idx("%MEM").or_else(|| idx("MEM"));
    let i_vsz = idx("VSZ");
    let i_rss = idx("RSS");
    let i_tty = idx("TTY").or_else(|| idx("TT"));
    let i_stat = idx("STAT").or_else(|| idx("STATE")).or_else(|| idx("S"));
    let i_ni = idx("NI");
    let i_nlwp = idx("NLWP");
    let i_time = idx("TIME");
    let i_elapsed = idx("ELAPSED");
    let i_start_id = idx("START_ID");
    let i_read = idx("READ_BYTES");
    let i_write = idx("WRITE_BYTES");

    let dt = prev_io.and_then(|p| {
        let d = now_secs - p.now_secs;
        (d > 0 && d <= 60).then_some(d as f64)
    });

    let mut procs = Vec::new();
    let mut seen_pids = std::collections::HashSet::new();

    for line in data_lines {
        let mut fields: Vec<&str> = Vec::with_capacity(cols.len());
        let mut rest = line.trim_start();
        for _ in 0..fixed_cols {
            if let Some(pos) = rest.find(char::is_whitespace) {
                fields.push(&rest[..pos]);
                rest = rest[pos..].trim_start();
            } else {
                break;
            }
        }
        if fields.len() < fixed_cols {
            continue;
        }
        fields.push(rest);

        let get = |o: Option<usize>| o.and_then(|i| fields.get(i)).copied().unwrap_or("");
        let Some(pid) = opt_i64(get(i_pid)) else {
            continue;
        };
        if pid <= 0 || !seen_pids.insert(pid) {
            continue;
        }
        let ppid = opt_i64(get(i_ppid));
        let command = fields.last().copied().unwrap_or("").trim().to_string();
        if command.is_empty() {
            continue;
        }
        let name = proc_display_name(&command);
        let is_kernel_thread = (pid == 2 || ppid == Some(2)) && command.starts_with('[');
        let start_id = opt_str(get(i_start_id));
        let read_bytes = opt_i64(get(i_read));
        let write_bytes = opt_i64(get(i_write));

        let (read_speed, write_speed) = match (dt, prev_io, &start_id) {
            (Some(sec), Some(prev), Some(sid)) => {
                let key = format!("{pid}:{sid}");
                if let Some((pr, pw)) = prev.entries.get(&key) {
                    let rs = match (read_bytes, *pr) {
                        (Some(c), Some(p)) if c >= p => Some((c - p) as f64 / sec),
                        _ => None,
                    };
                    let ws = match (write_bytes, *pw) {
                        (Some(c), Some(p)) if c >= p => Some((c - p) as f64 / sec),
                        _ => None,
                    };
                    (rs, ws)
                } else {
                    (None, None)
                }
            }
            _ => (None, None),
        };

        procs.push(Proc {
            pid,
            ppid,
            user: opt_str(get(i_user)),
            cpu: opt_f64(get(i_cpu)),
            mem: opt_f64(get(i_mem)),
            vsz_kb: opt_i64(get(i_vsz)),
            rss_kb: opt_i64(get(i_rss)),
            tty: opt_str(get(i_tty)),
            stat: opt_str(get(i_stat)),
            nice: opt_i64(get(i_ni)),
            threads: opt_i64(get(i_nlwp)),
            time: opt_str(get(i_time)),
            elapsed: opt_str(get(i_elapsed)),
            start_id,
            read_bytes,
            write_bytes,
            read_speed,
            write_speed,
            command,
            name,
            is_kernel_thread,
        });
    }

    // Default sort by CPU desc, then MEM desc, then PID asc.
    procs.sort_by(|a, b| {
        b.cpu
            .unwrap_or(-1.0)
            .total_cmp(&a.cpu.unwrap_or(-1.0))
            .then_with(|| b.mem.unwrap_or(-1.0).total_cmp(&a.mem.unwrap_or(-1.0)))
            .then_with(|| a.pid.cmp(&b.pid))
    });

    ProcessTable {
        os,
        now_secs,
        load,
        procs,
    }
}

pub fn build_io_snapshot(table: &ProcessTable) -> IoSnapshot {
    let mut entries = HashMap::new();
    for p in &table.procs {
        if let Some(ref sid) = p.start_id
            && (p.read_bytes.is_some() || p.write_bytes.is_some())
        {
            entries.insert(format!("{}:{sid}", p.pid), (p.read_bytes, p.write_bytes));
        }
    }
    IoSnapshot {
        now_secs: table.now_secs,
        entries,
    }
}

// -----------------------------------------------------------------------------
// PID-reuse-safe signals
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ProcSignal {
    Term,
    Kill,
    Hup,
    Stop,
    Cont,
}

impl ProcSignal {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "term" | "sigterm" => Some(Self::Term),
            "kill" | "sigkill" => Some(Self::Kill),
            "hup" | "sighup" => Some(Self::Hup),
            "stop" | "sigstop" => Some(Self::Stop),
            "cont" | "sigcont" => Some(Self::Cont),
            _ => None,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Term => "TERM",
            Self::Kill => "KILL",
            Self::Hup => "HUP",
            Self::Stop => "STOP",
            Self::Cont => "CONT",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum KillOutcome {
    Succeeded,
    TargetChanged,
    Denied,
    Failed,
}

const KILL_SUCCEEDED: &str = "SrvBoxKill.Succeeded";
const KILL_TARGET_CHANGED: &str = "SrvBoxKill.TargetChanged";
const KILL_DENIED: &str = "SrvBoxKill.Denied";
const KILL_FAILED: &str = "SrvBoxKill.Failed";

pub fn signal_command(os: &str, pid: i64, start_id: &str, signal: ProcSignal) -> Option<String> {
    if pid <= 0 || start_id.trim().is_empty() {
        return None;
    }
    let name = signal.name();
    if os.eq_ignore_ascii_case("linux") {
        let python = format!(
            r#"import os, signal, sys
pid = {pid}
expected = {expected}
try:
    fd = os.pidfd_open(pid)
    send = signal.pidfd_send_signal
except ProcessLookupError:
    print("{target_changed}")
    sys.exit(0)
except (AttributeError, OSError):
    sys.exit(0)
try:
    with open(f"/proc/{{pid}}/stat", encoding="utf-8") as stat_file:
        fields = stat_file.read().rsplit(") ", 1)[1].split()
    if fields[19] != expected:
        print("{target_changed}")
    else:
        send(fd, signal.SIG{name})
        print("{succeeded}")
except (ProcessLookupError, FileNotFoundError):
    print("{target_changed}")
except PermissionError:
    print("{denied}")
except Exception:
    print("{failed}")
finally:
    os.close(fd)
"#,
            expected = serde_json::to_string(start_id).unwrap_or_default(),
            target_changed = KILL_TARGET_CHANGED,
            succeeded = KILL_SUCCEEDED,
            denied = KILL_DENIED,
            failed = KILL_FAILED,
        );
        return Some(format!(
            r#"pid={pid}
expected={expected}
out=
if command -v python3 >/dev/null 2>&1; then
	out=$(python3 -c {python} 2>/dev/null)
fi
case $out in
SrvBoxKill.*) echo "$out" ;;
*)
	stat=
	[ -r "/proc/$pid/stat" ] && IFS= read -r stat < "/proc/$pid/stat"
	if [ -z "$stat" ]; then
		echo {target_changed}
	else
		set -f
		set -- ${{stat##*") "}}
		set +f
		if [ "${{20}}" != "$expected" ]; then
			echo {target_changed}
		elif kill -s {name} "$pid" 2>/dev/null; then
			echo {succeeded}
		elif [ -e "/proc/$pid" ]; then
			echo {denied}
		else
			echo {target_changed}
		fi
	fi
	;;
esac"#,
            expected = shell_quote_unix(start_id),
            python = shell_quote_unix(&python),
            target_changed = KILL_TARGET_CHANGED,
            succeeded = KILL_SUCCEEDED,
            denied = KILL_DENIED,
        ));
    }

    // macOS / BSD: verify lstart matches start_id before signaling.
    Some(format!(
        r#"LC_ALL=C; export LC_ALL
pid={pid}
expected={expected}
cur=$(ps -o lstart= -p "$pid" 2>/dev/null | awk '{{print $1"_"$2"_"$3"_"$4"_"$5}}')
if [ -z "$cur" ] || [ "$cur" != "$expected" ]; then
	echo {target_changed}
elif kill -s {name} "$pid" 2>/dev/null; then
	echo {succeeded}
elif ps -p "$pid" >/dev/null 2>&1; then
	echo {denied}
else
	echo {target_changed}
fi"#,
        expected = shell_quote_unix(start_id),
        target_changed = KILL_TARGET_CHANGED,
        succeeded = KILL_SUCCEEDED,
        denied = KILL_DENIED,
    ))
}

pub fn parse_kill_outcome(output: &str) -> KillOutcome {
    if output.contains(KILL_SUCCEEDED) {
        KillOutcome::Succeeded
    } else if output.contains(KILL_TARGET_CHANGED) {
        KillOutcome::TargetChanged
    } else if output.contains(KILL_DENIED) {
        KillOutcome::Denied
    } else {
        KillOutcome::Failed
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_linux_procps_and_computes_io_speed() {
        let raw = "SrvBoxProc.Os Linux\nSrvBoxProc.Now 100\nSrvBoxProc.Load 0.42 0.35 0.28\n\
PID PPID USER %CPU %MEM VSZ RSS TTY STAT NI NLWP TIME ELAPSED START_ID READ_BYTES WRITE_BYTES COMMAND\n\
1 0 root 0.1 0.2 169000 12000 ? Ss 0 1 00:05:12 5-01:02:03 10 1000 2000 /sbin/init\n\
2 0 root 0.0 0.0 0 0 ? S 0 1 00:00:00 5-01:02:03 11 - - [kthreadd]\n\
100 1 www 12.5 3.4 250000 65536 ? S 0 4 00:01:00 01:00:00 999 5000 10000 /usr/sbin/nginx -g daemon off;\n";
        let t1 = parse_probe(raw, None);
        assert_eq!(t1.os, "Linux");
        assert_eq!(t1.load.as_ref().unwrap().one, 0.42);
        assert_eq!(t1.procs.len(), 3);
        assert_eq!(t1.procs[0].pid, 100);
        assert_eq!(t1.procs[0].name, "nginx");
        assert!(t1.procs.iter().any(|p| p.pid == 2 && p.is_kernel_thread));

        let snap = build_io_snapshot(&t1);
        let raw2 = raw
            .replace("Now 100", "Now 105")
            .replace("5000 10000", "15000 20000");
        let t2 = parse_probe(&raw2, Some(&snap));
        assert_eq!(t2.procs[0].read_speed, Some(2000.0));
        assert_eq!(t2.procs[0].write_speed, Some(2000.0));
    }

    #[test]
    fn signal_command_uses_pidfd_and_start_id() {
        let cmd = signal_command("Linux", 42, "12345", ProcSignal::Term).unwrap();
        assert!(cmd.contains("os.pidfd_open(pid)"));
        assert!(cmd.contains("signal.SIGTERM"));
        assert!(cmd.contains("12345"));
        assert_eq!(parse_kill_outcome("SrvBoxKill.Succeeded\n"), KillOutcome::Succeeded);
        assert_eq!(parse_kill_outcome("SrvBoxKill.TargetChanged\n"), KillOutcome::TargetChanged);
        assert_eq!(parse_kill_outcome("SrvBoxKill.Denied\n"), KillOutcome::Denied);
        assert!(signal_command("Linux", 0, "12345", ProcSignal::Kill).is_none());
    }
}
