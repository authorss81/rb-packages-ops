# sys_semver_parse — Slice 2 Hardening Ledger

Package: `packages/sys_semver_parse` (pkg-sys-114)

Scope: Slice 2 hardening. The existing public API (`semver_parse`,
`semver_compare`, `semver_satisfies`, `semver_bump`) and all 34 original tests
are preserved unchanged. New malformed-input, edge-case, spec-compliance, and
bounded-stress coverage was added.

## Source changes

`src/sys_semver_parse.rb` (mirrored automatically by the
`modules/sys_semver_parse.rb` symlink):

- Added `_ssp_trim_ascii`, so only ASCII space, tab, carriage return, and
  newline are trimmed at version and range boundaries. Non-ASCII whitespace
  (for example NBSP) and control bytes such as vertical tab and form feed are
  no longer silently accepted around versions.
- Added `_ssp_is_operator_character` and a comparator-body check that rejects
  doubled or stacked operators (`<==1.2.3`, `>==1.2.3`, `===1.2.3`, `<<1.2.3`,
  `<>1.2.3`, `~~1.2.3`, `~=1.2.3`, and similar) instead of reinterpreting them
  as a different comparator.
- Added explicit resource bounds: versions are capped at 4096 characters,
  ranges at 16384 characters, comparator sets at 1024 comparators, and record
  pre-release/build lists at 1024 identifiers with at most 4096 characters of
  joined metadata. Bounds fail early with package-prefixed errors.
- Record core fields are still validated as non-negative whole numbers within
  the safe integer range; oversized list metadata and control bytes in
  identifiers now fail before unbounded joining or scanning.
- Bump-part trimming uses the same ASCII-only rules.

No public signatures, return shapes, constants, or documented valid inputs were
removed or renamed. Existing safe-integer ceiling behavior is unchanged.

## Tests

`tests/sys_semver_parse_test.rb`:

- Existing 34 tests (unchanged, passing).
- 11 new tests:
  - doubled/invalid operator rejection and valid-operator preservation;
  - non-ASCII surrounding whitespace rejection with ASCII whitespace retained;
  - zero-major caret behavior, partial hyphen ranges, and build-metadata
    invisibility;
  - long valid identifiers and 500-identifier pre-release/build round trips;
  - oversized version and record identifier-list rejection;
  - oversized and adversarial range rejection with an in-budget 500-comparator
    acceptance case;
  - invalid record core component types and out-of-range numbers;
  - a 300-version parse/compare/satisfies stress sweep;
  - empty union branches and spaced operators;
  - the full SemVer 2.0.0 precedence chain;
  - control-byte and non-ASCII identifier rejection.

## Verification

- `rb test tests/sys_semver_parse_test.rb`: 45/45 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (1 test file(s))`.
- `rb lint` and `rb format --check` on the source and test file: clean.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 review fixes

Addressed the delta-verification review findings without removing any existing
behaviour.

- Record-supplied `prerelease_text`, text-form `prerelease`, `build_text`, and
  text-form `build` are now length-checked before parsing. `_ssp_parse_prerelease`
  and `_ssp_parse_build` reject text over 4096 characters before splitting and
  reject more than 1024 identifiers, closing the text-form bypass around the
  existing list caps.
- Added `_ssp_error_token`, which restricts attacker-controlled fragments to
  printable ASCII, replaces quote/backslash bytes, and truncates to 80 bytes
  with an ellipsis. Range comparator tokens and unknown bump parts now use it,
  and `semver_bump` caps `part` at 4096 characters before lowercasing.
- Added regression tests for oversized record text metadata (all four text
  paths plus the identifier-count cap), sanitized/truncated error messages from
  bump parts and range comparator tokens, and contradictory comparator sets
  returning `no`.
- README and `rb.toml` notes now state that text and list metadata share the
  same bounds and that error fragments are sanitized.

### Slice 3 verification

- `rb test tests/sys_semver_parse_test.rb`: 49/49 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (1 test file(s))`.
- `rb lint` and `rb format --check` on the source and test file: clean.

## Slice 2 follow-up: npm union and zero-bound parity

Additional hardening found by differential testing against `node-semver` 7
(ISC). No existing API, test, or documented valid input was removed.

- Added `_ssp_is_gte_zero` and `_ssp_drop_gte_zero`. A comparator that reduces
  to `>=0.0.0` (for example `>=0`, `>=0.0`, `>=0.0.x`, or a hyphen lower bound
  such as `0.x`) is now unconstrained inside a comparator set, exactly as
  npm's `replaceGTE0` step. This lets another comparator in the same set admit
  pre-release versions from the matching `major.minor.patch` tuple instead of
  the zero lower bound silently rejecting them.
- `_ssp_parse_range` now collapses a union to an any-version range when any
  branch is an any-version branch, matching npm's `Range` constructor. The any
  range still matches only non-pre-release versions unless a comparator admits
  a matching pre-release tuple.
- The two changes align the package with npm for ranges such as
  `^ 0 >= 0.x <= 0.0.0-x.rc.12`, `0.x - 0.0.0-rc.beta.0`,
  `~ 0.0.0-0  0 = *`, and unions containing `<= *` or `>= 0.0.x`.
- Added 3 regression tests covering zero-bound behaviour, any-branch union
  collapse, and preservation of pre-release admission for non-any branches.
- README and `rb.toml` port notes now describe the zero-bound and union rules.

### Follow-up verification

- `rb test tests/sys_semver_parse_test.rb`: 52/52 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0.
- Differential checks against `node-semver` 7: over 2,500 generated
  version/range cases matched, excluding documented intentional differences
  (`==` acceptance, build metadata preservation, and rejection of numeric
  pre-release identifiers above the safe integer ceiling).
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 2 follow-up: boundary and specification regression tests

Added `tests/sys_semver_parse_hardening_test.rbl` (canonical `.rbl` for new
files; the existing `.rb` source and test file are preserved unchanged). Six
additional tests cover:

- exact 4096/4097-character version boundaries for pre-release and build text;
- exact 1024/1025 identifier boundaries for pre-release and build lists and for
  joined text metadata;
- exact 1024/1025 expanded-comparator boundaries;
- every SemVer 2.0.0 specification example version, hyphen-only and numeric
  zero identifiers, build leading zeros, and ASCII lexical precedence;
- malformed versions with internal whitespace, misplaced separators, doubled
  plus signs, and leading-zero numeric identifiers, plus empty operator and
  hyphen-range bodies;
- npm wildcard-operator parity (`<= *`, `>= *`, `> *`, `< *`, `<=x`, `>=x`,
  `<x`, `>x`) and caret/hyphen pre-release admission.

Additional differential verification: 4,838 generated version/range satisfaction
cases and 2,000 comparison pairs matched `node-semver` 7 with zero differences.
A 3,027-case version parse sweep differed only for the existing intentional
cases (`v`/`V` convenience prefixes and rejection of numeric pre-release
identifiers above the safe integer ceiling).

### Boundary regression verification

- `rb test tests/sys_semver_parse_test.rb`: 52/52 passing.
- `rb test tests/sys_semver_parse_hardening_test.rbl`: 6/6 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (2 test file(s))`.
- `rb lint` and `rb format --check`: clean for all source and test files.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 completion: record text validation and final regression coverage

Preserved every existing public API, source path, and test. Added one further
malformed-input path and a new canonical `.rbl` regression suite.

### Source changes

- `_ssp_record_to_version` now honours a record's `text` field, matching the
  parsed-record shape returned by `semver_parse`. A non-empty `text` is parsed
  and validated first; an empty `text` falls back to the structured fields.
- A non-text `text` field now raises the usual package-prefixed error instead
  of being silently ignored. This closes a type-confusion path where malformed
  record metadata could bypass validation.

### Tests

Added `tests/sys_semver_parse_slice3_test.rbl` with seven tests covering:

- record `text` precedence, empty-text fallback, non-text rejection, and
  malformed text rejection through both `semver_parse` and `semver_compare`;
- every SemVer 2.0.0 specification example accepted by the safe-integer policy,
  plus a large set of near-miss malformed versions;
- hyphen endpoints using wildcard operands and wildcard tokens mixed with
  concrete comparators;
- pre-release admission across intersections and any-branch unions;
- bump ceiling rejection and truncation of oversized unknown bump parts;
- exact 4096-character version/metadata and 16384-character range boundaries;
- a 2,000-iteration parse/compare/satisfies stress sweep.

### Differential verification

A generated corpus of 37,368 version/range satisfaction pairs, restricted to
ranges accepted by `node-semver` 7 and excluding the documented intentional
`==` acceptance, matched `node-semver` exactly with zero differences.

### Final verification

- `rb test tests/sys_semver_parse_test.rb`: 52/52 passing.
- `rb test tests/sys_semver_parse_hardening_test.rbl`: 6/6 passing.
- `rb test tests/sys_semver_parse_slice3_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (3 test file(s))`.
- `rb lint` and `rb format --check`: clean for source and new test files.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 2 completion: edge-case, spec-compliance, and stress coverage

Re-verified the existing implementation with `ops-core/verify.sh` and preserved
every existing public API, source file, and test. No spec or precedence defect
remained; this pass adds a bounded prefix-scanning hardening plus regression
coverage.

Source hardening:

- Replaced the repeated `starts_with`/`slice`/`trim` prefix loop in
  `_ssp_parse_text` and `_ssp_parse_partial` with the single-pass
  `_ssp_strip_version_prefix` and `_ssp_skip_whitespace` helpers. This keeps
  the exact same accepted prefix grammar (`=`, `v`/`V`, interleaved ASCII
  whitespace, at most one `v`) while making long runs of prefix characters
  linear instead of quadratic. It also preserves the documented rejection of
  values such as `vv1.2.3`, `v==v1.2.3`, and prefix-only inputs.

Added `tests/sys_semver_parse_slice2_edge_test.rbl` (canonical `.rbl`, eight
tests) covering:

- common npm production ranges (caret, tilde, wildcard, hyphen, union and
  intersections) with boundary accept/reject assertions;
- pre-release admission parity and build-metadata invisibility across
  pre-release identifiers;
- precedence antisymmetry and transitivity over a mixed sample including
  numeric pre-release ordering, build metadata, and safe-integer boundaries;
- separator and control-byte smuggling (NUL, vertical tab, form feed, NBSP)
  around versions and inside pre-release/build identifiers;
- adversarial range spellings including doubled operators, non-trailing
  wildcards, empty operator bodies, malformed hyphen ranges, and conveniences
  that must remain accepted (`>=v1.2.3`, `v1.2.3`, `==1.2.3`, `~> 1.2.3`);
- a bounded invariant/stress sweep tying `semver_parse`, `semver_compare`, and
  `semver_satisfies` together;
- repeated and interleaved prefix handling for both versions and range
  comparators, including a 2,000-character run of `=` prefixes and rejection of
  a second `v` (`vv1.2.3`, `v==v1.2.3`).

Differential spot checks against `node-semver` 7 over 5,361 generated
version/range satisfaction pairs and 6,000 comparison pairs produced zero
differences. A second generated corpus of 15,000 well-formed range/version
pairs, excluding stacked operator spellings that this package intentionally
rejects, also matched `node-semver` with zero mismatches and zero unexpected
errors.

### Final verification

- `rb test tests/sys_semver_parse_slice2_edge_test.rbl`: 8/8 passing.
- Full suite (`rb test` over all five test files): 82/82 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (5 test file(s))`.
- `rb lint` and `rb format --check` on the source and new test file: clean.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening: partial `<` upper-bound parity

Re-verified the package with `ops-core/verify.sh` and preserved every existing
public API, source path, and test. Differential testing against `node-semver` 7
found one remaining range-parity gap, which is now fixed.

### Source change

- `_ssp_expand_comparator` now expands a partial `<` comparator with the same
  `-0` prerelease bound already used by partial `<=`, caret, tilde, and hyphen
  upper bounds. `<1.2` becomes `<1.2.0-0` and `<1` becomes `<1.0.0-0`, matching
  npm. Previously these expanded to `<1.2.0` and `<1.0.0`, so another comparator
  in the same set could admit a boundary prerelease (for example `1.2.0-beta`
  incorrectly satisfied `<1.2 >=1.2.0-alpha`). Full versions are unchanged:
  `<1.2.0 >=1.2.0-alpha` still admits `1.2.0-beta`, exactly as npm.

### Tests

Added `tests/sys_semver_parse_slice3_partial_bound_test.rbl` (canonical `.rbl`,
six tests) covering:

- partial `<` boundary behavior for `<0`, `<0.0`, `<0.1`, `<1`, and `<1.2`,
  including rejection of boundary prereleases and acceptance of lower releases;
- partial `<` interaction with prerelease comparators, `<=` partials, and OR
  unions (including the documented any-branch union collapse);
- additional malformed version spellings (misplaced separators, doubled
  operators, internal whitespace, Unicode non-ASCII identifiers, safe-integer
  overflow) that must be rejected;
- additional malformed range spellings (bare operators, stacked operators,
  single pipes, extra hyphen operands, trailing junk);
- record field precedence (`text`, `prerelease_text`, `build_text`) plus
  numeric/text identifier normalization;
- a 500-iteration bounded stress sweep asserting `<1` and `<1.2` membership and
  that boundary prereleases never leak through.

### Differential verification

- 3,738 curated version/range satisfaction pairs: zero mismatches with
  `node-semver` 7.
- 5,500 generated pairs restricted to npm-valid, non-overflowing ranges: zero
  true/false mismatches after excluding this package's documented `==`
  convenience acceptance. The remaining ERR/`false` differences came from npm
  rejecting partial ranges whose incremented minor exceeds the safe integer
  ceiling, which this package intentionally bounds instead.
- 395 random comparison pairs: zero mismatches.

### Final verification

- `rb test tests/sys_semver_parse_slice3_partial_bound_test.rbl`: 6/6 passing.
- Full suite (`rb test` over all seven test files): 95/95 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (7 test file(s))`.
- `rb lint` and `rb format --check` on the modified source and new test file:
  clean.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening: edge-case and invariant matrix

Added `tests/sys_semver_parse_slice3_edge_matrix_test.rbl` (canonical `.rbl`,
six tests) as a purely additive hardening layer. No existing source, test, or
public API was removed or renamed.

### Coverage added

- the full SemVer §11 precedence chain, numeric-versus-text identifier ordering,
  longer prerelease sequences, hyphen-only identifiers, and build-metadata
  neutrality in comparisons;
- npm parity for exact partial caret bounds (`^0`, `^0.0`, `^0.0.1`,
  `^0.2.3`), tilde bounds (`~0.2.3`, `~1.2.3`), wildcard bounds (`1`, `1.2`),
  partial `<`/`<=` boundaries, and partial hyphen upper endpoints;
- additional malformed versions (empty/whitespace, repeated or misplaced dots,
  doubled `-`/`+`, control separators, non-ASCII identifiers, hexadecimal and
  exponent spellings, safe-integer overflow) and malformed ranges (bare or
  stacked operators, single pipes, logical `&&`, extra hyphen operands,
  trailing junk);
- bounded, sanitized diagnostics for attacker-controlled comparator tokens
  (non-ASCII bytes are replaced and the message stays under 300 characters);
- record metadata normalization for numeric prerelease/build lists, mixed-case
  identifiers, `v`-prefixed text, and text-versus-list precedence failures;
- a 400-iteration deterministic stress sweep asserting parse round-trips,
  strict ordering across six prerelease candidates per base version, and
  prerelease-admission behavior for intersection ranges.

### Final verification

- `rb test tests/sys_semver_parse_slice3_edge_matrix_test.rbl`: 6/6 passing.
- Full suite (`rb test` over all eight test files): 101/101 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (8 test file(s))`.
- `rb lint` and `rb format --check` on the new test file: clean.
- No `[BLOCKED_BY_CORE]` condition was encountered.
