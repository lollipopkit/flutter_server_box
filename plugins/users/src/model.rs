//! Pure-Rust Linux users & groups parser, validator, and command builder.
//!
//! Zero host crate dependencies (`sbm_parser` is NOT imported) and zero regex
//! crate overhead so the compiled `wasm32-wasip2` module stays tiny.

use std::collections::{HashMap, HashSet};

use serde::{Deserialize, Serialize};

pub const UNSUPPORTED_OS_MARKER: &str = "SrvBoxUsers.UnsupportedOS";
pub const CURRENT_MARKER: &str = "SrvBoxUsers.Current\t";
pub const UID_MIN_MARKER: &str = "SrvBoxUsers.UidMin\t";
pub const GID_MIN_MARKER: &str = "SrvBoxUsers.GidMin\t";
pub const PASSWD_MARKER: &str = "SrvBoxUsers.Passwd";
pub const GROUP_MARKER: &str = "SrvBoxUsers.Group";
pub const LOCAL_GROUP_MARKER: &str = "SrvBoxUsers.LocalGroup";

pub const DETAIL_SHADOW_MARKER: &str = "SrvBoxUserDetail.Shadow";
pub const DETAIL_STATUS_MARKER: &str = "SrvBoxUserDetail.Status";
pub const DETAIL_KEYS_MARKER: &str = "SrvBoxUserDetail.Keys";
pub const DETAIL_SUDO_MARKER: &str = "SrvBoxUserDetail.Sudo";
pub const DETAIL_KEYS_READ_MARKER: &str = "SrvBoxUserDetail.KeysRead";

/// Quote-aware extraction of the SSH key-type token from each `authorized_keys`
/// line, skipping `#` comments and any leading options field (including quoted
/// spaces such as `command="echo ssh-rsa"`).
const KEY_TYPE_FILTER: &str = concat!(
    r#"awk '!/^[[:space:]]*(#|$)/ { "#,
    r#"s = $0; sub(/^[[:space:]]+/, "", s); "#,
    r#"split(s, f, /[[:space:]]+/); "#,
    r#"if (f[1] ~ /^(ssh-|ecdsa-|sk-)/) { print f[1]; next } "#,
    r#"inq = 0; esc = 0; pos = 0; len = length(s); "#,
    r#"for (i = 1; i <= len; i++) { "#,
    r#"c = substr(s, i, 1); "#,
    r#"if (esc) { esc = 0; continue } "#,
    r#"if (inq && c == "\\") { esc = 1; continue } "#,
    r#"if (c == "\"") { inq = !inq; continue } "#,
    r#"if (!inq && (c == " " || c == "\t")) { pos = i; break } "#,
    r#"} "#,
    r#"if (pos > 0) { "#,
    r#"rest = substr(s, pos + 1); sub(/^[[:space:]]+/, "", rest); "#,
    r#"split(rest, g, /[[:space:]]+/); "#,
    r#"if (g[1] ~ /^(ssh-|ecdsa-|sk-)/) print g[1]; "#,
    r#"} }'"#,
);

const ADMIN_GROUPS: &[&str] = &["sudo", "wheel", "admin"];

/// Reads OS check, current account, UID/GID thresholds, passwd, and group catalogs.
pub const LIST_SCRIPT: &str = r#"set -e
if [ "$(uname -s)" != "Linux" ]; then
  printf 'SrvBoxUsers.UnsupportedOS\n'
  exit 0
fi
printf 'SrvBoxUsers.Current\t'
id -un
printf 'SrvBoxUsers.UidMin\t'
awk '$1 == "UID_MIN" { print $2; found=1; exit } END { if (!found) print 1000 }' /etc/login.defs 2>/dev/null || printf '1000\n'
printf 'SrvBoxUsers.GidMin\t'
awk '$1 == "GID_MIN" { print $2; found=1; exit } END { if (!found) print 1000 }' /etc/login.defs 2>/dev/null || printf '1000\n'
printf 'SrvBoxUsers.Passwd\n'
if command -v getent >/dev/null 2>&1; then
  getent passwd
else
  cat /etc/passwd
fi
printf 'SrvBoxUsers.Group\n'
if command -v getent >/dev/null 2>&1; then
  getent group
elif [ -r /etc/group ]; then
  cat /etc/group
fi
printf 'SrvBoxUsers.LocalGroup\n'
if [ -r /etc/group ]; then
  cat /etc/group
fi
"#;

pub fn single_quote(s: &str) -> String {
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

pub fn normalize_newlines(s: &str) -> String {
    s.replace("\r\n", "\n").replace('\r', "\n")
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SystemUser {
    pub name: String,
    pub uid: u32,
    pub gid: u32,
    pub comment: String,
    pub home: String,
    pub shell: String,
    pub primary_group: Option<String>,
    pub supplementary_groups: Vec<String>,
}

impl SystemUser {
    pub fn is_root(&self) -> bool {
        self.uid == 0
    }

    pub fn is_admin(&self) -> bool {
        self.is_root()
            || self.primary_group.as_deref().is_some_and(|g| ADMIN_GROUPS.contains(&g))
            || self.supplementary_groups.iter().any(|g| ADMIN_GROUPS.contains(&g.as_str()))
    }

    pub fn delete_refusal(&self, current: Option<&str>) -> Option<UserError> {
        if self.is_root() || self.name == "root" {
            return Some(UserError::RootNotDeletable);
        }
        if current == Some(self.name.as_str()) {
            return Some(UserError::CurrentUserNotDeletable);
        }
        if !valid_name(&self.name) {
            return Some(UserError::InvalidName);
        }
        None
    }

    pub fn is_system(&self, uid_min: u32) -> bool {
        self.uid < uid_min
    }

    pub fn login_disabled(&self) -> bool {
        let executable = self.shell.rsplit('/').next().unwrap_or_default().to_ascii_lowercase();
        executable == "false" || executable == "nologin"
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SystemGroup {
    pub name: String,
    pub gid: u32,
    pub members: Vec<String>,
    pub primary_members: Vec<String>,
    pub local: bool,
}

impl SystemGroup {
    pub fn is_root(&self) -> bool {
        self.gid == 0 || self.name == "root"
    }

    pub fn delete_refusal(&self) -> Option<UserError> {
        if self.is_root() {
            return Some(UserError::RootGroupNotDeletable);
        }
        if !self.local {
            return Some(UserError::GroupNotLocal);
        }
        if !valid_name(&self.name) {
            return Some(UserError::InvalidName);
        }
        if !self.primary_members.is_empty() {
            return Some(UserError::GroupInUse);
        }
        None
    }

    pub fn is_system(&self, gid_min: u32) -> bool {
        self.gid < gid_min
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UserCatalog {
    pub current_user: String,
    pub uid_min: u32,
    pub gid_min: u32,
    pub users: Vec<SystemUser>,
    pub groups: Vec<SystemGroup>,
}

impl UserCatalog {
    pub fn find(&self, name: &str) -> Option<&SystemUser> {
        self.users.iter().find(|user| user.name == name)
    }

    pub fn find_group(&self, name: &str) -> Option<&SystemGroup> {
        self.groups.iter().find(|group| group.name == name)
    }

    pub fn account_names(&self) -> Vec<String> {
        self.users.iter().map(|user| user.name.clone()).collect()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PasswordState {
    Set,
    Locked,
    None,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UserDetail {
    pub password_state: Option<PasswordState>,
    pub password_changed_days: Option<i64>,
    pub expires_days: Option<i64>,
    pub never_expires: bool,
    pub ssh_key_count: Option<usize>,
    pub ssh_key_types: Option<Vec<String>>,
    pub sudo_rule: Option<String>,
}

impl UserDetail {
    pub fn is_empty(&self) -> bool {
        self.password_state.is_none()
            && self.password_changed_days.is_none()
            && self.expires_days.is_none()
            && !self.never_expires
            && self.ssh_key_count.is_none()
            && self.ssh_key_types.is_none()
            && self.sudo_rule.is_none()
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UserDraft {
    pub name: String,
    #[serde(default)]
    pub comment: String,
    #[serde(default)]
    pub home: String,
    #[serde(default)]
    pub shell: String,
    #[serde(default)]
    pub primary_group: String,
    #[serde(default)]
    pub supplementary_groups: Vec<String>,
    #[serde(default)]
    pub create_home: bool,
    #[serde(default)]
    pub move_home: bool,
    #[serde(default)]
    pub system: bool,
    #[serde(default)]
    pub password: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GroupDraft {
    pub name: String,
    #[serde(default)]
    pub members: Vec<String>,
    #[serde(default)]
    pub system: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum UserError {
    UnsupportedOs,
    InvalidName,
    LineBreak,
    InvalidPrimaryGroup,
    InvalidSupplementaryGroup,
    PasswordLineBreak,
    Renaming,
    RootNotDeletable,
    CurrentUserNotDeletable,
    CurrentUserUnknown,
    UnknownMember,
    RootGroupNotDeletable,
    GroupInUse,
    GroupNotLocal,
}

impl UserError {
    pub fn message(self) -> &'static str {
        match self {
            Self::UnsupportedOs => "Linux account management is only supported on Linux hosts.",
            Self::InvalidName => "Name must start with a lowercase letter or underscore and use only a-z, 0-9, _, ., - (optional trailing $).",
            Self::LineBreak => "Field values cannot contain line breaks.",
            Self::InvalidPrimaryGroup => "Primary group name is invalid.",
            Self::InvalidSupplementaryGroup => "One or more supplementary group names are invalid.",
            Self::PasswordLineBreak => "Password cannot contain line breaks.",
            Self::Renaming => "Renaming existing accounts or groups is not supported.",
            Self::RootNotDeletable => "The root account cannot be deleted.",
            Self::CurrentUserNotDeletable => "Cannot delete the currently connected user account.",
            Self::CurrentUserUnknown => "Could not determine the current user on this host.",
            Self::UnknownMember => "One or more added group members do not exist on this host.",
            Self::RootGroupNotDeletable => "The root group cannot be deleted.",
            Self::GroupInUse => "Cannot delete a group that is still an account's primary group.",
            Self::GroupNotLocal => "Only local /etc/group entries can be edited or deleted.",
        }
    }
}

/// Strict account/group name validator: `^[a-z_][a-z0-9_.-]*\$?$`.
pub fn valid_name(name: &str) -> bool {
    let bytes = name.as_bytes();
    let Some((&first, rest)) = bytes.split_first() else {
        return false;
    };
    if !(first.is_ascii_lowercase() || first == b'_') {
        return false;
    }
    let body = rest.strip_suffix(b"$").unwrap_or(rest);
    body.iter()
        .all(|&b| b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'_' | b'.' | b'-'))
}

pub fn parse_list(output: &str) -> Result<UserCatalog, UserError> {
    let mut current_user: Option<String> = None;
    let mut uid_min: u32 = 1000;
    let mut gid_min: u32 = 1000;
    let mut passwd: Vec<Vec<&str>> = Vec::new();
    let mut listed_groups: Vec<SystemGroup> = Vec::new();
    let mut local_groups: Vec<SystemGroup> = Vec::new();
    let mut seen_users: HashSet<String> = HashSet::new();
    let mut section = "";

    let normalized = normalize_newlines(output);
    for raw_line in normalized.split('\n') {
        let line = raw_line.trim_end();
        if line == UNSUPPORTED_OS_MARKER {
            return Err(UserError::UnsupportedOs);
        }
        if let Some(rest) = line.strip_prefix(CURRENT_MARKER) {
            current_user = Some(rest.trim().to_string());
            continue;
        }
        if let Some(rest) = line.strip_prefix(UID_MIN_MARKER) {
            uid_min = rest.trim().parse().unwrap_or(1000);
            continue;
        }
        if let Some(rest) = line.strip_prefix(GID_MIN_MARKER) {
            gid_min = rest.trim().parse().unwrap_or(1000);
            continue;
        }
        if line == PASSWD_MARKER {
            section = PASSWD_MARKER;
            continue;
        }
        if line == GROUP_MARKER {
            section = GROUP_MARKER;
            continue;
        }
        if line == LOCAL_GROUP_MARKER {
            section = LOCAL_GROUP_MARKER;
            continue;
        }
        if line.is_empty() {
            continue;
        }

        if section == PASSWD_MARKER {
            let fields: Vec<&str> = line.split(':').collect();
            if fields.len() >= 7
                && fields[2].parse::<u32>().is_ok()
                && fields[3].parse::<u32>().is_ok()
                && seen_users.insert(fields[0].to_string())
            {
                passwd.push(fields);
            }
        } else if let Some(group) = group_record(line) {
            match section {
                GROUP_MARKER => listed_groups.push(group),
                LOCAL_GROUP_MARKER => local_groups.push(SystemGroup { local: true, ..group }),
                _ => {}
            }
        }
    }

    let mut seen_groups: HashSet<String> = HashSet::new();
    let mut groups: Vec<SystemGroup> = local_groups
        .into_iter()
        .chain(listed_groups)
        .filter(|group| seen_groups.insert(group.name.clone()))
        .collect();
    let mut groups_by_gid: HashMap<u32, String> = HashMap::new();
    let mut supplementary: HashMap<String, Vec<String>> = HashMap::new();
    for group in &groups {
        groups_by_gid.insert(group.gid, group.name.clone());
        for member in &group.members {
            supplementary.entry(member.clone()).or_default().push(group.name.clone());
        }
    }

    let Some(current_user) = current_user.filter(|name| !name.is_empty()) else {
        return Err(UserError::CurrentUserUnknown);
    };

    let mut users: Vec<SystemUser> = passwd
        .into_iter()
        .map(|fields| {
            let gid = fields[3].parse::<u32>().unwrap_or(0);
            let primary_group = groups_by_gid.get(&gid).cloned();
            let mut extra = supplementary.get(fields[0]).cloned().unwrap_or_default();
            if let Some(primary) = &primary_group
                && let Some(index) = extra.iter().position(|group| group == primary)
            {
                extra.remove(index);
            }
            extra.sort();
            SystemUser {
                name: fields[0].to_string(),
                uid: fields[2].parse().unwrap_or(0),
                gid,
                comment: fields[4].to_string(),
                home: fields[5].to_string(),
                shell: fields[6].to_string(),
                primary_group,
                supplementary_groups: extra,
            }
        })
        .collect();
    users.sort_by(|a, b| a.uid.cmp(&b.uid).then_with(|| a.name.cmp(&b.name)));
    for group in &mut groups {
        group.primary_members = users
            .iter()
            .filter(|user| user.gid == group.gid)
            .map(|user| user.name.clone())
            .collect();
        group.primary_members.sort();
    }
    groups.sort_by(|a, b| a.gid.cmp(&b.gid).then_with(|| a.name.cmp(&b.name)));

    Ok(UserCatalog { current_user, uid_min, gid_min, users, groups })
}

fn group_record(line: &str) -> Option<SystemGroup> {
    let fields: Vec<&str> = line.split(':').collect();
    if fields.len() < 4 {
        return None;
    }
    let gid = fields[2].parse::<u32>().ok()?;
    let mut members: Vec<String> = fields[3]
        .split(',')
        .map(str::trim)
        .filter(|name| !name.is_empty())
        .map(str::to_string)
        .collect();
    members.sort();
    members.dedup();
    Some(SystemGroup {
        name: fields[0].to_string(),
        gid,
        members,
        primary_members: Vec::new(),
        local: false,
    })
}

pub fn detail_script(user: &SystemUser) -> Result<String, UserError> {
    if !valid_name(&user.name) {
        return Err(UserError::InvalidName);
    }
    let name = single_quote(&user.name);
    let keys = single_quote(&format!("{}/.ssh/authorized_keys", user.home));
    Ok([
        format!("printf '{DETAIL_SHADOW_MARKER}\\n'"),
        format!("getent shadow {name} 2>/dev/null || true"),
        format!("printf '{DETAIL_STATUS_MARKER}\\n'"),
        format!("passwd -S {name} 2>/dev/null || true"),
        format!("printf '{DETAIL_KEYS_MARKER}\\n'"),
        format!("if [ -r {keys} ]; then"),
        format!("{KEY_TYPE_FILTER} < {keys} 2>/dev/null && printf '{DETAIL_KEYS_READ_MARKER}\\n'"),
        "fi".to_string(),
        format!("printf '{DETAIL_SUDO_MARKER}\\n'"),
        // Avoid invoking `sudo -nlU` as non-root without NOPASSWD (Debian/OMV `mail_badpass`).
        format!("if [ \"$(id -u)\" = 0 ]; then sudo -nlU {name} 2>/dev/null || true; fi"),
        String::new(),
    ]
    .join("\n"))
}

pub fn parse_detail(output: &str, name: &str) -> UserDetail {
    const MARKERS: [&str; 4] = [
        DETAIL_SHADOW_MARKER,
        DETAIL_STATUS_MARKER,
        DETAIL_KEYS_MARKER,
        DETAIL_SUDO_MARKER,
    ];
    let mut sections: HashMap<&str, Vec<&str>> = HashMap::new();
    let mut section = "";
    let normalized = normalize_newlines(output);
    for raw_line in normalized.split('\n') {
        let line = raw_line.trim_end();
        if let Some(marker) = MARKERS.iter().find(|marker| **marker == line) {
            section = marker;
            sections.insert(marker, Vec::new());
            continue;
        }
        if section.is_empty() {
            continue;
        }
        if let Some(lines) = sections.get_mut(section) {
            lines.push(line);
        }
    }

    let shadow = sections
        .get(DETAIL_SHADOW_MARKER)
        .and_then(|lines| lines.iter().find(|line| line.split(':').next() == Some(name)));

    let mut detail = UserDetail {
        password_state: None,
        password_changed_days: None,
        expires_days: None,
        never_expires: false,
        ssh_key_count: None,
        ssh_key_types: None,
        sudo_rule: None,
    };

    match shadow {
        Some(shadow) => {
            let fields: Vec<&str> = shadow.split(':').collect();
            if fields.len() >= 2 {
                detail.password_state = password_state(fields[1]);
            }
            if fields.len() >= 3 {
                detail.password_changed_days = parse_positive_days(fields[2]);
            }
            if fields.len() >= 8 {
                let raw = fields[7].trim();
                detail.never_expires = raw.is_empty();
                if !detail.never_expires {
                    detail.expires_days = parse_positive_days(raw);
                }
            }
        }
        None => {
            detail.password_state = sections
                .get(DETAIL_STATUS_MARKER)
                .and_then(|lines| {
                    lines.iter().find(|line| line.split_whitespace().next() == Some(name))
                })
                .and_then(|status| {
                    let fields: Vec<&str> = status.split_whitespace().collect();
                    fields.get(1).and_then(|word| match word.to_ascii_uppercase().as_str() {
                        "P" => Some(PasswordState::Set),
                        "L" => Some(PasswordState::Locked),
                        "NP" => Some(PasswordState::None),
                        _ => None,
                    })
                });
        }
    }

    if let Some(lines) = sections.get(DETAIL_KEYS_MARKER)
        && lines.last().is_some_and(|line| line.trim() == DETAIL_KEYS_READ_MARKER)
    {
        let mut count = 0usize;
        let mut types: Vec<String> = Vec::new();
        for line in &lines[..lines.len() - 1] {
            if let Some(key_type) = ssh_key_type(line) {
                count += 1;
                if !types.contains(&key_type) {
                    types.push(key_type);
                }
            }
        }
        detail.ssh_key_count = Some(count);
        detail.ssh_key_types = Some(types);
    }

    detail.sudo_rule = sections
        .get(DETAIL_SUDO_MARKER)
        .into_iter()
        .flatten()
        .find_map(|line| parse_sudo_rule(line));

    detail
}

/// Parses `(ALL : ALL) NOPASSWD: ALL` -> `Some("NOPASSWD: ALL")`.
fn parse_sudo_rule(line: &str) -> Option<String> {
    let trimmed = line.trim_start();
    let rest = trimmed.strip_prefix('(')?;
    let close = rest.find(')')?;
    let after = rest[close + 1..].trim();
    if after.is_empty() { None } else { Some(after.to_string()) }
}

fn password_state(hash: &str) -> Option<PasswordState> {
    let value = hash.trim();
    if value.is_empty() {
        return Some(PasswordState::None);
    }
    if value == "*" || value.starts_with('!') {
        return Some(PasswordState::Locked);
    }
    Some(PasswordState::Set)
}

fn parse_positive_days(raw: &str) -> Option<i64> {
    let days: i64 = raw.trim().parse().ok()?;
    (days > 0 && days < 10_000_000).then_some(days)
}

/// Formats shadow days since 1970-01-01 as `YYYY-MM-DD` (Howard Hinnant algorithm).
pub fn format_days_ymd(days: i64) -> String {
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = (z - era * 146_097) as u64;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365;
    let y = (yoe as i64) + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = y + i64::from(m <= 2);
    format!("{year:04}-{m:02}-{d:02}")
}

fn ssh_key_type(line: &str) -> Option<String> {
    let value = line.trim();
    if value.is_empty() || value.starts_with('#') {
        return None;
    }
    for token in value.split_whitespace() {
        let token = token.to_ascii_lowercase();
        if let Some(rest) = token.strip_prefix("sk-ssh-") {
            return Some(format!("sk-{rest}"));
        }
        if token.starts_with("sk-ecdsa-") {
            return Some("sk-ecdsa".to_string());
        }
        if let Some(rest) = token.strip_prefix("ssh-") {
            return Some(rest.to_string());
        }
        if token.starts_with("ecdsa-") {
            return Some("ecdsa".to_string());
        }
    }
    None
}

pub fn validate_group_draft(
    draft: &GroupDraft,
    original: Option<&SystemGroup>,
    accounts: &[String],
) -> Option<UserError> {
    match original {
        None if !valid_name(&draft.name) => return Some(UserError::InvalidName),
        Some(original) if draft.name != original.name => return Some(UserError::Renaming),
        Some(original) if !original.local => return Some(UserError::GroupNotLocal),
        Some(original) if !valid_name(&original.name) => return Some(UserError::InvalidName),
        _ => {}
    }
    let kept = original.map(|group| group.members.as_slice()).unwrap_or_default();
    if draft
        .members
        .iter()
        .any(|member| !kept.contains(member) && !accounts.contains(member))
    {
        return Some(UserError::UnknownMember);
    }
    None
}

pub fn validate_draft(draft: &UserDraft) -> Option<UserError> {
    if !valid_name(&draft.name) {
        return Some(UserError::InvalidName);
    }
    if [&draft.comment, &draft.home, &draft.shell, &draft.primary_group]
        .iter()
        .any(|value| has_line_break(value))
    {
        return Some(UserError::LineBreak);
    }
    if !draft.primary_group.is_empty() && !valid_name(&draft.primary_group) {
        return Some(UserError::InvalidPrimaryGroup);
    }
    if draft.supplementary_groups.iter().any(|group| !valid_name(group)) {
        return Some(UserError::InvalidSupplementaryGroup);
    }
    if draft.password.as_deref().is_some_and(has_line_break) {
        return Some(UserError::PasswordLineBreak);
    }
    None
}

pub fn create_command(draft: &UserDraft) -> Result<String, UserError> {
    if let Some(error) = validate_draft(draft) {
        return Err(error);
    }
    let mut args: Vec<String> = vec!["useradd".to_string()];
    if draft.system {
        args.push("-r".to_string());
    }
    args.push(if draft.create_home { "-m" } else { "-M" }.to_string());
    if !draft.comment.is_empty() {
        args.push("-c".to_string());
        args.push(single_quote(&draft.comment));
    }
    if !draft.home.is_empty() {
        args.push("-d".to_string());
        args.push(single_quote(&draft.home));
    }
    if !draft.shell.is_empty() {
        args.push("-s".to_string());
        args.push(single_quote(&draft.shell));
    }
    if !draft.primary_group.is_empty() {
        args.push("-g".to_string());
        args.push(single_quote(&draft.primary_group));
    }
    if !draft.supplementary_groups.is_empty() {
        args.push("-G".to_string());
        args.push(single_quote(&draft.supplementary_groups.join(",")));
    }
    args.push(single_quote(&draft.name));

    Ok(with_password(&args.join(" "), &draft.name, draft.password.as_deref()))
}

pub fn edit_command(original: &SystemUser, draft: &UserDraft) -> Result<String, UserError> {
    if let Some(error) = validate_draft(draft) {
        return Err(error);
    }
    if draft.name != original.name {
        return Err(UserError::Renaming);
    }

    let mut args: Vec<String> = vec!["usermod".to_string()];
    if draft.comment != original.comment {
        args.push("-c".to_string());
        args.push(single_quote(&draft.comment));
    }
    if !draft.home.is_empty() && draft.home != original.home {
        args.push("-d".to_string());
        args.push(single_quote(&draft.home));
        if draft.move_home {
            args.push("-m".to_string());
        }
    }
    if !draft.shell.is_empty() && draft.shell != original.shell {
        args.push("-s".to_string());
        args.push(single_quote(&draft.shell));
    }
    if !draft.primary_group.is_empty()
        && Some(&draft.primary_group) != original.primary_group.as_ref()
    {
        args.push("-g".to_string());
        args.push(single_quote(&draft.primary_group));
    }
    let mut wanted_groups = draft.supplementary_groups.clone();
    wanted_groups.sort();
    wanted_groups.dedup();
    if wanted_groups != original.supplementary_groups {
        args.push("-G".to_string());
        args.push(single_quote(&wanted_groups.join(",")));
    }
    if args.len() > 1 {
        args.push(single_quote(&original.name));
    }

    let command = if args.len() == 1 { ":".to_string() } else { args.join(" ") };
    Ok(with_password(&command, &original.name, draft.password.as_deref()))
}

pub fn delete_command(user: &SystemUser, remove_home: bool) -> Result<String, UserError> {
    if user.is_root() || user.name == "root" {
        return Err(UserError::RootNotDeletable);
    }
    if !valid_name(&user.name) {
        return Err(UserError::InvalidName);
    }
    let mut args = vec!["userdel".to_string()];
    if remove_home {
        args.push("-r".to_string());
    }
    args.push(single_quote(&user.name));
    Ok(args.join(" "))
}

/// Baseline snapshot of editable account fields captured when the editor was
/// opened, used to merge edits against concurrent changes on the host.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UserEditBaseline {
    pub comment: String,
    pub home: String,
    pub shell: String,
    pub primary_group: String,
    pub supplementary_groups: Vec<String>,
}

/// Applies only the fields the operator changed relative to [`baseline`] onto
/// the freshly read [`current`] account, preserving concurrent edits (such as
/// supplementary groups added by another administrator while the sheet was open).
pub fn merge_user_edit(
    current: &SystemUser,
    baseline: &UserEditBaseline,
    draft: &UserDraft,
) -> UserDraft {
    let base_groups = sorted_members(&baseline.supplementary_groups);
    let draft_groups = sorted_members(&draft.supplementary_groups);
    let mut merged_groups: Vec<String> = current
        .supplementary_groups
        .iter()
        .filter(|g| !(base_groups.contains(g) && !draft_groups.contains(g)))
        .cloned()
        .collect();
    for g in &draft_groups {
        if !base_groups.contains(g) && !merged_groups.contains(g) {
            merged_groups.push(g.clone());
        }
    }
    merged_groups.sort();
    merged_groups.dedup();

    UserDraft {
        name: draft.name.clone(),
        comment: if draft.comment != baseline.comment {
            draft.comment.clone()
        } else {
            current.comment.clone()
        },
        home: if draft.home != baseline.home {
            draft.home.clone()
        } else {
            current.home.clone()
        },
        shell: if draft.shell != baseline.shell {
            draft.shell.clone()
        } else {
            current.shell.clone()
        },
        primary_group: if draft.primary_group != baseline.primary_group {
            draft.primary_group.clone()
        } else {
            current.primary_group.clone().unwrap_or_default()
        },
        supplementary_groups: merged_groups,
        create_home: draft.create_home,
        move_home: draft.move_home,
        system: draft.system,
        password: draft.password.clone(),
    }
}

/// Applies membership additions/removals relative to [`baseline_members`] onto
/// the freshly read [`current`] group, preserving concurrent membership changes.
pub fn merge_group_edit(
    current: &SystemGroup,
    baseline_members: &[String],
    draft: &GroupDraft,
) -> GroupDraft {
    let base = sorted_members(baseline_members);
    let wanted = sorted_members(&draft.members);
    let mut merged: Vec<String> = current
        .members
        .iter()
        .filter(|m| !(base.contains(m) && !wanted.contains(m)))
        .cloned()
        .collect();
    for m in &wanted {
        if !base.contains(m) && !merged.contains(m) {
            merged.push(m.clone());
        }
    }
    merged.sort();
    merged.dedup();

    GroupDraft { name: draft.name.clone(), members: merged, system: draft.system }
}

pub fn group_add_command(draft: &GroupDraft, accounts: &[String]) -> Result<String, UserError> {
    if let Some(error) = validate_group_draft(draft, None, accounts) {
        return Err(error);
    }
    let mut command = String::from("groupadd ");
    if draft.system {
        command.push_str("-r ");
    }
    command.push_str(&single_quote(&draft.name));
    if draft.members.is_empty() {
        return Ok(command);
    }
    Ok(format!(
        "set -e\ncommand -v gpasswd >/dev/null || {{ echo 'gpasswd: not found' >&2; exit 127; }}\n{command}"
    ))
}

pub fn group_set_members_command(
    group: &str,
    members: &[String],
) -> Result<String, UserError> {
    if !valid_name(group) {
        return Err(UserError::InvalidName);
    }
    Ok(gpasswd_members(group, members))
}

pub fn group_create_command(draft: &GroupDraft, accounts: &[String]) -> Result<String, UserError> {
    if let Some(error) = validate_group_draft(draft, None, accounts) {
        return Err(error);
    }
    let mut command = String::from("groupadd ");
    if draft.system {
        command.push_str("-r ");
    }
    command.push_str(&single_quote(&draft.name));
    if draft.members.is_empty() {
        return Ok(command);
    }
    Ok(format!(
        "set -e\ncommand -v gpasswd >/dev/null || {{ echo 'gpasswd: not found' >&2; exit 127; }}\n{command}\n{}",
        gpasswd_members(&draft.name, &draft.members)
    ))
}

pub fn group_edit_command(
    original: &SystemGroup,
    draft: &GroupDraft,
    accounts: &[String],
) -> Result<String, UserError> {
    if let Some(error) = validate_group_draft(draft, Some(original), accounts) {
        return Err(error);
    }
    let wanted = sorted_members(&draft.members);
    let group = single_quote(&original.name);
    let steps: Vec<String> = original
        .members
        .iter()
        .filter(|member| !wanted.contains(member))
        .map(|member| format!("gpasswd -d {} {group}", single_quote(member)))
        .chain(
            wanted
                .iter()
                .filter(|member| !original.members.contains(member))
                .map(|member| format!("gpasswd -a {} {group}", single_quote(member))),
        )
        .collect();
    Ok(match steps.len() {
        0 => ":".to_string(),
        1 => steps.concat(),
        _ => format!("set -e\n{}", steps.join("\n")),
    })
}

pub fn group_delete_command(group: &SystemGroup) -> Result<String, UserError> {
    match group.delete_refusal() {
        Some(error) => Err(error),
        None => Ok(format!("groupdel {}", single_quote(&group.name))),
    }
}

pub fn parse_csv_names(raw: &str) -> Vec<String> {
    let mut list: Vec<String> = raw
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned)
        .collect();
    list.sort();
    list.dedup();
    list
}

fn gpasswd_members(group: &str, members: &[String]) -> String {
    let list = sorted_members(members).join(",");
    format!("gpasswd -M {} {}", single_quote(&list), single_quote(group))
}

fn sorted_members(members: &[String]) -> Vec<String> {
    let mut list = members.to_vec();
    list.sort();
    list.dedup();
    list
}

fn with_password(command: &str, user: &str, password: Option<&str>) -> String {
    match password {
        None | Some("") => command.to_string(),
        Some(password) => format!(
            "set -e\n{command}\nchpasswd <<'SrvBoxUserPassword'\n{user}:{password}\nSrvBoxUserPassword"
        ),
    }
}

fn has_line_break(value: &str) -> bool {
    value.contains('\n') || value.contains('\r') || value.contains('\0')
}

#[cfg(test)]
mod tests {
    use super::*;

    const SAMPLE_LIST: &str = "\
SrvBoxUsers.Current\talice
SrvBoxUsers.UidMin\t1000
SrvBoxUsers.GidMin\t1000
SrvBoxUsers.Passwd
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
alice:x:1000:1000:Alice,,,:/home/alice:/bin/zsh
bob:x:1001:1001::/home/bob:/bin/false
SrvBoxUsers.Group
root:x:0:
sudo:x:27:alice
alice:x:1000:alice
bob:x:1001:
ldapgrp:x:5000:bob
SrvBoxUsers.LocalGroup
root:x:0:
sudo:x:27:alice
alice:x:1000:alice
bob:x:1001:
";

    #[test]
    fn parses_passwd_groups_and_local_flags() {
        let cat = parse_list(SAMPLE_LIST).expect("parse catalog");
        assert_eq!(cat.current_user, "alice");
        assert_eq!(cat.uid_min, 1000);
        assert_eq!(cat.users.len(), 4);
        let alice = cat.find("alice").expect("alice");
        assert_eq!(alice.primary_group.as_deref(), Some("alice"));
        // Primary group is stripped from supplementary groups.
        assert_eq!(alice.supplementary_groups, vec!["sudo"]);
        assert!(alice.is_admin());
        assert!(!alice.login_disabled());

        let bob = cat.find("bob").expect("bob");
        assert!(bob.login_disabled());
        assert!(!bob.is_admin());

        let ldap = cat.find_group("ldapgrp").expect("ldapgrp");
        assert!(!ldap.local);
        assert_eq!(ldap.delete_refusal(), Some(UserError::GroupNotLocal));

        let alice_grp = cat.find_group("alice").expect("alice group");
        assert!(alice_grp.local);
        assert_eq!(alice_grp.primary_members, vec!["alice"]);
        assert_eq!(alice_grp.delete_refusal(), Some(UserError::GroupInUse));
    }

    #[test]
    fn refuses_unsupported_os_and_missing_current_user() {
        assert_eq!(parse_list("SrvBoxUsers.UnsupportedOS\n"), Err(UserError::UnsupportedOs));
        assert_eq!(parse_list("SrvBoxUsers.Passwd\n"), Err(UserError::CurrentUserUnknown));
    }

    #[test]
    fn validates_names_and_commands_safely() {
        assert!(valid_name("alice"));
        assert!(valid_name("_svc-01.a$"));
        assert!(!valid_name("Alice"));
        assert!(!valid_name("1user"));
        assert!(!valid_name("a;rm -rf /"));
        assert!(!valid_name(""));

        let cat = parse_list(SAMPLE_LIST).unwrap();
        let root = cat.find("root").unwrap();
        assert_eq!(delete_command(root, false), Err(UserError::RootNotDeletable));
        let alice = cat.find("alice").unwrap();
        assert_eq!(alice.delete_refusal(Some("alice")), Some(UserError::CurrentUserNotDeletable));
        let bob = cat.find("bob").unwrap();
        assert_eq!(delete_command(bob, true).unwrap(), "userdel -r 'bob'");
    }

    #[test]
    fn edit_command_diffs_fields_and_sets_password_via_heredoc() {
        let cat = parse_list(SAMPLE_LIST).unwrap();
        let bob = cat.find("bob").unwrap();
        let draft = UserDraft {
            name: "bob".into(),
            comment: "Bob Smith".into(),
            home: "/home/bob".into(),
            shell: "/bin/bash".into(),
            primary_group: "bob".into(),
            supplementary_groups: vec!["sudo".into()],
            create_home: false,
            move_home: false,
            system: false,
            password: Some("s3cr3t!".into()),
        };
        let cmd = edit_command(bob, &draft).unwrap();
        assert!(cmd.contains("usermod -c 'Bob Smith' -s '/bin/bash' -G 'sudo' 'bob'"));
        assert!(cmd.contains("chpasswd <<'SrvBoxUserPassword'\nbob:s3cr3t!\nSrvBoxUserPassword"));

        let bad_pw = UserDraft { password: Some("a\nroot:hacked".into()), ..draft };
        assert_eq!(edit_command(bob, &bad_pw), Err(UserError::PasswordLineBreak));
    }

    #[test]
    fn parses_detail_shadow_keys_and_sudo_rule() {
        let raw = "\
SrvBoxUserDetail.Shadow
alice:$6$hash:20000:0:99999:7:::
SrvBoxUserDetail.Status
alice P 10/04/2024 0 99999 7 -1
SrvBoxUserDetail.Keys
# ssh-rsa commented-out-key
ssh-ed25519
ssh-ed25519
sk-ssh-ed25519@openssh.com
ecdsa-sha2-nistp256
SrvBoxUserDetail.KeysRead
SrvBoxUserDetail.Sudo
User alice may run the following commands on host:
    (ALL : ALL) NOPASSWD: ALL
";
        let d = parse_detail(raw, "alice");
        assert_eq!(d.password_state, Some(PasswordState::Set));
        assert_eq!(d.password_changed_days, Some(20000));
        assert_eq!(format_days_ymd(20000), "2024-10-04");
        assert!(d.never_expires);
        assert_eq!(d.ssh_key_count, Some(4));
        assert_eq!(
            d.ssh_key_types,
            Some(vec!["ed25519".into(), "sk-ed25519@openssh.com".into(), "ecdsa".into()])
        );
        assert_eq!(d.sudo_rule.as_deref(), Some("NOPASSWD: ALL"));
    }

    #[test]
    fn detail_script_redirects_authorized_keys_and_emits_marker_only_on_success() {
        let cat = parse_list(SAMPLE_LIST).unwrap();
        let alice = cat.find("alice").unwrap();
        let script = detail_script(alice).unwrap();
        assert!(script.contains("!/^[[:space:]]*(#|$)/"));
        assert!(script.contains("< '/home/alice/.ssh/authorized_keys' 2>/dev/null && printf 'SrvBoxUserDetail.KeysRead\\n'"));
    }

    #[test]
    fn merge_user_and_group_edits_preserve_concurrent_membership_changes() {
        let current_user = SystemUser {
            name: "alice".into(),
            uid: 1000,
            gid: 1000,
            comment: "Alice".into(),
            home: "/home/alice".into(),
            shell: "/bin/bash".into(),
            primary_group: Some("alice".into()),
            supplementary_groups: vec!["deploy".into(), "developers".into()],
        };
        let baseline = UserEditBaseline {
            comment: "Alice".into(),
            home: "/home/alice".into(),
            shell: "/bin/bash".into(),
            primary_group: "alice".into(),
            supplementary_groups: vec!["developers".into()],
        };
        let draft = UserDraft {
            name: "alice".into(),
            comment: "Alice Smith".into(),
            home: "/home/alice".into(),
            shell: "/bin/bash".into(),
            primary_group: "alice".into(),
            supplementary_groups: vec!["developers".into()],
            create_home: true,
            move_home: false,
            system: false,
            password: None,
        };
        let merged = merge_user_edit(&current_user, &baseline, &draft);
        assert_eq!(merged.supplementary_groups, vec!["deploy", "developers"]);
        let cmd = edit_command(&current_user, &merged).unwrap();
        assert_eq!(cmd, "usermod -c 'Alice Smith' 'alice'");

        let current_group = SystemGroup {
            name: "devs".into(),
            gid: 1200,
            members: vec!["alice".into(), "bob".into()],
            primary_members: vec![],
            local: true,
        };
        let g_draft = GroupDraft {
            name: "devs".into(),
            members: vec!["alice".into(), "carol".into()],
            system: false,
        };
        let merged_group = merge_group_edit(&current_group, &["alice".into()], &g_draft);
        assert_eq!(merged_group.members, vec!["alice", "bob", "carol"]);
    }

    #[test]
    fn group_edit_preserves_stale_members_and_applies_diffs() {
        let original = SystemGroup {
            name: "devs".into(),
            gid: 1200,
            members: vec!["alice".into(), "gone".into()],
            primary_members: vec![],
            local: true,
        };
        let draft = GroupDraft {
            name: "devs".into(),
            members: vec!["bob".into(), "gone".into()],
            system: false,
        };
        let accounts = vec!["alice".into(), "bob".into()];
        let cmd = group_edit_command(&original, &draft, &accounts).unwrap();
        assert_eq!(cmd, "set -e\ngpasswd -d 'alice' 'devs'\ngpasswd -a 'bob' 'devs'");
    }
}
