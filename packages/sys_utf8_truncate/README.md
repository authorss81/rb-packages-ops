# sys_utf8_truncate

Pure Redblue helpers for UTF-8 byte-safe truncation and Unicode display-width
measurement. The package has no FFI, native extensions, external dependencies,
or host-specific code.

Concept id: `sys_sys_utf8_truncate`

## Import

```redblue
import sys_utf8_truncate as T
```

The canonical package entry point is `src/sys_utf8_truncate.rbl`. The
`src/sys_utf8_truncate.rb` file remains as a byte-for-byte mirror for existing
callers, and the `modules/` directory contains relative links for both
extensions so the Redblue module loader can resolve the import from the package
root.

## Width model

Widths are terminal display columns, following the POSIX `wcwidth` convention
used by Unicode TR11 and the MIT/Apache-2.0 `unicode-width` family:

| Content | Display width |
| :--- | :--- |
| ASCII and most Latin text | One column per scalar. |
| CJK, Hangul, Hiragana, Katakana and other East Asian wide text | Two columns per scalar. |
| Emoji, flags, keycaps and ZWJ families | Two columns per grapheme cluster. |
| Combining marks, variation selectors, joiners, zero-width spaces and controls | Zero columns. |

Keycap promotion applies only to the real keycap bases `#`, `*` and `0`-`9`.
The enclosing keycap mark U+20E3 on any other base stays zero width, so plain
text is never widened by a stray keycap mark.

## Public functions

### `byte_len(s)`

Returns the number of bytes in the UTF-8 encoding of `s`.

```redblue
expect T.byte_len("") to be 0
expect T.byte_len("abc") to be 3
expect T.byte_len("世") to be 3
expect T.byte_len("🙂") to be 4
```

### `char_count(s)`

Returns the number of Unicode scalar values (code points) in `s`. A decomposed
sequence such as `e` plus U+0301 counts as two scalars even though it renders as
one grapheme cluster.

```redblue
expect T.char_count("世界") to be 2
expect T.char_count("e\u0301") to be 2
expect T.char_count("👨‍👩‍👧‍👦") to be 7
```

### `char_width(value)`

Returns the total display width of text containing one or more scalars or
grapheme clusters. `value` may be text or a whole-number Unicode code point.
Empty text and zero-width marks return `0`, wide CJK scalars and emoji return
`2`, and ordinary text returns `1` per column. Passing a multi-cluster string
returns the sum of its cluster widths.

```redblue
expect T.char_width("a") to be 1
expect T.char_width("abc") to be 3
expect T.char_width("世") to be 2
expect T.char_width("🙂") to be 2
expect T.char_width("\u0301") to be 0
expect T.char_width(128578) to be 2
```

### `str_width(s)`

Returns the total display width of `s`, including combining marks, wide text,
emoji modifiers, keycap sequences, regional-indicator flags and ZWJ emoji
clusters.

```redblue
expect T.str_width("hello") to be 5
expect T.str_width("cafe\u0301") to be 4
expect T.str_width("世界") to be 4
expect T.str_width("🇺🇸") to be 2
expect T.str_width("👨‍👩‍👧‍👦") to be 2
```

### `truncate_bytes(s, n)`

Returns the longest prefix of `s` whose UTF-8 encoding is at most `n` bytes,
backing up to the start of a code point when `n` lands inside a multibyte
character. The result is always valid UTF-8. Limits larger than `byte_len(s)`
clamp to the whole input.

```redblue
expect T.truncate_bytes("aé世🙂", 0) to be ""
expect T.truncate_bytes("aé世🙂", 1) to be "a"
expect T.truncate_bytes("aé世🙂", 2) to be "a"
expect T.truncate_bytes("aé世🙂", 3) to be "aé"
expect T.truncate_bytes("aé世🙂", 6) to be "aé世"
expect T.truncate_bytes("世界", 5) to be "世"
expect T.truncate_bytes("abc", 999) to be "abc"
```

### `truncate_width(s, w)`

Returns the longest prefix of `s` that fits in `w` display columns. A wide or
emoji cluster is either included whole or omitted; it is never split. Combining
sequences stay attached to their base, and a zero-width mark that follows an
included base is retained. A ZWJ only joins a following scalar when both sides
are emoji bases, so unrelated text is never swallowed. A trailing joiner that
does not introduce an emoji is trimmed together with any directly following
zero-width presentation selectors, combining marks, skin-tone modifiers or tag
characters, so output never ends with a dangling ZWJ. Joiners that remain
inside the text are preserved. Unpaired regional indicators count as one
column each; paired indicators form a two-column flag.

```redblue
expect T.truncate_width("hello", 3) to be "hel"
expect T.truncate_width("世界", 1) to be ""
expect T.truncate_width("世界", 2) to be "世"
expect T.truncate_width("世界", 3) to be "世"
expect T.truncate_width("🙂🙂", 3) to be "🙂"
expect T.truncate_width("👨‍👩‍👧‍👦x", 2) to be "👨‍👩‍👧‍👦"
expect T.truncate_width("🇺🇸🇬🇧", 2) to be "🇺🇸"
expect T.truncate_width("🇺🇸‍👨", 2) to be "🇺🇸‍👨"
expect T.truncate_width("❤️❤️", 3) to be "❤️"
expect T.truncate_width("e\u0301x", 1) to be "e\u0301"
expect T.truncate_width("a\u200Db", 1) to be "a"
```

## Errors

Non-text inputs, non-number limits, fractional limits, negative limits, and
out-of-range code points raise a catchable Redblue runtime error. A limit of
zero returns `""` rather than failing. No input path panics or returns invalid
UTF-8.

## Attribution

Behavior is informed by Unicode TR11, Rust `unicode-width` and
`unicode-segmentation` (MIT/Apache-2.0), Python `wcwidth` (MIT), Go
`go-runewidth` (MIT), and the POSIX `wcwidth` convention. The implementation is
original pure Redblue.
