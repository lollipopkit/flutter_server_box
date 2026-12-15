//! Self-contained Linux storage domain model, parsers, safety checker, and
//! root shell script generator for the standalone `lk.storage` plugin.
//!
//! Zero host crate dependencies and zero `regex` dependency.

use std::collections::{BTreeMap, HashMap, HashSet};

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Single-quotes a POSIX shell argument safely.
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

use shell_quote_unix as q;

// -----------------------------------------------------------------------------
// Probe commands
// -----------------------------------------------------------------------------

pub const LSBLK_COMMAND: &str = "lsblk -J -b -o NAME,PATH,TYPE,SIZE,MODEL,SERIAL,ROTA,TRAN,RM,RO,PARTTYPE,FSTYPE,LABEL,UUID,MOUNTPOINTS,FSSIZE,FSAVAIL,FSUSED";
pub const ZPOOL_LIST_COMMAND: &str = "zpool list -Hp -o name,size,alloc,free,health";
pub const ZPOOL_STATUS_COMMAND: &str = "zpool status -P";
pub const TOOLS_COMMAND: &str = "for t in mdadm zpool smartctl mkfs.ext4 mkfs.xfs mkfs.btrfs sfdisk wipefs cryptsetup; do command -v $t >/dev/null 2>&1 && echo $t; done; true";

/// Non-root SMART probe across all non-zram physical disks. Emits
/// `{"sbm_locked":true}` for disks that require root privileges without
/// invoking `sudo -n` (preventing `mail_badpass` spam on Debian/OMV hosts),
/// so the UI can offer an explicit root unlock button.
pub const HEALTH_COMMAND: &str = r####"SMARTCTL=$(PATH="$PATH:/usr/sbin:/sbin" command -v smartctl 2>/dev/null); [ -n "$SMARTCTL" ] || exit 0; for d in $(lsblk -dn -o PATH,TYPE 2>/dev/null | awk '$2 == "disk" && $1 !~ /zram/ { print $1 }'); do echo "### $d"; if [ "$(id -u)" = 0 ] || [ -r "$d" ]; then out=$("$SMARTCTL" -n standby -a -j "$d" 2>&1); if printf '%s' "$out" | grep -qiE 'Permission denied|Operation not permitted'; then echo '{"sbm_locked":true}'; else printf '%s\n' "$out"; fi; else echo '{"sbm_locked":true}'; fi; done; true"####;

/// Root SMART probe (run via `exec_root` after explicit user confirmation).
pub const HEALTH_ROOT_COMMAND: &str = r####"PATH="$PATH:/usr/sbin:/sbin"; command -v smartctl >/dev/null || exit 0; for d in $(lsblk -dn -o PATH,TYPE 2>/dev/null | awk '$2 == "disk" && $1 !~ /zram/ { print $1 }'); do echo "### $d"; smartctl -n standby -a -j "$d"; done; true"####;

/// Background slow SMART probe for Linux (never invokes `sudo -n` to avoid
/// auth failure emails on Debian/OMV hosts, and uses `-n standby` so spun-down
/// drives stay asleep).
pub const SMART_PROBE_LINUX_COMMAND: &str = r####"SMARTCTL=$(PATH="$PATH:/usr/sbin:/sbin" command -v smartctl 2>/dev/null); [ -n "$SMARTCTL" ] || exit 0; for d in $(lsblk -dn -o PATH,TYPE 2>/dev/null | awk '$2 == "disk" && $1 !~ /zram/ { print $1 }'); do echo "### $d"; if [ "$(id -u)" = 0 ] || [ -r "$d" ]; then out=$("$SMARTCTL" -n standby -a -j "$d" 2>&1); if printf '%s' "$out" | grep -qiE 'Permission denied|Operation not permitted'; then echo '{"sbm_locked":true}'; else printf '%s\n' "$out"; fi; else echo '{"sbm_locked":true}'; fi; done; true"####;

/// Background slow SMART probe for macOS (`diskutil list` physical disks;
/// `smartctl -n standby -a -j` requires no root on macOS).
pub const SMART_PROBE_DARWIN_COMMAND: &str = r####"SMARTCTL=$(PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/sbin:/sbin" command -v smartctl 2>/dev/null); [ -n "$SMARTCTL" ] || exit 0; for d in $(diskutil list 2>/dev/null | awk '/\(internal, physical\)|\(external, physical\)/{print $1}'); do echo "### $d"; "$SMARTCTL" -n standby -a -j "$d" 2>/dev/null; done; true"####;

/// Full non-root storage probe script (`os`, `lsblk`, `mdstat`, `zpool`, `zstatus`, `tools`, `user`).
pub fn probe_script() -> String {
    format!(
        "echo '### os'; uname -s 2>/dev/null\n\
         echo '### user'; id -un 2>/dev/null\n\
         echo '### lsblk'; {LSBLK_COMMAND} 2>/dev/null\n\
         echo '### mdstat'; cat /proc/mdstat 2>/dev/null\n\
         echo '### zpool'; {ZPOOL_LIST_COMMAND} 2>/dev/null\n\
         echo '### zstatus'; {ZPOOL_STATUS_COMMAND} 2>/dev/null\n\
         echo '### tools'; {TOOLS_COMMAND}\n\
         true"
    )
}

// -----------------------------------------------------------------------------
// Block devices
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BlockDevice {
    pub name: String,
    pub path: String,
    /// `disk`, `part`, `raid1`…, `lvm`, `crypt`, `loop`, `rom`.
    pub kind: String,
    pub size: u64,
    pub model: Option<String>,
    pub serial: Option<String>,
    pub rotational: bool,
    /// `sata`, `nvme`, `usb`…
    pub transport: Option<String>,
    pub removable: bool,
    pub read_only: bool,
    /// Partition table type: GPT GUID or MBR `0x..` id (lowercased).
    #[serde(default)]
    pub part_type: Option<String>,
    pub fstype: Option<String>,
    pub label: Option<String>,
    pub uuid: Option<String>,
    /// `[SWAP]` for swap, `/...` for mounted filesystems.
    pub mountpoints: Vec<String>,
    #[serde(default)]
    pub mounted: bool,
    #[serde(default)]
    pub mountable: bool,
    #[serde(default)]
    pub expandable: bool,
    #[serde(default)]
    pub fs_size: Option<u64>,
    pub available: Option<u64>,
    pub used: Option<u64>,
    pub children: Vec<BlockDevice>,
}

fn text(v: &Value) -> Option<String> {
    match v {
        Value::String(s) if !s.trim().is_empty() => Some(s.trim().to_string()),
        _ => None,
    }
}

fn number(v: &Value) -> Option<u64> {
    match v {
        Value::Number(n) => n.as_u64(),
        Value::String(s) => s.trim().parse().ok(),
        _ => None,
    }
}

fn flag(v: &Value) -> bool {
    match v {
        Value::Bool(b) => *b,
        Value::String(s) => s.trim() == "1",
        Value::Number(n) => n.as_u64() == Some(1),
        _ => false,
    }
}

fn device(v: &Value) -> Option<BlockDevice> {
    let name = text(&v["name"])?;
    let mountpoints: Vec<String> = match &v["mountpoints"] {
        Value::Array(items) => items.iter().filter_map(text).collect(),
        _ => text(&v["mountpoint"]).into_iter().collect(),
    };
    let fstype = text(&v["fstype"]);
    let mounted = mountpoints.iter().any(|m| m.starts_with('/'));
    let mountable =
        !mounted && fstype.as_deref().is_some_and(|f| f != "swap" && !is_member_fs(f));
    let mut dev = BlockDevice {
        path: text(&v["path"]).unwrap_or_else(|| format!("/dev/{name}")),
        name,
        kind: text(&v["type"]).unwrap_or_default(),
        size: number(&v["size"]).unwrap_or(0),
        model: text(&v["model"]),
        serial: text(&v["serial"]),
        rotational: flag(&v["rota"]),
        transport: text(&v["tran"]),
        removable: flag(&v["rm"]),
        read_only: flag(&v["ro"]),
        part_type: text(&v["parttype"]).map(|t| t.to_ascii_lowercase()),
        fstype,
        label: text(&v["label"]),
        uuid: text(&v["uuid"]),
        mountpoints,
        mounted,
        mountable,
        expandable: false,
        fs_size: number(&v["fssize"]),
        available: number(&v["fsavail"]),
        used: number(&v["fsused"]),
        children: v["children"]
            .as_array()
            .map(|c| c.iter().filter_map(device).collect())
            .unwrap_or_default(),
    };
    dev.expandable = growable(&dev)
        && dev
            .fs_size
            .is_some_and(|fs| dev.size.saturating_sub(fs) > (dev.size / 10).max(256 << 20));
    Some(dev)
}

pub fn parse_lsblk(stdout: &str) -> Vec<BlockDevice> {
    serde_json::from_str::<Value>(stdout).map_or_else(|_| Vec::new(), |v| block_devices(&v))
}

pub fn block_devices(lsblk: &Value) -> Vec<BlockDevice> {
    lsblk["blockdevices"]
        .as_array()
        .map(|d| d.iter().filter_map(device).collect())
        .unwrap_or_default()
}

pub fn is_member_fs(fs_type: &str) -> bool {
    matches!(
        fs_type,
        "LVM2_member"
            | "linux_raid_member"
            | "crypto_LUKS"
            | "zfs_member"
            | "ceph_bluestore"
            | "bcache"
            | "drbd"
    )
}

impl BlockDevice {
    pub fn walk(&self) -> Vec<&BlockDevice> {
        let mut out = vec![self];
        for c in &self.children {
            out.extend(c.walk());
        }
        out
    }

    pub fn is_luks(&self) -> bool {
        self.fstype.as_deref() == Some("crypto_LUKS")
    }

    pub fn is_luks_open(&self) -> bool {
        self.is_luks() && self.children.iter().any(|c| c.kind == "crypt")
    }

    pub fn primary_mountpoint(&self) -> Option<&str> {
        self.mountpoints
            .iter()
            .find(|m| m.starts_with('/'))
            .map(String::as_str)
    }
}

pub fn find<'a>(devices: &'a [BlockDevice], path: &str) -> Option<&'a BlockDevice> {
    devices
        .iter()
        .flat_map(BlockDevice::walk)
        .find(|d| d.path == path)
}

#[derive(Debug, Clone, Default)]
pub struct Held {
    pub md_members: Vec<String>,
    pub pool_devices: Vec<String>,
}

impl Held {
    pub fn of(arrays: &[MdArray], pools: &[Pool]) -> Self {
        Self {
            md_members: arrays
                .iter()
                .flat_map(|a| a.members.iter().map(|m| m.name.clone()))
                .collect(),
            pool_devices: pools
                .iter()
                .flat_map(|p| p.vdevs.iter().map(|v| v.name.clone()))
                .filter(|n| n.starts_with('/'))
                .collect(),
        }
    }
}

pub fn overlapping(devices: &[BlockDevice], paths: &[&str]) -> bool {
    paths.iter().any(|p| {
        find(devices, p).is_some_and(|d| {
            d.walk()
                .iter()
                .skip(1)
                .any(|c| paths.contains(&c.path.as_str()))
        })
    })
}

const SYSTEM_PART_TYPES: &[&str] = &[
    "c12a7328-f81f-11d2-ba4b-00a0c93ec93b",
    "21686148-6449-6e6f-744e-656564454649",
    "e3c9e316-0b5c-4db8-817d-f92df00215ae",
    "de94bba4-06d1-4d40-a16a-bfd50179d6ac",
    "0xef",
    "0xee",
];

pub fn growable(dev: &BlockDevice) -> bool {
    dev.mountpoints.iter().any(|m| m.starts_with('/'))
        && matches!(
            dev.fstype.as_deref(),
            Some("ext2" | "ext3" | "ext4" | "xfs" | "btrfs")
        )
}

pub fn system_mounted(dev: &BlockDevice) -> bool {
    dev.mountpoints
        .iter()
        .any(|m| m != "[SWAP]" && mountpoint_ok(m).is_err())
}

pub fn unmount_refusal(devices: &[BlockDevice], mountpoint: &str) -> Option<RefusalCode> {
    let mountpoint = match mountpoint.trim_end_matches('/') {
        "" => "/",
        m => m,
    };
    let Some(dev) = devices
        .iter()
        .flat_map(BlockDevice::walk)
        .find(|d| d.mountpoints.iter().any(|m| m == mountpoint))
    else {
        return Some(RefusalCode::NotMounted);
    };
    system_mounted(dev).then_some(RefusalCode::SystemMount)
}

pub fn in_use(devices: &[BlockDevice], path: &str, held: &Held) -> Option<&'static str> {
    let Some(dev) = find(devices, path) else {
        return Some("notFound");
    };
    if dev.read_only {
        return Some("readOnly");
    }
    for d in dev.walk() {
        if d.mountpoints.iter().any(|m| m == "[SWAP]") {
            return Some("swap");
        }
        if !d.mountpoints.is_empty() {
            return Some("mounted");
        }
        if held.md_members.contains(&d.name) {
            return Some("raidMember");
        }
        if held.pool_devices.contains(&d.path) {
            return Some("poolMember");
        }
        if d.part_type
            .as_deref()
            .is_some_and(|t| SYSTEM_PART_TYPES.contains(&t))
        {
            return Some("systemPartition");
        }
        if d.fstype.as_deref() == Some("LVM2_member") {
            return Some("lvmMember");
        }
        if d.path != dev.path && d.kind != "part" {
            return Some("holdsVolume");
        }
    }
    None
}

// -----------------------------------------------------------------------------
// Software RAID (mdadm)
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MdArray {
    pub name: String,
    pub state: String,
    pub level: Option<String>,
    pub members: Vec<MdMember>,
    pub raid_disks: Option<u32>,
    pub working_disks: Option<u32>,
    pub sync: Option<MdSync>,
    #[serde(default)]
    pub growable: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MdMember {
    pub name: String,
    pub faulty: bool,
    pub spare: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MdSync {
    pub action: String,
    pub permille: u32,
    pub finish: Option<String>,
}

pub fn raid_growable(level: Option<&str>) -> bool {
    matches!(level, Some("raid1" | "raid5" | "raid6"))
}

impl MdArray {
    pub fn degraded(&self) -> bool {
        matches!((self.raid_disks, self.working_disks), (Some(n), Some(w)) if w < n)
    }
}

pub fn parse_mdstat(text: &str) -> Vec<MdArray> {
    let mut out: Vec<MdArray> = Vec::new();
    for line in text.lines() {
        let trimmed = line.trim();
        if let Some((name, rest)) = line.split_once(" : ")
            && name.starts_with("md")
            && !name.contains(' ')
        {
            let mut words = rest.split_whitespace().peekable();
            let mut state = words.next().unwrap_or_default().to_string();
            if words.peek().is_some_and(|w| w.starts_with('(')) {
                state = format!("{state} {}", words.next().unwrap_or_default());
            }
            let level = words
                .peek()
                .filter(|w| w.starts_with("raid") || **w == "linear")
                .map(|w| w.to_string());
            if level.is_some() {
                words.next();
            }
            let members = words
                .filter_map(|w| {
                    let (name, _) = w.split_once('[')?;
                    Some(MdMember {
                        name: name.to_string(),
                        faulty: w.ends_with("(F)"),
                        spare: w.ends_with("(S)"),
                    })
                })
                .collect();
            let growable = raid_growable(level.as_deref());
            out.push(MdArray {
                name: name.to_string(),
                state,
                level,
                members,
                raid_disks: None,
                working_disks: None,
                sync: None,
                growable,
            });
            continue;
        }
        let Some(array) = out.last_mut() else {
            continue;
        };
        if let Some(counts) = trimmed
            .split_whitespace()
            .find(|w| w.starts_with('[') && w.contains('/') && w.ends_with(']'))
        {
            let inner = &counts[1..counts.len() - 1];
            if let Some((n, w)) = inner.split_once('/') {
                array.raid_disks = n.parse().ok();
                array.working_disks = w.parse().ok();
            }
        }
        for action in ["resync", "recovery", "check", "reshape", "repair"] {
            let marker = format!("{action} =");
            if let Some(at) = trimmed.find(&marker) {
                let after = trimmed[at + marker.len()..].trim_start();
                let percent: f64 = after
                    .split('%')
                    .next()
                    .and_then(|p| p.trim().parse().ok())
                    .unwrap_or(0.0);
                let finish = after
                    .split_whitespace()
                    .find_map(|w| w.strip_prefix("finish="))
                    .map(String::from);
                array.sync = Some(MdSync {
                    action: action.into(),
                    permille: (percent * 10.0).round() as u32,
                    finish,
                });
            }
        }
    }
    out
}

// -----------------------------------------------------------------------------
// ZFS pools
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Pool {
    pub name: String,
    pub size: u64,
    pub allocated: u64,
    pub free: u64,
    pub health: String,
    pub scan: Option<String>,
    #[serde(default)]
    pub scanning: bool,
    pub vdevs: Vec<Vdev>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Vdev {
    pub name: String,
    pub state: String,
    pub depth: u32,
    pub errors: u64,
    #[serde(default)]
    pub section: Option<String>,
    #[serde(default)]
    pub actions: VdevActions,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct VdevActions {
    pub replace: bool,
    pub attach: bool,
    pub remove: bool,
    pub online: bool,
}

pub fn vdev_actions(vdevs: &[Vdev], index: usize) -> VdevActions {
    let Some(v) = vdevs.get(index).filter(|v| v.name.starts_with('/')) else {
        return VdevActions::default();
    };
    let online = v.state == "OFFLINE";
    if let Some(section) = &v.section {
        return VdevActions {
            remove: section == "spares" || section == "cache",
            online,
            ..VdevActions::default()
        };
    }
    let parent = (v.depth > 0)
        .then(|| {
            vdevs[..index]
                .iter()
                .rev()
                .find(|p| p.depth < v.depth && p.section.is_none())
        })
        .flatten();
    VdevActions {
        replace: true,
        attach: v.depth == 0 || parent.is_some_and(|p| p.name.starts_with("mirror")),
        remove: false,
        online,
    }
}

pub fn parse_zpool_list(stdout: &str) -> Vec<Pool> {
    stdout
        .lines()
        .filter_map(|l| {
            let f: Vec<&str> = l.split('\t').collect();
            (f.len() >= 5).then(|| Pool {
                name: f[0].to_string(),
                size: f[1].parse().unwrap_or(0),
                allocated: f[2].parse().unwrap_or(0),
                free: f[3].parse().unwrap_or(0),
                health: f[4].to_string(),
                scan: None,
                scanning: false,
                vdevs: Vec::new(),
            })
        })
        .collect()
}

const SECTIONS: &[&str] = &["spares", "logs", "cache", "special", "dedup"];

pub fn merge_zpool_status(pools: &mut [Pool], stdout: &str) {
    let mut current: Option<usize> = None;
    let mut in_config = false;
    let mut base_indent = 0;
    let mut section: Option<String> = None;
    for line in stdout.lines() {
        let trimmed = line.trim();
        if let Some(name) = trimmed.strip_prefix("pool: ") {
            current = pools.iter().position(|p| p.name == name);
            in_config = false;
            section = None;
            continue;
        }
        let Some(i) = current else { continue };
        if let Some(scan) = trimmed.strip_prefix("scan: ") {
            pools[i].scanning = scan.contains(" in progress");
            pools[i].scan = Some(scan.to_string());
        } else if trimmed.starts_with("NAME") && trimmed.contains("STATE") {
            in_config = true;
            base_indent = line.len() - line.trim_start().len();
        } else if trimmed.starts_with("errors:")
            || trimmed.is_empty() && in_config && !pools[i].vdevs.is_empty()
        {
            in_config = false;
        } else if in_config && !trimmed.is_empty() {
            let indent = line.len() - line.trim_start().len();
            let f: Vec<&str> = trimmed.split_whitespace().collect();
            if f.len() == 1 && indent == base_indent && SECTIONS.contains(&f[0]) {
                section = Some(f[0].to_string());
                continue;
            }
            if f.len() < 2 || f[0] == pools[i].name {
                continue;
            }
            let depth = (indent.saturating_sub(base_indent + 2) / 2) as u32;
            let errors = f
                .iter()
                .skip(2)
                .take(3)
                .filter_map(|e| e.parse::<u64>().ok())
                .sum();
            pools[i].vdevs.push(Vdev {
                name: f[0].to_string(),
                state: f[1].to_string(),
                depth,
                errors,
                section: section.clone(),
                actions: VdevActions::default(),
            });
        }
    }
    for pool in pools {
        for i in 0..pool.vdevs.len() {
            pool.vdevs[i].actions = vdev_actions(&pool.vdevs, i);
        }
    }
}

// -----------------------------------------------------------------------------
// Disk health (SMART)
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DiskHealth {
    pub device: String,
    pub supported: bool,
    pub asleep: bool,
    pub passed: Option<bool>,
    pub temperature: Option<f64>,
    pub power_on_hours: Option<i64>,
    pub bad_sectors: Option<i64>,
    pub testing: Option<u8>,
    pub last_test: Option<SelfTest>,
    #[serde(default)]
    pub attributes: Vec<SmartAttribute>,
    #[serde(default)]
    pub tests: Vec<SelfTest>,
    pub verdict: HealthVerdict,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum HealthVerdict {
    Healthy,
    Wearing,
    Failing,
    Unsupported,
    Asleep,
}

impl HealthVerdict {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Healthy => "healthy",
            Self::Wearing => "wearing",
            Self::Failing => "failing",
            Self::Unsupported => "unsupported",
            Self::Asleep => "asleep",
        }
    }
}

impl DiskHealth {
    pub fn failing(&self) -> bool {
        self.passed == Some(false)
            || self
                .last_test
                .as_ref()
                .is_some_and(|t| t.outcome == "failed")
    }

    pub fn compute_verdict(&self) -> HealthVerdict {
        if self.asleep {
            HealthVerdict::Asleep
        } else if !self.supported {
            HealthVerdict::Unsupported
        } else if self.failing() {
            HealthVerdict::Failing
        } else if self.bad_sectors.unwrap_or(0) > 0 {
            HealthVerdict::Wearing
        } else {
            HealthVerdict::Healthy
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SmartAttribute {
    pub id: Option<i64>,
    pub name: String,
    pub value: Option<i64>,
    pub worst: Option<i64>,
    pub thresh: Option<i64>,
    pub raw: String,
    pub failing: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SelfTest {
    pub long: bool,
    pub outcome: String,
    pub hours: Option<i64>,
}

/// Outcome of probing SMART health across physical disks.
#[derive(Debug, Clone, PartialEq)]
pub struct HealthProbe {
    pub disks: Vec<DiskHealth>,
    /// True if at least one disk could not be read without root/sudo privileges.
    pub locked: bool,
}

pub fn parse_health_probe(stdout: &str) -> HealthProbe {
    let mut disks = Vec::new();
    let mut locked = false;
    let mut device: Option<&str> = None;
    let mut json = String::new();
    let mut flush = |device: Option<&str>, json: &mut String| {
        if let Some(device) = device {
            let trimmed = json.trim();
            let slice = trimmed
                .find('{')
                .map(|idx| &trimmed[idx..])
                .unwrap_or(trimmed);
            let parsed = serde_json::from_str::<Value>(slice).unwrap_or(Value::Null);
            if parsed["sbm_locked"].as_bool() == Some(true) {
                locked = true;
            } else {
                disks.push(health_of(device, parsed));
            }
        }
        json.clear();
    };
    for line in stdout.lines() {
        if let Some(next) = line.strip_prefix("### ") {
            flush(device, &mut json);
            device = Some(next.trim());
        } else {
            json.push_str(line);
            json.push('\n');
        }
    }
    flush(device, &mut json);
    HealthProbe { disks, locked }
}

pub fn parse_health(stdout: &str) -> Vec<DiskHealth> {
    parse_health_probe(stdout).disks
}

fn health_of(device: &str, d: Value) -> DiskHealth {
    let exit = d["smartctl"]["exit_status"].as_i64().unwrap_or(0);
    let said = |needle: &str| {
        d["smartctl"]["messages"].as_array().is_some_and(|m| {
            m.iter().any(|m| {
                m["string"]
                    .as_str()
                    .is_some_and(|s| s.to_ascii_uppercase().contains(needle))
            })
        })
    };
    let asleep = exit & 2 != 0 && said("STANDBY");
    let nvme = &d["nvme_smart_health_information_log"];
    let supported = exit & 2 == 0
        && (d["smart_support"]["available"].as_bool().unwrap_or(false) || nvme.is_object());
    if !supported {
        return DiskHealth {
            device: device.into(),
            supported: false,
            asleep,
            passed: None,
            temperature: None,
            power_on_hours: None,
            bad_sectors: None,
            testing: None,
            last_test: None,
            attributes: Vec::new(),
            tests: Vec::new(),
            verdict: if asleep {
                HealthVerdict::Asleep
            } else {
                HealthVerdict::Unsupported
            },
        };
    }
    let attrs = d["ata_smart_attributes"]["table"].as_array();
    let raw = |id: i64| {
        attrs
            .and_then(|t| t.iter().find(|a| a["id"].as_i64() == Some(id)))
            .and_then(|a| a["raw"]["value"].as_i64())
    };
    let bad_sectors = if attrs.is_some() {
        let ids = [5, 197, 198].map(raw);
        ids.iter().any(Option::is_some).then(|| ids.iter().flatten().sum())
    } else {
        nvme["media_errors"]
            .as_i64()
            .or_else(|| d["scsi_grown_defect_list"].as_i64())
    };
    let tests = self_tests(&d);
    let mut health = DiskHealth {
        device: device.into(),
        supported: true,
        asleep: false,
        passed: d["smart_status"]["passed"].as_bool(),
        temperature: d["temperature"]["current"]
            .as_f64()
            .or_else(|| raw(194).map(|t| (t & 0xff) as f64)),
        power_on_hours: d["power_on_time"]["hours"]
            .as_i64()
            .or_else(|| nvme["power_on_hours"].as_i64()),
        bad_sectors,
        testing: testing(&d),
        last_test: tests.first().cloned(),
        attributes: attributes(&d),
        tests,
        verdict: HealthVerdict::Healthy,
    };
    health.verdict = health.compute_verdict();
    health
}

fn attributes(d: &Value) -> Vec<SmartAttribute> {
    if let Some(table) = d["ata_smart_attributes"]["table"].as_array() {
        return table
            .iter()
            .filter_map(|a| {
                let (value, thresh) = (a["value"].as_i64(), a["thresh"].as_i64());
                let failed_before = a["when_failed"]
                    .as_str()
                    .is_some_and(|w| !w.is_empty() && w != "never");
                Some(SmartAttribute {
                    id: a["id"].as_i64(),
                    name: a["name"].as_str()?.to_string(),
                    value,
                    worst: a["worst"].as_i64(),
                    thresh,
                    raw: a["raw"]["string"]
                        .as_str()
                        .map(str::to_string)
                        .unwrap_or_else(|| a["raw"]["value"].to_string()),
                    failing: failed_before
                        || matches!((value, thresh), (Some(v), Some(t)) if t > 0 && v <= t),
                })
            })
            .collect();
    }
    let Some(log) = d["nvme_smart_health_information_log"].as_object() else {
        return Vec::new();
    };
    log.iter()
        .filter(|(k, v)| *k != "nsid" && (v.is_number() || v.is_array()))
        .map(|(k, v)| SmartAttribute {
            id: None,
            name: k.clone(),
            value: None,
            worst: None,
            thresh: None,
            raw: v.to_string(),
            failing: (k == "critical_warning" || k == "media_errors")
                && v.as_i64().is_some_and(|n| n > 0),
        })
        .collect()
}

fn testing(d: &Value) -> Option<u8> {
    let ata = &d["ata_smart_data"]["self_test"]["status"];
    if let Some(left) = ata["remaining_percent"].as_u64() {
        return Some(left.min(100) as u8);
    }
    let nvme = &d["nvme_self_test_log"];
    if nvme["current_self_test_operation"]["value"]
        .as_u64()
        .is_some_and(|v| v != 0)
    {
        let done = nvme["current_self_test_completion_percent"]
            .as_u64()
            .unwrap_or(0)
            .min(100);
        return Some((100 - done) as u8);
    }
    let scsi = &d["scsi_self_test_0"];
    (scsi["result"]["value"].as_u64() == Some(15))
        .then(|| scsi["remaining_percent"].as_u64().unwrap_or(100).min(100) as u8)
}

fn self_tests(d: &Value) -> Vec<SelfTest> {
    if let Some(table) = d["ata_smart_self_test_log"]["standard"]["table"].as_array() {
        return table
            .iter()
            .filter(|t| t["status"]["value"].as_u64() != Some(15))
            .map(|t| {
                let status = t["status"]["value"].as_u64().unwrap_or(0);
                let outcome = match (status, t["status"]["passed"].as_bool()) {
                    (1 | 2, _) => "aborted",
                    (_, Some(true)) | (0, None) => "passed",
                    _ => "failed",
                };
                SelfTest {
                    long: t["type"]["value"]
                        .as_u64()
                        .is_some_and(|v| v & 0x7f == 2),
                    outcome: outcome.into(),
                    hours: t["lifetime_hours"].as_i64(),
                }
            })
            .collect();
    }
    if let Some(table) = d["nvme_self_test_log"]["table"].as_array() {
        return table
            .iter()
            .map(|t| {
                let outcome = match t["self_test_result"]["value"].as_u64().unwrap_or(0) {
                    0 => "passed",
                    5..=7 => "failed",
                    _ => "aborted",
                };
                SelfTest {
                    long: t["self_test_code"]["value"].as_u64() == Some(2),
                    outcome: outcome.into(),
                    hours: t["power_on_hours"].as_i64(),
                }
            })
            .collect();
    }
    let t = &d["scsi_self_test_0"];
    let Some(result) = t["result"]["value"].as_u64() else {
        return Vec::new();
    };
    let outcome = match result {
        15 => return Vec::new(),
        0 => "passed",
        1 | 2 => "aborted",
        _ => "failed",
    };
    vec![SelfTest {
        long: matches!(t["code"]["value"].as_u64(), Some(2 | 6)),
        outcome: outcome.into(),
        hours: t["power_on_time"]["hours"].as_i64(),
    }]
}

// -----------------------------------------------------------------------------
// Actions, validation, safety checks, and root scripts
// -----------------------------------------------------------------------------

pub const FILESYSTEMS: &[&str] = &["ext4", "xfs", "btrfs"];
pub const RAID_LEVELS: &[u8] = &[0, 1, 5, 6, 10];
pub const POOL_LAYOUTS: &[&str] = &["stripe", "mirror", "raidz1", "raidz2", "raidz3"];

pub fn raid_minimum(level: u8) -> usize {
    match level {
        5 => 3,
        6 | 10 => 4,
        _ => 2,
    }
}

pub fn pool_minimum(layout: &str) -> usize {
    match layout {
        "stripe" => 1,
        "mirror" => 2,
        "raidz1" => 3,
        "raidz2" => 4,
        _ => 5,
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RaidLevelChoice {
    pub value: u8,
    pub minimum: u32,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PoolLayoutChoice {
    pub value: String,
    pub minimum: u32,
}

const SYSTEM_DIRS: &[&str] = &[
    "/", "/bin", "/boot", "/dev", "/etc", "/home", "/lib", "/lib32", "/lib64", "/opt", "/proc",
    "/root", "/run", "/sbin", "/srv", "/sys", "/tmp", "/usr", "/var",
];
const SYSTEM_TREES: &[&str] = &[
    "/bin/", "/boot/", "/dev/", "/etc/", "/lib/", "/lib32/", "/lib64/", "/proc/", "/run/",
    "/sbin/", "/sys/", "/usr/",
];

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "action", rename_all = "camelCase", rename_all_fields = "camelCase")]
pub enum StorageAction {
    Partition {
        device: String,
    },
    Format {
        device: String,
        fstype: String,
        label: Option<String>,
        #[serde(default)]
        encrypt: bool,
    },
    Mount {
        device: String,
        mountpoint: String,
        persist: bool,
        #[serde(default)]
        own: bool,
    },
    Unmount {
        mountpoint: String,
    },
    CreateRaid {
        name: String,
        level: u8,
        devices: Vec<String>,
    },
    AddToRaid {
        array: String,
        device: String,
    },
    RemoveFromRaid {
        array: String,
        device: String,
    },
    DeleteRaid {
        array: String,
    },
    CreatePool {
        name: String,
        layout: String,
        devices: Vec<String>,
    },
    ScrubPool {
        name: String,
    },
    DestroyPool {
        name: String,
    },
    SmartTest {
        device: String,
        long: bool,
    },
    GrowRaid {
        array: String,
        device: String,
    },
    ExpandFilesystem {
        device: String,
    },
    AddToPool {
        name: String,
        layout: String,
        devices: Vec<String>,
    },
    ReplaceInPool {
        name: String,
        old: String,
        new: String,
    },
    AttachToPool {
        name: String,
        existing: String,
        new: String,
    },
    AddSpare {
        name: String,
        devices: Vec<String>,
    },
    RemoveFromPool {
        name: String,
        device: String,
    },
    OnlineInPool {
        name: String,
        device: String,
    },
    GrowPartition {
        device: String,
    },
    Unlock {
        device: String,
    },
    Lock {
        device: String,
    },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StorageError {
    InvalidDevice,
    InvalidMountpoint,
    InvalidLabel,
    InvalidFilesystem,
    InvalidName,
    InvalidLevel,
    TooFewDevices,
    KeyRequired,
    InvalidPassphrase,
}

impl StorageError {
    pub fn message(self) -> &'static str {
        match self {
            Self::InvalidDevice => "Invalid device path (expected /dev/...)",
            Self::InvalidMountpoint => {
                "Invalid mountpoint (must be an absolute non-system path without spaces)"
            }
            Self::InvalidLabel => {
                "Invalid label (1–16 ASCII letters, digits, '_' or '-')"
            }
            Self::InvalidFilesystem => "Unsupported filesystem (choose ext4, xfs, or btrfs)",
            Self::InvalidName => "Invalid array or pool name",
            Self::InvalidLevel => "Unsupported RAID level or ZFS layout",
            Self::TooFewDevices => "Not enough distinct devices selected",
            Self::KeyRequired => "A LUKS passphrase is required",
            Self::InvalidPassphrase => "Passphrase must be 8–512 bytes on a single line",
        }
    }
}

fn device_ok(path: &str) -> Result<(), StorageError> {
    let rest = path
        .strip_prefix("/dev/")
        .ok_or(StorageError::InvalidDevice)?;
    let ok = !rest.is_empty()
        && rest.len() <= 128
        && !rest
            .split('/')
            .any(|p| p.is_empty() || p == "." || p == "..")
        && rest
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"/_.-:".contains(&b));
    if ok {
        Ok(())
    } else {
        Err(StorageError::InvalidDevice)
    }
}

pub fn mountpoint_ok(path: &str) -> Result<(), StorageError> {
    let trimmed = path.trim_end_matches('/');
    let ok = trimmed.starts_with('/')
        && trimmed.len() <= 256
        && !SYSTEM_DIRS.contains(&trimmed)
        && !SYSTEM_TREES.iter().any(|t| trimmed.starts_with(t))
        && !trimmed
            .split('/')
            .skip(1)
            .any(|p| p.is_empty() || p == "." || p == "..")
        && trimmed
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"/_.-@+".contains(&b));
    if ok {
        Ok(())
    } else {
        Err(StorageError::InvalidMountpoint)
    }
}

fn md_ok(name: &str) -> Result<(), StorageError> {
    let ok = name
        .strip_prefix("md")
        .is_some_and(|n| (1..=3).contains(&n.len()) && n.bytes().all(|b| b.is_ascii_digit()));
    if ok {
        Ok(())
    } else {
        Err(StorageError::InvalidName)
    }
}

fn pool_ok(name: &str) -> Result<(), StorageError> {
    let ok = (1..=64).contains(&name.len())
        && name.as_bytes()[0].is_ascii_alphabetic()
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"_-.:".contains(&b))
        && !["mirror", "raidz", "spare", "log", "cache"]
            .iter()
            .any(|r| name.starts_with(r));
    if ok {
        Ok(())
    } else {
        Err(StorageError::InvalidName)
    }
}

const SETTLE: &str =
    "{ partprobe 2>/dev/null; udevadm trigger --action=change --subsystem-match=block; udevadm settle; }";
const MDADM_CONF: &str = "conf=/etc/mdadm/mdadm.conf; [ -d /etc/mdadm ] || conf=/etc/mdadm.conf";

impl StorageAction {
    pub fn consumes(&self) -> Vec<&str> {
        match self {
            Self::Partition { device } | Self::Format { device, .. } => vec![device],
            Self::CreateRaid { devices, .. } | Self::CreatePool { devices, .. } => {
                devices.iter().map(String::as_str).collect()
            }
            Self::AddToRaid { device, .. } | Self::GrowRaid { device, .. } => vec![device],
            Self::AddToPool { devices, .. } | Self::AddSpare { devices, .. } => {
                devices.iter().map(String::as_str).collect()
            }
            Self::ReplaceInPool { new, .. } | Self::AttachToPool { new, .. } => vec![new],
            _ => Vec::new(),
        }
    }

    pub fn validate(&self) -> Result<(), StorageError> {
        match self {
            Self::Partition { device }
            | Self::SmartTest { device, .. }
            | Self::ExpandFilesystem { device }
            | Self::GrowPartition { device }
            | Self::Unlock { device }
            | Self::Lock { device } => device_ok(device),
            Self::ReplaceInPool {
                name,
                old: a,
                new: b,
            }
            | Self::AttachToPool {
                name,
                existing: a,
                new: b,
            } => {
                pool_ok(name)?;
                device_ok(a)?;
                device_ok(b)
            }
            Self::AddSpare { name, devices } => {
                pool_ok(name)?;
                if devices.is_empty() || has_duplicates(devices) {
                    return Err(StorageError::TooFewDevices);
                }
                devices.iter().try_for_each(|d| device_ok(d))
            }
            Self::RemoveFromPool { name, device } | Self::OnlineInPool { name, device } => {
                pool_ok(name)?;
                device_ok(device)
            }
            Self::Format {
                device,
                fstype,
                label,
                ..
            } => {
                device_ok(device)?;
                if !FILESYSTEMS.contains(&fstype.as_str()) {
                    return Err(StorageError::InvalidFilesystem);
                }
                if label.as_ref().is_some_and(|l| {
                    !(1..=16).contains(&l.len())
                        || !l
                            .bytes()
                            .all(|b| b.is_ascii_alphanumeric() || b"_-".contains(&b))
                }) {
                    return Err(StorageError::InvalidLabel);
                }
                Ok(())
            }
            Self::Mount {
                device, mountpoint, ..
            } => {
                device_ok(device)?;
                mountpoint_ok(mountpoint)
            }
            Self::Unmount { mountpoint } => mountpoint_ok(mountpoint),
            Self::CreateRaid {
                name,
                level,
                devices,
            } => {
                md_ok(name)?;
                if !RAID_LEVELS.contains(level) {
                    return Err(StorageError::InvalidLevel);
                }
                devices.iter().try_for_each(|d| device_ok(d))?;
                if devices.len() < raid_minimum(*level) || has_duplicates(devices) {
                    return Err(StorageError::TooFewDevices);
                }
                Ok(())
            }
            Self::AddToRaid { array, device }
            | Self::RemoveFromRaid { array, device }
            | Self::GrowRaid { array, device } => {
                md_ok(array)?;
                device_ok(device)
            }
            Self::DeleteRaid { array } => md_ok(array),
            Self::CreatePool {
                name,
                layout,
                devices,
            }
            | Self::AddToPool {
                name,
                layout,
                devices,
            } => {
                pool_ok(name)?;
                if !POOL_LAYOUTS.contains(&layout.as_str()) {
                    return Err(StorageError::InvalidLevel);
                }
                devices.iter().try_for_each(|d| device_ok(d))?;
                if devices.len() < pool_minimum(layout) || has_duplicates(devices) {
                    return Err(StorageError::TooFewDevices);
                }
                Ok(())
            }
            Self::ScrubPool { name } | Self::DestroyPool { name } => pool_ok(name),
        }
    }

    pub fn script(&self) -> Result<String, StorageError> {
        self.script_keyed(None)
    }

    pub fn needs_key(&self) -> bool {
        matches!(self, Self::Format { encrypt: true, .. } | Self::Unlock { .. })
    }

    /// Generates the script using a private 0600 temporary key file created and
    /// removed by the shell script itself so the passphrase never appears in
    /// command arguments (`ps`) or logs.
    pub fn script_with_passphrase(&self, passphrase: &str) -> Result<String, StorageError> {
        if !passphrase_ok(passphrase) {
            return Err(StorageError::InvalidPassphrase);
        }
        let inner = self.script_keyed(Some("\"$k\"".to_string()))?;
        Ok(format!(
            "umask 077 && k=$(mktemp) && chmod 600 \"$k\" && trap 'rm -f \"$k\"' EXIT INT TERM HUP && printf %s {} > \"$k\" && {{ {inner}; }}",
            q(passphrase)
        ))
    }

    fn script_keyed(&self, key: Option<String>) -> Result<String, StorageError> {
        self.validate()?;
        let key = match (self.needs_key(), key) {
            (true, Some(k)) => k,
            (true, None) => return Err(StorageError::KeyRequired),
            (false, _) => String::new(),
        };
        Ok(match self {
            Self::Partition { device } => {
                format!(
                    "wipefs -a {d} && printf 'label: gpt\\n,,L\\n' | sfdisk --quiet {d} && {SETTLE}",
                    d = q(device)
                )
            }
            Self::Format {
                device,
                fstype,
                label,
                encrypt,
            } => {
                let label = label
                    .as_ref()
                    .map(|l| format!(" -L {}", q(l)))
                    .unwrap_or_default();
                let force = match fstype.as_str() {
                    "ext4" => " -F",
                    _ => " -f",
                };
                if *encrypt {
                    format!(
                        "wipefs -a {d} && cryptsetup luksFormat --batch-mode --type luks2 --key-file {key} {d} \
                         && u=$(cryptsetup luksUUID {d}) && [ -n \"$u\" ] && name=\"luks-$u\" \
                         && cryptsetup open --key-file {key} {d} \"$name\" \
                         && mkfs.{fstype}{force}{label} \"/dev/mapper/$name\" && {SETTLE}",
                        d = q(device)
                    )
                } else {
                    format!(
                        "wipefs -a {d} && mkfs.{fstype}{force}{label} {d} && {SETTLE}",
                        d = q(device)
                    )
                }
            }
            Self::Mount {
                device,
                mountpoint,
                persist,
                own,
            } => {
                let mp = q(mountpoint.trim_end_matches('/'));
                let mut s = format!("mkdir -p {mp} && mount {d} {mp}", d = q(device));
                if *own {
                    s.push_str(&format!(
                        " && chown \"${{SUDO_UID:-0}}:${{SUDO_GID:-0}}\" {mp}"
                    ));
                }
                if *persist {
                    s.push_str(&format!(
                        " && uuid=$(blkid -s UUID -o value {d}) && fst=$(blkid -s TYPE -o value {d}) && [ -n \"$uuid\" ] && [ -n \"$fst\" ] \
                         && cp /etc/fstab /etc/fstab.sbm-bak \
                         && awk -v u=\"UUID=$uuid\" -v m={mp} '$1 != u && $2 != m' /etc/fstab > /etc/fstab.sbm \
                         && printf 'UUID=%s %s %s defaults,nofail 0 2\\n' \"$uuid\" {mp} \"$fst\" >> /etc/fstab.sbm \
                         && mv /etc/fstab.sbm /etc/fstab",
                        d = q(device)
                    ));
                }
                s
            }
            Self::Unmount { mountpoint } => {
                let mp = q(mountpoint.trim_end_matches('/'));
                format!(
                    "umount {mp} && if [ -f /etc/fstab ]; then cp /etc/fstab /etc/fstab.sbm-bak && awk -v m={mp} '$2 != m' /etc/fstab > /etc/fstab.sbm && mv /etc/fstab.sbm /etc/fstab; fi"
                )
            }
            Self::CreateRaid {
                name,
                level,
                devices,
            } => {
                let devs: Vec<String> = devices.iter().map(|d| q(d)).collect();
                format!(
                    "mdadm --create /dev/{name} --run --level={level} --raid-devices={n} {devs} && {MDADM_CONF}; mdadm --detail --brief /dev/{name} >> \"$conf\"",
                    n = devices.len(),
                    devs = devs.join(" ")
                )
            }
            Self::AddToRaid { array, device } => {
                format!(
                    "mdadm --zero-superblock {d} 2>/dev/null; mdadm --manage /dev/{array} --add {d}",
                    d = q(device)
                )
            }
            Self::RemoveFromRaid { array, device } => format!(
                "mdadm --manage /dev/{array} --fail {d} && for i in 1 2 3 4 5 6 7 8 9 10; do \
                 mdadm --manage /dev/{array} --remove {d} && exit 0; sleep 1; done; exit 1",
                d = q(device)
            ),
            Self::DeleteRaid { array } => format!(
                "uuid=$(mdadm --detail --export /dev/{array} | sed -n 's/^MD_UUID=//p') \
                 && members=$(mdadm --detail --export /dev/{array} | sed -n 's/^MD_DEVICE_.*_DEV=//p') \
                 && mdadm --stop /dev/{array} && for m in $members; do mdadm --zero-superblock \"$m\"; done \
                 && {MDADM_CONF}; [ -f \"$conf\" ] && [ -n \"$uuid\" ] && sed -i \"/UUID=$uuid/d\" \"$conf\"; true"
            ),
            Self::CreatePool {
                name,
                layout,
                devices,
            } => {
                let devs: Vec<String> = devices.iter().map(|d| q(d)).collect();
                let vdev = if layout == "stripe" {
                    String::new()
                } else {
                    format!("{layout} ")
                };
                format!(
                    "zpool create -f -o autoexpand=on {} {vdev}{}",
                    q(name),
                    devs.join(" ")
                )
            }
            Self::ScrubPool { name } => format!("zpool scrub {}", q(name)),
            Self::DestroyPool { name } => format!("zpool destroy {}", q(name)),
            Self::SmartTest { device, long } => {
                format!(
                    "smartctl -t {} {}",
                    if *long { "long" } else { "short" },
                    q(device)
                )
            }
            Self::GrowRaid { array, device } => format!(
                "n=$(mdadm --detail --export /dev/{array} | sed -n 's/^MD_DEVICES=//p') && [ -n \"$n\" ] \
                 && {{ mdadm --zero-superblock {d} 2>/dev/null; true; }} && mdadm --manage /dev/{array} --add {d} \
                 && mdadm --grow /dev/{array} --raid-devices=$((n + 1))",
                d = q(device)
            ),
            Self::ExpandFilesystem { device } => format!(
                "mp=$(findmnt -nro TARGET -S {d} | head -n 1) && [ -n \"$mp\" ] || {{ echo 'not mounted' >&2; exit 1; }}; \
                 case $(lsblk -dno FSTYPE {d}) in \
                 ext2|ext3|ext4) resize2fs {d} ;; \
                 xfs) xfs_growfs \"$mp\" ;; \
                 btrfs) btrfs filesystem resize max \"$mp\" ;; \
                 *) echo 'this filesystem cannot be grown here' >&2; exit 1 ;; esac",
                d = q(device)
            ),
            Self::ReplaceInPool { name, old, new } => format!(
                "wipefs -a {n} && zpool set autoexpand=on {p} && zpool replace {p} {o} {n}",
                p = q(name),
                o = q(old),
                n = q(new)
            ),
            Self::AttachToPool {
                name,
                existing,
                new,
            } => format!(
                "wipefs -a {n} && zpool attach {p} {e} {n}",
                p = q(name),
                e = q(existing),
                n = q(new)
            ),
            Self::AddSpare { name, devices } => {
                let devs: Vec<String> = devices.iter().map(|d| q(d)).collect();
                format!("wipefs -a {d} && zpool add {} spare {d}", q(name), d = devs.join(" "))
            }
            Self::RemoveFromPool { name, device } => {
                format!("zpool remove {} {}", q(name), q(device))
            }
            Self::OnlineInPool { name, device } => {
                format!("zpool online -e {} {}", q(name), q(device))
            }
            Self::GrowPartition { device } => format!(
                "d={d}; disk=\"/dev/$(lsblk -dno PKNAME \"$d\")\"; n=$(cat \"/sys/class/block/$(basename \"$(readlink -f \"$d\")\")/partition\") \
                 && [ -n \"$n\" ] && echo ', +' | sfdisk --no-reread --force -N \"$n\" \"$disk\" && partx -u \"$disk\"",
                d = q(device)
            ),
            Self::Unlock { device } => format!(
                "u=$(cryptsetup luksUUID {d}) && [ -n \"$u\" ] && cryptsetup open --key-file {key} {d} \"luks-$u\" && {SETTLE}",
                d = q(device)
            ),
            Self::Lock { device } => format!(
                "name=$(lsblk -rno TYPE,NAME {d} 2>/dev/null | awk '$1 == \"crypt\" {{print $2; exit}}'); \
                 if [ -z \"$name\" ]; then u=$(cryptsetup luksUUID {d}) && [ -n \"$u\" ] && name=\"luks-$u\"; fi; \
                 [ -n \"$name\" ] && cryptsetup close \"$name\"",
                d = q(device)
            ),
            Self::AddToPool {
                name,
                layout,
                devices,
            } => {
                let devs: Vec<String> = devices.iter().map(|d| q(d)).collect();
                let vdev = if layout == "stripe" {
                    String::new()
                } else {
                    format!("{layout} ")
                };
                format!("zpool add {} {vdev}{}", q(name), devs.join(" "))
            }
        })
    }
}

fn has_duplicates(items: &[String]) -> bool {
    let mut seen = HashSet::new();
    !items.iter().all(|i| seen.insert(i))
}

pub fn parse_tools(stdout: &str) -> Vec<String> {
    stdout
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty())
        .map(String::from)
        .collect()
}

pub fn passphrase_ok(p: &str) -> bool {
    (8..=512).contains(&p.len()) && !p.contains(['\n', '\r', '\0'])
}

// -----------------------------------------------------------------------------
// StorageView & probe parsing
// -----------------------------------------------------------------------------

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct StorageView {
    pub disks: Vec<BlockDevice>,
    #[serde(serialize_with = "sorted")]
    pub busy: HashMap<String, String>,
    pub system: Vec<String>,
    #[serde(default)]
    pub free: Vec<String>,
    #[serde(default)]
    #[serde(serialize_with = "sorted")]
    pub overlaps: HashMap<String, Vec<String>>,
    #[serde(default)]
    pub growable_partitions: Vec<String>,
    #[serde(default)]
    pub next_md: String,
    #[serde(default)]
    pub raid_levels: Vec<RaidLevelChoice>,
    #[serde(default)]
    pub pool_layouts: Vec<PoolLayoutChoice>,
    pub arrays: Vec<MdArray>,
    pub pools: Vec<Pool>,
    pub tools: Vec<String>,
}

fn sorted<V: Serialize, S: serde::Serializer>(
    map: &HashMap<String, V>,
    s: S,
) -> Result<S::Ok, S::Error> {
    map.iter().collect::<BTreeMap<_, _>>().serialize(s)
}

impl StorageView {
    pub fn held(&self) -> Held {
        Held::of(&self.arrays, &self.pools)
    }

    pub fn has_tool(&self, tool: &str) -> bool {
        self.tools.iter().any(|t| t == tool)
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ProbeOutcome {
    Ready {
        view: StorageView,
        user: Option<String>,
    },
    UnsupportedOs(String),
    MissingLsblk,
}

pub fn parse_probe(stdout: &str) -> ProbeOutcome {
    let mut sections: Vec<(&str, String)> = Vec::new();
    for line in stdout.lines() {
        if let Some(name) = line.strip_prefix("### ") {
            sections.push((name.trim(), String::new()));
        } else if let Some((_, text)) = sections.last_mut() {
            text.push_str(line);
            text.push('\n');
        }
    }
    let section = |name: &str| {
        sections
            .iter()
            .find(|(n, _)| *n == name)
            .map(|(_, t)| t.as_str())
            .unwrap_or("")
    };
    let os = section("os").lines().next().unwrap_or("").trim();
    if !os.is_empty() && !os.eq_ignore_ascii_case("linux") {
        return ProbeOutcome::UnsupportedOs(os.to_string());
    }
    let user = section("user")
        .lines()
        .next()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(String::from);
    let lsblk = section("lsblk");
    if serde_json::from_str::<Value>(lsblk).is_err() {
        return ProbeOutcome::MissingLsblk;
    }
    let disks = parse_lsblk(lsblk);
    let arrays = parse_mdstat(section("mdstat"));
    let mut pools = parse_zpool_list(section("zpool"));
    if !pools.is_empty() {
        merge_zpool_status(&mut pools, section("zstatus"));
    }
    let held = Held::of(&arrays, &pools);
    let busy: HashMap<String, String> = disks
        .iter()
        .flat_map(BlockDevice::walk)
        .filter_map(|d| in_use(&disks, &d.path, &held).map(|why| (d.path.clone(), why.to_string())))
        .collect();
    let system = disks
        .iter()
        .flat_map(BlockDevice::walk)
        .filter(|d| system_mounted(d))
        .map(|d| d.path.clone())
        .collect();
    let free = free_devices(&disks, &busy);
    let overlaps = free
        .iter()
        .map(|a| {
            (
                a.clone(),
                free.iter()
                    .filter(|b| *b != a && overlapping(&disks, &[a, b]))
                    .cloned()
                    .collect::<Vec<_>>(),
            )
        })
        .filter(|(_, with)| !with.is_empty())
        .collect();
    let growable_partitions = disks
        .iter()
        .flat_map(BlockDevice::walk)
        .filter(|d| growable_partition(&disks, &d.path))
        .map(|d| d.path.clone())
        .collect();
    let taken: Vec<&str> = arrays.iter().map(|a| a.name.as_str()).collect();
    let next_md = (0..1000)
        .map(|n| format!("md{n}"))
        .find(|n| !taken.contains(&n.as_str()))
        .unwrap_or_else(|| "md999".into());
    ProbeOutcome::Ready {
        view: StorageView {
            disks,
            busy,
            system,
            free,
            overlaps,
            growable_partitions,
            next_md,
            raid_levels: RAID_LEVELS
                .iter()
                .map(|&value| RaidLevelChoice {
                    value,
                    minimum: raid_minimum(value) as u32,
                })
                .collect(),
            pool_layouts: POOL_LAYOUTS
                .iter()
                .map(|&l| PoolLayoutChoice {
                    value: l.to_string(),
                    minimum: pool_minimum(l) as u32,
                })
                .collect(),
            arrays,
            pools,
            tools: parse_tools(section("tools")),
        },
        user,
    }
}

pub fn parse_view(stdout: &str) -> Option<StorageView> {
    match parse_probe(stdout) {
        ProbeOutcome::Ready { view, .. } => Some(view),
        _ => None,
    }
}

pub fn is_physical_disk(d: &BlockDevice) -> bool {
    d.kind != "rom" && d.size > 0
}

fn free_devices(disks: &[BlockDevice], busy: &HashMap<String, String>) -> Vec<String> {
    disks
        .iter()
        .filter(|d| is_physical_disk(d))
        .flat_map(BlockDevice::walk)
        .filter(|d| {
            matches!(d.kind.as_str(), "disk" | "part" | "loop")
                && d.size > 0
                && !busy.contains_key(&d.path)
        })
        .map(|d| d.path.clone())
        .collect()
}

pub fn growable_partition(disks: &[BlockDevice], path: &str) -> bool {
    disks.iter().filter(|d| is_physical_disk(d)).any(|disk| {
        let parts: Vec<&BlockDevice> = disk.children.iter().filter(|c| c.kind == "part").collect();
        parts.last().is_some_and(|last| last.path == path)
            && disk
                .size
                .saturating_sub(parts.iter().map(|p| p.size).sum())
                > (disk.size / 100).max(64 << 20)
    })
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum RefusalCode {
    InUse,
    SystemMount,
    NotMounted,
    Mounted,
    NotFound,
    NotRemovable,
    NotGrowable,
    Overlapping,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Refusal {
    pub status: u16,
    pub error: RefusalCode,
    pub device: Option<String>,
    pub why: Option<String>,
}

impl Refusal {
    pub fn message(&self) -> String {
        match self.error {
            RefusalCode::InUse => match (&self.device, &self.why) {
                (Some(d), Some(w)) => format!("{d} is in use ({w})"),
                (Some(d), None) => format!("{d} is in use"),
                _ => "Device is in use".into(),
            },
            RefusalCode::SystemMount => "Refused: system mountpoint cannot be unmounted".into(),
            RefusalCode::NotMounted => "Filesystem is not mounted".into(),
            RefusalCode::Mounted => "Unmount all filesystems on this volume first".into(),
            RefusalCode::NotFound => "Device not found in latest probe".into(),
            RefusalCode::NotRemovable => {
                "Only spare or cache devices can be removed from a ZFS pool".into()
            }
            RefusalCode::NotGrowable => "This device or RAID level cannot be grown".into(),
            RefusalCode::Overlapping => {
                "Cannot select both a disk and one of its partitions together".into()
            }
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CheckError {
    Invalid(StorageError),
    Refused(Refusal),
}

impl CheckError {
    pub fn message(&self) -> String {
        match self {
            Self::Invalid(e) => e.message().to_string(),
            Self::Refused(r) => r.message(),
        }
    }
}

fn refusal(status: u16, error: RefusalCode) -> CheckError {
    CheckError::Refused(Refusal {
        status,
        error,
        device: None,
        why: None,
    })
}

pub fn check(view: &StorageView, action: &StorageAction) -> Result<(), CheckError> {
    action.validate().map_err(CheckError::Invalid)?;
    let disks = &view.disks;
    match action {
        StorageAction::Unmount { mountpoint } => {
            if let Some(why) = unmount_refusal(disks, mountpoint) {
                return Err(refusal(409, why));
            }
        }
        StorageAction::ExpandFilesystem { device } => {
            let d = find(disks, device).ok_or_else(|| refusal(409, RefusalCode::NotFound))?;
            if !growable(d) {
                return Err(refusal(409, RefusalCode::NotGrowable));
            }
        }
        StorageAction::Lock { device } => {
            let d = find(disks, device).ok_or_else(|| refusal(409, RefusalCode::NotFound))?;
            if d.walk().iter().any(|c| !c.mountpoints.is_empty()) {
                return Err(refusal(409, RefusalCode::Mounted));
            }
        }
        StorageAction::GrowPartition { device } => {
            if !growable_partition(disks, device) {
                return Err(refusal(409, RefusalCode::NotGrowable));
            }
        }
        StorageAction::RemoveFromPool { name, device } => {
            let removable = view.pools.iter().find(|p| &p.name == name).is_some_and(|p| {
                p.vdevs
                    .iter()
                    .enumerate()
                    .any(|(i, v)| &v.name == device && vdev_actions(&p.vdevs, i).remove)
            });
            if !removable {
                return Err(refusal(409, RefusalCode::NotRemovable));
            }
        }
        StorageAction::GrowRaid { array, .. } => {
            let level = view
                .arrays
                .iter()
                .find(|a| &a.name == array)
                .and_then(|a| a.level.as_deref());
            if !raid_growable(level) {
                return Err(refusal(409, RefusalCode::NotGrowable));
            }
        }
        _ => {}
    }
    let consumes = action.consumes();
    if overlapping(disks, &consumes) {
        return Err(refusal(400, RefusalCode::Overlapping));
    }
    let held = view.held();
    for device in consumes {
        if let Some(why) = in_use(disks, device, &held) {
            return Err(CheckError::Refused(Refusal {
                status: 409,
                error: RefusalCode::InUse,
                device: Some(device.into()),
                why: Some(why.into()),
            }));
        }
    }
    Ok(())
}

// -----------------------------------------------------------------------------
// Display helpers
// -----------------------------------------------------------------------------

pub fn format_bytes(bytes: u64) -> String {
    const UNITS: &[&str] = &["B", "KiB", "MiB", "GiB", "TiB", "PiB"];
    let mut val = bytes as f64;
    let mut unit = 0usize;
    while val >= 1024.0 && unit + 1 < UNITS.len() {
        val /= 1024.0;
        unit += 1;
    }
    if unit == 0 {
        format!("{bytes} B")
    } else if val >= 100.0 {
        format!("{val:.0} {}", UNITS[unit])
    } else {
        format!("{val:.1} {}", UNITS[unit])
    }
}

pub fn suggest_mountpoint(dev: &BlockDevice) -> String {
    let raw = dev.label.as_deref().unwrap_or(&dev.name);
    let sanitized: String = raw
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || matches!(c, '_' | '-' | '.') {
                c
            } else {
                '-'
            }
        })
        .collect();
    let trimmed = sanitized.trim_matches(['-', '.']);
    if trimmed.is_empty() {
        format!("/mnt/{}", dev.name)
    } else {
        format!("/mnt/{trimmed}")
    }
}

pub fn busy_reason_label(code: &str) -> &'static str {
    match code {
        "mounted" => "Mounted",
        "swap" => "Swap",
        "raidMember" => "RAID member",
        "poolMember" => "ZFS pool member",
        "systemPartition" => "System partition",
        "lvmMember" => "LVM volume group member",
        "holdsVolume" => "Holds active volume",
        "readOnly" => "Read-only",
        "notFound" => "Not found",
        _ => "In use",
    }
}

// -----------------------------------------------------------------------------
// Background maintenance & watch logic (#2162)
// -----------------------------------------------------------------------------

/// Scheduled maintenance tasks supported by `lk.storage`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Maintenance {
    /// Every ZFS pool scrubbed and every idle redundant mdadm array checked.
    Scrub,
    SmartShort,
    SmartLong,
}

impl Maintenance {
    pub const ALL: [Maintenance; 3] = [Self::Scrub, Self::SmartShort, Self::SmartLong];

    pub fn id(self) -> &'static str {
        match self {
            Self::Scrub => "scrub",
            Self::SmartShort => "smartShort",
            Self::SmartLong => "smartLong",
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Scrub => "ZFS scrub & RAID check",
            Self::SmartShort => "SMART short self-test",
            Self::SmartLong => "SMART long self-test",
        }
    }

    pub fn default_at(self) -> &'static str {
        match self {
            Self::Scrub => "03:00",
            Self::SmartShort => "02:00",
            Self::SmartLong => "04:00",
        }
    }

    pub fn from_id(id: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|m| m.id() == id)
    }

    /// Generates the root script executed in unattended background mode.
    pub fn script(self, disks: &[String]) -> Result<String, StorageError> {
        match self {
            Self::Scrub => Ok(
                "PATH=\"$PATH:/usr/sbin:/sbin\"; r=0; \
                 if command -v zpool >/dev/null 2>&1; then \
                   if pools=$(zpool list -H -o name); then \
                     for p in $pools; do \
                       zpool status \"$p\" 2>/dev/null | grep -q 'scrub in progress' && continue; \
                       zpool scrub \"$p\" || r=1; \
                     done; \
                   else \
                     r=1; \
                   fi; \
                 fi; \
                 for a in /sys/block/md*/md/sync_action; do \
                   [ -r \"$a\" ] || continue; \
                   [ \"$(cat \"$a\")\" = idle ] || continue; \
                   md=${a#/sys/block/}; md=${md%%/*}; \
                   mdadm --action=check \"/dev/$md\" || r=1; \
                 done; \
                 exit $r"
                    .to_string(),
            ),
            Self::SmartShort | Self::SmartLong => {
                disks.iter().try_for_each(|d| device_ok(d))?;
                let kind = if self == Self::SmartLong { "long" } else { "short" };
                let list: Vec<String> = disks.iter().map(|d| q(d)).collect();
                Ok(format!(
                    "PATH=\"$PATH:/usr/sbin:/sbin\"; r=0; \
                     for d in {}; do smartctl -t {kind} \"$d\" >/dev/null || r=1; done; exit $r",
                    list.join(" ")
                ))
            }
        }
    }
}

pub const MAX_PENDING_WATCH_NOTICES: usize = 32;

/// Persistent baseline for the `arrays-pools` watch hook stored under its own
/// `sbm:app/store` key so concurrent watches never overwrite each other.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ArraysPoolsWatchState {
    #[serde(default)]
    pub bad_arrays_pools: HashSet<String>,
    #[serde(default)]
    pub pending_notices: Vec<WatchNotice>,
}

/// Persistent baseline for the `smart` watch hook stored under its own
/// `sbm:app/store` key.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct SmartWatchState {
    #[serde(default)]
    pub bad_disks: HashSet<String>,
    #[serde(default)]
    pub disk_sectors: BTreeMap<String, i64>,
    #[serde(default)]
    pub last_reading_seq: u64,
    #[serde(default)]
    pub pending_notices: Vec<WatchNotice>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum WatchLevel {
    Info,
    Warning,
    Critical,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct WatchNotice {
    pub key: String,
    pub level: WatchLevel,
    pub subject: String,
    pub body: String,
    pub kind: String,
    pub params: Value,
    pub push: bool,
}

/// Merges newly produced notices into [pending], replacing any older pending
/// notice with the same dedup key and bounding queue size.
pub fn merge_pending_notices(pending: &mut Vec<WatchNotice>, incoming: Vec<WatchNotice>) {
    for notice in incoming {
        pending.retain(|existing| existing.key != notice.key);
        pending.push(notice);
    }
    if pending.len() > MAX_PENDING_WATCH_NOTICES {
        let drop_n = pending.len() - MAX_PENDING_WATCH_NOTICES;
        pending.drain(..drop_n);
    }
}

/// Evaluates mdadm arrays and ZFS pools against [state], returning transitions
/// (new degradation -> warning/critical + push; recovery -> info).
pub fn evaluate_arrays_pools(
    state: &mut ArraysPoolsWatchState,
    arrays: &[MdArray],
    pools: &[Pool],
) -> Vec<WatchNotice> {
    let mut out = Vec::new();
    let mut present = HashSet::new();

    for a in arrays.iter().filter(|a| a.state.starts_with("active")) {
        let key = format!("md:{}", a.name);
        present.insert(key.clone());
        let bad = a.degraded() || a.members.iter().any(|m| m.faulty);
        if bad && state.bad_arrays_pools.insert(key.clone()) {
            out.push(WatchNotice {
                key,
                level: WatchLevel::Warning,
                subject: format!("RAID array {} is degraded", a.name),
                body: "One or more members failed or are missing. Inspect the array and replace any failed disk.".into(),
                kind: "storage.arrayDegraded".into(),
                params: serde_json::json!({ "array": a.name }),
                push: true,
            });
        } else if !bad && state.bad_arrays_pools.remove(&key) {
            out.push(WatchNotice {
                key,
                level: WatchLevel::Info,
                subject: format!("RAID array {} is healthy again", a.name),
                body: "All array members are active and online.".into(),
                kind: "storage.arrayBack".into(),
                params: serde_json::json!({ "array": a.name }),
                push: false,
            });
        }
    }

    for p in pools {
        let key = format!("pool:{}", p.name);
        present.insert(key.clone());
        let bad = !p.health.eq_ignore_ascii_case("ONLINE");
        if bad && state.bad_arrays_pools.insert(key.clone()) {
            let level = if p.health.eq_ignore_ascii_case("FAULTED")
                || p.health.eq_ignore_ascii_case("UNAVAIL")
            {
                WatchLevel::Critical
            } else {
                WatchLevel::Warning
            };
            out.push(WatchNotice {
                key,
                level,
                subject: format!("ZFS pool {} is {}", p.name, p.health),
                body: "Inspect pool status and replace any faulted device.".into(),
                kind: "storage.poolUnhealthy".into(),
                params: serde_json::json!({ "pool": p.name, "health": p.health }),
                push: true,
            });
        } else if !bad && state.bad_arrays_pools.remove(&key) {
            out.push(WatchNotice {
                key,
                level: WatchLevel::Info,
                subject: format!("ZFS pool {} is ONLINE again", p.name),
                body: "Pool health returned to ONLINE.".into(),
                kind: "storage.poolBack".into(),
                params: serde_json::json!({ "pool": p.name }),
                push: false,
            });
        }
    }

    state.bad_arrays_pools.retain(|k| present.contains(k));
    out
}

/// Evaluates SMART disk health against [state], notifying once when a disk
/// turns failing and whenever its bad-sector count grows.
pub fn evaluate_disks(state: &mut SmartWatchState, disks: &[DiskHealth]) -> Vec<WatchNotice> {
    let mut out = Vec::new();
    for d in disks.iter().filter(|d| d.supported) {
        let key = format!("disk:{}", d.device);
        let failing = d.failing();
        if failing && state.bad_disks.insert(key.clone()) {
            out.push(WatchNotice {
                key,
                level: WatchLevel::Critical,
                subject: format!("{} is failing", d.device),
                body: "Its SMART check or self-test failed: copy what it holds elsewhere and replace it.".into(),
                kind: "storage.diskFailing".into(),
                params: serde_json::json!({ "device": d.device }),
                push: true,
            });
        } else if !failing {
            state.bad_disks.remove(&key);
        }

        if let Some(now) = d.bad_sectors {
            let was = state.disk_sectors.insert(d.device.clone(), now).unwrap_or(0);
            if now > was {
                out.push(WatchNotice {
                    key: format!("sectors:{}", d.device),
                    level: WatchLevel::Warning,
                    subject: format!("{} has {now} bad sectors", d.device),
                    body: format!("It had {was}. A disk losing sectors often fails soon."),
                    kind: "storage.diskSectors".into(),
                    params: serde_json::json!({
                        "device": d.device,
                        "count": now,
                        "was": was,
                    }),
                    push: true,
                });
            }
        }
    }
    out
}

/// Formats a human-readable schedule summary such as `Weekly · Sun 03:00`.
pub fn format_schedule_summary(every: &str, day: u8, at_time: &str) -> String {
    match every {
        "weekly" => {
            const DAYS: [&str; 7] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
            let d = DAYS.get(usize::from(day)).copied().unwrap_or("Sun");
            format!("Weekly · {d} {at_time}")
        }
        "monthly" => format!("Monthly · Day {} {at_time}", day.clamp(1, 28)),
        _ => "Off".into(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const LSBLK: &str = r#"{"blockdevices":[
      {"name":"sda","path":"/dev/sda","type":"disk","size":500107862016,"model":"Samsung SSD","serial":"S1","rota":false,"tran":"sata","rm":false,"ro":false,"fstype":null,"label":null,"uuid":null,"mountpoints":[null],"fsavail":null,"fsused":null,
       "children":[{"name":"sda1","path":"/dev/sda1","type":"part","size":536870912,"fstype":"vfat","mountpoints":["/boot/efi"],"rota":false,"rm":false,"ro":false},
                   {"name":"sda2","path":"/dev/sda2","type":"part","size":499570991104,"fstype":"ext4","uuid":"u2","mountpoints":["/"],"fsavail":"400000000000","fsused":"60000000000","rota":"0","rm":"0","ro":"0"}]},
      {"name":"sdb","path":"/dev/sdb","type":"disk","size":4000787030016,"model":"WDC","rota":true,"tran":"sata","rm":false,"ro":false,"fstype":null,"mountpoints":[null],
       "children":[{"name":"sdb1","path":"/dev/sdb1","type":"part","size":4000785104896,"fstype":"linux_raid_member","mountpoints":[null],
                    "children":[{"name":"md0","path":"/dev/md0","type":"raid1","size":4000650887168,"fstype":"ext4","mountpoints":["/srv/data"]}]}]},
      {"name":"sdc","path":"/dev/sdc","type":"disk","size":4000787030016,"rota":true,"rm":false,"ro":false,"fstype":null,"mountpoints":[null]},
      {"name":"sdd","path":"/dev/sdd","type":"disk","size":10737418240,"rota":true,"rm":false,"ro":false,"fstype":"swap","mountpoints":["[SWAP]"]}
    ]}"#;

    #[test]
    fn disks_read_as_a_tree() {
        let d = parse_lsblk(LSBLK);
        assert_eq!(d.len(), 4);
        assert_eq!(d[0].model.as_deref(), Some("Samsung SSD"));
        assert!(!d[0].rotational && d[1].rotational);
        assert_eq!(d[0].mountpoints, Vec::<String>::new());
        assert_eq!(d[0].children[1].available, Some(400_000_000_000));
        assert_eq!(find(&d, "/dev/md0").unwrap().kind, "raid1");
        assert!(parse_lsblk("not json").is_empty());
    }

    #[test]
    fn room_to_grow_and_overlapping_picks_are_read_here() {
        const G: u64 = 1 << 30;
        let lsblk = format!(
            r#"{{"blockdevices":[
              {{"name":"sdx","path":"/dev/sdx","type":"disk","size":{},"mountpoints":[null],"children":[
                {{"name":"sdx1","path":"/dev/sdx1","type":"part","size":{},"fstype":"ext4","mountpoints":["/data"],"fssize":{}}}]}},
              {{"name":"sdy","path":"/dev/sdy","type":"disk","size":{},"mountpoints":[null],"children":[
                {{"name":"sdy1","path":"/dev/sdy1","type":"part","size":{},"mountpoints":[null]}}]}}
            ]}}"#,
            10 * G,
            4 * G,
            2 * G,
            G,
            G - (1 << 20)
        );
        let v = parse_view(&format!("### lsblk\n{lsblk}\n### tools\n")).unwrap();
        assert!(find(&v.disks, "/dev/sdx1").unwrap().expandable);
        assert_eq!(v.growable_partitions, ["/dev/sdx1"]);
        assert_eq!(
            check(&v, &StorageAction::GrowPartition { device: "/dev/sdy1".into() }),
            Err(CheckError::Refused(Refusal {
                status: 409,
                error: RefusalCode::NotGrowable,
                device: None,
                why: None
            }))
        );
        assert_eq!(v.free, ["/dev/sdy", "/dev/sdy1"]);
        assert_eq!(v.overlaps["/dev/sdy"], ["/dev/sdy1"]);
        assert_eq!(v.overlaps["/dev/sdy1"], ["/dev/sdy"]);
    }

    #[test]
    fn what_is_in_use_is_left_alone() {
        let d = parse_lsblk(LSBLK);
        let held = Held {
            md_members: vec!["sdb1".into()],
            pool_devices: vec!["/dev/sde1".into()],
        };
        assert_eq!(in_use(&d, "/dev/sda", &held), Some("mounted"));
        assert_eq!(in_use(&d, "/dev/sdb", &held), Some("raidMember"));
        assert_eq!(in_use(&d, "/dev/sdd", &held), Some("swap"));
        assert_eq!(in_use(&d, "/dev/sdx", &held), Some("notFound"));
        assert_eq!(in_use(&d, "/dev/sdc", &held), None);
        assert_eq!(in_use(&d, "/dev/sdb1", &Held::default()), Some("mounted"));
    }

    #[test]
    fn mdstat_reads_arrays_and_their_sync() {
        let text = "Personalities : [raid1] [raid6] [raid5] [raid4]\n\
md1 : active raid5 sde[3] sdd[1](F) sdc[0]\n      7813772288 blocks super 1.2 level 5, 512k chunk, algorithm 2 [3/2] [U_U]\n      [==>..................]  recovery = 12.6% (493417472/3906886144) finish=310.4min speed=183140K/sec\n\n\
md0 : active raid1 sdb1[0] sdf1[1](S)\n      3906886144 blocks super 1.2 [1/1] [U]\n\n\
md127 : inactive sdg[0](S)\n      976630488 blocks super 1.2\n\nunused devices: <none>\n";
        let a = parse_mdstat(text);
        assert_eq!(a.len(), 3);
        assert_eq!(a[0].level.as_deref(), Some("raid5"));
        assert!(a[0].degraded());
        assert!(a[0].members.iter().any(|m| m.name == "sdd" && m.faulty));
        assert_eq!(
            a[0].sync,
            Some(MdSync {
                action: "recovery".into(),
                permille: 126,
                finish: Some("310.4min".into())
            })
        );
        assert!(a[1].members.iter().any(|m| m.name == "sdf1" && m.spare));
        assert!(!a[1].degraded());
        assert_eq!(
            a.iter().map(|a| a.growable).collect::<Vec<_>>(),
            [true, true, false]
        );
    }

    #[test]
    fn zpool_reads_pools_and_their_layout() {
        let mut pools = parse_zpool_list(
            "tank\t7999376588800\t1099511627776\t6899864961024\tDEGRADED\n",
        );
        let status = "  pool: tank\n state: DEGRADED\n  scan: resilvered 1.2G in 00:01:02 with 0 errors on Sun Oct 11 01:00:00 2026\nconfig:\n\n\tNAME          STATE     READ WRITE CKSUM\n\ttank          DEGRADED     0     0     0\n\t  mirror-0    DEGRADED     0     0     0\n\t    /dev/sdb  ONLINE       0     0     0\n\t    /dev/sdc  FAULTED      3     1     0  too many errors\n\tspares\n\t  /dev/sdd    AVAIL\n\nerrors: No known data errors\n";
        merge_zpool_status(&mut pools, status);
        assert_eq!(pools[0].health, "DEGRADED");
        assert!(!pools[0].scanning);
        assert_eq!(pools[0].vdevs.len(), 4);
        assert_eq!(pools[0].vdevs[2].errors, 4);
        assert!(pools[0].vdevs[3].actions.remove);
        assert!(pools[0].vdevs[1].actions.replace && pools[0].vdevs[1].actions.attach);
    }

    #[test]
    fn disk_health_reads_every_kind_of_disk_and_locked_marker() {
        let h = parse_health(include_str!("../tests/fixtures/storage_health.txt"));
        assert_eq!(h.len(), 7);
        assert_eq!(h[0].verdict, HealthVerdict::Healthy);
        assert_eq!(h[3].verdict, HealthVerdict::Failing);
        assert_eq!(h[4].verdict, HealthVerdict::Asleep);
        assert_eq!(h[2].verdict, HealthVerdict::Unsupported);
        assert_eq!(h[3].attributes.len(), 4);
        assert_eq!(h[3].tests.len(), 2);

        let locked = parse_health_probe("### /dev/sda\n{\"sbm_locked\":true}\n");
        assert!(locked.locked);
        assert!(locked.disks.is_empty());
    }

    #[test]
    fn changes_are_checked_quoted_and_luks_passphrase_is_guarded() {
        assert!(
            StorageAction::Format {
                device: "/dev/sdb; rm -rf /".into(),
                fstype: "ext4".into(),
                label: None,
                encrypt: false
            }
            .script()
            .is_err()
        );
        assert!(
            StorageAction::Mount {
                device: "/dev/sdb1".into(),
                mountpoint: "/etc".into(),
                persist: true,
                own: false
            }
            .script()
            .is_err()
        );
        let luks = StorageAction::Unlock {
            device: "/dev/sdc".into(),
        };
        assert_eq!(luks.script(), Err(StorageError::KeyRequired));
        let s = luks.script_with_passphrase("it's a secret").unwrap();
        assert!(s.starts_with("umask 077 && k=$(mktemp) && chmod 600 \"$k\""));
        assert!(s.contains("cryptsetup open --key-file \"$k\" '/dev/sdc'"));
        assert_eq!(
            luks.script_with_passphrase("short"),
            Err(StorageError::InvalidPassphrase)
        );
    }

    #[test]
    fn probe_detects_non_linux_os() {
        assert_eq!(
            parse_probe("### os\nDarwin\n### lsblk\n"),
            ProbeOutcome::UnsupportedOs("Darwin".into())
        );
    }

    #[test]
    fn watch_detects_degradation_recovery_and_growing_bad_sectors() {
        let mut ap_state = ArraysPoolsWatchState::default();
        let mut smart_state = SmartWatchState::default();
        let degraded = parse_mdstat(
            "Personalities : [raid1]\nmd0 : active raid1 sdc[1] sdb[0](F)\n      100 blocks [2/1] [U_]\n\nunused devices: <none>\n",
        );
        let unhealthy_pools = parse_zpool_list("tank\t100\t10\t90\tDEGRADED\n");
        let n1 = evaluate_arrays_pools(&mut ap_state, &degraded, &unhealthy_pools);
        assert_eq!(
            n1.iter().map(|n| (n.kind.as_str(), n.push)).collect::<Vec<_>>(),
            vec![("storage.arrayDegraded", true), ("storage.poolUnhealthy", true)]
        );
        // Same degraded state does not re-alert.
        assert!(evaluate_arrays_pools(&mut ap_state, &degraded, &unhealthy_pools).is_empty());

        // Recovery emits info notices without external push.
        let healthy_md = parse_mdstat(
            "Personalities : [raid1]\nmd0 : active raid1 sdc[1] sdb[0]\n      100 blocks [2/2] [UU]\n\nunused devices: <none>\n",
        );
        let healthy_pools = parse_zpool_list("tank\t100\t10\t90\tONLINE\n");
        let n2 = evaluate_arrays_pools(&mut ap_state, &healthy_md, &healthy_pools);
        assert_eq!(
            n2.iter().map(|n| (n.kind.as_str(), n.push)).collect::<Vec<_>>(),
            vec![("storage.arrayBack", false), ("storage.poolBack", false)]
        );

        let disk = |device: &str, supported: bool, passed: bool, bad_sectors: i64| DiskHealth {
            device: device.into(),
            supported,
            asleep: false,
            passed: Some(passed),
            temperature: None,
            power_on_hours: None,
            bad_sectors: Some(bad_sectors),
            testing: None,
            last_test: None,
            attributes: vec![],
            tests: vec![],
            verdict: HealthVerdict::Healthy,
        };
        assert!(evaluate_disks(&mut smart_state, &[disk("/dev/sda", true, true, 0)]).is_empty());
        let d1 = evaluate_disks(&mut smart_state, &[disk("/dev/sda", true, false, 8)]);
        assert_eq!(
            d1.iter().map(|n| n.kind.as_str()).collect::<Vec<_>>(),
            vec!["storage.diskFailing", "storage.diskSectors"]
        );
        assert!(evaluate_disks(&mut smart_state, &[disk("/dev/sda", true, false, 8)]).is_empty());
        let d2 = evaluate_disks(&mut smart_state, &[disk("/dev/sda", true, false, 12)]);
        assert_eq!(d2.len(), 1);
        assert_eq!(d2[0].kind, "storage.diskSectors");
        assert_eq!(d2[0].params["was"], 8);
        assert!(evaluate_disks(&mut smart_state, &[disk("/dev/sdb", false, false, 10)]).is_empty());

        // Pending notices dedup by key and preserve latest transition.
        merge_pending_notices(&mut ap_state.pending_notices, n1);
        merge_pending_notices(&mut ap_state.pending_notices, n2);
        assert_eq!(ap_state.pending_notices.len(), 2);
        assert_eq!(ap_state.pending_notices[0].kind, "storage.arrayBack");
        assert_eq!(ap_state.pending_notices[1].kind, "storage.poolBack");
    }

    #[test]
    fn maintenance_scripts_quote_and_validate_devices() {
        let scrub = Maintenance::Scrub.script(&[]).unwrap();
        assert!(scrub.contains("command -v zpool"));
        assert!(scrub.contains("zpool scrub"));
        assert!(scrub.contains("mdadm --action=check"));
        let smart = Maintenance::SmartShort
            .script(&["/dev/sda".into(), "/dev/nvme0n1".into()])
            .unwrap();
        assert!(smart.contains("smartctl -t short"));
        assert!(Maintenance::SmartLong.script(&["/dev/sda; rm -rf /".into()]).is_err());
    }
}
