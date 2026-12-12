# ai_edit_distance — Slice 3 Hardening Ledger

Package: `packages/ai_edit_distance` (pkg-ai-159)
Concept: `ai_ai_edit_distance`
Scope: edge cases, malformed inputs, spec compliance, exact guard boundaries,
and bounded stress. The existing public API, manifests, README contract, and all
65 original tests in `tests/ai_edit_distance_test.rb` are preserved unchanged.
New tests use the canonical `.rbl` extension; the existing `.rb` source and test
remain supported.

## Changes

Source (`src/ai_edit_distance.rb`):

- Fixed `_aed_display`, the metric-name renderer used by unknown-metric errors.
  It previously called `text.slice(value, 0, 40)` unconditionally, which raises
  when the value is shorter than the slice length. As a result, rejecting a
  short unknown metric such as `"soundex"` produced a generic slicing error
  instead of the intended package error. The renderer now clamps the slice
  length first, then truncates over-long names and escapes NUL, CR, LF, TAB,
  DEL, and other control characters.
- Reordered the size guard in `levenshtein`, `damerau_levenshtein`, and
  `_aed_jaro` to run after the identical-input fast path but before the
  one-empty-side shortcuts. Non-identical empty-versus-over-limit pairs now
  raise the documented catchable length error instead of bypassing the guard;
  identical inputs of any length remain constant-space.
- Added `AED_MAX_HAMMING_LENGTH` (4096 code points) and
  `_aed_guard_hamming_length`. Hamming is linear but still bounded so a hostile
  equal-length pair cannot exhaust the fixed VM step budget. Identical inputs
  are exempt; the unequal-length error keeps precedence over the size cap.
- Added `AED_MAX_METRIC_LENGTH` (64) fast-fail in `_aed_metric`. Oversized
  metric names are now rejected with the same safe truncated error message
  before any `lowercase` allocation, so an untrusted multi-megabyte metric name
  cannot force an unbounded case-folding pass. Valid aliases are all far below
  the threshold, so no accepted metric changes behavior.
- No public function names, signatures, result formulas, or finite-input
  results changed. The new documented limits are reflected in the README.

## Tests

Existing `tests/ai_edit_distance_test.rb` (65 tests) is untouched and passes.

New `tests/ai_edit_distance_slice3_spec_test.rbl` (10 tests):

- Default-metric and alias equivalence, Jaro-Winkler distance as the
  similarity complement, normalized Hamming ratio, Damerau/Levenshtein
  ordering and symmetry, and the Levenshtein triangle inequality over Unicode
  and empty text.
- Identical inputs above every cap, exact 1024-code-point one-sided acceptance,
  over-limit one-sided rejection for every affected metric, and the exact
  Hamming 4096-code-point ceiling.
- Error-message contracts: package prefix, safe escaping of newline/NUL,
  truncation of long metric names, and precise non-text/equal-length/limit/
  comparison-cell messages.

New `tests/ai_edit_distance_slice3_malformed_test.rbl` (8 tests):

- Validation order (text arguments before metric, metric before size guards)
  and hostile metric text including NUL, ESC, CRLF, tabs, emoji, CJK, and a
  5000-code-point name.
- Foreign scalar and container arguments for every public metric, unequal
  Hamming lengths above the Hamming cap, explicit `nothing` defaults, and
  repeated recovery after rejected calls.

New `tests/ai_edit_distance_slice3_hardening_test.rbl` (10 tests):

- Exact length boundaries for every metric (1024 for Levenshtein, Damerau,
  Jaro-Winkler and normalized distance; 4096 for Hamming), including the
  one-over rejection side.
- Error-precedence checks (unequal Hamming length before the size cap),
  case-insensitive and separator-insensitive aliases, rejection of padded
  aliases, and module recovery after a mixture of rejected calls.

New `tests/ai_edit_distance_slice3_stress_test.rbl` (5 tests):

- Exactly 250000 comparison cells accepted symmetrically for Levenshtein and
  Damerau-Levenshtein; 250500 cells rejected immediately in both argument
  orders and through `normalized_distance`.
- Jaro-Winkler at the full 1024-code-point length boundary with symmetry and
  complement checks, Hamming at 4096, and a 10000-code-point identity
  short-circuit across every metric.

New `tests/ai_edit_distance_slice3_additional_test.rbl` (6 tests):

- Empty and whitespace-only metric names rejected with safe, escaped messages;
  arbitrary-casing resolution for every documented alias.
- Equal-length Hamming one code point above the 4096 ceiling rejected for both
  `hamming` and normalized Hamming while a 10000-code-point identity still
  short-circuits.
- Normalized Damerau-Levenshtein work-cell boundary checked in both argument
  orders (250500 rejected, 250000 accepted), a 50000-code-point metric name
  rejected via the fast-fail path with a truncated message, and unit-interval
  bounds for every metric over Unicode and empty text.

## Follow-up hardening (reference vectors and unsafe character rendering)

- Extended `AED_CONTROL_CHARS` and `_aed_display` to neutralize C1 controls
  (U+0080–U+009F), line/paragraph separators (U+2028/U+2029), and bidi
  embedding/isolate controls (U+202A–U+202E, U+2066–U+2069) in unknown-metric
  errors. Normal Unicode text (CJK, emoji) is preserved and truncation remains
  at exactly 40 code points before escaping.
- Added `tests/ai_edit_distance_slice3_vectors_edge_test.rbl` (7 tests):
  published Levenshtein/Damerau/Jaro-Winkler reference pairs, astral and
  joined-emoji code-point semantics, control/format characters as ordinary
  text data, escaping of C1 and bidi controls in metric errors, the exact
  40-code-point display boundary, single-character/disjoint text, and
  repeated-character reversals/transpositions.
- No public API, manifests, or existing tests changed.

## Auto-remediation audit (contract boundaries)

Re-ran `bash ops-core/verify.sh ai_edit_distance target-repo` from the ops root
and confirmed the package already exits 0. The hardened source was also
cross-checked against independent reference implementations over every pair of
strings up to length four on a three-letter alphabet plus published/Unicode
vectors (14,658 pairs, 43,974 assertions); Levenshtein, unrestricted
Damerau-Levenshtein, and Jaro-Winkler matched. No source or manifest change was
needed in this pass.

Added `tests/ai_edit_distance_slice3_contracts_test.rbl` (6 tests) for the
remaining contract boundaries:

- Metric validation still rejects a bad or non-text metric even when the two
  texts are identical and would otherwise take the identity fast path.
- A non-square work pair accepts exactly 250000 comparison cells (625×400) and
  rejects 250400 cells (626×400) for Levenshtein, Damerau, and normalized
  distance in both argument orders.
- Equal-length Hamming one code point above the ceiling reports the exact
  `4096 codepoints` cap for both `hamming` and normalized Hamming.
- Every documented alias returns `0` for over-limit identical text, including
  the over-4096 Hamming case.
- Two independently constructed but value-equal 5000-code-point texts still use
  the constant-space identity fast path across every metric.
- A 64-code-point unknown metric (the fast-fail threshold itself) is rendered
  with the `...` truncation and never leaks the full name.

## Property and over-threshold regression tests

Added `tests/ai_edit_distance_slice3_property_test.rbl` (4 tests) to sweep a
fixed 21-text corpus and pin cross-metric invariants that reference vectors
alone can miss:

- Every ordered corpus pair keeps Levenshtein and Damerau non-negative,
  Damerau `<=` Levenshtein, Levenshtein `<=` the longer length, Jaro-Winkler
  inside `[0, 1]`, and Levenshtein, Damerau and Jaro-Winkler symmetric.
- Normalized Levenshtein and Damerau equal their raw distance divided by the
  longer length (zero for the both-empty pair), Jaro-Winkler distance stays in
  `[0, 1]`, and equal-length Hamming pairs are non-negative, bounded by the
  length, symmetric, and equal to the differing-position ratio.
- Every corpus text is an exact identity across all five public functions and
  all ten documented metric aliases, including astral, composed and decomposed
  spellings.
- A 65-code-point metric (one over `AED_MAX_METRIC_LENGTH`) is rejected through
  the fast-fail path before case folding, including a hostile variant with NUL,
  C1, and bidi override characters embedded in the first 40 code points. The
  message is truncated, NUL/C1/bidi characters are neutralized to `?`, and the
  full name never leaks.

## Verification

- `rb test` per file: original 65/65, spec 10/10, malformed 8/8, hardening
  10/10, stress 5/5, additional 6/6, vectors/edge 7/7, contracts 6/6,
  property 4/4 — all passing (121 total).
- `bash ops-core/verify.sh ai_edit_distance target-repo` (run from the ops
  root): exit 0, 9 test files.
- `rb lint` passes for the source and all new test files.

## Known limitation

The package intentionally does not normalize Unicode (NFC/NFD), so composed and
decomposed spellings remain distinct. No `[BLOCKED_BY_CORE]` condition was hit;
all required runtime primitives are available in Redblue v0.16.1.

## Follow-up hardening (quoted metric rendering)

- `_aed_display` now also escapes double-quote characters (`"` -> `\"`) in
  unknown-metric errors, matching the README contract that rejected names are
  rendered with quotes and backslashes escaped. Existing backslash doubling,
  NUL/CR/LF/TAB names, control replacement, and 40-code-point truncation are
  unchanged.
- Extended `tests/ai_edit_distance_slice3_vectors_edge_test.rbl` with one test
  (8 total in that file) asserting quote and backslash escaping and that the
  raw quoted text and raw `name\end` sequence never leak into the message.

## Follow-up hardening (display escape inventory)

Added `tests/ai_edit_distance_slice3_display_test.rbl` (3 tests) to pin the
remaining renderer contract around unknown metric names:

- LF, CR, TAB, and NUL are rendered as the literal escape tokens `\n`, `\r`,
  `\t`, and `\0`; no raw control byte survives in the error message.
- DEL (U+007F), the C1 range (U+0080/U+009F), the line separator U+2028, and
  the right-to-left override U+202E are all replaced with `?` so hostile names
  cannot forge or reorder log output.
- The 40-code-point truncation is applied before escaping, so an escape token
  at the boundary is followed immediately by `...` and the untrusted tail of
  the name never appears in the message.

No source, manifest, README, or earlier test change was required for these
cases; the existing hardened renderer already satisfies them. Verification
re-run after adding the file: 10 test files, 125 tests, exit 0.
