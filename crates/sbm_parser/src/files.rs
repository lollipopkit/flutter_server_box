//! A filesystem through nothing but a POSIX shell: the commands the app's file
//! browser runs where SFTP cannot, and the reader for what they print.
//!
//! Two backends need it. SFTP escalates a refused operation through `sudo`,
//! where the protocol is no longer in play and only a command will do. SCP has
//! no protocol for metadata at all — it moves file *contents* — so this is its
//! normal path.
//!
//! A listing is five NUL-terminated fields per entry: `name`, `perm`, `type`,
//! `size`, `mtime`. NUL rather than a separator anybody types, because a
//! filename may contain everything else, newlines included. `find` and
//! `stat -c` rather than `ls -l`, whose output is meant for people, varies by
//! implementation and carries a locale-dependent date; both are in busybox and
//! toybox as well as coreutils, which matters — the machines that reach this
//! are the ones too small to run an SFTP subsystem.
//!
//! Every command with shell syntax of its own is handed to `sh` ([`posix`]):
//! SCP runs it in the account's login shell, and fish refuses `path=...` and
//! `if ...; then ...; fi` outright.

use crate::bench::posix;
use crate::script::shell_quote_unix as quote;
use crate::sudo::SudoEntry;

/// What a shell command run for the file browser is wrapped in when its
/// output is read: [`OUT_MARK`] opens it, so whatever a login banner or a
/// `.profile` printed ahead of it is dropped, and [`OK_MARK`] closes it only
/// when the command succeeded. Not words anybody types: a listing's own
/// output is searched for them.
pub const OUT_MARK: &str = "__sb_out__";
pub const OK_MARK: &str = "__sb_ok__";

/// `command` with its output between [`OUT_MARK`] and, when it succeeds,
/// [`OK_MARK`].
pub fn framed_command(command: &str) -> String {
    format!("printf \"%s\" {OUT_MARK}; {{ {command}; }} && printf \"%s\" {OK_MARK}")
}

/// What [`framed_command`]'s command printed, or `None` when it did not
/// finish: no opening mark, or no closing one.
pub fn unframe(output: &str) -> Option<&str> {
    let start = output.find(OUT_MARK)? + OUT_MARK.len();
    output[start..].strip_suffix(OK_MARK)
}

/// [`stat_command`] with only the opening mark: its answer is in its exit
/// code as well as its output, so it is not closed on success.
pub fn framed_stat_command(path: &str) -> String {
    format!("printf \"%s\" {OUT_MARK}; {}", stat_command(path))
}

/// [`resolved_stat_command`] with only the opening mark.
pub fn framed_resolved_stat_command(path: &str) -> String {
    format!("printf \"%s\" {OUT_MARK}; {}", resolved_stat_command(path))
}

/// [`resolve_path_command`] with only the opening mark, for unprivileged SCP
/// callers that inspect its exit code and [`STAT_DENIED_MARK`].
pub fn framed_resolve_path_command(path: &str) -> String {
    format!("printf \"%s\" {OUT_MARK}; {}", resolve_path_inner(path))
}

/// What came after [`OUT_MARK`], or the whole of `output` without one.
pub fn after_out_mark(output: &str) -> &str {
    output.find(OUT_MARK).map_or(output, |i| &output[i + OUT_MARK.len()..])
}

/// `path` as an operand no command reads as an option: a relative path that
/// begins with `-` is spelled `./-…`. For the commands here that take no `--`
/// (`find`, `mktemp`, `scp`) or are not given one.
fn operand(path: &str) -> String {
    if path.starts_with('-') { format!("./{path}") } else { path.to_owned() }
}

/// One directory level. `-exec … {} +` hands the whole batch to one shell
/// rather than starting one per file.
pub fn list_command(path: &str) -> String {
    format!(
        "find {} -mindepth 1 -maxdepth 1 -exec sh -c 'for path do {}done' sh {{}} +",
        quote(&operand(path)),
        // A file gone by the time its metadata is read is not reported: `find`
        // names what was there a moment ago, and /proc and /tmp churn.
        emit_record("path", "continue")
    )
}

/// What [`stat_command`] prints when there is nothing at the path. Compared
/// against the whole of stdout, so not a word a filename could be.
pub const STAT_ABSENT_MARK: &str = "__sb_absent__";
/// What [`stat_command`] prints when a directory on the way is not searchable,
/// so whether anything is there cannot be answered.
pub const STAT_DENIED_MARK: &str = "__sb_denied__";
pub const STAT_ABSENT_EXIT: i32 = 44;
pub const STAT_DENIED_EXIT: i32 = 13;

/// Walks from `${variable%/*}` up to the deepest reachable ancestor directory,
/// following symlinked ancestors (bounded to 40 hops, preserving trailing
/// newlines) so a symlink into an unsearchable directory resolves there and
/// reports denial rather than absence. Leaves the directory in `$dir`.
fn walk_reachable_ancestor(variable: &str) -> String {
    format!(
        "dir=${{{variable}%/*}}; [ \"$dir\" = \"${variable}\" ] && dir=.; [ -z \"$dir\" ] && dir=/; ahops=0; \
         while :; do \
         while [ -L \"$dir\" ] && [ \"$ahops\" -lt 40 ]; do \
         araw=$(readlink -n \"$dir\" 2>/dev/null && printf x) || break; \
         atarget=${{araw%x}}; \
         case \"$atarget\" in /*) dir=\"$atarget\" ;; \
         *) adir=${{dir%/*}}; [ \"$adir\" = \"$dir\" ] && adir=.; [ -z \"$adir\" ] && adir=/; dir=\"$adir/$atarget\" ;; esac; \
         ahops=$((ahops + 1)); \
         done; \
         if [ -L \"$dir\" ] && [ \"$ahops\" -ge 40 ]; then exit 1; fi; \
         if [ \"$dir\" = / ] || [ \"$dir\" = . ] || [ -e \"$dir\" ] || [ -L \"$dir\" ]; then break; fi; \
         next=${{dir%/*}}; [ \"$next\" = \"$dir\" ] && next=.; [ -z \"$next\" ] && next=/; dir=\"$next\"; \
         done; "
    )
}

/// Chases leaf symlinks on `$variable` up to 40 hops while preserving trailing
/// newlines in symlink targets. Exits 1 on a symlink loop (`hops >= 40` while
/// still a symlink).
fn chase_leaf_symlinks(variable: &str) -> String {
    format!(
        "hops=0; \
         while [ -L \"${variable}\" ] && [ \"$hops\" -lt 40 ]; do \
         raw=$(readlink -n \"${variable}\" 2>/dev/null && printf x) || break; \
         target=${{raw%x}}; \
         case \"$target\" in /*) {variable}=\"$target\" ;; \
         *) cdir=${{{variable}%/*}}; [ \"$cdir\" = \"${variable}\" ] && cdir=.; [ -z \"$cdir\" ] && cdir=/; {variable}=\"$cdir/$target\" ;; esac; \
         hops=$((hops + 1)); \
         done; \
         if [ -L \"${variable}\" ] && [ \"$hops\" -ge 40 ]; then exit 1; fi; "
    )
}

/// One path, or a marker saying why not.
///
/// "Nothing there" invites creating something and "you may not look" does
/// not, and `stat` fails alike for both, so the parent is tested separately:
/// only a parent this user can search makes an absence an absence. Each is
/// said on stdout and as an exit code, since a host that closes the channel
/// without an exit status leaves the code unsaid.
pub fn stat_command(path: &str) -> String {
    let quoted = quote(&operand(without_trailing_slash(path)));
    let vanished = format!("printf \"%s\" {STAT_ABSENT_MARK}; exit {STAT_ABSENT_EXIT}");
    posix(&format!(
        "path={quoted}; \
         if [ -e \"$path\" ] || [ -L \"$path\" ]; then {}\
         else {}\
         if [ ! -L \"$dir\" ] && {{ [ ! -d \"$dir\" ] || [ -x \"$dir\" ]; }}; then \
         printf \"%s\" {STAT_ABSENT_MARK}; exit {STAT_ABSENT_EXIT}; \
         else printf \"%s\" {STAT_DENIED_MARK}; exit {STAT_DENIED_EXIT}; fi; fi",
        emit_record("path", &vanished),
        walk_reachable_ancestor("path"),
    ))
}

/// [`stat_command`] following symlinks, so a link answers with its target's
/// kind, mode, size and modification time, and a dangling link answers absent.
pub fn resolved_stat_command(path: &str) -> String {
    let quoted = quote(&operand(without_trailing_slash(path)));
    let vanished = format!("printf \"%s\" {STAT_ABSENT_MARK}; exit {STAT_ABSENT_EXIT}");
    posix(&format!(
        "path={quoted}; \
         if [ -e \"$path\" ]; then {}\
         else \
         cur=\"$path\"; {}{}\
         if [ ! -L \"$cur\" ] && [ ! -L \"$dir\" ] && {{ [ ! -d \"$dir\" ] || [ -x \"$dir\" ]; }}; then \
         printf \"%s\" {STAT_ABSENT_MARK}; exit {STAT_ABSENT_EXIT}; \
         else printf \"%s\" {STAT_DENIED_MARK}; exit {STAT_DENIED_EXIT}; fi; fi",
        emit_resolved_record("path", &vanished),
        chase_leaf_symlinks("cur"),
        walk_reachable_ancestor("cur"),
    ))
}

/// [`stat_command`] or [`resolved_stat_command`] framed for `sudo`, where an
/// absent path still exits 0 so the caller distinguishes absence from a failed
/// command. Read back by [`parse_sudo_stat`].
pub fn sudo_stat_command(path: &str, follow_links: bool) -> String {
    let quoted = quote(&operand(without_trailing_slash(path)));
    let absent = format!("printf \"%s\" {STAT_ABSENT_MARK}");
    let body = if follow_links {
        format!(
            "path={quoted}; if [ -e \"$path\" ]; then {}else {absent}; fi",
            emit_resolved_record("path", &absent)
        )
    } else {
        format!(
            "path={quoted}; if [ -e \"$path\" ] || [ -L \"$path\" ]; then {}else {absent}; fi",
            emit_record_portable("path", &absent, false)
        )
    };
    framed_command(&posix(&body))
}

/// Reads what [`sudo_stat_command`] printed: `Ok(None)` when the path is
/// absent, `Ok(Some(record))` when present, `Err` when truncated or malformed.
pub fn parse_sudo_stat(output: &str) -> Result<Option<FileRecord>, String> {
    let inner = unframe(output).ok_or_else(|| "the stat output was not framed".to_owned())?;
    if inner.trim() == STAT_ABSENT_MARK {
        return Ok(None);
    }
    let mut records = parse_records(inner)?;
    if records.len() != 1 {
        return Err("expected one stat record".to_owned());
    }
    Ok(records.pop())
}

/// `${path##*/}` expands to nothing for `/dir/`, so a trailing separator
/// would leave the entry without a name. The root keeps its one slash, and is
/// named `/` by [`emit_record`].
fn without_trailing_slash(path: &str) -> &str {
    let mut end = path.len();
    while end > 1 && path.as_bytes()[end - 1] == b'/' {
        end -= 1;
    }
    &path[..end]
}

/// The five fields for the path in shell variable `variable`, shared so a
/// listing and a stat cannot drift apart.
///
/// Anything still there whose metadata could not be read fails the whole
/// command: a directory readable but not searchable lists every name and stats
/// none, and a failure is what offers the user sudo. `on_vanished` runs when
/// the path is gone, which neither caller counts as an error.
fn emit_record(variable: &str, on_vanished: &str) -> String {
    let r = format!("\"${variable}\"");
    format!(
        "name=${{{variable}##*/}}; [ -n \"$name\" ] || name=/; \
         if meta=$(stat -c \"%a %s %Y\" {r}); then \
         perm=${{meta%% *}}; rest=${{meta#* }}; \
         size=${{rest%% *}}; mtime=${{rest##* }}; \
         type=u; \
         [ -d {r} ] && type=d; \
         [ -f {r} ] && type=f; \
         [ -L {r} ] && type=l; \
         printf \"%s\\0%s\\0%s\\0%s\\0%s\\0\" \"$name\" \"$perm\" \"$type\" \"$size\" \"$mtime\"; \
         elif [ -e {r} ] || [ -L {r} ]; then exit 1; \
         else {on_vanished}; fi; "
    )
}

fn emit_resolved_record(variable: &str, on_vanished: &str) -> String {
    emit_record_portable(variable, on_vanished, true)
}

fn emit_record_portable(variable: &str, on_vanished: &str, follow_links: bool) -> String {
    let r = format!("\"${variable}\"");
    let deref = if follow_links { "-L " } else { "" };
    let pre_exists = if follow_links { format!("[ -e {r} ] && ") } else { String::new() };
    let post_exists = if follow_links { format!(" && [ -e {r} ]") } else { String::new() };
    let link_type = if follow_links { "" } else { &format!("[ -L {r} ] && type=l; ") };
    let still_there = if follow_links {
        format!("[ -e {r} ]")
    } else {
        format!("[ -e {r} ] || [ -L {r} ]")
    };
    format!(
        "name=${{{variable}##*/}}; [ -n \"$name\" ] || name=/; \
         if {pre_exists}meta=$(stat {deref}-c \"%a %s %Y\" {r} 2>/dev/null || stat {deref}-f \"%Mp%Lp %z %m\" {r} 2>/dev/null){post_exists}; then \
         perm=${{meta%% *}}; rest=${{meta#* }}; \
         size=${{rest%% *}}; mtime=${{rest##* }}; \
         type=u; \
         [ -d {r} ] && type=d; \
         [ -f {r} ] && type=f; \
         {link_type}\
         printf \"%s\\0%s\\0%s\\0%s\\0%s\\0\" \"$name\" \"$perm\" \"$type\" \"$size\" \"$mtime\"; \
         elif {still_there}; then exit 1; \
         else {on_vanished}; fi; "
    )
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum FileKind {
    Dir,
    Link,
    File,
    /// A socket, a fifo, a device.
    Other,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FileRecord {
    pub name: String,
    pub kind: FileKind,
    /// Files only: a directory's size is not the size of what is in it.
    pub size: Option<i64>,
    /// Seconds since the epoch.
    pub mtime: Option<i64>,
    pub mode: Option<u32>,
}

/// Every entry [`list_command`] or [`stat_command`] printed.
///
/// Fails closed. A record cut short means the listing was, and a short listing
/// that reads as complete is what a caller reports as empty or deletes into; a
/// field that is not what the command prints means the output is not its. The
/// commands never print an empty name (the root is `/`), so one is refused.
pub fn parse_records(output: &str) -> Result<Vec<FileRecord>, String> {
    let mut parts: Vec<&str> = output.split('\0').collect();
    // The command's own trailing NUL leaves one empty string. Split rather than
    // filtered: an empty field is still a field.
    if parts.last() == Some(&"") {
        parts.pop();
    }
    if !parts.len().is_multiple_of(5) {
        return Err("the listing ended mid-record".to_owned());
    }
    parts
        .chunks(5)
        .map(|f| {
            if f[0].is_empty() {
                return Err("an entry with no name".to_owned());
            }
            let kind = match f[2] {
                "d" => FileKind::Dir,
                "l" => FileKind::Link,
                "f" => FileKind::File,
                "u" => FileKind::Other,
                other => return Err(format!("unknown entry type \"{other}\"")),
            };
            let size = number(f[3], 10, false, "size")?;
            // `stat -c %a` prints the permission bits and nothing wider: a
            // value past them is not its output, and would not survive a cast.
            let mode = number(f[1], 8, false, "mode")?;
            if mode.is_some_and(|m| !(0..=0o7777).contains(&m)) {
                return Err(format!("unreadable mode \"{}\"", f[1]));
            }
            Ok(FileRecord {
                name: f[0].to_owned(),
                kind,
                size: if kind == FileKind::File { size } else { None },
                // Before 1970 is a time `stat` can print; nothing else here is.
                mtime: number(f[4], 10, true, "mtime")?,
                mode: mode.map(|m| m as u32),
            })
        })
        .collect()
}

/// Empty is a field the far side left blank; anything else that is not the
/// digits `stat` prints — a sign, a space, a letter — is not this command's
/// output. A `-` only where `negative` allows one.
fn number(field: &str, radix: u32, negative: bool, what: &str) -> Result<Option<i64>, String> {
    if field.is_empty() {
        return Ok(None);
    }
    let digits = if negative { field.strip_prefix('-').unwrap_or(field) } else { field };
    let unreadable = || format!("unreadable {what} \"{field}\"");
    if digits.is_empty() || !digits.chars().all(|c| c.is_digit(radix)) {
        return Err(unreadable());
    }
    i64::from_str_radix(field, radix).map(Some).map_err(|_| unreadable())
}

/// `mv`, refusing a destination that is a directory: `mv a b` moves `a` into
/// `b` when it is one, where SFTP's own rename refuses. The path reaches
/// `printf` as its argument, never inside a double-quoted string.
///
/// Without `replace`, an occupied destination is refused and nothing is
/// created there first. A regular file is committed with `ln` (`link(2)`,
/// which fails on any existing name) and its old name then unlinked, so a name
/// taken after the check is never replaced. A directory, or a file on a
/// filesystem with no hard links, is moved with `mv -n` after the check, whose
/// own no-clobber check is the only guard left: `rename(2)` refuses a
/// non-empty directory in the way, and a file has a window as wide as `mv`'s
/// check.
///
/// `ln` and `mv` both treat a directory at the destination as a container. So
/// what is inside one there under the source's name is compared with the
/// source's inode afterwards: what this command put there is taken back out
/// and refused as occupied. Otherwise a link made is the commit once the old
/// name is unlinked (when it cannot be, the link made is taken back and the
/// command fails), and a move is one when the source is gone and the
/// destination there (an inode a move across filesystems or a FUSE mount does
/// not keep).
pub fn rename_command(from: &str, to: &str, replace: bool) -> String {
    let target = quote(to);
    let source = quote(from);
    let guard = format!("if [ -d {target} ]; then printf \"%s: is a directory\\n\" {target} >&2; exit 1; fi");
    if replace {
        return posix(&format!("{guard}; mv -- {source} {target}"));
    }
    let base = without_trailing_slash(from).rsplit('/').next().unwrap_or(from);
    let inside = quote(&format!("{}/{base}", without_trailing_slash(to)));
    let exists = format!("printf \"%s: exists\\n\" {target} >&2; exit 1");
    let taken = format!("[ -e {target} ] || [ -L {target} ]");
    posix(&format!(
        "if {taken}; then {exists}; fi; \
         ino=$(ls -di -- {source}) || exit 1; set -- $ino; ino=$1; linked=; \
         if [ -f {source} ] && [ ! -L {source} ] && ln -- {source} {target} 2>/dev/null; then linked=1; \
         elif {taken}; then {exists}; \
         else mv -n -- {source} {target} || [ -e {source} ] || [ -L {source} ] || exit 1; fi; \
         set -- $(ls -di -- {inside} 2>/dev/null); \
         if [ \"$1\" = \"$ino\" ]; then if [ -n \"$linked\" ]; then rm -f -- {inside}; else mv -n -- {inside} {source}; fi; {exists}; fi; \
         if [ -n \"$linked\" ]; then if rm -f -- {source}; then exit 0; fi; \
         set -- $(ls -di -- {target} 2>/dev/null); if [ \"$1\" = \"$ino\" ]; then rm -f -- {target}; fi; exit 1; fi; \
         if {{ [ -e {target} ] || [ -L {target} ]; }} && [ ! -e {source} ] && [ ! -L {source} ]; then exit 0; fi; \
         {exists}"
    ))
}

/// `mkdir`, with `-p` where a second attempt after a partial failure is worth
/// more than refusing a directory that is already there.
pub fn mkdir_command(path: &str, parents: bool) -> String {
    let flag = if parents { " -p" } else { "" };
    format!("mkdir{flag} -- {}", quote(path))
}

/// Removes `path`. `is_dir` is what a stat said, or `None` where it could not
/// be asked, in which case the shell decides — keeping the caller's choice of
/// recursion, since a stat this account was refused is not consent for `rm -r`.
/// A link to a directory is unlinked, never handed to `rmdir`.
///
/// `force` is `rm -f` wherever the path may be a file. A directory a stat has
/// already confirmed is removed without it, so a failure inside the tree is
/// reported rather than silenced.
pub fn remove_command(path: &str, is_dir: Option<bool>, recursive: bool, force: bool) -> String {
    let q = quote(path);
    let rm = if force { "rm -f" } else { "rm" };
    match (is_dir, recursive) {
        (Some(true), true) => format!("rm -r -- {q}"),
        (Some(true), false) => format!("rmdir -- {q}"),
        (Some(false), _) => format!("{rm} -- {q}"),
        (None, true) => format!("{} -- {q}", if force { "rm -rf" } else { "rm -r" }),
        (None, false) => posix(&format!("if [ -d {q} ] && [ ! -L {q} ]; then rmdir -- {q}; else {rm} -- {q}; fi")),
    }
}

pub fn chmod_command(path: &str, mode: u32) -> String {
    format!("chmod {mode:o} -- {}", quote(path))
}

/// The file's size in bytes, read by [`parse_size`].
pub fn size_command(path: &str) -> String {
    format!("wc -c < {}", quote(path))
}

pub fn parse_size(output: &str) -> Option<i64> {
    output.trim().parse().ok()
}

pub fn read_command(path: &str) -> String {
    format!("cat {}", quote(&operand(path)))
}

/// Writes base64 `data` to `path` through `tee`, so it works under `sudo`
/// where a redirection would be the unprivileged shell's.
pub fn write_base64_command(data: &str, path: &str) -> String {
    format!("printf '%s' {} | base64 -d | tee {} > /dev/null", quote(data), quote(path))
}

/// `inner` run as root, the password on `sudo -S`'s stdin through `printf`, a
/// shell builtin, so it never becomes a process argument.
pub fn sudo_command(inner: &str, password: &str) -> String {
    let sh = format!("-- sh -c {}", quote(&format!("({inner}) 2>&1")));
    format!("printf '%s\\n' {} | {}", quote(password), SudoEntry::SudoPassword.wrap(&sh))
}

const SUDO_HEREDOC_EOF: &str = "__SB_SUDO_B64_EOF__";

/// Resolves symlinks on `path` when it is a link, framed for reading back by
/// [`parse_resolved_path`].
pub fn resolve_path_command(path: &str) -> String {
    framed_command(&resolve_path_inner(path))
}

fn resolve_path_inner(path: &str) -> String {
    let q = quote(&operand(without_trailing_slash(path)));
    let body = format!(
        "p={q}; cur=\"$p\"; {}{}\
         if [ -L \"$cur\" ] || [ -L \"$dir\" ] || {{ [ -d \"$dir\" ] && [ ! -x \"$dir\" ]; }}; then \
         printf \"%s\" {STAT_DENIED_MARK}; exit {STAT_DENIED_EXIT}; fi; \
         rraw=$(readlink -nf \"$cur\" 2>/dev/null && printf x) && r=${{rraw%x}} && [ -n \"$r\" ] && cur=\"$r\"; \
         printf '%s' \"$cur\"",
        chase_leaf_symlinks("cur"),
        walk_reachable_ancestor("cur"),
    );
    posix(&body)
}

/// Reads back the path [`resolve_path_command`] printed.
pub fn parse_resolved_path(output: &str) -> Result<String, String> {
    let inner = unframe(output).ok_or_else(|| "the resolved path output was not framed".to_owned())?;
    if inner.is_empty() {
        return Err("empty resolved path".to_owned());
    }
    Ok(inner.to_owned())
}

/// Binary-safe framed read of a regular file (following symlinks) bounded by
/// `max_bytes`, decoded by [`parse_sudo_read`].
///
/// Prints the file's size on the first line and transmits base64 only when that
/// size fits within `max_bytes` (capped at `max_bytes + 1` bytes so a file that
/// grows past the limit mid-read is caught without streaming the whole file).
pub fn sudo_read_command(path: &str, max_bytes: u64) -> String {
    let q = quote(&operand(path));
    let cap = max_bytes.saturating_add(1);
    // POSIX `sh` lacks `pipefail`, so a vanished file or read `EIO` in `head`
    // would otherwise be masked by `base64` exiting 0 and still printing
    // `OK_MARK`. Routing `base64`'s stdout through fd 4 and capturing `head`'s
    // success sentinel on fd 3 fails closed without temp files.
    let body = format!(
        "set -e; p={q}; \
         if [ -d \"$p\" ]; then exit {READ_IS_DIR_EXIT}; fi; \
         if [ ! -f \"$p\" ]; then exit {READ_MISSING_EXIT}; fi; \
         size=$(stat -L -c %s \"$p\" 2>/dev/null || stat -L -f %z \"$p\" 2>/dev/null) || exit; \
         printf '%s\\n' \"$size\"; \
         if [ \"$size\" -le {max_bytes} ]; then \
         exec 4>&1; \
         ok=$({{ {{ head -c {cap} < \"$p\" 4>&- && printf ok >&3; }} | base64 >&4; }} 3>&1); \
         exec 4>&-; \
         [ \"$ok\" = ok ]; \
         fi"
    );
    framed_command(&posix(&body))
}

/// Decodes [`sudo_read_command`]'s output into `(reported_size, bytes)`.
///
/// When `reported_size > max_bytes`, `bytes` is empty so callers can surface
/// the size limit without materializing the payload; when the file grew past
/// `max_bytes` during the read, `reported_size` reflects the `> max_bytes`
/// byte count read before stopping. Truncation and read errors fail closed at
/// the shell level (omitting [`OK_MARK`]), while Linux `sysfs` pseudo-files
/// (whose `stat` reports `PAGE_SIZE` for a short payload) still decode cleanly.
pub fn parse_sudo_read(output: &str, max_bytes: u64) -> Result<(u64, Vec<u8>), String> {
    use base64::Engine;
    let inner = unframe(output).ok_or_else(|| "the file read output was not framed".to_owned())?;
    let (size_str, rest) = inner
        .split_once('\n')
        .filter(|(s, _)| !s.is_empty())
        .ok_or_else(|| "malformed file read header".to_owned())?;
    let size: u64 = size_str.trim().parse().map_err(|_| "an invalid file size".to_owned())?;
    if size > max_bytes {
        return Ok((size, Vec::new()));
    }
    let encoded: String = rest.chars().filter(|c| !c.is_whitespace()).collect();
    let data = base64::engine::general_purpose::STANDARD
        .decode(encoded)
        .map_err(|_| "malformed base64 file data".to_owned())?;
    if data.len() as u64 > max_bytes {
        return Ok((data.len() as u64, Vec::new()));
    }
    Ok((data.len() as u64, data))
}

/// Script fed on `stdin` to `cat | sh` (`SshExec.runSudo`), so the base64
/// payload stays out of both the remote login shell's and `sudo`'s `argv`
/// (`MAX_ARG_STRLEN`), stages into an exclusive `0600` file, resolves symlinks
/// (failing when symlink resolution fails or the target's parent directory does
/// not exist, and creating the target file while keeping the symlink when its
/// parent directory exists), and atomically replaces `path` while restoring
/// ownership before mode so set-ID bits survive `chown`.
pub fn sudo_atomic_write_script(path: &str, data: &str, password: &str) -> String {
    let clean_b64: String = data.chars().filter(|c| c.is_ascii_alphanumeric() || matches!(c, '+' | '/' | '=')).collect();
    let q = quote(&operand(path));
    let install = r#"set -e
p=__PATH__
staged="$1"
hops=0
while [ -L "$p" ] && [ "$hops" -lt 40 ]; do
  if ! raw=$(readlink -n "$p" && printf x); then
    printf '%s: failed to resolve symbolic link\n' "$p" >&2
    exit 1
  fi
  target=${raw%x}
  if [ -z "$target" ]; then
    printf '%s: empty symbolic link target\n' "$p" >&2
    exit 1
  fi
  case "$target" in
    /*) p="$target" ;;
    *) pdir=${p%/*}; [ "$pdir" = "$p" ] && pdir=.; [ -z "$pdir" ] && pdir=/; p="$pdir/$target" ;;
  esac
  hops=$((hops + 1))
done
if [ -L "$p" ]; then
  printf '%s: too many levels of symbolic links\n' "$p" >&2
  exit 1
fi
pdir=${p%/*}; [ "$pdir" = "$p" ] && pdir=.; [ -z "$pdir" ] && pdir=/
if [ ! -d "$pdir" ]; then
  printf '%s: No such file or directory\n' "$pdir" >&2
  exit 1
fi
if [ -d "$p" ]; then printf '%s: is a directory\n' "$p" >&2; exit 1; fi
tmp=$(mktemp "$p.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT HUP INT TERM
cp -- "$staged" "$tmp"
owner=
if [ -f "$p" ]; then
  mode=$(stat -c %a "$p" 2>/dev/null || stat -f '%Mp%Lp' "$p" 2>/dev/null) || mode=
  owner=$(stat -c %u:%g "$p" 2>/dev/null || stat -f %u:%g "$p" 2>/dev/null) || owner=
else
  mode=$(printf '%o' $(( 0666 & ~0$(umask) ))) || mode=
fi
if [ -n "$owner" ]; then chown "$owner" "$tmp" || :; fi
if [ -n "$mode" ]; then chmod "$mode" "$tmp" || :; fi
meta=$(stat -c '%a %s %Y' "$tmp" 2>/dev/null || stat -f '%Mp%Lp %z %m' "$tmp" 2>/dev/null) || meta=
mv -f -- "$tmp" "$p"
trap - EXIT HUP INT TERM
if [ -n "$meta" ]; then
  name=${p##*/}; [ -n "$name" ] || name=/
  perm=${meta%% *}; rest=${meta#* }; size=${rest%% *}; mtime=${rest##* }
  printf '%s%s\0%s\0f\0%s\0%s\0%s' '__OUT__' "$name" "$perm" "$size" "$mtime" '__OK__'
fi"#
        // Markers first: a destination named `__OUT__` must stay that name.
        .replace("__OUT__", OUT_MARK)
        .replace("__OK__", OK_MARK)
        .replace("__PATH__", &q);
    let root_cmd = format!(
        "-- sh -c {} sh \"$staged\"",
        quote(&format!("({install}) 2>&1"))
    );
    format!(
        "staged=$(mktemp \"${{TMPDIR:-/tmp}}/sb-sudo.XXXXXX\") || exit 1\n\
         chmod 600 \"$staged\" || {{ rm -f -- \"$staged\"; exit 1; }}\n\
         if ! base64 -d <<'{SUDO_HEREDOC_EOF}' > \"$staged\"\n\
         {clean_b64}\n\
         {SUDO_HEREDOC_EOF}\n\
         then rm -f -- \"$staged\"; exit 1; fi\n\
         printf '%s\\n' {} | {}\n\
         rc=$?\n\
         rm -f -- \"$staged\"\n\
         exit $rc",
        quote(password),
        SudoEntry::SudoPassword.wrap(&root_cmd)
    )
}

/// The account's `passwd` line, read by [`parse_home`].
pub fn home_command(user: &str) -> String {
    format!("getent passwd -- {}", quote(user))
}

/// The home directory field, when it is an absolute path.
pub fn parse_home(output: &str) -> Option<String> {
    let home = output.trim().split(':').nth(5)?.trim();
    home.starts_with('/').then(|| home.to_owned())
}

/// Where a user's home usually is, for a server that would not say.
pub fn fallback_home(user: &str) -> String {
    if user == "root" {
        "/root".to_owned()
    } else {
        format!("/home/{user}")
    }
}

/// Exits 0 when this user may write into `dir`.
pub fn writable_command(dir: &str) -> String {
    format!("test -w {}", quote(dir))
}

/// `command` in `dir`, for a terminal opened there.
pub fn in_dir_command(dir: &str, command: &str) -> String {
    format!("cd {} && {command}", quote(dir))
}

/// The user's configured editor on `path`. The editor is a command line the
/// user wrote, so it goes in as written.
pub fn editor_command(editor: &str, path: &str, sudo: bool) -> String {
    let sudo = if sudo { "sudo " } else { "" };
    format!("{sudo}{editor} {}", quote(&operand(path)))
}

/// From oh-my-zsh's `extract` plugin. Order matters: the first suffix that
/// matches wins, so `tar.gz` is listed before `gz`.
const EXTRACT: &[(&str, &str)] = &[
    ("tar.gz", "tar zxvf FILE"),
    ("tgz", "tar zxvf FILE"),
    ("tar.bz2", "tar jxvf FILE"),
    ("tbz2", "tar jxvf FILE"),
    ("tar.xz", "tar --xz -xvf FILE"),
    ("txz", "tar --xz -xvf FILE"),
    ("tar.lzma", "tar --lzma -xvf FILE"),
    ("tlz", "tar --lzma -xvf FILE"),
    ("tar.zst", "tar --zstd -xvf FILE"),
    ("tzst", "tar --zstd -xvf FILE"),
    ("tar", "tar xvf FILE"),
    ("tar.lz", "tar xvf FILE"),
    ("tar.lz4", "lz4 -c -d FILE | tar xvf - "),
    ("gz", "gunzip FILE"),
    ("bz2", "bunzip2 FILE"),
    ("xz", "unxz FILE"),
    ("lzma", "unlzma FILE"),
    ("z", "uncompress FILE"),
    ("zip", "unzip FILE"),
    ("war", "unzip FILE"),
    ("jar", "unzip FILE"),
    ("ear", "unzip FILE"),
    ("sublime-package", "unzip FILE"),
    ("ipa", "unzip FILE"),
    ("ipsw", "unzip FILE"),
    ("apk", "unzip FILE"),
    ("xpi", "unzip FILE"),
    ("aar", "unzip FILE"),
    ("whl", "unzip FILE"),
    ("rar", "unrar x -ad FILE"),
    ("rpm", "rpm2cpio FILE | cpio --quiet -id"),
    ("7z", "7za x FILE"),
    ("zst", "unzstd FILE"),
    ("cab", "cabextract FILE"),
    ("exe", "cabextract FILE"),
    ("cpio", "cpio -idmvF FILE"),
    ("obscpio", "cpio -idmvF FILE"),
    ("zpaq", "zpaq x FILE"),
];

/// The command that unpacks `path` where it is, or `None` for a file this does
/// not know how to unpack.
pub fn extract_command(path: &str) -> Option<String> {
    EXTRACT
        .iter()
        .find(|(ext, _)| path.ends_with(&format!(".{ext}")))
        .map(|(_, command)| command.replace("FILE", &quote(&operand(path))))
}

/// The far side of an SCP download: `scp -f` sends `path` over the channel.
pub fn scp_source_command(path: &str) -> String {
    format!("scp -f {}", quote(&operand(path)))
}

/// The far side of an SCP upload: `scp -t` receives into `path`.
pub fn scp_sink_command(path: &str) -> String {
    format!("scp -t {}", quote(&operand(path)))
}

/// [`capped_read_command`]'s exit code for a path that is a directory.
pub const READ_IS_DIR_EXIT: i32 = 45;
/// [`capped_read_command`]'s exit code for nothing at the path.
pub const READ_MISSING_EXIT: i32 = 44;

/// The size of `path` on one line, then its first `max_bytes` bytes as
/// base64, read by [`parse_capped_read`]. A directory and a missing path have
/// exit codes of their own: a directory is not "no such file", and telling a
/// caller so would invite it to create a path that already exists.
pub fn capped_read_command(path: &str, max_bytes: u64) -> String {
    format!(
        "set -e\np={}\nif [ -d \"$p\" ]; then exit {READ_IS_DIR_EXIT}; fi\nif [ ! -f \"$p\" ]; then exit {READ_MISSING_EXIT}; fi\nsize=$(wc -c < \"$p\") || exit\nprintf '%s\\n' \"$size\"\nhead -c {max_bytes} \"$p\" | base64 | tr -d \"\\n\"",
        quote(&operand(path))
    )
}

/// The file's whole size and the bytes [`capped_read_command`] sent with the
/// same `max_bytes`. Fewer bytes than the size and the cap allow is a reply cut
/// short, even where what arrived still decodes, and is refused.
pub fn parse_capped_read(output: &str, max_bytes: u64) -> Result<(u64, Vec<u8>), String> {
    use base64::Engine;
    let (size, encoded) = output
        .split_once('\n')
        .filter(|(size, _)| !size.is_empty())
        .ok_or("malformed file data")?;
    let size: u64 = size.trim().parse().map_err(|_| "an invalid file size")?;
    let encoded: String = encoded.chars().filter(|c| !c.is_whitespace()).collect();
    let data = base64::engine::general_purpose::STANDARD
        .decode(encoded)
        .map_err(|_| "malformed file data")?;
    if data.len() as u64 != size.min(max_bytes) {
        return Err("truncated file data".to_owned());
    }
    Ok((size, data))
}

/// Replaces `path` with the base64 on stdin, atomically: written beside it and
/// moved onto it, so a write that fails halfway leaves the original. A
/// directory is refused rather than having the copy filed inside it.
///
/// The staged copy is `mktemp`'s: created exclusively under a name nobody can
/// predict, so nothing planted beside the target — a symlink to another file —
/// is opened in its place. It starts `0600`, so it then takes the existing
/// file's mode, or for a new file the one the umask gives (best effort: the
/// bytes are written either way).
pub fn atomic_write_command(path: &str) -> String {
    format!(
        "set -e\np={}\nif [ -d \"$p\" ]; then printf '%s: is a directory\\n' \"$p\" >&2; exit 1; fi\ntmp=$(mktemp \"$p.XXXXXX\")\ntrap 'rm -f -- \"$tmp\"' EXIT HUP INT TERM\nbase64 -d > \"$tmp\"\nif [ -f \"$p\" ]; then\n  mode=$(stat -c %a \"$p\" 2>/dev/null) || mode=\nelse\n  mode=$(printf '%o' $(( 0666 & ~0$(umask) ))) || mode=\nfi\nif [ -n \"$mode\" ]; then chmod \"$mode\" \"$tmp\" || :; fi\nmv -f -- \"$tmp\" \"$p\"\ntrap - EXIT HUP INT TERM",
        // `mktemp`'s template and `stat`'s and `chmod`'s operands begin as
        // the path does.
        quote(&operand(path))
    )
}

/// Lists this account's terminal shells (session leaders on a terminal, as
/// sshd and the agent's PTY start them), each with its start time and working
/// directory, and the clock to read the start times by. Run on a channel of
/// its own, never typed into the terminal; its own session is left out.
/// Linux (`/proc`); elsewhere it lists nothing.
const TERMINAL_SHELLS_SCRIPT: &str = r#"t=$(getconf CLK_TCK 2>/dev/null || echo 100)
read -r up _ < /proc/uptime || exit 0
me=$(cut -d')' -f2 /proc/$$/stat | awk '{print $4}')
for d in /proc/[0-9]*; do
  [ -O "$d" ] || continue
  s=$(cat "$d/stat" 2>/dev/null) || continue
  p=${d#/proc/}
  s=${s##*) }
  set -- $s
  [ "$4" = "$p" ] && [ "$5" != 0 ] && [ "$p" != "$me" ] || continue
  c=$(readlink "$d/cwd" 2>/dev/null) || continue
  printf 'shell %s %s\n' "${20}" "$c"
done
printf 'clock %s %s\n' "$up" "$t"
"#;

/// [`TERMINAL_SHELLS_SCRIPT`] as one command, whatever the login shell is
/// (an exec channel hands it to the account's shell, which may be fish).
pub fn terminal_shells_command() -> String {
    format!("sh -c {}", crate::script::shell_quote_unix(TERMINAL_SHELLS_SCRIPT))
}

/// The working directory of the shell in [`terminal_shells_command`]'s
/// output that started `age_secs` ago (the terminal's own, by when it was
/// opened). `None` without one within a few seconds of it, or with two too
/// close to tell apart.
pub fn terminal_shell_cwd(output: &str, age_secs: f64) -> Option<String> {
    const WITHIN: f64 = 5.0;
    const APART: f64 = 1.0;
    let mut clock = None;
    let mut shells = Vec::new();
    for line in output.lines().map(|l| l.trim_end_matches('\r')) {
        if let Some(rest) = line.strip_prefix("clock ") {
            let (up, tick) = rest.split_once(' ')?;
            clock = Some((up.parse::<f64>().ok()?, tick.trim().parse::<f64>().ok().filter(|t| *t > 0.0)?));
        } else if let Some(rest) = line.strip_prefix("shell ") {
            let Some((start, cwd)) = rest.split_once(' ') else { continue };
            let Ok(start) = start.parse::<f64>() else { continue };
            if cwd.starts_with('/') && !cwd.ends_with(" (deleted)") {
                shells.push((start, cwd));
            }
        }
    }
    let (up, tick) = clock?;
    let mut near: Vec<(f64, &str)> = shells
        .into_iter()
        .map(|(start, cwd)| (((up - start / tick) - age_secs).abs(), cwd))
        .filter(|(off, _)| *off <= WITHIN)
        .collect();
    near.sort_by(|a, b| a.0.total_cmp(&b.0));
    match near.as_slice() {
        [(_, cwd)] => Some((*cwd).to_string()),
        [(a, cwd), (b, _), ..] if b - a > APART => Some((*cwd).to_string()),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_framed_command_is_read_past_a_banner_and_only_when_it_finished() {
        assert_eq!(framed_command("ls"), "printf \"%s\" __sb_out__; { ls; } && printf \"%s\" __sb_ok__");
        assert_eq!(unframe("motd\n__sb_out__a\nb\n__sb_ok__"), Some("a\nb\n"));
        assert_eq!(unframe("__sb_out__half"), None);
        assert_eq!(unframe("no marks__sb_ok__"), None);
        assert_eq!(after_out_mark("motd__sb_out__x"), "x");
        assert_eq!(after_out_mark("x"), "x");
        assert!(framed_stat_command("/a").starts_with("printf \"%s\" __sb_out__; "));
    }

    #[test]
    fn the_terminal_shell_is_the_one_opened_as_long_ago() {
        // Uptime 1000 s at 100 ticks: started 970 s and 600 s into it.
        let out = "shell 97000 /srv/app\r\nshell 60000 /home/lk\nshell 97050 /tmp/gone (deleted)\nclock 1000.00 100\n";
        assert_eq!(terminal_shell_cwd(out, 31.0).as_deref(), Some("/srv/app"));
        assert_eq!(terminal_shell_cwd(out, 400.0).as_deref(), Some("/home/lk"));
        // None near enough.
        assert_eq!(terminal_shell_cwd(out, 120.0), None);
        // Two opened within a second of each other: not guessed.
        let twins = "shell 97000 /a\nshell 97050 /b\nclock 1000 100\n";
        assert_eq!(terminal_shell_cwd(twins, 30.0), None);
        // A system without /proc answers no clock.
        assert_eq!(terminal_shell_cwd("", 1.0), None);
    }
}

