# data_duration_parse — pkg-data-275

Package: `packages/data_duration_parse`
Concept: `data_data_duration_parse`

## Scope

Implemented a pure-Redblue Go-style duration parser and formatter with signed
int64 nanosecond bounds. Public API: `parse_duration`, `format_duration`,
`duration_to_nanos`, and `validate_duration`.

## Behavior

- Supported units are exactly `ns`, `us`, `ms`, `s`, `m`, and `h`.
- One optional leading `-` or `+` applies to the entire duration.
- Fractional components are truncated toward zero using exact decimal string
  arithmetic (`1.2345678901s` -> `1234567890` ns, `0.1ns` -> `0` ns).
- Empty input, bare numbers, embedded whitespace, repeated signs, unknown
  units, malformed decimals, and non-text input raise catchable errors.
- Sums are checked against the signed int64 range before conversion, so
  `999999999999h` and `9223372036854775808ns` report overflow instead of
  wrapping.
- Formatting emits canonical whitespace-free strings such as `1h30m`,
  `1s500ms`, `-2s500ms`, and `0s`; every formatted value parses back to the
  same nanosecond count.

## Attribution

Grammar follows Go `time.ParseDuration` (BSD-3-Clause), informed by Rust
`humantime` (MIT OR Apache-2.0) and Python `pytimeparse` (MIT). Implementation
is original pure Redblue with no FFI, native shims, or external processes.

## Verification

- `rb test packages/data_duration_parse/tests/data_duration_parse_test.rbl`:
  11/11 passing, exit 0.
- `rb lint` passes for source and tests.
- `ops-core/verify.sh data_duration_parse target-repo`: exit 0.

No `[BLOCKED_BY_CORE]` issues were encountered.
