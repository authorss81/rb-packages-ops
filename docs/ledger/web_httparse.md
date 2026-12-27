# web_httparse — Implementation Ledger

Package: `packages/web_httparse` (pkg-web-254)
Concept: `web_web_httparse`
Entry: `src/web_httparse.rbl`, mirrored to `modules/web_httparse.rbl` for
package-root `import web_httparse`.

## Scope

A pure Redblue HTTP/1.x request-line, status-line, and header parser modelled on
the `httparse` Rust crate (MIT OR Apache-2.0). The implementation is original
Redblue with no FFI, native shims, external processes, placeholders, or TODOs.

## Public API

- `parse_request_line(input, options?)`
- `parse_status_line(input, options?)`
- `parse_headers(input, options?)`
- `parse_headers_only(input, options?)`
- `parse_headers_strict(input, options?)`
- `parse_message_headers(input, options?)`
- `find_header(headers, name)`
- `header_values(headers, name)`
- `validate_token(value)`

All parse functions return a result record with `status` set to `complete`,
`partial`, or `error`. Hard errors carry a structured
`{code, message, reason, position, detail}` record and a repeated
`error_code`. Partial input is never reported as an error.

## Behaviour

- Strict CRLF framing is the default. A bare LF is a hard `bare_lf` error;
  callers that require legacy permissive framing must pass `{allow_lf: yes}` (or
  `{strict_crlf: no}` / `{line_endings: "any"}`).
- A lone CR is a hard `bare_cr` error; a trailing CR is partial because the LF
  may arrive in a later buffer.
- Methods are validated against the RFC 9110 token grammar.
- Header names are tokens. Spaces, tabs, NUL, separators, and other non-token
  bytes are rejected with `invalid_header_name`.
- Header values allow HTAB, SP, VCHAR, and obs-text. NUL, other C0 controls, and
  DEL are rejected with `invalid_header_value`.
- Text or byte-list inputs are decoded structurally. Byte-list elements must be
  finite integers `0..255`; fractional, out-of-range, NaN, Infinity, and
  non-number elements return `invalid_byte` instead of being coerced. Non-text
  and non-list containers return `invalid_input`.
- Duplicate headers stay ordered. `find_header` returns the first
  case-insensitive match and `header_values` returns every text match; records
  with non-text `name` or `value` fields are skipped safely without raising.
- Obs-fold continuations are appended to the previous value with a single space
  in linear time (pending-header folding plus one join); an orphan continuation
  is `invalid_obs_fold`.
- `parse_headers` is strict headers-only by default and does not sniff or skip
  start lines. Complete messages require an explicit `{skip_start_line: yes}`
  mode or `{offset: N}`. `parse_message_headers` is the explicit skip-start-line
  alias. Malformed start lines are still rejected, never silently discarded.
- Header lists are bounded: default `MAX_HEADERS` is 1024, configurable through
  the options record (`max_headers`/`limit` or a numeric second argument), with a
  hard `MAX_HEADER_COUNT` of 65536. Exceeding the limit returns
  `too_many_headers`; malformed limit values fall back safely.
- Request-line, status-line, and header-block input is capped at
  `MAX_INPUT_LENGTH` (16 MiB) with `input_too_large`.
- Spans are byte offsets into the input buffer: `name_start`/`name_end`,
  `value_start`/`value_end`, and `*_span` records with `start`, `stop`,
  `finish`, and `length`.

## Tests

`tests/web_httparse_test.rbl` covers nominal parsing, full-message composition,
partial request lines and truncated header blocks, invalid methods and versions,
status-line variants, structured header-name and header-value errors, LF-only
input, bare CR rejection, obs-fold, OWS trimming, duplicate lookup, token
grammar, header-count limits, arbitrary control bytes, and raw span recovery.

`tests/web_httparse_review_hardening_test.rbl` pins the security review fixes:
strict CRLF rejection with exact `bare_lf` positions, explicit start-line/offset
modes, structural byte-list validation (`invalid_byte`/`invalid_input`),
malformed non-text header records, raw invalid UTF-8 byte lists, malformed
numeric limits, oversized request/status-line inputs, and linear obs-fold
scaling.

`tests/web_httparse_edge_hardening_test.rbl` adds real-world hardening coverage:
authority and asterisk request targets, status-line framing and control bytes,
request/status prefix skipping in `parse_headers`, empty and high-byte header
names, obs-text and HTAB values, multi-line obs-fold merging, zero/exact/negative
header limits, separator rejection across the full RFC token grammar,
case-insensitive duplicate lookup, truncated-input classification, and raw byte
lists that must never raise. It also pins the first-colon header-name boundary
(colons remain legal data in values while tokens reject them) and combines
invalid-method and LF-only full-message checks.
