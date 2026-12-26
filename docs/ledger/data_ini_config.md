# data_ini_config — Slice 3 Hardening Ledger

Package: `packages/data_ini_config` (pkg-data.formats.ini-156)
Scope: Slice 3 hardening. Existing public API, source, and original test suite
are preserved; additional edge-case, malformed-input, specification-compliance,
and stress coverage added with canonical `.rbl` test files.

## Changes

Source (`src/data_ini_config.rb`, mirrored byte-for-byte to
`modules/data_ini_config.rb`):

- `_ini_is_config` now requires a canonical shape: `kind` equal to
  `"ini_config"`, the `order`, `root`, and `sections` fields, with `order` a
  list and `root`/`sections` records. Previously any record whose `kind` field
  happened to equal `"ini_config"` was treated as a canonical config, so a
  plain data record such as `{kind: "ini_config", a: "1"}` lost all of its keys
  during lookup and serialization. Such records now follow the documented
  plain-record path: scalar fields are root keys and record fields are
  sections.
- `_ini_from_plain_record` now assigns default normalized parser options
  instead of reading a plain record's `options` field as parser configuration.
  A plain record with an ordinary `[options]` section (for example an INI
  document that happens to contain `[options]`) therefore serializes with
  default `=` delimiters and no hidden option leakage. Keying parser options
  still works through the second argument of `parse_ini`, as before.
- `stringify` now validates canonical consistency before emitting: `order`
  must be a list of unique text section names, every ordered name must map to a
  record in `sections`, every `sections` entry must appear in `order`, and an
  explicit `options` field must be a record. Previously a malformed manual
  canonical config with a missing, extra, duplicate, or non-record section
  silently dropped data or emitted a document that could not be parsed back.
- `has_key` now supports the same two-argument dotted form as `get_key`
  (`has_key(config, "section.key")`). It checks an exact root key first, then
  left-to-right section/key splits, so validation and mutation guards agree
  with lookup. The dotted source is copied before any lookup so the shared
  Redblue variable scope cannot clobber the expression mid-split. Explicit
  three-argument (`section`, `key`) and two-argument root-key checks are
  unchanged.
- No public signatures or return shapes were changed. These fixes make
  plain-record, malformed manual-config, and dotted-`has_key` handling match
  the existing README contract and fail safely instead of losing data.

## Tests

Existing suite preserved untouched:

- `tests/data_ini_config_test.rb` — 90 tests covering the nominal API,
  malformed input, round-trips, and the original bounded stress cases.

New canonical-Redblue suites:

- `tests/data_ini_config_slice3_edge_test.rbl` — 14 tests: plain records with
  reserved field names and `[options]` sections, the documented manual
  canonical shape without a `version` field, custom delimiters and comment
  boundaries, quote-aware inline-comment stripping, empty and
  delimiter-leading values, valid/invalid key and section names, strict and
  case-insensitive duplicate policies, dotted lookup precedence, overloaded
  `set_key`/`set_no_value`/`set_root_key` ambiguity boundaries, malformed
  documents and option records, BOM plus mixed line endings, and unencodable
  serializer inputs.
- `tests/data_ini_config_slice3_spec_test.rbl` — 12 tests:
  configparser-style delimiter/whitespace/empty-value vectors, a comment
  recognition matrix, one-pair-only quote stripping, last-value-wins duplicate
  ordering, case-folding storage/lookup, no-value versus empty-value
  distinction, section trailing comments, literal percent/interpolation
  markers, canonical serialization vectors, plain-record equivalence,
  insertion-order stability, and unicode folding with case-preserving values.
- `tests/data_ini_config_slice3_stress_test.rbl` — 8 tests: 600 sections with
  three keys plus 100 root keys, 1000-character keys with 20000-character
  values, 300 sections surrounded by blank/comment noise, ten-pass duplicate
  section merging over 300 sections, 25 repeated round-trips, 200 unicode
  sections with five keys each, 500 no-value root keys with inline comments,
  and 500 CRLF sections compared against the LF document.
- `tests/data_ini_config_slice3_hardening_extra_test.rbl` — 12 tests: BOM-only
  and whitespace-only documents, CR/mixed newline normalization, empty and
  delimiter-only values, tab-separated inline comments, inline comments at the
  start of a value, custom-delimiter no-value round-trips, safe lookups on bad
  inputs, rejected unsafe values with no partial mutation, malformed manual
  configs, case-folded mutation, plain-record mutation, and non-text list
  elements.
- `tests/data_ini_config_slice3_roundtrip_hardening_test.rbl` — 6 tests:
  rejection of inconsistent canonical configs (missing/extra/duplicate/non-record
  sections, non-text order entries, non-record options), deterministic output
  for consistent manual configs with and without options, tricky
  `strip_quotes` values under inline comments (whitespace, tabs, quote pairs,
  backslashes, markers, delimiters, unicode), no-value inline-comment safety
  boundaries, disabled full-line comment marker keys, and multibyte delimiter
  round-trips.
- `tests/data_ini_config_slice3_adversarial_test.rbl` — 9 tests: padded and
  re-entered section headers, first-delimiter-only splits across custom
  delimiters, list input versus joined text with BOM/blank/comment lines,
  deterministic non-text value encoding that reparses as text, dotted
  `has_key`/`get_key` parity, structural canonical rejection (invalid section
  names, newline values, delimiter/comment keys, no-value without the option),
  atomic failed mutations, no-value inline-comment boundaries with two
  prefixes, and plain records mixing scalar root keys with nested sections.
- `tests/data_ini_config_slice3_contract_test.rbl` — 9 tests: multi-character
  full-line and inline comment prefixes (including section trailing comments),
  option truthiness coercion (`strict`, `case_sensitive`, `allow_no_value`,
  `strip_quotes` as text/number), dotted lookup edges under case folding
  (leading dot, trailing dot, explicit section/key splits), `include_root`
  truthiness plus tolerant readers on non-records, no-value versus empty-value
  parity through `set_no_value`/`set_root_key`, plain records with empty and
  reserved section names, BOM/CRLF inside list input with no-value keys,
  malformed option records rejected atomically during mutation, and 150
  custom-option sections surviving five repeated round-trips.
- `tests/data_ini_config_slice3_robustness_test.rbl` — 13 tests: non-configured
  delimiters and comment markers kept as literal key text, explicit root keys
  beating dotted section splits, mixed CRLF/CR/LF normalization, empty and
  whitespace/BOM-only inputs, plain-record non-text values, non-text section
  mutations, failed-mutation atomicity, inline comment boundaries around
  whitespace and quotes, first-delimiter precedence over custom delimiter
  lists, BOM stripped only at the document start, unicode folding with
  case-preserving values, strict duplicate policy for no-value and empty-value
  keys, and 250 custom-option sections surviving three repeated round-trips.

## Verification

- `rb test tests/data_ini_config_test.rb`: 90/90 passing, exit 0.
- `rb test tests/data_ini_config_slice3_edge_test.rbl`: 14/14 passing, exit 0.
- `rb test tests/data_ini_config_slice3_spec_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/data_ini_config_slice3_stress_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/data_ini_config_slice3_hardening_extra_test.rbl`: 12/12 passing,
  exit 0.
- `rb test tests/data_ini_config_slice3_roundtrip_hardening_test.rbl`: 6/6
  passing, exit 0.
- `rb test tests/data_ini_config_slice3_adversarial_test.rbl`: 9/9 passing,
  exit 0.
- `rb test tests/data_ini_config_slice3_contract_test.rbl`: 9/9 passing,
  exit 0.
- `rb test tests/data_ini_config_slice3_robustness_test.rbl`: 13/13 passing,
  exit 0. Total: 173/173 across nine suites.
- `bash ops-core/verify.sh data_ini_config target-repo`: exit 0,
  `[PASS] Package 'data_ini_config' passed delta verification (9 test file(s))`.
- `rb lint src/data_ini_config.rb` and `rb format --check src/data_ini_config.rb`:
  clean, exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Format semantics remain modelled on Python configparser (PSF-2.0), the Rust
`ini` crate (MIT/Apache-2.0), and Go `gopkg.in/ini.v1` (Apache-2.0). This slice
adds original pure Redblue tests and small validation fixes; it uses no
upstream source code, FFI shims, or external processes.
