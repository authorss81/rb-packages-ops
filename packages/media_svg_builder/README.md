# media_svg_builder

A dependency-free W3C SVG scene and shape serializer written in pure Redblue.
Build a canvas, append rectangles, circles, and lines, then render deterministic
standalone SVG markup.

## Installation

Copy the `media_svg_builder` package into a Redblue project and import it:

```redblue
import media_svg_builder to SVG
```

The runtime module is available from `modules/media_svg_builder.rb`; the
package source lives in `src/media_svg_builder.rb`.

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

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/media_svg_builder_test.rb
```

## License

MIT
