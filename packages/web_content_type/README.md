# web_content_type

Pure Redblue parser and formatter for RFC 7231 `Content-Type` header values. The media-type and parameter semantics are ported from the npm `content-type` package, with stricter validation: malformed input raises a typed, catchable error instead of returning a partial result.

## API

- `parse_content_type(value)` - returns a record with `type`/`media_type`/`mime_type` (lowercased media type), `subtype`, `parameters`/`params` (case-insensitive names, first value wins), `parameter_order`, `duplicates`, and `charset`. Duplicate `charset`/`boundary` parameters are rejected by default.
- `format_content_type(value)` - serializes a parsed record, a Content-Type string, or `format_content_type(media_type, parameters)`. Parameter names are lowercased, values that are not valid HTTP tokens are quoted, and quotes/backslashes are escaped.
- `get_mime_type(value)` - returns the normalized lowercased media type.
- `get_charset(value, fallback)` - returns the `charset` parameter, or `fallback` (default `nothing`) when absent.
- `get_parameter(value, name, fallback)` - returns a case-insensitive parameter value, or `fallback` (default `nothing`) when absent. Only text values are exposed; keys whose value is `nothing` or non-text (numbers, booleans, records, lists) are treated as absent.
- `has_parameter(value, name)` - returns `yes`/`no` for a case-insensitive parameter name, using the same presence rule as `get_parameter`: a key is present only when its value is text (including the empty string).

## Behavior

- Media types are lowercased (`text/HTML` becomes `text/html`).
- Parameter names are case-insensitive and normalized to lowercase. Parsing tolerates surrounding OWS around parameter names, but formatting rejects names that carry surrounding whitespace instead of silently trimming them. Returned result fields (`parameters`/`params`, `duplicates`/`duplicate_parameters`, `parameter_order`) are independent copies, and structural fields are isolated case-insensitively from plain parameter bags.
- Quoted strings may contain semicolons. Backslash escapes are removed exactly once.
- Non-security duplicate parameters retain the first value; later duplicates are ignored and listed in `duplicates`. Duplicate `charset` or `boundary` parameters always raise `duplicate_parameter` by default so parsers cannot be desynchronized by header smuggling. Pass `{strict: yes}` or a case-insensitive `{duplicate_policy: "error"}` to reject every duplicate; formatting also rejects duplicate `charset`/`boundary` names. `strict`/`reject_duplicates` must be `yes`/`no`, `sort` must be `yes`/`no`, and `duplicate_policy` must be one of `error`/`reject`/`strict` or `first`/`ignore`/`allow`/`warn`/`lenient`/`keep_first`; malformed option types, unknown option keys, or unknown policies raise `invalid_option` instead of silently disabling validation, and every supplied option is validated even when strict mode is already enabled.
- CR, LF, NEL, Unicode line/paragraph separators, NUL, DEL, C1 controls, and other C0 controls other than HTAB are rejected. CR/LF and line-separator failures use an `injection` typed error; other controls use `invalid_control`. Raw characters are validated before any Unicode lowercasing, so non-ASCII case-folding lookalikes are rejected with `invalid_token`.
- Numeric parameter values must be finite and within `+/- 1000000000000000`; larger magnitudes and non-finite values raise `invalid_parameter`. Finite in-range numbers are canonicalized with `to_text`.
- Inputs are limited to 8192 characters and 8192 UTF-8 bytes, formatted output to 8192 characters and bytes, and parameters to 64 entries per value, counting duplicate occurrences as well as unique names, keeping parsing and formatting bounded. Values and names must be ASCII (C0 controls other than HTAB, DEL, C1 controls, and non-ASCII characters are rejected). Record parameter aliases (`parameters`/`params`, and media-type aliases such as `type`/`media_type`) skip `nothing` and, for text media-type aliases, non-text values when falling back. On read, plain parameter records ignore non-token or non-text keys (including structural keys) so lookups remain safe; formatting still validates every key and rejects malformed names.
- Invalid tokens and unterminated or trailing-garbage quoted strings raise typed errors such as `invalid_token`, `invalid_parameter`, and `malformed_quoted_string`.
- Formatting is deterministic and preserves quoting whenever a value contains spaces, separators, quotes, backslashes, or other non-token characters. Plain parameter records are emitted in sorted name order; explicit pair lists and parsed `parameter_order` preserve their order.

## Attribution

Behavior modeled on the MIT-licensed npm `jshttp/content-type` package and RFC 7230/7231. This is an original pure Redblue implementation with no FFI or external process.
