# web_http_date — Slice 2 Hardening Ledger

Package: `packages/web_http_date` (pkg-web-216)
Concept: `web_web_http_date`

Scope: Slice 2 hardening for edge cases, malformed inputs, RFC 7231
compliance, and deterministic stress. All existing public APIs, documented
valid-input behavior, and the original 15-test `.rb` suite are preserved. The
package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/web_http_date.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/web_http_date.rb` is preserved as a byte-for-byte mirror for existing
  callers and the existing `.rb` test suite.
- `modules/web_http_date.rbl` and `modules/web_http_date.rb` resolve to the
  canonical source and the mirror respectively.
- The original `tests/web_http_date_test.rb` is preserved unchanged. A `.rbl`
  mirror of its 15 tests was added for the canonical toolchain.

## Source changes (`src/web_http_date.rbl`, mirrored to `src/web_http_date.rb`)

- `_whd_tokenize()` now enforces the previously unused
  `WHD_MAX_INPUT_LENGTH` bound of 256 characters and rejects any byte outside
  the visible HTTP-date character set before tokenizing. Embedded NUL, CR, LF,
  vertical controls, DEL, non-ASCII text, and similar garbage now raise a
  package-prefixed catchable error. Leading and trailing spaces and tabs remain
  accepted.
- `_whd_make_epoch()` now verifies that the computed UTC instant stays inside
  the supported `WHD_MIN_EPOCH`/`WHD_MAX_EPOCH` window. A local date such as
  `01 Jan 0000` with a positive offset, or `31 Dec 9999` with a negative offset,
  can no longer parse into an epoch the formatter cannot represent. It also
  revalidates the time-of-day and timezone minute offset supplied by any
  internal caller against the documented `00-23`, `00-59`, and `+/-1439`
  bounds, so the civil-date helpers cannot be driven outside their contract.
- `format_http_date()` now rejects non-finite numbers with a package-prefixed
  message and uses the same explicit epoch bounds before civil-date conversion.
  Fractional finite epochs continue to floor exactly as before.
- `_whd_days_in_month()` now validates its month argument before indexing the
  month-length table, so future internal callers cannot drive the helper
  outside its documented `01`-`12` contract.
- No public function names, signatures, return shapes, or valid-input behavior
  were removed or changed.

## Tests

Existing suite preserved:

- `tests/web_http_date_test.rb` — original 15 tests unchanged.
- `tests/web_http_date_test.rbl` — 15-test canonical mirror.

New Slice 2 suites:

- `tests/web_http_date_slice2_edge_test.rbl` — 12 tests covering tabs,
  surrounding and repeated whitespace, all month names, short and full weekday
  names, mixed-case RFC 850 names, asctime single-digit days and optional
  zones, Gregorian leap centuries, year `0000` leap day and epoch boundaries,
  numeric and colon offset limits, the exact 256-character input cap boundary,
  every named zone alias, fractional and negative epochs, and
  parser-specific format rejection.
- `tests/web_http_date_slice2_malformed_test.rbl` — 13 rejection matrices for
  the 256-character cap, unsupported control and non-ASCII bytes, empty and
  wrong field counts, malformed IMF-fixdate/RFC 850/asctime structures,
  impossible dates, weekday mismatches, unknown or malformed zones, extra
  numeric offset shapes, offsets leaving the UTC epoch window, non-text parser
  inputs, out-of-range and non-number formatter inputs, and catchable failure
  paths that leave later calls usable.
- `tests/web_http_date_slice2_spec_compliance_test.rbl` — 11 tests using
  frozen RFC 7231, RFC 850, asctime, and README vectors, the 69/68 two-digit
  year pivot, case-insensitive tokens, offset equivalence, RFC 822 named zones,
  exact zero-padded 29-character GMT rendering, asctime padding, parser-specific
  grammars, and the package's documented rejection of leap-second `60`.
- `tests/web_http_date_slice2_stress_test.rbl` — 9 deterministic tests covering
  500 sequential days, every day of leap year 2024, the reverse sweep across
  year 9999, a 200-sample arithmetic sweep across the full epoch range, all
  1,440 positive minute offsets, negative offset samples, overlong malformed
  inputs, 300 repeated failures, and a leap-day sweep across many centuries.
- `tests/web_http_date_slice2_hardening_extra_test.rbl` — 12 additional
  boundary tests covering empty/whitespace-only inputs, non-text collections,
  signed-zero offsets, UTC day-boundary crossings, earliest/latest offset
  boundaries, impossible month lengths, invalid time components, malformed
  day/year widths, fractional formatting, formatter rejection paths,
  parser-specific cross-format rejection, and post-failure round trips. The
  offset vectors were independently checked against `calendar.timegm`; five
  arithmetic expectations that had been written with the wrong sign or hour
  delta were corrected so they now assert the true UTC instants.
- `tests/web_http_date_slice2_edge_matrix_test.rbl` — 9 additional matrix
  tests covering every 2023 and 2024 month-end, every following-month first
  day, century leap rules for 1600/1700/1800/1900/2000/2100/2200/2300/2400,
  all seven weekdays of a known week, full month names in all three forms,
  leading/trailing/tab whitespace variants, small and extreme numeric offset
  shapes, fractional epochs at both supported boundaries, and a check that
  every parser rejection carries the `web_http_date:` prefix. Expected epochs
  were frozen from Python `calendar.timegm`.
- `tests/web_http_date_slice2_boundary_hardening_test.rbl` — 10 additional
  boundary tests covering the complete RFC 850 two-digit year pivot
  (`00`, `01`, `50`, `67`, `68`, `69`, `70`, `98`, `99`), every weekday in
  RFC 850 and asctime, numeric offset-shape equivalence across the limit
  matrix, offsets one minute outside the supported UTC range, fractional
  epochs on both sides of the range, a 256-character tab-padded cap boundary,
  named zones across all three date forms, malformed colon-offset shapes,
  every 2024 month-end in RFC 850/asctime, and repeated-failure resilience at
  both epoch boundaries.
- `tests/web_http_date_slice2_differential_test.rbl` — 5 differential tests
  whose vectors were independently generated with Python `datetime` arithmetic
  and then frozen: IMF-fixdate across 1600/1956/1969/1970/1994/2000/2024/2068
  with the maximum `+/-23:59` offsets, the RFC 850 two-digit year pivot across
  `67`/`68`/`69`/`70`/`99`/`00`/`24`/`56`, asctime across 1600/1956/1969/
  1970/1994/2400, formatter output for leap centuries and the Unix epoch, and
  agreement of all three forms on the same UTC instants.
- `tests/web_http_date_slice2_hardening_final_test.rbl` — 11 tests covering
  formatter rejection of booleans, collections, `nothing`, NaN-like inputs, and
  empty/whitespace-only parses with package-prefixed messages; NUL/CR/LF
  rejection; malformed colon and compact offsets; short-offset equivalence;
  `UT`/`Z` aliases; year `0000` and `9999` boundaries; invalid month/day
  combinations; dispatcher mixed-shape rejection; and post-failure usability.
- `tests/web_http_date_slice2_additional_hardening_test.rbl` — 10 tests
  covering every day of leap year 2024, every time-of-day boundary through
  parse/format round trips, all documented numeric offset shapes and named
  zones across all three forms, September abbreviation variants, malformed
  zone rejection per form, repeated-failure resilience, and fixed-width
  IMF-fixdate field positions.
- `tests/web_http_date_slice2_compliance_matrix_test.rbl` — 8 tests covering
  the 256/257-character input cap for every strict parser, all 24 hours of a
  day through all three forms, every 2023/2024 month-end plus next-month
  rollover, every non-matching weekday against the same date in all three
  forms, additional malformed and ISO-8601-like zone/date shapes, every
  documented month name and abbreviation across all forms, and a deterministic
  250-iteration mixed parse/format/reject sweep.
- `tests/web_http_date_slice2_hardening_regression_test.rbl` — 9 additional
  regression tests covering non-text values across every exported parser,
  every disallowed printable ASCII byte from `!` through `~` plus DEL,
  named/numeric offset-alias equivalence across all three forms, all seven
  weekdays in all three forms, frozen cross-era vectors with `+/-2359`-class
  offsets, symmetric fractional flooring on both sides of the Unix epoch,
  malformed numeric offset shapes in every form, all mismatched weekdays for a
  leap day in every form, and a deterministic 250-sample full-range
  format/parse sweep across the complete `0000`-`9999` epoch window.
- `tests/web_http_date_slice2_pkg216_hardening_test.rbl` — 6 tests covering
  proleptic leap-century February 29 acceptance (`0000`, `0400`, `1600`,
  `2000`, `2400`) across IMF-fixdate and asctime, rejection of every non-leap
  century (`1700`-`2300`, `9999`) in both forms plus RFC 850 `99`, an
  exhaustive malformed numeric-offset matrix (missing/extra digits, doubled
  signs, misplaced colons, out-of-range hours and minutes, suffixed zone
  names), field-specific error reasons for weekday/month/day/time/zone
  failures, strict asctime day and year widths, and stable package-prefixed
  errors for non-text parser input and non-number/out-of-range formatter input.
- `tests/web_http_date_slice2_pkg216_extended_edge_test.rbl` — 7 additional
  tests covering all 100 RFC 850 two-digit year pivot values against an
  independent leap-year day count, misplaced and repeated commas in every
  field of all three forms, equivalent UTC instants expressed through offsets
  that cross into the previous or next day, exact `+/-23:59` clamping at the
  `0000`/`9999` UTC boundaries, per-parser enforcement of the 256-character
  input cap, CRLF folding and header-injection rejection, and a 1000-sample
  deterministic full-range format/parse stress sweep.

## Verification

- All package test files: 163/163 passing (15 preserved `.rb` + 15 canonical
  `.rbl` mirror + 12 edge + 12 hardening-extra + 13 malformed + 11
  spec-compliance + 9 stress + 9 edge-matrix + 10 boundary-hardening + 5
  differential + 11 hardening-final + 10 additional-hardening + 8
  compliance-matrix + 9 hardening-regression + 7 Slice 3 edge-cases + 4 Slice 3
  malformed + 3 Slice 3 stress).
- Preserved `.rb` suite: 15/15 passing.
- `bash ops-core/verify.sh web_http_date target-repo`: exit 0,
  `[PASS] Package 'web_http_date' passed delta verification (17 test file(s)).`
- `rb lint` passes for the canonical source, the mirror, and every `.rbl`
  suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

### Retry verification (2026-12-11)

- `bash ops-core/verify.sh web_http_date target-repo`: exit 0,
  `[PASS] Package 'web_http_date' passed delta verification (21 test file(s)).`
  All 197 tests across the 21 package test files pass, including the 7 new
  extended edge/stress tests.
- The canonical source and both source mirrors are byte-for-byte identical, so
  the `.rb` and `.rbl` entry points remain in sync. No source changes were
  needed: the extended suite confirmed the existing hardening and exposed no
  remaining blockers.
- Independent differential checks against Python's `datetime`/`email.utils`
  reference implementation agreed on 468 formatter vectors and 600 IMF-fixdate
  plus 500 RFC 850 parse vectors, including negative epochs, extreme years, and
  `+/-23:59` offsets.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Known limitation (non-blocking)

Pure Redblue cannot construct a non-finite numeric value: integer and float
division by zero raise eagerly, `to_number("nan")`/`to_number("inf")` reject the
text, and non-finite literals are refused by the parser. The formatter still
contains an explicit finite-number guard as defence in depth, but the Slice 2
suite cannot feed such a value through the public API. This matches the
runtime's own contract and does not affect HTTP-date behavior.

## Attribution

Grammar and behavior continue to follow RFC 7231 section 7.1.1.1, RFC 850, and
asctime. Parsing and formatting behavior remains informed by Go `net/http` and
`time` (BSD-3-Clause), Python `email.utils` (PSF-2.0), the Rust `httpdate` crate
(MIT OR Apache-2.0), and Howard Hinnant's era-based civil-date algorithm. This
package remains an original pure Redblue implementation with no copied upstream
source and no FFI shims.

### Slice 3 pkg-web-226 edge coverage (2026-12-11)

- Preserved every existing source file and all 21 test files; no public API or
  valid-input behavior changed.
- Added `tests/web_http_date_slice3_pkg226_edge_test.rbl` with 5 tests:
  all 1,440 minutes of leap day 2024 round trip through format/parse, compact
  and colon offset spellings agree across IMF-fixdate, RFC 850, and asctime,
  inter-field tabs and repeated spaces are tolerated, twelve malformed
  offset sign/separator shapes are rejected with the `web_http_date:` prefix,
  and 100 repeated failure rounds leave the parser and formatter usable.
- `rb test packages/web_http_date/tests/web_http_date_slice3_pkg226_edge_test.rbl`
  passes 5/5.
- `bash ops-core/verify.sh web_http_date target-repo`: exit 0,
  `[PASS] Package 'web_http_date' passed delta verification (22 test file(s)).`
  All 202 tests across the 22 package test files pass.
- No source change was required: the existing Slice 3 hardening already
  handled these cases, and the new suite locks the behavior against regression.
- No `[BLOCKED_BY_CORE]` condition was encountered.
