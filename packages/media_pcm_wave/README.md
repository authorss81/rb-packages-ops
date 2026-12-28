# media_pcm_wave

Pure Redblue PCM waveform generation and analysis: sine, square, and triangle
wave generators, sample clamping, multi-track mixing, and RMS level
calculation. The package runs entirely on the Redblue VM with no FFI, C shim,
or host dependency.

Concept id: `media.graphics.pcm_wave`

## Install and import

The package exposes the module `media_pcm_wave` from
`src/media_pcm_wave.rb`.

```redblue
import media_pcm_wave to W
```

The public API contract is exactly the exported function list:
`sine_wave`, `square_wave`, `triangle_wave`, `clamp_sample`, `mix_tracks`, and
`rms_level`. All underscore-prefixed helpers are internal implementation
details, are not part of the supported public contract, and may change or be
removed without notice. Redblue's `export` statement is declarative rather than
an access-control boundary, so helpers remain import-reachable; every helper is
therefore self-validating and fails closed with catchable package-prefixed
errors on malformed direct calls. Validated sample and track helpers return
defensive copies so internal paths never alias caller-owned lists.

## Sample representation

Every generator returns a flat list of numeric samples in the normalized audio
range supported by the generator amplitude. By default amplitude is `1`, so a
generated signal stays within `[-1, 1]`. A sample rate is expressed in samples
per second and duration is expressed in seconds. The number of generated
samples is `round(sample_rate * duration)`, and a zero duration returns an
empty list.

Phase arguments are expressed in radians for every waveform.

## API

### `sine_wave(frequency, sample_rate, duration, amplitude, phase)`

Generates `amplitude * sin(2 * pi * frequency * time + phase)` at each sample
position. `amplitude` defaults to `1` and `phase` defaults to `0`. A frequency
of zero produces a DC signal.

```redblue
set tone to W.sine_wave(440, 44100, 1)
set quiet to W.sine_wave(440, 44100, 1, 0.5)
set shifted to W.sine_wave(440, 44100, 1, 1, 3.141592653589793 / 2)
```

### `square_wave(frequency, sample_rate, duration, amplitude, duty_cycle, phase)`

Generates a square wave that starts high at phase zero. `amplitude` defaults to
`1`, `duty_cycle` defaults to `0.5`, and `phase` defaults to `0`. A duty cycle
of `0.25` stays high for the first quarter of each cycle and low for the
remainder. Duty cycles of `0` and `1` produce constant low and high signals.

```redblue
set pulse to W.square_wave(220, 8000, 0.5, 0.8, 0.25)
```

### `triangle_wave(frequency, sample_rate, duration, amplitude, phase)`

Generates a piecewise linear triangle wave that starts at zero, rises to the
peak at one quarter cycle, crosses zero at half a cycle, and reaches the trough
at three quarters of a cycle. `amplitude` defaults to `1` and `phase` defaults
to `0`.

```redblue
set ramp to W.triangle_wave(110, 8000, 1, 0.5)
```

### `clamp_sample(value, minimum, maximum)`

Clamps one sample. `minimum` defaults to `-1` and `maximum` defaults to `1`.
The returned value is always within the inclusive bounds. `value` may be any
finite number, while `minimum` and `maximum` must be finite numbers with
magnitude at most `1e150`, matching the package sample-magnitude cap enforced
by `mix_tracks` and `rms_level`. Because the output is confined to those
bounds, every clamped sample is valid for downstream mixing and analysis. Any
zero result or bound, including negative zero, is returned as the canonical
literal `0`.

```redblue
expect W.clamp_sample(5) to be 1
expect W.clamp_sample(-5) to be -1
expect W.clamp_sample(50, 0, 10) to be 10
```

### `mix_tracks(tracks, limit)`

Mixes a list of sample tracks into one track. Tracks are summed sample by
sample, shorter tracks are padded with silence, and the result is clipped to
`[-limit, limit]`. `limit` defaults to `1`.

```redblue
set mixed to W.mix_tracks([[0.5, -0.5], [0.25, 0.25]])
expect mixed to be [0.75, -0.25]
expect W.mix_tracks([[0.8, -0.8], [0.8, -0.8]]) to be [1, -1]
```

### `rms_level(samples)`

Returns the root mean square level, `sqrt(mean(sample * sample))`. Empty input
returns `0`, which represents silence.

```redblue
expect W.rms_level([-1, 1]) to be 1
expect math.abs(W.rms_level([3, 4]) - 3.5355339059327378) < 0.000000001 to be yes
```

## Error behavior

Negative frequencies, non-positive sample rates, negative durations, negative
amplitudes, non-numeric parameters, duty cycles outside `[0, 1]`, inverted
clamp bounds, malformed track lists, non-positive mix limits, and non-numeric
sample values raise a package-prefixed Redblue runtime error. The package also
guards every numeric seam with finite-number checks; on the current Redblue VM
non-finite floating-point construction (`1.0/0.0`, `0/0`, and similar forms)
raises a host runtime error before a package call, so non-finite guards remain
defense in depth while tests exercise package-prefixed rejection with
non-numeric sentinel values. Tests exercise these paths with `try` / `catch`.

## Resource limits

To keep malformed or hostile input from triggering unbounded allocation or
raw VM step-budget failures, the public API enforces these inclusive caps:

| Limit | Value |
| --- | --- |
| Minimum sample rate | `0.000000001` samples/second |
| Maximum sample rate | `10000000` samples/second |
| Maximum generated samples per call | `1000000` |
| Maximum frequency | `1000000000` Hz |
| Maximum phase magnitude | `1000000000000` radians |
| Maximum amplitude | `1000000` |
| Maximum sample magnitude | `1e150` |
| Maximum tracks per mix | `256` |
| Maximum total samples across mixed tracks | `1000000` |
| Maximum mix work (`max track length * track count`) | `2000000` sample operations |

Inputs exactly at a cap are accepted; values above a cap raise a
package-prefixed runtime error before the VM step budget is exhausted.
Generated samples and mixed output are built with linear-time list
construction, and input sample and track lists are validated into defensive
copies so internal paths never alias caller-owned lists. Extreme finite values
such as `1.7e308` are rejected by these caps before any arithmetic can
overflow.

All three generators accumulate phase incrementally. The initial phase is
reduced into one cycle, then each sample advances by the exact fractional
remainder `(frequency mod sample_rate) / sample_rate` wrapped modulo one cycle.
The remainder is computed by an in-module binary long-division routine on the
exact double inputs rather than relying on the host `mod` operator, so it is
portable and exact even when `frequency / sample_rate` exceeds `2^53` (up to
`1e9 / 1e-9 = 1e18`). Frequencies at or above `sample_rate` therefore alias by
folding modulo the sample rate by design: a frequency that is an exact multiple
of `sample_rate` (including `1e9` Hz at `1` sample/second) advances by zero
cycles and produces a constant/DC buffer. A positive sub-resolution frequency
whose remainder divided by `sample_rate` underflows to zero (for example
`5e-324` Hz at `1e9` samples/second) follows the same documented folding
policy and produces a zero increment and DC output rather than an error.
Callers that need non-aliased content must keep frequency below the Nyquist
rate (`sample_rate / 2`).
Computing the remainder first avoids the loss of fractional cycles that occurs
when the much larger `frequency / sample_rate` quotient is rounded to a double:
for example, a quotient in `[2^51, 2^52)` rounds to a multiple of `0.5` cycles,
which can erase a true drift such as `0.0409` and collapse a waveform to a
constant. Because every increment is derived from the exact remainder and
wrapped into `[0, 1)`, a huge integer quotient is harmless: the old `2^52`
quotient cap is retired, and validation now checks that the remainder-based
increment is finite and lies in `[0, 0.9999999999999999]`; the validated
increment is consumed by all three generators. Validation failures use an
assertion-independent deterministic VM trap: a missing-field lookup on a plain
record raises a catchable Runtime failure whose diagnostic embeds the complete
package-prefixed message, followed by a runtime-variable division by zero
shared by every failure path, so rejected inputs cannot silently return even
if assertion checks are stripped by a host.
All accepted zero-valued parameters, bounds, and outputs are canonicalized to
the literal `0`, so negative zero cannot leak from amplitudes, phases, samples,
mixes, or RMS results. Large initial phases use a compensated multi-part decomposition
of `2*pi`, so accepted phases up to the maximum magnitude retain their
fractional-cycle position instead of collapsing to an integer or the wrong side
of a duty/segment boundary. The precision policy is explicit at the
`MPW_DIRECT_PHASE_LIMIT` (`10000` radian) boundary. For `|phase| <= 10000` the
direct division path computes the wrapped fractional cycle from
`phase / 2*pi`, preserves half-cycle boundaries, canonicalizes every exact
positive or negative double multiple of `2*pi` to cycle `0`, and falls back to
the compensated multi-part residual whenever the quotient wraps to zero or is
near an integer turn, so just-above and just-below turn sides keep the correct
duty sign. For `|phase| > 10000` the compensated multi-part decomposition is
always used (with the same exact-turn canonicalization), so direct and
compensated paths agree on exact turns and differ only within documented
direct-range rounding near half-cycle boundaries. Larger phases never apply a
rounded integer-turn shortcut. Differential property suites exercise the
`10000` boundary, ULP-adjacent phase/duty values, subnormal phases, and
near-cap parameters. Direct calls to `_mpw_check_cycle_precision` also reject
fractional sample counts, since counts are whole-sample quantities. Wrapping each increment
modulo one before compensated (Kahan) accumulation keeps `cycle + step` below
`2` and prevents cumulative per-sample rounding drift over the full accepted
`1000000`-sample window, even at the maximum `1000000` amplitude; a long
duration with many total cycles cannot cause large-angle error or a degenerate
constant waveform even when the rounded quotient has a very large integer
part. `mix_tracks` and `rms_level` use cancellation-safe Neumaier summation so
large opposite-polarity tracks or samples cannot erase a small residual,
including at the sample-magnitude cap and mix-limit boundaries.
Negative phases whose wrapped fractional part rounds up to exactly `1.0` are
reduced to the largest double below one (`0.9999999999999999`), so a phase just
below zero keeps the correct just-below-one cycle position and the square-wave
duty sign. The same guard covers negative sub-ULP phases whose division by
`2*pi` underflows to negative zero: they reduce to `0.9999999999999999` instead
of `0`, preserving the negative sign for sine, square, and triangle output.
Positive subnormal phases whose division by `2*pi` underflows instead reduce to
cycle `0`, the leading edge of the cycle, so their outputs stay on the
non-negative start boundary rather than wrapping. The phase argument itself
remains capped by the maximum phase magnitude above.

## Attribution

The waveform, RMS, clamping, and mixing semantics follow the widely used
conventions in NumPy (BSD-3-Clause, https://numpy.org), SciPy signal processing
(BSD-3-Clause, https://scipy.org), Python `audioop` (PSF-2.0,
https://docs.python.org/3/library/audioop.html), and pydub (MIT,
https://github.com/jiaaro/pydub). This package is an original pure Redblue
implementation and contains no copied upstream source code.

## Tests

Run each test file from this directory (`rb 0.16.0` does not accept a directory
argument):

```bash
rb test tests/media_pcm_wave_test.rb
rb test tests/media_pcm_wave_hardening_test.rb
rb test tests/media_pcm_wave_limits_test.rb
rb test tests/media_pcm_wave_stress_test.rb
rb test tests/media_pcm_wave_edge_test.rbl
rb test tests/media_pcm_wave_extra_test.rbl
rb test tests/media_pcm_wave_subulp_test.rbl
rb test tests/media_pcm_wave_test.rbl
rb test tests/media_pcm_wave_slice4_regression_test.rbl
rb test tests/media_pcm_wave_slice4_edge_test.rbl
rb test tests/media_pcm_wave_slice4_sign_test.rbl
rb test tests/media_pcm_wave_slice4_boundary_test.rbl
rb test tests/media_pcm_wave_slice4_wrap_hardening_test.rbl
rb test tests/media_pcm_wave_slice4_holdout_test.rbl
rb test tests/media_pcm_wave_slice4_final_edge_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_edge_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_final_test.rbl
rb test tests/media_pcm_wave_slice4_hardening_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_hardening_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_holdout_test.rbl
rb test tests/media_pcm_wave_slice5_hardening_test.rbl
rb test tests/media_pcm_wave_slice4_completion_test.rbl
rb test tests/media_pcm_wave_slice6_hardening_test.rbl
rb test tests/media_pcm_wave_slice6_sine_max_test.rbl
rb test tests/media_pcm_wave_slice6_square_max_test.rbl
rb test tests/media_pcm_wave_slice6_triangle_max_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_edge_per_function_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_final_holdout_test.rbl
rb test tests/media_pcm_wave_slice4_resume_edge_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_completion_test2.rbl
rb test tests/media_pcm_wave_review_hardening_test.rbl
rb test tests/media_pcm_wave_review_fixes_test.rbl
rb test tests/media_pcm_wave_review_followup_test.rbl
rb test tests/media_pcm_wave_public_contract_golden_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_completion_test.rbl
rb test tests/media_pcm_wave_slice7_precision_test.rbl
rb test tests/media_pcm_wave_slice4_closure_test.rbl
rb test tests/media_pcm_wave_slice4_resume_final_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_edge2_test.rbl
rb test tests/media_pcm_wave_review_resume_edge_test.rbl
rb test tests/media_pcm_wave_review_round2_hardening_test.rbl
rb test tests/media_pcm_wave_exact_remainder_ulp_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_finish_test.rbl
rb test tests/media_pcm_wave_slice4_requeue_review_edge_test.rbl
```
