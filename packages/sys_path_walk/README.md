# sys_path_walk

Pure Redblue, deterministic POSIX path traversal and glob matching. The package
works only on path text supplied by the caller: it never reads the host file
system, never invokes another process, and never uses FFI.

Concept id: `sys.posix.path_walk`

## Installation and imports

The package exposes the module `sys_path_walk`. The package-local
`modules/sys_path_walk.rb` entry point resolves to `src/sys_path_walk.rb`, and
the repository `modules/sys_path_walk.rb` entry point is available for shared
imports.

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
```

For convenience the arguments may be reversed when exactly one argument looks
like a glob, so `glob_match("main.rb", "*.rb")` is accepted as well. If both
arguments look like globs, the pattern-first interpretation is tried first.

### `glob_to_regex(pattern)`

Converts a glob into an anchored regular-expression string accepted by the
`regex` module.

```redblue
expect sys_path_walk.glob_to_regex("src/**/*.rb") to be "^src/(?:.*/)?[^/]*\\.rb$"
```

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
unchanged. This keeps the function deterministic and host-independent.

### `filter_ext(entries, extensions)`

Keeps entries whose final extension matches. `extensions` may be a text value,
a comma-separated text value, or a list. Leading dots are stripped and matching
is case-insensitive. A multi-part extension such as `tar.gz` matches the full
suffix. The special extension `"*"` keeps every entry that has an extension.

The input order is preserved, and directories are not inspected.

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
or a list of globs. When only one optional argument is supplied and it looks
like a glob, it is treated as the pattern with an empty root.

```redblue
set entries to ["src/b.rb", "src/a.rb", "src/lib/z.rb", "README.md"]

expect sys_path_walk.walk_entries(entries, "src") to be ["a.rb", "b.rb", "lib/z.rb"]
expect sys_path_walk.walk_entries(entries, "src", "**/*.rb") to be ["a.rb", "b.rb", "lib/z.rb"]
expect sys_path_walk.walk_entries(entries, "*.rb") to be ["src/a.rb", "src/b.rb", "src/lib/z.rb"]
```

The second argument may also be an options record:

| Field | Default | Meaning |
| :--- | :--- | :--- |
| `root` | `""` | Root prefix to strip and scope the walk. |
| `pattern` / `glob` | nothing | One glob or a list of globs applied to the relative path. |
| `extensions` | nothing | Extension text or list used as an additional filter. |
| `recursive` | `yes` | When `no`, only entries directly under the root are kept. |
| `include_hidden` | `yes` | When `no`, any subject containing a dot-prefixed segment is skipped. |
| `relative` | `yes` | When `no`, return full normalized entry paths instead of root-relative paths. |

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

Malformed constructs are handled literally instead of producing an invalid
regular expression: an unmatched `[`, a brace group without a comma, and an
unmatched `{` all match their own text. Brace expansion is bounded so hostile
patterns terminate.

## Error behavior

Every public function raises a Redblue runtime error for non-text path or
pattern arguments. Path arguments containing a NUL character are rejected.
`filter_ext` rejects an empty extension string, and `walk_entries` rejects
non-list entry collections, non-text entries, invalid roots, invalid patterns
and invalid extension filters.

## Tests

```bash
rb test packages/sys_path_walk/tests/sys_path_walk_test.rb
```

The suite covers nominal behavior, malformed inputs, error paths, roots and
trailing separators, dot segments, extension variants, glob classes, ranges,
globstars, nested braces, escaped metacharacters, argument-order convenience,
and stress cases with large listings, deep paths and long patterns.
