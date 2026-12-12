# cli_ansi_style

Pure Redblue helpers for ANSI terminal styling and escape-sequence stripping.
The package emits standard ECMA-48 SGR sequences, always resets styles, and can
measure the visible width of coloured text without host FFI or dependencies.

Concept id: `cli.terminal.ansi_style`

## Installation and imports

The package exposes the module `cli_ansi_style`:

```redblue
import cli_ansi_style as A
```

Redblue resolves the module through `modules/cli_ansi_style.rb`, which points at
the canonical implementation in `src/cli_ansi_style.rb`.

## Styling

### `bold(text)`

Wraps text in SGR code `1` (bold) and ends with a reset.

```redblue
expect A.bold("warning") to be "\u001b[1mwarning\u001b[0m"
```

### `dim(text)`

Wraps text in SGR code `2` (dim/faint) and ends with a reset.

```redblue
expect A.dim("hint") to be "\u001b[2mhint\u001b[0m"
```

### `colorize(text, color)`

Wraps text in a foreground colour and ends with a reset. Colours may be:

- A named colour: `black`, `red`, `green`, `yellow`, `blue`, `magenta`,
  `cyan`, `white`, `default`, `gray`/`grey`, or any `bright_*` variant.
- A 256-colour palette index from `0` to `255`.
- A hexadecimal text such as `"#f00"` or `"#00ff80"`.
- An `[r, g, b]` list, or a record with `r`/`g`/`b`, `red`/`green`/`blue`, or
  `hex` fields.

Names are case-insensitive; spaces and hyphens are treated as underscores, so
`"BRIGHT-RED"` and `"bright_red"` are the same colour.

```redblue
expect A.colorize("ok", "green") to be "\u001b[32mok\u001b[0m"
expect A.colorize("warn", "bright-yellow") to be "\u001b[93mwarn\u001b[0m"
expect A.colorize("palette", 196) to be "\u001b[38;5;196mpalette\u001b[0m"
expect A.colorize("rgb", [255, 128, 0]) to be "\u001b[38;2;255;128;0mrgb\u001b[0m"
```

### `fg_rgb(text, red, green, blue)`

Wraps text in a 24-bit truecolor foreground. The three channels must be whole
numbers from `0` to `255`. The channels can also be supplied as an `[r, g, b]`
list, a record, or a hexadecimal text using `fg_rgb(text, value)`.

```redblue
expect A.fg_rgb("hot", 255, 64, 0) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
expect A.fg_rgb("hot", [255, 64, 0]) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
```

### `reset()`

Returns the standard reset sequence `"\u001b[0m"`.

## Stripping and measuring

### `strip_ansi(text)`

Removes ANSI escape sequences from text. It handles SGR/CSI sequences, cursor
and erase commands, OSC hyperlinks and titles terminated by ST or BEL, DCS and
other string controls, character-set designations, C1 CSI/OSC forms, and
malformed or trailing escapes. Plain text and Unicode characters are preserved.

```redblue
set coloured to A.bold(A.colorize("done", "green"))
expect A.strip_ansi(coloured) to be "done"
expect A.strip_ansi("\u001b]8;;https://example.com\u001b\\link\u001b]8;;\u001b\\") to be "link"
```

### `visible_len(text)`

Returns the number of visible characters after stripping escape sequences.
Redblue `length` counts characters, so multibyte text is measured correctly.

```redblue
expect A.visible_len("\u001b[31mred\u001b[0m") to be 3
expect A.visible_len("café") to be 4
expect A.visible_len(A.bold("世界")) to be 2
```

## Error behavior

Non-text values passed to styling, stripping or measuring functions raise a
Redblue runtime error. Unknown colour names, empty colour names, fractional or
out-of-range palette indexes, malformed hexadecimal colours, RGB lists without
exactly three channels, incomplete RGB records, and RGB channels outside `0` to
`255` also raise a runtime error. Tests exercise these paths with `try`/`catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_ansi_style_test.rb
```

The suite covers bold, dim, named and truecolor styling, palette colours,
hexadecimal and RGB inputs, SGR/CSI/OSC/C1 stripping, malformed escapes,
Unicode visible lengths, and failure paths.
