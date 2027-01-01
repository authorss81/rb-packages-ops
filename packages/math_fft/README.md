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
  deep-copies items. Boolean (`yes`/`no`), `nothing`, text (including unicode),
  finite numeric, list, and record values keep their types; cloned records must
  have valid non-reserved ASCII identifier keys. Shared-alias expansion is
  charged against a fresh per-invocation node budget (`100000` nodes, nesting
  depth `64`) before children are enqueued. There is no shared cross-call clone
  budget to exhaust.
- Transforms are pure and use per-invocation state only. There is no
  module-global single-flight guard, clock marker, or shared key-inspection
  budget; rejected, interleaved, or repeated calls cannot wedge, poison, or drain
  state for later calls.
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
for f in tests/*.rbl; do rb test "$f"; done
```

The core suites cover nominal transforms, hand-computed and literal-DFT
reference vectors, round trips across radix-2 and direct lengths, malformed
inputs, immutability, DC/Nyquist bins, conjugate symmetry, Parseval energy,
complex records/pairs, spectrum shifting, and magnitude spectra.

The property and boundary suite (`math_fft_property_boundaries_test.rbl`)
compares `fft` and `ifft` against a naive DFT across deterministic
pseudo-random and fixed lengths, sweeps odd and large direct-path lengths via
closed-form impulse phases, pins the `511`/`512`/`513` direct/radix/budget
boundaries, verifies `fft_shift` type preservation for booleans, unicode text,
nested records, and catchable non-finite construction failures, exercises
17-field aliased records at scale without shared-budget exhaustion, and checks
pure-call isolation across interleaved calls and recoverable failures.

The remaining `.rbl` suites add specification vectors, direct/radix stress and
timing checks, maximum-length (`4096`/`4097`) boundaries, overflow and
near-maximum finite inputs, malformed-sample positions, record key identifier
and reserved-name rejection, nesting-depth/node-budget failures with recovery,
signed-zero normalization, and alias-independent outputs. All tests exercise
the public module surface and do not depend on private guard or budget helpers.
