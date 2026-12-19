# data_human_bytes

Pure-Redblue helpers for formatting byte counts as human-readable text and
parsing that text back to integer byte counts. The package has no FFI, native
shims, or external processes.

Concept id: `data_data_human_bytes`

## API

### `format_bytes(value, options, precision)`

Formats a whole, non-negative byte count. The default output uses base 1024
with IEC symbols (`B`, `KiB`, `MiB`, ...) and two decimal places.

```redblue
expect data_human_bytes.format_bytes(0) to be "0 B"
expect data_human_bytes.format_bytes(512) to be "512 B"
expect data_human_bytes.format_bytes(1024) to be "1 KiB"
expect data_human_bytes.format_bytes(1536) to be "1.5 KiB"
expect data_human_bytes.format_bytes(1048576) to be "1 MiB"
```

Select base 1000 with an options record, a numeric base, or option text. All
three forms below produce the same result:

```redblue
expect data_human_bytes.format_bytes(1000, {base: 1000}) to be "1 KB"
expect data_human_bytes.format_bytes(1000, 1000) to be "1 KB"
expect data_human_bytes.format_bytes(1000, "base=1000") to be "1 KB"
expect data_human_bytes.format_bytes(1500000, {base: 1000}) to be "1.5 MB"
```

`options` may also be a precision number or a record with these fields:

- `base`: `1000` or `1024`.
- `binary`: `yes` or `no` (an alias for base 1024 or 1000).
- `precision` / `decimals`: fractional digits, default `2`, capped at `12`.
- `space`: `yes` or `no` for the separator before the unit, default `yes`.

A third positional argument overrides the precision.

```redblue
expect data_human_bytes.format_bytes(1536, {precision: 0}) to be "2 KiB"
expect data_human_bytes.format_bytes(1536, {precision: 1}) to be "1.5 KiB"
expect data_human_bytes.format_bytes(1536, {base: 1000}) to be "1.54 KB"
expect data_human_bytes.format_bytes(1536, {base: 1000, space: no}) to be "1.54KB"
expect data_human_bytes.format_bytes(1536, nothing, 3) to be "1.5 KiB"
```

Rounding is deterministic half-up. A value that rounds up across a unit
boundary is promoted, so `format_bytes(999999, {base: 1000})` is `"1 MB"`.

### `format_bytes_binary(value, options)`

Always formats with base 1024 and IEC symbols. The second argument is an
optional precision, precision text, or options record.

```redblue
expect data_human_bytes.format_bytes_binary(1536) to be "1.5 KiB"
expect data_human_bytes.format_bytes_binary(1536, 0) to be "2 KiB"
expect data_human_bytes.format_bytes_binary(1536, {precision: 1}) to be "1.5 KiB"
```

### `humanize_size(value, options, precision)`

Alias for `format_bytes` with the same arguments.

```redblue
expect data_human_bytes.humanize_size(1536) to be "1.5 KiB"
expect data_human_bytes.humanize_size(1000, {base: 1000}) to be "1 KB"
```

### `parse_bytes(text, options)`

Parses a human-readable size into an integer number of bytes. Units are
inferred from the text, so both SI and IEC units are accepted. A bare number
is interpreted as bytes.

```redblue
expect data_human_bytes.parse_bytes("1 B") to be 1
expect data_human_bytes.parse_bytes("1 KB") to be 1000
expect data_human_bytes.parse_bytes("1 KiB") to be 1024
expect data_human_bytes.parse_bytes("1.5 KiB") to be 1536
expect data_human_bytes.parse_bytes("1.5 MB") to be 1500000
expect data_human_bytes.parse_bytes("2 GiB") to be 2147483648
expect data_human_bytes.parse_bytes("1e3 B") to be 1000
```

Unit matching is case-insensitive and accepts long names and plurals such as
`kilobyte`, `kilobytes`, `mebibyte`, and `mebibytes`. Spaces, underscores, and
hyphens inside a unit are ignored.

An options argument can force the base used for ambiguous SI symbols:

```redblue
expect data_human_bytes.parse_bytes("1 KB", {base: 1024}) to be 1024
expect data_human_bytes.parse_bytes("1 KB", "binary") to be 1024
expect data_human_bytes.parse_bytes("1 KB", {base: 1000}) to be 1000
```

Explicit IEC symbols such as `KiB` always keep their binary meaning.

### `parse_bytes_binary(text, options)`

Parses with base 1024 forced for ambiguous SI symbols such as `KB`.

```redblue
expect data_human_bytes.parse_bytes_binary("1 KB") to be 1024
expect data_human_bytes.parse_bytes_binary("1.5 KiB") to be 1536
expect data_human_bytes.parse_bytes_binary("1.5 MiB") to be 1572864
```

## Validation and limits

- Negative input is rejected, including `"-1 KB"`.
- Empty, non-text, and non-numeric values are rejected.
- Unknown units such as `"12 XB"` are rejected.
- Values above `9007199254740991` (`2^53 - 1`) are rejected as overflow so
  every returned byte count is an exact interpreter integer.
- Parsing returns the nearest integer byte count with deterministic half-up
  rounding when a valid decimal representation does not land exactly on a
  whole byte, as in `"1.21 KiB"` -> `1239`.
- Formatting rejects negative, fractional, non-numeric, and overflowing byte
  counts.
- Precision is capped at 12 decimal places.

## Lossy boundary

`format_bytes` rounds to the configured number of decimal places. Therefore
`parse_bytes(format_bytes(n))` is exact only when `n` is representable in the
chosen unit at that precision. In particular, every `n` that is an exact
multiple of the selected unit (for example multiples of `1024` or `1000`)
round-trips exactly at any supported precision.

Values that are not exact multiples are rounded. For example:

```redblue
expect data_human_bytes.format_bytes(1537) to be "1.5 KiB"
expect data_human_bytes.parse_bytes("1.5 KiB") to be 1536
expect data_human_bytes.parse_bytes(data_human_bytes.format_bytes(1234)) to be 1239
```

A result may differ from the original by up to half of the last displayed
place in the chosen unit. Increase `precision` to narrow the lossy interval;
there is no loss for values whose scaled value terminates within `precision`
digits. Formatting near the maximum exact integer may also round upward to a
value outside the exact integer range; parse those rounded strings only when
the target value stays within `9007199254740991`.

## Tests

Run from the package directory:

```bash
rb test tests/data_human_bytes_test.rbl
```

The suite covers nominal formatting and parsing for both bases, precision and
rounding boundaries, unit aliases, round-trips for exact unit multiples,
lossy non-multiples, and rejection of negative, malformed, unknown-unit, and
overflowing inputs.

## Attribution

Unit naming and formatting conventions are informed by Rust `humansize`
(MIT), the JS `bytes` package (MIT), Python `humanfriendly` (MIT), and Go
`dustin/go-humanize` (MIT). This is an independent pure-Redblue
implementation and contains no upstream source code, FFI, or native shim.

## License

MIT
