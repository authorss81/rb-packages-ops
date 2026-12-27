# sys_glob_match

Pure Redblue glob pattern compiler and matcher. The package supports shell
wildcards, character classes, path aware matching, globstars, brace
alternatives, and literal escaping. It uses only Redblue code and the standard
`regex` module; there is no host FFI, external process, or third-party runtime
dependency.

Concept id: `sys_sys_glob_match`

## Installation and imports

The package exposes the module `sys_glob_match`.

```redblue
import sys_glob_match

expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
```

## Pattern syntax

| Pattern | Meaning |
| :--- | :--- |
| `*` | Any run of characters. In path mode a single `*` stays inside one path segment. |
| `?` | Exactly one character. In path mode `?` does not match `/`. |
| `**` | Any run of characters including `/`. The form `**/` also matches zero directories. |
| `[abc]` | One character from the set. Ranges such as `[a-z]` are supported. In path mode positive classes and ranges exclude `/`. |
| `[!abc]`, `[^abc]` | One character outside the set. |
| `[[:alpha:]]` | A POSIX named class such as `alpha`, `alnum`, `digit`, `space`, `word`, or `xdigit`. Multiple classes may be combined in one bracket expression. |
| `{a,b}` | One of the comma-separated alternatives. Braces may nest. |
| `\*`, `\?`, `\[` | Escaped literal metacharacter. A backslash escapes the next character. |

Balanced brace groups with zero or one comma-free alternative are normalised:
`{}` matches the empty string and `{a}` matches `a`. Escaped commas do not split
alternatives, so `{a\,b}` matches the literal text `a,b`. Brace expansion runs
before bracket parsing, so braces inside a bracket expression are expanded first;
`[{a,b}]` becomes the alternatives `[a]` and `[b]`. Escape a brace with a
backslash to keep it as a literal bracket member.

In the default APIs, a pattern with no `/` is treated as a basename pattern,
so `*.rb` matches both `main.rb` and `src/main.rb`. A pattern containing `/` is
path aware, so `src/*.rb` does not cross into `src/lib/main.rb`; use
`src/**/*.rb` for that. Path mode is derived once from the whole pattern, so
every brace alternative shares the same separator policy. The `alternatives`
field on a compiled record contains raw brace-expanded pattern text for
inspection. Re-matching one of those texts derives path mode from that text
alone, so an alternative without a `/` can behave differently from the compiled
record when the original pattern is path aware (for example `{a/b,c*}`). Use
the compiled record, not its raw alternatives, for authoritative matching.

The explicit separator-safe APIs — `glob_compile_path`, `glob_to_regex_path`,
`glob_is_match_path`, and `glob_match_list_path` — force path mode even when the
pattern has no `/`, so `glob_is_match_path("*.rb", "src/main.rb")` is `no`. All
positive character classes, POSIX classes, and class ranges exclude `/` in path
mode, so `[a/]`, `[/]`, `[[:punct:]]`, and ranges crossing `/` such as `[.-0]`
never consume a separator. In path-safe mode patterns must be relative and must
not contain empty interior segments, `.` or `..` segments (including escaped
dot segments, escaped slashes `\/` treated as segment separators, and brace
expansions that produce them); otherwise a catchable runtime error is raised.
Windows-style rooted paths (leading `\`), UNC paths, and drive-prefixed paths
such as `C:/x` or `C:relative` are also rejected as unsafe patterns. Subjects
containing absolute paths, Windows rooted or drive-prefixed paths, empty
interior segments, `.` or `..` segments return `no`, including when passed
through a path-safe compiled record. A single trailing `/` and dotfiles longer
than `.` / `..` are ordinary path text. Path-safe mode is a matching-policy
helper, not a filesystem containment check; callers still validate opened
paths.

Dotfiles are not special. `*`, `?`, and path-aware `*` match a leading `.`, so
`*.rb` matches `.hidden.rb` and `src/*` matches `src/.env`. Callers that want
shell-like hidden-file exclusion must filter those names themselves.

Default path awareness is matching semantics only. The default APIs do not
normalize or canonicalize `.`, `..`, absolute paths, symlinks, or duplicate
separators, and they do not reject traversal patterns. For example, the default
`glob_is_match("src/*", "src/..")` and
`glob_is_match("src/**", "src/../../etc/passwd")` both return `yes`. Callers
that use default-API matches as filesystem paths must apply their own traversal
and containment policy, or use the explicit path-safe APIs above.

Malformed bracket expressions are treated as literal text instead of raising or
producing an invalid regular expression. If a pattern contains an unclosed
brace, all brace syntax in that pattern is treated literally; unescaped `*`,
`?`, and `[` still act as glob syntax. Unknown POSIX class names such as
`[[:bogus:]]` fall back to a valid class built from the literal bracket members
rather than reaching the regex engine as an invalid construct. A trailing
backslash matches a literal backslash. Brace expansion is capped at 10000
alternatives, 50000 expansion steps, 16 MiB of estimated expanded text, 2048
sequence nodes, and 2200000 units of expansion work, where work counts
characters combined while building brace cross-products.

All text inputs are validated as well-formed UTF-8 byte sequences and must not
contain NUL. Pattern text, subject text, and list items are limited to 65536
bytes each, and a generated regular expression is limited to 262144 bytes.
Inputs whose character count already exceeds their byte cap are rejected before
the NUL, UTF-8, or byte-copy scans run.

List calls are additionally capped at 4096 items, 1024 patterns, 1048576
aggregate item bytes, and 100000 pattern/item pairs, with a cumulative list
match-work budget of 1000000 units. Matching also has a work budget:
`(1 + wildcard star count + brace alternation count) * subject bytes` must not
exceed 1000000, and a single branch with many sequential unbounded wildcards
(the usual repeated-globstar backtracking shape) is rejected as the subject
grows. Regex size, encoding, NUL, input size, list cap, and match work
violations raise a catchable runtime error before the regex engine is invoked.
Patterns and subjects that would exceed an expansion or match budget are
rejected before expensive work is materialised.

## API

### `glob_compile(pattern)`

Compiles a glob pattern into a reusable record with these fields:

- `pattern`: the original pattern text.
- `regex`: the anchored regular expression used by the matcher.
- `path_mode`: `yes` when the pattern contains `/` or safe mode is active,
  otherwise `no`.
- `path_safe`: `yes` for `glob_compile_path`, otherwise `no`.
- `alternatives`: the brace-expanded pattern texts.

```redblue
set matcher to sys_glob_match.glob_compile("src/*.{rb,txt}")
expect matcher.regex to be "^src/[^/]*\\.(?:rb|txt)$"
expect sys_glob_match.glob_is_match(matcher, "src/main.rb") to be yes
```

Compiled records must contain a `pattern` field. Raw regex-only records are
rejected, and a supplied `regex` field must exactly equal the regex recomputed
from `pattern`. Passing a valid compiled record back to `glob_compile`
normalizes the record and recomputes its fields from `pattern`. A path-safe
record retains `path_safe: yes` when passed through default APIs, so its
stricter matching policy cannot be lost accidentally.

### `glob_compile_path(pattern)`, `glob_to_regex_path(pattern)`

Separator-safe equivalents of `glob_compile` and `glob_to_regex`. They force
path mode, store `path_safe: yes` on compiled records, validate the pattern as
relative without empty interior segments or `.`/`..` segments, and exclude `/`
from all wildcard and positive character-class matches. Passing a record to
either path function promotes it to path-safe mode.

```redblue
set matcher to sys_glob_match.glob_compile_path("*.rb")
expect matcher.path_mode to be yes
expect matcher.path_safe to be yes
expect sys_glob_match.glob_is_match(matcher, "src/main.rb") to be no
expect sys_glob_match.glob_is_match_path("*.rb", "src/main.rb") to be no
```

For security, every call that accepts a record carrying a `regex` validates it
by recomputing the expected regex from `pattern`. This prevents tampered records
from bypassing anchoring or path rules, but it also means an attacker-supplied
record costs a full compile per match. Applications that use records as a cache
should compile trusted patterns themselves and avoid accepting records from
untrusted callers.

### `glob_is_match(pattern, text)`

Answers `yes` when `text` matches `pattern`, otherwise `no`. Arguments are
always interpreted in canonical order: pattern first, text second. Either
argument may be a record returned by `glob_compile`; when a record is present
the other argument is the subject text.

```redblue
expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
expect sys_glob_match.glob_is_match("file?.txt", "file1.txt") to be yes
expect sys_glob_match.glob_is_match("src/**/*.rb", "src/lib/main.rb") to be yes
expect sys_glob_match.glob_is_match("src/*.rb", "src/lib/main.rb") to be no
expect sys_glob_match.glob_is_match("[!a-z]*.txt", "report.txt") to be no
```

There is no subject-as-pattern reversal. `glob_is_match("main.rb", "*.rb")`
asks whether the text `main.rb` matches the pattern `"*.rb"` and therefore
answers `no`.

Both text arguments are validated. Non-text arguments, oversized input,
malformed UTF-8, and text containing a NUL character raise a catchable runtime
error.

### `glob_is_match_path(pattern, text)`

Separator-safe matching: behaves like `glob_is_match` with path-safe mode
forced. Unsafe patterns raise a catchable runtime error. Unsafe subjects
(absolute paths, empty interior segments, `.` or `..` segments) return `no`.
Passing a compiled record preserves or promotes path-safe validation.

```redblue
expect sys_glob_match.glob_is_match_path("*.rb", "main.rb") to be yes
expect sys_glob_match.glob_is_match_path("*.rb", "src/main.rb") to be no
expect sys_glob_match.glob_is_match_path("src/**", "src/../etc/passwd") to be no
```

### `glob_match_list(pattern, items)`

Returns a new list containing the items that match `pattern`, preserving input
order and duplicates.

```redblue
set names to ["main.rb", "main.txt", "lib/util.rb", "README.md"]
expect sys_glob_match.glob_match_list("*.rb", names) to be ["main.rb", "lib/util.rb"]
expect sys_glob_match.glob_match_list("lib/*.rb", names) to be ["lib/util.rb"]
```

`pattern` may be a single pattern, a compiled record, or a list of patterns. A
list of patterns matches an item when any pattern matches. The arguments may
also be reversed when the first argument is the item list and the second is a
single pattern or compiled record.

That reversal makes one shape ambiguous: when the first argument is a list and
the second is bare text, the first argument is always treated as the item list.
To match one value against a list of patterns, pass the value as a one-item list
as the first argument, for example `glob_match_list(["a.rb"], "*.rb")`.

`items` must be a list of text values. Non-list items, non-text entries,
oversized values, malformed UTF-8, and NUL characters raise a catchable runtime
error.

### `glob_match_list_path(pattern, items)`

Separator-safe equivalent of `glob_match_list`. It supports the same single
pattern, record, pattern-list, and list-first shapes as `glob_match_list`, but
forces path-safe mode for every pattern and validates every item with the
path-safe subject policy. Unsafe patterns raise and unsafe subjects are simply
not matched.

```redblue
expect sys_glob_match.glob_match_list_path("*.rb", ["a.rb", "src/b.rb"]) to be ["a.rb"]
expect sys_glob_match.glob_match_list_path("**", [".", "a", "a/../b"]) to be ["a"]
```

### `glob_escape(text)`

Escapes `\`, `*`, `?`, `[`, `]`, `{`, and `}` with backslashes so the result can
be used as a glob pattern that matches `text` literally.

```redblue
expect sys_glob_match.glob_escape("*.rb") to be "\\*.rb"
set literal to "some/path?/**file**{}.txt"
expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), literal) to be yes
```

The argument must be text and obey the same UTF-8, NUL, and size validation.
The escaped output is also limited to 65536 bytes; input whose escaped form
would exceed that limit raises a catchable runtime error instead of producing
an oversized pattern. Non-text values and invalid text raise a catchable runtime
error.

### Additional helpers

`glob_to_regex(pattern)` returns the anchored regular expression text directly.
It accepts a pattern text or a compiled record. `glob_to_regex_path(pattern)` is
the forced path-safe variant.

`glob_is_pattern(pattern)` answers `yes` when the text contains unescaped glob
syntax that the matcher will actually apply, otherwise `no`. For a compiled
record it inspects the record's `pattern` field.

The detector follows matcher semantics. `*` and `?` always count as glob
syntax. `[` counts only when it starts a valid, closed bracket expression with
at least one member and no malformed POSIX class name; malformed or unclosed
classes such as `[`, `[abc`, `[]`, and `[[:bogus:]]` are literal text and do not
count (a later `*` or `?` still does). A balanced brace group counts as brace
syntax even when it has zero or one alternative, so `{}`, `{a}`, `{a\,b}`, and
`{a{b,c}}` are patterns. If the pattern contains any unclosed brace, all braces
are treated literally and only valid `*`, `?`, and class syntax count. Escaped
characters never count. This agrees with `glob_escape`, which escapes `{` and
`}` so that escaped literals are not reported as patterns.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_glob_match_test.rb
rb test tests/sys_glob_match_test.rbl
rb test tests/sys_glob_match_slice3_test.rbl
rb test tests/sys_glob_match_slice3_extra_test.rbl
rb test tests/sys_glob_match_slice3_hardening_test.rbl
rb test tests/sys_glob_match_slice3_hardening2_test.rbl
rb test tests/sys_glob_match_slice3_hardening3_test.rbl
rb test tests/sys_glob_match_slice3_hardening4_test.rbl
rb test tests/sys_glob_match_slice3_hardening5_test.rbl
rb test tests/sys_glob_match_slice3_hardening6_test.rbl
rb test tests/sys_glob_match_slice3_hardening7_test.rbl
rb test tests/sys_glob_match_slice3_hardening9_test.rbl
rb test tests/sys_glob_match_slice3_hardening10_test.rbl
rb test tests/sys_glob_match_slice3_hardening11_test.rbl
rb test tests/sys_glob_match_slice3_hardening12_test.rbl
rb test tests/sys_glob_match_slice3_hardening13_test.rbl
rb test tests/sys_glob_match_slice3_hardening14_test.rbl
rb test tests/sys_glob_match_slice3_hardening15_test.rbl
rb test tests/sys_glob_match_slice3_hardening16_test.rbl
rb test tests/sys_glob_match_slice3_hardening17_test.rbl
```

The original suite covers wildcards, embedded newlines, path separators,
globstars, character classes, POSIX named classes, reversed ranges, escaped
metacharacters, brace alternatives, empty and single-part brace groups,
unbalanced braces, brace pattern detection consistency, canonical argument
order, compiled record validation, raw-regex rejection, path mode across brace
alternatives, traversal documentation, dotfile behaviour, list filtering,
escaping round trips, malformed patterns, alternative/step/byte/work expansion
limits, Unicode, control characters, failure paths, and stress cases.

The Slice 3 canonical `.rbl` suite adds deterministic property fuzzing over
escaped literals and brace-alternative unions, an exhaustive four-member
character-class matrix, exact 10000-alternative and 2048-sequence-node budget
boundaries, astral/combining Unicode, control-character patterns, path-mode
separator boundaries, malformed argument and record matrices, list-shape
semantics, pattern-detection consistency, large pattern-list stress, and stable
anchored regex vectors. The follow-up `.rbl` suite additionally pins literal
anchoring around LF/CR, the complete POSIX named-class matrix, linear handling
of long malformed no-brace patterns, and globstar zero-directory semantics for
fallback brace alternatives.

The hardening `.rbl` suites add malformed argument and record matrices, error
paths, empty and single-part brace forms, unknown POSIX fallback, exact NUL
rejection across every public entry point, and both-record argument handling.
The newest suite pins escaped and mixed star runs, escaped backslashes beside
brace groups, nested empty/stray brace alternatives, class range endpoints,
records without a `regex` field, an exact 50000-step expansion boundary, and a
`glob_escape` round trip covering every non-NUL ASCII byte.

The round-6 hardening suite pins direct-compiler behavior across single-wildcard
group boundaries, globstar transitions before and after brace groups, regex
punctuation in plain alternatives, escaped comma and brace delimiters, class
bodies containing glob and regex punctuation, whole-pattern path mode across
slash-bearing alternatives, and list argument validation before pattern
compilation.

The round-7 hardening suite adds brace-before-bracket expansion precedence,
adjacent and stray bracket boundaries, negated POSIX classes over Unicode and
path separators, escaped separators, idempotent record normalization, list
validation ordering, record error paths, line endings inside classes and brace
alternatives, the raw-alternatives path-mode boundary, and stress cases with
1024 plain alternatives and 256 class-bearing alternatives.

The `hardening6` suite pins empty pattern and brace/list forms, trailing
backslash consistency, reversed and mixed pattern-list shapes, path-mode
separator semantics, large literal stability, and compiled-record mismatch
error paths.

The `hardening7` suite fixes a star/brace boundary in the direct compiler: a
single `*` next to an empty brace alternative could become a globstar when the
expanded text rejoined adjacent wildcards, so `a*{,}*/b` now matches `ab` with
zero directories just like its recorded `a**/b` alternative. It also pins
literal brace tails and escaped closing braces, bracket delimiter edges,
escaped separators, repeated globstars, multi-group star bridges, list-shape
error paths, and empty list filtering.

The round-10 hardening suite (`hardening9`) adds globstar/empty-brace path
interactions such as `a**{,}/b`, `{a,}**/b`, `a{}/**` and `{a/**,b}/*`;
left-to-right character-class range parsing for `[a-c-e]`, `[--a]` and
`[a--c]`; the six-character POSIX name boundary with unknown-name fallback;
positive and negated slash-bearing classes in path mode; real-world hidden-file
and globstar path shapes; and builder-style record normalization with stale
metadata, NUL-bearing regex fields, and duplicate mixed pattern lists.

The round-11 hardening suite (`hardening10`) adds collating/equivalence-style
bracket fallbacks, nested and leading-`]` bracket forms, escaped class
delimiters, escaped and reversed hyphen/Unicode range endpoints, POSIX classes
adjacent to hyphens, duplicate-separator globstar anchoring, brace-before-class
precedence on path patterns, a 120-round path-mode brace direct-versus-record
property check, and extra record/NUL error paths including nil metadata fields.

The canonical `sys_glob_match_test.rbl` suite adds a round-9 acceptance pass:
nominal wildcard/class/globstar/brace behavior, star merges through empty brace
groups, escaped stars that must stay literal, the exact 8192/16384 expansion
boundary, bracket and POSIX delimiter edges, malformed argument/record/NUL
rejection, list order and pattern lists, a deterministic direct-versus-union
property check, escaped-literal stress with a 500-item filter, and path-mode
duplicate-separator, rooted-globstar and traversal-documentation cases.

The follow-up hardening suites add deep nested brace expansion, escaped
separators and class-negation boundaries, brace/class precedence, and record
metadata validation. The security review follow-up suites (`hardening13` and `hardening14`) pin
the explicit path-safe APIs, forced path mode for slashless patterns, positive
class slash and range exclusion (including POSIX classes), path-safe traversal
and dot-segment rejection for patterns and subjects, UTF-8 boundary handling,
long fallback brace compilation with chunked joining, and byte, regex-size and
match-work budget rejection for adversarial inputs.


The hardening round-17 suite pins stale path metadata normalization, escaped
literal brace groups, trailing-slash path policy, zero-directory globstars,
brace-produced traversal and empty-segment rejection across all path-safe entry
points, safe-record filtering in list calls, and mixed metacharacter escaping.
