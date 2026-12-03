#!/usr/bin/env python3
"""Audit ServerBox i18n files against lib/l10n/glossary.json.

Checks:
  1. Missing keys (compared to English template)
  2. Extra/stale keys not present in English template
  3. Placeholder consistency ({name} placeholders)
  4. Untranslated English strings (identical to English outside glossary allowlist)
  5. Proper-noun preservation (strict_proper_nouns from glossary.json)
  6. English-sentence leakage in non-Latin locales

Usage:
  python3 scripts/check-l10n.py                  # audit Flutter ARB + Monitor i18n
  python3 scripts/check-l10n.py --app-only       # Flutter ARB only
  python3 scripts/check-l10n.py --monitor-only   # Monitor frontend only
  python3 scripts/check-l10n.py --dump LOCALE    # print all issues for a locale as JSON
"""

import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLOSSARY_PATH = os.path.join(ROOT, "lib", "l10n", "glossary.json")
ARB_DIR = os.path.join(ROOT, "lib", "l10n")
MONITOR_I18N_DIR = os.path.join(ROOT, "monitor", "frontend", "src", "i18n")

NON_LATIN_LOCALES = {"zh", "zh_tw", "zh-CN", "zh-TW", "ja", "ko", "ru", "uk", "fa"}
ENGLISH_STOPWORDS = {
    "the", "and", "for", "with", "from", "that", "this", "not", "are", "was",
    "have", "will", "can", "your", "you", "into", "only", "when", "all",
    "does", "did", "been", "has", "without", "before", "after", "between",
    "about", "because", "should", "could", "would", "please", "click",
    "select", "enter", "cannot", "failed", "unable", "already", "still",
    "instead", "above", "below",
}

PLACEHOLDER_RE = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)(?:,|\})")


def load_glossary():
    with open(GLOSSARY_PATH, encoding="utf-8") as f:
        return json.load(f)


def extract_placeholders(text):
    """Extract ICU/typesafe-i18n placeholder names (ignoring ICU plural branch words)."""
    names = set()
    # Skip nested ICU plural/select bodies' literal text; capture top-level {name} and {name, ...}
    depth = 0
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "{":
            if depth == 0:
                m = re.match(r"\{([A-Za-z_][A-Za-z0-9_]*)(?::[^}]*)?(?:,|\})", text[i:])
                if m:
                    names.add(m.group(1))
            depth += 1
        elif ch == "}":
            depth = max(0, depth - 1)
        i += 1
    return names


def is_allowed_verbatim(key, val, loc, domain, glossary):
    if key in glossary["verbatim_keys"].get(domain, []):
        return True
    if val in glossary["verbatim_values"]:
        return True
    # Normalize monitor locale names (zh-CN -> zh, zh-TW -> zh_tw)
    norm_loc = {"zh-CN": "zh", "zh-TW": "zh_tw"}.get(loc, loc)
    if val in glossary["locale_cognates"].get(norm_loc, []):
        return True
    # Pure punctuation / numbers / placeholders / technical patterns (e.g. "0 B", "{a}/{b}")
    stripped = re.sub(r"\{[^}]+\}", "", val)
    stripped = re.sub(r"[\d\s\W_]+", "", stripped)
    if not stripped:
        return True
    # Purely composed of proper nouns / technical terms + punctuation/placeholders
    rem = re.sub(r"\{[^}]+\}", " ", val)
    terms = glossary["strict_proper_nouns"] + glossary.get("technical_terms", [])
    for noun in sorted(terms, key=len, reverse=True):
        rem = re.sub(r"(?<![A-Za-z0-9])" + re.escape(noun) + r"(?![A-Za-z0-9])", " ", rem)
    rem = re.sub(r"[\d\s\W_]+", "", rem)
    if not rem:
        return True
    return False


def check_proper_nouns(key, en_val, loc_val, loc, glossary):
    norm_loc = {"zh-CN": "zh", "zh-TW": "zh_tw"}.get(loc, loc)
    exempt = set(glossary.get("proper_noun_exceptions", {}).get(norm_loc, {}).get(key, []))
    missing = []
    for noun in glossary["strict_proper_nouns"]:
        if noun in exempt:
            continue
        if re.search(r"(?<![A-Za-z0-9])" + re.escape(noun) + r"(?![A-Za-z0-9])", en_val):
            if noun not in loc_val:
                missing.append(noun)
    return missing


def check_english_leak(loc, val, glossary):
    if loc not in NON_LATIN_LOCALES:
        return []
    cleaned = re.sub(r"\{[^}]+\}|https?://\S+|`[^`]+`", " ", val)
    terms = glossary["strict_proper_nouns"] + glossary.get("technical_terms", [])
    for noun in sorted(terms, key=len, reverse=True):
        cleaned = re.sub(r"(?<![A-Za-z0-9])" + re.escape(noun) + r"(?![A-Za-z0-9])", " ", cleaned)
    words = [w.lower() for w in re.findall(r"\b[A-Za-z]{2,}\b", cleaned)]
    hits = [w for w in words if w in ENGLISH_STOPWORDS]
    return hits if len(hits) >= 2 else []


def audit_arb(glossary):
    with open(os.path.join(ARB_DIR, "app_en.arb"), encoding="utf-8") as f:
        en = {k: v for k, v in json.load(f).items() if not k.startswith("@")}

    report = {}
    for path in sorted(glob.glob(os.path.join(ARB_DIR, "app_*.arb"))):
        loc = os.path.basename(path)[4:-4]
        if loc == "en":
            continue
        with open(path, encoding="utf-8") as f:
            data = {k: v for k, v in json.load(f).items() if not k.startswith("@")}

        issues = {
            "missing": [],
            "extra": [],
            "untranslated": [],
            "placeholder_mismatch": [],
            "proper_noun_drift": [],
            "english_leak": [],
        }

        for k, ev in en.items():
            if k not in data:
                issues["missing"].append({"key": k, "en": ev})
                continue
            dv = data[k]
            if not isinstance(dv, str) or not isinstance(ev, str):
                continue

            en_ph = extract_placeholders(ev)
            dv_ph = extract_placeholders(dv)
            if en_ph != dv_ph:
                issues["placeholder_mismatch"].append({
                    "key": k,
                    "en_placeholders": sorted(en_ph),
                    "loc_placeholders": sorted(dv_ph),
                })

            if dv == ev and not is_allowed_verbatim(k, ev, loc, "app", glossary):
                issues["untranslated"].append({"key": k, "en": ev})

            pn = check_proper_nouns(k, ev, dv, loc, glossary)
            if pn:
                issues["proper_noun_drift"].append({
                    "key": k,
                    "missing_nouns": pn,
                    "en": ev,
                    "val": dv,
                })

            leak = check_english_leak(loc, dv, glossary)
            if leak and dv != ev:
                issues["english_leak"].append({
                    "key": k,
                    "words": leak,
                    "val": dv,
                })

        for k in data:
            if k not in en:
                issues["extra"].append(k)

        report[loc] = issues
    return report


def parse_monitor_ts(path):
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    stack = []
    out = {}
    i = 0
    n = len(lines)
    while i < n:
        s = lines[i].strip()
        m_open = re.match(r"^([A-Za-z0-9_]+):\s*\{$", s)
        if m_open:
            stack.append(m_open.group(1))
            i += 1
            continue
        if s.startswith("}"):
            if stack:
                stack.pop()
            i += 1
            continue
        m_kv = re.match(r"^([A-Za-z0-9_]+):\s*([\"'])(.*)\2,?\s*$", s)
        if m_kv:
            key = ".".join(stack + [m_kv.group(1)])
            out[key] = m_kv.group(3)
            i += 1
            continue
        # Handle two-line `key:\n  'value',` entries
        m_key_only = re.match(r"^([A-Za-z0-9_]+):\s*$", s)
        if m_key_only and i + 1 < n:
            nxt = lines[i + 1].strip()
            m_val = re.match(r"^([\"'])(.*)\1,?\s*$", nxt)
            if m_val:
                key = ".".join(stack + [m_key_only.group(1)])
                out[key] = m_val.group(2)
                i += 2
                continue
        i += 1
    return out


def audit_monitor(glossary):
    en_path = os.path.join(MONITOR_I18N_DIR, "en", "index.ts")
    if not os.path.exists(en_path):
        return {}
    en = parse_monitor_ts(en_path)
    report = {}
    for path in sorted(glob.glob(os.path.join(MONITOR_I18N_DIR, "*", "index.ts"))):
        loc = os.path.basename(os.path.dirname(path))
        if loc == "en":
            continue
        data = parse_monitor_ts(path)
        issues = {
            "missing": [],
            "extra": [],
            "untranslated": [],
            "placeholder_mismatch": [],
            "proper_noun_drift": [],
            "english_leak": [],
        }
        for k, ev in en.items():
            if k not in data:
                issues["missing"].append({"key": k, "en": ev})
                continue
            dv = data[k]
            en_ph = extract_placeholders(ev)
            dv_ph = extract_placeholders(dv)
            if en_ph != dv_ph:
                issues["placeholder_mismatch"].append({
                    "key": k,
                    "en_placeholders": sorted(en_ph),
                    "loc_placeholders": sorted(dv_ph),
                })
            if dv == ev and not is_allowed_verbatim(k, ev, loc, "monitor", glossary):
                issues["untranslated"].append({"key": k, "en": ev})
            pn = check_proper_nouns(k, ev, dv, loc, glossary)
            if pn:
                issues["proper_noun_drift"].append({
                    "key": k,
                    "missing_nouns": pn,
                    "en": ev,
                    "val": dv,
                })
            leak = check_english_leak(loc, dv, glossary)
            if leak and dv != ev:
                issues["english_leak"].append({
                    "key": k,
                    "words": leak,
                    "val": dv,
                })
        for k in data:
            if k not in en:
                issues["extra"].append(k)
        report[loc] = issues
    return report


def print_summary(title, report):
    print(f"=== {title} ===")
    total_issues = 0
    for loc, iss in report.items():
        counts = {k: len(v) for k, v in iss.items()}
        loc_total = sum(counts.values())
        total_issues += loc_total
        print(
            f"  {loc:6s} | miss={counts['missing']:3d} | extra={counts['extra']:2d} "
            f"| untrans={counts['untranslated']:3d} | ph={counts['placeholder_mismatch']:2d} "
            f"| noun={counts['proper_noun_drift']:2d} | leak={counts['english_leak']:2d}"
        )
    print(f"Total {title} issues: {total_issues}\n")
    return total_issues


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-only", action="store_true")
    ap.add_argument("--monitor-only", action="store_true")
    ap.add_argument("--dump", help="Dump full JSON issues for a specific locale (or 'all')")
    ap.add_argument("--domain", choices=["app", "monitor"], default="app")
    args = ap.parse_args()

    glossary = load_glossary()

    if args.dump:
        rep = audit_arb(glossary) if args.domain == "app" else audit_monitor(glossary)
        out = rep if args.dump == "all" else {args.dump: rep.get(args.dump, {})}
        print(json.dumps(out, ensure_ascii=False, indent=2))
        return

    total = 0
    if not args.monitor_only:
        total += print_summary("Flutter ARB (lib/l10n)", audit_arb(glossary))
    if not args.app_only:
        total += print_summary("Monitor Frontend (monitor/frontend/src/i18n)", audit_monitor(glossary))

    sys.exit(1 if total > 0 else 0)


if __name__ == "__main__":
    main()
