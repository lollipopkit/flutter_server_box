//! Filesystem steps the app and the agent both need and `std` does not offer.

use std::io;
use std::path::Path;

/// Renames `from` to `to`, failing with [`io::ErrorKind::AlreadyExists`] when
/// anything is at `to` (a file, a directory, or a dangling link).
///
/// Uses the filesystem's atomic non-replacing primitive where supported:
/// `renameat2(RENAME_NOREPLACE)` on Linux and Android, `renameatx_np(RENAME_EXCL)`
/// on Apple, and `MoveFileExW` without `MOVEFILE_REPLACE_EXISTING` on Windows.
/// On those filesystems, a name another process creates concurrently is never
/// replaced and nothing is created at `to` before the move.
///
/// Where the filesystem refuses the flag (Android's shared storage before its
/// FUSE daemon supported it, some network mounts, other Unixes), falls back to
/// checking `to` without following links (`symlink_metadata`) and then calling
/// `std::fs::rename`: that fallback is not atomic, so a name created between
/// the check and the rename can be replaced. Kept rather than returning
/// `Unsupported`, since refusing would leave those filesystems with no way to
/// commit at all.
pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
    imp::rename_no_replace(from, to)
}

/// Bytes an unprivileged process may still write on the filesystem holding
/// `path` (which must exist): what is free less what is reserved for root.
pub fn available_space(path: &Path) -> io::Result<u64> {
    imp::available_space(path)
}

#[cfg(unix)]
mod imp {
    use std::io;
    use std::path::Path;

    pub fn available_space(path: &Path) -> io::Result<u64> {
        let st = rustix::fs::statvfs(path)?;
        Ok(st.f_bavail.saturating_mul(st.f_frsize))
    }

    #[cfg(any(target_os = "linux", target_os = "android", target_vendor = "apple"))]
    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        use rustix::fs::{CWD, RenameFlags, renameat_with};
        use rustix::io::Errno;
        match renameat_with(CWD, from, CWD, to, RenameFlags::NOREPLACE) {
            Ok(()) => Ok(()),
            Err(e) if [Errno::INVAL, Errno::NOSYS, Errno::NOTSUP, Errno::OPNOTSUPP].contains(&e) => {
                super::checked_rename(from, to)
            }
            Err(e) => Err(e.into()),
        }
    }

    #[cfg(not(any(target_os = "linux", target_os = "android", target_vendor = "apple")))]
    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        super::checked_rename(from, to)
    }
}

#[cfg(windows)]
mod imp {
    use std::ffi::OsString;
    use std::io;
    use std::os::windows::ffi::{OsStrExt, OsStringExt};
    use std::path::Path;
    use windows_sys::Win32::Foundation::ERROR_ACCESS_DENIED;
    use windows_sys::Win32::Storage::FileSystem::MoveFileExW;

    pub fn available_space(path: &Path) -> io::Result<u64> {
        use windows_sys::Win32::Storage::FileSystem::GetDiskFreeSpaceExW;
        let path_w = wide(path)?;
        let mut available = 0u64;
        // SAFETY: a NUL-terminated path and an out pointer to a local; the
        // two totals not asked for are null, which the call allows.
        if unsafe { GetDiskFreeSpaceExW(path_w.as_ptr(), &mut available, std::ptr::null_mut(), std::ptr::null_mut()) } == 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(available)
    }

    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        let (from_w, to_w) = (wide(from)?, wide(to)?);
        // No `MOVEFILE_REPLACE_EXISTING`: an existing `to` fails the call,
        // with "access denied" rather than "exists" when it is a directory.
        if unsafe { MoveFileExW(from_w.as_ptr(), to_w.as_ptr(), 0) } == 0 {
            let e = io::Error::last_os_error();
            let to_ext = OsString::from_wide(&to_w[..to_w.len() - 1]);
            if e.raw_os_error() == Some(ERROR_ACCESS_DENIED as i32)
                && std::fs::symlink_metadata(&to_ext).is_ok()
            {
                return Err(io::ErrorKind::AlreadyExists.into());
            }
            return Err(e);
        }
        Ok(())
    }

    /// `path` absolute, in the extended-length form (`\\?\`, `\\?\UNC\`),
    /// so a path past `MAX_PATH` that `std` staged into is accepted here too;
    /// NUL-terminated, and refused when it holds a NUL of its own.
    fn wide(path: &Path) -> io::Result<Vec<u16>> {
        if path.as_os_str().encode_wide().any(|c| c == 0) {
            return Err(io::Error::new(io::ErrorKind::InvalidInput, "path contains a NUL"));
        }
        let abs = std::path::absolute(path)?;
        let raw: Vec<u16> = abs.as_os_str().encode_wide().collect();
        super::format_extended_wide(&raw)
    }
}

/// Converts an absolute Windows UTF-16 path into an extended-length,
/// NUL-terminated UTF-16 buffer for Win32 `W` APIs (`\\?\...` or
/// `\\?\UNC\...`), rejecting interior NULs and normalizing `/` to `\` whenever
/// an extended prefix is added (Win32 disables `/` normalization under `\\?\`).
#[cfg(any(windows, test))]
fn format_extended_wide(raw: &[u16]) -> io::Result<Vec<u16>> {
    if raw.contains(&0) {
        return Err(io::Error::new(io::ErrorKind::InvalidInput, "path contains a NUL"));
    }
    const BACKSLASH: u16 = b'\\' as u16;
    const SLASH: u16 = b'/' as u16;
    const QUESTION: u16 = b'?' as u16;
    const DOT: u16 = b'.' as u16;
    let is_sep = |c: u16| c == BACKSLASH || c == SLASH;

    // Already in Win32 verbatim (`\\?\`) or device (`\\.\`) namespace.
    if raw.len() >= 4
        && raw[0] == BACKSLASH
        && raw[1] == BACKSLASH
        && (raw[2] == QUESTION || raw[2] == DOT)
        && raw[3] == BACKSLASH
    {
        return Ok(raw.iter().copied().chain([0]).collect());
    }

    let (prefix, tail) = if raw.len() >= 2 && is_sep(raw[0]) && is_sep(raw[1]) {
        ("\\\\?\\UNC\\", &raw[2..])
    } else {
        ("\\\\?\\", raw)
    };
    let mut out: Vec<u16> = prefix.encode_utf16().collect();
    out.extend(tail.iter().map(|&c| if c == SLASH { BACKSLASH } else { c }));
    out.push(0);
    Ok(out)
}

#[cfg(unix)]
fn checked_rename(from: &Path, to: &Path) -> io::Result<()> {
    match std::fs::symlink_metadata(to) {
        Ok(_) => return Err(io::ErrorKind::AlreadyExists.into()),
        Err(e) if e.kind() == io::ErrorKind::NotFound => {}
        Err(e) => return Err(e),
    }
    std::fs::rename(from, to)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn available_space_answers_for_a_folder_and_refuses_a_missing_one() {
        let dir = tempfile::tempdir().unwrap();
        assert!(available_space(dir.path()).unwrap() > 0);
        assert!(available_space(&dir.path().join("missing")).is_err());
    }

    #[test]
    fn a_free_name_takes_the_file_and_a_taken_one_is_left_alone() {
        let dir = tempfile::tempdir().unwrap();
        let (a, b, c) = (dir.path().join("a"), dir.path().join("b"), dir.path().join("c"));
        std::fs::write(&a, "mine").unwrap();
        std::fs::write(&b, "theirs").unwrap();

        let err = rename_no_replace(&a, &b).unwrap_err();
        assert_eq!(err.kind(), io::ErrorKind::AlreadyExists);
        assert_eq!(std::fs::read_to_string(&a).unwrap(), "mine");
        assert_eq!(std::fs::read_to_string(&b).unwrap(), "theirs");

        rename_no_replace(&a, &c).unwrap();
        assert!(!a.exists());
        assert_eq!(std::fs::read_to_string(&c).unwrap(), "mine");
    }

    #[test]
    fn a_directory_is_never_moved_into_or_onto_one_there() {
        let dir = tempfile::tempdir().unwrap();
        let (src, dst) = (dir.path().join("src"), dir.path().join("dst"));
        std::fs::create_dir(&src).unwrap();
        std::fs::write(src.join("x"), "x").unwrap();
        std::fs::create_dir(&dst).unwrap();

        assert_eq!(rename_no_replace(&src, &dst).unwrap_err().kind(), io::ErrorKind::AlreadyExists);
        assert!(src.join("x").exists());
        assert_eq!(std::fs::read_dir(&dst).unwrap().count(), 0);
    }

    #[cfg(unix)]
    #[test]
    fn a_dangling_link_is_a_taken_name() {
        let dir = tempfile::tempdir().unwrap();
        let (a, link) = (dir.path().join("a"), dir.path().join("link"));
        std::fs::write(&a, "mine").unwrap();
        std::os::unix::fs::symlink(dir.path().join("nowhere"), &link).unwrap();

        assert_eq!(rename_no_replace(&a, &link).unwrap_err().kind(), io::ErrorKind::AlreadyExists);
        assert!(std::fs::symlink_metadata(&link).unwrap().file_type().is_symlink());
        assert!(checked_rename(&a, &link).is_err());
        assert!(std::fs::symlink_metadata(&link).unwrap().file_type().is_symlink());

        // Non-NotFound metadata errors (e.g., parent path component is a file)
        // must be propagated rather than treated as "destination absent".
        let invalid_to = a.join("child");
        let err = checked_rename(&a, &invalid_to).unwrap_err();
        assert_ne!(err.kind(), io::ErrorKind::AlreadyExists);
        assert_ne!(err.kind(), io::ErrorKind::NotFound);
    }

    #[test]
    fn windows_extended_wide_rejects_nul_and_normalizes_paths() {
        let enc = |s: &str| s.encode_utf16().collect::<Vec<u16>>();
        let dec = |w: &[u16]| {
            assert_eq!(w.last(), Some(&0));
            String::from_utf16(&w[..w.len() - 1]).unwrap()
        };

        assert_eq!(
            format_extended_wide(&enc("C:\\a\0b")).unwrap_err().kind(),
            io::ErrorKind::InvalidInput,
        );
        assert_eq!(dec(&format_extended_wide(&enc("C:\\a\\b")).unwrap()), "\\\\?\\C:\\a\\b");
        assert_eq!(dec(&format_extended_wide(&enc("C:/a/b")).unwrap()), "\\\\?\\C:\\a\\b");
        assert_eq!(
            dec(&format_extended_wide(&enc("\\\\srv\\share\\a/b")).unwrap()),
            "\\\\?\\UNC\\srv\\share\\a\\b",
        );
        assert_eq!(
            dec(&format_extended_wide(&enc("//srv/share/a")).unwrap()),
            "\\\\?\\UNC\\srv\\share\\a",
        );
        assert_eq!(
            dec(&format_extended_wide(&enc("\\\\?\\C:\\already")).unwrap()),
            "\\\\?\\C:\\already",
        );
        assert_eq!(
            dec(&format_extended_wide(&enc("\\\\.\\C:\\device")).unwrap()),
            "\\\\.\\C:\\device",
        );
    }
}
