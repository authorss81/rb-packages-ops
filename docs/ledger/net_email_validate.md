# net_email_validate — Slice 2 Hardening Ledger

Package: `packages/net_email_validate` (pkg-net-185)
Concept: `net_net_email_validate`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`is_email`, `normalize_email`, `split_email`, `local_part_valid`,
`domain_part_valid`) and every earlier test are preserved unchanged. The
package remains pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Slice 2 residual hardening record

Residual run: `ops-core/verify.sh net_email_validate` already passed before
this slice, so every existing API, source path, and test suite was preserved.
This slice adds defense-in-depth work boundaries, synchronizes the bundled
module copy, and pins additional boundary behavior. Version bumped to `0.2.1`.

`src/net_email_validate.rbl` (mirrored into `src/net_email_validate.rb` and
`modules/net_email_validate.rb`):

- `domain_part_valid` now checks the 253-octet domain limit before walking the
  ASCII scan. Any longer domain was already invalid, so accepted inputs are
  unchanged; this keeps a pathological multi-megabyte domain from forcing an
  unnecessary full scan.
- The bundled `modules/net_email_validate.rb` was stale relative to the
  canonical Slice 2 source. It is now byte-identical to both canonical source
  files, so `import net_email_validate` sees the same hardened behavior whether
  `.rbl` or `.rb` is resolved.

`tests/net_email_validate_slice2_residual_test.rbl` (7 tests) adds:

- Every RFC 5322 `atext` character accepted as a one-character dot-atom and at
  both local-part boundaries, including the corresponding full addresses.
- Exact 63/64-octet DNS label edges with leading/trailing hyphen rejection,
  legal interior hyphens, and an exhaustive single-character/trailing-character
  ASCII sweep.
- A quoted-pair of every printable ASCII byte (`0x20..0x7E`) accepted inside a
  quoted local part, including escaped quote and escaped backslash.
- Escaped C0 controls (`0x00..0x1F`) and DEL rejected inside quoted pairs.
- Oversized local and domain helper inputs (70,000 characters) rejected without
  deep scanning, including quoted and hyphen-prefixed variants.
- The inclusive 65,536-character raw-input bound for `is_email`,
  `normalize_email`, and `split_email`, with the 65,537-character case rejected.
- Local-part case preservation during normalization for dot-atom, quoted, and
  space-padded forms.

Residual verification:

- `rb test tests/net_email_validate_slice2_residual_test.rbl`: 7/7 passing,
  exit 0.
- Full package via `bash ops-core/verify.sh net_email_validate`: 14/14
  hardening, 7/7 residual, 9/9 specification, 5/5 stress, 3/3 smoke, and 19/19
  original tests passing, exit 0.
- `rb lint` on both source files, the synced module copy, and the residual test
  file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Layout changes

- Added canonical `src/net_email_validate.rbl`. The original
  `src/net_email_validate.rb` remains in place and is kept byte-compatible with
  the canonical module.
- Added `modules/net_email_validate.rbl` and repository-level
  `modules/net_email_validate.rbl` / `modules/net_email_validate.rb` links so
  `import net_email_validate` resolves from both the package root and the
  workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/net_email_validate.rbl`, concept id `net_net_email_validate`, and
  upstream attribution metadata.

## Slice 2 source changes

`src/net_email_validate.rbl` (mirrored into `src/net_email_validate.rb`):

- Added named limit constants `NE_MAX_LOCAL_OCTETS` (64),
  `NE_MAX_DOMAIN_OCTETS` (253), `NE_MAX_LABEL_OCTETS` (63),
  `NE_MAX_ADDRESS_OCTETS` (254), and `NE_MAX_RAW_INPUT_CHARS` (65536). The
  local, label, domain, and address checks now route through these constants,
  replacing duplicated magic numbers without changing accepted valid inputs.
- `is_email` and `split_email` reject raw text longer than
  `NE_MAX_RAW_INPUT_CHARS` before repeated scanning. This bounds work on
  multi-megabyte inputs while leaving any legal address and ordinary ASCII
  padding accepted. `split_email` remains the documented permissive structural
  helper; only the pathological raw-size guard changed.
- No public signatures, return shapes, or documented valid inputs were removed
  or altered.

## Slice 2 tests

Original `tests/net_email_validate_test.rb` (19 tests) is untouched and still
passes.

New canonical `tests/net_email_validate_test.rbl` (3 tests) provides a compact
nominal + edge/failure smoke suite in `.rbl` form.

New `tests/net_email_validate_slice2_hardening_test.rbl` (14 tests) adds:

- Uniform non-text rejection (`0`, `1`, `-1`, `3.5`, booleans, `nothing`,
  lists, and records) across every public API.
- Empty and whitespace-only rejection across ASCII whitespace, NBSP, OGHAM
  space, Mongolian vowel separator, EN/EM spaces, line/paragraph separators,
  NNBSP, medium mathematical space, ideographic space, BOM, zero-width, joiner,
  and word-joiner characters.
- A complete C0 (`U+0000..U+001F`) sweep at the local start/middle, domain
  middle, and address edges; DEL; and a complete C1 (`U+0080..U+009F`) sweep
  constructed from explicit UTF-8 2-byte encodings.
- Unicode separator and format characters rejected at both edges and inside the
  local and domain parts, including normalization rejection.
- Exhaustive printable ASCII sweeps: every byte `0x21..0x7E` is checked as a
  dot-atom local character and as a DNS label character, pinning exact
  atext/LDH acceptance; every byte `0x20..0x7E` is checked inside a quoted
  local part.
- Quoted-pair boundary cases: escaped quote, escaped backslash, doubled
  backslash, trailing escaped quote, lone trailing backslash, and an unclosed
  quoted string.
- Exact quoted-local and domain-total limits, including a 64-octet quoted local
  and 253/254-octet domain totals.
- Unbalanced quotes, doubled separators, multiple `@` outside quotes, and
  quoted `@` separator ambiguity, plus structural `split_email` equality for
  escaped quoted separators.
- Normalization idempotence and local-part case preservation across ASCII,
  quoted, subdomain, and single-label addresses.
- Display names, angle brackets, comments, comma lists, `mailto:`, address
  literals, IPv6 literals, statements, path suffixes, percent signs, and
  underscores rejected.

New `tests/net_email_validate_slice2_spec_test.rbl` (9 tests) adds:

- The full RFC 5322 `atext` alphabet accepted one character at a time in a
  dot-atom, with leading/trailing/consecutive dots and reserved separators
  rejected.
- Exact RFC 5321 local-part and mailbox path boundaries (64/65 octets and
  254/255 octets), including normalization of the accepted boundary.
- Exact RFC 1035 label and domain boundaries (63/64 and 253/254 octets).
- LDH hostname rules: single-label names, numeric labels, uppercase labels,
  A-labels, interior hyphens, and rejection of empty labels, edge hyphens,
  underscores, spaces, brackets, and leading/trailing/doubled dots.
- Quoted-string escaping rules and rejection of empty, unclosed, bare-quote,
  incomplete-pair, and non-ASCII quoted content.
- `split_email` selecting the last `@` outside a quoted local part across
  plain, doubled, quoted, escaped, and multi-`@` forms.
- Normalization trimming ASCII padding and lowercasing only the domain.
- Out-of-scope forms (display names, comments, address literals, IDNs) and
  non-space padding rejected.

New `tests/net_email_validate_slice2_stress_test.rbl` (5 tests) adds:

- A 70,000-character address rejected before deep scanning by `is_email`,
  `split_email`, and `normalize_email`, plus oversized local/domain helper
  rejection.
- 1,000 spaces of padding on each side of a valid address still accepted and
  normalized, while 70,000 spaces on either side are rejected by the raw bound.
- A 127-label, exactly 253-octet domain accepted; 255-octet and 1,000-label
  domains rejected by every relevant API.
- 1,000-character local parts, labels, and quoted locals rejected.
- 1,000 consecutive dots and 1,000 consecutive `@` characters rejected by
  validation while `split_email` still returns the last structural separator.

## Slice 2 verification

- `rb test tests/net_email_validate_test.rb`: 19/19 passing, exit 0 (original
  suite unchanged).
- `rb test tests/net_email_validate_test.rbl`: 3/3 passing, exit 0.
- `rb test tests/net_email_validate_slice2_hardening_test.rbl`: 14/14 passing,
  exit 0.
- `rb test tests/net_email_validate_slice2_spec_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/net_email_validate_slice2_stress_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/net_email_validate_slice2_residual_test.rbl`: 7/7 passing, exit 0.

## Current run (2026-12-10)
- Ran each `packages/net_email_validate/tests/*.(rb|rbl)` via `rb test ...`: all passed (57 tests total across the 6 files). No source/tests deleted; all existing APIs preserved.
- Ran the required gate from the workspace root with the target repository explicitly supplied: `bash ops-core/verify.sh net_email_validate target-repo`. All 6 test files passed (14 + 7 + 9 + 5 + 3 + 19 = 57 tests) and the gate exited 0.
- `rb lint` on `src/net_email_validate.rbl`, `src/net_email_validate.rb`, `modules/net_email_validate.rb`, and the canonical `.rbl` tests exits 0 with no warnings.
- An earlier attempt from inside the target repository could not locate `ops-core/verify.sh`; that stale note is superseded. The harness lives one directory above the target repository and was found and run successfully.

No `[BLOCKED_BY_CORE]` condition remains for this package; no compiler or stdlib support is missing, and the acceptance command passes unchanged.

## Additional edge-matrix run (2026-12-10)

Added `tests/net_email_validate_slice2_edge_matrix_test.rbl` (6 tests) without
modifying the source or any existing test. It extends coverage with:

- Padded structural splits using tab, NBSP, ideographic space, line/paragraph
  separators, and a trailing newline, while `is_email` still rejects control and
  Unicode padding.
- An atext-only local part using every RFC 5322 special character, its dot-edge
  failures, and quoted locals whose content is entirely spaces.
- Quoted locals containing consecutive `@` characters and dot runs, escaped
  backslash/quote pairs, and normalization that preserves the quoted content
  while lowercasing only the domain.
- Numeric, uppercase, and interior-hyphen DNS domains, including normalization,
  plus rejection of hyphen-adjacent label edges.
- Additional non-text records and nested lists rejected uniformly by every
  public API.
- Quoted-content rejection for NUL, DEL, NBSP, and ideographic space.

Verification after this addition:

- `rb test tests/net_email_validate_slice2_edge_matrix_test.rbl`: 6/6 passing,
  exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 7 test
  files pass (14 + 7 + 9 + 5 + 3 + 6 + 19 = 63 tests).

No `[BLOCKED_BY_CORE]` condition was encountered.

## Additional cross-limit run (2026-12-10)

Added `tests/net_email_validate_slice2_limits_test.rbl` (4 tests) without
modifying the source or any existing test. It extends coverage with:

- Composition of the independent limits: a 252-octet domain with a one-octet
  local part is accepted at exactly 254 octets, while the same domain with a
  two-octet local part, or a valid 253-octet domain with any local part, is
  rejected by the total-address limit.
- A 64-octet local part against 189- and 190-octet domains, and a 64-octet
  quoted local part at the total-address boundary, pinning that local, domain,
  and total limits are enforced together rather than in isolation.
- Escaped quotes inside quoted locals, including an escaped quote immediately
  before an `@`, proving the separator scan keeps `@` inside the quoted local
  while still selecting the last structural separator outside it.
- Escaped space and dot inside quoted locals, plus quoted reserved separators
  (`[`, `]`, `(`, `)`, `,`, `:`, `;`, `<`, `>`) that are legal only because
  they are quoted.
- Domain edge composition for interior hyphens, all-hyphen labels, hyphen
  adjacent to a dot, numeric labels, and normalization of mixed-case domains.

Verification after this addition:

- `rb test tests/net_email_validate_slice2_limits_test.rbl`: 4/4 passing,
  exit 0.
- `rb lint` on both source files, the synced module copy, and the new test
  file: exit 0 with no warnings.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 8 test
  files pass (6 + 14 + 4 + 7 + 9 + 5 + 3 + 19 = 67 tests).

No `[BLOCKED_BY_CORE]` condition was encountered.

## Additional supplementary edge run (2026-12-10)

Added `tests/net_email_validate_slice2_supplement_test.rbl` (5 tests) with no
source changes and no changes to any earlier assertion. It closes remaining
gaps that the earlier suites did not pin explicitly:

- `split_email` leaves non-White_Space C0 controls (U+001C file separator and
  U+001F unit separator) in place instead of trimming them, while `is_email`
  and `normalize_email` still reject those same raw inputs.
- Unicode compatibility look-alikes are rejected by the ASCII field checks:
  fullwidth `a`, fullwidth `@`, mathematical bold `a`, and the ideographic
  space are rejected in local parts, domains, and full addresses, while
  `split_email` still trims only the documented Unicode whitespace.
- At the exact 254-octet address boundary, legal ASCII space padding on both
  sides is still ignored and normalization lowercases only the domain; the
  255-octet form remains rejected even with padding.
- A 64-octet quoted local part survives normalization and structural splitting
  unchanged, while an over-limit quoted local (124 octets) is rejected.
- Escaped backslash and escaped quote pairs immediately before an `@` keep the
  separator inside the quoted local part; an extra unquoted `@` still makes the
  whole address invalid.

Verification after this addition:

- `rb test tests/net_email_validate_slice2_supplement_test.rbl`: 5/5 passing,
  exit 0.
- `rb lint` on both source files, the synced module copy, and the new test
  file: exit 0 with no warnings.
- `bash ops-core/verify.sh net_email_validate`: exit 0; all 10 test files pass
  (9 + 6 + 14 + 4 + 7 + 9 + 5 + 5 + 3 + 19 = 81 tests).

No `[BLOCKED_BY_CORE]` condition was encountered.

## Final conformance run (2026-12-10)

Added `tests/net_email_validate_slice2_conformance_test.rbl` (5 tests) with no
source changes and no changes to any earlier assertion. It closes the remaining
placement and round-trip gaps:

- Dot placement inside dot-atoms is checked for every length 1 through 8: dots
  are rejected at both edges, a single interior dot is accepted at every
  position, and doubled interior dots are rejected.
- A 63-octet DNS label accepts an interior hyphen at every one of its 61
  interior positions, while leading and trailing hyphens remain rejected.
- Escaped quoted separators (`\@`, `\"`, `\\`, `\.`, `\ `, `\[`, `\]`) keep
  `split_email`, `is_email`, and `normalize_email` aligned, including
  normalization idempotence.
- Normalization and splitting round-trip every supported local-part shape:
  single-character, dotted, tagged, full atext, mixed atext, quoted spaces,
  quoted `@`, quoted escaped quote/backslash, and quoted dot runs.
- Over-limit dot-atoms and DNS labels still fail closed at 65- and 64-octet
  component lengths, while legal dot-separated labels and the 253-octet domain
  remain accepted; adding a 64-octet local part to that domain is rejected by
  the total-address limit.

Verification after this addition:

- `rb test tests/net_email_validate_slice2_conformance_test.rbl`: 5/5 passing,
  exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 12 test
  files pass (9 + 5 + 6 + 6 + 14 + 4 + 7 + 9 + 5 + 5 + 3 + 19 = 92 tests).

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening run (2026-12-10)

Package version bumped from `0.2.1` to `0.3.0`. The existing source and every
earlier test file were preserved unchanged. A fresh `ops-core/verify.sh`
residual run passed before this slice, and targeted probing found no remaining
source blocker, so Slice 3 is purely additive test hardening:

- `tests/net_email_validate_slice3_edge_test.rbl` (11 tests): uniform non-text
  error paths across all five public functions; leading/trailing/doubled/tripled
  and quoted `@` separator matrices; expanded dot-atom, quoted-string, and LDH
  label matrices; bidi-control, zero-width, combining-mark, look-alike, and
  emoji spoofing rejection; ASCII-space-only padding; C0/DEL control rejection;
  header-injection and out-of-scope form rejection; exact local/domain/total
  limit composition; normalization invariants; and structural split trimming.
- `tests/net_email_validate_slice3_property_test.rbl` (4 tests): final verdict
  equals `local_part_valid` AND `domain_part_valid` AND the 254-octet total
  check across a local/domain corpus; normalization/split round-trips; the last
  unquoted separator rule over quoted and escaped locals; and quoted backslash
  parity, where even runs close the quote and odd runs leave it escaped.
- `tests/net_email_validate_slice3_stress_test.rbl` (5 tests): the inclusive
  65,536-character raw-input bound and 65,537-character rejection across
  `is_email`, `split_email`, and `normalize_email`; 100,000-character local,
  domain, and quoted-local fields; label/domain boundaries at 63/64 and
  252/253/254/255 octets; 127- and 128-label domains; 100,000 repeated dots;
  5,000 and 70,000 repeated `@` characters; 100-backslash quoted locals; and a
  254-octet address padded to exactly 65,536 characters, accepted and
  round-tripped, with the 255-octet address still rejected even at 65,535 raw
  characters.

Verification:

- `rb test tests/net_email_validate_slice3_edge_test.rbl`: 11/11 passing, exit 0.
- `rb test tests/net_email_validate_slice3_property_test.rbl`: 4/4 passing,
  exit 0.
- `rb test tests/net_email_validate_slice3_stress_test.rbl`: 5/5 passing, exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 15 test
  files pass (9 + 5 + 6 + 6 + 14 + 4 + 7 + 9 + 5 + 5 + 11 + 4 + 5 + 3 + 19 =
  112 tests).
- `rb lint` on the three new Slice 3 test files, both source files, and the
  bundled `.rb` module copy: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.


## Slice 3 final hardening run (2026-12-11)

Purely additive follow-up after a fresh `ops-core/verify.sh` residual run
passed. No existing source, API, test, or assertion was deleted or altered.
Added `tests/net_email_validate_slice3_final_test.rbl` (5 tests):

- A total-limit composition matrix for every local-part length from 1 through
  64: a valid domain is generated at exactly the length that makes the address
  254 octets (accepted and normalized) and at one octet longer for a 255-octet
  address (rejected), proving the local, domain, and total limits interact
  correctly rather than only at a few sample sizes.
- Component helpers do not trim: `local_part_valid` and `domain_part_valid`
  reject leading/trailing spaces, interior spaces, and tabs, while `is_email`
  accepts only ASCII space padding and `split_email` trims structurally.
  Quoted-local interior spaces remain content.
- Malformed quote placements (quotes in the domain, bare interior quotes,
  doubled quotes, escaped quote outside a quoted local, and unbalanced quoted
  forms) are rejected by `is_email` and `normalize_email`; `split_email` never
  throws on those shapes, and a valid escaped-pair quoted local still passes.
- Multi-byte UTF-8 sequences (2-, 3-, and 4-byte, combining mark, and bidi
  control) are rejected in every local, domain, and edge position, while an
  ASCII A-label domain remains valid.
- Padding counts 0 through 8 on both sides preserve `is_email`, normalization
  idempotence, and structural splitting; one tab anywhere still fails closed.

Verification:

- `rb test tests/net_email_validate_slice3_final_test.rbl`: 5/5 passing, exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 17 test
  files pass (125 tests total).
- `rb lint` on the new test file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 exhaustive ASCII addendum (2026-12-11)

Purely additive follow-up after a fresh `ops-core/verify.sh` residual run
passed. No existing source, API, test, or assertion was deleted or altered,
and no source change was needed because the existing guards already fail
closed. Added `tests/net_email_validate_slice3_addendum_test.rbl` (5 tests):

- Every 7-bit ASCII byte (`0x00..0x7F`) is checked as a one-character local
  part and DNS label, pinning the exact atext and LDH alphabets including
  controls, space, dot, hyphen, DEL, and all printable specials.
- Every 7-bit ASCII byte is checked as the second character of a local part
  and label, covering dot-atom continuation and legal interior hyphens, with
  leading/trailing hyphen rejection asserted separately.
- Every printable byte (`0x20..0x7E`) is accepted as quoted content, using a
  quoted pair for a literal quote or backslash, while bare interior quotes and
  dangling backslashes remain rejected.
- A 64-octet quoted local part built from plain text, an escaped quote, and an
  escaped backslash composes with a 189-octet domain to exactly 254 octets and
  normalizes, while the 65-octet variant makes a 255-octet address that fails.
- A deterministic 600-case pseudo-random printable-ASCII corpus proves
  `is_email` always agrees with the composed local/domain/total verdict and
  that a successful normalization is valid and idempotent.

Verification:

- `rb test tests/net_email_validate_slice3_addendum_test.rbl`: 5/5 passing,
  exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 18 test
  files pass (130 tests total).
- `rb lint` on the new test file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 gap-fill hardening run (2026-12-11)

Purely additive follow-up after a fresh `ops-core/verify.sh` residual run
passed. No existing API or assertion was deleted or altered. The canonical
`src/net_email_validate.rbl` gained defense-in-depth component bounds that do
not change any accepted input:

- `ne_quoted_local_valid` now rejects a quoted local part longer than
  `NE_MAX_LOCAL_OCTETS` itself instead of relying only on the caller.
- `ne_dot_atom_valid` now rejects an empty or over-64-octet dot-atom itself,
  so an oversized internal call fails closed before scanning.
- `ne_find_separator` now refuses raw text longer than
  `NE_MAX_RAW_INPUT_CHARS`, keeping the scanner self-bounded even if a future
  caller omits the public guard.

The legacy `src/net_email_validate.rb` and bundled `modules/net_email_validate.rb`
remain byte-identical to the canonical source.

Added `tests/net_email_validate_slice3_gapfill_test.rbl` (6 tests):

- A local part of 65 octets paired with a legal 188-octet domain makes a
  254-octet address that is still rejected, proving the local limit is
  independent of the total-address limit; the same applies to a 65-octet
  quoted local, while the 64-octet forms remain accepted and normalizable.
- A 64-octet DNS label inside a legal 252-octet domain is rejected even though
  the domain total and the 254-octet address total are legal, while the
  matching 63-octet-label domain remains valid.
- Every C0 control, DEL, and a representative set of 2-, 3-, and 4-byte UTF-8
  sequences, combining marks, bidi controls, BOM, and Unicode spaces are
  rejected at the start, middle, and end of a quoted local part.
- The inclusive 65,536-character raw bound is exercised with a tab or NUL
  replacing one padding byte and with 65,537 characters, keeping the raw-size
  guard and the control/non-ASCII precheck composed.
- A deterministic 800-case mixed-byte corpus including quotes, backslashes,
  separators, controls, and multi-byte UTF-8 agrees with the documented
  fail-closed verdict, and successful normalizations stay valid and
  idempotent.
- Normalization preserves the local part across A-label, numeric, single-label,
  and quoted domains while lowercasing only the domain.

Verification:

- `rb test tests/net_email_validate_slice3_gapfill_test.rbl`: 6/6 passing, exit 0.
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0; all 19 test
  files pass (136 tests total).
- `rb lint` on the canonical source, both synced `.rb` copies, and the new test
  file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
