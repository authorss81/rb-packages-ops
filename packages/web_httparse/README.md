# web_httparse

A pure Redblue HTTP/1.x message parser ported from the battle-tested
[`httparse`](https://github.com/seanmonstar/httparse) Rust crate. It parses
request lines, status lines, and header blocks while returning byte spans into
the original input. No capabilities, filesystem access, network access, FFI, or
native shims are used.

## Import

```redblue
import web_httparse
```

The package ships `modules/web_httparse.rbl`, which resolves
`import web_httparse` when tests or programs run from the package root.

## Result shape

Every public parse function returns a record rather than raising:

- `status` is `"complete"`, `"partial"`, or `"error"`.
- `ok`, `complete`, and `partial` are boolean convenience fields.
- `consumed` is the number of input bytes consumed.
- `error` is `nothing` on success or partial input, and a structured record
  `{code, message, reason, position, detail}` on a hard error.
- `error_code` repeats the error code for convenient branching.

A `partial` result means the buffer ended before the message could be completed;
it is never reported as an error. Callers can feed more bytes and retry.

## API

### `parse_request_line(input)`

Parses `METHOD SP request-target SP HTTP-version`. `method`, `target`, `path`,
`uri`, `version`, `version_major`, and `version_minor` are returned together with
`method_span` and `target_span` byte offsets. The method must be a valid RFC 9110
token. HTTP/1.x versions are accepted; LF-only line endings are supported.

```redblue
set line to web_httparse.parse_request_line("GET / HTTP/1.1\r\n")
line.method            // "GET"
line.target            // "/"
line.version           // "HTTP/1.1"
line.consumed          // 16
```

### `parse_status_line(input)`

Parses `HTTP-version SP status-code SP reason-phrase`. It returns `code`,
`status_code`, `reason`, `reason_phrase`, version fields, spans, and `consumed`.

```redblue
set line to web_httparse.parse_status_line("HTTP/1.1 404 Not Found\r\n")
line.code              // 404
line.reason            // "Not Found"
```

### `parse_headers(input, limit)`

Parses a header block up to and including the terminating empty line. It returns
`headers`, `count`, `header_count`, and `consumed`. Each header record contains
`name`, `value`, `name_span`, `value_span`, `name_start`, `name_end`,
`value_start`, `value_end`, `index`, and `folded`.

`input` may be a bare header block or a complete HTTP message; a valid
request-line or status-line prefix is skipped automatically. `limit` is
optional and defaults to `MAX_HEADERS` (1024). It may be a number or a record
with `max_headers`/`limit`, and is capped at `MAX_HEADER_COUNT` (65536).

- CRLF and LF-only line endings are accepted.
- A bare CR, NUL in a name or value, C0 controls other than HTAB, and DEL are
  rejected with structured errors.
- Header names must match the RFC 9110 token grammar; spaces, colons used as
  name characters, and NUL are rejected.
- Duplicate headers are preserved in input order.
- Obs-fold continuation lines are appended to the previous header value with a
  single space. A continuation without a previous header is an error.
- Oversized header lists return `error_code: "too_many_headers"`.

```redblue
set parsed to web_httparse.parse_headers("GET / HTTP/1.1\r\nHost: x\r\n\r\n")
parsed.count           // 1
parsed.consumed        // 27
parsed.headers[0].name // "Host"
parsed.headers[0].value // "x"
```

### `find_header(headers, name)`

Returns the first matching header record, comparing names case-insensitively.
`headers` may be a header list or a parse result record. Returns `nothing` when
there is no match.

### `header_values(headers, name)`

Returns every value for a header name in input order. Duplicate headers are not
collapsed.

### `validate_token(value)`

Returns `yes` when the text or byte list is a non-empty RFC 9110 token and `no`
otherwise. Spaces, tabs, colons, separators, NUL, DEL, and non-token control
bytes are rejected. The function never raises.

## Limits

- `MAX_HEADERS`: default header count limit, 1024.
- `MAX_HEADER_COUNT`: hard header count limit, 65536.
- `MAX_INPUT_LENGTH`: header-block input limit, 16 MiB.

## Attribution

The parser behaviour is modelled on `httparse` (MIT OR Apache-2.0), with
compatibility notes from `picohttpparser` (MIT), Go `net/http`
(BSD-3-Clause), `llhttp` (MIT), Python `h11` (MIT), and RFC 9110/RFC 9112.
The implementation is original pure Redblue.
