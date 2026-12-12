# net_dns_packet

Pure-Redblue RFC 1035 DNS wire helpers for name labels, packet headers, and record type names.

## API

All byte values are represented as a list of numbers in the range 0-255, in network byte order.

### `encode_qname(domain)`

Encodes a presentation-format domain name into DNS wire format. A trailing dot is accepted, the root name is encoded as `[0]`, and invalid names return an empty list.

```redblue
import net_dns_packet
say net_dns_packet.encode_qname("example.com")
// [7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0]
```

### `decode_qname(wire, start)`

Decodes a DNS wire-format name. `start` is optional and defaults to `0`. Compression pointers are followed, including pointers that appear after earlier labels. Malformed names, truncated labels, pointer loops, and out-of-range offsets return `nothing`.

```redblue
import net_dns_packet
say net_dns_packet.decode_qname([7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0])
// example.com
```

### `build_header(id, flags, qdcount, ancount, nscount, arcount)`

Builds the 12-byte DNS header with 16-bit big-endian fields. The first argument may instead be a record containing header fields. Records may provide either a raw `flags` value or flag fields (`qr`, `opcode`, `aa`, `tc`, `rd`, `ra`, `z`, `rcode`). Count aliases include `qd`, `an`, `ns`, and `ar`.

```redblue
import net_dns_packet
say net_dns_packet.build_header(4660, 33152, 1, 0, 0, 0)
// [18, 52, 129, 128, 0, 1, 0, 0, 0, 0, 0, 0]
```

### `record_type_name(record_type)`

Maps a numeric DNS record type to its mnemonic. Unknown numeric types use the RFC 3597 `TYPE####` form. Known text mnemonics are normalized to uppercase.

```redblue
import net_dns_packet
say net_dns_packet.record_type_name(28)      // AAAA
say net_dns_packet.record_type_name(65000)   // TYPE65000
```

### `validate_domain(domain)`

Returns `yes` or `no`. The validator enforces RFC 1035 label and wire-length limits, LDH labels plus underscores, optional trailing dots, and the root name. A wildcard `*` is accepted as a complete label.

```redblue
import net_dns_packet
say net_dns_packet.validate_domain("_sip._tcp.example.com")  // yes
say net_dns_packet.validate_domain("bad..example")           // no
```

## Tests

Run from the package directory:

```bash
rb test tests/net_dns_packet_test.rb
```

## License

MIT
