#!/bin/sh
# Post-quantum SSH interoperability against a real OpenSSH 10.6p2 sshd:
#
# 1. builds an Alpine image containing OpenSSH 10.6p2 from the official source
#    tarball (an existing image is reused only if its sshd reports OpenSSH
#    10.6p2; set SBM_E2E_REBUILD=1 to force a rebuild);
# 2. runs `test/e2e/ssh_pqc_openssh106_e2e_test.dart` against it, exercising
#    `mlkem768x25519-sha256` KEX, `ssh-mldsa44-ed25519` host/user keys, and
#    `ssh-mldsa44-ed25519-cert` host certificates.
#
#     scripts/ssh-pqc-e2e.sh
#
# Needs docker and flutter (builds sbm_ffi automatically via hook).
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=serverbox-openssh-10.6
OPENSSH_VERSION=10.6p2
OPENSSH_URL="https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-${OPENSSH_VERSION}.tar.gz"
OPENSSH_SHA256=9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b

image_current() {
    docker image inspect "$IMAGE" >/dev/null 2>&1 &&
        docker run --rm "$IMAGE" /usr/local/sbin/sshd -V 2>&1 | grep -q "OpenSSH_${OPENSSH_VERSION}"
}

if [ "${SBM_E2E_REBUILD:-0}" = 1 ] || ! image_current; then
    echo "== image ($IMAGE)"
    docker build -q -t "$IMAGE" \
        --build-arg "OPENSSH_VERSION=$OPENSSH_VERSION" \
        --build-arg "OPENSSH_URL=$OPENSSH_URL" \
        --build-arg "OPENSSH_SHA256=$OPENSSH_SHA256" \
        - >/dev/null <<'EOF'
FROM alpine:latest AS builder
ARG OPENSSH_VERSION
ARG OPENSSH_URL
ARG OPENSSH_SHA256
RUN apk add --no-cache build-base curl openssl-dev zlib-dev linux-headers \
 && cd /tmp \
 && curl -fsSL "$OPENSSH_URL" -o openssh.tar.gz \
 && echo "${OPENSSH_SHA256}  openssh.tar.gz" | sha256sum -c - \
 && tar -xzf openssh.tar.gz \
 && cd "openssh-${OPENSSH_VERSION}" \
 && ./configure --prefix=/usr/local --sysconfdir=/etc/ssh --with-privsep-path=/var/empty \
 && make -j"$(nproc)" \
 && make install-nokeys

FROM alpine:latest
RUN apk add --no-cache openssl zlib \
 && mkdir -p /var/empty /etc/ssh /run/sshd \
 && adduser -D -s /bin/sh testuser \
 && echo "testuser:testpass" | chpasswd
COPY --from=builder /usr/local /usr/local
ENV PATH="/usr/local/bin:/usr/local/sbin:${PATH}"
CMD ["/usr/local/sbin/sshd", "-D", "-e"]
EOF
    image_current || { echo "$IMAGE does not report OpenSSH_${OPENSSH_VERSION}" >&2; exit 1; }
fi

echo "== test"
cd "$ROOT"
SBM_E2E_SSH_PQC=1 flutter test test/e2e/ssh_pqc_openssh106_e2e_test.dart
