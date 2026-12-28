# net_ipv6_cidr

Pure-Redblue IPv6 address and CIDR prefix toolkit. It parses strict RFC 4291
literals, formats canonical lowercase RFC 5952 text, derives network masks and
boundaries, and answers containment questions without using host networking.

IPv6 addresses are represented as a list of eight integers in the range `0` to
`65535`, one per 16-bit hextet. CIDR values are records containing the host
address, prefix length, canonical network, first and last addresses, network
mask, and host mask.

## API

### `parse_ipv6(address)`

Parses an IPv6 literal into eight hextets. Hex digits are case-insensitive, and
ASCII space, tab, carriage return, and line feed around the literal are trimmed.
Unicode whitespace is not trimmed and is rejected. Embedded IPv4 tails such as
`::ffff:192.168.1.10` are accepted. Zone identifiers, CIDR suffixes, malformed
groups, multiple `::` compressions, and empty hextets are rejected with typed
`net_ipv6_cidr: <kind>: <detail>` runtime errors.

```redblue
say net_ipv6_cidr.parse_ipv6("2001:DB8::A")
// [8193, 3512, 0, 0, 0, 0, 0, 10]
```

`try_parse_ipv6(address)` returns `nothing` instead of raising, and
`parse_ipv6_result(address)` returns `{ok, groups}` or `{ok, kind, detail}`.

### `format_ipv6(value)`

Formats text or a hextet list as lowercase compressed RFC 5952 text. The longest
run of two or more zero hextets becomes `::`, with ties resolved leftmost.
IPv4-mapped addresses use dotted-quad notation, for example
`::ffff:192.168.1.10`. CIDR text, CIDR records, and `[address, prefix]` blocks
are also accepted; the address (not the network) is formatted. Only the
`::ffff:0:0/96` mapped range uses dotted-quad output.

```redblue
say net_ipv6_cidr.format_ipv6("2001:0DB8:0:0:0:0:0:1")
// 2001:db8::1

say net_ipv6_cidr.format_ipv6("2001:db8::1/64")
// 2001:db8::1
```

`format_ipv6_expanded(value)` emits all eight zero-padded hextets.

### `parse_cidr6(value, prefix)`

Parses `address/prefix` text, a bare address (default `/128`), a record, a
`[address, prefix]` list, or an explicit prefix argument. It returns a record
with fields including `address`, `groups`, `prefix`, `network`, `first`, `last`,
`mask`, `host_mask`, `size`, `canonical`, and `cidr`. Prefix lengths outside
`0` to `128`, leading-zero prefixes, empty parts, and multiple slashes are
rejected with typed errors. A record without a prefix field derives its prefix
from an embedded `/prefix` in its address text or from a `[address, prefix]`
address wrapper; an explicit prefix field or `cidr` field still takes
precedence. A record with only a `cidr` text field plus an explicit prefix
field applies that prefix, and nested address records keep their own CIDR
prefix instead of falling back to `/128`.

```redblue
set block to net_ipv6_cidr.parse_cidr6("2001:db8::1/64")
say block.network   // 2001:db8::
say block.last      // 2001:db8::ffff:ffff:ffff:ffff
say block.cidr      // 2001:db8::/64
```

`try_parse_cidr6(value, prefix)` returns `nothing` instead of raising, and
`parse_cidr6_result(value, prefix)` returns the typed result record.

### `contains(cidr, address, prefix)`

Returns `yes` when an address or nested block lies inside the CIDR block and `no`
otherwise. Malformed membership queries return `no`. The first argument may be
text, a record, or a `[address, prefix]` list; the optional third argument
supplies the block prefix when the first argument is a bare address.

```redblue
say net_ipv6_cidr.contains("::/0", "2001:db8::1")        // yes
say net_ipv6_cidr.contains("2001:db8::1/128", "2001:db8::2") // no
say net_ipv6_cidr.contains("2001:db8::/32", "2001:db8:1::/48") // yes
```

### `prefix_mask(prefix)`

Returns the canonical network mask for a prefix length from `0` to `128`.

```redblue
say net_ipv6_cidr.prefix_mask(64)  // ffff:ffff:ffff:ffff::
say net_ipv6_cidr.prefix_mask(128) // ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff
```

`prefix_mask_groups(prefix)` returns the mask as eight hextets,
`host_mask(prefix)` returns the complement, and `host_mask_groups(prefix)`
returns the complement as eight hextets.

### `normalize(value)`

Returns canonical text for an address or canonical `network/prefix` text for a
CIDR value. CIDR-bearing record address fields, including an embedded
`/prefix`, a `[address, prefix]` wrapper, or a nested record wrapper, normalize
to the network form; plain address records and bare `cidr` fields without a
prefix stay as bare addresses.

```redblue
say net_ipv6_cidr.normalize("::FFFF:C0A8:010A")
// ::ffff:192.168.1.10

say net_ipv6_cidr.normalize("2001:DB8::1/64")
// 2001:db8::/64
```

## Tests

```bash
rb test tests/net_ipv6_cidr_test.rb
rb test tests/net_ipv6_cidr_slice2_extra_test.rbl
rb test tests/net_ipv6_cidr_slice2_hardening_test.rbl
rb test tests/net_ipv6_cidr_edge_test.rbl
rb test tests/net_ipv6_cidr_slice2_stress_test.rbl
rb test tests/net_ipv6_cidr_slice3_hardening_test.rbl
rb test tests/net_ipv6_cidr_slice3_spec_stress_test.rbl
```

The original suite pins the nominal API, and the Slice 2 suites add RFC 5952
compression and tie-breaking, ASCII-only trimming, CIDR-aware formatting,
record prefix derivation, typed malformed-input errors, every prefix length,
nested CIDR record wrappers, and deterministic stress invariants. Slice 3 adds
RFC 5952 appendix-style vectors, IPv4-mapped CIDR golden boundaries, record and
list error taxonomy, explicit-prefix precedence, exact nibble masks, and
just-outside adjacent-address checks for every prefix length.

## Attribution

The implementation follows RFC 4291, RFC 5952, and RFC 4632 and is informed by
Python's `ipaddress` module (PSF-2.0) and Go's `net/netip` package
(BSD-3-Clause). The code is an original pure-Redblue implementation with no FFI
or native shims.

## License

MIT
