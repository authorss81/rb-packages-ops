# net_mac_addr

Pure-Redblue IEEE 802 MAC-48 and EUI-64 address utilities. The package parses
the common textual forms, formats addresses in colon, hyphen, Cisco dotted, and
compact notation, extracts the 24-bit OUI, classifies multicast/unicast and
locally/universally administered addresses, and converts between MAC-48 and
EUI-64.

A parsed address is a list of six octets for MAC-48 or eight octets for EUI-64,
with every octet in the range `0` to `255`.

## API

### `parse_mac(value)`

Parses text into a MAC-48 or EUI-64 octet list. Surrounding ASCII whitespace
(space, tab, carriage return, and line feed) and letter case are ignored.
Unicode whitespace, control characters, and embedded whitespace are rejected.
The accepted forms are:

- Colon-separated octets: `00:1a:2b:3c:4d:5e`
- Hyphen-separated octets: `00-1A-2B-3C-4D-5E`
- Cisco dotted groups: `001a.2b3c.4d5e` or `001a.2bff.fe3c.4d5e`
- Compact hexadecimal: `001a2b3c4d5e` or `001a2bfffe3c4d5e`
- Eight-octet EUI-64 in colon or hyphen form

Exactly six or eight octets are accepted. Group widths, separators, and hex
digits are validated strictly; mixed separators, embedded whitespace, CIDR
suffixes, zone identifiers, and non-text values return `nothing`.

```redblue
say net_mac_addr.parse_mac("00:1A:2B:3C:4D:5E")
// [0, 26, 43, 60, 77, 94]

say net_mac_addr.parse_mac("001a.2bff.fe3c.4d5e")
// [0, 26, 43, 255, 254, 60, 77, 94]

say net_mac_addr.parse_mac("00:11:22:33:44")
// nothing
```

### `format_colon(value)` and `format_dash(value)`

Formats text or an octet list as lowercase colon- or hyphen-separated text.
Invalid input returns `nothing`.

```redblue
say net_mac_addr.format_colon([0, 26, 43, 60, 77, 94])
// 00:1a:2b:3c:4d:5e

say net_mac_addr.format_dash("001A2B3C4D5E")
// 00-1a-2b-3c-4d-5e
```

### `format_cisco(value)` and `format_compact(value)`

Formats text or an octet list as Cisco dotted groups of four hex digits or as
compact hexadecimal. Invalid input returns `nothing`.

```redblue
say net_mac_addr.format_cisco("00:1a:2b:3c:4d:5e")
// 001a.2b3c.4d5e

say net_mac_addr.format_compact("00:1a:2b:3c:4d:5e")
// 001a2b3c4d5e
```

### `classify(value)` and `parse_mac_strict(value)`

The boolean predicates (`is_multicast`, `is_unicast`, `is_broadcast`,
`is_locally_administered`, `is_universally_administered`) deliberately return
`no` for malformed input, so they cannot distinguish a parse failure from a
valid negative classification. Each has a strict tri-state companion
(`is_multicast_strict`, `is_unicast_strict`, `is_broadcast_strict`,
`is_locally_administered_strict`, `is_universally_administered_strict`) that
returns `yes`, `no`, or `nothing` for malformed input. `classify(value)`
returns `nothing` for malformed input and otherwise returns a record containing
`kind` (`"mac48"` or `"eui64"`), `octets`, `multicast`, `unicast`, `broadcast`,
`locally_administered`, and `universally_administered`. `parse_mac_strict(value)`
returns the parsed octet list or raises a catchable `Runtime` error prefixed
with `net_mac_addr:` for malformed input, for security-critical callers that
must never silently treat garbage as a valid address.

```redblue
say net_mac_addr.classify("bad") // nothing
set info to net_mac_addr.classify("01:00:5e:00:00:01")
say info.kind       // mac48
say info.multicast  // yes
say net_mac_addr.parse_mac_strict("00:11:22:33:44:55") // [0, 17, 34, 51, 68, 85]
```

### `is_multicast(value)` and `is_unicast(value)`

Return `yes` or `no` based on the IEEE 802 I/G bit, the least significant bit
of the first octet. Invalid input returns `no`; use `classify` or
`parse_mac_strict` when parse failure must be distinguished from `no`.

```redblue
say net_mac_addr.is_multicast("01:00:5e:00:00:01") // yes
say net_mac_addr.is_unicast("00:11:22:33:44:55")   // yes
```

### `is_broadcast(value)`

Returns `yes` only for a six-octet MAC-48 address whose every octet is `255`
(for example `ff:ff:ff:ff:ff:ff`). IEEE 802 broadcast is not defined for
eight-octet EUI-64 values, so an all-ones EUI-64 returns `no`. Invalid input
returns `no`; use `classify` or `parse_mac_strict` to detect malformed input.

### `is_locally_administered(value)` and `is_universally_administered(value)`

Return `yes` or `no` based on the IEEE 802 U/L bit, bit 1 of the first octet.
A set bit means locally administered; a clear bit means universally
administered. Invalid input returns `no`.

```redblue
say net_mac_addr.is_locally_administered("02:00:00:00:00:01")     // yes
say net_mac_addr.is_universally_administered("00:11:22:33:44:55") // yes
```

### `oui_prefix(value)` and `oui_octets(value)`

Expose the first 24 bits (the organizationally unique identifier).
`oui_prefix` returns lowercase colon-separated text and `oui_octets` returns a
list of three integers. Invalid input returns `nothing`.

```redblue
say net_mac_addr.oui_prefix("00:1A:2B:3C:4D:5E")
// 00:1a:2b

say net_mac_addr.oui_octets("00:1A:2B:3C:4D:5E")
// [0, 26, 43]
```

### `eui64_from_mac(value)` and `mac_from_eui64(value)`

Convert a six-octet MAC-48 to an eight-octet IEEE EUI-64 by inserting
`ff:fe` after the OUI, and convert back. `mac_from_eui64` requires the
`ff:fe` marker at octet positions 3 and 4. Invalid input returns `nothing`.

```redblue
say net_mac_addr.eui64_from_mac("00:1a:2b:3c:4d:5e")
// [0, 26, 43, 255, 254, 60, 77, 94]

say net_mac_addr.mac_from_eui64("00:1a:2b:ff:fe:3c:4d:5e")
// [0, 26, 43, 60, 77, 94]
```

### `eui64_from_mac_modified(value)` and `mac_from_eui64_modified(value)`

Convert to and from the RFC 4291 modified EUI-64 used in IPv6 interface
identifiers. These functions insert or remove `ff:fe` and invert the U/L bit of
the first octet.

```redblue
say net_mac_addr.eui64_from_mac_modified("00:1a:2b:3c:4d:5e")
// [2, 26, 43, 255, 254, 60, 77, 94]
```

## Behavior notes

- Parsing is strict: a colon form must use two hex digits per group, a dotted
  form must use four hex digits per group, and a compact form must contain
  exactly 12 or 16 hex digits.
- Leading zeros inside octets are required in separated forms and preserved in
  output. Compact and dotted input is accepted in either case.
- Only ASCII space, tab, carriage return, and line feed are trimmed at the
  edges of text input. Unicode whitespace such as NBSP, U+2028, and U+3000,
  zero-width characters, byte-order marks, and control characters are rejected.
- Text input is bounded to 256 raw characters and 64 characters after trimming.
  Oversized input is rejected before splitting or per-character scanning, so
  hostile strings cannot cause unbounded work.
- Octet lists must contain exactly six or eight integer values in the range
  `0` to `255`; booleans, strings, nested lists, records, fractional values,
  and out-of-range values are rejected. Integral floating-point values such as
  `1.0` are accepted as octet values and normalized to integers; this coercion
  is deliberate and boundary-tested. The check is exact: `floor(value)` must
  equal `value`, so precision-rounded near-integers such as
  `254.99999999999997` and `255.00000000000003`, subnormal values near zero,
  and non-integral values are all rejected. `NaN`, infinities, huge finite
  values, and textual spellings such as `nan`, `inf`, and `1e999` are rejected,
  and `-0.0` normalizes to integer `0`. Decimal indexing/trimming is performed only after a full ASCII
  reconstruction check so runtimes whose `length` and `text.slice` disagree on
  multi-byte characters cannot bypass validation.
- No filesystem, network, host-language, or FFI access is required.

## Tests

Run from the package directory:

```bash
rb test tests/net_mac_addr_test.rbl
rb test tests/net_mac_addr_edge_test.rbl
rb test tests/net_mac_addr_hardening_test.rbl
rb test tests/net_mac_addr_slice3_test.rbl
rb test tests/net_mac_addr_slice3_spec_test.rbl
rb test tests/net_mac_addr_slice3_boundary_test.rbl
rb test tests/net_mac_addr_slice3_extra_test.rbl
rb test tests/net_mac_addr_slice3_standard_test.rbl
rb test tests/net_mac_addr_slice3_requeue_test.rbl
rb test tests/net_mac_addr_slice3_requeue2_test.rbl
rb test tests/net_mac_addr_slice3_requeue3_test.rbl
rb test tests/net_mac_addr_slice3_requeue4_test.rbl
rb test tests/net_mac_addr_slice4_test.rbl
rb test tests/net_mac_addr_slice5_test.rbl
rb test tests/net_mac_addr_slice6_hardening_test.rbl
rb test tests/net_mac_addr_slice9_hardening_test.rbl
rb test tests/net_mac_addr_slice10_hardening_test.rbl
```

The original suite covers nominal parsing and formatting, EUI-64 conversion,
all presentation styles, malformed input, boundary octets, bit classification,
and stress round-trips over every first-octet value. The hardening suite adds
ASCII-only whitespace handling, raw/trimmed length bounds, control and Unicode
whitespace rejection, separator and group-width edge cases, exhaustive I/G and
U/L classification, broadcast and OUI boundaries, EUI-64 marker placement, and
deterministic generated-address stress round-trips. The Slice 3 suite adds
RFC 7042 canonical examples, exact raw-length boundaries, ASCII padding through
every public helper, rejected decorated and protocol-prefixed inputs,
exhaustive EUI-64 marker-position validation, extreme numeric octet values,
400-case deterministic hostile-text fuzzing, and generated EUI-64 round-trip
and formatter-idempotence checks. The additional Slice 3 spec suite adds
Unicode digit and separator look-alike rejection, control and whitespace
characters outside the ASCII trim set, canonical RFC 7042 case/separator
agreement, decorated and quoted input rejection, numeric and non-octet object
boundaries, exact OUI and classification edges, mixed-case EUI-64 marker
validation, and deterministic padded-address stress. The Slice 3 boundary
suite adds marker-ambiguous NIC bytes, all-zero and all-ones endpoints,
mixed-case octets inside one address, and systematic single-character
insertion/substitution rejection. The additional Slice 3 extra suite covers
integral-float octet equivalence across every helper, bounded rejection of
20,000-character text and 5,000-element lists, ASCII padding combinations
around every presentation form, embedded ASCII whitespace rejection, exhaustive
float-valued EUI-64 marker validation, and a deterministic mixed int/float
round-trip stress loop. The additional Slice 3 standard suite covers real-world
IEEE/IANA assignments (STP BPDU, IPv4 and IPv6 multicast mappings, HSRP, VRRP),
decorator/prefix/suffix and precedence rejection, whitespace-only and mixed ASCII
trim boundaries, non-ASCII whitespace and BOM rejection, modified-EUI-64
round-trips for real hardware addresses, and a 300-case deterministic
valid/invalid stress loop. The Slice 4 suite adds
EUI-64 predicate semantics, modified-EUI-64 text round-trips, list-input float
normalization, and broadcast position sensitivity. The Slice 5 suite exercises
every octet value in every MAC-48 position, exact 256-character raw-length
boundaries for each separator form, separator group-count boundaries, embedded control
characters between every text position, text/list classification equivalence,
and boundary octets in every EUI-64 position through modified round-trips. The
Slice 6 suite adds type-strictness across every helper, odd and wrong compact
lengths, separator-only inputs, mixed-case normalization, EUI-64 dotted/compact
round-trips, marker rejection, and broadcast position sensitivity. The requeue
suite adds at least one fresh failure or boundary case for every public
function: signed/decorated text, short and empty OUI lists, 3- and 8-octet
misuse, float-valued EUI-64 broadcast checks, and modified-EUI-64 first-octet
endpoints at `FC`/`FD`/`FE`/`FF`. The second requeue pass adds padded eighth-
octet forms, underscore and wrong-width variants, ten-octet list rejection,
fractional predicate inputs, marker-adjacent bytes, and modified-EUI-64 values
whose first octet changes between the two directions. The third requeue pass
adds file-separator edge-byte rejection, trailing separators after complete
EUI-64 forms, four-digit hyphen-group rejection, high first-octet I/G and U/L
classification, alternating zero/ff OUI bytes, and saturated-octet EUI-64
conversions in both directions. The fourth requeue pass adds mixed CRLF/tab
trimming, decorated and Unicode-padded rejection, near-boundary float octets,
zero/saturated formatter outputs, later-octet bit independence for I/G and U/L,
NBSP-padded OUI rejection, saturated-OUI EUI-64 conversion, marker-adjacent NIC
bytes, 7f/80 modified-EUI-64 endpoints, and all-first-octet involution stress.

## Attribution

The implementation follows IEEE 802 and RFC 7042 textual conventions and
RFC 4291 modified EUI-64 semantics. It is informed by Python `netaddr`
(BSD-3-Clause), the Rust `macaddr` crate (MIT/Apache-2.0), and Go's
`net.ParseMAC` (BSD-3-Clause). The implementation is original pure Redblue.

## License

MIT
