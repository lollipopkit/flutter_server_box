//! Self-contained Linux SMB (Samba) & NFS file-sharing model, parsers,
//! validators, atomic rollback config writers, and active connection readers.
//!
//! Zero host crate dependencies and zero `regex` dependency.

use serde::{Deserialize, Serialize};
use serde_json::Value;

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

pub const SMB_FILE: &str = "/etc/samba/serverbox.conf";
pub const NFS_FILE: &str = "/etc/exports.d/serverbox.exports";
const SMB_INCLUDE: &str = "include = /etc/samba/serverbox.conf";

pub const EXIT_NOT_A_FOLDER: i32 = 3;
pub const EXIT_REFUSED: i32 = 4;

/// Non-root probe: OS, tools, active services, SMB/NFS configs, regular accounts, and mounted folders.
pub const READ_COMMAND: &str = r####"echo '### os'; uname -s 2>/dev/null
echo '### tools'; for t in smbd testparm smbpasswd exportfs; do command -v $t >/dev/null 2>&1 && echo $t; done
echo '### active'; for s in smbd smb nfs-server nfs-kernel-server; do [ "$(systemctl is-active $s 2>/dev/null)" = active ] && echo $s; done
echo '### smb'; command -v testparm >/dev/null 2>&1 && testparm -s 2>/dev/null
echo '### smbManaged'; cat /etc/samba/serverbox.conf 2>/dev/null
echo '### nfs'; cat /etc/exports 2>/dev/null; for f in /etc/exports.d/*.exports; do [ "$f" = /etc/exports.d/serverbox.exports ] || cat "$f" 2>/dev/null; done
echo '### nfsManaged'; cat /etc/exports.d/serverbox.exports 2>/dev/null
echo '### uidMin'; awk '$1 == "UID_MIN" { print $2; found=1; exit } END { if (!found) print 1000 }' /etc/login.defs 2>/dev/null || echo 1000
echo '### passwd'; if command -v getent >/dev/null 2>&1; then getent passwd; elif [ -r /etc/passwd ]; then cat /etc/passwd; fi
echo '### mounts'; lsblk -J -b -o MOUNTPOINTS 2>/dev/null
true"####;

/// Root connection probe: `smbstatus -j` + `ss` established NFS connections.
pub const CONNECTIONS_COMMAND: &str = r####"echo '### smb'; command -v smbstatus >/dev/null 2>&1 && smbstatus -j 2>/dev/null
echo '### nfs'; ss -Htn state established '( sport = :2049 )' 2>/dev/null
true"####;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SmbShare {
    pub name: String,
    pub path: String,
    #[serde(default)]
    pub comment: Option<String>,
    #[serde(default)]
    pub read_only: bool,
    #[serde(default)]
    pub guest: bool,
    #[serde(default)]
    pub users: Vec<String>,
    #[serde(default)]
    pub time_machine: bool,
    #[serde(default)]
    pub recycle: bool,
    #[serde(default)]
    pub managed: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct NfsExport {
    pub path: String,
    pub clients: Vec<NfsClient>,
    #[serde(default)]
    pub managed: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct NfsClient {
    pub host: String,
    #[serde(default)]
    pub read_only: bool,
    #[serde(default = "root_squash")]
    pub squash: String,
    #[serde(default)]
    pub options: Vec<String>,
}

fn root_squash() -> String {
    "root".into()
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Shares {
    pub tools: Vec<String>,
    pub smb_active: bool,
    pub nfs_active: bool,
    pub smb: Vec<SmbShare>,
    pub nfs: Vec<NfsExport>,
    #[serde(default)]
    pub accounts: Vec<String>,
    #[serde(default)]
    pub folders: Vec<String>,
}

impl Shares {
    pub fn has_tool(&self, tool: &str) -> bool {
        self.tools.iter().any(|t| t == tool)
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ProbeOutcome {
    Ready(Shares),
    UnsupportedOs(String),
}

const SYSTEM_DIRS: &[&str] = &[
    "/", "/bin", "/boot", "/dev", "/etc", "/home", "/lib", "/lib32", "/lib64", "/opt", "/proc",
    "/root", "/run", "/sbin", "/srv", "/sys", "/tmp", "/usr", "/var",
];
const SYSTEM_TREES: &[&str] = &[
    "/bin/", "/boot/", "/dev/", "/etc/", "/lib/", "/lib32/", "/lib64/", "/proc/", "/run/",
    "/sbin/", "/sys/", "/usr/",
];

fn collect_mounted_folders(v: &Value, out: &mut Vec<String>) {
    let mut mounts: Vec<&str> = Vec::new();
    match &v["mountpoints"] {
        Value::Array(items) => {
            mounts.extend(items.iter().filter_map(Value::as_str).map(str::trim));
        }
        _ => {
            if let Some(m) = v["mountpoint"].as_str().map(str::trim) {
                mounts.push(m);
            }
        }
    }
    for m in mounts {
        if !m.starts_with('/') {
            continue;
        }
        let trimmed = m.trim_end_matches('/');
        let system = trimmed.is_empty()
            || SYSTEM_DIRS.contains(&trimmed)
            || (SYSTEM_TREES.iter().any(|t| trimmed.starts_with(t))
                && !trimmed.starts_with("/run/media/"));
        if !system && !out.iter().any(|x| x == m) {
            out.push(m.to_string());
        }
    }
    if let Some(children) = v["children"].as_array() {
        for c in children {
            collect_mounted_folders(c, out);
        }
    }
}

pub fn parse_probe(stdout: &str) -> ProbeOutcome {
    let normalized = stdout.replace("\r\n", "\n");
    let mut sections: Vec<(&str, String)> = Vec::new();
    for line in normalized.lines() {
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

    let active: Vec<&str> = section("active").lines().map(str::trim).collect();
    let managed_smb: Vec<String> = parse_smb(section("smbManaged"))
        .into_iter()
        .map(|s| s.name)
        .collect();
    let mut smb = parse_smb(section("smb"));
    for s in &mut smb {
        s.managed = managed_smb.iter().any(|m| m.eq_ignore_ascii_case(&s.name));
    }
    let mut nfs = parse_exports(section("nfs"));
    nfs.extend(
        parse_exports(section("nfsManaged"))
            .into_iter()
            .map(|e| NfsExport { managed: true, ..e }),
    );

    let uid_min: u32 = section("uidMin")
        .lines()
        .next()
        .and_then(|s| s.trim().parse().ok())
        .unwrap_or(1000);
    let mut accounts: Vec<String> = section("passwd")
        .lines()
        .filter_map(|line| {
            let mut parts = line.trim().split(':');
            let name = parts.next()?.trim();
            let _pw = parts.next()?;
            let uid = parts.next()?.parse::<u32>().ok()?;
            (!name.is_empty()
                && uid >= uid_min
                && uid != 0
                && name != "root"
                && name != "nobody")
                .then(|| name.to_string())
        })
        .collect();
    accounts.sort();
    accounts.dedup();

    let mut folders = Vec::new();
    if let Ok(json) = serde_json::from_str::<Value>(section("mounts"))
        && let Some(devs) = json["blockdevices"].as_array()
    {
        for d in devs {
            collect_mounted_folders(d, &mut folders);
        }
    }

    ProbeOutcome::Ready(Shares {
        tools: section("tools")
            .lines()
            .map(str::trim)
            .filter(|l| !l.is_empty())
            .map(String::from)
            .collect(),
        smb_active: active.iter().any(|s| matches!(*s, "smbd" | "smb")),
        nfs_active: active
            .iter()
            .any(|s| matches!(*s, "nfs-server" | "nfs-kernel-server")),
        smb,
        nfs,
        accounts,
        folders,
    })
}

pub fn parse_smb(text: &str) -> Vec<SmbShare> {
    let mut out: Vec<SmbShare> = Vec::new();
    let mut current: Option<SmbShare> = None;
    for raw in text.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') || line.starts_with(';') {
            continue;
        }
        if let Some(name) = line.strip_prefix('[').and_then(|l| l.strip_suffix(']')) {
            out.extend(current.take());
            let reserved = ["global", "homes", "printers", "print$"]
                .iter()
                .any(|r| name.eq_ignore_ascii_case(r));
            current = (!reserved).then(|| SmbShare {
                name: name.to_string(),
                path: String::new(),
                comment: None,
                read_only: true,
                guest: false,
                users: Vec::new(),
                time_machine: false,
                recycle: false,
                managed: false,
            });
            continue;
        }
        let (Some(share), Some((key, value))) = (current.as_mut(), line.split_once('=')) else {
            continue;
        };
        let key = key.trim().to_ascii_lowercase().replace(' ', "");
        let value = value.trim();
        let yes = matches!(value.to_ascii_lowercase().as_str(), "yes" | "true" | "1");
        match key.as_str() {
            "path" => share.path = value.to_string(),
            "comment" => share.comment = Some(value.to_string()).filter(|c| !c.is_empty()),
            "readonly" => share.read_only = yes,
            "writeable" | "writable" => share.read_only = !yes,
            "guestok" | "public" => share.guest = yes,
            "validusers" => {
                share.users = value
                    .split([',', ' '])
                    .filter(|u| !u.is_empty())
                    .map(String::from)
                    .collect()
            }
            "fruit:timemachine" => share.time_machine = yes,
            "vfsobjects" => share.recycle = value.split_whitespace().any(|o| o == "recycle"),
            _ => {}
        }
    }
    out.extend(current);
    out
}

pub fn parse_exports(text: &str) -> Vec<NfsExport> {
    let joined = text.replace("\\\n", " ");
    let mut out = Vec::new();
    for raw in joined.lines() {
        let line = raw.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        let (path, rest) = if let Some(quoted) = line.strip_prefix('"') {
            match quoted.split_once('"') {
                Some((p, rest)) => (p.to_string(), rest),
                None => continue,
            }
        } else {
            match line.split_once(char::is_whitespace) {
                Some((p, rest)) => (p.to_string(), rest),
                None => (line.to_string(), ""),
            }
        };
        let clients = rest
            .split_whitespace()
            .map(|c| {
                let (host, opts) = match c.split_once('(') {
                    Some((h, o)) => (h, o.trim_end_matches(')')),
                    None => (c, ""),
                };
                let mut client = NfsClient {
                    host: if host.is_empty() {
                        "*".into()
                    } else {
                        host.into()
                    },
                    read_only: true,
                    squash: root_squash(),
                    options: Vec::new(),
                };
                for o in opts.split(',').filter(|o| !o.is_empty()) {
                    match o {
                        "rw" => client.read_only = false,
                        "ro" => client.read_only = true,
                        "root_squash" => client.squash = "root".into(),
                        "all_squash" => client.squash = "all".into(),
                        "no_root_squash" => client.squash = "none".into(),
                        "sync" | "no_subtree_check" => {}
                        other => client.options.push(other.into()),
                    }
                }
                client
            })
            .collect();
        out.push(NfsExport {
            path,
            clients,
            managed: false,
        });
    }
    out
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Connections {
    pub smb: Vec<SmbConnection>,
    pub nfs: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SmbConnection {
    pub share: String,
    pub user: Option<String>,
    pub machine: String,
    pub since: Option<String>,
}

pub fn parse_connections(stdout: &str) -> Connections {
    let (smb, nfs) = match stdout.split_once("### nfs") {
        Some((smb, nfs)) => (smb.trim_start_matches("### smb").trim(), nfs),
        None => (stdout.trim_start_matches("### smb").trim(), ""),
    };
    let mut out = Connections::default();
    if let Ok(v) = serde_json::from_str::<Value>(smb) {
        let sessions = v["sessions"].as_object();
        for tcon in v["tcons"].as_object().into_iter().flat_map(|t| t.values()) {
            let Some(share) = tcon["service"].as_str() else {
                continue;
            };
            if share.eq_ignore_ascii_case("IPC$") {
                continue;
            }
            let session = tcon["session_id"]
                .as_str()
                .and_then(|id| sessions?.get(id));
            out.smb.push(SmbConnection {
                share: share.to_string(),
                user: session
                    .and_then(|s| s["username"].as_str())
                    .map(String::from),
                machine: tcon["machine"]
                    .as_str()
                    .or_else(|| session.and_then(|s| s["remote_machine"].as_str()))
                    .unwrap_or("")
                    .to_string(),
                since: tcon["connected_at"].as_str().map(String::from),
            });
        }
    }
    for line in nfs.lines() {
        let Some(peer) = line.split_whitespace().last() else {
            continue;
        };
        let host = peer
            .rsplit_once(':')
            .map_or(peer, |(h, _)| h)
            .trim_matches(['[', ']']);
        if !host.is_empty() && !out.nfs.iter().any(|h| h == host) {
            out.nfs.push(host.to_string());
        }
    }
    out
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ShareError {
    InvalidName,
    InvalidPath,
    InvalidComment,
    InvalidUser,
    InvalidClient,
    InvalidSquash,
    Duplicate,
    InvalidPassword,
}

impl ShareError {
    pub fn message(self) -> &'static str {
        match self {
            Self::InvalidName => {
                "Invalid share name (1–32 ASCII letters, digits, '_', '.', '-'; cannot be global/homes/printers/ipc$)"
            }
            Self::InvalidPath => {
                "Invalid folder path (must be an absolute non-root path without '..' or quotes)"
            }
            Self::InvalidComment => "Invalid description (max 128 single-line characters)",
            Self::InvalidUser => "Invalid Linux username",
            Self::InvalidClient => "Invalid NFS client specification",
            Self::InvalidSquash => "Invalid NFS squash mode (root, all, or none)",
            Self::Duplicate => "Duplicate share name or export path",
            Self::InvalidPassword => "Invalid Samba password (1–256 single-line characters)",
        }
    }
}

fn plain(value: &str) -> bool {
    !value.chars().any(char::is_control)
}

fn path_ok(path: &str) -> Result<(), ShareError> {
    let ok = path.starts_with('/')
        && path.len() > 1
        && path.len() <= 4096
        && plain(path)
        && !path.contains(['"', '\\'])
        && !path.split('/').any(|p| p == "..");
    if ok {
        Ok(())
    } else {
        Err(ShareError::InvalidPath)
    }
}

pub fn user_ok(user: &str) -> bool {
    let Some((&first, rest)) = user.as_bytes().split_first() else {
        return false;
    };
    (first.is_ascii_lowercase() || first == b'_')
        && rest.iter().all(|&b| {
            b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'_' | b'.' | b'-')
        })
}

pub fn render_smb(shares: &[SmbShare]) -> Result<String, ShareError> {
    let mut seen: Vec<String> = Vec::new();
    let mut out =
        String::from("# Shares made in ServerBox. Rewritten by it: changes here are lost.\n");
    for s in shares {
        let name_ok = (1..=32).contains(&s.name.len())
            && s.name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"_.-".contains(&b))
            && !["global", "homes", "printers", "ipc$"]
                .iter()
                .any(|r| s.name.eq_ignore_ascii_case(r));
        if !name_ok {
            return Err(ShareError::InvalidName);
        }
        if seen.iter().any(|n| n.eq_ignore_ascii_case(&s.name)) {
            return Err(ShareError::Duplicate);
        }
        seen.push(s.name.clone());
        path_ok(&s.path)?;
        if s.comment
            .as_ref()
            .is_some_and(|c| c.len() > 128 || !plain(c) || c.contains('\\'))
        {
            return Err(ShareError::InvalidComment);
        }
        if !s.users.iter().all(|u| user_ok(u)) {
            return Err(ShareError::InvalidUser);
        }
        out.push_str(&format!("\n[{}]\n   path = {}\n", s.name, s.path));
        if let Some(c) = s.comment.as_deref().filter(|c| !c.trim().is_empty()) {
            out.push_str(&format!("   comment = {}\n", c.trim()));
        }
        out.push_str(&format!(
            "   read only = {}\n",
            if s.read_only { "yes" } else { "no" }
        ));
        out.push_str(&format!(
            "   guest ok = {}\n",
            if s.guest { "yes" } else { "no" }
        ));
        if !s.users.is_empty() {
            out.push_str(&format!("   valid users = {}\n", s.users.join(" ")));
        }
        let mut vfs = Vec::new();
        if s.time_machine {
            vfs.extend(["catia", "fruit", "streams_xattr"]);
        }
        if s.recycle {
            vfs.push("recycle");
        }
        if !vfs.is_empty() {
            out.push_str(&format!("   vfs objects = {}\n", vfs.join(" ")));
        }
        if s.time_machine {
            out.push_str("   fruit:time machine = yes\n   fruit:metadata = stream\n");
        }
        if s.recycle {
            out.push_str(
                "   recycle:repository = .recycle\n   recycle:keeptree = yes\n   recycle:versions = yes\n",
            );
        }
        out.push_str("   browseable = yes\n");
    }
    Ok(out)
}

pub fn render_nfs(exports: &[NfsExport]) -> Result<String, ShareError> {
    let mut out =
        String::from("# Exports made in ServerBox. Rewritten by it: changes here are lost.\n");
    let mut seen: Vec<&str> = Vec::new();
    for e in exports {
        path_ok(&e.path)?;
        if seen.contains(&e.path.as_str()) {
            return Err(ShareError::Duplicate);
        }
        seen.push(&e.path);
        if e.clients.is_empty() {
            return Err(ShareError::InvalidClient);
        }
        let mut line = format!("\"{}\"", e.path);
        for c in &e.clients {
            let host_ok = (1..=253).contains(&c.host.len())
                && c.host
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b".-*:/_[]".contains(&b));
            if !host_ok {
                return Err(ShareError::InvalidClient);
            }
            let squash = match c.squash.as_str() {
                "root" => "root_squash",
                "all" => "all_squash",
                "none" => "no_root_squash",
                _ => return Err(ShareError::InvalidSquash),
            };
            line.push_str(&format!(
                " {}({},sync,no_subtree_check,{squash})",
                c.host,
                if c.read_only { "ro" } else { "rw" }
            ));
        }
        out.push_str(&line);
        out.push('\n');
    }
    Ok(out)
}

fn folders_check(paths: &[&str]) -> String {
    if paths.is_empty() {
        return String::new();
    }
    let list: Vec<String> = paths.iter().map(|p| q(p)).collect();
    format!(
        "for p in {}; do [ -d \"$p\" ] || {{ echo \"$p\" >&2; exit {EXIT_NOT_A_FOLDER}; }}; done\n",
        list.join(" ")
    )
}

fn replace_file_script(file: &str, content: &str, check: &str, tag: &str, refused: i32) -> String {
    format!(
        "set -e; f={f}; mkdir -p \"$(dirname \"$f\")\"; [ -f \"$f\" ] && cp \"$f\" \"$f.sbm-bak\" || rm -f \"$f.sbm-bak\"; \
         cat > \"$f.new\" <<'{tag}'\n{content}{tag}\n\
         chmod 644 \"$f.new\"; mv \"$f.new\" \"$f\"; \
         if ! {{ {check}; }}; then if [ -f \"$f.sbm-bak\" ]; then mv \"$f.sbm-bak\" \"$f\"; else rm -f \"$f\"; fi; echo 'the new configuration was refused; the previous one is back' >&2; exit {refused}; fi",
        f = q(file)
    )
}

pub fn smb_script(shares: &[SmbShare]) -> Result<String, ShareError> {
    let content = render_smb(shares)?;
    let check = "testparm -s >/dev/null 2>&1";
    let paths: Vec<&str> = shares.iter().map(|s| s.path.as_str()).collect();
    Ok(format!(
        "{}set -e; f={f}; conf=/etc/samba/smb.conf; \
         mkdir -p -- \"$(dirname -- \"$f\")\"; \
         [ -f \"$f\" ] && cp -- \"$f\" \"$f.sbm-bak\" || rm -f -- \"$f.sbm-bak\"; \
         rm -f -- \"$conf.sbm-bak\"; \
         added_inc=0; \
         if ! grep -qxF '{SMB_INCLUDE}' \"$conf\" 2>/dev/null; then \
           [ -f \"$conf\" ] && cp -- \"$conf\" \"$conf.sbm-bak\"; \
           printf '\\n# ServerBox shares (%s)\\n{SMB_INCLUDE}\\n' {SMB_FILE} >> \"$conf\"; \
           added_inc=1; \
         fi; \
         cat > \"$f.new\" <<'SrvBoxShares'\n{content}SrvBoxShares\n\
         chmod 644 -- \"$f.new\"; mv -- \"$f.new\" \"$f\"; \
         if ! {{ {check}; }}; then \
           if [ -f \"$f.sbm-bak\" ]; then mv -- \"$f.sbm-bak\" \"$f\"; else rm -f -- \"$f\"; fi; \
           if [ \"$added_inc\" = 1 ] && [ -f \"$conf.sbm-bak\" ]; then mv -- \"$conf.sbm-bak\" \"$conf\"; fi; \
           echo 'the new configuration was refused; the previous one is back' >&2; exit {EXIT_REFUSED}; \
         fi; \
         rm -f -- \"$f.sbm-bak\" \"$conf.sbm-bak\"; \
         for s in smbd smb; do systemctl list-unit-files \"$s.service\" >/dev/null 2>&1 || continue; \
         if systemctl is-active -q \"$s\"; then systemctl reload \"$s\" || systemctl restart \"$s\"; else systemctl enable --now \"$s\"; fi; break; done",
        folders_check(&paths),
        f = q(SMB_FILE),
    ))
}

pub fn nfs_script(exports: &[NfsExport]) -> Result<String, ShareError> {
    let content = render_nfs(exports)?;
    let paths: Vec<&str> = exports.iter().map(|e| e.path.as_str()).collect();
    Ok(format!(
        "{}for s in nfs-server nfs-kernel-server; do systemctl list-unit-files \"$s.service\" >/dev/null 2>&1 || continue; \
         systemctl is-active -q \"$s\" || systemctl enable --now \"$s\"; break; done\n{}",
        folders_check(&paths),
        replace_file_script(NFS_FILE, &content, "exportfs -ra", "SrvBoxShares", EXIT_REFUSED)
    ))
}

pub fn smb_password_script(user: &str, password: &str) -> Result<String, ShareError> {
    if !user_ok(user) {
        return Err(ShareError::InvalidUser);
    }
    if password.is_empty()
        || password.len() > 256
        || !plain(password)
        || password == "SrvBoxSmbPassword"
    {
        return Err(ShareError::InvalidPassword);
    }
    Ok(format!(
        "set -e; id -u {u} >/dev/null; smbpasswd -s -a {u} <<'SrvBoxSmbPassword'\n{password}\n{password}\nSrvBoxSmbPassword",
        u = q(user)
    ))
}

pub fn install_script(nfs: bool) -> String {
    let (apt, dnf, apk) = if nfs {
        ("nfs-kernel-server", "nfs-utils", "nfs-utils")
    } else {
        ("samba", "samba", "samba")
    };
    format!(
        "if command -v apt-get >/dev/null; then DEBIAN_FRONTEND=noninteractive apt-get install -y {apt}; \
         elif command -v dnf >/dev/null; then dnf install -y {dnf}; \
         elif command -v apk >/dev/null; then apk add {apk}; \
         else echo 'no package manager this knows (apt, dnf, apk)' >&2; exit 1; fi"
    )
}

/// Parses comma/whitespace-separated client specs like `192.168.1.0/24(rw,root) *(ro,all)`
/// or plain hosts like `192.168.1.0/24` (defaulting to the form's read_only & squash).
pub fn parse_client_input(input: &str, default_ro: bool, default_squash: &str) -> Vec<NfsClient> {
    let mut out = Vec::new();
    for tok in input.split_whitespace() {
        let tok = tok.trim_end_matches(',');
        if tok.is_empty() {
            continue;
        }
        if let Some((host, opts_raw)) = tok.split_once('(') {
            let opts = opts_raw.trim_end_matches(')');
            let mut ro = default_ro;
            let mut squash = default_squash.to_string();
            for o in opts.split(',').filter(|s| !s.is_empty()) {
                match o {
                    "ro" => ro = true,
                    "rw" => ro = false,
                    "root" | "root_squash" => squash = "root".into(),
                    "all" | "all_squash" => squash = "all".into(),
                    "none" | "no_root_squash" => squash = "none".into(),
                    _ => {}
                }
            }
            out.push(NfsClient {
                host: host.to_string(),
                read_only: ro,
                squash,
                options: Vec::new(),
            });
        } else {
            out.push(NfsClient {
                host: tok.to_string(),
                read_only: default_ro,
                squash: default_squash.to_string(),
                options: Vec::new(),
            });
        }
    }
    out
}

pub fn format_clients_for_input(clients: &[NfsClient]) -> String {
    clients
        .iter()
        .map(|c| {
            format!(
                "{}({},{})",
                c.host,
                if c.read_only { "ro" } else { "rw" },
                c.squash
            )
        })
        .collect::<Vec<_>>()
        .join(" ")
}

#[cfg(test)]
mod tests {
    use super::*;

    const READ: &str = "### os\nLinux\n### tools\nsmbd\ntestparm\nexportfs\n### active\nsmbd\n### smb\n\
# Global parameters\n[global]\n\tserver role = standalone server\n\n[homes]\n\tread only = No\n\n\
[media]\n\tcomment = Films\n\tpath = /srv/media\n\tguest ok = Yes\n\n[backup]\n\tpath = /mnt/backup\n\tread only = No\n\tvalid users = alice bob\n\
### smbManaged\n[backup]\n   path = /mnt/backup\n\
### nfs\n# /etc/exports\n/srv/media 192.168.1.0/24(ro,sync,no_subtree_check) \\\n    10.0.0.5(rw,no_root_squash,insecure)\n\
### nfsManaged\n\"/mnt/backup\" *(rw,sync,no_subtree_check,all_squash)\n\
### uidMin\n1000\n### passwd\nroot:x:0:0::/root:/bin/bash\nalice:x:1000:1000::/home/alice:/bin/bash\nnobody:x:65534:65534::/:/usr/sbin/nologin\n\
### mounts\n{\"blockdevices\":[{\"mountpoints\":[\"/\",\"/mnt/backup\"]}]}\n";

    #[test]
    fn probe_reads_shares_accounts_and_folders() {
        let ProbeOutcome::Ready(s) = parse_probe(READ) else {
            panic!("expected ready");
        };
        assert_eq!(s.tools, ["smbd", "testparm", "exportfs"]);
        assert!(s.smb_active && !s.nfs_active);
        assert_eq!(s.smb.len(), 2);
        assert!(!s.smb[0].managed && s.smb[1].managed);
        assert_eq!(s.nfs.len(), 2);
        assert!(!s.nfs[0].managed && s.nfs[1].managed);
        assert_eq!(s.accounts, ["alice"]);
        assert_eq!(s.folders, ["/mnt/backup"]);
    }

    #[test]
    fn connections_and_scripts_validate_safely() {
        let out = "### smb\n{\"sessions\": {\"3\": {\"session_id\": \"3\", \"username\": \"alice\", \"remote_machine\": \"10.0.0.9\"}},\n \"tcons\": {\"1\": {\"service\": \"media\", \"session_id\": \"3\", \"machine\": \"10.0.0.9\", \"connected_at\": \"2026-10-11T10:00:00+0000\"}, \"2\": {\"service\": \"IPC$\", \"session_id\": \"3\", \"machine\": \"10.0.0.9\"}}}\n### nfs\n0 0 10.0.0.5:2049 10.0.0.7:876\n0 0 [fd00::5]:2049 [fd00::8]:900\n";
        let c = parse_connections(out);
        assert_eq!(c.smb.len(), 1);
        assert_eq!(c.nfs, ["10.0.0.7", "fd00::8"]);

        let s = SmbShare {
            name: "photos".into(),
            path: "/mnt/photos".into(),
            comment: Some("Family".into()),
            read_only: false,
            guest: false,
            users: vec!["alice".into()],
            time_machine: true,
            recycle: true,
            managed: true,
        };
        let script = smb_script(&[s]).unwrap();
        assert!(script.contains("testparm -s"));
        assert!(script.contains("fruit:time machine = yes"));
        assert!(script.contains("recycle:repository = .recycle"));
        assert_eq!(
            smb_password_script("alice", "SrvBoxSmbPassword"),
            Err(ShareError::InvalidPassword)
        );
        assert!(smb_password_script("alice", "s3cret").is_ok());
    }
}
