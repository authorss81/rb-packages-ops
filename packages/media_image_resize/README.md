# media_image_resize

Pure Redblue image resizing with nearest-neighbor and bilinear scaling,
rectangle cropping, and clockwise or arbitrary rotation. The package runs
entirely on the Redblue VM with no FFI, C shim, or host dependency.

Concept id: `media_media_image_resize`

## Install and import

The canonical package entry is `src/media_image_resize.rbl`. There are no
duplicate source or module mirrors; imports resolve the package's `rb.toml`
entrypoint directly.

```redblue
import media_image_resize to R
```

## Image representation

An image is a record with `width`, `height`, and `pixels` fields. Pixels are
stored in row-major order, so a two-by-two image is:

```redblue
set image to {
    width: 2,
    height: 2,
    pixels: [10, 20, 30, 40]
}
```

A pixel is either one number (grayscale) or a non-empty list of numbers (for
example RGB or RGBA). Every pixel in one image must use the same shape.

```redblue
set rgb_image to {
    width: 2,
    height: 1,
    pixels: [[255, 0, 0], [0, 0, 255]]
}
```

For convenience, a list of rows is also accepted anywhere an image is
expected by the public operations and private helpers, and the `pixels` or
`data` field may contain rows instead of a flat list. Rows must all have the
same length. When the outer list length matches `width * height`, flat pixel
form wins deterministically. In particular, width-one records whose `pixels`
outer length matches `height` are interpreted as flat pixels when valid, so
`{width: 1, height: 2, pixels: [[5], [6]]}` contains two one-channel list
pixels rather than scalar rows; ambiguous nested width-one row shapes such as
`{width: 1, height: 1, pixels: [[[1, 2]]]}` are rejected rather than guessed.
To supply width-one scalar rows, pass a top-level list of rows or a flat
scalar pixel list such as `[5, 6]` instead.

```redblue
set rows to [[10, 20], [30, 40]]
```

```redblue
set row_image to {
    width: 2,
    height: 2,
    pixels: [[10, 20], [30, 40]]
}
```

The `data` field is accepted as an alias for `pixels`. Output images always
use the canonical `{width, height, pixels}` record with flat row-major pixels.

## API

### `resize_nearest(image, new_width, new_height)`

Resizes with nearest-neighbor sampling. Each destination pixel samples the
source pixel whose center is nearest to the destination pixel center.

```redblue
set result to R.resize_nearest({width: 2, height: 1, pixels: [0, 1]}, 4, 1)
expect result.pixels to be [0, 0, 1, 1]
```

### `resize_bilinear(image, new_width, new_height)`

Resizes with bilinear interpolation. Destination pixel centers map back to
fractional source coordinates, the four surrounding pixels are blended, and
coordinates outside the image are clamped to the edge.

Whole-number inputs produce whole-number outputs after rounding, which matches
byte-image resampling. Fractional inputs keep fractional results.

```redblue
set result to R.resize_bilinear({width: 2, height: 1, pixels: [0, 100]}, 3, 1)
expect result.pixels to be [0, 50, 100]
```

```redblue
set image to {width: 2, height: 2, pixels: [0, 100, 200, 100]}
set result to R.resize_bilinear(image, 1, 1)
expect result.pixels to be [100]
```

### `crop_image(image, x, y, width, height)`

Crops a rectangle starting at `(x, y)` with the requested width and height.
The rectangle must start inside the image. If it reaches past the right or
bottom edge it is clipped to the image boundary, so the result may be smaller
than requested.

```redblue
set image to {width: 4, height: 4, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]}
set result to R.crop_image(image, 1, 1, 2, 2)
expect result.pixels to be [5, 6, 9, 10]
```

```redblue
set clipped to R.crop_image(image, 2, 2, 4, 4)
expect clipped.width to be 2
expect clipped.height to be 2
```

### `rotate_image(image, degrees, expand, background)`

Rotates clockwise by `degrees`. Angles are normalized modulo 360, so negative
angles rotate counter-clockwise. Multiples of 90 degrees use exact pixel
remapping; other angles use inverse bilinear sampling around the image center.
Non-quadrant rotations test destination pixel-area overlap against the
continuous source rectangle, so tiny images keep deterministic samples instead
of losing every destination center between source pixel centers.

`expand` is optional and defaults to `yes`. When `yes`, the output canvas
grows to fit the rotated image (a 90 or 270 degree turn swaps width and
height). When `no`, the output keeps the input dimensions: arbitrary rotations
use the background where destination pixels do not overlap the rotated source,
and exact right-angle turns keep the source canvas, filling exposed samples
from the background.

`background` is optional and supplies the pixel used where the rotated image
does not cover the canvas. It defaults to zero for each channel (black, or
transparent black for RGBA). A scalar background is expanded to match a
list-valued single-channel image, and a one-element list background is reduced
to match a scalar image, so output pixels always keep the image's shape.

Expanded canvas extents are computed in floating point and snapped to nearby
integers within roughly one machine epsilon relative to the extent magnitude
(at most about two ULPs at large dimensions) to absorb trigonometric roundoff at
exact quadrants. This is a bounded approximation, not exact geometry: a
representable extent only one ULP above an integer can snap down to that
integer, potentially clipping one output row or column. Wider representable
fractions are preserved and ceiled normally.

```redblue
set image to {width: 3, height: 2, pixels: [0, 1, 2, 3, 4, 5]}
set result to R.rotate_image(image, 90)
expect result.width to be 2
expect result.height to be 3
expect result.pixels to be [3, 0, 4, 1, 5, 2]
```

```redblue
set image to {width: 3, height: 3, pixels: [0, 1, 2, 3, 4, 5, 6, 7, 8]}
set result to R.rotate_image(image, 45, no)
expect result.width to be 3
expect result.height to be 3
```

## Error behavior

Non-record and non-row-list images, missing dimensions, non-positive or
non-whole dimensions, pixel lists whose length does not equal
`width * height`, mixed pixel shapes, non-numeric or non-finite channels,
empty rows, ragged rows, non-positive target sizes, invalid crop origins or
sizes, non-numeric angles, and invalid background pixels raise a Redblue
runtime error. Tests exercise these paths with `try` / `catch`.

Every error raised by this package starts with `media_image_resize:` so callers
can distinguish package validation failures from VM errors.

## Safety limits

To keep malformed or hostile inputs from forcing unbounded work, the package
enforces the following limits before allocating output:

- Each image dimension, target dimension, crop size, and crop origin must be at
  most `1,000,000`.
- Hard ceilings allow at most `4,000,000` pixels, `16,000,000` samples, and
  `266,000,000` work units per call. The default per-call budgets are lower:
  `1,000,000` pixels, `4,000,000` samples, and `68,000,000` work units.
  The work ceilings scale with the sample ceilings because rotation and
  bilinear charge up to 14x samples: validation plus source copy (2x source)
  and 12x output for free rotation or bilinear, or 5x output for exact
  rotation. Nearest, crop, and bilinear output loops also charge a base of 4
  work units per output pixel so one-channel canvases still pay for coordinate
  math, clamping, copying, and list appends. Free rotation charges 10 base work
  units per output pixel plus 12 per channel to cover interpolation math,
  optional rounding, magnitude clamps, and output appends conservatively.
  Row-form input adds a pre-scan charge of 2 per row (at most `2 * 1,000,000`),
  which the hard and default work ceilings include alongside the worst-case
  sample and pixel budgets.
- Every pixel must use at most `256` channels.
- Every channel value must be finite and have magnitude at most `1e300`.
  This prevents extreme finite inputs from overflowing during bilinear
  interpolation or rotation sampling.
- Rotation angles must be finite and are normalized modulo 360 degrees.
- Internal exact-rotation helpers require `turns` to be an integer in `0..3`,
  normalize/validate images defensively, and charge exact/zero-turn copy work.
- Direct normalized-image helpers parse their optional trailing `limits`
  argument and charge validation/copy work against that budget (or the default
  budget when omitted); they never substitute the hard ceiling for the
  caller's configured work limit.
- Right-angle and zero-degree rotations validate the supplied `background`
  argument against the normalized image channel count and magnitude limits
  uniformly, even though an expanded right-angle canvas has no exposed samples.
- Normalized metadata (`channels`, `all_whole`) carried on a record is checked
  for valid flag types and consistency with the pixels, including row-shaped
  records.
- Validation failures use an unconditional fail-closed guard so package errors
  still raise even if a host strips assertions.
- Row-list and record inputs are validated before flattened payload lists are
  allocated. Non-quadrant free rotation checks destination pixel-footprint
  overlap against the continuous source rectangle and uses the background
  where there is no overlap instead of tolerance-clamping outside samples to
  image edges. Image records accept only the documented fields (`width`,
  `height`, `pixels` or `data`, `channels`, `all_whole`); any unknown or extra
  key is rejected by exact-shape comparison without traversing payloads, and records carrying both
  `pixels` and `data` are rejected. Limits records likewise reject unknown
  fields by exact-shape comparison.

Every public function accepts an optional trailing `limits` record, for
example `{max_pixels: 100000, max_samples: 400000, max_work: 1000000}`.
Omitted fields use the defaults, and values can be lowered freely or raised up
to the hard ceilings when a host explicitly trusts larger inputs: `resize_nearest(..., limits)`,
`resize_bilinear(..., limits)`, `crop_image(..., limits)`, and
`rotate_image(..., limits)`.

## Attribution

The resampling, cropping, and rotation semantics follow the Rust
[`image`](https://github.com/image-rs/image) crate (MIT OR Apache-2.0) and the
Python [Pillow](https://github.com/python-pillow/Pillow) project (MIT-CMU).
This package is an original pure Redblue implementation and contains no copied
upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_image_resize_adversarial_hardening_test.rbl
rb test tests/media_image_resize_hardening_test.rbl
rb test tests/media_image_resize_internal_helpers_test.rbl
rb test tests/media_image_resize_public_final_edge_test.rbl
rb test tests/media_image_resize_review_edge_test.rbl
rb test tests/media_image_resize_review_round8_adversarial_test.rbl
rb test tests/media_image_resize_review_round13_conservative_test.rbl
rb test tests/media_image_resize_review_round13_hardening_test.rbl
rb test tests/media_image_resize_review_round2_edge_test.rbl
rb test tests/media_image_resize_review_round3_edge_test.rbl
rb test tests/media_image_resize_review_round4_edge_test.rbl
rb test tests/media_image_resize_review_round5_test.rbl
rb test tests/media_image_resize_rotation_hardening_test.rbl
rb test tests/media_image_resize_slice3_adversarial_test.rbl
rb test tests/media_image_resize_slice3_completion_test.rbl
rb test tests/media_image_resize_slice3_contract_test.rbl
rb test tests/media_image_resize_slice3_edge_cases_test.rbl
rb test tests/media_image_resize_slice3_edge_round10_test.rbl
rb test tests/media_image_resize_slice3_edge_round11_test.rbl
rb test tests/media_image_resize_slice3_edge_round2_test.rbl
rb test tests/media_image_resize_slice3_edge_round3_test.rbl
rb test tests/media_image_resize_slice3_edge_round4_test.rbl
rb test tests/media_image_resize_slice3_edge_round5_test.rbl
rb test tests/media_image_resize_slice3_edge_round6_test.rbl
rb test tests/media_image_resize_slice3_edge_round7_test.rbl
rb test tests/media_image_resize_slice3_edge_round8_test.rbl
rb test tests/media_image_resize_slice3_edge_round9_test.rbl
rb test tests/media_image_resize_slice3_final_edge_test.rbl
rb test tests/media_image_resize_slice3_hardening2_test.rbl
rb test tests/media_image_resize_slice3_hardening_test.rbl
rb test tests/media_image_resize_slice3_regression_test.rbl
rb test tests/media_image_resize_slice3_resume_edge_test.rbl
rb test tests/media_image_resize_slice3_resume_final_test.rbl
rb test tests/media_image_resize_slice3_spec_test.rbl
rb test tests/media_image_resize_slice3_stress_test.rbl
rb test tests/media_image_resize_slice3_final_resume_test.rbl
rb test tests/media_image_resize_stress_test.rbl
rb test tests/media_image_resize_test.rbl
```

The `.rbl` suites are the single canonical test suite; duplicate `.rb` test
copies were removed so each test runs once.
