# sys_path_walk

Pure Redblue, deterministic POSIX path traversal and glob matching. The package
works only on path text supplied by the caller: it never reads the host file
system, never invokes another process, and never uses FFI.

Concept id: `sys.posix.path_walk`

## Installation and imports

The package exposes the module `sys_path_walk`. All package-local import
paths (`src/sys_path_walk.rbl`, `src/sys_path_walk.rb`,
`modules/sys_path_walk.rbl`, and `modules/sys_path_walk.rb`) are symlinks to
the single shipped implementation `src/sys_path_walk.rbl`, and the repository
`modules/sys_path_walk.rbl` entry point is available for shared imports.

```redblue
import sys_path_walk

expect sys_path_walk.basename("/usr/local/bin/") to be "bin"
```

## API

### `glob_match(pattern, text)`

Answers `yes` when `text` matches the shell glob `pattern`, otherwise `no`.
Matching is case-sensitive and covers the full text, not a prefix.

```redblue
expect sys_path_walk.glob_match("*.rb", "src/main.rb") to be yes
expect sys_path_walk.glob_match("src/*.rb", "src/lib/main.rb") to be no
expect sys_path_walk.glob_match("src/**/*.rb", "src/lib/main.rb") to be yes
expect sys_path_walk.glob_match("*.{rb,txt}", "README.txt") to be yes
expect sys_path_walk.glob_match("\\[id\\].rb", "[id].rb") to be yes
```

Matching is one-way and role-safe: the first argument is always the pattern
and the second is always the subject. `glob_match("main.rb", "*.rb")` is `no`,
because `main.rb` is treated as a literal pattern. Escape literal filename
metacharacters with `\` so paths such as `[id].rb` can be matched explicitly.

Wildcards match any Unicode scalar value, including newline characters. In a
pattern containing `/`, `*`, `?`, and positive or negated character classes
never match `/`; positive path-aware classes emit portable class members
(splitting ranges around `/`) so `src/[a/]b` cannot match `src//b`.

### `glob_to_regex(pattern)`

Converts a glob into a regular-expression string accepted by the bundled
`regex` module and the advertised external engines: RE2/Go `regexp`, Rust
`regex`, PCRE2, and Python 3.14+ `re`. The output uses RE2/Rust-regex-compatible
syntax (no look-around or backreferences); slash-only positive classes compile
to the explicit never-matching class `[^\s\S]`.

Every emitted expression is anchored with strict full-input boundaries `\A`
and `\z`, never `^` and `$`. `^`/`$` are not used because Python, JavaScript
and PCRE default modes can let `$` match before a trailing newline, which would
turn a path allow-list into a newline-suffix bypass. JavaScript `RegExp` and
Python older than 3.14 do not support `\z`; they are not advertised consumers
of this output. Use `glob_match` or adapt the anchors explicitly if matching in
those engines. The `\A...\z` contract is covered by the in-package regression
tests and by `tests/sys_path_walk_backtracking_consumer_test.py`, which runs
the emitted expressions through Python's backtracking `re` engine and Go's
RE2-compatible `regexp` engine.

```redblue
expect sys_path_walk.glob_to_regex("src/**/*.rb") to be "\\Asrc/(?:[\\s\\S]*/)?[^/]*\\.rb\\z"
expect sys_path_walk.glob_to_regex("[/]") to be "\\A[^\\s\\S]\\z"
```

Character classes are emitted with canonical escaping (`\]`, `\[`, `\-`,
`\^`, `\&`, `\~`, `\\`) so strict Rust-regex/PCRE2 consumers accept class
shapes such as `[]a]`, `[]-a]`, `[^]]`, `[!]-a]`, `[[a]` and `[[-a]`.

Because several overlapping unbounded wildcard quantifiers make backtracking
engines exponentially slow on adversarial subjects, `glob_to_regex` also
enforces a backtracking-safe wildcard layout: at most one unbounded `*` star
per slash-delimited segment, at most one cross-segment globstar per expanded
alternative, at most 8 total wildcard tokens, at most 8 wildcard-bearing brace
alternatives, and at most 524,288 output bytes. Path-mode segment wildcards emit
`[^/]*`, so stars in separate path segments cannot overlap; ordinary globs such
as `src/**/*.rb` and `src/*/*.rb` remain accepted, while ambiguous chains such as
`*a*a*a*a` or `**/a/**/b` are rejected. For a guaranteed linear-time engine
such as the bundled `regex` module, `glob_to_regex_linear(pattern)` offers the
wider historical limits of 1,024 wildcard tokens and 128 wildcard-bearing
alternatives with no segment-layout restriction. Prefer `glob_match` or
`walk_entries` whenever matching is performed inside the package; they execute
the package's own bounded NFA matcher and never invoke a regex engine.

### `glob_to_regex_linear(pattern)`

Compiles a glob to the same `\A...\z` anchored regex syntax as
`glob_to_regex`, but with the wider 1,024 wildcard-token and 128
wildcard-alternative limits and no backtracking-safe segment-layout
restriction. Only use this output with a linear-time regex engine such as the
bundled `regex` module or RE2; never pass it to a backtracking engine.

```redblue
expect sys_path_walk.glob_to_regex_linear("*.rb") to be "\\A[\\s\\S]*\\.rb\\z"
```

`glob_match` and `walk_entries` both use the same internal token/NFA matcher.
In patterns containing `/`, `**/` is an optional directory group that must end
at a slash boundary (or match zero directories), so `**/foo` matches `foo` and
`a/b/foo` but never `aXfoo`.

### `is_glob_pattern(pattern)`

Answers `yes` when the text contains unescaped glob syntax.

### `basename(path)`

Returns the final component of a path, ignoring trailing `/` characters.

```redblue
expect sys_path_walk.basename("/a/b/") to be "b"
expect sys_path_walk.basename("/") to be "/"
expect sys_path_walk.basename("") to be ""
expect sys_path_walk.basename(".") to be "."
```

### `dirname(path)`

Returns the normalized parent component. Empty text and paths without a
separator produce `"."`; a root path produces `"/"`.

```redblue
expect sys_path_walk.dirname("/a/b") to be "/a"
expect sys_path_walk.dirname("a//b") to be "a"
expect sys_path_walk.dirname("a") to be "."
```

### `normalize_path(path)`

Collapses repeated separators and `.` segments, resolves `..` segments, keeps
leading `..` segments for relative paths, and never walks above the root of an
absolute path. Empty text normalizes to `"."`.

```redblue
expect sys_path_walk.normalize_path("a//b/./c/..") to be "a/b"
expect sys_path_walk.normalize_path("/../a") to be "/a"
expect sys_path_walk.normalize_path("../a/../../b") to be "../../b"
```

### `relative_to(path, base)`

Returns the path of `path` relative to `base`, inserting `..` segments when
`path` is not a descendant. Both arguments are normalized first.

```redblue
expect sys_path_walk.relative_to("/a/b/c", "/a") to be "b/c"
expect sys_path_walk.relative_to("/a/b", "/a/c") to be "../b"
expect sys_path_walk.relative_to("/a/b", "/a/b") to be "."
expect sys_path_walk.relative_to("/a", "/a/b") to be ".."
```

When one path is absolute and the other is relative they cannot be compared
without an implicit working directory, so the normalized `path` is returned
unchanged. This keeps the function deterministic and host-independent. For
relative paths where `base` has more leading `..` segments than `path`,
resolving the difference would require host working-directory components, so
the call fails explicitly instead of returning a path that is not relative to
`base`; for example `relative_to("a", "../a")` raises a stable error.

### `filter_ext(entries, extensions)`

Keeps entries whose final extension matches. `extensions` may be a text value,
a comma-separated text value, or a list. Leading dots are stripped and matching
uses pinned ASCII-only case folding: only ASCII `A`-`Z` are folded to `a`-`z`
and all non-ASCII text is compared byte-for-byte, independent of host locale or
runtime Unicode case tables. A multi-part extension such as `tar.gz` matches the
full suffix. The special extension `"*"` keeps every entry that has an extension.
An empty extension list and an empty extension string are both rejected.
A single leading dot is part of the stem rather than an extension (`.rb` has no
extension, while `.hidden.rb` has extension `rb`); exact, multi-part suffix and
wildcard matching all follow that same rule.

The input order is preserved, and entries denoting directories are never
matched: this includes paths ending in `/` as well as paths whose normalized
final component is `.` or `..` (for example `src/dir.rb/.`). Directory entries
are not inspected. Entry lists
are capped at 4,096 entries, 65,536 bytes per entry, and 1,048,576 cumulative
bytes; extension lists and comma-separated text are capped at 1,024 entries
and 65,536 cumulative input bytes.

```redblue
set entries to ["a.rb", "b.txt", "c.RB", "d.tar.gz"]
expect sys_path_walk.filter_ext(entries, "rb") to be ["a.rb", "c.RB"]
expect sys_path_walk.filter_ext(entries, "rb,txt") to be ["a.rb", "b.txt", "c.RB"]
expect sys_path_walk.filter_ext(entries, "tar.gz") to be ["d.tar.gz"]
```

### `walk_entries(entries, root, pattern)`

Deterministically walks a caller-supplied listing of entry paths. The result is
normalized, deduplicated, lexicographically sorted, and contains paths relative
to `root` by default. The root entry itself is not returned.

The optional `pattern` is applied to the relative path. It may be a single glob
or a list of globs. A positional root is always a literal scope; pass patterns
only through the third `pattern` argument or the explicit `pattern`/`glob`
options. Positional roots containing glob metacharacters are rejected so an
intended pattern cannot silently broaden or change the scope. Use the `root`
option when a literal directory name contains metacharacters.

```redblue
set entries to ["src/b.rb", "src/a.rb", "src/lib/z.rb", "README.md"]

expect sys_path_walk.walk_entries(entries, "src") to be ["a.rb", "b.rb", "lib/z.rb"]
expect sys_path_walk.walk_entries(entries, "src", "**/*.rb") to be ["a.rb", "b.rb", "lib/z.rb"]
expect sys_path_walk.walk_entries(entries, {pattern: "*.rb"}) to be ["src/a.rb", "src/b.rb", "src/lib/z.rb"]
expect sys_path_walk.walk_entries(["a*b/c.rb"], {root: "a*b"}) to be ["c.rb"]
```

The second argument may also be an options record, and the same options record
may be passed as the third argument when the second is empty or `nothing`; a
non-empty positional root takes precedence over `options.root`. An explicit
root of `"."` or `"./"` still confines the walk to relative descendants and
rejects absolute or parent-traversal entries. A leading-parent root such as
`".."` or `"../.."` is likewise segment-aware: only descendants below that
root are included, and entries that climb past it (such as `"../.."` for root
`".."`) are excluded. When no root is supplied at all, absolute paths and
normalized paths with leading `..` segments are excluded so traversal results
always stay confined to relative descendants. Entries whose raw path ends in
`/` or whose final component is `.` or `..` are treated as directory entries:
they are normalized for output and deduplication but skipped by `extensions`
filters, consistently with `filter_ext`. Path helpers and walk roots accept at most
65,536 bytes. The options record supports:

| Field | Default | Meaning |
| :--- | :--- | :--- |
| `root` | `""` | Root prefix to strip and scope the walk. |
| `pattern` / `glob` | nothing | One glob or a list of globs applied to the relative path. |
| `extensions` | nothing | Extension text or list used as an additional filter. |
| `recursive` | `yes` | When `no`, only entries directly under the root are kept. Must be `yes` or `no`. |
| `include_hidden` | `yes` | When `no`, entries whose root-relative path contains a dot-prefixed segment are skipped. The explicitly selected root itself does not taint its visible descendants. Must be `yes` or `no`. |
| `relative` | `yes` | When `no`, return full normalized entry paths instead of root-relative paths. Must be `yes` or `no`. |

Unknown option keys, non-boolean values for `recursive`, `include_hidden` or
`relative`, and explicit `nothing` values for `root`, `pattern`, `glob` or
`extensions` are rejected instead of silently widening the walk. Patterns are
brace-expanded and compiled once per `walk_entries` call, retaining each
compiled matcher for matching, with bounded pattern-size, alternative,
expanded-byte, token and work budgets aggregated across all patterns in the
call (including validated alias options).

```redblue
set options to {root: "src", pattern: "**/*.rb", include_hidden: no}
expect sys_path_walk.walk_entries(entries, options) to be ["a.rb", "b.rb", "lib/z.rb"]
```

## Glob syntax

| Pattern | Meaning |
| :--- | :--- |
| `*` | Any run of characters. In a pattern containing `/`, a single `*` stays inside one path segment. |
| `?` | Exactly one character. In a pattern containing `/`, `?` does not match `/`. |
| `**` | Any run of characters including `/`. The form `**/` also matches zero directories. |
| `[abc]` | One character from the set. Ranges such as `[a-z]` are supported. |
| `[!abc]`, `[^abc]` | One character outside the set. |
| `{a,b}` | One of the comma-separated alternatives. Braces may nest. |
| `\*`, `\?`, `\[` | Escaped literal metacharacter. A backslash escapes the next character. |

A pattern with no `/` is treated as a basename pattern, so `*.rb` matches both
`main.rb` and `src/main.rb`. A pattern containing `/` is path aware, so
`src/*.rb` does not cross into `src/lib/main.rb`; use `src/**/*.rb` for that.
Path awareness is decided from the original pattern before brace expansion, so
every alternative of `{src/*.rb,*}` follows the same slash policy. Positive
path-aware character classes exclude `/` by emitting portable POSIX/PCRE/RE2
class members (splitting ranges around `/`) rather than non-portable class
subtraction syntax such as `--`.

Malformed constructs are handled literally instead of producing an invalid
regular expression: an unmatched `[`, a brace group without a comma, and an
unmatched `{` all match their own text. Patterns are limited to 8,192 bytes,
brace expansion is bounded to 10,000 generated alternatives and 262,144
expanded bytes with a total work budget, and compiled regex output is capped at
524,288 bytes. Exceeding any limit raises a deterministic error instead of
returning a partially expanded match. Brace and character-class parsing is
linear and bounded, repeated stars collapse to one wildcard, and wildcards
compile to character-class forms that are linear-time in the supported regex
engine. `glob_to_regex` outputs `\A...\z` anchors and enforces the
backtracking-safe wildcard layout; adversarial multi-wildcard chains are
rejected for general export and are only available through
`glob_to_regex_linear`, which must only be fed to a linear-time engine such as
the bundled `regex` module or RE2, never to a backtracking engine.
`glob_match` and `walk_entries` execute the package's own bounded NFA matcher.

## Error behavior

Malformed inputs raise a Redblue `RuntimeError` whose message begins with
`sys_path_walk: ` and names the rejected field (for example
`sys_path_walk: path must be text`). Every public function raises for non-text
path or pattern arguments, and path arguments containing a NUL character are
rejected. Character-length caps are checked before any full-input NUL scan so
an oversized hostile payload is rejected without an unbounded scan; the UTF-8
byte-length check follows the NUL scan. Path helpers reject paths longer than 65,536 bytes. `filter_ext`
rejects an empty extension string or list and enforces entry-count, per-entry
and cumulative-byte input budgets, and
`walk_entries` rejects non-list entry collections, non-text entries, invalid
roots, metacharacter-ambiguous positional roots, invalid patterns, invalid
extension filters, explicit `nothing` scope/filter options, unknown option keys
and non-boolean option values. An empty pattern list (`[]`) is rejected rather
than silently matching nothing. Subjects and entry paths are capped at 65,536
bytes, and `glob_match` and `walk_entries` share a bounded NFA work budget
(including work accumulated across all entries of a single `walk_entries` call).
Empty alternatives, empty token lists, and empty pattern-list entries are
charged fixed work before any length shortcut so they cannot amplify matching
for free. `walk_entries` precomputes root and entry metadata once and enforces
a global byte-aware path-scoping work budget, while `filter_ext` and
`walk_entries` enforce a global extension-matching work budget across entries
and precomputed extension descriptors. Regex engine failures propagate rather
than being silently reported as a non-match.

## Tests

```bash
rb test packages/sys_path_walk/tests/sys_path_walk_test.rb
```

The suite covers nominal behavior, malformed inputs, error paths, roots and
trailing separators, dot segments, extension variants, glob classes, ranges,
globstars, nested braces, escaped metacharacters, role-safe one-way matching,
leading-parent root containment, bounded subject/work budgets, deterministic ASCII-only extension case folding (including Turkish-I, sharp-s and Kelvin-sign vectors), adversarial
globstar/regex-hosting cases, and stress cases with large listings, deep paths
and long patterns. `src/sys_path_walk.rb`, `modules/sys_path_walk.rbl` and
`modules/sys_path_walk.rb` are symlinks to the single shipped implementation
`src/sys_path_walk.rbl` so every entry point stays byte-identical and cannot
drift. A module-entrypoint regression test imports `sys_path_walk` and checks
the hardened one-way matching, strict option validation, positional-root
metacharacter rejection, and deterministic brace-expansion budget errors. The
external consumer contract suite
`tests/sys_path_walk_backtracking_consumer_test.py` verifies the emitted
`\A...\z` anchors, trailing-newline rejection, and bounded adversarial
matching against Python 3.14+ `re` (a real backtracking engine) and Go
`regexp`/RE2 when Go is installed.
