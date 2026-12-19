#!/bin/sh
# Builds a first-party Monitor desk app (`monitor/apps/<name>`) via
# `scripts/plugin-dev.py build-desk --docker` using the pinned Node and Rust
# builder images and the committed `monitor/apps/<name>/SIGNATURE` file.
# Set SBM_APP_UNSIGNED=1 to emit an unsigned dev package (rejected by Monitor's
# `check_manifest` for the reserved `serverbox` publisher).
#
#   scripts/build-desk-app.sh <name>          # -> monitor/apps/<name>/target/<publisher>.<name>.fsba
#   scripts/build-desk-app.sh <name> --store  # -> store/desk/<publisher>.<name>.fsba
set -eu

name=${1:?usage: scripts/build-desk-app.sh <name> [--store]}
mode=${2:-}
root=$(cd "$(dirname "$0")/.." && pwd)
app="$root/monitor/apps/$name"
[ -f "$app/manifest.json" ] || { echo "no app at $app" >&2; exit 1; }

case "$mode" in
  "") out_dir="$app/target" ;;
  --store) out_dir="$root/store/desk" ;;
  *) echo "unknown option: $mode (expected --store)" >&2; exit 2 ;;
esac

set -- build-desk --docker --app "$name" --out-dir "$out_dir"
if [ "${SBM_APP_UNSIGNED:-0}" = 1 ]; then
  set -- "$@" --no-signature
fi
python3 "$root/scripts/plugin-dev.py" "$@"

pkg=$(python3 -I -c 'import json, sys; m = json.load(open(sys.argv[1])); print(m["publisher"] + "." + m["name"] + ".fsba")' "$app/manifest.json")
echo "$out_dir/$pkg"
