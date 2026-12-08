#!/usr/bin/env bash
# =============================================================================
# ops-core/verify.sh — Single-Target Delta Testing Gate (Package Track)
# Usage: ops-core/verify.sh <package-name> [target_repo]
# =============================================================================

set -euo pipefail

PKG="${1:-}"
REPO_DIR="${2:-../target-repo}"

[ -n "$PKG" ] || { echo "Usage: $0 <package-name> [target_repo]" >&2; exit 1; }
PKG_DIR="$REPO_DIR/packages/$PKG"

echo "=== Delta Verification Gate (pkg): $PKG ==="
[ -d "$PKG_DIR" ] || { echo "[FAIL] Missing package directory: $PKG_DIR" >&2; exit 2; }
if [ ! -f "$PKG_DIR/package.json" ] && [ ! -f "$PKG_DIR/rb.toml" ]; then
    echo "[FAIL] Missing package.json or rb.toml in $PKG_DIR" >&2
    exit 3
fi
[ -d "$PKG_DIR/src" ] || { echo "[FAIL] Missing src/ directory in $PKG_DIR" >&2; exit 4; }
[ -d "$PKG_DIR/tests" ] || { echo "[FAIL] Missing tests/ directory in $PKG_DIR" >&2; exit 5; }

# Reject placeholders / shims
if grep -rnE "TODO|FIXME|unimplemented!|placeholder" "$PKG_DIR/src" >/dev/null 2>&1; then
    echo "[FAIL] Placeholder marker detected in $PKG_DIR/src" >&2
    exit 6
fi

RB_BIN="$(command -v rb || true)"
[ -n "$RB_BIN" ] || { echo "[FAIL] 'rb' compiler binary not found on PATH" >&2; exit 7; }

RAN=0
for tf in "$PKG_DIR/tests/"*.rbl "$PKG_DIR/tests/"*.redblue "$PKG_DIR/tests/"*.rb; do
    [ -f "$tf" ] || continue
    RAN=$((RAN + 1))
    if grep -qE '^[[:space:]]*test[[:space:]]+"' "$tf"; then
        (cd "$PKG_DIR" && "$RB_BIN" test "tests/$(basename "$tf")")
    else
        (cd "$PKG_DIR" && "$RB_BIN" run "tests/$(basename "$tf")")
    fi
done

[ "$RAN" -gt 0 ] || { echo "[FAIL] No .rbl/.redblue/.rb test files found in $PKG_DIR/tests" >&2; exit 8; }
echo "[PASS] Package '$PKG' passed delta verification ($RAN test file(s))."
