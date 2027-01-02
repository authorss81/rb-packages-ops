# net_arp_packet

Pure-Redblue Ethernet II and ARP/RARP frame codec. It parses and builds the
classic Ethernet/IPv4 form with 6-byte MAC addresses and 4-byte IPv4 addresses,
using exact big-endian 16-bit fields. No FFI shims or host libraries are used.

The single canonical source entry is `src/net_arp_packet.rbl`.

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
RARP payloads use the same declared address-length rules as `parse_arp`, so
frames with non-classic `hlen`/`plen` (1..64) are accepted when structurally
complete. Malformed or truncated ARP/RARP payloads are returned as diagnostic
records with `valid: no`, `arp: nothing`, and `truncated: yes` when the payload
is shorter than declared. Frames shorter than 60 bytes are accepted and marked
`undersized`. Frames whose type field is an IEEE 802.3 length (0..1500) or
reserved value (1501..1535) are validated against the available payload and
zero-padding rules, with malformed frames marked `valid: no`.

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
Because historical `sender_mac`/`sha`/`target_mac`/`tha` aliases preserve the
declared hardware width even for non-classic `hlen` (1..64), parsed records
also expose `sender_mac_length`, `target_mac_length`, `sender_mac_is_mac`,
`target_mac_is_mac`, `sender_mac_is_ethernet`, `target_mac_is_ethernet`, and
`is_classic_widths` so consumers can distinguish true 6-octet Ethernet MACs
from arbitrary-width hardware addresses before formatting or forwarding them.
`parse_arp` parses raw ARP/RARP bytes only and never guesses or strips an
Ethernet header; use `parse_ethernet` for Ethernet frames.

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

By default the builder closes the builder/parser validity invariant for modeled
non-ARP framing so it does not silently emit frames `parse_ethernet` marks
invalid:

- ARP/RARP EtherTypes always validate the full payload structure, declared
  lengths, EtherType/opcode consistency, and final zero padding. ARP/RARP
  frames are never emitted with nonzero padding, even with `allow_malformed`.
- IPv4/IPv6 require at least the minimum header size (20/40 bytes). For an
  otherwise valid header, bytes after the declared IPv4 total length or IPv6
  payload length must be zero; explicit nonzero padding or trailing garbage is
  rejected. Payloads at or above the minimum size whose internal header fields
  are malformed, or whose declared IPv4/IPv6 payload length exceeds the
  available bytes, remain an intentional diagnostic carve-out and are still
  emittable; `parse_ethernet` reports those with `valid: no` /
  `payload_valid: no` / `truncated: yes`.
- IEEE 802.3 length framing (type field `0..1500`) requires a declared length
  in `1..1500` that fits the payload, with only zero bytes after it. Reserved
  type values `1501..1535` are rejected.
- Known standard non-IP EtherTypes are accepted at short lengths and parse as
  valid opaque frames. Other unknown/opaque EtherTypes must produce a frame of
  at least 42 bytes (Ethernet header plus ARP minimum) to be structurally
  valid; shorter unknown frames are rejected by default.

For malformed negative fixtures, record-form callers may explicitly opt in with
`allow_malformed: yes` (or `no`, the default). That bypasses the non-ARP
padding/framing/short-opaque checks above and preserves the raw emitted bytes.
It does not bypass the IPv4/IPv6 minimum header sizes or ARP/RARP structural
validation, which always remain strict. The value must be the boolean `yes` or
`no`; other values raise a builder error.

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

ARP and Ethernet II frames have no checksum field, so a structurally valid ARP
packet or ARP frame returns `yes`. Record-form ARP field records (including
padded or non-classic records returned by `parse_arp(..., "bare")`) are
validated against their own fields and declared raw bytes with explicit
bare-ARP rules instead of being re-sniffed as Ethernet; records mixing ARP and
Ethernet framing fields still fail closed. If the Ethernet payload is IPv4
(`0x0800`), the IPv4 header checksum is validated. IPv6 (`0x86DD`) requires a
complete 40-byte IPv6 header with version 6 and a payload length that fits the
frame. Invalid byte lists, malformed records, and oversized inputs return `no`
rather than raising. A two-argument form accepts an expected 16-bit IPv4 header
checksum and validates that it matches the stored IPv4 header checksum field;
ARP/RARP, IPv6, unknown EtherTypes, and arbitrary short raw blocks have no such
field and return `no` even when generic one's-complement arithmetic matches.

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

- `parse_arp` accepts only raw ARP/RARP bytes. Ethernet-framed ARP, RARP,
  IPv4, and IPv6 bytes are rejected with a framing error and must be parsed
  with `parse_ethernet`, including frames whose opcode is outside `1..4`.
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
- `parse_ethernet` remains the framing-explicit entry point for Ethernet
  ARP/RARP frames, including short non-classic frames (`hlen`/`plen` other
  than 6/4) shorter than the classic 42-byte frame.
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

The edge hardening suite covers non-classic address lengths inside Ethernet
frames, builder payload budgets, and numeric pad flags.

The Slice 5 adversarial suite closes the remaining review findings:

- All byte-container conversions enforce the 65535-byte frame cap before
  copying, preventing unbounded work on oversized lists or text.
- `parse_arp` no longer performs ambiguous Ethernet/ARP auto-unwrapping;
  `parse_ethernet` owns frame decoding and `parse_arp` always parses raw ARP.
- Validators are total: malformed types, invalid byte values, oversized inputs,
  and truncated frames return `no` instead of raising. Short garbage blocks are
  no longer accepted as valid checksum telemetry.
- IPv6 validation checks the 40-byte header, version nibble, and declared
  payload length. Truncated ARP frames and overclaiming IPv6 lengths fail.
- `parse_ethernet` and `parse_arp` share one declared address-length contract
  (1..64) for ARP/RARP payloads.
- Checksum validation uses explicit ARP, IPv4, and IPv6 validators that
  require zero-valued trailing padding and reject conflicting byte aliases.
- `parse_arp` rejects Ethernet-framed bytes; `build_ethernet` enforces minimum
  payload sizes for known EtherTypes (IPv4 20, IPv6 40, ARP/RARP 8).
- IPv4 dotted-quad parsing rejects octal-ambiguous leading zeros, record
  field counts are capped, and recursive record values are validated for NaN,
  infinity, and alias conflicts.

### Format contract and validation state (Slice 11)

- `parse_arp(value, format)` and `parse_ethernet(value, format)` accept an
  optional explicit `format` token (`"auto"`/`nothing` default, `"bare"`,
  `"arp"`, `"raw"` for bare ARP, `"ethernet"`/`"frame"` for Ethernet frames).
  Unknown tokens fail. Explicit modes force one framing interpretation and
  disable content-sniffed auto-detection. Auto mode fails closed on every
  >=14-byte buffer because bytes 12-13 declare Ethernet framing (802.3 length,
  reserved, or EtherType), so bare ARP/RARP packets of Ethernet header size or
  larger require explicit `"bare"`/`"arp"`/`"raw"` framing.
- `checksum_valid(value, expected, format)` accepts the same optional format
  tokens plus explicit bare-IPv4 tokens (`"ipv4"`/`"bare_ipv4"` and their
  hyphen/underscore variants); `"bare"`/`"arp"`/`"raw"` validate raw ARP bytes
  directly, `"ethernet"`/`"frame"` require a recognized Ethernet EtherType
  without bare fallback, and complete unknown/reserved EtherType frames fail
  closed in `"auto"` mode even when their bytes form a valid IPv4 header.
  Auto mode rejects bare IPv4 headers as ambiguous; explicit bare-IPv4 mode
  disambiguates long IPv4 option headers whose bytes 12-13 resemble an unknown
  EtherType. The sole auto checksum exception is a bare IPv4 header carrying
  options (IHL > 5) whose bytes 12-13 collide with an over-length 802.3 length
  field (declared length greater than available payload).
- Ethernet ARP/RARP payloads must agree with the wrapper EtherType: ARP
  EtherType frames reject RARP opcodes 3/4, RARP EtherType frames reject ARP
  opcodes 1/2, and contradictory frames/records report `valid: no`,
  `payload_valid: no`, and fail `checksum_valid` and `is_gratuitous_arp`.
  ARP-bearing Ethernet record wrappers likewise require an ARP/RARP EtherType
  and consistent opcode, so a forged `{ethertype: 2048, arp: ...}` wrapper is
  never unwrapped as gratuitous ARP.
- `parse_ethernet` exposes `payload_valid`/`protocol_valid` and `truncated`
  alongside `valid`; known-protocol payloads that violate IPv4/IPv6 minimum
  sizes or declared header/total lengths report `valid: no` instead of `yes`.
- Negative zero is canonicalized to integer `0` in all byte, hex, decimal, and
  wire outputs. Explicit `nothing` in required ARP/Ethernet fields is rejected
  rather than defaulted.
- All aliases are validated symmetrically, including Ethernet list `arp`/
  `payload` pairs, `padding`/`trailing`, `payload_length`, `padding_length`, and
  `header_length`.
- Two-argument `is_gratuitous_arp(value, target_ip)` remains a strict IPv4 pair
  helper when `value` is an IP address; record targets require complete
  validated ARP records on both operands.

## Security boundaries

- Untrusted wire data must enter through `parse_arp`, `parse_ethernet`, or
  `checksum_valid` with byte lists or text. Those paths enforce the 65535-byte
  frame cap before copying.
- Raw record objects are a trusted-only convenience API. Every record entry
  point routes through one admission helper that uses a bounded schema/anchor
  probe plus bounded generated-name probes to reject hostile wide records
  before `keys()`/`values()` materialization, then validates the 128-field and
  aggregate key-byte caps before reading values once. Redblue exposes no
  constant-time record field count, so callers that accept record objects from
  an untrusted boundary should prefer `admit_record(record, field_names)`,
  which probes only the caller-supplied bounded allowlist with
  `collections.field()` and never enumerates `keys()`/`values()`, or decode
  bytes first and build records themselves. Forged packed caches validate each
  name as text with per-key and aggregate UTF-8 byte budgets arithmetically,
  never by concatenating key text.

## Tests

Run from the package directory:

```bash
for test_file in tests/*.rbl; do
    rb test "$test_file"
done
```

### Slice 28 review fixes

- `checksum_valid` is protocol-specific: the expected-checksum form accepts
  only a structurally valid IPv4 packet/frame whose expected operand matches
  the stored IPv4 header checksum. ARP/RARP, IPv6, unknown EtherTypes, and
  arbitrary short raw blocks return `no` even when a generic whole-buffer
  one's-complement sum would match.
- Records that simultaneously carry ARP address fields and Ethernet framing
  fields are ambiguous and fail closed in `checksum_valid`.
- `parse_ethernet` clamps diagnostic padding lengths to zero and negative
  `padding_length` metadata is rejected by validators and builders.
- Non-classic bare ARP packets remain explicit-format (`"bare"`/`"arp"`/
  `"raw"`) inputs; conservative auto bare detection is pinned by tests.
- `parse_ethernet` may accept an unknown EtherType frame as parseable framing,
  while `checksum_valid` intentionally returns `no` because there is no known
  protocol checksum contract for it.

### Slice 46 review fixes

- Record-form `checksum_valid` validates padded/non-classic ARP field records
  with explicit bare-ARP rules instead of auto-sniffing their raw bytes, so
  `checksum_valid(parse_arp(padded, "bare"))` agrees with the record's `valid`
  field while raw >=14-byte bare ARP buffers remain fail-closed in auto mode.
- Auto mode treats every >=14-byte buffer as Ethernet-framed because bytes
  12-13 are present, closing all EtherType/802.3 collision fallbacks in
  `parse_arp`, `checksum_valid`, `_npa_bytes_to_arp`, and
  `is_gratuitous_arp`. Explicit `"bare"`/`"arp"`/`"raw"` parsing remains
  supported; the only preserved bare-IPv4 auto exception requires an
  over-length 802.3 declared length and an IHL > 5 header.
- Builder/parser validity is enforced by default for non-ARP modeled framing
  (IPv4/IPv6 zero-padding after valid headers, IEEE 802.3 length framing,
  reserved EtherTypes, short unknown EtherTypes), with `allow_malformed: yes`
  as the explicit diagnostic opt-in for non-ARP negative fixtures.
- Public-API differential tests cover padded ARP records across every byte
  alias spelling, builder/parser round-trips for modeled and opaque frames,
  short ARP/EtherType collisions, 802.3-vs-bare-IPv4 collisions, and malformed
  diagnostic opt-in behavior.

### Slice 47 review fixes

- Non-classic ARP parse records expose explicit hardware-width safety markers
  (`sender_mac_length`, `target_mac_length`, `sender_mac_is_mac`,
  `target_mac_is_mac`, `sender_mac_is_ethernet`, `target_mac_is_ethernet`,
  `is_classic_widths`); forged markers are rejected by record validation.
- Unreachable auto-mode bare-ARP helpers/branches were removed; every
  >=14-byte buffer is treated as Ethernet-framed in auto mode and bare ARP
  requires explicit `"bare"`/`"arp"`/`"raw"` framing across all entry points.
- Value comparison uses an identity fast path and byte-list-aware budgeting, so
  65535-byte aliased record fields compare within the shared work budget.
- Admission-view record caches avoid per-field `keys(record)` re-verification,
  while forged/stale caches still fail closed.
- Ethernet raw-payload bounds and ARP alias lookup convert malformed bounds
  failures into `no`/`nothing` instead of aborting.

## Attribution

Protocol behaviour follows RFC 826 (ARP), RFC 903 (RARP), the Ethernet II frame
format, and RFC 7042 IANA address conventions. The implementation is informed
by Linux `net/ipv4/arp.c` (GPL-2.0), Scapy's ARP/Ether layers (GPL-2.0), and Go
hardware-address handling (BSD-3-Clause). This package is original pure Redblue
code with no copied upstream source and no FFI.

## License

MIT

### Slice 53 review fixes

- UTF-8 byte counting and encoding reject empty text slices instead of
  treating them as progress; both chunked loops advance by the actual source
  characters consumed and fail closed if the final position does not cover the
  whole text.
- Record admission enforces the 128-field cap on keys before materializing
  values, and key-size validation computes bounds arithmetically without
  concatenating key text (closing forged-cache allocation blowups).
- Byte-list equality and zero-padding checks reject boolean/mixed-type
  lookalikes, and diagnostic sanitization handles astral/control text safely.
