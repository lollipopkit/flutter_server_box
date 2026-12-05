//! ServerBox shared status parsing library
//!
//! Pure parsing, no IO: input is a map of command key → raw output, output is
//! structured status. The semantic baseline is the app's Dart
//! implementation (`lib/data/model/server/`); behavior is locked by the app's
//! fixture tests during migration.
//!
//! Design constraints:
//! - Parsers emit raw counters (CPU ticks, cumulative NIC bytes, disk sectors);
//!   deltas/windowing are done by the caller or this crate's pure functions
//!   (the delta helpers in `types::`) — no mutable state is held
//! - Units follow the data source: memory/disk in KiB (meminfo/df -k), network in bytes

pub mod agents;
pub mod arm;
pub mod bench;
pub mod bsd;
pub mod cleanup;
pub mod capabilities;
pub mod commands;
pub mod common;
pub mod container;
pub mod container_backup;
pub mod desktop;
pub mod exec_session;
pub mod files;
pub mod firewall;
pub mod cron;
pub mod gpu;
pub mod inference;
pub mod iperf;
pub mod kernel;
pub mod linux;
pub mod monitor_agent;
pub mod output;
pub mod proc;
pub mod proxy;
pub mod protocol;
pub mod script;
pub mod service;
pub mod shares;
pub mod smart;
pub mod snippet;
pub mod stack;
pub mod storage;
pub mod sudo;
pub mod system;
pub mod tailscale;
pub mod tmux;
pub mod top_procs;
pub mod types;
pub mod ubuntu_pro;
pub mod users;
pub mod waf;
pub mod windows;

use std::collections::HashMap;
use types::*;

#[derive(Debug, Clone, Copy, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum SystemType {
    Linux,
    /// BSD family, including macOS
    Bsd,
    Windows,
}

/// Parsed data from one collection round.
///
/// `None` and empty fields mean that the corresponding command was unavailable
/// or its output could not be parsed. A failure in one segment does not discard
/// the other segments.
#[derive(Debug, Clone, Default, serde::Serialize, serde::Deserialize)]
pub struct ServerStatus {
    pub cpu: Vec<CpuCore>,
    /// CPU model → logical core count (keeping first-seen order)
    pub cpu_brand: Vec<(String, u32)>,
    pub mem: Option<Memory>,
    pub swap: Option<Swap>,
    /// Each swap area [`swap`](ServerStatus::swap) adds up (Linux
    /// `/proc/swaps`). Sizes in bytes.
    pub swap_areas: Vec<SwapArea>,
    pub disks: Vec<Disk>,
    /// Every block device, mounted or not (Linux `lsblk`). Sizes in bytes,
    /// unlike [`disks`](ServerStatus::disks).
    pub block_devices: Vec<BlockDevice>,
    pub net: Vec<NetIface>,
    pub temps: Temperatures,
    pub conn: Option<Conn>,
    /// KNOWN CROSS-PLATFORM DIFFERENCE (see `monitor/CLAUDE.md`): Linux/Bsd
    /// go through `common::parse_uptime`, which normalizes the `uptime`
    /// command's varied output into one string shape; Windows instead
    /// pre-formats the string in PowerShell and this field just passes it
    /// through unparsed (reusing `common::parse_hostname` as a generic
    /// trim-and-pass helper) — the presentation format is not guaranteed
    /// identical across platforms.
    pub uptime: Option<String>,
    /// System version description (PRETTY_NAME / uname / OsName).
    /// KNOWN CROSS-PLATFORM DIFFERENCE: only Linux's `common::parse_sys_version`
    /// is a real distro/version parser; Bsd/Windows repurpose
    /// `common::parse_hostname` (a generic single-line trimmer) against
    /// `uname -or`/`OsName` output — works today because those happen to be
    /// single clean lines, but this field is not semantically a "hostname
    /// parser" output on those platforms, just reused machinery.
    pub sys: Option<String>,
    /// `/etc/os-release`'s `ID=`, e.g. `rhel`, `linuxmint`, `opensuse-leap`.
    ///
    /// Linux only, and only where that file exists: it is the identifier
    /// os-release defines for programs to match on, as opposed to [`sys`],
    /// which is the same file's line for a person to read. Bsd and Windows
    /// have no equivalent and leave this empty.
    ///
    /// Covered by `capabilities::Capabilities::sys` rather than a field of its
    /// own — it comes out of the same command, so its support is that of
    /// [`sys`] by construction.
    ///
    /// [`sys`]: ServerStatus::sys
    pub os_id: Option<String>,
    /// `/etc/os-release`'s `ID_LIKE=`, split on whitespace, closest base first.
    ///
    /// Empty on the great majority of installs — only a derivative declares
    /// one. See [`os_id`](ServerStatus::os_id).
    pub os_id_like: Vec<String>,
    pub host: Option<String>,
    /// The machine's own interface addresses, as it reported them.
    ///
    /// Every address the `ip` command printed and nothing else — loopback,
    /// LAN, netmasks that happen to parse, the lot. Which of them count as
    /// reachable from outside is the caller's question, and the app answers it
    /// with the one table it already has; see `common::parse_ips`.
    ///
    /// Empty where the command found nothing to say, which is also what a
    /// machine with no `ip`, `ifconfig` or `hostname` looks like.
    pub ips: Vec<String>,
    pub diskio: Vec<DiskIoPiece>,
    pub batteries: Vec<Battery>,
    pub sensors: Vec<SensorItem>,
    pub nvidia: Vec<NvidiaSmiItem>,
    pub amd: Vec<AmdSmiItem>,
    pub gpus: Vec<GpuItem>,
    pub disk_smart: Vec<DiskSmart>,
    /// 1m / 5m / 15m load averages.
    #[serde(default)]
    pub load_avg: Option<[f64; 3]>,
    /// Average CPU clock frequency in MHz.
    #[serde(default)]
    pub cpu_freq_mhz: Option<f64>,
    /// Kernel release string (e.g. `6.8.0-51-generic`).
    #[serde(default)]
    pub kernel: Option<String>,
    /// Machine hardware architecture (e.g. `x86_64`, `aarch64`).
    #[serde(default)]
    pub arch: Option<String>,
    /// Top CPU-consuming processes (up to 5).
    #[serde(default)]
    pub top_procs: Vec<TopProcess>,
    /// Linux over the script: every process's CPU time, which the caller
    /// keeps and hands back to [`top_procs::top_between`] with the next.
    #[serde(default)]
    pub proc_sample: Option<types::ProcSample>,
    /// TCP socket counts by state (`ESTAB`, `LISTEN`, `TIME_WAIT`, `CLOSE_WAIT`, ...).
    #[serde(default)]
    pub tcp_states: Vec<(String, u64)>,
    /// Interface name → primary IP/CIDR address.
    #[serde(default)]
    pub iface_addrs: Vec<(String, String)>,
    /// Interface name → physical link speed in Mbps (Linux sysfs).
    #[serde(default)]
    pub iface_speeds: Vec<(String, u64)>,
}

/// Options that affect status parsing.
#[derive(Debug, Clone, Copy)]
pub struct ParseOptions {
    /// Divisor applied to temperature readings. Linux thermal zones report
    /// millidegrees Celsius (`1000.0`); direct Celsius readings use `1.0`.
    pub temp_divisor: f64,
}

impl Default for ParseOptions {
    fn default() -> Self {
        Self { temp_divisor: 1000.0 }
    }
}

/// Parses raw command output keyed by the identifiers in [`commands`].
pub fn parse_status(system: SystemType, raw: &HashMap<String, String>) -> ServerStatus {
    parse_status_opts(system, raw, ParseOptions::default())
}

pub fn parse_status_opts(
    system: SystemType,
    raw: &HashMap<String, String>,
    opts: ParseOptions,
) -> ServerStatus {
    let get = |key: &str| raw.get(key).map(String::as_str).unwrap_or("");
    let nvidia = gpu::nvidia_from_xml(get(commands::NVIDIA));
    let amd = gpu::amd_from_json(get(commands::AMD));
    let mut gpus = gpu::linux_drm_from_output(get(commands::GPU));
    gpus.extend(gpu::nvidia_as_gpu(&nvidia));
    gpus.extend(gpu::amd_as_gpu(&amd));
    let (kernel, arch) = common::parse_kernel_arch(get(commands::SYS));
    let mut status = ServerStatus {
        uptime: common::parse_uptime(get(commands::UPTIME)),
        load_avg: common::parse_load_avg(get(commands::UPTIME)),
        host: common::parse_hostname(get(commands::HOST)),
        // Cross-platform, like `host`: three different commands produce it,
        // and one tolerant parser reads all three.
        ips: common::parse_ips(get(commands::IP)),
        iface_addrs: common::parse_iface_addrs(get(commands::IP)),
        kernel,
        arch,
        nvidia,
        amd,
        gpus,
        ..ServerStatus::default()
    };

    match system {
        SystemType::Linux => {
            status.cpu = linux::parse_cpu(get(commands::CPU));
            status.proc_sample = top_procs::parse_sample(get(commands::CPU));
            status.cpu_brand = linux::parse_cpu_brand(get(commands::CPU_BRAND));
            status.cpu_freq_mhz = linux::parse_cpu_freq_mhz(get(commands::CPU_BRAND));
            status.mem = linux::parse_mem(get(commands::MEM));
            status.swap = linux::parse_swap(get(commands::MEM));
            status.swap_areas = linux::parse_swap_areas(get(commands::MEM));
            status.disks = linux::parse_disk(get(commands::DISK));
            status.block_devices = linux::parse_block_devices(get(commands::DISK));
            status.net = linux::parse_net(get(commands::NET));
            status.iface_speeds = common::parse_iface_speeds(get(commands::NET));
            status.temps = linux::parse_temps(
                get(commands::TEMP_TYPE),
                get(commands::TEMP_VAL),
                opts.temp_divisor,
            );
            status.conn = linux::parse_conn(get(commands::CONN));
            status.tcp_states = common::parse_tcp_states(get(commands::CONN));
            status.sys = common::parse_sys_version(get(commands::SYS));
            status.os_id = common::parse_os_id(get(commands::SYS));
            status.os_id_like = common::parse_os_id_like(get(commands::SYS));
            status.diskio = linux::parse_diskio(get(commands::DISKIO));
            // Matches the app: only lithium-polymer batteries are collected
            status.batteries = linux::parse_batteries(get(commands::BATTERY), true);
            status.sensors = linux::parse_sensors(get(commands::SENSORS));
            status.disk_smart = smart::parse(get(commands::DISK_SMART));
        }
        SystemType::Bsd => {
            status.cpu = bsd::parse_cpu(get(commands::CPU));
            status.top_procs = common::parse_top_procs(get(commands::CPU));
            status.cpu_brand = bsd::parse_cpu_brand(get(commands::CPU_BRAND));
            status.cpu_freq_mhz = bsd::parse_cpu_freq_mhz(get(commands::CPU_BRAND));
            status.mem = bsd::parse_mem(get(commands::MEM));
            status.disks = bsd::parse_disk(get(commands::DISK));
            status.net = bsd::parse_net(get(commands::NET));
            status.sys = common::parse_hostname(get(commands::SYS));
            // `smartctl -a -j` output is the same generic JSON shape on
            // macOS as Linux; `smart::parse`'s `is_physical_disk` already
            // accepts the `/dev/diskN` device names the Bsd DISK_SMART
            // command produces
            status.disk_smart = smart::parse(get(commands::DISK_SMART));
        }
        SystemType::Windows => {
            status.cpu = windows::parse_cpu(get(commands::CPU), &[]);
            status.cpu_brand = windows::parse_cpu_brand(get(commands::CPU));
            status.mem = windows::parse_mem(get(commands::MEM));
            status.disks = windows::parse_disks(get(commands::DISK));
            status.temps = windows::parse_temps(get(commands::TEMP));
            status.sys = common::parse_hostname(get(commands::SYS));
            // Windows uptime is pre-formatted by PowerShell
            status.uptime = common::parse_hostname(get(commands::UPTIME));
            status.conn = get(commands::CONN).trim().parse().ok().map(|count| Conn {
                max_conn: count,
                fail: 0,
            });
            status.batteries = windows::parse_batteries(get(commands::BATTERY));
            status.sensors = windows::parse_sensors(get(commands::SENSORS));
            status.disk_smart = windows::parse_disk_smart(get(commands::DISK_SMART));
            // Cumulative counters, as on the other platforms: the caller derives
            // rates across polls
            status.net = windows::parse_net(get(commands::NET));
            status.diskio = windows::parse_diskio(get(commands::DISKIO));
        }
    }

    status
}
