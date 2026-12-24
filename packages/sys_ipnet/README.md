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

Parse an address or CIDR block and return a block record. `parse_ip` is
strictly host-only: it accepts a bare address text or a host wrapper without
an explicit prefix and rejects CIDR text, prefix arguments, prefixed lists,
and prefixed records with `prefix_not_allowed`. `parse_cidr` accepts a bare
address, `address/prefix` text, a two-element `[address, prefix]` list, or a
previously returned block. A bare address gets the host prefix (`/32` for
IPv4, `/128` for IPv6). Invalid input raises a catchable `Runtime` error whose
message begins with a stable code such as `sys_ipnet[prefix_out_of_range]:`.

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
`num_addresses`, `octets`, `groups`, `bytes`, `network_bytes`,
`broadcast_bytes`, `mask_bytes`, and `host_mask_bytes`. `size` and
`num_addresses` count all addresses in the block. `host_count` and
`host_count_text` follow Python `ipaddress` `hosts()` semantics: IPv4 blocks
shorter than `/31` exclude the network and broadcast addresses (`/24` has 254
usable hosts, `/0` has 4294967294), while `/31`, `/32`, and all IPv6 blocks
count every address. `octets` is always an independent copy of the 4-byte IPv4
or 16-byte IPv6 address bytes; IPv6 hextets live only in `groups`. Changing
`octets` in place cannot rewrite `bytes`, `groups`, or any other field.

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

Return the contiguous netmask text for a prefix or block. A bare prefix
number or prefix-only record requires an explicit family (`"ipv4"`, `"ipv6"`,
`4`, `6`, `32`, or `128`) or a `family` field; CIDR text and address-bearing
lists or records supply their family directly. Ambiguous bare prefixes return
`nothing`.

```redblue
expect IP.prefix_mask(8, "ipv4") to be "255.0.0.0"
expect IP.prefix_mask(24, "ipv4") to be "255.255.255.0"
expect IP.prefix_mask(64, "ipv6") to be "ffff:ffff:ffff:ffff::"
expect IP.prefix_mask("2001:db8::/64") to be "ffff:ffff:ffff:ffff::"
```

### `overlaps(left, right, left_prefix, right_prefix)`

Returns `yes` when two blocks of the same family share at least one address.

### `contains_result(...)` and `overlaps_result(...)`

Tri-state versions of `contains` and `overlaps`. They return
`{ok: yes, value: yes}` or `{ok: yes, value: no}` for valid inputs (including
differing families, which is a definite `no`), and
`{ok: no, value: no, code, error_code, error, detail, family}` for malformed,
oversized, or conflicting input such as a conflicting outer prefix. The
boolean helpers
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
- Negative prefixes and prefixes above the family limit produce
  `prefix_out_of_range`; non-decimal or fractional prefixes produce
  `prefix_invalid`. Whole numeric prefixes are normalized to integers before
  building record text and fields. Decimal prefixes are checked from their
  exact decimal text rather than through a lossy float conversion, with
  oversized decimal work capped before scanning.
- Text prefixes accept an optional leading `+` sign, reject leading zeros and
  signed negative zero (`-0`), are capped at 24 characters before parsing, and
  reject internal whitespace including `\r`, `\t`, and `\n`; only ordinary
  spaces at the edges are trimmed. CR, LF, tab, and every other control
  character at an edge are rejected with `invalid_character` in permissive
  parsing and with `strict_whitespace` or `strict_character` in strict mode.
- Family metadata accepts the lowercase names `"ipv4"` and `"ipv6"` (with
  optional ordinary-space padding) plus the numeric aliases `4`, `6`, `32`,
  and `128`; case-varied labels are rejected consistently in canonical blocks
  and `prefix_mask`/record metadata.
- Record metadata is validated across all supplied address, network, CIDR, and
  prefix aliases; malformed or conflicting metadata is rejected. Wrapper and
  structured-alias recursion is capped at 16 nested levels, so deeply nested or
  cyclic alias graphs fail with `nesting_too_deep` instead of exhausting the
  host stack.
- Calls are serialized by a single-flight guard and validation state is reset
  on entry and after failures, so interleaved or reentrant calls cannot corrupt
  budgets, caches, or error state; concurrent/reentrant parse calls raise or
  return a structured `invalid_argument` failure rather than racing.
- The `_si_*` helpers are formally published for diagnostics and adversarial
  tests; they validate their direct inputs and bounds before looping.

## License

MIT
