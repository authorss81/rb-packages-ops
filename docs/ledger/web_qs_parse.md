# web_qs_parse — Hardening Ledger (Slices 2 and 3)

Package: `packages/web_qs_parse` (pkg-web-207)
Concept: `web_web_qs_parse`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress. All existing public APIs, documented
valid-input behavior, and the original 40-test `.rb` suite are preserved. The
package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/web_qs_parse.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/web_qs_parse.rb` is preserved as a byte-for-byte mirror for existing
  callers and existing `.rb` tests.
- `modules/web_qs_parse.rbl` resolves to the canonical source; the existing
  `modules/web_qs_parse.rb` symlink still resolves to the mirror.
- The original `tests/web_qs_parse_test.rb` is preserved unchanged. A `.rbl`
  mirror of its 40 tests was added for the canonical toolchain.

## Source changes (`src/web_qs_parse.rbl`, mirrored to `src/web_qs_parse.rb`)

- Added `_qs_is_key_scalar()` and used it in `_qs_pair_item_entries()`. Pair
  keys derived from list pairs or `{key, value}` records must be text, a number,
  a boolean, or `nothing`; list/record keys now raise a catchable package error
  instead of being rendered through `to_text`.
- Parameter list pairs now require exactly two elements. A pair with one
  element or with extra trailing elements raises the package error path instead
  of silently ignoring data.
- `_qs_parse_pairs()` now rejects a non-text `separator` option before the
  empty or fragment-only short circuit, so invalid options are still reported
  for `""`, `"?"`, and `"#fragment"` inputs. An empty text separator continues
  to fall back to `"&"`, and semicolons remain ordinary data unless explicitly
  selected as the separator.
- `{key: nothing, value: ...}` parameter records are accepted as an explicit
  empty key, matching list-pair keys and `_qs_is_key_scalar()`. A record that
  lacks the `key` field entirely is still rejected.
- `_qs_max_array_index()` now requires a whole number. Negative values,
  fractional numbers such as `2.5`, booleans, non-digit text, lists, and
  records raise a catchable package error. Integer-valued numbers such as
  `10.0` and digit text such as `"10"` remain accepted.
- Percent-decoded byte sequences are validated through a guarded `bytes.text`
  call. Invalid UTF-8 now raises a package-prefixed catchable error instead of
  leaking the raw VM failure.
- Sparse lists that contain `nothing` holes now stringify with numeric bracket
  indices while omitting only the holes. This preserves the positions of the
  remaining values through a parse/build/parse cycle and prevents phantom empty
  values. Dense scalar lists still expand into repeated keys by default, and a
  top-level `nothing` value still becomes an empty value.
- No public function names, signatures, return shapes, documented encoding
  rules, or valid-input behavior were removed or changed.

## Tests

Existing suite preserved:

- `tests/web_qs_parse_test.rb` — original 40 tests unchanged.
- `tests/web_qs_parse_test.rbl` — 40-test canonical mirror.

New Slice 2 suites:

- `tests/web_qs_parse_slice2_edge_test.rbl` — 14 tests covering plus/space and
  encoded-delimiter distinctions, lowercase hex, double encoding, Unicode and
  control bytes, empty segments, fragments, repeated and empty keys, literal
  multi-character separators, semicolons as data, deep and sparse bracket
  paths, container promotion and overwrite order, zero-padded keys, literal
  unmatched brackets, empty-container stringification, sorting, text-input
  options, deep merge overlays, sparse-index merge appends, and Unicode nested
  round trips.
- `tests/web_qs_parse_slice2_malformed_test.rbl` — 10 rejection matrices for
  non-text queries, incomplete/non-hex escapes, invalid UTF-8 (lone
  continuation, overlong, surrogate, out-of-range, truncated), non-text
  separators, `max_array_index` validation and caps, unsupported stringify
  containers, malformed pair arity, non-scalar pair keys, non-collection merge
  inputs, and catchability without corrupting later calls.
- `tests/web_qs_parse_slice2_spec_compliance_test.rbl` — 9 tests using frozen
  Python `urllib.parse.parse_qs` vectors (`keep_blank_values` both ways), query
  fragment behavior, Node.js `qs` bracket vectors, PHP `parse_str` scalar/array
  shapes, an exhaustive 0–127 form-urlencoded byte table, canonical
  `stringify_qs` forms, tricky scalar parse/build round trips, and
  `merge_params` overlay/order rules.
- `tests/web_qs_parse_slice2_stress_test.rbl` — 9 deterministic tests covering
  500 unique pairs, 400 duplicate keys, 120 nested rows, 200 list elements,
  escape-dense and Unicode runs, a 100-level bracket path, 300-key merges with
  overlapping overlays, 100 seeded fuzz round trips, and stable duplicate
  parse-build cycles.
- `tests/web_qs_parse_slice2_sparse_oracle_test.rbl` — 6 tests covering sparse
  list stringification and round trips, leading/trailing/all-hole lists, dense
  scalar-list defaults, 12 frozen flat form vectors compared as canonical
  sorted pairs, and nested normal-key parse/build idempotence.
- `tests/web_qs_parse_slice2_autoremediation_test.rbl` — 7 tests covering
  separator validation before empty/fragment short circuits, fragment and empty
  segment boundaries, percent escape boundaries in keys and values, the
  `max_array_index` cap at every path depth, explicit-empty-key and sparse-hole
  stringification, deep merge overlays with container replacement, and
  reusability after failed option validation.
- `tests/web_qs_parse_slice2_hardening_regression_test.rbl` — 9 additional
  regression tests covering raw multibyte text mixed with escapes, reserved
  delimiter escape/exactness, encoded Unicode bracket segments, nested list and
  sibling/sparse row containers, option validation on empty input shapes,
  literal multi-character separators, strict digit-text `max_array_index`
  forms, ordered collection-list merge folding, one-layer text
  canonicalization, and module reuse after repeated failures.

## Verification

- `rb test` across the canonical `.rbl` suites: 103/103 passing
  (40 + 14 + 8 + 10 + 9 + 9 + 6 + 7).
- Preserved `.rb` suite: 40/40 passing.
- `bash ops-core/verify.sh web_qs_parse target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'web_qs_parse' passed delta
  verification (9 test file(s))`.
- `rb lint` passes for the canonical source and every `.rbl` suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Known limitation (non-blocking)

`parse_qs` and `parse_nested` preserve an empty field name. `keys()` lists the
empty name for records produced by this package, but code should prefer
`collections.field(record, "")` when reading it back. This is a runtime record
shape detail, not a parsing failure.

## Attribution

`application/x-www-form-urlencoded` and `parse_qs` semantics continue to follow
Python `urllib.parse` (PSF-2.0). Bracket nesting continues to follow Node.js
`qs` (BSD-3-Clause) and PHP `parse_str` (PHP-3.01). Query construction
continues to follow Go `net/url` (BSD-3-Clause) and the WHATWG URL Standard as
recorded in `rb.toml`. This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.

## Slice 3 hardening (pkg-web-217)

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress. Every existing public API, documented
valid-input behavior, the original `.rb` suite, and all Slice 2 suites are
preserved unchanged. The package remains pure Redblue with no FFI, native
shims, external processes, placeholders, or TODOs.

### Source changes (`src/web_qs_parse.rbl`, mirrored to `src/web_qs_parse.rb`)

- Added `_qs_separator()` as the single separator-option path. `parse_qs`,
  `parse_nested`, and `stringify_qs` now validate `separator` for every input
  shape, including `nothing`, records, and pair lists. Previously `nothing`
  short-circuited before validation and non-text stringify inputs ignored an
  invalid option entirely. An empty text separator still falls back to `"&"`.
- Reordered `_qs_parse_pairs()` so separator validation happens before the
  `nothing`/empty short circuit, matching the Slice 2 rule that invalid options
  are reported even when no pairs are parsed.
- `_qs_list_to_record()` now skips padding holes when a sparse list is promoted
  to a record for a named child. `a[1]=x&a[b]=y` therefore stringifies as
  `a[1]=x&a[b]=y` instead of materializing `a[0]=`, and parse/build/parse keeps
  the surviving positions.
- Added `_qs_is_pair_record()`: a record is a pair item only when it contains
  `key` and no fields other than the optional `value`. Records such as
  `{key: ..., extra: ...}` are treated as collections, so fields are no longer
  silently dropped. `{key: "a"}`, `{key: "a", value: "1"}`, and pair lists keep
  their previous behavior.
- `_qs_is_collection_item()` and `_qs_entries_from_single()` now accept empty
  nested lists as empty collections. `stringify_qs([[]])`,
  `stringify_qs([[], {a: "1"}])`, and `merge_params([[]], {})` succeed instead
  of being rejected as ambiguous mixed lists.
- `_qs_split_key()` now skips non-bracket text between completed bracket
  segments, matching Node.js `qs` for inputs such as `a[b]c[d]=1` (parsed as
  `a[b][d]`) and ignoring text after the final bracket. Bracket text without a
  closing `]` is still preserved literally, and skipped text cannot bypass the
  `max_array_index` cap.
- Added the previously missing `modules/web_qs_parse.rbl` symlink so both module
  extensions resolve to the canonical `.rbl` source.
- Fixed `stringify_qs()` collection-list folding so text items decode with the
  configured separator. Previously the internal single-entry helper was called
  without a separator, which raised the package separator error whenever a
  collection list mixed an ordinary collection record with a text item.
- No public function names, signatures, return shapes, documented encoding
  rules, or valid-input behavior were removed or changed.

### Tests

Existing files preserved and passing:

- `tests/web_qs_parse_test.rb` — original 40 tests.
- `tests/web_qs_parse_test.rbl` — 40-test canonical mirror.
- All seven Slice 2 `.rbl` suites — 63 tests.

New Slice 3 suites:

- `tests/web_qs_parse_slice3_edge_test.rbl` — 14 tests covering sparse
  promotion and merge round trips, separator validation across all input shapes,
  literal multi-character separators, overloaded pair records, empty-bracket
  appends after sparse positions, sibling object arrays, flat literal bracket
  keys, query canonicalization, non-record option fallbacks, flat numeric keys,
  Unicode normalization boundaries, NUL/control round trips, and digit-text
  `max_array_index` values.
- `tests/web_qs_parse_slice3_malformed_test.rbl` — 8 rejection matrices for
  separators on non-text inputs, signed/spaced/exponent/hex/Unicode-digit
  `max_array_index` text, oversized indexes at every bracket depth, invalid
  UTF-8 in keys, values, and bracket segments, invalid escapes inside bracket
  keys, malformed pair/collection shapes, merge option precedence, and module
  reuse after repeated failures.
- `tests/web_qs_parse_slice3_spec_compliance_test.rbl` — 8 tests using frozen
  Python `urllib.parse.parse_qs` vectors, `keep_blank_values=False` rules, the
  exact form-urlencoded unreserved set, Node.js `qs` bracket vectors, one-layer
  query canonicalization, scalar text forms, deep merge/order rules, and empty
  nested collection handling.
- `tests/web_qs_parse_slice3_stress_test.rbl` — 7 deterministic tests covering
  700 flat pairs with bracket keys, 600 duplicate values, a 150-level bracket
  path, 250 sparse indexes with 1,246 positions, 200 sibling-array rows,
  150 seeded fuzz round trips, and a 400-key merge with 200 overlays.
- `tests/web_qs_parse_slice3_realworld_hardening_test.rbl` — 11 tests covering
  inter-segment bracket text, index-cap bypass attempts through junk text,
  encoded bracket/Unicode round trips, deeply empty containers, blank-value
  pruning before nested writes, mixed-collection merge order, sparse and
  all-hole list stability, repeated query markers, malformed segments after
  brackets, 300 bracket-junk pairs, and 120 deterministic nested
  build/parse/build idempotence iterations.
- `tests/web_qs_parse_slice3_separator_collections_test.rbl` — 4 regression
  tests covering overloaded pair records mixed with text collections, custom
  separators during collection-list stringification, deterministic sorting and
  multi-character separators, empty nested collection items in `stringify_qs`
  and `merge_params`, and separator validation for empty/collection lists.

### Verification

- `rb test` across the canonical `.rbl` suites: 164/164 passing
  (103 Slice 1/2 + 9 regression + 14 edge + 8 malformed + 8 spec + 7 stress +
  11 realworld + 4 separator/collection regression).
- Preserved `.rb` suite: 40/40 passing.
- `bash ops-core/verify.sh web_qs_parse target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'web_qs_parse' passed delta
  verification (16 test file(s))`.
- `rb lint` passes for the canonical source and every new `.rbl` suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

### Attribution

Slice 3 continues the attribution recorded above and in `rb.toml`:
`application/x-www-form-urlencoded` and `parse_qs` semantics follow Python
`urllib.parse` (PSF-2.0); bracket nesting follows Node.js `qs`
(BSD-3-Clause) and PHP `parse_str` (PHP-3.01); query construction follows Go
`net/url` (BSD-3-Clause) and the WHATWG URL Standard. The implementation
remains original pure Redblue with no copied upstream source and no FFI shims.
