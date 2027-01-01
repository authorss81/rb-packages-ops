# data_stable_stringify — Slice 2 / Slice 3 Hardening Ledger

Package: `packages/data_stable_stringify` (pkg-data-231, pkg-data-243)
Scope: edge cases, malformed inputs, RFC 8785 / ECMAScript spec compliance,
and deterministic stress coverage. All original public APIs and the original
13-test `.rb` suite are preserved unchanged.

## Slice 2 changes

Source (`src/data_stable_stringify.rbl`, with a byte-identical
`src/data_stable_stringify.rb` compatibility mirror):

- Object keys are now ordered by UTF-16 code units instead of Unicode code
  points. Redblue text is code-point based, so each key is transformed into a
  fixed-width hexadecimal encoding of its UTF-16 units before sorting. This
  matches ECMAScript `Array.prototype.sort`, `json-stable-stringify`, and RFC
  8785 ordering, including the case where an astral key must sort before a
  higher BMP key such as U+E000.
- `stable_stringify` and `sort_keys` share the same key-ordering helper, so the
  two public entry points always agree.
- `sort_keys` now carries the same bounded depth guard as `stable_stringify`
  and fails catchably with the `CycleError` guard instead of building an
  unbounded copy for adversarial nesting.
- Escaping, number formatting, array preservation, negative-zero handling, and
  the existing public API are otherwise unchanged.
- `modules/data_stable_stringify.rbl` is linked to the canonical source so
  imports resolve the hardened `.rbl` implementation from the package root.

## Slice 2 tests

- `tests/data_stable_stringify_test.rb` — original 13 tests preserved and
  passing.
- `tests/data_stable_stringify_test.rbl` — 39 canonical tests covering the
  nominal API plus UTF-16 key ordering, astral/high-BMP key order, every C0
  control escape, JSON round-trips for empty/NUL/escaped keys, extreme finite
  number boundaries, negative zero, non-JSON and non-text rejection, the exact
  depth-guard boundary for all three entry points, a 300-key ordering stress
  case, a 200-level mixed nesting stress case, and insertion-order
  independence at scale. Additional hardening cases cover the RFC 8785 JCS
  reference sample, empty strings/keys, empty and nested empty containers in
  `sort_keys`, prototype-shadowing key names, numeric and mixed-case key
  ordering, canonical round-trip idempotence, a 1000-element array stress
  case, and unsupported values rejected at every nesting position.
  A final edge pass adds RFC 8785 extreme finite-number vectors (including
  `1e23`, `1e100`, `1e-100`, and subnormal values), NaN/infinity rejection at
  top level and nested positions, raw UTF-16 ordering of escaped key
  characters, key-prefix and BMP-boundary ordering, the record-shaped depth
  guard boundary, and a long-text escape/round-trip stress case.

## Slice 3 changes

The Slice 2 implementation already contains the required guards, so Slice 3
adds no behavioural regressions and does not remove any code. This slice
extends the hardening evidence with a dedicated suite that exercises the
remaining edge and error paths:

- Primitive matrix for empty/escaped/Unicode text, booleans, null, integers,
  fractions, and both signed zeros.
- Heterogeneous container ordering plus insertion-order independence across
  several key permutations.
- ECMAScript safe-integer rounding at +/-9007199254740991..3 and exponent
  threshold/mantissa vectors around `1e21`, `1e-6`, and `1e-7`.
- Nested negative-zero normalisation, quoted-flag spellings, and every escape
  short form plus NUL, DEL, slash, U+2028/U+2029.
- RFC 8785 reference key-order vector and whitespace-only key ordering.
- Exact mixed-container depth boundary (512 allowed, 513 rejected for
  `stable_stringify`, `canonicalize`, and `sort_keys`) and just-below-guard
  list/record nesting.
- Malformed escape inputs, unsupported values at every nesting direction, and
  non-finite values at root and deep positions.
- `sort_keys` purity at four nesting levels, parse/resort idempotence,
  1000-key record stress, 1500-element mixed array stress, 300-level mixed
  nesting stress, and a long escaped key/value round-trip stress.

Test count: 22 new tests in `tests/data_stable_stringify_slice3_test.rbl`.
Combined suite: 74 tests (13 `.rb` + 39 Slice 2 `.rbl` + 22 Slice 3 `.rbl`).

## Verification

`ops-core/verify.sh data_stable_stringify` exits `0`; all three test files
pass. Package version advanced to `0.3.0` for the Slice 3 delivery.

## Slice 3 hardening extension

Version `0.3.1` keeps every earlier API and test and adds one behavioural
hardening change plus a second edge/stress suite:

- `sort_keys` now rejects non-JSON values (for example `time.duration` and
  `collections.deque`) at the root and at every nested position with the same
  catchable `TypeError` used by `stable_stringify`/`canonicalize`. Previously
  such values were silently copied through, which made the two serialization
  paths disagree about what is JSON-compatible.
- `tests/data_stable_stringify_slice3_hardening_test.rbl` adds 18 tests:
  additional ECMAScript number vectors and parse/recanonicalisation checks;
  strict `sort_keys` acceptance and rejection matrices; `escape_json_string`
  rejection for every non-text kind, all quoted-flag spellings, and printable
  ASCII / Unicode-space boundaries; a full BMP/astral raw UTF-16 key-order
  matrix; raw-before-escaped key ordering with lossless JSON round-trip;
  nested insertion-order permutations; duplicate array-order preservation;
  repeated-idempotence checks; 2000-key record and 2000-element mixed-array
  stress; a 300-level mixed nesting case that stays below the guard; and a
  long escaped key/value round-trip stress.

The `.rb` compatibility mirror receives the identical `sort_keys` validation
so both entry points behave the same. No upstream source, FFI, or shim is
used.

Combined suite: 92 tests (13 original `.rb` + 39 Slice 2 `.rbl` + 22 Slice 3
`.rbl` + 18 Slice 3 hardening `.rbl`), all passing.

## Verification

`ops-core/verify.sh data_stable_stringify` exits `0`; all four test files
pass. Package version advanced to `0.3.1` for the hardening delivery.

## Slice 3 edge-case extension

Version `0.3.2` preserves every earlier API and test and closes one remaining
spec-compliance gap:

- `sort_keys` now validates every numeric scalar with the same finite-number
  formatter used by `stable_stringify`/`canonicalize`. Previously `NaN`,
  positive infinity, and negative infinity were copied through unchanged, so
  `sort_keys` and the serializers disagreed about what is JSON-compatible.
  Non-finite values are now rejected at the root and at every nested position
  with the same catchable error. The `.rb` compatibility mirror is updated
  identically.
- `tests/data_stable_stringify_slice3_edgecases_test.rbl` adds 8 tests:
  non-finite root and nested rejection for `sort_keys`; a finite-number matrix
  proving `sort_keys` agrees with canonical text at scalar, array, and record
  positions; an integrated key/value pass over all 32 C0 controls; raw
  UTF-16 ordering for prototype-shaped, numeric, and identifier-shaped keys;
  empty/escaped/Unicode key round-trips; a 4096-key record stress case; and a
  5000-element mixed-array order-preservation stress case.

Combined suite: 100 tests (13 original `.rb` + 39 Slice 2 `.rbl` + 22 Slice 3
`.rbl` + 18 Slice 3 hardening `.rbl` + 8 Slice 3 edge-case `.rbl`), all
passing. No upstream source, FFI, or shim is used.

## Verification

`ops-core/verify.sh data_stable_stringify` exits `0`; all five test files
pass. Package version advanced to `0.3.2` for the edge-case extension.

