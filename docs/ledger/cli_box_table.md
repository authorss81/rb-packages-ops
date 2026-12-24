# cli_box_table — Slice 3 Hardening Ledger

Package: `packages/cli_box_table` (pkg-cli.terminal.box-146)
Concept: `cli.terminal.box_table`
Scope: Slice 3 hardening of the existing pure Redblue box-drawing and table
renderer. All existing public APIs, manifests and test files are preserved
unchanged. No FFI shims, host calls, placeholders or TODOs are used.

## Source

`src/cli_box_table.rb` (mirrored to `modules/cli_box_table.rb`) was extended in
backwards-compatible ways:

- Unicode bidi embeddings, overrides and isolates (U+202A-U+202E and
  U+2066-U+2069) are now rejected alongside C0/C1 controls and U+2028/U+2029 in
  box content, table cells, headers and titles. The same check is applied inside
  OSC-8 parameters and URIs so a hyperlink cannot reorder the rendered frame.
  Emoji ZWJ sequences, variation selectors, combining marks and other
  presentation characters remain allowed.
- `title_align` is validated whenever it is supplied, even when no title is
  drawn, so malformed options fail consistently instead of being silently
  ignored.
- Divider `position` values must be text (or absent). Non-text values such as
  numbers, lists and records are now rejected instead of silently falling back
  to the middle junction; absent or `nothing` still defaults to `middle`.
- Numeric-width dividers (`divider(3, {position: ...})`) now validate the same
  `position`/`where` option instead of silently ignoring it. The canonical
  position parser is shared by the numeric and column-list forms, so unknown
  positions such as `"diagonal"` and empty strings fail for both while
  `nothing` still means `middle`.
- Divider `fill` handling is now consistent across forms. A numeric divider
  with an explicit `fill: nothing` falls back to the style's horizontal glyph
  (for example `divider(3, {style: "double", fill: nothing})` returns `"═══"`),
  matching the documented default. The column-list form validates a supplied
  `fill` exactly like the numeric form, but continues to draw columns with the
  style's horizontal glyph.
- `pad_cell`/`align_right` now reject raw C0/C1 controls, U+2028/U+2029,
  bidi overrides and truncated/malformed escape sequences, matching the
  validation already applied to table cells and box titles. Valid SGR and
  OSC-8 hyperlinks remain accepted and are measured by visible width only.
- `_repeat` now uses bounded binary doubling instead of one append per column.
  Output is identical for every existing input, but long dividers, padding and
  fixed box widths no longer pay quadratic concatenation for ordinary sizes.
  This is what makes the 4 KiB dividers, 1 KiB boxes and 64-column layouts in
  the stress suite practical.
- Unicode default-ignorable format marks that carry no terminal width
  (U+061C Arabic letter mark, U+FFF9-U+FFFB interlinear annotations,
  U+1BCA0-U+1BCA3 shorthand format controls and U+1D173-U+1D17A musical
  format controls) are now measured as zero columns. Cells containing them stay
  aligned instead of being over-padded, and LRM/RLM style marks remain allowed.
- All previous renderers, aliases, option names, border styles, width rules and
  error paths are unchanged.

## Tests

Existing `tests/cli_box_table_test.rb` (40 tests) is untouched and still passes.

New canonical `tests/cli_box_table_hardening_test.rbl` (14 tests):

- Bidi embeddings/overrides/isolates rejected on every text surface: cells,
  headers, box content, titles and OSC-8 URLs, while ZWJ family emoji and LRM
  text remain accepted.
- `title_align` validation with and without a title.
- Boolean-ish option aliases (`on`/`off`, `true`/`false`, `1`/`0`) for
  `has_header`, `show_header`, `strict_width` and `row_separators`, plus
  rejection of unknown words.
- Deterministic conversion of negative numbers, fractions, booleans, `nothing`,
  numeric headers and numeric titles.
- Empty lists, empty cells, `nothing` lines, header-only tables, consumed empty
  headers, zero-column tables and empty divider column lists.
- Partial custom style records, style-name case/spacing normalization and
  invalid per-character style fields.
- Malformed padding, fill, alignment and width options across boxes, tables,
  dividers and `pad_cell`, including emoji and combining-mark fills.
- Divider zero widths, empty columns, string style arguments and per-column
  junction styles, plus rejection of non-text divider positions.
- Malformed table shapes (non-list tables, missing rows, non-list headers, bad
  rows/cells, non-list or undersized column widths) and strict-width mismatch.
- SGR, C1 SGR and OSC-8 (ST- and BEL-terminated) hyperlinks measured by visible
  text, plus truncated/injected OSC rejection.
- Wide CJK/emoji box alignment and left/center/right titled empty boxes.
- Ragged-row alignment, per-column alignment validation and a complete
  C0/DEL/C1 control sweep.

New canonical `tests/cli_box_table_stress_test.rbl` (7 tests):

- A 200-row, 6-column table with row separators: 403 lines, equal widths,
  right/left alignment and value spot checks.
- A 400-line box with empty, short and growing lines: 402 equal-width lines and
  stable corners.
- 4096-column dividers, 4096-column padding, 1024-column boxes and the bounded
  repetition path.
- A 64-column header/data table with every line equal width.
- 80 rows of CJK, emoji, ZWJ family and accented text with stable borders and
  separators.
- A 200-character centered title inside a 400-column padded box.
- 100 repeated renders of a wide table that must stay byte-identical.

New canonical `tests/cli_box_table_more_hardening_test.rbl` (5 tests) and
`tests/cli_box_table_slice3_hardening_test.rbl` (3 tests) extend the same
themes: scalar overflow/zero-width `pad_cell` behaviour, divider option shapes,
box content/title/width/padding rejection, table structure and strict width,
control/escape rejection, fills and custom border glyphs rejecting separators
and multi-column characters, and deterministic scalar box content.

New canonical `tests/cli_box_table_slice3_edge_test.rbl` (5 tests):

- Every `title_align` variant on a titled box, including case/space
  normalization.
- Hidden explicit headers (via `show_header`/`include_header`) leaving data
  rows intact and strict width checking the visible columns.
- `row_separators` alias precedence (`row_lines`, `separators`) and divider
  `position` overriding `where`, with unknown `where` values rejected.
- `header_align` lists rendering against widened data columns and `aligns`
  taking precedence over `align`.
- Record tables (`rows` and `data`) consuming the first row only when
  `has_header` is on, and treating all rows as data by default.

New canonical `tests/cli_box_table_slice3_paths_test.rbl` (7 tests):

- Zero-width format marks (U+061C, U+FFF9-U+FFFB) in cells, boxes and tables
  plus right alignment stay measured by visible columns.
- CR, LF, CRLF, U+2028 and U+2029 line separators are normalized in box
  content, including trailing separators and separators inside list items.
- Header-only tables keep explicit padding and row-separator options
  predictable, and hidden headers produce an empty frame.
- Divider `position` aliases accept case and surrounding whitespace; numeric
  dividers combine style, fill and partial style records.
- Alignment lists shorter than the column count fall back per column, while
  non-list/non-text alignment options raise.
- Style-name, `charset` alias, partial style records and unknown style keys
  resolve consistently across boxes, tables and dividers.
- Hidden headers do not constrain strict row widths, while visible ragged rows
  still fail strict width validation.

New canonical `tests/cli_box_table_edge_spec_test.rbl` (13 tests):

- `pad_cell`/`align_right` reject C0/DEL/C1 controls, U+2028/U+2029, bidi
  overrides and truncated escapes, while SGR and OSC-8 hyperlinks still pad by
  visible width.
- Numeric dividers validate `position`/`where`, including non-text, empty and
  unknown values, and honour `nothing` as the middle default.
- Option containers accept `nothing`, style-name strings and records; numbers,
  lists, booleans and other shapes raise for boxes, tables and dividers.
- Table record precedence: `rows` beats `data`, `headers` beats `header`, and
  option-level headers override record headers; malformed `data`/`rows` raise.
- Hidden and empty header lists keep column counts and row separators stable.
- Zero-width columns produce valid top/middle/bottom junctions, including with
  `padding: 0` and `row_separators`.
- Padding alias precedence (`x` then `horizontal` then explicit sides; `y` then
  `vertical` then explicit top/bottom), unknown keys ignored and empty lists.
- Explicit column widths and header/data alignment lists validate every entry
  while ignoring unused trailing entries.
- ANSI SGR and OSC-8 links are measured by visible width in box content, box
  titles and table headers; malformed escapes and C1 DCS/CSI still raise.
- Scalar titles, headers and cells convert deterministically, including empty
  titles and rejection of list/record titles.
- Combining marks, ZWJ sequences, skin tones, keycaps, flags, halfwidth and
  fullwidth forms and Hangul syllables keep columns aligned.
- Boolean options reject numbers, lists and records.
- A 64-column zero-width table and a 32-column empty row-separator table keep
  every line and junction aligned at scale.

New canonical `tests/cli_box_table_slice3_final_test.rbl` (10 tests) adds the
remaining interaction coverage:

- Vertical padding (`top`/`bottom`) wraps the header and every data row around
  row separators in the documented order, and separators are suppressed for a
  single data row.
- Partial custom-style records fall back to single-line glyphs per position;
  numeric dividers still prefer an explicit `fill` over the style's horizontal
  glyph, and positional junctions use their own glyphs (`tm`/`bm`), not `mm`.
- Zero-width columns render valid double-line frames and separators, and a
  custom style's `mm` is only used by middle junction lines.
- ANSI SGR text stays measured by visible width under right alignment on both
  boxes and tables with explicit column widths and `header_align`.
- C1 OSC-8 hyperlinks (U+009D/U+009C) are accepted and measured by visible
  width, while bidi payloads inside OSC-8 parameters and non-link OSC commands
  are rejected.
- Box fill, alignment, title alignment and an ASCII custom style combine in a
  single render, and list content mixing embedded newlines with scalars expands
  to one bordered line per logical line.
- Boolean/numeric/`nothing` headers and cells convert deterministically,
  including a `nothing` header cell widened by a numeric data cell.
- Malformed column widths, padding records, style containers, divider
  positions, boolean options, titles and fills all fail catchably.
- A 50-row ragged table with row separators keeps all 101 lines the same width
  and the correct corners and values, including rows spanning all three shape
  branches.
- 512-column dividers and boxes stay bounded with the expected line count,
  width and corner glyphs.

New canonical `tests/cli_box_table_slice3_guard_test.rbl` (8 tests) closes the
remaining interaction gaps found while re-auditing the hardened source:

- Titles that exactly fill the frame, right/left titles with no spare columns,
  odd centre padding biasing to the right, natural title width, rejection of a
  title wider than the content, and `title_align` validation without a title.
- Numeric dividers still validate `position`/`where` while honouring `fill`
  precedence and case/space-normalized `top`/`row` aliases; list positions,
  numeric positions, unknown `where` and boolean widths fail catchably.
- Explicit headers render alongside untouched data rows when `has_header` is
  off, `show_header: no` hides them again, and header-only tables keep vertical
  padding rows around the header.
- Content made only of zero-width spaces or empty SGR sequences keeps a
  zero-column frame, and a zero-width table with `padding: 0` stays aligned.
- Box content rejects tab, vertical tab, form feed and DEL in both scalar and
  list form, complementing the cell-level control sweep.
- Column widths shorter than the table fall back to natural widths, while a
  later undersized entry still fails, and alignment names normalize case and
  whitespace with short lists falling back per column.
- Malformed box/table containers, scalar record rows, non-list headers, record
  fills and multi-character style glyphs all fail catchably.

New canonical `tests/cli_box_table_slice3_adversarial_test.rbl` (8 tests) adds
the final adversarial edge cases:

- Column-list dividers validate a supplied `fill` (rejecting empty, control,
  multi-character, wide and multibyte SGR values) while still ignoring it for
  output, and numeric dividers prefer an explicit fill over the style glyph.
- C1 SGR sequences (U+009B) and C1 OSC-8 hyperlinks (U+009D/U+009C) are accepted
  and measured by visible width in `pad_cell`, boxes and tables, while C1
  non-SGR CSI, truncated CSI, non-link OSC and C1 DCS payloads are rejected.
- Explicit `nothing` option values fall back to documented defaults across
  boxes, tables and dividers, including default header consumption and
  option-level `headers: nothing` suppressing a record header.
- Empty column-width lists keep natural widths, while `nothing` or boolean
  width entries and boolean alignment entries fail catchably; `nothing`
  alignment entries default to left.
- Titles containing zero-width marks size the frame by visible width, with and
  without padding.
- Regional flags, keycap sequences, combining accents and fullwidth letters stay
  aligned under explicit column widths, mixed alignment and tight padding.
- Zero-width numeric and column-list dividers render their junctions, empty
  column lists render nothing, and negative or fractional widths fail
  catchably in both divider forms.
- Zero-column boxes render a valid empty frame, titles wider than an explicit
  width fail, and truncated ESC, CSI and OSC payloads are rejected across
  `pad_cell`, boxes and table cells.

New canonical `tests/cli_box_table_slice3_requeue_test.rbl` (6 tests) closes
the requeue-specific gaps without changing the public surface:

- `pad_cell` and `align_right` reject a two-code-point grapheme fill whose
  visible width is one column, fullwidth one-character fills whose width is
  two columns, and non-text alignments, while zero-width cells still pad by
  visible columns.
- Column-list dividers reject `nothing`, record and list width entries, and
  numeric dividers validate every custom-style glyph even when the vertical
  glyph is not drawn.
- Box content rejects records at both the top level and inside a line list, a
  trailing newline renders a real empty line, and an OSC-8 hyperlink title is
  measured by visible width while its escape bytes are preserved.
- Table records with headers but no rows/data fail, column widths reject record
  entries, textual `strict_width: "on"` still fails ragged rows, and textual
  booleans for `has_header`, `show_header`, `include_header` and
  `row_separators` resolve deterministically.

## Verification

- `bash ops-core/verify.sh cli_box_table target-repo` (run from the ops root):
  exit 0, `[PASS] Package 'cli_box_table' passed delta verification (13 test
  file(s))` with 132/132 tests passing (40 original + 13 edge/spec + 14
  hardening + 5 more hardening + 7 stress + 3 slice3 hardening + 5 slice3 edge
  + 7 slice3 paths + 5 slice3 remediation + 10 slice3 final + 8 slice3 guard
  + 8 slice3 adversarial + 6 slice3 requeue). This `rb` build takes a test file
  path rather than a tests directory, so the gate invokes every suite file
  individually.
- `rb lint packages/cli_box_table/src/cli_box_table.rb` exits 0.
- `rb lint` exits 0 for every canonical `.rbl` test file, including the new
  `tests/cli_box_table_slice3_requeue_test.rbl`.

No `[BLOCKED_BY_CORE]` items.

## Attribution

Behaviour continues to follow boxen (MIT), cli-table3 (MIT), Rich (MIT),
comfy-table (MIT), lipgloss (MIT) and Go `text/tabwriter` (BSD-3-Clause) as
recorded in `rb.toml`. The implementation remains original pure Redblue with no
copied upstream source and no FFI.
