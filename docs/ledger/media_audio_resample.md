# media_audio_resample — Slice 2 Hardening Ledger

Package: `packages/media_audio_resample` (pkg-media-104)
Scope: Slice 2 hardening. Existing public API and all 31 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_audio_resample.rb`, mirrored to
`modules/media_audio_resample.rb`):

- Added `_mar_is_finite()` helper using the standard `value is not value`
  (NaN) and `value - value is not 0` (infinity) probes.
- `_mar_rate` now rejects non-finite rates as well as non-positive rates.
- `_mar_count` now rejects non-finite counts; whole-number and positive checks
  are unchanged.
- `_mar_samples` now rejects non-finite sample values in addition to
  non-numeric values.
- Added expansion-factor safety caps: `MAR_MIN_RATE` (0.000000001),
  `MAR_MAX_RATE` (10000000), `MAR_MAX_CHANNELS` (256),
  `MAR_MAX_KERNEL_RADIUS` (128), `MAR_MAX_OUTPUT` (1000000), and
  `MAR_MAX_SINC_WORK` (50000000).
- `_mar_rate` rejects rates below `MAR_MIN_RATE` or above `MAR_MAX_RATE`;
  `_mar_bounded_count` rejects oversized channel counts and sinc radii.
- `_mar_output_length` now checks the output cap before multiplying, avoiding
  floating-point overflow and raw VM errors for extreme rate ratios.
- `resample_sinc` rejects kernel radii and estimated tap counts above the caps
  before entering the inner kernel loop.
- `convert_channels` rejects channel counts above `MAR_MAX_CHANNELS` and
  output expansions above `MAR_MAX_OUTPUT` before allocating output.
- `audio_duration` channel counts use the same bounded validation.
- No public signatures, return shapes, output-length rules, or existing
  behavior were changed for inputs within the caps.

README error behavior now mentions non-finite sample values and rates plus the
documented safety caps.

## Tests

- `tests/media_audio_resample_test.rb` — existing 31 tests (unchanged, passing).
- `tests/media_audio_resample_hardening_test.rb` — 40 tests: empty and
  single-sample inputs, constant-signal preservation, negative/fractional
  samples, edge clamping, immutability, non-integer and floating-point rates,
  rounded output-length contract, per-channel independence, malformed
  containers/values/frames, invalid rates, default-vs-explicit sinc radius,
  radius larger than the sample count, band-limited downsample reconstruction,
  channel duplication/averaging/cycling/grouping, flat-vs-frame conversion,
  duration inference plus mismatch rejection, and regression coverage for tiny
  and huge rates, oversized sinc radii, excessive sinc kernel work, huge
  channel counts, and output-cap/overflow rejection with package-controlled
  error messages.
- `tests/media_audio_resample_stress_test.rb` — new 7 tests: linear identity
  for lengths 0–40, 4096-sample linear upsample bounds, duration preservation
  across six common rate pairs, 256-sample sinc constant preservation across
  seven rate pairs, 1024-sample sinc upsample/downsample tone reconstruction,
  mono→stereo→mono round trips for lengths 0–24, and 512-frame three-channel
  linear/sinc shape and finiteness checks.

## Round 2 Review Fixes

- Frame widths are capped at `MAR_MAX_CHANNELS` before allocation, and both
  resamplers now enforce `frame width * per-channel output frames <=
  MAR_MAX_OUTPUT` before building channel outputs. Equal-rate resampling also
  goes through the same output-length check, so equal-rate frame and mono
  inputs cannot bypass the cap.
- Sinc work is now a global tap budget: the frame path checks
  `output frames * frame width * 2 * radius` before running the kernel, so a
  wide frame cannot multiply the documented work cap by its channel count.
- A lightweight frame-width hint lets over-cap frame lists fail before the
  package validates or copies every sample, keeping rejection cheap.
- Added `MAR_MAX_SAMPLE_MAGNITUDE` (`1e300`) validation so finite but extreme
  samples such as `1.7e308` raise a package-prefixed error instead of reaching
  sinc accumulation or downmix arithmetic and producing a raw VM infinity
  error.
- Added regression tests for the 50x50 frame output-amplification exploit,
  oversized frame widths, unequal per-channel/global sinc work, equal-rate
  frame output caps, and extreme finite sample magnitudes across resampling,
  channel conversion, and duration helpers. The hardening suite is now 44
  tests (82 total across all suites).

## Verification

- `rb test` for all three files: 82/82 passing.
- `bash ops-core/verify.sh media_audio_resample` (run from `ops-core/`):
  exit 0, `[PASS] Package 'media_audio_resample' passed delta verification
  (3 test file(s))`.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Resampling semantics continue to follow librosa (ISC) and SciPy
signal processing (BSD-3-Clause) as recorded in `rb.toml`. This package
remains an original pure Redblue implementation with no copied upstream source
and no FFI shims.

---

# media_audio_resample — Slice 3 Hardening Ledger

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs and all
existing tests from the Slice 2 delivery are preserved. The package remains
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

## Canonical `.rbl` entry

- `src/media_audio_resample.rbl` is now the canonical package entry;
  `package.json` and `rb.toml` point `main`/`entry`/`entrypoint` at it.
- `src/media_audio_resample.rb` is preserved as a byte-for-byte mirror for
  existing callers.
- `modules/media_audio_resample.rbl` resolves to the canonical source and
  `modules/media_audio_resample.rb` is refreshed from the same source.
- The original `.rb` test suites remain unchanged; `.rbl` mirrors were added so
  the canonical toolchain runs the same nominal, hardening, and stress suites.

## Source changes

`src/media_audio_resample.rbl` (mirrored to `src/media_audio_resample.rb` and
the modules copies):

- Split the mono resamplers into validated public helpers and internal `_raw`
  kernels. `_mar_resample_linear_mono` and `_mar_resample_sinc_mono` are
  exported by `export all`, so direct calls now validate samples, sample rates,
  and the optional sinc radius before entering interpolation loops. The public
  functions call the `_raw` kernels after their existing validation, so valid
  public behavior and performance are unchanged.
- Added the same defensive split for `_mar_convert_frame`. Direct calls now
  validate the frame as a finite numeric list, reject an empty frame before any
  channel arithmetic, and bound `target_channels` by `MAR_MAX_CHANNELS`. This
  closes the empty-frame modulo path that could otherwise divide by zero when
  the helper was called directly.
- `_mar_frame_width` now performs the cheap equal-width check across all frames
  before validating and copying sample values, and `_mar_frame_count` performs
  the cheap channel-width check first. Oversized or ragged frames therefore
  fail before their contents are traversed.
- `convert_channels` frame input performs the `from_channels` width check before
  calling `_mar_samples`, so malformed wide frames are rejected without copying
  their values.
- No public function names, signatures, return shapes, output-length rules,
  caps, or results for previously valid inputs were removed or changed.

## Tests

Existing suites (preserved unchanged):

- `tests/media_audio_resample_test.rb` — 31 tests, all passing.
- `tests/media_audio_resample_hardening_test.rb` — 44 tests, all passing.
- `tests/media_audio_resample_stress_test.rb` — 7 tests, all passing.
- Canonical `.rbl` mirrors of all three suites — 82 tests, all passing.

New Slice 3 suites:

- `tests/media_audio_resample_edge_cases_test.rbl` — 15 tests:
  documented minimum/maximum rate boundaries, signed and fractional samples,
  output-length rounding and one-sample clamping, default versus explicit
  `nothing`/eight sinc radius, mono-frame versus flat agreement, mono through
  three-channel round trips, uneven downmix grouping tables, duration at rate
  boundaries and wide frames, immutability of every public function, malformed
  frame-shape matrices, malformed sample-value matrices, direct-helper argument
  validation, integer/float equal-rate copies, empty shapes, and single-sample
  sinc ratios.
- `tests/media_audio_resample_spec_compliance_test.rbl` — 8 tests:
  fractional-position linear interpolation vectors, identical rounded output
  lengths for both resamplers, duration within half an output sample, windowed
  sinc constant preservation across radii and ratios, above-Nyquist rejection
  plus passband-tone reconstruction, channel duplication/averaging/grouping/
  cycling rules, non-integer sinc tone reconstruction up and down, and flat
  versus frame shape preservation with input immutability.
- `tests/media_audio_resample_slice3_stress_test.rbl` — 6 tests:
  linear identity for lengths through 64, 8192-sample linear resampling across
  four rate pairs with duration checks, 2048-sample sinc constant preservation
  over six ratios and two radii, 2048-sample tone reconstruction at 2x and 0.5x,
  600-frame four-channel constant preservation for linear and sinc, and 2000
  sample channel round trips plus 25 repeated conversion cycles.

## Boundary follow-up

- `tests/media_audio_resample_slice3_boundary_test.rbl` — 6 additional tests:
  samples exactly at `MAR_MAX_SAMPLE_MAGNITUDE` are accepted by linear, sinc,
  channel conversion, and duration paths; the exact `MAR_MAX_CHANNELS` width is
  accepted for conversion, inferred duration, and equal-rate frame resampling;
  a single empty frame is rejected by every entry point; mixed flat/nested
  containers and nested sample values are rejected; extreme and near-unity rate
  ratios keep the one-sample output minimum with finite values; and mono channel
  duplication round trips for every width from 1 through 16 in both flat and
  frame shapes.
- No source changes were needed for this follow-up: the existing guards already
  accepted the documented boundaries and rejected the malformed shapes. All
  previously added tests and APIs remain unchanged.

## Verification

- All existing and mirrored suites: 164 passing.
- New Slice 3 suites: 35 passing (199 total across all files).
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  ten test files passing.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Resampling semantics continue to follow librosa (ISC) and SciPy signal
processing (BSD-3-Clause) as recorded in `rb.toml`. This package remains an
original pure Redblue implementation with no copied upstream source and no FFI.

---

# media_audio_resample — Slice 3 Residual Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: residual edge-case hardening after the Slice 3 delivery. All existing
public APIs, `.rb` test suites, canonical `.rbl` mirrors, and previously added
Slice 3 suites are preserved unchanged. The package remains pure Redblue with
no FFI, native shims, external processes, placeholders, or TODOs.

## Source changes

`src/media_audio_resample.rbl` (mirrored byte-for-byte to
`src/media_audio_resample.rb` and `modules/media_audio_resample.rb`):

- `_mar_convert_frame_raw` is exported by `export all`, so it now validates its
  own arguments before any duplication, averaging, or grouping arithmetic. It
  rejects non-list frames, non-numeric or non-finite samples, empty frames,
  zero/fractional/over-cap target channel counts, and sample magnitudes above
  the documented cap with package-prefixed runtime errors.
- `_mar_convert_frame` now delegates to the validated raw converter, preserving
  its existing validation messages and results while removing the duplicate
  implementation path.
- Public `convert_channels` behavior, return shapes, ordering, safety caps, and
  results for all previously valid inputs are unchanged.

## Tests

- `tests/media_audio_resample_slice3_residual_test.rbl` — 6 new tests:
  direct raw frame-converter rejection matrices plus valid conversion vectors;
  uniform frame-list width mismatches for several `from_channels` values;
  frame-list and flat channel-conversion output-cap rejection; one-sample-over
  resampling output-cap rejection for both resamplers; minimal-input sinc work
  cap rejection before kernel iteration; and omitted/`nothing` sinc helper
  radius agreement with the public default.
- Existing suites and mirrors are untouched.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_residual_test.rbl`:
  6/6 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  twelve test files passing (216 total tests including preserved `.rb` suites
  and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Raw Helper Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: close the remaining exported-helper validation gap after the residual
hardening pass. All public APIs, existing `.rb` suites, canonical `.rbl`
mirrors, and prior Slice 3 suites are preserved. The package remains pure
Redblue with no FFI, shims, placeholders, or TODOs.

## Source changes

`src/media_audio_resample.rbl` (mirrored byte-for-byte to
`src/media_audio_resample.rb` and `modules/media_audio_resample.rb`):

- `_mar_resample_linear_mono_raw` now validates its own input samples and both
  rates with `_mar_samples`/`_mar_rate` before computing output length or
  interpolating. Direct calls with non-list or non-numeric samples, non-finite
  rates, rates below the documented minimum, or rates above the documented
  maximum now raise package-prefixed runtime errors. Previously a negative
  target rate could silently collapse the output to one sample.
- `_mar_resample_sinc_mono_raw` now validates its own input samples, both
  rates, and kernel radius with
  `_mar_samples`/`_mar_rate`/`_mar_bounded_count` before checking caps or
  iterating the kernel. Previously zero, negative, fractional, or over-cap
  radii could bypass validation and produce degenerate output.
- Internal callers already passed validated values, so public outputs, shapes,
  ordering, caps, and numeric results for every valid input are unchanged.

## Tests

- `tests/media_audio_resample_slice3_raw_helpers_test.rbl` — 6 new tests:
  raw linear rejection of malformed samples and rates; raw linear agreement
  with the public resampler including equal-rate and empty inputs; raw sinc
  rejection of malformed samples, rates, and radii; raw sinc agreement with
  the public resampler across radii; raw output-cap and sinc work-cap
  rejection before allocation; and raw-helper input immutability.
- Existing suites and mirrors are untouched.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_raw_helpers_test.rbl`:
  6/6 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  thirteen test files passing (222 total tests including preserved `.rb`
  suites and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Final Edge Boundary Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: final residual verification pass. All existing public APIs and every
previously delivered suite (`.rb`, `.rbl`, and Slice 3 additions) are preserved
unchanged. No source changes were required; the existing guards already satisfy
the documented boundaries. The package remains pure Redblue with no FFI,
shims, placeholders, or TODOs.

## Tests

- `tests/media_audio_resample_slice3_final_edge_test.rbl` — 6 new tests:
  `_mar_rate` accepts the exact `MAR_MIN_RATE`/`MAR_MAX_RATE` boundaries and
  rejects values just outside them; `_mar_count`/`_mar_bounded_count` accept
  the exact channel and kernel-radius caps and reject one past them; the
  output-length and total-output caps are accepted exactly and rejected one
  over without allocating; the sinc work cap is accepted exactly at
  `MAR_MAX_SINC_WORK` taps and rejected one tap over; the raw frame converter
  handles near-cap upmixing to 256 channels and uneven downmixes; and the
  maximum kernel radius stays finite for both upsampling and downsampling.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_final_edge_test.rbl`:
  6/6 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  fourteen test files passing (228 total tests including preserved `.rb`
  suites and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Validation Matrix Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: close the last exported-helper validation gaps and add a validation
matrix that exercises malformed arguments for every remaining low-level helper.
All public APIs, existing `.rb` suites, canonical `.rbl` mirrors, and prior
Slice 3 suites are preserved unchanged. The package remains pure Redblue with
no FFI, shims, placeholders, or TODOs.

## Source changes

`src/media_audio_resample.rbl` (mirrored byte-for-byte to
`src/media_audio_resample.rb` and `modules/media_audio_resample.rb`):

- `_mar_output_length` now validates its own `count` as a non-negative whole
  number and both rates through `_mar_rate`. Direct calls with negative or
  fractional counts, malformed rates, or an invalid zero-rate pair now raise
  package-prefixed runtime errors instead of producing a result.
- `_mar_check_total_output` validates `width` through `_mar_bounded_count`, so
  zero, fractional, negative, and over-cap widths are rejected before the
  output cap multiplication.
- `_mar_check_sinc_work` validates its output count, kernel radius, and width
  before estimating taps, preventing malformed direct calls from bypassing the
  work cap arithmetic.
- `_mar_frame_count` validates `channels` through `_mar_bounded_count`, closing
  the direct-call modulo-by-zero path for zero channel counts and rejecting
  over-cap or fractional widths before frame traversal.
- `_mar_sinc` rejects non-finite arguments, and `_mar_sinc_window` rejects a
  non-finite distance or an invalid radius before dividing by the radius.
- Internal callers already passed validated values, so public outputs, shapes,
  ordering, caps, and numeric results for every valid input are unchanged.

## Tests

- `tests/media_audio_resample_slice3_validation_matrix_test.rbl` — 8 new tests:
  frame-count helper channel/shape validation; output-length helper count/rate
  validation including invalid equal-rate pairs; total-output helper width and
  rate validation; sinc-work helper count/radius/width validation with exact
  boundary acceptance; sinc kernel argument rejection with valid interpolation
  vectors; public-call input immutability after rejected rates, radii, and
  channels; resampler output-length parity across a rate matrix; and channel
  conversion frame-count preservation across a width matrix in both flat and
  frame shapes.
- Existing suites and mirrors are untouched.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_validation_matrix_test.rbl`:
  8/8 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  fifteen test files passing (236 total tests including preserved `.rb`
  suites and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Helper Validation Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: close the last exported-helper validation gap found during the Slice 3
remediation pass. All public APIs, existing `.rb` suites, canonical `.rbl`
mirrors, and prior Slice 3 suites are preserved unchanged. The package remains
pure Redblue with no FFI, shims, placeholders, or TODOs.

## Source changes

`src/media_audio_resample.rbl` (mirrored byte-for-byte to
`src/media_audio_resample.rb` and `modules/media_audio_resample.rb`):

- `_mar_copy` is exported by `export all`, but previously trusted its caller
  and silently copied arbitrary values. Direct calls with a non-list raised a
  raw VM container error, and lists of strings, booleans, objects, or
  over-cap/non-finite magnitudes were copied unchanged.
- `_mar_copy` now delegates to `_mar_samples` with the `samples` label, so it
  rejects non-list containers, non-numeric samples, non-finite samples, and
  magnitudes above `MAR_MAX_SAMPLE_MAGNITUDE` with package-prefixed runtime
  errors while still returning a fresh independent list for valid input.
- Internal equal-rate callers already validate their inputs before copying, so
  public outputs, shapes, ordering, caps, and numeric results for every valid
  input are unchanged.

## Tests

- `tests/media_audio_resample_slice3_helper_validation_test.rbl` — 6 new tests:
  validated independent `_mar_copy` copies including magnitude-cap boundaries;
  rejection of malformed containers and hostile sample values; agreement with
  equal-rate linear/sinc and raw resampling; predicate-helper classification of
  hostile values without raising; frame-width-hint shape and channel-cap
  validation; and 2048-sample copy independence plus equal-rate identity.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_helper_validation_test.rbl`:
  6/6 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  seventeen test files passing (245 total tests including preserved `.rb`
  suites and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Residual Contract Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: residual edge-case contract hardening after the helper-validation pass.
All existing public APIs, `.rb` suites, canonical `.rbl` mirrors, and prior
Slice 3 suites are preserved unchanged. The package remains pure Redblue with
no FFI, shims, placeholders, or TODOs.

## Source changes

`src/media_audio_resample.rbl` (mirrored byte-for-byte to
`src/media_audio_resample.rb` and `modules/media_audio_resample.rb`):

- `_mar_convert_frame_raw` now checks the frame container, emptiness, and
  `MAR_MAX_CHANNELS` source width before copying or traversing sample values.
  Over-cap source frames are rejected with the existing channel-cap message
  without first copying every element, while valid frames and all previously
  asserted rejection messages for malformed frames, empty frames, and invalid
  target channel counts are unchanged.
- No public function names, signatures, return shapes, output-length rules,
  caps, or results for previously valid inputs were removed or changed.

## Tests

- `tests/media_audio_resample_slice3_contract_test.rbl` — 8 new tests:
  windowed-sinc kernel values at zero, integer crossings, half crossings, and
  the radius boundary plus malformed distance/radius/argument rejection;
  over-cap raw-frame rejection before sample inspection with exact-cap
  identity; rounded output-length parity across a count/rate matrix with the
  one-sample floor; signed and uneven channel conversion layouts; single-sample
  frame round trips through linear, sinc, conversion, and duration; malformed
  container rejection across every public entry point; duration width inference
  and explicit-channel mismatch rejection; and independent equal-rate copies
  for flat and frame shapes.
- Existing suites and mirrors are untouched.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_contract_test.rbl`:
  8/8 passing.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  eighteen test files passing (253 total tests including preserved `.rb`
  suites and canonical `.rbl` mirrors).
- No `[BLOCKED_BY_CORE]` items.

---

# media_audio_resample — Slice 3 Requeue Edge Hardening

Package: `packages/media_audio_resample` (pkg-media-172)
Scope: requeue pass after retirement for edge cases, malformed inputs,
specification compliance, and stress. All existing public APIs, `.rb` suites,
canonical `.rbl` mirrors, and prior Slice 3 suites are preserved unchanged.
The package remains pure Redblue with no FFI, shims, placeholders, or TODOs.

## Source changes

No source changes were required. The existing guards already validate rates,
channel counts, and sinc radii before the empty-input and equal-rate
short-circuits, so the new edge assertions pass against the current
implementation without altering any previously valid behavior.

## Tests

- `tests/media_audio_resample_slice3_requeue_edge_test.rbl` — 7 new tests:
  `resample_linear` rejects malformed/non-positive/out-of-range rates even when
  the sample list is empty and reports the offending parameter; ragged frame
  rejection for `resample_linear` names `samples` and leaves the input intact;
  `resample_sinc` validates the radius and both rates before empty or equal-rate
  short-circuits; `convert_channels` validates `from_channels`/`to_channels`
  even for empty input; channel downmixing preserves the averaging invariant
  for every source width from 2 through 8 in flat and frame shapes;
  `audio_duration` depends only on frame count across extreme magnitudes,
  negatives, and fractions; and `audio_duration` validates rate and channels
  even for empty input.
- Existing suites and mirrors are untouched.

## Verification

- `rb test packages/media_audio_resample/tests/media_audio_resample_slice3_requeue_edge_test.rbl`:
  7/7 passing.
- Full package suite: all 19 test files passing, 260 tests total including
  preserved `.rb` suites and canonical `.rbl` mirrors.
- `bash ops-core/verify.sh media_audio_resample target-repo`: exit 0, all
  nineteen test files passing.
- No `[BLOCKED_BY_CORE]` items.
