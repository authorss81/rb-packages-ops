# web_content_disposition

Pure Redblue parsing and serialization of HTTP `Content-Disposition` headers
(RFC 6266) with RFC 5987 `filename*` extended parameters.

## API

- `parse_content_disposition(header)` returns a record with `type`,
  `parameters`, `filename` (the effective, sanitized name), `filename_extended`,
  `filename_star`, and `filename_raw`.
- `format_content_disposition(filename)` or
  `format_content_disposition(type, filename)` serializes a header. An optional
  third argument supplies the legacy fallback name.
- `encode_filename(filename)` returns an RFC 5987 ext-value such as
  `UTF-8''%E2%82%AC.txt`.
- `decode_filename(value)` decodes an ext-value or a bare percent-encoded value.
  Unsupported or malformed charset prefixes are rejected; pass `yes` as the
  second argument for strict prefix validation.
- `get_filename(header_or_record)` returns the effective filename.
- `is_attachment(header_or_record)` reports whether the type is `attachment`.

## Security invariants

- `filename*` is strictly percent-decoded with RFC 5987 attr-char grammar;
  malformed escapes, raw apostrophes, invalid UTF-8, unsupported charsets, and
  CR/LF/NUL injection are rejected with a catchable error. UTF-8, ISO-8859-1,
  and US-ASCII are supported.
- Raw `filename` values are decoded and sanitized to a fixed point so nested
  percent-encoded traversal (`%252e%252e%252f`, `%252F`, `%00`) cannot revive
  on a downstream decode. Invisible Unicode format/filler characters are
  rejected consistently across parse, decode, encode, format, and lookup APIs.
- Directory components are removed with basename semantics for both `/` and
  `\`, so `../`, absolute paths, and Windows paths cannot escape a download
  directory. Parser, formatter, and `get_filename` enforce the same type cap,
  record type-conflict checks, `filename*` precedence, and fallback sanitization.
- Non-ASCII names are emitted with both an ASCII `filename` fallback and a
  `filename*=UTF-8''...` parameter.
- Header and encoded filename limits are enforced in UTF-8 byte counts;
  filenames that cannot fit the encoded `filename*` limit are rejected
  consistently by parsing, encoding, and formatting.

## Example

```redblue
import web_content_disposition as C

set parsed to C.parse_content_disposition("attachment; filename=\"a.txt\"; filename*=UTF-8''%E2%82%AC.txt")
expect parsed.filename to be "€.txt"

expect C.format_content_disposition("attachment", "€.txt") to be "attachment; filename=\"?.txt\"; filename*=UTF-8''%E2%82%AC.txt"
```

## Attribution

Behaviour is modelled on jshttp/content-disposition (MIT) and the RFC 6266 /
RFC 5987 specifications. Implementation is original pure Redblue with no FFI.
