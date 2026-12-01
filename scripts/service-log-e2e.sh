#!/bin/sh
# A unit's recent log on a real systemd machine, as the app reads it:
#
# 1. a throwaway Debian container booted with systemd, a persistent journal
#    and sshd, on loopback with a key made here;
# 2. `e2e-logger.service` logs; `ownlog` gets a journal file of its own;
#    `nojournal` has none and is in neither `adm` nor `systemd-journal`;
# 3. `ssh_e2e_unix_service_log` reads the log over SSH as each of them.
#
#     scripts/service-log-e2e.sh
#
# Needs docker (privileged containers) and ssh.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/sbm-service-log-e2e.XXXXXX")
IMAGE=sbm-service-log-e2e
NAME=sbm-service-log-e2e-$$
PORT=${SBM_E2E_JOURNAL_PORT:-2229}

cleanup() {
    docker rm -f "$NAME" >/dev/null 2>&1 || true
    rm -rf "$WORK"
}
trap cleanup EXIT INT TERM

echo "== image"
docker build -q -t "$IMAGE" - >/dev/null <<'EOF'
FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends systemd systemd-sysv dbus openssh-server \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /var/log/journal \
 && useradd -m -s /bin/sh nojournal && useradd -m -s /bin/sh ownlog
CMD ["/sbin/init"]
EOF

echo "== machine"
ssh-keygen -q -t ed25519 -N '' -f "$WORK/key"
docker run -d --name "$NAME" --privileged --cgroupns=host \
    -v /sys/fs/cgroup:/sys/fs/cgroup:rw --tmpfs /run --tmpfs /run/lock \
    -p "127.0.0.1:$PORT:22" "$IMAGE" >/dev/null
i=0
until state=$(docker exec "$NAME" systemctl is-system-running 2>/dev/null) || [ "$state" = degraded ]; do
    i=$((i + 1)); [ "$i" -lt 60 ] || { echo "systemd did not come up: $state" >&2; exit 1; }
    sleep 0.5
done
docker exec -i "$NAME" sh -eu -c '
    key=$(cat)
    for user in root nojournal ownlog; do
        home=$(getent passwd "$user" | cut -d: -f6)
        mkdir -p "$home/.ssh"
        printf "%s\n" "$key" > "$home/.ssh/authorized_keys"
        chown -R "$user:" "$home/.ssh"; chmod 700 "$home/.ssh"; chmod 600 "$home/.ssh/authorized_keys"
    done
    systemctl enable --now ssh >/dev/null 2>&1
    systemd-run -q --unit=e2e-logger sh -c "echo hello from e2e; exec sleep infinity"
    su ownlog -c "echo own | systemd-cat -t ownlog"
    journalctl --flush
    ls /var/log/journal/*/user-$(id -u ownlog).journal >/dev/null
' < "$WORK/key.pub"

cat > "$WORK/ssh_config" <<EOF
Host journal
    HostName 127.0.0.1
    Port $PORT
    IdentityFile $WORK/key
    IdentitiesOnly yes
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
    LogLevel ERROR
EOF

echo "== test"
cd "$ROOT"
SBM_E2E_SSH_CONFIG="$WORK/ssh_config" SBM_E2E_SSH_HOST_JOURNAL=journal \
    cargo test -p sbm_parser --test ssh_e2e ssh_e2e_unix_service_log -- --ignored --exact
