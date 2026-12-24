# net_ipv4_cidr — Slice 3 Hardening Ledger

Package: `packages/net_ipv4_cidr` (pkg-net.protocols.ipv4-152)
Concept: `net.protocols.ipv4_cidr`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 27 original tests and every public
API are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers.

## Source changes

`src/net_ipv4_cidr.rb` (mirrored through the `modules/net_ipv4_cidr.rb`
symlink):

- Added `NCID_WHITESPACE`, `NCID_MAX_RAW_TEXT`, `NCID_MAX_TEXT`, and
  `NCID_MAX_PREFIX_TEXT` constants plus `ncid_is_whitespace` and
  `ncid_trim_ascii` helpers.
- Text boundaries now trim only ASCII space, tab, carriage return, and line
  feed. Unicode whitespace such as NBSP, U+2028, and U+3000 is no longer
  silently stripped; it reaches the strict dotted-quad and prefix parsers and
  is rejected. Existing acceptance of ASCII-padded input is unchanged.
- Added early input bounds: 256 raw characters before trimming and 64
  characters after trimming for address/CIDR text, and 64 raw characters for
  prefix text. Oversized input is rejected before `split`, per-character
  scanning, or record-field resolution, preventing pathological core step-budget
  consumption.
- Explicit prefixes must now agree with embedded CIDR suffixes for text
  inputs. `parse_ip("1.2.3.4/24", 24)` succeeds, while
  `parse_ip("1.2.3.4/24", 8)` returns `nothing`. `parse_cidr` follows the same
  rule and accepts matching embedded text, including netmask and hostmask
  forms, instead of rejecting the value outright.
- Fixed a record inconsistency: when a record supplies both an `ip`/`address`
  field containing CIDR text and an explicit `prefix`, the value is now
  resolved with the same embedded-prefix agreement rule. Previously the CIDR
  text in the address field was rejected even when the prefixes matched.
- `parse_ip` now unwraps record forms (including nested records) before applying
  the explicit-prefix agreement rule. `parse_ip({ip: "1.2.3.4/24"}, 16)` returns
  `nothing` instead of silently ignoring the mismatch, while matching prefixes,
  netmask/hostmask suffixes, and plain records behave as before.
- `parse_cidr` (through `ncid_resolve_cidr`) now applies the same rule when a
  record and a separate explicit prefix argument are supplied. A record whose
  `ip`/`address` field carries CIDR text, including nested record forms and
  netmask/hostmask suffixes, must agree with the argument. For example,
  `parse_cidr({ip: "1.2.3.4/24"}, 24)` returns a `/24` block while
  `parse_cidr({ip: "1.2.3.4/24"}, 16)` returns `nothing`. Records with a plain
  address and an explicit argument still build using that argument, so the
  `network_addr`, `broadcast_addr`, `cidr_to_text`, `is_valid_cidr`, and
  `contains` helpers gain the same consistency without changing their shapes.
- Extended the explicit-prefix agreement rule to every prefix-carrying input
  shape: record `prefix`/`prefix_len`/`prefix_length`/`bits` fields, nested
  records, and two-element `[address, prefix]` list forms. A mismatched or
  malformed embedded prefix now returns `nothing` instead of being silently
  overridden by the argument. `parse_ip` applies the same record-prefix check.
- Records that expose only a `cidr` text field (for example
  `{cidr: "192.0.2.5/30"}`) are now accepted by `parse_cidr`, `parse_ip`, and
  the helpers derived from them, so block records without a separate `ip`
  field round-trip cleanly.

No public signatures, return shapes, or documented valid inputs were removed.

## Tests

`tests/net_ipv4_cidr_test.rb`:

- Existing tests are unchanged and passing.
- 13 new tests:
  - ASCII-only boundary trimming with Unicode whitespace rejection;
  - explicit prefix versus embedded CIDR/netmask/hostmask agreement;
  - record forms (including nested records) honoring explicit-prefix agreement;
  - oversized raw, trimmed, and prefix text rejection with a padded in-budget
    acceptance case;
  - malformed dotted-quad, sign, exponent, hex, separator, repeated-slash,
    leading-zero, non-contiguous-mask, and spaced-prefix forms;
  - record and container field validation, nested records, list arity, and
    record CIDR agreement;
  - extreme low/high addresses across all 32 prefix lengths, including the
    `/1`, `/8`, and `/16` split points and netmask/hostmask arithmetic;
  - a malformed-value matrix exercising every public helper, including both
    containment arguments;
  - universal, nested, boundary, explicit-prefix, list-form, and universal
    `/0` containment cases;
  - 800 deterministic generated address/prefix round trips checking network,
    broadcast, mask, hostmask, CIDR text, integer/octet variants, and membership
    invariants;
  - 400 deterministic adversarial-text fuzz cases over digits, dots, slashes,
    signs, spaces, letters, and colons, asserting that helpers return
    `nothing`/`no` or well-formed results without raising;
  - record plus explicit-prefix agreement for `parse_cidr` and its derived
    helpers, covering matching and mismatched CIDR/netmask/hostmask suffixes,
    nested records, plain addresses, octet lists, invalid prefixes, and
    missing address fields;
  - explicit-prefix agreement for record prefix fields, nested records,
    two-element list forms, `cidr`-only records, and the derived `parse_ip`,
    `network_addr`, `cidr_to_text`, and `contains` helpers.

## Verification

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_test.rb`: 40/40 passing,
  exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (1 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and `rb lint tests/net_ipv4_cidr_test.rb`:
  exit 0 with no warnings.
- `rb format --check` reports that the file would be reformatted both before
  and after this slice because this checkout's formatter removes blank lines
  from the pre-existing files; formatting was intentionally not swept through
  the package to keep the historical diff minimal.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Documented ambiguity (non-blocking)

`mask_to_prefix` accepts either a netmask or a hostmask. The all-ones hostmask
`255.255.255.255` is also the `/32` netmask, and `0.0.0.0` is both the `/0`
netmask and the `/32` hostmask. Netmask interpretation wins: the former returns
`32` and the latter returns `0`. Hostmask round trips therefore hold for
prefixes `1` through `31`; the `/0` and `/32` endpoints are covered explicitly
in the new tests.

## Follow-up hardening (worker-11)

Additional consistency and coverage was added on top of the Slice 3 work above.
No existing API, test, or documented valid input was removed.

- Two-element list blocks now resolve their address element through the same
  explicit-prefix agreement path as records and text. As a result,
  `parse_cidr(["1.2.3.4/24", 24])` agrees and returns the `/24` block while
  `parse_cidr(["1.2.3.4/24", 16])` returns `nothing`. Plain lists such as
  `parse_cidr([10, 20, 30, 40], 12)` continue to build the expected block.
- Records that carry both an `ip`/`address` field and a `cidr` field now derive
  the block prefix from either a bare prefix value or a complete CIDR text. An
  explicit prefix argument must agree with that derived prefix. A record whose
  `ip` text already contains a conflicting CIDR suffix still returns `nothing`.
- `parse_ip` now accepts two-element list blocks, including embedded CIDR,
  netmask, and hostmask text, and applies the same explicit-prefix agreement
  rule as `parse_cidr`.
- Added four hardening tests covering list blocks, records carrying both `ip`
  and `cidr`, list-form `parse_ip` inputs, strict prefix spellings, and a
  200-iteration deterministic consistency stress loop. The suite now has 45
  tests.

Verification after the follow-up:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_test.rb`: 45/45 passing,
  exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr .`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (1 test file(s)).`
- `rb lint` on the source and test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Additional edge hardening (edge suite)

Further consistency fixes and coverage were added without removing any existing
API, test, or documented valid input.

Source changes in `src/net_ipv4_cidr.rb`:

- `parse_ip` now validates a record's own `prefix`/`prefix_len`/`prefix_length`/
  `bits` field against any CIDR suffix embedded in the record address, even when
  no explicit prefix argument is passed. For example,
  `parse_ip({ip: "1.2.3.4/24", prefix: 16})` and
  `parse_ip({cidr: "1.2.3.4/24", prefix: 16})` now return `nothing`, while
  matching prefixes still return the four octets.
- Records that expose only a `cidr` field are now resolved with any separate
  prefix field. `parse_cidr({cidr: "1.2.3.4", prefix: 24})` builds the expected
  `1.2.3.0/24` block, and a conflicting embedded suffix such as
  `{cidr: "1.2.3.0/24", prefix: 16}` returns `nothing` instead of silently
  ignoring the prefix field.
- The `parse_ip` prefix-resolution path was consolidated so explicit prefixes,
  record prefix fields, embedded text suffixes, and two-element list blocks all
  pass through one agreement check. Plain addresses with an explicit prefix
  still build normally, and all previously documented shapes are unchanged.

New canonical test file `tests/net_ipv4_cidr_edge_test.rbl`:

- record-prefix versus embedded-CIDR agreement for `parse_ip`, including
  netmask and hostmask suffixes, nested records, and octet lists;
- `cidr`-only records honoring separate prefix fields across `parse_cidr` and
  the derived helpers;
- rejection of control characters, vertical tab/form feed, non-breaking and
  Unicode spaces, full-width and Arabic-Indic digits, and boolean scalars;
- RFC 1918, loopback, link-local, multicast, TEST-NET, and `/32` host-range
  membership across boundaries;
- RFC 3021 `/31` point-to-point and `/32` host semantics, sizes, and masks;
- netmask and hostmask round trips for every prefix, with the documented
  endpoint ambiguity (`/0` and `/32`) asserted explicitly;
- oversized record, `cidr`, list, and prefix fields rejected before scanning;
- a 300-iteration deterministic stress loop checking records, lists, embedded
  text, and every mismatch shape, plus a hostile-text sweep over malformed,
  Unicode, and IPv6-like inputs.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_edge_test.rbl`: 10/10
  passing, exit 0.
- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_test.rb`: 45/45 passing,
  exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (2 test file(s)).`
- `rb lint` on the source and both test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Record `cidr`-field agreement

A further consistency gap was found and closed: when a record supplied both an
`ip`/`address` field and a valid `cidr` field, a separate record `prefix` field
or explicit prefix argument could silently override the CIDR prefix. For
example, `parse_cidr({ip: "1.2.3.4", cidr: "1.2.3.0/24", prefix: 16})` returned
a `/16` block instead of rejecting the conflict, and `parse_ip` ignored a
record's `cidr` field entirely when an explicit prefix was supplied.

Source changes in `src/net_ipv4_cidr.rb`:

- Added `ncid_cidr_field_prefix` and `ncid_cidr_field_agrees` helpers. A `cidr`
  field may be a bare prefix, a full CIDR text, or a netmask/hostmask suffix.
- `parse_cidr` (through both `ncid_parse_cidr_value` and
  `ncid_resolve_cidr`), `parse_ip`, and every derived helper now reject a record
  whose valid `cidr`-derived prefix conflicts with a record prefix or explicit
  prefix argument.
- Malformed `cidr` fields remain ignored when a separate valid prefix is
  supplied, preserving the documented behaviour that
  `parse_cidr({ip: "1.2.3.4", prefix: 24, cidr: "garbage"}).prefix` is `24`.
  No existing API, test, or documented valid input was removed.

New canonical test file `tests/net_ipv4_cidr_consistency_test.rbl`:

- record-prefix versus valid `cidr`-field agreement for text, numeric, netmask,
  and hostmask forms, including embedded address suffixes;
- derived helpers (`network_addr`, `broadcast_addr`, `cidr_to_text`,
  `is_valid_cidr`, `contains`, integer/octet variants) rejecting conflicting
  explicit prefixes;
- `parse_ip` agreement for direct, nested, text, and numeric `cidr` fields;
- preserved leniency for malformed `cidr` fields beside a valid prefix;
- a 250-iteration deterministic stress loop over generated address/prefix/cidr
  combinations, asserting agreement succeeds and both lower/higher mismatches
  fail.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_consistency_test.rbl`:
  5/5 passing, exit 0.
- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_test.rb`: 45/45 passing,
  exit 0.
- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_edge_test.rbl`: 10/10
  passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (3 test file(s)).`
- `rb lint` on the source and all three test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 final edge hardening (cidr-only record prefixes)

A remaining consistency gap was found while probing `cidr`-only records with
both an explicit prefix argument and a separate record `prefix` field. The
`ncid_resolve_cidr` record branch returned early for records without an
`ip`/`address` field, so the record's own prefix was ignored when an explicit
prefix was supplied. For example, `parse_cidr({cidr: "1.2.3.4", prefix: 16},
24)` returned a `/24` block instead of rejecting the conflict, and the derived
helpers inherited the same behaviour.

Source change in `src/net_ipv4_cidr.rb`:

- The record branch of `ncid_resolve_cidr` now validates a `cidr`-only record's
  `prefix`/`prefix_len`/`prefix_length`/`bits` field against the explicit prefix
  argument before resolving the `cidr` value. A malformed or conflicting record
  prefix returns `nothing`, matching the rule already applied to records that
  carry an `ip`/`address` field and to `parse_ip`.
- Bare `cidr` text with an explicit prefix continues to work
  (`{cidr: "1.2.3.4"}` with `/24`), as do embedded CIDR, netmask, and hostmask
  suffixes with matching prefixes. No public API, return shape, or documented
  valid input was removed.

New canonical test file `tests/net_ipv4_cidr_slice3_test.rbl` (8 tests):

- `cidr`-only record prefix agreement against explicit prefixes, including
  embedded CIDR suffixes and the `/0`/`/32` boundaries;
- netmask and hostmask suffix agreement and conflict rejection;
- propagation of the fix through `network_addr`, `broadcast_addr`, the u32 and
  octet variants, `cidr_to_text`, `is_valid_cidr`, and `contains`;
- malformed record prefixes (`"x"`, empty, out of range, non-integer, boolean)
  and malformed `cidr` values;
- control, NUL, and separator characters rejected everywhere;
- explicit-prefix behaviour for outer list, octet-list, and integer forms;
- a 250-iteration deterministic stress loop over generated `cidr`-only records
  and conflicting lower/higher prefixes.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_test.rbl`: 8/8
  passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (5 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and
  `rb lint tests/net_ipv4_cidr_slice3_test.rbl`: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 extra: parse_ip record cidr versus embedded address suffix

A final consistency gap was found in `parse_ip`: when a record carried an
`ip`/`address` field with an embedded CIDR suffix and a separate `cidr` field,
but no record prefix and no explicit prefix argument, the two prefixes were not
compared. For example, `parse_ip({ip: "1.2.3.4/24", cidr: "1.2.3.0/16"})`
returned the four octets instead of `nothing`.

Source change in `src/net_ipv4_cidr.rb`:

- When no explicit or record prefix is available, `parse_ip` now derives the
  effective prefix from an embedded CIDR suffix in text inputs before applying
  the record `cidr`-field agreement check. Matching suffixes and matching
  numeric, netmask, or hostmask `cidr` values still return the octets; a
  conflict now returns `nothing`. Plain addresses and malformed `cidr` fields
  retain their previous lenient behaviour, and no public API was removed.

New canonical test file `tests/net_ipv4_cidr_slice3_extra_test.rbl` (4 tests):

- direct and nested record `ip` plus `cidr` agreement without an explicit
  prefix, covering text, numeric, netmask, and hostmask forms;
- `/0` and `/32` boundary agreement and rejection;
- a 250-iteration deterministic stress loop over generated embedded suffixes
  and matching or conflicting `cidr` values.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_extra_test.rbl`:
  4/4 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (6 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and
  `rb lint tests/net_ipv4_cidr_slice3_extra_test.rbl`: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 final: two-element list masks and parse_ip list agreement

A final gap was found around two-element `[address, prefix]` list blocks: the
second element only accepted numeric prefix text, and `parse_ip` did not derive
an effective prefix from a list block. As a result, a record whose `ip` field
was a list block could carry a conflicting `cidr` field without being rejected,
for example `parse_ip({ip: ["1.2.3.4", 16], cidr: "1.2.3.0/24"})` returned the
four octets instead of `nothing`. List blocks also rejected contiguous netmask
and hostmask prefixes that the equivalent CIDR text already accepted.

Source changes in `src/net_ipv4_cidr.rb`:

- Added `ncid_prefix_or_mask_value`, which resolves a numeric prefix, a
  contiguous netmask, or a hostmask using the same netmask-first endpoint rule
  as CIDR text parsing. Invalid, non-contiguous, and malformed values return
  `nothing`.
- Two-element list blocks in `ncid_parse_cidr_value` and the explicit-prefix
  branch of `ncid_resolve_cidr` now use this helper, so
  `parse_cidr(["10.20.30.40", "255.240.0.0"])`,
  `parse_cidr(["10.20.30.40", "0.0.15.255"])`, and the explicit-prefix forms all
  build the same `/12` block as `parse_cidr("10.20.30.40/12")`.
- `parse_ip` now derives the effective prefix from a two-element list block when
  no explicit or record prefix is present, and validates both the list prefix
  and any record `cidr` fields against it. Matching list/`cidr` combinations
  still return the four octets, conflicting ones now return `nothing`, and
  malformed `cidr` fields beside a valid list prefix retain their previous
  lenient behaviour.
- No public signature, return shape, or previously documented valid input was
  removed.

New canonical test file `tests/net_ipv4_cidr_slice3_final_test.rbl` (3 tests):

- netmask and hostmask list prefixes across `parse_cidr`, `parse_ip`,
  `cidr_to_text`, `network_addr`, `broadcast_addr`, `is_valid_cidr`, and
  `contains`, including `/0`/`/32` endpoint behaviour, invalid non-contiguous
  masks, bare addresses, leading-zero prefixes, and explicit-prefix agreement;
- `parse_ip` record `cidr` agreement for direct and nested list blocks, numeric,
  netmask, and hostmask prefixes, record prefix fields, and malformed `cidr`
  leniency;
- a 200-iteration deterministic stress loop over generated address/prefix pairs
  checking netmask list round trips, hostmask list round trips for prefixes
  `1` through `31`, derived `parse_ip` prefixes, containment, and lower/higher
  mismatch rejection.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_final_test.rbl`:
  3/3 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (7 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and `rb lint` on every test file: exit 0 with
  no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening: bare netmask/hostmask record `cidr` fields

A remaining inconsistency was found between text/list CIDR parsing and record
`cidr` fields: text accepted `/255.255.255.0` and `/0.0.0.255`, and list blocks
accepted bare netmask/hostmask prefixes, but a record `cidr` field only accepted
a numeric prefix or complete CIDR text. For example,
`parse_cidr({ip: "192.168.1.10", cidr: "255.255.255.0"})` returned `nothing`
instead of the `/24` block.

Source changes in `src/net_ipv4_cidr.rb`:

- `ncid_cidr_field_prefix` now resolves a bare record `cidr` field through
  `ncid_prefix_or_mask_value`, so numeric prefixes, bare netmasks, and bare
  hostmasks all derive the same prefix and take part in the existing agreement
  checks.
- The no-slash record `cidr` path in `ncid_parse_cidr_value` and the explicit
  prefix record path in `ncid_resolve_cidr` now use the same netmask-first
  prefix/mask resolver. Matching record prefixes, explicit prefixes, embedded
  address suffixes, and derived helpers behave consistently; conflicting or
  non-contiguous masks still return `nothing`.
- No public signature, return shape, or previously documented valid input was
  removed. Malformed `cidr` fields beside an already-valid record prefix remain
  ignored as documented.

New canonical test file `tests/net_ipv4_cidr_slice3_cidr_fields_test.rbl`
(7 tests):

- bare netmask and hostmask record `cidr` fields across `parse_cidr` and the
  derived network/broadcast/CIDR/containment helpers, including `/0` and `/32`
  endpoint ambiguity (`255.255.255.255` netmask wins, `0.0.0.0` is `/0`);
- record, explicit, and embedded-prefix agreement plus non-contiguous mask
  rejection;
- `parse_ip` agreement for bare mask `cidr` fields, nested records, and embedded
  address suffixes;
- list arity (`0`, `1`, `3`, `5` elements), five-element and three-element
  rejection, four-octet auto-`/32`, aliases (`network`, `network_addr`, `addr`,
  `host`), prefix aliases, and conflicting alias/`cidr` fields;
- exact 64-character prefix text acceptance, 65-character prefix rejection,
  padded address acceptance below the raw cap, and 257-character raw rejection;
- every prefix `0` through `32` asserted for size, network alignment, broadcast
  span, canonical CIDR idempotence, mask text, mask/hostmask round trips, and
  endpoint sizes;
- a 160-iteration deterministic stress loop over generated addresses and
  prefixes checking bare netmask/hostmask `cidr` agreement, `parse_ip`,
  network/broadcast, containment, and lower/higher conflict rejection.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_cidr_fields_test.rbl`:
  7/7 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (8 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and
  `rb lint tests/net_ipv4_cidr_slice3_cidr_fields_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening: full block round-trips and mask-form parity

The existing implementation already satisfied the acceptance gate, so this pass
was verification-first: every original test file and public API was preserved
and re-run, then additional edge and stress coverage was added to lock in the
contract. No source behaviour was changed or removed.

New canonical test file `tests/net_ipv4_cidr_slice3_hardening_test.rbl`
(7 tests):

- every field of a returned block round-trips through `parse_cidr`,
  `parse_ip`, `format_ip`, `ip_to_u32`, the network/broadcast text and
  integer/octet helpers, `cidr_to_text`, `is_valid_cidr`, `prefix_to_mask`,
  `mask_to_prefix`, and `contains`, including `/0`, `/32`, and non-canonical
  host addresses;
- record address aliases (`ip`, `address`, `octets`, `addr`, `host`,
  `network`, `network_addr`), prefix aliases (`prefix`, `prefix_len`,
  `prefix_length`, `bits`), octet-list auto-`/32`, and list arity rejection;
- netmask and hostmask parity for prefixes `1` through `31` across CIDR text,
  two-element lists, record `cidr` fields, and `parse_ip`, plus the documented
  `/0` and `/32` endpoint ambiguity (netmask interpretation wins);
- containment over both halves of every block for all prefixes `0` through
  `32`, including nested low/high halves, disjoint sibling halves, outside
  boundary probes, and explicit-prefix rejection;
- a malformed-text matrix that exercises every public helper plus
  non-contiguous, truncated, overlong, and out-of-range mask rejection;
- conflicting record `cidr`, record prefix, embedded suffix, and list prefixes
  rejected across `parse_cidr` and `parse_ip`;
- a 300-iteration deterministic stress loop combining generated addresses,
  prefixes, netmask/hostmask text, list forms, record forms, mask round trips,
  and boundary containment.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_hardening_test.rbl`:
  7/7 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (9 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and `rb lint` on every test file: exit 0 with
  no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening: universal boundaries, mask endpoints, and cross-form stress

This pass preserved every existing source path, test, and documented valid
input. The acceptance gate already passed on entry; additional edge and stress
coverage was added to lock in specification boundaries that were not exercised
together.

Source change in `src/net_ipv4_cidr.rb`:

- `ncid_build_cidr` now validates that the resolved address is an integer in
  `0..4294967295` and that the prefix resolves through `ncid_prefix_value`
  before computing hosts, masks, or text. Public callers already validated
  these values, so all documented valid inputs and return shapes are unchanged;
  this is a defensive guard against internal misuse returning malformed blocks.

New canonical test file `tests/net_ipv4_cidr_slice3_stress_test.rbl`
(5 tests):

- universal `/0` and host `/32` blocks across every field and helper, including
  text, integer, and four-octet containment at both ends of the address space;
- record `cidr` endpoint masks and hostmasks (`0.0.0.0`, `255.255.255.255`,
  `128.0.0.0`, `127.255.255.255`), explicit-prefix agreement, and the
  documented netmask-first endpoint ambiguity;
- four-octet lists, octet records, integral float prefixes, and two-element
  list blocks in `parse_ip`, `parse_cidr`, and containment;
- malformed explicit-prefix arguments (booleans, out-of-range numbers, signed,
  leading-zero, padded, fractional, list, and record forms) failing closed
  across every prefix-taking helper while valid padded and integral forms pass;
- a 400-iteration deterministic stress loop over text, record, list, netmask,
  hostmask, and canonical block forms, including lower/higher prefix conflict
  rejection and block arithmetic invariants.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_stress_test.rbl`:
  5/5 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (10 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and
  `rb lint tests/net_ipv4_cidr_slice3_stress_test.rbl`: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 remediation: record field consistency in derived address helpers

The delta gate was failing on `tests/net_ipv4_cidr_slice3_final_edge_test.rbl`
because `format_ip` and `ip_to_u32` still extracted an address from a record
without checking the record's `cidr`/`prefix` fields. For example,
`format_ip({ip: "1.2.3.4", cidr: "1.2.3.0/24", prefix: 16})`,
`format_ip({ip: "1.2.3.4", cidr: "255.0.255.0"})`, and
`format_ip({ip: "1.2.3.4", cidr: "garbage"})` all returned text instead of
failing closed. A plain-address record with only a malformed `cidr` field also
let `parse_ip` return its octets. No existing API, test, or documented valid
input was removed.

Source changes in `src/net_ipv4_cidr.rb`:

- Added `ncid_record_fields_consistent`, which validates a record's
  `prefix`/`prefix_len`/`prefix_length`/`bits` field and requires a resolvable
  `cidr` field to agree with that prefix. When a valid record prefix is present,
  a malformed `cidr` field is still ignored as before; when no prefix is
  present, a `cidr` field must itself be resolvable. `ncid_ip_to_u32` now
  consults it before reading the address field, so `format_ip`, `ip_to_u32`,
  `mask_to_prefix`, `contains`, and `parse_ip` inherit the check for record
  inputs.
- `parse_ip` now rejects a plain address record that has no effective prefix
  (explicit, record, embedded suffix, or list prefix) but carries a malformed
  `cidr` field. The documented leniency is preserved whenever a valid effective
  prefix exists: malformed `cidr` fields beside an embedded suffix, a record
  prefix, or a two-element list prefix are still ignored, and valid `cidr`
  fields alone still resolve normally.
- Canonical blocks and records with matching `prefix` and `cidr` fields are
  unaffected, because their derived prefixes agree.

Verification:

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_slice3_final_edge_test.rbl`:
  5/5 passing, exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (11 test file(s)).`
  All 11 test files pass, including the 45-test original suite.
- `rb lint src/net_ipv4_cidr.rb` and the updated test file: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
