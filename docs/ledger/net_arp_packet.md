# net_arp_packet — Slice 3 Hardening Ledger

Package: `packages/net_arp_packet` (pkg-net-230)
Concept: `net_net_arp_packet`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. Every public API and every
existing test file is preserved. The package remains pure Redblue with no FFI,
native shims, external processes, placeholders, or TODOs.

## Canonical entry

- `src/net_arp_packet.rbl` is the canonical package entry; `package.json`
  `main` and `rb.toml` `main`/`entry` point at it.
- `src/net_arp_packet.rb` remains a byte-for-byte mirror for existing callers.
- The existing `modules/net_arp_packet.rb` symlink is unchanged.
- New tests use the canonical `.rbl` extension.

## Source changes

Slice 2 changes retained:

- Opcode-independent `_npa_is_arp_structure` detection.
- Structural Ethernet ARP/RARP unwrapping in `parse_arp`, with an
  outer-classic-ARP preference for ambiguous inputs.
- Opcode-independent ARP/RARP acceptance in `checksum_valid`, plus IPv4
  version-nibble validation.
- Total `is_gratuitous_arp` behaviour on malformed and non-IPv4 inputs.
- Fractional/negative padding and minimum-length rejection in
  `build_ethernet`.

Slice 3 additions:

- Added `NPA_WHITESPACE`, `NPA_MAX_RAW_TEXT`, and `NPA_MAX_TEXT` plus
  `_npa_is_whitespace` and `_npa_trim_ascii`. Text MAC and IPv4 parsing now
  trims only ASCII space, tab, carriage return, and line feed. Unicode
  whitespace (NBSP, U+2003, U+2028, U+2029, U+3000), zero-width spaces, and
  byte-order marks are no longer silently stripped and are rejected by the
  strict hexadecimal/digit scanners.
- Text MAC/IP inputs are bounded at 256 raw characters and 64 characters after
  trimming before any `split`, per-part scan, or per-character scan. Hostile
  oversized strings fail quickly.
- `_npa_hex_value` checks lowercase and uppercase ASCII hex sets explicitly
  instead of lowercasing an arbitrary character. Non-ASCII digit and hex
  lookalikes (fullwidth forms, Arabic-Indic digits, etc.) are rejected.
- `parse_arp` now unwraps complete Ethernet ARP/RARP frames from 14 payload
  bytes upward, so short non-classic frames (`hlen`/`plen` other than 6/4) are
  decoded instead of being mistaken for raw ARP headers. Classic raw ARP
  inputs retain their outer preference, and Ethernet padding is still reported
  separately.
- The two-argument `checksum_valid` rejects non-numeric, fractional, negative,
  or greater-than-65535 expected checksum values before comparison, returning
  `no` rather than performing a meaningless match.
- IPv4 checksum coverage now explicitly includes option-bearing headers
  (IHL greater than 5) in addition to the existing version/IHL/truncation
  rules.
- Added `NPA_MAX_FRAME_LENGTH` and a 65535-byte builder budget. Numeric padding,
  explicit padding bytes, and `min_length` now fail fast when they would exceed
  the budget, preventing hostile counts from causing unbounded allocation. The
  exact 65535-byte boundary remains buildable.
- No public signatures, return shapes, documented valid inputs, or existing
  tests were removed or weakened.

## Tests

- `tests/net_arp_packet_test.rb` — original 18-test suite, unchanged.
- `tests/net_arp_packet_test.rbl` — canonical 6-test nominal and edge/failure
  suite covering ARP/RARP round-trips, truncation and declared-length abuse,
  malformed containers, the 65535-byte builder budget and exact boundary,
  checksum operand forms, IPv4 options, and total gratuitous-ARP/text handling.
- `tests/net_arp_packet_hardening_test.rbl` — Slice 2 suite, 17 tests,
  unchanged.
- `tests/net_arp_packet_hardening2_test.rbl` — extra Slice 2 suite, 12 tests,
  unchanged.
- `tests/net_arp_packet_edge_hardening_test.rbl` — extra Slice 2 edge suite,
  8 tests, unchanged.
- `tests/net_arp_packet_slice4_hardening_test.rbl` — extra integral-float and
  malformed-frame suite, 8 tests, unchanged.
- `tests/net_arp_packet_slice3_hardening_test.rbl` — 18 new tests covering:
  - ASCII-only text trimming and rejection of Unicode whitespace, zero-width,
    BOM, embedded control, and non-ASCII digit/hex lookalikes;
  - raw/trimmed text bounds, empty and separator-only MAC text, and all MAC
    presentation forms;
  - IPv4 leading-zero normalization and range/format boundaries;
  - integral-float scalar builder fields and address-length boundaries of 1 and
    64 octets;
  - short non-classic ARP frames, including padded frames, unwrapped by
    `parse_arp`;
  - Ethernet size classification at 42, 43, 59, 60, 61, and 64 bytes;
  - empty/zero padding and minimum-length no-ops, explicit text padding, and
    non-truncation of already-long frames;
  - expected-checksum operand validation, trailing internet-checksum blocks,
    IPv4 option headers, corruption, and truncation;
  - gratuitous-ARP probes, zero/broadcast addresses, leading-zero text, and
    malformed records;
  - malformed byte containers for both parsers;
  - 300 deterministic single-byte mutation stress cases checking parser
    invariants, and 100 deterministic text/list build round-trips across all
    MAC presentation forms.
- `tests/net_arp_packet_spec_compliance_test.rbl` — 8 new specification and
  edge tests covering:
  - every documented `checksum_valid` record wrapper (`bytes`, `raw`, `wire`,
    `data`, `payload`), record-with-expected operands, and unclassifiable
    records returning `no`;
  - equivalence of the 4-, 5-, and 9-argument `build_arp` forms, including
    text-only positional input;
  - zero-payload 14-byte Ethernet frames, `undersized` classification, and a
    `nothing` ARP record;
  - the three-argument record-payload `build_ethernet` form;
  - explicit padding lists containing integral floats composed with
    `min_length`, and text padding bytes;
  - acceptance of ASCII space/tab/CR/LF trimming and rejection of vertical
    tab, form feed, and U+0085;
  - gratuitous-ARP alias records (`psrc`/`pdst`, long protocol-address names,
    partial records, invalid IP text, and byte-only records);
  - the exact 65535-byte padding budget boundary and one-byte-over failure for
    both `padding` and `min_length`.

## Verification

- `bash ops-core/verify.sh net_arp_packet target-repo`: exit 0 with eight test
  files passing (18 + 6 + 17 + 12 + 8 + 8 + 18 + 8 tests).
- `rb lint` on the source and new canonical test files: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Follow-up fix (pkg-fix-331)

- `checksum_valid` now distinguishes a present record wrapper key with an
  explicit `nothing` value (returns `no`) from a present key carrying an
  invalid non-list/non-text container or invalid byte element (raises through
  the byte validator).
- Single-argument `checksum_valid` now treats short raw byte blocks (2 to 13
  bytes) as valid checksum operands, matching the expected-operand totality
  contract while retaining structural validation for ARP/RARP and IPv4 frames.
- The contradictory `nothing` case in the Slice 3 extra hardening test was
  aligned with the documented specification (`{bytes: nothing}` returns `no`);
  the test still verifies that other invalid record containers raise.
- `src/net_arp_packet.rbl` and the legacy mirror `src/net_arp_packet.rb` remain
  byte-for-byte identical.
