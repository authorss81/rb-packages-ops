# crypto_crc32_checksum — Slice 3 Hardening Ledger

Package: `packages/crypto_crc32_checksum` (pkg-crypto-182)
Concept: `crypto_crypto_crc32_checksum`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs and all
existing tests are preserved unchanged. New test files use the canonical
`.rbl` extension. The canonical source `src/crypto_crc32_checksum.rbl` and the
compatibility source `src/crypto_crc32_checksum.rb` are kept byte-for-byte in
sync. The package stays pure Redblue with no FFI, native shims, external
processes, placeholders, or TODOs.

## Public API

- `crc32_ieee(data, initial)` / `crc32_bytes(data, initial)` — CRC-32 IEEE
  802.3 one-shot, optional finalized running checksum.
- `crc32_castagnoli(data, initial)` — CRC-32C Castagnoli one-shot.
- `crc32_update(...)` — streaming update accepting `(checksum, data)`,
  `(data, checksum)`, `(data)`, `(nothing, data)`, or an explicit state record,
  with an optional algorithm argument.
- `crc32_init(algorithm)` / `crc32_final(state)` — explicit streaming state.
- `crc32_hex(data, option, extra)` — eight lowercase hex digits; accepts
  algorithm and uppercase style in either optional text position.
- `crc32_verify(data, expected, algorithm)` — CRC verifier with numeric,
  decimal-text, hexadecimal, and `0x` expectations and argument-order
  normalization.
- `verify_checksum(data, expected, algorithm)` — dispatches across CRC-32,
  CRC-32C, Adler-32, and FNV-1a 64.
- `adler32(data)` — Adler-32.
- `fnv1a_64(data)` / `fnv1a_64_hex(data)` — exact 64-bit FNV-1a.

## Source review and hardening

The Slice 1 and Slice 2 behavior is unchanged: explicit exports, a 32,768-byte
per-call input cap checked before text conversion and before list scanning,
whole-number byte validation in `0..255`, decimal byte and initial support,
sanitized algorithm errors, leading-zero expectation parsing, a `2^53 - 1`
streaming length cap, algorithm-override rejection on non-empty states, and
arithmetic XOR with exact modulo-`2^32` arithmetic.

Slice 3 found and fixed two error-path ordering gaps. Redblue evaluates `or`
operands eagerly, so a guard such as `x is nothing or x > 255` compared a
non-number before the package could raise its own error. The following internal
guards now split the type check from the numeric comparison:

- `_ccc_bytes` rejects a non-numeric byte value with the documented
  `crypto_crc32_checksum: byte at index N ...` error instead of leaking a
  generic `Cannot compare non-numbers` runtime error.
- `_ccc_require_length` rejects non-whole state lengths through the package
  error path before any numeric comparison.
- `_ccc_parse_expected64` likewise separates the whole-number check from the
  negative-range check for defensive consistency.

The 32-bit hexadecimal parser `_ccc_hex_to_number` also caps its input at the
eight digits that can fit in a `u32`. All public callers already trim leading
zeros and enforce that width, but the internal guard now prevents a future
caller from accumulating a hex value past the exact integer range.

An additional Slice 3 pass hardened 64-bit expectation parsing for FNV-1a 64.
The original multi-interpretation behavior was superseded by the Slice 13
canonical rule: every unprefixed all-digit expectation is decimal, while
hexadecimal requires an explicit `0x` prefix or a letter `a` through `f`.
Numeric-only hexadecimal output such as `4565301818197840` (the FNV-1a 64 hex
of `171`) must therefore be passed with `0x` or as its decimal value, while
out-of-range values still answer `no` without raising.

An alias-hardening pass added separator-mixed catalogue spellings that combine
`/`, `-`, and `_` in ISO-HDLC and iSCSI names, such as `crc32/iso_hdlc`,
`crc_32/iso_hdlc`, `crc32/hdlc`, `crc_32c/iscsi`, and `crc32_c_iscsi`. These
remain pure alias additions: every previously accepted name keeps its mapping,
and unknown names still use the package-prefixed catchable error path.

A requeue pass added a separator-free fallback key so every `-`, `_`, and `/`
combination of the documented catalogue names resolves to the same family
without accepting unrelated names such as `crc-32/bzip2`. It also rejects a
streaming record whose `algorithm` field is `nothing` instead of silently
treating the malformed record as IEEE; `crc32_init(nothing)` still defaults to
IEEE. `_ccc_hex32` now floors its divisor step so no non-integer divisor can
enter the formatting loop.

These are internal changes only; every public return value, error condition,
and existing test remains compatible.

## Tests

Existing suites (preserved unchanged, 102 tests):

- `tests/crypto_crc32_checksum_test.rb` — 33 tests: IEEE and Castagnoli check
  values, empty input, UTF-8 and byte-list input, every streaming split
  boundary, explicit state, verification forms, Adler-32, FNV-1a 64, RFC 3720
  and standard 32-byte block vectors, catalogue aliases, malformed data, and
  unsigned-range boundaries.
- `tests/crypto_crc32_checksum_hardening_test.rb` — 21 tests: ambiguous
  expected-text parsing, explicit `0x` hexadecimal, leading-zero widths,
  malformed expected values, malformed state records and lengths, decimal byte
  values, state algorithm overrides, safe-integer length cap, `crc32_hex`
  argument order, sanitized errors, over-long algorithm names, and malformed
  FNV expectations.
- `tests/crypto_crc32_checksum_stress_test.rb` — 7 tests: in-limit list and
  text inputs within the step budget plus catchable over-limit list, text,
  multibyte-after-conversion, Adler-32, and FNV rejections.
- `tests/crypto_crc32_checksum_slice2_hardening_test.rbl` — 20 tests: broader
  zlib/Python, RFC 1950 Adler-32, and FNV-1a vectors; the Adler-32 modulus
  boundary; running-checksum composition; decimal and normalized verification;
  malformed expectations across every dispatch algorithm; exact-decimal state
  metadata; 64-character algorithm-name boundaries; and a 32,769-byte streamed
  payload.
- `tests/crypto_crc32_checksum_slice2_extra_test.rbl` — 8 tests: decimal byte
  and initial values, whitespace-padded aliases, non-text algorithms,
  zero-padded expectations, FNV decimal/hex agreement, state records with
  decimal metadata, and option-type rejection.
- `tests/crypto_crc32_checksum_edge_cases_test.rbl` — 13 tests: NUL, escape,
  Latin-1, and emoji vectors; descending and alternating byte lists; four-way
  UTF-8 streaming; decimal initial composition; alias/style permutations;
  default dispatch; zero-padded FNV expectations; malformed expectation text;
  sanitized errors; caller-data and prior-state immutability; uneven 1,024-byte
  chunks; empty-input verification across every algorithm; and alias-family
  separation.

New Slice 3 suites (canonical `.rbl`, 45 tests):

- `tests/crypto_crc32_checksum_slice3_edge_cases_test.rbl` — 9 tests:
  all 256 byte values in plain and decimal form across every hash; a 12-entry
  malformed-byte matrix applied to ten data-consuming APIs; a 7-entry invalid
  data-type matrix across nine APIs; initial-checksum boundaries including
  `0`, `2^31`, `2^32 - 1`, and damaged decimal/text/list/record initials;
  `crc32_hex` optional-argument failures; damaged `crc32_final` records;
  unsupported expectation shapes for every dispatch algorithm; package-prefixed
  errors that never echo caller payloads; and module recovery after each
  rejected input family.
- `tests/crypto_crc32_checksum_slice3_spec_compliance_test.rbl` — 7 tests:
  the published FNV-1a 64 vectors; CRC-32, CRC-32C, Adler-32, and FNV-1a
  reference values for every repeated-`a` length from zero through twenty;
  24 selected single-byte values; zero and `0xff` blocks at eleven sizes from
  one to 1,024 bytes; arbitrary finalized initial checksums (`0`, `1`, `2^31`,
  and `2^32 - 1`) over four payloads; UTF-8 boundary characters and
  supplementary-plane text; and zlib Adler-32 reference vectors.
- `tests/crypto_crc32_checksum_slice3_stress_test.rbl` — 4 tests: a
  deterministic 1,000-byte pseudo-random payload streamed through uneven chunks
  including empty chunks, over-cap rejection across nine data APIs, 64 rounds
  of interleaved cached-table calls, and 100 rounds of rejected calls followed
  by valid results.
- `tests/crypto_crc32_checksum_slice3_cap_castagnoli_test.rbl` — 1 test: a
  32,768-byte Castagnoli list exactly at the one-shot cap.
- `tests/crypto_crc32_checksum_slice3_cap_adler_test.rbl` — 1 test: a
  32,768-byte Adler-32 list exactly at the one-shot cap.
- `tests/crypto_crc32_checksum_slice3_stream_ieee_test.rbl` — 1 test: a
  40,000-byte IEEE payload split across a cap-sized chunk and a remainder.
- `tests/crypto_crc32_checksum_slice3_stream_castagnoli_test.rbl` — 1 test: a
  40,000-byte Castagnoli payload split across a cap-sized chunk and a
  remainder.
- `tests/crypto_crc32_checksum_slice3_hardening_test.rbl` — 5 tests: expected
  checksum text boundaries at 1,024 and 1,025 characters; the exact streaming
  `length` maximum and overflow rejection; the complete IEEE, Castagnoli,
  Adler-32, and FNV-1a alias matrix; reversed verifier argument orders; and
  control-character algorithm names plus damaged state records.
- `tests/crypto_crc32_checksum_slice3_cap_utf8_test.rbl` — 1 test: 8,192 emoji
  code points (exactly 32,768 UTF-8 bytes) are accepted while one more code
  point is rejected across six APIs.
- `tests/crypto_crc32_checksum_slice3_cap_ascii_test.rbl` — 1 test: 32,768
  ASCII characters (exactly the byte cap) match reference CRC-32, CRC-32C, and
  Adler-32 values, while one additional character is rejected across six APIs.
- `tests/crypto_crc32_checksum_slice3_decimal_edge_test.rbl` — 3 tests:
  malformed decimal byte lists and initials are rejected catchably across nine
  data-consuming APIs; out-of-range decimal expectations for CRC, Adler-32, and
  FNV-1a return `no` without raising; and decimal streaming lengths, algorithm
  overrides, and final-state values are validated exactly.
- `tests/crypto_crc32_checksum_slice3_numeric_hex_and_metadata_test.rbl` — 5
  tests: numeric-only 16-digit FNV hexadecimal expectations accepted alongside
  decimal and `0x` forms; expected-text case, whitespace, prefix, and malformed
  normalization across every verifier family; `crc32_hex` initial-and-uppercase
  permutations with duplicate-option rejection; empty streaming states that
  may switch algorithm before receiving data; and mixed NUL/supplementary text
  matching its explicit UTF-8 byte list.
- `tests/crypto_crc32_checksum_slice3_differential_test.rbl` — 2 tests:
  independently generated zlib CRC-32, table-driven CRC-32C, Adler-32, and
  FNV-1a 64 reference values for twenty varied payloads with arbitrary
  finalized initial checksums, including two-chunk streaming with and without
  explicit state; plus separator-mixed ISO-HDLC and iSCSI alias spellings in
  lower- and uppercase across `crc32_hex` and `crc32_verify`.
- `tests/crypto_crc32_checksum_slice3_fuzz_test.rbl` — 2 tests: an independent
  Python-generated deterministic payload matrix (empty through 333 bytes, with
  arbitrary finalized initial checksums) checked against zlib CRC-32, zlib
  Adler-32, table-driven CRC-32C, and FNV-1a 64 references, including
  five-way uneven streaming, initial/algorithm argument-order symmetry,
  CRC-32C verification, and FNV-1a verification; plus explicit-state
  Castagnoli streaming in seven-byte pieces and uppercased one-shot hex.
- `tests/crypto_crc32_checksum_slice3_text_differential_test.rbl` — 2 tests:
  an independently generated UTF-8 text matrix spanning empty, ASCII, Latin-1,
  Japanese, Cyrillic, Greek, supplementary-plane emoji, control-character, and
  mixed-script payloads checked against zlib CRC-32, zlib Adler-32,
  table-driven CRC-32C, and FNV-1a 64 references across all verifier families
  and explicit `bytes.from_text` conversion; plus per-character streaming
  through both running checksums and explicit state records, including empty
  chunks and byte-length metadata.
- `tests/crypto_crc32_checksum_slice3_requeue_public_api_test.rbl` — 12 tests,
  one new edge/failure case for every public function: boundary and fractional
  initial checksums, byte-list references, alias parity, null-algorithm state
  rejection, separator-mixed aliases in `crc32_init`, `crc32_hex`,
  `crc32_verify`, and `verify_checksum`, advisory metadata handling in
  `crc32_final`, embedded-NUL and `0x` expectation text, boundary-byte Adler-32
  and FNV-1a 64 vectors, decimal byte lists, and malformed decimal bytes.

The cap-sized hashing stress cases live in separate files so each one stays
inside the fixed interpreter step budget.

## Verification

- `rb test` for all 27 test files: 159/159 passing, exit 0.
- `rb lint` passes for the source and the new Slice 3 test files.
- `bash ops-core/verify.sh crypto_crc32_checksum ./target-repo` (run from the
  ops workspace) exits 0 for all 27 test files.

## Known limitation (non-blocking)

The fixed 32,000,000-step VM budget remains a core limit for heavy linear
hashing; see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002. The package fails
catchably at its explicit input cap rather than aborting mid-scan, and streaming
updates can process larger payloads in bounded chunks.

## Slice 2 remediation addendum

An additional additive suite, `tests/crypto_crc32_checksum_slice2_remaining_edges_test.rbl`
(8 tests), covers the remaining Slice 2 hardening surface without changing the
source or any existing test:

- All documented `crc32_update` entry-point permutations (`nothing`, numeric,
  `decimal`, text/list data, running checksum in either data position, and an
  optional algorithm), explicit-state updates, and eleven malformed
  record/argument error paths.
- `crc32_init` default, case/whitespace normalization, full alias families,
  and eleven invalid or over-long algorithm inputs.
- `crc32_hex` order- and case-independent style/algorithm combinations,
  decimal initial values, duplicate-option rejection, invalid option types, and
  the 64/65-character algorithm-name boundary.
- Verifier u32 boundaries, FNV-1a 64 decimal/hex/`0x` forms with leading-zero
  trimming, 16-digit width enforcement, exact `2^64 - 1`/`2^64` rejection, and
  malformed expectation shapes that answer `no` without raising.
- Error-precedence ordering: invalid byte lists and over-cap text raise through
  the package-prefixed path before malformed expectations are considered, for
  every CRC, Adler-32, and FNV API, followed by successful recovery calls.
- Stream metadata validation for fractional, negative, text, boolean, list,
  record, missing, and above-maximum `length` values; exact-maximum acceptance;
  caller-state immutability; and advisory-field tolerance in `crc32_final`.
- Independent zlib/Python-derived reference vectors for CRC-32, CRC-32C,
  Adler-32, and FNV-1a 64 over empty, ASCII, byte-list, ramp, and UTF-8 inputs.
- Deterministic 2,048-byte split-stream matrices for both CRC families across
  twelve chunk sizes plus per-byte composition of `crc32_update` against
  one-shot calls with a running initial.

No `[BLOCKED_BY_CORE]` condition was encountered. Final verification:
`ops-core/verify.sh crypto_crc32_checksum .` exits 0 across 23 test files, and
`rb lint` passes on the new suite.

## Slice 13 review remediation addendum

`tests/crypto_crc32_checksum_slice13_review_remediation_test.rbl` adds four
adversarial tests covering the Slice 12 review findings:

- Eliminated all-digit width-based hex/decimal ambiguity: unprefixed all-digit
  expectations are always decimal, while hex requires explicit `0x` or an
  `a-f` digit. Updated existing tests and docs that codified the old 8/16-digit
  reinterpretation rule; added false-accept/false-reject cases for Adler-32,
  CRC-32, and FNV-1a 64.
- Upgraded streaming tokens to full 64-character SHA-256 hex digests and
  documented honestly that tokens are tamper evidence, not an adversarial
  authentication boundary (callers can mint reachable states through the
  streaming API).
- Replaced `keys(state)` enumeration with fixed-field validation so wide
  records cannot force a whole-record key scan; added 1,028-field valid and
  malformed record tests.
- Added cached O(1) decimal magnitude bounds before `decimal.to_text` and
  added 38-digit, fractional, exponent-rejection, and `1e308` stress cases.
- Made `_ccc_fail` fall closed via an assert-independent out-of-bounds list
  index after `assert(no, ...)`, and added package-prefix failure assertions
  for every public function.

`tests/crypto_crc32_checksum_slice14_final_edges_test.rbl` adds thirteen
additive tests, one per public function, covering new boundaries beyond the
earlier suites:

- Full `0..255` byte-ramp vectors for CRC-32 IEEE, CRC-32C Castagnoli, Adler-32,
  and FNV-1a 64/hex, plus arbitrary finalized initials on the ramp.
- `crc32_update` preserves checksum, length, and token across empty chunks on
  both fresh and non-empty issued states, while rejecting invalid overrides.
- `crc32_init` rejects embedded NUL/control characters and non-CRC families.
- `crc32_final` rejects non-canonical algorithm names (`crc32`), negative and
  fractional lengths, and length-65 tokens, while leaving the issued state
  usable after each failed check.
- `crc32_final_raw` normalizes trailing-zero decimals (`4294967295.000`, `0.0`,
  `-0`) and rejects out-of-range 64-bit decimals, text, lists, and records.
- `crc32_hex` supports `nothing` placeholder positions with algorithm or
  uppercase style in the third argument, and rejects boolean/record/list/array
  options.
- `crc32_verify` and `verify_checksum` cover padded/uppercase prefixes across
  CRC, Adler-32, and FNV-1a 64, reject embedded NUL and fractional FNV decimal
  spellings, reject lossy numeric 64-bit expectations, and reject non-text
  algorithms.
- `adler32`, `fnv1a_64`, and `fnv1a_64_hex` reject boolean byte entries,
  fractional/out-of-range decimals, non-list data, and preserve caller lists
  without mutation.

Verification: `ops-core/verify.sh crypto_crc32_checksum` exits 0 across 41 test
files (including the new slice14 suite); `rb test` on the new suite reports
13/13 passing. No `[BLOCKED_BY_CORE]` condition.

## Slice 15 adversarial review addendum

`tests/crypto_crc32_checksum_slice15_adversarial_review_test.rbl` adds four
additive adversarial tests and source hardening on top of Slice 13:

- Confirms unambiguous decimal/hex round trips for 8-digit Adler-32/CRC-32 and
  16-character FNV-1a 64 digit-only hex values, plus false-accept/false-reject
  matrix cases with leading zeros and mixed prefixes.
- Demonstrates the public streaming API as a token oracle: a caller can choose
  a 4-byte CRC-32 preimage for target checksum `123` (`[87,164,242,220]`) and
  mint a deterministic accepted state record for that reachable canonical
  state. Documentation and error messages state plainly that tokens are a
  guard against naive field edits, not an adversarial authentication boundary.
- Rejects malformed 2,049-field records through fixed-field checks without
  key enumeration, and stress-tests hostile decimals (38-digit magnitudes,
  fractional/max-scale values, arithmetic products above the cap, and huge
  positive/negative exponent spellings) with no expansion or generic errors.
- Verifies every malformed-state, malformed-algorithm, and malformed-decimal
  failure path retains the `crypto_crc32_checksum:` prefix without echoing
  caller marker text.

Source changes add an O(1) whole-decimal floor check before `decimal.to_text`
in `_ccc_decimal_canonical_text`, strengthen `_ccc_fail` with an
assert-independent package-prefixed runtime error plus an unconditional guard
index, and neutralize state-field error text so it does not overclaim
adversarial tamper detection. Verification exits 0 across all 42 test files.
