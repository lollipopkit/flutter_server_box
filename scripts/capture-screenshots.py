#!/usr/bin/env python3
"""Automated ServerBox screenshot capture, conversion, and upload tool.

Drives the real app across macOS, iPhone simulator, and iPhone Duo simulator
(or an optional physical iPhone) using `integration_test/screenshot_test.dart`
paired with an authenticated local HTTP callback bridge.

Features:
- Boots existing iOS simulators (never creates new simulators), sets a clean
  9:41 status bar, clears overrides on exit, and shuts down simulators it booted.
- Reads Monitor & optional sudo passwords from 1Password once per run (driven
  by an optional local `--config <json>` file, never committed to git) and
  delivers them to the test process over an authenticated one-time loopback
  `GET /seed` endpoint so secrets are never written to disk or compiled into
  Flutter build artifacts.
- Automatically probes HTTPS Monitor self-signed TLS SHA-256 fingerprints.
- Optionally creates a temporary read-only `PVEAuditor` API token for simulator
  Virt shots and revokes it unconditionally on exit (including SIGTERM/SIGHUP).
- Captures real-time screenshots atomically as each feature page settles:
  * macOS: in-process Retina `RepaintBoundary` PNG posted to loopback bridge.
  * iOS Simulators: host runs `xcrun simctl io <udid> screenshot` synchronously
    on callback (auto-selecting the inner display on multi-display simulators
    such as iPhone Duo, rejecting all-black folded frames).
  * Physical iPhone: host runs `xcrun devicectl device capture` (with PNG byte
    upload fallback).
- Generates 1440px JPEGs alongside original PNGs via macOS `sips`.
- Uploads updated PNG + JPG assets to a user-provided `--remote host:/path`.
"""

from __future__ import annotations

import argparse
import contextlib
import copy
import datetime as dt
import hashlib
import hmac
import http.server
import json
import os
import re
import secrets
import shlex
import shutil
import signal
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent

DEFAULT_TARGETS = ["mac", "iphone", "iphone-duo"]
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
NAME_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,63}$")
MAX_PNG_BYTES = 50 * 1024 * 1024


def log(msg: str) -> None:
    print(f"[capture-screenshots] {msg}", flush=True)


def run(
    cmd: list[str],
    *,
    env: dict[str, str] | None = None,
    cwd: Path | None = None,
    capture: bool = False,
    check: bool = True,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        cwd=str(cwd or REPO_ROOT),
        env=env,
        text=True,
        capture_output=capture,
        check=check,
    )


def probe_tls_sha256(addr: str, timeout: float = 5.0) -> str | None:
    """Return lowercase hex SHA-256 fingerprint of an HTTPS endpoint's leaf cert."""
    m = re.match(r"^https://([^/:]+)(?::(\d+))?", addr.strip())
    if not m:
        return None
    host = m.group(1)
    port = int(m.group(2) or 443)
    ctx = ssl.create_default_context()
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    try:
        with socket.create_connection((host, port), timeout=timeout) as sock:
            with ctx.wrap_socket(sock, server_hostname=host) as tls:
                der = tls.getpeercert(binary_form=True)
                if not der:
                    return None
                return hashlib.sha256(der).hexdigest().lower()
    except OSError as exc:
        log(f"Warning: TLS fingerprint probe failed for {host}:{port}: {exc}")
        return None


def load_local_config(path_arg: str) -> dict[str, Any]:
    """Load optional local JSON config (monitors, pveToken, remote)."""
    raw_path = path_arg.strip() or os.environ.get("SB_SHOT_CONFIG", "").strip()
    if not raw_path:
        return {}
    cfg_path = Path(raw_path).expanduser().resolve()
    if not cfg_path.is_file():
        raise FileNotFoundError(f"Config file not found: {cfg_path}")
    data = json.loads(cfg_path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"Config root must be a JSON object: {cfg_path}")
    log(f"Loaded local config from {cfg_path.name}")
    return data


def fetch_monitor_seeds(monitor_specs: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Read all Monitor & optional sudo passwords from 1Password in one invocation."""
    if not monitor_specs:
        return []
    refs: list[str] = []
    for spec in monitor_specs:
        if spec.get("opRef"):
            refs.append(str(spec["opRef"]))
        if spec.get("sudoOpRef"):
            refs.append(str(spec["sudoOpRef"]))

    values: dict[str, str] = {}
    if refs:
        # Single shell call so 1Password CLI prompts at most once per process tree.
        py_one_liner = (
            "import json, subprocess, sys; "
            "refs = sys.argv[1:]; "
            "out = [subprocess.check_output(['op', 'read', r], text=True).strip() for r in refs]; "
            "print(json.dumps(out))"
        )
        proc = run([sys.executable, "-c", py_one_liner, *refs], capture=True, check=False)
        if proc.returncode != 0:
            log(f"Warning: 1Password read failed: {proc.stderr.strip()}")
            return []
        values = dict(zip(refs, json.loads(proc.stdout)))

    seeds: list[dict[str, Any]] = []
    for spec in monitor_specs:
        addr = str(spec.get("addr") or "")
        probe_tls = bool(spec.get("probeTls", addr.startswith("https://")))
        cert_sha = probe_tls_sha256(addr) if probe_tls else None
        op_ref = spec.get("opRef")
        sudo_ref = spec.get("sudoOpRef")
        seeds.append(
            {
                "key": str(spec.get("key") or ""),
                "name": str(spec.get("name") or ""),
                "addr": addr,
                "fallbackAddr": spec.get("fallbackAddr"),
                "pwd": values.get(str(op_ref), "") if op_ref else "",
                "sudoPwd": values.get(str(sudo_ref), "") if sudo_ref else "",
                "certSha256": cert_sha,
                "allowInsecure": bool(spec.get("allowInsecure", False)),
            }
        )
    return seeds


@contextlib.contextmanager
def ephemeral_pve_token(
    *,
    ssh_host: str,
    pve_https_addr: str,
) -> Any:
    """Create a temporary read-only PVEAuditor API token for simulator Virt shots.

    Removed (ACL first, then token) unconditionally on exit.
    """
    token_name = f"sbshot{secrets.token_hex(4)}"
    token_id = f"root@pam!{token_name}"
    attempted_create = False
    try:
        # Mark before invoking SSH so a SIGINT/SIGTERM mid-command still runs
        # the idempotent cleanup in `finally`.
        attempted_create = True
        proc = run(
            [
                "ssh",
                "--",
                ssh_host,
                f"pveum user token add root@pam {shlex.quote(token_name)} --privsep 1 --output-format json",
            ],
            capture=True,
            check=False,
        )
        if proc.returncode != 0:
            log(f"Warning: could not create temporary PVE token on {ssh_host}: {proc.stderr.strip()}")
            yield None
            return
        payload = json.loads(proc.stdout)
        secret = (payload.get("value") or "").strip()
        if not secret:
            log("Warning: PVE token response contained no secret value")
            yield None
            return
        acl_proc = run(
            [
                "ssh",
                "--",
                ssh_host,
                f"pveum acl modify / --tokens {shlex.quote(token_id)} --roles PVEAuditor",
            ],
            capture=True,
            check=False,
        )
        if acl_proc.returncode != 0:
            log(f"Warning: failed to grant PVEAuditor ACL to {token_id}: {acl_proc.stderr.strip()}")
            yield None
            return
        cert_sha = probe_tls_sha256(pve_https_addr)
        log(f"Created temporary read-only PVE token {token_id} (will revoke on exit)")
        yield {
            "addr": "https://127.0.0.1:8006",
            "tokenId": token_id,
            "tokenSecret": secret,
            "certSha256": cert_sha,
        }
    finally:
        if attempted_create:
            log(f"Revoking temporary PVE token {token_id}...")
            revoke = run(
                [
                    "ssh",
                    "--",
                    ssh_host,
                    (
                        f"pveum acl delete / --tokens {shlex.quote(token_id)} --roles PVEAuditor 2>/dev/null || true; "
                        f"pveum user token remove root@pam {shlex.quote(token_name)} 2>/dev/null || true"
                    ),
                ],
                capture=True,
                check=False,
            )
            if revoke.returncode != 0:
                log(
                    f"WARNING: failed to revoke temporary PVE token {token_id} on {ssh_host} "
                    f"(exit={revoke.returncode}): {revoke.stderr.strip()}"
                )


def list_simulators() -> list[dict[str, Any]]:
    proc = run(["xcrun", "simctl", "list", "devices", "-j"], capture=True)
    data = json.loads(proc.stdout)
    devices: list[dict[str, Any]] = []
    for runtime_id, entries in data.get("devices", {}).items():
        for entry in entries:
            item = dict(entry)
            item["runtimeIdentifier"] = runtime_id
            devices.append(item)
    return devices


def find_simulator(
    devices: list[dict[str, Any]],
    *,
    preferred_names: list[str],
    explicit_udid: str | None = None,
) -> tuple[dict[str, Any] | None, str | None]:
    """Find an existing simulator without creating new ones.

    Returns `(device, unavailable_reason)`.
    """
    if explicit_udid:
        for d in devices:
            if d.get("udid") == explicit_udid:
                if d.get("isAvailable"):
                    return d, None
                return None, d.get("availabilityError") or "runtime unavailable"
        return None, f"UDID {explicit_udid} not found"

    matched_unavailable: list[dict[str, Any]] = []
    for pattern in preferred_names:
        rx = re.compile(pattern, re.IGNORECASE)
        for d in devices:
            if rx.search(d.get("name", "")):
                if d.get("isAvailable"):
                    return d, None
                matched_unavailable.append(d)

    if matched_unavailable:
        first = matched_unavailable[0]
        err = first.get("availabilityError") or "runtime unavailable"
        rt = first.get("runtimeIdentifier", "unknown runtime")
        return (
            None,
            f"{first.get('name')} ({first.get('udid')}) exists but is unavailable "
            f"[{rt}]: {err}",
        )
    return None, f"no existing simulator matched {preferred_names}"


def detect_simulator_display(udid: str) -> str | None:
    """Return `--display=<id>` for multi-display simulators (e.g. iPhone Duo).

    Returns None for single-display simulators so simctl uses the default screen.
    When multiple Integrated displays exist, chooses the largest by pixel area
    (the unfolded inner display on foldable devices).
    """
    proc = run(["xcrun", "simctl", "io", udid, "enumerate"], capture=True, check=False)
    if proc.returncode != 0:
        return None

    integrated: list[tuple[int, str]] = []
    cur_id: str | None = None
    cur_type: str | None = None
    cur_area: int = 0

    def flush() -> None:
        if cur_id and cur_type == "Integrated" and cur_area > 0:
            integrated.append((cur_area, cur_id))

    for line in proc.stdout.splitlines():
        s = line.strip()
        if s.startswith("Screen ID:"):
            flush()
            cur_id = s.split(":", 1)[1].strip()
            cur_type = None
            cur_area = 0
        elif s.startswith("Screen Type:"):
            cur_type = s.split(":", 1)[1].strip()
        elif s.startswith("Pixel Size:"):
            m = re.search(r"\{(\d+)\s*,\s*(\d+)\}", s)
            if m:
                cur_area = int(m.group(1)) * int(m.group(2))
    flush()

    if len(integrated) <= 1:
        return None
    integrated.sort(key=lambda pair: pair[0], reverse=True)
    return integrated[0][1]


def is_png_all_black(png_path: Path) -> bool:
    """Return True if a PNG image has all-zero RGB pixels (e.g. an off/folded display)."""
    tmp_bmp = png_path.with_suffix(".chk.bmp")
    try:
        proc = run(
            ["sips", "-Z", "16", "-s", "format", "bmp", str(png_path), "--out", str(tmp_bmp)],
            capture=True,
            check=False,
        )
        if proc.returncode != 0 or not tmp_bmp.exists():
            return False
        raw = tmp_bmp.read_bytes()
        if len(raw) < 54 or raw[:2] != b"BM":
            return False
        offset = int.from_bytes(raw[10:14], "little")
        bpp = int.from_bytes(raw[28:30], "little")
        pixels = raw[offset:]
        if not pixels:
            return False
        if bpp == 32:
            # BGRA: ignore alpha channel (every 4th byte).
            return all(
                pixels[i] == 0 and pixels[i + 1] == 0 and pixels[i + 2] == 0
                for i in range(0, len(pixels) - 3, 4)
            )
        return not any(pixels)
    finally:
        tmp_bmp.unlink(missing_ok=True)


def ensure_duo_inner_display_active(
    udid: str,
    display_id: str,
    *,
    tmp_dir: Path,
    timeout_s: int = 120,
) -> bool:
    """Ensure iPhone Duo's unfolded inner display is lit before capturing.

    Never calls `simctl io screenConfig power off` (which crashes SpringBoard on
    iPhone Duo). If `devicehubctl` is on PATH, unfolds automatically; otherwise
    opens DeviceHub.app and waits for the user to click Open/Unfold.
    """
    probe_png = tmp_dir / "duo-probe.png"

    def springboard_running() -> bool:
        proc = run(
            ["xcrun", "simctl", "spawn", udid, "launchctl", "list"],
            capture=True,
            check=False,
        )
        if proc.returncode != 0:
            return False
        for line in proc.stdout.splitlines():
            parts = line.split()
            if len(parts) >= 3 and parts[2] == "com.apple.SpringBoard" and parts[0].isdigit():
                return True
        return False

    def inner_is_lit() -> bool:
        probe_png.unlink(missing_ok=True)
        proc = run(
            [
                "xcrun",
                "simctl",
                "io",
                udid,
                "screenshot",
                "--type=png",
                "--display",
                display_id,
                str(probe_png),
            ],
            capture=True,
            check=False,
        )
        if proc.returncode != 0 or not probe_png.exists() or probe_png.stat().st_size == 0:
            return False
        return not is_png_all_black(probe_png)

    sb_deadline = time.monotonic() + 30
    while time.monotonic() < sb_deadline and not springboard_running():
        time.sleep(1)
    time.sleep(3)

    def inner_is_stably_lit() -> bool:
        if not inner_is_lit():
            return False
        time.sleep(1.5)
        return inner_is_lit()

    if inner_is_stably_lit():
        return True

    dhctl = shutil.which("devicehubctl")
    if dhctl:
        log("Unfolding iPhone Duo inner screen via devicehubctl...")
        run([dhctl, udid, "pose", "open"], check=False)
        for _ in range(5):
            if inner_is_stably_lit():
                return True
            time.sleep(1)

    device_hub = Path("/Applications/Xcode.app/Contents/Applications/DeviceHub.app")
    if device_hub.exists():
        run(["open", "-a", str(device_hub)], check=False)

    log(
        f"iPhone Duo inner screen (display={display_id}) is currently folded/off. "
        f"Please click Open/Unfold in DeviceHub (waiting up to {timeout_s}s)..."
    )
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        time.sleep(2)
        if inner_is_stably_lit():
            log("iPhone Duo inner screen is now active!")
            return True
    log("Timed out waiting for iPhone Duo inner screen to unfold.")
    return False


def boot_simulator(udid: str) -> bool:
    """Boot simulator if shutdown; return True if we booted it."""
    devices = list_simulators()
    state = next((d.get("state") for d in devices if d.get("udid") == udid), "")
    booted_by_us = False
    if state != "Booted":
        log(f"Booting simulator {udid}...")
        run(["xcrun", "simctl", "boot", udid])
        booted_by_us = True
    # Beta runtimes (e.g. iPhone Duo) may return non-zero from bootstatus due to
    # background data migration warnings even when already Booted and usable.
    status_proc = run(["xcrun", "simctl", "bootstatus", udid, "-b"], capture=True, check=False)
    if status_proc.returncode != 0:
        cur_state = next((d.get("state") for d in list_simulators() if d.get("udid") == udid), "")
        if cur_state != "Booted":
            raise RuntimeError(
                f"Simulator {udid} failed to boot (status={status_proc.returncode}): "
                f"{status_proc.stderr.strip()}"
            )
        log(f"Note: bootstatus exited {status_proc.returncode} for {udid}, but state is Booted; continuing.")
    # Clean Apple marketing status bar: 9:41, 100% charged, full signal.
    run(
        [
            "xcrun",
            "simctl",
            "status_bar",
            udid,
            "override",
            "--time",
            "9:41",
            "--batteryState",
            "charged",
            "--batteryLevel",
            "100",
            "--wifiBars",
            "3",
            "--cellularBars",
            "4",
            "--dataNetwork",
            "wifi",
        ],
        check=False,
    )
    return booted_by_us


def quit_debug_macos_app(timeout_s: float = 5.0) -> None:
    """Quit any running Debug Server Box.app and wait for exit so SQLite handles close."""

    def find_pids() -> list[str]:
        proc = run(
            ["pgrep", "-f", "Debug/Server Box.app/Contents/MacOS"],
            capture=True,
            check=False,
        )
        return [p.strip() for p in proc.stdout.splitlines() if p.strip().isdigit()]

    pids = find_pids()
    if not pids:
        return
    log(f"Stopping running Debug Server Box.app (PIDs: {', '.join(pids)})...")
    run(["kill", *pids], check=False)
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        if not find_pids():
            return
        time.sleep(0.2)
    remaining = find_pids()
    if remaining:
        log(f"Force-stopping lingering Debug Server Box.app (PIDs: {', '.join(remaining)})...")
        run(["kill", "-9", *remaining], check=False)
        time.sleep(0.3)


def clear_simulator_status_bar(udid: str) -> None:
    run(["xcrun", "simctl", "status_bar", udid, "clear"], check=False)


def shutdown_simulator(udid: str) -> None:
    clear_simulator_status_bar(udid)
    run(["xcrun", "simctl", "shutdown", udid], check=False)


def get_lan_ip() -> str:
    """Return this Mac's primary LAN IPv4 address for physical-device callbacks."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            # UDP connect to RFC 5737 test-net selects the default route without
            # sending packets or assuming any private subnet.
            s.connect(("192.0.2.1", 80))
            return s.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def write_bytes_atomic(path: Path, data: bytes) -> None:
    tmp = path.with_suffix(".png.tmp")
    try:
        tmp.write_bytes(data)
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def is_valid_png_file(path: Path) -> bool:
    if not path.exists():
        return False
    if path.stat().st_size < len(PNG_MAGIC):
        return False
    with path.open("rb") as fh:
        return fh.read(len(PNG_MAGIC)) == PNG_MAGIC


class ShotBridgeServer:
    """Authenticated local HTTP server that supplies in-memory seed data and saves screenshots."""

    def __init__(
        self,
        *,
        out_dir: Path,
        seed_payload: dict[str, Any],
        bind_host: str = "127.0.0.1",
        sim_udid: str = "",
        sim_display: str | None = None,
        physical_device_id: str = "",
    ) -> None:
        self.out_dir = out_dir
        self._seed_payload = seed_payload
        self._seed_consumed = False
        self.bind_host = bind_host
        self.sim_udid = sim_udid
        self.sim_display = sim_display
        self.physical_device_id = physical_device_id
        self.token = secrets.token_urlsafe(24)
        self.captured: list[str] = []
        self._lock = threading.Lock()
        self._httpd: http.server.ThreadingHTTPServer | None = None
        self._thread: threading.Thread | None = None

    @property
    def url(self) -> str:
        assert self._httpd is not None
        host, port = self._httpd.server_address[:2]
        return f"http://{host}:{port}"

    def _capture_to_file(self, out_file: Path, body: bytes) -> tuple[bool, str]:
        if self.sim_udid:
            tmp_file = out_file.with_suffix(".png.tmp")
            tmp_file.unlink(missing_ok=True)
            try:
                cmd = ["xcrun", "simctl", "io", self.sim_udid, "screenshot", "--type=png"]
                if self.sim_display:
                    cmd.extend(["--display", self.sim_display])
                cmd.append(str(tmp_file))
                proc = run(cmd, capture=True, check=False)
                if proc.returncode == 0 and is_valid_png_file(tmp_file):
                    if self.sim_display and is_png_all_black(tmp_file):
                        return (
                            False,
                            f"simctl display={self.sim_display} captured all-black frame (folded/off)",
                        )
                    size = tmp_file.stat().st_size
                    os.replace(tmp_file, out_file)
                    return True, f"simctl ({size} bytes)"
                if body.startswith(PNG_MAGIC):
                    write_bytes_atomic(out_file, body)
                    return True, f"fallback-png ({len(body)} bytes)"
                return False, f"simctl failed ({proc.returncode}): {proc.stderr.strip()}"
            finally:
                tmp_file.unlink(missing_ok=True)

        if self.physical_device_id:
            tmp_file = out_file.with_suffix(".png.tmp")
            tmp_file.unlink(missing_ok=True)
            try:
                proc = run(
                    [
                        "xcrun",
                        "devicectl",
                        "device",
                        "capture",
                        "--device",
                        self.physical_device_id,
                        "--output",
                        str(tmp_file),
                    ],
                    capture=True,
                    check=False,
                )
                if proc.returncode == 0 and is_valid_png_file(tmp_file):
                    size = tmp_file.stat().st_size
                    os.replace(tmp_file, out_file)
                    return True, f"devicectl ({size} bytes)"
                if body.startswith(PNG_MAGIC):
                    write_bytes_atomic(out_file, body)
                    return True, f"fallback-png ({len(body)} bytes)"
                return False, f"devicectl failed ({proc.returncode}): {proc.stderr.strip()}"
            finally:
                tmp_file.unlink(missing_ok=True)

        if not body.startswith(PNG_MAGIC):
            return False, f"invalid PNG payload ({len(body)} bytes)"
        write_bytes_atomic(out_file, body)
        return True, f"repaint-png ({len(body)} bytes)"

    def __enter__(self) -> ShotBridgeServer:
        bridge = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, format: str, *args: Any) -> None:
                return

            def _send_json(self, code: int, payload: dict[str, Any]) -> None:
                raw = json.dumps(payload).encode("utf-8")
                self.send_response(code)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(raw)))
                self.end_headers()
                self.wfile.write(raw)

            def _is_authorized(self) -> bool:
                supplied = self.headers.get("X-Shot-Token", "")
                return hmac.compare_digest(supplied, bridge.token)

            def do_GET(self) -> None:  # noqa: N802
                if not self._is_authorized():
                    self._send_json(403, {"ok": False, "error": "forbidden"})
                    return
                parsed = urllib.parse.urlsplit(self.path)
                if parsed.path != "/seed":
                    self._send_json(404, {"ok": False, "error": "not found"})
                    return
                with bridge._lock:
                    if bridge._seed_consumed:
                        self._send_json(410, {"ok": False, "error": "seed already consumed"})
                        return
                    bridge._seed_consumed = True
                    payload = bridge._seed_payload
                self._send_json(200, payload)

            def do_POST(self) -> None:  # noqa: N802
                if not self._is_authorized():
                    self._send_json(403, {"ok": False, "error": "forbidden"})
                    return

                parsed = urllib.parse.urlsplit(self.path)
                if parsed.path != "/snap":
                    self._send_json(404, {"ok": False, "error": "not found"})
                    return

                qs = urllib.parse.parse_qs(parsed.query)
                name = (qs.get("name") or [""])[0].strip()
                if not NAME_RE.match(name):
                    self._send_json(400, {"ok": False, "error": f"invalid name: {name!r}"})
                    return

                try:
                    length = int(self.headers.get("Content-Length") or "0")
                except ValueError:
                    self._send_json(400, {"ok": False, "error": "bad Content-Length"})
                    return
                if length < 0 or length > MAX_PNG_BYTES:
                    self._send_json(413, {"ok": False, "error": "payload too large"})
                    return

                body = self.rfile.read(length) if length > 0 else b""
                out_file = bridge.out_dir / f"{name}.png"
                with bridge._lock:
                    ok, detail = bridge._capture_to_file(out_file, body)
                    if ok:
                        bridge.captured.append(name)

                if ok:
                    log(f"  saved {out_file.name} [{detail}]")
                    self._send_json(200, {"ok": True, "name": name, "detail": detail})
                else:
                    log(f"  FAILED {name}: {detail}")
                    self._send_json(500, {"ok": False, "error": detail})

        self._httpd = http.server.ThreadingHTTPServer((self.bind_host, 0), Handler)
        self._thread = threading.Thread(target=self._httpd.serve_forever, daemon=True)
        self._thread.start()
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        if self._httpd is not None:
            self._httpd.shutdown()
            self._httpd.server_close()
            self._httpd = None
        if self._thread is not None:
            self._thread.join(timeout=2)
            self._thread = None


def convert_pngs_to_jpg(target_dir: Path, max_edge: int, quality: int) -> int:
    pngs = sorted(target_dir.glob("*.png"))
    for png in pngs:
        jpg = png.with_suffix(".jpg")
        run(
            [
                "sips",
                "-Z",
                str(max_edge),
                "-s",
                "format",
                "jpeg",
                "-s",
                "formatOptions",
                str(quality),
                str(png),
                "--out",
                str(jpg),
            ],
            capture=True,
        )
    return len(pngs)


def upload_target(
    target: str,
    target_dir: Path,
    *,
    remote: str,
    backup: bool,
) -> None:
    if ":" not in remote:
        raise ValueError(f"Invalid --remote format (expected host:/path): {remote}")
    host, base_path = remote.split(":", 1)
    base_path = base_path.rstrip("/")
    remote_dir = f"{base_path}/{target}"
    today = dt.date.today().strftime("%Y%m%d")
    backup_dir = f"{remote_dir}.bak-{today}"

    if backup:
        prep = (
            f"mkdir -p {shlex.quote(remote_dir)} && "
            f"if [ -n \"$(ls -A {shlex.quote(remote_dir)} 2>/dev/null)\" ] && "
            f"[ ! -e {shlex.quote(backup_dir)} ]; then "
            f"cp -a {shlex.quote(remote_dir)} {shlex.quote(backup_dir)}; fi"
        )
    else:
        prep = f"mkdir -p {shlex.quote(remote_dir)}"
    run(["ssh", "--", host, prep])

    log(f"Uploading {target} PNG + JPG screenshots to {host}:{remote_dir}/...")
    run(
        [
            "rsync",
            "-avz",
            "-s",
            "--include=*.png",
            "--include=*.jpg",
            "--exclude=*",
            f"{target_dir}/",
            f"{host}:{remote_dir}/",
        ]
    )


def clear_stale_images(target_dir: Path) -> None:
    if not target_dir.exists():
        return
    for ext in ("*.png", "*.jpg"):
        for f in target_dir.glob(ext):
            f.unlink(missing_ok=True)


def run_capture(
    *,
    target: str,
    device_id: str,
    out_dir: Path,
    tmp_dir: Path,
    features: str,
    seeds: list[dict[str, Any]],
    seed_data: dict[str, Any] | None = None,
    mac_size: str = "",
    sim_udid: str = "",
    sim_display: str | None = None,
    physical_device_id: str = "",
    use_drive_publish_port: bool = False,
) -> bool:
    out_dir.mkdir(parents=True, exist_ok=True)
    if not features.strip():
        clear_stale_images(out_dir)

    bind_host = get_lan_ip() if physical_device_id else "127.0.0.1"
    send_bytes = not sim_udid
    seed_payload: dict[str, Any] = {
        "monitors": seeds,
        "seed": seed_data or {},
    }

    with ShotBridgeServer(
        out_dir=out_dir,
        seed_payload=seed_payload,
        bind_host=bind_host,
        sim_udid=sim_udid,
        sim_display=sim_display,
        physical_device_id=physical_device_id,
    ) as bridge:
        # Only non-secret run options are written to the dart-define file; all
        # Monitor/PVE/sudo credentials stay in RAM and are fetched once via
        # authenticated `GET /seed`.
        defines = {
            "SB_SHOT_TARGET": target,
            "SB_SHOT_FEATURES": features,
            "SB_SHOT_MAC_SIZE": mac_size,
            "SB_SHOT_CALLBACK_URL": bridge.url,
            "SB_SHOT_CALLBACK_TOKEN": bridge.token,
            "SB_SHOT_SEND_BYTES": "1" if send_bytes else "0",
        }
        defines_path = tmp_dir / f"defines-{target}.json"
        fd = os.open(defines_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(defines, fh)

        if use_drive_publish_port:
            cmd = [
                "flutter",
                "drive",
                "--no-pub",
                "-d",
                device_id,
                "--driver=integration_test/driver.dart",
                "--target=integration_test/screenshot_test.dart",
                "--publish-port",
                f"--dart-define-from-file={defines_path}",
            ]
        else:
            cmd = [
                "flutter",
                "test",
                "--no-pub",
                "-d",
                device_id,
                "integration_test/screenshot_test.dart",
                f"--dart-define-from-file={defines_path}",
            ]

        disp_info = f" display={sim_display}" if sim_display else ""
        log(f"Running capture for target={target} device={device_id}{disp_info}...")
        proc = run(cmd, check=False)
        if proc.returncode != 0:
            log(
                f"Error: capture command exited with code {proc.returncode} for {target} "
                f"(captured {len(bridge.captured)} shots)"
            )
            return False
        if not bridge.captured:
            log(f"Error: 0 screenshots received by bridge for {target}")
            return False
        return True


def _install_termination_handlers() -> None:
    """Convert SIGTERM/SIGHUP into SystemExit so `finally` blocks run cleanly."""

    def _handle(signum: int, _frame: Any) -> None:
        raise SystemExit(128 + signum)

    for sig in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, _handle)


def main() -> int:
    _install_termination_handlers()

    parser = argparse.ArgumentParser(
        description="Capture ServerBox screenshots across macOS, iPhone, and iPhone Duo."
    )
    parser.add_argument(
        "--targets",
        default=",".join(DEFAULT_TARGETS),
        help="Comma-separated targets from: mac,iphone,iphone-duo (default: all 3)",
    )
    parser.add_argument(
        "--features",
        default="",
        help="Optional comma-separated feature names to capture (default: all 24)",
    )
    parser.add_argument(
        "--config",
        default="",
        help="Optional local JSON config with monitors, pveToken, and remote (or SB_SHOT_CONFIG env)",
    )
    parser.add_argument("--iphone-udid", default="", help="Override iPhone simulator UDID")
    parser.add_argument("--duo-udid", default="", help="Override iPhone Duo simulator UDID")
    parser.add_argument(
        "--duo-display",
        default="",
        help="Override simctl --display ID for iPhone Duo inner screen (auto-detected by default)",
    )
    parser.add_argument(
        "--unfold-timeout",
        type=int,
        default=120,
        help="Seconds to wait for iPhone Duo inner screen to be unfolded (default: 120)",
    )
    parser.add_argument(
        "--iphone-device",
        default="",
        help="Use a physical iPhone device ID instead of simulator",
    )
    parser.add_argument(
        "--out-dir",
        default=str(REPO_ROOT / "build" / "screenshots"),
        help="Local output directory (default: build/screenshots)",
    )
    parser.add_argument(
        "--remote",
        default="",
        help="Remote rsync destination host:/path (or SB_SHOT_REMOTE / config.remote)",
    )
    parser.add_argument("--no-upload", action="store_true", help="Skip uploading to server")
    parser.add_argument(
        "--upload-only",
        action="store_true",
        help="Skip capture; convert and upload existing PNGs in --out-dir",
    )
    parser.add_argument("--no-backup", action="store_true", help="Skip remote dated backup")
    parser.add_argument(
        "--skip-1password",
        action="store_true",
        help="Do not query 1Password; reuse existing servers in app storage",
    )
    parser.add_argument(
        "--keep-simulators",
        action="store_true",
        help="Leave booted simulators running after capture",
    )
    parser.add_argument(
        "--mac-size",
        default="",
        help="Optional logical WxH window size override for macOS (default: keep saved window size)",
    )
    parser.add_argument(
        "--seed-file",
        default="",
        help="Optional local JSON file with snippets/workspace/portForwards/remoteDesktops for fresh simulator sandboxes",
    )
    parser.add_argument("--jpg-max-edge", type=int, default=1440)
    parser.add_argument("--jpg-quality", type=int, default=85)
    args = parser.parse_args()

    targets = [t.strip() for t in args.targets.split(",") if t.strip()]
    valid_targets = {"mac", "iphone", "iphone-duo"}
    unknown = [t for t in targets if t not in valid_targets]
    if unknown:
        log(f"Unknown targets: {unknown}. Valid: {sorted(valid_targets)}")
        return 2

    try:
        local_cfg = load_local_config(args.config)
    except (OSError, ValueError) as exc:
        log(f"Error: {exc}")
        return 2

    remote = (
        args.remote.strip()
        or os.environ.get("SB_SHOT_REMOTE", "").strip()
        or str(local_cfg.get("remote") or "").strip()
    )
    if (args.upload_only or not args.no_upload) and not remote:
        log("Error: --remote (or SB_SHOT_REMOTE / config.remote) is required unless --no-upload is set.")
        return 2

    out_root = Path(args.out_dir).resolve()

    if args.upload_only:
        succeeded: list[str] = []
        failed: list[str] = []
        for target in targets:
            target_out = out_root / target
            if not target_out.exists():
                log(f"Error: {target_out} does not exist")
                failed.append(f"{target} (missing dir)")
                continue
            count = convert_pngs_to_jpg(
                target_out,
                max_edge=args.jpg_max_edge,
                quality=args.jpg_quality,
            )
            if count == 0:
                failed.append(f"{target} (0 images)")
                continue
            upload_target(
                target,
                target_out,
                remote=remote,
                backup=not args.no_backup,
            )
            succeeded.append(f"{target} ({count} shots)")
        log(f"Upload summary: succeeded={succeeded}, failed={failed}")
        return 1 if failed or not succeeded else 0

    seed_data: dict[str, Any] = {}
    if args.seed_file:
        seed_path = Path(args.seed_file).expanduser().resolve()
        if not seed_path.is_file():
            log(f"Error: --seed-file not found: {seed_path}")
            return 2
        loaded = json.loads(seed_path.read_text(encoding="utf-8"))
        if not isinstance(loaded, dict):
            log(f"Error: --seed-file root must be a JSON object: {seed_path}")
            return 2
        seed_data = loaded
        log(f"Loaded optional seed data from {seed_path.name}")

    monitor_specs = local_cfg.get("monitors") or []
    seeds = [] if args.skip_1password else fetch_monitor_seeds(monitor_specs)
    if not args.skip_1password and monitor_specs and not seeds:
        log("Error: failed to read Monitor credentials from 1Password (pass --skip-1password to reuse existing app servers).")
        return 1
    if seeds:
        log(f"Loaded {len(seeds)} Monitor seed(s): {[s['key'] for s in seeds]}")

    sim_devices = list_simulators()
    booted_sims: list[str] = []
    status_bar_sims: list[str] = []
    succeeded = []
    skipped: list[str] = []
    failed = []

    pve_token_cfg = local_cfg.get("pveToken")
    has_pve_seed = any(s.get("key") == "pve" for s in seeds)
    need_pve_token = (
        isinstance(pve_token_cfg, dict)
        and bool(pve_token_cfg.get("sshHost"))
        and bool(pve_token_cfg.get("httpsAddr"))
        and has_pve_seed
        and any(
            (t == "iphone" and not args.iphone_device) or t == "iphone-duo"
            for t in targets
        )
    )
    pve_ctx = (
        ephemeral_pve_token(
            ssh_host=str(pve_token_cfg["sshHost"]),
            pve_https_addr=str(pve_token_cfg["httpsAddr"]),
        )
        if need_pve_token
        else contextlib.nullcontext(None)
    )

    with pve_ctx as pve_cfg, tempfile.TemporaryDirectory(prefix="sb-shots-") as tmp:
        os.chmod(tmp, 0o700)
        tmp_path = Path(tmp)
        sim_seeds = copy.deepcopy(seeds)
        if pve_cfg:
            for s in sim_seeds:
                if s.get("key") == "pve":
                    s["pveConfig"] = pve_cfg

        try:
            for target in targets:
                target_out = out_root / target
                if target == "mac":
                    quit_debug_macos_app()
                    try:
                        ok = run_capture(
                            target=target,
                            device_id="macos",
                            out_dir=target_out,
                            tmp_dir=tmp_path,
                            features=args.features,
                            seeds=seeds,
                            seed_data=seed_data,
                            mac_size=args.mac_size,
                        )
                    finally:
                        quit_debug_macos_app()
                elif target == "iphone" and args.iphone_device:
                    ok = run_capture(
                        target=target,
                        device_id=args.iphone_device,
                        out_dir=target_out,
                        tmp_dir=tmp_path,
                        features=args.features,
                        seeds=seeds,
                        seed_data=seed_data,
                        physical_device_id=args.iphone_device,
                        use_drive_publish_port=True,
                    )
                elif target == "iphone":
                    dev, reason = find_simulator(
                        sim_devices,
                        preferred_names=[r"^iPhone 18 Pro$", r"^iPhone 18", r"^iPhone "],
                        explicit_udid=args.iphone_udid or None,
                    )
                    if dev is None:
                        log(f"Skipping {target}: {reason}")
                        skipped.append(f"{target} ({reason})")
                        continue
                    udid = dev["udid"]
                    log(f"Selected simulator for {target}: {dev['name']} ({udid})")
                    if boot_simulator(udid):
                        booted_sims.append(udid)
                    status_bar_sims.append(udid)
                    ok = run_capture(
                        target=target,
                        device_id=udid,
                        out_dir=target_out,
                        tmp_dir=tmp_path,
                        features=args.features,
                        seeds=sim_seeds,
                        seed_data=seed_data,
                        sim_udid=udid,
                        sim_display=detect_simulator_display(udid),
                    )
                elif target == "iphone-duo":
                    dev, reason = find_simulator(
                        sim_devices,
                        preferred_names=[r"^iPhone Duo$", r"Duo"],
                        explicit_udid=args.duo_udid or None,
                    )
                    if dev is None:
                        log(f"Skipping {target}: {reason}")
                        skipped.append(f"{target} ({reason})")
                        continue
                    udid = dev["udid"]
                    log(f"Selected simulator for {target}: {dev['name']} ({udid})")
                    if boot_simulator(udid):
                        booted_sims.append(udid)
                    status_bar_sims.append(udid)
                    duo_display = args.duo_display.strip() or detect_simulator_display(udid)
                    if duo_display and not ensure_duo_inner_display_active(
                        udid,
                        duo_display,
                        tmp_dir=tmp_path,
                        timeout_s=args.unfold_timeout,
                    ):
                        log(f"Skipping {target}: inner screen (display={duo_display}) remained folded/off")
                        skipped.append(f"{target} (inner screen folded)")
                        continue
                    ok = run_capture(
                        target=target,
                        device_id=udid,
                        out_dir=target_out,
                        tmp_dir=tmp_path,
                        features=args.features,
                        seeds=sim_seeds,
                        seed_data=seed_data,
                        sim_udid=udid,
                        sim_display=duo_display,
                    )
                else:
                    continue

                if not ok:
                    failed.append(target)
                    continue

                count = convert_pngs_to_jpg(
                    target_out,
                    max_edge=args.jpg_max_edge,
                    quality=args.jpg_quality,
                )
                log(f"Converted {count} PNG(s) to {args.jpg_max_edge}px JPG in {target_out}")
                if count == 0:
                    failed.append(f"{target} (0 images)")
                    continue

                if not args.no_upload:
                    upload_target(
                        target,
                        target_out,
                        remote=remote,
                        backup=not args.no_backup,
                    )
                succeeded.append(f"{target} ({count} shots)")
        finally:
            for udid in status_bar_sims:
                clear_simulator_status_bar(udid)
            if not args.keep_simulators:
                for udid in booted_sims:
                    log(f"Shutting down simulator {udid}...")
                    shutdown_simulator(udid)

    log(f"Summary: succeeded={succeeded}, skipped={skipped}, failed={failed}")
    return 1 if failed or not succeeded else 0


if __name__ == "__main__":
    raise SystemExit(main())
