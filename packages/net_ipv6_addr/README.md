# net_ipv6_addr

Pure-Redblue IPv6 address utilities for parsing RFC 4291 text, expanding it to
eight hextets, compressing it with RFC 5952 rules, and recognizing loopback and
link-local addresses.

## API

IPv6 addresses are represented as a list of eight integers in the range
`0` to `65535`, one per 16-bit group. Text input may use `::` compression,
uppercase hex digits, surrounding whitespace, and an embedded IPv4 tail such as
`::ffff:192.168.1.10`.

### `parse_ipv6(address)`

Parses IPv6 text into a list of eight hextets. Invalid text, zone identifiers,
CIDR prefixes, and malformed embedded IPv4 tails return `nothing`.

```redblue
say net_ipv6_addr.parse_ipv6("2001:db8::1")
// [8193, 3512, 0, 0, 0, 0, 0, 1]

say net_ipv6_addr.parse_ipv6("::ffff:192.168.1.10")
// [0, 0, 0, 0, 0, 65535, 49320, 266]
```

### `format_ipv6(value)`

Formats a parsed hextet list or IPv6 text as eight zero-padded, lowercase
hextets separated by colons. Invalid input returns `nothing`.

```redblue
say net_ipv6_addr.format_ipv6("2001:db8::1")
// 2001:0db8:0000:0000:0000:0000:0000:0001
```

### `compress_ipv6(value)`

Formats a parsed hextet list or IPv6 text in the shortest canonical form. It
removes leading zeros, replaces the longest run of two or more zero groups with
`::`, and chooses the leftmost run when there is a tie. Invalid input returns
`nothing`.

```redblue
say net_ipv6_addr.compress_ipv6("2001:0db8:0000:0000:0000:0000:0000:0001")
// 2001:db8::1

say net_ipv6_addr.compress_ipv6("0000:0000:0000:0000:0000:0000:0000:0000")
// ::
```

### `is_loopback(value)`

Returns `yes` only for `::1`. Invalid input returns `no`.

```redblue
say net_ipv6_addr.is_loopback("::1")   // yes
say net_ipv6_addr.is_loopback("::2")   // no
```

### `is_link_local(value)`

Returns `yes` for addresses in the `fe80::/10` link-local range. Invalid input
returns `no`.

```redblue
say net_ipv6_addr.is_link_local("fe80::1")    // yes
say net_ipv6_addr.is_link_local("2001:db8::1") // no
```

## Tests

Run from the package directory:

```bash
rb test tests/net_ipv6_addr_test.rb
```

## Attribution

The implementation follows RFC 4291 and RFC 5952 and is informed by Python's
`ipaddress` module (PSF-2.0) and Go's `net/netip` package (BSD-3-Clause).

## License

MIT
