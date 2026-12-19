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
