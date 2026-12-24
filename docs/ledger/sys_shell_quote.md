# sys_shell_quote — Implementation Ledger

Package: `packages/sys_shell_quote` (pkg-sys-168)
Scope: new pure Redblue package for POSIX shell word splitting and argv-safe
quoting. No existing package source or test was modified, and no C/Rust FFI,
shim, placeholder, or TODO was introduced.

## Public surface

- `split_shell_words(command)` — linear byte-oriented tokenizer honoring single
  quotes, double quotes, backslash escapes, line continuations and whitespace.
- `quote_shell_arg(argument)` — returns the safe token unchanged or wraps it in
  the minimal single-quoted form, escaping embedded single quotes with `'\''`.
- `join_shell_args(words)` — quotes every word and joins with one space.
- `is_shell_safe(token)` — reports whether quoting would leave a token alone.
- `unescape_shell_word(word)` — reverses quoting and escaping for one word.
- `version()` and `character_sets()` — metadata accessors.

## Behavior and failure contract

The tokenizer follows the POSIX shell rules that matter for command lines:
whitespace (`space`, `tab`, `newline`, `carriage return`) separates words;
single quotes preserve all bytes literally; double quotes only consume the
escapes for `$`, backtick, `"`, `\` and line continuation; an unquoted
backslash escapes the next byte; adjacent quoted and bare segments concatenate.
Variables, globs, command substitutions and comments are never expanded.

Malformed input raises a catchable package-prefixed `Runtime failure` through
`assert(no, ...)`. Unterminated quotes and trailing lone backslashes are
explicit errors; they never panic. NUL is rejected by the text/output entry
points because POSIX command strings are NUL-terminated. Non-text values are
rejected with type errors, and list entry problems are preflighted before
`join_shell_args` builds output.

`quote_shell_arg` leaves the safe set
`ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_@%+=:,./-`
unchanged. Everything else is single-quoted, so `$`, `*`, `;`, backticks and
backslashes remain literal and cannot cause command injection. The empty string
becomes `''`, which survives `split_shell_words`/`join_shell_args` as an empty
argv entry.

## Source and layout

- `src/sys_shell_quote.rbl` — canonical pure Redblue implementation.
- `modules/sys_shell_quote.rbl` — package-local module link.
- `modules/sys_shell_quote.rbl` at the repository root — root module link used
  by `rb test packages/sys_shell_quote/tests/...`.
- `tests/sys_shell_quote_test.rbl` — nominal, edge, round-trip and failure
  assertions using `test ... expect ... to be ... end`.
- `package.json`, `rb.toml`, `README.md` — package metadata, attribution and
  API documentation.

## Verification

`bash ops-core/verify.sh sys_shell_quote target-repo` exits 0 and reports
`[PASS] Package 'sys_shell_quote' passed delta verification (3 test file(s))`.
The test files are `sys_shell_quote_test.rbl`, `sys_shell_quote_edge_test.rbl`
and `sys_shell_quote_hardening_test.rbl`; all assertions pass with exit code 0.
Coverage includes:

- the required `split_shell_words("a 'b c' \"d e\"")` vector;
- whitespace, quote concatenation, empty quoted words, line continuation in
  both quote states, metacharacter preservation, and double-quote escape
  handling;
- dangling backslashes after closed quoted words, NUL rejection across every
  output-rendering entry point, and boundary empty arguments in joined argv;
- unterminated single/double quotes, trailing lone backslashes, NUL input and
  non-text input producing explicit catchable errors;
- safe-token passthrough and minimal quoting for empty strings, spaces, single
  quotes, dollar signs, globbing characters, semicolons, backslashes and
  newlines;
- `is_shell_safe` agreement with `quote_shell_arg` output identity;
- `join_shell_args`/`split_shell_words` round trips over hostile argv values,
  including empty strings, quotes, `$`, `*`, `;`, backticks and non-ASCII text;
- every printable ASCII byte as a one-character word through
  `quote_shell_arg`, `split_shell_words`, `unescape_shell_word` and
  `join_shell_args`, plus vertical-tab/form-feed non-splitting;
- `unescape_shell_word` inverse behavior and malformed-input errors;
- metadata accessor consistency.

No `[BLOCKED_BY_CORE]` item was encountered; the Redblue compiler and stdlib
provided everything needed for the pure implementation.
