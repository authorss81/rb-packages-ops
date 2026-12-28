# sys_bytesize

Pure Redblue helpers for parsing and formatting human-readable byte sizes and
durations. No host FFI or external runtime dependencies are used.

Concept id: `sys_sys_bytesize`

## Install

```toml
[dependencies]
sys_bytesize = "0.1.0"
```

```redblue
import sys_bytesize
```

## Byte sizes

Sizes are stored as bytes. Both common unit systems are accepted:

| System | Base | Examples |
| :--- | :--- | :--- |
| SI decimal | 1000 | `KB`, `MB`, `GB`, `TB`, `PB`, `EB`, `ZB`, `YB` |
| IEC binary | 1024 | `KiB`, `MiB`, `GiB`, `TiB`, `PiB`, `EiB`, `ZiB`, `YiB` |
| SI bits | 1000 | `bit`, `Kbit`, `Mbit`, `Gbit`, `Tbit`, `Pbit`, `Ebit`, `Zbit`, `Ybit` |
| IEC bits | 1024 | `bit`, `Kibit`, `Mibit`, `Gibit`, `Tibit`, `Pibit`, `Eibit`, `Zibit`, `Yibit` |

Unit matching is case-insensitive, ignores spaces, underscores, and hyphens,
and accepts singular or plural long names such as `kilobyte`, `kilobytes`, and
`kibibytes`. A unit made entirely of separators (for example `-` or `_`) is
rejected rather than being treated as a missing byte unit. Plain numbers are
always interpreted as bytes.

### `parse_size(size)`

Returns the number of bytes represented by `size`. `size` may be a number
(bytes) or text such as `"1.5 MB"`, `"2 GiB"`, `"8 bit"`, or `"1 Kibit"`.
Whitespace between the number and unit is optional, signs are accepted, and
scientific notation works.

```redblue
expect sys_bytesize.parse_size("1 KB") to be 1000
expect sys_bytesize.parse_size("1 KiB") to be 1024
expect sys_bytesize.parse_size("1.5 MB") to be 1500000
expect sys_bytesize.parse_size("1 Kbit") to be 125
expect sys_bytesize.parse_size(4096) to be 4096
```

Numeric text accepts an optional leading sign, a decimal point with digits on
both sides when present (`.5` is also accepted), and scientific notation with
a digit-bearing exponent. Malformed numbers such as `1.`, `1..2`, `1e`, `1e+`,
or `1e-` are rejected. An optional UTF-8 BOM at the start of the text is
ignored.

Malformed text, unknown units, non-finite numbers, out-of-range conversions,
and non-text/non-number values raise a catchable runtime error. Size text is
capped at 1,048,576 characters and unit names at 1,024 characters.

### `format_size(size, options)`

Formats a size as human-readable text. The default is SI decimal output with
up to two fractional digits and a space before the unit.

```redblue
expect sys_bytesize.format_size(0) to be "0 B"
expect sys_bytesize.format_size(1500) to be "1.5 KB"
expect sys_bytesize.format_size(1000000) to be "1 MB"
expect sys_bytesize.format_size(1536) to be "1.54 KB"
```

`options` may be a mode name, an explicit unit name, or a record:

- `"decimal"` / `"si"`: 1000-based units (default).
- `"binary"` / `"iec"`: 1024-based units displayed as `KiB`, `MiB`, and so on.
- `"bits"`: format the value as bits.
- A unit name such as `"KB"`, `"KiB"`, `"MB"`, or `"bit"`: force that unit.
- A record with optional fields:
  - `binary`: `yes` or `no`.
  - `base`: `1000` or `1024`.
  - `bits`: `yes` to format as bits.
  - `precision` / `decimals`: number of fractional digits (default `2`).
  - `space`: `yes` or `no` for the separator before the unit.
  - `unit`: explicit unit name.
  - `units`: `"si"`, `"iec"`, `"decimal"`, `"binary"`, or `"bits"`.

```redblue
expect sys_bytesize.format_size(1536, "binary") to be "1.5 KiB"
expect sys_bytesize.format_size(1000, "bits") to be "8 Kbit"
expect sys_bytesize.format_size(1500, { precision: 0 }) to be "2 KB"
expect sys_bytesize.format_size(1500, { space: no }) to be "1.5KB"
expect sys_bytesize.format_size(1536, { unit: "KiB" }) to be "1.5 KiB"
```

Negative values keep their sign. Values that round up across a unit boundary
are promoted, so `999999` bytes formats as `1 MB` rather than `1000 KB`.

### `to_bytes(value, unit)` and `to_bits(value, unit)`

`to_bytes` converts a value to bytes. With a text value the unit may be
embedded in the text; with a number the optional second argument supplies the
unit. `to_bits` does the same conversion but reports bits, multiplying byte
units by eight.

```redblue
expect sys_bytesize.to_bytes(1, "KB") to be 1000
expect sys_bytesize.to_bytes("1.5 MiB") to be 1572864
expect sys_bytesize.to_bytes({ value: 2, unit: "KB" }) to be 2000
expect sys_bytesize.to_bits(1) to be 8
expect sys_bytesize.to_bits("1 Kbit") to be 1000
```

### `compare_sizes(left, right)`

Compares two sizes after converting both to bytes. Returns `-1`, `0`, or `1`.

```redblue
expect sys_bytesize.compare_sizes("1 KB", "1000 B") to be 0
expect sys_bytesize.compare_sizes("1 KiB", "1 KB") to be 1
expect sys_bytesize.compare_sizes("512 B", "1 KB") to be -1
```

## Durations

Durations are stored as seconds, and may be fractional. `parse_duration`
accepts numbers, text, and records. The duration grammar accepts:

- Compact components: `"1h30m"`, `"2d3h4m5s"`, `"1.5h"`, `"500ms"`.
- Spaced or worded components: `"1 hour 30 minutes"`, `"2 days, 3 hours"`,
  `"1 day and 2 hours"`.
- Clock notation: `"MM:SS"` or `"HH:MM:SS"`, for example `"1:30"` and
  `"01:30:05"`. Hours and minutes must be whole numbers; the final seconds
  component may be fractional, as in `"1:30.5"`.
- ISO 8601 durations: `"P1DT2H3M4S"`, `"PT0.5S"`, `"P2W"`. Separators are
  tolerated between completed components (`"P1D T2H"`, `"P1Y,2M,3D"`), but not
  inside a component (`"P 1D"`, `"P1 D"`, `"PT 1H"`) or after the final
  component (`"P1D,"`).

Supported units include nanoseconds (`ns`), microseconds (`us`, `µs`, `μs`),
milliseconds (`ms`), seconds (`s`), minutes (`m`), hours (`h`), days (`d`),
weeks (`w`), months (`mo`, treated as 30 days), and years (`y`, treated as
365 days). A leading sign applies to the whole duration. A bare number is
interpreted as seconds.

### `parse_duration(duration, unit)`

```redblue
expect sys_bytesize.parse_duration(90) to be 90
expect sys_bytesize.parse_duration("1h30m") to be 5400
expect sys_bytesize.parse_duration("2 days 3 hours 4 minutes 5 seconds") to be 183845
expect sys_bytesize.parse_duration("500ms") to be 0.5
expect sys_bytesize.parse_duration("1µs") to be 0.000001
expect sys_bytesize.parse_duration("P1DT2H3M4S") to be 93784
expect sys_bytesize.parse_duration("01:30:05") to be 5405
expect sys_bytesize.parse_duration("-1h30m") to be -5400
expect sys_bytesize.parse_duration(2, "h") to be 7200
expect sys_bytesize.parse_duration({ minutes: 2, seconds: 30 }) to be 150
expect sys_bytesize.parse_duration({ months: 1, years: 1 }) to be 34128000
```

Duration records recognise `weeks`, `days`, `hours`, `minutes`, `seconds`,
`milliseconds`, `microseconds`, `nanoseconds`, `months` (30 days), and `years`
(365 days), plus the `{ value, unit }` form. An optional UTF-8 BOM at the start
of text is ignored. Clock hours/minutes and scientific notation inside clock
parts are rejected; ISO component order, uniqueness, week isolation, and
fraction placement are validated.

Malformed text, unknown units, non-finite values, out-of-range results, and
unsupported value types raise a catchable runtime error. Duration text is
capped at 1,048,576 characters and unit names at 1,024 characters.

Consecutive bare numbers separated only by whitespace, such as `1 000s` or
`1 2m`, are rejected as ambiguous digit-grouping rather than being silently
summed. Each component should carry its own unit (for example `1h 30m`), while
a single bare number remains a seconds value.

### `format_duration(seconds, options)`

The default compact form uses the largest useful units and omits zero
components. Subsecond values are shown in `ms`, `us`, or `ns` as appropriate.
The default fractional precision is three digits.

```redblue
expect sys_bytesize.format_duration(0) to be "0s"
expect sys_bytesize.format_duration(90) to be "1m 30s"
expect sys_bytesize.format_duration(3661) to be "1h 1m 1s"
expect sys_bytesize.format_duration(90061) to be "1d 1h 1m 1s"
expect sys_bytesize.format_duration(-90) to be "-1m 30s"
expect sys_bytesize.format_duration(1.5) to be "1.5s"
expect sys_bytesize.format_duration(0.5) to be "500ms"
```

`options` may be a mode name, an explicit unit name, or a record:

- `"short"` / `"compact"`: compact form (default).
- `"long"` / `"words"`: long unit names joined with `and`.
- `"clock"`: `HH:MM:SS` form.
- `"iso"` / `"iso8601"`: ISO 8601 duration form.
- An explicit unit such as `"ms"`, `"s"`, `"m"`, `"h"`, or `"d"`.
- A record with optional fields:
  - `precision` / `decimals`: fractional digits (default `3`).
  - `max_units`: maximum number of components to emit (`0` means all).
  - `space`: `yes` or `no` between each number and unit.
  - `mode` / `units`: mode name or explicit unit.
  - `unit`: explicit unit.
  - `long`, `clock`, `iso`: boolean shortcuts for those modes.

```redblue
expect sys_bytesize.format_duration(90, "long") to be "1 minute and 30 seconds"
expect sys_bytesize.format_duration(90, "clock") to be "00:01:30"
expect sys_bytesize.format_duration(90061, "iso") to be "P1DT1H1M1S"
expect sys_bytesize.format_duration(90061, { max_units: 2 }) to be "1d 1h"
expect sys_bytesize.format_duration(90, { precision: 0 }) to be "1m 30s"
expect sys_bytesize.format_duration(90, "m") to be "1.5m"
expect sys_bytesize.format_duration(5400, { unit: "h", space: yes }) to be "1.5 h"
```

## Hardening and limits

Slice 3 hardening keeps the public API and all original behaviour intact while
adding strict numeric-token validation, optional BOM tolerance, finite and
range guards, plain-number clock components, month/year duration record fields,
and bounded text/unit lengths. Incomplete exponent markers such as `1e-` are
rejected instead of being reinterpreted as unit text, and separator-only units
are rejected rather than silently becoming bytes. An optional UTF-8 BOM is
also stripped from plain numeric duration text before an explicit unit is
applied, and the raw text-length cap runs before the explicit-unit fast path.
Empty or whitespace-only size unit options are treated as omitted rather than
silently forcing byte units. Both unit systems, all bit forms, plural and
separator-insensitive names, negative values, rounding promotion,
long/clock/ISO duration modes, and option records remain supported.

The canonical source is `src/sys_bytesize.rbl`; the existing
`src/sys_bytesize.rb` file and module links remain supported and mirror the same
implementation.

## Attribution

API conventions and unit semantics are modelled on the MIT-licensed JavaScript
`bytes` package, Python `humanfriendly`, and Rust `humansize` projects, plus
the BSD-3-Clause Go `time.ParseDuration` grammar and ISO 8601 duration
notation. The implementation is original pure Redblue with no copied source
and no FFI.
