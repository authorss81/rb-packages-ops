# data_csv_table — Slice 3 Hardening Ledger

Package: `packages/data_csv_table` (pkg-data.formats.csv-157)
Concept: `data.formats.csv_table`
Scope: Slice 3 hardening (edge cases, malformed inputs, RFC 4180 spec
compliance, and bounded stress coverage). The existing public API, manifests,
README contract, and all 63 original tests in
`tests/data_csv_table_test.rb` are preserved unchanged. New canonical files use
the `.rbl` extension; the existing `.rb` source and module symlinks remain
supported, with the `.rb` source kept byte-identical to the canonical `.rbl`
implementation.

## Changes

Source (`src/data_csv_table.rb`, mirrored through
`packages/data_csv_table/modules/data_csv_table.rb` and repository-root
`modules/data_csv_table.rb`):

- Added `_dct_is_whole_number`, a finite whole-number predicate that also
  rejects non-finite values without relying on later arithmetic. It now backs
  column indexes, row indexes, `has_column`, `get_cell`, and `set_cell`, so
  integral floats such as `1.0` remain accepted while fractional and
  non-finite values fail deterministically.
- Rejected the UTF-8 BOM as a structural character: delimiter, quote, and
  escape options now fail when set to the BOM, and comment markers may not
  begin with the BOM. This prevents a quoted first field from being
  misread as the global input BOM during its own round-trip.
- Strengthened `_dct_is_table` to require a record-shaped table with a list
  `header`, a record `options`, and a list `rows` whose entries are all lists
  (plus the existing `kind` check). Malformed or merely kind-tagged records now
  fail through the package error path instead of reaching field access with
  inconsistent shapes.
- Added raw-row validation to `_dct_header_of` and `_dct_rows_of`, so a list
  containing scalar entries is rejected by every read-only helper instead of
  being silently treated as an empty or partial table.
- Made `to_csv` enforce `strict_width` for table records, rejecting ragged
  rows on output just as the constructors and `add_row` already do on input;
  explicit writer options can still override the table setting. Raw row lists
  now use their first row as the header-width baseline when `strict_width` is
  enabled, so ragged raw output is rejected there too.
- Made text column lookup use the table `index` when it is a valid record and
  fall back to the ordered header otherwise, preserving first-occurrence
  duplicate semantics while tolerating index-less reconstructed tables.
- Normalized header cells to text inside `_dct_header_of` for hand-built table
  records, so read-side helpers, projections, record conversion, and mutations
  agree with constructor output and raw-list behavior even when a caller
  hand-writes non-text header cells.
- Made `_dct_make_table` normalize the header and every row it stores, so all
  constructed and derived tables satisfy the documented "every cell is text"
  invariant. This closes a real defect where `add_row` and `add_column` on a
  hand-built table with numeric or boolean header cells crashed while building
  the header index (`namedtuple field names must be text`), and where `set_cell`
  could leave untouched raw cells behind.
- Made `add_row` and `add_column` operate on the normalized header and compare
  normalized names for duplicate detection. A hand-built header of `[1, "a"]`
  now rejects adding `"1"` just like a constructor-built table, instead of
  bypassing the duplicate check and producing an ambiguous header.
- Kept parser and writer behavior for all previously valid inputs unchanged:
  BOM stripping, LF/CRLF/CR records, quoted delimiters, doubled quotes,
  optional escapes, comments, empty fields, ragged rows, deterministic
  serialization, immutable mutations, and record conversion.

## Tests

Existing `tests/data_csv_table_test.rb` (63 tests) is untouched and passes.

New canonical `tests/data_csv_table_hardening_test.rbl` (18 tests):

- BOM structural-character rejection across parser, row parser, and writer.
- Malformed table records rejected by headers, rows, row count, selection,
  serialization, and mutation entry points.
- Integral-float indexes accepted; fractional and out-of-range indexes
  rejected; whole-number helper coverage.
- Empty, newline-only, delimiter-only, quoted-empty, CR-only, mixed-line-ending,
  comment-at-EOF, multibyte comment, and custom CR/LF embedded-break cases.
- Multibyte quote/delimiter/escape/comment round-trips, every documented writer
  quoting trigger, and quote-disabled safe/unsafe field matrices.
- Strict and lenient malformed-quote matrices, invalid option combinations and
  non-record options across all constructors, filters, and the writer.
- NUL, bell, vertical tab, form feed, combining marks, emoji, CJK, and astral
  plane text preservation; BOM handling limited to input start.
- Duplicate-header and strict-width rules for `from_rows`, `from_records`, and
  `parse_csv`; ragged selections, filters, groups, and mutation validation;
  sparse/scalar/invalid record conversion.

New canonical `tests/data_csv_table_stress_test.rbl` (6 tests):

- 5,000 mixed rows with quoted, commented, tabbed, and embedded-newline cells
  round-tripped through comments and serialization.
- A 120,000-character quoted field preserved through parse, write, record
  conversion, and rebuild.
- Thousands of addressable columns round-tripped by name and index.
- Thousands of distinct group keys retained in first-seen order.
- Six repeated parse/write cycles with custom delimiter, quote, escape,
  comment, and line-ending options staying byte stable.
- Adversarial long quote and escape runs fail fast without hanging.

New canonical `tests/data_csv_table_slice3_spec_test.rbl` (11 tests) covers
RFC 4180 reading vectors, unsafe-field round-trip matrices, repeated option
cycles, malformed-quote strictness, structural option conflicts, BOM/comment
boundaries, hand-built table option normalization, sparse record conversion,
empty/header-only behaviour, alias precedence, and a 1,500-row mixed table.

New canonical `tests/data_csv_table_slice3_extra_test.rbl` (11 tests) covers
API misuse, non-text sources, unsupported writer inputs, selector/index type
checks, mixed numeric/name projections, empty filters and groups, header-only
tables, mutation validation/immutability, record normalization, trim/skip
interactions, custom line endings, and raw-row read-only helpers.

New canonical `tests/data_csv_table_slice3_audit_test.rbl` (3 tests) closes the
remaining defensive gaps: raw row lists with scalar entries are rejected by
`headers`, `columns`, `column_names`, `rows`, counts, and `to_csv`; malformed
table records whose `rows` contain non-list entries are rejected by every
reader and mutation path; and `to_csv` enforces `strict_width` for table
records while still honoring an explicit override.

New canonical `tests/data_csv_table_slice3_hardening_extra2_test.rbl` (12
tests) and `tests/data_csv_table_slice3_hardening_extra3_test.rbl` (13 tests)
cover empty/unusual headers, quoted header round-trips, `has_header: no`,
raw-row serialization, mixed name/index projections, ragged padding, scalar
filter/group normalization, comment-prefix boundaries, quote-disabled writers,
control/Unicode round-trips, mutation payload validation, stale/malformed
index records, bounded error fragments, multibyte `quote_all`, numeric header
names versus numeric indexes, header-only mutations, empty projections,
unusual group keys, unknown-option preservation, escape/doubled-quote
interoperability, ambiguous first-field comments, and a deterministic
writer/parser invariant.

New canonical `tests/data_csv_table_slice3_edge_cases_test.rbl` (6 tests) adds
BOM-only input handling, header-only writer permutations, explicit duplicate
record headers with sparse keys, scalar normalization across filters, groups,
and `add_column`, whitespace comment markers with quoted leading spaces,
raw-row `quote_all`/`include_header`/`trailing_newline` interactions, and
newline/emoji group and header keys.

New canonical `tests/data_csv_table_slice3_contract_test.rbl` (4 tests) adds
text normalization for hand-built header cells across reads, selectors,
projections, record conversion, mutation, and serialization; integral-float
selector parity across selection, filtering, grouping, projection, and
mutation with fractional/non-finite rejection; alias entry-point equivalence
for `parse`/`parse_table`/`from_csv` and `stringify`/`serialize`/`format_csv`;
quote-disabled literal quote/backslash/equals round-trips; and uniform
malformed raw-row rejection across every read-only helper.

New canonical `tests/data_csv_table_slice3_final_test.rbl` (5 tests) adds
composition coverage for BOM plus comments, trimming, custom delimiters, and
skipped blank lines; byte-stable quote-all output with escape and comment
options; comment-looking raw cells through writer/parser/filter/group paths;
projection and mutation header-order plus unknown-option preservation; and
scalar normalization across equality filters, grouped counts, and fill values.

New canonical `tests/data_csv_table_slice3_hardening_extra4_test.rbl` (7 tests)
adds degenerate-input coverage, ragged row and numeric access behavior,
list-table compatibility, alias normalization with unknown options, error
paths for bad columns/rows/mutations, Unicode/BOM/embedded-newline quote
escaping, and record conversion plus filtering semantics.

New canonical `tests/data_csv_table_slice3_mutation_normalization_test.rbl`
(3 tests) locks the mutation invariant: hand-built non-text header/row cells
become text through `add_row`, `add_column`, and `set_cell`; normalized
duplicate names are rejected deterministically while duplicate headers remain
available when explicitly allowed; and ragged hand-built rows normalize and pad
consistently, including `strict_width` enforcement.

New canonical `tests/data_csv_table_slice3_edge_cases_extra5_test.rbl` (4
tests) adds EOF boundary records for CR/LF/CRLF and missing trailing newlines,
multi-character and mid-row comment markers plus quoted comment prefixes
through writer/parser round-trips, `add_column` fill behavior for short and
long value lists on ragged rows, and integral-float indexes across mutation,
selection, and projection while proving the source table stays immutable.

New canonical `tests/data_csv_table_slice3_hardening_extra6_test.rbl` (31
tests) provides at least one distinct edge or failure case for every public
entry point: partial multi-character comment prefixes, tab delimiters, BOM-only
inputs with parser options, explicit empty headers, normalized duplicate
header rejection, strict-width constructor and parser failures, alias-specific
invalid options, raw and hand-built descriptor normalization, normalized
first-occurrence column/row selectors, float selector failures, empty and
ragged group keys, normalized record conversion, header-inclusion writer
options, and raw-list `strict_width` rejection.

## Canonical source mirror

`src/data_csv_table.rbl` is the canonical source entry point and
`src/data_csv_table.rb` is kept byte-identical as its supported compatibility
mirror. Package-level and repository-level `modules/data_csv_table.rbl`
symlinks mirror the existing `.rb` module links, so both extensions resolve to
the same implementation. `package.json` and `rb.toml` point `main`/`entry` at
the canonical `.rbl` file.

## Verification

- `rb test tests/data_csv_table_test.rb`: 63/63 passing.
- All 24 `.rbl` test files pass individually via `rb test`.
- `bash ops-core/verify.sh data_csv_table`: exit 0, `[PASS] Package
  'data_csv_table' passed delta verification` across all package test files.

No `[BLOCKED_BY_CORE]` items were encountered.

## Resumed hardening pass

- Tightened the parser row-cap guard to stop before starting a row once
  `max_rows` completed rows have already been emitted, instead of parsing one
  extra row before rejecting at EOF. Exact-boundary cases (`max_rows: 1` with
  one row, `max_rows: 0` with empty input) remain accepted.
- Added `tests/data_csv_table_slice3_regression_guard_test.rbl` (6 tests)
  locking the two sweep-reported regressions: case-sensitive flags accept
  string and numeric values (`"no"`, `0`, `1`) and writer aliases preserve the
  delimiter while changing line endings; it also re-exercises parser row caps,
  construction limits/header normalization, read-only descriptors, selectors,
  filters, groupings, cell access, immutable mutations, record conversion,
  writer output caps, escaping failures, and formula neutralization.
- Additional interrupted-attempt suites retained and passing:
  `tests/data_csv_table_slice3_hardening_extra7_test.rbl`,
  `tests/data_csv_table_slice3_edge_compliance_extra8_test.rbl`,
  `tests/data_csv_table_slice3_hardening_extra9_test.rbl`,
  `tests/data_csv_table_security_test.rbl`,
  `tests/data_csv_table_review_fixes_test.rbl`, and
  `tests/data_csv_table_slice3_scoped_roundtrip_test.rbl`.
- Added `tests/data_csv_table_slice3_hardening_extra10_test.rbl` (3 tests)
  locking the sweep-reported filter case-flag and writer `separator`/`newline`
  alias regressions, plus conflicting-alias failures, headerless output, BOM
  delimiter rejection, output-cap enforcement, and a 500-row case-insensitive
  filter stability check.

## Final resumed fixes

- Corrected the review round 4 blank-line row-accounting assertion to use
  `max_rows: 2` for two parsed raw rows, and removed the word that made the
  runner treat the first review4 test as a skip comment.
- Made `to_csv` validate a table record against merged call-site options so
  `strict_width: no` can explicitly relax a hand-built table, while preserving
  canonical-table fast-path validation via the internal `dct_canonical` marker.
- Preserved normalized duplicate hand-built headers when raw scalar identities
  differ (`[1, "1"]`), while continuing to reject exact duplicate text headers
  unless `allow_duplicate_headers` is set; `set_cell` still accepts malformed
  strict-width rows long enough to repair or reject them against final width.
- `bash ops-core/verify.sh data_csv_table` exits 0 across all 30 test files.

## Attribution

RFC 4180 quoting, embedded newline handling, header indexing, filtering,
grouping, and canonical emission continue to follow the Python `csv` module
(PSF-2.0), the Rust `csv` crate (Unlicense OR MIT), Go `encoding/csv`
(BSD-3-Clause), and Node `csv-parse` (MIT). This package remains an original
pure Redblue implementation with no copied upstream source, FFI shims, native
extensions, placeholders, or external processes.
