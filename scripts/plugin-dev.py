#!/usr/bin/env python3
"""ServerBox plugin dev CLI: build, package (.fsba), hot-reload, and stream WS logs.

Uses Python 3 standard library only so plugin authors need zero pip packages.

Examples:
  # Package a plugin directory into a .fsba archive
  python3 scripts/plugin-dev.py pack ./monitor/examples/plugin-native-demo -o demo.fsba

  # Push a single hot reload to a running mobile/desktop ServerBox dev server
  python3 scripts/plugin-dev.py push --url http://192.168.1.10:54321 --token <hex> ./my-plugin

  # Watch source files, rebuild wasm32-wasip2 on change, push reload, and stream live logs
  python3 scripts/plugin-dev.py watch --url http://192.168.1.10:54321 --token <hex> --build ./my-plugin
"""

from __future__ import annotations

import argparse
import base64
import contextlib
import datetime
import gzip
import hashlib
import io
import json
import os
import re
import secrets
import shlex
import shutil
import socket
import ssl
import stat
import struct
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
MAX_HANDSHAKE_BYTES = 16 * 1024
MAX_WS_MESSAGE_BYTES = 1024 * 1024
MAX_STORE_PACKAGE_BYTES = 8 * 1024 * 1024
DEFAULT_SIGNING_KEY_ID = "serverbox-2026"
# Pinned to Debian glibc `rust:1-slim` (rustc 1.100.1) so emitted
# `wasm32-wasip2` bytes match Debian F-Droid and Ubuntu CI runners bit-for-bit;
# Alpine/musl host rustc produces a different byte order for the same source.
DEFAULT_BUILDER_IMAGE = (
    "rust@sha256:bdf548b9314415469f081d13981d641e7720fb716ca288af2006993cdf8fd819"
)
DEFAULT_UI_BUILDER_IMAGE = (
    "node@sha256:deb5d6677935319519001805859a80efb24b45a7e9e291f574809f3b938eba6f"
)
# Cargo hashes absolute source paths (manifest & path deps) into crate metadata
# and symbol order, even with `--remap-path-prefix`. Staging reproducible builds
# under a fixed POSIX path keeps emitted `wasm32-wasip2` bytes identical across
# arbitrary checkout directories, CI runners, and F-Droid builders.
REPRODUCIBLE_STAGE_ROOT = Path("/tmp/sbm-plugin-src")
REPRODUCIBLE_STAGE_LOCK = Path("/tmp/sbm-plugin-src.lock")
KNOWN_HOSTS = frozenset({"app", "monitor"})


def _rustc_sysroot(toolchain: str | None, env: dict[str, str]) -> Path | None:
    cmd = (["rustup", "run", toolchain, "rustc"] if toolchain else ["rustc"]) + [
        "--print",
        "sysroot",
    ]
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env=env)
    if res.returncode != 0:
        return None
    out = res.stdout.strip()
    return Path(out).resolve() if out else None


def _rustc_commit_hash(toolchain: str | None, env: dict[str, str]) -> str | None:
    cmd = (["rustup", "run", toolchain, "rustc"] if toolchain else ["rustc"]) + ["-Vv"]
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env=env)
    if res.returncode != 0:
        return None
    m = re.search(r"^commit-hash:\s*(\S+)", res.stdout, re.M)
    return m.group(1) if m else None


def _inherited_encoded_rustflags(env: dict[str, str]) -> list[str]:
    encoded = env.get("CARGO_ENCODED_RUSTFLAGS", "")
    if encoded:
        return encoded.split("\x1f")
    for name in ("RUSTFLAGS", "CARGO_BUILD_RUSTFLAGS"):
        raw = env.get(name, "").strip()
        if raw:
            return raw.split()
    return []


def _check_no_symlink_components(base: Path, rel: Path) -> None:
    cur = base
    if cur.is_symlink():
        raise RuntimeError(f"refused symlink in reproducible build path: {cur}")
    for part in rel.parts:
        cur = cur / part
        if cur.is_symlink():
            raise RuntimeError(f"refused symlink in reproducible build path: {cur}")


def _copy_stage_tree(src: Path, dst: Path) -> None:
    dst.mkdir(parents=True, exist_ok=True)
    with os.scandir(src) as it:
        for entry in it:
            name = entry.name
            if name in ("target", "__pycache__", ".DS_Store") or name.startswith("._"):
                continue
            if name == "SIGNATURE" or name.endswith(".fsba"):
                continue
            if entry.is_symlink():
                raise RuntimeError(f"refused symlink inside reproducible build tree: {entry.path}")
            target = dst / name
            if entry.is_dir(follow_symlinks=False):
                _copy_stage_tree(Path(entry.path), target)
            elif entry.is_file(follow_symlinks=False):
                shutil.copy2(entry.path, target, follow_symlinks=False)
                # Ensure copied files remain writable so stage cleanup never fails.
                mode = os.lstat(target).st_mode
                if not (mode & stat.S_IWUSR):
                    os.chmod(target, stat.S_IMODE(mode) | stat.S_IWUSR)
            else:
                raise RuntimeError(f"refused special file inside reproducible build tree: {entry.path}")


def _rmtree_stage(path: Path) -> None:
    """Recursively remove a stage directory owned by the current user across Python 3.9+."""
    root_st = os.lstat(path)
    if not stat.S_ISDIR(root_st.st_mode):
        raise RuntimeError(f"expected directory at stage root: {path}")
    if stat.S_IMODE(root_st.st_mode) != 0o700:
        os.chmod(path, 0o700)
    with os.scandir(path) as it:
        entries = list(it)
    for entry in entries:
        ep = Path(entry.path)
        st = os.lstat(ep)
        if stat.S_ISDIR(st.st_mode):
            _rmtree_stage(ep)
        else:
            os.unlink(ep)
    os.rmdir(path)


@contextlib.contextmanager
def _reproducible_stage(repo_root: Path, plugin_dir: Path):
    import fcntl

    if plugin_dir.is_symlink():
        raise RuntimeError(f"refused symlinked plugin directory: {plugin_dir}")
    repo_resolved = repo_root.resolve()
    raw_plugin_abs = Path(os.path.abspath(str(plugin_dir)))
    plugin_resolved = plugin_dir.resolve()
    try:
        raw_rel = raw_plugin_abs.relative_to(repo_resolved)
    except ValueError:
        raw_rel = None
    if raw_rel is not None:
        _check_no_symlink_components(repo_resolved, raw_rel)
    try:
        rel_plugin = plugin_resolved.relative_to(repo_resolved)
    except ValueError:
        yield repo_resolved, plugin_resolved
        return

    parts = rel_plugin.parts
    if len(parts) == 2 and parts[0] == "plugins":
        shared_rels = (
            Path("crates/sbm_plugin_sdk"),
            Path("crates/sbm_app_runtime/wit"),
            Path("crates/sbm_app_runtime/wit-monitor"),
        )
    elif len(parts) == 3 and parts[0] == "monitor" and parts[1] == "apps":
        shared_rels = (
            Path("crates/sbm_parser"),
            Path("crates/sbm_plugin_sdk"),
            Path("monitor/wit"),
            Path("monitor/wit-monitor"),
        )
    else:
        yield repo_resolved, plugin_resolved
        return

    for rel in (*shared_rels, rel_plugin):
        _check_no_symlink_components(repo_resolved, rel)
        if not (repo_resolved / rel).resolve().is_relative_to(repo_resolved):
            raise RuntimeError(f"reproducible build input escapes repo root: {rel}")

    uid = os.getuid()
    flags = (
        os.O_CREAT
        | os.O_RDWR
        | getattr(os, "O_NOFOLLOW", 0)
        | getattr(os, "O_NONBLOCK", 0)
    )
    lock_fd = None
    for _ in range(3):
        fd = os.open(str(REPRODUCIBLE_STAGE_LOCK), flags, 0o600)
        try:
            lst = os.fstat(fd)
            if not stat.S_ISREG(lst.st_mode) or lst.st_uid != uid:
                raise RuntimeError(f"unsafe reproducible build lock file: {REPRODUCIBLE_STAGE_LOCK}")
            if stat.S_IMODE(lst.st_mode) & 0o077:
                os.fchmod(fd, 0o600)
            fcntl.flock(fd, fcntl.LOCK_EX)
            try:
                cur_st = os.lstat(REPRODUCIBLE_STAGE_LOCK)
            except FileNotFoundError:
                os.close(fd)
                continue
            if (cur_st.st_dev, cur_st.st_ino) != (lst.st_dev, lst.st_ino):
                os.close(fd)
                continue
            lock_fd = fd
            break
        except BaseException:
            os.close(fd)
            raise
    if lock_fd is None:
        raise RuntimeError(f"failed to acquire stable lock on {REPRODUCIBLE_STAGE_LOCK}")
    try:
        try:
            st = os.lstat(REPRODUCIBLE_STAGE_ROOT)
        except FileNotFoundError:
            st = None
        if st is not None:
            if not stat.S_ISDIR(st.st_mode) or st.st_uid != uid:
                raise RuntimeError(
                    f"unsafe reproducible build stage directory: {REPRODUCIBLE_STAGE_ROOT}; "
                    "remove it or use --docker"
                )
            if stat.S_IMODE(st.st_mode) != 0o700:
                os.chmod(REPRODUCIBLE_STAGE_ROOT, 0o700)
            _rmtree_stage(REPRODUCIBLE_STAGE_ROOT)
        REPRODUCIBLE_STAGE_ROOT.mkdir(mode=0o700)
        created_st = os.lstat(REPRODUCIBLE_STAGE_ROOT)
        try:
            for rel in (*shared_rels, rel_plugin):
                _copy_stage_tree(repo_resolved / rel, REPRODUCIBLE_STAGE_ROOT / rel)
            yield REPRODUCIBLE_STAGE_ROOT, REPRODUCIBLE_STAGE_ROOT / rel_plugin
        finally:
            try:
                end_st = os.lstat(REPRODUCIBLE_STAGE_ROOT)
            except FileNotFoundError:
                end_st = None
            if (
                end_st is not None
                and stat.S_ISDIR(end_st.st_mode)
                and end_st.st_uid == uid
                and (end_st.st_dev, end_st.st_ino) == (created_st.st_dev, created_st.st_ino)
            ):
                _rmtree_stage(REPRODUCIBLE_STAGE_ROOT)
    finally:
        os.close(lock_fd)


def build_wasm(
    plugin_dir: Path,
    *,
    locked: bool = False,
    offline: bool = False,
    toolchain: str | None = None,
    reproducible: bool = False,
) -> Path:
    raw_plugin_dir = plugin_dir
    plugin_dir = plugin_dir.resolve()
    cargo_toml = plugin_dir / "Cargo.toml"
    if not cargo_toml.is_file():
        raise RuntimeError(f"Cargo.toml not found in {plugin_dir}")
    repo_root = Path(__file__).resolve().parent.parent
    stage_cm = (
        _reproducible_stage(repo_root, raw_plugin_dir)
        if (reproducible and os.name == "posix")
        else contextlib.nullcontext((repo_root.resolve(), plugin_dir))
    )
    with stage_cm as (build_root, build_plugin_dir):
        build_manifest = build_plugin_dir / "Cargo.toml"
        cmd = (
            ["rustup", "run", toolchain, "cargo"] if toolchain else ["cargo"]
        ) + [
            "build",
            "--release",
            "--target",
            "wasm32-wasip2",
            "--manifest-path",
            str(build_manifest),
            "--message-format=json-render-diagnostics",
        ]
        if locked:
            cmd.append("--locked")
        if offline:
            cmd.append("--offline")
        env = os.environ.copy()
        # Never expose the first-party signing key to cargo build scripts or proc-macros.
        env.pop("SBM_APP_SIGNING_KEY", None)
        if build_plugin_dir != plugin_dir and not env.get("CARGO_TARGET_DIR"):
            env["CARGO_TARGET_DIR"] = str(plugin_dir / "target")
        if reproducible:
            cargo_home = Path(env.get("CARGO_HOME", str(Path.home() / ".cargo"))).resolve()
            rustup_home = Path(env.get("RUSTUP_HOME", str(Path.home() / ".rustup"))).resolve()
            sysroot = _rustc_sysroot(toolchain, env)
            commit_hash = _rustc_commit_hash(toolchain, env)
            flags = _inherited_encoded_rustflags(env)
            # rustc --remap-path-prefix uses last-match-wins: sort prefixes by length
            # ascending so any containing path comes first and more specific nested
            # paths (e.g. an in-repo CARGO_HOME or rust-src) always override it last.
            home = Path.home().resolve()
            remap_pairs: list[tuple[Path, str]] = [
                (home, "/user"),
                (rustup_home, "/rustup"),
                (cargo_home, "/cargo"),
                (repo_root.resolve(), "/src"),
                (build_root, "/src"),
                (build_root.resolve(), "/src"),
            ]
            if sysroot is not None:
                remap_pairs.append((sysroot, "/rustc"))
                if commit_hash:
                    rust_src = sysroot / "lib" / "rustlib" / "src" / "rust"
                    remap_pairs.append((rust_src, f"/rustc/{commit_hash}"))
            remap_pairs.sort(key=lambda pair: len(str(pair[0]).rstrip("/\\")))
            seen: set[str] = set()
            for src, dst in remap_pairs:
                prefix = str(src).rstrip("/\\")
                if prefix and prefix not in seen:
                    seen.add(prefix)
                    flags.append(f"--remap-path-prefix={prefix}={dst}")
            env["CARGO_ENCODED_RUSTFLAGS"] = "\x1f".join(flags)
            env["CARGO_INCREMENTAL"] = "0"
        print(f"[build] {' '.join(cmd)}", flush=True)
        res = subprocess.run(cmd, stdout=subprocess.PIPE, text=True, env=env)
        if res.returncode != 0:
            raise RuntimeError(f"cargo build failed with exit code {res.returncode}")

        manifest_resolved = build_manifest.resolve()
        artifacts: list[Path] = []
        for line in res.stdout.splitlines():
            try:
                msg = json.loads(line)
            except json.JSONDecodeError:
                continue
            if msg.get("reason") != "compiler-artifact":
                continue
            msg_manifest = msg.get("manifest_path")
            if not msg_manifest or Path(msg_manifest).resolve() != manifest_resolved:
                continue
            for fname in msg.get("filenames", []):
                p = Path(fname)
                if p.suffix == ".wasm":
                    artifacts.append(p)

        unique = list(dict.fromkeys(p.resolve() for p in artifacts))
        if not unique:
            raise RuntimeError(f"no .wasm artifact reported by cargo for {build_manifest}")
        if len(unique) > 1:
            names = ", ".join(str(p) for p in unique)
            raise RuntimeError(f"ambiguous .wasm artifacts produced for {build_manifest}: {names}")
        dest = plugin_dir / "backend.wasm"
        dest.write_bytes(unique[0].read_bytes())
        return dest


def _safe_regular_file(path: Path, root: Path) -> None:
    if path.is_symlink():
        raise RuntimeError(f"refused symlink inside plugin package: {path}")
    resolved = path.resolve()
    if not resolved.is_relative_to(root):
        raise RuntimeError(f"file escapes plugin root: {path}")


def _normalize_tarinfo(ti: tarfile.TarInfo) -> tarfile.TarInfo:
    ti.mtime = 0
    ti.uid = 0
    ti.gid = 0
    ti.uname = ""
    ti.gname = ""
    ti.mode = 0o644
    ti.pax_headers = {}
    return ti


PLUGIN_ID_RE = re.compile(r"^[a-z][a-z0-9_]{1,23}\.[a-z][a-z0-9_]{0,23}$")
ED25519_SPKI_PREFIX = bytes.fromhex("302a300506032b6570032100")


def _load_signing_key_der() -> bytes:
    raw = os.environ.get("SBM_APP_SIGNING_KEY", "").strip()
    if not raw:
        vault = os.environ.get("OP_VAULT", "Dev")
        try:
            res = subprocess.run(
                ["op", "read", "--no-newline", f"op://{vault}/sbm-app-signing/password"],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
        except FileNotFoundError as exc:
            raise RuntimeError(
                "1Password CLI (`op`) not found; install `op` or set SBM_APP_SIGNING_KEY"
            ) from exc
        if res.returncode != 0:
            raise RuntimeError(
                f"failed to read signing key from 1Password (set SBM_APP_SIGNING_KEY in CI): {res.stderr.strip()}"
            )
        raw = res.stdout.strip()
    if not raw:
        raise RuntimeError("signing key is empty")
    try:
        key_der = base64.b64decode(raw, validate=True)
    except Exception as exc:
        raise RuntimeError(f"invalid base64 in signing key: {exc}") from exc
    if not (0 < len(key_der) <= 4096):
        raise RuntimeError(f"unexpected signing key DER size: {len(key_der)} bytes")
    return key_der


def _write_all(fd: int, data: bytes) -> None:
    view = memoryview(data)
    written = 0
    while written < len(data):
        n = os.write(fd, view[written:])
        if n <= 0:
            raise RuntimeError("short write to pipe")
        written += n


def _first_party_public_key_der(key_id: str) -> bytes | None:
    sign_rs = (
        Path(__file__).resolve().parent.parent
        / "crates"
        / "sbm_app_runtime"
        / "src"
        / "sign.rs"
    )
    if not sign_rs.is_file():
        return None
    src = sign_rs.read_text(encoding="utf-8")
    m = re.search(rf'\("{re.escape(key_id)}"\s*,\s*"([^"]+)"\)', src)
    if not m:
        return None
    raw_pub = base64.b64decode(m.group(1), validate=True)
    if len(raw_pub) != 32:
        raise RuntimeError(f"invalid Ed25519 public key length for {key_id} in sign.rs")
    return ED25519_SPKI_PREFIX + raw_pub


def _verify_signature_with_pubkey(digest: bytes, sig: bytes, pub_spki_der: bytes) -> None:
    with (
        tempfile.NamedTemporaryFile() as pub_tmp,
        tempfile.NamedTemporaryFile() as sig_tmp,
        tempfile.NamedTemporaryFile() as dig_tmp,
    ):
        pub_tmp.write(pub_spki_der)
        pub_tmp.flush()
        sig_tmp.write(sig)
        sig_tmp.flush()
        dig_tmp.write(digest)
        dig_tmp.flush()
        res = subprocess.run(
            [
                "openssl",
                "pkeyutl",
                "-verify",
                "-rawin",
                "-pubin",
                "-keyform",
                "DER",
                "-inkey",
                pub_tmp.name,
                "-sigfile",
                sig_tmp.name,
                "-in",
                dig_tmp.name,
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        if res.returncode != 0:
            raise RuntimeError(
                "Ed25519 signature verification against crates/sbm_app_runtime/src/sign.rs "
                f"public key failed: {res.stderr.decode('utf-8', errors='replace').strip()}"
            )


def _canonical_listing_digest(files: dict[str, bytes]) -> bytes:
    listing = "".join(
        f"{hashlib.sha256(files[p]).hexdigest()}  {p}\n"
        for p in sorted(files)
        if p != "SIGNATURE"
    )
    return hashlib.sha256(listing.encode("utf-8")).digest()


def _sign_digest(
    digest: bytes,
    key_der: bytes,
    key_id: str = DEFAULT_SIGNING_KEY_ID,
    *,
    verify_repo_key: bool = True,
) -> bytes:
    r_fd, w_fd = os.pipe()
    try:
        _write_all(w_fd, key_der)
        os.close(w_fd)
        w_fd = -1
        with tempfile.NamedTemporaryFile() as tmp:
            tmp.write(digest)
            tmp.flush()
            try:
                res = subprocess.run(
                    [
                        "openssl",
                        "pkeyutl",
                        "-sign",
                        "-rawin",
                        "-keyform",
                        "DER",
                        "-inkey",
                        f"/dev/fd/{r_fd}",
                        "-in",
                        tmp.name,
                    ],
                    pass_fds=(r_fd,),
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                )
            except FileNotFoundError as exc:
                raise RuntimeError("`openssl` binary not found in PATH") from exc
            if res.returncode != 0:
                raise RuntimeError(
                    f"openssl ed25519 sign failed: {res.stderr.decode('utf-8', errors='replace').strip()}"
                )
            sig = res.stdout
    finally:
        if w_fd != -1:
            os.close(w_fd)
        os.close(r_fd)
    if len(sig) != 64:
        raise RuntimeError(f"expected 64-byte Ed25519 signature, got {len(sig)} bytes")
    if verify_repo_key:
        pub_spki = _first_party_public_key_der(key_id)
        if pub_spki is None:
            raise RuntimeError(f"unknown signing key id {key_id!r} in sign.rs")
        _verify_signature_with_pubkey(digest, sig, pub_spki)
    payload = {"key": key_id, "signature": base64.b64encode(sig).decode("ascii")}
    return (json.dumps(payload) + "\n").encode("utf-8")


def _sign_package_files(
    files: dict[str, bytes],
    key_der: bytes,
    key_id: str = DEFAULT_SIGNING_KEY_ID,
    *,
    verify_repo_key: bool = True,
) -> bytes:
    """Signs the canonical sorted `<sha256>  <path>\\n` listing matching
    `crates/sbm_app_runtime/src/sign.rs`."""
    return _sign_digest(
        _canonical_listing_digest(files),
        key_der,
        key_id=key_id,
        verify_repo_key=verify_repo_key,
    )


def _verify_fsba_bytes_signature(data: bytes, plugin_id: str) -> None:
    files: dict[str, bytes] = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tf:
        for member in tf.getmembers():
            if not member.isfile():
                continue
            f = tf.extractfile(member)
            if f is not None:
                files[member.name] = f.read()
    raw_sig = files.get("SIGNATURE")
    if raw_sig is None:
        raise RuntimeError(f"{plugin_id}: missing SIGNATURE in package")
    sig_doc = json.loads(raw_sig.decode("utf-8"))
    if not isinstance(sig_doc, dict) or set(sig_doc.keys()) != {"key", "signature"}:
        raise RuntimeError(f"{plugin_id}: malformed SIGNATURE JSON object")
    key_id = sig_doc["key"]
    sig_b64 = sig_doc["signature"]
    if not isinstance(key_id, str) or not isinstance(sig_b64, str):
        raise RuntimeError(f"{plugin_id}: SIGNATURE fields must be strings")
    sig = base64.b64decode(sig_b64.strip(), validate=True)
    pub_spki = _first_party_public_key_der(key_id)
    if pub_spki is None:
        raise RuntimeError(f"{plugin_id}: unknown signing key id {key_id!r}")
    _verify_signature_with_pubkey(_canonical_listing_digest(files), sig, pub_spki)


def _validate_manifest_hosts(manifest: dict, required_host: str, manifest_path: Path) -> None:
    raw = manifest.get("hosts")
    if raw is not None:
        if not isinstance(raw, list) or len(raw) > len(KNOWN_HOSTS):
            raise RuntimeError(f"{manifest_path}: invalid hosts field {raw!r}")
        seen: set[str] = set()
        for h in raw:
            if not isinstance(h, str) or h not in KNOWN_HOSTS or h in seen:
                raise RuntimeError(f"{manifest_path}: invalid hosts entry {h!r}")
            seen.add(h)
        if seen:
            if required_host not in seen:
                raise RuntimeError(f"{manifest_path}: package hosts {sorted(seen)} do not include {required_host!r}")
            return
    if required_host == "app" and manifest.get("kind") != "wasm":
        raise RuntimeError(f"{manifest_path}: kind {manifest.get('kind')!r} does not support host {required_host!r}")


def _read_pinned_toolchain(repo_root: Path, requested: str | None) -> str:
    if requested:
        return requested
    tc_file = repo_root / "crates" / "sbm_ffi" / "rust-toolchain.toml"
    m = re.search(r'^\s*channel\s*=\s*"([^"]+)"', tc_file.read_text(encoding="utf-8"), re.M)
    if not m:
        raise RuntimeError(f"could not read pinned toolchain from {tc_file}")
    return m.group(1)


def _proxy_docker_args(offline: bool) -> list[str]:
    if offline:
        return ["--network=none"]
    out: list[str] = []
    for var in ("HTTP_PROXY", "HTTPS_PROXY", "NO_PROXY", "http_proxy", "https_proxy", "no_proxy"):
        if var in os.environ:
            out.extend(["-e", var])
    return out


def _select_desk_app_names(apps_dir: Path, only_app: str | None) -> list[str]:
    names: list[str] = []
    for child in sorted(apps_dir.iterdir()):
        if not child.is_dir() or not (child / "manifest.json").is_file():
            continue
        if only_app is not None and child.name != only_app:
            continue
        names.append(child.name)
    if not names:
        raise RuntimeError(
            f"desk app {only_app!r} not found under {apps_dir}"
            if only_app
            else f"no desk apps found under {apps_dir}"
        )
    return names


def _build_desk_ui_local(repo_root: Path, app_name: str) -> None:
    frontend_dir = repo_root / "monitor" / "frontend"
    env = os.environ.copy()
    env.pop("SBM_APP_SIGNING_KEY", None)
    env["SBM_APP"] = app_name
    print(f"[ui] building {app_name} with vite", flush=True)
    res = subprocess.run(
        ["npx", "vite", "build", "-c", "vite.app.config.ts"],
        cwd=frontend_dir,
        env=env,
    )
    if res.returncode != 0:
        raise RuntimeError(f"vite build failed for {app_name} with exit code {res.returncode}")


def _run_build_desk_ui_in_docker(
    repo_root: Path,
    app_names: list[str],
    ui_image: str,
    *,
    offline: bool,
) -> int:
    uid = os.getuid() if hasattr(os, "getuid") else 0
    gid = os.getgid() if hasattr(os, "getgid") else 0
    q_apps = " ".join(shlex.quote(n) for n in app_names)
    npm_cmd = "npm ci --offline --no-audit --no-fund" if offline else "npm ci --no-audit --no-fund"
    # Stage sources under /tmp inside the container so Linux node_modules never
    # collide with a developer's host node_modules and stale UI assets are wiped.
    parts = [
        "rm -rf /tmp/sb-desk-ui",
        "mkdir -p /tmp/sb-desk-ui/monitor/frontend /tmp/sb-desk-ui/monitor/sdk /tmp/sb-desk-ui/monitor/apps",
        "tar -C /src/monitor/frontend --exclude=node_modules --exclude=dist -cf - . | tar -C /tmp/sb-desk-ui/monitor/frontend -xf -",
        "tar -C /src/monitor/sdk -cf - serverbox-desk | tar -C /tmp/sb-desk-ui/monitor/sdk -xf -",
        "tar -C /src/monitor/apps --exclude='*/target' -cf - . | tar -C /tmp/sb-desk-ui/monitor/apps -xf -",
        f"cd /tmp/sb-desk-ui/monitor/frontend && {npm_cmd}",
        f"for app in {q_apps}; do "
        "SBM_APP=\"$app\" npx vite build -c vite.app.config.ts; "
        "mkdir -p \"/src/monitor/apps/$app/target\"; "
        "rm -rf \"/src/monitor/apps/$app/target/ui\"; "
        "cp -R \"/tmp/sb-desk-ui/monitor/apps/$app/target/ui\" \"/src/monitor/apps/$app/target/ui\"; "
        "done",
    ]
    if uid:
        chown_targets = " ".join(
            shlex.quote(f"/src/monitor/apps/{n}/target") for n in app_names
        )
        parts.append(f"chown -R {uid}:{gid} {chown_targets}")
    docker_cmd = [
        "docker",
        "run",
        "--rm",
        "-v",
        f"{repo_root}:/src",
        "-w",
        "/src",
        *_proxy_docker_args(offline),
        ui_image,
        "sh",
        "-ceu",
        " && ".join(parts),
    ]
    print(f"[docker] building desk app UIs in {ui_image}", flush=True)
    return subprocess.run(docker_cmd).returncode


def _repo_rel_container_path(path: Path, repo_root: Path, flag: str) -> tuple[Path, str]:
    resolved = path.resolve()
    try:
        rel = resolved.relative_to(repo_root)
    except ValueError as exc:
        raise RuntimeError(f"{flag} path {resolved} must live inside repository root {repo_root}") from exc
    return rel, ("/src" if rel == Path(".") else f"/src/{rel.as_posix()}")


def _run_build_in_docker(args: argparse.Namespace, *, is_desk: bool) -> int:
    repo_root = Path(__file__).resolve().parent.parent
    if (args.sign or args.write_signatures) and not os.environ.get("SBM_APP_SIGNING_KEY", "").strip():
        raise RuntimeError(
            "--docker signing requires SBM_APP_SIGNING_KEY; for local 1Password keys, "
            "use `--emit-listings` with host `sign-listings` instead"
        )
    if is_desk and args.offline and not args.skip_ui and args.ui_builder_image == DEFAULT_UI_BUILDER_IMAGE:
        raise RuntimeError(
            "build-desk --docker --offline requires --skip-ui (with prebuilt target/ui) "
            "or a custom --ui-builder-image with a pre-seeded npm cache"
        )
    if is_desk and not args.skip_ui:
        app_names = _select_desk_app_names(args.plugins_dir.resolve(), args.app)
        rc = _run_build_desk_ui_in_docker(
            repo_root, app_names, args.ui_builder_image, offline=args.offline
        )
        if rc != 0:
            return rc
    toolchain = _read_pinned_toolchain(repo_root, args.toolchain)
    cmd_name = "build-desk" if is_desk else "build-bundled"
    inner_args = [cmd_name, "--toolchain", toolchain]
    if is_desk:
        inner_args.append("--skip-ui")
        if args.app:
            inner_args.extend(["--app", args.app])
    if args.offline:
        inner_args.append("--offline")
    if args.sign:
        inner_args.append("--sign")
    if args.write_signatures:
        inner_args.append("--write-signatures")
    if args.no_signature:
        inner_args.append("--no-signature")
    if args.skip_verify_signature:
        inner_args.append("--skip-verify-signature")
    if args.key_id:
        inner_args.extend(["--key-id", args.key_id])
    chown_paths: list[str] = []
    if args.emit_listings is not None:
        rel_emit, emit_path = _repo_rel_container_path(args.emit_listings, repo_root, "--emit-listings")
        inner_args.extend(["--emit-listings", emit_path])
        chown_paths.append(
            f"/src/{rel_emit.parent.as_posix()}"
            if rel_emit.parent != Path(".")
            else emit_path
        )
    rel_out, out_container_path = _repo_rel_container_path(args.out_dir, repo_root, "--out-dir")
    inner_args.extend(["--out-dir", out_container_path])
    if rel_out != Path("."):
        chown_paths.append(out_container_path)
    rel_plugins, plugins_container_path = _repo_rel_container_path(args.plugins_dir, repo_root, "--plugins-dir")
    inner_args.extend(["--plugins-dir", plugins_container_path])
    if args.write_signatures and rel_plugins != Path("."):
        chown_paths.append(plugins_container_path)
    uid = os.getuid() if hasattr(os, "getuid") else 0
    gid = os.getgid() if hasattr(os, "getgid") else 0
    q_tc = shlex.quote(toolchain)
    parts: list[str] = []
    if args.offline:
        parts.append(
            "(command -v python3 >/dev/null && command -v openssl >/dev/null || { echo 'offline build requires python3 and openssl in image' >&2; exit 1; })"
        )
    else:
        parts.append(
            "env -u SBM_APP_SIGNING_KEY sh -ceu "
            + shlex.quote(
                "(command -v python3 >/dev/null && command -v openssl >/dev/null || "
                "if command -v apk >/dev/null; then apk add --no-cache python3 openssl >/dev/null; "
                "else DEBIAN_FRONTEND=noninteractive apt-get update -qq && "
                "DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends python3 openssl >/dev/null; fi) && "
                f"(rustup toolchain list | grep -Eq {shlex.quote('^' + re.escape(toolchain) + '(-|$| )')} || rustup toolchain install {q_tc} --profile minimal --no-self-update) && "
                f"(rustup target list --installed --toolchain {q_tc} | grep -q '^wasm32-wasip2$' || rustup target add --toolchain {q_tc} wasm32-wasip2)"
            )
        )
    parts.append(
        "CARGO_TARGET_DIR=/tmp/sb-plugin-target python3 scripts/plugin-dev.py "
        + " ".join(shlex.quote(a) for a in inner_args)
    )
    if uid and chown_paths:
        parts.append(
            f"env -u SBM_APP_SIGNING_KEY chown -R {uid}:{gid} " + " ".join(shlex.quote(p) for p in chown_paths)
        )
    inner_cmd = " && ".join(parts)
    docker_cmd = [
        "docker",
        "run",
        "--rm",
        "-v",
        f"{repo_root}:/src",
        "-w",
        "/src",
        *_proxy_docker_args(args.offline),
    ]
    if args.sign or args.write_signatures:
        docker_cmd.extend(["-e", "SBM_APP_SIGNING_KEY"])
    docker_cmd.extend([args.builder_image, "sh", "-ceu", inner_cmd])
    print(f"[docker] running {cmd_name} in {args.builder_image}", flush=True)
    return subprocess.run(docker_cmd).returncode


def _check_wasm_no_host_paths(
    wasm_bytes: bytes,
    plugin_id: str,
    *,
    toolchain: str | None = None,
) -> None:
    env = os.environ.copy()
    repo_root = Path(__file__).resolve().parent.parent
    home = Path.home().resolve()
    cargo_home = Path(env.get("CARGO_HOME", str(home / ".cargo"))).resolve()
    rustup_home = Path(env.get("RUSTUP_HOME", str(home / ".rustup"))).resolve()
    sysroot = _rustc_sysroot(toolchain, env)
    candidates: list[bytes] = [b"/.rustup/", b"/.cargo/"]
    # Skip exact placeholder destinations (`/src`, `/cargo`, `/rustup`, `/user`)
    # used by `--remap-path-prefix` when building inside the pinned container.
    for path, placeholder in (
        (repo_root, "/src"),
        (cargo_home, "/cargo"),
        (rustup_home, "/rustup"),
    ):
        if str(path).rstrip("/\\") != placeholder:
            candidates.append(str(path).encode("utf-8"))
    for stage_path in (REPRODUCIBLE_STAGE_ROOT, REPRODUCIBLE_STAGE_ROOT.resolve()):
        candidates.append(str(stage_path).encode("utf-8"))
    if str(home).rstrip("/\\") != "/user":
        # Require a trailing separator on HOME so `/root` literals in Linux
        # probe code do not false-positive inside root-owned build containers.
        candidates.append((str(home).rstrip("/\\") + "/").encode("utf-8"))
    if sysroot is not None and str(sysroot).rstrip("/\\") != "/rustc":
        candidates.append(str(sysroot).encode("utf-8"))
    hits = sorted({c.decode("utf-8", errors="replace") for c in candidates if len(c) > 2 and c in wasm_bytes})
    for pat in (rb"/Users/[^/\x00]+/", rb"/home/[^/\x00]+/", rb"[A-Za-z]:\\Users\\[^\\\x00]+\\"):
        m = re.search(pat, wasm_bytes)
        if m:
            hits.append(m.group(0).decode("utf-8", errors="replace"))
    if hits:
        raise RuntimeError(f"host path leaked into {plugin_id} backend.wasm: {sorted(set(hits))}")


def _collect_package_files(
    plugin_dir: Path,
    *,
    include_signature: bool = True,
    force_repo_license: bool = False,
    ui_dir: Path | None = None,
) -> dict[str, bytes]:
    root = plugin_dir.resolve()
    manifest = root / "manifest.json"
    if not manifest.is_file():
        raise RuntimeError(f"missing manifest.json in {root}")

    files: dict[str, bytes] = {}
    rels = ("manifest.json", "backend.wasm", "LICENSE", "SIGNATURE") if include_signature else ("manifest.json", "backend.wasm", "LICENSE")
    for rel in rels:
        p = root / rel
        if p.exists() or p.is_symlink():
            _safe_regular_file(p, root)
            if p.is_file():
                files[rel] = p.read_bytes()
    if "LICENSE" not in files and ("SIGNATURE" not in files or force_repo_license):
        repo_root = Path(__file__).resolve().parent.parent
        repo_license = repo_root / "LICENSE"
        if (
            root.is_relative_to(repo_root)
            and repo_license.is_file()
            and not repo_license.is_symlink()
        ):
            files["LICENSE"] = repo_license.read_bytes()
    resolved_ui = ui_dir if ui_dir is not None else (root / "ui")
    if resolved_ui.is_symlink():
        raise RuntimeError(f"refused symlinked ui/ directory: {resolved_ui}")
    if resolved_ui.is_dir():
        ui_root = resolved_ui.resolve()
        if ui_dir is None and not ui_root.is_relative_to(root):
            raise RuntimeError(f"ui directory escapes plugin root: {resolved_ui}")
        for file in sorted(ui_root.rglob("*")):
            if file.is_symlink():
                raise RuntimeError(f"refused symlink in ui/: {file}")
            if file.is_file():
                _safe_regular_file(file, ui_root)
                rel_parts = file.relative_to(ui_root).parts
                if any(part.startswith(".") for part in rel_parts):
                    continue
                arc = "ui/" + file.relative_to(ui_root).as_posix()
                files[arc] = file.read_bytes()
    elif ui_dir is not None:
        raise RuntimeError(f"missing built ui directory: {resolved_ui}")
    return files


def pack_fsba(
    plugin_dir: Path,
    *,
    signing_key_der: bytes | None = None,
    key_id: str = DEFAULT_SIGNING_KEY_ID,
    files: dict[str, bytes] | None = None,
) -> bytes:
    if files is None:
        files = _collect_package_files(
            plugin_dir,
            include_signature=True,
            force_repo_license=signing_key_der is not None,
        )
    else:
        files = dict(files)

    if signing_key_der is not None:
        files["SIGNATURE"] = _sign_package_files(files, signing_key_der, key_id=key_id)

    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf, compresslevel=9, mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tf:
            for arc in sorted(files):
                data = files[arc]
                ti = tarfile.TarInfo(arc)
                ti.size = len(data)
                _normalize_tarinfo(ti)
                tf.addfile(ti, io.BytesIO(data))
    return buf.getvalue()


def _validate_header_value(name: str, value: str) -> None:
    if "\r" in value or "\n" in value:
        raise ValueError(f"invalid CR/LF in {name}")


def push_reload(base_url: str, token: str, fsba: bytes) -> dict:
    _validate_header_value("token", token)
    url = base_url.rstrip("/") + "/reload"
    req = urllib.request.Request(
        url,
        data=fsba,
        method="POST",
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/gzip",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {e.code}: {detail}") from None


class _BufferedSocket:
    def __init__(self, sock: socket.socket, initial: bytes = b"") -> None:
        self._sock = sock
        self._buf = bytearray(initial)

    def recv_exact(self, n: int) -> bytes:
        while len(self._buf) < n:
            chunk = self._sock.recv(max(4096, n - len(self._buf)))
            if not chunk:
                raise EOFError("websocket closed")
            self._buf.extend(chunk)
        out = bytes(self._buf[:n])
        del self._buf[:n]
        return out


def _send_ws_frame(sock: socket.socket, opcode: int, payload: bytes = b"") -> None:
    mask = secrets.token_bytes(4)
    header = bytearray([0x80 | opcode])
    length = len(payload)
    if length < 126:
        header.append(0x80 | length)
    elif length < 65536:
        header.append(0x80 | 126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(0x80 | 127)
        header.extend(struct.pack("!Q", length))
    header.extend(mask)
    masked = bytes(b ^ mask[i & 3] for i, b in enumerate(payload))
    sock.sendall(bytes(header) + masked)


def _print_log_text(text: str) -> None:
    try:
        evt = json.loads(text)
        lvl = str(evt.get("level", "info")).upper()
        pid = evt.get("pluginId", "?")
        msg = evt.get("message", "")
        print(f"[{lvl}] [{pid}] {msg}", flush=True)
    except json.JSONDecodeError:
        print(f"[LOG] {text}", flush=True)


def stream_logs_loop(base_url: str, token: str, stop_event: threading.Event) -> None:
    _validate_header_value("token", token)
    parsed = urllib.parse.urlparse(base_url)
    scheme = parsed.scheme.lower()
    use_tls = scheme in ("https", "wss")
    host = parsed.hostname or "127.0.0.1"
    _validate_header_value("host", host)
    port = parsed.port or (443 if use_tls else 80)
    prefix = parsed.path.rstrip("/")
    ws_path = f"{prefix}/logs"
    _validate_header_value("path", ws_path)

    while not stop_event.is_set():
        sock: socket.socket | None = None
        try:
            raw_sock = socket.create_connection((host, port), timeout=5)
            if use_tls:
                ctx = ssl.create_default_context()
                sock = ctx.wrap_socket(raw_sock, server_hostname=host)
            else:
                sock = raw_sock
            sock.settimeout(30)

            key = base64.b64encode(secrets.token_bytes(16)).decode("ascii")
            handshake = (
                f"GET {ws_path} HTTP/1.1\r\n"
                f"Host: {host}:{port}\r\n"
                f"Upgrade: websocket\r\n"
                f"Connection: Upgrade\r\n"
                f"Sec-WebSocket-Key: {key}\r\n"
                f"Sec-WebSocket-Version: 13\r\n"
                f"Authorization: Bearer {token}\r\n\r\n"
            )
            sock.sendall(handshake.encode("ascii"))

            raw = bytearray()
            while b"\r\n\r\n" not in raw:
                chunk = sock.recv(1024)
                if not chunk:
                    raise EOFError("handshake closed")
                raw.extend(chunk)
                if len(raw) > MAX_HANDSHAKE_BYTES:
                    raise RuntimeError("handshake headers exceed limit")

            sep = raw.index(b"\r\n\r\n")
            head = bytes(raw[:sep]).decode("latin1")
            rest = bytes(raw[sep + 4 :])
            lines = head.splitlines()
            if not lines or " 101 " not in lines[0]:
                raise RuntimeError(f"WS upgrade rejected: {lines[0] if lines else 'empty'}")

            headers: dict[str, str] = {}
            for line in lines[1:]:
                if ":" in line:
                    k, v = line.split(":", 1)
                    headers[k.strip().lower()] = v.strip()
            expected_accept = base64.b64encode(
                hashlib.sha1((key + WS_GUID).encode("ascii")).digest()
            ).decode("ascii")
            if headers.get("sec-websocket-accept") != expected_accept:
                raise RuntimeError("invalid Sec-WebSocket-Accept")

            reader = _BufferedSocket(sock, rest)
            fragments = bytearray()
            in_text_msg = False
            print("[logs] connected", flush=True)

            while not stop_event.is_set():
                try:
                    b0, b1 = reader.recv_exact(2)
                except TimeoutError:
                    continue
                fin = (b0 & 0x80) != 0
                opcode = b0 & 0x0F
                masked = (b1 & 0x80) != 0
                length = b1 & 0x7F
                if length == 126:
                    length = struct.unpack("!H", reader.recv_exact(2))[0]
                elif length == 127:
                    length = struct.unpack("!Q", reader.recv_exact(8))[0]
                if length > MAX_WS_MESSAGE_BYTES:
                    raise RuntimeError(f"WS frame too large: {length}")
                mask_key = reader.recv_exact(4) if masked else b""
                payload = reader.recv_exact(length)
                if masked:
                    payload = bytes(b ^ mask_key[i & 3] for i, b in enumerate(payload))

                if opcode == 0x8:  # close
                    try:
                        _send_ws_frame(sock, 0x8, payload[:2])
                    except OSError:
                        pass
                    break
                if opcode == 0x9:  # ping
                    _send_ws_frame(sock, 0xA, payload)
                    continue
                if opcode == 0xA:  # pong
                    continue
                if opcode == 0x1:  # text start
                    if fin:
                        _print_log_text(payload.decode("utf-8", errors="replace"))
                    else:
                        fragments = bytearray(payload)
                        in_text_msg = True
                elif opcode == 0x0 and in_text_msg:  # continuation
                    if len(fragments) + len(payload) > MAX_WS_MESSAGE_BYTES:
                        raise RuntimeError("fragmented WS message exceeds limit")
                    fragments.extend(payload)
                    if fin:
                        _print_log_text(fragments.decode("utf-8", errors="replace"))
                        fragments.clear()
                        in_text_msg = False
        except Exception as e:
            if not stop_event.is_set():
                print(f"[logs] disconnected ({e}); retrying in 2s...", flush=True)
                stop_event.wait(2.0)
        finally:
            if sock is not None:
                try:
                    sock.close()
                except OSError:
                    pass


def snapshot_mtimes(plugin_dir: Path, watch_src: bool) -> dict[str, int]:
    out: dict[str, int] = {}
    # In --build mode, `backend.wasm` is generated by `build_wasm`; watching it
    # would re-trigger an infinite rebuild/push loop after every build.
    roots = [plugin_dir / "manifest.json", plugin_dir / "ui"]
    if watch_src:
        roots.extend([plugin_dir / "src", plugin_dir / "wit", plugin_dir / "Cargo.toml"])
    else:
        roots.append(plugin_dir / "backend.wasm")
    for root in roots:
        if root.is_file() and not root.is_symlink():
            out[str(root)] = root.stat().st_mtime_ns
        elif root.is_dir() and not root.is_symlink():
            for p in root.rglob("*"):
                if p.is_file() and not p.is_symlink():
                    out[str(p)] = p.stat().st_mtime_ns
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description="ServerBox plugin dev CLI")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_init = sub.add_parser(
        "init",
        help="Scaffold a standalone third-party ServerBox Wasm plugin project",
    )
    p_init.add_argument("dir", type=Path)
    p_init.add_argument("--publisher", required=True, help="Publisher namespace (not `serverbox`)")
    p_init.add_argument("--name", required=True, help="Plugin short name")
    p_init.add_argument("--title", default=None, help="Display title")
    p_init.add_argument("--sdk-rev", default=None, help="Optional git rev/tag to pin sbm_plugin_sdk")
    p_init.add_argument("--force", action="store_true", help="Allow scaffolding into a non-empty dir")

    p_pack = sub.add_parser("pack", help="Package plugin directory into .fsba")
    p_pack.add_argument("dir", type=Path)
    p_pack.add_argument("-o", "--output", type=Path, required=True)
    p_pack.add_argument("--build", action="store_true", help="Run cargo build first")
    p_pack.add_argument("--sign", action="store_true", help="Sign with first-party Ed25519 key")
    p_pack.add_argument("--key-id", default=DEFAULT_SIGNING_KEY_ID, help="Signing key id")

    repo_root = Path(__file__).resolve().parent.parent
    for sub_name, sub_help, default_plugins, default_out in (
        (
            "build-bundled",
            "Build and pack all first-party plugins under plugins/ into assets/plugins/*.fsba",
            repo_root / "plugins",
            repo_root / "assets" / "plugins",
        ),
        (
            "build-desk",
            "Build and pack first-party Monitor desk apps under monitor/apps/ into store/desk/*.fsba",
            repo_root / "monitor" / "apps",
            repo_root / "store" / "desk",
        ),
        (
            "build-store",
            "Build, optionally sign, and generate index.json + SHA256SUMS + <id>-<version>.fsba for online distribution",
            repo_root / "plugins",
            repo_root / "dist" / "plugins",
        ),
    ):
        sp = sub.add_parser(sub_name, help=sub_help)
        sp.add_argument("--plugins-dir", type=Path, default=default_plugins)
        sp.add_argument("--out-dir", type=Path, default=default_out)
        sp.add_argument(
            "--offline",
            action="store_true",
            help="Pass --offline to cargo/npm build (for air-gapped / F-Droid builds)",
        )
        sp.add_argument(
            "--toolchain",
            default=None,
            help="Optional rustup toolchain to run cargo with",
        )
        sp.add_argument(
            "--sign",
            action="store_true",
            help="Sign packages with first-party Ed25519 key (SBM_APP_SIGNING_KEY or 1Password)",
        )
        sp.add_argument(
            "--key-id",
            default=DEFAULT_SIGNING_KEY_ID,
            help="Signing key id written into SIGNATURE",
        )
        if sub_name in ("build-bundled", "build-desk"):
            sp.add_argument(
                "--write-signatures",
                action="store_true",
                help="Write <package_dir>/SIGNATURE files when signing",
            )
            sp.add_argument(
                "--emit-listings",
                type=Path,
                default=None,
                help="Write canonical SHA-256 package digests to JSON for offline signing",
            )
            sp.add_argument(
                "--no-signature",
                action="store_true",
                help="Omit SIGNATURE from produced .fsba archives (unsigned dev builds)",
            )
            sp.add_argument(
                "--skip-verify-signature",
                action="store_true",
                help="Skip verifying committed SIGNATURE files against sign.rs",
            )
            sp.add_argument(
                "--docker",
                action="store_true",
                help=f"Run {sub_name} inside the pinned reproducible Linux container",
            )
            sp.add_argument(
                "--builder-image",
                default=DEFAULT_BUILDER_IMAGE,
                help="Pinned Docker Rust image digest used with --docker",
            )
        if sub_name == "build-desk":
            sp.add_argument(
                "--app",
                default=None,
                help="Build only a single desk app directory under monitor/apps/",
            )
            sp.add_argument(
                "--skip-ui",
                action="store_true",
                help="Pack existing monitor/apps/<name>/target/ui instead of running Vite",
            )
            sp.add_argument(
                "--ui-builder-image",
                default=DEFAULT_UI_BUILDER_IMAGE,
                help="Pinned Docker Node image digest used to build desk app UIs",
            )

    p_sign = sub.add_parser(
        "sign-listings",
        help="Sign canonical package digests emitted by build-bundled/build-desk --emit-listings",
    )
    p_sign.add_argument("listings", type=Path, nargs="+")
    p_sign.add_argument(
        "--plugins-dir",
        type=Path,
        default=repo_root / "plugins",
    )
    p_sign.add_argument("--key-id", default=DEFAULT_SIGNING_KEY_ID)

    for name in ("push", "watch", "dev"):
        sp = sub.add_parser(name, help=f"{name.title()} plugin hot reload")
        sp.add_argument("dir", type=Path)
        sp.add_argument("--url", required=True, help="Dev server base URL, e.g. http://192.168.1.5:12345")
        sp.add_argument("--token", required=True, help="Ephemeral Bearer token shown in ServerBox")
        if name != "dev":
            sp.add_argument("--build", action="store_true", help="Build wasm32-wasip2 before pushing")
        if name in ("watch", "dev"):
            sp.add_argument("--no-logs", action="store_true", help="Do not stream WebSocket logs")

    args = parser.parse_args()

    if args.cmd == "init":
        publisher = args.publisher.strip()
        name = args.name.strip()
        if publisher == "serverbox":
            raise RuntimeError("publisher `serverbox` is reserved for first-party signed plugins")
        plugin_id = f"{publisher}.{name}"
        if not PLUGIN_ID_RE.match(plugin_id):
            raise RuntimeError(f"invalid plugin id {plugin_id!r}")
        title = (args.title or name.replace("_", " ").title()).strip()
        target = args.dir.resolve()
        if target.exists() and any(target.iterdir()) and not args.force:
            raise RuntimeError(f"target directory {target} is not empty (pass --force to overwrite)")
        (target / "src").mkdir(parents=True, exist_ok=True)
        (target / "wit").mkdir(parents=True, exist_ok=True)
        (target / ".github" / "workflows").mkdir(parents=True, exist_ok=True)
        repo_wit = Path(__file__).resolve().parent.parent / "crates" / "sbm_app_runtime" / "wit" / "app.wit"
        if repo_wit.is_file():
            deps_dir = target / "wit" / "deps" / "sbm-app"
            deps_dir.mkdir(parents=True, exist_ok=True)
            (deps_dir / "app.wit").write_bytes(repo_wit.read_bytes())
        crate_name = f"{publisher}-{name}".replace("_", "-")
        wit_pub = publisher.replace("_", "-")
        wit_name = name.replace("_", "-")
        # TODO: switch default to a release tag once `plugin-system` merges to `main`.
        sdk_dep = (
            f'{{ git = "https://github.com/lollipopkit/ServerBox", rev = {json.dumps(args.sdk_rev)}, package = "sbm_plugin_sdk" }}'
            if args.sdk_rev
            else '{ git = "https://github.com/lollipopkit/ServerBox", branch = "main", package = "sbm_plugin_sdk" }'
        )
        title_lit = json.dumps(title, ensure_ascii=False)
        hello_en = json.dumps(f"Hello from {plugin_id}", ensure_ascii=False)
        hello_zh = json.dumps(f"来自 {plugin_id}", ensure_ascii=False)
        hello_tw = json.dumps(f"來自 {plugin_id}", ensure_ascii=False)
        (target / "manifest.json").write_text(
            json.dumps(
                {
                    "publisher": publisher,
                    "name": name,
                    "version": "0.1.0",
                    "api": 2,
                    "kind": "wasm",
                    "title": {"en": title},
                    "description": {"en": f"{title} plugin for ServerBox."},
                    "glyph": "extension",
                    "tone": "sky",
                    "permissions": [],
                    "os": [],
                    "hosts": ["app", "monitor"],
                },
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        (target / "Cargo.toml").write_text(
            f"""[package]
name = "{crate_name}"
version = "0.1.0"
edition = "2024"

[workspace]

[lib]
crate-type = ["cdylib", "rlib"]

[dependencies]
sbm_plugin_sdk = {sdk_dep}
serde_json = "1"

[target.'cfg(target_arch = "wasm32")'.dependencies]
wit-bindgen = {{ version = "0.63", default-features = false, features = ["macros", "realloc"] }}

[profile.release]
opt-level = "s"
lto = true
strip = true
codegen-units = 1
panic = "abort"
""",
            encoding="utf-8",
        )
        (target / "wit" / "plugin.wit").write_text(
            f"""package {wit_pub}:{wit_name}@0.1.0;

world plugin {{
  include sbm:app/imports@0.1.0;
  export sbm:app/ui@0.1.0;
}}
""",
            encoding="utf-8",
        )
        (target / "src" / "lib.rs").write_text(
            f"""use sbm_plugin_sdk::{{UiActionResult, UiNode, UiSpec, i18n::{{Lang, pick_zh_tw}}}};

#[cfg(target_arch = "wasm32")]
mod bindings {{
    wit_bindgen::generate!({{
        world: "plugin",
        path: ["wit"],
        generate_all,
    }});
}}

fn build_spec(lang: Lang) -> UiSpec {{
    UiSpec::new(UiNode::card(
        Some(pick_zh_tw(lang, {title_lit}, {title_lit}, {title_lit})),
        vec![UiNode::Text {{
            text: pick_zh_tw(lang, {hello_en}, {hello_zh}, {hello_tw}).into(),
            text_key: None,
            style: None,
            monospace: false,
            tone: None,
        }}],
    ))
}}

#[cfg(target_arch = "wasm32")]
struct Plugin;

#[cfg(target_arch = "wasm32")]
impl bindings::exports::sbm::app::ui::Guest for Plugin {{
    fn spec() -> Result<String, bindings::sbm::app::types::Error> {{
        let lang = Lang::from_tag(&bindings::sbm::app::host::locale());
        build_spec(lang).to_json().map_err(bindings::sbm::app::types::Error::Internal)
    }}

    fn action(_action_id: String, _payload: String) -> Result<String, bindings::sbm::app::types::Error> {{
        UiActionResult::new().to_json().map_err(bindings::sbm::app::types::Error::Internal)
    }}

    fn card() -> Result<String, bindings::sbm::app::types::Error> {{
        serde_json::to_string(&UiNode::Hidden).map_err(|e| bindings::sbm::app::types::Error::Internal(e.to_string()))
    }}
}}

#[cfg(target_arch = "wasm32")]
bindings::export!(Plugin with_types_in bindings);
""",
            encoding="utf-8",
        )
        (target / "README.md").write_text(
            f"""# {title} (`{plugin_id}`)

Standalone ServerBox Wasm Component plugin.

## Development

1. Copy `crates/sbm_app_runtime/wit/app.wit` into `wit/deps/sbm-app/app.wit` (or point `wit/plugin.wit` at your checkout).
2. Enable Developer Hot-Reload inside ServerBox -> Plugins.
3. Run:

```sh
python3 path/to/scripts/plugin-dev.py dev . --url http://<host>:<port> --token <token>
```
""",
            encoding="utf-8",
        )
        (target / ".github" / "workflows" / "plugin.yml").write_text(
            """name: Build plugin

on: [push, pull_request]

jobs:
  build:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7
      - uses: dtolnay/rust-toolchain@stable
        with:
          targets: wasm32-wasip2
      - run: cargo build --release --target wasm32-wasip2
""",
            encoding="utf-8",
        )
        print(f"[init] scaffolded {plugin_id} in {target}")
        return 0

    if args.cmd == "sign-listings":
        allowed_bases = {
            "plugins": (repo_root / "plugins").resolve(),
            "monitor/apps": (repo_root / "monitor" / "apps").resolve(),
        }
        default_plugins_dir = args.plugins_dir.resolve()
        if default_plugins_dir not in allowed_bases.values():
            raise RuntimeError(
                f"--plugins-dir must be one of {[str(p) for p in allowed_bases.values()]}, got {default_plugins_dir}"
            )
        signing_key_der = _load_signing_key_der()
        os.environ.pop("SBM_APP_SIGNING_KEY", None)
        for listing_path in args.listings:
            listings = json.loads(listing_path.read_text(encoding="utf-8"))
            if not isinstance(listings, list):
                raise RuntimeError(f"{listing_path}: expected JSON array of listings")
            for item in listings:
                if not isinstance(item, dict):
                    raise RuntimeError(f"{listing_path}: expected object entry, got {type(item).__name__}")
                item_id = item.get("id")
                if not isinstance(item_id, str) or not PLUGIN_ID_RE.match(item_id):
                    raise RuntimeError(f"{listing_path}: invalid listing id {item_id!r}")
                base_name = item.get("base")
                if base_name is None:
                    base_dir = default_plugins_dir
                elif isinstance(base_name, str) and base_name in allowed_bases:
                    base_dir = allowed_bases[base_name]
                else:
                    raise RuntimeError(f"disallowed listing base: {base_name!r}")
                rel_dir = item.get("dir")
                if (
                    not isinstance(rel_dir, str)
                    or not rel_dir
                    or rel_dir in (".", "..")
                    or "/" in rel_dir
                    or "\\" in rel_dir
                ):
                    raise RuntimeError(f"invalid listing dir: {rel_dir!r}")
                raw_plugin_dir = base_dir / rel_dir
                if raw_plugin_dir.is_symlink() or not raw_plugin_dir.is_dir():
                    raise RuntimeError(f"refused non-directory or symlink listing dir: {raw_plugin_dir}")
                plugin_dir = raw_plugin_dir.resolve()
                manifest_path = plugin_dir / "manifest.json"
                if (
                    plugin_dir == base_dir
                    or not plugin_dir.is_relative_to(base_dir)
                    or manifest_path.is_symlink()
                    or not manifest_path.is_file()
                ):
                    raise RuntimeError(f"invalid listing dir: {rel_dir!r}")
                manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
                manifest_pub = str(manifest.get("publisher", ""))
                manifest_id = f"{manifest_pub}.{manifest.get('name', '')}"
                if manifest_pub != "serverbox" or manifest_id != item_id:
                    raise RuntimeError(
                        f"listing id {item_id!r} does not match first-party manifest {manifest_id!r} at {manifest_path}"
                    )
                digest_b64 = item.get("digestB64")
                if not isinstance(digest_b64, str):
                    raise RuntimeError(f"missing digestB64 for {item_id}")
                digest = base64.b64decode(digest_b64, validate=True)
                if len(digest) != 32:
                    raise RuntimeError(f"invalid SHA-256 digest length ({len(digest)}) for {item_id}")
                sig_bytes = _sign_digest(digest, signing_key_der, key_id=args.key_id)
                sig_path = plugin_dir / "SIGNATURE"
                if sig_path.is_symlink():
                    raise RuntimeError(f"refused symlinked SIGNATURE path: {sig_path}")
                fd, tmp_name = tempfile.mkstemp(prefix=".SIGNATURE.", dir=plugin_dir)
                try:
                    os.write(fd, sig_bytes)
                    os.close(fd)
                    fd = -1
                    os.chmod(tmp_name, 0o644)
                    os.replace(tmp_name, sig_path)
                except BaseException:
                    if fd != -1:
                        os.close(fd)
                    Path(tmp_name).unlink(missing_ok=True)
                    raise
                print(f"[signed] {item_id} -> {sig_path}")
        return 0

    if args.cmd in ("build-bundled", "build-desk", "build-store"):
        is_store = args.cmd == "build-store"
        is_desk = args.cmd == "build-desk"
        if not is_store and args.docker:
            return _run_build_in_docker(args, is_desk=is_desk)
        plugins_dir: Path = args.plugins_dir.resolve()
        out_dir: Path = args.out_dir.resolve()
        out_dir.mkdir(parents=True, exist_ok=True)
        do_sign = args.sign or (not is_store and args.write_signatures)
        signing_key_der = _load_signing_key_der() if do_sign else None
        os.environ.pop("SBM_APP_SIGNING_KEY", None)
        emitted_listings: list[dict[str, str]] = []
        bundled_dart = repo_root / "lib" / "core" / "plugin" / "plugin_bundled.dart"
        bundled_src = bundled_dart.read_text(encoding="utf-8") if bundled_dart.is_file() else ""
        desk_catalog_rs = repo_root / "monitor" / "src" / "apps" / "catalog.rs"
        desk_registered: set[str] = set()
        if is_desk and desk_catalog_rs.is_file():
            desk_catalog_src = desk_catalog_rs.read_text(encoding="utf-8")
            desk_match = re.search(r"const\s+BUNDLED:.*?=\s*desk!\[(.*?)\];", desk_catalog_src, re.S)
            if not desk_match:
                raise RuntimeError(f"could not parse BUNDLED desk![] list in {desk_catalog_rs}")
            desk_registered = set(re.findall(r'"([^"]+)"', desk_match.group(1)))
            if not desk_registered:
                raise RuntimeError(f"parsed empty BUNDLED desk![] list in {desk_catalog_rs}")
        only_app = args.app if is_desk else None
        selected_names = set(_select_desk_app_names(plugins_dir, only_app)) if is_desk else None
        built = 0
        expected_outputs: set[Path] = set()
        seen_ids: set[str] = set()
        store_entries: list[dict] = []
        checksum_pairs: list[tuple[str, str]] = []
        for child in sorted(plugins_dir.iterdir()):
            manifest_path = child / "manifest.json"
            if not child.is_dir() or not manifest_path.is_file():
                continue
            if selected_names is not None and child.name not in selected_names:
                continue
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            publisher = str(manifest["publisher"])
            if publisher == "example":
                raise RuntimeError(f"refused to bundle example/demo plugin from {child}")
            plugin_id = f"{publisher}.{manifest['name']}"
            if not PLUGIN_ID_RE.match(plugin_id):
                raise RuntimeError(f"invalid plugin id {plugin_id!r} in {manifest_path}")
            if plugin_id in seen_ids:
                raise RuntimeError(f"duplicate plugin id {plugin_id!r} in {manifest_path}")
            seen_ids.add(plugin_id)
            version = str(manifest["version"]).strip()
            if not version or "/" in version or "\\" in version or ".." in version:
                raise RuntimeError(f"invalid plugin version {version!r} in {manifest_path}")
            _validate_manifest_hosts(manifest, "monitor" if is_desk else "app", manifest_path)
            if is_desk:
                if desk_registered and plugin_id not in desk_registered:
                    raise RuntimeError(
                        f"{plugin_id} is not registered in {desk_catalog_rs.name}; "
                        "add it to BUNDLED before building"
                    )
            elif not is_store:
                m = re.search(
                    rf"id:\s*'{re.escape(plugin_id)}'\s*,\s*version:\s*'([^']+)'",
                    bundled_src,
                )
                if not m:
                    raise RuntimeError(
                        f"{plugin_id} is not registered in {bundled_dart.name}; "
                        "add it to kBundledPlugins before bundling"
                    )
                if m.group(1) != version:
                    raise RuntimeError(
                        f"version mismatch for {plugin_id}: manifest.json has {version} "
                        f"but {bundled_dart.name} has {m.group(1)}"
                    )
            if is_desk and not args.skip_ui:
                _build_desk_ui_local(repo_root, child.name)
            wasm_tmp = build_wasm(
                child,
                locked=True,
                offline=args.offline or os.environ.get("CARGO_NET_OFFLINE", "").lower() == "true",
                toolchain=args.toolchain,
                reproducible=True,
            )
            try:
                if is_store or is_desk:
                    _check_wasm_no_host_paths(
                        wasm_tmp.read_bytes(),
                        plugin_id,
                        toolchain=args.toolchain,
                    )
                ui_dir = (child / "target" / "ui") if is_desk else None
                no_signature = (not is_store) and args.no_signature
                if no_signature and signing_key_der is not None:
                    raise RuntimeError("--no-signature cannot be combined with --sign or --write-signatures")
                pkg_files = _collect_package_files(
                    child,
                    include_signature=(signing_key_der is None and not no_signature),
                    force_repo_license=True,
                    ui_dir=ui_dir,
                )
                if is_desk and "ui/index.html" not in pkg_files:
                    raise RuntimeError(f"{plugin_id}: missing ui/index.html in {ui_dir}")
                if not is_store and signing_key_der is not None:
                    sig_bytes = _sign_package_files(
                        pkg_files, signing_key_der, key_id=args.key_id
                    )
                    pkg_files["SIGNATURE"] = sig_bytes
                    if args.write_signatures:
                        sig_path = child / "SIGNATURE"
                        if sig_path.is_symlink():
                            raise RuntimeError(f"refused symlinked SIGNATURE path: {sig_path}")
                        sig_path.write_bytes(sig_bytes)
                    data = pack_fsba(child, files=pkg_files)
                else:
                    if not is_store and args.emit_listings is not None:
                        listing_item = {
                            "id": plugin_id,
                            "dir": child.name,
                            "digestB64": base64.b64encode(
                                _canonical_listing_digest(pkg_files)
                            ).decode("ascii"),
                        }
                        if plugins_dir == (repo_root / "monitor" / "apps").resolve():
                            listing_item["base"] = "monitor/apps"
                        elif plugins_dir == (repo_root / "plugins").resolve():
                            listing_item["base"] = "plugins"
                        emitted_listings.append(listing_item)
                    data = pack_fsba(
                        child,
                        signing_key_der=signing_key_der,
                        key_id=args.key_id,
                        files=pkg_files,
                    )
                if (
                    not is_store
                    and signing_key_der is None
                    and not no_signature
                    and args.emit_listings is None
                    and not args.skip_verify_signature
                ):
                    if publisher == "serverbox" and "SIGNATURE" not in pkg_files:
                        rel_parent = "monitor/apps" if is_desk else "plugins"
                        raise RuntimeError(
                            f"{plugin_id}: missing committed {rel_parent}/{child.name}/SIGNATURE"
                        )
                    if "SIGNATURE" in pkg_files:
                        _verify_fsba_bytes_signature(data, plugin_id)
            finally:
                wasm_tmp.unlink(missing_ok=True)
            if len(data) > MAX_STORE_PACKAGE_BYTES:
                raise RuntimeError(
                    f"{plugin_id} package exceeds {MAX_STORE_PACKAGE_BYTES} bytes ({len(data)})"
                )
            filename = f"{plugin_id}-{version}.fsba" if is_store else f"{plugin_id}.fsba"
            out_path = out_dir / filename
            out_path.write_bytes(data)
            expected_outputs.add(out_path.resolve())
            digest_hex = hashlib.sha256(data).hexdigest()
            print(f"wrote {out_path} ({len(data)} bytes, sha256={digest_hex[:12]})")
            if is_store:
                checksum_pairs.append((filename, digest_hex))
                entry: dict = {
                    "id": plugin_id,
                    "version": version,
                    "kind": manifest.get("kind", "wasm"),
                    "url": filename,
                    "sha256": digest_hex,
                    "size": len(data),
                    "glyph": manifest.get("glyph", "extension"),
                    "tone": manifest.get("tone", "sky"),
                    "os": manifest.get("os", []),
                    "title": manifest.get("title", plugin_id),
                    "permissions": manifest.get("permissions", []),
                }
                if "hosts" in manifest:
                    entry["hosts"] = manifest["hosts"]
                if "description" in manifest:
                    entry["description"] = manifest["description"]
                if signing_key_der is not None:
                    entry["signedBy"] = args.key_id
                store_entries.append(entry)
            built += 1
        if built == 0:
            print(f"no plugins found in {plugins_dir}", file=sys.stderr)
            return 1
        if only_app is None:
            for stale in sorted(out_dir.glob("*.fsba")):
                if stale.resolve() not in expected_outputs:
                    stale.unlink()
                    print(f"removed stale {stale}")
        if not is_store and args.emit_listings is not None:
            args.emit_listings.parent.mkdir(parents=True, exist_ok=True)
            args.emit_listings.write_text(
                json.dumps(emitted_listings, indent=2) + "\n",
                encoding="utf-8",
            )
            print(f"wrote {args.emit_listings} ({len(emitted_listings)} listings)")
        if is_store:
            generated_at = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            index_doc = {
                "schema": 1,
                "generatedAt": generated_at,
                "plugins": sorted(store_entries, key=lambda e: e["id"]),
            }
            index_path = out_dir / "index.json"
            index_path.write_text(
                json.dumps(index_doc, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
            )
            sums_path = out_dir / "SHA256SUMS"
            sums_path.write_text(
                "".join(f"{digest}  {fname}\n" for fname, digest in sorted(checksum_pairs)),
                encoding="utf-8",
            )
            print(f"wrote {index_path} ({len(store_entries)} plugins) and {sums_path}")
        return 0

    plugin_dir: Path = args.dir.resolve()

    if args.cmd == "pack":
        if args.build:
            build_wasm(plugin_dir)
        signing_key_der = _load_signing_key_der() if args.sign else None
        data = pack_fsba(plugin_dir, signing_key_der=signing_key_der, key_id=args.key_id)
        args.output.write_bytes(data)
        print(f"wrote {args.output} ({len(data)} bytes)")
        return 0

    do_build = True if args.cmd == "dev" else args.build

    def deploy_once() -> bool:
        try:
            if do_build:
                build_wasm(plugin_dir)
            data = pack_fsba(plugin_dir)
            reply = push_reload(args.url, args.token, data)
            print(
                f"[reload] {reply.get('id')} v{reply.get('version')} "
                f"gen={reply.get('generation')} pending={reply.get('pendingPermissions', [])}",
                flush=True,
            )
            return True
        except Exception as e:
            print(f"[error] {e}", file=sys.stderr, flush=True)
            return False

    if args.cmd == "push":
        return 0 if deploy_once() else 1

    stop = threading.Event()
    if not args.no_logs:
        threading.Thread(
            target=stream_logs_loop,
            args=(args.url, args.token, stop),
            daemon=True,
        ).start()

    deploy_once()
    prev = snapshot_mtimes(plugin_dir, do_build)
    try:
        while True:
            time.sleep(0.5)
            cur = snapshot_mtimes(plugin_dir, do_build)
            if cur != prev:
                prev = cur
                deploy_once()
    except KeyboardInterrupt:
        stop.set()
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
