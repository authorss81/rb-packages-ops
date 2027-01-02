# net_dns_packet

Pure-Redblue RFC 1035 DNS wire helpers for name labels, packet headers, and record type names.

## API

All byte values are represented as a list of numbers in the range 0-255, in network byte order.

### `encode_qname(domain)`

Encodes a presentation-format domain name into DNS wire format. A trailing dot is accepted, the root name `"."` is encoded as `[0]`, and invalid names (including the empty string and non-text values) return `nothing` so callers cannot mistake a failed encode for an empty wire fragment.

```redblue
import net_dns_packet
say net_dns_packet.encode_qname("example.com")
// [7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0]
```

### `decode_qname(wire, start, mode)`

Decodes a DNS wire-format name. `start` is optional and defaults to `0`. An explicit mode of `"header"` (alias `"packet"`) parses the 12-byte DNS header and complete section structure before allowing pointers only into validated prior label boundaries at or after offset 12; `"name"` (alias `"raw"`) scans raw wire names from offset 0. Mode aliases are normalized to a single canonical mode before validation and cache lookup, and any other mode string or non-text value is rejected with `nothing`. Omitting the mode uses `"header"` semantics whenever `length(wire) >= 12` and `start >= 12`, failing closed with `nothing` when the header/section scan fails, and raw `"name"` semantics otherwise; standalone raw names beyond offset 12 must pass `"name"` or `"raw"` explicitly because auto mode never falls back to raw scanning at header-shaped offsets. In both strict modes, the requested start offset must be a validated name boundary from the successful scan, not an arbitrary byte offset inside scanned payload. Header and auto modes fail closed when scanned sections do not consume the full wire unless `allow_trailing` is explicitly truthy, and strict/permissive scan contexts are cached separately. Compression pointers must target strictly earlier label-boundary offsets; forward pointers, pointers into label payloads or header bytes, reserved label-type bytes, malformed names, truncated labels, pointer loops, pointer chains beyond the bounded hop limit, expanded names over 255 bytes, and out-of-range offsets return `nothing`. All name-decoding and label-rendering APIs use `"."` as the single canonical root presentation form: `decode_qname([0])`, `decode_qname_result([0], 0).name`, and `name_from_labels([])` return `"."`, and encoding that root returns `[0]`.

```redblue
import net_dns_packet
say net_dns_packet.decode_qname([7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0])
// example.com
```

### `decode_qname_result(wire, start)` and `decode_qname_sequence(wire, start, count)`

`decode_qname_result` returns a record with `ok`, `name`, and `next_offset` (or `nothing` for malformed input), allowing callers to parse consecutive names and detect trailing bytes. `decode_qname_sequence` decodes `count` consecutive names while validating and canonicalizing the wire once. For a positive `count`, strict raw/name decoding requires the decoded names to consume the complete canonical wire; pass a truthy `allow_trailing` to permit additional trailing wire. Header-mode sequence calls remain bounded lookups inside an already fully validated packet scan. A zero count succeeds with an empty `names` list when `start` is within the wire bounds (including at its end) and, for a strict scan context, is either a validated boundary or the end of the wire. Integer-valued floats in wire bytes and offsets are accepted and canonicalized to integers.

`decode_qname_sequence` result records include `names` and `next_offset`; `decode_qname_result` records also include `labels`. Decoding enforces a 65535-byte wire cap, bounded per-message work and expanded-byte budgets (allowing an input that spends the budget exactly), and bounded record/name counts; excessive amplification returns `nothing`. `name_from_labels(labels)` converts raw label-byte lists into presentation text and returns `nothing` for non-list labels, invalid byte values outside 0-255 or non-integral, empty labels, labels outside 1-63 bytes, misplaced wildcards, or names over 255 wire bytes. Wire labels may contain any octet; presentation text escapes non-printable bytes as `\DDD` and backslash-escapes RFC 1035 master-file specials (`.`, `\`, `"`, `$`, `(`, `)`, `;`, `@`), while ordinary LDH labels are unchanged. `decode_query_sections(wire)` parses the 12-byte header plus question, answer, authority, and additional sections using message-wide label-boundary tracking (pointer targets must be prior parsed label starts at or after offset 12), returning `nothing` on malformed, truncated, or over-budget input. Resource records expose `rdata`, `rdata_name` (first parsed RDATA name or `nothing`), and `rdata_names`. RDATA names are parsed and validated with the same pointer, work, and expanded-length budgets as owner names for name-bearing types: NS, MD, MF, CNAME, SOA, MB, MG, MR, MINFO, PTR, RP, MX, AFSDB, RT, SIG, PX, NSAP-PTR, NXT, SRV, NAPTR, KX, A6, DNAME, RRSIG, NSEC, TALINK, DSYNC, IPSECKEY, HIP, SVCB, HTTPS, LP, TKEY, TSIG, and AMTRELAY. Any recognized name-bearing type without a completed RDATA validation path fails closed instead of returning opaque RDATA. Compression pointers inside those compressed-RDATA fields must target prior validated label boundaries and must fit inside the declared RDLENGTH; SVCB, HTTPS, and IPSECKEY gateway-name fields are parsed as uncompressed names and reject compression pointers. TKEY and TSIG validate their fixed fields and key/MAC/other length bounds, NSEC validates strictly increasing window blocks with 1-32 byte bitmaps, NXT requires a 1-16 byte bitmap (RFC 2535 128-bit Type Bit Map), SIG/RRSIG require a non-empty signature tail after the signer name, and IPSECKEY requires public-key bytes when algorithm is nonzero (0-2 supported) and rejects trailing key bytes when algorithm is 0. HIP requires a 16-byte HIT, a supported PK algorithm (1=DSA, 2=RSA, 3=ECDSA), and a non-empty public key. AMTRELAY enforces Relay Type 0 whenever the Discovery Optional (D) bit is set. Known non-name RR types enforce structural RDATA framing: A/AAAA require exact 4/16-byte lengths, TXT/SPF/HINFO/X25/ISDN/GPOS validate character-string framing, OPT validates option TLV framing, DNSKEY/CDNSKEY/KEY/RKEY enforce flags, protocol, DNSSEC algorithm, and algorithm-dependent minimum public-key lengths; DS/CDS/DLV/TA enforce algorithm and exact digest-type lengths; SSHFP enforces algorithm/fingerprint-type domains and exact fingerprint lengths; TLSA/SMIMEA enforce usage/selector/matching-type domains and exact digest lengths (or non-empty data for matching type 0); NSEC3/NSEC3PARAM validate the permitted SHA-1 hash algorithm, flags, salt, exactly 20-byte SHA-1 NSEC3 hashes, and bitmap structure (NSEC3PARAM flags must be 0; NSEC3 flags must be 0 or 1); CAA enforces flags 0/128 and 1-15 character ASCII alphanumeric tags; APL enforces IPv4/IPv6 family, prefix bounds, exact address-part lengths, the negation bit, and zero host bits; CSYNC enforces the 32-bit SOA serial, reserved-zero flags (only the immediate bit is defined), and NSEC-style bitmap; WKS requires an IPv4 address, protocol byte, and non-empty canonical bitmap with no trailing zero octets; CERT validates the certificate type, key tag, DNSSEC algorithm, and DER SEQUENCE/OID or printable-ASCII URI certificate body; LOC requires exactly 16 bytes with version 0, valid size/precision mantissa/exponent nibbles, and in-range latitude/longitude fields; DHCID accepts identifier types 1-2 and SHA-256 digest type 1 with exactly 32 digest octets; ZONEMD enforces scheme 1 and exact SHA-384/SHA-512 digest lengths; URI/EUI/L32/L64/NID enforce their structural sizes, and malformed RDATA fails closed. Class handling supports IN (1) and the class-independent record formats used by CH (3) and HS (4): TXT, name-bearing types, and other class-independent RR types parse for CH/HS, while IN-specific A, WKS, AAAA, A6, and APL records fail closed outside class IN; OPT (41), TKEY (249), and TSIG (250) remain class-independent meta records, and unsupported classes fail closed. Unrecognized RR types remain opaque binary RDATA: compression pointers embedded in opaque RDATA are never followed, expanded, or accepted as name references. SVCB/HTTPS TargetName is uncompressed; AliasMode (`priority=0`) requires a non-root alias target and empty SvcParams, while ServiceMode accepts a root TargetName (owner name is the effective target). SvcParam TLVs must consume the remaining RDATA exactly, use strictly increasing keys, and be absent in AliasMode (`priority=0`); known keys validate their value formats (`mandatory` non-empty strictly increasing listed keys present in the record and never 0, `alpn` well-formed non-empty length-prefixed IDs, `no-default-alpn` empty and only valid when `alpn` is present, `port` 2 bytes, `ipv4hint` non-empty multiple of 4 bytes, `ech` a structurally bounded ECHConfigList with extension node/work caps and version 65037 entries whose inner ECHConfig fields (config id, KEM id, non-empty public key, cipher suites, maximum name length, and extension TLV framing) are fully validated, `ipv6hint` non-empty multiple of 16 bytes), while unknown keys retain generic length bounds. NSEC/NXT bitmaps reject empty, all-zero, trailing-zero, out-of-order, and oversized blocks. `decode_resource_records_at(wire, start, count)` requires a fully validated DNS header/section scan and accepts only real resource-record start boundaries from that scan, rejecting forged interior, question, header, and end-of-wire starts even for a zero count. Repeated `decode_qname`/`decode_qname_result` lookups over the same wire reuse a bounded-size cache of immutable decode contexts instead of rescanning the full packet per name; the cache enforces entry, wire-length, boundary-count, and total-byte budgets and exposes hit/miss/eviction/rejection accounting through `decode_cache_stats`, and failed header/raw scans never leave partial boundary registrations that could accept later pointers. For standalone header-prefixed packets, header section scanning establishes provenance starting at offset 12 and validates RDATA names before compressed pointers are accepted; zero-count headers are recognized as valid headers. Auto mode never falls back to an empty-boundary context when a header-prefixed wire fails its header/section scan: explicit `"name"` or `"raw"` mode is required to decode such bytes as a standalone raw name, and raw sequential byte scanning is never used to seed pointer boundaries for header or auto mode. Process-local cache seals derive a 32-byte HMAC-SHA256 key from 16 distinct host-runtime `uuid.generate()` v4 UUIDs after running an RFC 4231 HMAC self-check and rejecting constant, prefix-only, or low-variation UUID series; seal comparisons walk fixed-width digest bytes without early returns and accumulate differences arithmetically. True branchless constant-time execution and cryptographic entropy attestation require core/runtime primitives that pure Redblue does not expose, and are recorded as explicit `[BLOCKED_BY_CORE]` limitations in `docs/ledger/net_dns_packet.md`.

### `build_header(id, flags, qdcount, ancount, nscount, arcount)`

Builds the 12-byte DNS header with 16-bit big-endian fields. The first argument may instead be a record containing header fields. Records may provide either a raw `flags` value or flag fields (`qr`, `opcode`, `aa`, `tc`, `rd`, `ra`, `z`, `rcode`). Count aliases include `qd`, `an`, `ns`, and `ar`. Record-format calls and flag components (`opcode` 0-15, `z` 0-7, `rcode` 0-15) require finite non-negative integers within range; out-of-range, invalid, or negative fields make the builder return `nothing`. Legacy six-positional-argument calls preserve historical clamping of invalid or missing 16-bit fields to zero, while non-finite numeric values still return `nothing`.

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

Returns `yes` or `no`. The validator enforces RFC 1035 label and wire-length limits, LDH labels plus underscores, optional trailing dots, and the root name. A wildcard `*` is accepted only as a complete leftmost label.

```redblue
import net_dns_packet
say net_dns_packet.validate_domain("_sip._tcp.example.com")  // yes
say net_dns_packet.validate_domain("bad..example")           // no
```

## Tests

Run from the package directory:

```bash
rb test tests/net_dns_packet_test.rbl
```

## License

MIT
