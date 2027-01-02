#!/usr/bin/env bash
# Assert every ai_ngram test file is discovered and the executed test count
# matches tests/expected_test_count.txt. Uses one .rbl extension consistently.
set -euo pipefail
cd "$(dirname "$0")/.."
if find tests -maxdepth 1 -type f -name '*.rb' | grep -q .; then
    echo "[FAIL] Found legacy .rb test files; unify on .rbl" >&2
    exit 1
fi
# Static review-closure checks: single public export surface, explicit typed
# failure primitive (no to_number fallback hack), canonical "~e" boundary,
# and synchronized module artifacts.
if [ "$(grep -cE '^    export ' src/ai_ngram.rbl)" -ne 1 ] || \
   ! grep -qxF '    export char_ngrams, word_ngrams, ngram_frequencies, decode_ngram_key' src/ai_ngram.rbl; then
    echo "[FAIL] ai_ngram must export only its approved public functions" >&2
    exit 4
fi
if ! cmp -s src/ai_ngram.rbl modules/ai_ngram.rbl || \
   ! cmp -s src/ai_ngram.rbl modules/ai_ngram.rb; then
    echo "[FAIL] modules/ai_ngram artifacts drift from src/ai_ngram.rbl" >&2
    exit 5
fi
if ! cmp -s src/ai_ngram_error_sanitizer.rbl modules/ai_ngram_error_sanitizer.rbl; then
    echo "[FAIL] modules/ai_ngram_error_sanitizer.rbl drifts from src" >&2
    exit 5
fi
probe_tmp="$(mktemp)"
trap 'rm -f "$probe_tmp"' EXIT
sed \
    -e 's/^module ai_ngram$/module ai_ngram_internal_probe/' \
    -e '/^    export char_ngrams, word_ngrams, ngram_frequencies, decode_ngram_key$/d' \
    src/ai_ngram.rbl > "$probe_tmp"
if ! cmp -s "$probe_tmp" tests/support/ai_ngram_internal_probe.rbl || \
   [ ! -L modules/ai_ngram_internal_probe.rbl ]; then
    echo "[FAIL] tests/support/ai_ngram_internal_probe.rbl drifts from src transform" >&2
    exit 5
fi
if ! grep -q 'Unicode 18.0.0 GraphemeBreakTest full conformance' tests/ai_ngram_unicode_18_grapheme_conformance_test.rbl; then
    echo "[FAIL] generated Unicode 18.0.0 grapheme conformance test is missing" >&2
    exit 8
fi
fail_fn="$(sed -n '/^    to _ang_fail_codepoint_scalar()/,/^    end$/p' src/ai_ngram.rbl)"
if printf '%s\n' "$fail_fn" | grep -q 'to_number' || \
   ! printf '%s\n' "$fail_fn" | grep -q 'assert(no'; then
    echo "[FAIL] _ang_fail_codepoint_scalar must use explicit typed failure" >&2
    exit 6
fi
if ! grep -q 'if value is "~e" then' src/ai_ngram.rbl; then
    echo "[FAIL] canonical two-character ~e boundary guard is missing" >&2
    exit 7
fi

expected="$(tr -d '[:space:]' < tests/expected_test_count.txt)"
actual=0
files=0
for tf in tests/*.rbl; do
    [ -f "$tf" ] || continue
    files=$((files + 1))
    out="$(rb test "$tf")"
    count="$(printf '%s\n' "$out" | sed -n 's/.*Test Results: \([0-9][0-9]*\) total.*/\1/p' | tail -1)"
    if [ -z "$count" ]; then
        echo "[FAIL] Could not parse test count for $tf" >&2
        exit 2
    fi
    actual=$((actual + count))
done
if [ "$actual" -ne "$expected" ]; then
    echo "[FAIL] Expected $expected executed tests across $files .rbl files, got $actual" >&2
    exit 3
fi
echo "[PASS] Executed $actual tests across $files .rbl test file(s)"
