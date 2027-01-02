# web_router — Hardening Ledger

Package: `packages/web_router`
Concept: `web.http.router`
Source: `src/web_router.rbl` (mirrored through `modules/web_router.rbl`)

## Delivered

The package is a pure Redblue HTTP route matcher with static, parameter,
optional and catch-all segments, method negotiation, structured 404/405/413
results, released-handle snapshots, id reuse/generation detachment and a
persistent copy-on-write trie index.

The hardening rounds collected in the workspace cover:

- Raw ASCII/Unicode Cc/Cf control rejection, Unicode whitespace rejection at
  edges and in the middle of methods/patterns/targets, raw/encoded Zl/Zp
  whitespace rejection, path/query/fragment separation and dot-segment
  traversal checks including percent-encoded and compatibility lookalikes.
- Byte-oriented, linear UTF-8 percent decoding: malformed or incomplete
  escapes raise catchable `web_router:` diagnostics, while valid neighbours
  still decode and `%20` remains path data.
- Strict method token validation and ASCII-only case folding, deterministic
  route precedence, complete `Allow` sets with implicit `HEAD`, and explicit
  `HEAD` priority over `GET` fallback.
- Configurable UTF-8 byte length limits for patterns, paths, methods and
  aggregate metadata/payload counters, plus per-request key, segment, method,
  trie and payload-export work budgets that fail closed with structured 413
  results.
- Bounded iterative payload validation/copying (depth, node, scalar, record
  field count, reserved-key and non-finite rejection), canonical type-tagged
  route fingerprints, released/live handle tamper detection, persistent derived
  snapshot isolation and bounded root/derived snapshot eviction accounting.
- Single centralized bounded record-key reflection point for generic payload
  records (`_wr_payload_record_keys`); fixed-schema records use fixed-field
  probes and never enumerate keys.

## [BLOCKED_BY_CORE] Bounded record-key enumeration

RBL v0.61 exposes only `keys(record)`, which materializes the full key list.
Generic handler/name payload records must therefore call `keys(record)` once in
`_wr_payload_record_keys` and enforce the 4096-field cap immediately after the
snapshot. A truly pre-allocation bounded key-count/iterator primitive is not
available in the core stdlib. The single reflection point is capped and the
overall payload node/byte budgets reject oversized or wide records; no other
module code enumerates untrusted record keys.

## Tests

`tests/` contains the retained RBL suites (nominal, edge, hardening, review,
boundary, snapshot, stress and pkg-fix-373 regression files). All tests are
executed unchanged via `ops-core/verify.sh web_router`.

## Verification

- `ops-core/verify.sh web_router` runs every `tests/*.rbl` file from the
  package directory with `rb test`.
- `rb lint packages/web_router/src/web_router.rbl` exits 0.

## Attribution

Route pattern semantics follow Express/path-to-regexp (MIT), Go `net/http`
ServeMux (BSD-3-Clause), the chi router (MIT) and RFC 9110 HTTP Semantics.
The implementation is original pure Redblue with no FFI or host-language
payload shims.
