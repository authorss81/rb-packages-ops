# media_image_resize

Pure Redblue image resizing with nearest-neighbor and bilinear scaling,
rectangle cropping, and clockwise or arbitrary rotation. The package runs
entirely on the Redblue VM with no FFI, C shim, or host dependency.

Concept id: `media_media_image_resize`

## Install and import

The canonical package entry is `src/media_image_resize.rbl`; a byte-for-byte
`.rb` mirror remains at `src/media_image_resize.rb` for existing callers.
Importable mirrors live under `modules/media_image_resize.rbl` and
`modules/media_image_resize.rb`.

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
expected, and the `pixels` field may contain rows instead of a flat list.
Rows must all have the same length:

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

`expand` is optional and defaults to `yes` for non-right-angle rotations. When
`yes`, the output canvas grows to fit the rotated image. When `no`, the output
keeps the input dimensions and corners may be clipped.

`background` is optional and supplies the pixel used where the rotated image
does not cover the canvas. It defaults to zero for each channel (black, or
transparent black for RGBA). A scalar background is expanded to match a
list-valued single-channel image, and a one-element list background is reduced
to match a scalar image, so output pixels always keep the image's shape.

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
  `64,000,000` work units per call. The default per-call budgets are lower:
  `1,000,000` pixels, `4,000,000` samples, and `16,000,000` work units.
- Every pixel must use at most `256` channels.
- Every channel value must be finite and have magnitude at most `1e300`.
  This prevents extreme finite inputs from overflowing during bilinear
  interpolation or rotation sampling.
- Rotation angles must be finite and are normalized modulo 360 degrees.
- Internal exact-rotation helpers require `turns` to be an integer in `0..3`.
- Row-list and record inputs are validated before flattened payload lists are
  allocated, and free rotation treats out-of-bounds samples as background
  instead of tolerance-clamping them to image edges.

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
rb test tests/media_image_resize_test.rbl
rb test tests/media_image_resize_hardening_test.rbl
rb test tests/media_image_resize_stress_test.rbl
rb test tests/media_image_resize_slice3_edge_cases_test.rbl
rb test tests/media_image_resize_slice3_spec_test.rbl
rb test tests/media_image_resize_slice3_stress_test.rbl
rb test tests/media_image_resize_slice3_adversarial_test.rbl
rb test tests/media_image_resize_slice3_contract_test.rbl
rb test tests/media_image_resize_slice3_regression_test.rbl
rb test tests/media_image_resize_slice3_hardening_test.rbl
rb test tests/media_image_resize_slice3_final_edge_test.rbl
rb test tests/media_image_resize_slice3_hardening2_test.rbl
rb test tests/media_image_resize_slice3_edge_round2_test.rbl
rb test tests/media_image_resize_slice3_edge_round3_test.rbl
rb test tests/media_image_resize_slice3_edge_round4_test.rbl
rb test tests/media_image_resize_slice3_edge_round5_test.rbl
rb test tests/media_image_resize_slice3_edge_round6_test.rbl
rb test tests/media_image_resize_slice3_edge_round7_test.rbl
```

The original `.rb` suites are preserved and remain runnable with the same
`rb test tests/...rb` commands.
