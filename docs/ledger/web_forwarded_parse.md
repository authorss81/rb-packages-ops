# web_forwarded_parse — Hardening Ledger

Package: `packages/web_forwarded_parse` (pkg-web-262)
Concept: `web_web_forwarded_parse`

Scope: harden the existing pure-Redblue RFC 7239 `Forwarded` and legacy
`X-Forwarded-*` parser without removing public functions, documented behavior,
or existing tests. The package remains pure Redblue with no FFI, native shims,
external processes, placeholders, or TODOs.

## Public API (unchanged)

- `parse_forwarded(value)`
- `parse_x_forwarded_for(value)`
- `parse_x_forwarded_proto(value)`
- `parse_x_forwarded_host(value)`
- `validate_ip_literal(value)`
- `first_hop(value)`
- `client_ip(source, trusted_proxies, options)`
- `trusted_chain(chain, trusted_proxies, options)`

## Source hardening

The canonical source is `src/web_forwarded_parse.rbl`. The package mirror
`packages/web_forwarded_parse/modules/web_forwarded_parse.rbl` and the workspace
mirror `modules/web_forwarded_parse.rbl` are kept byte-identical to it.

- `_wfp_hop_identifier` now requires a non-empty text identifier before a hop
  can be selected. A `Forwarded` hop that only contains `proto`, `host`, or
  `by` is still parsed, but `first_hop`, `client_ip`, and `trusted_chain` fail
  closed with `nothing` instead of returning an empty string.
- The fallback order remains `identifier`, `for_value`, `for_ip`, `for`. Empty
  values are skipped so a parsed hop with an empty `identifier` field can still
  resolve through another `for` representation.
- No public function names, signatures, return shapes, or valid-input behavior
  were removed or changed.

## Tests

Existing suite preserved unchanged:

- `tests/web_forwarded_parse_test.rbl` — 16 tests covering IP literals, RFC
  7239 examples, quoted values, obfuscated identifiers, IPv6 brackets and
  ports, duplicate parameters, empty hops, case-insensitive names, legacy
  headers, trusted-proxy selection, spoofed nearest hops, and oversize chains.

New hardening suite:

- `tests/web_forwarded_parse_hardening_test.rbl` — 14 tests covering
  multi-valued header folding, quoted nodes with ports and escaped
  obfuscation, mixed-case duplicate detection, empty pairs and bare labels,
  host-only hops failing closed, CRLF/control injection, overlong node, host,
  and header bounds, trusted nearest-hop requirements, IPv4/IPv6 CIDR
  boundaries, strict legacy proto/host parsing, port stripping in
  `X-Forwarded-For`, parsed hop/record sources, extra parameters, and
  non-text/malformed inputs.

## Verification

- `rb test packages/web_forwarded_parse/tests/web_forwarded_parse_test.rbl`
  — 16/16 passing.
- `rb test packages/web_forwarded_parse/tests/web_forwarded_parse_hardening_test.rbl`
  — 14/14 passing.
- `ops-core/verify.sh web_forwarded_parse .` — exit 0,
  `[PASS] Package 'web_forwarded_parse' passed delta verification (2 test file(s))`.
- `rb lint packages/web_forwarded_parse/src/web_forwarded_parse.rbl` — clean.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

RFC 7239 `Forwarded`; RFC 7230 token and quoted-string grammar; RFC 3986 host
and port grammar. Behavior modeled on the MIT npm packages `forwarded` and
`proxy-addr` (https://github.com/jshttp/forwarded), Go `net/http`
(BSD-3-Clause), and Python Werkzeug proxy handling (BSD-3-Clause). The
implementation is original pure Redblue with no copied upstream source and no
FFI shims.
