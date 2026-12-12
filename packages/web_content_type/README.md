# web_content_type

Pure Redblue parser and formatter for RFC 7231 `Content-Type` header values. The media-type and parameter semantics are ported from the npm `content-type` package, with stricter validation: malformed input raises a typed, catchable error instead of returning a partial result.

## API

- `parse_content_type(value)` - returns a record with `type`/`media_type`/`mime_type` (lowercased media type), `subtype`, `parameters`/`params` (case-insensitive names, first value wins), `parameter_order`, `duplicates`, and `charset`.
- `format_content_type(value)` - serializes a parsed record, a Content-Type string, or `format_content_type(media_type, parameters)`. Parameter names are lowercased, values that are not valid HTTP tokens are quoted, and quotes/backslashes are escaped.
- `get_mime_type(value)` - returns the normalized lowercased media type.
- `get_charset(value, fallback)` - returns the `charset` parameter, or `fallback` (default `nothing`) when absent.
- `get_parameter(value, name, fallback)` - returns a case-insensitive parameter value, or `fallback` (default `nothing`) when absent.
- `has_parameter(value, name)` - returns `yes`/`no` for a case-insensitive parameter name.

## Behavior

- Media types are lowercased (`text/HTML` becomes `text/html`).
- Parameter names are case-insensitive and normalized to lowercase.
- Quoted strings may contain semicolons. Backslash escapes are removed exactly once.
- Duplicate parameters retain the first value; later duplicates are ignored and listed in `duplicates`. Pass `{strict: yes}` or `{duplicate_policy: "error"}` to make duplicates raise instead.
- CR, LF, NEL, Unicode line/paragraph separators, NUL, and other unsafe controls are rejected. CR/LF failures use an `injection` typed error.
- Invalid tokens and unterminated or trailing-garbage quoted strings raise typed errors such as `invalid_token`, `invalid_parameter`, and `malformed_quoted_string`.
- Formatting is deterministic and preserves quoting whenever a value contains spaces, separators, quotes, backslashes, or other non-token characters.

## Attribution

Behavior modeled on the MIT-licensed npm `jshttp/content-type` package and RFC 7230/7231. This is an original pure Redblue implementation with no FFI or external process.
