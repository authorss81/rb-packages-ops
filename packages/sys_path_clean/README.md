# sys_path_clean

Pure Redblue lexical path normalization. `sys_path_clean` resolves `.`, `..`,
and repeated separators without calling `stat`, reading symlinks, or touching
the filesystem. Symlink-looking components are ordinary text and are never
dereferenced.

## API

```redblue
import sys_path_clean as P

P.clean_path(path)
P.clean_path(path, {windows: yes})
P.clean_path_safe(path, options)
P.is_absolute(path, options)
P.split_path(path, options)
P.path_components(path, options)
P.join_paths(parts, options)
```

### `clean_path(path, options)`

Returns a lexically cleaned path. The default is POSIX with `/` separators.

- `""` becomes `"."`.
- `"."`, `"./"`, and equivalent dot-only relative forms become `"."`.
- `".."`, `"../"`, and `"../.."` preserve their leading parent components.
- `"..."` is an ordinary filename, not a parent component.
- Duplicate and trailing separators collapse. `"a//b///"` becomes `"a/b"`.
- An absolute path can never escape its root: `"/a/../.."` becomes `"/"`.
- `"a/./b/../../c/"` becomes `"c"`.
- No filesystem lookup is performed. `"link/../target"` becomes `"target"`
  even when `link` would be a symlink on a real filesystem.

Options:

- `nothing` or `no`: POSIX mode.
- `yes`, `"windows"`, or `"win32"`: Windows mode using both `/` and `\`.
- `"posix"` or `"unix"`: POSIX mode.
- `{windows: yes, separator: "/"}`: Windows parsing with `/` in the output.
- `{separator: "\\"}`: enables Windows parsing and selects `\` output.

Windows mode recognizes drive-relative (`C:foo`), drive-absolute (`C:\foo`),
rooted (`\foo`), and UNC (`\\server\share`) paths. The drive letter and the
first two UNC components are protected from parent-component escapes.

### `clean_path_safe(path, options)`

Returns a record instead of raising:

```redblue
{ok: yes, value: "a/b", error: nothing}
{ok: no, value: nothing, error: {code: "clean_failed", message: "..."}}
```

### `is_absolute(path, options)`

Returns `yes` for POSIX paths beginning with `/`, and in Windows mode for
drive-absolute, rooted, and UNC paths. Drive-relative paths such as `C:foo` are
not absolute.

### `split_path(path, options)`

Returns lexical components, dropping empty components created by repeated or
trailing separators. `.` and `..` components are preserved and the root itself
is not included. Use `is_absolute` to test for a root.

```redblue
P.split_path("/a//b/./")  // ["a", "b", "."]
P.split_path("a/b/")      // ["a", "b"]
P.split_path("")          // []
```

### `path_components(path, options)`

Returns the resolved non-root components from the same lexical cleaning used by
`clean_path`. Leading relative parent components are retained.

```redblue
P.path_components("a/./b/../c")  // ["a", "c"]
P.path_components("a/../../b")   // ["..", "b"]
P.path_components("/a/../..")    // []
```

### `join_paths(parts, options)`

Joins a list of text parts with the selected separator and cleans the result.
An empty list returns `""`. Empty entries do not add separators.

```redblue
P.join_paths(["a", "b"])        // "a/b"
P.join_paths(["/a", "b"])       // "/a/b"
P.join_paths(["a", ".."])       // "."
P.join_paths([])                // ""
```

## Errors and limits

Errors are raised through Redblue's catchable assertion path with stable
`[code]` prefixes: `invalid_type`, `invalid_option`, `nul_byte`, `text_limit`,
`component_limit`, and `dotdot_limit`.

- NUL bytes are rejected before any normalization.
- Text is limited to 8,388,608 characters.
- A path is limited to 1,000,000 components.
- Parent components are limited to 100,000 per call.

## Attribution

Semantics are informed by POSIX.1-2017 pathname rules, Python `posixpath`
(PSF-2.0), the Rust `path-clean` crate (MIT), Node.js `path` (MIT), and Go
`path/filepath` (BSD-3-Clause). The implementation is original pure Redblue and
uses no upstream source code, FFI, or external processes.
