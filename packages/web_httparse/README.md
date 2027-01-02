# web_httparse

A pure Redblue HTTP/1.x message parser ported from the battle-tested
[`httparse`](https://github.com/seanmonstar/httparse) Rust crate. It parses
request lines, status lines, and header blocks while returning spans into the
original input. Text input is reported with character offsets, byte-list input
with byte offsets, and every span also carries explicit byte fields. No
capabilities, filesystem access, network access, FFI, or native shims are used.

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
- `consumed` is the number of input units consumed: characters for text input
  and bytes for byte-list input. `consumed_bytes` is always the byte offset.
- `position` uses the same character/byte convention as `consumed`;
  `position_bytes` is always the byte offset.
- `error` is `nothing` on success or partial input, and a structured record
  `{code, message, reason, position, position_bytes, detail}` on a hard error.
- `error_code` repeats the error code for convenient branching.
- Parsed spans expose `start`, `stop`, `finish`, and `length` in input units
  (characters for text, bytes for byte lists) plus explicit `byte_start`,
  `byte_stop`, `byte_finish`, and `byte_length` byte offsets.

`consumed` and all spans are safe to pass to `text.slice` for text input; use
the explicit `*_byte_*` / `consumed_bytes` fields with byte lists or byte buffers.

A `partial` result means the buffer ended before the message could be completed;
it is never reported as an error. Callers can feed more bytes and retry.
`consumed` only includes committed headers; an uncommitted pending header is
excluded so resuming from `consumed` never loses that header. In message mode
(`{skip_start_line: yes}`) a partial result with committed headers returns the
committed boundary relative to the original buffer; when no header has been
committed yet (for example input ending right after the start line), `consumed`
is `0` so callers can retry with more data without duplicating headers.

## API

### `parse_request_line(input, options?)`

Parses `METHOD SP request-target SP HTTP-version`. `method`, `target`, `path`,
`uri`, `version`, `version_major`, and `version_minor` are returned together with
`method_span`, `target_span`, and their explicit `method_byte_span` /
`target_byte_span` byte offsets. The method must be a valid RFC 9110
token. HTTP/1.x versions are accepted.

Line framing is strict CRLF by default: a bare LF returns `error_code:
"bare_lf"`. Pass `{allow_lf: yes}` (or `{strict_crlf: no}`) to opt into legacy
LF-only framing. Strict RFC grammar is also the default: versions are limited
to HTTP/1.0 and HTTP/1.1 and request targets must be ASCII. Legacy `HTTP/1.x`
and high-byte targets require an explicit compatibility option such as
`{permissive: yes}` (aliases: `compat`, `legacy`, `legacy_grammar`,
`allow_legacy`). Narrow options only relax their own invariant:
`allow_obsolete_version` (or `allow_legacy_versions`) permits HTTP/1.x versions,
`allow_non_ascii_target` permits valid UTF-8 high-byte request targets
(including percent-encoded UTF-8 sequences), while rejecting raw `0xFF`,
isolated high/continuation bytes, overlong/surrogate sequences, and dangling
UTF-8. Isolated legacy percent bytes remain accepted only under an explicit
broad compatibility option such as `{permissive: yes}`. `allow_extended_status`
(or `allow_extended_status_codes`) permits status codes above 599.
`{strict: yes}` (or `{strict_rfc: yes}` / `{strict_lines: yes}`) always
enforces strict grammar even if a compatibility option is also present.
Default/strict ASCII mode rejects percent escapes decoding to controls
(`0x00..0x1F`, `0x7F`) or above `0x7F` (unless `allow_non_ascii_target` is
enabled), and unconditionally rejects percent-encoded ambiguous delimiter/path
bytes (`%2E`, `%2F`, `%3A`, `%40`, `%5B`, `%5D`, `%5C`, `%23`, `%25`) as
smuggling/traversal defenses. `{strict_target_canonical: yes}` (aliases
`strict_canonical_target`, `canonical_target`, `reject_noncanonical_target`)
additionally rejects non-canonical percent escapes such as encoded unreserved
bytes, other percent-encoded punctuation, and lowercase hex.
Request-target form is coupled to the method: `*` is valid only for `OPTIONS`,
authority-form (`host:port`) is valid only for `CONNECT`, and `CONNECT` rejects
origin-form and absolute-form targets. `input` may be text or a byte list; byte
lists accept only finite integers `0..255` and reject other elements with
`invalid_byte` rather than coercing them. Oversized inputs return
`input_too_large`.

```redblue
set line to web_httparse.parse_request_line("GET / HTTP/1.1\r\n")
line.method            // "GET"
line.target            // "/"
line.version           // "HTTP/1.1"
line.consumed          // 16
```

### `parse_status_line(input, options?)`

Parses `HTTP-version SP status-code SP reason-phrase`. It returns `code`,
`status_code`, `reason`, `reason_phrase`, version fields, spans, and `consumed`.
It follows the same strict CRLF default and opt-in `{allow_lf: yes}` option as
`parse_request_line`. Strict grammar is the default: versions are limited to
HTTP/1.0 and HTTP/1.1, status codes to `100..599`, and the space after the code
is mandatory even for an empty reason phrase (`"HTTP/1.0 204 \r\n"`). Legacy
`HTTP/1.x` and `600..999` codes require an explicit compatibility option such as
`{permissive: yes}`; narrow `allow_obsolete_version` and `allow_extended_status`
options only relax their respective checks, and `{strict: yes}` always wins over
compatibility options.

```redblue
set line to web_httparse.parse_status_line("HTTP/1.1 404 Not Found\r\n")
line.code              // 404
line.reason            // "Not Found"
```

### `parse_headers(input, options?)`

Parses a bare header block up to and including the terminating empty line. It
returns `headers`, `count`, `header_count`, and `consumed`. Each header record
contains `name`, `value`, `name_span`, `value_span`, `name_start`, `name_end`,
`value_start`, `value_end`, `index`, and `folded`.

Strict headers-only parsing is the default: start lines are not sniffed or
silently skipped, so a forged `GET ...` or `HTTP/1.x ...` first line is rejected
as a malformed header. For complete messages, pass an explicit mode or offset:

- `{skip_start_line: yes}` (or `{start_line: "skip"}`, `{mode: "message"}`) skips
  only a syntactically complete request-line or status-line prefix.
- `{offset: offset}` starts directly at an already-parsed offset in input units
  (characters for text, bytes for byte lists).
- `{offset_bytes: byte_offset}` always starts at a byte offset, including for
  UTF-8 text input.
- `{headers_only: yes}` forces headers-only even if `skip_start_line` is set.
- `{allow_lf: yes}` opts into LF-only framing; otherwise a bare LF returns
  `bare_lf`.

`parse_headers_only` / `parse_headers_strict` and `parse_message_headers` are
explicit aliases for the two modes. The options record may also contain a header
limit: `max_headers` or `limit`, defaulting to `MAX_HEADERS` (1024). Limits
must be finite whole numbers in `0..MAX_HEADER_COUNT` (65536); invalid types,
fractional values, NaN, and out-of-range limits fail closed with
`error_code: "invalid_max_headers"`.

Options records are schema-validated fail-closed. Security and grammar flags
accept only `yes` or `no`; dual-mode options accept only `yes`, `no`, or text;
text modes accept only text. Unknown keys (including typoed or misspelled
security options) and wrong-typed recognized values fail closed with
`error_code: "invalid_options"`. Dedicated diagnostics for limit, offset, and
budget-state fields are preserved, as are option-conflict diagnostics for
conflicting aliases. For backwards compatibility, non-record non-numeric legacy
option arguments are ignored; numeric options are only accepted where a legacy
numeric header limit was supported. Security options are never silently ignored.

- CRLF is required by default; a bare CR returns `bare_cr` and a bare LF returns
  `bare_lf`.
- A bare CR, NUL in a name or value, C0 controls other than HTAB, and DEL are
  rejected with structured errors.
- Header names must match the RFC 9110 token grammar; spaces, colons used as
  name characters, and NUL are rejected.
- Duplicate headers are preserved in input order.
- Obs-fold continuation lines are rejected by default with
  `error_code: "obs_fold_rejected"`. Callers must explicitly opt in with
  `{allow_obs_fold: yes}` (or `{obs_fold: "allow"}`); explicit reject/strict
  options win over permissive aliases. When enabled, every continuation line,
  including an empty or OWS-only fold, contributes one deterministic replacement
  space between value parts, and only the outer OWS of the unfolded value is
  trimmed. Thus `"X: a\r\n \r\n b"` unfolds to `"a  b"` (not `"a b"`), while
  trailing/leading empty folds normalize to `"a"` / `"b"`. Folded metadata
  (`folded`, `value_span`, `value_segments`, `value_end`) covers every
  continuation including empty folds. A continuation without a previous header
  is an error, and both per-header (`MAX_CONTINUATION_COUNT`) and global
  aggregate (`MAX_TOTAL_CONTINUATIONS`, `MAX_TOTAL_HEADER_LINES`) budgets are
  enforced.
- Strict framing options (`reject_smuggling: yes` / `strict_framing: yes`) are
  also enforced on committed headers returned with `partial` results; conflicting
  framing fails closed with a structured error instead of exposing partial
  headers. Explicit denials (`allow_smuggling: no`, `allow_framing_conflicts:
  no`) always win over permissive aliases, so contradictory option combinations
  fail closed.
- Stateful streaming: pass the previous result's `budget` record (or the result
  itself) as `state`, `budget`, or `budget_state` to carry `headers_seen`,
  `continuations_seen`, and `lines_seen` across chunks. Direct counter fields on
  the options record are also accepted, and invalid counters fail closed with
  `invalid_budget_state`. Every parse-headers result returns those counters both
  at top level and inside `budget`, so header, continuation, and line caps apply
  across incremental calls. Resuming from `consumed` keeps counters aligned with
  committed headers only.
- Host header validation is enforced before returning `complete`: multiple or
  duplicate `Host` headers fail with `duplicate_host` (case-insensitive name),
  empty or malformed `Host` authority syntax fails with `invalid_host`, and a
  `Host` value inconsistent with an absolute-form request target authority fails
  with `host_target_mismatch` (comparison is ASCII case-insensitive and excludes
  deprecated userinfo). Absent `Host` remains accepted for generic header-block
  parsing so existing header-only callers stay compatible. Committed Host state
  is stored in the streaming budget (`host_count`, `host_value_bytes`, and
  `request_authority_bytes`) and validated across resumed chunks; invalid
  persisted Host/authority state fails closed with `invalid_budget_state`.
- Incomplete-line rescans are charged cumulatively across resumed calls against
  `MAX_TOTAL_RESCAN_BYTES` (4 MiB). Slow-drip input that repeatedly re-feeds a
  growing unterminated start line or header line fails closed with
  `error_code: "rescan_budget_exceeded"` instead of forcing quadratic work.
  Completed single-pass lines are not charged. The running counter is exposed as
  `budget.scan_bytes` and validated on resume.
- Parsed header byte-list aliases (`name_bytes`, `raw_name`, `raw_name_bytes`,
  `value_bytes`, `raw_value`, `raw_value_bytes`) are independent copies; mutating
  one returned list never mutates another field.
- Materialized parsed output (header records, aliases, spans, and decoded text)
  is charged against `MAX_TOTAL_OUTPUT_BYTES` (8 MiB); exceeding it fails closed
  with `error_code: "header_budget_exceeded"` before committing the header.
- Oversized header lists return `error_code: "too_many_headers"`.
- Non-list/non-text input and invalid byte elements return `invalid_input` or
  `invalid_byte`; malformed offsets return `invalid_offset`.

```redblue
set parsed to web_httparse.parse_headers("Host: x\r\n\r\n")
parsed.count           // 1
parsed.consumed        // 11
parsed.headers[0].name // "Host"
parsed.headers[0].value // "x"
set message to web_httparse.parse_headers("GET / HTTP/1.1\r\nHost: x\r\n\r\n", {skip_start_line: yes})
message.consumed       // 27
```

### `find_header(headers, name)` and `lookup_header(headers, name)`

`find_header` returns the first matching header record, comparing names
case-insensitively, including records whose value is invalid UTF-8 or malformed
(their `value_utf8_valid` flag is `no`). Malformed containers or entries fail
closed and return `nothing`. Returned header records are independent copies, so
mutating a result never mutates caller input or parser results. `lookup_header`
returns a structured result with `ok`, `present`, `valid`, `value`, `header`,
and `error_code`: it distinguishes absent (`present: no`), present-valid,
present-invalid, and malformed/partial/error input (`error_code:
"malformed_headers"`). A present value containing RFC-valid obs-text bytes
(`128..255`) that is not decodable as UTF-8 text is reported distinctly as
`present: yes`, `valid: no`, `error_code: "invalid_utf8"` (with the raw
`header.value_bytes` preserved), not as a malformed header value. Control-byte
or otherwise malformed field values use `error_code: "invalid_header_value"`.
Its `header` field is also an independent copy. Lookup
entries and lookup query names use a consistent bounded ASCII token policy
(maximum `MAX_HEADER_NAME_LENGTH`); high-byte, oversized, empty, whitespace,
control, or separator names are rejected with `malformed_headers` /
`invalid_header_name` / `nothing` / `[]`. Result-shaped containers must carry
consistent completion flags (`status: "complete"` requires `complete: yes`,
`ok: yes`, and `partial: no`; `complete` must be `yes` whenever present).
Framing helpers (`content_length`, `has_transfer_encoding`,
`validate_framing_headers`, `smuggling_conflicts`) additionally fail closed with
`malformed_headers` on any invalid direct header entry name.

> Security note: these helpers enforce the hard `MAX_HEADER_COUNT` cap and
> fixed aggregate name/value and graph budgets (`MAX_TOTAL_NAME_BYTES`,
> `MAX_TOTAL_VALUE_BYTES`, `MAX_TOTAL_GRAPH_NODES`, `MAX_TOTAL_GRAPH_WEIGHT`)
> fail closed on adversarial inputs; graph caps are never scaled by header
> count. Oversized lists
> return `error_code: "too_many_headers"` from `lookup_header` /
> `header_values_detailed`, and fail closed as `nothing` / `[]` from
> `find_header` / `header_values`. Partial/error parse results are rejected as
> `malformed_headers`.

### `header_values(headers, name)` and `header_values_detailed(headers, name)`

`header_values` returns every text value for a header name in input order.
Duplicate headers are not collapsed. Malformed containers/entries, partial or
error parse results, budget overruns, or a matching invalid value fail closed
with `[]`. `header_values_detailed` exposes structured per-entry validity (`ok`,
`present`, `values`, `entries`, `invalid_count`) so callers can observe
present-invalid values without conflation; each entry's `header` is an
independent copy. Per-entry `reason` is `"invalid_utf8"` for valid obs-text that
is not UTF-8 text and `"invalid_header_value"` for malformed field values; a
mixed invalid result reports `"invalid_header_value"` as the stricter overall
error while preserving each entry's reason.

### `has_transfer_encoding(headers)`

Reports whether a Transfer-Encoding header is present, including present empty,
OWS-only, or malformed values, and fails closed (`yes`) on malformed header
containers or entries (non-record elements, missing/non-text/empty/invalid
token names, partial/error parse results), oversized lists, or aggregate budget
overruns. Framing validation APIs return structured
`malformed_headers` / `invalid_transfer_encoding` errors instead. All helpers
enforce the hard `MAX_HEADER_COUNT` cap; framing validation APIs preserve
fail-closed presence metadata even on cap errors.

Transfer-Encoding values are parsed as a comma-separated list of
`transfer-coding` items with optional `; token=token` / `; token="quoted"`
parameters under RFC 9110 grammar. Parameters are accepted for non-chunked
codings (for example `gzip; q=1, chunked`), while the final `chunked` coding
must be unparameterized, unique, and last.

### `validate_token(value)`

Returns `yes` when the text or byte list is a non-empty RFC 9110 token and `no`
otherwise. Spaces, tabs, colons, separators, NUL, DEL, and non-token control
bytes are rejected. Byte lists with fractional, out-of-range, or non-byte
elements are rejected with `no`. The function never raises.

## Limits

- `MAX_HEADERS`: default header count limit, 1024.
- `MAX_HEADER_COUNT`: hard header count limit, 65536.
- `MAX_INPUT_LENGTH`: header-block input limit, 16 MiB.
- `MAX_TOTAL_CONTINUATIONS`: aggregate obs-fold continuation budget across all
  headers, 4096.
- `MAX_TOTAL_HEADER_LINES`: aggregate header-block line budget, 69633.
- `MAX_TOTAL_NAME_BYTES`: aggregate name byte budget for direct header helper
  lists, 8 MiB (text charged at up to 4 bytes per code point).
- `MAX_TOTAL_VALUE_BYTES`: aggregate value byte budget for direct header helper
  lists, 4 MiB (text charged at up to 4 bytes per code point).
- `MAX_TOTAL_OUTPUT_BYTES`: aggregate materialized parsed-output budget,
  8 MiB; exhaustion returns `header_budget_exceeded`.
- `MAX_TOTAL_RESCAN_BYTES`: cumulative incomplete-line rescan budget across
  resumed calls, 4 MiB; exhaustion returns `rescan_budget_exceeded`.
- Framing helpers (`content_length`, `has_transfer_encoding`, `smuggling_conflicts`,
  `validate_framing_headers`) reject partial/error parse-result records and
  normalize error schemas (including `conflicts`, `count`, and `value_count`).

## Attribution

The parser behaviour is modelled on `httparse` (MIT OR Apache-2.0), with
compatibility notes from `picohttpparser` (MIT), Go `net/http`
(BSD-3-Clause), `llhttp` (MIT), Python `h11` (MIT), and RFC 9110/RFC 9112.
The implementation is original pure Redblue.
