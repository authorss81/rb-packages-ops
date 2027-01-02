# cli_progress_bar

Deterministic, pure-Redblue helpers for rendering terminal progress indicators.

## Features

- `clamp_ratio(value)` clamps a numeric ratio to `0.0..1.0`.
- `render_bar(progress, options)` renders a fixed-width ASCII/Unicode bar.
- `format_percent(value, options)` formats ratio or percentage values with fixed decimals.
- `spinner_frame(index, options)` returns a deterministic spinner frame by index/style.
- `eta_label(seconds, options)` formats remaining time (`short`, `long`, `compact`).
- `format_progress(current, total, options)` composes bar + percent + counts.
  `total` must be positive, `current` must not be negative, and displayed
  overrun counts clamp to `total` so bar, percentage and counts agree.

## Usage

```rb
import cli_progress_bar as P

set bar to P.render_bar(0.42, {width: 20})
set pct to P.format_percent(0.42, {ratio: yes, decimals: 1})
set spin to P.spinner_frame(3, "dots")
set eta to P.eta_label(3661, {compact: yes})
set line to P.format_progress(42, 100, {width: 20, label: "Build"})
```

## Options

- `render_bar`: `width`, `fill`, `empty`, `head`, `left`, `right`, `ratio` (default `yes`)
- `format_percent`: `decimals`, `clamp`, `ratio` (default `no`)
- `spinner_frame`: style name (`classic`, `dots`, `line`, `bounce`, `arrows`) or `{frames: [...]}` 
- `eta_label`: `compact` (default `no`), `unit_style` (`short` or `long`)
- `format_progress`: `width`, `decimals`, `label`, `show_percent`, `show_counts`, `ncols` (optional total-column truncation budget), plus bar glyph options

## Notes

- Pure Redblue, no FFI/dependencies.
- Deterministic: no clock reads; callers provide progress/time inputs.
- Invalid inputs fail with `cli_progress_bar:` assertions.
- Numeric inputs are required to be finite; NaN and infinity are rejected.
- Bar glyphs, spinner frames, and progress labels reject line breaks, C0/C1
  controls, bidi formatting controls (including deprecated U+206A..U+206F),
  and the complete Unicode `Cf` format-control set (Arabic signs, Syriac
  abbreviation mark, Mongolian vowel separator U+180E, interlinear annotation,
  Kaithi number signs, Egyptian format controls, shorthand/musical format
  controls, and tag characters); ANSI escape sequences (ESC) are allowed only
  in the developer-supplied `left`/`right` bar decorations.
- Bar glyphs must occupy at least one terminal column and the fill glyph must
  fit within the requested width. Combining marks, Hangul medial/final jamo,
  variation selectors and emoji skin-tone modifiers are treated as zero width
  and rejected as bar glyphs and spinner frames; they remain legal inside
  labels that also contain a visible glyph and inside edge decorations.
- Labels containing only zero-width glyphs are rejected so rendered output
  always includes a visible label glyph when a label is supplied.
- Spinner frame validation enforces both a 10,000-entry cap and a cumulative
  100,000-character budget across all frames; built-in frame tables are copied
  on resolution so callers cannot alias or mutate them.
- A head glyph wider than the bar is ignored so partial progress still renders
  a fill glyph instead of blanking the bar.
- Custom spinner frame lists are capped at 10,000 entries.
- Percentages and ETA seconds round half away from zero and tolerate common
  binary floating-point representation boundaries.
- Ratio-mode percentages scale the supplied decimal text exactly before
  rounding, so decimal half-way inputs such as `0.0055` with one decimal place
  format as `0.6%` rather than drifting to `0.5%` through binary
  multiplication. Percentage-mode input is unchanged.
