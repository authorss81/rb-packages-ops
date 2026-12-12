# data_ipv4_parse — Slice 3 Hardening Ledger

Package: `packages/data_ipv4_parse` (pkg-data-242)
Concept: `data_data_ipv4_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All original tests and every public API
are preserved unchanged. The package remains pure Redblue with no FFI, native
shims, external processes, or placeholder markers.

## Source changes

`src/data_ipv4_parse.rbl` and its `.rb` mirror:

- Added RFC 6890 AS112 constants and classifiers:
  `ipv4_is_as112` covers `192.31.196.0/24` and `192.175.48.0/24`;
  `ipv4_is_amt` covers `192.52.193.0/24`.
- `ipv4_is_global` and `ipv4_is_public` now exclude the AS112 and AMT blocks in
  addition to the existing this-network, private, loopback, link-local, shared,
  IETF protocol, six-to-four, documentation, benchmark, multicast, and reserved
  ranges.
- Added non-throwing `ipv4_try_class`, sharing the same class-boundary helper
  as `ipv4_class`. It returns the class label for valid text, octet-list, and
  integer forms and `nothing` for every malformed or unsupported value.
- No public signatures, return shapes, or documented valid inputs were removed.

## Tests

`tests/data_ipv4_parse_slice3_hardening_test.rbl` adds 12 tests:

- an expanded malformed-text matrix covering empty parts, leading zeros,
  signs, CIDR/port suffixes, hex/octal/binary forms, control characters,
  Unicode digits and spaces, emoji, and overlong input;
- exact strict-parser error-message checks for the failing octet and reason;
- non-text, unsupported-shape, and oversized-input rejection before parsing;
- text length boundaries on both valid and invalid sides;
- decimal/integer coercion boundaries, including whole and fractional decimal
  values and unsigned 32-bit limits;
- exact AS112 and AMT registry boundaries and their exclusion from global and
  public classification;
- `ipv4_try_class` non-throwing contract versus `ipv4_class`;
- a full first-octet sweep from `0` through `255` for classes A through E;
- a malformed-value matrix that exercises every classifier without raising;
- octet-list validation, immutability, and rejection paths;
- special-range neighbourhood boundaries for private, shared, loopback,
  link-local, IETF, documentation, six-to-four, benchmark, multicast, and
  reserved space;
- a deterministic 2048-value strided integer round-trip with classification
  invariants across global, private, broadcast, and registry predicates.

`tests/data_ipv4_parse_slice3_extra_test.rbl` adds 5 more tests:

- an exhaustive sweep of all 256 octet values in each of the four positions,
  including leading-zero rejection for every generated variant;
- integer round-trip neighbourhoods at every byte and signed-32-bit boundary,
  plus rejection of out-of-range and fractional neighbours;
- an extended malformed-text matrix with invisible/control bytes, Unicode
  separators, full-width digits, and alternate numeric prefixes;
- exact failure messages for list formatting, integer coercion, and class
  contexts;
- classification parity across canonical text, octet-list, and integer forms
  for private, shared, loopback, link-local, documentation, benchmark,
  multicast, reserved, AS112, and AMT space.

All suites are passing:

- `tests/data_ipv4_parse_test.rb` — 17 tests
- `tests/data_ipv4_parse_hardening_test.rbl` — 12 tests
- `tests/data_ipv4_parse_slice2_edge_test.rbl` — 10 tests
- `tests/data_ipv4_parse_slice3_hardening_test.rbl` — 12 tests
- `tests/data_ipv4_parse_slice3_extra_test.rbl` — 5 tests

## Verification

```
ops-core/verify.sh data_ipv4_parse exits 0
```

No core blockers were encountered.
