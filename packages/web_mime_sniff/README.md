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

### `extension_from_mime(value)`

Returns the canonical extension, without a dot, for a media type or full
`Content-Type` header. Parameters, quoted parameter values, whitespace, and
letter case are ignored. Structured `+json`, `+xml`, `+yaml`, and `+toml` media
types fall back to their suffix extension. Malformed media types, including
wildcards such as `application/*+json`, return `nothing`; unknown media types
also return `nothing`.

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

## Edge-case handling

- Repeated dots resolve from the final component (`file..txt` is `text/plain`).
- Hidden files keep their leading-dot semantics: `mime_from_path(".gitignore")`
  and `mime_from_path(".env")` return `nothing`, while an explicit extension such
  as `.hidden.txt` still resolves.
- Windows separators, mixed case, trailing slashes, and extensionless URL paths
  are normalised consistently across both path helpers.
- Matrix/path parameters are ignored only after the filename portion, so
  `file.txt;v=1` resolves while `file;v=1.txt` does not. Parameters attached to
  an extensionless name are never promoted to an extension: `html;v=1` and
  `json;v=1.txt` return `nothing`, matching the path helpers.
- Opaque and non-hierarchical URI schemes (`data:`, `javascript:`, `mailto:`,
  `tel:`, `urn:`, `news:`, `sms:`, `cid:`, `mid:`, `blob:`, `about:`, `magnet:`,
  `kerberos:`, and authority schemes missing `//` such as `http:` or `file:`)
  fail closed even when their payload ends in a registered extension. Windows
  drive letters, hierarchical URLs, protocol-relative URLs, and ordinary
  colon-bearing filenames keep resolving normally.
- Structured media types such as `application/ld+json`,
  `application/manifest+json`, `application/geo+json`, and
  `application/vnd.google-earth.kml+xml` resolve to their registered extensions
  before falling back to generic `+json`/`+xml`/`+yaml`/`+toml`/`+zip` suffixes.
- NUL, C0 control bytes, DEL, C1 controls (including NEL), and Unicode
  line/paragraph separators are rejected in paths, extensions, and media types,
  so header/query injection attempts fail closed. This includes CR, LF, CRLF,
  vertical tab, and form feed at the edges of a value; ordinary surrounding
  whitespace such as spaces, non-breaking spaces, and horizontal tabs is still
  trimmed. Media type parsing additionally allows interior horizontal tab as
  RFC 9110 optional whitespace.
- Semicolon parameters after an established filename extension are stripped even
  when they contain dots (`report.pdf;v.1` resolves to `application/pdf`), while
  `file;v=1.txt` remains extensionless.
- URL authorities, userinfo, ports, IPv6 hosts, protocol-relative URLs,
  extensionless paths, and trailing separators are handled without treating the
  authority as a filename.
- Unicode filenames keep ASCII extension semantics; percent-encoded dots and
  extensions are intentionally not decoded.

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
rb test packages/web_mime_sniff/tests/web_mime_sniff_test.rb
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
```

The original `.rb` test remains supported and is mirrored byte-for-byte by the
canonical `.rbl` nominal suite. New Slice 3 tests use the canonical `.rbl`
extension and cover edge cases, additional real-world URL/header shapes,
malformed input, RFC-style specification compliance, deterministic bounded
stress sweeps, Unicode control rejection, web payload formats, opaque URI
scheme/matrix-parameter boundaries, malformed authority markers, and spaced
matrix parameters. See `docs/ledger/web_mime_sniff.md` for the hardening notes.
