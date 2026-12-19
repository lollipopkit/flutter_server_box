#!/usr/bin/env python3
"""Which tests a pull request runs, and how the Dart ones are sharded.

    plan_tests.py dart  [--changed FILE] [--timings FILE]
    plan_tests.py rust  [--changed FILE]
    plan_tests.py timings [--base FILE] REPORT... > timings.json

`--changed` is the `changes` job's list for the job, already filtered, one
path per line (`gone:<path>` for one the pull request removes); without it, or
with `-`, everything runs, as on main.

A path decides what runs as follows, and one it cannot place runs everything:

- Dart: a test runs when its own import closure (the file and what it imports
  under `lib/` and `test/`) holds a changed Dart file, when it loads `sbm_ffi`
  and Rust changed, or when the closure names a changed non-Dart path in a
  string literal (the fixtures, schemas and plists tests read).
  `test/flutter_test_config.dart` imports the whole app and is not followed;
  a change to it or to what it imports itself runs everything. Compile errors
  are `flutter analyze`'s.
- Rust: the workspace package a path is in, whose path dependency it is in or
  whose sources name it, and every workspace package that depends on those.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# Seconds `flutter test` spends compiling one file before running it: its
# compiler is a queue, so this is paid once per file whatever the file holds.
COMPILE_SECONDS = 1.5
# Estimated work per shard; a shard costs ~3 minutes of setup before it runs.
SHARD_SECONDS = 240
MAX_SHARDS = 4

TEST_CONFIG = "test/flutter_test_config.dart"
# Architectural guardrail tests scan `lib/` as a whole rather than importing
# every feature file, so any `lib/*.dart` change must run them.
ARCH_GUARD_PREFIX = "test/unit/arch/"
DART_ALL = re.compile(
    r"^(\.github/|pubspec\.(yaml|lock)$|analysis_options\.yaml$|l10n\.yaml$|build\.yaml$|scripts/ci/)"
)
NATIVE = re.compile(r"^(crates/|third_party/|native/tailscale/|hook/|Cargo\.(toml|lock)$)")
# What a test does to call into sbm_ffi or serverbox_tsnet: one that only names
# its types runs none of it.
LOADS_NATIVE = re.compile(r"RustLib\.init|ExternalLibrary\.open|TailscaleNativeBindings")
SUBMODULE = re.compile(r"^packages/[^/]+")
# Tests read UI text from the localization, so new or reworded text breaks
# none of them, and a key removed or retyped fails `flutter analyze`: only a
# test that imports one locale itself, or reads the files, is asked.
L10N = re.compile(r"^lib/(l10n|generated/l10n)/")
RUST_ALL = re.compile(
    r"^(\.github/|Cargo\.(toml|lock)$|\.cargo/|\.config/|rust-toolchain(\.toml)?$|scripts/ci/)"
)
# Matched by the shared filter, read by no cargo build.
RUST_IGNORED = re.compile(r"^pubspec\.(yaml|lock)$")
# Standalone plugin crates: their own CI step builds and tests them; in the
# workspace only the tests reading the bundled `.fsba`/manifests see them.
PLUGIN_SOURCES = re.compile(r"^(plugins/|scripts/plugin-dev\.py$)")
PLUGIN_READERS = {"sbm_app_runtime", "server_box_monitor"}
# What has doctests: every library kind but the C ones.
DOC_KINDS = {"lib", "rlib", "dylib", "proc-macro"}

DIRECTIVE = re.compile(r"^\s*(?:import|export|part)\s+([^;]+);", re.M)
QUOTED = re.compile(r"""['"]([^'"]+\.dart)['"]""")


def git_files(*pathspecs: str) -> list[str]:
    out = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", *pathspecs],
        cwd=ROOT,
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return sorted(set(out.split()))


def changed_paths(changed: str | None) -> list[str] | None:
    """The changed paths, or None for everything. A path removed or renamed
    away is listed once more as `gone:`; only that entry is kept."""
    if not changed or changed == "-":
        return None
    lines = [l.strip() for l in Path(changed).read_text().splitlines() if l.strip()]
    gone = {l.removeprefix("gone:") for l in lines if l.startswith("gone:")}
    return [l for l in lines if l.startswith("gone:") or l not in gone]


def names(text: str, path: str) -> bool:
    """Whether [text] names [path] or a directory of it in a literal (`'a/b`,
    `"../a/b/c"`); a top-level directory only as the whole literal (`'store'`),
    since `'lib/` or `'ios/` begins any number of unrelated ones."""
    patterns = []
    if "/" in path:
        patterns.append(r"""['"]""" + re.escape(path.split("/", 1)[0]) + r"""['"]""")
    while True:
        patterns.append(r"""['"/]""" + re.escape(path) + r"""['"/]""")
        if path.count("/") < 2:
            break
        path = path.rsplit("/", 1)[0]
    return any(re.search(p, text) for p in patterns)


def under(path: str, directory: str) -> bool:
    return path == directory or path.startswith(directory.rstrip("/") + "/")


# --- Dart -------------------------------------------------------------------


def dart_imports(path: str, text: str) -> set[str]:
    deps = set()
    base = Path(path).parent
    for directive in DIRECTIVE.findall(text):
        for target in QUOTED.findall(directive):
            if target.startswith("package:server_box/"):
                deps.add("lib/" + target.removeprefix("package:server_box/"))
            elif not target.startswith(("package:", "dart:")):
                deps.add(_normalize((base / target).as_posix()))
    return deps


def _normalize(path: str) -> str:
    parts: list[str] = []
    for p in path.split("/"):
        if p == "..":
            parts.pop()
        elif p not in ("", "."):
            parts.append(p)
    return "/".join(parts)


def dart_packages(directory: str) -> set[str]:
    """The packages the app takes by path from [directory] (a submodule):
    read from `pubspec.yaml`, so the planner needs no submodule checked out."""
    pubspec = (ROOT / "pubspec.yaml").read_text()
    return {
        name for name, path in re.findall(r"^\s+([\w]+):\s*\n\s+path:\s*(\S+)", pubspec, re.M)
        if under(path, directory)
    }


def plan_dart(changed: str | None, timings_file: str | None) -> dict:
    tests = [
        t for t in git_files("test/*_test.dart")
        if not t.startswith("test/e2e/")
    ]
    selected, reason = select_dart(tests, changed_paths(changed))
    timings = {}
    if timings_file and Path(timings_file).exists():
        timings = json.loads(Path(timings_file).read_text())
    return {"reason": reason, "count": len(selected), "shards": shard(selected, timings)}


def select_dart(tests: list[str], changed: list[str] | None) -> tuple[list[str], str]:
    if changed is None:
        return tests, "not a pull request"
    sources = {f: (ROOT / f).read_text(errors="replace") for f in git_files("lib/*.dart", "test/*.dart")}
    graph = {f: dart_imports(f, text) for f, text in sources.items()}
    # What runs before every test file.
    everywhere = {TEST_CONFIG} | graph.get(TEST_CONFIG, set())
    for path in changed:
        if DART_ALL.search(path.removeprefix("gone:")) or path in everywhere:
            return tests, f"{path} changes every test"

    native = {f for f, text in sources.items() if f.startswith("test/") and LOADS_NATIVE.search(text)}
    touched: set[str] = set()
    for path in changed:
        if path.startswith("gone:"):
            path = path.removeprefix("gone:")
            # Deleting a `lib/*.dart` file can still invalidate architectural
            # allowlists (staleness checks), so run arch guard tests.
            if path.startswith("lib/") and path.endswith(".dart"):
                touched |= {
                    t for t in tests if t.startswith(ARCH_GUARD_PREFIX)
                }
            # Whatever imported a removed Dart file changed with it.
            if path.endswith(".dart"):
                continue
        if L10N.search(path):
            touched |= {
                f for f, text in sources.items()
                if f.startswith("test/") and (path in graph[f] or names(text, path))
            }
        elif path.endswith(".dart"):
            if path not in sources:
                return tests, f"{path} not in tracked sources"
            touched.add(path)
            if path.startswith("lib/"):
                touched |= {
                    t for t in tests if t.startswith(ARCH_GUARD_PREFIX)
                }
        elif NATIVE.search(path):
            touched |= native
        elif m := SUBMODULE.search(path):
            # A Dart package the app takes, a crate of the workspace, or
            # neither (the panel's `packages/webui`).
            if dart := dart_packages(m[0]):
                touched |= {f for f, text in sources.items() if re.search(
                    r"""['"]package:(""" + "|".join(map(re.escape, dart)) + r""")/""", text)}
            elif m[0] in (ROOT / "Cargo.toml").read_text():
                touched |= native
        else:
            naming = {f for f, text in sources.items() if names(text, path)}
            if not naming:
                return tests, f"nothing names {path}"
            touched |= naming

    selected = []
    for test in tests:
        seen, stack = set(), [test]
        while stack:
            f = stack.pop()
            if f in seen:
                continue
            seen.add(f)
            if f in touched:
                selected.append(test)
                break
            stack.extend(graph.get(f, ()))
    return selected, f"{len(changed)} changed paths"


def shard(files: list[str], timings: dict[str, float]) -> list[dict]:
    """Longest first, each onto the lightest shard."""
    if not files:
        return []
    known = sorted(timings.values())
    default = known[len(known) // 2] if known else 1.0
    cost = {f: COMPILE_SECONDS + timings.get(f, default) for f in files}
    n = max(1, min(MAX_SHARDS, math.ceil(sum(cost.values()) / SHARD_SECONDS)))
    shards = [{"index": i, "files": [], "seconds": 0.0} for i in range(n)]
    for f in sorted(files, key=lambda f: (-cost[f], f)):
        s = min(shards, key=lambda s: (s["seconds"], s["index"]))
        s["files"].append(f)
        s["seconds"] += cost[f]
    for s in shards:
        s["files"] = " ".join(sorted(s["files"]))
        s["seconds"] = round(s["seconds"])
        s["name"] = f"{s['index'] + 1}/{n}"
    return shards


# --- Rust -------------------------------------------------------------------


def plan_rust(changed_file: str | None) -> dict:
    meta = json.loads(subprocess.run(
        ["cargo", "metadata", "--no-deps", "--format-version", "1"],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout)
    root = Path(meta["workspace_root"])
    members = {}
    for p in meta["packages"]:
        if p["id"] not in meta["workspace_members"]:
            continue
        members[p["name"]] = {
            "dir": Path(p["manifest_path"]).parent.relative_to(root).as_posix(),
            "deps": {d["name"] for d in p["dependencies"]},
            "paths": [Path(d["path"]).relative_to(root).as_posix() for d in p["dependencies"] if d.get("path")],
            "doc": any(DOC_KINDS & set(t["kind"]) for t in p["targets"]),
        }
    everything = sorted(members)
    changed = changed_paths(changed_file)
    if changed is None:
        return rust_result("not a pull request", members, everything)

    manifest = (ROOT / "Cargo.toml").read_text()
    sources: dict[str, str] | None = None
    hit: set[str] = set()
    for path in changed:
        path = path.removeprefix("gone:")
        if RUST_IGNORED.search(path):
            continue
        if RUST_ALL.search(path):
            return rust_result(f"{path} changes every package", members, everything)
        if PLUGIN_SOURCES.search(path):
            hit |= PLUGIN_READERS & members.keys()
            continue
        owners = {
            n for n, m in members.items()
            if under(path, m["dir"]) or under(m["dir"], path)
            or any(under(path, p) or under(p, path) for p in m["paths"])
        }
        if sources is None:
            sources = rust_sources(members)
        # A file read from outside its crate: fixtures, the app's clients.
        owners |= {n for n, text in sources.items() if names(text, path)}
        if owners:
            hit |= owners
        elif SUBMODULE.search(path) and SUBMODULE.search(path)[0] not in manifest:
            continue  # no member builds it: a Dart or npm package, fl_tty's own crate
        else:
            return rust_result(f"no package holds {path}", members, everything)

    # Every workspace package that depends on one hit, however indirectly.
    grew = True
    while grew:
        more = {n for n, m in members.items() if m["deps"] & hit} - hit
        hit |= more
        grew = bool(more)
    return rust_result(f"{len(changed)} changed paths", members, sorted(hit))


def rust_sources(members: dict) -> dict[str, str]:
    """Each member's Rust sources, as one text."""
    return {
        name: "\n".join(
            p.read_text(errors="replace")
            for p in (ROOT / m["dir"]).rglob("*.rs") if "target" not in p.parts
        )
        for name, m in members.items()
    }


def rust_result(reason: str, members: dict, packages: list[str]) -> dict:
    """`doc`: whether any of them has doctests."""
    return {"reason": reason, "packages": packages, "doc": any(members[p]["doc"] for p in packages)}


# --- Timings ----------------------------------------------------------------


def merge_timings(reports: list[str], base: str | None) -> dict[str, float]:
    """Seconds each file ran for, after it was compiled and loaded, from
    `flutter test --file-reporter json:` reports, over [base]'s; only files
    that still exist are kept."""
    out: dict[str, float] = json.loads(Path(base).read_text()) if base else {}
    for report in reports:
        suites, loaded, last, tests = {}, {}, {}, {}
        for line in Path(report).read_text().splitlines():
            try:
                e = json.loads(line)
            except ValueError:
                continue
            kind = e.get("type")
            if kind == "suite":
                path = e["suite"]["path"]
                suites[e["suite"]["id"]] = path[path.index("/test/") + 1:] if path.startswith("/") else path
            elif kind == "testStart":
                t = e["test"]
                tests[t["id"]] = (t["suiteID"], t["name"].startswith("loading "))
            elif kind == "testDone" and e["testID"] in tests:
                suite, loading = tests[e["testID"]]
                if loading:
                    loaded[suite] = e["time"]
                else:
                    last[suite] = max(last.get(suite, 0), e["time"])
        for suite, path in suites.items():
            if suite in loaded:
                out[path] = round(max(0, last.get(suite, loaded[suite]) - loaded[suite]) / 1000, 2)
    exists = set(git_files("test/*_test.dart"))
    return dict(sorted((f, t) for f, t in out.items() if f in exists))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    dart = sub.add_parser("dart")
    dart.add_argument("--changed")
    dart.add_argument("--timings")
    sub.add_parser("rust").add_argument("--changed")
    timings = sub.add_parser("timings")
    timings.add_argument("--base")
    timings.add_argument("reports", nargs="+")
    args = parser.parse_args()
    if args.command == "dart":
        result = plan_dart(args.changed, args.timings)
    elif args.command == "rust":
        result = plan_rust(args.changed)
    else:
        result = merge_timings(args.reports, args.base)
    json.dump(result, sys.stdout, separators=(",", ":"))
    print()


if __name__ == "__main__":
    main()
