# net_ipv6_cidr — Slice 2 Hardening Ledger

Package: `packages/net_ipv6_cidr` (pkg-net-227)
Concept: `net_net_ipv6_cidr`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. Every existing public API
(`parse_ipv6`, `try_parse_ipv6`, `parse_ipv6_result`, `format_ipv6`,
`format_ipv6_expanded`, `parse_cidr6`, `try_parse_cidr6`,
`parse_cidr6_result`, `contains`, `prefix_mask`, `prefix_mask_groups`,
`host_mask`, `normalize`) and the original 27-test suite are preserved
unchanged. The package remains pure Redblue with no FFI, native shims,
external processes, or placeholder markers.

## Source changes

`src/net_ipv6_cidr.rb`:

- Added ASCII-only edge trimming (`_nic_is_ascii_whitespace`,
  `_nic_trim_ascii`) and routed IPv6, CIDR, record-text, and prefix inputs
  through it. ASCII space, tab, carriage return, and line feed are still
  trimmed as before. Generic `text.trim` previously also stripped Unicode
  whitespace such as NBSP, Ogham space, EN QUAD through HAIR SPACE, line and
  paragraph separators, NNBSP, and IDEOGRAPHIC SPACE; those characters are now
  rejected instead of silently hidden. All previously documented ASCII-padded
  inputs are unchanged.
- Added `_nic_format_groups` and made `_nic_make_cidr` use it instead of
  calling the public `format_ipv6`. This removes a self-referential call cycle
  that made `format_ipv6` raise `Unknown function 'format_ipv6'` for CIDR text
  and records containing a `/prefix`. `format_ipv6("2001:db8::1/48")`,
  `format_ipv6({address: "2001:db8::1/48"})`, and
  `format_ipv6({cidr: "2001:db8::1/48"})` now format the contained address
  consistently. `format_ipv6_expanded` inherits the same CIDR-aware behaviour.
- `_nic_try_groups_from_value` now falls back to a record's `cidr` field when
  no address field is present, so `format_ipv6`/`format_ipv6_expanded` accept
  CIDR records the same way `normalize` and `parse_cidr6` already did.
- `_nic_try_parse_cidr6` now derives a missing record prefix from an embedded
  `/prefix` in the record's address text or from a `[address, prefix]` address
  wrapper, instead of defaulting such records to `/128`. An explicit record
  prefix field and an explicit/suffixed `cidr` field still take precedence.
  Malformed embedded addresses propagate their typed error.
- A record with only a `cidr` text field and an explicit `prefix`/`bits` field
  now applies that explicit prefix instead of silently parsing the CIDR text as
  `/128`. This also applies when the `cidr` text itself carries a suffix, so
  `{cidr: "2001:db8::1/48", prefix: 64}` resolves to `/64`.
- Nested address records now propagate their own CIDR prefix. For example,
  `{address: {cidr: "2001:db8::1/48"}}` and
  `{address: {address: [[8193, 3512, 0, 0, 0, 0, 0, 1], 64]}}` derive `/48`
  and `/64` respectively instead of falling back to `/128`.
- `normalize` now detects CIDR-bearing record address fields, including an
  embedded `/prefix` suffix, a `[address, prefix]` wrapper, and nested record
  wrappers, and returns the canonical network/prefix form. Plain address
  records and bare `cidr` fields without a prefix still normalize to a bare
  address. `contains` inherits the same corrected record-prefix handling.
- No public signature, return shape, or previously documented valid input was
  removed.

## Tests

All earlier suites are preserved: `tests/net_ipv6_cidr_test.rb` (27 tests) and
`tests/net_ipv6_cidr_slice2_extra_test.rbl` (13 tests) still run unchanged.
New canonical tests cover the original hardening pass plus the record/CIDR
edge cases below.

New canonical `tests/net_ipv6_cidr_slice2_hardening_test.rbl` (11 tests):

- CIDR-aware `format_ipv6` and `format_ipv6_expanded` for text, records,
  `[address, prefix]` wrappers, and mapped `/96` blocks.
- Record prefix derivation from address suffixes, address aliases, and
  `[address, prefix]` wrappers, plus explicit prefix/`cidr` precedence and
  malformed-suffix propagation.
- RFC 5952 compression matrix: longest run selection, leftmost tie-breaking,
  single-zero non-compression, leading/trailing/embedded runs, all-zero and
  all-ones endpoints, and parse/format round-trips.
- Dotted-quad rendering restricted to the IPv4-mapped range, with mapped `/96`
  network, last, mask, size, and containment, and a narrower
  `::ffff:192.168.1.10/120` boundary check.
- ASCII-only edge trimming around addresses, CIDR text, and prefixes, plus
  rejection of NBSP, vertical tab, form feed, EN SPACE, NNBSP, line/paragraph
  separators, IDEOGRAPHIC SPACE, and interior whitespace.
- Stable typed error kinds for empty input, multiple compression, empty and
  excessive groups, invalid hextets, zone IDs, unexpected/invalid prefixes,
  invalid IPv4 tails, interior whitespace, invalid types, and overlong input.
- Stable typed error kinds for malformed CIDR text, records, and lists,
  including list arity, invalid prefixes, bad hextet ranges, and deep nesting.
- Fail-closed handling of non-text and wrong-type values across every public
  API, plus valid padded prefix forms.
- Every prefix length `0` through `128` checked for mask/hostmask complement,
  network/broadcast aliases, containment at both endpoints, canonical CIDR
  idempotence, normalization, and CIDR-aware formatting.
- A 150-iteration deterministic stress loop over generated addresses and
  prefixes checking text, list, record, canonical, mask, normalization, and
  containment cross-form invariants.
- Pathological-size coverage: exact 64/65-character text boundaries, exact
  CIDR text-length boundaries, padded valid inputs, padded over-cap inputs,
  overlong prefixes, and deep list/record nesting bounded by
  `nesting_too_deep`.

New canonical `tests/net_ipv6_cidr_edge_test.rbl` (7 tests):

- CIDR-only records (`{cidr: ..., prefix: ...}`), explicit-prefix override of
  an embedded CIDR suffix, and record prefix derivation through nested
  `address` records and `[address, prefix]` wrappers.
- Canonical `normalize` output for record address suffixes, address aliases,
  list wrappers, nested records, explicit prefixes, and plain address records.
- `contains` with CIDR-only record prefixes and nested record blocks, including
  fail-closed invalid-prefix queries.
- Record prefix precedence matrix covering explicit prefix, suffixed `cidr`,
  embedded address suffix, explicit argument, and padded prefix strings.
- Additional compressed literal placements, single-zero non-compression, full
  eight-hextet IPv4-tail boundaries, and malformed IPv4-tail/CIDR kinds.
- A 120-iteration deterministic stress loop over nested
  `{address: {cidr: "address/prefix"}}` wrappers checking canonical, first,
  last, normalization, and containment invariants against direct records.
- Malformed nested CIDR records for invalid prefixes, leading-zero prefixes,
  multiple compression, bad nested addresses, and overlong wrapper prefixes,
  all failing closed across result, `try_`, `normalize`, and `contains` APIs.

## Verification

- `rb test tests/net_ipv6_cidr_test.rb`: 27/27 passing, exit 0 (original suite
  unchanged).
- `rb test tests/net_ipv6_cidr_slice2_extra_test.rbl`: 13/13 passing, exit 0.
- `rb test tests/net_ipv6_cidr_slice2_hardening_test.rbl`: 11/11 passing,
  exit 0.
- `rb test tests/net_ipv6_cidr_edge_test.rbl`: 7/7 passing, exit 0.
- `bash ops-core/verify.sh net_ipv6_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv6_cidr' passed delta verification (4 test file(s)).`
- `rb lint src/net_ipv6_cidr.rb` and `rb lint` on all test files: exit 0 with
  no warnings. `rb format --check src/net_ipv6_cidr.rb`,
  `tests/net_ipv6_cidr_test.rb`, `tests/net_ipv6_cidr_slice2_hardening_test.rbl`,
  and `tests/net_ipv6_cidr_edge_test.rbl`: exit 0. The preserved
  `tests/net_ipv6_cidr_slice2_extra_test.rbl` was not reformatted so its
  existing line layout remains byte-for-byte unchanged.

## Slice 2 edge-case closure

- Added `_nic_has_field` so explicit record keys are distinguishable from
  absent keys even when their value is `nothing`.
- `_nic_record_field_check` now validates a present `prefix`, `prefix_len`,
  `prefix_length`, or `bits` field even when its value is `nothing`; it also
  rejects an explicit `cidr: nothing` with `invalid_record` instead of silently
  ignoring it.
- `_nic_declares_cidr` treats any present prefix alias as a CIDR declaration,
  keeping `normalize` fail-closed for null prefix fields.
- Absent optional fields retain their previous behaviour: a plain address
  record still defaults to `/128`, and a valid `cidr` field still supplies the
  prefix or address.

New canonical `tests/net_ipv6_cidr_slice2_edgecases_test.rbl` (7 tests):

- Explicit null prefix aliases and null `cidr` fields fail closed across
  result, `try_`, format, normalize, and containment APIs.
- Explicit prefix arguments override embedded suffixes; malformed embedded
  suffixes still fail closed when an explicit prefix is supplied.
- Embedded IPv4 tails cover byte boundaries, leading-zero rejection, missing
  and extra parts, non-decimal signs, trailing separators, and group counts.
- Narrow ASCII trimming versus vertical tab, form feed, NUL, DEL, EN SPACE,
  EM SPACE, line/paragraph separators, and IDEOGRAPHIC SPACE.
- Malformed list arity, bad nested list prefixes, and non-text `cidr`/prefix
  record fields stay typed and never raise from `contains`.
- Containment boundary matrix plus malformed block, null prefix, and invalid
  inner block fail-closed checks.
- IPv4-mapped `/127`, `/128`, and `/96` network/last/size/mask invariants and
  a `/96` through `/128` mapped-prefix round-trip loop.

Verification: `bash ops-core/verify.sh net_ipv6_cidr target-repo` exits 0
with 8 test file(s), including the new 7-test suite (7/7 passing).

No `[BLOCKED_BY_CORE]` condition was encountered.
