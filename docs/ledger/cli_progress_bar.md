# cli_progress_bar — Slice 3 Hardening Ledger

Package: `packages/cli_progress_bar` (pkg-cli.terminal.progress-147)

Scope: Slice 3 hardening plus review follow-up. The existing public API
(`version`, `clamp_ratio`, `format_percent`, `render_bar`, `spinner_frame`,
`eta_label`, `format_progress`) and all original successful-output behaviour
are preserved. New edge-case, malformed-input, trust-boundary, numeric and
bounded stress coverage has been added.

## Source changes

`src/cli_progress_bar.rb` (mirrored byte-for-byte by
`packages/cli_progress_bar/modules/cli_progress_bar.rb` and the root
`modules/cli_progress_bar.rb`):

- Added `_char_code`, `_has_forbidden_control`, `_is_format_control`,
  `_reject_controls`, and `_reject_decoration` helpers.
- Added `_is_finite_number` and required finite numeric inputs in
  `_require_number`. Redblue already rejects NaN/infinity at the runtime layer,
  so well-typed inputs are unaffected; the guard keeps the package's own error
  path package-prefixed if a future runtime starts producing non-finite values.
- Defined an explicit terminal trust boundary: ANSI `ESC` sequences are allowed
  only in the developer-supplied bar edge decorations (`left`/`right`). Labels,
  spinner frames, spinner styles, and bar glyphs (`fill`/`empty`/`head`) reject
  `ESC` along with C0/C1 controls, DEL, `U+2028`/`U+2029`, bidi embeddings and
  overrides (`U+202A`–`U+202E`, `U+2066`–`U+2069`), and zero-width/format
  controls (`U+200B`–`U+200F`, `U+2060`–`U+2064`, `U+061C`, `U+00AD`, `U+FEFF`).
  Spinner style names are validated before use, so an unknown-style error never
  echoes an unvalidated newline/escape sequence.
- Replaced the magnitude-capped rounding tolerance with decimal-string rounding
  in `_format_fixed` (and `_round_half` now uses it). This keeps half-away-from-
  zero behaviour for binary-float cases such as `1.005 → 1.01` while fixing
  large-magnitude cases such as `1000000000.4999 → 1000000000` and suppressing
  a rendered `-0` when the rounded magnitude is zero.
- Added a `MAX_FORMAT_VALUE` magnitude guard before percent scaling and fixed-
  point scaling, so oversized finite inputs fail with a package-prefixed
  `cli_progress_bar:` assertion instead of a bare `infinity is not a finite
  number` runtime error.
- Reworked `render_bar` to measure glyphs in terminal columns instead of
  codepoints. Wide CJK/emoji glyphs occupy two columns and zero-width glyphs are
  rejected, so the rendered bar matches the requested visual width. A width-one
  partial bar now shows a fill glyph (or the requested head glyph) instead of
  rendering empty.
- `eta_label` validates `unit_style` before the compact branch, so
  `{compact: yes, unit_style: "weird"}` fails consistently while valid styles
  still produce compact output.
- Added a `MAX_SPINNER_FRAMES` cap of 10,000 entries for custom spinner frame
  lists, validated in `spinner_frame` before the per-frame scan.

No public function names, signatures, defaults, return shapes, constants, or
documented successful-output behaviour were removed or renamed.

## Tests

- `tests/cli_progress_bar_test.rb` — original 31 tests, preserved and passing;
  unused temporary variables removed so `rb lint` is clean.
- `tests/cli_progress_bar_hardening_test.rb` — 23 tests covering wrong option
  field types for every formatter, exact/inclusive `width` and `decimals`
  limits, control/ANSI/bidi/zero-width rejection, ANSI confinement to
  `left`/`right`, safe spinner-style errors, half-away-from-zero percentage and
  ETA rounding, large-magnitude rounding, overflow guards, negative-zero
  suppression, spinner style normalisation, record `frames` precedence, the
  10,000-frame cap boundary, progress toggle/label edges, width-one bars, wide
  glyph column widths, malformed totals/currents/labels, extreme `clamp_ratio`
  values, unknown option fields, and package-prefixed catchable error messages.
- `tests/cli_progress_bar_stress_test.rb` — 6 tests covering 40 renders at the
  maximum 10,000-column width with filled/empty boundary assertions, 2,000
  varied percentage calls with exact expected output, 5,000 positive and
  negative spinner indexes, 3,000 progress updates plus exact boundary lines,
  ETA formatting across durations up to one year with exact spot checks, and a
  full 10,000-entry custom frame list.
- `tests/cli_progress_bar_edge_test.rb` — 6 tests covering control characters
  in `format_progress` bar decorations, C1/DEL/form-feed/non-breaking-space
  classification, ANSI confinement while composing lines, `nothing` options
  plus raw count preservation when bars are clamped, malformed spinner option
  containers, and negative-zero/fractional ETA boundaries.
- `tests/cli_progress_bar_slice3_test.rbl` — 6 canonical `.rbl` tests covering
  a direct spinner frame list (positive, wrap-around and negative indexes),
  wide empty/head glyph column accounting, head placement at 0/partial/complete
  progress, `eta_label` zero/one/many pluralisation, tiny and whole-magnitude
  percentages, and package-prefixed validation messages for every public entry
  point (`clamp_ratio`, `format_percent`, `render_bar`, `spinner_frame`,
  `eta_label`, `format_progress`).
- `tests/cli_progress_bar_test.rbl` — 11 canonical `.rbl` spec tests providing
  nominal coverage for every public function and mirroring the edge/failure
  contract: malformed option containers and field types, control/bidi/zero-width
  rejection across labels, frames, glyphs and styles, ANSI confinement to edge
  decorations, exact/inclusive width and decimal limits, magnitude-overflow
  errors, malformed spinner sources and indexes, malformed progress totals,
  wide-glyph column accounting, direct frame-list immutability, 250-call
  determinism checks and package-prefixed error messages.

## Verification

- `rb test tests/cli_progress_bar_test.rb`: 31/31 passing.
- `rb test tests/cli_progress_bar_hardening_test.rb`: 23/23 passing.
- `rb test tests/cli_progress_bar_stress_test.rb`: 6/6 passing.
- `rb test tests/cli_progress_bar_edge_test.rb`: 6/6 passing.
- `rb test tests/cli_progress_bar_slice3_test.rbl`: 6/6 passing.
- `rb test tests/cli_progress_bar_test.rbl`: 11/11 passing.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (6 test file(s))`.
- `rb lint` on the source and all test files: clean (no warnings).
- The hardened source is synced to both the package-local `modules/` copy and
  the repository-root `modules/cli_progress_bar.rb` copy.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (malformed inputs and deprecated bidi controls)

- `_is_format_control` now also rejects the deprecated symmetric-swapping and
  Arabic-form-shaping controls `U+206A`–`U+206F`, closing a trust-boundary gap
  where labels, spinner frames and edge decorations could still carry invisible
  bidi formatting characters. Bar glyphs already rejected them as zero width.
- Added `tests/cli_progress_bar_slice3_malformed_test.rbl` (4 tests) covering
  all deprecated `U+206A`–`U+206F` controls across labels, frames, decorations
  and glyphs, caller-owned spinner list immutability with malformed frame
  sources, narrow wide-glyph bars at widths 2..10, and ratio-mode percentage
  clamp/rounding boundaries.
- All earlier source files, public APIs, defaults and tests remain unchanged
  and passing; the source stays byte-for-byte synced across the package
  `modules/` copy and the repository-root `modules/` copy.

## Slice 3 hardening extension (Unicode width and narrow-bar follow-up)

The original slice-3 delivery above remains intact. This follow-up hardens two
real-world column-accounting gaps and preserves every existing API, default and
test.

### Source changes

- Added `ZERO_WIDTH_RANGES` (Unicode zero/combining ranges, matching the
  `cli_unicode_width` tables) and a binary-search helper `_in_ranges`.
  `_is_zero_width_code` now unions the pre-existing explicit zero/format
  checks with this table, so script combining marks (for example Thai
  `U+0E31` and Devanagari `U+093C`), Hangul medial/final jamo
  (`U+1160`–`U+11FF`) and emoji skin-tone modifiers (`U+1F3FB`–`U+1F3FF`)
  are no longer mistaken for one-column glyphs. Such glyphs are now rejected
  by the existing zero-width guard, preventing bars that collapse to zero
  columns. The same marks remain legal inside labels, spinner frames and edge
  decorations because those paths do not measure glyph width.
- `render_bar` now rejects a fill glyph wider than the requested width with a
  package-prefixed `cli_progress_bar: fill must fit within width` assertion.
  Previously a width-one bar with a wide fill glyph could render two columns.
- `render_bar` now ignores an optional head glyph wider than the bar instead of
  consuming the fill slot and blanking progress. A bar such as
  `{width: 1, head: "界"}` at any partial ratio still returns the fill glyph.

No public function names, signatures, defaults, return shapes, constants or
documented successful-output behaviour were removed or renamed.

### Tests

- `tests/cli_progress_bar_slice3_hardening_test.rbl` — 4 canonical tests
  covering zero-width script marks/modifiers in every bar-glyph slot, the same
  marks staying legal in labels/frames/decorations, fill glyphs that fit versus
  overflow the width, and oversized-head fallback at zero/partial/complete
  progress.
- `tests/cli_progress_bar_width_stress_test.rbl` — 2 canonical stress tests
  performing 448 narrow ASCII renders across widths `1..64` and 126 wide-glyph
  renders across widths `2..64`, asserting column counts and non-empty output.

### Verification

- `rb test tests/cli_progress_bar_slice3_hardening_test.rbl`: 4/4 passing.
- `rb test tests/cli_progress_bar_width_stress_test.rbl`: 2/2 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (8 test file(s))`.
- `rb lint` on the edited source and both new test files: clean.
- The hardened source remains byte-for-byte synced to both the package-local
  `modules/` copy and the repository-root `modules/cli_progress_bar.rb` copy.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (complete Unicode Cf format-control coverage)

The prior slice-3 deliveries remain intact. This follow-up closes the remaining
invisible-format-control gaps in the terminal trust boundary.

### Source changes

- Expanded `_is_format_control` to reject the full Unicode `Cf` set that was
  still accepted inside labels, spinner frames, spinner/ETA style names and bar
  edge decorations:
  `U+0600`–`U+0605`, `U+06DD`, `U+070F`, `U+0890`–`U+0891`, `U+08E2`,
  `U+180E`, `U+FFF9`–`U+FFFB`, `U+110BD`, `U+110CD`, `U+13430`–`U+13440`,
  `U+1BCA0`–`U+1BCA3`, `U+1D173`–`U+1D17A`, `U+E0001`, and
  `U+E0020`–`U+E007F`. Existing checks for soft hyphen, combining grapheme
  joiner, Hangul filler, bidi embeddings/isolates/overrides, zero-width and
  deprecated `U+206A`–`U+206F` controls are unchanged.
- No public function names, signatures, defaults, return shapes, constants or
  documented successful-output behaviour were removed or renamed. Legitimate
  combining marks, variation selectors and emoji presentation sequences remain
  legal in labels, spinner frames and edge decorations.
- Source remains byte-for-byte synced across `src/`, the package-local
  `modules/` copy, and the repository-root `modules/cli_progress_bar.rb` copy.

### Tests

- `tests/cli_progress_bar_slice3_controls_test.rbl` — 5 canonical tests:
  every listed format control rejected on labels, spinner frames, both edge
  decorations, spinner styles, ETA unit styles, and all three bar glyph slots;
  package-prefixed errors that do not echo the offending control; legitimate
  combining marks/variation selectors staying legal; extreme positive and
  negative spinner indexes staying in range without mutating caller frames; and
  a 441-render wide-head/wide-fill narrow-bar stress sweep.

### Verification

- `rb test tests/cli_progress_bar_slice3_controls_test.rbl`: 5/5 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (10 test file(s))`.
- `rb lint` on the edited source and new test file: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (exact decimal ratio scaling and precision edges)

The prior slice-3 deliveries remain intact. This follow-up closes a
binary-floating-point boundary in ratio-mode percentage formatting and adds a
new canonical precision/edge suite.

### Source changes

- Refactored fixed-point rendering into text-based helpers
  (`_format_decimal_text`, `_fixed_text_is_zero`, `_strip_leading_zeros`,
  `_scale_decimal_text`). `_format_fixed` keeps its existing signature,
  overflow guard, half-away-from-zero rule and negative-zero suppression.
- Ratio-mode `format_percent` now scales the caller's decimal text by two
  places exactly instead of multiplying the binary float by `100`. Decimal
  half-way inputs such as `0.0055` at one decimal place now produce `0.6%`
  (and `-0.6%` when negative) instead of the previous `0.5%` drift. The
  existing overflow guard, clamping to `0%`/`100%`, negative-zero suppression
  and twenty-decimal output are preserved; percentage-mode input is unchanged.
- All public function names, signatures, defaults, return shapes, constants and
  documented successful-output behaviour are unchanged.
- Source remains byte-for-byte synced across `src/`, the package-local
  `modules/` copy, and the repository-root `modules/cli_progress_bar.rb` copy.

### Tests

- `tests/cli_progress_bar_slice3_precision_test.rbl` — 9 canonical tests
  covering exact ratio half-boundary scaling, twenty-decimal ratio output
  without binary tails, direct percentage half-away-from-zero boundaries,
  fully clamped out-of-range ratios, malformed width/decimals/style options,
  spinner aliases and empty/malformed frame records, ETA compact/short/long
  boundary rounding, 423 wide-glyph/head renders across widths `2..48` with
  column-budget assertions, and ratio-mode overflow rejection.

### Verification

- `rb test tests/cli_progress_bar_slice3_precision_test.rbl`: 9/9 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (11 test file(s))`.
- `rb lint` on the edited source and the new test file: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (remediation verification and contract edges)

The auto-remediated `needs_human` pass re-ran the delta gate against the
existing hardened source. No source or behaviour changes were required: the
current implementation already satisfies every edge case exercised below. All
earlier source files, public APIs, defaults and tests remain byte-for-byte
unchanged and passing.

### Tests

- `tests/cli_progress_bar_slice3_contract_edges_test.rbl` — 7 canonical tests
  added by this pass:
  - 560 ASCII `render_bar` renders across widths `1..40`, seven ratios and two
    head states, asserting the exact column budget and zero/full boundary
    glyph/head invariants.
  - ratio-mode percentage carry and half-boundary rounding
    (`0.09995 → 10.00%`, `0.9999999 → 100.0000%`, `0.000005 → 0.001%`,
    negative halves, twenty-decimal precision).
  - tiny-magnitude underflow (`1e-300`, `5e-324`) and huge-magnitude exactness
    (`1e20`, `1e300`) without binary tails or overflow.
  - ETA whitespace/case style normalisation plus `0.5`, `59.5`, `3599.5`,
    `86399.5` and `359999.5` rounding boundaries across short, compact and long
    forms.
  - extreme positive/negative spinner indexes for every named style, using a
    multiple of the least common period, with alias normalisation.
  - ANSI confinement to `left`/`right` decorations plus ten malformed public
    calls (bad option containers, escape in style names, tab in ETA style, DEL
    and newline in decorations) that stay package-prefixed.
  - custom-head progress composition, overrun count clamping and width-one
    toggle boundaries.

### Verification

- `rb test tests/cli_progress_bar_slice3_contract_edges_test.rbl`: 7/7 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar .`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (14 test file(s))`.
- `rb lint` on the new test file and the unchanged source: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (edge-case stress parity in canonical `.rbl`)

The prior slice-3 deliveries remain intact. This pass re-ran the delta gate
against the existing hardened source and extended the canonical `.rbl` suite
with additional boundary and stress coverage. No source or behaviour changes
were required: the current implementation already satisfies every assertion
below.

### Tests

- `tests/cli_progress_bar_slice3_edge_stress_test.rbl` — 7 canonical tests:
  - percentage-mode `render_bar` clamping and quantisation at `-25`, `0`,
    `25`, `50`, `75`, `99.9`, `100`, `125`, `1000`, with exact strings for the
    main boundaries and an eight-column budget across ten mixed values.
  - ETA rounding at the second/minute/hour edges (`59.4`, `59.5`, `3599.4`,
    `3599.5`, `0.49`, `0.5`), compact zero-padding (`0:05`, `1:05`,
    `1:00:05`) and `long` unit pluralisation for `0`/`1`/`2` units.
  - direct-percentage half-away-from-zero rounding including negative halves,
    carry to `100.0%`/`101%`, and negative values that round to zero.
  - narrow ASCII head placement at zero, near-zero, half, near-complete and
    complete progress, plus a widths `2..20` sweep asserting the exact column
    budget and head presence while partial.
  - spinner periodicity at negative/positive period boundaries for every named
    style, alias equivalence (`classic`/`ascii`, `dots`/`braille`,
    `line`/`slash`, `arrows`/`arrow`) and caller-owned frame-list immutability.
  - 400 deterministic mixed renders/calls across `render_bar`,
    `format_percent`, `spinner_frame` and `format_progress`, checking exact
    column budgets, repeated-call equality and count suffixes.
  - a 10,001-entry custom frame list rejected at the documented 10,000 cap
    with a package-prefixed message that does not mutate the caller list.

### Verification

- `rb test tests/cli_progress_bar_slice3_edge_stress_test.rbl`: 7/7 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (15 test file(s))`.
- `rb lint` on the new test file and the unchanged source: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (final spec-parity remediation)

The auto-remediated pass re-ran the delta gate against the existing hardened
source and confirmed no source or behaviour changes were required. Every
existing public API, default, return shape and test remains byte-for-byte
unchanged and passing; the source stays synced across `src/`, the package
`modules/` copy and the repository-root `modules/cli_progress_bar.rb` copy.

### Tests

- `tests/cli_progress_bar_slice3_spec_parity_test.rbl` — 7 canonical tests:
  - `format_progress` rejects malformed field types for `width`, `decimals`,
    `show_counts`, `show_percent`, `label` and every bar glyph/decoration
    option, with a package-prefixed `width must be a number` message.
  - signed half-away-from-zero percentage rounding (`2.5 → 3%`,
    `-2.5 → -3%`, `99.95 → 100.0%`, `-99.95 → -100.0%`,
    `0.049 → 0.05%`) and ratio-mode equivalents including the carry
    `0.999995 → 100.000%`.
  - narrow bars at widths `1..4` with wide head/fill glyphs, asserting the
    exact column budget, head replacement while partial and the
    `fill must fit within width` error.
  - spinner record `frames` precedence over an invalid `style`, rejection of
    mixed non-text frame lists, empty `frames` rejection and caller-list
    immutability after failures.
  - ETA `long` pluralisation for one/many hours, minutes and seconds plus
    compact carries at `59.5`, `3599.5` and `86399.5` seconds.
  - `clamp_ratio` preserving tiny in-range fractions and saturating the nearest
    representable values above one and below zero.
  - a 300-iteration deterministic mixed-call sweep across `render_bar`,
    `format_percent`, `format_progress` and `spinner_frame`, checking exact
    codepoint column budgets, repeated-call equality, count suffixes and
    spinner periodicity.

### Verification

- `rb test tests/cli_progress_bar_slice3_spec_parity_test.rbl`: 7/7 passing.
- All prior 15 test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (16 test file(s))`.
- `rb lint` on the new test file and the unchanged source: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (property-style invariants)

The auto-remediated pass re-ran the delta gate against the existing hardened
source and confirmed no source or behaviour changes were required. Every
existing public API, default, return shape and test remains byte-for-byte
unchanged and passing, and the source stays synced across `src/`, the package
`modules/` copy and the repository-root `modules/cli_progress_bar.rb` copy.

### Tests

- `tests/cli_progress_bar_slice3_invariants_test.rbl` — 7 canonical
  property-style tests added by this pass:
  - ASCII `render_bar` fill counts are monotonic and bounded across widths
    `1,2,3,5,8,13,16` and 65 ratio steps, with the full bar filled exactly at
    ratio `1`.
  - 441 mixed wide-glyph renders (`#`/`界`/`😀` fill and empty, `>` head) across
    widths `2..12` and ratio steps assert the exact inner column budget and a
    non-blank partial bar.
  - underflow (`-5/-500` current) and overrun (`15/150` current) composition
    clamps the bar and percentage at `0%`/`100%` while preserving raw counts.
  - ratio-mode sub-unit values never emit a negative-zero percentage, including
    twenty-decimal underflow and clamped negative ratios.
  - large ETA durations (`1e15` seconds and near-boundary values) stay
    consistent across short/compact/long styles without scientific notation.
  - `format_progress` toggles compose independently, decorations stay outside
    the inner width, ANSI remains confined to `left`/`right`, and `decimals`
    is validated even when percent output is hidden.
  - direct wide spinner frames (`界`/`😀`/`→`) cycle with positive, negative and
    nine-hundred-ninety-nine-thousand indexes, record `frames` take precedence
    over an invalid style, and the caller list is never mutated.

### Verification

- `rb test tests/cli_progress_bar_slice3_invariants_test.rbl`: 7/7 passing.
- All prior 16 test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (17 test file(s))`.
- `rb lint` on the new test file and the unchanged source: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (contract matrix and message stability)

The auto-remediated pass re-ran the delta gate against the existing hardened
source. No source or behaviour changes were required: the implementation
already satisfies every assertion below. All earlier source files, public APIs,
defaults and tests remain byte-for-byte unchanged and passing, and the source
stays synced across `src/`, the package `modules/` copy and the
repository-root `modules/cli_progress_bar.rb` copy.

### Tests

- `tests/cli_progress_bar_slice3_contract_matrix_test.rbl` — 7 canonical tests:
  - stable package-prefixed validation labels for every public entry point
    (`ratio`, `decimals`, `width`, `fill`, spinner `index`/`style`/frames,
    `seconds`, `unit_style`, `total`), including whole-number checks.
  - control-bearing inputs (newline label, ESC spinner style, BEL fill, bidi
    override spinner frame) are rejected without echoing the offending control
    in the error message.
  - percent-mode bar quantisation and clamping at eighth boundaries
    (`0.4`/`0.5`/`6.25`/`12.5`/`18.75`/`50`/`99.9`/`100`/`125`/`-10`) with an
    eight-column budget across out-of-range values.
  - ratio-mode and percentage-mode formatting agree for every sixteenth
    fraction at `0,1,2,3,6,20` decimal places, with exact twenty-decimal and
    negative-half outputs.
  - large ETA durations (`1e15` seconds and `90061` seconds) stay exact across
    short, compact and long pluralised forms, including second/minute/hour
    rounding boundaries.
  - custom spinner frame lists of lengths `1,2,3,5,7,11` stay periodic for
    negative, large-positive and multi-period indexes without mutating the
    caller list.
  - 56 composed `format_progress` lines with wide fill/empty/head glyphs across
    widths `2..12` keep the inner bar within the exact column budget while
    preserving raw count suffixes.

### Verification

- `rb test tests/cli_progress_bar_slice3_contract_matrix_test.rbl`: 7/7 passing.
- All prior 18 test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (19 test file(s))`.
- `rb lint` on the new test file and the unchanged source: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.

## Slice 3 hardening extension (requeue-4 representable boundaries)

The requeue pass preserved every public API, default, return shape and existing
test. No behavioural source change was required; the package-local `modules/`
copy was resynchronised with the already-hardened `src/cli_progress_bar.rb`
(`_require_int` and the spinner modulo now return `math.floor(...)`, matching
`src/`).

### Tests

- `tests/cli_progress_bar_slice3_requeue4_edge_test.rbl` — 7 canonical tests,
  one additive case per public entry point:
  - `version` stays canonical through 32 repeated wide-fill failure calls.
  - `clamp_ratio` preserves the representable doubles immediately below one
    and above zero, saturates the next value above one, and normalises
    negative zero.
  - `format_percent` pads `1e-19` and `1e20` at twenty decimals in both ratio
    and percentage modes without binary tails.
  - `render_bar` keeps the smallest subnormal partial visible, caps the largest
    representable ratio below one to a partial bar, and accounts for a wide
    fill at sub-epsilon progress.
  - `spinner_frame` wraps `+2^60` and `-2^60` indexes for an eight-frame list,
    accepts combining-mark and variation-selector frames, and ignores unknown
    record fields.
  - `eta_label` rounds epsilon-adjacent half-second values consistently in
    short and compact forms and rejects the maximum finite double with a
    package-prefixed magnitude error.
  - `format_progress` composes exact `1e18` counts in both directions, max
    twenty-decimal percentages, and a width-1 wide-fill failure.

### Verification

- `rb test tests/cli_progress_bar_slice3_requeue4_edge_test.rbl`: 7/7 passing.
- All prior test files still pass unchanged.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (26 test file(s))`.
- `rb lint` on the new test file and the package-local module copy: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.
