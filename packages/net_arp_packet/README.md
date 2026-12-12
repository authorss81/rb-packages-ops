# net_arp_packet

Pure-Redblue Ethernet II and ARP/RARP frame codec. It parses and builds the
classic Ethernet/IPv4 form with 6-byte MAC addresses and 4-byte IPv4 addresses,
using exact big-endian 16-bit fields. No FFI shims or host libraries are used.

The canonical source entry is `src/net_arp_packet.rbl`; the original
`src/net_arp_packet.rb` remains as a byte-for-byte mirror for existing callers.

## Wire model

All values are lists of byte numbers from `0` to `255`; text input is accepted
as UTF-8 bytes. A built Ethernet II frame is a byte list. ARP packets are
28 bytes before Ethernet padding, and ARP frames are 42 bytes before padding.
Ethernet padding after the ARP packet is reported separately.

## API

### `parse_ethernet(frame)`

Parses a 14-byte Ethernet II header and, for EtherType `0x0806` (ARP) or
`0x8035` (RARP), the ARP payload. The result includes `destination_mac`,
`source_mac`, `ethertype`, `ethertype_name`, raw `payload`, parsed `arp`,
`is_arp`, `is_rarp`, `frame_length`, `padding`, `padding_length`, and
`has_padding`.

Frames shorter than 14 bytes raise a `truncated Ethernet header` error. ARP or
RARP frames whose payload is shorter than 28 bytes raise a distinct
`truncated ARP payload` error. Frames between 42 and 59 bytes are accepted and
marked `undersized`; frames at least 60 bytes are full-size.

```redblue
set frame to net_arp_packet.parse_ethernet(wire)
say frame.source_mac_text
say frame.arp.sender_ip_text
```

### `parse_arp(packet)`

Parses an ARP or RARP packet. The result includes `hardware_type`,
`protocol_type`, `hardware_length`, `protocol_length`, `opcode`,
`opcode_name`, `sender_mac`, `sender_ip`, `target_mac`, `target_ip`, and their
short RFC 826 aliases `sha`, `spa`, `tha`, and `tpa` plus Scapy-style `hwsrc`,
`psrc`, `hwdst`, and `pdst`. Text renderings are available as
`sender_mac_text`, `sender_ip_text`, `target_mac_text`, and `target_ip_text`.
When the input is a complete Ethernet ARP frame, `parse_arp` detects the frame
wrapper and parses the inner ARP packet.

The parser derives the required packet length from the declared hardware and
protocol address lengths, rejects zero or oversized lengths, and reports bytes
after the ARP fields as `padding`. Short fixed headers raise a
`truncated ARP header` error; short address fields raise a
`truncated ARP packet` error.

```redblue
set arp to net_arp_packet.parse_arp([0, 1, 8, 0, 6, 4, 0, 1, 170, 187, 204, 221, 238, 255, 192, 168, 1, 10, 0, 0, 0, 0, 0, 0, 192, 168, 1, 1])
say arp.opcode_name        // REQUEST
say arp.sender_ip_text     // 192.168.1.10
```

### `build_arp(...)`

Builds an ARP packet as a byte list. The canonical full form is:

```redblue
net_arp_packet.build_arp(hardware_type, protocol_type, hardware_length, protocol_length, opcode, sender_mac, sender_ip, target_mac, target_ip)
```

The same function also accepts a record, a 5-argument form
`(opcode, sender_mac, sender_ip, target_mac, target_ip)`, and a 4-argument form
`(sender_mac, sender_ip, target_mac, target_ip)` with opcode 1. Record fields
may use the long names above or the aliases `htype`, `ptype`, `hlen`, `plen`,
`oper`, `sha`, `spa`, `tha`, and `tpa`. MAC and IPv4 fields accept either byte
lists or text such as `"00:1a:2b:3c:4d:5e"` and `"192.168.1.10"`.

Only the standard 6-byte hardware and 4-byte protocol address lengths can be
built; other lengths raise an `unsupported hardware address length` or
`unsupported protocol address length` error.

```redblue
set wire to net_arp_packet.build_arp({
    opcode: 1,
    sender_mac: "00:1a:2b:3c:4d:5e",
    sender_ip: "192.168.1.10",
    target_mac: "00:00:00:00:00:00",
    target_ip: "192.168.1.1"
})
```

### `build_ethernet(...)`

Builds an Ethernet II frame as a byte list. The positional form is
`(destination_mac, source_mac, ethertype, payload)`. A record form accepts
`destination_mac`, `source_mac`, `ethertype`, and `payload` (with common
aliases). If the payload is an ARP record, it is encoded automatically and the
EtherType defaults to ARP.

A record may request padding with `padding` (a pad-byte count or explicit
bytes), `min_length`/`pad_to`, or `pad: yes` to reach the 60-byte Ethernet
minimum without the frame check sequence.

```redblue
set frame_wire to net_arp_packet.build_ethernet({
    destination_mac: "ff:ff:ff:ff:ff:ff",
    source_mac: "00:1a:2b:3c:4d:5e",
    payload: arp_record,
    min_length: 60
})
```

### `is_gratuitous_arp(value)`

Returns `yes` when the sender IPv4 address equals the target IPv4 address. The
argument may be a parsed ARP record, a raw ARP packet, or an Ethernet frame.
The two-argument form `is_gratuitous_arp(sender_ip, target_ip)` compares two
IPv4 values directly. Invalid input returns `no`.

### `checksum_valid(value)`

ARP and Ethernet II frames have no checksum field, so a valid ARP packet or ARP
frame returns `yes`. If the Ethernet payload is IPv4 (`0x0800`), the IPv4
header checksum is validated. A two-argument form accepts an expected 16-bit
Internet checksum for a raw byte block.

### Formatting helpers

`mac_to_text(value)` renders a canonical lowercase colon-separated MAC address.
`ipv4_to_text(value)` renders dotted-decimal IPv4 text.

## Errors

Malformed input raises a package-prefixed runtime error through `assert`. The
messages distinguish a short Ethernet header, a short ARP payload inside an
Ethernet frame, a short ARP fixed header, truncated ARP address fields, zero or
oversized declared address lengths, and unsupported builder address lengths.

## Hardening notes

The Slice 2 suite adds malformed-input and specification coverage on top of the
original nominal tests:

- Ethernet frame detection is structural, so `parse_arp` unwraps ARP/RARP
  frames whose opcode is outside the classic `1..4` range (for example
  `OPCODE_5` or `OPCODE_65535`) and still reports Ethernet padding separately.
- `checksum_valid` treats structurally valid ARP and RARP packets as valid
  regardless of opcode, while IPv4 payload validation now checks the header
  version nibble as well as the IHL and checksum.
- `is_gratuitous_arp` never raises on malformed input; truncated frames, bad
  field types, non-IPv4 address lengths, and text that is not a dotted quad all
  return `no`.
- ARP packets with non-classic hardware or protocol address lengths (`hlen`
  1..64, `plen` 1..64) parse successfully and expose text renderings only for
  the classic 6/4 form.
- `build_ethernet` rejects fractional or negative pad counts and minimum frame
  lengths instead of silently adding an unintended number of bytes.
- MAC text input accepts colon, hyphen, Cisco dotted, and bare 12-hex forms;
  dotted-decimal IPv4 text is range-checked, and malformed values raise the
  usual package-prefixed errors.

The Slice 3 suite adds defence-in-depth for hostile text and boundary inputs:

- Text MAC and IPv4 parsing now trims only ASCII space, tab, carriage return,
  and line feed. Unicode whitespace such as NBSP, U+2003, U+2028, U+2029, and
  U+3000, along with zero-width spaces and byte-order marks, is rejected
  instead of being silently stripped.
- Text inputs are bounded before splitting or per-character scanning, so
  oversized hostile strings fail quickly. MAC and IPv4 hex/digit scanning also
  rejects fullwidth and non-ASCII lookalike characters.
- `parse_arp` unwraps complete Ethernet ARP/RARP frames of any total length,
  including short non-classic frames (`hlen`/`plen` other than 6/4) that are
  shorter than the classic 42-byte frame.
- The two-argument `checksum_valid` validates that the expected checksum is a
  whole number in `0..65535` before comparing it. IPv4 header validation covers
  option-bearing headers with IHL greater than 5.
- ARP address-length parsing is exercised at the `1` and `64` boundaries, and
  Ethernet size classification is pinned at 42, 43, 59, 60, 61, and 64 bytes.
- `build_ethernet` bounds numeric and explicit padding as well as `min_length`
  to a 65535-byte frame budget, so hostile counts fail quickly instead of
  consuming unbounded memory. The exact 65535-byte boundary remains buildable.
- Deterministic mutation and round-trip stress tests check parser invariants for
  300 corrupted frames and 100 random text/list builds without relying on any
  external randomness source.

The edge hardening suite closes remaining gaps around non-classic address
lengths inside Ethernet frames:

- `checksum_valid` and `is_gratuitous_arp` now recognise short and padded
  ARP/RARP Ethernet frames whose declared hardware length is not 6, including
  frames shorter than the classic 42-byte IPv4 ARP frame. `parse_ethernet`
  still rejects such frames because Ethernet II ARP emission uses the classic
  6/4 form, while `parse_arp` continues to unwrap them.
- `build_ethernet` enforces the 65535-byte frame budget for the payload itself,
  so wrapping an oversized payload fails even when no padding is requested.
- Numeric `pad` flags, odd-length one's-complement checksum operands, empty
  checksum blocks, and integral-float address lists are covered directly.

## Tests

Run from the package directory:

```bash
rb test tests/net_arp_packet_test.rb
rb test tests/net_arp_packet_test.rbl
rb test tests/net_arp_packet_hardening_test.rbl
rb test tests/net_arp_packet_hardening2_test.rbl
rb test tests/net_arp_packet_slice3_hardening_test.rbl
rb test tests/net_arp_packet_edge_hardening_test.rbl
```

## Attribution

Protocol behaviour follows RFC 826 (ARP), RFC 903 (RARP), the Ethernet II frame
format, and RFC 7042 IANA address conventions. The implementation is informed
by Linux `net/ipv4/arp.c` (GPL-2.0), Scapy's ARP/Ether layers (GPL-2.0), and Go
hardware-address handling (BSD-3-Clause). This package is original pure Redblue
code with no copied upstream source and no FFI.

## License

MIT
