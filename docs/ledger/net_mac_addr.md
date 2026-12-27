# net_mac_addr — Slice 3 Hardening Ledger

Package: `packages/net_mac_addr` (pkg-net.protocols.mac-153)
Concept: `net.protocols.mac_addr`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 19 original tests and every public
API are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers. The existing source
file stays at `src/net_mac_addr.rb`; the new hardening suite uses the canonical
`.rbl` extension.

## Specification references

- IEEE 802 MAC-48 and EUI-64 addressing, including the I/G multicast bit and
  the U/L locally-administered bit in the first octet.
- RFC 7042 IANA MAC-48/EUI-64 textual conventions (colon, hyphen, Cisco
  dotted, and compact forms).
- RFC 4291 modified EUI-64 interface identifiers used by IPv6.

## Source changes

`src/net_mac_addr.rb` (mirrored through the `modules/net_mac_addr.rb`
symlink):

- Added `NMA_WHITESPACE`, `NMA_MAX_RAW_TEXT`, and `NMA_MAX_TEXT` constants plus
  `_nma_is_whitespace` and `_nma_trim_ascii` helpers.
- Text trimming now removes only ASCII space, tab, carriage return, and line
  feed. Previously `text.trim` stripped Unicode whitespace as well, so input
  padded with NBSP (U+00A0), U+2028, or U+3000 was silently accepted. Such
  input now reaches the strict hex parsers and is rejected, along with
  zero-width characters, byte-order marks, and embedded control characters.
  Existing acceptance of ASCII-padded text is unchanged.
- Added early input bounds: 256 raw characters before trimming and 64
  characters after trimming for text input. Oversized input is rejected before
  `split`, per-part validation, or per-character hex scanning, preventing
  pathological work on hostile strings.
- Applied the same bounds defensively inside the compact-hex helper, so every
  text path is bounded even if a future caller bypasses the primary parser.
- No public signatures, return shapes, documented valid inputs, or existing
  tests were removed.

## New test file

`tests/net_mac_addr_edge_test.rbl` — 12 tests, 100% passing:

- ASCII-only whitespace trimming, including rejection of NBSP, U+2028, U+3000,
  zero-width space, and BOM padding.
- Embedded whitespace, NUL, vertical tab, form feed, escape, and DEL rejection;
  acceptance of trailing ASCII CR/LF.
- Raw and trimmed length bounds, including 10,000-character and 5,000-character
  hostile inputs and 120-space padding past the raw limit.
- Separator placement and group-width strictness across colon, hyphen, Cisco
  dotted, and compact forms, including leading/trailing/repeated separators and
  invalid group counts.
- Case normalization and round-trips through every presentation style.
- Octet-list normalization rejecting bad lengths, fractional values,
  out-of-range values, booleans, strings, nested lists, and records while
  preserving integral floats.
- I/G and U/L classification across every first-octet value 0–255.
- Broadcast detection at every octet position for MAC-48 and EUI-64.
- OUI extraction across every first-octet value and for EUI-64.
- EUI-64 `ff:fe` marker placement and MAC-48/EUI-64/modified-EUI-64
  round-trips across every first-octet value.
- 300-iteration deterministic generated-address stress round-trips through all
  presentation styles and both EUI-64 conversion directions.
- Hostile-text smoke coverage calling every public helper to confirm invalid
  input never raises and always returns the documented `nothing`/`no` shape.

## Verification

- `rb test packages/net_mac_addr/tests/net_mac_addr_test.rb`: 19/19 passing,
  exit 0.
- `rb test packages/net_mac_addr/tests/net_mac_addr_edge_test.rbl`: 12/12
  passing, exit 0.
- `bash ops-core/verify.sh net_mac_addr target-repo`: exit 0,
  `[PASS] Package 'net_mac_addr' passed delta verification (2 test file(s)).`
- `rb lint` on the source and both test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 addendum

Additional coverage was added on top of the existing source and test files.
No public API, existing test, or documented valid input was removed or
weakened, and `src/net_mac_addr.rb` required no further changes: the existing
ASCII-only trimming, raw/trimmed length bounds, strict separator handling, and
EUI-64 marker checks already covered the blockers found by exploration.

New canonical test file `tests/net_mac_addr_slice3_test.rbl` (8 tests, all
passing):

- RFC 7042 canonical MAC-48 examples in hyphen, colon, Cisco dotted, and
  compact form, plus lowercase rendering and OUI extraction.
- Exact raw-text boundaries: 255 and 256 characters accepted (including a
  valid address padded with spaces), 257 characters and whitespace-only
  overlong input rejected, and the same boundary enforced through formatters
  and EUI-64 conversion.
- ASCII space/tab/CR/LF padding accepted by every public helper, including
  both EUI-64 conversion directions and the modified-EUI-64 helpers.
- Rejection of URL prefixes, zone IDs, CIDR suffixes, brackets, underscore,
  pipe, comma, semicolon, space-separated, `0x`, IPv6, dotted-quad, trailing
  dot, leading dot, NUL, and backspace decorations across every helper.
- Exhaustive EUI-64 marker validation: all 256 values in marker octet 3 and
  all 256 values in marker octet 4, accepting only the `ff:fe` pair at
  positions 3 and 4, with swapped and shifted markers rejected.
- Extreme numeric octet values: integral floats at the full 0–255 range,
  negative zero, large integers and floats, and non-integral values near the
  upper bound, with predicates, OUI, and EUI-64 conversion checked.
- A 400-case deterministic hostile-text fuzz loop over hex digits, separators,
  ASCII whitespace, control characters, Unicode whitespace, zero-width space,
  and invalid letters, asserting every helper is total and that successful
  parses round-trip through all four formatters and both EUI-64 directions.
- A 250-case generated EUI-64 stress loop checking `ff:fe` insertion,
  MAC-48 round trips, OUI preservation, modified-EUI-64 U/L inversion with
  multicast preservation, and idempotence of all formatters.

`tests/net_mac_addr_hardening_test.rbl` (8 tests) is also part of the current
suite and remains passing. It covers non-text and record inputs, mixed-case
dotted/compact forms, modified-EUI-64 bit semantics, marker and length
rejection, mixed-separator and malformed dotted rejection, OUI length checks,
boundary octet preservation, and a malformed-list matrix across every
list-accepting helper.

Verification after the Slice 3 addendum:

- `rb test packages/net_mac_addr/tests/net_mac_addr_test.rb`: 19/19 passing,
  exit 0.
- `rb test packages/net_mac_addr/tests/net_mac_addr_edge_test.rbl`: 12/12
  passing, exit 0.
- `rb test packages/net_mac_addr/tests/net_mac_addr_hardening_test.rbl`: 8/8
  passing, exit 0.
- `rb test packages/net_mac_addr/tests/net_mac_addr_slice3_test.rbl`: 8/8
  passing, exit 0.
- `bash ops-core/verify.sh net_mac_addr target-repo`: exit 0,
  `[PASS] Package 'net_mac_addr' passed delta verification (4 test file(s)).`
- `rb lint` on the new test file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 boundary and extra addendum (auto-remediated)

The current repository already contained the boundary suite added by an earlier
delivery, so the auto-remediation verified it and extended coverage without
changing any public API or removing any existing test. `src/net_mac_addr.rb`
required no further changes: its ASCII-only trimming, raw/trimmed length
bounds, strict separator handling, integral-float normalization, and EUI-64
marker checks already satisfy the additional cases.

Existing file preserved: `tests/net_mac_addr_slice3_boundary_test.rbl`
(5 tests) covers marker-ambiguous NIC bytes, all-zero/all-ones endpoints,
mixed-case octets within one address, and systematic single-character
insertion/substitution rejection.

New canonical file `tests/net_mac_addr_slice3_extra_test.rbl` (6 tests, all
passing):

- Integral-float octet lists behave exactly like integer lists for every
  formatter, OUI helper, predicate, and EUI-64 conversion, including
  broadcast and near-broadcast float endpoints and all 256 first-octet
  classification values.
- Oversized hostile inputs are rejected without raising: 20,000-character
  address-like and whitespace text, a 5,000-element octet list, and an
  out-of-range numeric octet all return the documented `nothing`/`no`.
- ASCII space, tab, CR, and LF padding combinations wrap every colon,
  hyphen, Cisco dotted, and compact form, exercising all helpers including
  both EUI-64 directions.
- Embedded ASCII whitespace at every internal text position is rejected, while
  leading and trailing ASCII whitespace remains accepted.
- Float-valued octets 0.0-255.0 are checked as EUI-64 markers at positions 3
  and 4, accepting only 255.0/254.0 and rejecting swapped or non-integral
  near misses.
- A 200-iteration deterministic mixed int/float stress loop round-trips every
  presentation form, OUI extraction, both EUI-64 directions, and modified
  U/L inversion with multicast preservation.

Verification after this addendum:

- `bash ops-core/verify.sh net_mac_addr target-repo`: exit 0,
  `[PASS] Package 'net_mac_addr' passed delta verification (9 test file(s)).`
- `rb test packages/net_mac_addr/tests/net_mac_addr_slice3_extra_test.rbl`:
  6/6 passing, exit 0.
- `rb lint` on `src/net_mac_addr.rb`,
  `tests/net_mac_addr_slice3_boundary_test.rbl`, and
  `tests/net_mac_addr_slice3_extra_test.rbl`: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
