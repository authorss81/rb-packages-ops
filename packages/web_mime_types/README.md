# web_mime_types

Pure-Redblue IANA media type and extension lookup registry.

## Installation

The package lives at `packages/web_mime_types` and is imported by module name:

```redblue
import web_mime_types
```

## API

### `from_ext(value)`

Returns the media type for an extension, filename, or path. The leading dot,
surrounding OWS (ASCII space and horizontal tab at the outer edges), query
string, fragment, and path are ignored. Embedded tabs and other ASCII controls,
DEL/C1 controls, and non-ASCII text are rejected. Matching is case-insensitive.
Unknown extensions return `nothing`.

```redblue
from_ext("html")             // "text/html"
from_ext(".CSS")             // "text/css"
from_ext("/srv/site/a.json") // "application/json"
from_ext("photo.jpeg")       // "image/jpeg"
from_ext("nope")             // nothing
```

### `ext_for(value)`

Returns the canonical extension, without a dot, for a media type or full header.
Parameters and case are ignored. Unknown media types return `nothing`.

```redblue
ext_for("text/html")                     // "html"
ext_for("TEXT/HTML; charset=utf-8")      // "html"
ext_for("image/jpeg")                    // "jpg"
ext_for("application/x-unknown")         // nothing
```

### `parse_header(value)`

Parses a media type or HTTP `Content-Type` value. Returns `nothing` when the
media type is empty or malformed. The returned record has these fields:

- `media_type`: lower-case `type/subtype`
- `type`: lower-case top-level type
- `subtype`: lower-case subtype
- `charset`: explicit charset, or the effective default (`utf-8` for textual
  types), or `nothing` for binary types
- `parameters`: list of `{name, value}` records, in header order, with parameter
  names lower-cased and quoted values unquoted

```redblue
set header to parse_header("multipart/form-data; boundary=\"----abc;123\"; charset=UTF-8")
header.media_type            // "multipart/form-data"
header.type                  // "multipart"
header.subtype               // "form-data"
header.charset               // "utf-8"
header.parameters[0].name    // "boundary"
header.parameters[0].value   // "----abc;123"

parse_header("not a media type") // nothing
```

Content-Type parsing is strict: it accepts ASCII only, rejects C0/DEL/C1
controls, oversized headers, malformed or duplicate parameters, invalid
charsets, and wildcard media types. Charset names must begin with an ASCII
letter and contain only letters, digits, `-`, `_`, `.`, or `+`; wildcard,
punctuation-only, and digit-only values such as `*` or `123` are rejected.

### `parse_media_range(value)`

Parses an HTTP media range such as `text/*` or `*/*` using the same parameter
and charset rules as `parse_header`, but permits RFC media-range wildcards.
Other malformed values and partial wildcards such as `*/json` or `te*t/html`
return `nothing`.

```redblue
parse_media_range("text/*").media_type // "text/*"
parse_media_range("*/*").media_type    // "*/*"
parse_header("text/*")                 // nothing
```

### `is_text(value)`

Returns `yes` when the media type is textual, otherwise `no`. It recognises all
`text/*` types, JSON/XML/YAML/TOML families (including `+json` and `+xml`
suffixes), JavaScript, GraphQL, SQL, RTF, URL-encoded forms, and SVG.

```redblue
is_text("text/plain")             // yes
is_text("application/problem+json") // yes
is_text("image/svg+xml")          // yes
is_text("image/png")              // no
```

### `charset(value)`

Returns the effective charset for a media type or full header, or `nothing` when
none applies.

```redblue
charset("text/html")                          // "utf-8"
charset("text/plain; charset=ISO-8859-1")     // "iso-8859-1"
charset("application/json")                   // "utf-8"
charset("image/png")                          // nothing
```

## Registry coverage

The built-in table covers common IANA media types for text, applications,
archives, office documents, fonts, images, audio, and video, with common
extension aliases such as `htm`, `jpeg`, `tif`, `yml`, `mjs`, and `cjs`.

## Tests

```sh
rb test tests/web_mime_types_test.rb
```
