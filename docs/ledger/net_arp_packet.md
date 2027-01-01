# net_arp_packet — Slice 3 Hardening Ledger

Package: `packages/net_arp_packet` (pkg-net-230)
Concept: `net_net_arp_packet`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. Every public API and every
existing test file is preserved. The package remains pure Redblue with no FFI,
native shims, external processes, placeholders, or TODOs.

## Canonical entry

- `src/net_arp_packet.rbl` is the single canonical source entry; `package.json`
  `main` and `rb.toml` `main`/`entry` point at it. There is no `.rb` mirror.
- `modules/net_arp_packet.rbl` is the package symlink to `../src/net_arp_packet.rbl`.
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

- `tests/net_arp_packet_test.rbl` — original nominal and edge/failure suite,
  6 tests, including checksum operand forms, IPv4 options, and 65535-byte
  builder budget coverage. (The `.rb` test and mirror files listed by earlier
  draft ledgers are not present in this package.)
- `tests/net_arp_packet_hardening_test.rbl` — Slice 2 suite, 17 tests.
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

- `bash ops-core/verify.sh net_arp_packet target-repo`: exit 0 with 20 `.rbl`
  test files passing (168 tests total):
  `net_arp_packet_test` (6),
  `net_arp_packet_review_fixes_test` (7),
  `net_arp_packet_hardening_test` (17),
  `net_arp_packet_hardening2_test` (12),
  `net_arp_packet_edge_hardening_test` (8),
  `net_arp_packet_slice3_hardening_test` (18),
  `net_arp_packet_slice3_extra_hardening_test` (8),
  `net_arp_packet_slice4_hardening_test` (8),
  `net_arp_packet_slice5_adversarial_test` (9),
  `net_arp_packet_slice6_validator_hardening_test` (7),
  `net_arp_packet_slice7_review_fixes_test` (5),
  `net_arp_packet_slice8_edge_hardening_test` (6),
  `net_arp_packet_slice8_review_fixes_test` (4),
  `net_arp_packet_slice9_review_fixes_test` (5),
  `net_arp_packet_slice10_review_fixes_test` (12),
  `net_arp_packet_slice11_review_fixes_test` (13),
  `net_arp_packet_slice12_review_fixes_test` (4),
  `net_arp_packet_slice13_review_fixes_test` (7),
  `net_arp_packet_slice14_review_fixes_test` (4), and
  `net_arp_packet_spec_compliance_test` (8).
- `rb lint` on the source and new canonical test files exits 0; the source
  only reports pre-existing unused-variable warnings.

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
- Expected-checksum validation under explicit `ethernet`/`frame` formats now
  enforces the same structural rules as the no-expected path: known
  EtherTypes only, and complete/valid ARP/RARP, IPv4, or IPv6 payloads.
  Explicit `arp`/`bare`/`raw` expected validation also requires a structurally
  valid ARP packet with zero trailing padding.
- Record-form `build_ethernet` now rejects explicit `nothing` required fields
  (`destination`, `source`, `ethertype`, `payload`, and their aliases) instead
  of silently defaulting them; absent optional aliases still fall back to the
  ARP-like record/payload.
- Record field access materializes `keys(record)` once per lookup through
  `_npa_capped_keys` and only materializes `values(record)` after a matching
  key is found; the 128-field boundary is enforced before per-field work, with
  a 128/129-field boundary and 405-field hostile-record stress test.
- Single-argument `checksum_valid` accepts 2-byte checksum blocks (such as
  `[255, 255]`, one's-complement zero) in accordance with the documented
  2-to-13-byte operand contract; the previous conflicting Slice 10 assertions
  were aligned.
- `src/net_arp_packet.rbl` is the only source artifact in the package; this
  ledger no longer claims a legacy `.rb` mirror or `.rb` test file exists.
- Record-form `build_ethernet` now validates aliased payload/ARP fields,
  declared raw-frame bytes, declared padding, and caller-supplied structural
  metadata against the frame it actually serializes; prepadded parsed payloads
  are preserved without appending padding twice. Record-form `build_arp` also
  enforces the 128-field record cap and rejects nonzero raw padding instead of
  silently dropping it.
- Added a new regression file
  `tests/net_arp_packet_slice16_review_fixes_test.rbl` covering padded ARP/RARP
  and IPv4/IPv6 frame rebuilds, forged raw/padding metadata rejection, oversized
  record rejection, and nonzero ARP raw-padding rejection. All pre-existing
  test files remain unchanged.
- Review round 3 hardening for `net_arp_packet`:
  complete unknown/reserved EtherType frames (`len >= 42`, EtherType > 1500)
  now fail closed in `checksum_valid` auto mode instead of falling through to
  bare-IPv4 validation; explicit `"ipv4"`/`"bare_ipv4"` (and variants) format
  tokens validate bare IPv4 headers directly. ARP/RARP EtherType and opcode
  contradictions now mark parsed Ethernet records invalid
  (`valid`/`payload_valid`/`protocol_valid` and nested `arp.valid` all `no`)
  and are rejected by `checksum_valid`, `is_gratuitous_arp`, and record
  builders. ARP-bearing Ethernet record wrappers must carry an ARP/RARP
  EtherType and matching opcode, closing the forged IPv4-EtherType wrapper
  `is_gratuitous_arp` bypass. `tests/net_arp_packet_slice18_review_fixes_test.rbl`
  adds checksum-valid unknown-EtherType, explicit bare-IPv4, wrapper-forgery,
  and both-direction EtherType/opcode contradiction regressions.

## Final `pkg-fix-331` resolution

- `checksum_valid` is now total for all record and byte-container operands:
  malformed byte containers (including `nothing`, booleans, records, out-of-range
  or negative byte elements) and invalid expected operands (`nothing`, booleans,
  records, out-of-range numbers) return `no` instead of raising. This supersedes
  the earlier ledger note describing invalid containers as raising.
- Shared work-budget accounting was completed for DRC byte/text/list helpers,
  recursive same-value comparison, and record admission (`tests/net_arp_packet_slice55_review_fixes_test.rbl`).
  Additional regression coverage for ARP/Ethernet metadata budgets, payload
  depth guards, checksum/parser parity (preserving the documented IPv4/IPv6
  malformed-header diagnostic carve-out), and adversarial record/byte inputs
  lives in `slice56`, `slice57`, and `slice58` test files.
- Resumed `pkg-fix-331` fixes restored the original tracked slice46
  malformed-header diagnostic carve-out (malformed IPv4/IPv6 headers >= minimum
  header size still build for negative fixtures; nonzero trailing padding is
  still rejected unless `allow_malformed`), added first-packet-gratuitous checks
  for both record and explicit-IP target overloads, canonicalized expected
  checksum operands including negative zero without weakening ambiguous-frame
  rejection, and preserved oversized byte-container size errors in `parse_arp`
  auto mode.
- All pre-existing tracked test files remain unchanged and pass.
  `ops-core/verify.sh net_arp_packet` exits 0 across 66 test files.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Review hardening follow-up (slice 65)

- Boolean/numeric discrimination now uses `type_of(...)`/exact boolean helpers
  instead of `is yes`/`is no`, so numeric `0`/`1` bytes and pad controls stay
  numeric on every runtime while booleans remain distinct.
- The documented malformed IPv4/IPv6 diagnostic carve-out is preserved: default
  `build_ethernet` still accepts malformed-header negative fixtures, while
  `allow_malformed` continues to control non-ARP padding/framing checks.
- `admit_record` is exported from the package boundary and covered by
  `tests/net_arp_packet_slice65_review_hardening_test.rbl` together with
  numeric pad controls.
- `checksum_valid` remains total for malformed record byte containers and
  expected operands, returning `no` instead of raising for invalid inputs.
- `ops-core/verify.sh net_arp_packet` exits 0 with all test files passing
  unchanged from the tracked baseline.
