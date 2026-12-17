#!/bin/sh
# A first-party desk app's package (`monitor/apps/<name>`): its backend
# built for wasm32-wasip2, its UI built against the panel's design system,
# both put with its manifest and the licence into a `.fsba`, file order,
# times and owners fixed so the same sources make the same package, and
# signed with the first-party key (`crates/sbm_app_runtime/src/sign.rs`): from
# the 1Password item `sbm-app-signing` (vault $OP_VAULT, default Dev), or
# SBM_APP_SIGNING_KEY (base64 PKCS#8 DER) where there is no 1Password; it
# reaches openssl through a pipe, never a file or an argument.
# SBM_APP_UNSIGNED=1 leaves the package unsigned.
#
#   scripts/build-desk-app.sh <name>          # → monitor/apps/<name>/target/<publisher>.<name>.fsba
#   scripts/build-desk-app.sh <name> --store  # and into store/desk/, which the agent ships and the store offers
set -eu

name=${1:?usage: scripts/build-desk-app.sh <name> [--store]}
root=$(cd "$(dirname "$0")/.." && pwd)
app="$root/monitor/apps/$name"
[ -f "$app/manifest.json" ] || { echo "no app at $app" >&2; exit 1; }

# Build wasm reproducibly with host path remapping and without exposing the
# signing key to build scripts or proc-macros.
python3 -I - "$root" "$app" <<'PY'
import os, subprocess, sys
from pathlib import Path

repo_root = Path(sys.argv[1]).resolve()
app_dir = Path(sys.argv[2]).resolve()
env = os.environ.copy()
env.pop('SBM_APP_SIGNING_KEY', None)
cargo_home = Path(env.get('CARGO_HOME', str(Path.home() / '.cargo'))).resolve()
rustup_home = Path(env.get('RUSTUP_HOME', str(Path.home() / '.rustup'))).resolve()
sysroot_out = subprocess.run(['rustc', '--print', 'sysroot'], capture_output=True, text=True, env=env, check=True).stdout.strip()
sysroot = Path(sysroot_out).resolve() if sysroot_out else None

encoded = env.get('CARGO_ENCODED_RUSTFLAGS')
if encoded:
    flags = [f for f in encoded.split('\x1f') if f]
else:
    flags = env.get('RUSTFLAGS', '').split()
env.pop('RUSTFLAGS', None)

# rustc evaluates --remap-path-prefix last-match-wins: sort prefixes by length
# ascending so containing paths come first and nested paths override them last.
remap = [
    (Path.home().resolve(), '/user'),
    (rustup_home, '/rustup'),
    (cargo_home, '/cargo'),
    (repo_root, '/src'),
]
if sysroot is not None:
    remap.append((sysroot, '/rustc'))
remap.sort(key=lambda pair: len(str(pair[0]).rstrip('/\\')))
seen = set()
for src, dst in remap:
    prefix = str(src).rstrip('/\\')
    if prefix and prefix not in seen:
        seen.add(prefix)
        flags.append(f'--remap-path-prefix={prefix}={dst}')

env['CARGO_ENCODED_RUSTFLAGS'] = '\x1f'.join(flags)
env['CARGO_INCREMENTAL'] = '0'
subprocess.run(
    ['cargo', 'build', '--quiet', '--locked', '--release', '--target', 'wasm32-wasip2', '--manifest-path', str(app_dir / 'Cargo.toml')],
    env=env,
    check=True,
)
PY
(cd "$root/monitor/frontend" && env -u SBM_APP_SIGNING_KEY SBM_APP="$name" npx vite build -c vite.app.config.ts)

wasm=$(ls "$app"/target/wasm32-wasip2/release/*.wasm | head -n 1)
python3 -I - "$root" "$app" "$wasm" "$root/LICENSE" <<'PY'
import base64, gzip, hashlib, io, json, os, re, subprocess, sys, tarfile, tempfile
from pathlib import Path

repo_root, app, wasm, licence = sys.argv[1:5]
wasm_bytes = open(wasm, 'rb').read()
needles = [
    str(Path.home().resolve()).rstrip('/\\') + '/',
    str(Path(repo_root).resolve()),
    str(Path(os.environ.get('CARGO_HOME', str(Path.home() / '.cargo'))).resolve()),
    str(Path(os.environ.get('RUSTUP_HOME', str(Path.home() / '.rustup'))).resolve()),
]
for n in dict.fromkeys(x for x in needles if x and x != '/'):
    if n.encode('utf-8') in wasm_bytes:
        raise SystemExit(f'refusing to pack {wasm}: leaked host path {n!r}')
for pat in (rb'/Users/[^/\x00]+/', rb'/home/[^/\x00]+/', rb'[A-Za-z]:\\Users\\[^\\\x00]+\\'):
    m = re.search(pat, wasm_bytes)
    if m:
        raise SystemExit(f'refusing to pack {wasm}: leaked host path {m.group(0)!r}')
manifest = json.load(open(os.path.join(app, 'manifest.json')))
out = os.path.join(app, 'target', f"{manifest['publisher']}.{manifest['name']}.fsba")
files = {'manifest.json': open(os.path.join(app, 'manifest.json'), 'rb').read(), 'backend.wasm': wasm_bytes, 'LICENSE': open(licence, 'rb').read()}
ui = os.path.join(app, 'target', 'ui')
for base, dirs, names in os.walk(ui):
    dirs[:] = [d for d in dirs if not d.startswith('.')]
    for n in names:
        if n.startswith('.'):
            continue
        path = os.path.join(base, n)
        files['ui/' + os.path.relpath(path, ui).replace(os.sep, '/')] = open(path, 'rb').read()
if os.environ.get('SBM_APP_UNSIGNED') != '1':
    listing = ''.join(f"{hashlib.sha256(files[p]).hexdigest()}  {p}\n" for p in sorted(files))
    digest = hashlib.sha256(listing.encode()).digest()
    vault = os.environ.get('OP_VAULT', 'Dev')
    key = os.environ.get('SBM_APP_SIGNING_KEY') or subprocess.run(
        ['op', 'read', '--no-newline', f'op://{vault}/sbm-app-signing/password'], capture_output=True, check=True, text=True).stdout
    r, w = os.pipe()
    os.write(w, base64.b64decode(key.strip()))
    os.close(w)
    del key
    # ed25519 signs in one shot, from a regular file: the digest (public).
    with tempfile.NamedTemporaryFile() as d:
        d.write(digest)
        d.flush()
        sig = subprocess.run(['openssl', 'pkeyutl', '-sign', '-rawin', '-keyform', 'DER', '-inkey', f'/dev/fd/{r}', '-in', d.name],
                             pass_fds=(r,), capture_output=True, check=True).stdout
    os.close(r)
    files['SIGNATURE'] = json.dumps({'key': 'serverbox-2026', 'signature': base64.b64encode(sig).decode()}).encode() + b'\n'
raw = io.BytesIO()
with tarfile.open(fileobj=raw, mode='w', format=tarfile.PAX_FORMAT) as tar:
    for path in sorted(files):
        info = tarfile.TarInfo(path)
        info.size, info.mode, info.mtime = len(files[path]), 0o644, 0
        tar.addfile(info, io.BytesIO(files[path]))
with open(out, 'wb') as f:
    f.write(gzip.compress(raw.getvalue(), mtime=0))
print(out, os.path.getsize(out) >> 10, 'KiB')
PY
if [ "${2:-}" = --store ]; then
  pkg=$(python3 -I -c 'import json, sys; m = json.load(open(sys.argv[1])); print(m["publisher"] + "." + m["name"] + ".fsba")' "$app/manifest.json")
  # A repository's file is at most 8 MiB (fl_theme's MAX_ENTRY_BYTES): a
  # larger one would leave the whole store unreadable to agents.
  [ "$(wc -c < "$app/target/$pkg")" -le 8388608 ] || { echo "$pkg is over 8 MiB, more than the store takes" >&2; exit 1; }
  cp "$app/target/$pkg" "$root/store/desk/$pkg"
  echo "$root/store/desk/$pkg"
fi
