#!/usr/bin/env python3
"""Comment ban with a ratchet.

Source code in this repo carries no comments. Decisions live in docs/adr/,
known shortcuts live in GitHub issues. Files that still hold comments are
listed in scripts/comment-baseline.json with the number of comment lines
they may keep; that number may only go down.

    python3 scripts/comment_ratchet.py            check (CI, pre-commit)
    python3 scripts/comment_ratchet.py --update   lower the baseline to today's counts
    python3 scripts/comment_ratchet.py --list [PATH ...]   print every comment
    python3 scripts/comment_ratchet.py --stats    lines that deleting every comment would shed
    python3 scripts/comment_ratchet.py --strip PATH ...   delete every comment in those files
"""

import argparse
import ast
import io
import json
import subprocess
import sys
import tokenize
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "scripts" / "comment-baseline.json"
SCOPE = ("app/",)
C_LIKE = {".swift", ".metal", ".h", ".m", ".c", ".cpp"}
PYTHON = {".py"}
SELF = "scripts/comment_ratchet.py"


def source_files(paths=None):
    if paths:
        candidates = [str(Path(p).resolve().relative_to(ROOT)) for p in paths]
    else:
        listed = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", *SCOPE],
            cwd=ROOT, capture_output=True, text=True, check=True,
        ).stdout.split()
        candidates = sorted(set(listed))
    for rel in candidates:
        path = ROOT / rel
        if rel == SELF or not path.is_file():
            continue
        if path.suffix in C_LIKE | PYTHON:
            yield rel


class CLikeScanner:
    def __init__(self, text, swift):
        self.s = text
        self.i = 0
        self.swift = swift
        self.comments = []

    def peek(self, k=0):
        j = self.i + k
        return self.s[j] if j < len(self.s) else ""

    def line_of(self, index):
        return self.s.count("\n", 0, index) + 1

    def scan(self):
        self.code(stop=None)
        return self.comments

    def code(self, stop):
        depth = 0
        while self.i < len(self.s):
            c = self.peek()
            if c == "/" and self.peek(1) == "/":
                start = self.i
                end = self.s.find("\n", start)
                end = len(self.s) if end == -1 else end
                self.comments.append((self.line_of(start), self.line_of(start), self.s[start:end]))
                self.i = end
            elif c == "/" and self.peek(1) == "*":
                self.block_comment()
            elif c == '"' or (self.swift and c == "#" and self.raw_string_ahead()):
                self.string()
            elif c == "'" and not self.swift:
                self.char_literal()
            elif stop and c == "(":
                depth += 1
                self.i += 1
            elif stop and c == ")":
                if depth == 0:
                    self.i += 1
                    return
                depth -= 1
                self.i += 1
            else:
                self.i += 1

    def block_comment(self):
        start = self.i
        self.i += 2
        nesting = 1
        while self.i < len(self.s) and nesting:
            if self.swift and self.s.startswith("/*", self.i):
                nesting += 1
                self.i += 2
            elif self.s.startswith("*/", self.i):
                nesting -= 1
                self.i += 2
            else:
                self.i += 1
        self.comments.append((self.line_of(start), self.line_of(self.i - 1), self.s[start:self.i]))

    def raw_string_ahead(self):
        j = self.i
        while j < len(self.s) and self.s[j] == "#":
            j += 1
        return j < len(self.s) and self.s[j] == '"'

    def string(self):
        hashes = 0
        while self.peek() == "#":
            hashes += 1
            self.i += 1
        multiline = self.s.startswith('"""', self.i)
        self.i += 3 if multiline else 1
        closer = ('"""' if multiline else '"') + "#" * hashes
        escape = "\\" + "#" * hashes
        while self.i < len(self.s):
            if self.s.startswith(escape, self.i):
                self.i += len(escape)
                if self.swift and self.peek() == "(":
                    self.i += 1
                    self.code(stop=True)
                else:
                    self.i += 1
            elif self.s.startswith(closer, self.i):
                self.i += len(closer)
                return
            elif not multiline and self.peek() == "\n":
                return
            else:
                self.i += 1

    def char_literal(self):
        self.i += 1
        while self.i < len(self.s) and self.peek() not in "'\n":
            self.i += 2 if self.peek() == "\\" else 1
        self.i += 1


def python_comments(text):
    found = []
    for tok in tokenize.generate_tokens(io.StringIO(text).readline):
        if tok.type == tokenize.COMMENT and not (tok.start[0] == 1 and tok.string.startswith("#!")):
            found.append((tok.start[0], tok.start[0], tok.string))
    try:
        tree = ast.parse(text)
    except SyntaxError:
        return found
    for node in ast.walk(tree):
        if isinstance(node, (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
            body = node.body
            if body and isinstance(body[0], ast.Expr) and isinstance(getattr(body[0], "value", None), ast.Constant) \
                    and isinstance(body[0].value.value, str):
                doc = body[0]
                found.append((doc.lineno, doc.end_lineno, ast.get_source_segment(text, doc) or ""))
    return sorted(found)


def comments_in(rel):
    text = (ROOT / rel).read_text(encoding="utf-8")
    suffix = Path(rel).suffix
    if suffix in PYTHON:
        return python_comments(text), text
    return CLikeScanner(text, swift=suffix == ".swift").scan(), text


def comment_lines(rel):
    comments, text = comments_in(rel)
    lines = text.split("\n")
    own, shared = set(), set()
    for first, last, _ in comments:
        for n in range(first, last + 1):
            (own if n != first else shared).add(n)
        if last == first:
            shared.add(first)
    whole = set(own)
    for n in shared:
        line = lines[n - 1].strip()
        if line.startswith(("//", "/*", "#")) or n in own:
            whole.add(n)
    trailing = {n for n in shared if n not in whole}
    return whole, trailing


def counts():
    return {rel: len(whole) + len(trailing)
            for rel in source_files()
            for whole, trailing in [comment_lines(rel)]
            if whole or trailing}


def load_baseline():
    if not BASELINE.exists():
        return {}
    return json.loads(BASELINE.read_text())


def write_baseline(data):
    BASELINE.write_text(json.dumps(dict(sorted(data.items())), indent=2) + "\n")


def check():
    baseline, now = load_baseline(), counts()
    worse = [(f, n, baseline.get(f, 0)) for f, n in now.items() if n > baseline.get(f, 0)]
    better = [(f, baseline[f], now.get(f, 0)) for f in baseline if now.get(f, 0) < baseline[f]]
    for f, n, allowed in sorted(worse):
        first = next(iter(sorted(comment_lines(f)[0] | comment_lines(f)[1])), 1)
        print(f"{f}:{first}: error: {n} comment lines, baseline allows {allowed}. "
              f"Comments are banned: move decisions to docs/adr/, shortcuts to an issue, delete the rest.")
    for f, was, n in sorted(better):
        print(f"note: {f} is down to {n} comment lines from {was}; run `python3 {SELF} --update` to lock it in.")
    total = sum(now.values())
    print(f"comment ratchet: {total} comment lines left in {len(now)} files "
          f"(baseline {sum(baseline.values())}).")
    return 1 if worse else 0


def update():
    baseline, now = load_baseline(), counts()
    raised = {f: n for f, n in now.items() if n > baseline.get(f, 0)}
    if raised:
        for f, n in sorted(raised.items()):
            print(f"refusing: {f} would rise to {n} from {baseline.get(f, 0)}")
        return 1
    write_baseline({f: n for f, n in now.items() if n})
    print(f"baseline lowered to {sum(now.values())} comment lines in {len(now)} files.")
    return 0


def list_comments(paths):
    for rel in source_files(paths or None):
        for first, last, body in comments_in(rel)[0]:
            span = f"{first}" if first == last else f"{first}-{last}"
            print(f"{rel}:{span}: {body}")


def strip(rel, keep=lambda first, last, body: False):
    comments, text = comments_in(rel)
    lines = text.split("\n")
    removed = set()
    for first, last, body in comments:
        if keep(first, last, body):
            continue
        head = lines[first - 1].split(body.split("\n")[0], 1)[0]
        tail = lines[last - 1].rsplit(body.split("\n")[-1], 1)[-1]
        if head.strip() or tail.strip():
            if first != last:
                raise SystemExit(f"{rel}:{first}: block comment shares lines with code; remove it by hand")
            lines[first - 1] = (head.rstrip() + (" " + tail.lstrip() if tail.strip() else "")).rstrip()
            continue
        removed.update(range(first, last + 1))
    out = []
    gap = False
    for n, line in enumerate(lines, 1):
        if n in removed:
            gap = True
            continue
        blank = not line.strip()
        if gap and blank and (not out or not out[-1].strip() or out[-1].rstrip().endswith(("{", "(", "["))):
            continue
        if gap and line.strip().startswith(("}", ")", "]")) and out and not out[-1].strip():
            out.pop()
        out.append(line)
        gap = False
    while out and not out[0].strip():
        out.pop(0)
    (ROOT / rel).write_text("\n".join(out), encoding="utf-8")


def stats():
    whole_total = trailing_total = blank_total = 0
    for rel in source_files():
        whole, trailing = comment_lines(rel)
        lines = (ROOT / rel).read_text(encoding="utf-8").split("\n")
        kept = [l for i, l in enumerate(lines, 1) if i not in whole]
        blanks = sum(1 for a, b in zip(kept, kept[1:]) if not a.strip() and not b.strip())
        orphan = sum(1 for a, b in zip(lines, lines[1:]) if not a.strip() and not b.strip())
        whole_total += len(whole)
        trailing_total += len(trailing)
        blank_total += max(blanks - orphan, 0)
    print(f"whole comment lines: {whole_total}")
    print(f"trailing comments (line stays): {trailing_total}")
    print(f"blank lines left doubled after deletion: {blank_total}")
    print(f"lines shed: {whole_total + blank_total}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--update", action="store_true")
    parser.add_argument("--list", nargs="*")
    parser.add_argument("--stats", action="store_true")
    parser.add_argument("--strip", nargs="+")
    args = parser.parse_args()
    if args.strip:
        for rel in source_files(args.strip):
            strip(rel)
        return 0
    if args.list is not None:
        list_comments(args.list)
        return 0
    if args.stats:
        stats()
        return 0
    return update() if args.update else check()


if __name__ == "__main__":
    sys.exit(main())
