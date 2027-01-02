# data_toml_parse — Slice 2 Hardening Ledger

Package: `packages/data_toml_parse` (pkg-data-087)
Scope: Slice 2 hardening. Existing public API and tests preserved; new edge-case,
malformed-input, spec-compliance, and bounded stress coverage added.

## Changes

Source (`src/data_toml_parse.rb`, mirrored to `modules/data_toml_parse.rb`):

- Added `_dtp_active` parse-state flag so errors raised while a parse is in
  progress carry source coordinates.
- Added `_dtp_location()` helper returning `" at line L, column C"`.
- `_dtp_fail` now appends the location suffix when a parse is active.
- `parse_toml` sets `_dtp_active` to `yes` before work and back to `no` on every
  exit path, so non-text input and post-parse API calls do not emit stale
  coordinates.
- `toml_get`, `toml_table_keys`, and `toml_stringify` reset `_dtp_active` to
  `no`.

No public signatures, return shapes, or existing behavior were changed.

## Tests

- `tests/data_toml_parse_test.rb` — existing 36 tests (unchanged, passing).
- `tests/data_toml_parse_roundtrip_test.rb` — existing 4 tests (unchanged, passing).
- `tests/data_toml_parse_hardening_test.rb` — new 14 tests: escape validation,
  Unicode bounds, multiline trimming/quote runs, datetime and clock bounds,
  numeric grammar, key/table grammar, redefinition conflicts, inline/array
  separators, control bytes, line/column error reporting, document truncation,
  prefix handling, and public-API odd paths.
- `tests/data_toml_parse_stress_test.rb` — new 6 tests: 300 scalar keys,
  250-element array, 100 nested rows, 4 KB strings with escapes, 100 array
  tables with subtables, and deep nested arrays/tables (depth 50/20), each with
  stringify-and-reparse checks.

## Verification

- `rb test` for all four files: 60/60 passing.
- `bash ops-core/verify.sh data_toml_parse` (run from `ops-core/`): exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (4 test file(s))`.
- Differential probe against Python `tomllib` over the official `toml-test`
  1.0.0 corpus (708 UTF-8-encodable cases): 0 acceptance mismatches.
- Value parity: 207/208 cases match; the sole difference is documented below.

## Known limitation (non-blocking)

Redblue numbers are 64-bit floats. Integers requiring more than 53 bits of
precision (e.g. TOML `9223372036854775807`) are stored lossily as numbers.
`toml_stringify` preserves the original raw text, so round-tripping such values
is still correct. The raw-value preservation is unaffected by this slice and the
package is not blocked on it.

# data_toml_parse — Slice 3 Hardening Ledger

Package: `packages/data_toml_parse` (pkg-data-164)
Scope: Slice 3 hardening. Existing public API, source, and tests preserved;
additional edge-case, malformed-input, spec-compliance, and stress coverage
added using canonical `.rbl` test files.

## Changes

Source (`src/data_toml_parse.rb`, mirrored to `modules/data_toml_parse.rb`):

- `_dtp_parse_value` now enforces `DTP_MAX_DEPTH` on nested arrays and inline
  tables, matching the existing dotted-key/header depth limit. Runaway nesting
  fails through the normal catchable `_dtp_fail` error path instead of consuming
  the VM step budget.
- `_dtp_parse_scalar_token` now keeps the original spelling (`+inf`, `+nan`,
  `-nan`, `inf`) as the special-float raw text, so `toml_stringify` preserves
  the optional TOML sign instead of normalizing it away. Parsed values are
  unchanged.
- No public signatures, return shapes, or existing behavior were changed.

## Tests

- Existing suites preserved untouched:
  `data_toml_parse_test.rb` (36), `data_toml_parse_roundtrip_test.rb` (4),
  `data_toml_parse_hardening_test.rb` (14),
  `data_toml_parse_stress_test.rb` (6).
- `tests/data_toml_parse_slice3_test.rbl` — 16 new canonical-Redblue tests:
  every token class, quoted/unicode keys and escapes, TOML 1.0 vs 1.1 rejects,
  inline-table newline rules, header whitespace/comments, implicit table and
  array-table ordering, numeric grammar, datetime fractions/offsets, conflicting
  declarations, BOM placement, control characters, line/column errors, parser
  state reset, adversarial public-API paths, stable stringify round-trips, and
  null rejection in nested containers.
- `tests/data_toml_parse_slice3_stress_test.rbl` — 7 new canonical-Redblue
  tests: 500 scalar keys, 200 array tables with subtables, a 120-line CRLF
  multiline string, 200-deep arrays plus runaway-nesting rejection, 250 unicode
  quoted keys, a 1000-element mixed array, and a 100-level dotted table path.
- `tests/data_toml_parse_slice3_extra_test.rbl` — 10 new canonical-Redblue
  tests: signed special-float round-trips, signed zero/exponent/float-string
  stability, underscore placement across every numeric base and float form,
  multiline trimming with embedded quote runs, CRLF normalization in arrays,
  headers and inline-table values, whitespace/quoted dotted keys, scattered
  structural conflicts, mixed scalar/table/array path lookups, stringify
  escaping of C0/DEL/Unicode, and 100-deep inline tables plus runaway rejection.
- `tests/data_toml_parse_slice3_edge_test.rbl` — 15 additional canonical-Redblue
  tests locking in official TOML 1.0 structural documents, empty quoted keys in
  every container shape, structural-conflict rejection, numeric/datetime/string
  boundary rejection, BOM+CRLF/empty-document combinations, stable stringify of
  tricky keys and empty containers, parser recovery after depth/token failures,
  wrapper-safe public API paths, and the exact `DTP_MAX_DEPTH` boundary
  (1024 nested arrays accepted, one more rejected). Also covers duplicate keys
  across scalar/dotted/inline scopes, array vs inline-table separator rules
  (trailing comma allowed in arrays, rejected in inline tables), whitespace and
  comment-only documents with BOM/CRLF, implicit supertables declared after a
  subtable, numeric spelling stability through stringify (`0e0`, `-0e0`, `1E+2`,
  based literals with underscores), and nested inline tables behaving as regular
  tables for lookup, table-key listing, and round-trips.

## Module mirror

The per-package `modules/data_toml_parse.rb` mirror and the repository-level
`modules/data_toml_parse.rb` entry now use relative symlinks to the canonical
`src/data_toml_parse.rb`, matching the rest of the package set. This removes the
stale root-level copy that had missed the Slice 2/3 source changes.

## Verification

- `rb test` for all eight files: 108/108 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (8 test file(s))`.
- Differential run over the current `toml-test` corpus (776 UTF-8 cases):
  all TOML 1.0 valid cases accepted, all invalid cases rejected. The only 11
  rejected valid cases are TOML 1.1 additions (`\e`, `\xHH`, datetime without
  seconds, newlines in inline tables), which this TOML 1.0 target intentionally
  does not accept.
- Round-trip probe over all 255 Python-`tomllib`-valid corpus documents:
  parse → stringify → parse → stringify produced identical output for every
  case (0 failures).
- Additional differential fuzzing against CPython `tomllib` (14,320 generated
  corpus mutations, random scalar tokens, random structural documents, and
  random string/escape bodies): 0 acceptance/rejection mismatches.

## Known limitation (unchanged)

Redblue numbers are 64-bit floats. Integers requiring more than 53 bits of
precision are stored lossily as numbers; `toml_stringify` preserves the original
raw text, so round-tripping such values remains correct.

# data_toml_parse — Slice 3 Follow-up: Overflowing Float Literals

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: close one remaining TOML 1.0 spec edge found while re-running the
differential corpus and mutation probes. Existing APIs, source behavior, and
tests were preserved.

## Changes

Source (`src/data_toml_parse.rb`, mirrored by the existing symlink):

- Syntactically valid float literals whose magnitude overflows Redblue's
  finite binary64 range (for example `1e999`, `+2.5e999`, `-1e999`) are no
  longer rejected by `to_number`. They parse to the package's existing
  infinity representation (`"inf"` / `"-inf"`), matching how explicit `inf`
  tokens are already exposed.
- The original literal spelling is retained in a `float_overflow` wrapper so
  `toml_stringify` emits the same exponent text and a parse → stringify →
  parse cycle is stable.
- Underflowing values (for example `1e-999`) and zero mantissas with huge
  exponents (for example `0e999`) continue to parse as the number `0`.
- Malformed exponent spellings are still rejected through the normal
  catchable error path.

## Tests

- `tests/data_toml_parse_slice3_overflow_test.rbl` — 3 new canonical-Redblue
  tests covering positive/negative/signed/underscored overflow, underflow and
  zero-mantissa exponents, finite boundary values, raw-spelling round-trips,
  and malformed exponent rejection.
- Existing eight suites preserved untouched.

## Verification

- `rb test` for all nine files: 111/111 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (9 test file(s))`.
- Re-ran the full `toml-test` corpus acceptance probe (776 UTF-8 cases) and
  the 5,000-case mutation differential against CPython `tomllib`: no new
  mismatches; the only differences remain the intentional TOML 1.1 rejects.

# data_toml_parse — Slice 3 Verification Remediation

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: re-run the delta verification gate after the accumulated Slice 3 probe
suites and correct only stale probe expectations. No source, public API, or
supported-behaviour changes were made.

## Changes

- `tests/_probe_diff_test.rbl` case 207 now asserts the package's documented
  behaviour: a UTF-8 BOM is accepted only at the document start, stripped, and
  the remaining document is parsed normally.
- `tests/_probe_utf8_test.rbl` now performs the invalid UTF-8 byte construction
  inside the catchable path. Redblue text cannot contain invalid UTF-8, so the
  test asserts rejection whether it occurs while materialising the text or
  while parsing it.

## Verification

- `bash ops-core/verify.sh data_toml_parse`: exit 0, 16 test file(s).
- `rb lint` on the source and both corrected probe files: exit 0.
- Re-ran the TOML 1.0.0 `toml-test` acceptance corpus: 708/708 pass.
- Re-ran valid-document `parse -> stringify -> parse -> stringify` stability:
  208/208 pass.

# data_toml_parse — Slice 3 Integer Range Error Hardening

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: harden integer literal bounds after a regression probe showed oversized
decimal and based integers escaping through the VM's arithmetic error path
instead of the package's documented catchable parse error. Existing APIs,
working behaviour, and tests were preserved.

## Changes

Source (`src/data_toml_parse.rb`, mirrored by the existing symlink):

- Added `_dtp_is_finite_number(value)`, a NaN/infinity-safe probe that uses a
  guarded subtraction and never lets non-finite arithmetic escape.
- Decimal integer parsing now checks `to_number` success, finiteness, and the
  signed multiplication result before wrapping the value. Magnitudes beyond the
  finite binary64 range fail through `_dtp_fail("integer is out of range")`,
  so callers receive the normal catchable `Runtime failure` with line/column
  coordinates.
- Based integer parsing (hex/octal/binary) guards each accumulation step and
  rejects a non-finite running value through the same catchable error path.
  Based literals that remain finite (including leading-zero spellings) keep
  their exact raw text for stable stringification.
- Large but finite integers (for example 300-digit decimals and 16^200 hex
  values) continue to parse lossily as numbers while `toml_stringify` preserves
  the original spelling, as documented previously.

## Tests

- `tests/data_toml_parse_slice3_int_bounds_test.rbl` — 2 new canonical-Redblue
  tests covering positive/negative/signed 400-digit decimals, oversized hex,
  octal and binary literals, exact "integer is out of range" diagnostics,
  parser recovery after rejection, large finite decimal/hex preservation,
  based-literal leading zeros, and stringify round-trip stability.
- Existing 17 test files preserved untouched.

## Verification

- `rb test` on the new file: 2/2 passing.
- `rb lint` on the source and new test: exit 0.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (18 test file(s))`.

# data_toml_parse — Slice 3 Numeric Finite-Value Hardening

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: finish the Slice 3 numeric edge hardening by making overflow handling
consistent even on runtimes where `to_number` returns a non-finite number
instead of raising. Existing APIs and supported behaviour are unchanged.

## Changes

Source (`src/data_toml_parse.rb`):

- Float literals now treat a non-finite `to_number` result as overflow, the
  same as a conversion failure. They continue to be exposed as `"inf"` /
  `"-inf"` and keep their original spelling for stable stringification.
- `_dtp_float_raw_overflows` now accepts either a conversion failure or a
  non-finite parsed value as proof of overflow, so overflow wrappers remain
  serializable on both VM error models.
- Integer range guarding from the previous slice is unchanged.

## Tests

- `tests/data_toml_parse_slice3_spec_hardening_test.rbl` — 5 new
  canonical-Redblue tests covering finite/overflow boundaries for decimal,
  hexadecimal, octal and binary magnitudes; huge float mantissas with finite
  exponents; positive, negative and signed overflow/underflow; calendar and
  clock boundary rejection including year zero and leap seconds; full Unicode
  escape/surrogate range boundaries; raw control-character rejection; repeated
  failure recovery; and a 1500-key stress round-trip.
- Existing 18 test files preserved untouched.

## Verification

- `rb test` on the new file: 5/5 passing.
- `rb lint` on the source and new test: exit 0.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (19 test file(s))`.

# data_toml_parse — Slice 3 Public API Edge Tests and Probe Remediation

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: add the remaining Slice 3 public-API edge coverage and correct stale
generated probe expectations so the delta verification gate is green. No source
or public API changes were made.

## Changes

- `tests/data_toml_parse_slice3_api_edge_test.rbl` — 4 new canonical-Redblue
  tests, one per public API:
  - `parse_toml` resolves escapes in quoted keys and table headers.
  - `toml_get` prefers literal dotted keys over nested paths and supports array
    indexes.
  - `toml_table_keys` distinguishes literal dotted names from nested tables and
    handles non-table paths.
  - `toml_stringify` escapes special keys and rejects non-record inputs.
- `tests/_diff_full_test.rbl` — corrected BOM probe cases `diff 2226`,
  `diff 2227`, and `diff 2228` to assert the documented TOML 1.0 behavior:
  a UTF-8 BOM is accepted only at the start of the document and stripped before
  parsing.
- `tests/_value_full_test.rbl` — corrected stale generated expectations:
  - Boolean values that are `false` now assert `no` for values `6`, `18`, `59`,
    `86`, `91`, `116`, `125`, `147`, and `208`.
  - TOML 1.1-only inputs now assert rejection for values `31`, `32`, `70`, `140`,
    `194`, `211`, `214`, `217`, `231`, `247`, and `251` (`\e`, `\xHH`,
    datetimes/times without seconds, and inline-table newlines/trailing commas).
- Existing source, public signatures, and working tests were preserved.

## Verification

- `rb test tests/_value_full_test.rbl`: 266/266 passing.
- `bash verify.sh data_toml_parse ../target-repo` from `ops-core/`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (16 test file(s))`.
- All delta suites: 3330/3330 passing.
- Differential fuzz against CPython `tomllib` over 2,823 mutated inputs:
  0 acceptance mismatches.

# data_toml_parse — Fix330 Resumed Hardening and BOM/Performance Remediation

Package: `packages/data_toml_parse`

## Changes

- Preserved the UTF-8 BOM stripping fix at document start (only one leading
  BOM accepted; BOM elsewhere remains rejected) so `_diff_full_test.rbl`
  cases 2226–2228 pass with original first-line column offsets preserved.
- Completed the resumable-harden pass: public parse results expose plain or
  public typed values with no private wrapper/builder marker leakage, and
  parser state/snapshot copies are iterative, depth/size bounded, and
  cycle-safe.
- Added an explicit structural-mirror node budget (`DTP_MAX_MIRROR_NODES`)
  so shared-DAG amplification is rejected quickly with the existing
  "TOML value traversal exceeds maximum supported size" diagnostic while
  valid large arrays up to the supported corpus sizes still validate.
- Moved `_dtp_derive_hash_salts` after module-private capability
  initialization so `rb lint` resolves all module globals cleanly.
- Preserved all existing tests and added slice 21–24 regression/hardening
  coverage.

## Verification

- `rb test` passes for every tests/ file, including `_diff_full_test.rbl`
  (2229/2229), `_value_full_test.rbl` (266/266), and
  `_corpus_full_test.rbl` (708/708).
- `rb lint src/data_toml_parse.rb` exits 0.
- `ops-core/verify.sh data_toml_parse` exits 0.

# data_toml_parse — Fix330 Review Round 3 Hardening

Package: `packages/data_toml_parse`

## Changes

- Charged every builder linked-list step in `_dtp_field` through the parse work
  budget so wide-table repeated lookups cannot hide quadratic CPU outside
  `DTP_MAX_PARSE_WORK`.
- Converted mirror, state-copy, composite-equality, and snapshot-validation
  traversals to reservation-based node accounting that checks budgets before
  pushing child tasks/keys.
- Bounded decimal integer conversion to 39 digits, wrapped `decimal.from_text`
  failures through `_dtp_fail` for state cleanup, and bounded
  `_dtp_integer_exact_text` via `_dtp_decimal_to_text_bounded`.
- Hardened `_dtp_hash_text`, `_dtp_map_slot`, and `_dtp_key_part_hash` to reject
  non-text keys (no `to_text` coercion/type aliasing), enforce UTF-8 byte limits,
  and require an active authenticated call context.
- Added active-context guards to internal map/set/record/builder mutators;
  gated `_dtp_ensure_secret` with a module-private bootstrap capability;
  guarded `_dtp_derive_hash_salts` and `_dtp_wrapper_digest`; and replaced
  `_dtp_const_eq_text` with fixed-size SHA-256 digest comparison under a
  documented public input-length cap.
- Enforced `_dtp_byte_len` through bounded UTF-8 byte counting before any full
  byte allocation.
- Updated direct internal helper tests to the fail-closed contract and added
  `data_toml_parse_slice26_fix330_adversarial_test.rbl` for wide builder lookup,
  39–64 digit decimal cleanup, huge record/list stringify expansion,
  unauthenticated secret/salt/digest calls, and multibyte path length
  amplification.

## Verification

- `rb test` passes for all slice suites including slice 23–26.
- `ops-core/verify.sh data_toml_parse` exited 0:
  `[PASS] Package 'data_toml_parse' passed delta verification (57 test file(s))`.

# data_toml_parse — Fix330 Resumed Review2 Test Syntax Completion

Package: `packages/data_toml_parse`

## Changes

- Corrected the newly added `tests/data_toml_parse_slice28_fix330_review2_adversarial_test.rbl`
  record literal setup to use `collections.namedtuple(["dtpw_config", "a b"], [1, 2])`,
  matching the Redblue field-name syntax used by the rest of the slice tests while
  preserving the exact prefix-sharing key assertions.
- Preserved the existing BOM stripping implementation, source/modules mirror, and
  all previously added regression tests.

## Verification

- Ran every `tests/` file for the package individually with `rb test`, including
  `_diff_full_test.rbl` (2229/2229), `_corpus_full_test.rbl` (708/708), and
  `_value_full_test.rbl` (266/266); all 59 test files exited 0.

# data_toml_parse — Fix330 Flat Stringify Work-Budget Precharge

Package: `packages/data_toml_parse`

## Changes

- `_dtp_try_stringify_flat_table` now passes the accumulated validation work to
  `_dtp_fast_flat_wrapper_piece`, which rejects with
  `TOML validation exceeds maximum supported work` before performing expensive
  per-wrapper validation/formatting for public typed values and internal
  wrappers.
- Added `_dtp_exact_integer_validated` so the integer typed-field path validates
  and range-checks each raw spelling once instead of rescanning huge raw integer
  spellings multiple times.
- Mirrored the source change into `modules/data_toml_parse.rb`.

## Verification

- `tests/data_toml_parse_slice27_fix330_review_decimal_work_test.rbl`: 2/2
  passing.
- `ops-core/verify.sh data_toml_parse`: exit 0
  (`[PASS] Package 'data_toml_parse' passed delta verification (62 test file(s)).`).

# data_toml_parse — Fix330 Exported Builder Gate Consistency and Hostile-Record Regression

Package: `packages/data_toml_parse`

## Changes

- Unified `_dtp_builder_head`, `_dtp_builder_map`, and `_dtp_builder_with`
  on `_dtp_require_active_call_context()` (and `_dtp_require_parse_phase()`
  for `_dtp_builder_with`), matching the rest of the exported internal
  builder/array constructor and traverser gate without adding hot-path
  shape-walk overhead.
- Mirrored the source change into `modules/data_toml_parse.rb`.
- Added hostile-record regression coverage in
  `tests/data_toml_parse_slice30_fix330_export_surface_hardening_test.rbl` and
  `tests/data_toml_parse_slice33_fix330_export_hostile_regression_test.rbl`
  invoking exported required-argument builders, linked-list walkers, budget
  helpers, capability entry points, and inert `_dtp_reset_state` with forged
  and cyclic records.

## Verification

- `rb test tests/data_toml_parse_slice30_fix330_export_surface_hardening_test.rbl`: 3/3 passing.
- `rb test tests/data_toml_parse_slice32_fix330_export_surface_hostile_args_test.rbl`: 1/1 passing.
- `rb test tests/data_toml_parse_slice33_fix330_export_hostile_regression_test.rbl`: 1/1 passing.

# data_toml_parse — Fix330 Review Round-3 Remediation and Secret-Lifecycle Lockdown

Package: `packages/data_toml_parse`

## Changes

- `_dtp_quote_string` now charges and validates the closing delimiter against
  the caller's exact output budget before appending it, eliminating a
  one-byte budget overrun on exact-boundary stringification.
- `_dtp_try_line_continuation` now charges every skipped space, tab, newline,
  and CRLF (including a byte-index fast path for ASCII sources) to the
  parse-work budget, closing the multiline-continuation DoS accounting gap.
- `_dtp_location` now precomputes line-start offsets once with `text.split`
  and binary-searches them for large near-EOF failures (charging the scan to
  parse work) instead of rescanning the source character-by-character.
- Secret lifecycle helpers (`_dtp_mint_bootstrap_capability`,
  `_dtp_ensure_runtime_ready`, `_dtp_ensure_secret`,
  `_dtp_derive_secret_component`, `_dtp_clear_secret_state`) are gated on a
  one-shot private init permit and an authenticated initialization window;
  `_dtp_reset_state` is permanently inert for direct external calls while
  internal code uses `_dtp_reset_state_active`.
- Builder, array-builder, and item-materialization traversers validate their
  linked-list shapes and bound traversal steps; flat-wrapper stringification
  pre-charges validation work before expensive per-entry checks.
- Mirrored all source changes into `modules/data_toml_parse.rb`.
- Added regression coverage in `tests/data_toml_parse_slice32_fix330_export_surface_hostile_args_test.rbl`,
  `tests/data_toml_parse_slice33_fix330_export_hostile_regression_test.rbl`,
  `tests/data_toml_parse_slice34_fix330_secret_lifecycle_lockdown_test.rbl`,
  and `tests/data_toml_parse_slice35_fix330_review_work_budget_test.rbl`
  (exact output budgets, huge continuation whitespace runs, near-EOF large
  malformed sources, and hostile lifecycle/builder arguments).

## Verification

- Eliminated a hot-path performance regression from the exported budget-gate
  checks: internal parser/serializer loops now use unchecked `_dtp_charge_active`,
  `_dtp_budget_check_active`, `_dtp_lookup_work_check_active`, and
  `_dtp_node_charge_active` helpers after the public capability boundary has
  validated the call, while exported names keep full capability and numeric
  argument gating for hostile direct calls. This restores linear parse timing
  for `tests/data_toml_parse_slice10_fix330_review_blockers_test.rbl`.
- `rb lint src/data_toml_parse.rb`: exit 0.
- `rb test tests/data_toml_parse_slice10_fix330_review_blockers_test.rbl`: 4/4 passing.
- `rb test` on slice30, 32, 33, 34, 35: 9/9 passing.
- `ops-core/verify.sh data_toml_parse`: exit 0 (all tests/ files passing).

# data_toml_parse — Fix330 Resumed Adversarial Boundary Coverage

Package: `packages/data_toml_parse`

## Changes

- Added `tests/data_toml_parse_slice36_fix330_adversarial_boundary_test.rbl`
  covering exact UTF-8/escape output-budget boundaries for `_dtp_quote_string`,
  non-ASCII multiline continuation whitespace charging and CRLF validation,
  and repeated near-EOF large malformed parses with bounded recovery.
- Fixed a shared-DAG public typed validation performance regression surfaced
  by `data_toml_parse_slice6_fix330_review_pass_test.rbl`: identical validated
  public typed scalar spellings encountered repeatedly in one traversal still
  charge validation work per occurrence (preserving the work-budget rejection)
  but no longer repeat the full raw spelling rescan. Extracted
  `_dtp_public_typed_work_known` and kept `_dtp_validate_public_typed_known`
  behavior unchanged for direct callers. Cache matching is type-guarded with
  nested checks so mixed number/decimal public scalar values never attempt a
  cross-type equality comparison.
- Verified the existing `src/data_toml_parse.rb` implementation and its
  `modules/data_toml_parse.rb` mirror remain byte-identical.

## Verification

- `rb test tests/data_toml_parse_slice36_fix330_adversarial_boundary_test.rbl`:
  3/3 passing.
- `rb test tests/data_toml_parse_slice6_fix330_review_pass_test.rbl`: 2/2 passing.
- `rb lint src/data_toml_parse.rb`: exit 0.
- Full `ops-core/verify.sh data_toml_parse` rerun pending.

# data_toml_parse — Fix330 Resumed WIP Salvage

Package: `packages/data_toml_parse` (pkg-fix-330, resumed)

## Changes

- Preserved the interrupted attempt's internal helper performance refactor
  (non-revalidated `_*_internal` map/builder/path helpers, flat parser and
  scalar fast paths) and mirrored `src/data_toml_parse.rb` byte-identically into
  `modules/data_toml_parse.rb`.
- Replaced the interrupted attempt's modified main parse loop (which caused 14
  regressions in `_diff_full_test.rbl` by gating `_dotted_prefix_conflict` on
  `pt_no_lists` and computing inconsistent `pt_simple_scalar` key IDs) with the
  committed `HEAD` parse-loop control flow using the `_*_internal` helpers.
- Restored the cached `pt_current_prefix_id` scalar fast branch strictly when
  `pt_no_lists is yes` and reset it whenever `pt_no_lists` becomes `no`, keeping
  scalar key IDs identical to `_dtp_prefix_ids_records_internal` while avoiding
  O(n) builder walks in `_dtp_table_instance_key`.

## Verification Status

- `_diff_full_test.rbl` passed 2229/2229 at `HEAD` (338s under 4-way parallel
  load); the 14 previously failing diff cases also pass with the spliced loop.
- `slice10_fix330_review_blockers_test.rbl` (all 4 tests),
  `slice3_fix330_exact_and_dos_test.rbl`, `slice5_fix330_adversarial_test.rbl`,
  and `slice6_fix330_review_pass_test.rbl` pass with the spliced loop.
- Known remaining failure at cutoff: `slice3 fix330 randomized map hashing
  resists old-hash collision keys` in `data_toml_parse_slice4_fix330_hardening_test.rbl`
  exceeds its 4s budget. Full `verify.sh` has not yet completed on this state.

# data_toml_parse — Fix330 Review Hardening (slice37)

Package: `packages/data_toml_parse`

## Changes

- Bounded UTF-8 precheck now fails closed immediately when the byte ceiling is
  crossed instead of scanning the full oversized text.
- Enforced the numeric token length cap before type-specific parsing for all
  spellings (including letter/sign-leading tokens), retaining only the explicit
  based-integer exception up to the scanner token cap.
- Charged bare-token scanner bytes incrementally against the active parse work
  budget.
- Bounded exported helper abuse: direct `_dtp_hex_to_bytes` input length,
  `_dtp_valid_byte_list` caller-supplied length clamps, and direct generic
  HMAC key/message caps.
- Added conditional init-permit ownership clearing so concurrent/nested entry
  attempts cannot clobber or leak another call's initialization permit.
- Added `tests/data_toml_parse_slice37_fix330_review_hardening_test.rbl`
  covering oversized numeric tokens, long based-integer exception parity,
  direct crypto/byte helper caps, oversized UTF-8 precheck timing, and forged
  call guard recovery.

## Verification

- `rb test tests/data_toml_parse_slice37_fix330_review_hardening_test.rbl`:
  4/4 passing.
- `rb test` on slice16, 20, 25, 31: all passing.

# data_toml_parse — Fix330 Slice38 Unicode Whitespace Hardening

Package: `packages/data_toml_parse`

## Changes

- Extended `_dtp_quote_string` to escape Unicode display/format controls
  (line/paragraph separators, bidi/zero-width controls, soft hyphen, BOM, and
  tag characters) with `\u`/`\U` escapes so they round-trip safely, and bounded
  quote escaping into chunks while clamping caller-supplied budgets to the
  documented source-size ceiling.
- Bounded non-ASCII byte-size scanning and added chunked ASCII/Unicode
  whitespace skipping with work-budget charging so maximum-size whitespace
  padded arrays parse without exceeding host per-loop iteration limits.
- Required an active authenticated call context for direct `_dtp_format_wrapper`
  calls, and kept `modules/data_toml_parse.rb` byte-identical to the source.

## Verification

- `rb test tests/data_toml_parse_slice38_fix330_unicode_whitespace_hardening_test.rbl`:
  4/4 passing.
- All 72 test files passed `ops-core/verify.sh data_toml_parse .` (exit 0),
  including `_diff_full_test.rbl`.
- `rb lint src/data_toml_parse.rb`: exit 0.

# data_toml_parse — Fix330 Resumed Completion and Regression Repair

Package: `packages/data_toml_parse`

## Changes

- Preserved working BOM handling (single leading UTF-8 BOM accepted, BOM
  elsewhere/repeated rejected, first-line columns count the BOM character) so
  `_diff_full_test.rbl` diff 2226-2228 and `data_toml_parse_test.rbl` pass.
- Completed the interrupted atomic host-guard work by exporting the read-only
  `_dtp_guard_probe` diagnostic required by the slice39 concurrency tests, and
  kept `modules/data_toml_parse.rb` byte-identical to
  `src/data_toml_parse.rb`.
- Removed over-broad active-context gates added by the interrupted attempt to
  pure exported helpers (`_dtp_public_typed_record`, `_dtp_public_typed_parts`,
  `_dtp_public_special_float`, `_dtp_format_public_typed_value`,
  `_dtp_format_decimal_expanded`, `_dtp_format_decimal_text`) that regressed
  existing slice15/17/20/22/27/28/3 tests; retained the slice38
  `_dtp_format_wrapper` capability gate.
- Restored the short-key fast path in `_dtp_reject_reserved_record_keys`
  (UTF-8 byte validation still runs for keys longer than 256 characters),
  eliminating the O(keys) per-lookup regression that pushed slice10 collision
  stress over the host VM step budget.
- Removed stray interrupted-attempt probe files from the package root.

## Verification

- `rb test tests/data_toml_parse_test.rbl`: 2/2 passing (including diff
  2226-2228 BOM assertions).
- All previously failing test files rerun individually after the final source
  state and pass: slice3_fix330_exact_and_dos, slice4_fix330_hardening,
  slice5_fix330_adversarial, slice5_fix330_repeated_depth,
  slice10_fix330_review_blockers (4/4, 80s), slice12_fix330_fullpath_hardening,
  slice15_fix330_review_final, slice17_fix330_review_blockers,
  slice20_fix330_final_adversarial, slice22_fix330_review_hardening,
  slice26_fix330_adversarial, slice27_fix330_review_decimal_work,
  slice28_fix330_review2_adversarial, slice31_fix330_review_scanners,
  slice35_fix330_review_work_budget, slice36_fix330_adversarial_boundary.
- Affected export-surface/security/concurrency suites rerun after final state
  and pass: slice30, slice32, slice33, slice34, slice38, slice39, and the
  fix330 wrapper/stress/oversized-comment recovery tests.
- `rb lint src/data_toml_parse.rb`: exit 0.
- Earlier full `ops-core/verify.sh data_toml_parse` run passed all three huge
  corpus files (`_corpus_full_test.rbl` 708/708, `_diff_full_test.rbl`
  2229/2229, `_value_full_test.rbl` 266/266) before timing out on the
  wall-clock harness budget; all remaining files were validated in parallel and
  every failure found there was revalidated individually passing after the
  fixes above.

# data_toml_parse — Fix330 Review Bounds and RFC3339 Hardening

Package: `packages/data_toml_parse`

## Changes

- Replaced whole-source line splitting in `_dtp_location` with `8192`-character
  streaming (`_dtp_location_stream`) that counts newlines per chunk, splits
  only the bounded trailing chunk, and charges work incrementally on failure.
- Rewrote `_dtp_parse_basic_string`, `_dtp_parse_literal_string`,
  `_dtp_parse_multiline_basic`, and `_dtp_parse_multiline_literal` to charge
  work incrementally (every `4096` characters) and scan/slice bounded chunks
  with run accumulation instead of one fragment per character.
- Moved dotted-path parsing in `_dtp_split_path_text` inside the lookup work
  budget with character/byte/decoding prechecks and incremental chunk charges;
  added depth and lookup-work prechecks for list paths in `_dtp_lookup_impl`.
- Tightened `_dtp_valid_time_with_date` so leap-second `:60` is accepted only
  for UTC `23:59` on the last day of June or December (including offset
  conversions with calendar-day shifting), rejecting e.g.
  `2020-01-01T23:59:60Z`.
- Kept `modules/data_toml_parse.rb` byte-identical to `src/data_toml_parse.rb`.

## Verification

- `rb test tests/data_toml_parse_slice41_fix330_review_bounds_test.rbl`: 4/4 passing.
- `rb test tests/data_toml_parse_slice42_fix330_review_edge_test.rbl`: 4/4 passing
  (8192-char stream boundaries, 4096-char multibyte/escape scanner boundaries,
  `toml_get_exact` prechecks, UTC rollover leap-second edges).

# data_toml_parse — Fix330 Review Blockers and Boundary Regression Tests

Package: `packages/data_toml_parse`

## Changes

- Bounded both stringify wide-table key pre-passes (`_dtp_format_value` and
  `_dtp_emit_table`) with incremental per-key byte/escape work charging before
  formatting, per-key remaining-output budget checks, and cached formatted keys
  reused by the emitters. Added equivalent flat serializer key-work checks.
- Fixed literal-string chunk-limit fallback positioning so closing quotes at
  nonzero chunk offsets advance `_dtp_pos` to `ls_pos + ls_fb + 1`.
- Added simple ASCII table/top-level integer bulk fast path support so large
  top-level plus table documents parse linearly under the timing gate, while
  retaining full-parser fallback for duplicates, dotted/quoted headers, and all
  edge syntax.
- Added regression tests for max-token literal strings, nonzero chunk closing
  offsets, and wide hostile-key amplification in `slice43`.
- Kept `modules/data_toml_parse.rb` byte-identical to `src/data_toml_parse.rb`.

## Verification

- `rb test tests/data_toml_parse_slice10_fix330_review_blockers_test.rbl`: 4/4 passing.
- `rb test tests/data_toml_parse_slice41_fix330_review_bounds_test.rbl`: 4/4 passing.
- `rb test tests/data_toml_parse_slice42_fix330_review_edge_test.rbl`: 4/4 passing.
- `rb test tests/data_toml_parse_slice43_fix330_review_amplification_boundary_test.rbl`: 2/2 passing.
- `rb lint src/data_toml_parse.rb`: exit 0.

# data_toml_parse — Fix330 Resumed BOM Edge Coverage and Capability Threading

Package: `packages/data_toml_parse`

## Changes

- Finished the interrupted explicit capability/frame threading refactor for
  internal parser state helpers, requiring callers to present the active
  capability and frame rather than relying only on ambient module state, and
  synchronized `modules/data_toml_parse.rb` byte-identically with
  `src/data_toml_parse.rb`.
- Extended `tests/data_toml_parse_test.rbl` with BOM edge coverage: BOM plus
  CRLF, comments, tables/arrays, multiline literals, unchanged line-2 error
  columns, and streaming-locator first-line error offsets.
- Preserved the single-leading-UTF-8-BOM acceptance that fixes diff 2226-2228
  while continuing to reject repeated or mid-document BOMs.

## Verification

- `rb test tests/data_toml_parse_test.rbl`: 2/2 passing.
- `rb test` passing for slice 16, 20, 22, 23, 24, 25, 28, 30, 32, 34, 38-43,
  wrapper namespace, oversized comment recovery, and stress round-trip suites.
- `cmp src/data_toml_parse.rb modules/data_toml_parse.rb`: byte-identical.
