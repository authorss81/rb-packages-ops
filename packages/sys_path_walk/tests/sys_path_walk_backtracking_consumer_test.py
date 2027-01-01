#!/usr/bin/env python3
"""External consumer-engine contract tests for sys_path_walk.glob_to_regex.

Runs the emitted expressions through Python's backtracking re engine (3.14+
strict \\A/\\z anchors) and, when available, Go's RE2-compatible regexp engine.
This complements the in-package .rbl tests, which use the bundled linear-time
regex module.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PKG_DIR = Path(__file__).resolve().parent.parent


def rb_emit(pattern: str) -> str:
    escaped = pattern.replace("\\", "\\\\").replace('"', '\\"')
    source = (
        "import sys_path_walk\n"
        f'print(sys_path_walk.glob_to_regex("{escaped}"))\n'
    )
    fd, path = tempfile.mkstemp(prefix=".spw_emit_", suffix=".rbl", dir=PKG_DIR)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(source)
        proc = subprocess.run(
            ["rb", "run", path],
            cwd=PKG_DIR,
            text=True,
            capture_output=True,
            timeout=30,
        )
    finally:
        try:
            os.unlink(path)
        except FileNotFoundError:
            pass
    if proc.returncode != 0:
        raise AssertionError(
            f"glob_to_regex rejected {pattern!r}: {proc.stderr.strip()}"
        )
    return proc.stdout.strip()


def rb_rejects(pattern: str) -> str:
    escaped = pattern.replace("\\", "\\\\").replace('"', '\\"')
    source = (
        "import sys_path_walk\n"
        f'sys_path_walk.glob_to_regex("{escaped}")\n'
    )
    fd, path = tempfile.mkstemp(prefix=".spw_emit_", suffix=".rbl", dir=PKG_DIR)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(source)
        proc = subprocess.run(
            ["rb", "run", path],
            cwd=PKG_DIR,
            text=True,
            capture_output=True,
            timeout=30,
        )
    finally:
        try:
            os.unlink(path)
        except FileNotFoundError:
            pass
    if proc.returncode == 0:
        raise AssertionError(f"glob_to_regex unexpectedly accepted {pattern!r}")
    return proc.stderr + proc.stdout


def check_python_backtracking_engine():
    if sys.version_info < (3, 14):
        raise AssertionError("Python 3.14+ is required for strict \\z anchors")
    allowed = rb_emit("allowed.rb")
    assert allowed == r"\Aallowed\.rb\z", allowed
    assert not allowed.endswith("$")
    assert re.search(allowed, "allowed.rb") is not None
    assert re.search(allowed, "allowed.rb\n") is None, "trailing-newline anchor bypass"
    assert re.search(allowed, "\nallowed.rb") is None
    assert re.search(allowed, "xallowed.rb") is None

    for pattern, good, bad in [
        ("*.rb", "src/main.rb", "src/main.rb\n"),
        ("{allowed.rb,denied.rb}", "denied.rb", "allowed.rb\n"),
        ("src/*/*.rb", "src/a/b.rb", "src/a/b.rb\n"),
        ("src/**/*.rb", "src/a/b/c.rb", "src/a/b/c.rb\n"),
        ("a*b/c*d", "aXXb/cYYd", "aXXb/cYYd\n"),
    ]:
        expression = rb_emit(pattern)
        assert expression.startswith(r"\A") and expression.endswith(r"\z"), expression
        compiled = re.compile(expression)
        assert compiled.search(good) is not None, (pattern, good, expression)
        assert compiled.search(bad) is None, (pattern, bad, expression)

    # Accepted safe-layout expressions must stay bounded on adversarial subjects
    # in a real backtracking engine (Python's re), not just the linear module.
    adversarial_cases = [
        ("*.rb", "a" * 50000),
        ("src/*/*.rb", "src/" + "a" * 20000 + "/" + "b" * 20000 + ".txt"),
        ("src/**/*.rb", "src/" + ("a/" * 4000) + "z"),
        ("src/**/x/y/z.rb", "src/" + ("a/" * 4000) + "b"),
    ]
    for pattern, subject in adversarial_cases:
        expression = rb_emit(pattern)
        compiled = re.compile(expression)
        started = time.monotonic()
        assert compiled.search(subject) is None, (pattern, len(subject))
        elapsed = time.monotonic() - started
        assert elapsed < 2.0, f"backtracking engine too slow for {pattern}: {elapsed:.3f}s"

    # Ambiguous multi-wildcard layouts are rejected before reaching a
    # backtracking consumer instead of emitting a catastrophic expression.
    for hostile in [
        "*a*a*a*a*a*a*a*b",
        "src/*a*b",
        "**/a/**/b",
    ]:
        error = rb_rejects(hostile)
        assert "sys_path_walk: compiled glob regex exceeds the backtracking-safe" in error, error
    print("python re backtracking consumer: ok")


def check_go_re2_engine():
    go = shutil.which("go")
    if not go:
        print("go regexp/RE2 consumer: skipped (go not installed)")
        return
    expressions = [
        ("allowed\\.rb", rb_emit("allowed.rb"), "allowed.rb", "allowed.rb\n"),
        ("glob", rb_emit("src/**/*.rb"), "src/a/b.rb", "src/a/b/c.rb\n"),
    ]
    lines = [
        "package main",
        'import ("fmt"; "os"; "regexp")',
        "func main() {",
    ]
    for index, (_, expression, good, bad) in enumerate(expressions):
        expr = expression.replace("\\", "\\\\").replace('"', '\\"')
        good_js = good.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        bad_js = bad.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        lines.append(f'  rx{index} := regexp.MustCompile("{expr}")')
        lines.append(
            f'  if !rx{index}.MatchString("{good_js}") || rx{index}.MatchString("{bad_js}") {{ fmt.Fprintln(os.Stderr, "go RE2 anchor mismatch"); os.Exit(1) }}'
        )
    lines.append('  fmt.Println("go regexp/RE2 consumer: ok")')
    lines.append("}")
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "main.go"
        src.write_text("\n".join(lines), encoding="utf-8")
        proc = subprocess.run(
            [go, "run", str(src)],
            text=True,
            capture_output=True,
            timeout=60,
        )
    if proc.returncode != 0:
        raise AssertionError(proc.stderr + proc.stdout)
    print(proc.stdout.strip())


if __name__ == "__main__":
    check_python_backtracking_engine()
    check_go_re2_engine()
