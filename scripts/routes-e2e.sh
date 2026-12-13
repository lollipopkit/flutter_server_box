#!/bin/sh
# Tier 2 containerized E2E harness for #2107 routes (#2146).
#
# Brings up an Alpine Docker Compose topology with true L3 network isolation:
#   - edge_net (host-accessible ports) + private_net (internal: true, unreachable
#     directly from the host)
#   - bastion sshd, SOCKS5 + HTTP CONNECT proxy, private-target (sshd + monitor)
#   - self-hosted TLS DERP + /derpmap.json
#   - Headscale control server with two independent users/tailnets (acct-a, acct-b)
#   - ts-peer-a (sshd + monitor, able to bastion into private-target) & ts-peer-b
#   - tailcat-peer (sshd with HostCertificate + tailcat server on self-hosted DERP)
#
# Usage:
#   scripts/routes-e2e.sh          # build images if needed, up, run flutter test, down
#   scripts/routes-e2e.sh up       # leave containers running and print env.json path
#   scripts/routes-e2e.sh down     # tear down any running compose stack
#
# Set SBM_E2E_REBUILD=1 to force rebuilding the Docker images.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
COMPOSE_FILE="$ROOT/scripts/routes-e2e/docker-compose.yml"
PROJECT_NAME="sbox-routes-e2e"
HELPER_IMAGE="serverbox-routes-helper:latest"
MONITOR_BUILDER_IMAGE="serverbox-routes-monitor-builder:latest"
MONITOR_IMAGE="serverbox-routes-monitor:latest"

MODE="${1:-all}"
case "$MODE" in
    all|up|down) ;;
    *)
        echo "usage: $0 [all|up|down]" >&2
        exit 2
        ;;
esac

export DERP_TLS_PORT="${DERP_TLS_PORT:-18443}"
export DERP_MAP_PORT="${DERP_MAP_PORT:-18088}"
export HEADSCALE_PORT="${HEADSCALE_PORT:-18080}"
export BASTION_PORT="${BASTION_PORT:-12222}"
export TAILCAT_DIRECT_PORT="${TAILCAT_DIRECT_PORT:-12223}"
export SOCKS5_PORT="${SOCKS5_PORT:-11080}"
export HTTP_PROXY_PORT="${HTTP_PROXY_PORT:-18081}"
export PROXY_USER="${PROXY_USER:-e2eproxy}"
export PROXY_PASS="${PROXY_PASS:-e2eproxypass}"
export MONITOR_PASSWORD="${MONITOR_PASSWORD:-RouteContainerMonPass!2026}"

TMP_ROOT="${TMPDIR:-/tmp}"
TMP_BASE="${TMP_ROOT%/}"
CURRENT_FILE="${TMP_BASE}/sbox-routes-e2e.current"
STATE_BASE=""

compose() {
    docker compose -p "$PROJECT_NAME" -f "$COMPOSE_FILE" "$@"
}

is_safe_state_dir() {
    case "$1" in
        "${TMP_BASE}/sbox-routes-e2e."*)
            [ -d "$1" ] && [ ! -L "$1" ]
            ;;
        *)
            return 1
            ;;
    esac
}

teardown() {
    strict="${1:-0}"
    prev="$STATE_BASE"
    cur=""
    if [ -f "$CURRENT_FILE" ] && [ ! -L "$CURRENT_FILE" ]; then
        cur=$(cat "$CURRENT_FILE" 2>/dev/null || true)
    fi
    if [ -z "$prev" ]; then
        prev="$cur"
    fi
    # Only tear down containers owned by this run (or when MODE=down / current matches).
    if [ -z "$cur" ] || [ -z "$prev" ] || [ "$cur" = "$prev" ]; then
        down_dir="/tmp"
        if [ -n "$prev" ] && is_safe_state_dir "$prev"; then
            down_dir="$prev"
        fi
        if [ "$strict" = "1" ]; then
            if ! WORK_DIR="$down_dir" compose down -v --remove-orphans; then
                echo "error: docker compose down failed; preserving state dir for retry" >&2
                return 1
            fi
        else
            WORK_DIR="$down_dir" compose down -v --remove-orphans >/dev/null 2>&1 || true
        fi
        if [ -f "$CURRENT_FILE" ] && [ ! -L "$CURRENT_FILE" ]; then
            if [ -z "$prev" ] || [ "$cur" = "$prev" ]; then
                rm -f "$CURRENT_FILE" || true
            fi
        fi
    fi
    if [ -n "$prev" ] && is_safe_state_dir "$prev"; then
        rm -rf "$prev" || true
    fi
    STATE_BASE=""
}

if [ "$MODE" = "down" ]; then
    teardown 1
    exit 0
fi

build_images() {
    no_cache=""
    if [ "${SBM_E2E_REBUILD:-0}" = "1" ]; then
        no_cache="--no-cache"
    fi
    echo "== building $HELPER_IMAGE"
    DOCKER_BUILDKIT=1 docker build $no_cache -f "$ROOT/scripts/routes-e2e/Dockerfile.helper" -t "$HELPER_IMAGE" "$ROOT"
    echo "== building $MONITOR_BUILDER_IMAGE (monitor/Dockerfile --target backend-debug)"
    DOCKER_BUILDKIT=1 docker build $no_cache -f "$ROOT/monitor/Dockerfile" --target backend-debug -t "$MONITOR_BUILDER_IMAGE" "$ROOT"
    echo "== building $MONITOR_IMAGE"
    DOCKER_BUILDKIT=1 docker build $no_cache -f "$ROOT/scripts/routes-e2e/Dockerfile.monitor" \
        --build-arg "MONITOR_BUILDER_IMAGE=$MONITOR_BUILDER_IMAGE" \
        -t "$MONITOR_IMAGE" "$ROOT/scripts/routes-e2e"
}

wait_file() { # path [max_tries]
    path="$1"
    max="${2:-150}"
    i=0
    while [ ! -s "$path" ]; do
        i=$((i + 1))
        if [ "$i" -ge "$max" ]; then
            echo "timed out waiting for $path" >&2
            WORK_DIR="$STATE_BASE" compose logs --tail 40 >&2 || true
            exit 1
        fi
        sleep 0.2
    done
}

wait_http() { # url [max_tries]
    url="$1"
    max="${2:-100}"
    i=0
    until curl -fsS --max-time 2 --noproxy '*' "$url" >/dev/null 2>&1; do
        i=$((i + 1))
        if [ "$i" -ge "$max" ]; then
            echo "timed out waiting for $url" >&2
            WORK_DIR="$STATE_BASE" compose logs --tail 40 >&2 || true
            exit 1
        fi
        sleep 0.2
    done
}

bring_up() {
    teardown
    STATE_BASE=$(mktemp -d "${TMP_BASE}/sbox-routes-e2e.XXXXXX")
    tmp_cur=$(mktemp "${TMP_BASE}/sbox-routes-e2e.cur.XXXXXX")
    printf '%s\n' "$STATE_BASE" > "$tmp_cur"
    mv -f "$tmp_cur" "$CURRENT_FILE"
    mkdir -p "$STATE_BASE/keys" "$STATE_BASE/state" "$STATE_BASE/headscale"
    chmod 777 "$STATE_BASE/state"
    export WORK_DIR="$STATE_BASE"

    echo "== generating ephemeral SSH client & Host CA keys"
    ssh-keygen -t ed25519 -N "" -f "$STATE_BASE/keys/client_ed25519" -q
    ssh-keygen -t ed25519 -N "" -f "$STATE_BASE/keys/host_ca_ed25519" -q

    cat > "$STATE_BASE/headscale/derp.yaml" <<EOF
regions:
  900:
    regionid: 900
    regioncode: e2e
    regionname: Routes E2E Local DERP
    nodes:
      - name: e2e-derp-1
        regionid: 900
        hostname: 127.0.0.1
        ipv4: 127.0.0.1
        ipv6: none
        derpport: ${DERP_TLS_PORT}
        stunport: -1
        insecurefortests: true
EOF

    cat > "$STATE_BASE/headscale/policy.hujson" <<'EOF'
{
  "acls": [
    {
      "action": "accept",
      "src": ["autogroup:member"],
      "dst": ["autogroup:self:*"]
    }
  ]
}
EOF

    cat > "$STATE_BASE/headscale/config.yaml" <<EOF
server_url: http://127.0.0.1:${HEADSCALE_PORT}
listen_addr: 0.0.0.0:8080
metrics_listen_addr: 127.0.0.1:9090
grpc_listen_addr: 127.0.0.1:50443
grpc_allow_insecure: true
noise:
  private_key_path: /var/lib/headscale/noise_private.key
prefixes:
  v4: 100.64.0.0/10
  v6: fd7a:115c:a1e0::/48
  allocation: sequential
derp:
  server:
    enabled: false
  urls: []
  paths:
    - /etc/headscale/derp.yaml
  auto_update_enabled: false
policy:
  mode: file
  path: /etc/headscale/policy.hujson
database:
  type: sqlite
  sqlite:
    path: /var/lib/headscale/db.sqlite
dns:
  magic_dns: false
  override_local_dns: false
  base_domain: routes.e2e.local
unix_socket: /var/lib/headscale/headscale.sock
log:
  level: warn
EOF

    echo "== starting derp & headscale"
    compose up -d derp headscale
    wait_http "http://127.0.0.1:${DERP_MAP_PORT}/health"
    wait_http "http://127.0.0.1:${HEADSCALE_PORT}/health"

    echo "== creating Headscale users & preauthkeys"
    USER_A_ID=$(compose exec -T headscale headscale users create net-a -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
    USER_B_ID=$(compose exec -T headscale headscale users create net-b -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
    AUTHKEY_A=$(compose exec -T headscale headscale preauthkeys create -u "$USER_A_ID" --reusable -e 2h -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["key"])')
    AUTHKEY_B=$(compose exec -T headscale headscale preauthkeys create -u "$USER_B_ID" --reusable -e 2h -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["key"])')
    printf '%s\n' "$AUTHKEY_A" > "$STATE_BASE/state/authkey-a.txt"
    printf '%s\n' "$AUTHKEY_B" > "$STATE_BASE/state/authkey-b.txt"

    echo "== starting bastion, proxy, private-target, ts-peer-a, ts-peer-b, tailcat-peer"
    compose up -d bastion proxy private-target ts-peer-a ts-peer-b tailcat-peer

    wait_file "$STATE_BASE/state/bastion.fp"
    wait_file "$STATE_BASE/state/private-target.cert_sha256" 300
    wait_file "$STATE_BASE/state/private-target.fp" 300
    wait_file "$STATE_BASE/state/ts-peer-a.cert_sha256" 300
    wait_file "$STATE_BASE/state/ts-peer-a.fp" 300
    wait_file "$STATE_BASE/state/ts-peer-a.ip" 200
    wait_file "$STATE_BASE/state/ts-peer-b.ip" 200
    wait_file "$STATE_BASE/state/ts-peer-b.fp"
    wait_file "$STATE_BASE/state/tailcat.addr" 200
    wait_file "$STATE_BASE/state/tailcat-peer.fp"

    python3 - "$STATE_BASE" <<'PY' > "$STATE_BASE/env.json"
import json, os, pathlib, sys
base = pathlib.Path(sys.argv[1])
def rd(rel): return (base / rel).read_text().strip()
env = {
    "clientPrivateKeyPath": str(base / "keys/client_ed25519"),
    "hostCaPublicKey": rd("keys/host_ca_ed25519.pub"),
    "sshUser": "testuser",
    "bastionHost": "127.0.0.1",
    "bastionPort": int(os.environ["BASTION_PORT"]),
    "bastionFp": rd("state/bastion.fp"),
    "proxyHost": "127.0.0.1",
    "socks5Port": int(os.environ["SOCKS5_PORT"]),
    "httpProxyPort": int(os.environ["HTTP_PROXY_PORT"]),
    "proxyUser": os.environ["PROXY_USER"],
    "proxyPass": os.environ["PROXY_PASS"],
    "privateTargetIp": "172.31.20.10",
    "privateTargetFp": rd("state/private-target.fp"),
    "privateTargetMonitorCertSha256": rd("state/private-target.cert_sha256"),
    "monitorPassword": os.environ["MONITOR_PASSWORD"],
    "headscaleUrl": f"http://127.0.0.1:{os.environ['HEADSCALE_PORT']}",
    "derpMapUrl": f"http://127.0.0.1:{os.environ['DERP_MAP_PORT']}/derpmap.json",
    "tsAuthKeyA": rd("state/authkey-a.txt"),
    "tsAuthKeyB": rd("state/authkey-b.txt"),
    "tsPeerAIp": rd("state/ts-peer-a.ip"),
    "tsPeerAFp": rd("state/ts-peer-a.fp"),
    "tsPeerAMonitorCertSha256": rd("state/ts-peer-a.cert_sha256"),
    "tsPeerBIp": rd("state/ts-peer-b.ip"),
    "tsPeerBFp": rd("state/ts-peer-b.fp"),
    "tailcatAddr": rd("state/tailcat.addr"),
    "tailcatDirectPort": int(os.environ["TAILCAT_DIRECT_PORT"]),
    "tailcatPeerFp": rd("state/tailcat-peer.fp"),
}
print(json.dumps(env, indent=2))
PY
    echo "== Tier 2 harness ready: $STATE_BASE/env.json"
}

build_images

if [ "$MODE" = "up" ]; then
    trap teardown EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    bring_up
    trap - EXIT INT TERM
    exit 0
fi

trap teardown EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
bring_up

echo "== running Tier 2 containerized routes E2E tests"
cd "$ROOT"
SBM_ROUTES_E2E_ENV="$STATE_BASE/env.json" \
    flutter test --timeout 120s test/e2e/routes_container_e2e_test.dart
