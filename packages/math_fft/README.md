# math_fft

Pure Redblue Fast Fourier Transform. The package provides forward and inverse
transforms, zero-frequency spectrum shifting, and magnitude spectra without
any FFI, C shim, or host dependency.

Concept id: `math_math_fft`

## Install and import

The package exposes the module `math_fft` from `src/math_fft.rbl`.

```redblue
import math_fft to F
```

## Representation

A complex value may be written as a number, a two-element list
`[real, imag]`, or a record `{real, imag}`. Transform results are always
lists of `{real, imag}` records. Transforming an empty list returns an empty
list.

Power-of-two lengths from `0` through `4096` use an iterative Cooley-Tukey
radix-2 transform; other lengths use a direct DFT. The output length always
equals the input length. The direct DFT is charged its real work cost `n*n*8`
against a tightened `2_097_152` budget, so non-power-of-two lengths up to `511`
are accepted, while larger non-power-of-two lengths (for example `513`, `997`,
and `4095`) fail with `work budget` before quadratic work begins. Length `512`
is itself a power of two and takes the radix-2 path. Twiddles are precomputed
once per transform and the inner loop accumulates scalars, keeping accepted
direct transforms bounded in both work and allocation count.

## API

### `fft(signal)`

Returns the forward discrete Fourier transform using the
`exp(-2*pi*i*k*n/N)` convention.

```redblue
set result to F.fft([1, 2, 3, 4])
expect math.abs(result[0].real - 10) < 0.000000001 to be yes
expect math.abs(result[1].real + 2) < 0.000000001 to be yes
expect math.abs(result[1].imag - 2) < 0.000000001 to be yes
```

### `ifft(spectrum)`

Returns the inverse transform, normalized by `1/N`, so
`ifft(fft(values))` recovers the original values.

```redblue
set restored to F.ifft(F.fft([3, -1, 4, 1]))
expect math.abs(restored[0].real - 3) < 0.000000001 to be yes
```

### `fft_shift(spectrum)`

Rolls a spectrum by `floor(length / 2)`, moving the zero-frequency bin to the
center. This matches `numpy.fft.fftshift`.

```redblue
set shifted to F.fft_shift([0, 1, 2, 3])
expect shifted to be [2, 3, 0, 1]
```

### `magnitude_spectrum(signal)`

Transforms the signal and returns the magnitude `sqrt(real*real + imag*imag)`
of every bin.

```redblue
set magnitudes to F.magnitude_spectrum([1, 0, 0, 0])
expect math.abs(magnitudes[0] - 1) < 0.000000001 to be yes
```

## Edge cases and guarantees

- Inputs are never modified. `fft`, `ifft`, `fft_shift`, and
  `magnitude_spectrum` all return fresh lists; `fft_shift` deeply copies
  nested arbitrary elements so its output does not share mutable records or
  lists with its input.
- Empty inputs return empty lists, and single-sample inputs are transformed
  without special cases around the length.
- Power-of-two lengths from `0` through `4096` use the radix-2 path; other
  lengths use the direct DFT path subject to the real-work budget described
  above. Output length always matches input length.
- The zero-frequency bin equals the sum of the samples. For real signals the
  spectrum is conjugate-symmetric and the Parseval energy identity holds.
  Direct-path twiddle phase indices are reduced modulo the signal length before
  indexing the precomputed twiddle tables, so only small bounded angles feed
  the trigonometric functions.
- Output zeros are normalized to canonical `0` (signed zero is folded) so
  equality checks are deterministic.
- `fft_shift` rolls the list by `floor(length / 2)`. Rolling twice restores an
  even-length spectrum; for odd lengths it rolls by `length - 1`, matching
  `numpy.fft.fftshift`. Within the uniform public input cap of `4096` elements
  it works on lists of arbitrary leaf values because it only reorders and
  copies items; cloned records must have valid non-reserved ASCII identifier
  keys, and shared-alias expansion is charged against a global node budget
  before children are enqueued.
- The transform rejects non-finite numbers defensively, even though the
  Redblue runtime normally raises before non-finite values such as `0/0`,
  `1/0`, or `1e309` can be constructed.
- Redblue `is` is numeric value equality, including `-0.0 is 0` and
  `4.0 is 4`; the finite/integer/zero helpers rely on that semantics and the
  test suite pins it explicitly.

## Error behavior

Non-list signals, samples that are not finite numbers or valid complex values,
records missing a numeric `real` or `imag` field, complex lists that do not
contain exactly two numeric parts, over-limit lengths, and direct transforms
over the work budget raise a catchable Redblue `Runtime failure` whose message
contains the `math_fft:` package prefix and a specific reason. Messages name
the offending sample position, for example `signal[2]`. Validation fails through a
dedicated failure helper that raises a catchable runtime failure, and callers
recover with `try` / `catch error of Runtime failure`. Arithmetic overflow during a
transform is reported as a non-finite result instead of being misclassified by
substring matching.

## Attribution

The API semantics follow `numpy.fft` (BSD-3-Clause),
https://github.com/numpy/numpy, and the public-domain Cooley-Tukey radix-2
algorithm. This package is an original pure Redblue implementation.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_fft_test.rb
rb test tests/math_fft_hardening_test.rb
rb test tests/math_fft_slice3_edge_test.rbl
rb test tests/math_fft_slice3_spec_test.rbl
rb test tests/math_fft_slice3_stress_test.rbl
rb test tests/math_fft_slice3_extended_hardening_test.rbl
rb test tests/math_fft_slice3_hardening_extra_test.rbl
rb test tests/math_fft_slice3_contract_test.rbl
rb test tests/math_fft_slice3_helper_guard_test.rbl
rb test tests/math_fft_slice3_adversarial_test.rbl
rb test tests/math_fft_slice3_final_edge_test.rbl
rb test tests/math_fft_slice3_hardening_final_test.rbl
rb test tests/math_fft_slice3_postresume_test.rbl
rb test tests/math_fft_slice3_resume_final_test.rbl
rb test tests/math_fft_slice3_review_edge_test.rbl
rb test tests/math_fft_review_fixes_test.rbl
rb test tests/math_fft_slice3_final_invariants_test.rbl
rb test tests/math_fft_slice3_edge_final_fixes_test.rbl
rb test tests/math_fft_slice3_resumed_completion_test.rbl
rb test tests/math_fft_review_round4_hardening_test.rbl
rb test tests/math_fft_review_round5_hardening_test.rbl
rb test tests/math_fft_review_round6_hardening_test.rbl
rb test tests/math_fft_slice3_resume_gapfill_test.rbl
rb test tests/math_fft_slice4_adversarial_guard_test.rbl
rb test tests/math_fft_slice4_edge_completion_test.rbl
rb test tests/math_fft_slice3_edge_hardening_r10_test.rbl
rb test tests/math_fft_review_final_hardening_test.rbl
rb test tests/math_fft_slice3_resumed_edge_completion_test.rbl
```

The original suite covers nominal transforms, hand-computed values, error
paths, and spectrum helpers. The Slice 2 hardening suite adds round trips for
every length from zero through seventeen, complex input, malformed samples,
non-list inputs, immutability, DC/Nyquist bins, conjugate symmetry, Parseval
energy, spectrum shifting edge cases, and deterministic stress round trips for
1024 samples and a 97-sample prime length.

The Slice 3 suites are additive and use canonical `.rbl` files. They add a
larger malformed-sample matrix, non-list rejection across every public entry
point, scalar/pair/record equivalence, signed-zero and fractional inputs,
direct roll checks for `fft_shift` on lengths one through thirteen, arbitrary
element shifting, complex-input immutability, literal DFT reference vectors for
radix-2 and direct lengths, the impulse shift theorem, cosine/sine bin
placement, circular convolution, complex Parseval and linearity identities,
DC/Nyquist sums, single-bin inverse exponentials, odd-length conjugate
symmetry, complex round trips for lengths eighteen through forty, selected
lengths up to 512, a 120-signal deterministic Lehmer sweep, 1024-sample
constant/impulse structure, and large even/odd spectrum shifts.

The Slice 3 extended hardening suite adds nested malformed sample shapes,
defensive `_fft_is_finite_number` probes for every non-number kind,
scalar/pair/record equivalence for lengths one through twenty-four, exhaustive
round trips for every length from forty-one through ninety-six, constant
complex signals, inverse transforms of all-zero spectra, complex magnitude
checks, malformed samples at every position with immutability assertions, and
`fft_shift` composition over lengths one through twelve. The Slice 3 extra
hardening suite adds mixed representation checks, pair/record acceptance for
`ifft` and `magnitude_spectrum`, singleton float round trips, signed-zero-like
complex values, record-preserving shifts, malformed-sample immutability, and
non-list rejection.

The Slice 3 contract suite verifies that every transform bin exposes exactly
`real` and `imag` fields, that repeated calls are deterministic, that the
module stays usable after rejected inputs, and that the exported shape
predicates classify pair and record samples correctly.

The Slice 3 helper guard suite verifies malformed-sample rejection with the
package error prefix, non-list rejection across all entry points, the direct
work-budget boundary (`513`, `997`, and `1000` rejected, `511` accepted), maximum-length
`4096`/`4097` boundaries, overflow failures, near-max finite magnitude
handling, public sample-form equivalence, arbitrary-value `fft_shift`, and
recovery after rejected calls.

The Slice 3 adversarial suite adds closed-form two-point transforms, zero-signal
spectra for every length through sixteen, exact short `fft_shift` permutations,
conjugate symmetry up to length sixty-four, a 509-sample prime-length round
trip, a 2048-sample radix-2 constant signal, and exhaustive shape-predicate
coverage including large power-of-two classification.

The Slice 3 final edge suite adds negative-zero complex records, nested empty
pair rejection for every transform, closed-form two-bin inverse transforms,
DC-spike shift placement with repeated-shift identity, complex cancellation in
the magnitude spectrum, zero-signal magnitudes for lengths zero through six,
and recovery after malformed public calls.

The final Slice 3 hardening suite adds an impulse at the last direct-path
index, pair-valued record-field rejection for every transform, a closed-form
single-bin negative-imaginary inverse, two-element shifts of invalid elements,
complex direct-path magnitude checks, and typed package-error checks.

The post-resume Slice 3 suite adds boolean and nested pair rejection for
`fft`, `ifft`, and `magnitude_spectrum`, closed-form single-bin inverse phases
at four bins, modular `fft_shift` permutations for odd lengths 31 and 33, and
mixed scalar/pair/record magnitude checks.

The resume-final Slice 3 suite covers the modulo-reduced twiddle phase index in the
direct DFT path at a prime length, wrapped complex-record pair rejection for
every public entry point, non-conjugate inverse spectra, singleton invalid
`fft_shift` elements, opposite-scale magnitude parts, and normalized helper
results. The review-edge suite covers the exact maximum length `4096`, the
`4097` rejection, maximum-length shifts, and hypot overflow boundaries. The
review-fixes suite covers non-finite construction barriers, direct-budget
rejection at `4095` and tightened `513`/`997`/`1000` boundaries without
relabeling validation errors as overflow, `fft_shift` deep-copy/non-aliasing
behavior with strict identifier keys, repeated `fft` result independence,
numeric `is` equality semantics, validated arithmetic and checked transform
helpers, log2/bit-reverse range invariants, bounded direct-transform timing,
and error-state guards that cannot swallow boolean-`no` or non-text failures.
The final-invariants suite adds the even-length frequency-shift theorem through
`fft` and `ifft`, deep-copied aliased records with unusual field names and
signed-zero normalization in `fft_shift`, minimum-subnormal magnitude handling,
and package-error rejection of deque samples for every transform entry point.

The final resumed-completion suite adds boolean/nothing/empty-record field
rejection with package-prefixed position errors and input preservation for
`fft` and `ifft`, boolean and `nothing` leaves preserved through `fft_shift`
plus empty-key record rejection, near-maximum finite `magnitude_spectrum`
inputs with boolean field rejection, and bounded `_fft_is_power_of_two`
rejection for over-limit values.

The round 6 review hardening suite checks that `fft` and `fft_shift` agree on
valid and over-wide record acceptance, covers non-identifier record keys and
boolean/`nothing`/text/numeric leaves through `fft_shift`, exercises the direct
helper key-budget scope, and verifies that `ifft` overflow retries do not
double-charge the key budget.

The resumed Slice 3 gap-fill suite adds one boundary case per public entry
point: a malformed sample named at the final index of a maximum-length (4096)
`fft` signal, `ifft` normalization of a maximum-length flat spectrum to a unit
delta, an exact modular `fft_shift` roll at the largest odd supported length
(4095) plus rejection at 4097, and closed-form `magnitude_spectrum` checks for
an alternating 512-sample signal and a final-index nine-sample impulse.

The Slice 4 adversarial suite adds capability-token guard checks, clock failure/regression rejection, lease expiry recovery, empty-record cloning, and exact clone depth/node-budget boundaries. The Slice 4 edge-completion suite adds maximum direct-length malformed-index checks for `fft`, final-index deque rejection for `ifft`, DEL control-character key rejection in nested `fft_shift` records, and maximum-length boolean rejection for `magnitude_spectrum`.

The Slice 3 round 10 edge-hardening suite adds prime-length (11-sample) closed-form checks: single-peak complex exponentials for `fft`, a single-bin inverse phase table for `ifft`, and a two-tone closed-form magnitude table for `magnitude_spectrum`. It also verifies that `fft` isolates opaque extra record metadata while rejecting a malformed final prime index, that `ifft` and `magnitude_spectrum` name malformed final prime indices and recover, and that `fft_shift` rolls fifteen mixed-type markers, preserves the input, and releases module state after nesting-depth and node-budget failures.

The resumed edge-completion suite adds one further case per public entry point: minimum-subnormal direct-path `fft` values plus top-level deque rejection, subnormal underflow normalization and empty-record tail rejection for `ifft`, independent deep copies of aliased child lists within one `fft_shift` record plus public nesting-depth rejection, and odd direct-path subnormal `magnitude_spectrum` values with top-level deque rejection.
