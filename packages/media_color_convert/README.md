# media_color_convert

Pure Redblue conversion helpers for RGB, HSL, and hexadecimal colors, plus
WCAG relative luminance and contrast-ratio calculations. The package has no
host FFI shims, no external dependencies, and no placeholders.

Concept id: `media_media_color_convert`

The conversion formulas follow the widely used MIT-licensed
[`color-convert`](https://github.com/Qix-/color-convert) package. Relative
luminance follows the W3C WCAG 2.x definition.

## Installation and imports

```redblue
import media_color_convert

set accent to media_color_convert.hex_to_rgb("#be1e2d")
say media_color_convert.rgb_to_hex(accent)
```

## Color records

RGB colors are records with integer channels from `0` to `255`:

```redblue
{r: 190, g: 30, b: 45}
```

HSL colors are records with a wrapped hue in degrees and saturation/lightness
percentages:

```redblue
{h: 354.375, s: 72.72727272727272, l: 43.13725490196079}
```

Every function also accepts the convenient list, long-field record, and
hex-text forms where a conversion makes sense.

## API

### `hex_to_rgb(value)`

Parses `#rgb`, `#rrggbb`, the same forms without `#`, or a `0x` prefix. Hex
digits are case-insensitive and surrounding whitespace is ignored.

```redblue
expect media_color_convert.hex_to_rgb("#abc").r to be 170
expect media_color_convert.hex_to_rgb("#A1B2C3").b to be 195
expect media_color_convert.hex_to_rgb("0x0f0").g to be 255
```

Three-digit forms expand each digit by duplication, so `#abc` becomes
`#aabbcc`. Other lengths, empty input, non-hexadecimal digits, and non-text
values raise an error. Four- and eight-digit CSS alpha forms such as `#abcd`
and `#11223344` are not supported and raise an error.

### `rgb_to_hsl(red, green, blue)`

Converts an RGB list, RGB record, hex text, or three channel arguments to an
HSL record. Hue is in degrees; saturation and lightness are percentages.

```redblue
expect media_color_convert.rgb_to_hsl("#ff0000").h to be 0
expect media_color_convert.rgb_to_hsl([0, 255, 0]).h to be 120
expect media_color_convert.rgb_to_hsl(0, 0, 255).h to be 240
```

RGB channels must be whole numbers from `0` to `255`. Neutral colors report
hue and saturation as `0`.

### `hsl_to_rgb(hue, saturation, lightness)`

Converts an HSL record or list, or three component arguments, to an RGB
record. Channels are rounded to the nearest whole number.

```redblue
set red to media_color_convert.hsl_to_rgb({h: 0, s: 100, l: 50})
expect red.r to be 255
expect red.g to be 0
expect red.b to be 0
```

Hue is wrapped into the range `0` to less than `360`, so negative and
multi-turn hues are accepted. Saturation and lightness must be numbers from
`0` to `100`.

### `rgb_to_hex(red, green, blue)`

Formats any supported RGB color as a lowercase `#rrggbb` string. It accepts
the same input forms as `rgb_to_hsl`, plus HSL records.

```redblue
expect media_color_convert.rgb_to_hex({r: 10, g: 11, b: 12}) to be "#0a0b0c"
expect media_color_convert.rgb_to_hex("#ABC") to be "#aabbcc"
expect media_color_convert.rgb_to_hex({h: 0, s: 100, l: 50}) to be "#ff0000"
```

### `relative_luminance(red, green, blue)`

Returns the WCAG relative luminance of any supported color as a number from
`0` to `1`. Channels are linearized with the sRGB transfer function and
weighted by `0.2126`, `0.7152`, and `0.0722`.

```redblue
expect media_color_convert.relative_luminance("#000000") to be 0
expect media_color_convert.relative_luminance("#ffffff") to be 1
```

### `contrast_ratio(first, second)`

Returns the WCAG contrast ratio between two supported colors. The result is at
least `1`; black against white is `21`. The arguments are symmetric.

```redblue
expect media_color_convert.contrast_ratio("#000000", "#ffffff") to be 21
expect media_color_convert.contrast_ratio("#777777", "#ffffff") to be greater than 4
```

### Validation predicates

Three non-throwing predicates let callers check inputs without `try` / `catch`:

- `is_hex_color(value)` is `yes` when `value` is text that `hex_to_rgb` accepts.
- `is_color(red, green, blue)` is `yes` when the argument form can be converted
  to RGB, including hex text, RGB records/lists, and HSL records/lists.
- `is_hsl_color(hue, saturation, lightness)` is `yes` when the argument form can
  be normalized as HSL components.

```redblue
expect media_color_convert.is_hex_color("#abc") to be yes
expect media_color_convert.is_hex_color("#abcd") to be no
expect media_color_convert.is_color({h: 0, s: 100, l: 50}) to be yes
expect media_color_convert.is_hsl_color([0, 100, 50]) to be yes
```

The predicates return `no` for every malformed value and never raise, so they
are safe for untrusted input validation.

## Error behavior

Invalid types, non-whole or out-of-range RGB channels, out-of-range HSL
percentages, malformed hex text, and unrecognized color records raise a
Redblue runtime error. Non-finite numbers (NaN or infinities) are rejected as
well. The tests exercise these cases with `try` / `catch`.

The parsers are deliberately strict about hex text: only three- or six-digit
hexadecimal colors are accepted. The four- and eight-digit CSS alpha forms,
internal whitespace, repeated prefixes, sign characters, other radixes, and
non-ASCII digits all raise an error. Surrounding tabs, spaces, and CR/LF
whitespace are trimmed.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_color_convert_test.rb
rb test tests/media_color_convert_hardening_test.rbl
rb test tests/media_color_convert_stress_test.rbl
rb test tests/media_color_convert_slice3_test.rbl
rb test tests/media_color_convert_slice3_extra_test.rbl
rb test tests/media_color_convert_slice3_gap_test.rbl
rb test tests/media_color_convert_edge_test.rbl
rb test tests/media_color_convert_slice3_edge_test.rbl
rb test tests/media_color_convert_edgecases_test.rbl
rb test tests/media_color_convert_slice3_hardening2_test.rbl
rb test tests/media_color_convert_slice3_final_test.rbl
rb test tests/media_color_convert_slice3_hardening3_test.rbl
rb test tests/media_color_convert_slice3_hardening4_test.rbl
rb test tests/media_color_convert_slice3_resumed_test.rbl
```

The nominal suite covers conversions, shorthand and prefixed hex parsing, hue
wrapping, HSL round trips, WCAG luminance values, known contrast pairs,
symmetry, and failure paths for every public function. The 14 hardening tests
add uppercase/bare/zero-padded hex forms, an extended malformed-hex and
malformed-component corpus, negative trillion-turn hue wrapping, whole-float
RGB channels, huge and slightly out-of-range percentages, RGB-over-HSL record
precedence, validator no-throw guarantees, extended WCAG reference pairs,
alias forms, missing-argument rejection, and a strictly increasing luminance
ramp over all 256 grays. The 5 stress tests cover all 4096 shorthand hex
expansions, offset 5832-color hex and 13824-color HSL round-trip grids,
contrast symmetry and monotonicity over every gray, and a 1452-point HSL
saturation/lightness grid. The 8 Slice 3 tests add prefix/case round trips over
a 512-color grid, exact three-or-six-digit parser boundary checks for every
prefix form, positional/list/record HSL equivalence, fractional percentage
rounding anchors, multi-turn and negative hue normalization, additional WCAG
reference pairs and threshold bands, strict fractional channel/percentage
boundaries, and a hostile nested-value corpus for the validation predicates.
The 6 edge tests pin canonical primary/secondary sector anchors, exact WCAG
primary luminance coefficients, the AA contrast boundary between adjacent
grays, whitespace-wrapped mixed-case short prefixes, neutral-gray HSL
invariants, and exhaustive 256-gray hex/HSL round trips. The 9 Slice 3 edge
tests add overlong and internal-control hex rejection, near-black/near-white
HSL sector anchors, huge finite hue and signed-zero handling, non-numeric
record channel rejection, wrapped-hue luminance/contrast equivalence, and
total validator magnitude checks. The 9 per-function edge-case tests add
position-by-position non-hex digit rejection, short-field precedence over long
aliases with failure paths, signed-zero and whole-float formatting anchors,
per-channel sRGB linearization thresholds, monotonic contrast against black,
predicate/converter agreement across mutated hex text, mixed-type triple
classification, and positional HSL-vs-RGB validator semantics. The 9
hardening2 tests add per-position Unicode case-fold rejection, equal-channel
RGB tie hue anchors, sub-degree HSL sector-boundary stability, nibble-position
hex encoding, HSL lightness-extreme luminance/contrast pins, internal hex
mutation agreement, wrapped HSL list acceptance, and whole-float HSL boundary
checks.
The 9 hardening4 tests add NUL/control-code hex rejection at every digit
position, whole-float RGB list equivalence, null short-component precedence
failures, malformed-extra tolerance, complete short-RGB precedence over
conflicting HSL fields, near-black contrast bounds, and partial short-field to
long-alias fallback behavior for the validators. The 9 resumed-hardening tests
add vertical-tab/form-feed/no-break-space/line-separator hex rejection across
every digit position, signed-zero RGB normalization with near-integer
fractional rejection, mixed record/list plus positional HSL arity failures,
the HSL-record-versus-list distinction across hex output, luminance, and
contrast, precedence of long RGB keys over short HSL keys, extra-argument
validator failures, and one-digit shorthand/prefix rejection.
