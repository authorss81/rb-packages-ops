# media_pcm_wave — Slice 3/4 Hardening Ledger

Package: `packages/media_pcm_wave` (pkg-media.graphics.pcm-145 and
pkg-media.graphics.pcm-155)
Concept id: `media.graphics.pcm_wave`
Scope: Slice 3 and Slice 4 hardening. Existing public API and every existing
test are preserved unchanged. New edge-case, malformed-input, spec-compliance,
subnormal-phase, and bounded stress coverage is added without removing any
working behavior.

## Changes

Source (`src/media_pcm_wave.rb`, mirrored through the package-local
`packages/media_pcm_wave/modules/media_pcm_wave.rb` symlink and the repo-root
`modules/media_pcm_wave.rb` symlink):

- Added `_mpw_is_finite()` using the standard `value is not value` (NaN) and
  `value - value is not 0` (infinity) probes. `_mpw_number()` now rejects
  non-finite numeric values in addition to non-numbers.
- Added validated entry helpers `_mpw_frequency`, `_mpw_sample_rate`, and
  `_mpw_duration`; all generators use them so every public path shares the
  same finite, sign, and magnitude rules.
- Added inclusive safety caps: `MPW_MIN_SAMPLE_RATE` (`1e-9`),
  `MPW_MAX_SAMPLE_RATE` (`1e7`), `MPW_MAX_SAMPLES` (`1e6`),
  `MPW_MAX_FREQUENCY` (`1e9`), `MPW_MAX_PHASE_MAGNITUDE` (`1e12`),
  `MPW_MAX_AMPLITUDE` (`1e6`), `MPW_MAX_SAMPLE_MAGNITUDE` (`1e150`),
  `MPW_MAX_TRACKS` (`256`), and `MPW_MAX_MIX_SAMPLES` (`1e6`).
- `_mpw_sample_count` now rejects oversized requests before multiplying, using
  `duration > MPW_MAX_SAMPLES / sample_rate`. This avoids raw VM overflow for
  huge durations or rates and preserves the existing `round(rate * duration)`
  contract for all accepted inputs.
- `_mpw_samples` rejects lists longer than `MPW_MAX_SAMPLES`, non-finite
  values, and samples whose magnitude exceeds `MPW_MAX_SAMPLE_MAGNITUDE`,
  preventing overflow in RMS squaring and multi-track accumulation while
  preserving copy-on-input behavior.
- `_mpw_track_list` rejects more than `MPW_MAX_TRACKS` tracks, pre-scans list
  lengths to reject a mixed-sample total above `MPW_MAX_MIX_SAMPLES` before
  copying, then validates every track as before.
- `mix_tracks` caps a custom `limit` at `MPW_MAX_SAMPLE_MAGNITUDE`.
- `clamp_sample` now rejects non-finite values and bounds through the shared
  finite-number validator; inclusive clamping and custom bounds are unchanged.
- No public signatures, return shapes, waveform formulas, duty-cycle
  semantics, default arguments, clipping rules, or existing behavior inside
  the caps were changed.

README now documents non-finite rejection and the inclusive resource limits.
`rb.toml` port notes record the Slice 3 validation and caps.

## Follow-up hardening (post-review)

- Replaced per-sample `push` accumulation in every generator and in
  `mix_tracks` with `append` on a local output list. Output construction is now
  linear rather than quadratic; near-cap generation and mixing complete without
  raw VM step-budget errors.
- `_mpw_samples` no longer copies an input list solely to validate it: it
  validates in place and returns the original list, since sample lists are
  immutable. `_mpw_track_list` likewise validates tracks without copying them.
- Added `MPW_MAX_MIX_WORK` (`2000000` sample operations). `_mpw_track_list`
  rejects `max track length * track count` above that cap with a
  `media_pcm_wave:` error before validation or mixing begins.
- Added `MPW_MAX_CYCLE_MAGNITUDE` (`2^52` cycles, exclusive). All generators
  reject a last-sample `frequency * duration` span plus `abs(phase) / (2*pi)`
  that reaches the cap with a package-prefixed error rather than silently
  producing a degenerate constant square/triangle waveform. `2^52` is the
  first magnitude where IEEE-754 double spacing is `1.0`, so fractional cycle
  position is lost at and above it.
- `_mpw_sample_count` now validates its own sample rate and duration inputs, so
  direct calls cannot reach a core division-by-zero.
- Replaced `export all` with an explicit export list documenting the six public
  functions. The Redblue 0.16.0 VM still resolves underscore-prefixed helpers
  by name through `import ... to X`, so they remain internal by convention
  rather than by access control. Their behavior is covered directly.
- README resource-limit claims now describe the work cap, in-place validation,
  and phase-precision cap accurately.

## Round 2 review fixes

- Corrected the cycle-precision cap from `2^53` to an exclusive `2^52`. The
  guard now bounds `frequency * ((count - 1) / sample_rate) + abs(phase) /
  (2*pi)`, so a permitted span near the cap can no longer be pushed over it by
  a large phase argument. The previously accepted
  `square_wave(1000000000, 0.15, 4800000)` style spans are now rejected instead
  of degenerating into constant output.
- Added boundary tests for acceptance just below `2^52`, rejection at/above it
  for all three generators, rejection of the known degenerate parameter
  combination, and phase-offset rejection.
- Replaced the vacuous helper-export assertion with a real unknown-member
  rejection test plus a direct internal-helper validation test, and removed the
  false claim that helpers are inaccessible through the module surface.
- Extended malformed-argument coverage to the required and optional parameters
  of every generator instead of only `sine_wave`.
- Corrected the README test command for `rb 0.16.0`, which rejects a directory
  argument.

## Round 3 edge extension

- Added `tests/media_pcm_wave_edge_test.rbl` (canonical `.rbl` for new files)
  without modifying the source or any existing test. It covers direct
  `_mpw_wrap01` and `_mpw_is_finite` behavior, signed-zero frequency/duration,
  sub-sample durations, one-cycle phase invariance, inclusive frequency and
  phase maxima on every generator, exact `MPW_MAX_SAMPLES` acceptance and
  overflow rejection through `_mpw_sample_count`, one-sided clamp bounds,
  negative-limit mixing, malformed tracks mixed with valid tracks, nested and
  non-numeric RMS samples, in-place RMS immutability, prefixed validation
  errors, the exact `MPW_MAX_TRACKS` boundary, non-zero-frequency duty-cycle
  extremes, and triangle peak amplitude under phase shift.
- No source changes were required: every new assertion passes against the
  existing validated entry points and caps, confirming the Slice 3 contracts.

## Round 4 review fixes

- Replaced absolute `frequency * time` phase evaluation with incremental
  wrapped-cycle accumulation in `sine_wave`, `square_wave`, and
  `triangle_wave`. The initial phase is wrapped once, then each sample advances
  by `frequency / sample_rate` and wraps modulo one cycle. This removes the
  large-angle error that previously made accepted long-span calls degenerate.
- Moved the precision cap from total cycle span to the per-sample increment
  (`frequency / sample_rate`, exclusive at `2^52`). Long-duration calls with a
  small increment are no longer rejected, while calls whose per-sample
  increment reaches `2^52` still fail with a package-prefixed
  `phase precision` error.
- Corrected `_mpw_sample_count` to accept products in `(MAX, MAX + 0.5)` whose
  rounded count is exactly `MPW_MAX_SAMPLES`, while still guarding the
  multiplication against overflow and keeping `count > MAX` authoritative.
- Validated `_mpw_wrap01` and `_mpw_check_cycle_precision` inputs so direct
  helper calls raise package-prefixed errors instead of raw VM errors.
- Added value-level tests for the reported long-span waveform, a formerly
  degenerate long-span case, non-divisible-rate sample-count boundaries, and
  direct helper validation.

## Round 5 review fixes

- Added `_mpw_reduce_phase`, which reduces large initial phases with a
  compensated multi-part decomposition of `2*pi` (`MPW_TWO_PI_0` through
  `MPW_TWO_PI_4`). Phases within `MPW_DIRECT_PHASE_LIMIT` (`1e6` at the time;
  lowered to `1e4` in Round 7) keep the direct division path so exact small
  multiples of `2*pi` and half-cycle
  boundaries retain their previous behavior. Larger phases now preserve
  fractional-cycle position instead of collapsing to an integer or the wrong
  side of a duty/segment boundary. For example,
  `square_wave(0, 1, 1, 1, 0.5, 999999999997.516)` now returns `[1]` and
  `sine_wave(0, 1, 1, 1, 999999999997.516)` matches `math.sin(phase)`.
- Wrapped each generator's per-sample `frequency / sample_rate` increment
  modulo one cycle before accumulation. Since the increment's integer part
  does not affect the sampled cycle position, this keeps `cycle + step` below
  `2` and prevents an accepted increment from crossing the `2^52` precision
  cliff during accumulation. The existing exclusive `2^52` increment cap is
  unchanged.
- Added independent-reference regression tests for large positive and negative
  phases: the reported reproducer, the inclusive phase maximum, hard-coded
  high-precision square/triangle expectations, and `math.sin(phase)` as the
  sine reference. Replaced the two self-referential `phase / (2*pi)` expected
  calculations in the hardening suite with those independent references.
- Added a modulo-one increment test showing that `frequency = 4.5` produces the
  same samples as `frequency = 0.5`, and that an integer increment behaves like
  zero.
- Added the repo-root `modules/media_pcm_wave.rb` symlink so
  `import media_pcm_wave` works from the repository root like the other
  packages.

## Round 6 additional edge-compliance extension

- Added `tests/media_pcm_wave_extra_test.rbl` (canonical `.rbl`, no source or
  existing test changes). It covers zero-amplitude silence for all three
  waveforms (including a non-zero phase), signed-zero and `1e-150` RMS levels,
  phase applied to single-sample buffers, mixing with interior empty tracks,
  exact mix-limit equality in both directions, stable reduction of large
  positive and negative phases, and bounded finite output at the amplitude cap.
- No source changes were required: all new assertions pass against the existing
  Slice 3 validation, caps, and wrapped-phase implementation.
- Note: Redblue 0.16.0 itself rejects a non-finite numeric literal (for example
  `1e309`) before it reaches a package call, and `0 / 0` raises a division-by-
  zero error at evaluation time. The package-level finite-number guards remain
  in place as defense in depth but cannot be exercised through a public call
  with a literal non-finite argument; no core support is missing for the
  documented API.

## Round 7 delta-verification review fixes

- Removed the rounded integer-turn shortcut in `_mpw_reduce_phase` that
  returned `0` whenever a double phase exactly equalled
  `round(phase / 2*pi) * 2*pi`. That equality only proves the double rounded to
  the product; it does not prove the true residual is zero. The compensated
  decomposition now always supplies the residual for accepted large phases.
  For example, `996808064889.3071` now reduces to `0.999989230702...` instead of
  `0`, so `square_wave(0, 1, 1, 1, 0.5, 996808064889.3071)` correctly returns
  `[-1]` and the sine/triangle values match high-precision references.
- Lowered `MPW_DIRECT_PHASE_LIMIT` from `1e6` to `1e4`. The old threshold let
  direct division round `999997.2159715134 / (2*pi)` to exactly `0.5`, placing
  a true sub-half-cycle phase on the wrong side of the duty boundary. Phases
  through the new threshold still use the direct path, preserving exact small
  multiples of `2*pi` and exact half-cycle boundaries; larger phases use the
  compensated path.
- Added `media_pcm_wave_hardening_test.rb` regressions for the integer-turn
  family on both signs, the former threshold boundary on both signs, a
  high-precision table spanning `1e6`–`1e12` radians, positive and negative
  half-cycle/duty boundaries at multiple scales, a fractional per-sample
  increment at an extreme long span, and a deterministic `1e6`–`1e12`
  consistency sweep comparing sine to `math.sin` and default-duty square to the
  sine sign.
- No public API, defaults, caps, or existing passing behavior was removed.

## Round 8 delta-verification review fixes

- Fixed the per-sample phase increment to use the exact fractional remainder
  `(frequency mod sample_rate) / sample_rate` instead of the rounded
  `frequency / sample_rate` quotient. Below the documented `2^52` cap, IEEE-754
  spacing is already `0.5` in `[2^51, 2^52)`, so the old quotient rounded away
  true fractional drift (for example `0.040978...` became `0`) and could
  collapse a long waveform to a constant. The remainder form preserves the
  fraction for every accepted increment while leaving the exclusive `2^52` cap,
  phase reduction, defaults, and public API unchanged.
- Corrected previously lossy test expectations that encoded the rounded
  quotient. `sine_wave(4500000, 1e-9, 2e9)` now checks the true
  `sin(2*pi*0.719732...)` value instead of `0`, and the extreme-span tests use
  independent high-precision references for sine, square, and triangle.
- Added 10,000-sample long-buffer regressions for
  `frequency = 2251799.813935248` (the reported degenerate case) and
  `frequency = 4000000.000000001`, both at a `1e-9` sample rate. They compare
  selected sample indices plus square duty run counts against independently
  computed high-precision phase references, so a `0` or `0.5` step can no
  longer pass. The former case now crosses the duty boundary at sample 13 as
  expected instead of returning constant `1` values.
- Verified `ops-core/verify.sh media_pcm_wave` exits 0 for all six test files.

## Slice 4 hardening (pkg-media.graphics.pcm-155)

Goal: harden `_mpw_wrap01` / phase reduction so negative sub-ULP phases keep
the correct square-wave duty sign, add regressions across all three waveforms,
and reconcile or retire the obsolete `2^52` quotient cap against the
remainder-based increment.

- Found and fixed the remaining sign-loss path. A negative radian phase small
  enough that `phase / (2*pi)` underflows to negative zero used to reduce to
  cycle `0`, flipping the square wave high and giving sine/triangle a zero
  instead of a negative value. `_mpw_reduce_phase` now detects the underflow
  quotient (`quotient is 0` with a negative phase or remainder) and returns
  `MPW_NEXT_BELOW_ONE` (`0.9999999999999999`), so the just-below-zero sign is
  preserved for sine, square, and triangle samples.
- The same guard is applied on both the direct small-phase path and the
  compensated large-phase path, and it deliberately does not trigger for exact
  negative multiples of `2*pi` (for example `-2*pi` and `-4*pi`) or signed
  zero, which continue to reduce to `0`.
- Retired the obsolete `2^52` quotient cap from `_mpw_check_cycle_precision`.
  It no longer computes or limits the `frequency / sample_rate` quotient; it
  now validates the actual remainder-based increment
  `(frequency mod sample_rate) / sample_rate` for finiteness. Quotients far
  above `2^52` are accepted because the wrapped remainder still carries the
  fractional cycle.
- Added `tests/media_pcm_wave_subulp_test.rbl` with 14 regressions covering
  direct `_mpw_wrap01` on negative subnormal cycles (including interior
  subnormals and signed zero), phase reduction across the subnormal radian
  range and the quotient-underflow boundary, square duty boundaries,
  sine/triangle signs, exact-multiple and signed-zero non-regression, positive
  sub-ULP leading-edge behavior, acceptance of a quotient far above the
  retired `2^52` cap with independently computed sine/triangle references,
  sub-ULP sign preservation in a non-zero-frequency buffer, negative cycles one
  ULP below an integer, negative phases around the half-ULP quotient threshold,
  a huge integer quotient paired with a finite remainder increment, and
  large negative phases just below a compensated cycle multiple.
- No public API, defaults, caps, or existing passing behavior was removed.

## Slice 4 review extension

- Re-audited the `_mpw_wrap01` / `_mpw_reduce_phase` sign guards against
  adversarial doubles. The quotient-underflow guard, the direct-path guard,
  and the compensated large-phase guard all agree that negative phases whose
  fractional cycle cannot be represented (sub-ULP below zero) reduce to
  `MPW_NEXT_BELOW_ONE`, while exact negative multiples of `2*pi` and signed
  zero still reduce to `0`.
- Added three extra sub-ULP regressions to lock in direct `_mpw_wrap01`
  behavior for negative cycles one ULP below an integer (the `wrapped >= 1`
  branch), the half-ULP quotient threshold (`2^-51`, `2^-52`, `2^-53`, `2^-54`
  radians) across square duty, sine, and triangle, and the retired `2^52`
  quotient cap accepting a huge integer quotient whose remainder-derived
  increment is finite and already wrapped into `[0, 1)`. No source changes
  were needed; the existing guards pass every new case.
- Added a fourth review regression for large negative phases just below a
  compensated cycle multiple (2000 turns plus 1e-9, 1e-11, and 2e-12 radian
  deltas), confirming the compensated `_mpw_reduce_phase` path keeps the
  just-below-one cycle and negative sine/square/triangle sign.
- Added `tests/media_pcm_wave_test.rbl`, the canonical `.rbl` nominal plus
  edge/failure suite requested by the package layout. It exercises nominal
  generation for all three waveforms, clamp/mix/RMS analysis, negative
  sub-ULP sine/triangle signs and square duty boundaries, direct quotient
  underflow wrapping, exact negative multiples and signed zero, positive
  sub-ULP leading-edge behavior, negative phases just below a small cycle
  multiple, acceptance of a huge quotient with a finite remainder increment,
  and representative package-prefixed failure paths. No source changes were
  needed; the existing Slice 4 guards pass every case.
- Added `tests/media_pcm_wave_slice4_regression_test.rbl`, a compact Slice 4
  regression pass that exercises negative sub-ULP phase sign preservation for
  sine, square (multiple duty boundaries), and triangle, maps direct
  `_mpw_reduce_phase`/`_mpw_wrap01` to the just-below-one cycle, keeps negative
  non-sub-ULP and exact-multiple/signed-zero phases on the correct side, and
  confirms the retired `2^52` quotient cap accepts a huge finite
  remainder-based increment with correct two-sample output.
- Suite total at that point was 142 tests
  (25 + 49 + 3 + 9 + 20 + 7 + 14 + 10 + 5).

## Slice 4 additive edge extension

- Added `tests/media_pcm_wave_slice4_edge_test.rbl` (canonical `.rbl`, no
  source or existing test changes) to lock in five gaps not covered by the
  earlier suites: the square duty-zero boundary for negative sub-ULP phases,
  `_mpw_wrap01` on negative proper fractions and integer boundaries
  (`-0.25`, `-0.5`, `-1.5`, `-1`, `-2`, signed zero), large negative phases
  near the maximum accepted magnitude with sine/square/triangle sign agreement,
  retired `2^52` quotient-cap acceptance across several
  frequency/sample-rate pairs whose remainder-derived increments stay finite
  and inside `[0, 1)`, and a non-zero-frequency buffer proving a negative
  sub-ULP phase keeps its just-below-zero sign on the first sample before the
  remainder-based step advances to a positive second sample.
- No source changes were required: every new assertion passes against the
  existing `_mpw_wrap01`/`_mpw_reduce_phase` guards and remainder-based
  increment, confirming the Slice 4 contracts. Suite total is now 147 tests.

## Slice 4 independent-oracle extension (pcm-155 re-verification)

- Re-ran `bash ops-core/verify.sh media_pcm_wave target-repo`; it already
  exited 0 against the existing source and ten test files, so no working code
  or tests were removed.
- Added `tests/media_pcm_wave_slice4_sign_test.rbl` (canonical `.rbl`, no
  source or existing test changes) as an independent-oracle check: negative
  sub-ULP sine values are compared to `math.sin(phase)` and square outputs to
  the correct duty sign across five duties, large negative phases up to just
  below the `1e12` magnitude cap are compared to `math.sin(phase)` and the
  square sign it implies, triangle stays negative just below compensated
  cycle multiples, and a quotient of `1e18` (far above the retired `2^52`
  quotient cap) is accepted with a finite remainder-based increment.
- The same canonical suite also locks in non-regression around the sign guard:
  negative subnormal `_mpw_wrap01` cycles map to the largest double below one,
  exact negative multiples of `2*pi` and signed zero still reduce to zero, and
  the square duty-zero/one extremes keep their correct levels for negative
  sub-ULP phases.
- No source changes were required; the existing `_mpw_wrap01` quotient
  underflow guard, `_mpw_reduce_phase` direct/compensated guards, and
  remainder-derived increment pass every independent reference. Suite total is
  now 152 tests.

## Slice 4 integer-turn boundary remediation (pcm-155 re-verification)

- Re-ran `bash ops-core/verify.sh media_pcm_wave target-repo`; it exited 0
  against the existing source and eleven test files, so no working code or
  tests were removed.
- Found one remaining sign-loss edge case in the direct phase-reduction path.
  For a negative phase such as `-17 * (double)2*pi` or
  `-100 * (double)2*pi`, `phase / (2*pi)` rounds to an exact negative integer,
  so `_mpw_wrap01` returned `0` even though the true compensated residual is
  negative (the double lies just below the real cycle multiple). That flipped
  sine/triangle to zero and the square wave to the high level, even though
  `math.sin(phase)` is negative and the duty sign should be low.
- Added `_mpw_compensated_remainder(phase, turns)` and reused it in both
  reduction paths. The direct path now checks the compensated residual only
  when the wrapped cycle is zero and the phase is negative: a negative residual
  returns `MPW_NEXT_BELOW_ONE`, while a non-negative residual keeps the
  existing `0` snap. This preserves the documented exact-small-multiple
  behavior for `-pi`, `-2*pi`, `-3*pi`, and `-4*pi` (whose residuals are
  non-negative) and only changes the genuinely just-below-boundary phases.
- The compensated large-phase path still applies its quotient-underflow guard
  and now shares the same residual helper; no public API, defaults, caps, or
  passing behavior was changed.
- Added `tests/media_pcm_wave_slice4_boundary_test.rbl` (canonical `.rbl`, five
  tests). It compares `-17*2*pi`, `-21*2*pi`, `-25*2*pi`, `-50*2*pi`, and
  `-100*2*pi` against `math.sin(phase)` for sine and the correct duty sign for
  square, plus negative triangle, while locking in the zero-snap for
  `-1*2*pi` through `-4*2*pi` and `-1591*2*pi`, the existing sub-ULP
  just-below-one behavior, a stepping non-zero-frequency buffer, and retired
  quotient-cap acceptance.

## Tests

- `tests/media_pcm_wave_test.rb` — existing 25 tests (unchanged, passing).
- `tests/media_pcm_wave_hardening_test.rb` — 49 tests: omitted and
  explicit-`nothing` defaults, zero-duration empty output, rounded sample
  counts, sine/triangle reference samples, quarter-cycle phase shifts,
  multiple cycles per duration, zero-frequency DC behavior, exact square duty
  boundaries, negative phase wrapping, zero amplitude silence, inclusive and
  over-cap frequency/phase/sample-rate/amplitude bounds, sample-count overflow
  rejection with package-prefixed messages, extreme finite sample magnitude
  rejection for RMS and mixing, permitted `1e150` magnitudes, clamp boundary
  and extreme-value behavior, malformed clamp values and bounds, unequal-track
  sums and clipping, empty track shapes, input immutability, malformed track
  containers and shapes, track-count and mixed-sample-total caps, oversized
  sample-list rejection, invalid mix limits, analytic RMS values, malformed
  RMS inputs, malformed required and optional arguments for every generator,
  malformed duty cycles, value-level phase assertions, incremental
  accumulation at extreme long spans, formerly degenerate long-span
  acceptance, inclusive boundary acceptance below `2^52`, at/above-cap
  rejection, phase-offset wrapping without a spurious cap rejection,
  non-divisible-rate sample-count boundaries, unknown-module-member rejection,
  direct internal-helper validation, large integer-turn/threshold regressions
  with high-precision references, positive and negative duty-boundary tables,
  corrected high-precision extreme-span expectations, 10,000-sample
  fractional phase-drift regressions for the rounded-quotient family, and a
  deterministic `1e6`–`1e12` sine/square consistency sweep.
- `tests/media_pcm_wave_stress_test.rb` — 9 tests: 4096-sample sine bounds and
  RMS, 4096-sample square level/duty balance, 4096-sample triangle bounds and
  RMS, 16-track mixing with a custom limit, analytic constant/alternating RMS,
  rounded sample-count table, 4096-value clamp sweep, a generate → mix → clamp
  → RMS pipeline over 2048 samples, and a near-cap 1,000,000-sample sine
  generator with value-level phase checks.
- `tests/media_pcm_wave_limits_test.rb` — 3 tests: mixing at the exact
  `MPW_MAX_MIX_WORK` cap with a 1,000,000-sample track completes with the right
  length and values, the 256-track/100,000-sample long-track work-cap case is
  rejected with a package-prefixed error, and `rms_level` validates a full
  1,000,000-sample list without copying it.
- `tests/media_pcm_wave_edge_test.rbl` — 20 added edge tests described in
  Rounds 3 and 5 and the Slice 4 hardening above (canonical `.rbl` for new
  files).
- `tests/media_pcm_wave_extra_test.rbl` — 7 added edge-compliance tests
  described in Round 6 above (canonical `.rbl` for new files).
- `tests/media_pcm_wave_subulp_test.rbl` — 14 Slice 4 regressions described in
  the Slice 4 and Slice 4 review extension sections above (canonical `.rbl` for
  new files).
- `tests/media_pcm_wave_test.rbl` — 10 canonical Slice 4 regressions described
  in the Slice 4 review extension section above (canonical `.rbl` for new
  files).
- `tests/media_pcm_wave_slice4_regression_test.rbl` — 5 compact Slice 4
  regressions covering negative sub-ULP sign preservation across all three
  waveforms, direct wrap/reduction to just below one, negative non-sub-ULP and
  exact-multiple/signed-zero behavior, and acceptance of a finite
  remainder-based increment far above the retired `2^52` quotient cap
  (canonical `.rbl` for new files).
- `tests/media_pcm_wave_slice4_edge_test.rbl` — 5 additive Slice 4 edge
  regressions covering the duty-zero boundary for negative sub-ULP phases,
  negative fractional and integer `_mpw_wrap01` boundaries, large negative
  phase sign agreement across all three waveforms, finite remainder increments
  above the retired `2^52` quotient cap across multiple rates, and a
  non-zero-frequency buffer that preserves the first-sample sub-ULP sign before
  advancing (canonical `.rbl` for new files).
- `tests/media_pcm_wave_slice4_sign_test.rbl` — 5 independent-oracle Slice 4
  regressions covering negative sub-ULP sign preservation for sine, square
  duties, and triangle, large negative phase agreement with `math.sin`, triangle
  negativity just below compensated cycle multiples, finite
  remainder-increment acceptance far above the retired `2^52` quotient cap, and
  exact-negative-multiple/signed-zero plus duty-zero/one non-regression
  (canonical `.rbl` for new files).
- `tests/media_pcm_wave_slice4_boundary_test.rbl` — 5 integer-turn boundary
  regressions described in the Slice 4 integer-turn remediation section above
  (canonical `.rbl` for new files).
- `tests/media_pcm_wave_slice4_wrap_hardening_test.rbl` — 4 focused pcm-155
  regressions covering negative sub-ULP duty sign across sine, square, and
  triangle, direct `_mpw_wrap01`/`_mpw_reduce_phase` mapping to the largest
  double below one, exact and near negative multiples, and finite
  remainder-based increment acceptance above the retired `2^52` quotient cap
  (canonical `.rbl` for new files).

## Slice 4 pcm-155 final re-verification

- Re-ran `bash ops-core/verify.sh media_pcm_wave target-repo` from the workspace
  root against the existing source and all thirteen test files: exit 0,
  `[PASS] Package 'media_pcm_wave' passed delta verification (13 test file(s))`.
- Re-ran `rb lint` on the source: exit 0. No placeholders, FFI shims, or
  `[BLOCKED_BY_CORE]` items are present.
- Audited `_mpw_wrap01` and both `_mpw_reduce_phase` paths against negative
  subnormal/normal phases, quotient underflow, exact negative cycle multiples,
  signed zero, and large negative phases just below compensated multiples. The
  existing guards already preserve the square-wave duty sign and all three
  waveform signs, so no working source or test code was removed or rewritten.
- The only stale documentation was reconciled: the README test list now names
  every canonical test file, and this ledger records the thirteenth file
  (`media_pcm_wave_slice4_wrap_hardening_test.rbl`) and the repaired total.

## Slice 4 requeue edge extension

- Added `tests/media_pcm_wave_slice4_requeue_edge_test.rbl` (canonical `.rbl`,
  no source or existing test changes) with one fresh edge/failure case per
  exported function:
  - `sine_wave` rejects negative durations and holds a negative sub-ULP phase
    sign when the full-cycle frequency yields a zero per-sample step.
  - `square_wave` rejects negative durations and treats signed-zero duty cycles
    as the low boundary while preserving the sub-ULP negative phase sign.
  - `triangle_wave` rejects negative durations and holds a negative sub-ULP
    phase sign when the per-sample step is exactly zero.
  - `clamp_sample` preserves subnormal-width intervals and rejects their
    one-subnormal reversal.
  - `mix_tracks` rejects a signed-zero limit and clips a subnormal sum at a
    subnormal custom limit.
  - `rms_level` scales maximum-magnitude samples across silence and still
    rejects a one-ulp magnitude overflow inside a cancelling list.
- No source changes were required: the existing `_mpw_wrap01` quotient
  underflow guard, direct/compensated phase reduction guards, and
  remainder-based increment already preserve the negative sub-ULP duty sign.

## Verification

- `rb test` for all seventeen files: 192/192 passing
  (25 + 49 + 3 + 9 + 20 + 7 + 5 + 14 + 10 + 5 + 5 + 5 + 4 + 8 + 9 + 8 + 6).
- `bash ops-core/verify.sh media_pcm_wave target-repo`: exit 0,
  `[PASS] Package 'media_pcm_wave' passed delta verification (17 test file(s))`.
- `rb lint` passes for the source and the new/extended test files.
- No `[BLOCKED_BY_CORE]` items.

## Slice 6 review fixes (pkg-media.graphics.pcm-155)

- Canonicalized exact positive and negative direct-range multiples of `2*pi`
  (`turns` in `1, 4, 5, 8, 1591` and all other direct values) to cycle `0`, so
  `sine_wave`, `square_wave`, and `triangle_wave` agree deterministically on
  both signs and on small and large exact turns. Non-exact near-boundary
  phases still use the compensated residual for their side of the boundary.
- Hardened every exposed `_mpw_*` helper argument: `_mpw_fail` and label-based
  helpers now preserve the `media_pcm_wave:` runtime error prefix even for
  non-text labels or reasons, `_mpw_normalize_zero` rejects non-finite values,
  `_mpw_check_cycle_precision` enforces the `MPW_MAX_SAMPLES` count cap, and
  `_mpw_wrap01` enforces the `MPW_MAX_PHASE_MAGNITUDE` working cap.
- Replaced incremental phase addition in all three generators with Kahan
  compensated accumulation, preventing cumulative phase drift across the full
  `1,000,000`-sample window when multiplied by amplitudes up to `1,000,000`.
- Replaced the tautological `_mpw_compensated_remainder` test with independent
  high-precision residual references across small/large, positive/negative,
  near-boundary phases, with cycle-side and square/triangle sign assertions.
- Added `tests/media_pcm_wave_slice6_hardening_test.rbl` and updated the
  conflicting exact-multiple expectations in the earlier completion, boundary,
  edge, and wrap-cap suites. `bash ops-core/verify.sh media_pcm_wave .` exits 0
  with 24 test files passing.

## Attribution

Waveform, RMS, clamping, and track-mixing semantics continue to follow NumPy
(BSD-3-Clause), SciPy signal processing (BSD-3-Clause), Python `audioop`
(PSF-2.0), and pydub (MIT) as recorded in `rb.toml`. This package remains an
original pure Redblue implementation with no copied upstream source and no
FFI shims.

## Slice 4 requeue holdout extension

- Added `tests/media_pcm_wave_slice4_requeue_holdout_test.rbl` (canonical `.rbl`)
  with a fresh edge or failure case for every exported function:
  - `sine_wave` rejects non-positive and oversized sample rates, returns an
    empty list for signed-zero duration, and preserves a negative sub-ULP phase
    sign at the minimum accepted sample rate.
  - `square_wave` rejects non-numeric duty cycles, negative frequency, and zero
    sample rate, and preserves the duty sign at an aliased maximum frequency.
  - `triangle_wave` rejects out-of-range phase magnitudes and oversized sample
    rates, preserves a negative sub-ULP phase sign, and canonicalizes zero
    amplitude output to literal zero.
  - `clamp_sample` rejects boolean values and non-numeric bounds and
    canonicalizes one-sided subnormal clamps to literal zero.
  - `mix_tracks` rejects a 257-track input with a package-prefixed message,
    rejects boolean/nested sample elements, clips to a custom limit, and
    canonicalizes zero output.
  - `rms_level` returns the magnitude of a single maximum-magnitude sample,
    rejects boolean and `nothing` elements, and stays finite on mixed-sign
    subnormal samples.
- No source changes were required: the existing wrap/reduce guards and
  validation already pass all old and new tests.
- Reconciled the README test list to name all 22 canonical test files.

## Verification

- `bash ops-core/verify.sh media_pcm_wave target-repo`: exit 0,
  `[PASS] Package 'media_pcm_wave' passed delta verification (22 test file(s))`.
- New holdout test file: 6/6 passing.
- No `[BLOCKED_BY_CORE]` items.

## Slice 4 resumed final hardening extension

- Inspected the interrupted attempt's files and preserved all existing source
  and passing tests.
- Added `tests/media_pcm_wave_slice4_resume_final_test.rbl` with fresh
  per-public-function edge/failure coverage:
  - `sine_wave` rejects nested-list phases, accepts max-rate zero duration,
    and canonicalizes a signed-zero phase render to literal `0`.
  - `square_wave` treats a positive subnormal duty as in-range, canonicalizes
    signed-zero duty to zero, and rejects negative subnormal duty.
  - `triangle_wave` rejects a non-numeric frequency and preserves negative
    sub-ULP phase sign at the maximum sample rate.
  - `clamp_sample` accepts equal signed-zero bounds and rejects a non-numeric
    lower bound with a package-prefixed error.
  - `mix_tracks` clips at a subnormal positive limit and rejects a non-numeric
    limit.
  - `rms_level` is order independent at subnormal/max-magnitude extremes,
    canonicalizes signed zero, and rejects nested-list samples.
- Reconciled the README test command list with all canonical test files.
- Verification command and results recorded below after the delta gate run.

### Timeout blocker fix

- `media_pcm_wave_slice6_hardening_test.rbl` ran all three 1,000,000-sample
  max-amplitude generators in one VM process and exceeded the 300-second
  per-file delta-gate timeout.
- Preserved every assertion by splitting the three heavy tests into
  `media_pcm_wave_slice6_sine_max_test.rbl`,
  `media_pcm_wave_slice6_square_max_test.rbl`, and
  `media_pcm_wave_slice6_triangle_max_test.rbl`, leaving the three fast
  hardening tests in the original file.


## Final review hardening

- Rewrote `_mpw_exact_remainder` binary long division with an explicit
  overflow-free scaling guard and `scaled <= remainder < 2*scaled` Sterbenz
  invariant. The scaling loop doubles only when the doubled power of two is at
  most the remainder, so every subtraction is exact and every quotient bit is
  exact independent of division rounding; subnormal divisors and ratios up to
  the full allowed 1e18 range match exact rational `fmod` bit-for-bit.
- Replaced the recursive fallback in `_mpw_fail_closed` with an unconditional
  out-of-bounds list read after the package-prefixed `to_number` probe. The
  typed probe preserves package-prefixed diagnostics on normal hosts, while
  the non-numeric list trap prevents normal return even on a host that returns
  from `to_number`.
- Documented honestly that Redblue export lists are declarative and underscore
  helpers remain import-reachable, so every helper is hardened as a
  self-validating seam; updated the export-surface test title/comment and
  README accordingly.
- Tightened existing exact-remainder golden vectors from 1e-9 tolerances to
  bit-exact equality, and added
  `tests/media_pcm_wave_exact_remainder_ulp_test.rbl` with rational-golden
  public waveform and direct remainder vectors across minimum/maximum rates,
  non-power-of-two adversarial rates, subnormal divisors, and extreme ratios,
  plus malformed direct-helper coverage.


## Resumed review fixes (pkg-media.graphics.pcm-155)

- Replaced the placeholder scratch tests `tests/_d.rbl`, `tests/_d3.rbl`, and
  `tests/_d4.rbl` with `tests/media_pcm_wave_review_resume_edge_test.rbl`,
  which adds fresh edge or failure coverage for every exported function:
  boolean/signed-zero sine amplitude, boolean duration/duty and duty-one
  sub-ULP square behavior, boolean sample rate and signed-zero triangle
  amplitude, exact and over-cap clamp bounds, subnormal `mix_tracks` clipping
  with boolean sample rejection, mixed-extreme `rms_level` scaling with
  boolean sample rejection, and whole-sample-count validation for
  `_mpw_check_cycle_precision`.
- Removed `assert` dependence from `_mpw_fail` and routed every failure through
  the assertion-free deterministic VM trap `_mpw_abort`: a missing record-field
  lookup raises a catchable Runtime failure whose message embeds the complete
  package-prefixed validation text, backed by runtime-variable division by
  zero so no normal return is reachable even if the lookup is coerced.
  `_mpw_fail`, `_mpw_fail_closed`, and public validators are all verified to
  throw package-prefixed `Runtime` failures without evaluating any non-finite
  arithmetic before the call.
- `_mpw_check_cycle_precision` now rejects fractional `count` values with a
  package-prefixed error while accepting integral-valued floats such as `2.0`.
- Rewrote the non-finite false-positive tests in
  `media_pcm_wave_review_hardening_test.rbl`, `media_pcm_wave_slice7_precision_test.rbl`,
  and the other suites to use non-numeric sentinel values and assert the
  package prefix, so a host-side arithmetic exception can no longer satisfy a
  catch block. Added `_mpw_is_finite_probe` to exercise NaN (self-inequality)
  and Infinity (non-zero self-difference) classification branches without
  pre-call arithmetic, plus direct-helper NaN/Infinity sentinel rejection across
  every numeric seam and a 24-case helper adversarial table. Added
  `tests/media_pcm_wave_review_round2_hardening_test.rbl` covering the
  assertion-free trap paths, finite predicate seams, fractional/malformed
  sample counts, and 39 public-API sentinel rejections. The ledger and README
  now state honestly that the current VM rejects non-finite float construction
  before package invocation and that the finite guards are defense in depth.
- Reconciled the README test list and documentation with these changes.
- Verified `bash ops-core/verify.sh media_pcm_wave .`: exit 0,
  `[PASS] Package 'media_pcm_wave' passed delta verification (43 test file(s))`.
  `rb lint` passes for the source and new test files; no `[BLOCKED_BY_CORE]`
  items.
