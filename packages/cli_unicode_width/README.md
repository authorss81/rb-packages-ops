# cli_unicode_width

Pure Redblue helpers for measuring and fitting Unicode text to a terminal grid.
The package counts display columns, not bytes or code points, so wide CJK
characters, emoji and combining sequences line up correctly.

Concept id: `cli_cli_unicode_width` · Version `0.2.0`

## Installation and imports

The package exposes the module `cli_unicode_width`:

```redblue
import cli_unicode_width as W
```

Redblue resolves the module through `modules/cli_unicode_width.rbl` (or the
preserved `.rb` link), which points at the canonical implementation in
`src/cli_unicode_width.rbl`. The original `src/cli_unicode_width.rb` remains
byte-identical so both import paths behave the same.

## Width rules

- Basic Latin and other narrow scalars occupy **1** column.
- East Asian Wide (`W`) and Fullwidth (`F`) scalars, plus emoji-presentation
  clusters, occupy **2** columns.
- Control characters (`U+0000`..`U+001F`, `U+007F`, C1 controls) such as tab,
  newline and escape occupy **0** columns.
- Non-spacing and enclosing marks (`Mn`, `Me`), format controls (`Cf`),
  script-specific combining marks, Hangul medial/final jamo
  (`U+1160`..`U+11FF`), zero-width joiners (`U+200D`), variation selectors
  (`U+FE00`..`U+FE0F`), keycaps and skin-tone modifiers contribute **0**
  columns. Text (`VS15`) and emoji (`VS16`) presentation selectors stay attached
  to their base scalar, and emoji tag sequences such as subdivision flags remain
  one cluster.
- Regional-indicator pairs (flags) count as one two-column glyph. A ZWJ is
  joined only when it sits between two emoji-base scalars, so non-emoji text
  such as `a\u200Db` remains two visible columns.
- ANSI CSI, OSC, DCS, SOS, PM, APC, SS3, ESC designations and their C1 forms
  are ignored when measuring or truncating. OSC strings may end on BEL or ST;
  DCS, SOS, PM and APC strings end on ST, while CAN (`U+0018`) and SUB
  (`U+001A`) abort any control string per ECMA-48 and leave following text
  visible. An unterminated control string is treated as an incomplete escape
  and is dropped by `truncate_width`/`pad_width` rather than copied or left
  open. A malformed escape introducer (including an incomplete SS3) or a
  dangling zero-width joiner left at the truncation boundary is trimmed so
  padding can never be swallowed by an open sequence, and a malformed ESC
  designation never hides the Unicode text after it.

## Functions

### `char_width(value)`

Returns the display width of a single scalar, a code point number, or (for a
longer string) the full string width. Empty text returns `0`.

```redblue
expect W.char_width("a") to be 1
expect W.char_width("世") to be 2
expect W.char_width("\u0301") to be 0
expect W.char_width(0x4E16) to be 2
```

### `str_width(text)`

Returns the total display width of a string.

```redblue
expect W.str_width("hello") to be 5
expect W.str_width("世界") to be 4
expect W.str_width("e\u0301") to be 1
expect W.str_width("👨‍👩‍👧‍👦") to be 2
expect W.str_width("\u001b[31mred\u001b[0m") to be 3
```

### `is_wide(value)`

Returns `yes` when a scalar, code point or string contains a two-column cluster,
and `no` otherwise.

```redblue
expect W.is_wide("世") to be yes
expect W.is_wide("a") to be no
expect W.is_wide("❤️") to be yes
expect W.is_wide(0x1F600) to be yes
```

### `truncate_width(text, width)`

Returns the longest prefix whose display width does not exceed `width`. Cuts are
made only between complete grapheme clusters, so a UTF-8 scalar, emoji sequence,
flag or ZWJ cluster is never split. A wide glyph that would overflow is dropped
instead of being cut in half.

```redblue
expect W.truncate_width("hello world", 5) to be "hello"
expect W.truncate_width("世界", 3) to be "世"
expect W.truncate_width("世界", 1) to be ""
expect W.truncate_width("👨‍👩‍👧‍👦xx", 3) to be "👨‍👩‍👧‍👦x"
expect W.truncate_width("👍🏽👍🏽", 3) to be "👍🏽"
```

### `pad_width(text, width)`

Truncates `text` to `width` columns if necessary, then appends spaces until its
display width is exactly `width`. Padding is always visual: a wide scalar only
claims the spaces needed to reach the target.

```redblue
expect W.pad_width("hi", 5) to be "hi   "
expect W.pad_width("世", 4) to be "世  "
expect W.pad_width("世界", 3) to be "世 "
expect W.pad_width("abcdef", 3) to be "abc"
expect W.pad_width("", 2) to be "  "
```

## Width limits and performance

`truncate_width` and `pad_width` accept finite integral widths from `0` through
`1,000,000`. Integral floats such as `5.0` are accepted; fractions, NaN,
infinity and larger values raise a runtime error before any padding is
allocated, which prevents accidental OOM or runaway loops from untrusted width
arguments. Input text is converted to bytes once and scanned by byte offset;
padding is assembled in bounded doubling chunks, so scanning and padding grow
linearly with input size instead of rebuilding text one column at a time.

## Error behavior

Non-text input where text is required, non-numeric or fractional widths, widths
outside `0`..`1,000,000`, and code points outside `0`..`1114111` (including
surrogates `U+D800`..`U+DFFF`) raise a catchable Redblue runtime error. Tests
exercise these paths with `try`/`catch` and verify the module remains usable
after a rejected call.

## Version

`version()` returns `"0.2.0"`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_unicode_width_test.rbl
rb test tests/cli_unicode_width_slice2_hardening_test.rbl
rb test tests/cli_unicode_width_slice2_spec_test.rbl
rb test tests/cli_unicode_width_slice2_stress_test.rbl
rb test tests/cli_unicode_width_slice2_edge_contracts_test.rbl
rb test tests/cli_unicode_width_slice3_hardening_test.rbl
rb test tests/cli_unicode_width_slice3_extra_hardening_test.rbl
rb test tests/cli_unicode_width_slice3_spec_test.rbl
rb test tests/cli_unicode_width_slice3_stress_test.rbl
rb test tests/cli_unicode_width_slice3_extended_test.rbl
```

The original `.rb` suites remain and pass unchanged. Together the suites cover
ASCII, CJK and East Asian Width boundaries, script-specific combining marks,
Hangul jamo, joiners, variation selectors, keycaps, flags, skin tones, emoji tag
sequences, ANSI escapes and C1 forms (including unterminated control strings,
malformed CSI tails, CAN/SUB cancellation and incomplete SS3 introducers),
truncation at wide-glyph boundaries, UTF-8 prefix validity, non-emoji ZWJ
handling, large ASCII/CJK/emoji input, exact-width padding, the maximum width
boundary, integral-float acceptance, error paths, package-prefixed error
messages and deterministic malformed-corpus invariants.
