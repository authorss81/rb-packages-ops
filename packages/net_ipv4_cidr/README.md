# net_ipv4_cidr

Pure-Redblue IPv4 address parsing and CIDR subnet arithmetic. Addresses use
strict dotted-decimal text with four octets in the range `0` to `255`.
Leading zeroes, signed values, whitespace inside an octet, IPv6 text, zone
identifiers, and malformed prefixes are rejected. Surrounding ASCII space,
tab, carriage return, and line feed are trimmed; other Unicode whitespace is
rejected rather than silently stripped.

## API

### `parse_ip(value)`

Parses an IPv4 address into a list of four integer octets. A CIDR suffix is
accepted and validated, but only the address part is returned. Lists of four
octets and unsigned 32-bit integers are also accepted. When an explicit prefix
argument and an embedded CIDR suffix are both present they must agree; a
mismatch returns `nothing`. Invalid input returns `nothing`.

```redblue
import net_ipv4_cidr
say net_ipv4_cidr.parse_ip("192.168.1.10")
// [192, 168, 1, 10]

say net_ipv4_cidr.parse_ip("192.168.1.10/24")
// [192, 168, 1, 10]

say net_ipv4_cidr.parse_ip("192.168.01.1")
// nothing
```

### `parse_cidr(value, prefix)`

Parses CIDR text such as `"192.168.1.10/24"` into a record. The second argument
is optional and can supply the prefix separately, for example
`parse_cidr("192.168.1.10", 24)`. A bare address is treated as a `/32` host
route. Prefix lengths must be whole numbers from `0` to `32`. If the value
already contains a CIDR suffix and an explicit prefix is also supplied, the two
prefixes must agree; otherwise `nothing` is returned.

The slash part may also be a contiguous netmask such as `255.255.255.0` or a
hostmask such as `0.0.0.255`. Host bits in the address are preserved in `ip`
and masked out in `network`.

List forms and records are accepted as blocks too. `parse_cidr([10, 20, 30, 40],
12)`, `parse_cidr(["10.20.30.40/12", 12])`, and
`parse_cidr({ip: "10.20.30.40", cidr: "10.16.0.0/12"})` all build the same
`10.16.0.0/12` block. The second element of a two-element list may be a numeric
prefix, a contiguous netmask, or a hostmask, so
`parse_cidr(["10.20.30.40", "255.240.0.0"])` and
`parse_cidr(["10.20.30.40", "0.0.15.255"])` also build the `/12` block.
A record `cidr` field may likewise be a bare numeric prefix, a complete CIDR
text, or a bare netmask or hostmask, so
`parse_cidr({ip: "10.20.30.40", cidr: "255.240.0.0"})` and
`parse_cidr({ip: "10.20.30.40", cidr: "0.0.15.255"})` build the same `/12`
block. Whenever a prefix is embedded in the value and supplied again
explicitly, the two must agree.

The returned record contains these fields:

| Field | Meaning |
| --- | --- |
| `ip` / `octets` | input address as four octets |
| `address` | input address as dotted-decimal text |
| `prefix` / `prefix_len` | prefix length from `0` to `32` |
| `network` / `network_addr` | network address text |
| `network_octets` | network address octets |
| `network_u32` | network address as unsigned 32-bit integer |
| `broadcast` / `broadcast_addr` | broadcast address text |
| `broadcast_octets` | broadcast address octets |
| `broadcast_u32` | broadcast address as unsigned 32-bit integer |
| `mask` / `netmask` | dotted-decimal netmask |
| `mask_octets` / `mask_u32` | netmask octets and integer |
| `host_mask` / `hostmask` | dotted-decimal hostmask |
| `host_mask_octets` / `host_mask_u32` | hostmask octets and integer |
| `size` / `num_addresses` | number of addresses in the block |
| `canonical` | `yes` when the input address equals the network address |
| `cidr` | canonical `network/prefix` text |

```redblue
set net to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
say net.network       // 192.168.1.0
say net.broadcast     // 192.168.1.255
say net.mask          // 255.255.255.0
say net.size          // 256
say net.canonical     // no
```

Invalid input returns `nothing`.

### `network_addr(value, prefix)` and `broadcast_addr(value, prefix)`

Return the network or broadcast address as dotted-decimal text. They accept
CIDR text, a record returned by `parse_cidr`, an address with an optional
second prefix argument, or a bare address (treated as `/32`). Invalid input
returns `nothing`.

```redblue
say net_ipv4_cidr.network_addr("10.20.30.40/12")   // 10.16.0.0
say net_ipv4_cidr.broadcast_addr("10.20.30.40/12") // 10.31.255.255
say net_ipv4_cidr.network_addr("192.168.1.77", 24) // 192.168.1.0
```

Integer and octet variants are available as `network_addr_u32`,
`broadcast_addr_u32`, `network_addr_octets`, and `broadcast_addr_octets`.

### `contains(cidr, address, prefix)`

Returns `yes` when the address lies inside the CIDR block, otherwise `no`.
Malformed input is simply not contained. The query may be an address, a
`parse_cidr` record, or another CIDR block; a block query is contained only
when its whole range fits inside the outer block. An optional third argument
supplies the outer prefix.

```redblue
say net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.77") // yes
say net_ipv4_cidr.contains("192.168.1.0/24", "192.168.2.1")  // no
say net_ipv4_cidr.contains("10.0.0.0/8", "10.20.0.0/16")     // yes
```

### Additional helpers

- `format_ip(value)` formats text, octets, or a 32-bit integer as dotted text.
- `ip_to_u32(value)` converts an address to an unsigned 32-bit integer.
- `u32_to_ip(value)` formats an unsigned 32-bit integer as dotted text.
- `prefix_to_mask(value)` converts a prefix length to dotted netmask text.
- `mask_to_prefix(value)` converts a netmask or hostmask to a prefix length.
- `cidr_to_text(value, prefix)` returns canonical `network/prefix` text.
- `is_valid_cidr(value, prefix)` returns `yes` or `no`.

All helpers return `nothing` for invalid input, except predicates that return
`no`.

## Validation and limits

Text is capped at 256 raw characters and 64 characters after ASCII trimming
before any dotted-quad or prefix scanning, so oversized input fails quickly
instead of exhausting the interpreter step budget. Prefix text is capped at 64
raw characters. Only the four ASCII whitespace characters are trimmed at text
boundaries; non-breaking, line-separator, ideographic, and other Unicode spaces
are not treated as surrounding whitespace. Records whose `ip`/`address` field
contains CIDR text are validated against an explicit record prefix, a record
`cidr` field, or an explicit `parse_cidr`/`parse_ip` prefix argument using the
same agreement rule (including nested record forms and netmask/hostmask
suffixes). `parse_ip({ip: "1.2.3.4/24", cidr: "1.2.3.0/16"})` therefore returns
`nothing`, while a matching record `cidr` field returns the four octets.
Record prefix fields, nested records, and two-element `[address, prefix]` list
forms must also agree with an explicit prefix. Block-shaped records that carry
an address plus an explicit prefix field or embedded CIDR (for example
`{octets: [1, 2, 3, 4], prefix: 24}`) are accepted consistently by every
helper, including `u32_to_ip` and `prefix_to_mask`; bare-address records such
as `{ip: "1.2.3.4"}` remain rejected by those block-only helpers, and records
containing only a `prefix` field remain rejected by `prefix_to_mask`. Two-element list prefixes may be
written as numeric prefixes, netmasks, or hostmasks, and `parse_ip` derives the
effective prefix from a list block so that a conflicting record `cidr` field is
rejected. `parse_ip` applies the same record-prefix agreement even when no
explicit prefix argument is supplied, so
`parse_ip({ip: "1.2.3.4/24", prefix: 16})` returns `nothing`. A record with a
plain address and an explicit prefix argument is still built using that
argument. Records that carry only a `cidr` text field are accepted as complete
blocks, and a separate prefix field is honored for `cidr`-only records such as
`{cidr: "1.2.3.4", prefix: 24}`. A record that carries both an `ip`/`address`
field and a valid `cidr` field must have the CIDR prefix agree with any record
prefix or explicit prefix argument; a conflict returns `nothing`. Control
characters and non-ASCII digits are rejected rather than interpreted as
separators or numbers. Numeric inputs whose magnitude exceeds `2^53` are
rejected before integral, mask, or prefix checks, so precision loss and
non-finite values cannot leak into address or subnet arithmetic.

## Tests

Run from the package directory:

```bash
rb test tests/net_ipv4_cidr_test.rb
rb test tests/net_ipv4_cidr_edge_test.rbl
rb test tests/net_ipv4_cidr_consistency_test.rbl
rb test tests/net_ipv4_cidr_hardening_test.rbl
rb test tests/net_ipv4_cidr_slice3_test.rbl
rb test tests/net_ipv4_cidr_slice3_extra_test.rbl
rb test tests/net_ipv4_cidr_slice3_final_test.rbl
rb test tests/net_ipv4_cidr_slice3_cidr_fields_test.rbl
rb test tests/net_ipv4_cidr_slice3_hardening_test.rbl
rb test tests/net_ipv4_cidr_slice3_stress_test.rbl
rb test tests/net_ipv4_cidr_slice3_edge_cases_test.rbl
rb test tests/net_ipv4_cidr_slice3_adversarial_test.rbl
rb test tests/net_ipv4_cidr_slice3_final_edge_test.rbl
rb test tests/net_ipv4_cidr_slice3_new_edges_test.rbl
rb test tests/net_ipv4_cidr_slice3_gap_test.rbl
rb test tests/net_ipv4_cidr_slice3_uncovered_edges_test.rbl
rb test tests/net_ipv4_cidr_slice3_overflow_test.rbl
rb test tests/net_ipv4_cidr_slice3_final_review_test.rbl
rb test tests/net_ipv4_cidr_slice3_resume_hardening_test.rbl
rb test tests/net_ipv4_cidr_slice3_review_fixes_test.rbl
rb test tests/net_ipv4_cidr_slice3_resume_final_test.rbl
```

## Attribution

The implementation follows RFC 791, RFC 1519, and RFC 4632. Behaviour is
informed by Python's `ipaddress` module (PSF-2.0), Go's `net/netip` package
(BSD-3-Clause), and the Rust `ip-cidr` crate (BSL-1.0). The implementation is
original pure Redblue with no FFI or host-language shims.

## License

MIT
