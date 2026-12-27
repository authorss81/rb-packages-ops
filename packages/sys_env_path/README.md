# sys_env_path

Pure Redblue implementation of POSIX `PATH` list handling, lexical path
normalization, environment variable expansion, and absolute path detection.
The package uses only Redblue text, list, record, and collection primitives; it
contains no host FFI, compiler extensions, or external dependencies.

Concept id: `sys.posix.env_path`

## Installation and imports

The package exposes the module `sys_env_path`:

```redblue
import sys_env_path

set entries to sys_env_path.split_path("/usr/bin:/bin")
expect entries to be ["/usr/bin", "/bin"]
```

Redblue resolves the module through the package's `modules/sys_env_path.rb`
entry point, which points at the canonical implementation in
`src/sys_env_path.rb`.

## PATH list semantics

A POSIX `PATH` value is a colon-separated list. Empty fields are meaningful and
represent the current directory, so empty fields are preserved rather than
silently dropped:

```redblue
expect sys_env_path.split_path("") to be [""]
expect sys_env_path.split_path(":") to be ["", ""]
expect sys_env_path.split_path("/usr/bin::/bin:") to be ["/usr/bin", "", "/bin", ""]
```

`split_path` and `join_path` are exact inverses for every text value, including
values with leading, trailing, and repeated separators.

## API

### `split_path(value)`

Splits a `PATH`-style text value on `:` and returns a list of text entries.
Empty fields are preserved. `value` must be text without NUL bytes; any other
value raises a runtime error.

```redblue
expect sys_env_path.split_path("/usr/bin:/bin") to be ["/usr/bin", "/bin"]
```

### `split_path_with(value, separator)`

Same as `split_path`, but uses an explicit non-empty separator. This is useful
for non-POSIX path lists and for round-trip tests.

```redblue
expect sys_env_path.split_path_with("a|b||c", "|") to be ["a", "b", "", "c"]
```

### `join_path(entries)`

Joins a list of text entries with `:`. An empty list produces `""`. Empty
entries are preserved. Every entry must be text without NUL bytes; non-list
values, non-text entries, and NUL bytes raise a runtime error.

```redblue
expect sys_env_path.join_path(["/usr/bin", "/bin"]) to be "/usr/bin:/bin"
expect sys_env_path.join_path(["a", "", "b"]) to be "a::b"
expect sys_env_path.join_path([]) to be ""
```

### `join_path_with(entries, separator)`

Same as `join_path`, but uses an explicit non-empty separator.

```redblue
expect sys_env_path.join_path_with(["a", "b"], "|") to be "a|b"
```

### `normalize(path)`

Performs lexical POSIX pathname normalization:

- repeated `/` characters collapse to one;
- `.` components are removed;
- `..` components remove the previous ordinary component;
- `..` at an absolute root is ignored, so `/..` becomes `/`;
- leading `..` components in relative paths are preserved;
- trailing slashes are removed, except for the root path;
- the empty path and a path that reduces to no components become `.`.

```redblue
expect sys_env_path.normalize("") to be "."
expect sys_env_path.normalize("a//b/./c/../d/") to be "a/b/d"
expect sys_env_path.normalize("/a/b/../../c") to be "/c"
expect sys_env_path.normalize("a/../../b") to be "../b"
expect sys_env_path.normalize("/../../a") to be "/a"
```

Normalization is lexical only: it never touches the filesystem and never
resolves symbolic links. `path` must be text without NUL bytes.

### `expand_vars(value, environment)`

Expands POSIX-style environment references in text. `environment` may be a
record whose values are text or numbers, a list of `NAME=VALUE` text entries,
or `nothing` for an empty environment.

Supported forms:

| Form | Meaning |
| :--- | :--- |
| `$NAME` | Value of `NAME`, or `""` when unset. |
| `${NAME}` | Braced value of `NAME`. |
| `${NAME:-word}` | `word` when `NAME` is unset or empty. |
| `${NAME-word}` | `word` when `NAME` is unset. |
| `${NAME:+word}` | `word` when `NAME` is set and non-empty. |
| `${NAME+word}` | `word` when `NAME` is set, even if empty. |
| `${NAME:=word}` | Assign and return `word` when `NAME` is unset or empty. |
| `${NAME=word}` | Assign and return `word` when `NAME` is unset. |
| `${NAME:?word}` | Raise an error when `NAME` is unset or empty. |
| `${NAME?word}` | Raise an error when `NAME` is unset. |
| `${#NAME}` | Decimal length of the value of `NAME`. |
| `$$` | A literal `$`. |
| `\$`, `\\`, `\{`, `\}` | The escaped literal character. |

Default, alternate, and assignment words are themselves expanded, so nested
forms such as `${MISSING:-${HOME}/bin}` work. An unmatched `${` or a malformed
operator raises a runtime error. A `$` that is not followed by a valid variable
name, `{`, or `$` is preserved literally, so shell positional parameters such as
`$1` and prices such as `$5` are unchanged.

```redblue
set environment to {HOME: "/home/u", EMPTY: ""}
expect sys_env_path.expand_vars("${HOME}/bin", environment) to be "/home/u/bin"
expect sys_env_path.expand_vars("${MISSING:-fallback}", environment) to be "fallback"
expect sys_env_path.expand_vars("${EMPTY:+alt}", environment) to be ""
expect sys_env_path.expand_vars("${NEW:=value}-$NEW", environment) to be "value-value"
```

Assignment operators update only the local expansion environment for the
duration of the call; the caller's record or list is never mutated.

### `is_absolute(path)`

Answers `yes` when `path` starts with `/`, otherwise `no`. Empty text, relative
paths, dot paths, and paths with leading whitespace are not absolute.

```redblue
expect sys_env_path.is_absolute("/usr/bin") to be yes
expect sys_env_path.is_absolute("//server/share") to be yes
expect sys_env_path.is_absolute("usr/bin") to be no
expect sys_env_path.is_absolute("") to be no
```

`path` must be text without NUL bytes.

## Error behavior

Invalid types, NUL bytes, empty separators, non-text list entries, malformed
environment values, invalid variable names, unterminated expansions, and
malformed expansion operators raise a Redblue runtime error. Tests exercise
these cases with `try` / `catch`.

The package never mutates a caller's environment record or list. Assignment
operators update only the private expansion environment built for the current
`expand_vars` call.

POSIX pattern-removal operators such as `${NAME#word}`, `${NAME##word}`,
`${NAME%word}`, and `${NAME%%word}` are not part of this package's environment
path scope and are rejected as malformed expansions rather than silently
treated as literals.

## Hardening limits

To keep malformed or hostile inputs from causing unbounded work, the package
enforces explicit, catchable limits:

| Limit | Value | Applies to |
| :--- | :--- | :--- |
| `SEP_MAX_TEXT_LENGTH` | 8,388,608 characters | Path lists, paths, separators, path entries, environment keys and values |
| `SEP_MAX_ENVIRONMENT_ENTRIES` | 100,000 | Record and `NAME=VALUE` list environments |
| `SEP_MAX_PATH_ENTRIES` | 1,000,000 | Split results, joined entry lists, slash-separated normalization segments, and normalized components |
| `SEP_MAX_EXPANSION_OPERATIONS` | 100,000 | Expansion syntax events, variable substitutions, escapes, brace opens, and nested expansion frames |
| `SEP_MAX_ASSIGNMENT_COPY_CHARS` | 100,000 | Assignment-value characters materialized beyond the expanded output length |
| `SEP_MAX_ERROR_FRAGMENT` | 256 characters | Expansion and environment fragments embedded in error messages, after control-character escaping |

All constants use the `SEP_` package namespace so importing `sys_env_path` cannot
collide with generic host or consumer constants.

Inputs below the limits keep their complete POSIX behavior. Inputs above a
limit raise a package-prefixed runtime error instead of returning or continuing
with an unbounded result. Path normalization and variable expansion use linear
token and segment scans rather than per-character source slicing, so large
accepted inputs stay bounded. Expansion syntax is counted before tokenization,
and unmatched brace depth is bounded before stack state is allocated. Nested
assignment values are materialized against a bounded copy budget, so deeply
nested `${A:=${B:=...}}` forms cannot trigger quadratic string copying. Error
messages truncate and escape embedded input fragments to prevent log injection
and oversized exceptions. When expansion text contains no `$` or `\`, the
environment is validated without being deduplicated or sorted.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_env_path_test.rb
rb test tests/sys_env_path_hardening_test.rbl
rb test tests/sys_env_path_spec_test.rbl
```

The suite covers nominal PATH splitting and joining, round-trip invariants,
relative and absolute normalization, idempotence, POSIX parameter expansion
operators, list and record environments, malformed inputs, and stress cases
with large path lists, deep dot chains, and many substitutions.

The Slice 3 hardening coverage adds boundary-empty PATH fields, multi-character
and Unicode separators, dot and dot-dot edge cases, non-separator whitespace
preservation, empty-word default and alternate operators, set-versus-unset
query behavior, character-count length expansion for Unicode and numeric
values, escape and literal-dollar matrices, nested expansions, duplicate list
entries, `=` inside list values, malformed environments and expansions,
non-mutation guarantees, 2,000-entry round trips, 1,000-deep normalization
chains, 2,000 substitutions, 100 nested defaults, 500-entry environments,
4,096-character variable names, and bounded repeated malformed expansions.

The canonical `.rbl` hardening file also exercises the exact and over-limit
boundaries for text length, split entries, joined output, and environment
entries; accepted near-limit normalization and substitution scans with
deterministic outcome checks instead of wall-clock thresholds; early rejection
of excessive expansion syntax; assignment-overlay folding at the 256-entry fold
boundary; deterministic last-wins duplicate environment records;
underscore-prefixed and digit-bearing variable names; an end-to-end
expand/split/normalize/join PATH workflow; package-namespaced constant
composition; bounded materialization of deeply nested assignments; and
control-safe, length-bounded error fragments. It also verifies that the no-op
fast path still validates malformed environments.

The canonical `.rbl` specification file adds overlapping-separator scans,
literal insertion of environment values without re-expansion, escaped-special
and nested assignment chains, query-operator error paths, rejection of
unsupported shell substring and pattern operators, whitespace/Unicode/`=` list
values, reserved-word and underscore environment names, malformed record keys
and values, dot-only and non-breaking-space normalization cases, 20,001 empty
PATH fields, 5,000 duplicate list entries, separator and environment-value
resource limits, expanded-output limits, 300-deep nested defaults and
assignment folds, and exact suffix materialization across 200 nested
assignments.
