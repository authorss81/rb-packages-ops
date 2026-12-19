# data_duration_parse

Pure Redblue Go-style signed duration parsing and formatting. Durations are
returned as signed integer nanoseconds.

## API

```redblue
import data_duration_parse to D

D.parse_duration("1h30m")        // 5400000000000
D.parse_duration("250ms")        // 250000000
D.parse_duration("-2.5s")        // -2500000000
D.format_duration(-2500000000)   // "-2s500ms"
D.duration_to_nanos("1h30m")     // 5400000000000
D.validate_duration("1h30m")     // yes
D.validate_duration("10")        // no
```

- `parse_duration(text)` parses a signed duration string into integer
  nanoseconds.
- `format_duration(nanos)` formats signed integer nanoseconds as a canonical,
  round-trippable string.
- `duration_to_nanos(value)` parses text or validates a numeric nanosecond
  count.
- `validate_duration(value)` returns `yes` or `no` without raising.

## Grammar

Supported units are exactly `ns`, `us`, `ms`, `s`, `m`, and `h`. Components may
be adjacent (`1h30m`) and may appear in any order; repeated units are summed.
An optional single leading `-` or `+` applies to the whole duration.

Fractional components are accepted (`1.5h`, `.5s`, `0.000000001s`) and are
truncated toward zero to whole nanoseconds using exact decimal arithmetic.
Bare numbers without a unit, empty input, embedded whitespace, repeated signs,
unknown units, malformed decimals, and values outside the signed int64
nanosecond range are rejected with catchable errors.

Formatting uses the largest applicable units without whitespace, for example
`"1h30m"`, `"1m30s"`, `"1s500ms"`, `"1us500ns"`, `"0s"`, and `"-2s500ms"`.

## Range

Values are checked against `-9223372036854775808` through
`9223372036854775807` nanoseconds before being returned; overflow raises an
error instead of wrapping. Redblue numbers are IEEE-754 doubles, so magnitudes
above `2^53 - 1` are range-checked exactly but represented with the host's
available numeric precision.

## Attribution

The grammar and unit semantics are modelled on Go `time.ParseDuration`
(BSD-3-Clause), with API inspiration from Rust `humantime` (MIT OR
Apache-2.0) and Python `pytimeparse` (MIT). This implementation is original
pure Redblue with no C or Rust FFI shims.
