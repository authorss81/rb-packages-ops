# sys_mime_guess

Pure Redblue file-extension to MIME lookup. The package is deterministic and
completely offline: it never reads the file system, opens a network connection,
starts a process, or uses FFI. All answers come from a built-in ordered table.

Concept id: `sys_sys_mime_guess`

## Import

```redblue
import sys_mime_guess as M
```

## API

### `from_extension(value)`

Returns the MIME type for an extension token. One or more leading dots are
optional, matching is case-insensitive, and dotted names are accepted so the
final registered suffix is used.

```redblue
expect M.from_extension("html") to be "text/html"
expect M.from_extension(".HTML") to be "text/html"
expect M.from_extension("report.final.PDF") to be "application/pdf"
expect M.from_extension("tar.gz") to be "application/gzip"
expect M.from_extension("not-a-real-extension") to be M.UNKNOWN_MIME
```

`from_extension` rejects path separators, query/fragment markers, control
bytes, trailing dots, and input longer than `MAX_EXTENSION_INPUT` (256
characters). Use `mime_by_path` for file names and paths.

### `mime_by_path(value)`

Returns the MIME type for a path or file name. Only the final component is
considered; both `/` and `\` are treated as separators. Query and fragment
text is removed before the final component is selected. Hidden files whose
name starts with a dot and has no further dot are unknown, as are trailing-dot
names and names without an extension.

```redblue
expect M.mime_by_path("archive.tar.gz") to be "application/gzip"
expect M.mime_by_path("/srv/site/index.HTML") to be "text/html"
expect M.mime_by_path("C:\\docs\\notes.MD") to be "text/markdown"
expect M.mime_by_path(".bashrc") to be M.UNKNOWN_MIME
expect M.mime_by_path("report.") to be M.UNKNOWN_MIME
```

Basenames longer than `MAX_BASENAME_LENGTH` (1024 characters) are rejected
without scanning candidate suffixes.

### `guess_mime(value)`

Convenience entry point. It first applies path semantics; when the input has no
separator and does not start with a dot, it also accepts a bare extension token
such as `"html"` or `"tar.gz"`. A dot-leading hidden name is never promoted to
an extension.

```redblue
expect M.guess_mime("html") to be "text/html"
expect M.guess_mime("photo.WEBP") to be "image/webp"
expect M.guess_mime(".bashrc") to be M.UNKNOWN_MIME
```

### `extension_of(value)`

Returns the lower-case final extension of a path, or `""` when there is no
usable extension. A compound name such as `archive.tar.gz` reports `"gz"`;
`mime_by_path` is the function that applies compound-suffix precedence.

```redblue
expect M.extension_of("archive.tar.gz") to be "gz"
expect M.extension_of("README") to be ""
expect M.extension_of(".bashrc") to be ""
expect M.extension_of("report.") to be ""
```

### `is_known_extension(value)`

Answers `yes` only when the extension has a table row. It uses the same
preprocessing as `from_extension`, but remains true for an extension whose
registered MIME type happens to be `application/octet-stream` (for example
`bin`).

```redblue
expect M.is_known_extension("png") to be yes
expect M.is_known_extension(".HTML") to be yes
expect M.is_known_extension("nope") to be no
```

### Bounds and unknown-result helpers

The current Redblue release exports module functions; named module constants
are internal. The public accessors are:

- `unknown_mime()` and `mime_unknown()` return `"application/octet-stream"`.
- `max_extension_length()` returns 64.
- `max_extension_input()` returns 256.
- `max_basename_length()` returns 1024.

```redblue
expect M.unknown_mime() to be "application/octet-stream"
expect M.max_extension_length() to be 64
```

## Precedence and ambiguity

1. `mime_by_path` tries candidate suffixes from longest to shortest. Thus
   `archive.tar.gz` uses the registered `tar.gz` row and returns
   `application/gzip`, not the plain `gz` row.
2. If two rows register the same extension, the first row in the table wins.
   Compound rows are listed before single-extension rows.
3. Unknown input returns `UNKNOWN_MIME`; no heuristic content sniffing or
   fallback guessing is performed.

## Security and robustness

- Path separators are handled only for locating the final path component.
- Percent-encoded text is never decoded. For example, `file%2Ehtml` has no
  literal dot and is unknown, and `%2F` is not treated as a separator.
- Control bytes, including NUL, CR, LF and DEL, make a lookup unknown.
- Extension input is bounded to 256 characters. A 10,000-character extension
  is rejected after a constant-time length check and never enlarges the table.
- The table is immutable for the lifetime of the module; lookups allocate no
  persistent state.

## Attribution

The registry and extension semantics are informed by the MIT-licensed
`mime_guess` and `mime` crates, jshttp/mime-types and mime-db (MIT), Python
`mimetypes` (PSF-2.0), Go `net/http/mime` (BSD-3-Clause), and the Ruby
`mime-types` gem (MIT). The implementation is original pure Redblue with no
upstream source code, C shim, or FFI.
