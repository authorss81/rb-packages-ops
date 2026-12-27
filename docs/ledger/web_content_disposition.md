# web_content_disposition — Delivery Ledger

Package: `packages/web_content_disposition` (pkg-web-259)  
Concept: `web_web_content_disposition`

## Scope

Pure Redblue `Content-Disposition` parser and serializer implementing RFC 6266
with RFC 5987 `filename*` extended parameters. Behaviour is modelled on
jshttp/content-disposition (MIT) with explicit traversal protection.

## Public API

- `parse_content_disposition(header)`
- `format_content_disposition(type_or_record, filename, fallback)`
- `encode_filename(filename)`
- `decode_filename(value)`
- `get_filename(header_or_record, fallback)`
- `is_attachment(header_or_record)`

## Security and edge cases

- `filename*` is strictly percent-decoded; malformed escapes, invalid UTF-8,
  and unsupported charsets raise catchable package errors.
- CR, LF, and NUL injection are rejected in raw headers and decoded values.
- Directory components are removed with basename semantics for both `/` and
  `\`, preventing `../`, absolute path, and Windows path traversal.
- Non-ASCII filenames format with an ASCII fallback plus `filename*=UTF-8''...`.
- ISO-8859-1 and US-ASCII extended values are accepted in addition to UTF-8.
- Singular and doubled backslashes in quoted Windows paths are treated as
  separators, while escaped quotes, backslashes, and spaces still decode.

## Verification

- `rb lint` passes for the canonical source and test suite.
- `rb test packages/web_content_disposition/tests/web_content_disposition_test.rbl`
  passes 17/17 with exit code 0.
- No `[BLOCKED_BY_CORE]` conditions were encountered.

## Attribution

RFC 6266 Content-Disposition; RFC 5987 extended parameters; jshttp/content-disposition
(MIT, https://github.com/jshttp/content-disposition). This package is an original
pure Redblue implementation with no FFI shims, placeholders, or TODOs.
