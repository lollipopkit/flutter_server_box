//! Filesystem steps the app and the agent both need and `std` does not offer.

use std::io;
use std::path::Path;

/// Renames `from` to `to`, failing with [`io::ErrorKind::AlreadyExists`] when
/// anything is at `to` (a file, a directory, a dangling link), decided by the
/// filesystem in the same step: a name another process creates at any moment
/// is never replaced, and nothing is created at `to` before the move.
///
/// `renameat2(RENAME_NOREPLACE)` on Linux and Android, `renameatx_np(RENAME_EXCL)`
/// on Apple, `MoveFileExW` without `MOVEFILE_REPLACE_EXISTING` on Windows.
/// Where that is refused as unsupported (some FUSE and network mounts, other
/// Unixes), a file or link is hard-linked and the old name unlinked, which is
/// as atomic. Only where neither is possible (a directory there, or a
/// filesystem without hard links) is `to` checked before a plain rename: the
/// one case that cannot refuse a name taken in between.
pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
    imp::rename_no_replace(from, to)
}

#[cfg(unix)]
mod imp {
    use std::io;
    use std::path::Path;

    #[cfg(any(target_os = "linux", target_os = "android", target_vendor = "apple"))]
    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        use rustix::fs::{CWD, RenameFlags, renameat_with};
        use rustix::io::Errno;
        match renameat_with(CWD, from, CWD, to, RenameFlags::NOREPLACE) {
            Ok(()) => Ok(()),
            Err(e) if [Errno::INVAL, Errno::NOSYS, Errno::NOTSUP, Errno::OPNOTSUPP].contains(&e) => {
                super::without_flag(from, to)
            }
            Err(e) => Err(e.into()),
        }
    }

    #[cfg(not(any(target_os = "linux", target_os = "android", target_vendor = "apple")))]
    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        super::without_flag(from, to)
    }
}

#[cfg(windows)]
mod imp {
    use std::io;
    use std::os::windows::ffi::OsStrExt;
    use std::path::Path;
    use windows_sys::Win32::Foundation::ERROR_ACCESS_DENIED;
    use windows_sys::Win32::Storage::FileSystem::MoveFileExW;

    pub fn rename_no_replace(from: &Path, to: &Path) -> io::Result<()> {
        let to_path = to;
        let wide = |p: &Path| p.as_os_str().encode_wide().chain([0]).collect::<Vec<u16>>();
        let (from, to) = (wide(from), wide(to));
        // No `MOVEFILE_REPLACE_EXISTING`: an existing `to` fails the call,
        // with "access denied" rather than "exists" when it is a directory.
        if unsafe { MoveFileExW(from.as_ptr(), to.as_ptr(), 0) } == 0 {
            let e = io::Error::last_os_error();
            if e.raw_os_error() == Some(ERROR_ACCESS_DENIED as i32) && std::fs::symlink_metadata(to_path).is_ok() {
                return Err(io::ErrorKind::AlreadyExists.into());
            }
            return Err(e);
        }
        Ok(())
    }
}

#[cfg(unix)]
fn without_flag(from: &Path, to: &Path) -> io::Result<()> {
    if !std::fs::symlink_metadata(from)?.is_dir() {
        // `link(2)` fails on an existing name, and does not follow a link
        // being moved.
        match std::fs::hard_link(from, to) {
            Ok(()) => {
                let Err(e) = std::fs::remove_file(from) else { return Ok(()) };
                // Not a move after all: take back the name just made, which
                // is still the source's own inode.
                use std::os::unix::fs::MetadataExt;
                if let (Ok(a), Ok(b)) = (std::fs::symlink_metadata(from), std::fs::symlink_metadata(to))
                    && (a.dev(), a.ino()) == (b.dev(), b.ino())
                {
                    let _ = std::fs::remove_file(to);
                }
                return Err(e);
            }
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => return Err(e),
            Err(_) => {}
        }
    }
    if std::fs::symlink_metadata(to).is_ok() {
        return Err(io::ErrorKind::AlreadyExists.into());
    }
    // `rename(2)` itself refuses a file or a non-empty directory in the way of
    // a directory, and an empty one holds nothing to lose.
    std::fs::rename(from, to)
}

#[cfg(test)]
mod tests {
    use super::*;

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
        assert!(without_flag(&a, &link).is_err());
        assert!(std::fs::symlink_metadata(&link).unwrap().file_type().is_symlink());
    }
}
