# data_uuid_parse — Hardening Ledger (Slices 2–3)

Package: `packages/data_uuid_parse` (pkg-data-126)
Scope: Slice 2 hardening: edge cases, malformed inputs, RFC 9562 spec
compliance, and bounded stress coverage. The existing public API and all 15
original tests are preserved unchanged; the module implementation was extended
without removing or renaming any existing function.

## Changes

Source (`src/data_uuid_parse.rb`, reached through the existing
`modules/data_uuid_parse.rb` symlink):

- Added a 64-character post-trim text guard. The longest valid form is 47
  characters (`urn:uuid:` + braces + canonical text), so over-long inputs are
  rejected before hex scanning or lowercasing. Text that is valid after
  surrounding-whitespace trimming still parses.
- Added `_dup_try_number` and used it in byte-list normalization. Whole decimal
  values such as `255.0` are converted to integers; NaN, infinities,
  fractional values, negative values, values above 255, strings, booleans,
  `nothing`, nested lists, and over-range integers are rejected.
- Preserved the existing sentinel contract: `uuid_parse`, `uuid_format`, the
  format helpers, `uuid_hex`, `uuid_version`, and `uuid_variant` return
  `nothing`; `uuid_is_valid`, `uuid_is_nil`, and `uuid_is_max` return `no`.
- Added `uuid_is_valid(value)` for text and sixteen-byte lists.
- Added `uuid_variant(value)` classifying byte 8 as `ncs` (`0xxxxxxx`),
  `rfc9562` (`10xxxxxx`), `microsoft` (`110xxxxx`), or `future` (`111xxxxx`)
  per RFC 9562 Section 4.1.
- Added `uuid_is_max(value)` for the RFC 9562 Max UUID (all 128 bits set),
  complementing the existing nil check.
- Added `uuid_hex(value)` and `uuid_format_compact` alias, plus
  `uuid_format_upper`, `uuid_format_braced`, and `uuid_format_urn`.
- Factored canonical and compact rendering through shared helpers so every
  format helper validates input identically.
- Malformed inputs already rejected by the previous implementation remain
  rejected: wrong lengths, misplaced or repeated hyphens, underscores, dots,
  colons, spaces, plus/slash separators, unknown prefixes, duplicate URN
  prefixes, nested or unmatched braces, and non-hex characters.

## Tests

- `tests/data_uuid_parse_test.rb` — original 15 tests unchanged and passing.
- `tests/data_uuid_parse_hardening_test.rbl` — 12 tests covering braced and
  compact URN combinations, CRLF/tab trimming, length and separator mutations,
  malformed URN and brace wrappers, non-hex/control/NUL/non-ASCII characters at
  the start, middle, and end, non-text parse inputs, fractional and over-range
  byte lists, whole-decimal byte normalization, the full validity API, all
  four variant boundary transitions, every version nibble from 0 through 15,
  nil versus max UUIDs, and every format helper in both text and list form.
- `tests/data_uuid_parse_stress_test.rbl` — 7 tests covering 256 patterned
  byte-list round trips, every textual length from 0 through 40, every
  single-character mutation of canonical text across eight invalid characters,
  500 equivalent canonical/compact/uppercase/braced/URN renderings, all 4,096
  byte-position/value combinations, over-long text rejection across every
  public API, whitespace-padded valid text, and repeated conversions of the
  nil, max, version-4, and version-7 UUIDs.

## Verification

- `rb test tests/data_uuid_parse_test.rb`: 15/15 passing.
- `rb test tests/data_uuid_parse_hardening_test.rbl`: 12/12 passing.
- `rb test tests/data_uuid_parse_stress_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (3 test
  file(s))`.
- `rb lint` passes for the source and all three test files.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 (pkg-data-179)

Scope: final hardening for edge cases, malformed inputs, ASCII/RFC syntax
boundaries, representation equality, and bounded stress. All Slice 2 APIs and
tests remain unchanged; no public function was removed or renamed.

### Source changes

- Added an explicit ASCII syntax gate (`_dup_is_ascii`) before URN prefix,
  brace, hyphen, and hex scanning. It compares the UTF-8 byte length with the
  character length, so fullwidth digits, Arabic-Indic digits, BOMs, zero-width
  characters, emoji, and other non-ASCII bytes can never participate in UUID
  syntax. The existing surrounding-whitespace trimming still happens first, so
  valid text padded with ASCII or Unicode whitespace still parses.
- Added negative-zero normalization in `_dup_try_number`, so `-0.0` becomes the
  integer byte `0` before rendering and comparison instead of relying on host
  formatting behavior.
- Added `uuid_equal(left, right)`, which normalizes both arguments through the
  same text/list validation path and compares all sixteen bytes. It returns
  `yes` only when both inputs are valid and equal, and `no` when they differ or
  either input is malformed.
- Kept the documented sentinel contract unchanged: parse/format/version/variant
  helpers return `nothing` on bad input, while predicates return `no`.
- Kept the canonical `.rbl` source and the legacy `.rb` source identical.

### Tests

- `tests/data_uuid_parse_slice3_test.rbl` — 12 new tests covering non-ASCII
  lookalikes at the start, middle, and end of canonical, compact, URN, and
  braced values; every trim-able surrounding whitespace class; the longest
  accepted wrapper and the 64/65-character text guard; whole-decimal and
  negative-zero byte normalization; nested, textual, boolean, null, wrong-arity,
  fractional, negative, and oversized byte elements; all 128 case permutations
  of the `urn:uuid:` prefix; all 16 version nibbles paired with all 8 variant
  boundary bytes; nil/max stability plus every single-byte deviation; equality
  across all accepted representations; deletion/insertion/replacement mutations
  at every canonical position; a 200-UUID deterministic round-trip stress; and
  documented sentinels for adversarial values.
- Existing `tests/data_uuid_parse_test.rb` (15), hardening (12), more-edge (7),
  and stress (7) tests were preserved and continue to pass.

### Verification

- `rb test tests/data_uuid_parse_test.rb`: 15/15 passing.
- `rb test tests/data_uuid_parse_hardening_test.rbl`: 12/12 passing.
- `rb test tests/data_uuid_parse_more_edge_test.rbl`: 7/7 passing.
- `rb test tests/data_uuid_parse_slice3_test.rbl`: 12/12 passing.
- `rb test tests/data_uuid_parse_stress_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (5 test
  file(s))`.
- `rb lint` passes for both source files and all five test files.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 follow-up — adversarial matrix coverage

Scope: additional malformed-input and spec-boundary stress on top of the
completed Slice 3 delivery. No public API was added, removed, or renamed.

### Source changes

- Wrapped the ASCII syntax gate in `_dup_is_ascii` with a defensive guard:
  if UTF-8 re-encoding ever raises for an anomalous text value, the gate now
  returns `no` and the public helpers return their documented `nothing`/`no`
  sentinel instead of propagating a runtime error.

### Tests

- Added `tests/data_uuid_parse_slice3_adversarial_test.rbl` (9 tests):
  every ASCII control character plus DEL replaced at every canonical position;
  every non-hex punctuation substitution at every canonical and compact
  position; outer-only whitespace trimming across nine whitespace classes;
  an exact wrapper acceptance/rejection matrix (URN case, brace nesting,
  duplicate prefixes, stray braces, and interior padding); whole-decimal and
  negative-zero byte normalization at all sixteen positions; byte-list arity
  extremes from zero through 1024 elements; all 16 version nibbles crossed with
  all 256 byte-eight values (4,096 combinations) for version/variant/round-trip
  agreement; full format-helper idempotence and interchange; and 64/65-character
  text-guard boundaries with deeply padded valid input.

### Verification

- `rb test tests/data_uuid_parse_slice3_adversarial_test.rbl`: 9/9 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (7 test
  file(s))`.
- `rb lint` passes for both source files and the new test file.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 final hardening — spec matrix and coverage consolidation

Scope: complete the Slice 3 hardening pass with RFC 9562 reference vectors,
wrapper acceptance/rejection matrices, cross-representation equality, numeric
coercion boundaries, and extended bounded stress. The public API and all
previous tests remain unchanged; no source behavior was removed or renamed.

### Source changes

- No source changes were required in this pass. The existing ASCII syntax
  gate, negative-zero normalization, text-length guard, byte-list validation,
  variant/version classification, and `uuid_equal` normalization already
  satisfy the added cases. Both the canonical `.rbl` file and the legacy `.rb`
  mirror remain byte-for-byte equivalent.

### Tests

- Added `tests/data_uuid_parse_slice3_spec_test.rbl` (8 tests) covering RFC
  9562 versions 1 through 8 including the version-6 and version-8 reference
  layouts; nil/Max stability across canonical, compact, uppercase, braced, URN,
  and byte-list forms; an exact wrapper accept/reject matrix; variant boundary
  bytes `0, 127, 128, 191, 192, 223, 224, 255`; whole-decimal and negative-zero
  byte normalization at all sixteen positions with per-position rejection of
  fractional, out-of-range, textual, boolean, null, and nested elements; a
  complete cross-representation `uuid_equal` matrix; longest-form and
  64/65-character guard boundaries with deeply padded input; and 300
  deterministic UUID round trips across every rendering and predicate.
- Existing `tests/data_uuid_parse_slice3_extra_test.rbl` (6) and
  `tests/data_uuid_parse_slice3_final_hardening_test.rbl` (7) are retained and
  now documented in the README test list.

### Verification

- `rb test packages/data_uuid_parse/tests/data_uuid_parse_slice3_spec_test.rbl`:
  8/8 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (9 test
  file(s))`.
- `rb lint` passes for the new test file.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 auto-remediation verification (pkg-data-179)

Scope: confirm the completed Slice 3 hardening against the delta gate and fix
only remaining blockers or edge-case tests. No source behavior was removed,
renamed, or weakened.

### Result

- Re-ran the full delta gate:
  `bash ops-core/verify.sh data_uuid_parse target-repo` exits 0 and reports
  `[PASS] Package 'data_uuid_parse' passed delta verification (12 test
  file(s)).`
- All 12 test files pass, including the original 15-test suite plus hardening,
  more-edge, stress, adversarial, spec, numeric, and gap-hardening suites.
- `rb lint` passes for the canonical `.rbl` source, the legacy `.rb` mirror,
  and every test file.
- The `.rbl` source and `.rb` legacy mirror remain byte-for-byte identical, and
  no `TODO`, `FIXME`, `unimplemented!`, placeholder, or `[BLOCKED_BY_CORE]`
  markers are present.
- README test list now includes the gap-hardening suite.

No source changes were required: the existing ASCII syntax gate, text-length
guard, numeric coercion, wrapper validation, version/variant classification,
format helpers, and `uuid_equal` normalization already satisfy the edge-case
and malformed-input matrix. No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 2 re-verification and additive edge coverage (pkg-data-126)

Scope: re-verify the existing package against the delta gate and add only new
edge-case coverage. No source behavior, public API, or existing test was
removed, renamed, or weakened.

### Source changes

- None. The existing text-length guard, ASCII syntax gate, numeric coercion,
  wrapper validation, per-position hyphen scan, version/variant classification,
  nil/Max predicates, format helpers, and `uuid_equal` normalization already
  satisfy the added cases. The canonical `.rbl` source and the legacy `.rb`
  mirror remain byte-for-byte identical.

### Tests

- Added `tests/data_uuid_parse_slice2_edge_test.rbl` (7 tests) covering mixed
  integer/float/decimal byte lists and the exact length of every rendering;
  uppercase conversion of every individual hex position; single-byte equality
  differences at all sixteen positions; transitive `uuid_equal` agreement
  across canonical, compact, uppercase, braced, URN, and byte-list forms for 32
  seeded UUIDs; version/variant agreement for all sixteen version nibbles in
  every rendering; rejection of malformed wrapper combinations and acceptance
  of `urn:uuid:{compact}`; and decimal-typed nil/Max recognition.
- All pre-existing suites remain unchanged.

### Verification

- `rb test tests/data_uuid_parse_slice2_edge_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (14 test
  file(s)).`
- `rb lint` passes for the new test file.
- README test list now includes the new slice-2 edge suite and the previously
  undocumented final-edge hardening suite.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 2 spec, separator, and stress hardening (pkg-data-126 auto-remediation)

Scope: re-verify the package against the delta gate and add only new
spec-compliance, malformed-input, and bounded stress coverage. No public API,
existing test, or source behavior was removed, renamed, or weakened.

### Source changes

- None. The existing text-length guard, ASCII syntax gate, whole-decimal and
  negative-zero normalization, wrapper validation, per-position hyphen scan,
  version/variant classification, nil/Max predicates, format helpers, and
  `uuid_equal` normalization already satisfy the added cases. The canonical
  `.rbl` source and the legacy `.rb` mirror remain byte-for-byte identical.

### Tests

- Added `tests/data_uuid_parse_slice2_spec_stress_test.rbl` (7 tests):
  every byte-six value from `0` through `255` round-trips with the expected
  `floor(byte / 16)` version; all 256 byte-eight values partition exactly into
  128 `ncs`, 64 `rfc9562`, 32 `microsoft`, and 32 `future` variants; all
  format helpers are idempotent and interchangeable across 64 seeded UUIDs;
  hyphen insertion at every canonical and compact position, character deletion
  at every position, and separator/non-separator replacement at every canonical
  position are rejected; `uuid_parse` rejects valid sixteen-byte lists while
  `uuid_format` and the predicates accept them; decimal-derived whole and
  negative-zero bytes normalize at all sixteen positions while fractional,
  over-range, and negative decimals return documented sentinels; and 200
  deterministic UUIDs round-trip and compare equal across canonical, compact,
  uppercase, braced, URN, and byte-list forms.
- All pre-existing suites, including the original 15-test suite, remain
  unchanged.

### Verification

- `rb test tests/data_uuid_parse_slice2_spec_stress_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (17 test
  file(s)).`
- `rb lint` passes for the new test file.
- README test list now includes the new slice-2 spec/stress suite.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 decimal-precision hardening (pkg-data-179 requeue)

Scope: close a real numeric-coercion gap where decimal byte elements were
converted to a binary float before checking integrality. Values such as
`255.000000000000000001` round to `255.0` as a float and were wrongly accepted;
they are fractional decimals and must be rejected. All previous APIs and tests
remain unchanged.

### Source changes

- `_dup_try_number` now inspects `decimal.to_text(value)` before conversion.
  Decimal values whose canonical text contains a decimal point are rejected as
  non-integral, so exactness is decided from the decimal representation rather
  than a lossy float round-trip. Exact whole decimals such as
  `255.000000000000000000` and negative zero still normalize to their byte.
- The canonical `.rbl` source and legacy `.rb` mirror remain byte-for-byte
  identical.

### Tests

- Added `tests/data_uuid_parse_slice3_decimal_precision_test.rbl` (13 tests),
  one new edge case per public function: `uuid_parse`, `uuid_format`,
  `uuid_hex`, `uuid_format_upper`, `uuid_format_compact`,
  `uuid_format_braced`, `uuid_format_urn`, `uuid_version`, `uuid_variant`,
  `uuid_is_valid`, `uuid_equal`, `uuid_is_nil`, and `uuid_is_max` all reject
  high-precision fractional decimals that round to an in-range byte while
  accepting their exact whole-decimal counterparts.

### Verification

- `rb test tests/data_uuid_parse_slice3_decimal_precision_test.rbl`: 13/13
  passing.
- Full suite: 18 test files, 146 tests, all passing.
- `rb lint` passes for both source files and the new test file.
- README test list now includes the decimal-precision suite.

No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The text forms, version nibble, variant bit layout, nil UUID, and Max UUID
continue to follow RFC 9562 (which obsoletes the RFC 4122 layout) and RFC 8141
URN syntax. Parsing and classification behavior is informed by Python's `uuid`
module (PSF-2.0), Go's `github.com/google/uuid` (BSD-3-Clause), and the Rust
`uuid` crate (Apache-2.0 OR MIT). This package remains an original pure
Redblue implementation with no copied upstream source, FFI shims, native
extensions, placeholders, or external processes.

## Slice 3 Requeue (pkg-data-179)

Scope: requeued hardening pass after retirement. All existing public functions,
tests, sentinels, and lenient/strict dialect boundaries remain unchanged.

### Source changes

- `_dup_try_number` now rejects NaN before any numeric comparison, so the
  non-finite check cannot depend on runtime NaN comparison semantics.
- `_dup_hex_text` wraps `lowercase` in a clean failure path and rejects any
  case-mapping that changes the character count, mirroring the strict scanner.
- `_dup_bytes_from_hex` now enforces an exact 32-character hex input and
  `_dup_hex_from_bytes` / `_dup_canonical_from_bytes` enforce a sixteen-byte
  list of numbers in `0..255` before indexing or slicing. These are internal
  defense-in-depth guards; public callers already validate through the
  scanners and normalizers.

### Tests

- Added `tests/data_uuid_parse_slice3_requeue_edge_hardening_test.rbl` (28
  tests), one new edge or failure case per public function:
  - 64/65-character padded canonical, URN, and URN-plus-braced forms for
    `uuid_parse`, `uuid_normalize`, `uuid_format`, `uuid_format_upper`,
    `uuid_format_compact`, `uuid_format_braced`, `uuid_format_urn`,
    `uuid_version`, `uuid_variant`, `uuid_is_valid`, `uuid_equal_bytes`, and
    `uuid_equal`.
  - 45-character uppercase URNs on `uuid_parse_strict`,
    `uuid_parse_bytes_strict`, `uuid_normalize_strict`, `uuid_parse_canonical`,
    `uuid_version_strict`, `uuid_variant_strict`, `uuid_is_valid_strict`,
    `uuid_equal_strict`, `uuid_is_nil_strict`, and `uuid_is_max_strict`.
  - All-negative-zero decimal lists rejected by strict paths and normalized
    by lenient paths for `uuid_parse_bytes`, `uuid_format`, `uuid_hex`,
    `uuid_is_valid`, `uuid_is_nil`, `uuid_is_max`, and `uuid_equal_bytes`.
  - Whole-float exponent (`1.0e2`) decoding for version, variant, strict list,
    and canonical formatting paths.
  - 36-character canonical text with NUL, VT, FF, and DEL bytes in each hyphen
    position rejected by `uuid_is_canonical`.
  - Aliased list identity, one-byte differences, 15/17-element operands, and
    decimal-element rejection for `uuid_constant_time_equal`.

### Verification

- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (30 test file(s)).`
- `rb test tests/data_uuid_parse_slice3_requeue_edge_hardening_test.rbl`:
  28/28 passing.
- `rb lint` passes for `src/data_uuid_parse.rb` and the new test file.

No `[BLOCKED_BY_CORE]` items were encountered.
