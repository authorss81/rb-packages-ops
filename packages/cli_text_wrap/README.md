# cli_text_wrap

Pure Redblue helpers for wrapping, indenting and truncating terminal text.
Widths are measured in terminal display columns rather than bytes or code
points, so East Asian wide characters, combining marks, emoji modifiers and
ANSI escape sequences behave the way they do in a real terminal. The package
has no FFI, native extensions, external dependencies, or host-specific code.

Concept id: `cli_cli_text_wrap`

## Import

```redblue
import cli_text_wrap as T
```

The canonical package entry point is `src/cli_text_wrap.rbl`. The original
`src/cli_text_wrap.rb` is kept in sync for backwards compatibility. The
`modules/` directory contains `cli_text_wrap.rbl` and `cli_text_wrap.rb`
relative links so the Redblue module loader can resolve the import from the
package root or the workspace root.

## Width model

| Content | Display width |
| :--- | :--- |
| ASCII and most Latin text | One column per character. |
| CJK, Hangul, Hiragana, Katakana and other East Asian wide text | Two columns per character. |
| Combining marks, variation selectors, zero-width joiners and emoji skin-tone modifiers | Zero columns. |
| C0 control characters such as NUL, BEL and DEL | Zero columns. |
| ANSI CSI/OSC escape sequences | Zero columns. |

## Public functions

### `version()`

Returns the package version as text (`"0.3.0"` in this release).

```redblue
expect T.version() to be "0.3.0"
```

### `wrap_text(text, width)`

Greedily wraps each logical line of `text` to `width` display columns. Returns
one string whose lines are separated by `\n`. Explicit `\n`, `\r\n` and `\r`
line breaks are preserved as hard breaks, blank lines stay blank, and runs of
spaces, tabs, vertical tabs and form feeds are collapsed to single spaces
between words. A trailing `\r`, `\n` or `\r\n` is preserved as a final hard
break without adding a phantom line. A word wider than
`width` is split across lines without losing characters. ANSI control strings
(OSC, DCS, SOS, PM and APC, including their C1 forms) are copied atomically and
count as zero columns, so spaces and line breaks inside their payloads are never
treated as word breaks or hard breaks.

`width` may be a whole number, `nothing` for the default of 80, or a record
such as `{width: 20}`. Values below 1 are rejected.

```redblue
expect T.wrap_text("The quick brown fox jumps over the lazy dog", 10) to be "The quick\nbrown fox\njumps over\nthe lazy\ndog"
expect T.wrap_text("one two\nthree four", 7) to be "one two\nthree\nfour"
expect T.wrap_text("supercalifragilistic", 5) to be "super\ncalif\nragil\nistic"
expect T.wrap_text("世界世界", 4) to be "世界\n世界"
expect T.wrap_text("", 20) to be ""
```

### `wrap_words(words, width)`

Greedily packs words into rendered lines and returns a list of strings. This is
the list-oriented counterpart to `wrap_text`: callers that already hold tokens
can keep working with lists and join them later. `words` may be a list of text
values or a single text string; embedded whitespace is normalized the same way
as in `wrap_text`. Hard line breaks are preserved: text input is split on `\n`,
`\r\n` and `\r`, each logical line is packed separately, and blank lines are
kept as `""` entries. In a list, a newline inside an entry starts a new segment;
words in later entries continue that segment unless they introduce their own
newline. Long words are split to fit `width`. An empty or whitespace-only input
returns an empty list.

```redblue
expect T.wrap_words(["The", "quick", "brown", "fox"], 10) to be ["The quick", "brown fox"]
expect T.wrap_words("one two three", 7) to be ["one two", "three"]
expect T.wrap_words("one\ntwo", 20) to be ["one", "two"]
expect T.wrap_words("a\n\nb", 20) to be ["a", "", "b"]
expect T.wrap_words(["世界", "世界"], 4) to be ["世界", "世界"]
expect T.wrap_words([], 10) to be []
```

### `indent_text(text, prefix)`

Prefixes every line of `text`. `prefix` can be a literal text prefix, a whole
number of spaces, or a record such as `{prefix: "> "}` or `{indent: 4}`.
`\r\n` and `\r` are normalized to `\n`. A trailing newline is preserved without
adding a phantom indented line after it. An empty string stays empty. Numeric
indentation is capped at 1,048,576 spaces; larger finite counts fail with a
catchable error instead of allocating or looping without bound.

```redblue
expect T.indent_text("a\nb", 2) to be "  a\n  b"
expect T.indent_text("a\nb", "> ") to be "> a\n> b"
expect T.indent_text("a\n\nb", "--") to be "--a\n--\n--b"
expect T.indent_text("a\n", 2) to be "  a\n"
expect T.indent_text("", 4) to be ""
```

### `truncate_text(text, width)`

Returns `text` unchanged when it already fits within `width` display columns.
Otherwise it keeps the longest prefix that fits with the suffix and appends a
Unicode ellipsis (`…`) by default. Wide characters are never split, ANSI
escape sequences are preserved, and `width` below 1 is handled predictably
(width 0 returns an empty string, width 1 returns just the ellipsis). `width`
may be a record such as `{width: 8, ellipsis: "..."}` or
`{width: 8, suffix: "~"}` to choose a different suffix.

```redblue
expect T.truncate_text("hello", 5) to be "hello"
expect T.truncate_text("hello world", 8) to be "hello w…"
expect T.truncate_text("世界世界", 5) to be "世界…"
expect T.truncate_text("hello world", {width: 8, ellipsis: "..."}) to be "hello..."
expect T.truncate_text("hello world", 0) to be ""
```

## Errors

All four functions validate their inputs and raise a Redblue runtime error for
malformed text, non-text word entries, negative widths, fractional widths,
non-finite widths, invalid prefixes, or numeric indentation above 1,048,576
spaces. Wrapping widths must be at least 1. Slice 2 hardening also makes
trailing carriage returns, unterminated escape tails, very large finite widths,
C0 whitespace, and malformed option records deterministic instead of raising an
internal slicing error or hanging. A truncation suffix that alone fills the
requested width is still closed at the end, so SGR colors and OSC 8 links never
leak into the surrounding terminal. Slice 3 hardening keeps a zero-width joiner
from absorbing a following ANSI, C1 or C0 escape/control sequence or hard line
break into a grapheme cluster, so escape payloads stay atomic, hard breaks are
preserved, and wrapping/truncation remain idempotent. A joiner only extends a
cluster into a following emoji when the code point before the joiner is itself
an emoji base; after ordinary text the joiner stays attached and zero-width but
does not swallow the next emoji, so narrow wrap widths stay bounded. Malformed CSI sequences
also stop before a following C1 control, DEL, or any non-ASCII character instead
of swallowing it, so each control keeps its own semantics, visible wide text is
not hidden inside an escape, and repeated wrapping stays stable.

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0, BSD and
PSF-licensed implementations: Python `textwrap`, Rust `textwrap`, Go
`muesli/reflow/wordwrap`, npm `wordwrap`, and the POSIX `wcwidth`/`fold`
conventions. The implementation here is original pure Redblue.
