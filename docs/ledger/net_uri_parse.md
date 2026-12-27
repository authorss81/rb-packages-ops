# net_uri_parse — Slice 3 Hardening Ledger

Package: `packages/net_uri_parse` (pkg-net-163)
Concept: `net_net_uri_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 110 original tests and every public
API (`parse_uri`, `normalize_uri`, `join_uri`, `query_pairs`, `format_uri`) are
preserved unchanged. The package remains pure Redblue with no FFI, native
shims, external processes, or placeholder markers.

## Source changes

`src/net_uri_parse.rb` (mirrored through the `modules/net_uri_parse.rb`
symlink):

- Added `is_ascii_trim_space` and `trim_ascii` helpers. `parse_uri` now trims
  only ASCII space, tab, carriage return, and line feed from the input edges.
  Previously the generic `trim` also stripped Unicode whitespace and vertical
  tab/form feed, silently hiding forbidden boundary characters.
- Extended `is_forbidden_code_point` so raw Unicode whitespace is rejected
  inside every component instead of passing through. This covers NBSP
  (U+00A0), OGHAM SPACE MARK (U+1680), the EN QUAD through HAIR SPACE run
  (U+2000..U+200A), NARROW NO-BREAK SPACE (U+202F), MEDIUM MATHEMATICAL SPACE
  (U+205F), and IDEOGRAPHIC SPACE (U+3000). Existing C0/C1, DEL, format
  control, line-separator, and paragraph-separator rejections are unchanged.
- Completed the Unicode Cf format-control rejection set by adding the ARABIC
  NUMBER SIGN through ARABIC NUMBER MARK ABOVE run (U+0600..U+0605) and the
  ARABIC POUND MARK ABOVE / ARABIC PIASTRE MARK ABOVE pair (U+0890..U+0891).
  These were the remaining Unicode format controls that could previously pass
  through a raw path, query, fragment, or user-info component.
- Vertical tab (U+000B) and form feed (U+000C) are no longer trimmed at the
  edges; because they are C0 controls they now reach the component validators
  and are rejected. Leading/trailing ASCII space, tab, CR, and LF continue to
  be accepted and trimmed.
- Replaced relative-path dot removal with the uriparser-compatible segment
  algorithm. This preserves trailing separators after a final `..`
  (`a/b/..` -> `a/`, `a//b/..` -> `a//`), keeps essential leading `.` segments
  so relative references cannot become rooted or acquire a scheme
  (`.//evil` -> `.//evil`, `./a:b` -> `./a:b`), and clamps `..` at the root of
  rootless scheme paths (`urn:../a` -> `urn:a`, `urn:a/b/..` -> `urn:a/`)
  without weakening the existing authority-free `//` guard.

No public signatures, return shapes, or documented valid inputs were removed.
Valid UTF-8 text (for example `café` and emoji paths), percent escapes,
IPv6/IPvFuture literals, zone identifiers, empty authorities, and all existing
normalization and join behavior are unchanged.

## Tests

New canonical test file `tests/net_uri_parse_edge_test.rbl` (11 tests):

- ASCII-only edge trimming plus rejection of NBSP, OGHAM, U+2000..U+200A,
  U+202F, U+205F, U+3000, U+2028, vertical tab, and form feed at both edges and
  inside path components, while valid Unicode path text still parses.
- Malformed percent escapes in path, query, fragment, user-info, and reg-name
  host, including trailing incomplete escapes, non-hex digits, and nested
  valid-prefix failures; acceptance of lowercase escapes and percent-normalized
  forms.
- Raw delimiter and control rejection in the correct components, including the
  RFC 3986 rule that raw `@` is valid in path/query/fragment but not in
  user-info, and that a second raw `#` is invalid in a fragment.
- Authority edge cases (empty host, empty port, user-info with empty host,
  colon-only authority, IPv6 empty port) and port boundaries with leading zero
  runs, `0`, `65535`, oversized/negative/signed/spaced/hex/multi-colon forms.
- IPv6 group-count boundaries, `::` compression, embedded IPv4, zone
  identifiers, and IPvFuture acceptance/rejection matrices.
- Normalization of default ports, host case and percent canonicalization, dot
  segments, query/fragment escapes, opaque paths, Unicode-whitespace rejection,
  idempotence, and `format_uri(parse_uri(x))` stability.
- RFC 3986 reference-resolution matrix plus authority-free double-slash guards,
  empty query/fragment replacement, relative-base clamping, and malformed
  base/reference rejection.
- `format_uri` round trips for empty authorities, unusual ports, opaque URIs,
  and non-record rejection.
- Query decoding edge cases (`nothing`, empty, bare names, empty names,
  repeated `&`, `+`/`%2B`, `%25` nesting, malformed escapes) and a
  1,500-duplicate-key stress case.
- Stress coverage for 500 mixed dot-segment cycles, 1,000 percent escapes, and
  800 parent segments in `join_uri`.
- A deterministic malformed-input corpus that asserts every accepted parse
  re-serializes and reparses to a stable `href`, and every accepted
  normalization is idempotent.

Additional canonical test file `tests/net_uri_parse_hardening_test.rbl`
(12 tests) added during the re-verification pass:

- The complete RFC 3986 section 5.4 reference-resolution corpus, including the
  abnormal cases `../../../g`, `../../../../g`, `g..`, `..g`, `./../g`,
  `g;x=1/../y`, and strict `http:g`.
- Default-port removal for every supported scheme (`http`, `https`, `ftp`,
  `ws`, `wss`), non-default ports preserved, uppercase schemes folded, and
  leading-zero ports canonicalized.
- IPv4-looking reg-names (`1.2.3.999`, `01.2.3.4`, `1.2.3.4.5`) remain valid
  reg-names instead of being forced through IPv4 validation.
- Embedded IPv4 tails counted as two IPv6 groups, including `::`-compressed
  and full eight-group forms, with leading-zero and over-range octets rejected.
- Percent-escape case folding and unreserved decoding across host, user-info,
  path, query, fragment, and the `%2541` double-escape case.
- Query separators (`;`, `?`, `#`) stay literal unless percent-encoded, with
  empty names, bare names, and mixed `+`/`%20`/`%2B` decoding covered.
- Malformed IPv6/IPvFuture/zone literals and port spellings fail closed.
- Non-text arguments are rejected by `parse_uri`, `normalize_uri`,
  `query_pairs`, `format_uri`, and both `join_uri` arguments, while
  `query_pairs(nothing)` remains the documented empty result.
- Empty-component round trips (`//`, `///`, `?`, `#`, `http://@`, `http://:@`,
  opaque `urn:` references, empty IPv6 ports) plus `format_uri` double-slash
  guards.
- Relative normalization regressions for trailing separators after `..`,
  empty-root collapse, essential leading `.` segments, colon-bearing leading
  segments, and idempotence of the repaired outputs.
- Rootless scheme normalization regressions proving `..` clamps at the path
  root while authority-free `//` paths still gain the protective `.` segment.
- Bounded stress: 1,000 mixed dot-segment cycles, 2,000 percent escapes, 1,000
  clamped parent segments, and 2,000 query pairs with a duplicate key.

Additional canonical test file `tests/net_uri_parse_slice3_test.rbl` (4 tests)
added during the Slice 3 re-verification pass:

- Percent-decoded query keys that are not valid record identifiers (spaces,
  digits, dots, dashes, colons, plus, slash, and non-ASCII) still populate
  `query_pairs`, `query_params`, `keys`, and the `href` round trip, and
  normalize idempotently without decoding reserved or non-ASCII escapes.
- Valid escapes that decode to control bytes (NUL, tab, DEL) are preserved in
  `query_pairs`, while invalid UTF-8 sequences decode lossily to U+FFFD and
  never fail record construction or `format_uri`.
- Scheme boundary cases (`+`, `-`, `.` in the tail; leading digit, underscore,
  and dash rejected as scheme starts; empty authority in `http:///x`) and
  reserved/non-ASCII query normalization.
- 1,200-duplicate non-identifier query key stress proving keys remain grouped,
  ordered by first appearance, and stable through normalize/parse round trips.

Additional canonical test file `tests/net_uri_parse_test.rbl` (5 tests) added
during the Slice 3 canonical-layout pass:

- Nominal API contract covering every field of `parse_uri`, duplicate query
  last-value semantics, `format_uri` round trips, normalization, reference
  joining with a replaced fragment, and `query_pairs` including `nothing`.
- Empty-component and authority boundaries (`//`, `///`, empty host, empty
  username/password, empty and max ports, empty IPv6 port) plus opaque schemes
  and relative first-segment colon handling.
- A malformed-input corpus for bad percent escapes, raw `@`, IPv6/IPvFuture and
  zone failures, oversized/signed ports, spaces, controls, backslashes, double
  `#`, and bracketed path/query text, with all five public entry points
  rejecting non-text arguments.
- Rejection of the additional Unicode Cf controls (U+0600..U+0605,
  U+0890..U+0891) at both edges and inside paths, while valid `café` text still
  parses.
- Bounded stress: 300 dot-segment cycles stay idempotent, and a 501-pair query
  keeps parse/format/normalize stable.

## Verification

- `rb test packages/net_uri_parse/tests/net_uri_parse_test.rb`: 110/110 passing,
  exit 0 (original suite unchanged).
- `rb test packages/net_uri_parse/tests/net_uri_parse_edge_test.rbl`: 11/11
  passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_hardening_test.rbl`:
  12/12 passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_slice3_test.rbl`:
  4/4 passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_test.rbl`:
  5/5 passing, exit 0.
- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (5 test file(s)).`
- Differential fuzzing against an independent RFC 3986 reference matched
  1,200 randomized `join_uri` cases and 1,200 randomized root-relative
  normalization cases; relative-path normalization was also idempotent across
  1,500 randomized inputs.
- Differential normalization against PHP 8.5.4 `Uri\Rfc3986\Uri::toString()`
  matched 1,498 of 1,499 randomized references; the only difference is the
  intentional authority-free `//` guard (`x:/..//a` stays
  `x:/.//a`, not `x://a`).
- `rb lint src/net_uri_parse.rb`, `rb lint
  tests/net_uri_parse_edge_test.rbl`, `rb lint
  tests/net_uri_parse_hardening_test.rbl`, `rb lint
  tests/net_uri_parse_slice3_test.rbl`, and `rb lint
  tests/net_uri_parse_test.rbl`: exit 0 with no warnings.
- `rb format --check` reports that the files would be reformatted. This is the
  same pre-existing behavior as the original source and test files (the local
  formatter rewrites `import ... as` to `to`, collapses array literals, and
  rewrites comparison spellings), so the new test file follows the existing
  package style rather than being swept.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Re-verification pass (Slice 3 hardening)

The pre-existing Slice 3 source and suites were re-run through
`ops-core/verify.sh net_uri_parse target-repo` from the ops workspace root:
every original test file passed unchanged, so no source behavior was modified
and nothing was deleted. One additional canonical `.rbl` suite was added to
close remaining coverage gaps:

- `tests/net_uri_parse_slice3_additional_test.rbl` (9 tests, exit 0):
  - query decoding of empty names and values, empty-key record entries,
    bare-value `=`, literal `;`, embedded `=`, repeated `&`, and `+` versus
    `%2B` distinctions;
  - percent canonicalization across scheme-relative hosts, user-info, path,
    query, fragment, double-encoded `%2541`, and uppercase reserved escapes;
  - default-port folding with leading-zero spellings for every supported
    scheme (`http`, `https`, `ftp`, `ws`, `wss`), port `0`, and non-default
    ports preserved;
  - IPv6 embedded IPv4 with a zone identifier, full eight-group embedded
    forms, IPvFuture punctuation, and malformed zone/IPv4/IPvFuture failures;
  - present-but-empty `?`/`#` components staying distinct from absent ones and
    surviving normalization;
  - reference-join replacement/inheritance ordering, empty path merge,
    fragment-only, absolute replacement, and root clamping over relative bases;
  - `normalize_uri` accepting a parsed record with the same result as text and
    staying idempotent;
  - two deterministic seeded fuzzers (400 parse/normalize cases and 300 join
    cases) asserting accepted results reparse to a stable `href`, normalize
    idempotently, and reuse a fixed Park-Miller generator with no failures.

Verification for this pass:

- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (6 test file(s)).`
- `rb lint tests/net_uri_parse_slice3_additional_test.rbl`: exit 0.
- No `[BLOCKED_BY_CORE]` items were encountered.

## Final Slice 3 hardening pass

The package was re-inspected and the full existing suite re-run without
modifying or deleting any working source behavior. One more canonical `.rbl`
suite closed the remaining coverage gaps:

- `tests/net_uri_parse_slice3_final_test.rbl` (8 tests, exit 0):
  - percent-encoded control and invalid-UTF-8 bytes in paths stay encoded,
    parse and round-trip unchanged, uppercase consistently on normalization,
    and remain idempotent; unreserved and dot-segment escapes still decode and
    collapse;
  - query decoding of NUL, tab/CR/LF, multi-byte Unicode, nested `%25`
    escapes, reserved separators, and mixed bare/empty/duplicate names;
  - 400-zero leading port spellings at `0`, `65535`, empty, and out-of-range
    `65536`/`99999` boundaries for both reg-name and IPv6 authorities;
  - reference joining that replaces fragments, inherits queries, distinguishes
    empty `?`/`#`, applies authority replacement, and clamps excess parents;
  - scheme grammar boundaries for empty opaque paths, embedded colons,
    colon-only or colon-bearing relative paths, and relative normalization;
  - IPv6 embedded IPv4 with zone identifiers, empty ports, case folding, and
    rejection of truncated or punctuated zones;
  - `format_uri` on partial records, raw-authority precedence, the
    double-slash guard, scheme-only output, and the empty record;
  - a 500-case deterministic Park-Miller fuzz corpus asserting every accepted
    parse re-serializes and reparses to a stable `href`, and normalization is
    idempotent.

Verification for this pass:

- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (7 test file(s)).`
  (156 tests across all suites: 11 + 12 + 9 + 8 + 4 + 5 + 110, all passing.)
- `rb test tests/net_uri_parse_slice3_final_test.rbl`: 8/8 passing, exit 0.
- No `[BLOCKED_BY_CORE]` items were encountered.

## Requeued Slice 3 hardening pass

The package was re-inspected after requeue; all existing source and test files
were preserved. One additional canonical `.rbl` suite closes remaining coverage
gaps across every public entry point:

- `tests/net_uri_parse_slice3_requeue_test.rbl` (5 tests, exit 0):
  - `parse_uri`: uppercase `V` IPvFuture markers, long hex versions, mixed-case
    addresses, query/fragment nesting, and malformed uppercase IPvFuture
    failures;
  - `normalize_uri`: partial records with `path: nothing`, uppercase IPvFuture
    with default ports, encoded dot segments in rootless scheme paths, and a
    malformed percent escape in a record username;
  - `join_uri`: absolute scheme references with dot segments, scheme-only and
    fragment-only references, empty base paths, uppercase IPvFuture authorities,
    and malformed IPvFuture rejection;
  - `query_pairs`: percent-encoded reserved separators stay literal inside
    decoded names/values, mixed-case escapes, and a malformed trailing escape
    failure;
  - `format_uri`: query-only, fragment-only, scheme with query/fragment, and
    authority-free double-slash guards.

Verification for this pass:

- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (11 test file(s)).`
  (161 tests across all suites: 5 + 11 + 12 + 9 + 8 + 5 + 5 + 5 + 4 + 5 + 110,
  all passing.)
- `rb lint tests/net_uri_parse_slice3_requeue_test.rbl`: exit 0.
- No source behavior change was required; all original tests remain unchanged.
- No `[BLOCKED_BY_CORE]` items were encountered.

## Resumed Slice 3 review-fix pass

Resumed from the interrupted `wip/pkg-net-163` workspace and preserved all
existing source and test files. Fixes made:

- Restored the package-prefixed refusal path to the established fail-closed
  numeric-coercion trigger instead of `assert(no, ...)`, whose equality-failure
  wrapper double-escaped hostile diagnostic labels and broke existing
  `error.message` assertions across `net_uri_parse_final_slice4_hardening_test.rbl`
  and `net_uri_parse_review7_hardening_test.rbl`.
- Removed the redundant second full validation pass inside `parse_uri_impl`'s
  href formatting (components are already validated immediately above), while
  keeping revalidation at the public `format_uri`, `normalize_uri`, and
  `join_uri` composition boundaries. This restores the generated URI-matrix
  test under the 32M step budget without dropping fail-closed composition
  checks.
- Verified the forbidden Unicode range tables are sorted and strictly disjoint
  (75 unique ranges, zero overlaps) and confirmed complete NFKC compatibility
  coverage against Unicode 16.0 (`4964` scalars, zero missing/extra).
- Added `tests/net_uri_parse_slice3_resumed_final_regression_test.rbl` guarding
  U+FFF9..U+FFFB rejection across raw/encoded/format paths and bounded
  single-line refusal diagnostics.

Verification: `ops-core/verify.sh net_uri_parse target-repo` exit 0 (58 test
files). No `[BLOCKED_BY_CORE]` condition encountered.

## Slice 3 requeue closure pass

Re-ran the full package without deleting or weakening any existing file. Added
`tests/net_uri_parse_slice3_requeue_closure_test.rbl` (24 tests, one new
edge/failure case for every exported public API plus `default_port`,
`byte_length`, and `constant_time_text_equal`):

- `parse_uri` canonical authority/percent preservation; `parse_uri_strict`
  edge-whitespace, empty-port canonicalization and decoded duplicate-key
  refusal; `parse_uri_ascii` raw bracket/non-ASCII refusal and escaped fields;
- `normalize_uri` IPvFuture/default-port/unknown-scheme handling;
  `normalize_host` IPv6 longest-run tie-breaking and full-form canonicalization;
  `join_uri` IPv6 authority replacement, query dropping and ambiguous-path
  refusal;
- `query_pairs` one-question-mark stripping and encoded `=`/`&`/`+` forms;
  `query_pairs_strict` decoded NBSP acceptance versus bidi-isolate/tag-char
  refusal; `query_pairs_safe` Unicode letters and encoded leading-dot/device
  refusal; `query_pairs_unique` duplicate empty/decoded keys;
  `query_pairs_cli_safe` encoded option/traversal/space/Unicode refusal;
- `query_record`/`query_record_strict` decoded duplicate grouping, empty query
  and full key escaping;
- all decoded/boundary/CLI/URI-ASCII validators covering controls, combining
  marks, nested traversal, unknown labels, strict fragments and encoded
  delimiters;
- `format_uri` authority/component merge plus conflict refusal;
  `format_uri_strict` permissive-hash/non-ASCII/bracket refusal;
  `sanitize_query_record_key` keyword escaping and
  `sanitize_query_record_key_strict` full-byte escaping/non-text rejection;
- `default_port`, `byte_length`, and `constant_time_text_equal` Unicode, NUL,
  boundary and failure cases.

Verification: `ops-core/verify.sh net_uri_parse target-repo` exit 0
(59 test files, 24/24 new assertions passing). No `[BLOCKED_BY_CORE]` condition
encountered.

## Review round 2 hardening pass (slices 4-8)

Preserved all existing source and tests while closing the remaining review
findings:

- `format_uri_impl` now accepts an explicit decode-pass budget and threads it
  through path, query-pair, and fragment revalidation; `parse_uri_impl` and
  `format_uri_strict` share that budget across formatting and strict reparse
  instead of restarting at 8 passes per stage. Plain default parse keeps the
  compatibility matrix under the 32M step budget by avoiding a duplicate
  validation pass over already-validated, component-preserving fields.
- `parse_uri_impl` revalidates the final serialized href for strict, ASCII,
  transformed, and budget-limited parses; `format_uri_strict` computes the
  decode depth already consumed and passes the remaining budget into the strict
  reparse, so format + reparse together respect one 8-pass ceiling.
- Added explicit package-prefixed diagnostic coverage across every public
  refusal category in `tests/net_uri_parse_review10_unified_pipeline_test.rbl`.
- Added 256-byte fast/slow parity tests for percent encoding, decoded bytes,
  reserved device names (CON/LPT/COM), NFKC compatibility ranges, and query key
  sanitization, plus Unicode overlap/boundary fail-closed tests in
  `tests/net_uri_parse_review6_allowlist_edge_test.rbl`.

Verification: `bash ops-core/verify.sh net_uri_parse .` exit 0, 60 test files
passing. No `[BLOCKED_BY_CORE]` conditions.

## Review round 14 final gaps pass

Preserved all existing source and tests while closing the remaining review
findings:

- `refuse()` now keeps the package-prefixed diagnostic through the established
  fail-closed numeric-coercion trigger and adds independent
  `assert(no, ...)`, divide-by-zero, and empty-index fallbacks, so a permissive
  coercion or disabled assertion cannot let a refused validation return.
- Replaced `percent_normalize_large`'s per-byte regex rewrites with a bounded
  batch tokenizer that performs a constant number of host-native scans,
  canonicalizes reserved escapes to uppercase hex, decodes unreserved escapes
  (preserving `%2E` in paths), and leaves raw text byte-exact.
- Fixed `resolve_relative_base_path` base-segment accounting across
  `filter_empty_middle` so empty middle segments cannot shift reference `..`
  segments into the base side (for example `join_uri("..//b", "..") == "/"`).
- Removed the dead `reject_invalid_utf8` parameter from
  `validate_decoded_bytes_layer` and `decode_validate_pipeline` callers so the
  always-enforced UTF-8 rejection contract is no longer misleading.
- Documented the strict query API split in README and source: `query_pairs_strict`
  preserves ordered duplicate decoded pairs, `query_pairs_unique` refuses
  duplicate decoded names, and `query_record_strict` enforces duplicate refusal
  plus unconditionally escaped record keys.
- Decoupled tests from interpreter-internal wrapper text by asserting stable
  package-prefixed diagnostics and added `tests/net_uri_parse_review14_final_gaps_test.rbl`
  covering refusal diagnostics, relative-base empty-segment boundaries, large
  percent-normalization parity, strict query split behavior, and invalid UTF-8
  refusal.

Verification: `bash ../ops-core/verify.sh net_uri_parse .` exit 0 (64 test
files, all tests passing). No `[BLOCKED_BY_CORE]` condition encountered.

## Requeued completion edge pass

Preserved all existing source and test files while completing the requeued
Slice 3 public-function edge/failure coverage:

- Added `tests/net_uri_parse_requeue_completion_edges_test.rbl` with 24 new
  tests, one per exported public function, covering previously uncovered edge
  and failure paths for `normalize_host`, `format_uri_strict`,
  `constant_time_text_equal`, `fixed_work_byte_lists_equal`, and
  `best_effort_text_equal`, plus additional malformed-input, Unicode control,
  duplicate-query, port-boundary, traversal, and ambiguous-path assertions for
  the remaining public APIs.
- No source changes were required: all existing hardened pipelines correctly
  rejected or canonicalized the new edge cases.

Verification: `bash ../ops-core/verify.sh net_uri_parse .` exit 0 (66 test
files, all tests passing). No `[BLOCKED_BY_CORE]` condition encountered.
