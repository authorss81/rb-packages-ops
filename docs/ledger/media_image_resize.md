# media_image_resize — Slice 2 Hardening Ledger

Package: `packages/media_image_resize` (pkg-media-103)
Scope: Slice 2 hardening. Existing public API and all 28 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_image_resize.rb`, mirrored through
`modules/media_image_resize.rb`):

- Added `_mir_is_finite()` using the standard `value is not value` (NaN) and
  `value - value is not 0` (infinity) probes so whole-number and dimension
  checks cannot accept non-finite values.
- Dimension validation now requires finite whole numbers and rejects values
  above `MIR_MAX_DIMENSION` (`1,000,000`). Crop origins and sizes share the
  same bound.
- Added `MIR_MAX_PIXELS` (`4,000,000`) and reject oversized source images,
  target images, and expanded rotations before allocating or iterating output.
  Flat-record, row-list, and `data`-alias inputs are all covered.
- Added `MIR_MAX_CHANNELS` (`256`) and reject pixels whose consistent channel
  count exceeds the cap.
- Added `MIR_MAX_SAMPLE_MAGNITUDE` (`1e300`) and reject pixel channels and
  rotation backgrounds above the cap. This turns extreme finite inputs such as
  `1.7e308` into package-prefixed errors instead of raw VM overflow during
  bilinear blending.
- `_mir_pixel_is_valid()` now requires finite channel values, and
  `_mir_pixel_in_range()` separately enforces the magnitude cap.
- `_mir_normalize_angle()` rejects non-finite angles while preserving modulo
  360 normalization for finite positive and negative angles.
- Rotation background validation now also enforces the sample magnitude cap.
- Row-list inputs are bounded by dimension and pixel caps before flattening.
- No public signatures, return shapes, canonical `{width, height, pixels}`
  outputs, edge-clamping rules, or existing behavior inside the limits were
  changed.

## Tests

- `tests/media_image_resize_test.rb` — existing 28 tests (unchanged, passing).
- `tests/media_image_resize_hardening_test.rb` — 37 tests: single-pixel and
  constant-image expansion, edge clamping when shrinking and widening single
  rows/columns, exact ramp interpolation, negative whole samples, whole-input
  rounding, downscale averaging, `data` alias handling, canonical output
  records, input immutability, every crop corner, clipping at the last pixel,
  channel-preserving crops, equivalent and negative rotation angles, exact
  quarter-turn channel remapping, tall/wide rotation, constant preservation
  under arbitrary angles, clipped corners, scalar backgrounds, single-pixel
  rotation, malformed containers, incomplete records, invalid dimensions,
  ragged rows, pixel-count mismatches, invalid pixel shapes and channel
  values, channel-cap and magnitude-cap rejection, oversized source/target
  dimensions and areas, malformed crop rectangles, malformed angles, expansion
  flags, and backgrounds, plus oversized background magnitude rejection.
- `tests/media_image_resize_stress_test.rb` — 11 tests: nearest identity for
  sizes 1–12, bilinear identity for sizes 1–10 with fractional samples,
  constant preservation across five up/downscale ratios for grayscale and RGB,
  channel-shape preservation across four aspect ratios, monotonic bounded
  ramps under both resamplers, every single-pixel crop position in a 6×5
  image, four quarter-turns restoring landscape and portrait images, a large
  constant image under arbitrary rotation, a crop→resize→rotate→restore
  pipeline, a 64×64 grayscale downscale/upscale range check, and RGBA channel
  preservation through rotation.

## Verification

- `rb test` for all three files: 76/76 passing.
- `bash ops-core/verify.sh media_image_resize` (run from `ops-core/`):
  exit 0, `[PASS] Package 'media_image_resize' passed delta verification
  (3 test file(s))`.
- `rb lint` passes for the source and both new test files.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Resampling, cropping, and rotation semantics continue to follow the Rust
`image` crate (MIT OR Apache-2.0) and Python Pillow (MIT-CMU) as recorded in
`rb.toml`. This package remains an original pure Redblue implementation with
no copied upstream source and no FFI shims.

---

# media_image_resize — Slice 3 Hardening Ledger

Package: `packages/media_image_resize` (pkg-media-171)
Concept: `media_media_image_resize`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs and all
existing tests from the Slice 2 delivery are preserved. The package remains
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

## Canonical `.rbl` entry

- `src/media_image_resize.rbl` is now the canonical package entry;
  `package.json` and `rb.toml` point `main`/`entry`/`entrypoint` at it.
- `src/media_image_resize.rb` is preserved as a byte-for-byte mirror for
  existing callers.
- `modules/media_image_resize.rbl` resolves to the canonical source, and
  `modules/media_image_resize.rb` continues to resolve to the preserved mirror.
- The original `.rb` test suites remain unchanged; `.rbl` mirrors were added so
  the canonical toolchain runs the same nominal, hardening, and stress suites.

## Source changes

`src/media_image_resize.rbl` (mirrored to `src/media_image_resize.rb`):

- `_mir_validate_pixels` is now self-contained and defensive when called
  directly: it revalidates the width and height, requires the raw pixel value
  to be a list, rejects a pixel count that does not equal `width * height`, and
  then applies the existing channel-count, magnitude, and finiteness checks.
  Public callers already validated the same invariants, so valid results are
  unchanged.
- `_mir_validate_pixels` now enforces the documented shape rule that pixels are
  either all scalars or all lists. Previously a scalar and a one-element list
  had the same channel count and could be mixed accidentally. Images that were
  valid before remain valid.
- `_mir_blank_pixel` now normalizes the background to the image's pixel shape:
  a scalar background is wrapped for a list-valued single-channel image, and a
  one-element list background is reduced for a scalar image. This closes a real
  bug where a scalar background on a list-valued one-channel image produced
  mixed scalar/list output pixels, and prevents the analogous mismatch for
  scalar images.
- `_mir_image_from_rows` now rejects non-list containers with a
  package-prefixed error before calling `length()`. Previously a direct caller
  passing `nothing`, a number, or a record through this helper could surface a
  bare VM error instead of a package validation failure.
- No public function names, signatures, return shapes, documented caps, edge
  clamping rules, or results for previously valid inputs were removed or
  changed.

## Tests

Existing suites (preserved unchanged):

- `tests/media_image_resize_test.rb` — 28 tests, all passing.
- `tests/media_image_resize_hardening_test.rb` — 37 tests, all passing.
- `tests/media_image_resize_stress_test.rb` — 11 tests, all passing.
- Canonical `.rbl` mirrors of all three suites — 28, 37, and 11 tests passing.

New Slice 3 suites:

- `tests/media_image_resize_slice3_edge_cases_test.rbl` — 15 tests:
  mixed scalar/list pixel rejection across every public operation; pixels above
  the magnitude cap rejected everywhere; oversized and malformed arguments
  producing package-prefixed errors; finite, non-number, integer-boundary,
  pixel-shape, pixel-range, and angle-normalization helper probes; direct
  pixel-list validation for shape, length, dimension, area, channel, and
  magnitude errors; 256/257 channel boundaries; background shape and magnitude
  rules; `pixels` precedence over `data`; maximum finite sample interpolation;
  malformed container matrices; row-list versus flat-image equivalence; and
  accepted boundary values.
- `tests/media_image_resize_slice3_spec_test.rbl` — 8 tests:
  nearest-neighbor and bilinear reference vectors across aspect ratios,
  half-away-from-zero rounding and fractional preservation, center-mapped edge
  clamping, per-channel RGB interpolation, crop reference rectangles and
  boundary clipping, clockwise quarter-turn compass orientation for all four
  angles, and arbitrary-angle modulo equivalence for expanded and clipped
  rotations.
- `tests/media_image_resize_slice3_stress_test.rbl` — 8 tests:
  identity for every rectangle up to 7×6 with whole and fractional samples,
  every crop rectangle in a 5×4 image, an 80-iteration deterministic
  Park–Miller resampling sweep with range and integer checks, four quarter
  turns restoring every rectangle up to 6×6, nine arbitrary rotations of a
  constant image, extreme finite constants through resize/crop/rotate, an RGBA
  crop-resize-rotate pipeline, and multi-row monotonic ramp preservation.
- `tests/media_image_resize_slice3_adversarial_test.rbl` — 10 tests:
  floating-point integral angles stay on the exact quarter-turn paths,
  omitted rotation options match explicit `nothing`, transformations leave
  inputs unmodified, maximum-width and maximum-height crops clip without
  scanning, the target area cap rejects before allocation, the row builder
  rejects non-list containers with package-prefixed errors, every output
  exposes only the canonical fields, scalar and one-channel list images keep
  distinct shapes, negative extreme samples stay finite and exact, and hostile
  nullable rotation options are rejected cleanly.

## Verification

- `bash ops-core/verify.sh media_image_resize target-repo`: exit 0,
  `[PASS] Package 'media_image_resize' passed delta verification (10 test
  file(s))`.
- Canonical `.rbl` suites: 28/28, 37/37, 11/11, 15/15, 8/8, 8/8, and 10/10
  passing (117 tests).
- Preserved backward-compatible `.rb` suites: 28/28, 37/37, and 11/11 passing
  (76 tests).
- Total across all ten files: 193 passing.
- `rb lint` passes for the canonical source, the preserved `.rb` mirror, and
  all three new `.rbl` suites.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Resampling, cropping, and rotation semantics continue to follow the Rust
[`image`](https://github.com/image-rs/image) crate (MIT OR Apache-2.0) and the
Python [Pillow](https://github.com/python-pillow/Pillow) project (MIT-CMU) as
recorded in `rb.toml`. Reference vectors were derived from the documented
center-mapping and clamping rules and cross-checked with independent Python
calculations using half-away-from-zero rounding. This package remains an
original pure Redblue implementation with no copied upstream source, no C/Rust
shims, and no FFI.

## Slice 3 continuation: contract coverage

A follow-up audit re-ran the full delta gate and added one contract suite
without changing the source or removing any existing test:

- `tests/media_image_resize_slice3_contract_test.rbl` — 8 tests: whole-number
  float dimensions and crop offsets match the integer calls; right-angle
  rotations ignore the `expand` flag; extreme finite angles stay finite and
  bounded; 256-channel pixels survive nearest, bilinear, crop, and rotation;
  single-row and single-column images survive every transform; row-list inputs
  are never mutated; scalar and list rotation backgrounds keep their shapes;
  and flat pixel lists win when the flat count matches `width * height`.
- The suite documents the existing ambiguity rule for `pixels` fields whose
  flat length equals the pixel count and confirms the preferred interpretation.
- No behavior changed and no `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 continuation: regression coverage

A further audit added one regression suite and a small defensive guard without
removing or changing any public API or existing test:

- `src/media_image_resize.rbl` (mirrored to the preserved `.rb` file) now has
  `_mir_rotate_free` validate that `angle` is finite and that `expand` is
  exactly `yes` or `no` before doing trigonometry or allocating output. The
  public `rotate_image` path already normalizes and validates both arguments,
  so results for valid callers are unchanged; the guard only turns reachable
  private-helper misuse into a package-prefixed error instead of NaN output or
  silent off-canvas sampling.
- `tests/media_image_resize_slice3_regression_test.rbl` — 8 tests: prime and
  single-line 1×N / N×1 / odd-size images through nearest, bilinear, crop, and
  quarter-turn round trips; full and multiple revolutions returning exact
  copies; crop clipping and row-major ordering at every origin with in-bounds
  and oversized rectangles; default rotation backgrounds matching explicit
  zero backgrounds for scalar and RGB images; bilinear outputs staying inside
  the source value range across five target shapes; row-list and flat-record
  inputs agreeing for resize, crop, arbitrary rotation, and quarter turns;
  malformed dimensions, origins, angles, expansion flags, and backgrounds all
  producing package-prefixed errors; and the defensive rotation helper guard.
- `bash ops-core/verify.sh media_image_resize target-repo` continues to exit 0
  with all suites passing.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 continuation: helper hardening and boundary coverage

A further pass hardened two private helpers and added one focused suite without
removing or changing any public API, source file, or existing test:

- `src/media_image_resize.rbl` (mirrored byte-for-byte to the preserved `.rb`
  file) now factors rotation-background validation into
  `_mir_validate_background(image, background)`. Both the public
  `rotate_image` path and the directly reachable `_mir_rotate_free` helper use
  it, so a direct helper call with a mismatched channel count, empty list,
  non-finite value, or over-cap magnitude raises the same package-prefixed
  error instead of producing a malformed output pixel. Public results for
  valid backgrounds are unchanged.
- `_mir_bilinear_pixel` now clamps the lower bounds of the `x1`/`y1`
  neighborhood indices as well as the upper bounds. Public sampling already
  clamps coordinates before reaching this helper, so valid results are
  unchanged; the guard only prevents a direct helper call with a deeply
  negative coordinate from indexing before the first row or column.
- `tests/media_image_resize_slice3_hardening_test.rbl` — 8 tests: direct
  helper background validation for scalar, single-channel list, and RGB
  images; negative bilinear neighborhoods returning edge pixels; oversized
  source areas rejected before payload allocation across all four operations;
  oversized target and direct validation areas rejected; maximum-size crops
  clipping correctly at every origin in a 5×4 image; subnormal-scale samples
  interpolating finitely; empty and non-list rows rejected by every operation;
  and right-angle rotations validating but ignoring their background argument.
- `README.md` lists the new suite in the test commands.
- `bash ops-core/verify.sh media_image_resize target-repo`: exit 0 with all 13
  suite files passing. Canonical `.rbl` suites total 141 tests and the
  preserved `.rb` suites total 76 tests, for 217 passing tests overall.
- `rb lint` passes for the source, the mirror, and the new suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 continuation: final edge and error-path coverage

A final hardening pass made both rotation helpers self-normalizing and added
one consolidated edge/error-path suite without removing or changing any public
API or existing test:

- `src/media_image_resize.rbl` (mirrored byte-for-byte to the preserved `.rb`
  file) now calls `_mir_normalize` at the start of `_mir_rotate_exact` and
  `_mir_rotate_free`. Public callers already normalize first, so valid results
  are unchanged. Direct helper calls now accept the same record and row-list
  input shapes as the public API, and malformed helper input raises a
  package-prefixed validation error instead of a bare VM indexing error.
- `tests/media_image_resize_slice3_final_edge_test.rbl` — 12 tests: rotation
  helpers accepting raw row-list images and matching the public quarter-turn
  result; helper rejection of non-record, empty, ragged, and incomplete images
  with package-prefixed errors; oversized crops clipping at the last row and
  column; crop origins at or beyond the bounds and fractional origins rejected;
  nearest and bilinear target-area caps plus expanded-rotation area caps
  rejected before allocation; large positive and negative angles matching
  quarter turns and full revolutions; 256-channel pixels surviving nearest,
  bilinear, crop, quarter-turn, and arbitrary rotation; extreme finite samples
  remaining finite through every transform; scalar and list backgrounds keeping
  the image pixel shape; all four public operations rejecting a broad malformed
  image matrix cleanly; `pixels` taking precedence over `data` while row and
  flat inputs stay equivalent; and single-pixel RGB images surviving every
  operation.
- `README.md` lists the new suite in the test commands.
- `bash ops-core/verify.sh media_image_resize target-repo`: exit 0 with all 14
  suite files passing.
- `rb lint` passes for the canonical source, the preserved `.rb` mirror, and the
  new suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 continuation: round 7 tolerance dispatch and limit boundaries

A further hardening pass fixed one public-dispatch inconsistency and added one
focused edge/failure suite without removing or changing any existing API or
test:

- `src/media_image_resize.rbl` (mirrored byte-for-byte to the preserved `.rb`
  file) now applies `_mir_snap_quadrant_angle` in `rotate_image` after angle
  normalization and before the exact quarter-turn dispatch. Previously angles
  within `MIR_ANGLE_TOLERANCE` of 90 or 270 degrees bypassed exact remapping
  and, with `expand=no`, returned the unswapped canvas shape with background
  samples instead of the exact rotated image. Angles outside the tolerance
  retain the existing free fixed-canvas behavior, and snapped angles still
  validate their background argument like canonical quarter turns.
- `tests/media_image_resize_slice3_edge_round7_test.rbl` — 5 tests:
  `rotate_image` near-quarter snapping with both `expand` values, outside-
  tolerance behavior, and snap-path background validation; exact custom
  channel-expanded `max_pixels`/`max_samples`/`max_work` boundaries and
  malformed limit rejection for `resize_nearest`; exact bilinear work
  boundaries and malformed limits; exact crop source sample/work boundaries and
  malformed limits; and exact expanded-rotation work boundaries and malformed
  limits.
- `README.md` lists the new round 4–7 suites in the test commands.
- `bash ops-core/verify.sh media_image_resize target-repo`: exit 0 with all 39
  test files passing.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 resumption: exact-quadrant expand contract and forged metadata

Finished the interrupted review-fix pass and added one new edge/failure suite:

- `src/media_image_resize.rbl` (the preserved `.rb` mirror shares the same
  content) now validates optional normalized metadata (`channels`,
  `all_whole`) when present on record inputs, including row-shaped records:
  invalid flag types, inconsistent channel counts when both fields are
  supplied, and `all_whole` mismatches against actual pixels fail with
  package-prefixed errors. Records without normalized metadata and the
  documented data-alias behavior are unchanged.
- `tests/media_image_resize_slice3_resume_edge_test.rbl` — 5 tests covering
  one new edge/failure path per public function plus helper row metadata:
  `resize_nearest` negative-zero and oversized targets; `resize_bilinear`
  forged normalized metadata on row-shaped records; `crop_image` forged
  `all_whole` metadata and out-of-range origins; `rotate_image` forged row
  metadata plus fractional exact-quadrant clipped backgrounds that stay
  unrounded and unaliased; and `_mir_helper_validate_image` row-shaped
  metadata consistency.
- Reconciled stale assertions with the reviewed contract: exact right-angle
  rotations honor `expand` (keep the source canvas and use the validated
  background when `expand=no`), all rotation paths validate backgrounds
  uniformly, and test fixtures no longer construct `0 / 0` outside a `try`
  block or compare mismatched backgrounds.
- `bash ops-core/verify.sh media_image_resize .` (from `target-repo`): exit 0,
  all 31 `.rbl` suite files passing.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 continuation: review round 5 coverage and helper hardening

Addressed the follow-up review findings without changing public signatures:

- Arbitrary-angle rotation now uses a separating-axis destination pixel-area
  coverage test against the continuous source rectangle before bilinear
  sampling. This fixes the data-loss bug where 1x1 and thin images rotated to
  non-quadrant angles produced all-background output because destination pixel
  centers fell between source pixel centers. Exact quadrant turns keep their
  documented center-mapped cropped canvas behavior, and genuinely uncovered
  canvas corners still use the background pixel.
- Replaced every copy-on-push `push(list, value)` output builder in the source
  with in-place `append("name", value)` construction so large image operations
  stay linear instead of quadratic in output pixel count.
- Hardened `_mir_ceil_extent` against non-numeric, non-finite, negative, and
  non-finite-result inputs; `_mir_fail` keeps the package prefix and a text
  reason even for malformed direct arguments; `_mir_limit_value` validates its
  ceiling and label defensively; limits records reject more than 16 fields;
  and `_mir_source_coord` requires `index < target_size` in addition to its
  existing finite/whole/positive/dimension bounds.
- Corrected the rotation extent arithmetic comment (`100000 * sin(5.7e-6
  degrees) = 0.00995`).
- Tightened all negative `catch problem` assertions in
  `media_image_resize_hardening_test.rbl` to require a `Runtime` error whose
  message contains the `media_image_resize:` prefix.
- Reconciled existing arbitrary-angle rotation expectations that assumed
  center-only coverage (tiny-image corners and clipped square canvases) with
  the reviewed area-coverage contract.
- Added `tests/media_image_resize_review_round5_test.rbl` (7 tests) with exact
  value tables for 1x1, 1x3, 2x2, and 3x3 images at 30/45/60 degrees, exposed
  corner checks, direct helper hardening checks, record key-count caps,
  source-coordinate bounds, and large-image builder coverage.
- `bash ../ops-core/verify.sh media_image_resize .` from `target-repo` returned
  exit 0 with all 32 `.rbl` test files passing.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 resume: additional public edge/failure coverage

- Added `tests/media_image_resize_slice3_resume_new_edge_test.rbl` with one new
  edge/failure test per public function: `resize_nearest` rejects cyclic pixel
  payloads and tight work budgets with package-prefixed errors;
  `resize_bilinear` rejects signed-zero targets and low work budgets;
  `crop_image` rejects cyclic pixels outside the requested crop and accepts
  whole-float clipped sizes; `rotate_image` rejects cyclic backgrounds and
  malformed cyclic image records while preserving normal exact rotation.
- `bash ../ops-core/verify.sh media_image_resize` returned exit 0 with all 44
  test files passing.

## Slice 3 final resume: manifest restoration and flat-metadata edge coverage

- Restored the package's `redblue.manifest` (`name media_image_resize`, version
  `0.1.0`, language `0.2.0 to 0.2.0`) so module imports resolve during
  `rb test` and the review gate; without it the interrupted workspace failed
  every suite with `Cannot find module 'media_image_resize'`.
- Added `tests/media_image_resize_slice3_final_resume_test.rbl` with one fresh
  edge/failure test per public function: `resize_nearest` rejects forged flat
  `channels`/`all_whole` metadata, accepts matching flat and `data`-alias
  metadata, and returns detached fractional pixels; `resize_bilinear` rejects
  forged flat metadata and preserves exact fractional interpolation on valid
  metadata; `crop_image` accepts validated `data`-alias metadata and clips
  maximum requested dimensions; `rotate_image` validates flat metadata on both
  exact and free rotation paths and keeps background/source aliases detached.
- `bash ../ops-core/verify.sh media_image_resize .` from `target-repo` returned
  exit 0 with all 48 `.rbl` test files passing (348 tests total).
- No `[BLOCKED_BY_CORE]` condition was encountered.
