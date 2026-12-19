# cli_shell_words

Pure Redblue helpers for parsing and rendering POSIX-style shell command
lines. The package tokenizes command text into words and turns words back into
a safely quoted command line without host FFI, compiler extensions, or
external dependencies. It never expands variables, globs, or command
substitutions; it only understands quoting and escaping.

Concept id: `cli_cli_shell_words`

## Import

```redblue
import cli_shell_words as shell
```

The package entry point is `src/cli_shell_words.rb`. The `modules/` directory
contains a relative link named `cli_shell_words.rb` so the Redblue module
loader can resolve the import from the package root.

## Word splitting rules

`split_command` follows the POSIX shell rules that matter for command lines:

| Input | Result |
| :--- | :--- |
| Runs of space, tab, newline and carriage return | Separate words; leading and trailing runs are ignored. |
| `'text'` | Everything between single quotes is literal. |
| `"text"` | Text is literal except for the escapes below. |
| `\c` outside quotes | The next character is literal, even whitespace or a quote. |
| `\` followed by newline | Line continuation, removed from the word. |
| `"\\$"`, `"\\`"`, `"\\\""`, `"\\\\"` | Produce the escaped character inside double quotes. |
| `\` before any other character inside double quotes | The backslash is retained literally. |
| Adjacent quoted and unquoted parts | Concatenated into one word, as in `a'b'c` → `abc`. |

An unterminated quote or a dangling backslash raises a Redblue runtime error.

Carriage return is intentionally part of this package's whitespace set, so
`split_command("a\rb")` returns two words. Bash would keep a literal CR inside
one word. If results are used to validate text before a real shell executes the
original bytes, normalize CR first or account for this documented difference.

## Limits and rejected input

- Commands and single arguments are capped at 1,048,576 UTF-8 bytes. The full
  range is usable: scanning is chunked so no single `while` loop exceeds the
  runtime's iteration budget.
- `quote_arg` output is also capped at 1,048,576 bytes. Because each embedded
  single quote expands to four bytes, a quote-heavy argument whose quoted form
  would exceed the cap is rejected rather than producing output that
  `unquote_arg` or `split_command` cannot consume.
- `join_command` is capped at 100,000 words and exactly 1,048,576 output bytes;
  separators are counted as `n - 1`, so a command whose rendered length is
  exactly the cap is accepted.
- NUL (`\u0000`) is rejected by every public function. POSIX `execve`/`system`
  command strings are NUL-terminated, so quoting cannot make an embedded NUL
  safe.
- Scanning is byte-oriented and linear, avoiding the runtime's O(n)
  `text.slice` behavior (OOS-001). Word and join accumulators use in-place
  appends so large but allowed lists do not become quadratic.

## Public functions

### `split_command(command)`

Splits a command string into a list of words.

```redblue
expect shell.split_command("echo hello world") to be ["echo", "hello", "world"]
expect shell.split_command("echo 'hello world'") to be ["echo", "hello world"]
expect shell.split_command("echo a\\ b") to be ["echo", "a b"]
expect shell.split_command("a'b'c") to be ["abc"]
expect shell.split_command("") to be []
```

### `quote_arg(argument)`

Returns one argument quoted for a POSIX-style shell. Arguments made entirely of
safe characters (`A-Z`, `a-z`, `0-9`, `_@%+=:,./-`) are returned unchanged,
except shell reserved words (`if`, `for`, `time`, `exec`, and other POSIX/Bash
reserved names), leading `=` words, and leading `NAME=value` assignment words,
which are always single-quoted so they render faithfully as literal arguments.
Empty arguments and arguments containing whitespace or shell metacharacters are
wrapped in single quotes. Embedded single quotes use the portable `'\''`
sequence. The quoted result is capped at 1,048,576 bytes, so arguments whose
expansion would exceed that limit raise an error.

```redblue
expect shell.quote_arg("file.txt") to be "file.txt"
expect shell.quote_arg("") to be "''"
expect shell.quote_arg("hello world") to be "'hello world'"
expect shell.quote_arg("it's") to be "'it'\\''s'"
```

### `join_command(words)`

Quotes every word with `quote_arg` and joins them with a single space.

```redblue
expect shell.join_command(["echo", "hello"]) to be "echo hello"
expect shell.join_command(["echo", "hello world"]) to be "echo 'hello world'"
expect shell.join_command([]) to be ""
```

### `unquote_arg(argument)`

Removes shell quoting from a single argument, the inverse of `quote_arg`.
Unquoted whitespace inside the argument is kept because the function operates
on one already-tokenized argument. Quotes and backslash escapes are processed
with the same rules as `split_command`.

```redblue
expect shell.unquote_arg("'hello world'") to be "hello world"
expect shell.unquote_arg("\"hello world\"") to be "hello world"
expect shell.unquote_arg("'it'\\''s'") to be "it's"
expect shell.unquote_arg("a\\ b") to be "a b"
```

### `version()`

Returns the package version string.

### `character_sets()`

Returns `{whitespace, safe}` text records containing the exact whitespace and
safe-character sets used by the tokenizer and `quote_arg`.

## Round-tripping

`quote_arg` and `unquote_arg` are inverses for every argument accepted by
`quote_arg` (arguments whose quoted form would exceed 1,048,576 bytes are
rejected), and `join_command` followed by `split_command` reproduces the
original word list when the joined command is within the documented limits.

```redblue
set words to ["echo", "hello world", "it's", "", "$HOME", "*.rb"]
expect shell.split_command(shell.join_command(words)) to be words
```

## Slice 3 hardening

The Slice 3 suite in `tests/cli_shell_words_slice3_test.rbl`,
`tests/cli_shell_words_slice3_stress_test.rbl` and
`tests/cli_shell_words_slice3_hardening_test.rbl` locks in the full contract
without changing any public signature or return shape:

- Every non-NUL ASCII byte is exercised through `quote_arg`, `unquote_arg`, and
  `split_command`, including the embedded-single-quote expansion and the full
  outside-quote, double-quote, and single-quote escape matrices.
- Dense ASCII + Unicode round trips cover combining marks, CJK text, emoji,
  non-breaking spaces, and Unicode line/paragraph separators.
- Whitespace, line continuation, comment, variable, glob, and operator
  boundaries are asserted explicitly, including the documented carriage-return
  and no-comment differences from bash.
- Malformed quotes, dangling backslashes, non-text inputs, NUL bytes, and the
  input/word/output caps are asserted against package-prefixed
  `cli_shell_words:` error messages.
- Bounded deterministic stress sweeps cover 1,500 fuzzed round trips, 2,000
  hostile words, chunk-boundary quote/escape state, repeated malformed input,
  and the word-list preflight boundary.

`join_command` preflights every list element for text type, NUL bytes and the
per-argument byte cap before quoting, so a malformed entry fails before any
large output fragments are built. Additional hardening covers exhaustive short
special-character combinations, scan-chunk boundaries for quote counting and
escape state, deterministic fuzzing, real-world command corpora, and the exact
quoted-empty-word split cap.

Strict tokenization (`split_command_strict`) and `unquote_word` reject unquoted
command separators, comments, shell expansion metacharacters (`$`, backtick,
brace forms), and glob characters; double-quoted `$` and backtick expansions
are rejected in strict mode as well, while single-quoted or backslash-escaped
literals remain accepted. `unquote_word` requires one produced word, so a
continuation-only input such as `"\
"` raises the same error as an empty
string. Large safe inputs are classified without repeated full-string scans,
and scanner output is buffered in bounded chunks at UTF-8 boundaries.

`tests/cli_shell_words_slice3_reference_test.rbl` adds an independent
character-level reference model of the documented tokenizer. Every raw string
of up to four characters from a hostile alphabet (spaces, tabs, newlines,
quotes, backslashes, and a multi-byte character) must produce exactly the same
`split_command` words, `unquote_arg` text, or malformed-input failure as the
model. A deterministic 500-sample fuzz sweep repeats the comparison for longer
mixed ASCII/Unicode tokens and verifies the `quote_arg`/`unquote_arg`,
`split_command`, and `join_command` round trips. The same suite pins rejection
order for overlength-plus-NUL, overlength-plus-unterminated-quote,
word-count-plus-element-error, and per-element cap-versus-type inputs, so the
first documented error remains stable and package-prefixed.

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0, BSD and
PSF-licensed implementations: Python `shlex`, Ruby `Shellwords`, Rust
`shell-words`, Go `go-shellquote`, and Go `shellwords`. The implementation here
is original pure Redblue.

### Slice 3 compliance and cap boundaries

The later canonical `.rbl` suites add explicit control-byte coverage
(`U+0001`–`U+001F` and DEL round-trip inside both quote styles, with vertical
tab and form feed remaining literal because only space, tab, newline and
carriage return split words), the full non-text `unquote_arg` error matrix,
adjacent quoted/escaped/bare segment concatenation, empty-quote clusters, and
accessor consistency. Byte-cap tests pin the exact quote-heavy output boundary,
the exact UTF-8 input boundary, the exact multibyte quoted join boundary, and
whitespace placement on both sides of the internal scan-chunk boundary.

`tests/cli_shell_words_slice3_realworld_test.rbl` adds realistic argv corpora
(`git`, `tar`, `find`, `sed`, `awk`, `ssh`, `docker`, `kubectl`, `ffmpeg`,
`env`, Windows paths, Unicode and hostile metacharacters) that must survive
`join_command` followed by `split_command` and `unquote_arg(quote_arg(x))`
unchanged. It also composes line continuations with quotes and escapes, checks
that escaped quotes do not alter quote state, sweeps every printable ASCII byte
as an argument and as a joined word list, and confirms `join_command` preflights
malformed entries before producing output.
