# web_cookie_parse — Slice 3 Hardening Ledger

Package: `packages/web_cookie_parse` (pkg-web-162)
Concept: `web_web_cookie_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, RFC 6265 attribute
validation, and bounded stress testing. All existing public APIs and every
existing test assertion are preserved (see Remediation for a source-only
encoding cleanup in one test file). The package remains pure Redblue with no
FFI, native shims, external processes, or placeholder markers.

## Source change

`src/web_cookie_parse.rb` (resolved through `modules/web_cookie_parse.rb`):

- Fixed a parser crash on bare value-less known attributes. A Set-Cookie such
  as `sid=abc; Path`, `sid=abc; Domain`, or `sid=abc; Expires` assigned a
  boolean flag value, and the Path/Domain/Expires validation then evaluated
  `trim` on that non-text value. Depending on evaluation order this raised a
  catchable `trim was called with arguments it cannot use` error instead of
  ignoring the malformed attribute. The check now tests the value type first
  and only calls `trim` for text. This covers raw Set-Cookie text,
  attribute-only text, labeled and unlabeled list forms, and
  `cookie_attributes`.
- No public signatures, return shapes, or documented valid-input behaviour were
  changed.
- Structured extra attributes supplied as `[name, value]` pairs, `{name, value}`
  records, or option records now honour the same 16,384-character value cap as
  textual extras, so no extra form can emit an oversized attribute.
- A bare known attribute that requires a value (`Path`, `Domain`, `Expires`,
  `Max-Age`, `SameSite`, `Priority`) in a textual extra is now omitted instead
  of emitting an invalid valueless attribute. Bare flags (`Secure`, `HttpOnly`,
  `Partitioned`) and unknown extension tokens are still preserved.

## Remediation

The slice 3 test file previously embedded raw control bytes (including NUL, VT,
FF, US, DEL, and ESC) directly inside string literals. Git therefore classified
`tests/web_cookie_parse_slice3_test.rbl` as binary. The same values are now built
at runtime with `bytes.text([...])` and ordinary `\r`/`\n` escapes, so the file is
plain UTF-8 text while every assertion and test count is preserved. This makes
the test diff reviewable, keeps `rb lint` and `rb format --check` clean, and does
not alter any public API or production source behaviour.

## Tests

Existing files, unchanged and passing:

- `tests/web_cookie_parse_test.rb` — 54 tests.
- `tests/web_cookie_parse_hardening_test.rb` — 43 tests.

New canonical `.rbl` files:

- `tests/web_cookie_parse_slice3_test.rbl` — 19 tests:
  - bare `Path`/`Domain`/`Expires`/`Max-Age`/`SameSite`/`Priority` attributes
    are dropped without raising in every text and list form;
  - empty, escaped, quoted, and unterminated quote boundaries are unquoted
    exactly once;
  - control bytes (NUL, CR, LF, VT, FF, US, DEL, ESC) never survive
    serialization in names, values, Path, Domain, Expires, or extras;
  - percent escapes produced by serialization remain stable through parsing and
    re-serialization;
  - `Max-Age` accepts signed integer forms and rejects `+`, repeated signs,
    internal spaces, decimals, empty values, and non-ASCII digits;
  - `SameSite` and `Priority` trim, fold case, canonicalise, and reject unknown
    values;
  - legal `Path`, `Domain`, and `Expires` values are retained, including a
    quoted RFC 1123 Expires date with a comma;
  - RFC 6265 token normalization for names, including `:`, `/`, `"`, `,`, `\`,
    `=`, spaces, and parentheses;
  - default value quoting versus `raw: yes` percent encoding for spaces, tabs,
    commas, semicolons, quotes, and backslashes;
  - pair and record extras cannot inject CRLF or a second header;
  - non-record option values fall back to an empty option set;
  - Cookie/Set-Cookie record passthrough and attribute-only record parsing;
  - mixed label/record/duplicate list headers keep request order and last-value
    duplicate semantics;
  - reserved `$` request entries are skipped while `$` bytes inside values
    survive, and names remain case-sensitive;
  - duplicate attribute aliases keep the last valid value;
  - unknown attribute punctuation and empty values are retained;
  - `get_cookie_value` direct-field precedence and junk-shape tolerance;
  - a malformed-input matrix exercises all three parser entry points without
    raising.
- `tests/web_cookie_parse_slice3_stress_test.rbl` — 6 tests:
  - exact name (1,024) and value (65,536) length caps, including one-over
    rejection and both parse and serialize paths;
  - exact Path/text-extra length caps (16,384) and one-over omission;
  - the 1,024-attribute cap for serialized and raw-parsed cookies;
  - 500 quoted Cookie values with escaped quotes and semicolons plus 300 quoted
    Set-Cookie lines with quoted Path and custom attributes;
  - 600 full Set-Cookie lines with every supported attribute preserving order,
    values, and canonicalisation;
  - 1,000 serialize/parse/re-serialize round trips with stable output.
- `tests/web_cookie_parse_slice3_extra_test.rbl` — 21 additional boundary and
  API-contract tests:
  - empty/missing names never produce an invalid Set-Cookie;
  - missing or empty Set-Cookie names are rejected;
  - empty values are preserved and round-trip;
  - oversized headers are rejected before scanning;
  - the cookie count cap is enforced across header lists;
  - control bytes and NUL are encoded safely in values;
  - non-text names and missing `get_cookie_value` sources are handled;
  - Cookie-labeled lists are ignored by `cookie_attributes`;
  - mixed text/record cookie header lists are accepted;
  - whitespace, tabs, and value-less attributes are tolerated;
  - invalid structured extras are skipped while valid ones are retained;
  - non-text Set-Cookie inputs return empty records;
  - the `format_set_cookie` alias remains stable for record form;
  - oversized attribute values are dropped;
  - bare Set-Cookie request input keeps only its first pair;
  - unterminated quotes keep later recoverable attributes;
  - explicit options override conflicting textual extras;
  - `cookie_attributes` returns attributes of a parsed cookie record;
  - structured pair, record, and named extras honour the 16,384-character value
    cap with exact-boundary acceptance and one-over omission;
  - bare value-required extras are omitted while flag and unknown extension
    tokens are preserved.
- `tests/web_cookie_parse_slice3_audit_test.rbl` — 10 additional audit tests:
  - quoted known attributes (`Max-Age`, `SameSite`, `Priority`, `Path`) are
    unquoted, validated, and canonicalised while invalid quoted forms are
    dropped;
  - header labels are case-insensitive and tolerate whitespace around the
    colon for request, response, and attribute-only entry points;
  - duplicate cookie names keep their first position and the last value in both
    text and list header forms;
  - `SameSite=None` forces `Secure` even when `secure` is false, and invalid
    `SameSite` values with `secure: yes` emit only `Secure`;
  - numeric and textual option forms plus camelCase aliases normalise
    consistently, and decimal `Max-Age` values are omitted;
  - the exact 131,072-character header cap is accepted while 131,073 characters
    are rejected entirely;
  - parse-derived CR/LF bytes are percent-encoded on reserialization so hostile
    attribute text cannot become a second header;
  - unlabeled text is attribute-only for `cookie_attributes`, while labeled
    request headers contribute nothing;
  - list attribute sources normalise aliases and preserve later values;
  - UTF-8 and literal `%` values remain stable and are never double-encoded
    through parse and reserialization.

## Structured-input hardening (slice 3 final pass)

`src/web_cookie_parse.rb` now applies the same validation to structured
attribute sources that the wire scanner already applied to raw header text:

- `parse_set_cookie` attribute-only records validate `Max-Age`, `SameSite`,
  `Priority`, `Path`, `Domain`, and `Expires`, canonicalise `SameSite` and
  `Priority`, normalise flag values to `yes`/`no`, and omit empty or invalid
  attributes instead of echoing them into `attributes`.
- `cookie_attributes` record, nested-record, pair-list, and `{name, value}`
  list entries validate known attributes and normalise flags. Valid `Priority`
  spellings are preserved for the documented list form, while invalid values
  are dropped.
- The 1,024-attribute cap now spans mixed list sources and direct/nested
  records. Invalid known attributes do not consume the cap, so later valid
  entries are still retained.
- `serialize_cookie` trims extra `Path`/`Domain`/`Expires` values before
  encoding and omits whitespace-only ones, matching the top-level option path.

New canonical test file:

- `tests/web_cookie_parse_slice3_edge_test.rbl` — 8 tests covering structured
  list and record validation, attribute-only `parse_set_cookie` canonicalisation,
  mixed pair/text cap enforcement, invalid-entry cap accounting, direct and
  nested record caps, flag boolean normalisation, and invalid structured extras
  never reaching serialized output.

## Verification

Run from the ops root:

- `bash ops-core/verify.sh web_cookie_parse target-repo`: exit 0,
  `[PASS] Package 'web_cookie_parse' passed delta verification (8 test file(s)).`
  Test totals: 10 + 8 + 21 + 6 + 19 + 43 + 54 = 161 passing, 0 failed.
- `rb lint src/web_cookie_parse.rb` and the new `.rbl` files: exit 0.
- `rb format --check` passes for the source and all new `.rbl` test files.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Resumed Slice 3 hardening

- Added canonical resumed suites `tests/web_cookie_parse_slice3_final_resume_test.rbl`
  and `tests/web_cookie_parse_slice3_resume_edge_test.rbl`, providing fresh
  edge/failure coverage for every public function: `parse_cookie_header`,
  `serialize_cookie`, `parse_set_cookie`, `cookie_attributes`,
  `format_set_cookie`, and `get_cookie_value`.
- Hardened source validation for RFC 6265 token names, structured container
  rejection, finite-number handling, control-byte rejection, alias merging,
  and malformed option/extras handling; `.rbl`, `.rb`, and `modules/` copies
  remain synchronized.
- `bash ops-core/verify.sh web_cookie_parse .` exits 0 with
  `[PASS] Package 'web_cookie_parse' passed delta verification (18 test file(s)).`

## Resumed Slice 3 final hardening (pkg-web-162)

- Hardened structured option text so control bytes and Unicode line/paragraph
  separators cannot be silently trimmed into security attributes. `serialize_cookie`
  and extra-attribute rendering now reject CR/LF/NUL-wrapped `secure`,
  `http_only`, `partitioned`, `same_site`, `priority`, and `max_age` option text
  consistently with `parse_set_cookie` and `cookie_attributes`, while ordinary
  ASCII whitespace still trims and control bytes in `Path`/`Domain`/`Expires`
  remain percent-encoded as before.
- Added `tests/web_cookie_parse_slice3_final_resume_hardening_test.rbl` with one
  fresh edge/failure scenario per public function (`parse_cookie_header`,
  `serialize_cookie`, `parse_set_cookie`, `cookie_attributes`,
  `format_set_cookie`, `get_cookie_value`).
- Preserved all existing source APIs and every existing test file.

## Resumed Slice 28 final edge coverage (pkg-web-162)

- Added `tests/web_cookie_parse_slice28_final_edge_test.rbl` with one fresh
  edge/failure scenario per public function: trimmed duplicate structured
  cookie keys, conflicting extra attribute aliases, structured Set-Cookie
  canonicalisation and safe-integer Max-Age boundaries, mixed-list attribute
  precedence, record/options layer merging and conflicts, and nested empty
  lookup values shadowing pair fallbacks.
- Preserved all existing APIs and tests; `ops-core/verify.sh web_cookie_parse .`
  exits 0 with 45 test files passing.

## Review hardening slice 30 (pkg-web-162)

- Rejected non-OWS edge bytes (CR/LF/VT/FF, Unicode whitespace) that `trim()`
  would erase from structured `Path`/`Domain`/`Expires` options so malformed
  scope values fail closed instead of normalising into valid attributes;
  interior control bytes remain percent-encoded for compatibility.
- Preserved lookup/parser parity for rejected header lists: `get_cookie_value`
  now checks the parser's fail-closed rejection flag before considering pair
  fallbacks, so an overflowed list cannot resurrect a discarded cookie.
- Structured `parse_cookie_header` records and list record entries now treat
  an explicit `nothing` value as absent instead of accepting an empty cookie.
- Corrected the large-frame `parse_set_cookie` list comment: `append` is
  in-place linear, while copy-on-`push` would be quadratic at the 32,768 cap.
- Added `tests/web_cookie_parse_slice30_review_hardening_test.rbl` covering all
  four fixes plus a cap-sized list stress test. `ops-core/verify.sh
  web_cookie_parse target-repo` exits 0 with 47 test files passing.

## Review hardening slices 31-32 (pkg-web-162)

- Structured cookie records must contain an explicit non-`nothing` `value`
  field (`parse_set_cookie`, `parse_cookie_header` list records, and
  `get_cookie_value`); explicit `nothing` is absent rather than an empty cookie.
- Raw CR/LF bytes anywhere in a header reject the whole header fail-closed
  across text, list, nested attribute, and lookup paths, including malformed
  alias/prefix spellings that could otherwise be split before validation.
- Attribute-count overflow now propagates a fail-closed sentinel from every
  wire, text-list, structured-record, and nested source instead of returning a
  silently truncated attribute map. Exact 1,024-attribute inputs still pass.
  `SameSite=None` full-cap repair fails closed when it cannot add the mandatory
  `Secure` without evicting an observed attribute such as `HttpOnly`.
- `serialize_cookie` and `cookie_attributes` fail closed when a structured
  extra names a known attribute without a usable value, while a later valid
  duplicate still satisfies the request.
- Extra-containment scans and raw-input fast paths share the per-call node and
  cumulative byte budgets, so aliased padded attribute names or repeated flat
  records cannot cause unbounded work.
- `get_cookie_value` record lookup matches the parser's trimmed-key duplicate
  semantics (first position, last valid value wins) without short-circuiting
  on an exact key.
- Added `tests/web_cookie_parse_slice31_review_regression_test.rbl` and
  `tests/web_cookie_parse_slice32_review_fixes_test.rbl` covering these fixes;
  `ops-core/verify.sh web_cookie_parse .` exits 0 with all 49 test files
  passing.

## Review hardening slices 33-34 (pkg-web-162)

- Canonicalized structured scalar lookups (`get_cookie_value` direct, nested,
  record-pair, and list-pair paths) through the same safe-number, `_as_text`,
  and trim policy as `parse_cookie_header`, so numbers and booleans return
  trimmed text consistently while malformed text still fails closed.
- Required malformed reserved `attributes` container keys (`Attributes` with
  trailing spaces, tabs, CR/LF/VT/FF, or Unicode whitespace) to pass raw
  attribute-name validation before acting as containers, closing nested
  attribute injection in both `parse_set_cookie` and `cookie_attributes`.
- Made labeled attribute-only `Set-Cookie:` text fail closed with an empty
  cookie record and no attributes, while keeping `cookie_attributes`'
  intentional attribute-only parsing and cookie-pair disambiguation separate.
- Charged each record in `parse_set_cookie([record...])` exactly once against
  the shared raw-node budget by suppressing nested re-charging during record
  validation.
- Added regression coverage in `tests/web_cookie_parse_slice33_review_fixes_test.rbl`
  for malformed trimmed record keys, scalar lookup normalization, malformed
  reserved container keys, labeled attribute-only Set-Cookie text, and
  `parse_set_cookie` record-list budget parity.

## Resumed Slice 38 package wiring and fresh edge coverage (pkg-web-162)

- Restored the package-local `tests/modules -> ../modules` symlink so tests run
  from the package directory can resolve `import web_cookie_parse` during the
  delta verification gate.
- Added `tests/web_cookie_parse_slice38_resume_edge_test.rbl` with one fresh
  edge/failure scenario per public function: typed junk and trimmed structured
  records in `parse_cookie_header`, whitespace/zero-flag option handling in
  `serialize_cookie`, mixed invalid duplicate attributes in `parse_set_cookie`,
  whitespace scope rejection in `cookie_attributes`, conflicting alias rejection
  in `format_set_cookie`, and list/nested lookup normalization in
  `get_cookie_value`.
- `ops-core/verify.sh web_cookie_parse target-repo` exits 0 with 55 test files.

## Review hardening Slice 39 (pkg-web-162)

- Removed module-global `wcp_budget_raw_nodes` / `wcp_budget_suppress_nodes`
  state. Raw-node budgets are now immutable per-call `{nodes, suppress}` records
  threaded explicitly through parser, lookup, and serializer phases and returned
  with results, so interleaved/re-entrant calls cannot reset or corrupt counters.
- Eliminated pre-cap byte-copy memory DoS paths: oversized text is rejected by
  character count before `bytes.from_text`/`_byte_length` materialisation on
  list, record, and guard paths, and `_raw_input_bytes` fast-rejects oversized
  text without allocating a byte list.
- Fixed nested `get_cookie_value` fail-closed behavior: when the nested
  `cookies` record contains the requested key but rejects its value (or exhausts
  its budget/scan), lookup now returns `nothing` instead of falling through to
  `pairs`.
- Made duplicate-name policy explicit: documented the default compatibility
  last-valid-value-wins behavior and added exported
  `parse_cookie_header_first_wins` / `get_cookie_value_first_wins` APIs matching
  browser/Go first-match path ordering, with differential tests covering wire,
  list, trimmed-record, nested, and pair sources.
- Added `_has_trim_removed_line_break` checks to `_is_yes`,
  `_is_valid_flag_option`, `_same_site`, and `_priority` so NBSP/Unicode edge
  whitespace cannot be silently trimmed and accepted inconsistently with
  adjacent name/path/domain guards.
- Added `tests/web_cookie_parse_slice39_review_hardening_test.rbl` covering all
  findings including huge list/record items, nested fail-closed lookups,
  duplicate-policy differential behavior, Unicode whitespace flags/enums, and
  per-call budget isolation after overflow.

## Review hardening Slice 40 (pkg-web-162)

- Converted all module-scope security caps, policy constants, and the shared
  empty attribute record from mutable `set` bindings to immutable `constant`
  bindings, so in-process consumers cannot rebind limits to bypass validation.
- Bounded option-record key walks before work begins: callers reject
  `length(keys) > wcp_max_scan_attempts` up front and
  `_option_record_work_bytes` charges one raw node per key against the shared
  per-call node budget before scanning key bytes or values.
- Replaced repeated O(keys) canonical option lookups in `serialize_cookie` with
  a single canonical-key -> value map built once per option record and reused
  for every option lookup, including `_serialize_value` raw alias handling.
- Added explicit `_header_label_is_malformed` rejection to single-text
  `_parse_set_cookie_text`, matching the list, `cookie_attributes`, and request
  parser label guards.
- Added `tests/web_cookie_parse_slice40_review_hardening_test.rbl` covering
  malformed single-text labels, nothing-valued alias canonical map behavior,
  and wide option-record scan/node budget enforcement.
- `ops-core/verify.sh web_cookie_parse .` exits 0 with 57 test files passing.

## Review hardening Slice 42 (pkg-web-162)

- Added `tests/web_cookie_parse_slice42_review_hardening_test.rbl` with one fresh
  edge/failure scenario for every exported public function, including both
  duplicate-policy APIs: malformed duplicate structured keys and nested list
  junk, invalid leading duplicates in first-wins parsing, fractional decimal
  flags with DEL-byte encoding, `Partitioned` drop before `SameSite=None`
  repair in mixed lists, conflicting attribute aliases with repair and flags,
  two-argument value-record `format_set_cookie` nested option merging/conflict,
  boolean/numeric pair conversion, and first-wins malformed duplicate skipping.
- Targeted `rb test tests/web_cookie_parse_slice42_review_hardening_test.rbl`
  passes 8/8.
- Final `ops-core/verify.sh web_cookie_parse .` exits 0 with 59 test files.
