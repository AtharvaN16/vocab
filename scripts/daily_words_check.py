#!/usr/bin/env python3
"""Rules for app/Vocab/DailyWords.json (ADR 0044).

The list only grows. Users' history is kept by the word itself, so an entry
is never deleted, renamed or moved: a bad word gets "removed": true instead.
Any change raises "version", and words added in a version carry it as "since".

    python3 scripts/daily_words_check.py              compare with HEAD (pre-commit)
    python3 scripts/daily_words_check.py --base REF   compare with another commit (CI: origin/main)
"""

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILE = "app/Vocab/DailyWords.json"


def load(text, where):
    try:
        data = json.loads(text)
    except json.JSONDecodeError as e:
        sys.exit(f"{where}: not valid JSON ({e})")
    return data


def shape(data, where):
    problems = []
    version = data.get("version")
    words = data.get("words")
    if not isinstance(version, int) or version < 1:
        problems.append(f"{where}: version must be a whole number from 1")
        return problems
    if not isinstance(words, list):
        return problems + [f"{where}: words must be a list"]
    seen = set()
    for i, e in enumerate(words):
        word, since = e.get("word"), e.get("since")
        if not isinstance(word, str) or word != word.strip() or not word:
            problems.append(f"{where}: entry {i} has no clean word")
            continue
        if set(e) - {"word", "since", "removed"}:
            problems.append(f"{where}: {word} has unknown keys {sorted(set(e) - {'word', 'since', 'removed'})}")
        if word.lower() in seen:
            problems.append(f"{where}: {word} is listed twice")
        seen.add(word.lower())
        if not isinstance(since, int) or not 1 <= since <= version:
            problems.append(f"{where}: {word} has since={since!r}, must be 1…{version}")
        if "removed" in e and e["removed"] is not True:
            problems.append(f"{where}: {word} has removed={e['removed']!r}; leave it out or set true")
    return problems


def growth(old, new):
    problems = []
    ow, nw = old["words"], new["words"]
    if ow == nw and old["version"] == new["version"]:
        return problems
    if new["version"] <= old["version"]:
        problems.append(f"the list changed, so version must go above {old['version']}")
    if len(nw) < len(ow):
        gone = len(ow) - len(nw)
        problems.append(f"{gone} {'entry was' if gone == 1 else 'entries were'} deleted; mark them \"removed\": true instead")
    for i, (o, n) in enumerate(zip(ow, nw)):
        if o["word"] != n["word"] or o["since"] != n["since"]:
            problems.append(f"entry {i} was {o['word']} (since {o['since']}), now {n['word']} (since {n['since']}); "
                            "only add at the end")
            break
    for n in nw[len(ow):]:
        if n.get("since") != new["version"]:
            problems.append(f"{n.get('word')} is new, so since must be {new['version']}")
    return problems


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="HEAD")
    args = parser.parse_args()
    path = ROOT / FILE
    if not path.exists():
        sys.exit(f"{FILE} is missing")
    new = load(path.read_text(), FILE)
    problems = shape(new, FILE)
    before = subprocess.run(["git", "show", f"{args.base}:{FILE}"], cwd=ROOT, capture_output=True, text=True)
    if before.returncode == 0 and not problems:
        problems += growth(load(before.stdout, f"{args.base}:{FILE}"), new)
    for p in problems:
        print(f"daily words: {p}")
    if problems:
        sys.exit(1)
    print(f"daily words: version {new['version']}, {sum(1 for e in new['words'] if e.get('removed') is not True)} live")


if __name__ == "__main__":
    main()
