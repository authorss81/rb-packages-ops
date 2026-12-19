# sys_macaddr

Pure Redblue parsing, validation, normalization, and formatting for 48-bit MAC
addresses and 64-bit EUI identifiers. No FFI, native shims, or external
processes are used.

## Supported notation

- Colon-separated: `00:1a:2b:3c:4d:5e`, `00:1a:2b:3c:4d:5e:6f:70`
- Hyphen-separated: `00-1a-2b-3c-4d-5e`, `00-1a-2b-3c-4d-5e-6f-70`
- Cisco dotted: `001a.2b3c.4d5e`, `001a.2b3c.4d5e.6f70` (four hex digits per group)
- Bare hexadecimal: `001A2B3C4D5E`, `001A2B3C4D5E6F70`

All accepted inputs normalize to lowercase colon-separated text. The separator
style must be consistent, every group must have the same width, and the result
must contain exactly six or eight octets. Colon and hyphen notations use
two-digit octet groups; dot notation is restricted to Cisco four-digit groups.

## API

### `parse_mac(value)`

Parses a textual MAC/EUI address and returns its canonical lowercase
colon-separated form. Raises a catchable runtime error for invalid input.

```redblue
expect M.parse_mac("00:1A:2B:3C:4D:5E") to be "00:1a:2b:3c:4d:5e"
```

### `normalize_mac(value)`

Alias for `parse_mac`; returns canonical text.

### `try_parse(value)` and `parse_result(value)`

`try_parse` returns canonical text for valid input and `nothing` for invalid
input. Both accept text or lists of octets. `parse_result` never raises: it
catches every failure class (`Error`, `Runtime`, `Io`, `Limit`), normalizes
unexpected failures to `code: "internal_error"`, and returns a structured
record so malformed input is never conflated with a false or missing value:

- success: `{ok: yes, value: "00:1a:2b:3c:4d:5e", code: nothing, detail: nothing, error: nothing}`
- failure: `{ok: no, value: nothing, code: "invalid_hex", detail: "...", error: "..."}`

```redblue
expect M.try_parse("001A.2B3C.4D5E") to be "00:1a:2b:3c:4d:5e"
expect M.try_parse("not-a-mac") to be nothing
set result to M.parse_result("not-a-mac")
expect result.ok to be no
expect result.code to be "invalid_hex"
```

### `format_mac(value)`

Accepts either textual notation or a list of 6 or 8 octets and returns canonical
lowercase colon-separated text.

```redblue
expect M.format_mac([0, 26, 43, 60, 77, 94]) to be "00:1a:2b:3c:4d:5e"
```

### `to_bytes(value)`

Accepts textual notation or an octet list and returns the underlying byte list.

```redblue
expect M.to_bytes("001A.2B3C.4D5E") to be [0, 26, 43, 60, 77, 94]
```

### `is_multicast(value)`

Returns `yes` when the least-significant bit of the first octet (the I/G bit) is
set. Returns `no` for malformed input.

```redblue
expect M.is_multicast("ff:ff:ff:ff:ff:ff") to be yes
expect M.is_multicast("00:00:00:00:00:00") to be no
```

### `is_local(value)`

Returns `yes` when the second least-significant bit of the first octet (the U/L
bit) is set, meaning locally administered. Returns `no` for malformed input.

```redblue
expect M.is_local("02:1a:2b:3c:4d:5e") to be yes
expect M.is_local("00:00:00:00:00:00") to be no
```

### Additional helpers

- `is_unicast(value)` recognizes valid addresses whose I/G bit is clear. The
  all-zero address is unicast but is neither multicast nor local.
- `is_broadcast(value)` recognizes the 48-bit broadcast MAC
  `ff:ff:ff:ff:ff:ff`. An eight-octet all-ones EUI-64 value is not a broadcast
  address.
- `is_zero(value)` recognizes all-zero addresses.
- `is_eui48(value)` and `is_eui64(value)` report the parsed width.
- `equal_mac(left, right)` compares canonical octets rather than raw text, so
  differently formatted text or octet lists for the same address compare
  equal. It returns `no` for malformed inputs and never raises. It is
  variable-time.
- `equal_constant_time(left, right)` performs the same canonical 6/8-octet
  comparison with a fixed eight-iteration byte loop that folds width and byte
  differences into one accumulator before deciding. Parsing each input first is
  inherently variable-time and parse failures still return `no` early; use
  `parse_result` to distinguish malformed input from a mismatch. The guarantee
  applies to comparing two valid identifiers, not to hiding the format or
  validity of the supplied inputs.
- `equal` is deprecated and remains only as a backwards-compatible alias for
  the variable-time `equal_mac`.
- `classify(value)` is tri-state: malformed input returns `nothing` (distinct
  from a valid negative flag), valid input returns a record with `ok`, `kind`
  (`"mac48"` or `"eui64"`), `octets`, `multicast`, `unicast`, `local`,
  `locally_administered`, `universally_administered`, `broadcast`, `zero`,
  `eui48`, and `eui64` fields.

```redblue
expect M.equal_mac("00-1A-2B-3C-4D-5E", "001a.2b3c.4d5e") to be yes
expect M.equal_mac([0, 26, 43, 60, 77, 94], "00:1a:2b:3c:4d:5e") to be yes
```

`equal_mac` and the deprecated `equal` alias are variable-time comparisons
intended only for public MAC/EUI identifiers. Do not use them for secrets,
tokens, or authentication values; use `equal_constant_time` or a comparison from
a dedicated crypto package.

## Errors

Validation failures raise catchable runtime errors with stable structured
prefixes:

- `sys_macaddr: invalid_type: ...`
- `sys_macaddr: empty_input: ...`
- `sys_macaddr: invalid_length: expected 6 or 8 octets, got N`
- `sys_macaddr: invalid_group: ...`
- `sys_macaddr: mixed_separator: ...`
- `sys_macaddr: invalid_hex: ...`
- `sys_macaddr: invalid_byte: ...`
- `sys_macaddr: out_of_range: ...`

Surrounding whitespace, mixed separators, wrong octet counts, non-hexadecimal
nibbles, inconsistent group lengths, non-integer bytes, booleans, and values
outside `0..255` are rejected. Non-throwing classifiers return `no` for
malformed input.

Text inputs longer than the maximum supported notation (23 characters) are
rejected with `invalid_length` in constant time before any separator scan or
split, so megabyte-scale inputs cannot stall parsing. User-controlled fragments
echoed in error messages use a strict allowlist: only ASCII letters, digits,
and `._-+/` remain literal, while every other byte — including space, controls,
backslash, quotes, colons, shell metacharacters, and the cross-format
delimiters ``% [ ] { } , = | ; ' ` $`` — is escaped as a printable `\xNN`
sequence and the payload is truncated to a bounded prefix before byte
allocation. Parsed error records additionally require the `sys_macaddr: `
prefix at offset zero, accept only known error codes, and sanitize both
`detail` and `error` fields, so error/detail fields are safe for JSON, line
logs, CSV, logfmt, and shell-delimited output; consumers should still prefer
structured JSON fields and avoid raw shell evaluation. Decimal octets are
validated from exact whole-number comparisons rather than a rounded host float,
so high-precision values such as `255.000000000000000001` are rejected instead
of silently accepted. Decimal magnitude (`0..255`), tiny nonzero fractions, and
whole-number status are bounded before `decimal.to_text` conversion, and only
the scale-zero floor value is converted, so hostile scale/exponent inputs cannot
force huge text allocation. Byte conversion uses the validated normalized
integer text rather than converting the original fractional decimal.
Insignificant leading integer and trailing fractional zeros are stripped before
the length and 38-digit significant caps, so exact whole values with more than
48 characters of zero padding are still accepted. Negative-zero decimals
normalize to integer `0`. Numeric (IEEE-754 double) octets are accepted only
when the represented double is already an exact whole number; use decimal
inputs for exact high-precision validation.
Rejection paths use a guaranteed fail-closed runtime raise (assertion plus an
always-trapping empty-list index with independent numeric/decimal fallbacks),
and internal conversion helpers enforce post-condition checks on octet counts,
octet ranges, and that every canonical octet is lowercase hexadecimal. All
module-level state is declared `constant`.

## Verification

```sh
rb test packages/sys_macaddr/tests/
ops-core/verify.sh sys_macaddr
```

## Attribution

The API is informed by IEEE 802 MAC/EUI terminology, Go `net.ParseMAC`
(BSD-3-Clause), the Rust `eui48` crate (MIT OR Apache-2.0), Python `netaddr`
(BSD-3-Clause), and the npm `macaddr` package (MIT). The implementation is
original pure Redblue.
