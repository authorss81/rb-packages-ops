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

Returns the MIME type for an extension token. Matching is case-insensitive,
and dotted names are accepted so the final registered suffix is used. A
leading dot denotes a hidden filename and fails closed, matching the path
helpers, so `.env`, `.secret.txt` and `.config.json` never resolve here.

```redblue
expect M.from_extension("html") to be "text/html"
expect M.from_extension("HTML") to be "text/html"
expect M.from_extension("report.final.PDF") to be "application/pdf"
expect M.from_extension("tar.gz") to be "application/gzip"
expect M.from_extension(".HTML") to be M.UNKNOWN_MIME
expect M.from_extension(".secret.txt") to be M.UNKNOWN_MIME
expect M.from_extension("not-a-real-extension") to be M.UNKNOWN_MIME
```

`from_extension` rejects leading-dot hidden names, path separators,
query/fragment markers, control bytes, trailing dots, and input longer than
`MAX_EXTENSION_INPUT` (256 UTF-8 bytes). Only ASCII spaces (U+0020) at the two
ends are ignored; Unicode whitespace and C1 control characters such as U+0085
NEL, U+00A0 NBSP, U+2028 and U+3000 are rejected outright. Malformed dot runs
(`..html`, `file..html`, `file...tar.gz`) also fail closed. Use
`mime_by_path` for file names and paths.

### `mime_by_path(value)`

Returns the MIME type for a filesystem path or file name. Only the final
component is considered; both `/` and `\` are treated as separators. Paths are
canonicalized by dropping `.` segments and resolving `..` by popping the
previous segment; a `..` that would escape above the path root fails closed.
Because a filesystem name may itself contain `?`, `#` or edge spaces, those
forms fail closed rather than being stripped or trimmed. Absolute Windows
drive paths such as `C:\docs\notes.MD` work, while drive-relative forms such
as `C:.bashrc`, `C:.json`, `C:.\x.html`, `C:..\x.html` and `C:secret.html`
fail closed. URL syntax (`scheme://...`) is rejected here; use `mime_by_url`.
Hidden files whose name starts with a dot are unknown, including compound
dotfiles such as `.config.json` and `.secret.txt`, as are trailing-dot names,
names without an extension, and any path component that ends in an ASCII space
or dot (Win32/NTFS strips those, so such components fail closed instead of
aliasing traversal).

```redblue
expect M.mime_by_path("archive.tar.gz") to be "application/gzip"
expect M.mime_by_path("/srv/site/index.HTML") to be "text/html"
expect M.mime_by_path("C:\\docs\\notes.MD") to be "text/markdown"
expect M.mime_by_path("a/../b.html") to be "text/html"
expect M.mime_by_path("../secret.html") to be M.UNKNOWN_MIME
expect M.mime_by_path("file.html?x=1") to be M.UNKNOWN_MIME
expect M.mime_by_path("file.html ") to be M.UNKNOWN_MIME
expect M.mime_by_path("C:.json") to be M.UNKNOWN_MIME
expect M.mime_by_path(".bashrc") to be M.UNKNOWN_MIME
expect M.mime_by_path("report.") to be M.UNKNOWN_MIME
```

Basenames longer than `MAX_BASENAME_LENGTH` (1024 UTF-8 bytes) are rejected
without scanning candidate suffixes, and a total path longer than
`MAX_PATH_INPUT` (4096 UTF-8 bytes) is rejected before any byte scan. Names
containing an empty dot label (`file..html`) are malformed and unknown.
Windows reserved device names (`CON.html`, `NUL.png`, `COM1.txt`, `LPT9.jpg`)
and 8.3 short-name aliases (`PROGRA~1/file.html`) fail closed, as do
protocol-relative/UNC paths (`//example.com/file.html`), any `%` in a
filesystem path (`file.html%00.jpg`), Unicode dot/colon lookalikes (U+2025,
U+FE19, U+2236, U+A789, U+FF1A, U+FE13, U+FE55) and fullwidth delimiter
confusables. Absolute paths with a single leading `/` or `\` (for example
`/etc/passwd.html`) are accepted and canonicalized without root confinement;
use `mime_by_relative_path` / `mime_by_relative_path_info` for root-confined
lookups that reject absolute, UNC and drive-rooted paths.

### `mime_by_relative_path(value)` and `mime_by_relative_path_info(value)`

Root-confined opt-in variants of `mime_by_path`: relative paths resolve as
usual, while absolute paths (leading `/` or `\`), protocol-relative/UNC forms
and Windows drive-rooted paths (`C:/docs/notes.MD`) fail closed. They follow
the same validation and bounds as `mime_by_path`.

```redblue
expect M.mime_by_relative_path("assets/app.html") to be "text/html"
expect M.mime_by_relative_path("/etc/passwd.html") to be M.UNKNOWN_MIME
expect M.mime_by_relative_path("../secret.html") to be M.UNKNOWN_MIME
```

### `mime_by_url(value)` and URL helpers

URL semantics are separate from filesystem-path semantics. `mime_by_url`
accepts only absolute `http://` or `https://` URLs with an authority and path,
strips `?query` and `#fragment`, percent-decodes the URL path (failing closed on
malformed escapes or control bytes), canonicalizes `/` path segments and
returns the MIME type for the final path component. It rejects other schemes
such as `javascript:`, `data:`, `file:` and `ftp:`, plus spaces, backslashes,
missing or empty authorities, missing paths, trailing slashes and escaping
`..` traversal including percent-encoded traversal. Filesystem paths never
percent-decode. `mime_by_url_info`, `guess_mime_url` and
`guess_mime_url_info` provide the same behavior with the info and convenience
variants.

Percent policy is explicit and deliberately single-decode: `mime_by_path`,
`mime_by_relative_path`, `guess_mime` and `from_extension` reject every literal
`%` because they never decode filesystem or extension input. URL helpers
percent-decode exactly once; a valid `%25` therefore produces a literal `%` as
ordinary URL filename text (`100%25.html` resolves as `text/html`), while raw
`%`, malformed escapes and any residual `%HH` produced by double encoding
(`%2525`, `%252e`) fail closed. No API decodes or normalizes twice.

```redblue
expect M.mime_by_url("https://example.com/img/photo.PNG?x=1#top") to be "image/png"
expect M.guess_mime_url("https://example.com/archive.tar.gz?download=1") to be "application/gzip"
expect M.mime_by_url("https://example.com/a/../index.html") to be "text/html"
expect M.mime_by_url("https://example.com/../secret.html") to be M.UNKNOWN_MIME
expect M.mime_by_url("https://example.com/comma separated.html") to be M.UNKNOWN_MIME
expect M.mime_by_url("example.com/file.html") to be M.UNKNOWN_MIME
```

### `guess_mime(value)`

Convenience entry point. It first applies path semantics (including failing
closed on `?`, `#`, edge ASCII spaces, URL syntax and drive-relative names);
when the input has no separator and does not start with a dot, it also accepts
a bare extension token such as `"html"` or `"tar.gz"`. A dot-leading hidden
name is never promoted to an extension. A value without a separator is treated
as an extension input and is therefore bounded by `MAX_EXTENSION_INPUT` (256
UTF-8 bytes), matching `from_extension`; only values containing `/` or `\`
get the larger path bounds.

```redblue
expect M.guess_mime("html") to be "text/html"
expect M.guess_mime("photo.WEBP") to be "image/webp"
expect M.guess_mime(".bashrc") to be M.UNKNOWN_MIME
```

### `extension_of(value)`

Returns the lower-case matched extension of a path, preferring the longest
registered compound suffix so `from_extension(extension_of(name))` agrees with
`mime_by_path(name)`. An unregistered suffix falls back to its final ASCII
alphanumeric token. A usable extension is a non-empty token of at most
`MAX_EXTENSION_LENGTH` UTF-8 bytes, so names such as `file.ht ml` or names
whose suffix contains non-ASCII/control characters yield `""`.

```redblue
expect M.extension_of("archive.tar.gz") to be "tar.gz"
expect M.extension_of("README") to be ""
expect M.extension_of(".bashrc") to be ""
expect M.extension_of("report.") to be ""
```

### `is_known_extension(value)`

Answers `yes` only when the path-aware lookup resolves a table row. It uses
the same basename and hidden-file handling as `guess_mime`, so
`is_known_extension("dir/file.html")` is yes while hidden dotfiles such as
`.env` are no. It remains true for an extension whose registered MIME type
happens to be `application/octet-stream` (for example `bin`).

```redblue
expect M.is_known_extension("png") to be yes
expect M.is_known_extension(".HTML") to be yes
expect M.is_known_extension("nope") to be no
```

### Active-content classification

`mime_classification(value)` normalizes a MIME type (case-insensitive, ignoring
`;` parameters) and returns `"active"`, `"passive"` or `"unknown"`. Active
types are scriptable or executable content: HTML/XHTML, SVG, XML and any
`+xml` type, JavaScript, CSS, PHP, Flash, PDF/PostScript, shell/batch/
PowerShell/VBScript, WebAssembly, native executables, installers/packages,
desktop entries, Windows registry files, and macro-enabled Office documents.
Registered static types are passive; unregistered, malformed and
`application/octet-stream` types are unknown. Both boolean guards fail closed:
`is_active_mime(value)` returns `no` only for known passive types and `yes`
for active or unknown values.

`extension_classification(value)` exposes the same tri-state result for bare
extensions, dotted names and filesystem paths. It is path-aware first, so
hidden dotfiles such as `.env`, `.bin`, `.pem`, `.p12` and `.sqlite` are
`unknown`. `is_active_extension(value)` is a fail-closed guard: it returns
`yes` for active and unknown/malformed/hidden names, and `no` only for a
known passive extension. That way an unregistered suffix, octet-stream or
hidden dotfile can never slip past the guard.

```redblue
expect M.mime_classification("image/svg+xml") to be "active"
expect M.mime_classification("text/html; charset=utf-8") to be "active"
expect M.mime_classification("image/png") to be "passive"
expect M.mime_classification("application/x-not-registered") to be "unknown"
expect M.extension_classification("dir/report.docx") to be "passive"
expect M.extension_classification("dir/report.docm") to be "active"
expect M.is_active_extension(".HTML") to be yes
expect M.is_active_extension("dir/file.html") to be yes
expect M.is_active_extension("png") to be no
expect M.is_active_extension("not-registered") to be yes
expect M.is_active_extension(".env") to be yes
expect M.is_active_extension("bin") to be yes
```

### Unicode policy provenance

The filename-safety and ASCII-fold range tables are generated from Python's
`unicodedata` database for Unicode 16.0.0 by
`tools/generate_unicode_tables.py`. `unicode_data_version()` returns
`"16.0.0"`. Any non-ASCII code point whose NFKC compatibility mapping changes
the text or whose full case fold can emit ASCII fails closed in path,
extension and active-content guards; there is no partial hand-written NFKC
fold table.

### Bounds and unknown-result helpers

The current Redblue release exports module functions; named module constants
are internal. The public accessors are:

- `unknown_mime()` and `mime_unknown()` return `"application/octet-stream"`.
- `max_extension_length()` returns 64.
- `max_extension_input()` returns 256.
- `max_basename_length()` returns 1024.
- `max_path_input()` returns 4096.
- `max_url_input()` returns 4096.
- `registry_snapshot()` returns a fresh copy of the ordered table rows.
- `registry_buckets_snapshot()` returns a deep fresh copy of the 36 x 37
  bucket index derived lazily from the single registry table for consistency
  checks and snapshot-isolation tests.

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

- Path separators are handled for canonicalization and locating the final
  component. Non-escaping `.`/`..` segments are canonicalized; escape attempts
  such as `../x.html` fail closed.
- Filesystem-path lookups never strip `?` or `#`, never trim edge ASCII
  spaces, reject `://` URL syntax and reject path segments with trailing ASCII
  spaces or dots; URL helpers parse absolute URLs explicitly, strip
  query/fragment there only, validate bracketed IPv6 with embedded IPv4 only as
  the final 32 bits, and enforce strict DNS host labels (no leading/trailing
  hyphens or underscores, and numeric hosts must be full IPv4 literals).
- Filesystem paths never decode percent escapes: `file%2Ehtml` has no literal
  dot and is unknown, and `%2F` is not a separator. URL paths are
  percent-decoded strictly before canonicalization, so encoded traversal is
  caught and malformed escapes fail closed.
- Unicode slash and backslash lookalikes (U+2044, U+2215, U+2216, U+29F8,
  U+29F9, U+FE68, U+FF0F, U+FF3C) are rejected in both paths and extensions.
- Control bytes, including NUL, CR, LF and DEL, make a lookup unknown. Only
  ASCII spaces are trimmed from the ends of extension input (`from_extension`,
  `is_known_extension`); path inputs fail closed on edge spaces. C1 controls
  (U+0080..U+009F), Unicode spaces (U+00A0, U+3000), zero-width characters
  (U+200B) and bidi/format characters (U+2028, U+202E) are rejected in the
  stem as well as the suffix, so they can never appear in a resolving name.
  Printable non-ASCII filename stems (for example `résumé.pdf` or
  `日本語.html`) are accepted, while extension tokens are validated as ASCII
  before case folding; a non-ASCII character such as U+212A KELVIN SIGN can
  never fold into an ASCII extension or an `extension_of` result.
- `extension_of` reports only ASCII alphanumeric tokens; anything else yields
  `""`.
- Drive-relative segments such as `C:.bashrc`, `C:.json` and `C:..\x.html`
  fail closed, while absolute Windows drives such as `C:\docs\notes.MD` work.
- All bounds are enforced in UTF-8 bytes with a preceding character-count
  guard before `bytes.from_text`, trimming, basename extraction or any dot
  scan: 256 bytes for extension input, 1024 for a basename and 4096 for a
  total path. Multibyte text cannot bypass a bound by having fewer characters
  than bytes. A 10,000-character extension is rejected after a constant-time
  character check and never enlarges the table.
- The table is immutable for the lifetime of the module; lookups allocate no
  persistent state.

## Attribution

The registry and extension semantics are informed by the MIT-licensed
`mime_guess` and `mime` crates, jshttp/mime-types and mime-db (MIT), Python
`mimetypes` (PSF-2.0), Go `net/http/mime` (BSD-3-Clause), and the Ruby
`mime-types` gem (MIT). The implementation is original pure Redblue with no
upstream source code, C shim, or FFI.
