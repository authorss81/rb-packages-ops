# sys_shell_quote

Pure Redblue POSIX shell word splitting and quoting. The package tokenizes
command text into argv-equivalent words and renders word lists back into a
safely quoted command line without host FFI, compiler extensions, or external
dependencies. It never expands variables, globs, command substitutions, or
comments; it only understands quoting and escaping.

Concept id: `sys_sys_shell_quote`

## Import

```redblue
import sys_shell_quote as shell
```

The package entry point is `src/sys_shell_quote.rbl`. The `modules/` directory
contains relative links so the Redblue module loader can resolve the import from
the package root and from the repository root.

## Public functions

### `split_shell_words(command)`

Splits a command string into a list of words. The result is equivalent to an
argv vector for the quoting and escaping rules below.

| Input | Result |
| :--- | :--- |
| Runs of space, tab, newline and carriage return | Separate words; leading and trailing runs are ignored. |
| `'text'` | Everything between single quotes is literal. |
| `"text"` | Text is literal except for the escapes below. |
| `\c` outside quotes | The next character is literal, even whitespace or a quote. |
| `\` followed by newline | Line continuation, removed from the word. |
| `"\$"`, ``"\`"``, `"\""`, `"\\"` | Produce the escaped character inside double quotes. |
| `\` before any other character inside double quotes | The backslash is retained literally. |
| Adjacent quoted and unquoted parts | Concatenated into one word, as in `a'b'c` → `abc`. |

An unterminated quote or a trailing lone backslash raises a catchable,
package-prefixed runtime error. NUL bytes and non-text inputs are rejected the
same way; they never panic or produce a partial result.

```redblue
expect shell.split_shell_words("echo hello world") to be ["echo", "hello", "world"]
expect shell.split_shell_words("a 'b c' \"d e\"") to be ["a", "b c", "d e"]
expect shell.split_shell_words("echo a\\ b") to be ["echo", "a b"]
expect shell.split_shell_words("a'b'c") to be ["abc"]
expect shell.split_shell_words("''") to be [""]
expect shell.split_shell_words("") to be []
```

Carriage return is intentionally part of this package's whitespace set, so
`split_shell_words("a\rb")` returns two words. Bash would keep a literal CR
inside one word. If results are used to validate text before a real shell
executes the original bytes, normalize CR first or account for this documented
difference.

### `quote_shell_arg(argument)`

Returns one argument quoted for a POSIX-style shell. Arguments made entirely of
safe characters (`A-Z`, `a-z`, `0-9`, `_@%+=:,./-`) are returned unchanged.
Empty arguments and arguments containing whitespace or shell metacharacters are
wrapped in single quotes. Embedded single quotes use the portable `'\''`
sequence. This is the minimal single-quoted form: characters such as `$`, `*`,
`;`, backticks, and backslash are literal inside the quotes and cannot trigger
command expansion or injection. NUL bytes are rejected.

```redblue
expect shell.quote_shell_arg("file.txt") to be "file.txt"
expect shell.quote_shell_arg("") to be "''"
expect shell.quote_shell_arg("hello world") to be "'hello world'"
expect shell.quote_shell_arg("it's") to be "'it'\\''s'"
expect shell.quote_shell_arg("$HOME") to be "'$HOME'"
expect shell.quote_shell_arg("*") to be "'*'"
expect shell.quote_shell_arg(";") to be "';'"
```

### `join_shell_args(words)`

Quotes every word with `quote_shell_arg` and joins them with a single space.
The first word is command position: shell assignment words (`NAME=value`) and
reserved words (`if`, `then`, `for`, ...) are always quoted there so they cannot
be reinterpreted as shell syntax.

```redblue
expect shell.join_shell_args(["echo", "hello"]) to be "echo hello"
expect shell.join_shell_args(["echo", "hello world"]) to be "echo 'hello world'"
expect shell.join_shell_args([""]) to be "''"
expect shell.join_shell_args([]) to be ""
expect shell.join_shell_args(["FOO=bar", "echo"]) to be "'FOO=bar' echo"
expect shell.join_shell_args(["if"]) to be "'if'"
```

### `is_shell_safe(token)`

Returns `yes` when a non-empty token can be emitted without quotes even in
command position, and `no` for empty tokens, tokens containing unsafe bytes,
reserved words (`if`, `then`, `time`, ...), assignment words (`NAME=value`), or
tokens containing NUL. Non-text and over-limit input raise a catchable error.

```redblue
expect shell.is_shell_safe("file.txt") to be yes
expect shell.is_shell_safe("hello world") to be no
expect shell.is_shell_safe("") to be no
expect shell.is_shell_safe("if") to be no
expect shell.is_shell_safe("FOO=bar") to be no
```

### `unescape_shell_word(word)`

Removes shell quoting from a single already-split word, the inverse of
`quote_shell_arg`. Unquoted whitespace inside the word is kept because the
function does not split words; quotes and backslash escapes are processed with
the same rules as `split_shell_words`.

```redblue
expect shell.unescape_shell_word("'hello world'") to be "hello world"
expect shell.unescape_shell_word("\"hello world\"") to be "hello world"
expect shell.unescape_shell_word("'it'\\''s'") to be "it's"
expect shell.unescape_shell_word("a\\ b") to be "a b"
```

### `version()` and `character_sets()`

`version()` returns the package version. `character_sets()` returns
`{whitespace, safe}` text records containing the exact whitespace and
safe-character sets used by the tokenizer and `quote_shell_arg`.

## Round-tripping

`quote_shell_arg` and `unescape_shell_word` are inverses for every NUL-free
argument whose quoted form stays within the 1,048,576-byte output limit, and
`join_shell_args` followed by `split_shell_words` reproduces the original word
list, including spaces, quotes, dollar signs, globbing characters, backslashes
and empty strings, whenever the input and rendered output stay within the
documented size and 100,000-word limits.

```redblue
set words to ["echo", "hello world", "it's", "", "$HOME", "*.rb", ";", "\\"]
expect shell.split_shell_words(shell.join_shell_args(words)) to be words
```

## Limits and rejected input

- Commands and single arguments are capped at 1,048,576 UTF-8 bytes.
- `quote_shell_arg` output is capped at 1,048,576 bytes.
- `join_shell_args` is capped at 100,000 words and 1,048,576 output bytes.
- NUL (`\u0000`) is rejected by every text-processing entry point that builds
  output. POSIX `execve`/`system` command strings are NUL-terminated, so quoting
  cannot make an embedded NUL safe. `is_shell_safe` reports `no` for NUL.
- Text inputs are valid UTF-8; malformed byte sequences are rejected before
  scanning, and internal chunk flushes only release complete code points.
- Scanning is byte-oriented and linear, avoiding the runtime's O(n)
  `text.slice` behavior (OOS-001).

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0 and
related licensed implementations: Rust `shell-words` (MIT/Apache-2.0), Go
`go-shellquote` (MIT), Go `shellwords` (MIT), Python `shlex` (PSF-2.0), and Ruby
`Shellwords` (Ruby license). The implementation here is original pure Redblue
with no upstream source code or FFI.
