#!/usr/bin/env bash
# Local release script for first-party ServerBox Wasm plugins (`.fsba`).
#
# Builds deterministically with the pinned Rust toolchain, signs every package
# with the first-party Ed25519 key (`serverbox-2026`), self-verifies signatures
# against `crates/sbm_app_runtime/src/sign.rs`, and publishes to:
#   1. GitHub Releases: immutable archive `plugins-v<date-or-tag>` + two-phase
#      atomic cutover of rolling fallback `plugins-latest` (`--latest=false`).
#   2. Cloudflare R2: `s3://<bucket>/plugins/` (`serverbox.lollipopkit.com`),
#      uploading immutable `<id>-<version>.fsba` first and mutable `SHA256SUMS`
#      + `index.json` last.
#
# Credentials (never stored in GitHub Actions secrets; loaded once via 1Password
# `op run` or pre-populated env vars, and unexported immediately so `cargo` /
# `rustup` / `gh` never inherit them):
#   - Ed25519 signing key: `op://$OP_VAULT/$OP_SIGNING_ITEM/password`
#     (default: `op://Dev/sbm-app-signing/password`, same as build-desk-app.sh)
#   - Cloudflare R2 (API Credential item in vault $OP_VAULT, default `serverbox-r2`):
#       username   -> R2 Access Key ID
#       credential -> R2 Secret Access Key
#       account_id -> Cloudflare Account ID (or env R2_ACCOUNT_ID)
#       bucket     -> R2 Bucket name        (or env R2_BUCKET)
#
# Usage:
#   scripts/release/release-plugins.sh [--tag plugins-v2026.12.14] [--dry-run]
#                                      [--skip-r2] [--skip-gh] [--overwrite]
#                                      [--out-dir DIR] [--r2-item ITEM] [--unsigned]

set -euo pipefail

CALLER_PWD="$(pwd)"
SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Immediately unexport any injected secrets so child processes (`rustup`,
# `cargo` build scripts / proc-macros, `gh`) never inherit them unless scoped.
export -n SBM_APP_SIGNING_KEY R2_ACCOUNT_ID R2_BUCKET R2_ACCESS_KEY_ID R2_SECRET_ACCESS_KEY

ORIG_ARGS=("$@")
TAG=""
OUT_DIR=""
KEEP_OUT_DIR=0
DRY_RUN=0
SKIP_R2=0
SKIP_GH=0
OVERWRITE=0
SIGN=1
OP_VAULT="${OP_VAULT:-Dev}"
OP_SIGNING_ITEM="${OP_SIGNING_ITEM:-sbm-app-signing}"
R2_OP_ITEM="${R2_OP_ITEM:-serverbox-r2}"

usage() {
  cat <<'EOF'
Usage: scripts/release/release-plugins.sh [options]
  --tag <tag>         Archive release tag (default: plugins-vYYYY.MM.DD)
  --out-dir <dir>     Write built artifacts into <dir> and keep them
  --r2-item <name>    1Password item for Cloudflare R2 (default: serverbox-r2)
  --skip-r2           Skip Cloudflare R2 upload
  --skip-gh           Skip GitHub Releases upload
  --dry-run           Build, sign, and verify locally without uploading
  --overwrite         Allow overwriting an existing plugins-v* GitHub Release
  --unsigned          Build without signing (only allowed with --dry-run)
  -h, --help          Show this help
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --tag) TAG="${2:?missing value for --tag}"; shift 2 ;;
    --out-dir) OUT_DIR="${2:?missing value for --out-dir}"; KEEP_OUT_DIR=1; shift 2 ;;
    --r2-item) R2_OP_ITEM="${2:?missing value for --r2-item}"; shift 2 ;;
    --skip-r2) SKIP_R2=1; shift ;;
    --skip-gh) SKIP_GH=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --overwrite) OVERWRITE=1; shift ;;
    --unsigned) SIGN=0; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

# Resolve relative --out-dir against the caller's working directory before cd.
if [ -n "$OUT_DIR" ] && [[ "$OUT_DIR" != /* ]]; then
  OUT_DIR="${CALLER_PWD}/${OUT_DIR}"
fi

cd "$REPO_ROOT"

TAG="${TAG:-plugins-v$(date -u +%Y.%m.%d)}"
if [[ ! "$TAG" =~ ^plugins-v[0-9A-Za-z][0-9A-Za-z._-]*[0-9A-Za-z]$ ]] || [[ "$TAG" == *..* ]]; then
  echo "Invalid archive tag: $TAG" >&2
  exit 1
fi

if [ "$SIGN" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
  echo "Refusing to publish unsigned plugins (pass --dry-run to test unsigned locally)." >&2
  exit 1
fi

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing required command: $1" >&2; exit 1; }
}

require_cmd python3
require_cmd rustup
require_cmd shasum
if [ "$SIGN" -eq 1 ]; then
  require_cmd openssl
fi
if [ "$DRY_RUN" -eq 0 ] && [ "$SKIP_GH" -eq 0 ]; then
  require_cmd gh
fi
if [ "$DRY_RUN" -eq 0 ] && [ "$SKIP_R2" -eq 0 ]; then
  if ! command -v rclone >/dev/null 2>&1 && ! command -v aws >/dev/null 2>&1; then
    echo "Missing uploader for Cloudflare R2: install rclone or aws CLI." >&2
    exit 1
  fi
fi

# Run preflight Git / GitHub checks BEFORE invoking 1Password or compiling.
if [ "${SBM_RELEASE_IN_OP:-0}" != "1" ] && [ "$DRY_RUN" -eq 0 ] && [ "$SKIP_GH" -eq 0 ]; then
  if [ -n "$(git status --porcelain -- plugins crates/sbm_plugin_sdk)" ]; then
    echo "Uncommitted changes under plugins/ or crates/sbm_plugin_sdk/; commit before publishing." >&2
    exit 1
  fi
  if [ -z "$(git branch -r --contains HEAD)" ]; then
    echo "Current HEAD ($(git rev-parse --short HEAD)) is not pushed to any remote branch." >&2
    exit 1
  fi
  gh auth status >/dev/null 2>&1 || { echo "gh CLI is not authenticated (run: gh auth login)." >&2; exit 1; }
  if [ "$OVERWRITE" -eq 0 ] && gh release view "$TAG" >/dev/null 2>&1; then
    echo "GitHub Release $TAG already exists. Re-run with --overwrite or pick another --tag." >&2
    exit 1
  fi
fi

# Determine whether 1Password (`op run`) is needed for signing key and/or R2 creds.
# All 1Password references are resolved in a single `op run` invocation so
# biometric/CLI approval is requested at most once.
NEED_OP=0
OP_ENV_ARGS=()

if [ "$SIGN" -eq 1 ] && [ -z "${SBM_APP_SIGNING_KEY:-}" ]; then
  NEED_OP=1
  OP_ENV_ARGS+=("SBM_APP_SIGNING_KEY=op://${OP_VAULT}/${OP_SIGNING_ITEM}/password")
fi

if [ "$DRY_RUN" -eq 0 ] && [ "$SKIP_R2" -eq 0 ]; then
  if [ -z "${R2_ACCOUNT_ID:-}" ]; then
    NEED_OP=1
    OP_ENV_ARGS+=("R2_ACCOUNT_ID=op://${OP_VAULT}/${R2_OP_ITEM}/account_id")
  fi
  if [ -z "${R2_BUCKET:-}" ]; then
    NEED_OP=1
    OP_ENV_ARGS+=("R2_BUCKET=op://${OP_VAULT}/${R2_OP_ITEM}/bucket")
  fi
  if [ -z "${R2_ACCESS_KEY_ID:-}" ]; then
    NEED_OP=1
    OP_ENV_ARGS+=("R2_ACCESS_KEY_ID=op://${OP_VAULT}/${R2_OP_ITEM}/username")
  fi
  if [ -z "${R2_SECRET_ACCESS_KEY:-}" ]; then
    NEED_OP=1
    OP_ENV_ARGS+=("R2_SECRET_ACCESS_KEY=op://${OP_VAULT}/${R2_OP_ITEM}/credential")
  fi
fi

if [ "$NEED_OP" -eq 1 ]; then
  if [ "${SBM_RELEASE_IN_OP:-0}" = "1" ]; then
    echo "1Password did not populate required credentials." >&2
    exit 1
  fi
  require_cmd op
  # Re-exec this script once under `op run` from the caller's original directory
  # so relative --out-dir resolves identically and secrets never touch disk/argv.
  cd "$CALLER_PWD"
  exec env SBM_RELEASE_IN_OP=1 "${OP_ENV_ARGS[@]}" op run -- "$BASH" "$SCRIPT_PATH" ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}
fi

if [ -z "$OUT_DIR" ]; then
  OUT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/serverbox-plugins-release.XXXXXX")"
  trap 'rm -rf "$OUT_DIR"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
else
  mkdir -p "$OUT_DIR"
fi

# Resolve pinned Rust toolchain and ensure wasm32-wasip2 target is installed.
RUST_TOOLCHAIN="$(sed -n -E 's/^[[:space:]]*channel[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' \
  crates/sbm_ffi/rust-toolchain.toml)"
[ -n "$RUST_TOOLCHAIN" ] || { echo "Could not read pinned Rust toolchain" >&2; exit 1; }
rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal --no-self-update
rustup target add --toolchain "$RUST_TOOLCHAIN" wasm32-wasip2

shopt -s nullglob

build_args=(--out-dir "$OUT_DIR" --toolchain "$RUST_TOOLCHAIN")
if [ "$SIGN" -eq 1 ]; then
  build_args+=(--sign)
  # Pass signing key ONLY to plugin-dev.py (which strips it before invoking cargo).
  SBM_APP_SIGNING_KEY="$SBM_APP_SIGNING_KEY" \
    python3 "$REPO_ROOT/scripts/plugin-dev.py" build-store "${build_args[@]}"
  unset SBM_APP_SIGNING_KEY
else
  python3 "$REPO_ROOT/scripts/plugin-dev.py" build-store "${build_args[@]}"
fi

(cd "$OUT_DIR" && shasum -a 256 -c SHA256SUMS)

pkgs=("$OUT_DIR"/*.fsba)
if [ "${#pkgs[@]}" -eq 0 ]; then
  echo "No .fsba packages produced in $OUT_DIR" >&2
  exit 1
fi

if [ "$DRY_RUN" -eq 1 ]; then
  echo "[dry-run] Built and verified ${#pkgs[@]} plugins in $OUT_DIR"
  if [ "$KEEP_OUT_DIR" -eq 1 ]; then
    echo "Artifacts kept in: $OUT_DIR"
  fi
  exit 0
fi

commit_sha="$(git -C "$REPO_ROOT" rev-parse HEAD)"

if [ "$SKIP_GH" -eq 0 ]; then
  archive_notes="$(cat <<NOTES
Official first-party ServerBox Wasm plugins (\`.fsba\`).

Primary CDN catalog: \`https://serverbox.lollipopkit.com/plugins/index.json\`
Fallback catalog: \`https://github.com/lollipopkit/flutter_server_box/releases/download/plugins-latest/index.json\`

\`\`\`sh
shasum -a 256 -c SHA256SUMS
\`\`\`
NOTES
)"
  if gh release view "$TAG" >/dev/null 2>&1; then
    gh release upload "$TAG" --clobber "${pkgs[@]}" "$OUT_DIR/SHA256SUMS" "$OUT_DIR/index.json"
    gh release edit "$TAG" --title "Plugins $TAG" --notes "$archive_notes" --latest=false
  else
    gh release create "$TAG" "${pkgs[@]}" "$OUT_DIR/SHA256SUMS" "$OUT_DIR/index.json" \
      --target "$commit_sha" \
      --title "Plugins $TAG" \
      --notes "$archive_notes" \
      --latest=false
  fi

  # Two-phase atomic cutover for rolling `plugins-latest` fallback:
  # upload new immutable versioned `.fsba` packages first (skipping unchanged
  # filenames unless --overwrite to avoid a delete/re-upload 404 window), then
  # cut over `SHA256SUMS` and `index.json` only after every `.fsba` is in place.
  latest_notes="$(cat <<NOTES
Rolling fallback mirror of the latest official ServerBox Wasm plugins (archive: \`$TAG\`, commit \`$commit_sha\`).

Primary CDN catalog: \`https://serverbox.lollipopkit.com/plugins/index.json\`
NOTES
)"
  if ! gh release view plugins-latest >/dev/null 2>&1; then
    gh release create plugins-latest "${pkgs[@]}" \
      --target "$commit_sha" \
      --title "Plugins (Latest)" \
      --notes "$latest_notes" \
      --latest=false
  else
    existing_assets="$(gh release view plugins-latest --json assets -q '.assets[].name')"
    to_upload=()
    for pkg in "${pkgs[@]}"; do
      name="$(basename "$pkg")"
      if [ "$OVERWRITE" -eq 1 ] || ! printf '%s\n' "$existing_assets" | grep -Fxq -- "$name"; then
        to_upload+=("$pkg")
      fi
    done
    if [ "${#to_upload[@]}" -gt 0 ]; then
      gh release upload plugins-latest --clobber "${to_upload[@]}"
    fi
  fi
  gh release upload plugins-latest --clobber "$OUT_DIR/SHA256SUMS" "$OUT_DIR/index.json"
  gh release edit plugins-latest --title "Plugins (Latest)" --notes "$latest_notes" --latest=false
  echo "[gh] Published archive $TAG and updated rolling plugins-latest"
fi

if [ "$SKIP_R2" -eq 0 ]; then
  endpoint="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"
  if command -v rclone >/dev/null 2>&1; then
    (
      export RCLONE_CONFIG_R2_TYPE=s3
      export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
      export RCLONE_CONFIG_R2_REGION=auto
      export RCLONE_CONFIG_R2_ENDPOINT="$endpoint"
      export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
      export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
      export RCLONE_CONFIG_R2_ACL=private
      for pkg in "${pkgs[@]}"; do
        name="$(basename "$pkg")"
        rclone copyto "$pkg" "r2:${R2_BUCKET}/plugins/${name}" \
          --config /dev/null \
          --s3-no-check-bucket \
          --header-upload "Content-Type: application/gzip" \
          --header-upload "Cache-Control: public, max-age=31536000, immutable"
      done
      rclone copyto "$OUT_DIR/SHA256SUMS" "r2:${R2_BUCKET}/plugins/SHA256SUMS" \
        --config /dev/null \
        --s3-no-check-bucket \
        --header-upload "Content-Type: text/plain; charset=utf-8" \
        --header-upload "Cache-Control: public, max-age=300"
      rclone copyto "$OUT_DIR/index.json" "r2:${R2_BUCKET}/plugins/index.json" \
        --config /dev/null \
        --s3-no-check-bucket \
        --header-upload "Content-Type: application/json; charset=utf-8" \
        --header-upload "Cache-Control: public, max-age=300"
    )
  else
    (
      unset AWS_SESSION_TOKEN AWS_SECURITY_TOKEN AWS_PROFILE
      export AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
      export AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
      export AWS_DEFAULT_REGION=auto
      export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
      export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required
      for pkg in "${pkgs[@]}"; do
        name="$(basename "$pkg")"
        aws s3 cp "$pkg" "s3://${R2_BUCKET}/plugins/${name}" \
          --endpoint-url "$endpoint" \
          --content-type "application/gzip" \
          --cache-control "public, max-age=31536000, immutable"
      done
      aws s3 cp "$OUT_DIR/SHA256SUMS" "s3://${R2_BUCKET}/plugins/SHA256SUMS" \
        --endpoint-url "$endpoint" \
        --content-type "text/plain; charset=utf-8" \
        --cache-control "public, max-age=300"
      aws s3 cp "$OUT_DIR/index.json" "s3://${R2_BUCKET}/plugins/index.json" \
        --endpoint-url "$endpoint" \
        --content-type "application/json; charset=utf-8" \
        --cache-control "public, max-age=300"
    )
  fi
  unset R2_ACCESS_KEY_ID R2_SECRET_ACCESS_KEY
  echo "[r2] Published ${#pkgs[@]} plugins + index.json to ${R2_BUCKET}/plugins/"
fi

if [ "$KEEP_OUT_DIR" -eq 1 ]; then
  echo "Artifacts kept in: $OUT_DIR"
fi
