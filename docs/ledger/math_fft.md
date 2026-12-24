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
