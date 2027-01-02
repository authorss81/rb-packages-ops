# math_fft — Slice 3 Hardening Ledger

Package: `packages/math_fft` (pkg-math-166)
Concept: `math_math_fft`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs and all
existing tests are preserved unchanged. The existing `.rb` test suites remain
runnable and are not modified; the source receives only additive internal
guards. New test files use the canonical `.rbl` extension. The package stays
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

## Source review

`src/math_fft.rb` already provides the Slice 3 behavior required by the
README contract. Slice 3 adds additive guards around the internal numeric
helpers so direct helper calls fail through the package error path instead of
leaking generic runtime errors:

- Every sample is validated before any arithmetic: finite number, exactly
  two finite numeric parts, or a record with finite numeric `real` and `imag`
  fields. Extra record fields are ignored and never inspected.
- Non-list inputs are rejected by `fft`, `ifft`, `magnitude_spectrum`, and
  `fft_shift`; `fft_shift` accepts arbitrary element values because it only
  reorders them.
- Empty lists return fresh empty lists, single samples work without special
  cases, and every length is supported through the radix-2 or direct DFT path.
- `ifft` normalizes by `1/N`, `fft_shift` follows `numpy.fft.fftshift` roll
  semantics, and `magnitude_spectrum` returns non-negative magnitudes.
- Inputs are never mutated; transform outputs are fresh lists of `{real,
  imag}` records.
- `_fft_is_power_of_two` returns `no` for non-number, negative, and
  non-integer forms; `_fft_log2` and `_fft_bit_reverse` reject malformed
  values through the package error path. Public transform behavior is
  unchanged because these helpers are only reached with validated lengths.
- `_fft_is_complex` is an additive exported predicate that recognizes exactly
  the documented sample forms (finite number, two-part numeric list, or
  `{real, imag}` record with numeric fields) and returns `no` without raising
  for every other shape. It does not alter transform behavior.

## Tests

Existing suites (preserved unchanged):

- `tests/math_fft_test.rb` — 35 tests, all passing.
- `tests/math_fft_hardening_test.rb` — 23 tests, all passing.

New Slice 3 suites (canonical `.rbl`):

- `tests/math_fft_slice3_edge_test.rbl` — 12 tests:
  - a 30-entry malformed-sample matrix applied to `fft`, `ifft`, and
    `magnitude_spectrum`, covering `nothing`, booleans, text, empty records,
    missing fields, string/list/record field values, wrong list lengths, and
    nested lists;
  - non-list rejection across every public transform;
  - scalar/pair/record equivalence, including records with extra metadata;
  - signed zero and fractional samples with DC and round-trip checks;
  - `fft_shift` direct-roll checks for lengths one through thirteen plus the
    even/odd double-shift identities;
  - arbitrary-element shifting without validation and source immutability;
  - complex-input immutability across forward, inverse, and magnitude paths;
  - single-sample, two-sample, malformed-prefix, and empty-input boundaries;
  - mixed scalar/pair/record representations within one signal, including the
    magnitude path;
  - moderate fractional and large finite samples with DC and round-trip checks.
- `tests/math_fft_slice3_spec_test.rbl` — 9 tests:
  - literal DFT reference vectors for ramps, alternating data, primes, complex
    samples, and even direct lengths;
  - the shifted-impulse twiddle-factor theorem for lengths 2 through 16;
  - cosine and sine tone bin placement;
  - the circular convolution theorem;
  - Parseval energy for complex non-power-of-two signals;
  - linearity over complex coefficients;
  - DC and Nyquist direct sums for complex signals;
  - inverse of a single nonzero bin as a complex exponential;
  - conjugate symmetry for a real odd-length signal.
- `tests/math_fft_slice3_stress_test.rbl` — 5 tests:
  - complex round trips for every length from 18 through 40;
  - real round trips for selected lengths up to 512 on both transform paths;
  - a 120-signal deterministic Lehmer generator sweep with DC and round-trip
    checks;
  - 1024-sample constant and impulse structure with flat magnitude spectra;
  - large even/odd spectrum shifts with roll permutation checks.
- `tests/math_fft_slice3_extended_hardening_test.rbl` — 8 tests:
  - nested malformed sample shapes rejected across every transform;
  - defensive `_fft_is_finite_number` probes for every non-number kind;
  - scalar/pair/record equivalence for lengths one through twenty-four;
  - exhaustive round trips for every length from forty-one through ninety-six;
  - constant complex signals, all-zero inverse spectra, and complex magnitude
    checks;
  - malformed samples at every position with immutability assertions;
  - `fft_shift` composition over lengths one through twelve.
- `tests/math_fft_slice3_hardening_extra_test.rbl` — 9 tests:
  - mixed scalar/pair/record inputs; `ifft` and `magnitude_spectrum` accepting
    pair and record forms;
  - singleton negative/float round trips and signed-zero-like complex values;
  - record-preserving shifts, malformed-sample immutability, and non-list
    rejection at every entry point.
- `tests/math_fft_slice3_contract_test.rbl` — 4 tests:
  - every transform bin exposes exactly `real` and `imag` fields;
  - repeated transforms are deterministic;
  - the module remains usable after rejected inputs;
  - exported shape predicates classify pair and record samples correctly.
- `tests/math_fft_slice3_helper_guard_test.rbl` — 10 tests:
  - power-of-two classification over valid lengths and non-power forms;
  - malformed non-number probes return `no` without raising;
  - exact `_fft_log2` results for powers of two and rejection of malformed
    values;
  - bit-reversal permutation vectors for widths zero through four plus
    malformed index/width rejection;
  - complex coercion for scalar, pair, and record forms and rejection of every
    malformed form through the package error path;
  - complex arithmetic helper identities for add, subtract, multiply, scale,
    and double conjugation;
  - arbitrary-value `fft_shift` reordering without validation or mutation;
  - public transforms stay correct after guarded helper failures.
- `tests/math_fft_slice3_adversarial_test.rbl` — 8 tests:
  - closed-form two-point transforms and inverse round trips;
  - zero-signal forward, inverse, and magnitude spectra for lengths zero
    through sixteen;
  - exact `fft_shift` permutations for lengths zero through six and
    arbitrary-element shifts without mutation;
  - conjugate symmetry for real even and odd lengths up to sixty-four,
    including the even-length Nyquist bin;
  - a 997-sample prime-length direct transform with DC sum and round trip;
  - a 2048-sample radix-2 constant signal with full-spectrum and round-trip
    checks;
  - `_fft_is_complex` and `_fft_is_nonneg_integer` coverage across every
    documented and malformed form;
  - large power-of-two classification up to 2^30 plus nearby non-powers.

## Verification

- `bash ops-core/verify.sh math_fft target-repo` (run from the ops workspace
  root): exit 0,
  `[PASS] Package 'math_fft' passed delta verification (10 test file(s))`.
- New suites: 12/12, 8/8, 9/9, 9/9, 5/5, 4/4, 10/10, and 8/8 passing.
- Preserved suites: 35/35 and 23/23 passing.
- `rb lint` on the modified source and new `.rbl` suites: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

The API semantics follow `numpy.fft` (BSD-3-Clause),
https://github.com/numpy/numpy, and the public-domain Cooley-Tukey radix-2
algorithm. The reference vectors were derived from the standard DFT definition
and cross-checked with Python's `math` module (PSF-2.0). This package is an
original pure Redblue implementation with no copied upstream source, no C/Rust
shims, and no FFI.

## Slice 7 Resume / Review Round 3 Blocker

### [BLOCKED_BY_CORE] Record width cannot be checked before key enumeration

The review requested that `_fft_inspect_record_keys` and the `fft_shift`
deep-clone path reject over-wide records (more than 1024 fields) **before**
calling `keys(record)`, so a hostile million-field record cannot force a full
key-list allocation before the cap rejects it.

In the pinned Redblue v0.42.0 runtime and stdlib there is no pure-language way
to obtain a record's field count without materializing all field names:

- `length(record)` raises `length requires a list or text`; it only measures
  lists, text, and deque-shaped values.
- `keys(record)` and `values(record)` are atomic builtins that clone and
  allocate the full field name/value list before returning; there is no
  bounded or lazy variant and no record-width opcode or property.
- Records are `Value::Record(IndexMap)` values created by `{...}` literals or
  `collections.namedtuple`; they expose no `_fields`-style metadata to the
  language.
- Probing field names with `collections.field` cannot establish absence of
  >1024 arbitrary field names without an unbounded search, and any alternative
  such as `to_text(record)` or `json_stringify(record)` also materializes work
  proportional to the record's full width.

Consequently a conforming pure-Redblue implementation cannot both (a) accept
ordinary records and arbitrary metadata fields up to 1024 wide, as the existing
tests require, and (b) reject records wider than 1024 fields without first
enumerating their keys.

Required core support: a constant-time `record.field_count(record)` (or
`length(record)` returning the field count for records), or a bounded/lazy key
iterator such as `take(keys(record), 1025)` that stops without full key-list
materialization. Once available, both call sites can perform the width check
before `keys(record)` and a regression test can prove that over-wide records
never reach full key allocation.

### Additional Slice 7 edge coverage (passing)

`tests/math_fft_slice7_resume_edge_test.rbl` adds one failure/edge assertion
per public entry point not covered by the existing suites:

- `fft` rejects a deque stored in a record `real` field at a non-zero index;
- `ifft` rejects an opaque matrix stored in a record `imag` field;
- `fft_shift` rejects an over-long (65-character) nested record key without
  mutating the source record;
- `magnitude_spectrum` rejects a malformed record at the final index of a
  17-sample direct-path signal.

Verification: `bash ../ops-core/verify.sh math_fft .` exits 0 over 48 test
files, including the preserved suites and the new Slice 7 suite. The review
round 3 pre-cap key-enumeration fix remains the only `[BLOCKED_BY_CORE]` item.

## Slice 8 / Slice 9 Resumed Edge Coverage (passing)

- `tests/math_fft_slice8_resume_keyword_collection_test.rbl` adds one fresh
  failure/edge assertion per public entry point: mutable defaultdict/counter
  collections rejected as malformed samples for `fft`, `ifft`, and
  `magnitude_spectrum`; mutable collections and newly reserved Rust/C++/C/Lua
  record keys rejected by `fft_shift` without mutating inputs.
- `tests/math_fft_slice9_resume_final_edge_test.rbl` adds top-level opaque and
  mutable collection rejection for all four public entry points, aliased pair
  handling for `fft`, an odd-length negative-imaginary inverse closed form for
  `ifft`, and preservation of a 600-character multi-byte text leaf through
  `fft_shift`.

Verification: `bash ../ops-core/verify.sh math_fft` exits 0 over 52 test files.
