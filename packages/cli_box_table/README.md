# cli_box_table

Pure Redblue Unicode box-drawing frames and aligned column tables. The package
builds deterministic text output for terminal UIs, reports and command-line
tools. It has no host FFI, native shims or external dependencies.

Concept id: `cli.terminal.box_table`

## Installation and imports

The package exposes the module `cli_box_table`:

```redblue
import cli_box_table as B
```

Redblue resolves the module through `modules/cli_box_table.rb`, which mirrors the
canonical implementation in `src/cli_box_table.rb`.

## Quick start

```redblue
import cli_box_table as B

set rows to [["Name", "Age"], ["Ada", 36], ["Bob", 7]]
print B.render_table(rows)
```

```text
┌──────┬─────┐
│ Name │ Age │
├──────┼─────┤
│ Ada  │ 36  │
│ Bob  │ 7   │
└──────┴─────┘
```

```redblue
print B.render_box("hello")
```

```text
┌─────┐
│hello│
└─────┘
```

## Cells and display width

Cells may be text, numbers, `yes`/`no` or `nothing`. Numbers use `to_text`,
booleans render as `true`/`false`, and `nothing` renders as an empty cell.
Lists and records are rejected as cells.

Widths are measured in terminal columns, not UTF-8 bytes. Combining marks,
joiner/zero-width controls and variation selectors count as zero columns, and
East Asian wide/fullwidth characters count as two. Bidi/zero-width spoof
controls such as the Arabic letter mark, LRM/RLM, bidi embeddings/overrides/
isolates and BOM are rejected. This keeps columns aligned for text such as `café`,
`世界` and emoji.

## API

### `pad_cell(value, width, alignment?, fill?)`

Pads a cell to `width` terminal columns. `alignment` is `"left"` (default),
`"right"` or `"center"` (aliases `start`, `end`, `centre` and `middle` are
accepted). `fill` defaults to a space and must occupy exactly one column. Text
wider than `width` is returned unchanged rather than truncated.

```redblue
expect B.pad_cell("x", 3) to be "x  "
expect B.pad_cell("x", 3, "right") to be "  x"
expect B.pad_cell("x", 4, "center") to be " x  "
expect B.pad_cell("x", 3, "left", ".") to be "x.."
expect B.pad_cell("世界", 5, "right") to be " 世界"
```

### `align_right(value, width, fill?)`

Right-aligns a cell. It is shorthand for `pad_cell(value, width, "right", fill)`.

```redblue
expect B.align_right("x", 5) to be "    x"
expect B.align_right("x", 3, "0") to be "00x"
```

### `divider(width, options?)`

With a number, returns a horizontal rule of that many columns using the selected
style's horizontal character. With a list of column widths, returns a junction
line across those columns.

Options may be a style name or a record:

- `style` / `charset`: `single` (default), `double`, `round`, `heavy`, `ascii`,
  `none`/`blank`, or a custom style record.
- `position`: `top` (`┌┬┐`), `middle`/`row` (`├┼┤`) or `bottom` (`└┴┘`).
- `fill`: single-column character used as the horizontal glyph by both the numeric and column-list forms.

```redblue
expect B.divider(5) to be "─────"
expect B.divider([3, 2], {position: "top"}) to be "┌───┬──┐"
expect B.divider([3, 2], {position: "bottom"}) to be "└───┴──┘"
expect B.divider([3, 2]) to be "├───┼──┤"
```

### `render_box(content, options?)`

Draws a frame around text, a list of lines, a number, `yes`/`no`, `nothing`, or
lines containing embedded newlines. `\r\n`, `\r`, U+2028 and U+2029 are
normalised to `\n`. An empty content value renders an empty frame unless padding
or a width is supplied.
When a title is supplied without an explicit `width`, the title label becomes
at least the minimum inner width so titled boxes expand to fit the title
instead of failing. An explicit `width` still rejects titles wider than the box.

Options:

- `style` / `charset`: as for `divider`.
- `padding`: number, `[vertical, horizontal]`, `[top, right, bottom, left]`, or a
  record with `left`, `right`, `top`, `bottom`, `x`/`horizontal` and
  `y`/`vertical` fields. Defaults to `0`. Explicit `left`, `right`, `top` and
  `bottom` fields take precedence over the `x`/`horizontal` and
  `y`/`vertical` shorthand.
- `width`: inner content width in terminal columns. It must be at least as wide
  as the natural content.
- `align`: alignment of each line inside the inner width (`left`, `right`,
  `center`). Defaults to `left`.
- `fill`: single-column alignment/padding fill character. Defaults to a space.
- `title`: one-line title embedded in the top border.
- `title_align`: `left` (default), `right` or `center`.

```redblue
expect B.render_box(["a", "bbb"]) to be "┌───┐\n│a  │\n│bbb│\n└───┘"
expect B.render_box("hi", {padding: 1}) to be "┌────┐\n│    │\n│ hi │\n│    │\n└────┘"
expect B.render_box("hi", {width: 6, title: "T"}) to be "┌ T ───┐\n│hi    │\n└──────┘"
expect B.render_box("hi", {style: "double"}) to be "╔══╗\n║hi║\n╚══╝"
```

### `render_table(table, options?)`

Renders a table with a top border, optional header, data rows and a bottom
border. Defaults to one column of horizontal padding, no vertical padding and
no separators between data rows.

`table` may be:

- A list of rows, where the first row is the header by default.
- A record with `headers`/`header` and `rows`/`data` fields. A record without an
  explicit header treats all rows as data by default.

Options:

- `headers` / `header`: explicit header list. When supplied, the first row is
  not consumed as a header.
- `has_header`: whether the first row of a plain list is a header. Defaults to
  `yes` for list input and `no` for record input.
- `show_header` / `include_header`: draw the header when one exists. Defaults to
  `yes`.
- `style` / `charset`: border style, as for `divider`.
- `padding`: applies to every cell. Defaults to `{left: 1, right: 1, top: 0,
  bottom: 0}`. The number, list and record forms are the same as `render_box`.
- `align` / `aligns` / `column_aligns`: a single alignment for every column or a
  list of per-column alignments. Defaults to `left`.
- `header_align`: a single alignment or a list for header cells. Defaults to
  `left`.
- `column_widths` / `widths`: explicit content widths per column. Values must not
  be smaller than the natural content width.
- `strict_width`: when `yes`, rows must match the header width (or the table
  width when no header is present). Defaults to `no`; otherwise ragged rows are
  padded with empty cells.
- `row_separators` / `row_lines` / `separators`: when `yes`, draw a junction line
  between data rows. Defaults to `no`.

```redblue
set rows to [["Name", "Age"], ["Ada", 36], ["Bob", 7]]
expect B.render_table(rows) to be "┌──────┬─────┐\n│ Name │ Age │\n├──────┼─────┤\n│ Ada  │ 36  │\n│ Bob  │ 7   │\n└──────┴─────┘"

expect B.render_table([["a", "b"], ["c", "d"]], {has_header: no}) to be "┌───┬───┐\n│ a │ b │\n│ c │ d │\n└───┴───┘"

expect B.render_table([["Name", "Score"], ["Ada", 100]], {align: ["left", "right"]}) to be "┌──────┬───────┐\n│ Name │ Score │\n├──────┼───────┤\n│ Ada  │   100 │\n└──────┴───────┘"
```

## Border styles

| Name | Horizontal | Vertical | Corners |
|---|---|---|---|
| `single` | `─` | `│` | `┌ ┐ └ ┘` |
| `double` | `═` | `║` | `╔ ╗ ╚ ╝` |
| `round` | `─` | `│` | `╭ ╮ ╰ ╯` |
| `heavy` | `━` | `┃` | `┏ ┓ ┗ ┛` |
| `ascii` | `-` | `|` | `+ + + +` |
| `none` | space | space | spaces |

A custom style is a record with one-character, one-column `h`, `v`, `tl`, `tr`,
`bl`, `br`, `ml`, `mr`, `tm`, `bm` and `mm` fields. Missing fields fall back to
the `single` style.

## Error behaviour

Invalid shapes and options raise a Redblue runtime error. This includes
non-list tables, non-list rows, list/record cells, fractional or negative
widths and padding, unknown alignment or style names, invalid or non-text
divider positions (for both numeric and column-list dividers), fills that are
not one terminal column, explicit widths smaller than the content, titles wider
than the box, titles containing line breaks, and `strict_width` row mismatches.
For both divider forms, `fill: nothing` falls back to the style's horizontal
glyph and a valid fill replaces the horizontal glyph. `pad_cell` accepts a
policy-options record in the alignment position only when every key is a known
escape-policy option, and rejects empty or injected records. `pad_cell` and `align_right` reject
raw controls and malformed escape sequences in the same way as table cells and
box titles.

Cells and titles reject C0/C1 control characters, U+2028/U+2029 line and
paragraph separators, bidi/zero-width spoof controls (U+061C, U+200E, U+200F,
U+FEFF, U+202A-U+202E and U+2066-U+2069), lone or truncated escape sequences,
and all escape sequences by default. ANSI SGR styling is opt-in with `allow_ansi: yes`
(or `allow_sgr: yes`); OSC-8 hyperlinks are opt-in with `allow_links: yes` (or
`allow_osc8: yes`) and must pass URI scheme allowlisting (`https`, `http`,
`mailto`), URI/parameter length limits, balanced open/close pairs and visible
text matching the URI (unless `allow_link_text_mismatch: yes`). Deceptive SGR
conceal/reverse attributes (7 and 8) are rejected even when SGR is enabled.
`strip_ansi: yes` instead removes valid escapes safely while still rejecting
malformed sequences and nested or unbalanced OSC-8 links. Bidi controls are
rejected both as literal text and inside OSC-8 parameters, so a cell cannot
change the visual order of the frame around it. Emoji joiners, variation selectors and combining marks remain allowed. Fill
characters and custom style glyphs reject the same controls and separators, so a
fill or border cannot inject extra lines or escape sequences into a frame.
Widths, padding, row/column counts, cell counts, aggregate table text,
payload lengths, line counts and total rendered output characters are bounded
to finite limits, and ANSI scanning is capped in-loop to keep work linear. Error messages escape control characters. Invalid
`title_align` values are rejected even when no title is drawn. Tests exercise
these paths with `try`/`catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_box_table_test.rbl
rb test tests/cli_box_table_hardening_test.rbl
rb test tests/cli_box_table_more_hardening_test.rbl
rb test tests/cli_box_table_stress_test.rbl
rb test tests/cli_box_table_edge_spec_test.rbl
rb test tests/cli_box_table_slice3_hardening_test.rbl
rb test tests/cli_box_table_slice3_edge_test.rbl
rb test tests/cli_box_table_slice3_paths_test.rbl
rb test tests/cli_box_table_slice3_remediation_test.rbl
rb test tests/cli_box_table_slice3_final_test.rbl
rb test tests/cli_box_table_slice3_guard_test.rbl
rb test tests/cli_box_table_slice3_adversarial_test.rbl
rb test tests/cli_box_table_slice3_requeue_test.rbl
rb test tests/cli_box_table_slice3_requeue2_test.rbl
rb test tests/cli_box_table_slice3_requeue5_test.rbl
rb test tests/cli_box_table_slice3_requeue7_test.rbl
rb test tests/cli_box_table_slice3_requeue8_test.rbl
rb test tests/cli_box_table_final_hardening_test.rbl
```

The suites cover padding, alignment, dividers, every built-in border style,
box titles, multiline and Unicode content, header/data rendering, ragged rows,
per-column alignment, explicit widths, row separators, empty tables, CJK and
emoji display width, padding precedence, escape-sequence rejection, the
failure paths above, bidi-control rejection, option aliases, option-container
shapes, table record field precedence, zero-width columns, numeric divider
position validation, ANSI/OSC-8 measurement, scalar box content, titles and
headers, combining/joiner/keycap/flag/fullwidth widths, zero-width format
marks, line-separator normalization, control-free fills and border glyphs,
degenerate structures, long dividers and boxes, 200-row tables and 64-column
layouts, vertical padding around row separators, partial custom-style glyph
fallbacks, C1 OSC-8 links, ANSI right alignment, 50-row ragged tables and
512-column dividers and boxes. The requeue suite adds grapheme/fullwidth fill
rejection, non-numeric divider column widths, unused custom-style glyph
validation, record box content, trailing empty box lines, OSC-8 title
measurement, header-only table records, record column widths, textual
strict-width booleans, hidden-header aliases, fifth/fourth-argument policy options, charset style records, strip-mode title/width/fill combinations, ragged wider headers and malformed OSC-8 closing parameters.
