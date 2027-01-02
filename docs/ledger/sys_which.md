# sys_which hardening ledger

Concept id: `sys_sys_which`

## Slice 2 hardening

The existing `src/sys_which.rb` implementation and `tests/sys_which_test.rb`
suite were preserved unchanged in behaviour and coverage. The public API
(`find_in_path`, `which`, `is_executable`) and module entry point remain the
same.

### Source change

- Explicit null metadata is now rejected consistently. Previously an entry such
  as `{path: "/bin/tool", kind: nothing}` silently fell back to the default
  `file` kind even though `mode: nothing`, `executable: nothing`,
  `exists: nothing`, `directory: nothing`, and a null symlink target already
  raised catchable errors. `_sw_normalize_entry` now rejects a present
  `kind`/`type` field whose value is `nothing`; only an absent kind field
  defaults to `file`.

No other implementation change was required. The Slice 2 audit exercised mode
boundaries, textual booleans, every kind alias, field precedence, record maps,
wrapper records, duplicate entries, lexical normalization, root clamping,
relative and absolute symlink targets, final `.`/`..` and trailing-separator
targets, `ENOTDIR` intermediate components, symlink loops, malformed argument
and snapshot shapes, environment aliases, empty-command short-circuiting, and
large/wide/deep stress inputs. The existing resolver already handled those cases
according to the documented POSIX/`shutil.which`/`which`-style semantics.

### New canonical test suites

- `tests/sys_which_slice2_hardening_test.rbl` — 12 tests covering explicit-null
  rejection, numeric and text mode boundaries, boolean spellings, kind aliases,
  field and map-key precedence, wrapper precedence, duplicate-entry first-wins,
  lexical normalization edges, root clamping, symlink target dot segments,
  intermediate non-directories, symlink loops, malformed arguments and
  snapshots, empty-command short-circuiting, `PATH`/`Path`/`path` precedence,
  direct-path environment isolation, and wide/long/deep stress cases.
- `tests/sys_which_slice2_spec_test.rbl` — 4 tests holding 240 deterministic
  differential vectors generated offline from a Python model of POSIX lexical
  normalization plus `ENOTDIR` handling. Each vector pins `is_executable` and
  direct-path `find_in_path` over a one-entry snapshot, with no runtime
  randomness or external dependency.
- `tests/sys_which_edge_test.rbl` — 6 tests adding whitespace-significant
  command names, root and separator-only commands, execute-flag precedence with
  validation of overridden modes and kinds, whitespace and empty record-map
  keys, empty PATH alias values, normalized duplicate entries, and direct-path
  snapshot validation.
- `tests/sys_which_slice2_extra_test.rbl` — 4 supplemental tests pinning high
  permission bits (sticky/setuid/setgid), textual `exists` spellings,
  relative-path symbolic links and chains, PATH trailing and duplicate
  separators, and wrapper/single-entry snapshot interaction with symlinks.

The original `tests/sys_which_test.rb` suite and all public APIs were kept.

### Verification

- `rb test tests/sys_which_test.rb`: 34/34 passing, exit 0.
- `rb test tests/sys_which_slice2_hardening_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/sys_which_slice2_spec_test.rbl`: 4/4 passing, exit 0.
- `rb test tests/sys_which_edge_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_which_slice2_extra_test.rbl`: 4/4 passing, exit 0.
- `rb lint src/sys_which.rb`: exit 0.
- `rb lint tests/sys_which_slice2_hardening_test.rbl`: exit 0.
- `rb lint tests/sys_which_slice2_spec_test.rbl`: exit 0.
- `rb lint tests/sys_which_edge_test.rbl`: exit 0.
- `rb lint tests/sys_which_slice2_extra_test.rbl`: exit 0.
- `rb format --check` on the source and all new test suites: exit 0.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (5 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 hardening

The existing implementation, public API (`find_in_path`, `which`,
`is_executable`), manifest, module links and every earlier test suite were
preserved. Slice 3 added five canonical test suites and one small source
correction found by the generated symlink-budget tests.

### Source change

`_sw_display_path` and the fallback branch of `_sw_lookup_canonical` re-resolve
the requested display spelling after the initial lookup. They previously reused
the symlink-hop depth returned by that first lookup even though the second
resolution starts from a fresh path. That double-counted intermediate directory
symlinks: with 21 or more directory hops, a path still within the 40-hop budget
could be returned as the fully-resolved canonical path instead of the caller's
normalized spelling. The two helpers now use a fresh depth of 0 for their
independent display/canonical re-resolution. The change only affects the
spelling returned for long intermediate symlink chains; executable decisions
and the 40-hop budget are unchanged.

This fix is pinned by the Slice 3 generated directory-chain property test and by
the exact 40-hop directory-chain case in the Slice 3 spec suite.

### New canonical test suites

- `tests/sys_which_slice3_edge_test.rbl` — 6 tests: literal punctuation,
  Unicode, tab and newline command names; direct-path spelling through final
  symlinks; snapshot paths with trailing separators and dot segments; empty PATH
  entry order; relative symlink targets through symlinked parents; empty
  record-map metadata.
- `tests/sys_which_slice3_malformed_test.rbl` — 7 tests: every metadata alias
  with null/NUL/non-text values, malformed environment aliases, malformed
  record maps/wrappers/text entries, near-miss mode/boolean/kind syntax, NUL in
  every path-bearing field, malformed snapshots rejected before lookup, and
  empty-command/path short-circuiting.
- `tests/sys_which_slice3_spec_test.rbl` — 5 tests: complete execute-bit matrix
  for text and numeric modes, exact default PATH order, direct-path environment
  isolation, sparse-directory versus `ENOTDIR` behaviour, and the shared 40-hop
  directory/final symlink budget.
- `tests/sys_which_slice3_stress_test.rbl` — 6 tests: 300-entry record maps,
  400-entry duplicate first-wins lists, 400-entry PATH scans with empty-entry
  runs, 400-component lexical paths with 1000 root-clamp segments, 5000-byte
  command names, and large symlink cycles/chains.
- `tests/sys_which_slice3_generated_test.rbl` — 4 deterministic generated
  property tests over 61 normalization alias families, 81 PATH alias families,
  and every final/directory symlink chain length from 0 through 41.

### Verification

- `rb test tests/sys_which_slice3_edge_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_which_slice3_malformed_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/sys_which_slice3_spec_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/sys_which_slice3_stress_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_which_slice3_generated_test.rbl`: 4/4 passing, exit 0.
- All earlier suites remain passing unchanged.
- `rb lint` and `rb format --check` on the modified source and every new test
  suite: exit 0.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (13 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 2 remediation (auto-remediation)

The previous worker exited without editing files. This pass verified the
existing Slice 2/Slice 3 implementation and suites with `ops-core/verify.sh`
before making changes; no remaining blocker was found, so all working source,
APIs, manifests and earlier tests were preserved unchanged.

### New canonical test suite

- `tests/sys_which_slice2_remediation_test.rbl` — 10 additive tests covering
  explicit-null rejection for every metadata alias (`kind`/`type`,
  `mode`/`permissions`, `executable`/`is_executable`/`x`, `exists`,
  `directory`/`is_directory`/`dir`, and symlink `target`/`destination`/
  `points_to`); path/kind/mode/executable alias precedence; symlink targets
  whose final component is `.`/`..` or whose target is a root; whitespace and
  `0o`/`0O` mode text boundaries; special-file kinds; wrapper versus
  single-entry versus record-map precedence; environment alias precedence;
  case-sensitive normalized map keys; duplicate-path first-wins behavior; and
  long empty-entry PATH runs.

No source change was required. No existing test, public API, manifest or module
entry point was removed or modified.

### Verification

- `rb test tests/sys_which_slice2_remediation_test.rbl`: 10/10 passing, exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (15 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 hardening (auto-remediation)

The existing Slice 2/Slice 3 source, public API (`find_in_path`, `which`,
`is_executable`), manifests, module links and every earlier test suite were
preserved unchanged. `ops-core/verify.sh sys_which` passed before this pass and
no correctness blocker was found, so no source change was required.

### New canonical test suite

- `tests/sys_which_slice3_remediation_test.rbl` — 11 additive tests covering
  normalized record-map key collisions with first-wins shadowing; numeric and
  textual `exists` spellings plus invalid existence values; validation of
  ignored `exists: no` entries; wrapper `entries` precedence over sibling
  fields; `entries` map keys that are ordinary files; nested wrapper/map
  shapes; PATH ordering across directories, non-executable shadows and
  executable files; literal punctuation, colon, hidden-file and `...` command
  names; relative, absolute, mixed-dot, trailing-separator, `..` and root
  symlink targets; whitespace, `0o`/`0O` prefix and near-miss mode text;
  special-file kinds with explicit executable flags; direct paths through
  symlinked parents including `..` traversal; current-directory PATH spellings;
  path-pinned map values, case-sensitive normalized keys and non-record map
  values.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice3_remediation_test.rbl`: 11/11 passing, exit 0.
- `rb lint tests/sys_which_slice3_remediation_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice3_remediation_test.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (16 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 2 edge-matrix hardening (auto-remediation)

The existing Slice 2/Slice 3 source, public API (`find_in_path`, `which`,
`is_executable`), manifests, module links and every earlier test suite were
preserved unchanged. `ops-core/verify.sh sys_which` passed before this pass and
no correctness blocker was found, so no source change was required.

### New canonical test suite

- `tests/sys_which_slice2_edge_matrix_test.rbl` — 10 additive tests covering
  direct commands that normalize to bare or root spellings, sparse parent
  directories and the root PATH entry, scalar record-map values (`yes`/`no`,
  numeric and text modes) with integral float modes, a near-miss malformed
  metadata matrix, `:` separator runs and empty PATH entries, wrapper
  precedence that ignores invalid sibling fields, record-map symlink targets
  pinned to the map key, trailing separators in text snapshot entries,
  intermediate symlink targets ending in a separator or dot segment, and mixed
  alias, empty-entry, long-name and symlink-depth stress inputs.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice2_edge_matrix_test.rbl`: 10/10 passing, exit 0.
- `rb lint tests/sys_which_slice2_edge_matrix_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice2_edge_matrix_test.rbl`: exit 0.
- `rb lint src/sys_which.rbl`: exit 0.
- `rb format --check src/sys_which.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (17 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 2 final audit hardening (auto-remediation)

The existing Slice 2/Slice 3 source, public API (`find_in_path`, `which`,
`is_executable`), manifests, module links and every earlier test suite were
preserved unchanged. `ops-core/verify.sh sys_which` passed before this pass and
no remaining blocker was found, so no source change was required.

### New canonical test suite

- `tests/sys_which_slice2_audit_test.rbl` — 8 additive tests covering
  `PATH`/`Path`/`path` alias precedence where only the winning alias is
  validated, record-map metadata pinned to its key while sibling path aliases
  are ignored, text snapshot entries with dot segments and trailing separators,
  PATH entries that are regular files or symlinks to files, symlink targets
  with duplicate separators and root-clamped `..` segments, direct-path
  isolation from malformed and NUL-bearing PATH shapes while command and
  snapshot validation still apply, scalar record-map mode prefix/range
  boundaries, and a combined alias/empty-entry/symlink-chain stress case.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice2_audit_test.rbl`: 8/8 passing, exit 0.
- `rb lint tests/sys_which_slice2_audit_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice2_audit_test.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (18 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 additional edge hardening (auto-remediation)

The existing Slice 2/Slice 3 source, public API (`find_in_path`, `which`,
`is_executable`), manifests, module links and every earlier test suite were
preserved unchanged. `ops-core/verify.sh sys_which` passed before this pass and
no remaining blocker was found, so no source change was required.

### New canonical test suite

- `tests/sys_which_slice3_hardening_extra_test.rbl` — 8 additive tests covering
  PATH directories that are symbolic links (relative, absolute, chained, and
  followed by `..`), the complete six-directory default PATH order including
  `usr/sbin` before `sbin`, whitespace/case kind aliases in records and record
  maps, numeric permission-mask bounds in records and map scalars, duplicate
  normalized entries where an ignored first record yields to a later live
  record, direct-path isolation from malformed PATH shapes while command and
  snapshot validation still apply, empty-command short-circuiting with invalid
  snapshots, relative PATH entries that climb above the snapshot working
  directory, and `PATH`/`Path`/`path` alias precedence without fall-through.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice3_hardening_extra_test.rbl`: 8/8 passing, exit 0.
- `rb lint tests/sys_which_slice3_hardening_extra_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice3_hardening_extra_test.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (19 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 nested-symlink hardening (auto-remediation)

The existing public API (`find_in_path`, `which`, `is_executable`), manifests,
module links and every earlier test suite were preserved. A nested-final-symlink
edge case was found and fixed.

### Source change

`_sw_entry_is_executable` followed a symlink target with `_sw_resolve_path`,
which resolves every component including a final nested symlink. That bypassed
the target-spelling checks for links reached through another link: for example,
`a -> b` and `b -> "tool/"` was reported executable even though a direct
`b -> "tool/"` link is rejected. The helper now uses `_sw_resolve_prefix` on the
target path so the final nested link is inspected by the same per-hop target
validation as a top-level link. Directory components in the target are still
fully resolved, so intermediate directory links ending in a separator remain
legal, and the 40-hop budget still counts each final link hop. Both
`src/sys_which.rbl` and the supported `src/sys_which.rb` copy were updated.

### New canonical test suite

- `tests/sys_which_slice3_nested_symlink_test.rbl` — 6 additive tests covering
  per-hop target validation for trailing separators and final `.`/`..` targets,
  ordinary and nested chains, loops, self-links, dangling links, directory
  targets, symlinked PATH parents, internal dot segments and duplicate slashes,
  absolute target spellings, root and dotdot targets, and the relative-chain
  40-hop boundary.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice3_nested_symlink_test.rbl`: 6/6 passing, exit 0.
- `rb lint src/sys_which.rbl`: exit 0.
- `rb lint src/sys_which.rb`: exit 0.
- `rb lint tests/sys_which_slice3_nested_symlink_test.rbl`: exit 0.
- `rb format --check` on both source files and the new test suite: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (20 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 extra4 hardening (auto-remediation)

The existing source, public API (`find_in_path`, `which`, `is_executable`),
manifests, module links and every earlier test suite were preserved unchanged.
`ops-core/verify.sh sys_which` passed before this pass and no remaining blocker
or source defect was found, so no source change was required.

### New canonical test suite

- `tests/sys_which_slice3_hardening_extra4_test.rbl` — 6 additive tests covering
  literal colon-bearing list PATH entries versus `:`-split text PATH entries;
  integral float permission masks and numeric boolean spellings with
  non-integral/out-of-range rejection; intermediate symlink targets ending in a
  separator remaining traversable while final target separators and dot forms
  are rejected; single-record, wrapper and duplicate-spelling record-map
  snapshots preserving the first live duplicate; direct list environments and
  `PATH`/`Path`/`path` alias precedence without fall-through; and a deterministic
  200-entry record map mixing `exists` booleans, text modes, file records and
  directory records.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice3_hardening_extra4_test.rbl`: 6/6 passing, exit 0.
- `rb lint tests/sys_which_slice3_hardening_extra4_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice3_hardening_extra4_test.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (24 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 3 extra5 hardening

The existing source, public API (`find_in_path`, `which`, `is_executable`),
manifests, module links and every earlier test suite were preserved unchanged.
`ops-core/verify.sh sys_which` passed before this pass and no remaining blocker
or source defect was found, so no source change was required. The README test
index was extended to list all Slice 3 extra suites.

### New canonical test suite

- `tests/sys_which_slice3_hardening_extra5_test.rbl` — 6 additive tests covering
  text PATH colon runs with root and current-directory entries; absolute symlink
  targets whose dot segments clamp at the root, including root, separator-only
  and directory targets; the complete user/group/other execute-bit matrix with
  setuid/setgid/sticky bits and validation of overridden malformed modes;
  wrapper versus record-map versus single-entry precedence with malformed
  siblings; malformed map values that must be rejected before an early PATH
  match is returned; and a deterministic 300-directory PATH scan mixing shadowed
  files with relative and absolute directory symlinks.

No existing test, public API, manifest or module entry point was removed or
modified.

### Verification

- `rb test tests/sys_which_slice3_hardening_extra5_test.rbl`: 6/6 passing, exit 0.
- `rb lint tests/sys_which_slice3_hardening_extra5_test.rbl`: exit 0.
- `rb format --check tests/sys_which_slice3_hardening_extra5_test.rbl`: exit 0.
- All earlier suites remain passing unchanged.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (25 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 14 fail-closed cwd anchor hardening

The existing source, public API (`find_in_path`, `which`, `is_executable`),
manifests, module links and every earlier test suite were preserved. A review
blocker found that explicit non-searchable `.` metadata only blocked top-level
relative lookups: `_sw_resolve_path` began relative resolution at tree node `1`
without checking `_sw_directory_ok(entries, ".")`, allowing nested relative
paths, relative PATH directories and relative symlinks to bypass the locked cwd
anchor. `_sw_resolve_path` now validates `_sw_directory_ok(entries, ".")` before
any relative traversal, matching the existing absolute-root anchor check.
Omitted `.` metadata still keeps the implicit working-directory anchor and
explicit searchable `.` directories continue to work.

`tests/sys_which_slice14_fail_closed_metadata_test.rbl` was extended with three
tests covering nested relative paths (`sub/tool`, `./sub/tool`, `sub/../sub/tool`),
relative PATH entries (`["sub"]`, `"sub"`), relative symlink resolution, wrapper
and record-map forms, `exists: no` / file / non-executable cwd markers, and the
preserved default behaviour when `.` metadata is omitted.

### Verification

- `rb test tests/sys_which_slice14_fail_closed_metadata_test.rbl`: 7/7 passing, exit 0.
- `ops-core/verify.sh sys_which`: exit 0.

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.


## Reviewer findings remediation

The existing public API (`find_in_path`, `which`, `is_executable`), module
symlinks and package layout were preserved. All four reviewer findings were
addressed in `src/sys_which.rbl`:

- Snapshot duplicate detection now rejects normalized paths that appear with
  both positive and `exists: no` entries in either order, before any lookup.
- Snapshot entry paths with `..` parent traversal after a symbolic-link
  component are rejected fail-closed, while ordinary non-symlink `..`
  traversal remains accepted.
- Missing entry ownership and caller identity default to unresolved values
  rather than root, so owner/group-only execute bits fail closed while the
  world execute bit still grants execution; explicit entry `uid`/`gid` and
  wrapper caller `uid`/`gid`/`groups` continue to work.
- Path, PATH, environment and raw-value budgets are enforced in UTF-8 bytes
  via encoded byte length rather than character counts.

`tests/sys_which_hardening_review_test.rbl` gained four additive regression
tests (11 total) pinning cross-sign duplicate rejection across every public API
and snapshot shape, symlink-crossing snapshot `..` rejection plus ordinary `..`
preservation, unresolved-identity fail-closed behavior with explicit identity
overrides, and multibyte UTF-8 path/PATH/environment/raw-value byte-budget
rejection. Weak catch blocks in `tests/sys_which_test.rbl`/`.rb` (kept
byte-identical) and `tests/sys_which_slice8_adversarial_test.rbl` now assert
`Runtime problem`, the `sys_which:` prefix, bounded messages and intended
message classes. Old fail-open owner/group mode expectations were updated to
the fail-closed unresolved-identity contract.

### Verification

- `rb test tests/sys_which_hardening_review_test.rbl`: 11/11 passing, exit 0.
- `rb test tests/sys_which_test.rbl` and `tests/sys_which_test.rb`: 37/37 passing, exit 0.
- `ops-core/verify.sh sys_which`: exit 0.

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Slice 19 review-edge remediation

- Removed the fixed-name record-key probe and its false positives. Records
  whose fields legitimately match `md4095`, `md4096`, `extra_63`, `extra_64`,
  `x63` or `x64` now behave normally instead of being rejected as oversized.
  Oversized records still fail closed at the field/entry caps after one bounded
  key inspection.
- Fixed relative `..` state tracking in
  `_sw_path_crosses_symlink_parent` so chains of three or more leading `..`
  components retain their full depth and cannot hide a symlink crossed before
  a later parent component.
- Added explicit wrapper depth accounting, wrapper/list node costs, and
  sibling raw-value depth offsets so wrapper snapshots obey the shared depth
  and aggregate budgets.
- Added `tests/sys_which_slice19_edge_test.rbl` with four additive suites
  covering probe-shaped keys across all three public APIs, arbitrary wide
  records/maps for each API, leading-relative-`..` symlink crossing rejection
  plus ordinary parent traversal, and wrapper entries cardinality/budget and
  nesting rejection.

### Verification

- `rb test tests/sys_which_slice19_edge_test.rbl`: 4/4 passing, exit 0.
- `ops-core/verify.sh sys_which`: exit 0 (43 test files).

No `[BLOCKED_BY_CORE]` items.

## Slice 21 edge hardening

- Routed every record-key inspection through one capped helper that performs a
  single key enumeration, rejects over-cap records immediately, and eliminates
  all direct `keys(record)` calls from raw-value budgeting and wrapper/context
  setup. Fixed-name probe templates remain removed so probe-shaped keys stay
  valid.
- Added `tests/sys_which_slice21_edge_test.rbl` covering single probe-shaped
  record-map keys and environment records, nested arbitrary-key record metadata
  budget rejection across all public APIs, and multi-`..` relative
  symlink-parent crossing rejection through `is_executable`, direct
  `find_in_path`, PATH search `find_in_path`, and `which`, plus ordinary
  multi-`..` and relative-through-link control cases.

### Verification

- `rb test tests/sys_which_slice21_edge_test.rbl` (included in full delta gate).
- `ops-core/verify.sh sys_which`: exit 0.
