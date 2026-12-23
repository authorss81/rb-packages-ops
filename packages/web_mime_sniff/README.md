# web_mime_sniff

Pure-Redblue MIME type detection from file extensions, file paths, URLs, and
media type headers.

## Installation

The package lives at `packages/web_mime_sniff` and is imported by module name:

```redblue
import web_mime_sniff
```

## API

### `mime_from_extension(value)`

Resolves an extension, filename, path, or URL path to a media type. A leading
dot, surrounding whitespace, query string, fragment, URL authority, path
parameters, path separators, and letter case are ignored. URLs without a path
return `nothing`. Unknown values return `nothing`.

```redblue
mime_from_extension("html")                 // "text/html"
mime_from_extension(".CSS")                 // "text/css"
mime_from_extension("photo.jpeg")           // "image/jpeg"
mime_from_extension("archive.tar.gz")       // "application/gzip"
mime_from_extension("/tmp/report.PDF")      // "application/pdf"
mime_from_extension("file.html?raw=1")      // "text/html"
mime_from_extension("https://example.zip")  // nothing
mime_from_extension("report.pdf;jsessionid=ABC") // "application/pdf"
mime_from_extension("nope")                 // nothing
```

### `mime_from_path(path)`

Extracts the final extension from a local path or URL path and resolves its media
type. Query strings, fragments, URL authorities, path parameters, forward
slashes, and Windows backslashes are handled. Hidden files such as `.gitignore`,
trailing-dot names, directories, URLs without a path, and paths without an
extension return `nothing`.

```redblue
mime_from_path("/srv/site/index.HTML")                 // "text/html"
mime_from_path("C:\\Users\\me\\Report.DOCX")           // "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
mime_from_path("https://example.com/img/photo.PNG?x=1#top") // "image/png"
mime_from_path("archive.tar.gz")                       // "application/gzip"
mime_from_path("./dir.with.dot/file")                  // nothing
mime_from_path(".gitignore")                           // nothing
```

Leading `\\` UNC paths require a host, a share, and a file component
(`\\server\share\file.txt`). Ambiguous authority-shaped forms such as
`\\example.html` and `\\cdn.js`, and incomplete shares such as `\\host\share`,
return `nothing`. Extended-length device prefixes (`\\?\...`, `\\.\...`) are
treated as local paths.

### `extension_from_mime(value)`

Returns the canonical extension, without a dot, for a media type or full
`Content-Type` header. Parameters, quoted parameter values, whitespace, and
letter case are ignored. Structured `+json`, `+xml`, `+yaml`, `+toml`, and
`+zip` media types fall back to their suffix extension (`+zip` resolves to
`zip`, matching `is_text_mime`'s binary classification). Malformed media types,
including wildcards such as `application/*+json`, return `nothing`; unknown
media types also return `nothing`.

```redblue
extension_from_mime("text/html")                    // "html"
extension_from_mime("TEXT/HTML; charset=utf-8")     // "html"
extension_from_mime("image/jpeg")                   // "jpg"
extension_from_mime("application/json")             // "json"
extension_from_mime("image/svg+xml")                // "svg"
extension_from_mime("application/problem+json")     // "json"
extension_from_mime("application/x-unknown")        // nothing
```

### `is_text_mime(value)`

Returns `yes` when a media type represents textual content and `no` otherwise.
It recognises every `text/*` type, JSON/XML/YAML/TOML families including
structured suffixes, JavaScript, GraphQL, SQL, RTF, URL-encoded forms, source
code types, NDJSON, and SVG. Invalid or binary media types return `no`.

```redblue
is_text_mime("text/plain")                 // yes
is_text_mime("application/json")           // yes
is_text_mime("application/problem+json")   // yes
is_text_mime("image/svg+xml")              // yes
is_text_mime("application/octet-stream")   // no
is_text_mime("image/png")                  // no
is_text_mime("garbage")                    // no
```

### `is_registered_mime(value)`

Returns `yes` only when the normalized media type appears in the built-in
registry. Generic `text/*` names and unregistered vendor structured suffixes
return `no`. Parameters, whitespace, and case are normalized first.

```redblue
is_registered_mime("text/html")               // yes
is_registered_mime("application/problem+json") // no
is_registered_mime("text/whatever")           // no
```

### `is_safe_to_inline(value)`

Returns `yes` only for a registry-validated media type on a small allowlist of
inert inline payloads (plain text, CSV, JSON, selected raster images, common
audio/video, and web fonts). Textual or active content that can execute scripts
or embed active content (`text/html`, `application/xhtml+xml`, `image/svg+xml`,
XML, JavaScript, PHP, PDF), exotic registered raster formats (TIFF, HEIC,
JPEG XL, PSD), and unregistered structured suffixes return `no`. `is_text_mime`
remains the textual-family classifier; use `is_safe_to_inline` for a
`Content-Disposition` inline decision.

```redblue
is_safe_to_inline("text/plain")      // yes
is_safe_to_inline("image/png")       // yes
is_safe_to_inline("text/html")       // no
is_safe_to_inline("image/svg+xml")   // no
```

## Edge-case handling

- Every public helper applies a hard 4 KiB (4096-byte) fail-closed input cap.
  Inputs at or below the cap are processed; inputs above it return `nothing`
  or `no`. The cap counts UTF-8 bytes rather than characters.
- Repeated dots resolve from the final component (`file..txt` is `text/plain`).
- Hidden files keep their leading-dot semantics: `mime_from_path(".gitignore")`
  and `mime_from_path(".env")` return `nothing`, while an explicit extension such
  as `.hidden.txt` still resolves.
- Windows separators, mixed case, trailing slashes, and extensionless URL paths
  are normalised consistently across both path helpers.
- Trailing matrix/path-parameter suffixes are removed from the right only, not
  at the first semicolon. `report.pdf;v=1`, `report.pdf;v.1`, and
  `report;final.pdf;v=1` resolve, while a semicolon inside a POSIX filename is
  preserved (`report;final.pdf`, `a;b;c.html`, `;.html`). Parameter suffixes
  attached to an extensionless name are never promoted to an extension:
  `html;v=1` and `json;v=1.txt` return `nothing`, matching the path helpers.
- Hierarchical URL schemes use an allowlist (`http`, `https`, `ftp`, `ftps`,
  `file`, `ws`, `wss`, `git`, `git+ssh`, `ssh`, `sftp`, `svn`, `svn+ssh`,
  `s3`). Unknown authority schemes and percent-encoded schemes or scheme
  delimiters (`%6dailto:`, `http%3A//`, `%68ttp://`) fail closed. Opaque and
  non-hierarchical URI schemes (`data:`, `javascript:`, `mailto:`, `tel`,
  `urn:`, `cid:`, `mid:`, `blob:`, `about:`, `magnet:`, `kerberos:`,
  `view-source:`, `jar:`, `filesystem:`, `chrome-extension:`, `moz-extension:`,
  `resource:`, `ms-appx:`, and authority schemes missing `//` such as `http:`
  or `file:`) also fail closed even when their payload ends in a registered
  extension. Windows drive letters, protocol-relative URLs, `https://`-style
  URLs, and ordinary colon-bearing filenames such as `report:2024.pdf` keep
  resolving normally.
- Structured media types such as `application/ld+json`,
  `application/manifest+json`, `application/geo+json`, and
  `application/vnd.google-earth.kml+xml` resolve to their registered extensions
  before falling back to generic `+json`/`+xml`/`+yaml`/`+toml`/`+zip` suffixes.
- NUL, C0 control bytes, DEL, C1 controls (including NEL), Unicode line and
  paragraph separators, bidi controls and invisible format characters
  (`U+061C`, `U+200B`-`U+200F`, `U+202A`-`U+202E`, `U+2060`-`U+2064`,
  `U+2066`-`U+2069`, `U+00AD`, `U+180E`, `U+FFF9`-`U+FFFB`), and UTF-8 BOM
  (`U+FEFF`) are rejected in paths, extensions, and media types,
  so header/query injection attempts fail closed. This includes CR, LF, CRLF,
  vertical tab, and form feed at the edges of a value; ordinary surrounding
  whitespace such as spaces, non-breaking spaces, and horizontal tabs is still
  trimmed. Media type parsing additionally allows interior horizontal tab as
  RFC 9110 optional whitespace.
- Semicolon parameters after an established filename extension are stripped
  from the right even when they contain dots (`report.pdf;v.1` resolves to
  `application/pdf`), while `file;v=1.txt` remains extensionless.
- URL authorities, userinfo, ports, IPv6 hosts, protocol-relative URLs,
  extensionless paths, and trailing separators are handled without treating the
  authority as a filename. Authorities must be ASCII (raw controls, spaces,
  NBSP, and non-ASCII bytes are rejected; IDNA hosts must be punycode or
  percent-encoded), userinfo cannot be empty or contain raw brackets, multiple
  raw `@` separators are rejected, RFC-forbidden authority characters
  (`"`, `<`, `>`, `{`, `}`, `|`, `^`, backtick) fail closed, ports must be
  1-5 decimal digits within 0-65535, and bracketed IPv6 literals must close
  cleanly with no trailing junk and carry valid hex groups, optional embedded
  IPv4, and an optional `%25`-encoded zone identifier.
- Windows extended-length device paths keep their `\\?\` prefix instead of
  being truncated at the question mark, so `\\?\C:\dir\file.txt` and UNC
  variants still resolve. A real query or fragment after the path is stripped.
- Unicode filenames keep ASCII extension semantics; case folding is ASCII-only,
  so fullwidth or homoglyph suffixes such as `file.ＨＴＭＬ` intentionally resolve
  to `nothing` rather than being normalized to `html`. Percent-encoded dots,
  extensions, and schemes are intentionally not decoded.

## Ambiguous extensions

Some extensions have common meanings outside their registered media type. The
lookup is exact and deterministic; callers that need a different meaning should
disambiguate before calling `web_mime_sniff`.

- `ts` resolves to `video/mp2t` (MPEG transport stream), not TypeScript source.
- `r` resolves to `text/x-r`, not a generic resource or Rust file.
- `map` resolves to `application/json`.
- `db` resolves to `application/vnd.sqlite3`.
- `sig` resolves to `application/pgp-signature`.

Duplicate or aliased rows are kept in canonical-first order so
`extension_from_mime` is stable (`text/html` -> `html`, `application/rtf` ->
`rtf`, `application/yaml` -> `yaml`, `image/jpeg` -> `jpg`,
`application/vnd.sqlite3` -> `sqlite`). New aliases must be appended after the
canonical row; the stress suite pins the canonical choices.

## Registry coverage

The built-in table covers common IANA media types for text, source code,
applications, archives, office documents, fonts, images, audio, and video, with
common extension aliases such as `htm`, `jpeg`, `jpe`, `tif`, `yml`, `mjs`,
`cjs`, `mpg`, and `tgz`. Canonical entries for YAML, TOML, and RTF use
`application/yaml`, `application/toml`, and `application/rtf` so extension and
media type lookups round trip consistently.

The Slice 3 registry extension adds modern source and markup formats (`scss`,
`sass`, `less`, `tsx`-adjacent tooling, `ps1`, `bat`, `cs`, `swift`, `kt`,
`scala`, `clj`, `hs`, `erl`, `ex`, `jl`, `r`, `dart`, `zig`, `nim`, `sol`,
`proto`, templating languages), data and archive formats (`sqlite3`, `lz4`,
`lzip`, `cpio`, `cab`, `pcap`, `pcapng`), e-books and office formats, camera raw
images, additional fonts, and certificate/key extensions. A final web-payload
block adds subtitles (`vtt`, `srt`, `ttml`), JSON5 (`json5`), and 3D models
(`gltf`, `glb`, `obj`, `stl`, `usdz`, `blend`). New rows are appended after the
original canonical rows, so existing mappings and round trips never change.

## Attribution

Registry data is derived from the public `mime-db` dataset (MIT) and
`mime-types` (MIT). Behaviour is modelled on Python's `mimetypes` module
(PSF-2.0) and Go's `net/http/mime` package (BSD-3-Clause). The implementation is
original pure Redblue.

## Tests

```sh
rb test packages/web_mime_sniff/tests/web_mime_sniff_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_edge_cases_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_additional_edge_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_malformed_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_spec_compliance_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_stress_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_web_formats_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_unicode_controls_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_schemes_params_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_trim_injection_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_final_hardening_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_requeued_edge_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice4_review_hardening_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice5_review_fixes_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_authority_hardening_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_type_safety_test.rbl
rb test packages/web_mime_sniff/tests/web_mime_sniff_slice3_resume_hardening_test.rbl
```

All suites use the canonical `.rbl` extension with no `.rb` mirror. Slice 3
tests cover edge cases, additional real-world URL/header shapes, malformed
input, RFC-style specification compliance, bounded round-trip and cap sweeps,
Unicode control rejection, web payload formats, opaque URI
scheme/matrix-parameter boundaries, malformed authority markers, and spaced
matrix parameters. Slice 4 pins review findings: trailing semicolon suffix
stripping, the 4 KiB cap, registry validation and safe-inline separation,
scheme allowlisting, percent-encoded scheme rejection, bidi/format controls, and
ambiguous-extension documentation. Slice 3 follow-up suites pin authority
host/userinfo/IPv6/port validation, Windows `\\?\` device prefixes, non-text
input rejection in every helper, quoted URL parameters, and exact UTF-8 byte
cap boundaries. See `docs/ledger/web_mime_sniff.md` for the hardening notes.
