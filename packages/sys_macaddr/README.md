# sys_macaddr

Pure Redblue parsing, validation, normalization, and formatting for 48-bit MAC
addresses and 64-bit EUI identifiers. No FFI, native shims, or external
processes are used.

## Supported notation

- Colon-separated: `00:1a:2b:3c:4d:5e`, `00:1a:2b:3c:4d:5e:6f:70`
- Hyphen-separated: `00-1a-2b-3c-4d-5e`, `00-1a-2b-3c-4d-5e-6f-70`
- Cisco dotted: `001a.2b3c.4d5e`, `001a.2b3c.4d5e.6f70`
- Dot-separated octets: `00.1a.2b.3c.4d.5e`, `00.1a.2b.3c.4d.5e.6f.70`
- Bare hexadecimal: `001A2B3C4D5E`, `001A2B3C4D5E6F70`

All accepted inputs normalize to lowercase colon-separated text. The separator
style must be consistent, every group must have the same width, and the result
must contain exactly six or eight octets.

## API

### `parse_mac(value)`

Parses a textual MAC/EUI address and returns its canonical lowercase
colon-separated form. Raises a catchable runtime error for invalid input.

```redblue
expect M.parse_mac("00:1A:2B:3C:4D:5E") to be "00:1a:2b:3c:4d:5e"
```

### `normalize_mac(value)`

Alias for `parse_mac`; returns canonical text.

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
- `is_broadcast(value)` recognizes `ff:ff:ff:ff:ff:ff` and its 8-octet
  all-ones equivalent.
- `is_zero(value)` recognizes all-zero addresses.
- `is_eui48(value)` and `is_eui64(value)` report the parsed width.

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
