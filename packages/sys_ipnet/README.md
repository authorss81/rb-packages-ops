# sys_ipnet

Pure Redblue IPv4/IPv6 address and CIDR arithmetic. Addresses are parsed and
stored in their native byte width (4 bytes for IPv4, 16 bytes for IPv6), so
network, broadcast, mask, containment, and overlap calculations never require
128-bit host integers and never overflow. IPv4 and IPv6 are separate families
and are never silently mixed.

Concept id: `sys_sys_ipnet`

## Import

```redblue
import sys_ipnet to IP
```

## API

### `parse_ip(value, prefix)` and `parse_cidr(value, prefix)`

Parse an address or CIDR block and return a block record. `parse_ip` and
`parse_cidr` both accept a bare address, `address/prefix` text, a two-element
`[address, prefix]` list, or a previously returned block. A bare address gets
the host prefix (`/32` for IPv4, `/128` for IPv6). Invalid input raises a
catchable `Runtime` error whose message begins with a stable code such as
`sys_ipnet[prefix_out_of_range]:`.

```redblue
set net to IP.parse_cidr("10.0.0.0/8")
expect net.network to be "10.0.0.0"
expect net.prefix to be 8
expect IP.contains(net, "10.1.2.3") to be yes
```

The record exposes `family`, `version`, `width`, `address`, `prefix`,
`prefix_len`, `prefix_length`, `bits`, `network`, `network_addr`, `first`,
`broadcast`, `broadcast_addr`, `last`, `mask`, `netmask`, `host_mask`,
`hostmask`, `cidr`, `canonical`, `size`, `host_count`, `host_count_text`,
`octets`, `groups`, `bytes`, `network_bytes`, `broadcast_bytes`, and
`mask_bytes`. IPv4 `octets` are the four decimal octets; IPv6 `octets` and
`groups` are the eight hextets. `octets` is an independent list copy, so
changing it in place cannot rewrite `bytes`, `groups`, or any other field.

Non-throwing variants are available as `try_parse_cidr`, `try_parse_ip`,
`parse_cidr_result`, and `parse_ip_result`. A result record is
`{ok: yes, family, block}` or `{ok: no, code, error_code, error, detail,
family}`.

### `contains(block, address, prefix)`

Returns `yes` when the address, or the whole CIDR block, lies inside `block`.
The families must match. `contains_addr` is an alias. The optional third
argument supplies a prefix for the outer block; a prefix that conflicts with a
parsed block record's own prefix is rejected. Block records are re-canonicalized
from their address/CIDR metadata and verified against every stored byte, mask,
and text field before membership or overlap checks. Membership uses the parsed
network/broadcast byte bounds and does not rebuild masks or text.

```redblue
expect IP.contains("0.0.0.0/0", "255.255.255.255") to be yes
expect IP.contains("10.0.0.0/8", "10.1.2.3") to be yes
expect IP.contains("10.0.0.0/8", "2001:db8::1") to be no
expect IP.contains("2001:db8::/32", "2001:db8:1::/48") to be yes
```

### `network_addr(value, prefix)` and `broadcast_addr(value, prefix)`

Return the first (network) or last (broadcast) address as canonical text, or
`nothing` for invalid input. For IPv4, `/31` returns both addresses in the
two-address block and `/32` returns the same host for both. IPv6 `/127` and
`/128` behave the same way.

```redblue
expect IP.network_addr("192.168.1.42/24") to be "192.168.1.0"
expect IP.broadcast_addr("192.168.1.42/24") to be "192.168.1.255"
expect IP.broadcast_addr("192.168.1.0/31") to be "192.168.1.1"
expect IP.broadcast_addr("192.168.1.7/32") to be "192.168.1.7"
```

### `prefix_mask(value, family)`

Return the contiguous netmask text for a prefix or block. With no family the
function defaults to IPv4 for prefixes `0..32` and IPv6 above `/32`. Pass
`"ipv4"`, `"ipv6"`, `4`, or `6` (or the widths `32`/`128`) to choose
explicitly. It also accepts CIDR text and block records.

```redblue
expect IP.prefix_mask(8) to be "255.0.0.0"
expect IP.prefix_mask(24) to be "255.255.255.0"
expect IP.prefix_mask(64, "ipv6") to be "ffff:ffff:ffff:ffff::"
expect IP.prefix_mask("2001:db8::/64") to be "ffff:ffff:ffff:ffff::"
```

### `overlaps(left, right, left_prefix, right_prefix)`

Returns `yes` when two blocks of the same family share at least one address.

### `contains_result(...)` and `overlaps_result(...)`

Tri-state versions of `contains` and `overlaps`. They return
`{ok: yes, value: yes}` or `{ok: yes, value: no}` for valid inputs (including
differing families, which is a definite `no`), and
`{ok: no, value: no, code, error_code, detail}` for malformed, oversized, or
conflicting input such as a conflicting outer prefix. The boolean helpers
remain fail-closed and return `no` in that case, while callers that must
distinguish a negative answer from an invalid query can inspect `code`.

```redblue
set block to IP.parse_cidr("10.0.0.0/8")
expect IP.overlaps_result(block, "10.0.0.0/16", 8, nothing).value to be yes
expect IP.overlaps_result(block, "10.0.0.0/16", 16, nothing).ok to be no
expect IP.overlaps_result(block, "10.0.0.0/16", 16, nothing).code to be "prefix_conflict"
```

## Special cases

- `/0` spans the entire family space.
- `/31` and `/127` are two-address point-to-point blocks.
- `/32` and `/128` are single-host blocks.
- IPv4-mapped IPv6 literals such as `::ffff:192.168.1.1` remain IPv6.
- Truncated, leading-zero, out-of-range, and overlong octets/hextets are
  rejected with structured catchable errors.
- Prefixes above the family limit produce `prefix_out_of_range`; non-decimal
  or fractional prefixes produce `prefix_invalid`. Decimal prefixes are checked
  from their exact decimal text rather than through a lossy float conversion.
- Record metadata is validated across all supplied address, network, CIDR, and
  prefix aliases; malformed or conflicting metadata is rejected.

## License

MIT
