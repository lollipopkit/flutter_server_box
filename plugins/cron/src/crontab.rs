//! Self-contained crontab parser, validator, and lossless serializer.
//!
//! Zero dependency on host crates (`sbm_parser`): preserves comments, blank
//! lines, and `KEY=VALUE` environment declarations verbatim when toggling,
//! editing, adding, or deleting scheduled tasks.
//!
//! Task IDs embed a 64-bit content fingerprint (`line-<idx>-<fp>`) so concurrent
//! external crontab modifications can never silently mutate or execute the wrong entry.

use serde::{Deserialize, Serialize};

const CRON_MACROS: &[&str] = &[
    "@reboot",
    "@yearly",
    "@annually",
    "@monthly",
    "@weekly",
    "@daily",
    "@midnight",
    "@hourly",
];

const MONTHS: &[&str] = &[
    "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec",
];
const DAYS: &[&str] = &["sun", "mon", "tue", "wed", "thu", "fri", "sat"];

const DISABLED_PREFIX: &str = "# [disabled] ";

/// A single parsed user crontab entry (active or disabled).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CronTask {
    pub id: String,
    pub line_index: usize,
    pub schedule: String,
    pub command: String,
    pub comment: String,
    pub enabled: bool,
    pub status: String,
    pub status_tone: String,
    pub summary: String,
    pub next_run: String,
    pub next_epoch_min: Option<i64>,
    pub disabled_tag: String,
}

/// Server wall-clock date/time parsed from `date '+%Y %m %d %H %M %w'`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct WallClock {
    pub year: i32,
    pub month: u8,
    pub day: u8,
    pub hour: u8,
    pub minute: u8,
    pub weekday: u8, // 0 = Sun .. 6 = Sat
}

impl WallClock {
    pub fn parse(raw: &str) -> Option<Self> {
        let mut it = raw.split_whitespace();
        let year = it.next()?.parse::<i32>().ok()?;
        let month = it.next()?.parse::<u8>().ok()?;
        let day = it.next()?.parse::<u8>().ok()?;
        let hour = it.next()?.parse::<u8>().ok()?;
        let minute = it.next()?.parse::<u8>().ok()?;
        let weekday = it.next()?.parse::<u8>().ok()? % 7;
        if !(1970..=2200).contains(&year)
            || !(1..=12).contains(&month)
            || day < 1
            || day > days_in_month(year, month)
            || hour > 23
            || minute > 59
        {
            return None;
        }
        Some(Self { year, month, day, hour, minute, weekday })
    }

    pub fn to_epoch_minutes(self) -> i64 {
        let days = days_from_civil(self.year, self.month, self.day);
        days * 1440 + i64::from(self.hour) * 60 + i64::from(self.minute)
    }

    pub fn from_epoch_minutes(total_min: i64) -> Self {
        let days = total_min.div_euclid(1440);
        let rem = total_min.rem_euclid(1440);
        let (year, month, day) = civil_from_days(days);
        let hour = (rem / 60) as u8;
        let minute = (rem % 60) as u8;
        // 1970-01-01 was Thursday (4)
        let weekday = ((days + 4).rem_euclid(7)) as u8;
        Self { year, month, day, hour, minute, weekday }
    }
}

fn days_from_civil(y: i32, m: u8, d: u8) -> i64 {
    let y = i64::from(y) - i64::from(m <= 2);
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = (y - era * 400) as u64;
    let mp = if m > 2 { u64::from(m) - 3 } else { u64::from(m) + 9 };
    let doy = (153 * mp + 2) / 5 + u64::from(d) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146097 + doe as i64 - 719468
}

fn civil_from_days(z: i64) -> (i32, u8, u8) {
    let z = z + 719468;
    let era = if z >= 0 { z } else { z - 146096 } / 146097;
    let doe = (z - era * 146097) as u64;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let y = yoe as i64 + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = (y + i64::from(m <= 2)) as i32;
    (year, m as u8, d as u8)
}

fn days_in_month(year: i32, month: u8) -> u8 {
    match month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 => {
            if (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 {
                29
            } else {
                28
            }
        }
        _ => 30,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CrontabLine {
    Raw(String),
    Task {
        schedule: String,
        command: String,
        comment: String,
        enabled: bool,
    },
}

impl CrontabLine {
    fn fingerprint(&self) -> Option<String> {
        match self {
            CrontabLine::Raw(_) => None,
            CrontabLine::Task { schedule, command, comment, enabled } => {
                Some(task_fingerprint(schedule, command, comment, *enabled))
            }
        }
    }
}

fn task_fingerprint(schedule: &str, command: &str, comment: &str, enabled: bool) -> String {
    // 64-bit FNV-1a over structured fields separated by NUL bytes.
    let mut h: u64 = 0xcbf29ce484222325;
    let feed = |h: &mut u64, bytes: &[u8]| {
        for &b in bytes {
            *h ^= u64::from(b);
            *h = h.wrapping_mul(0x100000001b3);
        }
        *h ^= 0;
        *h = h.wrapping_mul(0x100000001b3);
    };
    feed(&mut h, if enabled { b"1" } else { b"0" });
    feed(&mut h, schedule.as_bytes());
    feed(&mut h, command.as_bytes());
    feed(&mut h, comment.as_bytes());
    format!("{h:016x}")
}

#[derive(Debug, Clone, Default)]
pub struct CrontabDoc {
    pub lines: Vec<CrontabLine>,
}

impl CrontabDoc {
    pub fn parse(raw: &str) -> Self {
        let mut lines = Vec::new();
        for line in raw.lines() {
            if let Some(task) = parse_task_line(line) {
                lines.push(task);
            } else {
                lines.push(CrontabLine::Raw(line.to_string()));
            }
        }
        Self { lines }
    }

    pub fn tasks(&self) -> Vec<CronTask> {
        self.tasks_at(None)
    }

    pub fn tasks_at(&self, now: Option<WallClock>) -> Vec<CronTask> {
        let mut out = Vec::new();
        for (idx, line) in self.lines.iter().enumerate() {
            if let CrontabLine::Task { schedule, command, comment, enabled } = line {
                out.push(build_cron_task(idx, schedule, command, comment, *enabled, now));
            }
        }
        out
    }

    pub fn preserved_lines(&self) -> Vec<String> {
        self.lines
            .iter()
            .filter_map(|line| match line {
                CrontabLine::Raw(s) if !s.trim().is_empty() => Some(s.clone()),
                _ => None,
            })
            .collect()
    }

    pub fn find_task(&self, id: &str) -> Result<CronTask, String> {
        let idx = self.resolve_index(id)?;
        let Some(CrontabLine::Task { schedule, command, comment, enabled }) = self.lines.get(idx)
        else {
            return Err("crontab changed concurrently; refresh and retry".into());
        };
        Ok(build_cron_task(idx, schedule, command, comment, *enabled, None))
    }

    fn resolve_index(&self, id: &str) -> Result<usize, String> {
        let (idx, fp) = parse_task_id(id).ok_or_else(|| format!("invalid task id: {id}"))?;
        if self.lines.get(idx).and_then(CrontabLine::fingerprint).as_deref() == Some(fp) {
            return Ok(idx);
        }
        // Fallback: if external edits shifted line numbers without altering this entry,
        // accept only an unambiguous unique fingerprint match.
        let mut matches = self
            .lines
            .iter()
            .enumerate()
            .filter_map(|(i, l)| (l.fingerprint().as_deref() == Some(fp)).then_some(i));
        match (matches.next(), matches.next()) {
            (Some(found), None) => Ok(found),
            _ => Err("crontab changed concurrently; refresh and retry".into()),
        }
    }

    pub fn serialize(&self) -> String {
        let mut out = String::new();
        for line in &self.lines {
            match line {
                CrontabLine::Raw(s) => out.push_str(s),
                CrontabLine::Task { schedule, command, comment, enabled } => {
                    if !enabled {
                        out.push_str(DISABLED_PREFIX);
                    }
                    out.push_str(schedule);
                    out.push(' ');
                    out.push_str(command);
                    if !comment.is_empty() {
                        out.push_str(" # ");
                        out.push_str(comment);
                    }
                }
            }
            out.push('\n');
        }
        out
    }

    pub fn upsert(
        &mut self,
        editing_id: Option<&str>,
        schedule: &str,
        command: &str,
        comment: &str,
        enabled: bool,
    ) -> Result<String, String> {
        let schedule = validate_schedule(schedule)?;
        let command = validate_single_line("command", command, true)?;
        let comment = validate_comment(comment)?;
        if !comment.is_empty() && has_unescaped_percent(&command) {
            return Err(
                "cannot add a comment when command contains unescaped '%' (crontab treats '%' as stdin)"
                    .into(),
            );
        }

        let fp = task_fingerprint(&schedule, &command, &comment, enabled);
        let entry = CrontabLine::Task { schedule, command, comment, enabled };
        let idx = if let Some(id) = editing_id.filter(|s| !s.is_empty()) {
            let idx = self.resolve_index(id)?;
            self.lines[idx] = entry;
            idx
        } else {
            self.lines.push(entry);
            self.lines.len() - 1
        };
        Ok(format!("line-{idx}-{fp}"))
    }

    pub fn toggle(&mut self, id: &str) -> Result<(bool, String), String> {
        let idx = self.resolve_index(id)?;
        let slot = self.lines.get_mut(idx).ok_or_else(|| format!("task not found: {id}"))?;
        match slot {
            CrontabLine::Task { schedule, command, comment, enabled } => {
                *enabled = !*enabled;
                let next_id = format!(
                    "line-{idx}-{}",
                    task_fingerprint(schedule, command, comment, *enabled)
                );
                Ok((*enabled, next_id))
            }
            CrontabLine::Raw(_) => Err("crontab changed concurrently; refresh and retry".into()),
        }
    }

    pub fn set_enabled(&mut self, id: &str, target: bool) -> Result<(bool, String), String> {
        let idx = self.resolve_index(id)?;
        let slot = self.lines.get_mut(idx).ok_or_else(|| format!("task not found: {id}"))?;
        match slot {
            CrontabLine::Task { schedule, command, comment, enabled } => {
                *enabled = target;
                let next_id = format!(
                    "line-{idx}-{}",
                    task_fingerprint(schedule, command, comment, *enabled)
                );
                Ok((*enabled, next_id))
            }
            CrontabLine::Raw(_) => Err("crontab changed concurrently; refresh and retry".into()),
        }
    }

    pub fn delete(&mut self, id: &str) -> Result<(), String> {
        let idx = self.resolve_index(id)?;
        self.lines.remove(idx);
        Ok(())
    }
}

pub fn parse_task_id(id: &str) -> Option<(usize, &str)> {
    let rest = id.strip_prefix("line-")?;
    let (idx_s, fp) = rest.split_once('-')?;
    let idx = idx_s.parse::<usize>().ok()?;
    if fp.len() != 16 || !fp.bytes().all(|b| b.is_ascii_hexdigit()) {
        return None;
    }
    Some((idx, fp))
}

pub fn validate_single_line(field: &str, raw: &str, required: bool) -> Result<String, String> {
    if raw.contains('\n') || raw.contains('\r') || raw.contains('\0') {
        return Err(format!("{field} must be a single line"));
    }
    let trimmed = raw.trim();
    if required && trimmed.is_empty() {
        return Err(format!("{field} cannot be empty"));
    }
    if trimmed.len() > 4096 {
        return Err(format!("{field} is too long"));
    }
    Ok(trimmed.to_string())
}

pub fn validate_comment(raw: &str) -> Result<String, String> {
    let comment = validate_single_line("comment", raw, false)?;
    // In crontab(5), unescaped `%` anywhere on the line turns into a newline
    // feeding stdin to the command, even inside a trailing `# comment`.
    if comment.contains('%') {
        return Err("comment cannot contain '%' (crontab treats '%' as newline)".into());
    }
    Ok(comment)
}

fn has_unescaped_percent(s: &str) -> bool {
    let mut escaped = false;
    for b in s.bytes() {
        if escaped {
            escaped = false;
            continue;
        }
        match b {
            b'\\' => escaped = true,
            b'%' => return true,
            _ => {}
        }
    }
    false
}

pub fn validate_schedule(raw: &str) -> Result<String, String> {
    let s = validate_single_line("schedule", raw, true)?;
    if s.starts_with('@') {
        let lower = s.to_ascii_lowercase();
        if CRON_MACROS.contains(&lower.as_str()) {
            return Ok(lower);
        }
        return Err(format!("unsupported cron macro: {s}"));
    }
    let fields: Vec<&str> = s.split_whitespace().collect();
    if fields.len() != 5 {
        return Err("schedule must have 5 fields (min hour dom mon dow) or an @macro".into());
    }
    validate_cron_field(fields[0], 0, 59, None, "minute")?;
    validate_cron_field(fields[1], 0, 23, None, "hour")?;
    validate_cron_field(fields[2], 1, 31, None, "day of month")?;
    validate_cron_field(fields[3], 1, 12, Some(MONTHS), "month")?;
    validate_cron_field(fields[4], 0, 7, Some(DAYS), "day of week")?;
    Ok(fields.join(" "))
}

fn parse_atom(atom: &str, min: u8, max: u8, names: Option<&[&str]>) -> Option<u8> {
    if let Ok(n) = atom.parse::<u8>() {
        return (n >= min && n <= max).then_some(n);
    }
    if let Some(table) = names {
        let lower = atom.to_ascii_lowercase();
        if let Some(pos) = table.iter().position(|&n| n == lower) {
            return u8::try_from(pos).ok().map(|p| p + min);
        }
    }
    None
}

fn validate_cron_field(
    field: &str,
    min: u8,
    max: u8,
    names: Option<&[&str]>,
    label: &str,
) -> Result<(), String> {
    if field.is_empty() || field.len() > 64 {
        return Err(format!("invalid {label} field: {field}"));
    }
    for part in field.split(',') {
        if part.is_empty() {
            return Err(format!("invalid {label} field: {field}"));
        }
        let (base, step) = match part.split_once('/') {
            Some((b, s)) => {
                if s.contains('/') {
                    return Err(format!("invalid {label} step: {part}"));
                }
                let step_n = s
                    .parse::<u8>()
                    .ok()
                    .filter(|&n| n >= 1 && n <= max.saturating_sub(min).max(1))
                    .ok_or_else(|| format!("invalid {label} step: {part}"))?;
                (b, Some(step_n))
            }
            None => (part, None),
        };
        if base == "*" {
            continue;
        }
        if let Some((start_s, end_s)) = base.split_once('-') {
            let start = parse_atom(start_s, min, max, names)
                .ok_or_else(|| format!("invalid {label} range: {part}"))?;
            let end = parse_atom(end_s, min, max, names)
                .ok_or_else(|| format!("invalid {label} range: {part}"))?;
            if start > end {
                return Err(format!("invalid {label} range: {part}"));
            }
        } else {
            parse_atom(base, min, max, names)
                .ok_or_else(|| format!("invalid {label} value: {part}"))?;
            if step.is_some() && base.chars().any(|c| c.is_ascii_alphabetic()) {
                return Err(format!("invalid {label} step: {part}"));
            }
        }
    }
    Ok(())
}

fn parse_task_line(line: &str) -> Option<CrontabLine> {
    let trimmed = line.trim();
    if trimmed.is_empty() {
        return None;
    }
    let (enabled, body) = if let Some(rest) = trimmed.strip_prefix(DISABLED_PREFIX) {
        (false, rest.trim())
    } else if let Some(rest) = trimmed.strip_prefix("#[disabled]") {
        (false, rest.trim())
    } else if trimmed.starts_with('#') {
        return None;
    } else {
        (true, trimmed)
    };

    if body.is_empty() {
        return None;
    }

    if body.starts_with('@') {
        let mut parts = body.splitn(2, char::is_whitespace);
        let sched = parts.next()?.trim();
        let rest = parts.next()?.trim();
        if !CRON_MACROS.contains(&sched.to_ascii_lowercase().as_str()) || rest.is_empty() {
            return None;
        }
        let (command, comment) = split_trailing_comment(rest);
        if command.is_empty() {
            return None;
        }
        return Some(CrontabLine::Task {
            schedule: sched.to_ascii_lowercase(),
            command,
            comment,
            enabled,
        });
    }

    let (fields, rest) = split_five_fields(body)?;
    let schedule = validate_schedule(&fields.join(" ")).ok()?;
    if rest.is_empty() {
        return None;
    }
    let (command, comment) = split_trailing_comment(rest);
    if command.is_empty() {
        return None;
    }
    Some(CrontabLine::Task { schedule, command, comment, enabled })
}

fn split_five_fields(s: &str) -> Option<([&str; 5], &str)> {
    let mut fields = [""; 5];
    let mut rest = s.trim_start();
    for slot in &mut fields {
        let end = rest.find(char::is_whitespace)?;
        *slot = &rest[..end];
        rest = rest[end..].trim_start();
    }
    if rest.is_empty() {
        return None;
    }
    Some((fields, rest))
}

/// Splits an inline ` # comment` suffix outside quotes and before any unescaped
/// `crontab(5)` `%` stdin delimiter.
fn split_trailing_comment(s: &str) -> (String, String) {
    let bytes = s.as_bytes();
    let mut in_single = false;
    let mut in_double = false;
    let mut escaped = false;
    for i in 0..bytes.len() {
        let b = bytes[i];
        if escaped {
            escaped = false;
            continue;
        }
        match b {
            b'\\' if !in_single => escaped = true,
            b'%' if !in_single && !in_double => {
                // Everything after an unescaped `%` is stdin for cron, never a comment.
                return (s.trim().to_string(), String::new());
            }
            b'\'' if !in_double => in_single = !in_single,
            b'"' if !in_single => in_double = !in_double,
            b'#' if !in_single && !in_double && i > 0 && bytes[i - 1].is_ascii_whitespace() => {
                let cmd = s[..i].trim_end().to_string();
                let comment = s[i + 1..].trim().to_string();
                if comment.contains('%') {
                    return (s.trim().to_string(), String::new());
                }
                return (cmd, comment);
            }
            _ => {}
        }
    }
    (s.trim().to_string(), String::new())
}

/// Applies `crontab(5)` `%` semantics when running a cron command manually:
/// `\%` becomes literal `%`; the first unescaped `%` splits command from stdin
/// (with subsequent unescaped `%` turning into newlines).
pub fn render_crontab_command_for_sh(raw: &str) -> String {
    let mut cmd = String::with_capacity(raw.len());
    let mut stdin: Option<String> = None;
    let mut chars = raw.chars().peekable();
    while let Some(c) = chars.next() {
        if c == '\\' && chars.peek() == Some(&'%') {
            chars.next();
            if let Some(ref mut s) = stdin {
                s.push('%');
            } else {
                cmd.push('%');
            }
        } else if c == '%' {
            if let Some(ref mut s) = stdin {
                s.push('\n');
            } else {
                stdin = Some(String::new());
            }
        } else if let Some(ref mut s) = stdin {
            s.push(c);
        } else {
            cmd.push(c);
        }
    }
    let Some(input) = stdin else {
        return cmd;
    };
    // Feed stdin safely without temp files or quoting pitfalls via a unique heredoc.
    let mut delim = String::from("SBM_CRON_EOF");
    while input.contains(&delim) {
        delim.push('_');
    }
    format!("({cmd}) <<'{delim}'\n{input}\n{delim}")
}

/// Returns true only when `crontab -l` stderr specifically indicates that the
/// user has no crontab file yet, propagating permission/I/O errors verbatim.
pub fn is_missing_crontab_error(stderr: &str) -> bool {
    let lower = stderr.to_ascii_lowercase();
    if lower.contains("no crontab") {
        return true;
    }
    lower.contains("can't open") && lower.contains("no such file")
}

pub fn summarize_schedule(schedule: &str) -> String {
    match schedule {
        "@reboot" => return "At reboot".into(),
        "@yearly" | "@annually" => return "Yearly · Jan 1 00:00".into(),
        "@monthly" => return "Monthly · 1st 00:00".into(),
        "@weekly" => return "Weekly · Sun 00:00".into(),
        "@daily" | "@midnight" => return "Daily at 00:00".into(),
        "@hourly" => return "Every hour".into(),
        _ => {}
    }
    let parts: Vec<&str> = schedule.split_whitespace().collect();
    if parts.len() != 5 {
        return schedule.to_string();
    }
    let (m, h, dom, mon, dow) = (parts[0], parts[1], parts[2], parts[3], parts[4]);
    if m == "*" && h == "*" && dom == "*" && mon == "*" && dow == "*" {
        return "Every minute".into();
    }
    if let Some(step_s) = m.strip_prefix("*/")
        && let Ok(step) = step_s.parse::<u8>()
        && step >= 1
        && h == "*"
        && dom == "*"
        && mon == "*"
        && dow == "*"
    {
        return if step == 1 {
            "Every minute".into()
        } else {
            format!("Every {step} minutes")
        };
    }
    if h == "*" && dom == "*" && mon == "*" && dow == "*"
        && let Ok(mm) = m.parse::<u8>()
        && mm <= 59
    {
        return if mm == 0 {
            "Every hour".into()
        } else {
            format!("Hourly at :{mm:02}")
        };
    }
    if let Some(step_s) = h.strip_prefix("*/")
        && let Ok(step) = step_s.parse::<u8>()
        && step >= 1
        && m == "0"
        && dom == "*"
        && mon == "*"
        && dow == "*"
    {
        return if step == 1 {
            "Every hour".into()
        } else {
            format!("Every {step} hours")
        };
    }
    if let (Ok(mm), Ok(hh)) = (m.parse::<u8>(), h.parse::<u8>())
        && mm <= 59
        && hh <= 23
        && mon == "*"
    {
        if dom == "*" && dow == "*" {
            return format!("Daily at {hh:02}:{mm:02}");
        }
        if dom == "*" && matches!(dow, "1-5" | "mon-fri") {
            return format!("Weekdays at {hh:02}:{mm:02}");
        }
        if dom == "*" {
            return format!("{dow} at {hh:02}:{mm:02}");
        }
        if dow == "*" && let Ok(dd) = dom.parse::<u8>() {
            return format!("Monthly on day {dd} at {hh:02}:{mm:02}");
        }
    }
    schedule.to_string()
}

fn build_cron_task(
    idx: usize,
    schedule: &str,
    command: &str,
    comment: &str,
    enabled: bool,
    now: Option<WallClock>,
) -> CronTask {
    let fp = task_fingerprint(schedule, command, comment, enabled);
    let next = if enabled {
        now.and_then(|clock| compute_next_run(schedule, clock))
    } else {
        None
    };
    let (next_run, next_epoch_min) = match (now, next) {
        (Some(clock), Some(target)) => (
            format_next_run(clock, target),
            Some(target.to_epoch_minutes()),
        ),
        _ => (String::new(), None),
    };
    CronTask {
        id: format!("line-{idx}-{fp}"),
        line_index: idx,
        schedule: schedule.to_string(),
        command: command.to_string(),
        comment: comment.to_string(),
        enabled,
        status: if enabled { "Active".into() } else { "Paused".into() },
        status_tone: if enabled { "success".into() } else { "neutral".into() },
        summary: summarize_schedule(schedule),
        next_run,
        next_epoch_min,
        disabled_tag: if enabled { String::new() } else { "Commented out".into() },
    }
}

fn expand_macro(schedule: &str) -> Option<&'static str> {
    match schedule {
        "@yearly" | "@annually" => Some("0 0 1 1 *"),
        "@monthly" => Some("0 0 1 * *"),
        "@weekly" => Some("0 0 * * 0"),
        "@daily" | "@midnight" => Some("0 0 * * *"),
        "@hourly" => Some("0 * * * *"),
        _ => None,
    }
}

fn parse_field_mask(field: &str, min: u8, max: u8, names: Option<&[&str]>, wrap_dow: bool) -> Option<u64> {
    let mut mask = 0u64;
    for part in field.split(',') {
        let (base, step) = match part.split_once('/') {
            Some((b, s)) => (b, s.parse::<u8>().ok()?.max(1)),
            None => (part, 1),
        };
        let step_max = if wrap_dow { 6 } else { max };
        let (start, end) = if base == "*" {
            (min, step_max)
        } else if let Some((a, b)) = base.split_once('-') {
            (parse_atom(a, min, max, names)?, parse_atom(b, min, max, names)?)
        } else {
            let v = parse_atom(base, min, max, names)?;
            if part.contains('/') {
                let start = if wrap_dow && v == 7 { 0 } else { v };
                (start, step_max)
            } else {
                (v, v)
            }
        };
        let mut cur = start;
        while cur <= end {
            let bit = if wrap_dow && cur == 7 { 0 } else { cur };
            if bit < 64 {
                mask |= 1u64 << bit;
            }
            cur = cur.saturating_add(step);
            if cur == u8::MAX {
                break;
            }
        }
    }
    (mask != 0).then_some(mask)
}

/// Computes the soonest wall-clock run strictly after `now` for standard 5-field
/// schedules and `@macros` (returns `None` for `@reboot`).
pub fn compute_next_run(schedule: &str, now: WallClock) -> Option<WallClock> {
    if schedule == "@reboot" {
        return None;
    }
    let expanded = expand_macro(schedule).unwrap_or(schedule);
    let parts: Vec<&str> = expanded.split_whitespace().collect();
    if parts.len() != 5 {
        return None;
    }
    let min_mask = parse_field_mask(parts[0], 0, 59, None, false)?;
    let hour_mask = parse_field_mask(parts[1], 0, 23, None, false)?;
    let dom_mask = parse_field_mask(parts[2], 1, 31, None, false)?;
    let mon_mask = parse_field_mask(parts[3], 1, 12, Some(MONTHS), false)?;
    let dow_mask = parse_field_mask(parts[4], 0, 7, Some(DAYS), true)?;
    // Match Vixie cron DOM_STAR / DOW_STAR semantics: `*` and `*/n` both count as wildcard.
    let dom_wild = parts[2].starts_with('*');
    let dow_wild = parts[4].starts_with('*');

    let mut cur = WallClock::from_epoch_minutes(now.to_epoch_minutes() + 1);
    let max_year = now.year + 8;
    while cur.year <= max_year {
        if (mon_mask & (1u64 << cur.month)) == 0 {
            if cur.month == 12 {
                cur.year += 1;
                cur.month = 1;
            } else {
                cur.month += 1;
            }
            cur.day = 1;
            cur.hour = 0;
            cur.minute = 0;
            cur.weekday = WallClock::from_epoch_minutes(cur.to_epoch_minutes()).weekday;
            continue;
        }
        let dom_ok = (dom_mask & (1u64 << cur.day)) != 0;
        let dow_ok = (dow_mask & (1u64 << cur.weekday)) != 0;
        let day_match = match (dom_wild, dow_wild) {
            (true, true) => true,
            (true, false) => dow_ok,
            (false, true) => dom_ok,
            (false, false) => dom_ok || dow_ok,
        };
        if !day_match {
            let dim = days_in_month(cur.year, cur.month);
            if cur.day < dim {
                cur.day += 1;
            } else if cur.month < 12 {
                cur.month += 1;
                cur.day = 1;
            } else {
                cur.year += 1;
                cur.month = 1;
                cur.day = 1;
            }
            cur.hour = 0;
            cur.minute = 0;
            cur.weekday = (cur.weekday + 1) % 7;
            continue;
        }
        if (hour_mask & (1u64 << cur.hour)) == 0 {
            if cur.hour < 23 {
                cur.hour += 1;
                cur.minute = 0;
            } else {
                cur = WallClock::from_epoch_minutes(cur.to_epoch_minutes() + (60 - i64::from(cur.minute)));
            }
            continue;
        }
        if (min_mask & (1u64 << cur.minute)) != 0 {
            return Some(cur);
        }
        cur = WallClock::from_epoch_minutes(cur.to_epoch_minutes() + 1);
    }
    None
}

pub fn format_next_run(now: WallClock, target: WallClock) -> String {
    let diff = (target.to_epoch_minutes() - now.to_epoch_minutes()).max(0);
    let rel = if diff < 60 {
        format!("in {diff}m")
    } else if diff < 24 * 60 {
        let h = diff / 60;
        let m = diff % 60;
        if m == 0 { format!("in {h}h") } else { format!("in {h}h {m}m") }
    } else {
        let d = diff / (24 * 60);
        format!("in {d}d")
    };
    let now_day = days_from_civil(now.year, now.month, now.day);
    let target_day = days_from_civil(target.year, target.month, target.day);
    let clock = if target_day == now_day {
        format!("{:02}:{:02}", target.hour, target.minute)
    } else if target_day == now_day + 1 {
        format!("Tomorrow {:02}:{:02}", target.hour, target.minute)
    } else if target_day - now_day < 7 {
        const WK: [&str; 7] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        format!("{} {:02}:{:02}", WK[usize::from(target.weekday % 7)], target.hour, target.minute)
    } else {
        format!("{:02}-{:02} {:02}:{:02}", target.month, target.day, target.hour, target.minute)
    };
    format!("{rel} · {clock}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_preserves_env_comments_and_roundtrips_mutations() {
        let sample = "\
# System maintenance
MAILTO=ops@example.com
*/5 * * * * /usr/local/bin/check.sh # health probe
# [disabled] 0 3 * * * /usr/local/bin/backup.sh --tag \"#1\" # nightly
@reboot /usr/local/bin/startup.sh
";
        let mut doc = CrontabDoc::parse(sample);
        let tasks = doc.tasks();
        assert_eq!(tasks.len(), 3);
        assert_eq!(tasks[0].schedule, "*/5 * * * *");
        assert_eq!(tasks[0].command, "/usr/local/bin/check.sh");
        assert_eq!(tasks[0].comment, "health probe");
        assert!(tasks[0].enabled);
        assert_eq!(tasks[0].summary, "Every 5 minutes");

        assert!(!tasks[1].enabled);
        assert_eq!(tasks[1].command, "/usr/local/bin/backup.sh --tag \"#1\"");
        assert_eq!(tasks[1].comment, "nightly");
        assert_eq!(tasks[1].summary, "Daily at 03:00");
        assert_eq!(tasks[1].disabled_tag, "Commented out");

        assert_eq!(tasks[2].schedule, "@reboot");
        assert_eq!(tasks[2].summary, "At reboot");

        let (now_enabled, _) = doc.toggle(&tasks[1].id).unwrap();
        assert!(now_enabled);
        doc.upsert(Some(&tasks[0].id), "0 */2 * * *", "/bin/true", "updated", true).unwrap();
        doc.upsert(None, "@daily", "/bin/echo ok", "", true).unwrap();
        doc.delete(&tasks[2].id).unwrap();

        let serialized = doc.serialize();
        assert!(serialized.contains("# System maintenance\nMAILTO=ops@example.com\n"));
        assert!(serialized.contains("0 */2 * * * /bin/true # updated\n"));
        assert!(serialized.contains("0 3 * * * /usr/local/bin/backup.sh --tag \"#1\" # nightly\n"));
        assert!(serialized.contains("@daily /bin/echo ok\n"));
        assert!(!serialized.contains("@reboot"));
    }

    #[test]
    fn fingerprint_detects_concurrent_edits_and_tolerates_line_shifts() {
        let original = "*/5 * * * * /bin/echo a\n0 3 * * * /bin/echo b\n";
        let tasks = CrontabDoc::parse(original).tasks();
        let id_b = tasks[1].id.clone();

        // External comment inserted above shifts line_index from 1 -> 2: unique fingerprint still resolves.
        let shifted = "# added by certbot\n*/5 * * * * /bin/echo a\n0 3 * * * /bin/echo b\n";
        let mut doc_shifted = CrontabDoc::parse(shifted);
        assert!(doc_shifted.toggle(&id_b).is_ok());

        // Entry itself was replaced externally -> rejected instead of mutating wrong task.
        let replaced = "*/5 * * * * /bin/echo a\n0 3 * * * /bin/echo DIFFERENT\n";
        let mut doc_replaced = CrontabDoc::parse(replaced);
        assert!(doc_replaced.delete(&id_b).is_err());
    }

    #[test]
    fn validates_cron_ranges_and_percent_semantics() {
        assert!(validate_schedule("* * *").is_err());
        assert!(validate_schedule("@bogus").is_err());
        assert!(validate_schedule("99 99 99 99 99").is_err());
        assert!(validate_schedule("*/0 * * * *").is_err());
        assert!(validate_schedule("foo bar baz qux quux").is_err());
        assert!(validate_schedule("0 8 * jan-dec mon-fri").is_ok());
        assert!(validate_comment("cpu > 80%").is_err());
        assert!(validate_single_line("command", "echo ok\nrm -rf /", true).is_err());

        // `%` in command preserves literal `\%` and converts unescaped `%` to heredoc stdin.
        assert_eq!(render_crontab_command_for_sh("date +\\%Y-\\%m"), "date +%Y-%m");
        let with_stdin = render_crontab_command_for_sh("cat%line1%line2");
        assert!(with_stdin.contains("(cat) <<'SBM_CRON_EOF'\nline1\nline2\nSBM_CRON_EOF"));

        // `#` after `%` is stdin, not stripped as comment.
        let doc = CrontabDoc::parse("0 1 * * * mail -s test user%hello # not a comment\n");
        let t = &doc.tasks()[0];
        assert_eq!(t.command, "mail -s test user%hello # not a comment");
        assert!(t.comment.is_empty());

        // Missing crontab error classification must never swallow permission/I/O failures.
        assert!(is_missing_crontab_error("no crontab for alice\n"));
        assert!(is_missing_crontab_error("crontab: can't open 'alice': No such file or directory\n"));
        assert!(!is_missing_crontab_error("crontab: can't open 'alice': Permission denied\n"));
        assert!(!is_missing_crontab_error("crontab: I/O error\n"));
    }

    #[test]
    fn computes_next_run_and_human_summary() {
        assert_eq!(summarize_schedule("0 * * * *"), "Every hour");
        assert_eq!(summarize_schedule("15 * * * *"), "Hourly at :15");
        assert_eq!(summarize_schedule("0 3 * * *"), "Daily at 03:00");
        assert_eq!(summarize_schedule("0 9 * * 1-5"), "Weekdays at 09:00");

        let now = WallClock::parse("2026 12 13 16 20 0").unwrap();
        let next_hourly = compute_next_run("0 * * * *", now).unwrap();
        assert_eq!((next_hourly.day, next_hourly.hour, next_hourly.minute), (13, 17, 0));
        assert_eq!(format_next_run(now, next_hourly), "in 40m · 17:00");

        let next_daily = compute_next_run("0 3 * * *", now).unwrap();
        assert_eq!((next_daily.day, next_daily.hour, next_daily.minute), (14, 3, 0));
        assert_eq!(format_next_run(now, next_daily), "in 10h 40m · Tomorrow 03:00");

        assert!(compute_next_run("@reboot", now).is_none());

        // Regression tests: leap century gap, Vixie `*/1` AND semantics, DOW step bound,
        // calendar date validation, comma step summary, and `%` + comment guard.
        assert!(WallClock::parse("2026 02 30 12 00 0").is_none());
        assert_eq!(summarize_schedule("*/5,10 * * * *"), "*/5,10 * * * *");
        let feb_leap = compute_next_run("0 0 29 2 *", WallClock::parse("2096 03 01 00 00 4").unwrap()).unwrap();
        assert_eq!((feb_leap.year, feb_leap.month, feb_leap.day), (2104, 2, 29));
        let mon_only = compute_next_run("0 0 */1 * 1", WallClock::parse("2026 12 13 00 00 0").unwrap()).unwrap();
        assert_eq!(mon_only.weekday, 1);
        let dow_step = compute_next_run("0 0 * * 1/3", WallClock::parse("2026 12 12 00 00 6").unwrap()).unwrap();
        assert_eq!(dow_step.weekday, 1); // 1/3 -> Mon(1), Thu(4); must NOT wrap 7 -> Sun(0)
        let mut doc = CrontabDoc::default();
        assert!(doc.upsert(None, "0 * * * *", "cat%stdin", "note", true).is_err());
    }
}
