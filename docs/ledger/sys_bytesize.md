# sys_bytesize — Slice 3 Hardening Ledger

Package: `packages/sys_bytesize` (pkg-sys-202)
Concept: `sys_sys_bytesize`
Scope: Slice 3 hardening (edge cases, malformed inputs, unit/grammar spec
compliance, and bounded stress coverage). The existing public API
(`parse_size`, `format_size`, `to_bytes`, `to_bits`, `compare_sizes`,
`parse_duration`, `format_duration`), manifests, README contract, and all 35
original tests in `tests/sys_bytesize_test.rb` and
`tests/sys_bytesize_edge_cases_test.rb` are preserved unchanged. New canonical
files use the `.rbl` extension; the existing `.rb` source, tests, and module
links remain supported.

## Source changes

`src/sys_bytesize.rb` was extended and then mirrored byte-for-byte to the
canonical `src/sys_bytesize.rbl`:

- Added strict numeric-token validation shared by size and duration parsing.
  The grammar permits an optional leading sign, digits before or after a single
  decimal point (`.5` is accepted, `1.` is not), and an optional `e`/`E`
  exponent with a digit-bearing exponent. Duplicate decimal points, bare
  exponents, stacked signs, and trailing punctuation now fail deterministically
  with package-prefixed errors instead of relying on `to_number` fallback
  behaviour.
- Reject a bare trailing exponent marker that sits directly against the number
  (for example `1e` or `1E`) instead of letting it fall through to the
  single-letter exabyte unit alias. Incomplete exponent markers such as `1e-`,
  `1e+`, `1e_`, and `1e -` are rejected too, while a spaced alias (`1 e`),
  adjacent `eB`/`EB`, and actual `EiB` unit spellings still parse as exabyte
  units.
- Reject size units made entirely of ignored separators (for example `-`, `_`,
  or `---`) instead of normalizing them to an empty unit and silently treating
  the value as bytes. Separators remain ignored inside real units such as
  `kilo-byte` and `K-i-B`.
- Extended finite/range guards to record-based and explicit-unit `to_bytes` and
  `to_bits` conversions, so every size conversion path checks its final result.
- Added finite-number and range guards around parsed values, unit products, and
  duration conversions. Non-finite inputs and overflowing conversions are
  rejected through the normal catchable error path.
- Added optional UTF-8 BOM tolerance at the start of size and duration text,
  after surrounding whitespace, while retaining existing trim behaviour.
- Added bounded input limits: size and duration text at 1,048,576 characters,
  and size/duration unit names at 1,024 characters. Oversized attacker-supplied
  text fails before unbounded scanning or normalization.
- Hardened clock notation: hours and minutes must be whole plain numbers, the
  final seconds component may be fractional, and exponent markers or signs
  inside any component are rejected. The existing `MM:SS`, `HH:MM:SS`, range
  checks, and leading whole-duration sign behaviour are unchanged.
- Extended duration records with `months` (30 days) and `years` (365 days) in
  addition to the existing week/day/hour/minute/second/subsecond fields and the
  `{ value, unit }` form. All previously accepted records keep their results.
- Rejected consecutive bare numbers separated only by whitespace (for example
  `1 000s`, `1 2m`, or `1 and 2`) as ambiguous digit-grouping instead of
  silently summing them. A single trailing bare number after a unit, such as
  `1h 2`, remains valid, and a single bare number still means seconds.
- Added finite guards to size/duration `precision` and `max_units` option
  normalization so non-finite numeric option values fail through the normal
  catchable error path before rounding or Cartesian limits are applied.
- Preserved SI/IEC byte units, SI/IEC bit units, plural and separator-insensitive
  long names, rounding promotion, negative values, compact/worded/clock/ISO
  duration parsing, and all duration formatting modes.

## Tests

Existing suites remain untouched and pass:

- `tests/sys_bytesize_test.rb`: 14/14 passing.
- `tests/sys_bytesize_edge_cases_test.rb`: 21/21 passing.

New canonical suites:

- `tests/sys_bytesize_slice3_edge_test.rbl` (5 tests): malformed size numbers
  (including bare trailing and incomplete `e`/`E` exponent markers), malformed
  duration numbers, unknown/oversized units, BOM tolerance, finite guards,
  clock strictness, ISO order/fraction rejection, invalid option records,
  invalid precision/max-unit/base values, explicit-unit conflicts, and
  month/year record fields.
- `tests/sys_bytesize_slice3_spec_test.rbl` (9 tests): full SI/IEC byte and bit
  unit tables, round-trip conversion/formatting, case and separator aliases,
  plural long names, precision/spacing/base/units options, promotion at
  boundaries, negative values, conversion/comparison agreement, compact and
  worded duration grammar, clock boundaries and fractional seconds, ISO 8601
  durations, and clock/ISO/default/long format round-trips.
- `tests/sys_bytesize_slice3_contract_test.rbl` (6 tests): record field
  precedence and input immutability, unitless byte/second defaults, negative
  zero handling, explicit unit alias conversions, duration mode aliases, and
  uniform rejection of invalid value/option shapes.
- `tests/sys_bytesize_slice3_hardening_test.rbl` (7 tests): invalid comparison
  operands, non-finite numeric inputs across the public API, unknown/typed
  duration record fields, size record shape validation, whitespace/BOM and
  digit-separator edge cases, format option precedence and unit conflicts, and
  negative/fractional duration formatting round-trips.
- `tests/sys_bytesize_slice3_stress_test.rbl` (4 tests): 4,000 repeated
  parse/format cycles, 5,000-component mixed duration strings, 2,000-component
  compact duration strings, oversized unit and text rejection, 1.1M-character
  input caps, extreme finite values at maximum precision, and 3,000 comparison
  cycles.
- `tests/sys_bytesize_slice3_realworld_test.rbl` (8 tests): incomplete exponent
  markers, separator-only units, record conversion precedence and large finite
  bounds, duration abbreviation/plural aliases, lowercase/comma/fractional ISO
  forms, SI/IEC promotion boundaries, clock/ISO precision round-trips, and
  cross-shape comparison agreement.
- `tests/sys_bytesize_slice3_adversarial_test.rbl` (10 tests): whitespace
  digit-grouping rejection, size/duration numeric grammar edges, clock strict
  ranges and non-final fractions, ISO order/uniqueness/week/fraction rules,
  unit alias collisions and plural boundaries, record/option validation, BOM
  placement, formatting boundaries, clock/ISO round-trips, and bounded
  deterministic parse/format stress.
- `tests/sys_bytesize_test.rbl` (7 tests): canonical nominal/edge coverage for
  separator-insensitive size aliases, plural long names, explicit-unit
  conflicts, malformed size tokens, month/year duration records and unit
  aliases, ambiguous bare-number grouping, duration formatting modes and
  options, BOM handling, lowercase ISO input, sign boundaries, and malformed
  ISO/clock grammar.

## Slice 3 remediation

A final remediation pass tightened two remaining specification and range
boundaries without changing any public API result for valid inputs:

- ISO decimal fractions are now tracked by decimal syntax as well as numeric
  value. `P1.0Y2M` and `PT1.0H2M` are rejected because the decimal point still
  makes the first component a fraction, even though `1.0` is integral. Final
  fractions such as `P1.0Y`, `PT1.0S`, and `P0.0D` remain valid.
- The text `to_bits` path and the `bits` branch of `format_size` now pass their
  multiplied result through the finite-size guard, so bit overflow is rejected
  through the normal catchable package error path rather than surfacing a raw
  non-finite value.
- `tests/sys_bytesize_slice3_remediation_test.rbl` (3 tests) covers the ISO
  zero-valued fraction placement rule, zero-exponent forms such as `0e999`,
  additional malformed exponent tokens, clock zero-valued final fractions, and
  finite/overflow behavior of bit conversions.

## Canonical source mirror

`src/sys_bytesize.rbl` is the canonical entry point and is an identical mirror
of the hardened `src/sys_bytesize.rb`. Package-level
`modules/sys_bytesize.rbl` and repository-level `modules/sys_bytesize.rbl`
symlinks mirror the existing `.rb` module links. `package.json` and `rb.toml`
point `main`/`entry` at the canonical `.rbl` file.

## Final auto-remediation pass

A final pass verified the package with `ops-core/verify.sh` and tightened one
remaining resource-boundary gap without changing any valid-input result:

- The size and duration text caps (1,048,576 characters) are now enforced on
  the raw input before BOM stripping and trimming. Previously an attacker
  could pad a short value with an unbounded run of leading whitespace and slip
  past the post-trim cap. Such inputs now fail through the normal catchable
  error path, while normal leading/trailing whitespace still parses.
- `tests/sys_bytesize_slice3_final_edge_test.rbl` (7 tests) adds coverage for
  separator-insensitive and plural unit aliases, exponent spellings and sign
  boundaries, signed/fractional duration record fields, subsecond/clock/ISO/
  long formatting boundaries, option precedence, cross-shape comparisons,
  malformed size/duration grammar, and the raw-length pre-trim cap.

All pre-existing source files and test suites are preserved; the `.rbl` source
and the mirrored `.rb` source remain byte-for-byte identical.

## Supplemental edge pass

A further read-only review of the hardened implementation found no remaining
blocker, so this pass only adds regression coverage for paths that were not yet
pinned by an explicit suite:

- `tests/sys_bytesize_slice3_supplemental_test.rbl` (6 tests) covers alias
  equivalence across `parse_size`/`to_bytes`/`to_bits`/`compare_sizes`,
  separator-only and malformed alias unit rejection, plain-number duration
  units and additive duration records, unknown option-field tolerance versus
  invalid unit shapes, fractional long/clock/ISO formatting round-trips, and a
  bounded 1,500-iteration repeated alias parse/format stress loop.
- No source or public API changes were required; existing source files, the
  canonical `.rbl` mirror, manifests, README, and all earlier test suites are
  preserved unchanged.

## Resource-boundary and BOM consistency pass

A further edge-case review found two remaining gaps on the duration parser's
explicit-unit plain-number path:

- The 1,048,576-character raw text cap is now checked before the explicit-unit
  fast path in `parse_duration`. A short numeric value padded with an unbounded
  run of leading whitespace (or leading zeros) can no longer reach
  `to_number` through `parse_duration(text, unit)` without hitting the bound.
- `_sbd_plain_number` now strips an optional UTF-8 BOM after trimming, matching
  the size parser. This means a BOM-prefixed plain number such as `"\uFEFF90"`
  combined with an explicit unit (`"m"`) is converted with that unit instead of
  falling through to the general text parser and silently dropping the unit.
  Text that already carries its own unit, such as `"5s"` with `"minutes"`,
  keeps the established behaviour of using the embedded unit.
- `tests/sys_bytesize_slice3_resource_edges_test.rbl` (3 tests) pins BOM plus
  explicit-unit conversion, the raw cap on padded and zero-padded explicit-unit
  text, and valid explicit-unit boundaries below the cap. No public API results
  for valid, bounded inputs changed.

## Explicit-unit option consistency pass

A final option-validation review found one remaining malformed-input gap in
`format_size`: an explicit `unit` field that was empty or whitespace-only was
silently treated as the byte unit, producing output such as `"1500 B"` instead
of using the normal default unit selection. Duration formatting rejects empty
explicit units, and size `to_bytes`/`to_bits` already treat an empty optional
unit as omitted.

- `format_size` now treats empty and whitespace-only explicit `unit` values as
  omitted, matching the optional-unit convention used by the other conversion
  paths. Non-text explicit-unit values continue to fail through the normal
  catchable error path, and an empty or whitespace-only *text mode* option still
  means "use the default format".
- `tests/sys_bytesize_slice3_option_edges_test.rbl` (5 tests) pins the empty
  option-unit fallback alongside signed/fractional/exponent size and duration
  grammar, ISO/clock final-fraction boundaries, formatting promotion, and a
  bounded 1,500-iteration mixed parse/convert/format/clock/ISO stress loop.
- No valid-input result or public API surface changed.

## Robustness and finite-format guard pass

A final Slice 3 pass preserved every public API result for valid, bounded
inputs while tightening non-finite formatting intermediates and adding one more
canonical edge suite:

- `_sbs_format_number` now checks the `value * 10^precision` scaling product
  before rounding. Explicit-unit size formats such as a maximum finite byte
  count rendered in bytes now fail through the normal catchable package error
  path instead of leaking a non-finite value into number formatting.
- `_sbd_round`, `_sbd_format_clock`, and `_sbd_format_iso` now check their
  scale products before rounding, and `_sbd_format_in_unit` checks its division
  result. Huge finite durations whose clock/ISO/sub-unit scaling would overflow
  are rejected consistently; ordinary bounded formatting, including very large
  finite day/byte outputs, is unchanged.
- Explicit unit arguments remain strict: a UTF-8 BOM is tolerated only at the
  outer boundary of size/duration text, not inside a separately supplied unit
  name. This preserves the existing adversarial BOM-placement contract.
- `tests/sys_bytesize_slice3_robustness_test.rbl` (6 tests) covers exponent and
  unit-alias interplay (`1eB`, `1e3eB`, `1e-3 KiB`, malformed exponent tails),
  duration exponent grammar, record/option validation consistency, clock and
  ISO inner boundaries, BOM placement, explicit-unit BOM rejection, and
  finite-format overflow guards with finite-output preservation.
- No existing source file or test suite was deleted; the canonical `.rbl`
  source and `.rb` mirror remain byte-for-byte identical. The new suite passes
  `rb lint` and `rb format --check`.

## Verification

- `rb test tests/sys_bytesize_test.rb`: 14/14 passing.
- `rb test tests/sys_bytesize_edge_cases_test.rb`: 21/21 passing.
- `rb test tests/sys_bytesize_slice3_edge_test.rbl`: 5/5 passing.
- `rb test tests/sys_bytesize_slice3_spec_test.rbl`: 9/9 passing.
- `rb test tests/sys_bytesize_slice3_contract_test.rbl`: 6/6 passing.
- `rb test tests/sys_bytesize_slice3_hardening_test.rbl`: 7/7 passing.
- `rb test tests/sys_bytesize_slice3_stress_test.rbl`: 4/4 passing.
- `rb test tests/sys_bytesize_slice3_realworld_test.rbl`: 8/8 passing.
- `rb test tests/sys_bytesize_slice3_adversarial_test.rbl`: 10/10 passing.
- `rb test tests/sys_bytesize_test.rbl`: 7/7 passing.
- `rb test tests/sys_bytesize_slice3_remediation_test.rbl`: 3/3 passing.
- `rb test tests/sys_bytesize_slice3_final_edge_test.rbl`: 7/7 passing.
- `rb test tests/sys_bytesize_slice3_supplemental_test.rbl`: 6/6 passing.
- `rb test tests/sys_bytesize_slice3_resource_edges_test.rbl`: 3/3 passing.
- `rb test tests/sys_bytesize_slice3_option_edges_test.rbl`: 5/5 passing.
- `rb test tests/sys_bytesize_slice3_robustness_test.rbl`: 6/6 passing.
- `rb lint` and `rb format --check` on the source, canonical mirror, the final
  edge suite, and the robustness suite: clean. The preexisting
  `tests/sys_bytesize_slice2_hardening_test.rbl` passes lint and tests, but the
  v0.16.1 formatter reports it would reformat even though `rb format` makes no
  change (formatter idempotence quirk, not a content issue).
- `bash ops-core/verify.sh sys_bytesize target-repo`: exit 0,
  `[PASS] Package 'sys_bytesize' passed delta verification (24 test file(s)).`

No `[BLOCKED_BY_CORE]` items were encountered. No FFI shims, placeholders,
native extensions, or external processes were introduced.

## Attribution

Unit semantics continue to follow the MIT-licensed JavaScript `bytes` package,
Python `humanfriendly`, and Rust `humansize` projects, the BSD-3-Clause Go
`time.ParseDuration` grammar, and ISO 8601 duration notation. The implementation
remains original pure Redblue with no copied upstream source and no FFI.
