//! Shared types, validation, and rate limiting for plugin background watches,
//! calendar-scheduled maintenance tasks, and structured host notifications.

use std::collections::{HashMap, HashSet, VecDeque};
use std::time::{Duration, Instant};

use serde::{Deserialize, Serialize};
use wasmtime::component::Val;

use crate::TargetOs;
use crate::runtime::AppError;

pub const MAX_WATCHES_PER_PLUGIN: usize = 16;
pub const MAX_TASKS_PER_PLUGIN: usize = 16;
pub const MAX_OS_PER_ENTRY: usize = 8;
pub const MIN_WATCH_INTERVAL_SECS: u32 = 60;
pub const MAX_WATCH_INTERVAL_SECS: u32 = 86_400;
pub const DEFAULT_WATCH_TIMEOUT_SECS: u32 = 30;
pub const MAX_WATCH_TIMEOUT_SECS: u32 = 120;
pub const DEFAULT_TASK_TIMEOUT_SECS: u32 = 300;
pub const MAX_TASK_TIMEOUT_SECS: u32 = 1_800;

pub const MAX_ID_BYTES: usize = 64;
pub const MAX_LABEL_BYTES: usize = 128;
pub const MAX_NOTICE_KEY_BYTES: usize = 128;
pub const MAX_NOTICE_SUBJECT_BYTES: usize = 256;
pub const MAX_NOTICE_BODY_BYTES: usize = 2_048;
pub const MAX_NOTICE_KIND_BYTES: usize = 64;
pub const MAX_NOTICE_PARAMS_BYTES: usize = 4_096;

/// Default sliding-window notification rate limit per plugin.
pub const DEFAULT_NOTICE_WINDOW: Duration = Duration::from_secs(600);
pub const DEFAULT_NOTICE_MAX_PER_WINDOW: usize = 30;

/// Severity of a structured notification dispatched via `sbm:monitor/notify`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum NoticeSeverity {
    Info,
    Warning,
    Critical,
}

/// Validated notification dispatched by a plugin.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Notice {
    pub key: String,
    pub level: NoticeSeverity,
    pub subject: String,
    pub body: String,
    pub kind: Option<String>,
    pub params_json: Option<String>,
    pub push: bool,
}

/// Validated periodic background watch hook declared by a plugin.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct WatchDef {
    pub id: String,
    pub os: Vec<TargetOs>,
    pub interval_secs: u32,
    pub timeout_secs: u32,
}

/// Validated user-configurable calendar-scheduled task declared by a plugin.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TaskDef {
    pub id: String,
    pub os: Vec<TargetOs>,
    pub label: String,
    pub timeout_secs: u32,
}

/// Validated background specification returned by `background.spec()`.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct BackgroundSpec {
    pub watches: Vec<WatchDef>,
    pub tasks: Vec<TaskDef>,
}

/// Typed calendar cadence for a scheduled background task (`sbm:monitor/schedule`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "every", rename_all = "camelCase")]
pub enum TaskCadence {
    Weekly { weekday: u8, hour: u8, minute: u8 },
    Monthly { day: u8, hour: u8, minute: u8 },
}

impl TaskCadence {
    /// Validates weekday/day/hour/minute bounds.
    pub fn validate(&self) -> Result<(), AppError> {
        match *self {
            Self::Weekly { weekday, hour, minute } => {
                if weekday <= 6 && hour <= 23 && minute <= 59 {
                    Ok(())
                } else {
                    Err(AppError::InvalidArgument("invalidSchedule".into()))
                }
            }
            Self::Monthly { day, hour, minute } => {
                if (1..=28).contains(&day) && hour <= 23 && minute <= 59 {
                    Ok(())
                } else {
                    Err(AppError::InvalidArgument("invalidSchedule".into()))
                }
            }
        }
    }

    /// Formats as legacy `(every, "HH:MM", day)` tuple for SQLite persistence.
    pub fn to_db_parts(&self) -> (&'static str, String, u8) {
        match *self {
            Self::Weekly { weekday, hour, minute } => {
                ("weekly", format!("{hour:02}:{minute:02}"), weekday)
            }
            Self::Monthly { day, hour, minute } => {
                ("monthly", format!("{hour:02}:{minute:02}"), day)
            }
        }
    }

    /// Parses a `(every, "HH:MM", day)` tuple from SQLite or legacy JSON payloads.
    pub fn from_db_parts(every: &str, at_time: &str, day: u8) -> Result<Self, AppError> {
        let (hour, minute) = parse_hhmm(at_time)
            .ok_or_else(|| AppError::InvalidArgument("invalidSchedule".into()))?;
        let cadence = match every {
            "weekly" => Self::Weekly { weekday: day, hour, minute },
            "monthly" => Self::Monthly { day, hour, minute },
            _ => return Err(AppError::InvalidArgument("invalidSchedule".into())),
        };
        cadence.validate()?;
        Ok(cadence)
    }
}

/// Monitor-persisted calendar schedule row returned via `sbm:monitor/schedule`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TaskSchedule {
    pub task_id: String,
    pub cadence: TaskCadence,
    pub last_run: Option<String>,
    pub last_error: Option<String>,
}

/// Returns whether a list of target OS families matches [target_os] (empty = all).
pub fn os_matches(declared: &[TargetOs], target_os: &str) -> bool {
    TargetOs::matches_str(declared, target_os)
}

pub fn valid_identifier(id: &str) -> bool {
    !id.is_empty()
        && !id.starts_with('.')
        && id.len() <= MAX_ID_BYTES
        && id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-'))
}

/// Validates and clamps a plugin's declared `background.spec()`.
pub fn validate_background_spec(spec: &BackgroundSpec) -> Result<BackgroundSpec, String> {
    if spec.watches.len() > MAX_WATCHES_PER_PLUGIN {
        return Err(format!("too many watches (max {MAX_WATCHES_PER_PLUGIN})"));
    }
    if spec.tasks.len() > MAX_TASKS_PER_PLUGIN {
        return Err(format!("too many tasks (max {MAX_TASKS_PER_PLUGIN})"));
    }

    let mut seen_watches = HashSet::with_capacity(spec.watches.len());
    let mut watches = Vec::with_capacity(spec.watches.len());
    for w in &spec.watches {
        if !valid_identifier(&w.id) {
            return Err(format!("invalid watch id `{}`", w.id));
        }
        if !seen_watches.insert(w.id.as_str()) {
            return Err(format!("duplicate watch id `{}`", w.id));
        }
        let interval_secs = w
            .interval_secs
            .clamp(MIN_WATCH_INTERVAL_SECS, MAX_WATCH_INTERVAL_SECS);
        let timeout_secs = if w.timeout_secs == 0 {
            DEFAULT_WATCH_TIMEOUT_SECS
        } else {
            w.timeout_secs.clamp(5, MAX_WATCH_TIMEOUT_SECS)
        };
        let os = validate_os_list(&w.os)?;
        watches.push(WatchDef {
            id: w.id.clone(),
            os,
            interval_secs,
            timeout_secs,
        });
    }

    let mut seen_tasks = HashSet::with_capacity(spec.tasks.len());
    let mut tasks = Vec::with_capacity(spec.tasks.len());
    for t in &spec.tasks {
        if !valid_identifier(&t.id) {
            return Err(format!("invalid task id `{}`", t.id));
        }
        if !seen_tasks.insert(t.id.as_str()) {
            return Err(format!("duplicate task id `{}`", t.id));
        }
        let label = sanitize_single_line(&t.label, MAX_LABEL_BYTES);
        let label = if label.is_empty() { t.id.clone() } else { label };
        let timeout_secs = if t.timeout_secs == 0 {
            DEFAULT_TASK_TIMEOUT_SECS
        } else {
            t.timeout_secs.clamp(10, MAX_TASK_TIMEOUT_SECS)
        };
        let os = validate_os_list(&t.os)?;
        tasks.push(TaskDef {
            id: t.id.clone(),
            os,
            label,
            timeout_secs,
        });
    }

    Ok(BackgroundSpec { watches, tasks })
}

fn validate_os_list(raw: &[TargetOs]) -> Result<Vec<TargetOs>, String> {
    if raw.len() > MAX_OS_PER_ENTRY {
        return Err(format!("too many os entries (max {MAX_OS_PER_ENTRY})"));
    }
    let mut out = Vec::with_capacity(raw.len());
    for &item in raw {
        if !out.contains(&item) {
            out.push(item);
        }
    }
    Ok(out)
}

/// Validates and sanitizes a plugin notification before dispatching to the host.
pub fn validate_notice(notice: Notice) -> Result<Notice, AppError> {
    if notice.key.is_empty()
        || notice.key.len() > MAX_NOTICE_KEY_BYTES
        || !notice.key.bytes().all(|b| b.is_ascii_graphic())
    {
        return Err(AppError::InvalidArgument("invalidNoticeKey".into()));
    }
    let subject = sanitize_single_line(&notice.subject, MAX_NOTICE_SUBJECT_BYTES);
    if subject.is_empty() {
        return Err(AppError::InvalidArgument("emptyNoticeSubject".into()));
    }
    let body = sanitize_multiline(&notice.body, MAX_NOTICE_BODY_BYTES);
    let kind = match notice.kind {
        Some(k) if !k.is_empty() => {
            if k.len() > MAX_NOTICE_KIND_BYTES
                || !k
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-'))
            {
                return Err(AppError::InvalidArgument("invalidNoticeKind".into()));
            }
            Some(k)
        }
        _ => None,
    };
    let params_json = match notice.params_json {
        Some(raw) if !raw.trim().is_empty() => {
            if raw.len() > MAX_NOTICE_PARAMS_BYTES {
                return Err(AppError::InvalidArgument("noticeParamsTooLarge".into()));
            }
            let parsed: serde_json::Value = serde_json::from_str(&raw)
                .map_err(|_| AppError::InvalidArgument("invalidNoticeParams".into()))?;
            if !parsed.is_object() {
                return Err(AppError::InvalidArgument("noticeParamsMustBeObject".into()));
            }
            Some(parsed.to_string())
        }
        _ => None,
    };
    Ok(Notice {
        key: notice.key,
        level: notice.level,
        subject,
        body,
        kind,
        params_json,
        push: notice.push,
    })
}

/// Validates schedule arguments passed to `sbm:monitor/schedule.set`.
pub fn validate_schedule_input(
    task_id: &str,
    cadence: Option<TaskCadence>,
) -> Result<(), AppError> {
    if !valid_identifier(task_id) {
        return Err(AppError::InvalidArgument("invalidTask".into()));
    }
    if let Some(c) = cadence {
        c.validate()?;
    }
    Ok(())
}

/// Parses a 24-hour `HH:MM` wall-clock string into `(hour, minute)`.
pub fn parse_hhmm(at: &str) -> Option<(u8, u8)> {
    let bytes = at.as_bytes();
    if bytes.len() != 5 || bytes[2] != b':' {
        return None;
    }
    if !bytes[0].is_ascii_digit()
        || !bytes[1].is_ascii_digit()
        || !bytes[3].is_ascii_digit()
        || !bytes[4].is_ascii_digit()
    {
        return None;
    }
    let hour = (bytes[0] - b'0') * 10 + (bytes[1] - b'0');
    let minute = (bytes[3] - b'0') * 10 + (bytes[4] - b'0');
    (hour <= 23 && minute <= 59).then_some((hour, minute))
}

/// Checks whether [at] is a valid 24-hour `HH:MM` wall-clock string.
pub fn is_valid_hhmm(at: &str) -> bool {
    parse_hhmm(at).is_some()
}

fn sanitize_single_line(input: &str, max_bytes: usize) -> String {
    let mut out = String::new();
    for ch in input.trim().chars() {
        let ch = if ch.is_control() { ' ' } else { ch };
        if out.len() + ch.len_utf8() > max_bytes {
            break;
        }
        out.push(ch);
    }
    out.trim().to_string()
}

fn sanitize_multiline(input: &str, max_bytes: usize) -> String {
    let mut out = String::new();
    for ch in input.trim().chars() {
        if ch.is_control() && ch != '\n' && ch != '\t' {
            continue;
        }
        if out.len() + ch.len_utf8() > max_bytes {
            break;
        }
        out.push(ch);
    }
    out
}

/// Per-plugin sliding-window rate limiter preventing notification spam.
pub struct NoticeRateLimiter {
    window: Duration,
    max_per_window: usize,
    history: HashMap<String, VecDeque<Instant>>,
}

impl Default for NoticeRateLimiter {
    fn default() -> Self {
        Self::new(DEFAULT_NOTICE_WINDOW, DEFAULT_NOTICE_MAX_PER_WINDOW)
    }
}

impl NoticeRateLimiter {
    pub fn new(window: Duration, max_per_window: usize) -> Self {
        Self {
            window,
            max_per_window,
            history: HashMap::new(),
        }
    }

    pub fn allow(&mut self, plugin_id: &str, now: Instant) -> bool {
        let queue = self.history.entry(plugin_id.to_string()).or_default();
        while let Some(&front) = queue.front() {
            if now.saturating_duration_since(front) >= self.window {
                queue.pop_front();
            } else {
                break;
            }
        }
        if queue.len() >= self.max_per_window {
            return false;
        }
        queue.push_back(now);
        true
    }

    pub fn remove_plugin(&mut self, plugin_id: &str) {
        self.history.remove(plugin_id);
    }
}

/// Decodes the WIT `background-spec` record directly from a Wasmtime [`Val`].
pub fn decode_background_spec_val(val: &Val) -> Result<BackgroundSpec, String> {
    let Val::Record(fields) = val else {
        return Err("background.spec: expected record".into());
    };
    let mut watches = Vec::new();
    let mut tasks = Vec::new();
    for (name, v) in fields {
        match name.as_str() {
            "watches" => {
                let Val::List(items) = v else {
                    return Err("background.spec.watches: expected list".into());
                };
                for item in items {
                    watches.push(decode_watch_def_val(item)?);
                }
            }
            "tasks" => {
                let Val::List(items) = v else {
                    return Err("background.spec.tasks: expected list".into());
                };
                for item in items {
                    tasks.push(decode_task_def_val(item)?);
                }
            }
            _ => {}
        }
    }
    Ok(BackgroundSpec { watches, tasks })
}

fn decode_watch_def_val(val: &Val) -> Result<WatchDef, String> {
    let Val::Record(fields) = val else {
        return Err("watch-def: expected record".into());
    };
    let mut id = String::new();
    let mut os = Vec::new();
    let mut interval_secs = 0u32;
    let mut timeout_secs = 0u32;
    for (name, v) in fields {
        match (name.as_str(), v) {
            ("id", Val::String(s)) => id = s.clone(),
            ("os", Val::List(items)) => {
                for item in items {
                    if let Val::Enum(s) = item {
                        os.push(TargetOs::from_wit_enum(s)?);
                    } else {
                        return Err("watch-def.os: expected os enum".into());
                    }
                }
            }
            ("interval-secs", Val::U32(n)) => interval_secs = *n,
            ("timeout-secs", Val::U32(n)) => timeout_secs = *n,
            _ => {}
        }
    }
    Ok(WatchDef { id, os, interval_secs, timeout_secs })
}

fn decode_task_def_val(val: &Val) -> Result<TaskDef, String> {
    let Val::Record(fields) = val else {
        return Err("task-def: expected record".into());
    };
    let mut id = String::new();
    let mut os = Vec::new();
    let mut label = String::new();
    let mut timeout_secs = 0u32;
    for (name, v) in fields {
        match (name.as_str(), v) {
            ("id", Val::String(s)) => id = s.clone(),
            ("os", Val::List(items)) => {
                for item in items {
                    if let Val::Enum(s) = item {
                        os.push(TargetOs::from_wit_enum(s)?);
                    } else {
                        return Err("task-def.os: expected os enum".into());
                    }
                }
            }
            ("label", Val::String(s)) => label = s.clone(),
            ("timeout-secs", Val::U32(n)) => timeout_secs = *n,
            _ => {}
        }
    }
    Ok(TaskDef { id, os, label, timeout_secs })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_and_clamps_background_spec() {
        let spec = BackgroundSpec {
            watches: vec![WatchDef {
                id: "arrays-pools".into(),
                os: vec![TargetOs::Darwin, TargetOs::Linux, TargetOs::Darwin],
                interval_secs: 5,
                timeout_secs: 999,
            }],
            tasks: vec![TaskDef {
                id: "scrub".into(),
                os: vec![TargetOs::Linux],
                label: "ZFS\nscrub".into(),
                timeout_secs: 0,
            }],
        };
        let valid = validate_background_spec(&spec).unwrap();
        assert_eq!(valid.watches[0].interval_secs, MIN_WATCH_INTERVAL_SECS);
        assert_eq!(valid.watches[0].timeout_secs, MAX_WATCH_TIMEOUT_SECS);
        assert_eq!(valid.watches[0].os, vec![TargetOs::Darwin, TargetOs::Linux]);
        assert!(os_matches(&valid.watches[0].os, "macos"));
        assert_eq!(valid.tasks[0].label, "ZFS scrub");
        assert_eq!(valid.tasks[0].timeout_secs, DEFAULT_TASK_TIMEOUT_SECS);
    }

    #[test]
    fn rejects_duplicate_and_invalid_ids() {
        let dup = BackgroundSpec {
            watches: vec![
                WatchDef { id: "a".into(), os: vec![], interval_secs: 60, timeout_secs: 10 },
                WatchDef { id: "a".into(), os: vec![], interval_secs: 120, timeout_secs: 10 },
            ],
            tasks: vec![],
        };
        assert!(validate_background_spec(&dup).is_err());

        let bad = BackgroundSpec {
            watches: vec![],
            tasks: vec![TaskDef { id: "../bad".into(), os: vec![], label: "x".into(), timeout_secs: 30 }],
        };
        assert!(validate_background_spec(&bad).is_err());

        assert!(!valid_identifier("."));
        assert!(!valid_identifier(".."));
        assert!(!valid_identifier(".hidden"));
        assert!(valid_identifier("smart.short-1_a"));
    }

    #[test]
    fn validates_notice_fields() {
        let ok = validate_notice(Notice {
            key: "md:md0".into(),
            level: NoticeSeverity::Warning,
            subject: "md0\x07 degraded".into(),
            body: "Check array".into(),
            kind: Some("storage.arrayDegraded".into()),
            params_json: Some(r#"{"array":"md0"}"#.into()),
            push: true,
        })
        .unwrap();
        assert_eq!(ok.subject, "md0  degraded");
        assert_eq!(ok.params_json.as_deref(), Some(r#"{"array":"md0"}"#));

        assert!(validate_notice(Notice {
            key: "bad key".into(),
            level: NoticeSeverity::Info,
            subject: "hi".into(),
            body: String::new(),
            kind: None,
            params_json: None,
            push: false,
        })
        .is_err());

        assert!(validate_notice(Notice {
            key: "ok".into(),
            level: NoticeSeverity::Info,
            subject: "hi".into(),
            body: String::new(),
            kind: None,
            params_json: Some("[1,2,3]".into()),
            push: false,
        })
        .is_err());
    }

    #[test]
    fn validates_schedule_inputs() {
        assert!(
            validate_schedule_input(
                "scrub",
                Some(TaskCadence::Weekly { weekday: 6, hour: 3, minute: 0 })
            )
            .is_ok()
        );
        assert!(
            validate_schedule_input(
                "scrub",
                Some(TaskCadence::Weekly { weekday: 7, hour: 3, minute: 0 })
            )
            .is_err()
        );
        assert!(
            validate_schedule_input(
                "scrub",
                Some(TaskCadence::Monthly { day: 28, hour: 23, minute: 59 })
            )
            .is_ok()
        );
        assert!(
            validate_schedule_input(
                "scrub",
                Some(TaskCadence::Monthly { day: 0, hour: 23, minute: 59 })
            )
            .is_err()
        );
        assert!(
            validate_schedule_input(
                "scrub",
                Some(TaskCadence::Monthly { day: 1, hour: 24, minute: 0 })
            )
            .is_err()
        );
        assert!(validate_schedule_input("scrub", None).is_ok());
    }

    #[test]
    fn rate_limiter_enforces_window() {
        let mut lim = NoticeRateLimiter::new(Duration::from_secs(60), 2);
        let t0 = Instant::now();
        assert!(lim.allow("lk.storage", t0));
        assert!(lim.allow("lk.storage", t0 + Duration::from_secs(10)));
        assert!(!lim.allow("lk.storage", t0 + Duration::from_secs(20)));
        assert!(lim.allow("lk.other", t0 + Duration::from_secs(20)));
        assert!(lim.allow("lk.storage", t0 + Duration::from_secs(61)));
    }
}
