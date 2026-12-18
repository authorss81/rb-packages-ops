# math_fft

Pure Redblue Fast Fourier Transform. The package provides forward and inverse
transforms, zero-frequency spectrum shifting, and magnitude spectra without
any FFI, C shim, or host dependency.

Concept id: `math_math_fft`

## Install and import

The package exposes the module `math_fft` from `src/math_fft.rb`.

```redblue
import math_fft to F
```

## Representation

A complex value may be written as a number, a two-element list
`[real, imag]`, or a record `{real, imag}`. Transform results are always
lists of `{real, imag}` records. Transforming an empty list returns an empty
list.

Power-of-two lengths use an iterative Cooley-Tukey radix-2 transform. Other
lengths use a direct DFT, so every list length is supported and the output
length always equals the input length.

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
  `magnitude_spectrum` all return fresh lists.
- Empty inputs return empty lists, and single-sample inputs are transformed
  without special cases around the length.
- Every length is supported: power-of-two lengths use the radix-2 path and all
  other lengths use the direct DFT path. The output length always matches the
  input length.
- The zero-frequency bin equals the sum of the samples. For real signals the
  spectrum is conjugate-symmetric and the Parseval energy identity holds.
- `fft_shift` rolls the list by `floor(length / 2)`. Rolling twice restores an
  even-length spectrum; for odd lengths it rolls by `length - 1`, matching
  `numpy.fft.fftshift`. It also works on lists of arbitrary values because it
  only reorders items.
- The transform rejects non-finite numbers defensively, even though the
  Redblue runtime normally raises before non-finite values can be constructed.

## Error behavior

Non-list signals, samples that are not finite numbers or valid complex values,
records missing a numeric `real` or `imag` field, and complex lists that do not
contain exactly two numeric parts raise a Redblue runtime error. Messages name
the offending sample position, for example `signal[2]`. Tests exercise these
paths with `try` / `catch`.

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

The Slice 3 helper guard suite pins the internal numeric helpers: power-of-two
classification rejects non-number forms without raising, `log2` and bit
reversal reject malformed indices through the package error path, complex
coercion normalizes scalar/pair/record forms, and the complex arithmetic
helpers preserve their identities. It also confirms that direct arbitrary-value
`fft_shift` reordering remains validation-free and that public transforms stay
correct after a guarded helper failure.

The Slice 3 adversarial suite adds closed-form two-point transforms, zero-signal
spectra for every length through sixteen, exact short `fft_shift` permutations,
conjugate symmetry up to length sixty-four, a 997-sample prime-length round
trip, a 2048-sample radix-2 constant signal, and exhaustive shape-predicate
coverage including large power-of-two classification.

The Slice 3 final edge suite adds negative-zero complex records, nested empty
pair rejection for every transform, closed-form two-bin inverse transforms,
DC-spike shift placement with repeated-shift identity, complex cancellation in
the magnitude spectrum, zero-signal magnitudes for lengths zero through six,
and explicit rejection of invalid lengths by the exported radix-2 helper.

The final Slice 3 hardening suite adds an impulse at the last direct-path
index, pair-valued record-field rejection for every transform, a closed-form
single-bin negative-imaginary inverse, two-element shifts of invalid elements,
complex direct-path magnitude checks, and explicit guards on the exported
direct and conjugation helpers.
