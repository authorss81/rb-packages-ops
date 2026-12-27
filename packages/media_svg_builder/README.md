# media_svg_builder

A dependency-free W3C SVG scene and shape serializer written in pure Redblue.
Build a canvas, append rectangles, circles, and lines, then render deterministic
standalone SVG markup.

## Installation

Copy the `media_svg_builder` package into a Redblue project and import it:

```redblue
import media_svg_builder to SVG
```

The primary runtime module is `modules/media_svg_builder.rbl`; the package
source lives in `src/media_svg_builder.rbl`, with `src/media_svg_builder.rb`
kept as an exact parity mirror for alternate loaders.

## API

### `new_canvas(width, height, options)`

Create an empty canvas. `width` and `height` must be positive numbers. A record
with `width` and `height` fields is also accepted as the first argument.

`options` is optional:

| Option | Meaning |
| --- | --- |
| `viewBox` / `view_box` | Text such as `"0 0 100 100"`, a four-number list, or an `{x, y, width, height}` record |
| `attributes` | Extra root SVG attributes as a record |
| `title` | Accessible title rendered as a `<title>` element |

```redblue
set canvas to SVG.new_canvas(120, 80)
set framed to SVG.new_canvas(120, 80, {viewBox: "0 0 120 80", title: "Demo"})
```

### `rect(canvas, x, y, width, height, options)`

Append a `<rect>` and return a new canvas. `width` and `height` must not be
negative. A geometry record can replace the positional values:

```redblue
set canvas to SVG.rect(canvas, 10, 20, 30, 40)
set canvas to SVG.rect(canvas, {x: 10, y: 20, width: 30, height: 40, fill: "red"})
```

### `circle(canvas, cx, cy, r, options)`

Append a `<circle>` and return a new canvas. `r` must not be negative.

```redblue
set canvas to SVG.circle(canvas, 60, 40, 15, {fill: "blue"})
set canvas to SVG.circle(canvas, {cx: 60, cy: 40, r: 15})
```

### `line(canvas, x1, y1, x2, y2, options)`

Append a `<line>` and return a new canvas. Coordinates may be negative.

```redblue
set canvas to SVG.line(canvas, 0, 0, 120, 80, {stroke: "black", stroke_width: 2})
set canvas to SVG.line(canvas, {x1: 0, y1: 0, x2: 120, y2: 80})
```

### `to_svg(canvas)`

Render the scene as standalone SVG text. Shapes appear in insertion order.
Attribute names in option records are serialized with underscores converted to
hyphens (`stroke_width` becomes `stroke-width`), values are XML-escaped, and
numeric coordinates are rounded to six decimal places with trailing zeros
trimmed. `render(canvas)` is an alias.

```redblue
set canvas to SVG.new_canvas(100, 100)
set canvas to SVG.rect(canvas, 10, 10, 30, 20, {fill: "red"})
set canvas to SVG.circle(canvas, 50, 50, 10)
say SVG.to_svg(canvas)
```

Output:

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100">
  <rect x="10" y="10" width="30" height="20" fill="red" />
  <circle cx="50" cy="50" r="10" />
</svg>
```

Invalid dimensions, coordinates, radii, view boxes, options, or canvases raise
a Redblue error that callers can handle with `try` / `catch`.

## Hardening and limits

This module treats options and hand-built canvas records as untrusted input:

- Attribute names are restricted to a safe SVG presentation/accessibility
  allowlist (plus `aria-*` and `data-*`). Event handlers (`on*`), `style`,
  `href`, `xlink:href`, and other URL-bearing attributes are rejected, and
  duplicate attributes after underscore-to-hyphen normalization fail closed.
- `fill`/`stroke`/etc. values reject dangerous URL schemes; only local
  `url(#id)` paint references are permitted.
- All geometry, view boxes, titles, and attributes are revalidated during
  `to_svg`; non-finite numbers and invalid XML 1.0 control characters or
  malformed UTF-8 are rejected. Text is XML-escaped, including tabs/newlines.
  Positive canvas dimensions and viewBox dimensions that would round to `0`
  are rejected instead of emitting invalid zero-sized root geometry.
- Conflicting alias combinations are rejected, including hand-built canvas
  `viewBox`/`view_box`/`viewbox` aliases, `viewBox` record aliases, and shape
  record aliases (`width`/`w`, `cx`/`x`, `x1`/`from_x`, and their peers).
- `shapes`/`elements`, root `attributes`, and shape `options` are independent
  copy-on-write value views, so caller mutation cannot alter another canvas
  branch or the serializer output, without quadratic record re-cloning on
  repeated shape addition. When present, `elements` must mirror `shapes` in
  type, bounded length, and contents; adding a shape always keeps them in sync.
- Hand-built shapes must provide the same required geometry as constructors:
  rect `width`/`height`, circle `r`, and line `x2`/`y2` are not defaulted to `0`.
  Positional `new_canvas` options reject conflicting `width`/`height` keys.
- Resource limits: at most 4096 shapes, 128 attributes per record, 64-byte
  attribute names, 4096-byte attribute values, 8192-byte titles, 256-byte
  viewBox text, 4,000,000 bytes of aggregate retained scene data (shapes,
  shape options, root attributes, and title), and 2,000,000 bytes of rendered
  SVG. Retained-scene and output byte ledgers are enforced at construction and
  render preflight, with the output ledger exact across XML-escaped attributes,
  title lines, newline separators, and the closing `</svg>` tag.
- Only the named public API (`new_canvas`, `rect`, `circle`, `line`,
  `to_svg`, `render`) is exported.

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/media_svg_builder_test.rb
```

## License

MIT
