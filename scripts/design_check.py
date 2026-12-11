#!/usr/bin/env python3
"""Design rules from DESIGN.md that can be found by matching code.

Banned checks allow zero hits. Ratchet checks allow the per-file counts in
scripts/design-baseline.json, which may only go down.

    python3 scripts/design_check.py            check (CI)
    python3 scripts/design_check.py --update   lower the baseline to today's counts
    python3 scripts/design_check.py --list     print every hit
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "scripts" / "design-baseline.json"
SCOPE = "app/"
THEME = "app/Vocab/Theme.swift"

CHECKS = {
    "divider": {
        "rule": "No divider lines between rows or sections; separate with space",
        "pattern": r"\bDivider\(\)",
        "ratchet": False,
    },
    "serif": {
        "rule": "SF Pro only; never serif or custom fonts",
        "pattern": r"\.serif\b|Font\.custom\(|\.font\(\.custom\(",
        "ratchet": False,
    },
    "spinner": {
        "rule": "No spinners; loading is a shimmer, pulse, skeleton or blur",
        "pattern": r"\bProgressView\b",
        "ratchet": True,
    },
    "raw-colour": {
        "rule": "Colours are defined in Theme.swift (dark only, ADR 0026)",
        "pattern": r"\bColor\((red|white|hex):|\bUIColor\((red|white):|\bColor\.red\b|\(\.red\)|\.system(Red|Green|Orange)\b",
        "ratchet": True,
        "skip": {THEME},
    },
    "filled-symbol": {
        "rule": "Outline SF Symbols; .fill only where fill shows state or in a graphic moment",
        "pattern": r'systemName:\s*"[^"]*\.fill"',
        "ratchet": True,
    },
}


def swift_files():
    listed = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", SCOPE],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.split()
    return [f for f in sorted(set(listed)) if f.endswith(".swift") and (ROOT / f).is_file()]


def hits():
    found = {name: {} for name in CHECKS}
    for rel in swift_files():
        lines = (ROOT / rel).read_text(errors="ignore").splitlines()
        for name, check in CHECKS.items():
            if rel in check.get("skip", ()):
                continue
            rx = re.compile(check["pattern"])
            for n, line in enumerate(lines, 1):
                if rx.search(line):
                    found[name].setdefault(rel, []).append((n, line.strip()))
    return found


def load_baseline():
    return json.loads(BASELINE.read_text()) if BASELINE.exists() else {}


def check():
    baseline, found, failed = load_baseline(), hits(), False
    for name, check in CHECKS.items():
        allowed = baseline.get(name, {}) if check["ratchet"] else {}
        for rel, lines in found[name].items():
            if len(lines) > allowed.get(rel, 0):
                failed = True
                n, text = lines[0]
                print(f"{rel}:{n}: error: [{name}] {check['rule']}. "
                      f"{len(lines)} hits, baseline allows {allowed.get(rel, 0)}: {text}")
        for rel, was in allowed.items():
            now = len(found[name].get(rel, []))
            if now < was:
                print(f"note: [{name}] {rel} is down to {now} from {was}; "
                      f"run `python3 scripts/design_check.py --update` to lock it in.")
    if failed:
        print("See DESIGN.md for the rule and its reason.")
        return 1
    total = sum(len(v) for name in CHECKS for v in found[name].values())
    print(f"design check passed ({total} baselined hits).")
    return 0


def update():
    baseline, found = load_baseline(), hits()
    data = {}
    for name, check in CHECKS.items():
        if not check["ratchet"]:
            continue
        counts = {rel: len(v) for rel, v in found[name].items()}
        prior = baseline.get(name)
        if prior is not None:
            raised = {f: n for f, n in counts.items() if n > prior.get(f, 0)}
            if raised:
                for f, n in raised.items():
                    print(f"refusing: [{name}] {f} would rise to {n} from {prior.get(f, 0)}")
                return 1
        data[name] = counts
    BASELINE.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    print("baseline written: " + ", ".join(f"{k} {sum(v.values())}" for k, v in data.items()))
    return 0


def list_hits():
    for name, files in hits().items():
        for rel, lines in files.items():
            for n, text in lines:
                print(f"{rel}:{n}: [{name}] {text}")
    return 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--update", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()
    if args.update:
        return update()
    if args.list:
        return list_hits()
    return check()


if __name__ == "__main__":
    sys.exit(main())
