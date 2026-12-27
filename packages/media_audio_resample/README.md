# media_audio_resample

Pure Redblue audio resampling with linear interpolation, windowed-sinc
interpolation, channel conversion, and duration calculation. The package runs
entirely on the Redblue VM with no FFI, C shim, or host dependency.

Concept id: `media_media_audio_resample`

## Install and import

The canonical package entry is `src/media_audio_resample.rbl`; the legacy
`src/media_audio_resample.rb` path is preserved as a byte-for-byte mirror for
existing callers. Both expose the module `media_audio_resample`.

```redblue
import media_audio_resample to A
```

## Sample representation

Resampling functions accept a flat list of numeric samples, which is treated as
mono audio, or a list of per-frame lists such as `[[1, 2], [3, 4]]` for
multi-channel audio. Multi-channel frame lists are resampled per channel and
keep their frame shape. Channel conversion and duration helpers also accept a
flat interleaved list or a list of per-frame lists.

Output length for resampling is `round(length(samples) * target_rate /
source_rate)`, with at least one output sample for every non-empty input. When
the rates are equal the input is returned as an unchanged copy.

## API

### `resample_linear(samples, source_rate, target_rate)`

Resamples with linear interpolation. Each output sample maps back to a
fractional source position; positions before the first sample or after the
last sample are clamped to the edge.

```redblue
set result to A.resample_linear([0, 1], 1, 2)
expect result to be [0, 0.5, 1, 1]
```

### `resample_sinc(samples, source_rate, target_rate, zero_crossings)`

Resamples with a Hann-windowed sinc kernel. `zero_crossings` is optional and
defaults to `8`. Downsampling applies a cutoff of `target_rate / source_rate`
and widens the kernel support to `ceil(zero_crossings / cutoff)` source taps
on each side (clipped to the finite input), so the interpolation acts as an
anti-aliasing low-pass filter even at extreme ratios. Weights are normalized
per output sample, so constant signals remain constant.

```redblue
set result to A.resample_sinc([1, 1, 1, 1], 2, 4)
expect math.abs(result[0] - 1) < 0.000000001 to be yes
```

### `convert_channels(samples, from_channels, to_channels)`

Converts between channel layouts.

- Mono to multi-channel repeats the mono sample into every target channel.
- Multi-channel to mono averages all source channels.
- Downmixing to more than one channel groups adjacent source channels.
- Upmixing to more than one channel repeats source channels cyclically.
- Equal channel counts return an unchanged copy.

Flat interleaved input produces flat interleaved output. Frame list input
produces frame list output.

```redblue
expect A.convert_channels([1, 2, 3], 1, 2) to be [1, 1, 2, 2, 3, 3]
expect A.convert_channels([1, 3, 2, 4], 2, 1) to be [2, 3]
```

### `audio_duration(samples, sample_rate, channels)`

Returns the duration in seconds. `channels` is optional and defaults to `1`
for flat input; for frame list input it is inferred from the frame width.

Flat input is strictly mono unless `channels` is supplied. A flat interleaved
stream must always pass `channels`, even when its length is even: the helper
cannot tell flat stereo from a longer mono list, so it does not guess. Ragged
frame lists, flat lists whose length is not a multiple of `channels`, and
containers that mix frame lists with bare samples are rejected instead of
being silently reinterpreted.

```redblue
expect A.audio_duration([1, 2, 3, 4], 2, 1) to be 2
expect A.audio_duration([[1, 2], [3, 4], [5, 6]], 3) to be 1
```

## Error behavior

Non-list samples, non-numeric or non-finite sample values, sample magnitudes
above the documented limit, non-positive or invalid sample rates, non-positive
channel counts, malformed frame lists, interleaved data whose length is not a
multiple of the channel count, non-positive sinc kernel sizes, and inputs above
the package safety caps raise a Redblue runtime error. Tests exercise these
paths with `try` / `catch`.

The safety caps are constant and reject hostile expansion factors before any
large allocation or kernel loop:

- `MAR_MIN_RATE` = `0.000000001`: sample rates must be at least this value.
- `MAR_MAX_RATE` = `10000000`: sample rates must not exceed this value.
- `MAR_MAX_CHANNELS` = `256`: `from_channels`, `to_channels`, duration channel
  counts, and frame widths must not exceed this value.
- `MAR_MAX_KERNEL_RADIUS` = `128`: sinc `zero_crossings` must not exceed this
  value.
- `MAR_MAX_SAMPLE_MAGNITUDE` = `1e300`: sample magnitudes must not exceed this
  value, keeping intermediate sums finite. This is an explicit input cap with
  seven orders of magnitude of headroom below `MAR_MAX_OUTPUT_MAGNITUDE`
  (`1e306`) and the IEEE-754 finite limit: even the largest supported kernel
  (`2 * MAR_MAX_KERNEL_RADIUS + 1 = 257` taps) or channel frame
  (`256` channels) cannot overflow into `Inf`/`NaN` during weighted sums,
  interpolation, or averaging.
- `MAR_MAX_OUTPUT` = `1000000`: resampling and channel conversion may not
  produce more output samples than this. For frame lists the cap covers every
  channel, so `output frames * frame width` must stay within the limit.
- `MAR_MAX_INPUT` = `1000000`: resampling and channel conversion inputs may not
  contain more than this many samples in total (`frames * width` for frame
  lists), bounding validation and extreme-downsampling work.
- `MAR_MAX_SINC_WORK` = `50000`: estimated sinc sample taps may not exceed
  this value across all channels. Both the nominal `output frames * frame
  width * 2 * radius` estimate and the widened downsampling estimate
  (`output frames * frame width * min(input frames, 2 * ceil(radius / cutoff))`,
  with `cutoff = min(1, target_rate / source_rate)`) are checked, keeping
  synchronous kernel work practical while clamping tiny-input extreme-ratio
  calls to the available source taps.
- `MAR_SINC_TAP_COST` = `2` and `MAR_MAX_SINC_TRIG_OPS` = `100000`: each
  sinc tap evaluates one sine and one cosine, so the implied transcendental
  work (`taps * tap_cost`) is bounded explicitly in addition to the tap count
  via `_mar_check_sinc_trig_ops`, allowing the trig budget to reject calls
  independently when a higher per-tap cost applies.
- `MAR_MAX_OUTPUT_MAGNITUDE` = `1e306`: every resampler and channel converter
  validates its own output, so a non-finite sample or one above this magnitude
  raises a package-prefixed runtime error instead of escaping as `inf`/`nan`.
- `MAR_MAX_LABEL_LENGTH` = `32`: helper labels echoed into error messages are
  restricted to short plain text; labels containing `:`, the package prefix,
  control characters, or excessive length are replaced with `value` so callers
  cannot inject arbitrary text into an error.
- `MAR_MAX_REASON_LENGTH` = `160`: `_mar_fail` sanitizes reason text to
  printable ASCII (other code points, including controls, ANSI escapes, and
  bidi characters, become `?`) and truncates long reasons with `...`, keeping
  package-prefixed diagnostics single-line and bounded while preserving their
  readable content.

Output, input, and sinc-work caps are checked before sample validation,
copying, or result allocation. Inputs at or below the caps are unaffected.
Channel conversion bounds the total input count before walking frame widths,
matching `resample_linear`, so hostile oversized inputs fail on the cap rather
than on frame shape.

The sinc kernel is validated once per call, widened support is bounded
against the work cap before sample validation or looping, and the inner loop
uses unchecked kernel helpers, so per-tap work no longer re-validates its own
arguments.
Containers that mix frame lists with bare samples are rejected with an explicit
`must not mix frames and flat samples` error by the resamplers, the channel
converter, and the duration helpers.

Malformed frame lists are rejected before their samples are traversed: frames
must be non-empty lists of equal width, and every frame must contain exactly
the declared channel count. The declared export list is limited to the four
public entry points and the documented caps; Redblue's `export all` still makes
the `_mar_*` helpers reachable, so they remain self-validating. The low-level
helpers
(`_mar_resample_linear_mono`, `_mar_resample_sinc_mono`, and
`_mar_convert_frame`, reachable because Redblue `export all` is declarative
only) apply the same finite-number, rate, channel, radius, and non-empty frame
validation as the public functions. Empty frames, zero or fractional channel
counts, and over-cap radii fail with package-prefixed runtime errors instead of
reaching arithmetic or indexing.

The raw frame converter `_mar_convert_frame_raw` is also exported by
`export all`, so it validates its own frame contents, source frame width, and
target channel width before any duplication, averaging, or grouping
arithmetic. Direct calls with empty frames, non-numeric samples, zero channels,
fractional channels, or over-cap source or target channels raise
package-prefixed runtime errors.

The exported raw resampling helpers `_mar_resample_linear_mono_raw` and
`_mar_resample_sinc_mono_raw` likewise validate their own samples, rates, and
(for sinc) kernel radius before allocating or iterating. Direct calls with
malformed containers, non-finite or out-of-range rates, and zero, fractional,
or over-cap radii raise package-prefixed runtime errors instead of producing
degenerate output.

The remaining exported validation helpers are also self-checking. Frame counts
reject zero, fractional, or over-cap channel widths, and `_mar_bounded_count`
caps its caller-supplied maximum at `MAR_MAX_CHANNELS` so direct callers cannot
defeat the bounded-count contract with a huge limit. Output-length and
total-output helpers reject malformed counts, rates, and widths (including
oversized whole counts that would overflow intermediate rate arithmetic);
sinc-work checks reject malformed output counts, radii, and widths and compare
against the cap by division so huge counts fail with a package-prefixed error
instead of raw float overflow; and the sinc kernel helpers reject non-numeric
arguments, invalid radii, and magnitudes above `5e307` that would overflow the
angle product. The windowed-sinc inner loop accumulates its signal and weight
denominators with compensated summation and decides the degenerate-weight
fallback relative to the accumulated absolute weight scale, so tiny cutoffs
normalize normally instead of tripping an absolute epsilon. The direct
`_mar_priv_convert_frame_values` helper runs the same output finiteness and
magnitude guard on every channel-conversion path as its wrapper. The exported
`_mar_min` helper validates both operands as finite numbers before comparing
them. The exported `_mar_copy` helper validates that its argument is a list of
finite numeric samples within the magnitude cap before returning an independent
copy, so direct calls can no longer copy arbitrary values or non-finite
magnitudes. `_mar_fail` relies on both `assert` and an unconditional
out-of-bounds list read as a non-numeric runtime trap so it cannot return
normally even if assertions are compiled out; that dependency is documented in
the source and locked by regression tests. This keeps every reachable helper
from surfacing a raw VM arithmetic or indexing error.

## Attribution

The resampling semantics follow the widely used approaches in librosa
(ISC-licensed, https://github.com/librosa/librosa) and SciPy signal processing
(BSD-3-Clause, https://github.com/scipy/scipy). This package is an original
pure Redblue implementation and contains no copied upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_audio_resample_test.rbl
```

The canonical suites are `.rbl` files; the earlier duplicated `.rb` mirrors
were removed so the runner exercises exactly one copy of each test:

- `media_audio_resample_test.rbl` — nominal resampling, conversion, and
  duration behavior plus original error paths.
- `media_audio_resample_hardening_test.rbl` — rate/channel/radius/output caps,
  malformed containers, non-finite and extreme values, and guard regressions.
- `media_audio_resample_stress_test.rbl` — larger signal sweeps and rate pairs.
- `media_audio_resample_edge_cases_test.rbl` — boundary rates, signed and
  fractional samples, output-length rounding, frame/mono agreement, uneven
  channel grouping, immutability, and direct-helper validation.
- `media_audio_resample_spec_compliance_test.rbl` — documented interpolation,
  output-length, duration, constant-preservation, anti-aliasing, channel, and
  shape rules.
- `media_audio_resample_slice3_stress_test.rbl` — bounded long-signal,
  multi-channel, and repeated-conversion stress coverage.
- `media_audio_resample_slice3_boundary_test.rbl` — safety-cap boundaries
  (maximum sample magnitude, channel width), single empty frames, mixed
  flat/nested containers, extreme and near-unity rate ratios, and mono
  duplication round trips for every small channel width.
- `media_audio_resample_slice3_hardening_extra_test.rbl` — malformed numeric,
  rate, channel, and kernel arguments, whole-number float arguments, two-sample
  ratio boundaries, equal-rate frame identity, uniform frame-width mismatches,
  magnitude caps, and resampling/channel output caps.
- `media_audio_resample_slice4_final_review_test.rbl` — output finiteness and
  magnitude postconditions, sinc transcendental work accounting, sanitized
  helper labels, mixed-container rejection, the strict flat-is-mono contract,
  non-divisible downmix averages (`5->3`, `7->2`), and channel-conversion cap
  ordering.
- `media_audio_resample_slice3_residual_test.rbl` — raw frame-converter
  validation, uniform frame-width mismatch rejection, frame-list and flat
  channel-conversion output caps, one-over output-cap rejection before
  allocation, minimal-input sinc work-cap rejection, and sinc helper radius
  defaults.
- `media_audio_resample_slice3_raw_helpers_test.rbl` — direct raw resampler
  validation for malformed samples, rates, and radii; agreement with the
  public resamplers on valid inputs; output and sinc work caps; and input
  immutability.
- `media_audio_resample_slice3_final_edge_test.rbl` — exact safety-cap
  boundaries for rates, channel counts, kernel radii, output length, total
  output, and sinc work, plus near-cap frame conversion and maximum-radius
  finiteness.
- `media_audio_resample_slice3_validation_matrix_test.rbl` — frame-count,
  output-length, total-output, sinc-work, and sinc-kernel helper validation;
  rejection of malformed counts, widths, rates, radii, and kernel arguments;
  input immutability on rejected public calls; resampler length parity across
  a rate matrix; and frame-count preservation across channel widths.
- `media_audio_resample_slice3_remediation_test.rbl` — exact output-length cap
  behavior when rate ratios do not divide evenly, total-output cap enforcement,
  and raw frame-converter source-width validation at and beyond the channel
  cap.
- `media_audio_resample_slice3_helper_validation_test.rbl` — self-validating
  `_mar_copy` behavior (malformed containers, hostile sample values, magnitude
  cap, independent copies), hostile-value predicate classification, frame-width
  hint shape/channel-cap validation, and large independent-copy stress.
- `media_audio_resample_slice3_contract_test.rbl` — windowed-sinc kernel value
  boundaries, cheap over-cap frame rejection before sample inspection, rounded
  output-length parity across a rate/count matrix, signed and uneven channel
  layouts, single-sample frame round trips, malformed-container matrices,
  duration width inference and mismatch rejection, and independent equal-rate
  copies for flat and frame shapes.
- `media_audio_resample_slice3_requeue_edge_test.rbl` — argument validation on
  empty and equal-rate inputs, parameter-specific ragged-frame errors, channel
  downmix averaging invariants across source widths, and duration independence
  from sample magnitudes.
- `media_audio_resample_slice3_edgecases_round2_test.rbl` — extreme frame
  downsampling collapse, non-numeric trailing frames, minimal sinc radius,
  fractional frame-sinc radius rejection, uneven frame downmix grouping,
  fractional source-width rejection on empty input, sub-unity duration rates,
  and trailing empty-frame duration rejection.
- `media_audio_resample_slice3_round3_edge_test.rbl` — extreme-magnitude
  linear cancellation and clamping, maximum-radius finite sinc output at
  extreme rates, 256-to-255 and 2-to-256 channel conversions, duration channel
  inference at the channel cap, repeated empty frame rejection, and
  package-prefixed guards for oversized sinc arguments, huge sinc work counts,
  huge output counts, and non-numeric `_mar_min` operands.
- `media_audio_resample_slice3_review_fixes_test.rbl` — oversized flat and
  frame inputs rejected by the input-sample cap before validation, exact input
  cap boundaries, output and sinc-work caps checked before frame shape/sample
  validation, malformed flat inputs rejected once caps pass, and self-checking
  guards for the new internal helpers.
- `media_audio_resample_slice3_resumed_hardening_test.rbl` — equal-rate frame
  magnitude rejection, extreme and fractional sinc radii on frames, maximum
  radius finite single-sample sinc output, maximum-width channel grouping and
  nested-frame rejection, and duration validation at the channel cap.
- `media_audio_resample_slice9_review_502_test.rbl` — widened anti-aliasing
  support at extreme downsampling ratios, rejection of aliased content while
  preserving constants, widened sinc work and transcendental budgets enforced
  before looping, and sanitized/truncated `_mar_fail` diagnostics.
