# net_query_string — Implementation Ledger

Package: `packages/net_query_string` (pkg-net-264)
Concept: `net_net_query_string`

Scope: New pure-Redblue package for query string parsing and serialization with
ordered maps, duplicate-key arrays, bracket notation, typed errors, parsing
limits, and prototype-pollution guards.

## Canonical entry

- `src/net_query_string.rbl` is the canonical entry point used by
  `package.json` and `rb.toml`.
- `modules/net_query_string.rbl` resolves to the canonical source so the
  package is importable through the standard module path.
- No C, Rust, host-language FFI, external processes, placeholders, or TODOs are
  used.

## Behavior

- `parse_query` preserves first-encounter key order, maps `+` to space, decodes
  percent escapes, and collects duplicate names into arrays.
- Bracket forms `name[]`, `name[index]`, and `name[key]` build arrays and nested
  records; empty and numeric brackets preserve encounter order.
- Malformed `%` escapes return typed records with `error_code` and
  `error_type` equal to `MalformedEscape`; they never panic.
- `max_depth`, `max_keys`, and `max_array_index` return typed `DepthLimit`,
  `KeyLimit`, and `ArrayIndexLimit` errors.
- `__proto__`, `constructor`, and `prototype` are ignored at every bracket
  depth in parsing, stringifying, and merging. No executable object entries are
  created.
- `stringify_query` expands arrays in stable order, renders nested records with
  bracket notation, handles scalar sentinels (`nothing`, `yes`, `no`), and is
  idempotent for canonical inputs.
- `parse_pair`, `decode_component`, `encode_component`, and `merge_queries`
  provide the required component and merge APIs.

## Attribution

Semantics are modeled on Python `urllib.parse` (PSF-2.0), Node.js `qs`
(BSD-3-Clause), PHP `parse_str` (PHP-3.01), Go `net/url` (BSD-3-Clause), and the
WHATWG URL Standard. Implementation is original pure Redblue.

## Verification

`rb test packages/net_query_string/tests/net_query_string_test.rbl` passes with
28 tests and exit code 0.
