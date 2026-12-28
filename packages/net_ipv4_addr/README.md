# net_ipv4_addr

Pure-Redblue IPv4 address utilities for parsing dotted-decimal text, converting
between addresses and unsigned 32-bit integers, and recognizing non-global and
special-use ranges.

## API

### `parse_ipv4(address)`

Parses strict dotted-decimal text into a list of four integer octets. Only ASCII
space (`0x20`) padding at the outer edges is accepted; tabs, newlines, other
control characters, NBSP, BOM, and Unicode whitespace are rejected. Raw input
longer than 31 characters is rejected before trimming or splitting. Each octet
must be a decimal number from `0` to `255` with no leading zero (except the
single digit `0`), and exactly four octets are required. Invalid input returns
`nothing`.

```redblue
say net_ipv4_addr.parse_ipv4("192.168.1.10")
// [192, 168, 1, 10]

say net_ipv4_addr.parse_ipv4("256.0.0.1")
// nothing
```

### `ipv4_to_u32(value)`

Converts an address to its unsigned 32-bit integer value. The input may be
dotted-decimal text, an octet list returned by `parse_ipv4`, or an integer
already in the range `0` to `4294967295`. Invalid input returns `nothing`.

```redblue
say net_ipv4_addr.ipv4_to_u32("192.168.1.10")
// 3232235786

say net_ipv4_addr.ipv4_to_u32([10, 0, 0, 1])
// 167772161
```

### `u32_to_ipv4(value)`

Formats an unsigned 32-bit integer as dotted-decimal text. The value must be a
whole number from `0` to `4294967295`; other input returns `nothing`.

```redblue
say net_ipv4_addr.u32_to_ipv4(3232235786)
// 192.168.1.10

say net_ipv4_addr.u32_to_ipv4(4294967295)
// 255.255.255.255
```

### `is_private_ipv4(value)`

Returns `yes` when the address is non-global or special-use: RFC 1918 private
ranges (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`), loopback
(`127.0.0.0/8`), link-local (`169.254.0.0/16`), this-host (`0.0.0.0/8`), CGNAT
(`100.64.0.0/10`, including `100.100.100.200`), IETF protocol assignments
(`192.0.0.0/24`), documentation (`192.0.2.0/24`, `198.51.100.0/24`,
`203.0.113.0/24`), 6to4 relay (`192.88.99.0/24`), benchmarking
(`198.18.0.0/15`), multicast (`224.0.0.0/4`), and reserved (`240.0.0.0/4`,
including `255.255.255.255`). The input takes the same forms as `ipv4_to_u32`.
Returns `nothing` for malformed or unparseable input (distinct from `no`, which
means a valid globally routable address), so callers must not treat malformed
input as public. Compare explicitly with `is yes` / `is no` if an allowlist
decision depends on the result.

```redblue
say net_ipv4_addr.is_private_ipv4("10.1.2.3")    // yes
say net_ipv4_addr.is_private_ipv4("8.8.8.8")     // no
say net_ipv4_addr.is_private_ipv4("not-an-ip")   // nothing
say net_ipv4_addr.is_private_ipv4(3232235786)    // yes
```

## Tests

Run from the package directory:

```bash
rb test tests/net_ipv4_addr_test.rb
```

## License

MIT
