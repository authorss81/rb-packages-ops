# net_http_status — Implementation Ledger

Package: `packages/net_http_status` (pkg-fix-352)
Concept: `net_net_http_status`

## Canonical entry

- `src/net_http_status.rbl` is the single canonical pure Redblue
  implementation.
- `src/net_http_status.rb` is a symlink to `src/net_http_status.rbl`, so the
  legacy `.rb` entry name shares the exact same source of truth and cannot
  drift.
- `modules/net_http_status.rbl`, `modules/net_http_status.rb`, and the
  `tests/modules/` links resolve to that single source (and repository-root
  `modules/` symlinks are present for both names).

## Behavior

- `status_reason_phrase(code)` returns the IANA/RFC 9110 reason phrase for all
  62 registered codes (100 through 511, including 103, 208, 226, 305, 308, 422,
  425, 429, 431, 451, 506, 508, 510, and 511), or `nothing` for unassigned or
  invalid codes.
- No mutable module-level lookup table is declared or exported; registered
  codes map to fresh primitive string literals inside a private helper.
- `is_status_code(code)` accepts finite integral values in `100..599`,
  including integral floats such as `200.0`; it rejects fractions, non-finite
  values, arbitrary-precision out-of-range integers, strings, records, lists,
  booleans, and `nothing` without raising.
- `is_success_status` classifies 2xx, `is_redirect_status` classifies 3xx, and
  `is_error_status` classifies 4xx and 5xx. All three validate the input first
  and fail closed with `no`.
- Validation checks finiteness and range before the integer modulo check,
  avoiding lossy conversion of huge integers and removing any dependency on
  `math.floor` (so a caller module cannot shadow it).
- Lookup is stateless and returns primitive strings/nothing, so repeated calls
  cannot alias or mutate caller values.

## Tests

- Existing `tests/net_http_status_test.rb` remains unchanged and passes.
- `tests/net_http_status_hardening_test.rbl` covers an exhaustive 62-entry
  registry fixture and all codes in `100..599`, duplicate-code detection, rare
  registered phrases, boundaries, fractional/near-integer values, huge
  integers, invalid types, NaN/+/-Infinity construction attempts and public-contract
  non-finite/non-number probes across every public helper, class consistency across
  all boundaries, and registry/output mutation isolation.
