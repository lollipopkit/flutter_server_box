//! Collection command manifest (single source of truth, see the shared-parser design)
//!
//! Commands, segment separator, and parsers evolve in lockstep. Both the app's
//! script generation and the monitor's local collection take commands from here.
//! Commands mirror the app's one by one
//! `lib/data/model/app/scripts/cmd_types.dart`。
//! Commands listed in [`EXTENDED`] are kept out of the fast status function
//! and emitted by the extended one instead; see that constant.

/// Output segment separator; scripts print `SrvBoxSep.<key>` before each segment
pub const SEPARATOR: &str = "SrvBoxSep";

// Command keys (matching the app's `ShellCmdType` enum names)
/// System-sign echo segment (`__linux` / `__bsd` / `__windows`), used by the app
/// to detect the remote OS from script output
pub const ECHO: &str = "echo";
pub const TIME: &str = "time";
pub const NET: &str = "net";
pub const SYS: &str = "sys";
pub const HOST: &str = "host";
pub const CPU: &str = "cpu";
pub const CPU_BRAND: &str = "cpuBrand";
pub const UPTIME: &str = "uptime";
pub const CONN: &str = "conn";
pub const DISK: &str = "disk";
pub const MEM: &str = "mem";
pub const TEMP_TYPE: &str = "tempType";
pub const TEMP_VAL: &str = "tempVal";
/// Windows single-segment temperature (InstanceName + Celsius JSON)
pub const TEMP: &str = "temp";
pub const DISKIO: &str = "diskio";
/// The machine's own interface addresses, so a server reached at a private
/// address can still say where it is — see `common::parse_ips`
pub const IP: &str = "ip";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CommandSpec {
    pub key: &'static str,
    pub cmd: &'static str,
}

/// Commands excluded from the fast status function (`SbStatus`), emitted by
/// the extended one (`SbStatusExt`) instead.
///
/// `IP` answers a question whose answer changes when a machine moves or its
/// lease does. Asking every few seconds spends a process spawn on a value
/// that is the same as it was ten thousand samples ago.
///
/// Both callers refresh these on a slow cadence instead: the app on a timer
/// (minutes), the monitor on its extended cycle.
pub const EXTENDED: &[&str] = &[IP];

impl CommandSpec {
    /// Whether this command belongs to the extended function rather than the
    /// fast status one — see [`EXTENDED`]
    pub fn is_extended(&self) -> bool {
        EXTENDED.contains(&self.key)
    }
}

// NOTE: table order is script wire format — the generated status script emits
// segments in this exact order, and it must match the Dart enum declaration
// order (`StatusCmdType` etc.) for byte-identical script generation.

/// Linux(App `StatusCmdType`)
pub const LINUX: &[CommandSpec] = &[
    CommandSpec { key: ECHO, cmd: "echo __linux" },
    CommandSpec { key: TIME, cmd: "date +%s" },
    CommandSpec {
        key: NET,
        cmd: r#"cat /proc/net/dev; echo __SBM_LINK_SPEED__; for d in /sys/class/net/*; do s=$(cat "$d/speed" 2>/dev/null); [ -n "$s" ] && [ "$s" -gt 0 ] 2>/dev/null && printf '%s %s\n' "${d##*/}" "$s"; done || true"#,
    },
    CommandSpec {
        key: SYS,
        // Three keys, not one. `PRETTY_NAME` is prose written for a person and
        // is what the status page shows; `ID` is os-release's machine-readable
        // identifier used to select the distribution's mark. `ID_LIKE`
        // identifies the closest recognized base distribution for derivatives.
        //
        // Both files are read, in the order os-release specifies — a system
        // that has only `/usr/lib/os-release` is answered, and one where
        // `/etc/os-release` is the usual symlink to it just prints each key
        // twice, which the parser resolves by taking the first.
        //
        // The old `/etc/*-release` glob stays as the fallback for a remote
        // with no os-release at all (CentOS 6 and older, some appliances);
        // there it finds only a `PRETTY_NAME`, and the mark falls back to
        // matching the prose exactly as before.
        cmd: "cat /etc/os-release /usr/lib/os-release 2>/dev/null | grep -E '^(ID|ID_LIKE|PRETTY_NAME)=' || cat /etc/*-release 2>/dev/null | grep ^PRETTY_NAME; echo __SBM_UNAME__; uname -rm 2>/dev/null || true",
    },
    CommandSpec {
        key: CPU,
        // Each process's `utime + stime` and RSS out of `/proc/<pid>/stat`
        // (`PID TICKS RSS_PAGES COMMAND`): `ps -o pcpu` is a lifetime average,
        // and the current figure is two of these apart (`top_procs`). The
        // command is cut at the *last* `) `, since it may hold either. Each
        // file by `getline`: a process gone since the glob is skipped, where
        // gawk stops at an input file it cannot open.
        cmd: r#"cat /proc/stat | grep cpu; echo __SBM_PROCS__ $(getconf PAGESIZE 2>/dev/null); awk 'BEGIN{for(i=1;i<ARGC;i++){if((getline s < ARGV[i])>0){o=index(s,"("); r=s; sub(/.*\) /,"",r); split(r,f," "); print substr(s,1,index(s," ")-1), f[12]+f[13], f[22], substr(s,o+1,length(s)-length(r)-o-2)} close(ARGV[i])}}' /proc/[0-9]*/stat 2>/dev/null || true"#,
    },
    CommandSpec { key: UPTIME, cmd: "uptime" },
    CommandSpec {
        key: CONN,
        cmd: "cat /proc/net/snmp; echo __SBM_TCP_STATES__; ss -tanH 2>/dev/null | awk '{c[$1]++} END {for (k in c) print k, c[k]}' || true",
    },
    CommandSpec {
        key: DISK,
        // Both, not one or the other: `lsblk` has the device tree and what is
        // not mounted, `df` what `lsblk` cannot see — NFS, SMB, every ZFS
        // dataset — and current numbers in a container (#1669); see
        // `linux::merge_disks`. `df -kT` for the filesystem type, tested by its
        // header rather than its exit status: GNU df exits 1 when any one mount
        // is unreadable and prints the rest anyway, while busybox may not have
        // `-T` at all.
        cmd: r#"lsblk --bytes --json --output FSTYPE,PATH,NAME,KNAME,MOUNTPOINT,FSSIZE,FSUSED,FSAVAIL,FSUSE%,UUID,TYPE,MODEL,SIZE,TRAN 2>/dev/null; echo __SBM_DF__; d=$(df -kT 2>/dev/null); case "$d" in *Type*) printf '%s\n' "$d" ;; *) df -k ;; esac"#,
    },
    // `/proc/swaps` after the totals: each swap area on its own (#1829).
    CommandSpec { key: MEM, cmd: "cat /proc/meminfo | grep -E 'Mem|Swap'; echo __SBM_SWAPS__; cat /proc/swaps 2>/dev/null" },
    // Quiet on purpose, unlike most of this table. The status function no
    // longer discards stderr — a command that could not run says so in its own
    // segment, and the page prints that where the reading would be (see
    // `unix_command`). A machine with no thermal zones leaves the glob
    // unexpanded, so the loop's reads fail and print nothing; that is not a
    // failure to read the temperature, it is a machine that has none, and the
    // page draws absence rather than an error.
    //
    // The hwmon half is where a CPU's own sensor lives on AMD (k10temp) and
    // some Intel (coretemp) — machines that may expose nothing but a static
    // `acpitz` zone (#1957). Both commands walk the same directories under
    // the same content gate — a device whose two readings do not both hold a
    // non-whitespace character contributes no line to either stream, so the
    // two stay line-aligned — and keep the same-named-device tradeoff the
    // table always had: two drives both called `nvme` leave one reading.
    // `case` rather than `[ -n ]` for the gate: `parse_temps` drops a blank
    // line from one stream and not the other, and a file reading as
    // whitespace alone must not become that.
    CommandSpec {
        key: TEMP_TYPE,
        cmd: "for z in /sys/class/thermal/thermal_zone*; do n=$(cat \"$z/type\" 2>/dev/null) && t=$(cat \"$z/temp\" 2>/dev/null) && case \"$n\" in *[![:space:]]*) case \"$t\" in *[![:space:]]*) printf '%s\\n' \"$n\";; esac;; esac; done; for d in /sys/class/hwmon/hwmon*; do n=$(cat \"$d/name\" 2>/dev/null) && t=$(cat \"$d/temp1_input\" 2>/dev/null) && case \"$n\" in *[![:space:]]*) case \"$t\" in *[![:space:]]*) printf '%s\\n' \"$n\";; esac;; esac; done",
    },
    CommandSpec {
        key: TEMP_VAL,
        cmd: "for z in /sys/class/thermal/thermal_zone*; do n=$(cat \"$z/type\" 2>/dev/null) && t=$(cat \"$z/temp\" 2>/dev/null) && case \"$n\" in *[![:space:]]*) case \"$t\" in *[![:space:]]*) printf '%s\\n' \"$t\";; esac;; esac; done; for d in /sys/class/hwmon/hwmon*; do n=$(cat \"$d/name\" 2>/dev/null) && t=$(cat \"$d/temp1_input\" 2>/dev/null) && case \"$n\" in *[![:space:]]*) case \"$t\" in *[![:space:]]*) printf '%s\\n' \"$t\";; esac;; esac; done",
    },
    // `/etc/hostname` first: in a container it can be the machine's own name
    // where the kernel's is the container's. OpenWrt, Gentoo's OpenRC and
    // Termux have no such file, so then the kernel's (`uname -n`, in BusyBox
    // too — unlike `hostname`, which OpenWrt leaves out). `grep` rather than
    // `cat`: it fails on a blank file as well as a missing one, and ends its
    // output with a newline the file may lack (see `script::split_marker`).
    CommandSpec { key: HOST, cmd: "grep '[^[:space:]]' /etc/hostname 2>/dev/null || uname -n" },
    CommandSpec { key: DISKIO, cmd: "cat /proc/diskstats" },
    CommandSpec {
        key: CPU_BRAND,
        // `CPU implementer` and `CPU part` name an ARM core where `model name`
        // is absent (arm64) or the same for every kind (`ARMv8 Processor`);
        // `processor` tells one core's lines from the next. `cpu MHz` and
        // `scaling_cur_freq` expose live frequency with zero extra forks.
        cmd: r#"grep -E '^(processor|model name|cpu MHz|CPU implementer|CPU part)' /proc/cpuinfo; echo __SBM_FREQ__; cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>/dev/null || true"#,
    },
    CommandSpec {
        key: IP,
        // Three commands because the first is not everywhere: `ip` is iproute2
        // and Linux-only, `ifconfig` is missing from minimal containers, and
        // `hostname -I` is a last resort that prints addresses and nothing
        // else. `||` rather than `;` so a box with all three runs one.
        //
        // `scope global` drops loopback and link-local at the source. The
        // parser does not rely on it — it discards anything not public — but
        // asking for less output is free.
        cmd: "ip -o addr show scope global 2>/dev/null || ifconfig 2>/dev/null || hostname -I 2>/dev/null",
    },
];

/// BSD/macOS(App `BSDStatusCmdType`)
pub const BSD: &[CommandSpec] = &[
    CommandSpec { key: ECHO, cmd: "echo __bsd" },
    CommandSpec { key: TIME, cmd: "date +%s" },
    CommandSpec { key: NET, cmd: "netstat -ibn" },
    CommandSpec { key: SYS, cmd: "uname -or; echo __SBM_UNAME__; uname -rm 2>/dev/null || true" },
    // `-l` (single-shot sample count) is macOS-only; FreeBSD's top has no
    // such flag and instead needs `-b -d 1 -P` for a one-shot per-core batch
    // read. One SystemType::Bsd manifest entry must work on either real OS,
    // so branch at runtime on `uname`. macOS still gets only an aggregate
    // reading (no per-core breakdown without extra tooling), with the real
    // logical core count appended via `sysctl -n hw.ncpu` so the aggregate is
    // replicated across that many pseudo-cores (see bsd::parse_cpu); FreeBSD
    // gets genuine per-core lines from `top -P`.
    CommandSpec {
        key: CPU,
        cmd: r#"if [ "$(uname)" = "Darwin" ]; then top -l 1 | grep "CPU usage"; sysctl -n hw.ncpu; else top -b -d 1 -P | grep "^CPU"; fi; echo __SBM_PROCS__; ps -Arco pid=,pcpu=,pmem=,comm= 2>/dev/null | head -n 6 || true"#,
    },
    CommandSpec { key: UPTIME, cmd: "uptime" },
    // `mount` after a marker, for the filesystem type `df` does not print: it
    // is what tells the volumes of one APFS container, which all report the
    // container's numbers, from partitions that merely match (see
    // `bsd::parse_disk`). Same `(type, ...)` shape on macOS and FreeBSD.
    CommandSpec {
        key: DISK,
        cmd: r#"df -k; echo __SBM_MOUNTS__; mount 2>/dev/null"#,
    },
    // Darwin: vm_stat supplies page-level data so "used" can exclude
    // cache/inactive (top's PhysMem "used" counts cached files); parser
    // tolerates its absence. FreeBSD has neither `top -l` nor vm_stat, so
    // without the branch its memory section came back empty.
    CommandSpec {
        key: MEM,
        cmd: r#"if [ "$(uname)" = "Darwin" ]; then top -l 1 | grep PhysMem; vm_stat; else top -b -d 1 | grep "^Mem:"; fi"#,
    },
    CommandSpec { key: HOST, cmd: "hostname" },
    // Real logical core count appended (see the CPU command's comment) so
    // parse_cpu_brand can report it alongside the single global brand string
    // sysctl returns (BSD has no per-model breakdown the way Linux's
    // per-logical-CPU /proc/cpuinfo does)
    CommandSpec {
        key: CPU_BRAND,
        cmd: "sysctl -n machdep.cpu.brand_string; sysctl -n hw.ncpu; echo __SBM_FREQ__; sysctl -n hw.cpufrequency 2>/dev/null || true",
    },
    // No `ip` here: iproute2 is Linux-only, and `ifconfig` is the one command
    // both Darwin and FreeBSD have. Its output carries netmasks and MAC
    // addresses too, which the parser is written to discard.
    CommandSpec { key: IP, cmd: "ifconfig 2>/dev/null" },
];

/// Windows PowerShell(App `WindowsStatusCmdType`)
pub const WINDOWS: &[CommandSpec] = &[
    CommandSpec { key: ECHO, cmd: "echo __windows" },
    CommandSpec { key: TIME, cmd: "[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()" },
    CommandSpec {
        key: NET,
        cmd: r#"$s1 = @(Get-WmiObject Win32_PerfRawData_Tcpip_NetworkInterface | Select-Object Name, BytesReceivedPersec, BytesSentPersec, Timestamp_Sys100NS); Start-Sleep -Seconds 1; $s2 = @(Get-WmiObject Win32_PerfRawData_Tcpip_NetworkInterface | Select-Object Name, BytesReceivedPersec, BytesSentPersec, Timestamp_Sys100NS); @($s1, $s2) | ConvertTo-Json -Depth 5"#,
    },
    // `Get-ComputerInfo` emits progress records while it assembles the full
    // object. Through Windows OpenSSH those records can arrive as CLIXML on
    // stdout, so the status page displayed `<Objs Version="1.1.0.1" ...>` as
    // the operating system. The CIM property is the same value without the
    // progress stream.
    CommandSpec {
        key: SYS,
        cmd: "(Get-CimInstance Win32_OperatingSystem).Caption",
    },
    CommandSpec {
        key: CPU,
        cmd: "Get-WmiObject -Class Win32_Processor | Select-Object Name, LoadPercentage, NumberOfCores, NumberOfLogicalProcessors | ConvertTo-Json",
    },
    CommandSpec {
        key: UPTIME,
        cmd: r#"$up = (Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime; if ($up.Days -gt 0) { "$($up.Days) days, $($up.Hours):$($up.Minutes.ToString('00'))" } else { "$($up.Hours):$($up.Minutes.ToString('00'))" }"#,
    },
    CommandSpec { key: CONN, cmd: "(netstat -an | findstr ESTABLISHED | Measure-Object -Line).Count" },
    CommandSpec {
        key: DISK,
        cmd: "Get-WmiObject -Class Win32_LogicalDisk | Select-Object DeviceID, Size, FreeSpace, FileSystem | ConvertTo-Json",
    },
    CommandSpec {
        key: MEM,
        cmd: "Get-WmiObject -Class Win32_OperatingSystem | Select-Object TotalVisibleMemorySize, FreePhysicalMemory | ConvertTo-Json",
    },
    CommandSpec {
        key: TEMP,
        cmd: r#"Get-CimInstance -ClassName MSAcpi_ThermalZoneTemperature -Namespace root/wmi -ErrorAction SilentlyContinue | Select-Object InstanceName, @{Name='Temperature';Expression={[math]::Round(($_.CurrentTemperature - 2732) / 10, 1)}} | ConvertTo-Json"#,
    },
    CommandSpec { key: HOST, cmd: r#"Write-Output $env:COMPUTERNAME"# },
    CommandSpec {
        key: DISKIO,
        // PerfRawData fields are cumulative despite their `Persec` names. A
        // single logical-disk sample therefore has the same semantics as
        // Linux `/proc/diskstats`, and its `C:` keys line up with the disk
        // usage command instead of requiring a physical-to-logical mapping.
        cmd: "Get-WmiObject Win32_PerfRawData_PerfDisk_LogicalDisk | Select-Object Name, DiskReadBytesPersec, DiskWriteBytesPersec | ConvertTo-Json",
    },
    CommandSpec { key: CPU_BRAND, cmd: "(Get-WmiObject -Class Win32_Processor).Name" },
    // `-ExpandProperty`, so what comes back is one address per line rather
    // than a table the parser would have to un-format.
    CommandSpec {
        key: IP,
        cmd: "Get-NetIPAddress | Select-Object -ExpandProperty IPAddress",
    },
];

pub fn commands(system: crate::SystemType) -> &'static [CommandSpec] {
    match system {
        crate::SystemType::Linux => LINUX,
        crate::SystemType::Bsd => BSD,
        crate::SystemType::Windows => WINDOWS,
    }
}
