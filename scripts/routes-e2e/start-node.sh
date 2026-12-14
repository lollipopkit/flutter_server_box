#!/bin/sh
set -eu

ROLE="${ROLE:?ROLE env var is required}"
NODE_NAME="${NODE_NAME:-$ROLE}"

setup_sshd() {
    install -d -m 700 -o testuser -g testuser /home/testuser/.ssh
    cp /keys/client_ed25519.pub /home/testuser/.ssh/authorized_keys
    chown testuser:testuser /home/testuser/.ssh/authorized_keys
    chmod 600 /home/testuser/.ssh/authorized_keys

    HOST_KEY="/etc/ssh/ssh_host_ed25519_key"
    if [ ! -f "$HOST_KEY" ]; then
        ssh-keygen -t ed25519 -N "" -f "$HOST_KEY" -q
    fi
    FP=$(ssh-keygen -lf "${HOST_KEY}.pub" | awk '{print $2}')
    SSHD_FP="$FP"

    CERT_LINE=""
    if [ "${SIGN_HOST_CERT:-0}" = "1" ] && [ -f /keys/host_ca_ed25519 ]; then
        PRINCIPALS="${HOST_CERT_PRINCIPALS:-127.0.0.1,localhost}"
        ssh-keygen -s /keys/host_ca_ed25519 -I "${NODE_NAME}-cert" -h -n "$PRINCIPALS" "${HOST_KEY}.pub" >/dev/null
        CERT_LINE="HostCertificate ${HOST_KEY}-cert.pub"
    fi

    cat > /etc/ssh/sshd_config <<EOF
Port 22
ListenAddress 0.0.0.0
HostKey ${HOST_KEY}
${CERT_LINE}
AuthorizedKeysFile .ssh/authorized_keys
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowTcpForwarding yes
GatewayPorts no
PermitOpen any
Subsystem sftp internal-sftp
EOF
}

publish_sshd_ready() {
    /usr/local/bin/routes-e2e-helper wait-tcp 127.0.0.1:22
    printf '%s\n' "$SSHD_FP" > "/state/${NODE_NAME}.fp.tmp"
    mv "/state/${NODE_NAME}.fp.tmp" "/state/${NODE_NAME}.fp"
}

start_monitor() {
    MON_DIR="/tmp/monitor-${NODE_NAME}"
    mkdir -p "$MON_DIR"
    TLS_KEY="${MON_DIR}/tls.key"
    TLS_CRT="${MON_DIR}/tls.crt"
    openssl req -x509 -newkey rsa:2048 -nodes \
        -keyout "$TLS_KEY" \
        -out "$TLS_CRT" \
        -days 30 \
        -subj "/CN=${NODE_NAME}" \
        -addext "subjectAltName=IP:127.0.0.1,IP:${MONITOR_SAN_IP:-172.31.20.10},DNS:${NODE_NAME},DNS:localhost" \
        >/dev/null 2>&1
    CERT_SHA=$(openssl x509 -in "$TLS_CRT" -outform DER | sha256sum | awk '{print $1}')

    cat > "${MON_DIR}/config.toml" <<EOF
database_url = "sqlite:${MON_DIR}/monitor.db"
jwt_secret = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

[server]
host = "0.0.0.0"
port = 3770
name = "${NODE_NAME}"

[server.tls]
cert_path = "${TLS_CRT}"
key_path = "${TLS_KEY}"
EOF

    (
        cd "$MON_DIR"
        SBM_E2E_PASS="${MONITOR_PASSWORD:-RouteContainerMonPass!2026}" \
            DATABASE_URL="sqlite://${MON_DIR}/monitor.db" \
            /usr/local/bin/server_box_monitor password --password-env SBM_E2E_PASS
    )
    (
        cd "$MON_DIR"
        exec env DATABASE_URL="sqlite://${MON_DIR}/monitor.db" \
            RUST_LOG=warn \
            /usr/local/bin/server_box_monitor serve --addr 0.0.0.0:3770
    ) &
    MON_PID=$!
    /usr/local/bin/routes-e2e-helper wait-https https://127.0.0.1:3770/api/v1/health
    kill -0 "$MON_PID"
    printf '%s\n' "$CERT_SHA" > "/state/${NODE_NAME}.cert_sha256.tmp"
    mv "/state/${NODE_NAME}.cert_sha256.tmp" "/state/${NODE_NAME}.cert_sha256"
}

case "$ROLE" in
    derp)
        exec /usr/local/bin/routes-e2e-helper derp
        ;;
    proxy)
        exec /usr/local/bin/routes-e2e-helper proxy
        ;;
    bastion)
        setup_sshd
        /usr/sbin/sshd -D -e &
        SSHD_PID=$!
        publish_sshd_ready
        wait "$SSHD_PID"
        ;;
    private-target)
        setup_sshd
        start_monitor
        /usr/sbin/sshd -D -e &
        SSHD_PID=$!
        publish_sshd_ready
        wait "$SSHD_PID"
        ;;
    ts-peer)
        setup_sshd
        if [ "${WITH_MONITOR:-0}" = "1" ]; then
            start_monitor
        fi
        /usr/sbin/sshd -e
        publish_sshd_ready
        exec /usr/local/bin/routes-e2e-helper ts-peer
        ;;
    tailcat-peer)
        setup_sshd
        /usr/sbin/sshd -e
        publish_sshd_ready
        exec /usr/local/bin/routes-e2e-helper tailcat-peer
        ;;
    *)
        echo "unknown ROLE: $ROLE" >&2
        exit 1
        ;;
esac
