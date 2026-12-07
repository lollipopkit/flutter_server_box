#!/bin/sh
# End-to-end Remote Desktop interoperability against real OpenSSH, TigerVNC
# (Xvnc), and xrdp inside an Alpine Linux container:
#
# 1. builds an Alpine image containing openssh-server, tigervnc, xrdp, and
#    xsetroot (reused if present; set SBM_E2E_REBUILD=1 to force a rebuild);
# 2. runs `test/e2e/remote_desktop_e2e_test.dart` against it, exercising:
#    - direct VNC (RFB 3.8) handshake, real BGRA frames, input, clipboard, and
#      auth refusal;
#    - VNC reconnect across two Xvnc instances with different resolutions;
#    - direct RDP (xrdp TLS) certificate verification prompt, trusted cert
#      pinning, real desktop frames, and input;
#    - VNC and RDP tunneled through a real sshd port forward.
#
#     scripts/remote-desktop-e2e.sh
#
# Needs docker and flutter (builds sbm_ffi automatically via hook).
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=serverbox-remote-desktop-e2e

image_current() {
    docker image inspect "$IMAGE" >/dev/null 2>&1
}

if [ "${SBM_E2E_REBUILD:-0}" = 1 ] || ! image_current; then
    echo "== image ($IMAGE)"
    docker build -q -t "$IMAGE" - >/dev/null <<'EOF'
FROM alpine:latest
RUN apk add --no-cache \
      openssh-server \
      tigervnc \
      xrdp \
      xsetroot \
      openssl \
 && mkdir -p /var/empty /etc/ssh /run/sshd /etc/xrdp /run/xrdp \
 && adduser -D -s /bin/sh testuser \
 && echo "testuser:testpass" | chpasswd \
 && ssh-keygen -A \
 && openssl req -x509 -newkey rsa:2048 -nodes \
      -keyout /etc/xrdp/key.pem \
      -out /etc/xrdp/cert.pem \
      -days 365 \
      -subj "/CN=serverbox-rdp-e2e" \
 && chmod 600 /etc/xrdp/key.pem \
 && mkdir -p /home/testuser/.vnc \
 && printf 'testpass\n' | vncpasswd -f > /home/testuser/.vnc/passwd \
 && chmod 600 /home/testuser/.vnc/passwd \
 && chown -R testuser:testuser /home/testuser/.vnc

RUN cat > /etc/ssh/sshd_config <<'SSHD'
Port 2222
ListenAddress 0.0.0.0
PermitRootLogin no
PasswordAuthentication yes
PubkeyAuthentication yes
AllowTcpForwarding yes
GatewayPorts no
PermitOpen any
Subsystem sftp internal-sftp
SSHD

RUN cat > /etc/xrdp/xrdp.ini <<'XRDP'
[Globals]
ini_version=1
fork=true
port=3389
tcp_nodelay=true
tcp_keepalive=true
security_layer=tls
crypt_level=high
certificate=/etc/xrdp/cert.pem
key_file=/etc/xrdp/key.pem
ssl_protocols=TLSv1.2, TLSv1.3
autorun=xvnc-direct
allow_channels=true
allow_multimon=true
bitmap_cache=true
bitmap_compression=true
bulk_compression=true
max_bpp=32
new_cursors=true

[Logging]
LogFile=/tmp/xrdp.log
LogLevel=INFO
EnableSyslog=false
EnableConsole=true

[Channels]
rdpdr=false
rdpsnd=false
drdynvc=true
cliprdr=true
rail=false
xrdpvr=false

[xvnc-direct]
name=xvnc-direct
lib=libvnc.so
username=na
password=testpass
ip=127.0.0.1
port=5901
XRDP

RUN cat > /usr/local/bin/start-e2e.sh <<'START'
#!/bin/sh
set -eu
mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
/usr/sbin/sshd -e
su -s /bin/sh testuser -c 'Xvnc :1 -geometry 800x600 -depth 24 -rfbport 5901 -rfbauth /home/testuser/.vnc/passwd -SecurityTypes VncAuth -AlwaysShared -localhost=0' &
su -s /bin/sh testuser -c 'Xvnc :2 -geometry 640x480 -depth 24 -rfbport 5902 -rfbauth /home/testuser/.vnc/passwd -SecurityTypes VncAuth -AlwaysShared -localhost=0' &
sleep 1
DISPLAY=:1 xsetroot -solid '#225588' || true
DISPLAY=:2 xsetroot -solid '#883355' || true
exec /usr/sbin/xrdp --nodaemon
START
RUN chmod +x /usr/local/bin/start-e2e.sh

EXPOSE 2222 3389 5901 5902
CMD ["/usr/local/bin/start-e2e.sh"]
EOF
fi

echo "== test"
cd "$ROOT"
SBM_E2E_REMOTE_DESKTOP=1 flutter test --timeout 60s test/e2e/remote_desktop_e2e_test.dart
