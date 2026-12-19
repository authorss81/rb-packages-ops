# net_cidr_ops

Pure-Redblue IPv4 and IPv6 CIDR operations: parsing, network and broadcast
normalization, containment, overlap detection, and overflow-safe host counts.
IPv4 and IPv6 are kept in separate families and are never mixed.

Host bits are masked to the network address by default. Pass a strict flag to
reject blocks whose address is not already the network address. Prefix lengths
are checked against `0..32` for IPv4 and `0..128` for IPv6.

## API

All functions accept CIDR text such as `"192.168.1.5/24"` or
`"2001:db8::1/64"`, a record previously returned by `parse_cidr`, or a bare
address with an optional prefix argument. Invalid input returns `nothing`
(predicates return `no`). Canonical CIDR text must not contain whitespace, and
non-text/non-record values such as numbers, booleans, and lists are rejected.

### `parse_cidr(value, prefix, strict)`

Returns a normalized block record or `nothing`. The optional `prefix` argument
supplies the prefix separately. The optional `strict` argument may be `yes`, or
a record such as `{strict: yes}` / `{reject_host_bits: yes}`, to reject host
bits instead of masking them.

The record exposes `family`, `address`, `prefix`, `network`, `broadcast`,
`first`, `last`, `host_count`, `host_count_text`, `canonical`, and `cidr`.
IPv4 host counts are numbers; IPv6 host counts are exact decimal text so values
through `/0` (2^128) never overflow.

```redblue
set block to net_cidr_ops.parse_cidr("192.168.1.5/24")
say block.network     // 192.168.1.0
say block.broadcast   // 192.168.1.255
say block.host_count  // 256
say block.cidr        // 192.168.1.0/24

net_cidr_ops.parse_cidr("192.168.1.5/24", nothing, yes) // nothing
```

`try_parse_cidr` is an alias that returns `nothing` on failure.
`parse_cidr_result` returns `{ok: yes, family, block}` or
`{ok: no, family, error}`. `parse_cidr_strict` raises a runtime error on
invalid input.

### `network_addr(value, prefix, strict)` and `broadcast_addr(value, prefix, strict)`

Return the first (network) or last (broadcast) address of the block as text.

```redblue
net_cidr_ops.network_addr("10.20.30.40/12")   // 10.16.0.0
net_cidr_ops.broadcast_addr("10.20.30.40/12") // 10.31.255.255
net_cidr_ops.network_addr("2001:db8::1/64")   // 2001:db8::
```

### `contains_addr(block, address, prefix)`

Returns `yes` when the address, or the whole nested block, lies inside `block`.
The families must match; an IPv6 address is never contained by an IPv4 block
and vice versa. `contains` is an alias.

```redblue
net_cidr_ops.contains_addr("0.0.0.0/0", "255.255.255.255")   // yes
net_cidr_ops.contains_addr("10.0.0.0/8", "2001:db8::1")      // no
net_cidr_ops.contains_addr("2001:db8::/32", "2001:db8:1::/48") // yes
```

### `overlaps(left, right, left_prefix, right_prefix)`

Returns `yes` when two blocks share at least one address. Families must match.

```redblue
net_cidr_ops.overlaps("2001:db8::/32", "2001:db8:1::/48") // yes
net_cidr_ops.overlaps("10.0.0.0/8", "11.0.0.0/8")         // no
```

### `host_count(value, prefix, strict)` and `host_count_text(...)`

Return the total number of addresses in the block. IPv4 results are exact
numbers up to 2^32. IPv6 results are decimal text up to 2^128, avoiding integer
overflow. `host_count_text` always returns text.

```redblue
net_cidr_ops.host_count("192.168.1.0/24") // 256
net_cidr_ops.host_count("::/0")           // "340282366920938463463374607431768211456"
```

### Helpers

- `family_of(value, prefix, strict)` returns `"ipv4"`, `"ipv6"`, or `nothing`.
- `cidr_to_text(value, prefix, strict)` returns canonical `network/prefix` text.
- `is_valid_cidr(value, prefix, strict)` returns `yes` or `no`.

## Special cases

- `/0` spans the entire family address space.
- `/32` and `/128` are single-address blocks.
- `/31` has exactly two addresses; both endpoints are contained.
- Host-bit addresses normalize to their network form by default.
- Prefixes outside the family range (`/33` for IPv4, `/129` for IPv6) are
  rejected.

## Attribution

Follows RFC 791, RFC 4291, RFC 4632, and RFC 5952. Built on the pure-Redblue
`net_ipv4_cidr` and `net_ipv6_cidr` packages and informed by Python
`ipaddress` (PSF-2.0), Go `net/netip` (BSD-3-Clause), and Rust `std::net` /
`ipnet` (MIT OR Apache-2.0).

## License

MIT
