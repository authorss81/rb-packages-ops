# media_color_space

Pure Redblue conversion helpers for RGB, HSL, and hexadecimal colors, plus
WCAG relative luminance and contrast-ratio calculations. The package has no
host FFI shims and no external dependencies.

Concept id: `media.graphics.color_space`

## Installation and imports

```redblue
import media_color_space

set accent to media_color_space.from_hex("#be1e2d")
say media_color_space.to_hex(accent)
```

## Color records

RGB colors are canonical records with integer channels from `0` to `255`:

```redblue
{r: 190, g: 30, b: 45}
```

HSL colors are canonical records with a wrapped hue in degrees and
saturation/lightness percentages:

```redblue
{h: 354.375, s: 72.72727272727272, l: 43.13725490196079}
```

Most public functions also accept `[r, g, b]` lists, `{red:, green:, blue:}`
records, `{hue:, saturation:, lightness:}` records, and hex text where the
conversion makes sense.

## API

### `rgb(red, green, blue)`

Builds and validates an RGB record. It also accepts an RGB list, an RGB record,
an HSL record, or hex text as its first argument.

```redblue
expect media_color_space.rgb(12, 34, 56).g to be 34
expect media_color_space.rgb([255, 128, 0]).r to be 255
expect media_color_space.rgb("#0f0").g to be 255
```

Channels must be whole numbers from `0` to `255`.

### `hsl(hue, saturation, lightness)`

Builds and validates an HSL record. Hue is wrapped into the range `0` to less
than `360`; saturation and lightness must be numbers from `0` to `100`.

```redblue
expect media_color_space.hsl(-30, 100, 50).h to be 330
expect media_color_space.hsl([120, 100, 50]).h to be 120
```

### `from_hex(value)`

Parses `#rgb`, `#rrggbb`, or the same forms without `#`. Hex digits are
case-insensitive and surrounding whitespace is ignored.

```redblue
expect media_color_space.from_hex("#abc").r to be 170
expect media_color_space.from_hex("#A1B2C3").b to be 195
```

Three-digit forms expand each digit by duplication, so `#abc` becomes
`#aabbcc`. Other lengths, empty input, and non-hexadecimal digits raise an
error.

### `to_hex(value)`

Formats any supported color as a lowercase `#rrggbb` string.

```redblue
expect media_color_space.to_hex({r: 10, g: 11, b: 12}) to be "#0a0b0c"
expect media_color_space.to_hex("#ABC") to be "#aabbcc"
expect media_color_space.to_hex({h: 0, s: 100, l: 50}) to be "#ff0000"
```

### `to_hsl(value)`

Converts an RGB list, RGB record, or hex text to an HSL record. HSL records are
validated and normalized.

```redblue
set red to media_color_space.to_hsl("#ff0000")
expect red.h to be 0
expect red.s to be 100
```

### `from_hsl(value)`

Converts an HSL record or list to an RGB record. Channels are rounded to the
nearest whole number.

```redblue
set red to media_color_space.from_hsl({h: 0, s: 100, l: 50})
expect red.r to be 255
expect red.g to be 0
expect red.b to be 0
```

### `relative_luminance(value)`

Returns the WCAG relative luminance of any supported color as a number from `0`
to `1`. Channels are linearized with the sRGB transfer function and weighted by
`0.2126`, `0.7152`, and `0.0722`.

```redblue
expect media_color_space.relative_luminance("#000000") to be 0
expect media_color_space.relative_luminance("#ffffff") to be 1
```

### `contrast_ratio(first, second)`

Returns the WCAG contrast ratio between two supported colors. The result is at
least `1`; black against white is `21`.

```redblue
expect media_color_space.contrast_ratio("#000000", "#ffffff") to be 21
expect media_color_space.contrast_ratio("#777777", "#ffffff") to be greater than 4
```

The arguments are symmetric, so swapping them produces the same ratio.

## Error behavior

Invalid types, non-whole or out-of-range RGB channels, out-of-range HSL
percentages, malformed hex text, and unrecognized color records raise a Redblue
runtime error. Tests exercise these cases with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_color_space_test.rb
```

The suite covers nominal conversions, shorthand hex parsing, hue wrapping, HSL
round trips, WCAG luminance values, known contrast pairs, symmetry, and failure
paths for every public function.
