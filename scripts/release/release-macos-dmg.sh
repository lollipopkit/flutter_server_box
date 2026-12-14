#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
if [[ -n "${SERVERBOX_RELEASE_ENV_FILE:-}" ]]; then
  ENV_FILE="$SERVERBOX_RELEASE_ENV_FILE"
elif [[ -f "$REPO_ROOT/.env.release" ]]; then
  ENV_FILE="$REPO_ROOT/.env.release"
elif [[ -f "$REPO_ROOT/.env" ]]; then
  ENV_FILE="$REPO_ROOT/.env"
else
  ENV_FILE=""
fi

if [[ -n "$ENV_FILE" && -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
elif [[ "${SERVERBOX_RELEASE_ENV_FILE:-}" != "" ]]; then
  echo "release environment file not found: $ENV_FILE" >&2
  exit 1
fi

require_var() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    echo "$name is required" >&2
    exit 1
  fi
}

require_file() {
  local path="$1"
  if [[ ! -e "$path" ]]; then
    echo "file not found: $path" >&2
    exit 1
  fi
}

require_cmd() {
  local name="$1"
  if ! command -v "$name" >/dev/null 2>&1; then
    echo "command not found: $name" >&2
    exit 1
  fi
}

warn_pre_notary_spctl_rejection() {
  local app_path="$1"

  echo "Skipping pre-notarization spctl enforcement for $app_path"
  echo 'Developer ID signed apps can be rejected by Gatekeeper before notarization with source=Unnotarized Developer ID'
}

normalize_abs_path() {
  local path="$1"
  if [[ -z "$path" ]]; then
    echo 'path must not be empty' >&2
    exit 1
  fi
  if [[ "$path" != /* ]]; then
    echo "path must be absolute: $path" >&2
    exit 1
  fi

  local normalized="${path%/}"
  if [[ -z "$normalized" ]]; then
    normalized='/'
  fi

  case "$normalized" in
    *$'\n'* | *'//'*) echo "path contains invalid characters: $path" >&2; exit 1 ;;
    ../* | */../* | */.. | .. | . | */./* | */.) echo "path must not contain traversal segments: $path" >&2; exit 1 ;;
  esac

  printf '%s\n' "$normalized"
}

resolve_path_for_validation() {
  local path="$1"
  local normalized
  local existing
  local remainder=''
  local name
  local parent
  local resolved

  normalized="$(normalize_abs_path "$path")"
  existing="$normalized"

  while [[ ! -e "$existing" ]]; do
    if [[ "$existing" == "/" ]]; then
      echo "unable to canonicalize path: $path" >&2
      exit 1
    fi

    name="${existing##*/}"
    parent="${existing%/*}"
    if [[ -z "$parent" ]]; then
      parent='/'
    fi

    remainder="/$name$remainder"
    existing="$parent"
  done

  if [[ -n "$remainder" && ! -d "$existing" ]]; then
    echo "path parent is not a directory: $existing" >&2
    exit 1
  fi

  if ! resolved="$(realpath "$existing" 2>/dev/null)"; then
    echo "unable to canonicalize path: $path" >&2
    exit 1
  fi

  if [[ -z "$remainder" ]]; then
    printf '%s\n' "$resolved"
  elif [[ "$resolved" == "/" ]]; then
    printf '/%s\n' "${remainder#/}"
  else
    printf '%s%s\n' "$resolved" "$remainder"
  fi
}

validate_allowed_path() {
  local label="$1"
  local path="$2"
  local resolved_path
  local resolved_repo_build
  local resolved_tmp
  local resolved_var_folders

  resolved_path="$(resolve_path_for_validation "$path")"
  resolved_repo_build="$(resolve_path_for_validation "$REPO_ROOT/build")"
  resolved_tmp="$(resolve_path_for_validation '/tmp')"
  resolved_var_folders="$(resolve_path_for_validation '/var/folders')"

  case "$resolved_path" in
    "$resolved_tmp" | "$resolved_var_folders")
      echo "$label must not be the temp root directory: $resolved_path" >&2
      exit 1
      ;;
  esac

  case "$resolved_path" in
    "$resolved_repo_build" | "$resolved_repo_build/"* | "$resolved_tmp"/* | "$resolved_var_folders"/*)
      printf '%s\n' "$resolved_path"
      ;;
    *)
      echo "$label must be under $resolved_repo_build, $resolved_tmp, or $resolved_var_folders: $resolved_path" >&2
      exit 1
      ;;
  esac
}

validate_path_within_base() {
  local label="$1"
  local path="$2"
  local base="$3"
  local resolved_path
  local resolved_base

  resolved_path="$(resolve_path_for_validation "$path")"
  resolved_base="$(validate_allowed_path "$label base" "$base")"

  case "$resolved_path" in
    "$resolved_base" | "$resolved_base/"*)
      printf '%s\n' "$resolved_path"
      ;;
    *)
      echo "$label must be within $resolved_base: $resolved_path" >&2
      exit 1
      ;;
  esac
}

safe_remove() {
  local mode="$1"
  local label="$2"
  local path="$3"
  local base="${4:-}"
  local normalized_path

  if [[ -n "$base" ]]; then
    normalized_path="$(validate_path_within_base "$label" "$path" "$base")"
  else
    normalized_path="$(validate_allowed_path "$label" "$path")"
  fi

  rm "$mode" "$normalized_path"
}

read_pubspec_versions() {
  local version_line
  version_line="$(sed -nE 's/^version:[[:space:]]*([^+]+)\+([0-9]+)$/\1 \2/p' "$REPO_ROOT/pubspec.yaml" | head -n 1)"
  if [[ -z "$version_line" ]]; then
    echo "unable to parse version from pubspec.yaml" >&2
    exit 1
  fi
  printf '%s\n' "$version_line"
}

# Map Xcode architecture names to the names used by release assets. The project
# already uses `amd64` for APK and AppImage assets.
asset_arch_for() {
  case "$1" in
    arm64) printf 'arm64\n' ;;
    x86_64) printf 'amd64\n' ;;
    *) echo "unknown architecture: $1" >&2; exit 1 ;;
  esac
}

# Verify that every Mach-O contains exactly the requested architecture. This
# catches the Rust toolchain's fallback to the host target, which could place an
# arm64 library in an Intel app and cause `RustLib.init` to fail at runtime.
verify_app_arch() {
  local app_path="$1"
  local expected="$2"
  local checked=0
  local binary archs
  local -a bad=()

  while IFS= read -r -d '' binary; do
    archs="$(lipo -archs "$binary" 2>/dev/null)" || continue
    checked=$((checked + 1))
    case "${binary##*/}" in
      # Apple's Swift back-deployment runtime, copied out of the toolchain by
      # Xcode's "Copy Swift Standard Libraries" phase and universal as it
      # ships. It only has to carry this slice.
      libswift*.dylib)
        [[ " $archs " == *" $expected "* ]] || bad+=("${binary#"$app_path/"}: $archs")
        ;;
      *)
        [[ "$archs" == "$expected" ]] || bad+=("${binary#"$app_path/"}: $archs")
        ;;
    esac
  done < <(find "$app_path/Contents/MacOS" "$app_path/Contents/Frameworks" "$app_path/Contents/PlugIns" -type f -print0)

  if (( checked == 0 )); then
    echo "no Mach-O binary found in $app_path" >&2
    exit 1
  fi
  if (( ${#bad[@]} )); then
    echo "${#bad[@]} binary/binaries in $app_path are not $expected alone:" >&2
    printf '  %s\n' "${bad[@]}" >&2
    exit 1
  fi
  echo "$app_path: $checked binaries, all $expected"
}

# Adds [dmg...] to the release's SHA256SUMS, which CI wrote for everything it
# published, replacing the line an earlier upload of the same name left. A
# release without it yet gets it started.
update_release_checksums() {
  local dir dmg name assets
  local list=SHA256SUMS
  dir="$(mktemp -d)"
  # Asked first rather than inferred from a failed download: a download that
  # failed for any other reason would start the list over, and the upload
  # below would replace CI's list with one naming only these DMGs.
  assets="$(gh release view "$RELEASE_TAG" --repo "$APP_REPO_SLUG" \
    --json assets --jq '.assets[].name')"
  if grep -qxF "$list" <<< "$assets"; then
    gh release download "$RELEASE_TAG" --repo "$APP_REPO_SLUG" \
      --pattern "$list" --dir "$dir"
  else
    : > "$dir/$list"
  fi
  for dmg in "$@"; do
    name="$(basename "$dmg")"
    # The whole name after the `  ` or ` *` delimiter, compared as a
    # string: `.` in every name is a literal, and a field would stop at a
    # space.
    awk -v n="$name" '{ f = $0; sub(/^[^ ]+ [ *]/, "", f) } f != n' \
      "$dir/$list" > "$dir/$list.tmp"
    mv "$dir/$list.tmp" "$dir/$list"
    printf '%s  %s\n' "$(shasum -a 256 "$dmg" | cut -d' ' -f1)" "$name" >> "$dir/$list"
  done
  # Uploaded beside the old list and renamed over it, rather than with
  # `--clobber`, which deletes first: a failed upload there leaves the public
  # release with no list at all. Here it leaves the old one, and a failure
  # after the delete leaves the new one under `.new`.
  mv "$dir/$list" "$dir/$list.new"
  gh release upload "$RELEASE_TAG" "$dir/$list.new" \
    --repo "$APP_REPO_SLUG" \
    --clobber
  local release_api="repos/$APP_REPO_SLUG/releases/tags/$RELEASE_TAG"
  local old new
  old="$(gh api "$release_api" --jq ".assets[] | select(.name == \"$list\") | .id")"
  new="$(gh api "$release_api" --jq ".assets[] | select(.name == \"$list.new\") | .id")"
  # Checked before the delete: without it the old list goes, and the rename
  # below fails on an id-less URL.
  if [[ -z "$new" ]]; then
    echo "$list.new is not on $RELEASE_TAG after its upload; kept $list" >&2
    exit 1
  fi
  if [[ -n "$old" ]]; then
    gh api -X DELETE "repos/$APP_REPO_SLUG/releases/assets/$old" >/dev/null
  fi
  gh api -X PATCH "repos/$APP_REPO_SLUG/releases/assets/$new" \
    -f name="$list" >/dev/null
  rm -rf "$dir"
}

# How many times a call to Apple's notary service is worth making.
NOTARY_ATTEMPTS="${NOTARY_ATTEMPTS:-4}"

# Retried on a transport failure and never on a verdict.
#
# `notarytool submit --wait` exits non-zero both when it could not deliver the
# file and when the service looked at the file and said no. Resubmitting a
# refused build queues the same refusal again, so the retry is gated on the
# output *not* carrying a terminal status.
#
# Worth having because of where this sits: the v1.0.1617 amd64 upload died with
# `Network.NWError error 54 - Connection reset by peer` after the archive, the
# export, the DMG and the signature were all already done, and the only way
# back was to build that architecture again from nothing.
notarize_dmg() {
  local dmg_path="$1"
  local attempt=1
  local delay=15
  local status=1
  local log
  log="$(mktemp)"

  while :; do
    if xcrun notarytool submit "$dmg_path" \
      --keychain-profile "$APPLE_NOTARY_KEYCHAIN_PROFILE" \
      --wait 2>&1 | tee "$log"; then
      status=0
      break
    fi

    if grep -qE 'status: (Invalid|Rejected)' "$log"; then
      echo "The notary service refused $dmg_path. Not retrying." >&2
      break
    fi

    if (( attempt >= NOTARY_ATTEMPTS )); then
      echo "No verdict on $dmg_path after $attempt attempts." >&2
      break
    fi

    echo "Notarization attempt $attempt ended before a verdict; retrying in ${delay}s." >&2
    sleep "$delay"
    attempt=$(( attempt + 1 ))
    delay=$(( delay * 2 ))
  done

  rm -f "$log"
  return "$status"
}

# The ticket is fetched from Apple, and it is not always there the moment the
# submission is accepted. `stapler` reports that wait with the same failure it
# gives for a build that was never notarized at all.
staple_dmg() {
  local dmg_path="$1"
  local attempt=1
  local delay=15

  while :; do
    if xcrun stapler staple "$dmg_path"; then
      return 0
    fi

    if (( attempt >= NOTARY_ATTEMPTS )); then
      echo "Could not staple $dmg_path after $attempt attempts." >&2
      return 1
    fi

    echo "Stapling attempt $attempt failed; retrying in ${delay}s." >&2
    sleep "$delay"
    attempt=$(( attempt + 1 ))
    delay=$(( delay * 2 ))
  done
}

# Retried only when Apple's timestamp server did not answer.
#
# Every signature here carries a secure timestamp (`--timestamp`, and Xcode's
# own for each bundle it signs), fetched from Apple at signing time. On
# v1.0.1856 the arm64 archive failed on one plugin bundle with "The timestamp
# service is not available." while the bundle signed just before it had one,
# and the server answered again a minute later. Any other failure is the
# build's own and is not retried.
retry_on_timestamp() {
  local attempt=1
  local delay=15
  local status=1
  local log
  log="$(mktemp)"

  while :; do
    if "$@" 2>&1 | tee "$log"; then
      status=0
      break
    fi

    if ! grep -q 'The timestamp service is not available' "$log"; then
      break
    fi

    if (( attempt >= NOTARY_ATTEMPTS )); then
      echo "Apple's timestamp server did not answer after $attempt attempts." >&2
      break
    fi

    echo "No secure timestamp on attempt $attempt; retrying in ${delay}s." >&2
    sleep "$delay"
    attempt=$(( attempt + 1 ))
    delay=$(( delay * 2 ))
  done

  rm -f "$log"
  return "$status"
}

require_var APPLE_TEAM_ID
require_var APPLE_NOTARY_KEYCHAIN_PROFILE

require_cmd flutter
require_cmd xcodebuild
require_cmd codesign
require_cmd xcrun
require_cmd hdiutil
require_cmd lipo
require_cmd spctl
require_cmd realpath
require_file /usr/libexec/PlistBuddy

WORKSPACE_PATH="${WORKSPACE_PATH:-$REPO_ROOT/macos/Runner.xcworkspace}"
SCHEME="${SCHEME:-Runner}"
CONFIGURATION="${CONFIGURATION:-Release}"
APP_NAME="${APP_NAME:-Server Box}"
APP_ASSET_NAME="${APP_ASSET_NAME:-ServerBox}"
APP_BUNDLE_ID="${APP_BUNDLE_ID:-com.lollipopkit.toolbox}"
VOLUME_NAME="${VOLUME_NAME:-ServerBox}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:-Developer ID Application}"
APP_PROFILE_NAME="${APP_PROFILE_NAME:-ServerBox DMG Profile}"
# The home-widget extension (`macos/StatusWidget`) is signed on its own, with
# its own App ID and so its own Developer ID profile: a profile that lists the
# Keychain and App Group entitlements the extension asks for. Without it the
# archive exports an app whose widgets the system refuses to load.
WIDGET_BUNDLE_ID="${WIDGET_BUNDLE_ID:-${APP_BUNDLE_ID}.StatusWidget}"
WIDGET_PROFILE_NAME="${WIDGET_PROFILE_NAME:-ServerBox DMG Widget Profile}"
BUILD_ROOT="${BUILD_ROOT:-$REPO_ROOT/build/release}"
ARTIFACTS_PATH="${ARTIFACTS_PATH:-$REPO_ROOT/build/artifacts}"
EXPORT_OPTIONS_PATH="${EXPORT_OPTIONS_PATH:-$BUILD_ROOT/ExportOptions-${APP_ASSET_NAME}.plist}"
OVERRIDE_XCCONFIG_PATH="${OVERRIDE_XCCONFIG_PATH:-$BUILD_ROOT/${APP_ASSET_NAME}-release-overrides.xcconfig}"
RUNNER_PROJECT_FILE="${RUNNER_PROJECT_FILE:-$REPO_ROOT/macos/Runner.xcodeproj/project.pbxproj}"
RUNNER_PROJECT_BACKUP="${RUNNER_PROJECT_BACKUP:-$BUILD_ROOT/Runner.project.pbxproj.backup}"
DMG_STAGING_PATH="${DMG_STAGING_PATH:-$REPO_ROOT/build/dmg-root}"
PUBLISH_GITHUB_RELEASE="${PUBLISH_GITHUB_RELEASE:-1}"
APP_REPO_SLUG="${APP_REPO_SLUG:-lollipopkit/flutter_server_box}"
RELEASE_TITLE="${RELEASE_TITLE:-}"

if [[ "$PUBLISH_GITHUB_RELEASE" == "1" ]]; then
  require_cmd gh
fi

require_file "$WORKSPACE_PATH"

read -r DEFAULT_MARKETING_VERSION DEFAULT_CURRENT_PROJECT_VERSION <<<"$(read_pubspec_versions)"
MARKETING_VERSION="${MARKETING_VERSION_OVERRIDE:-$DEFAULT_MARKETING_VERSION}"
CURRENT_PROJECT_VERSION="${CURRENT_PROJECT_VERSION_OVERRIDE:-$DEFAULT_CURRENT_PROJECT_VERSION}"
RELEASE_TAG="${RELEASE_TAG:-v${MARKETING_VERSION}}"
RELEASE_TITLE="${RELEASE_TITLE:-$RELEASE_TAG}"
DMG_BASENAME="${DMG_BASENAME:-${APP_ASSET_NAME}-${MARKETING_VERSION}}"

# Build all first-party Wasm plugins deterministically into `assets/plugins/`
# before Flutter bundles assets into the macOS archive.
RUST_TOOLCHAIN="$(sed -n -E 's/^[[:space:]]*channel[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' \
  "$REPO_ROOT/crates/sbm_ffi/rust-toolchain.toml")"
if [[ -z "$RUST_TOOLCHAIN" ]]; then
  echo "could not read pinned Rust toolchain from crates/sbm_ffi/rust-toolchain.toml" >&2
  exit 1
fi
rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal --no-self-update
rustup target add --toolchain "$RUST_TOOLCHAIN" wasm32-wasip2
(cd "$REPO_ROOT" && python3 scripts/plugin-dev.py build-bundled --toolchain "$RUST_TOOLCHAIN")

# The archive builds the Flutter side from files `flutter build` writes into
# macos/Flutter/ephemeral (Generated.xcconfig, the plugins' Swift package). A
# fresh checkout has none, and xcodebuild then cannot resolve the package graph.
(cd "$REPO_ROOT" && flutter build macos --config-only --release \
  --build-name="$MARKETING_VERSION" --build-number="$CURRENT_PROJECT_VERSION")

# Build one DMG per architecture instead of a universal DMG: each is smaller,
# and each architecture is verified independently before release.
#
# `RELEASE_ARCHS` supports partial retries. If one architecture fails during
# notarization, rerun only that architecture; the Homebrew cask step reuses any
# DMG for the same version that is already on disk.
RELEASE_ARCHS="${RELEASE_ARCHS:-arm64 x86_64}"
if [[ -z "${RELEASE_ARCHS//[[:space:]]/}" ]]; then
  echo "RELEASE_ARCHS must name at least one architecture" >&2
  exit 1
fi
for arch in $RELEASE_ARCHS; do
  asset_arch_for "$arch" >/dev/null
done

validate_allowed_path 'BUILD_ROOT' "$BUILD_ROOT" >/dev/null
validate_allowed_path 'ARTIFACTS_PATH' "$ARTIFACTS_PATH" >/dev/null
validate_allowed_path 'DMG_STAGING_PATH' "$DMG_STAGING_PATH" >/dev/null
validate_path_within_base 'EXPORT_OPTIONS_PATH' "$EXPORT_OPTIONS_PATH" "$BUILD_ROOT" >/dev/null
validate_path_within_base 'OVERRIDE_XCCONFIG_PATH' "$OVERRIDE_XCCONFIG_PATH" "$BUILD_ROOT" >/dev/null
validate_path_within_base 'RUNNER_PROJECT_BACKUP' "$RUNNER_PROJECT_BACKUP" "$BUILD_ROOT" >/dev/null

mkdir -p \
  "$ARTIFACTS_PATH" \
  "$BUILD_ROOT/export" \
  "$(dirname "$EXPORT_OPTIONS_PATH")" \
  "$(dirname "$OVERRIDE_XCCONFIG_PATH")" \
  "$(dirname "$RUNNER_PROJECT_BACKUP")"

safe_remove -rf 'DMG_STAGING_PATH' "$DMG_STAGING_PATH"
safe_remove -f 'EXPORT_OPTIONS_PATH' "$EXPORT_OPTIONS_PATH" "$BUILD_ROOT"
safe_remove -f 'OVERRIDE_XCCONFIG_PATH' "$OVERRIDE_XCCONFIG_PATH" "$BUILD_ROOT"
safe_remove -f 'RUNNER_PROJECT_BACKUP' "$RUNNER_PROJECT_BACKUP" "$BUILD_ROOT"

restore_runner_project() {
  if [[ -f "$RUNNER_PROJECT_BACKUP" ]]; then
    cp "$RUNNER_PROJECT_BACKUP" "$RUNNER_PROJECT_FILE"
  fi
}

cp "$RUNNER_PROJECT_FILE" "$RUNNER_PROJECT_BACKUP"
trap restore_runner_project EXIT

cat >"$OVERRIDE_XCCONFIG_PATH" <<EOF
CODE_SIGN_STYLE = Manual
CODE_SIGN_IDENTITY[sdk=macosx*] = $SIGNING_IDENTITY
DEVELOPMENT_TEAM[sdk=macosx*] = $APPLE_TEAM_ID
OTHER_CODE_SIGN_FLAGS = --timestamp --options runtime
EOF

/usr/libexec/PlistBuddy -c 'Clear dict' "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c 'Add :method string developer-id' "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c 'Add :signingStyle string manual' "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c 'Add :stripSwiftSymbols bool true' "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c "Add :teamID string $APPLE_TEAM_ID" "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c "Add :signingCertificate string $SIGNING_IDENTITY" "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c 'Add :provisioningProfiles dict' "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c "Add :provisioningProfiles:$APP_BUNDLE_ID string $APP_PROFILE_NAME" "$EXPORT_OPTIONS_PATH"
/usr/libexec/PlistBuddy -c "Add :provisioningProfiles:$WIDGET_BUNDLE_ID string $WIDGET_PROFILE_NAME" "$EXPORT_OPTIONS_PATH"

# Skia on Intel: Impeller's MetalSDF renders glyphs and transitions as noise on
# an Intel/AMD Mac (#1798). Apple silicon keeps Impeller.
# TODO: remove once Flutter fixes MetalSDF on Intel/AMD GPUs.
impeller_for() {
  case "$1" in
    x86_64) echo NO ;;
    *) echo YES ;;
  esac
}

# The "Set FLTEnableImpeller" build phase writes FLT_ENABLE_IMPELLER into the
# built Info.plist as a boolean.
verify_app_renderer() {
  local plist="$1/Contents/Info.plist"
  local expected got
  case "$2" in
    YES) expected=true ;;
    NO) expected=false ;;
  esac
  got="$(plutil -extract FLTEnableImpeller raw -expect bool "$plist")"
  if [[ "$got" != "$expected" ]]; then
    echo "FLTEnableImpeller is '$got' in $plist, expected $expected" >&2
    exit 1
  fi
  echo "$plist: FLTEnableImpeller $got"
}

# The widgets are an extension the app embeds, signed on its own. An export that
# lost it still passes `codesign --verify` and still notarizes — the app simply
# has no widgets — so look for it, and for what it has to be signed with.
#
# The app's own Keychain group has to stay first. An item added without naming
# a group lands in the first entry, and `flutter_secure_storage` names none:
# the database's encryption key is stored through it, and moving it to the
# group the widget can read would be a change nobody asked for.
verify_widget_extension() (
  local app="$1"
  local appex="$app/Contents/PlugIns/StatusWidgetExtension.appex"
  local first group="${APPLE_TEAM_ID}.${APP_BUNDLE_ID}"
  # Not `local`: macOS ships bash 3.2, which unsets function locals before
  # firing the subshell EXIT trap on explicit `exit`, tripping `set -u`.
  app_ents=''
  appex_ents=''
  trap 'rm -f "${app_ents:-}" "${appex_ents:-}"' EXIT

  if [[ ! -d "$appex" ]]; then
    echo "the widget extension is not embedded: $appex" >&2
    exit 1
  fi
  codesign --verify --strict --verbose=2 "$appex"

  # PlistBuddy, not `plutil -extract`: its key paths split on dots, and these
  # keys are reverse-DNS names.
  app_ents="$(mktemp)"
  appex_ents="$(mktemp)"
  codesign -d --entitlements :- "$app" >"$app_ents" 2>/dev/null
  codesign -d --entitlements :- "$appex" >"$appex_ents" 2>/dev/null

  local sandbox
  sandbox="$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.app-sandbox' "$appex_ents" 2>/dev/null || true)"
  [[ "$sandbox" == true ]] || {
    echo "the widget extension is not sandboxed; WidgetKit will not load it" >&2
    exit 1
  }
  sandbox="$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.app-sandbox' "$app_ents" 2>/dev/null || true)"
  [[ "$sandbox" == false ]] || {
    echo "the app's sandbox entitlement is '$sandbox'; the terminal and its data path need it off" >&2
    exit 1
  }

  first="$(/usr/libexec/PlistBuddy -c 'Print :keychain-access-groups:0' "$app_ents" 2>/dev/null || true)"
  [[ "$first" == "$group" ]] || {
    echo "the app's first keychain group is '$first', expected $group" >&2
    exit 1
  }
  local pair target ents keychain_groups app_groups
  for pair in "$app"$'\t'"$app_ents" "$appex"$'\t'"$appex_ents"; do
    target="${pair%%$'\t'*}"
    ents="${pair#*$'\t'}"
    keychain_groups="$(/usr/libexec/PlistBuddy -c 'Print :keychain-access-groups' "$ents" 2>/dev/null || true)"
    grep -qxF "    $group.widgets" <<<"$keychain_groups" || {
      echo "the keychain group $group.widgets is missing from the signature of $target" >&2
      exit 1
    }
    app_groups="$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.application-groups' "$ents" 2>/dev/null || true)"
    grep -qxF "    $group" <<<"$app_groups" || {
      echo "the App Group $group is missing from the signature of $target" >&2
      exit 1
    }
  done
  echo "$appex: sandboxed, shares the widgets' groups, the app's own keychain group first"
)

built_dmgs=()
last_app_path=''

for arch in $RELEASE_ARCHS; do
  asset_arch="$(asset_arch_for "$arch")"
  archive_path="$BUILD_ROOT/${APP_ASSET_NAME}-${asset_arch}.xcarchive"
  export_path="$BUILD_ROOT/export/${APP_ASSET_NAME}-${asset_arch}"
  dmg_path="$ARTIFACTS_PATH/${DMG_BASENAME}-${asset_arch}.dmg"

  validate_path_within_base 'ARCHIVE_PATH' "$archive_path" "$BUILD_ROOT" >/dev/null
  validate_path_within_base 'EXPORT_PATH' "$export_path" "$BUILD_ROOT" >/dev/null
  validate_path_within_base 'DMG_PATH' "$dmg_path" "$ARTIFACTS_PATH" >/dev/null

  safe_remove -rf 'ARCHIVE_PATH' "$archive_path" "$BUILD_ROOT"
  safe_remove -rf 'EXPORT_PATH' "$export_path" "$BUILD_ROOT"
  safe_remove -f 'DMG_PATH' "$dmg_path" "$ARTIFACTS_PATH"

  echo "==> $arch"

  # The provisioning profiles are project edits, re-applied per architecture
  # because the archive below is followed by a restore: the checkout is left as
  # it was found even when a build fails. One per target, each found by the
  # name the project ships with — the two settings read alike, and replacing
  # "the first one" would hand the app the extension's profile or the reverse.
  APP_PROFILE_NAME="$APP_PROFILE_NAME" WIDGET_PROFILE_NAME="$WIDGET_PROFILE_NAME" perl -0pi -e '
    my %profiles = (
      "ServerBox AppStore Profile"        => $ENV{"APP_PROFILE_NAME"},
      "ServerBox Widget AppStore Profile" => $ENV{"WIDGET_PROFILE_NAME"},
    );
    for my $shipped (sort keys %profiles) {
      my $profile = $profiles{$shipped};
      s/("PROVISIONING_PROFILE_SPECIFIER\[sdk=macosx\*\]" = )"\Q$shipped\E";/$1"$profile";/g == 1
        or die "macOS provisioning profile setting for \"$shipped\" not found exactly once\n";
    }
  ' "$RUNNER_PROJECT_FILE"

  # Command-line ARCHS takes precedence over both `ARCHS = arm64` in
  # macos/Runner/Configs/Release.xcconfig and the `-xcconfig` file.
  # ONLY_ACTIVE_ARCH=NO prevents Xcode from silently selecting the host
  # architecture instead of the requested one.
  retry_on_timestamp xcodebuild \
    -workspace "$WORKSPACE_PATH" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -archivePath "$archive_path" \
    -xcconfig "$OVERRIDE_XCCONFIG_PATH" \
    ARCHS="$arch" \
    ONLY_ACTIVE_ARCH=NO \
    FLT_ENABLE_IMPELLER="$(impeller_for "$arch")" \
    FLUTTER_BUILD_NAME="$MARKETING_VERSION" \
    FLUTTER_BUILD_NUMBER="$CURRENT_PROJECT_VERSION" \
    archive

  restore_runner_project

  retry_on_timestamp xcodebuild -exportArchive \
    -archivePath "$archive_path" \
    -exportPath "$export_path" \
    -exportOptionsPlist "$EXPORT_OPTIONS_PATH"

  app_path="$export_path/${APP_NAME}.app"
  if [[ ! -d "$app_path" ]]; then
    echo "exported app not found at $app_path" >&2
    exit 1
  fi

  verify_app_arch "$app_path" "$arch"
  verify_app_renderer "$app_path" "$(impeller_for "$arch")"
  verify_widget_extension "$app_path"
  codesign --verify --deep --strict --verbose=2 "$app_path"
  warn_pre_notary_spctl_rejection "$app_path"

  APP_PATH="$app_path" \
  APP_NAME="$APP_NAME" \
  APP_ASSET_NAME="$APP_ASSET_NAME" \
  VOLUME_NAME="$VOLUME_NAME" \
  ARTIFACTS_PATH="$ARTIFACTS_PATH" \
  DMG_STAGING_PATH="$DMG_STAGING_PATH" \
  DMG_BASENAME="${DMG_BASENAME}-${asset_arch}" \
  DMG_PATH="$dmg_path" \
  REQUIRE_SPCTL=0 \
  bash "$SCRIPT_DIR/package-dmg-from-xcarchive.sh"

  retry_on_timestamp codesign --force --sign "$SIGNING_IDENTITY" --timestamp "$dmg_path"
  codesign --verify --verbose=2 "$dmg_path"

  notarize_dmg "$dmg_path"
  staple_dmg "$dmg_path"
  xcrun stapler validate "$dmg_path"
  spctl -a -t open --context context:primary-signature -vv "$dmg_path"

  built_dmgs+=("$dmg_path")
  last_app_path="$app_path"
done

if [[ "$PUBLISH_GITHUB_RELEASE" == "1" ]]; then
  if gh release view "$RELEASE_TAG" --repo "$APP_REPO_SLUG" >/dev/null 2>&1; then
    gh release edit "$RELEASE_TAG" \
      --repo "$APP_REPO_SLUG" \
      --title "$RELEASE_TITLE"
  else
    gh release create "$RELEASE_TAG" \
      --repo "$APP_REPO_SLUG" \
      --title "$RELEASE_TITLE" \
      --notes ""
  fi

  gh release upload "$RELEASE_TAG" "${built_dmgs[@]}" \
    --repo "$APP_REPO_SLUG" \
    --clobber
  update_release_checksums "${built_dmgs[@]}"
fi

# The cask references one download per architecture, so update it only when both
# DMGs exist. Files already on disk count even if the current run built only one,
# which allows partial retries without creating a cask that contains a 404 URL.
DMG_ARM64_PATH="$ARTIFACTS_PATH/${DMG_BASENAME}-arm64.dmg"
DMG_AMD64_PATH="$ARTIFACTS_PATH/${DMG_BASENAME}-amd64.dmg"

if [[ "${SYNC_HOMEBREW_CASK:-1}" == "1" ]]; then
  if [[ -f "$DMG_ARM64_PATH" && -f "$DMG_AMD64_PATH" ]]; then
    APP_PATH="$last_app_path" \
    DMG_ARM64_PATH="$DMG_ARM64_PATH" \
    DMG_AMD64_PATH="$DMG_AMD64_PATH" \
    RELEASE_TAG="$RELEASE_TAG" \
    TAP_REPO_PATH="${TAP_REPO_PATH:-$HOME/proj/homebrew-cask}" \
    bash "$SCRIPT_DIR/sync-homebrew-cask.sh"
  else
    SYNC_HOMEBREW_CASK=0
    echo "Skipping the Homebrew cask: it needs a DMG for both architectures" >&2
    echo "  arm64: $DMG_ARM64_PATH" >&2
    echo "  amd64: $DMG_AMD64_PATH" >&2
  fi
fi

echo "Release complete"
echo "Marketing version: $MARKETING_VERSION"
echo "Build number: $CURRENT_PROJECT_VERSION"
echo "Architectures: $RELEASE_ARCHS"
for dmg in "${built_dmgs[@]}"; do
  echo "DMG: $dmg"
done
if [[ "$PUBLISH_GITHUB_RELEASE" == "1" ]]; then
  echo "GitHub release: $APP_REPO_SLUG $RELEASE_TAG"
fi
if [[ "${SYNC_HOMEBREW_CASK:-1}" == "1" ]]; then
  echo "Homebrew cask: ${TAP_CASK_PATH:-${TAP_REPO_PATH:-$HOME/proj/homebrew-cask}/Casks/s/server-box.rb}"
fi
