# sys_env_path — Slice 3 Hardening Ledger

Package: `packages/sys_env_path` (pkg-sys.posix.env-148)
Concept: `sys.posix.env_path`
Scope: Slice 3 hardening plus review remediation. Every public function,
signature, return shape, and the original 26-test suite are preserved
unchanged. Module constants were renamed with a `SEP_` namespace so imports
cannot collide with generic host or consumer constants. The source was
extended with bounded, catchable resource limits and linear-time scanning, and
the test suite gained 24 new edge-case, malformed-input, specification, and
stress tests in the existing file plus 8 boundary-limit and accepted near-limit
tests in a canonical `.rbl` file. A further canonical `.rbl` specification file
adds 16 tests for overlapping separators, literal value insertion, escape and
nested-operator chains, malformed names and operators, Unicode list values,
reserved-word environment names, non-breaking-space normalization, and
additional resource-limit boundaries. Review remediation adds three hardening
regressions and one specification regression for nested-assignment
materialization, constant composition, and error-fragment safety. The package
now has 78 passing tests across three test files.

## Source changes

`src/sys_env_path.rb` (exposed through `modules/sys_env_path.rb`):

- Added package-namespaced `SEP_MAX_TEXT_LENGTH` (8,388,608 characters),
  `SEP_MAX_ENVIRONMENT_ENTRIES` (100,000), `SEP_MAX_PATH_ENTRIES` (1,000,000),
  `SEP_MAX_EXPANSION_OPERATIONS` (100,000),
  `SEP_MAX_ASSIGNMENT_COPY_CHARS` (100,000), `SEP_MAX_ERROR_FRAGMENT` (256),
  and `SEP_ENVIRONMENT_OVERLAY_LIMIT` (256). All constants use the `SEP_`
  prefix so importing the package cannot collide with generic global names.
  The previous inline expansion-operation value was replaced by the named
  constant.
- `_require_text` now rejects over-limit path lists and paths before any
  splitting or scanning work. `_require_separator` applies the same text bound.
  Added `_require_text_length` for values that are already known to be text.
- `_normalize_environment` now rejects over-limit record/list environments and
  over-limit environment keys, values, and list entries. Numeric record values
  are still converted with `to_text`, and list entries with multiple `=` signs
  still keep the complete value after the first `=`.
- `_checked_split` centralizes split-result bounds for `split_path` and
  `split_path_with`, so a pathological separator cannot return an unbounded
  entry list.
- `join_path_with` rejects over-limit entry lists and over-limit individual
  entries before joining.
- `normalize` rejects path inputs that would produce more than the component
  limit or more than `SEP_MAX_PATH_ENTRIES` slash-separated segments, bounding
  segment and component storage for adversarial slash runs. It now splits the
  path once and processes segments linearly instead of slicing the source
  character by character.
- Name validation and expansion parsing now use linear token and text scans.
  `_name_end_in_text` scans short names directly and filters long names in a
  bounded number of passes, avoiding per-character `text.slice` work.
- Expansion input is tokenized once with a NUL sentinel, and the matching brace
  map is built in a single token pass. Brace depth is checked before stack
  state is allocated, and matched brace pairs are stored as sorted open/close
  lists rather than an unbounded namedtuple.
- `SEP_MAX_EXPANSION_OPERATIONS` now counts expansion syntax events, variable
  substitutions, escapes, brace opens, and frame work. Excessive syntax is
  rejected before tokenization, so ordinary substitutions are bounded just like
  nested default, alternate, and assignment frames.
- Assignment frames now record both the starting chunk index and the starting
  output length. The total characters materialized across assignments is
  accumulated and compared against the expanded output length plus
  `SEP_MAX_ASSIGNMENT_COPY_CHARS`; pathological nested `${A:=${B:=...}}` forms
  fail with a catchable "assignment work is too complex" error instead of
  repeatedly copying overlapping chunk suffixes. Non-overlapping sequential
  assignments still materialize normally because their total copy work is
  bounded by the output length.
- `expand_vars` checks for `$` and `\` before canonicalizing the environment.
  When no expansion can occur it calls `_validate_environment`, which preserves
  all malformed-environment checks but skips deduplication, sorting, and value
  materialization, so plain text with a large list environment avoids the
  normalization cost while keeping the same validation semantics.
- Expansion error fragments are truncated to `SEP_MAX_ERROR_FRAGMENT` while
  being collected, and `_sep_fail` escapes newlines, carriage returns, tabs, and
  other control characters and bounds the final message. This prevents hostile
  expansion text from injecting log lines or producing oversized exception
  payloads.
- Existing behavior for values below the limits is unchanged: NUL rejection,
  empty-field preservation, lexical normalization, POSIX parameter-expansion
  operators, assignment scoping, and absolute-path detection all remain the
  same. No upstream source code, generated bindings, FFI, or placeholders were
  introduced.

## API preservation

No exported function or behavior was removed or renamed. The exported surface
is still `split_path`, `split_path_with`, `join_path`, `join_path_with`,
`normalize`, `expand_vars`, and `is_absolute`. Module constants were namespaced
(`SEP_DEFAULT_SEPARATOR`, `SEP_MAX_TEXT_LENGTH`, and so on) to remove the
import-time global-collision hazard; the original 26 tests pass without
modification.

## Tests

`tests/sys_env_path_test.rb` — 50 total, all passing.
`tests/sys_env_path_hardening_test.rbl` — 11 total, all passing.
`tests/sys_env_path_spec_test.rbl` — 17 total, all passing.

New Slice 3 tests:

- PATH boundary empties (`:a`, `a:`, `::a::`, `::::`) and an extended exact
  split/join round trip including tab, newline, and repeated-separator values.
- Multi-character, full-span (`"abc"` over `"abc"`), repeated, whitespace, and
  Unicode separators, including trailing-empty preservation and joined
  round trips.
- Additional malformed split/join arguments: booleans, list/number values,
  `nothing`, records, non-text separators, and non-text entries.
- `normalize` dot/dot-dot edges (`..`, `./..`, `a/../`, deep over-popping,
  absolute-root clamping, `...`, `..hidden`, `.. `, leading/trailing spaces)
  and non-separator preservation for Unicode, tabs, spaces, and backslashes.
- Extended idempotence and additional malformed `normalize` type rejection.
- `is_absolute` POSIX boundary spellings, tab/newline prefixes, Windows-like
  and URL-like values, fullwidth slash, and additional type rejection.
- Empty-word default/alternate operators (`:-`, `-`, `:+`, `+`) across set,
  empty, unset, numeric-zero, and whitespace values.
- Assignment (`:=`, `=`) and query (`:?`, `?`) set-versus-empty rules,
  including errors for empty/unset query operands and custom messages.
- Length expansion over ASCII, empty, missing, Unicode, numeric, and
  underscore-prefixed names.
- Escape matrix (`\$`, `\\`, `\{`, `\}`, unknown escapes, trailing backslash),
  literal dollar forms (`$$`, `$1`, `$?`, `$-`, `$#`), literal braces, and a
  doubled closing brace.
- Nested defaults, nested assignments, and escaped braces inside expansion
  words.
- Numeric record values (zero, negative, float), duplicate list entries
  (last wins), `=` inside values, empty values, and empty/nothing environments.
- Malformed environment matrix (booleans, numbers, text, non-text entries,
  missing/empty/invalid names, NUL names and values, invalid record values, and
  non-text namedtuple keys).
- Malformed expansion matrix (empty, invalid names, incomplete operators,
  unterminated nested forms, invalid length forms, and unsupported
  pattern-removal operators).
- Caller record/list non-mutation after assignment operators.
- Stress: 2,000-entry PATH round trip, 1,500-entry multi-character-separator
  round trip, 1,000-deep dot/dot-dot normalization, 2,000 substitutions,
  100 nested defaults, a 500-entry environment, a 4,096-character variable
  name, 200 escaped dollars, and 300 repeated malformed expansions.

Additional canonical `.rbl` boundary tests:

- Exact `SEP_MAX_TEXT_LENGTH` text splits successfully and is also accepted by
  `normalize` and `expand_vars` with deterministic result checks rather than
  wall-clock thresholds, while one character over the limit is rejected by
  `split_path`, `normalize`, `is_absolute`, and `expand_vars`.
- PATH lists with more than `SEP_MAX_PATH_ENTRIES` fields are rejected by both
  `split_path` and `split_path_with`; joined output at the exact text limit
  succeeds, while one character over is rejected by `join_path` and
  `join_path_with`.
- Environment lists over `SEP_MAX_ENVIRONMENT_ENTRIES` are rejected before lookup;
  exactly `SEP_MAX_ENVIRONMENT_ENTRIES` entries are accepted and resolve correctly.
- Exactly `SEP_MAX_PATH_ENTRIES` split fields are accepted, and a path with
  `SEP_MAX_PATH_ENTRIES` plus one slash-separated segment is rejected before
  segment allocation.
- Near-limit normalization (100,000 segments) and substitution (100,000
  `$NAME` forms) are accepted with deterministic result checks, proving the
  scans remain bounded on large accepted input without CI-sensitive wall-clock
  assertions.
- Excessive expansion syntax (800,000 characters of unclosed `${`) and
  over-limit substitutions (100,001 `$NAME` forms) are rejected promptly before
  quadratic scanning or unbounded stack growth.
- Assignment-overlay folding at `SEP_ENVIRONMENT_OVERLAY_LIMIT` preserves the base
  environment, earlier assignments, the assignment that crosses the fold, and
  empty assignments after the fold.
- Deterministic last-wins behavior for 200 duplicate list entries, mixed-key
  duplicates, `=` inside values, empty values, and zero-padded values.
- Underscore-prefixed, single-underscore, and digit-bearing variable names in
  record and list environments, plus rejection of names starting with a digit,
  `-`, or `.`.
- End-to-end expand, split, normalize, and join workflow over a PATH containing
  default values, empty fields, dot segments, and dot-dot segments.
- Generic host constants such as `DEFAULT_SEPARATOR` and `MAX_TEXT_LENGTH` can
  be declared before `import sys_env_path` without an "already declared"
  failure, proving the package constants are namespace-safe.
- A 1,000-level nested assignment with a literal prefix at every level is
  rejected by the assignment-copy budget instead of performing quadratic chunk
  copying; the test asserts the catchable error deterministically rather than
  relying on elapsed time.
- A malformed expansion containing an embedded newline plus a 1,000-character
  tail produces a bounded error message with the newline escaped and no raw
  control character, covering the log-injection path.

Additional canonical `.rbl` specification tests:

- Overlapping and full-span separators (`"aaaaa"` over `"aaa"`, `"abababa"`
  over `"aba"`, and similar) are scanned left to right without overlapping
  matches, and join/split round trips preserve empty fields around them.
- Environment values are inserted literally: values containing `$`, `${...}`,
  `$$`, and backslashes are not recursively expanded, including through default
  and alternate words.
- Escaped specials adjacent to expansions (`\${A}`, `\\${A}`, `\\\${A}`),
  nested assignment/alternate chains, and set-versus-empty query operators are
  covered, including error paths for unset/empty query operands.
- Unsupported shell substring and pattern operators (`:offset`, `#`, `%`,
  `/`, `^`, `,`, `@`, `!`, `[`, and `~` forms) are rejected as malformed.
- List environments preserve trailing and leading whitespace, `=` inside
  values, empty values, Unicode, and embedded newlines; malformed names
  (empty, missing `=`, leading digit/space, spaces, hyphen, dot, newline,
  non-ASCII, NUL) are rejected.
- Records accept reserved-word, underscore-prefixed, single-underscore, and
  digit-bearing names through namedtuples and reject invalid keys, list/bool/
  nothing/nested record values, while numeric values still convert to text.
- Dot-only, ellipsis, Unicode, and non-breaking-space normalization cases are
  preserved or collapsed exactly; 20,001 empty PATH fields round trip; 5,000
  duplicate list entries resolve last-wins.
- Separators, environment list entries, and expanded output over
  `SEP_MAX_TEXT_LENGTH` are rejected, while an environment value of exactly
  `SEP_MAX_TEXT_LENGTH` expands successfully.
- 300-deep nested defaults and 300 assignment overlays crossing the 256-entry
  fold boundary remain exact.
- 200-level genuinely nested assignments with a literal at each level produce
  exact outputs and exact `N0`, `N100`, and `N199` suffix values, exercising
  the bounded materialization path rather than only sequential assignment
  names.

## Verification

- `rb test tests/sys_env_path_test.rb`: 50/50 passing, exit 0.
- `rb test tests/sys_env_path_hardening_test.rbl`: 11/11 passing, exit 0.
- `rb test tests/sys_env_path_spec_test.rbl`: 17/17 passing, exit 0.
- `rb lint src/sys_env_path.rb`: exit 0.
- `rb lint tests/sys_env_path_test.rb`: exit 0.
- `rb lint tests/sys_env_path_hardening_test.rbl`: exit 0.
- `rb lint tests/sys_env_path_spec_test.rbl`: exit 0.
- `ops-core/verify.sh sys_env_path target-repo`: exit 0,
  `[PASS] Package 'sys_env_path' passed delta verification (3 test file(s)).`
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Semantics continue to follow POSIX.1-2017 pathname resolution and shell
parameter expansion plus the conventions used by Python `posixpath`
(PSF-2.0), Rust `path-clean` (MIT), Node `path` (MIT), and Go `path/filepath`
(BSD-3-Clause), as recorded in `rb.toml`. This remains an original pure
Redblue implementation with no copied upstream source and no FFI shims.
