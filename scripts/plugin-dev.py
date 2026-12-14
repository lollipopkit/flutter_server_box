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
import gzip
import hashlib
import io
import json
import os
import re
import secrets
import socket
import ssl
import struct
import subprocess
import sys
import tarfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
MAX_HANDSHAKE_BYTES = 16 * 1024
MAX_WS_MESSAGE_BYTES = 1024 * 1024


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


def _inherited_encoded_rustflags(env: dict[str, str]) -> list[str]:
    encoded = env.get("CARGO_ENCODED_RUSTFLAGS", "")
    if encoded:
        return encoded.split("\x1f")
    for name in ("RUSTFLAGS", "CARGO_BUILD_RUSTFLAGS"):
        raw = env.get(name, "").strip()
        if raw:
            return raw.split()
    return []


def build_wasm(
    plugin_dir: Path,
    *,
    locked: bool = False,
    offline: bool = False,
    toolchain: str | None = None,
    reproducible: bool = False,
) -> Path:
    cargo_toml = plugin_dir / "Cargo.toml"
    if not cargo_toml.is_file():
        raise RuntimeError(f"Cargo.toml not found in {plugin_dir}")
    cmd = (
        ["rustup", "run", toolchain, "cargo"] if toolchain else ["cargo"]
    ) + [
        "build",
        "--release",
        "--target",
        "wasm32-wasip2",
        "--manifest-path",
        str(cargo_toml),
        "--message-format=json-render-diagnostics",
    ]
    if locked:
        cmd.append("--locked")
    if offline:
        cmd.append("--offline")
    env = os.environ.copy()
    if reproducible:
        repo_root = Path(__file__).resolve().parent.parent
        cargo_home = Path(env.get("CARGO_HOME", str(Path.home() / ".cargo"))).resolve()
        rustup_home = Path(env.get("RUSTUP_HOME", str(Path.home() / ".rustup"))).resolve()
        sysroot = _rustc_sysroot(toolchain, env)
        flags = _inherited_encoded_rustflags(env)
        # More specific prefixes first so sysroot remaps to /rustc before
        # rustup_home catches any remaining toolchain paths.
        remap_pairs: list[tuple[Path, str]] = [
            (repo_root, "/src"),
            (cargo_home, "/cargo"),
        ]
        if sysroot is not None:
            remap_pairs.append((sysroot, "/rustc"))
        remap_pairs.append((rustup_home, "/rustup"))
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

    manifest_resolved = cargo_toml.resolve()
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
        raise RuntimeError(f"no .wasm artifact reported by cargo for {cargo_toml}")
    if len(unique) > 1:
        names = ", ".join(str(p) for p in unique)
        raise RuntimeError(f"ambiguous .wasm artifacts produced for {cargo_toml}: {names}")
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


def pack_fsba(plugin_dir: Path) -> bytes:
    root = plugin_dir.resolve()
    manifest = root / "manifest.json"
    if not manifest.is_file():
        raise RuntimeError(f"missing manifest.json in {root}")

    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf, compresslevel=9, mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tf:
            for rel in ("manifest.json", "backend.wasm", "SIGNATURE"):
                p = root / rel
                if p.exists() or p.is_symlink():
                    _safe_regular_file(p, root)
                    if p.is_file():
                        tf.add(p, arcname=rel, filter=_normalize_tarinfo)
            ui_dir = root / "ui"
            if ui_dir.is_symlink():
                raise RuntimeError(f"refused symlinked ui/ directory: {ui_dir}")
            if ui_dir.is_dir():
                for file in sorted(ui_dir.rglob("*")):
                    if file.is_symlink():
                        raise RuntimeError(f"refused symlink in ui/: {file}")
                    if file.is_file():
                        _safe_regular_file(file, root)
                        arc = file.relative_to(root).as_posix()
                        tf.add(file, arcname=arc, filter=_normalize_tarinfo)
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

    p_pack = sub.add_parser("pack", help="Package plugin directory into .fsba")
    p_pack.add_argument("dir", type=Path)
    p_pack.add_argument("-o", "--output", type=Path, required=True)
    p_pack.add_argument("--build", action="store_true", help="Run cargo build first")

    p_bundled = sub.add_parser(
        "build-bundled",
        help="Build and pack all first-party plugins under plugins/ into assets/plugins/*.fsba",
    )
    p_bundled.add_argument(
        "--plugins-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "plugins",
    )
    p_bundled.add_argument(
        "--out-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "assets" / "plugins",
    )
    p_bundled.add_argument(
        "--offline",
        action="store_true",
        help="Pass --offline to cargo build (for air-gapped / F-Droid builds)",
    )
    p_bundled.add_argument(
        "--toolchain",
        default=None,
        help="Optional rustup toolchain to run cargo with",
    )

    for name in ("push", "watch"):
        sp = sub.add_parser(name, help=f"{name.title()} plugin hot reload")
        sp.add_argument("dir", type=Path)
        sp.add_argument("--url", required=True, help="Dev server base URL, e.g. http://192.168.1.5:12345")
        sp.add_argument("--token", required=True, help="Ephemeral Bearer token shown in ServerBox")
        sp.add_argument("--build", action="store_true", help="Build wasm32-wasip2 before pushing")
        if name == "watch":
            sp.add_argument("--no-logs", action="store_true", help="Do not stream WebSocket logs")

    args = parser.parse_args()

    if args.cmd == "build-bundled":
        plugins_dir: Path = args.plugins_dir.resolve()
        out_dir: Path = args.out_dir.resolve()
        out_dir.mkdir(parents=True, exist_ok=True)
        bundled_dart = (
            Path(__file__).resolve().parent.parent
            / "lib"
            / "core"
            / "plugin"
            / "plugin_bundled.dart"
        )
        bundled_src = bundled_dart.read_text(encoding="utf-8") if bundled_dart.is_file() else ""
        built = 0
        expected_outputs: set[Path] = set()
        for child in sorted(plugins_dir.iterdir()):
            manifest_path = child / "manifest.json"
            if not child.is_dir() or not manifest_path.is_file():
                continue
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            publisher = str(manifest["publisher"])
            if publisher == "example":
                raise RuntimeError(f"refused to bundle example/demo plugin from {child}")
            plugin_id = f"{publisher}.{manifest['name']}"
            version = str(manifest["version"])
            m = re.search(
                rf"id:\s*'{re.escape(plugin_id)}'\s*,\s*version:\s*'([^']+)'",
                bundled_src,
            )
            if m and m.group(1) != version:
                raise RuntimeError(
                    f"version mismatch for {plugin_id}: manifest.json has {version} "
                    f"but {bundled_dart.name} has {m.group(1)}"
                )
            wasm_tmp = build_wasm(
                child,
                locked=True,
                offline=args.offline or os.environ.get("CARGO_NET_OFFLINE", "").lower() == "true",
                toolchain=args.toolchain,
                reproducible=True,
            )
            try:
                data = pack_fsba(child)
            finally:
                wasm_tmp.unlink(missing_ok=True)
            out_path = out_dir / f"{plugin_id}.fsba"
            out_path.write_bytes(data)
            expected_outputs.add(out_path.resolve())
            print(f"wrote {out_path} ({len(data)} bytes)")
            built += 1
        if built == 0:
            print(f"no plugins found in {plugins_dir}", file=sys.stderr)
            return 1
        for stale in sorted(out_dir.glob("*.fsba")):
            if stale.resolve() not in expected_outputs:
                stale.unlink()
                print(f"removed stale {stale}")
        return 0

    plugin_dir: Path = args.dir.resolve()

    if args.cmd == "pack":
        if args.build:
            build_wasm(plugin_dir)
        data = pack_fsba(plugin_dir)
        args.output.write_bytes(data)
        print(f"wrote {args.output} ({len(data)} bytes)")
        return 0

    def deploy_once() -> bool:
        try:
            if args.build:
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
    prev = snapshot_mtimes(plugin_dir, args.build)
    try:
        while True:
            time.sleep(0.5)
            cur = snapshot_mtimes(plugin_dir, args.build)
            if cur != prev:
                prev = cur
                deploy_once()
    except KeyboardInterrupt:
        stop.set()
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
