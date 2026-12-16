//! An OpenSSH master connection (`ControlMaster`), asked for a stream the way
//! `ssh -W host:port` asks one: `MUX_C_NEW_STDIO_FWD` (PROTOCOL.mux). The
//! master opens `direct-tcpip` to the target and joins it to a socket handed
//! over with SCM_RIGHTS, which `dart:io` cannot send — hence Rust. The bytes
//! then flow over that socket without passing through here.

use flutter_rust_bridge::frb;

#[cfg(unix)]
use std::{
    ffi::CString,
    io::{self, Read, Write},
    mem::{MaybeUninit, offset_of, size_of},
    net::Shutdown,
    os::unix::{
        ffi::OsStrExt,
        io::{AsRawFd, FromRawFd, RawFd},
        net::UnixStream,
    },
    path::Path,
    sync::Mutex,
    time::{Duration, Instant},
};

/// Why a master did not open the stream.
pub struct MuxError {
    /// No master to use: none answered at the control socket (none running,
    /// or one gone), or it declined (`ControlMaster ask`). The caller connects
    /// without it.
    pub unreachable: bool,
    pub message: String,
}

/// A stream a master opened, held open by its control connection: the master
/// ends the stream when this ends.
#[frb(opaque)]
pub struct MuxForward {
    #[cfg(unix)]
    control: Mutex<Option<UnixStream>>,
}

#[cfg(unix)]
mod wire {
    pub const HELLO: u32 = 0x0000_0001;
    pub const NEW_STDIO_FWD: u32 = 0x1000_0008;
    pub const PERMISSION_DENIED: u32 = 0x8000_0002;
    pub const FAILURE: u32 = 0x8000_0003;
    pub const SESSION_OPENED: u32 = 0x8000_0006;
    pub const VERSION: u32 = 4;
    /// A control message is a few strings; anything near this is not one.
    pub const MAX_PACKET: u32 = 256 * 1024;
}

impl MuxForward {
    /// Asks the master at [control_path] for a stream to [host]:[port], joined
    /// to a connection this makes to [stdio_path], where the caller listens.
    /// [token] is the first thing written there, before the master has it, so
    /// the caller knows which connection is this one.
    pub fn open(
        control_path: String,
        stdio_path: String,
        token: Vec<u8>,
        host: String,
        port: u16,
        timeout_ms: u32,
    ) -> Result<MuxForward, MuxError> {
        #[cfg(unix)]
        {
            let unreachable = |e: io::Error| MuxError {
                unreachable: true,
                message: e.to_string(),
            };
            let wait = Duration::from_millis(timeout_ms.max(1).into());
            let control = connect(&control_path, wait).map_err(unreachable)?;
            let timeout = Some(wait);
            control.set_read_timeout(timeout).map_err(unreachable)?;
            control.set_write_timeout(timeout).map_err(unreachable)?;
            let mut control = control;
            // A socket file left by a master that has gone answers nothing
            // useful either: the hello is where that shows.
            hello(&mut control).map_err(|e| MuxError {
                unreachable: true,
                message: e,
            })?;

            let refused = |message: String| MuxError {
                unreachable: false,
                message,
            };
            let mut stdio = connect(&stdio_path, wait)
                .map_err(|e| refused(format!("stdio socket: {e}")))?;
            stdio
                .write_all(&token)
                .map_err(|e| refused(format!("stdio socket: {e}")))?;
            stdio_forward(&mut control, &stdio, &host, port)?;
            // The master holds its own copies now; this one is not needed.
            drop(stdio);
            // Waited on for as long as the stream lasts. Refused on a socket
            // whose master has already gone (macOS answers EINVAL), and then
            // the stream ends on its own.
            let _ = control.set_read_timeout(None);
            Ok(MuxForward {
                control: Mutex::new(Some(control)),
            })
        }
        #[cfg(not(unix))]
        {
            let _ = (control_path, stdio_path, token, host, port, timeout_ms);
            Err(MuxError {
                unreachable: true,
                message: "no OpenSSH multiplexing on this platform".into(),
            })
        }
    }

    /// Ends the control connection, and with it the stream.
    pub fn close(&self) {
        #[cfg(unix)]
        if let Some(control) = self.control.lock().ok().and_then(|mut c| c.take()) {
            let _ = control.shutdown(Shutdown::Both);
        }
    }
}

/// A connection to the socket at [path] within [wait]: a blocking `connect`
/// to a listener whose backlog is full (a master that stopped accepting)
/// waits with no end.
#[cfg(unix)]
fn connect(path: &str, wait: Duration) -> io::Result<UnixStream> {
    let bytes = Path::new(path).as_os_str().as_bytes();
    // SAFETY: `libc::sockaddr_un` is a plain C struct; all-zero bytes are valid.
    let mut addr = unsafe { MaybeUninit::<libc::sockaddr_un>::zeroed().assume_init() };
    if bytes.len() >= addr.sun_path.len() || CString::new(bytes).is_err() {
        return Err(io::Error::new(io::ErrorKind::InvalidInput, "socket path"));
    }
    addr.sun_family = libc::AF_UNIX as _;
    for (dst, src) in addr.sun_path.iter_mut().zip(bytes) {
        *dst = *src as libc::c_char;
    }
    // Close-on-exec, as std's own sockets are: a process this app starts
    // (a ProxyCommand, a local shell) must not hold the master's stream open.
    #[cfg(any(target_os = "linux", target_os = "android"))]
    let kind = libc::SOCK_STREAM | libc::SOCK_CLOEXEC;
    #[cfg(not(any(target_os = "linux", target_os = "android")))]
    let kind = libc::SOCK_STREAM;
    // SAFETY: standard POSIX socket creation with constant domain/type/protocol.
    let fd: RawFd = unsafe { libc::socket(libc::AF_UNIX, kind, 0) };
    if fd < 0 {
        return Err(io::Error::last_os_error());
    }
    // SAFETY: `fd` is a newly created, non-negative Unix socket owned exclusively here.
    let stream = unsafe { UnixStream::from_raw_fd(fd) };
    // No SOCK_CLOEXEC on Apple platforms: set before anything can exec.
    #[cfg(not(any(target_os = "linux", target_os = "android")))]
    // SAFETY: `fd` is an open socket descriptor owned by `stream`.
    if unsafe { libc::fcntl(fd, libc::F_SETFD, libc::FD_CLOEXEC) } != 0 {
        return Err(io::Error::last_os_error());
    }
    stream.set_nonblocking(true)?;
    // The path's offset, not the family's size: Apple and the BSDs put a
    // `sun_len` byte before the family.
    let len = (offset_of!(libc::sockaddr_un, sun_path) + bytes.len() + 1) as libc::socklen_t;
    // SAFETY: `addr` is properly initialized and `len` is within `size_of::<libc::sockaddr_un>()`.
    let started = unsafe { libc::connect(fd, (&addr as *const libc::sockaddr_un).cast(), len) };
    if started != 0 {
        // A full backlog is EAGAIN on Linux and ECONNREFUSED on macOS, and
        // either is an answer: only EINPROGRESS is one still to come.
        let e = io::Error::last_os_error();
        if e.raw_os_error() != Some(libc::EINPROGRESS) {
            return Err(e);
        }
        let mut poll = libc::pollfd {
            fd,
            events: libc::POLLOUT,
            revents: 0,
        };
        // Interrupted by a signal: waited again for what is left of [wait].
        let deadline = Instant::now() + wait;
        loop {
            let left = deadline.saturating_duration_since(Instant::now());
            let ms = left.as_millis().min(i32::MAX as u128) as libc::c_int;
            // SAFETY: `&mut poll` points to one valid `pollfd` for the duration of the call.
            match unsafe { libc::poll(&mut poll, 1, ms) } {
                0 => return Err(io::Error::new(io::ErrorKind::TimedOut, "connect timed out")),
                n if n < 0 => {
                    let e = io::Error::last_os_error();
                    if e.kind() == io::ErrorKind::Interrupted {
                        continue;
                    }
                    return Err(e);
                }
                _ => break,
            }
        }
        if let Some(e) = stream.take_error()? {
            return Err(e);
        }
    }
    stream.set_nonblocking(false)?;
    Ok(stream)
}

#[cfg(unix)]
fn hello(control: &mut UnixStream) -> Result<(), String> {
    let mut body = Vec::new();
    put_u32(&mut body, wire::HELLO);
    put_u32(&mut body, wire::VERSION);
    write_packet(control, &body)?;
    let reply = read_packet(control)?;
    let mut r = Reader(&reply);
    let kind = r.u32()?;
    let version = r.u32()?;
    if kind != wire::HELLO {
        return Err(format!("expected a hello, got {kind:#x}"));
    }
    if version != wire::VERSION {
        return Err(format!("mux protocol {version}, not {}", wire::VERSION));
    }
    Ok(())
}

#[cfg(unix)]
fn stdio_forward(
    control: &mut UnixStream,
    stdio: &UnixStream,
    host: &str,
    port: u16,
) -> Result<(), MuxError> {
    let refused = |message: String| MuxError {
        unreachable: false,
        message,
    };
    const REQUEST: u32 = 1;
    let mut body = Vec::new();
    put_u32(&mut body, wire::NEW_STDIO_FWD);
    put_u32(&mut body, REQUEST);
    put_string(&mut body, b"");
    put_string(&mut body, host.as_bytes());
    put_u32(&mut body, port.into());
    write_packet(control, &body).map_err(refused)?;
    // The master's stdin, then its stdout: one socket for both, as a pipe
    // pair would be two.
    send_fd(control, stdio.as_raw_fd()).map_err(refused)?;
    send_fd(control, stdio.as_raw_fd()).map_err(refused)?;

    let reply = read_packet(control).map_err(refused)?;
    let mut r = Reader(&reply);
    let kind = r.u32().map_err(refused)?;
    let id = r.u32().map_err(refused)?;
    if id != REQUEST {
        return Err(refused(format!("a reply to request {id}")));
    }
    let reason = |r: &mut Reader| {
        r.string()
            .map(|s| String::from_utf8_lossy(s).into_owned())
            .unwrap_or_default()
    };
    match kind {
        wire::SESSION_OPENED => Ok(()),
        // The user said no to this master (`ControlMaster ask`), which is no
        // reason to fail a connection that can be made without it.
        wire::PERMISSION_DENIED => Err(MuxError {
            unreachable: true,
            message: reason(&mut r),
        }),
        wire::FAILURE => Err(refused(reason(&mut r))),
        other => Err(refused(format!("unexpected reply {other:#x}"))),
    }
}

#[cfg(unix)]
fn write_packet(control: &mut UnixStream, body: &[u8]) -> Result<(), String> {
    let mut packet = Vec::with_capacity(4 + body.len());
    put_u32(&mut packet, body.len() as u32);
    packet.extend_from_slice(body);
    control.write_all(&packet).map_err(|e| e.to_string())
}

#[cfg(unix)]
fn read_packet(control: &mut UnixStream) -> Result<Vec<u8>, String> {
    let mut len = [0u8; 4];
    control.read_exact(&mut len).map_err(|e| e.to_string())?;
    let len = u32::from_be_bytes(len);
    if len > wire::MAX_PACKET {
        return Err(format!("packet of {len} bytes"));
    }
    let mut body = vec![0u8; len as usize];
    control.read_exact(&mut body).map_err(|e| e.to_string())?;
    Ok(body)
}

/// One byte carrying [fd] as SCM_RIGHTS, as OpenSSH's `mm_send_fd` sends it.
#[cfg(unix)]
fn send_fd(control: &UnixStream, fd: libc::c_int) -> Result<(), String> {
    let mut byte = 0u8;
    let mut iov = libc::iovec {
        iov_base: (&mut byte as *mut u8).cast(),
        iov_len: 1,
    };
    // SAFETY: `CMSG_SPACE` is a pure size calculation for a single `c_int` payload.
    let space = unsafe { libc::CMSG_SPACE(size_of::<libc::c_int>() as u32) } as usize;
    let mut cmsg_buf = vec![0u64; space.div_ceil(size_of::<u64>())];
    // SAFETY: `iov` and `cmsg_buf` outlive `sendmsg`, `cmsg_buf` is sized for one
    // `SCM_RIGHTS` header + `c_int`, and `control` is an open Unix stream fd.
    let sent = unsafe {
        let mut msg = MaybeUninit::<libc::msghdr>::zeroed().assume_init();
        msg.msg_iov = &mut iov;
        msg.msg_iovlen = 1;
        msg.msg_control = cmsg_buf.as_mut_ptr().cast();
        msg.msg_controllen = space as _;
        let cmsg = libc::CMSG_FIRSTHDR(&msg);
        (*cmsg).cmsg_level = libc::SOL_SOCKET;
        (*cmsg).cmsg_type = libc::SCM_RIGHTS;
        (*cmsg).cmsg_len = libc::CMSG_LEN(size_of::<libc::c_int>() as u32) as _;
        libc::CMSG_DATA(cmsg).cast::<libc::c_int>().write_unaligned(fd);
        libc::sendmsg(control.as_raw_fd(), &msg, 0)
    };
    if sent == 1 {
        Ok(())
    } else {
        Err(format!("sending a descriptor: {}", io::Error::last_os_error()))
    }
}

#[cfg(unix)]
fn put_u32(out: &mut Vec<u8>, value: u32) {
    out.extend_from_slice(&value.to_be_bytes());
}

#[cfg(unix)]
fn put_string(out: &mut Vec<u8>, value: &[u8]) {
    put_u32(out, value.len() as u32);
    out.extend_from_slice(value);
}

#[cfg(unix)]
struct Reader<'a>(&'a [u8]);

#[cfg(unix)]
impl<'a> Reader<'a> {
    fn take(&mut self, n: usize) -> Result<&'a [u8], String> {
        if self.0.len() < n {
            return Err("short packet".into());
        }
        let (head, rest) = self.0.split_at(n);
        self.0 = rest;
        Ok(head)
    }

    fn u32(&mut self) -> Result<u32, String> {
        let b = self.take(4)?;
        Ok(u32::from_be_bytes([b[0], b[1], b[2], b[3]]))
    }

    fn string(&mut self) -> Result<&'a [u8], String> {
        let len = self.u32()? as usize;
        self.take(len)
    }
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;
    use std::{fs, os::unix::net::UnixListener, path::PathBuf, process, thread};

    /// A socket listening with the smallest backlog: UnixListener's is the
    /// system's largest, which the descriptor limit runs out before.
    fn listen_with_no_backlog(path: &Path) -> UnixListener {
        let listener = UnixListener::bind(path).unwrap();
        assert_eq!(unsafe { libc::listen(listener.as_raw_fd(), 0) }, 0);
        listener
    }

        /// A directory of its own under /tmp: socket paths have a short limit.
    fn scratch(tag: &str) -> PathBuf {
        let dir = PathBuf::from(format!("/tmp/sbmux-{tag}-{}", process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir(&dir).unwrap();
        dir
    }

    fn recv_fd(control: &UnixStream) -> RawFd {
        let mut byte = 0u8;
        let mut iov = libc::iovec {
            iov_base: (&mut byte as *mut u8).cast(),
            iov_len: 1,
        };
        let space = unsafe { libc::CMSG_SPACE(size_of::<libc::c_int>() as u32) } as usize;
        let mut buf = vec![0u64; space.div_ceil(8)];
        // SAFETY: `msg` is a plain C struct initialized before `recvmsg`; `iov` and `cmsg_buf` outlive the call.
        unsafe {
            let mut msg = MaybeUninit::<libc::msghdr>::zeroed().assume_init();
            msg.msg_iov = &mut iov;
            msg.msg_iovlen = 1;
            msg.msg_control = buf.as_mut_ptr().cast();
            msg.msg_controllen = space as _;
            assert_eq!(libc::recvmsg(control.as_raw_fd(), &mut msg, 0), 1);
            let cmsg = libc::CMSG_FIRSTHDR(&msg);
            assert_eq!((*cmsg).cmsg_type, libc::SCM_RIGHTS);
            libc::CMSG_DATA(cmsg).cast::<libc::c_int>().read_unaligned()
        }
    }

    /// A master that answers [reply] to a stdio forward, after echoing one
    /// line through the descriptors it was handed.
    fn fake_master(control: PathBuf, reply: u32) -> thread::JoinHandle<(String, u32)> {
        let listener = UnixListener::bind(&control).unwrap();
        thread::spawn(move || {
            let (mut c, _) = listener.accept().unwrap();
            let theirs = read_packet(&mut c).unwrap();
            assert_eq!(Reader(&theirs).u32().unwrap(), wire::HELLO);
            let mut hello = Vec::new();
            put_u32(&mut hello, wire::HELLO);
            put_u32(&mut hello, wire::VERSION);
            write_packet(&mut c, &hello).unwrap();

            let request = read_packet(&mut c).unwrap();
            let mut r = Reader(&request);
            assert_eq!(r.u32().unwrap(), wire::NEW_STDIO_FWD);
            let id = r.u32().unwrap();
            assert!(r.string().unwrap().is_empty());
            let host = String::from_utf8(r.string().unwrap().to_vec()).unwrap();
            let port = r.u32().unwrap();

            let stdin = recv_fd(&c);
            let stdout = recv_fd(&c);
            let mut out = unsafe { UnixStream::from_raw_fd(stdout) };
            out.write_all(b"from-master\n").unwrap();
            unsafe { libc::close(stdin) };

            let mut answer = Vec::new();
            put_u32(&mut answer, reply);
            put_u32(&mut answer, id);
            if reply == wire::SESSION_OPENED {
                put_u32(&mut answer, 7);
            } else {
                put_string(&mut answer, b"connect failed");
            }
            write_packet(&mut c, &answer).unwrap();
            (host, port)
        })
    }

    #[test]
    fn a_stream_reaches_the_target_through_the_master() {
        let dir = scratch("ok");
        let control = dir.join("cm");
        let stdio = dir.join("s");
        let master = fake_master(control.clone(), wire::SESSION_OPENED);
        let listener = UnixListener::bind(&stdio).unwrap();

        let forward = MuxForward::open(
            control.to_string_lossy().into(),
            stdio.to_string_lossy().into(),
            b"token".to_vec(),
            "target.example".into(),
            2200,
            2000,
        )
        .unwrap_or_else(|e| panic!("{}", e.message));
        let (mut ours, _) = listener.accept().unwrap();
        let mut first = [0u8; 5 + 12];
        ours.read_exact(&mut first).unwrap();

        // The token, then what the master wrote.
        assert_eq!(&first, b"tokenfrom-master\n");
        assert_eq!(master.join().unwrap(), ("target.example".into(), 2200));
        forward.close();
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn a_master_declined_is_one_not_to_use() {
        let dir = scratch("denied");
        let control = dir.join("cm");
        let stdio = dir.join("s");
        let master = fake_master(control.clone(), wire::PERMISSION_DENIED);
        let _listener = UnixListener::bind(&stdio).unwrap();

        let error = MuxForward::open(
            control.to_string_lossy().into(),
            stdio.to_string_lossy().into(),
            Vec::new(),
            "target".into(),
            22,
            2000,
        )
        .err()
        .unwrap();

        assert!(error.unreachable);
        master.join().unwrap();
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn a_refusal_is_the_masters_reason() {
        let dir = scratch("refused");
        let control = dir.join("cm");
        let stdio = dir.join("s");
        let master = fake_master(control.clone(), wire::FAILURE);
        let _listener = UnixListener::bind(&stdio).unwrap();

        let error = MuxForward::open(
            control.to_string_lossy().into(),
            stdio.to_string_lossy().into(),
            Vec::new(),
            "target".into(),
            22,
            2000,
        )
        .err()
        .unwrap();

        assert!(!error.unreachable);
        assert_eq!(error.message, "connect failed");
        master.join().unwrap();
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn no_master_is_unreachable() {
        let dir = scratch("none");
        let error = MuxForward::open(
            dir.join("cm").to_string_lossy().into(),
            dir.join("s").to_string_lossy().into(),
            Vec::new(),
            "target".into(),
            22,
            200,
        )
        .err()
        .unwrap();

        assert!(error.unreachable);
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn a_master_that_stopped_accepting_does_not_hold_up_the_connect() {
        let dir = scratch("backlog");
        let path = dir.join("cm");
        let _listener = listen_with_no_backlog(&path);
        let path = path.to_string_lossy().into_owned();
        let started = Instant::now();

        // Never accepted: once the backlog is full, a blocking connect waits
        // on Linux; macOS refuses at once, so there this cannot fail.
        let mut held = Vec::new();
        let refused = loop {
            match connect(&path, Duration::from_millis(200)) {
                Ok(stream) => held.push(stream),
                Err(e) => break e,
            }
            assert!(held.len() < 1000, "no backlog limit reached");
        };

        assert!(started.elapsed() < Duration::from_secs(5), "{refused}");
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn its_sockets_are_not_inherited_by_a_process_it_starts() {
        let dir = scratch("cloexec");
        let path = dir.join("s");
        let _listener = UnixListener::bind(&path).unwrap();

        let stream = connect(&path.to_string_lossy(), Duration::from_secs(1)).unwrap();
        let flags = unsafe { libc::fcntl(stream.as_raw_fd(), libc::F_GETFD) };

        assert_ne!(flags & libc::FD_CLOEXEC, 0);
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn a_socket_nobody_answers_on_is_unreachable() {
        let dir = scratch("silent");
        let control = dir.join("cm");
        // Accepts, never says hello: a master hung, or not a master.
        let listener = UnixListener::bind(&control).unwrap();
        let held = thread::spawn(move || listener.accept().map(|(c, _)| c));

        let error = MuxForward::open(
            control.to_string_lossy().into(),
            dir.join("s").to_string_lossy().into(),
            Vec::new(),
            "target".into(),
            22,
            200,
        )
        .err()
        .unwrap();

        assert!(error.unreachable);
        drop(held.join());
        let _ = fs::remove_dir_all(dir);
    }
}
