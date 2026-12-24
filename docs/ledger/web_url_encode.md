# web_url_encode — Slice 2 Hardening Ledger

Package: `packages/web_url_encode` (pkg-web-115)
Scope: Slice 2 hardening. Existing public API and all 22 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/web_url_encode.rb`, mirrored through `modules/web_url_encode.rb`):

- `percent_encode` now accumulates output fragments in a list and joins them
  once. This removes repeated string concatenation from the hot byte loop while
  keeping the exact RFC 3986 unreserved set, uppercase `%XX` escapes, and
  `+` space mapping for form encoding.
- Added `hex_value_byte()` and rewrote `percent_decode` to scan
  `bytes.from_text(value)` directly. Percent escapes and `+` are ASCII, so this
  is byte-correct for multibyte UTF-8 and linear in the input size instead of
  slicing one character at a time.
- Percent-decoded byte sequences are validated by `bytes.text`; invalid UTF-8
  (lone continuation bytes, overlong forms, surrogate encodings, values above
  `U+10FFFF`, and truncated multibyte sequences) now raises a package-prefixed
  catchable error instead of leaking the raw VM message.
- `form_urlencoded_build` now rejects pair items whose length is not exactly
  two. Previously extra elements were silently ignored.
- Builder keys and values are validated: keys may be text, numbers, or
  `nothing`, while values may additionally be booleans or a list of scalars.
  Nested list values and record keys or values raise a catchable error instead
  of being rendered with `to_text` as bracket/record text.
- No public signatures, return shapes, documented encoding rules, or existing
  behavior for valid inputs were changed.

## Tests

- `tests/web_url_encode_test.rb` — existing 22 tests unchanged, plus 3 new
  hardening tests (control bytes and invalid UTF-8, empty keys and encoded
  duplicates, malformed builder containers).
- `tests/web_url_encode_hardening_test.rb` — 15 tests covering the exact
  RFC 3986 unreserved set, every reserved ASCII punctuation byte, NUL and
  control bytes, one- through four-byte UTF-8 boundaries, lowercase and
  mixed-case escapes, truncated and non-hex escapes, invalid UTF-8 forms, form
  component plus/space behavior, empty and encoded form keys, duplicate names,
  literal `?`, `#`, `;`, `=`, `&`, CRLF and Unicode values, non-text parse
  rejection, scalar builder values, empty keys, malformed builder containers,
  duplicate-preserving pair round trips, and component/form agreement on
  unreserved bytes.
- `tests/web_url_encode_stress_test.rb` — 8 tests covering a large mixed
  component and form round trip, every printable ASCII byte through both
  codecs, UTF-8 boundary sequences with uppercase escape checks, 600 unique
  form pairs, 500 duplicate keys keeping the last value, 400 built pairs plus
  300 expanded list values, 1000 repeated percent escapes, and a reserved-heavy
  value through both build/parse and component encode/decode.

## Verification

- `rb test` for all three files: 48/48 passing (25 + 15 + 8).
- `bash ops-core/verify.sh web_url_encode target-repo` (run from the ops root):
  exit 0, `[PASS] Package 'web_url_encode' passed delta verification
  (3 test file(s))`.
- `rb lint` passes for the source and all three test files.
- No `[BLOCKED_BY_CORE]` items.

## Known limitation (non-blocking)

`form_urlencoded_parse_pairs` preserves an empty form key as `["", value]`, and
`collections.field(form, "")` reads it back. Redblue's `keys()` omits the empty
field name from a named record, so an empty key is not listed by `keys(form)`.
This is a runtime record-shape detail, not a codec failure; the ordered pair API
is the lossless way to inspect such input.

## Attribution

RFC 3986 percent-encoding and `application/x-www-form-urlencoded` semantics
continue to follow Python `urllib.parse` (PSF-2.0), Go `net/url`
(BSD-3-Clause), the Rust `url` crate `form_urlencoded` module
(MIT/Apache-2.0), Node.js `querystring` (MIT), and the WHATWG URL Standard as
recorded in `rb.toml`. This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.

# web_url_encode — Slice 3 Hardening Ledger

Package: `packages/web_url_encode` (pkg-web-176)
Concept: `web_web_url_encode`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress. All Slice 1/2 public APIs, behavior for
valid inputs, and original tests are preserved. The package remains pure
Redblue with no FFI, native shims, external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/web_url_encode.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it and the metadata records the
  entrypoint.
- `src/web_url_encode.rb` is preserved as a byte-for-byte mirror for existing
  callers.
- `modules/web_url_encode.rbl` resolves to the canonical source, and
  `modules/web_url_encode.rb` continues to resolve to the mirror.
- The original `.rb` test files are preserved unchanged. `.rbl` mirrors were
  added so the canonical toolchain runs the same suites.

## Source changes

`src/web_url_encode.rbl` (mirrored to `src/web_url_encode.rb`):

- `refuse()` now raises through `assert(no, ...)` with the same
  `web_url_encode:` prefix instead of relying on an intentional `to_number`
  coercion failure. Errors remain catchable with `try`/`catch`.
- Added `is_form_key()` and `is_form_value()` scalar predicates. Builder keys
  must be text, a number, or `nothing`; values must be text, a number, a
  boolean, or `nothing`. Lists are still expanded one element at a time.
- `add_form_pair()` now validates with those predicates. Boolean or otherwise
  non-scalar keys are rejected instead of being rendered through `to_text`, and
  values outside the documented scalar set are rejected. Nested list or record
  keys and values continue to raise the package error path.
- No public function names, signatures, return shapes, encoding tables, or
  documented behavior for valid inputs were removed or changed.
- `percent_encode()` and `percent_decode()` wrap `bytes.from_text()` so any
  text-to-byte failure is routed through the package `refuse()` error path
  instead of leaking a raw VM failure.
- `entries_to_record()` wraps `collections.namedtuple()` so an unsupported
  decoded field name also raises a catchable package error. All previously
  accepted field names, including empty, numeric-leading, punctuation-heavy,
  Unicode, NUL-containing, and runtime-name keys, still build records.

## Tests

Existing suites preserved and mirrored (`.rb` + `.rbl`):

- `web_url_encode_test` — 25 tests.
- `web_url_encode_hardening_test` — 15 tests.
- `web_url_encode_stress_test` — 8 tests.

New Slice 3 suites:

- `tests/web_url_encode_slice3_additional_edge_test.rbl` — 7 tests adding an
  exhaustive sweep of invalid UTF-8 lead bytes, overlong two/three/four-byte
  and surrogate boundaries, double-encoded percent sequences, NUL/control
  bytes through the form parser, duplicate empty-key collapsing, untrimmed
  whitespace and encoded separators, and exact numeric key/value text.
- `tests/web_url_encode_slice3_edge_cases_test.rbl` — 9 tests covering every C0
  control and DEL, every 7-bit byte through upper/lower escapes, standalone
  high-byte rejection, literal-Unicode/escape mixtures, the empty key/value
  parse grid, arbitrary record field names, mixed scalar list expansion,
  plus/space/percent distinctions, and empty-input consistency.
- `tests/web_url_encode_slice3_extra_hardening_test.rbl` — 6 tests covering
  plus/space distinctions, tricky separators and empty segments, encoded
  separators inside keys and values, malformed escape boundaries, nested
  builder values, Unicode/NUL round trips, and numeric/boolean/`nothing`
  builder scalars.
- `tests/web_url_encode_slice3_final_hardening_test.rbl` — 8 tests covering
  invalid UTF-8 through both decoders and parse paths, exact plus/space/percent
  semantics, delimiter-bearing keys and values, Unicode/NUL/control round
  trips, boundary query shapes, mixed scalar builder inputs, malformed builder
  rejection, and deterministic mixed-payload stress.
- `tests/web_url_encode_slice3_exhaustive_edge_test.rbl` — 6 tests covering
  every valid two-byte UTF-8 scalar (leads `0xC2`–`0xDF`, trails
  `0x80`–`0xBF`), runtime-name and punctuation-heavy field names, builder input
  immutability and repeatability, a broad malformed-escape atlas across both
  decoders and the form parser, delimiter/control payload round trips, and
  nested-container rejection in every builder slot.
- `tests/web_url_encode_slice3_malformed_test.rbl` — 6 rejection matrices for
  invalid escapes, invalid UTF-8 (overlong, surrogate, truncated, out of
  range), non-text parse input, malformed builder containers, boolean keys,
  and catchability of every failure path, plus valid documented boundary
  shapes.
- `tests/web_url_encode_slice3_spec_compliance_test.rbl` — 7 tests checking the
  full 7-bit RFC 3986 component/form table, frozen Python `quote`/`quote_plus`,
  `unquote`/`unquote_plus`, and `parse_qsl(keep_blank_values=True)` vectors,
  valid UTF-8 boundaries, invalid UTF-8 rejection, and byte-idempotent
  encode/parse/build cycles.
- `tests/web_url_encode_slice3_stress_test.rbl` — 7 deterministic tests using
  a seeded Park–Miller generator, 100 fuzzed component/form round trips, 400
  unique pairs, long mixed components, escape-dense runs, 600 duplicate keys,
  expanded list values, every ASCII byte, and a mixed duplicate parse-build
  idempotence sweep.

## Verification

- `rb test` across the canonical `.rbl` suites: 104/104 passing
  (25 + 15 + 8 + 7 + 9 + 6 + 8 + 6 + 6 + 7 + 7).
- Preserved `.rb` suites: 54/54 passing (25 + 15 + 8 + 6), including the
  existing extra-hardening mirror.
- `bash ops-core/verify.sh web_url_encode target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'web_url_encode' passed delta
  verification (15 test file(s))`.
- `rb lint` passes for the canonical source and every `.rbl` suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Slice 3 vectors follow RFC 3986 and the application/x-www-form-urlencoded
semantics of Python `urllib.parse` (PSF-2.0), Go `net/url` (BSD-3-Clause), the
Rust `url` crate `form_urlencoded` module (MIT/Apache-2.0), Node.js
`querystring` (MIT), and the WHATWG URL Standard, as recorded in `rb.toml`.
This package is an original pure Redblue implementation with no copied upstream
source and no FFI shims.
