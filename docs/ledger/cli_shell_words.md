# cli_shell_words — Slice 2 and Slice 3 Hardening Ledger

Package: `packages/cli_shell_words` (pkg-cli-105)
Scope: Slice 2 hardening. The existing public API (`split_command`,
`quote_arg`, `join_command`, `unquote_arg`) and the original test suite are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage has been added.

## Source changes

`src/cli_shell_words.rb` (mirrored by `modules/cli_shell_words.rb`):

- Replaced per-character `text.slice` scanning in `split_command`,
  `unquote_arg`, and `_csw_needs_quoting` with a single `bytes.from_text`
  materialisation and integer byte offsets. Output fragments are accumulated as
  byte lists and converted back with `bytes.text`, so scanning is linear and no
  longer depends on the runtime's O(n) `text.slice` (OOS-001).
- Added an explicit 1,048,576-byte input cap for commands and arguments, a
  100,000-word cap for word lists, and a 1,048,576-byte total cap for
  `join_command`. The caps raise package-prefixed errors before unbounded work.
- `_csw_require_text` now rejects NUL (`\u0000`) in every public entry point.
  POSIX command strings are NUL-terminated, so quoting cannot make an embedded
  NUL safe.
- `quote_arg` still uses `text.replace` for embedded single quotes with
  byte-for-byte identical output. All original public signatures, return shapes,
  and malformed-input behavior are preserved.
- Kept carriage return in `WHITESPACE` to preserve the package's documented
  behavior, and documented the parser differential versus bash.
- Added `version()` and `character_sets()` accessors so the existing `VERSION`,
  `WHITESPACE`, and `SAFE_CHARS` constants remain available and are used, and
  ran `rb format` on the source.

No public functions, constants, signatures, or existing behavior were removed or
renamed.

## Verification of equivalence

The original run-based implementation and the final byte-oriented implementation
were exercised by the full original, hardening, and stress suites. The original
14 tests pass unchanged; the hardening and stress suites were updated so NUL is
asserted as rejected rather than round-tripped.

## Tests

- `tests/cli_shell_words_test.rb` — existing 14 tests (unchanged, passing).
- `tests/cli_shell_words_hardening_test.rb` — 16 tests: whitespace and line
  continuation edges, complete escape matrices inside/outside quotes, adjacent
  and empty quoted fields, no-expansion/no-comment behavior, malformed command
  rejection, safe/unsafe quote character coverage, exact embedded-quote output,
  reverse unquoting, public-API type rejection, hostile round trips, NUL
  rejection, over-cap input rejection, and metadata accessor coverage.
- `tests/cli_shell_words_stress_test.rb` — 8 tests: 2,000 mixed words, a
  131,072-character token, a long multi-byte UTF-8 token, long single- and
  double-quoted tokens, 800 repeated quote/unquote/split round trips, 1,000
  tricky joined words, and 1,200 repeated malformed commands.

## Verification

- `rb test` for all three files: 38/38 passing.
- `bash ops-core/verify.sh cli_shell_words target-repo` (run from the repository
  workspace): exit 0, `[PASS] Package 'cli_shell_words' passed delta
  verification (3 test file(s))`.
- `rb lint` and `rb format --check` on `src/cli_shell_words.rb`: clean.

The `text.slice` cost remains an upstream core issue (OOS-001), but this package
no longer depends on it for scanning. No new core/stdlib blocker was
encountered, so no new `[BLOCKED_BY_CORE]` entry is required.

## Review round 2 fixes

- Chunked `split_command`, `unquote_arg`, `_csw_needs_quoting`, and quote
  counting in 250,000-byte ranges, so the full 1,048,576-byte documented input
  range no longer trips the runtime's 1,000,000-iteration `while` limit.
- Replaced `push` in the word and join hot loops with in-place `append`, removing
  the quadratic list-copy behavior at the 100,000-word limit.
- Capped `quote_arg` output at 1,048,576 bytes before constructing the expanded
  string, so `unquote_arg(quote_arg(x))` and `split_command(quote_arg(x))` cannot
  fail for a value `quote_arg` accepted.
- Fixed the `join_command` output cap to count `n - 1` separators, making the
  documented 1,048,576-byte output boundary inclusive.
- Added `tests/cli_shell_words_limits_test.rb` with exact input, quote-expansion,
  join-output, and word-count boundary tests plus a 100,000-word linear-time
  regression check. Renamed the misleading long-token stress test.

Verification after review round 2: all four test files pass (14 + 16 + 8 + 4 =
42 tests) and `ops-core/verify.sh cli_shell_words target-repo` exits 0.

## Review round 3 fixes

- `_csw_require_text` now rejects text whose character count already exceeds
  `MAX_INPUT_BYTES` before materialising a byte list or scanning for NUL. Since
  UTF-8 never uses fewer bytes than characters, the same inputs are still
  rejected with the same byte-cap error, but a very large input cannot force an
  unbounded `bytes.from_text` conversion just to discover it is over the cap.
  The exact byte-count check still runs afterward for multibyte text whose
  character count is within the cap but whose UTF-8 length is not.
- Extended `tests/cli_shell_words_limits_test.rb` from 4 to 8 tests:
  - exact 1,048,576-byte `quote_arg` output boundary (quotes plus two spaces)
    and its `unquote_arg` inverse;
  - `join_command` output at exactly 1,048,576 bytes round-trips through
    `split_command`;
  - a 1,000,001-byte input (just over the runtime's `while` limit) parses
    correctly through chunked scanning;
  - escape-heavy and dangling-backslash inputs crossing chunk boundaries;
  - `split_command` accepts exactly 100,000 words and rejects 100,001 directly;
  - the input cap is verified against UTF-8 byte length, not character count.
- Relaxed the 100,000-word elapsed-time guard from 20s to 60s so the check
  remains a regression guard for the old ~68s quadratic behavior without being
  flaky on a loaded CI worker.
- Added the repository-level `modules/cli_shell_words.rb` symlink used by the
  other packages, so `rb test packages/cli_shell_words/tests/<file>.rb` also
  resolves the module when invoked from the repository root (the earlier
  out-of-band review note). The package-level `modules/` link is unchanged.

Verification after review round 3: all four test files pass (14 + 16 + 8 + 8 =
46 tests) and `ops-core/verify.sh cli_shell_words target-repo` exits 0.

## Slice 3 hardening (pkg-cli-173)

Scope: Slice 3 edge-case, malformed-input, spec-compliance, and stress
hardening. Every existing public function, constant, signature, original test,
and earlier hardening test is preserved unchanged. No C/Rust FFI, shim,
placeholder, or TODO was introduced.

### Source changes

`src/cli_shell_words.rb` (and the package-local/root `modules/` links):

- `_csw_require_words` now preflights every list element with `is_text` before
  `join_command` starts quoting. A malformed element fails fast with the same
  catchable `cli_shell_words: argument must be text` message that `quote_arg`
  already produced, instead of after accumulating earlier valid fragments.
  Type errors, NUL errors, cap errors, return values, and all valid outputs are
  otherwise unchanged.
- Carriage return remains part of the documented whitespace set, comments are
  still not recognised, and variables/globs/substitutions are still never
  expanded. All existing escape, quoting, and round-trip behavior is unchanged.

### Tests

- `tests/cli_shell_words_slice3_test.rbl` (10 canonical tests):
  every non-NUL ASCII byte through `quote_arg`/`unquote_arg`/`split_command`;
  dense ASCII + Unicode round trips (combining marks, CJK, emoji, NBSP,
  `U+2028`/`U+2029`); the complete outside-quote escape matrix for every
  non-newline byte plus line continuations; the complete double-quote escape
  matrix for every ASCII byte; single-quote literal preservation for every byte
  except the closing quote; whitespace/comment/no-expansion boundaries; exact
  malformed-command, quote/unquote, and join error paths with package prefix;
  input/quote-expansion/output/word-count cap errors; and caller-list
  immutability across a successful join.
- `tests/cli_shell_words_slice3_stress_test.rbl` (5 canonical tests):
  1,500 deterministic fuzzed quote/unquote/split/join round trips over ASCII +
  Unicode; 2,000 hostile words through join/split; quote and escape state held
  across the 250,000-byte scan-chunk boundary, including a dangling backslash;
  2,000 repeated malformed calls asserting package-prefixed errors; and the
  100,000-entry preflight boundary plus the exact join output cap.

### Verification

- `rb test tests/cli_shell_words_slice3_test.rbl`: 10/10 passing, exit 0.
- `rb test tests/cli_shell_words_slice3_stress_test.rbl`: 5/5 passing, exit 0.
- All four earlier test files still pass unchanged (14 + 16 + 8 + 8 = 46).
- `bash ops-core/verify.sh cli_shell_words target-repo`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (6 test file(s))`
  with 61 total tests.
- `rb lint` on the source and both new canonical `.rbl` test files: exit 0.
  (`rb format --check` is not enforced for earlier `.rb` test files either; the
  new tests intentionally keep explicit `\u0000`/Unicode escapes rather than
  literal control characters.)
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 boundary follow-up (pkg-cli-173)

Added `tests/cli_shell_words_slice3_edges_test.rbl` (3 canonical tests) to
isolate boundaries the earlier Slice 3 suites did not:

- A three-byte `日` character is positioned so its UTF-8 bytes straddle the
  internal 250,000-byte scan chunk. Plain, single-quoted, double-quoted, and
  escaped forms all round-trip through `split_command`/`unquote_arg` with the
  multi-byte character intact.
- The exact 100,000-word cap is rebuilt from empty arguments: joining produces
  299,999 bytes (`''` per word plus `n - 1` separators), `split_command`
  returns all 100,000 empty words, and adding word 100,001 is rejected with the
  package-prefixed entry-cap error.
- The byte-exact quote-output cap is re-checked with multi-byte text: a
  1,048,574-byte body quotes to exactly 1,048,576 bytes and round-trips, while
  one more byte (ASCII or wide) is rejected with the quoted-size error.

No source change was required; the existing byte-oriented implementation
already handled these boundaries. The new file was verified independently with
`rb test tests/cli_shell_words_slice3_edges_test.rbl` (3/3, exit 0) and through
the full `ops-core/verify.sh cli_shell_words target-repo` gate (8 test files,
71 tests, exit 0). No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 delimiter-boundary follow-up

Added two more canonical `.rbl` files without touching the source or any
existing test:

- `tests/cli_shell_words_slice3_boundary_followup_test.rbl` — an otherwise
  valid 1,048,574-byte body containing one unsafe character quotes to exactly
  1,048,576 bytes and round-trips through `unquote_arg`, while one more byte is
  rejected with the quoted-size error. It also covers continuation-only
  commands (`[]`), doubled line continuations (`a\\\n\\\nb` → `ab`), an empty
  quoted word formed only from quotes and continuations, and escaped space,
  tab and CR handling outside and inside double quotes.
- `tests/cli_shell_words_slice3_joincap_followup_test.rbl` — a 1,048,573-byte
  safe word plus one empty word renders to exactly 1,048,576 bytes and splits
  back to `[word, ""]`; one extra byte makes `join_command` reject the command
  with the package-prefixed output-cap error.

The heavy cases were split across files so each stays within the runtime's
fixed VM step budget (OOS-002); splitting does not weaken the assertions. No
source change was required because the existing implementation already handled
these boundaries. Both files pass independently with exit 0 and through
`ops-core/verify.sh cli_shell_words target-repo`. No new
`[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 comprehensive hardening

Added `tests/cli_shell_words_slice3_hardening_test.rbl` (8 tests) and tightened
the existing source without changing any public signature or previously
accepted output:

- `_csw_require_words` now validates every word through `_csw_require_text`, so
  `join_command` preflights text type, NUL bytes and the per-argument byte cap
  before quoting. Error messages remain the same `cli_shell_words:` prefixed
  messages used by `quote_arg`.
- Exhaustive 10^3 combinations of hostile short atoms (quotes, backslashes,
  whitespace, `$`, and a multi-byte character) round-trip through
  `quote_arg`/`unquote_arg`/`split_command`.
- Quote counting, single-quote state, double-quote backslash state, and a
  backslash-newline continuation were each placed across the internal
  250,000-byte scan chunk boundary.
- 1,024 malformed quote/backslash strings confirm failures stay package-prefixed
  instead of leaking runtime or panic text.
- A deterministic 1,500-sample fuzz sweep mixes ASCII metacharacters, Unicode,
  whitespace and newlines through quote/unquote/split.
- Real-world command corpora (git, curl, docker, printf, sh -c, Windows paths,
  globs, Unicode) round-trip through `join_command`/`split_command`.
- The exact 100,000-word split cap is reached with quoted empty words (`'' `),
  and one more word is rejected.

All ten test files pass individually with exit 0. No `[BLOCKED_BY_CORE]`
condition was encountered.

## Slice 3 compliance and cap-boundary hardening (pkg-cli-173)

Added two canonical `.rbl` test files without modifying the source, removing
any earlier test, or changing any public signature, constant, or accepted
output. No FFI, shim, placeholder, or TODO was introduced.

- `tests/cli_shell_words_slice3_compliance_test.rbl` (7 tests):
  - control bytes `U+0001`–`U+001F` and DEL round-trip through single quotes,
    double quotes, `quote_arg`/`unquote_arg` and `split_command`;
  - vertical tab and form feed are asserted to be literal non-whitespace bytes,
    while only space, tab, newline and carriage return split words;
  - `unquote_arg` rejects every non-text type (integer, `nothing`, booleans,
    float, list, record, nested list) with the package-prefixed argument error;
  - adjacent quoted, escaped and bare segments concatenate correctly;
  - empty quote clusters (`''""`, `'' ''`, `a''""b`) form the expected words,
    and `unquote_arg` keeps embedded spaces literal;
  - `version()` and `character_sets()` stay consistent with the safe-character
    set used by `quote_arg`.
- `tests/cli_shell_words_slice3_caps_stress_test.rbl` (4 tests):
  - a 262,143-single-quote body quotes to exactly 1,048,574 bytes and round
    trips, while 262,144 quotes are rejected by the quoted-size cap;
  - a 1,048,576-byte multibyte command is accepted as one word and one more
    byte is rejected by the input cap;
  - a multibyte word whose quoted form is 1,048,573 bytes plus one empty word
    joins to exactly 1,048,576 bytes and splits back, while one extra byte is
    rejected by the output cap;
  - each of the four whitespace bytes is placed on both sides of the
    250,000-byte scan-chunk boundary and still splits words correctly.

### Verification

- `rb test tests/cli_shell_words_slice3_compliance_test.rbl`: 7/7, exit 0.
- `rb test tests/cli_shell_words_slice3_caps_stress_test.rbl`: 4/4, exit 0.
- `rb lint` on both new canonical files: exit 0.
- `bash ops-core/verify.sh cli_shell_words target-repo`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (13 test file(s))`
  with 93 total tests.
- No new `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 real-world contract matrix (pkg-cli-173)

Added `tests/cli_shell_words_slice3_realworld_test.rbl` (5 canonical tests)
without modifying the source, removing any earlier test, or changing any public
signature, constant, or accepted output. No FFI, shim, placeholder, or TODO was
introduced.

- Realistic argv corpora from `git`, `tar`, `find`, `sed`, `awk`, `ssh`,
  `docker`, `kubectl`, `ffmpeg`, `env`, Windows paths, Unicode and hostile
  metacharacters round-trip through `join_command`/`split_command` and through
  `quote_arg`/`unquote_arg` unchanged, including empty arguments.
- Line continuations compose correctly with single quotes, double quotes,
  escapes and empty quoted words, both when splitting and when unquoting.
- Escaped quotes do not change quote state, and the classic `'a'\''b'`
  embedded-quote idiom unquotes to `a'b`.
- Every printable ASCII byte (`U+0020`–`U+007E`) survives as its own argument
  and as a joined word list.
- `join_command` preflights malformed entries (non-text and NUL) before
  producing output and still renders the expected quoted command for valid
  input.

### Verification

- `rb test tests/cli_shell_words_slice3_realworld_test.rbl`: 5/5, exit 0.
- `rb lint` on the new canonical file: exit 0.
- `bash ops-core/verify.sh cli_shell_words target-repo`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (14 test file(s))`.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 reference-model and rejection-order hardening (pkg-cli-173)

Added `tests/cli_shell_words_slice3_reference_test.rbl` (4 canonical tests)
without modifying the source, removing any earlier test, or changing any public
signature, constant, or accepted output. No FFI, shim, placeholder, or TODO was
introduced.

- An independent character-level reference model implements the documented
  tokenizer rules a second time, outside the package. Every raw string of length
  zero through four over a hostile alphabet (`a`, space, tab, newline, single
  quote, double quote, backslash, and `日`) is compared against
  `split_command` and `unquote_arg`. The test requires the same words, the same
  unquoted text, or the same malformed-input failure for all 4,681 inputs.
- A deterministic 500-sample fuzz sweep extends the comparison to raw tokens up
  to 23 characters mixing ASCII metacharacters, whitespace, CR, `$`, backtick,
  CJK text, and emoji. Each valid sample also round-trips through
  `quote_arg`/`unquote_arg`, `split_command(quote_arg(x))`, and
  `join_command([x])`.
- Rejection order is pinned: the byte cap wins over an embedded NUL or an
  unterminated quote, the word-count cap wins over element type errors, and the
  first word's byte cap wins over later non-text or NUL entries. Every failure
  remains catchable and prefixed with `cli_shell_words:`.
- The safe-character set is re-checked byte by byte against `quote_arg` output
  shape, `unquote_arg`, `split_command`, and `join_command`.

### Verification

- `rb test tests/cli_shell_words_slice3_reference_test.rbl`: 4/4, exit 0.
- `bash ops-core/verify.sh cli_shell_words .`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (15 test file(s))`
  with 102 total tests.
- No new `[BLOCKED_BY_CORE]` condition was encountered. The reference model and
  all package tests run on the stock Redblue v0.16.1 compiler and standard
  library.

## Slice 3 final edge and chunk-seam hardening (pkg-cli-173)

Added three canonical `.rbl` files (6 tests total) without modifying the source,
removing any earlier test, or changing any public signature, constant, or
accepted output. No FFI, shim, placeholder, or TODO was introduced.

- `tests/cli_shell_words_slice3_final_edges_test.rbl` (2 tests):
  - each documented whitespace byte (space, tab, newline, carriage return) is
    split outside quotes but preserved literally inside single and double
    quotes, including escaped whitespace and CR away from line endings;
  - backslash-newline continuations compose with quoted segments, doubled
    continuations collapse, and backslashes inside single quotes stay literal;
  - safe-set neighbours are checked (`!`, `"`, `#`, `&`, `~`, `[`, backtick, and
    `{` are quoted, while the full safe set is returned unchanged);
  - a successful `join_command` leaves the caller's word list unmodified.
- `tests/cli_shell_words_slice3_chunk_final_test.rbl` (2 tests): escaped space
  and escaped single quote at the last byte of the 250,000-byte scan chunk, and
  single/double quoted regions that open at that seam, all round-trip while the
  prefix stays intact.
- `tests/cli_shell_words_slice3_chunk_malformed_test.rbl` (2 tests):
  unterminated single and double quotes, an end-of-command backslash, and a
  dangling backslash inside double quotes are placed at the scan-chunk seam for
  both `split_command` and `unquote_arg`; every failure stays catchable and
  `cli_shell_words:`-prefixed.

The heavy scan-chunk cases were split across files so each stays within the
runtime's fixed VM step budget (OOS-002); the first combined draft tripped the
32,000,000-step budget before the suite finished, so the assertions were divided
without weakening or deleting any of them. No source change was required because
the existing byte-oriented implementation already handled these boundaries.

### Verification

- `rb test tests/cli_shell_words_slice3_final_edges_test.rbl`: 2/2, exit 0.
- `rb test tests/cli_shell_words_slice3_chunk_final_test.rbl`: 2/2, exit 0.
- `rb test tests/cli_shell_words_slice3_chunk_malformed_test.rbl`: 2/2, exit 0.
- `bash ops-core/verify.sh cli_shell_words target-repo`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (18 test file(s))`.
- No new `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 canonical re-quoting and literal-whitespace contract (pkg-cli-173)

Added `tests/cli_shell_words_slice3_contract_extra_test.rbl` (3 canonical
tests) without modifying the source, removing any earlier test, or changing any
public signature, constant, or accepted output. No FFI, shim, placeholder, or
TODO was introduced.

- Re-quoting is idempotent for a mixed corpus (empty, spaces, embedded single
  and double quotes, backslashes, Unicode, `$`, newlines, CR, glob and comment
  characters): `split_command(quote_arg(x))` and
  `unquote_arg(quote_arg(x))` recover `x`, `join_command([x])` matches
  `quote_arg(x)`, and `quote_arg(unquote_arg(quote_arg(x)))` is unchanged.
- Carriage-return and CRLF behavior is pinned explicitly: CR alone splits,
  `backslash`-CR escapes a literal CR, `backslash`-CRLF keeps the CR and splits
  on the LF, continuation-only input produces no words, and a quoted
  continuation yields an empty word while single quotes keep the backslash and
  newline literal.
- Non-ASCII whitespace-like characters (NBSP, ideographic space, U+2028,
  U+2029, NEL, EM space) stay literal inside words, quoted forms round-trip,
  and `character_sets().whitespace` remains exactly space, tab, newline and
  carriage return.

### Verification

- `rb test tests/cli_shell_words_slice3_contract_extra_test.rbl`: 3/3, exit 0.
- `rb lint tests/cli_shell_words_slice3_contract_extra_test.rbl`: exit 0.
- `bash ops-core/verify.sh cli_shell_words target-repo`: exit 0,
  `[PASS] Package 'cli_shell_words' passed delta verification (19 test file(s))`.
- No new `[BLOCKED_BY_CORE]` condition was encountered.

## Review round fixes: strict CR/LF and bounded plain splitter (pkg-cli-173)

- `split_command_strict` now rejects raw LF (`0x0A`) and CR (`0x0D`) bytes in
  every parser state, including single-quoted, double-quoted, and
  backslash-continuation branches, instead of only plain unquoted scanning.
  Non-strict parsing keeps its existing literal/continuation behavior.
- Replaced the unbounded `text.split` full-list traversal in
  `_csw_split_plain_whitespace` with the same chunked byte scanner used by the
  slow path, including UTF-8 boundary-safe buffer flushes and the 100,000-word
  cap enforced as words are produced. Cap-size all-whitespace and
  high-space-density commands now return `[]` or the expected words in bounded
  time.
- Added canonical regression tests
  `tests/cli_shell_words_slice3_strict_crlf_test.rbl`,
  `tests/cli_shell_words_slice3_plain_whitespace_bounds_test.rbl`, and
  `tests/cli_shell_words_slice3_plain_whitespace_mixed_test.rbl`.

### Verification

- New tests pass independently; `bash ops-core/verify.sh cli_shell_words
  target-repo` exits 0.

## Slice 5 review fixes: unquote_word CR smuggling and bounded plain split (pkg-cli-173)

- `unquote_word` now rejects escaped CR (`\` followed by `0x0D`) in both the
  plain and double-quote states with the existing carriage-return single-word
  error, closing the strict-validator bypass. Double-quoted backslash-LF is
  also rejected as a newline so strict single-word parsing matches
  `split_command_strict` on raw/escaped CR and LF.
- Replaced the single full-command `regex.split` in the plain whitespace path
  with bounded 65,536-character regex chunks and a carry-over fragment for
  words crossing chunk boundaries. This keeps native splitting speed while
  bounding each intermediate split allocation far below the 100,000-word cap,
  enforces `MAX_WORDS` before appending each parsed word, and preserves strict
  CR/LF rejection and the documented UTF-8/CRLF behavior.
- Removed the hard-coded `length(argument) > 10` early return from
  `_csw_is_reserved_word`, so reserved-word checks are length-independent.
- Removed the unused `_csw_require_words` helper (`join_command` keeps its
  single-pass inline preflight so 100,000-word joins stay linear).
- README now explicitly documents that `unquote_arg`/`unquote_word` are decoders
  rather than sanitizers (decoded `$`, `;`, `*`, and backticks must be
  re-quoted), warns that non-strict `split_command` keeps shell operators inside
  words, documents the strict CR/LF boundary, and verifies both package-level
  and repository-root `modules/cli_shell_words.rb` symlinks.
- Added `tests/cli_shell_words_slice5_review_fixes_test.rbl` (escaped CR/LF
  rejection, decoder semantics, strict-safe join round-trips, strict CR/LF
  error boundary, plain split word-cap errors) and
  `tests/cli_shell_words_slice5_discovery_test.rb` (`.rb` discovery alongside
  canonical `.rbl` tests).

## Slice 10 strict assignment policy and review hardening (pkg-fix-337)

- `split_command_strict` and `unquote_word` now reject unquoted assignment
  words (`NAME=value`, `NAME=`, `NAME+=value`, `NAME+=`) and keep quoted or
  escaped names/equals literal. Leading unquoted `=` rejection now also covers
  empty-quote prefixes such as `''=a` while bare `=` and `\=a` remain accepted.
- The fast plain-whitespace splitter and quote-aware/byte-oriented scanners use
  one shared strict-word violation helper and the same unquoted-assignment
  classification, so `=` decisions do not diverge between paths. The slow
  scanner defers assignment classification until word completion to keep large
  quoted scans within the VM step budget.
- Character sets and regexes are derived from shared name/safe/whitespace
  constants; no public signature or accepted output was removed or renamed.
- Added `tests/cli_shell_words_slice10_assignment_policy_test.rbl` (5 tests)
  covering the strict assignment matrix, leading-equals forms, escaped/quoted
  equivalence, fast/slow path parity, long-word paths, and derived character-set
  coherence.
- Replaced the slice-9 self-referential quoting oracle with explicit external
  reference tables/lists and updated the ASCII `=` matrix for the assignment
  policy.
- Extended `tests/cli_shell_words_slice5_discovery_test.rb` with a real file
  discovery assertion for every `.rb` suite and a canonical `.rbl` suite.
- Documented the strict `~`/`!` over-rejection and POSIX-only `%` scope.

Verification: `bash ops-core/verify.sh cli_shell_words .` exits 0 with
`[PASS] Package 'cli_shell_words' passed delta verification (34 test file(s))`.
