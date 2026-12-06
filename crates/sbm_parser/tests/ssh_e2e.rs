//! Opt-in end-to-end test over real SSH.
//!
//! Flow: build the status script → upload it with the shared install command
//! (content piped via stdin, exactly like the app) → run it with the shared
//! exec command → split with parse_script_output → parse_status. Then run
//! selected manifest commands *directly* over the same connection and assert
//! the script-transported parse agrees with the direct parse, proving the
//! generate → install → exec → segment → parse chain is lossless.
//!
//! Configuration (tests are ignored by default), via environment or a `.env`
//! at the workspace root; values are any destination the system `ssh` accepts,
//! so `~/.ssh/config` aliases work natively:
//! - `SBM_E2E_SSH_HOST`: a Unix remote (Linux or BSD/macOS)
//! - `SBM_E2E_SSH_HOST_WINDOWS`: a Windows remote (OpenSSH server; both
//!   cmd.exe and PowerShell default shells are supported)
//! - `SBM_E2E_SSH_HOST_JOURNAL`: a disposable systemd machine laid out by
//!   `scripts/service-log-e2e.sh`, which sets it
//! - `SBM_E2E_SSH_CONFIG`: an `ssh_config` to read instead of `~/.ssh/config`
//!
//! Run with `cargo test -p sbm_parser --test ssh_e2e -- --ignored`.
//!
//! Destructive shell functions (shutdown/reboot/suspend) are NEVER executed
//! against real hosts — they are covered by text assertions in script_compat.

use sbm_parser::commands;
use sbm_parser::output::CommandOutput;
use sbm_parser::{bench, container, cron, files, service, tmux};
use sbm_parser::script::{self, ScriptOptions, ShellFunc};
use sbm_parser::SystemType;
use std::io::{Read, Write};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

const REMOTE_DIR: &str = "/tmp/server_box_e2e";

fn env_host(var: &str) -> Option<String> {
    // Workspace-root .env; real environment variables take precedence
    // (dotenvy does not override existing vars)
    let root_env = concat!(env!("CARGO_MANIFEST_DIR"), "/../../.env");
    dotenvy::from_path(root_env).ok();
    std::env::var(var).ok().filter(|s| !s.is_empty())
}

fn ssh_host() -> Option<String> {
    env_host("SBM_E2E_SSH_HOST")
}

fn windows_host() -> Option<String> {
    env_host("SBM_E2E_SSH_HOST_WINDOWS")
}

fn journal_host() -> Option<String> {
    env_host("SBM_E2E_SSH_HOST_JOURNAL")
}

/// Put back whatever the account had in the custom-command directory before
/// the test replaced it. Called on the failure path too — a test that leaves
/// someone's commands in a `.e2e` directory has done real damage.
fn restore_custom_cmd_dir(host: &str, dir: &str) {
    let _ = ssh(
        host,
        &format!("rm -rf \"{dir}\"; if [ -d \"{dir}.e2e\" ]; then mv \"{dir}.e2e\" \"{dir}\"; fi"),
        None,
    );
}

/// Options every helper here passes to the system `ssh`.
///
/// `ConnectTimeout` bounds the TCP connect and the handshake and nothing after
/// them. Once a session is up, an unresponsive peer — the Windows host
/// suspending mid-test is the one seen — leaves the client waiting with no
/// limit at all: one such `ssh` was found still attached to the install step
/// sixteen hours later, long after the run that spawned it was gone. The
/// keepalive turns that into a failed test in ~15s, which is the only outcome
/// the suite can act on.
const SSH_OPTS: [&str; 8] = [
    "-o",
    "BatchMode=yes",
    "-o",
    "ConnectTimeout=10",
    "-o",
    "ServerAliveInterval=5",
    "-o",
    "ServerAliveCountMax=3",
];

/// How long any one remote command may take before the suite gives up on it.
///
/// The keepalive above only covers a peer that has stopped answering. A peer
/// that answers and still never finishes the command is the case actually
/// observed — the Windows install step, whose PowerShell reads stdin to EOF,
/// has been found sitting there with the connection alive. Whatever the remote
/// side of that is, an e2e test has to end, and a killed command that names
/// itself is the only ending the suite can report.
const SSH_TIMEOUT: Duration = Duration::from_secs(120);

/// Spawn `ssh <host> <arg>`, feed it `stdin` if given, and collect its output.
///
/// The write goes on its own thread because `wait_with_output` is what drains
/// stdout and stderr: writing the whole script first, as this used to, blocks
/// the moment the remote's output fills the local pipe buffer while the remote
/// blocks on the rest of the input. It has not bitten here only because the
/// commands given input print nothing.
fn run_ssh(host: &str, arg: &str, stdin: Option<&str>) -> Result<std::process::Output, String> {
    let mut ssh = Command::new("ssh");
    if let Some(config) = env_host("SBM_E2E_SSH_CONFIG") {
        ssh.args(["-F", &config]);
    }
    let mut child = ssh
        .args(SSH_OPTS)
        .args([host, arg])
        .stdin(if stdin.is_some() {
            Stdio::piped()
        } else {
            Stdio::null()
        })
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| format!("failed to spawn ssh: {e}"))?;
    // Dropping the pipe closes it, which is the EOF the remote reader waits on
    let writer = stdin.map(|input| {
        let mut pipe = child.stdin.take().expect("stdin piped");
        let input = input.to_owned();
        std::thread::spawn(move || pipe.write_all(input.as_bytes()))
    });
    // Both drained while the command runs, which is what `wait_with_output`
    // did. Reading either one to the end first would deadlock on the other
    // filling, and reading neither until the child exits deadlocks on both.
    let reader = |mut pipe: Box<dyn Read + Send>| {
        std::thread::spawn(move || {
            let mut buf = Vec::new();
            pipe.read_to_end(&mut buf).map(|_| buf)
        })
    };
    let stdout = reader(Box::new(child.stdout.take().expect("stdout piped")));
    let stderr = reader(Box::new(child.stderr.take().expect("stderr piped")));

    // `try_wait` rather than `wait_with_output`, which consumes the `Child`:
    // the timeout has to kill *this* child, and a pid handed to a kill(1) after
    // the process is gone is a pid the OS may have given to something else.
    let deadline = Instant::now() + SSH_TIMEOUT;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break status,
            Ok(None) if Instant::now() < deadline => std::thread::sleep(Duration::from_millis(50)),
            waited => {
                // Timed out, or the wait itself failed: either way the child
                // is killed and reaped, which closes its pipes and so ends the
                // reader and writer threads, before anything is returned.
                let _ = child.kill();
                let _ = child.wait();
                let _ = (stdout.join(), stderr.join());
                if let Some(writer) = writer {
                    let _ = writer.join();
                }
                return Err(match waited {
                    Err(e) => format!("ssh wait failed: {e}"),
                    _ => format!("ssh command {arg:?} killed after {}s", SSH_TIMEOUT.as_secs()),
                });
            }
        }
    };

    let collect = |handle: std::thread::JoinHandle<std::io::Result<Vec<u8>>>, which: &str| {
        handle
            .join()
            .map_err(|_| format!("ssh {which} reader panicked"))?
            .map_err(|e| format!("failed to read ssh {which}: {e}"))
    };
    let stdout = collect(stdout, "stdout")?;
    let stderr = collect(stderr, "stderr")?;

    if let Some(writer) = writer {
        writer
            .join()
            .map_err(|_| "ssh stdin writer panicked".to_string())?
            .map_err(|e| format!("failed to write ssh stdin: {e}"))?;
    }
    Ok(std::process::Output {
        status,
        stdout,
        stderr,
    })
}

fn check_ssh(cmd: &str, out: std::process::Output) -> Result<String, String> {
    if !out.status.success() {
        return Err(format!(
            "ssh command {cmd:?} exited with {}: {}",
            out.status,
            String::from_utf8_lossy(&out.stderr)
        ));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

/// Run a command on the remote via the system ssh (BatchMode: never prompts).
/// `stdin` is piped to the remote command when given.
/// The command is wrapped in `sh -c` so POSIX syntax works regardless of the
/// remote login shell (fish/zsh would otherwise reject `if ...; fi` etc.)
fn ssh(host: &str, cmd: &str, stdin: Option<&str>) -> Result<String, String> {
    let quoted = format!("sh -c '{}'", cmd.replace('\'', r"'\''"));
    check_ssh(cmd, run_ssh(host, &quoted, stdin)?)
}

/// Like [`ssh`] but passes the command to the remote default shell verbatim
/// (no `sh -c` wrap) — for Windows remotes, where commands are either
/// shell-agnostic (`powershell -File`/-EncodedCommand) or plain cmd built-ins
fn ssh_raw(host: &str, cmd: &str, stdin: Option<&str>) -> Result<String, String> {
    check_ssh(cmd, run_ssh(host, cmd, stdin)?)
}

/// Like [`ssh`] but returns stdout regardless of exit status — for tools that
/// exit non-zero when they have nothing to report (e.g. `sensors` without
/// detected chips), mirroring the script's `exec 2>/dev/null` tolerance
fn ssh_stdout(host: &str, cmd: &str) -> String {
    let quoted = format!("sh -c '{}'", cmd.replace('\'', r"'\''"));
    run_ssh(host, &quoted, None)
        .map(|out| String::from_utf8_lossy(&out.stdout).into_owned())
        .unwrap_or_default()
}

/// The manifest command for `key` on `system` (panics if absent — the test
/// only asks for keys that exist on both Unix systems)
fn manifest_cmd(system: SystemType, key: &str) -> &'static str {
    commands::commands(system)
        .iter()
        .find(|s| s.key == key)
        .unwrap_or_else(|| panic!("{key} missing from {system:?} manifest"))
        .cmd
}

/// Whether a path exists on the remote, as a plain yes/no.
fn has_file(host: &str, path: &str) -> bool {
    ssh(
        host,
        &format!("[ -e \"{path}\" ] && echo yes || echo no"),
        None,
    )
    .map(|s| s.trim() == "yes")
    .unwrap_or(false)
}

#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_script_parse_matches_direct_commands() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");

    // Full app-like script (all commands enabled); Linux and Bsd yield the
    // same Unix script, which self-detects the OS at runtime
    let content = script::build_script(
        SystemType::Linux,
        &ScriptOptions {
            build_number: "e2e".into(),
            ..Default::default()
        },
    );
    let script_path = format!("{REMOTE_DIR}/status.sh");

    let install = script::install_command(SystemType::Linux, REMOTE_DIR, &script_path);
    let payload = script::install_payload(SystemType::Linux, &content);
    ssh(&host, &install, Some(&payload)).expect("install script");

    let exec = script::exec_command(SystemType::Linux, &script_path, ShellFunc::Status);
    let raw = ssh(&host, &exec, None).expect("run status script");
    // SMART/AMD live in the extended function, which the app runs on its own
    // slow timer and merges into the same parse — do the same here
    let exec_ext = script::exec_command(SystemType::Linux, &script_path, ShellFunc::StatusExt);
    let raw_ext = ssh(&host, &exec_ext, None).expect("run extended status script");

    // Best-effort cleanup before assertions
    let _ = ssh(&host, &format!("rm -rf {REMOTE_DIR}"), None);

    let mut segments = script::parse_script_output(&raw);
    assert!(
        !segments.is_empty(),
        "no segments parsed; raw output: {raw:?}"
    );
    let segments_ext = script::parse_script_output(&raw_ext);
    assert!(
        segments_ext.contains_key(commands::DISK_SMART),
        "no extended segments parsed; raw output: {raw_ext:?}"
    );
    segments.extend(segments_ext);

    // Detect the remote system from the echo segment
    let sign = segments.get("echo").map(String::as_str).unwrap_or("");
    let system = if sign.contains("__bsd") {
        SystemType::Bsd
    } else if sign.contains("__linux") {
        SystemType::Linux
    } else {
        panic!("unexpected system sign {sign:?}; Windows remotes are not supported by this test");
    };

    let status = sbm_parser::parse_status(system, &segments);

    // Sanity: core fields populated
    let mem = status.mem.expect("mem parsed from script output");
    assert!(mem.total > 0, "mem.total must be positive");
    assert!(!status.cpu.is_empty(), "cpu cores parsed");
    assert!(!status.disks.is_empty(), "disks parsed");
    assert!(status.uptime.is_some(), "uptime parsed");
    // Each swap area, adding up to meminfo's total (#1829).
    if let (SystemType::Linux, Some(swap)) = (system, status.swap)
        && swap.total > 0
    {
        let size: u64 = status.swap_areas.iter().map(|a| a.size).sum();
        assert_eq!(size, swap.total * 1024, "swap areas add up to SwapTotal");
    }

    // Remote clock sanity via the time segment (unix epoch, ±5 min tolerance)
    let remote_epoch: i64 = segments["time"]
        .trim()
        .parse()
        .expect("time segment is a unix epoch");
    let local_epoch = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_secs() as i64;
    assert!(
        (remote_epoch - local_epoch).abs() < 300,
        "remote/local clock skew too large: remote={remote_epoch} local={local_epoch}"
    );

    // Ground truth: run the same manifest commands directly over the same
    // connection and compare parses. Only sample-stable values are compared.
    let direct_host = ssh(&host, manifest_cmd(system, commands::HOST), None).expect("direct host");
    assert_eq!(
        status.host,
        sbm_parser::common::parse_hostname(&direct_host),
        "hostname: script-transported parse vs direct command parse"
    );

    let direct_mem = ssh(&host, manifest_cmd(system, commands::MEM), None).expect("direct mem");
    let direct_mem = match system {
        SystemType::Bsd => sbm_parser::bsd::parse_mem(&direct_mem),
        _ => sbm_parser::linux::parse_mem(&direct_mem),
    }
    .expect("direct mem parses");
    assert_eq!(mem.total, direct_mem.total, "mem.total: script vs direct");

    let direct_cpu = ssh(&host, manifest_cmd(system, commands::CPU), None).expect("direct cpu");
    let direct_cores = match system {
        SystemType::Bsd => sbm_parser::bsd::parse_cpu(&direct_cpu),
        _ => sbm_parser::linux::parse_cpu(&direct_cpu),
    };
    assert_eq!(
        status.cpu.len(),
        direct_cores.len(),
        "cpu core count: script vs direct"
    );

    if system == SystemType::Linux {
        // Quoted regex, passed through script generation verbatim (#1685).
        let direct_brand = ssh(&host, manifest_cmd(system, commands::CPU_BRAND), None)
            .expect("direct cpu brand");
        assert_eq!(
            status.cpu_brand,
            sbm_parser::linux::parse_cpu_brand(&direct_brand),
            "cpu brand: script vs direct"
        );
        // Where /proc/cpuinfo names its cores one way or the other — not on
        // RISC-V, which has neither.
        if direct_brand.contains("model name") || direct_brand.contains("CPU part") {
            assert!(!status.cpu_brand.is_empty(), "cpu brand: {direct_brand:?}");
        }
    }

    let direct_sys_raw = ssh(&host, manifest_cmd(system, commands::SYS), None).expect("direct sys");
    let direct_sys = match system {
        SystemType::Bsd => sbm_parser::common::parse_hostname(&direct_sys_raw),
        _ => sbm_parser::common::parse_sys_version(&direct_sys_raw),
    };
    assert_eq!(status.sys, direct_sys, "sys version: script vs direct");

    // The same segment carries `/etc/os-release`'s `ID=` now, and that is what
    // picks the distribution's mark. Worth asserting through the script rather
    // than only against the parser: the command grew a pipe, an `||` and a
    // quoted regex, all of which pass through script generation verbatim.
    assert_eq!(
        status.os_id,
        sbm_parser::common::parse_os_id(&direct_sys_raw),
        "os-release ID: script vs direct"
    );
    assert_eq!(
        status.os_id_like,
        sbm_parser::common::parse_os_id_like(&direct_sys_raw),
        "os-release ID_LIKE: script vs direct"
    );
    if system == SystemType::Linux {
        // Every Linux this app is likely to meet has the file; one that does
        // not falls back to the prose, which the assertion above still covers.
        let has_os_release =
            has_file(&host, "/etc/os-release") || has_file(&host, "/usr/lib/os-release");
        assert_eq!(
            status.os_id.is_some(),
            has_os_release,
            "a remote with /etc/os-release has to report an ID"
        );
    }

    // On-demand segments (GPU/sensors/SMART/battery): what the test asserts
    // adapts to what the remote actually has — presence means the segment must
    // parse into data, absence means graceful degradation to empty.
    let has = |probe: &str| {
        ssh(&host, probe, None)
            .map(|s| s.trim() == "yes")
            .unwrap_or(false)
    };

    if system == SystemType::Linux {
        // A GPU the status command's own `nvidia-smi` can talk to (the one on
        // PATH, else WSL's): one whose NVML does not initialise has nothing to
        // report, and the segment is rightly empty.
        let has_nvidia = has(
            "if command -v nvidia-smi >/dev/null 2>&1; then smi=nvidia-smi; else smi=/usr/lib/wsl/lib/nvidia-smi; fi; if [ -n \"$(command -v $smi)\" ] && $smi -L >/dev/null 2>&1; then echo yes; else echo no; fi",
        );
        if has_nvidia {
            assert!(
                !status.nvidia.is_empty(),
                "nvidia-smi available on the remote but no GPU parsed; segment: {:?}",
                segments.get(commands::NVIDIA)
            );
            let direct =
                ssh(&host, manifest_cmd(system, commands::NVIDIA), None).expect("direct nvidia");
            let direct = sbm_parser::gpu::nvidia_from_xml(&direct);
            let script_names: Vec<_> = status.nvidia.iter().map(|g| &g.name).collect();
            let direct_names: Vec<_> = direct.iter().map(|g| &g.name).collect();
            assert_eq!(script_names, direct_names, "GPU names: script vs direct");
        } else {
            assert!(status.nvidia.is_empty(), "no nvidia-smi yet GPUs parsed");
        }

        let has_amd = has(
            "if command -v amd-smi >/dev/null 2>&1 || command -v rocm-smi >/dev/null 2>&1; then echo yes; else echo no; fi",
        );
        if !has_amd {
            assert!(status.amd.is_empty(), "no AMD tools yet AMD GPUs parsed");
        }

        // Tool presence does not imply data (e.g. sensors on a VM/WSL finds no
        // chips and exits 1 with empty stdout) — the contract is that the
        // script-transported parse equals the direct parse, empty or not
        let has_sensors =
            has("if command -v sensors >/dev/null 2>&1; then echo yes; else echo no; fi");
        if has_sensors {
            let direct = sbm_parser::linux::parse_sensors(&ssh_stdout(
                &host,
                manifest_cmd(system, commands::SENSORS),
            ));
            let script_devices: Vec<_> = status.sensors.iter().map(|s| &s.device).collect();
            let direct_devices: Vec<_> = direct.iter().map(|s| &s.device).collect();
            assert_eq!(
                script_devices, direct_devices,
                "sensor devices: script vs direct"
            );
        } else {
            assert!(status.sensors.is_empty());
        }

        let has_smart =
            has("if command -v smartctl >/dev/null 2>&1; then echo yes; else echo no; fi");
        if has_smart {
            let direct = sbm_parser::smart::parse(&ssh_stdout(
                &host,
                manifest_cmd(system, commands::DISK_SMART),
            ));
            let script_devices: Vec<_> = status.disk_smart.iter().map(|d| &d.device).collect();
            let direct_devices: Vec<_> = direct.iter().map(|d| &d.device).collect();
            assert_eq!(
                script_devices, direct_devices,
                "SMART devices: script vs direct"
            );
        } else {
            assert!(status.disk_smart.is_empty());
        }

        // Batteries: the parser keeps Li-poly only, so presence of power
        // supplies does not imply non-empty output — assert only the reverse
        let has_power = has(
            "if [ -n \"$(ls /sys/class/power_supply/ 2>/dev/null)\" ]; then echo yes; else echo no; fi",
        );
        if !has_power {
            assert!(status.batteries.is_empty());
        }

        eprintln!(
            "on-demand: nvidia={} ({} GPUs) amd={} sensors={} ({}) smartctl={} ({}) power_supply={}",
            has_nvidia,
            status.nvidia.len(),
            has_amd,
            has_sensors,
            status.sensors.len(),
            has_smart,
            status.disk_smart.len(),
            has_power
        );
    }

    eprintln!(
        "ssh e2e ok: host={:?} system={system:?} cores={} mem_total={}KiB disks={}",
        status.host,
        status.cpu.len(),
        mem.total,
        status.disks.len()
    );
}

/// Custom commands and disabled keys against a real remote: the custom segment
/// must round-trip, the disabled segment must be absent from the output
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_custom_and_disabled() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");

    const DIR: &str = "/tmp/server_box_e2e_custom";
    let opts = ScriptOptions {
        disabled: vec!["Linux.net".into(), "BSD.net".into()],
        build_number: "e2e".into(),
    };
    let content = script::build_script(SystemType::Linux, &opts);
    let path = format!("{DIR}/status.sh");
    let payload = script::install_payload(SystemType::Linux, &content);
    ssh(
        &host,
        &script::install_command(SystemType::Linux, DIR, &path),
        Some(&payload),
    )
    .expect("install script");
    // The commands themselves are files in a fixed directory under the user's
    // home now, written in one round trip. This is the half a unit test cannot
    // check: that a real shell on a real host reads that directory and reports
    // what it finds.
    //
    // That directory is the real one — the path is fixed precisely so that
    // every reader agrees on it — so whatever the account already had there is
    // moved aside first and put back at the end.
    let cmd_dir = script::custom_cmd_dir(SystemType::Linux);
    let _ = ssh(
        &host,
        &format!("rm -rf \"{cmd_dir}.e2e\"; mv \"{cmd_dir}\" \"{cmd_dir}.e2e\""),
        None,
    );
    let cmds = vec![(
        100u32,
        "e2e_probe".to_string(),
        "echo custom-cmd-works".to_string(),
    )];
    let installed = ssh(
        &host,
        &script::install_custom_cmds_script(SystemType::Linux, &cmds),
        None,
    );
    let raw = installed
        .and_then(|_| {
            ssh(
                &host,
                &script::exec_command(SystemType::Linux, &path, ShellFunc::Status),
                None,
            )
        })
        .inspect_err(|_| restore_custom_cmd_dir(&host, cmd_dir))
        .expect("install custom commands and run status script");
    let listing = ssh(
        &host,
        &script::read_custom_cmds_script(SystemType::Linux),
        None,
    )
    .unwrap_or_default();
    restore_custom_cmd_dir(&host, cmd_dir);
    let _ = ssh(&host, &format!("rm -rf {DIR}"), None);

    // The editor's read path against a real shell: `base64`/`tr` exist and the
    // command comes back byte-identical to what was written.
    assert_eq!(
        script::parse_custom_cmds_listing(&listing),
        Some(vec![(
            100,
            "e2e_probe".to_string(),
            "echo custom-cmd-works".to_string()
        )]),
        "listing must round-trip; raw: {listing:?}"
    );

    let segments = script::parse_script_output(&raw);
    assert_eq!(
        segments
            .get(&script::custom_result_key("e2e_probe"))
            .map(String::as_str),
        // Byte-for-byte since the output is base64-carried: `echo`'s own
        // newline is part of what the command printed
        Some("custom-cmd-works\n"),
        "custom command segment must round-trip"
    );
    assert!(
        !segments.contains_key(commands::NET),
        "disabled net segment must be absent; keys: {:?}",
        segments.keys().collect::<Vec<_>>()
    );
    assert!(
        segments.contains_key(commands::MEM),
        "non-disabled segments still present"
    );
}

/// The process function (`-p`) on a real remote — the most complex generated
/// body (busybox detection, /proc/<pid>/io loop). Read-only, safe to execute.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_process_function() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");

    const DIR: &str = "/tmp/server_box_e2e_proc";
    let content = script::build_script(
        SystemType::Linux,
        &ScriptOptions {
            build_number: "e2e".into(),
            ..Default::default()
        },
    );
    let path = format!("{DIR}/status.sh");
    let payload = script::install_payload(SystemType::Linux, &content);
    ssh(
        &host,
        &script::install_command(SystemType::Linux, DIR, &path),
        Some(&payload),
    )
    .expect("install script");
    let raw = ssh(
        &host,
        &script::exec_command(SystemType::Linux, &path, ShellFunc::Process),
        None,
    )
    .expect("run process function");
    let _ = ssh(&host, &format!("rm -rf {DIR}"), None);

    // The load average comes first where the machine has one; the table's
    // header is the first line after it.
    let lines: Vec<&str> = raw
        .lines()
        .skip_while(|l| l.starts_with(script::PROCESS_LOAD_MARKER))
        .collect();
    assert!(
        lines.len() > 3,
        "expected a process list, got {} lines",
        lines.len()
    );
    assert!(
        lines[0].contains("PID") && lines[0].contains("START_ID"),
        "first line should be the process table's header, got: {:?}",
        lines[0]
    );
}

/// The services page on a real machine, run the way the app runs it: the
/// detector through `sh`, then every command a listing is read from handed
/// to the account's login shell as it is (fish on some test machines), read
/// by `parse_listing`. Read-only: no unit is acted on.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_service_listing() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    let probe = service::parse_probe(&ssh(&host, service::DETECT_SCRIPT, None).expect("run the detector"));
    let manager = probe
        .manager_type
        .unwrap_or_else(|| panic!("no manager this build lists: {:?}", probe.description()));

    let outputs: std::collections::HashMap<String, CommandOutput> = service::listing_commands(manager)
        .into_iter()
        .map(|(name, command)| {
            let output = match command {
                Some(command) => match run_ssh(&host, &command, None) {
                    Ok(out) => CommandOutput {
                        stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
                        stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
                        succeeded: out.status.success(),
                    },
                    Err(e) => CommandOutput::failed(e),
                },
                None => CommandOutput::failed("no such command"),
            };
            (name.to_string(), output)
        })
        .collect();
    let listing = service::parse_listing(manager, &outputs).unwrap_or_else(|e| panic!("listing: {}", e.detail));
    assert!(!listing.units.is_empty(), "a machine with no units: {:?}", listing.notice);
    if manager == service::ServiceManagerType::Systemd {
        assert!(listing.sampled_at_millis.is_some(), "the machine's clock comes with the timestamps");
        assert!(
            listing.units.iter().any(|u| u.state == service::ServiceState::Running),
            "a systemd machine runs something"
        );
    }
    // The commands for a unit are built from it, and its log reads.
    let unit = &listing.units[0];
    if let Some(command) = manager.recent_log_command(unit, 3) {
        let out = run_ssh(&host, &command, None).expect("read a log");
        let output = CommandOutput {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            succeeded: out.status.success(),
        };
        let _ = service::parse_recent_log(manager, &output);
    }
}

/// A unit's recent log on a real systemd machine, read as accounts that can,
/// partly can and cannot read the journal, the way the app reads it.
///
/// The machine is `scripts/service-log-e2e.sh`'s: `e2e-logger.service` has
/// logged, `ownlog` has a journal file of its own, `nojournal` has none and is
/// in neither `adm` nor `systemd-journal`.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST_JOURNAL (scripts/service-log-e2e.sh)"]
fn ssh_e2e_unix_service_log() {
    use service::{ServiceManagerType::Systemd, ServiceScope, ServiceState, ServiceUnit, ServiceUnitType};
    let host = journal_host().expect("SBM_E2E_SSH_HOST_JOURNAL must be set");
    let unit = |name: &str| ServiceUnit::new(name, ServiceUnitType::Service, ServiceScope::System, ServiceState::Running);
    let read = |user: &str, unit: &ServiceUnit, shell: &str| {
        let command = Systemd.recent_log_command(unit, 5).expect("systemd reads by unit");
        let quoted = format!("{shell} -c '{}'", command.replace('\'', r"'\''"));
        let out = run_ssh(&format!("{user}@{host}"), &quoted, None).expect("ssh");
        let output = CommandOutput {
            stdout: String::from_utf8_lossy(&out.stdout).into_owned(),
            stderr: String::from_utf8_lossy(&out.stderr).into_owned(),
            succeeded: out.status.success(),
        };
        (service::parse_recent_log(Systemd, &output), output)
    };
    let logger = unit("e2e-logger");

    let (log, output) = read("root", &logger, "sh");
    let log = log.unwrap_or_else(|| panic!("root reads the log: {output:?}"));
    assert!(log.lines.iter().any(|l| l.text.ends_with("hello from e2e")), "{log:?}");
    assert!(!log.unreadable);

    let (log, output) = read("root", &unit("never-ran"), "sh");
    let log = log.unwrap_or_else(|| panic!("a unit that never ran has a log: {output:?}"));
    assert!(log.lines.is_empty() && !log.unreadable, "{log:?}");

    // Not one journal file opened: journalctl fails, and that is the hint.
    let (log, output) = read("nojournal", &logger, "sh");
    assert!(!output.succeeded, "{output:?}");
    let log = log.unwrap_or_else(|| panic!("no permission is an answer: {output:?}"));
    assert!(log.lines.is_empty() && log.unreadable, "{log:?}");

    // Its own file opened, the system's not: journalctl succeeds, same hint.
    let (log, output) = read("ownlog", &logger, "sh");
    assert!(output.succeeded, "{output:?}");
    let log = log.unwrap_or_else(|| panic!("hidden entries are an answer: {output:?}"));
    assert!(log.lines.is_empty() && log.unreadable, "{log:?}");

    // A systemd machine whose journalctl is gone has no log to read by unit.
    let (log, output) = read("root", &logger, "env PATH=/var/empty /bin/sh");
    assert!(!output.succeeded, "{output:?}");
    assert_eq!(log, None, "{output:?}");
}

/// The benchmark's install and poll on a real machine, as the app runs them
/// (each command is its own `sh -c`, handed to the login shell), under a
/// throwaway `HOME` so the account's own copy is not touched. Nothing is
/// benchmarked.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_bench_install_and_poll() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    const HOME: &str = "/tmp/server_box_e2e_bench";
    let at_home = |command: &str| format!("env HOME={HOME} {command}");
    let run = |command: &str, stdin: Option<&str>| {
        let out = run_ssh(&host, &at_home(command), stdin).expect("ssh");
        String::from_utf8_lossy(&out.stdout).into_owned()
    };
    let _ = ssh(&host, &format!("rm -rf {HOME} && mkdir -p {HOME}"), None);

    assert!(run(&bench::probe_command(), None).contains(bench::SCRIPT_MISSING));
    let installed = run(&bench::install_entry(), Some("#!/bin/sh\nexit 0\n"));
    assert!(installed.contains(bench::SCRIPT_INSTALLED), "{installed}");
    assert!(run(&bench::probe_command(), None).contains(bench::SCRIPT_PRESENT));

    // No run there: answered, and absent.
    let poll = bench::BenchPollState::parse(&run(&bench::poll_command(&bench::run_dir("")), None));
    assert!(poll.answered, "{poll:?}");
    assert!(!poll.dir_exists, "{poll:?}");

    let _ = ssh(&host, &format!("rm -rf {HOME}"), None);
}

/// The account's crontab, read as the app reads it, and written back by
/// nobody: the check is that the document renders back to exactly what
/// `crontab -l` printed, which is what a save would send.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_cron_listing() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    let quoted = format!("sh -c '{}'", cron::LIST_SCRIPT.replace('\'', r"'\''"));
    let out = run_ssh(&host, &quoted, None).expect("ssh");
    let (stdout, stderr) = (
        String::from_utf8_lossy(&out.stdout).into_owned(),
        String::from_utf8_lossy(&out.stderr).into_owned(),
    );
    let catalog = match cron::read_listing(&stdout, &stderr, out.status.code(), out.status.success()) {
        Ok(catalog) => catalog,
        Err(failure) if failure.not_installed => {
            eprintln!("skipped: crontab is not installed on {host}");
            return;
        }
        Err(failure) => panic!("listing: {failure:?}"),
    };
    assert!(!catalog.user.is_empty());
    assert!(catalog.clock.is_some(), "a date that knows %z: {stdout}");

    let raw = ssh_stdout(&host, "crontab -l 2>/dev/null").replace("\r\n", "\n");
    let expected = if raw.is_empty() || raw.ends_with('\n') { raw } else { format!("{raw}\n") };
    assert_eq!(catalog.document.render(), expected);
}

/// Docker and Podman, each the host has, listed the way the app refreshes
/// them: one batch, split on its marker, each part parsed. Read only, and
/// skipped where neither runtime answers this account.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_container_listing() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    use container::{ContainerCmd, ContainerType};
    let separator = format!("{}_e2e_0", container::SEPARATOR_PREFIX);
    let cmds = [ContainerCmd::Version, ContainerCmd::Ps, ContainerCmd::Stats];
    let mut exercised = 0;
    for ty in [ContainerType::Docker, ContainerType::Podman] {
        let batch = ContainerCmd::exec_selected(&cmds, ty, &separator);
        let command = container::build_runtime_command(&batch, ty, None, false);
        let out = run_ssh(&host, &command, None).expect("ssh");
        let (stdout, stderr) = (
            String::from_utf8_lossy(&out.stdout).into_owned(),
            String::from_utf8_lossy(&out.stderr).into_owned(),
        );
        let code = out.status.code().unwrap_or(-1);
        // Skipped only where the runtime is absent, or refuses this account
        // (the app's sudo path, which this test does not take). Any other
        // failure is the runtime misbehaving, and fails the test.
        let refused = stderr.to_lowercase().contains("permission denied");
        if container::is_not_installed(ty, &stdout, &stderr, code) || refused {
            eprintln!("{}: not usable here: {:?}", ty.name(), container::user_facing_output(&stderr, &stdout));
            continue;
        }
        assert!(
            out.status.success(),
            "{} failed (exit {code}): {:?}",
            ty.name(),
            container::user_facing_output(&stderr, &stdout)
        );
        if ty == ContainerType::Docker && container::is_podman_emulation(&stderr) {
            continue;
        }
        let segments = container::split_segments(&stdout, &separator, Some(code));
        assert_eq!(segments.len(), cmds.len(), "{stdout}");
        // Each command's own status comes back with its output.
        assert!(segments.iter().all(|s| s.exit_code == Some(0)), "{segments:?}");
        let segments: Vec<String> = segments.into_iter().map(|s| s.output).collect();
        assert!(container::parse_version(&segments[0]).is_some(), "{}", segments[0]);
        let listed = match ty {
            ContainerType::Docker => container::parse_docker_ps(&segments[1]),
            ContainerType::Podman => container::parse_podman_ps(&segments[1]),
        };
        let rows = segments[1].lines().filter(|l| !l.trim().is_empty()).count();
        assert_eq!(listed.len(), rows, "every row read: {}", segments[1]);

        let images = ContainerCmd::Images.exec(ty);
        let out = run_ssh(&host, &container::build_runtime_command(&images, ty, None, false), None).expect("ssh");
        assert!(out.status.success());
        let raw = String::from_utf8_lossy(&out.stdout).into_owned();
        let parsed = container::parse_images(&raw, ty);
        // Docker answers a line per image, Podman one array.
        assert_eq!(parsed.is_empty(), raw.trim().is_empty() || raw.trim() == "[]", "{raw}");
        eprintln!("{}: {} containers, {} images", ty.name(), listed.len(), parsed.len());
        exercised += 1;
    }
    if exercised == 0 {
        eprintln!("skipped: no container runtime answers on {host}");
    }
}

/// The file browser's shell listing and stat on a real machine, as SCP runs
/// them: the command handed to the login shell as it is. Read only.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_file_listing() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    let out = run_ssh(&host, &files::list_command("/etc"), None).expect("ssh");
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    let entries = files::parse_records(&String::from_utf8_lossy(&out.stdout)).expect("a listing");
    let hosts = entries.iter().find(|e| e.name == "hosts").expect("/etc/hosts listed");
    assert_eq!(hosts.kind, files::FileKind::File);
    assert!(hosts.size.is_some() && hosts.mode.is_some() && hosts.mtime.is_some());

    let out = run_ssh(&host, &files::stat_command("/etc/hosts"), None).expect("ssh");
    assert_eq!(files::parse_records(&String::from_utf8_lossy(&out.stdout)).unwrap()[0].name, "hosts");

    // The commands with shell syntax of their own, through the login shell
    // (fish on some test machines), in a throwaway directory.
    // A directory of its own, made by `mktemp` so nothing already on the host
    // is touched, and removed by the guard on every way out of the test.
    let dir = ssh(&host, "mktemp -d /tmp/server_box_e2e.XXXXXX", None).expect("mktemp").trim().to_owned();
    assert!(dir.starts_with("/tmp/server_box_e2e."), "{dir}");
    struct Cleanup<'a>(&'a str, String);
    impl Drop for Cleanup<'_> {
        fn drop(&mut self) {
            let _ = ssh(self.0, &format!("rm -rf -- '{}'", self.1), None);
        }
    }
    let _cleanup = Cleanup(&host, dir.clone());
    let dir = dir.as_str();
    // Absent for certain: the directory was empty when made.
    let out = run_ssh(&host, &files::stat_command(&format!("{dir}/missing")), None).expect("ssh");
    assert_eq!(out.status.code(), Some(files::STAT_ABSENT_EXIT));
    ssh(&host, &format!("mkdir {dir}/d && echo x > {dir}/f"), None).expect("set up");
    let rename = run_ssh(&host, &files::rename_command(&format!("{dir}/f"), &format!("{dir}/d"), true), None).expect("ssh");
    assert!(!rename.status.success(), "a rename onto a directory is refused");
    assert!(has_file(&host, &format!("{dir}/f")));
    let renamed = run_ssh(&host, &files::rename_command(&format!("{dir}/f"), &format!("{dir}/g"), true), None).expect("ssh");
    assert!(renamed.status.success(), "{}", String::from_utf8_lossy(&renamed.stderr));
    for path in [format!("{dir}/g"), format!("{dir}/d")] {
        let out = run_ssh(&host, &files::remove_command(&path, None, false, false), None).expect("ssh");
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        assert!(!has_file(&host, &path));
    }

    // The Agent's guest file tools, handed to `sh` as the local userland runs
    // them: an atomic write that keeps the mode, and a capped read.
    let target = format!("{dir}/run.sh");
    let _ = ssh(&host, &format!("printf old > {target} && chmod 755 {target}"), None);
    ssh(&host, &files::atomic_write_command(&target), Some("aGVsbG8gd29ybGQ=")).expect("write");
    assert_eq!(ssh_stdout(&host, &format!("stat -c %a {target}")).trim(), "755");
    // A new file takes the umask's mode, not mktemp's 0600.
    let fresh = format!("{dir}/new.txt");
    ssh(&host, &format!("umask 022; {}", files::atomic_write_command(&fresh)), Some("aGk=")).expect("write new");
    assert_eq!(ssh_stdout(&host, &format!("stat -c %a {fresh}")).trim(), "644");
    assert_eq!(ssh_stdout(&host, &format!("ls {dir}")).lines().filter(|l| l.starts_with("new.txt.")).count(), 0, "no staged copy left behind");
    let read = ssh(&host, &files::capped_read_command(&target, 5), None).expect("read");
    assert_eq!(files::parse_capped_read(&read, 5).unwrap(), (11, b"hello".to_vec()));
    let root = ssh(&host, &files::stat_command("/"), None).expect("stat /");
    assert_eq!(files::parse_records(&root).unwrap()[0].name, "/");

    let home = files::parse_home(&ssh_stdout(&host, &files::home_command(ssh_stdout(&host, "id -un").trim())));
    assert!(home.is_some_and(|h| h.starts_with('/')));
}

/// tmux discovery on a real machine; skipped where tmux is not installed.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST and a reachable SSH server"]
fn ssh_e2e_unix_tmux_discovery() {
    let host =
        ssh_host().expect("SBM_E2E_SSH_HOST must be set in the environment or workspace-root .env");
    let out = run_ssh(&host, tmux::FIND_COMMAND, None).expect("ssh");
    let Some(bin) = tmux::parse_find(&String::from_utf8_lossy(&out.stdout), out.status.success()) else {
        eprintln!("skipped: no tmux on {host}");
        return;
    };
    let out = run_ssh(&host, &tmux::list_sessions_command(&bin), None).expect("ssh");
    let listing = tmux::parse_sessions(&String::from_utf8_lossy(&out.stdout));
    assert_eq!(listing.unreadable, 0, "{}", String::from_utf8_lossy(&out.stdout));
    eprintln!("tmux at {bin}: {} sessions", listing.sessions.len());
    if let Some(session) = listing.sessions.first() {
        let out = run_ssh(&host, &tmux::list_windows_command(&bin, &session.id), None).expect("ssh");
        assert!(!tmux::parse_windows(&String::from_utf8_lossy(&out.stdout)).is_empty());
    }
}

/// Windows full chain: EncodedCommand install (works from cmd.exe default
/// shells), -File execution, WMI double-sample output, CRLF splitting, and
/// direct-vs-script parse comparisons. Status function only — destructive
/// functions are never executed.
#[test]
#[ignore = "requires SBM_E2E_SSH_HOST_WINDOWS and a reachable Windows SSH server"]
fn ssh_e2e_windows_script_parse_matches_direct_commands() {
    let host = windows_host()
        .expect("SBM_E2E_SSH_HOST_WINDOWS must be set in the environment or workspace-root .env");

    // Resolve the real temp dir first (cmd expands %TEMP%; PowerShell default
    // shells would print it literally, so fall back to an encoded query)
    let temp = {
        let t = ssh_raw(&host, "echo %TEMP%", None)
            .unwrap_or_default()
            .trim()
            .to_string();
        if t.contains(':') {
            t
        } else {
            ssh_raw(
                &host,
                &script::encoded_powershell_command("Write-Output $env:TEMP"),
                None,
            )
            .expect("resolve TEMP")
            .trim()
            .to_string()
        }
    };
    assert!(temp.contains(':'), "unexpected TEMP dir: {temp:?}");
    let dir = format!(r"{temp}\server_box_e2e");
    let path = format!(r"{dir}\status.ps1");

    let content = script::build_script(
        SystemType::Windows,
        &ScriptOptions {
            build_number: "e2e".into(),
            ..Default::default()
        },
    );
    // `install_payload`, not `content`: the Windows install command stops at a
    // marker line rather than at EOF, and the marker is this function's job
    let payload = script::install_payload(SystemType::Windows, &content);
    ssh_raw(
        &host,
        &script::install_command(SystemType::Windows, &dir, &path),
        Some(&payload),
    )
    .expect("install script");
    let raw = ssh_raw(
        &host,
        &script::exec_command(SystemType::Windows, &path, ShellFunc::Status),
        None,
    )
    .expect("run status script");
    // A second poll, for the net counters to be compared across the two
    let raw_next = ssh_raw(
        &host,
        &script::exec_command(SystemType::Windows, &path, ShellFunc::Status),
        None,
    )
    .expect("run status script again");
    let _ = ssh_raw(
        &host,
        &script::encoded_powershell_command(&format!("Remove-Item -Recurse -Force '{dir}'")),
        None,
    );

    let segments = script::parse_script_output(&raw);
    assert!(!segments.is_empty(), "no segments parsed; raw: {raw:?}");
    let sign = segments.get("echo").map(String::as_str).unwrap_or("");
    assert!(
        sign.contains("__windows"),
        "expected windows sign, got {sign:?}"
    );

    let status = sbm_parser::parse_status(SystemType::Windows, &segments);

    let mem = status.mem.expect("mem parsed");
    assert!(mem.total > 0);
    assert!(!status.cpu.is_empty(), "cpu parsed");
    assert!(!status.disks.is_empty(), "disks parsed");
    assert!(status.uptime.is_some(), "uptime parsed");
    assert!(
        !status.net.is_empty(),
        "net counters parsed from WMI double sample"
    );

    // Counters since boot, as on Unix: none goes down between two polls, and a
    // host with a session open moves some bytes. Rates would do neither
    // reliably — which is what the app once read these as.
    let next = sbm_parser::parse_status(
        SystemType::Windows,
        &script::parse_script_output(&raw_next),
    );
    let mut grew = false;
    for a in &status.net {
        let Some(b) = next.net.iter().find(|b| b.device == a.device) else {
            continue;
        };
        assert!(
            b.rx_bytes >= a.rx_bytes && b.tx_bytes >= a.tx_bytes,
            "{}: counters went down: {a:?} -> {b:?}",
            a.device
        );
        grew |= b.rx_bytes > a.rx_bytes || b.tx_bytes > a.tx_bytes;
    }
    assert!(grew, "no interface counted any traffic between two polls");

    let remote_epoch: i64 = segments["time"]
        .trim()
        .parse()
        .expect("time is a unix epoch");
    let local_epoch = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_secs() as i64;
    assert!(
        (remote_epoch - local_epoch).abs() < 300,
        "clock skew too large"
    );

    // Direct runs via EncodedCommand, so the remote default shell is irrelevant
    let direct = |cmd: &str| ssh_raw(&host, &script::encoded_powershell_command(cmd), None);

    let direct_host =
        direct(manifest_cmd(SystemType::Windows, commands::HOST)).expect("direct host");
    assert_eq!(
        status.host,
        sbm_parser::common::parse_hostname(&direct_host),
        "hostname"
    );

    let direct_mem = sbm_parser::windows::parse_mem(
        &direct(manifest_cmd(SystemType::Windows, commands::MEM)).expect("direct mem"),
    )
    .expect("direct mem parses");
    assert_eq!(mem.total, direct_mem.total, "mem.total: script vs direct");

    let direct_cpu = sbm_parser::windows::parse_cpu(
        &direct(manifest_cmd(SystemType::Windows, commands::CPU)).expect("direct cpu"),
        &[],
    );
    assert_eq!(
        status.cpu.len(),
        direct_cpu.len(),
        "cpu core count: script vs direct"
    );

    let direct_sys = sbm_parser::common::parse_hostname(
        &direct(manifest_cmd(SystemType::Windows, commands::SYS)).expect("direct sys"),
    );
    assert_eq!(status.sys, direct_sys, "sys: script vs direct");

    // GPU contract: script parse equals direct parse (either may be empty)
    let direct_nvidia = sbm_parser::gpu::nvidia_from_xml(
        &direct(manifest_cmd(SystemType::Windows, commands::NVIDIA)).unwrap_or_default(),
    );
    let script_names: Vec<_> = status.nvidia.iter().map(|g| &g.name).collect();
    let direct_names: Vec<_> = direct_nvidia.iter().map(|g| &g.name).collect();
    assert_eq!(script_names, direct_names, "GPU names: script vs direct");

    eprintln!(
        "windows ssh e2e ok: host={:?} sys={:?} cores={} mem_total={}KiB disks={} net_ifaces={:?} gpus={}",
        status.host,
        status.sys,
        status.cpu.len(),
        mem.total,
        status.disks.len(),
        status.net.iter().map(|n| &n.device).collect::<Vec<_>>(),
        status.nvidia.len()
    );
}
