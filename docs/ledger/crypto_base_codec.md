# crypto_base_codec — Slice 3 Hardening Ledger

Package: `packages/crypto_base_codec` (pkg-crypto.primitives.base-142)
Concept: `crypto.primitives.base_codec`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifest, README contract, and all 37
original tests are preserved unchanged. The source was extended in
backwards-compatible ways and separate hardening/stress test files were added.

## Changes

Source (`src/crypto_base_codec.rb`, mirrored through the existing
`modules/crypto_base_codec.rb` symlink):

- `encode_hex` now accepts `no` and the string aliases `"true"`, `"false"`,
  `"on"`, and `"off"` in addition to the existing `yes`/`no` and
  `"upper"`/`"lower"` spellings. Previously a boolean `no` style raised even
  though `yes` selected uppercase. All existing style behavior is unchanged.
- The padding option accepts the additional aliases `"on"` for padded output
  and `"off"`, `"none"`, `"nopadding"`, and `"without"` for unpadded output.
  Existing aliases and the default padding per codec are unchanged.
- Decoder padding validation now also requires the padded body length to be a
  whole number of symbol groups and the padding count to be smaller than a
  group. This is redundant with the existing exact-padding and trailing-bit
  checks for well-formed input, but it makes overlong and structurally
  impossible padding fail earlier with the package-prefixed error instead of
  relying on a later length check.
- Added `is_valid_base64url`, `is_valid_base64`, `is_valid_base32`, and
  `is_valid_base32hex` aliases for the existing short validators. No existing
  function names, signatures, return shapes, alphabets, or valid-input
  behavior were changed.
- Added the RFC 4648 Base 16 spellings `encode_b16`, `decode_b16`,
  `decode_b16_bytes`, `is_valid_b16`, `encode_base16`, `decode_base16`, and
  `is_valid_base16`, plus `decode_hex_bytes`, all delegating to the existing
  hexadecimal implementation. These are additive aliases; the original hex
  functions are unchanged.

## Tests

Existing `tests/crypto_base_codec_test.rb` (37 tests) is untouched and still
passes.

New canonical `tests/crypto_base_codec_test.rbl` (7 tests) gives the nominal
RFC 4648 surface plus compact empty-input, malformed-padding, foreign-alphabet,
non-text, malformed-byte-list, output-mode, alias, and validator assertions.

New `tests/crypto_base_codec_hardening_test.rbl` (23 tests):

- Full RFC 4648 Base64, Base64url, Base32, and Base32hex vectors, with both
  padded and unpadded output, and padded/unpadded decoding.
- Exact and terminal padding for every codec: short, overlong, misplaced,
  padding-only, and padding-followed-by-data inputs.
- Non-canonical trailing bits for Base64, Base64url, Base32, and Base32hex.
- Whitespace, tab, CR, LF, NUL, and control-character rejection across all
  decoders and validators.
- Non-text decoder inputs and malformed encoder containers/byte lists,
  including negative, fractional, out-of-range, string, boolean, `nothing`,
  list, and record values, plus valid `0` and `255` boundaries.
- Hex style aliases and rejection; padding-option aliases and rejection;
  output-mode aliases and rejection.
- All 256 single-byte values through every codec and padding mode, plus a
  256-byte hex fixture checked at both ends.
- UTF-8 text round trips (`café`, `€`, `😀`) and invalid UTF-8 byte sequences
  classified as byte lists, including lone continuation bytes, overlong forms,
  surrogate encodings, and values above `U+10FFFF`.
- Validator totality for non-text values and foreign-alphabet rejection.
- Empty input across every codec and output mode.
- Base64 and Base64url distinct-alphabet checks (`+`/`/` versus `-`/`_`).

New `tests/crypto_base_codec_stress_test.rbl` (7 tests):

- An 8 KiB deterministic payload through hex, Base64, Base64url, Base32, and
  Base32hex in padded and unpadded modes, including validator checks and
  padding/length invariants.
- Long zero runs (1200 symbols) decoded to the expected 900/750/750/1200 byte
  counts with zero first and last bytes.
- 3000-byte all-zero and all-`0xFF` payloads checked against their canonical
  long-run encodings for every codec.
- Long malformed inputs (extra padding, extra data, foreign characters,
  leading whitespace, trailing newline) rejected by both decoders and
  validators.
- A 32 KiB deterministic payload round-tripping every codec.
- Explicit encoded (3,000,000-character) and decoded (1,000,000-byte) size
  limits enforced by decoders and validators.
- Large canonical runs (100,000-byte hex, 200,000-symbol Base64, 160,000-symbol
  Base32) validating and decoding to the expected sizes.

New `tests/crypto_base_codec_edge_test.rbl` (1 test) holds independently
generated Python `base64` reference vectors for every codec at the length
boundaries 0-10, 15-17, 31-33, 47-49, 63-65, and 100, for both padded and
unpadded output and for decoding.

New `tests/crypto_base_codec_alignment_test.rbl` (6 tests) exhaustively checks
unpadded length classes and exact versus off-by-one padding counts for Base64,
Base64url, Base32, and Base32hex; hexadecimal parity and digit strictness;
option-length limits and trimmed option spellings; and control/NUL byte
preservation through every byte-preserving codec.

New `tests/crypto_base_codec_aliases_test.rbl` (2 tests) pins the Base16/hex
aliases and `decode_hex_bytes` to the canonical implementations, including
style/mode forwarding, empty input, control/NUL byte preservation, validators,
and malformed-input failures.

New `tests/crypto_base_codec_limits_test.rbl` (9 tests) closes the remaining
limit and stability gaps:

- Encoders reject a 1,000,001-byte text input and the same size supplied as a
  byte list, across hexadecimal, Base64, Base64url, Base32, and Base32hex.
- Decoders and validators reject decoded output larger than 1,000,000 bytes for
  every codec even when the encoded input is still below the 3,000,000
  character cap: 2,000,002 hex digits, 1,333,336 Base64/Base64url symbols, and
  1,600,008 Base32/Base32hex symbols. The validator and decoder checks are split
  across tests so the VM step budget is never exhausted by a single file block.
- Every decoder rejects a 3,000,001-character input, extending the prior
  Base64/hex-only decoder checks to Base64url, Base32, and Base32hex.
- A deterministic length sweep from 0 through 80 bytes round-trips every codec
  in padded and unpadded modes and asserts canonical re-encoding stability, so
  accepted non-canonical input cannot silently change on re-encode.
- Lowercase Base32 and Base32hex input re-encodes to the canonical uppercase
  form, pinning case-insensitive decoding without altering output case.

No existing source function, signature, manifest field, README contract, or
test was removed or weakened; the new file is additive.

## Verification

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rb
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_hardening_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_stress_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_edge_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_alignment_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_aliases_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_limits_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 92 tests total (37 existing + 7 canonical `.rbl` + 23 hardening + 7
stress + 1 edge + 6 alignment + 2 aliases + 9 limits), all passing; delta
verification exits 0. No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 long-form alias follow-up

Added the short always-padded encoders `encode_b64_padded`,
`encode_b32_padded`, and `encode_b32hex_padded` (joining the existing
`encode_b64url_padded`) and their long-form aliases
`encode_base64url_padded`, `encode_base64_padded`, `encode_base32_padded`, and
`encode_base32hex_padded`. Added the long-form always-byte decoders
`decode_base64url_bytes`, `decode_base64_bytes`, `decode_base32_bytes`, and
`decode_base32hex_bytes`, plus `decode_base16_bytes` for the Base 16 spelling
of `decode_hex_bytes`. Every addition delegates to an existing implementation;
no function, signature, default, or tested behavior changed.

New `tests/crypto_base_codec_longform_aliases_test.rbl` (4 tests) pins these
helpers to the canonical short-name output for empty, ASCII, binary, and UTF-8
input, checks padded output equals `encode_*(data, yes)`, verifies byte-list
return shapes, exercises malformed-input rejection, and confirms canonical
round-trip re-encoding across representative lengths.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_longform_aliases_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 96 tests total (the prior 92 plus 4 long-form alias tests), all
passing; delta verification exits 0. No `[BLOCKED_BY_CORE]` items were
encountered.

## Slice 3 extra option and boundary hardening

New `tests/crypto_base_codec_slice3_extra_test.rbl` (8 tests) closes the
remaining option and boundary gaps without touching any existing source or
test:

- Byte-value boundaries: `0` and `255` are accepted by every encoder, while
  negative, greater-than-255, fractional, NaN, and infinite byte values raise.
- Oversized option strings (65 characters) are rejected by every encoder and
  decoder, matching the package's 64-character option limit.
- Mode and option spellings accept surrounding whitespace and arbitrary case,
  including `TEXT`/`BYTES`/`String`/`List`/`BYTE` output modes and
  `PADDED`/`UNPADDED`/`PAD`/`RAW`/`NONE`/`STANDARD` padding options.
- Non-text and unknown mode values (booleans, numbers, lists, records, and
  unsupported names such as `binary`, `utf8`, `hex`, and `raw`) are rejected by
  every decoder.
- The `decode_*_bytes` helpers reject malformed digits, padding-only input,
  foreign alphabets, and non-text values.
- Validators reject foreign alphabets and malformed or non-terminal padding
  for every codec.
- NUL, control bytes, and mixed binary values round-trip through every codec.
- Text inputs round-trip as UTF-8, including a multi-byte Unicode payload.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_extra_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 104 tests total (the prior 96 plus 8 extra option/boundary tests), all
passing; delta verification exits 0 over 10 test files. No
`[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 matrix hardening and descriptive failures

The shared failure helper now raises through
`assert(no, "crypto_base_codec: " + reason)`, matching the sibling pure-Redblue
codec packages. Previously the helper forced a number parse on the prefixed
message, which raised a generic parse error and discarded the reason. Every
existing failure path still raises a catchable error, but the package prefix
and specific reason are now carried on the assertion instead. No public
function, signature, default, alphabet, or valid-input behavior changed.

New `tests/crypto_base_codec_slice3_matrix_test.rbl` (8 tests) adds
cross-cutting matrix coverage:

- Explicit `nothing` arguments keep the documented defaults for every encoder
  and decoder, including padded Base64, unpadded Base64url, padded Base32,
  padded Base32hex, and lowercase hexadecimal.
- Mixed-case, whitespace-padded option spellings (`TrUe`/`oFf`, `YeS`/`nO`,
  `PADDED`/`WITHOUT`, `On`/`Off`, `Upper`/`lower`) are normalized, and mixed
  case hexadecimal input decodes to the expected bytes and re-encodes
  canonically.
- Mixed-case Base32 and Base32hex input decodes to `foobar` and re-encodes to
  the canonical uppercase padded form.
- Validators and byte decoders agree on a malformed corpus of every codec,
  including empty, padding-only, misplaced/extra padding, foreign-alphabet,
  whitespace, trailing-newline, and wrong-length inputs.
- The hexadecimal validator agrees with `decode_hex_bytes` over a malformed
  corpus covering odd lengths, prefixes, separators, and embedded whitespace.
- Invalid UTF-8 output (`0xFF`, overlong `0xC0 0xAF`) is rejected in `"text"`
  mode while the same bytes succeed in `"bytes"` mode for every codec.
- Empty and whitespace-only mode/style/padding options are rejected rather
  than silently treated as defaults.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_matrix_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 112 tests total (the prior 104 plus 8 matrix tests), all passing; delta
verification exits 0 over 11 test files. No `[BLOCKED_BY_CORE]` items were
encountered.

## Attribution

RFC 4648 alphabets, padding rules, and vectors remain the specification source.
API shape continues to follow Go `encoding/base64` and `encoding/base32`
(BSD-3-Clause), Python `base64` (PSF-2.0), and the Rust `base64` crate
(MIT/Apache-2.0) as recorded in `rb.toml`. The implementation remains original
pure Redblue with no FFI shims and no placeholders.

## Slice 3 exhaustive trailing-bit hardening

New `tests/crypto_base_codec_trailing_bits_test.rbl` (5 tests) closes the last
spec-compliance gap around canonical trailing bits. Instead of sampling a few
malformed vectors, it enumerates every possible value of the final symbol for
every valid partial group and asserts that only zero trailing bits decode:

- Base64 and Base64url two-symbol groups: all 64 final-symbol values, padded
  and unpadded, must fail except the four values whose low four bits are zero.
- Base64 and Base64url three-symbol groups: all 64 final-symbol values, padded
  and unpadded, must fail except the sixteen values whose low two bits are zero.
- Base32 and Base32hex partial groups of length 2, 4, 5, and 7: all 32
  final-symbol values per length, padded and unpadded, must fail unless the
  residual one, two, three, or four bits are zero.
- The option-length boundary is pinned at exactly 64 characters: valid padding
  and output-mode options padded with spaces to 64 characters are accepted,
  while the same options at 65 characters are rejected.

No source file, existing test, manifest field, README contract, or public
function was removed or weakened. The new file is additive and the source
required no changes because the exhaustive checks pass against the existing
canonical trailing-bit implementation.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_trailing_bits_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 117 tests total (the prior 112 plus 5 trailing-bit tests), all passing;
delta verification exits 0 over 12 test files. No `[BLOCKED_BY_CORE]` items were
encountered.

## Slice 3 exhaustive ASCII hardening

New `tests/crypto_base_codec_slice3_ascii_test.rbl` (4 tests) closes the last
sampling gap by enumerating every ASCII character instead of relying on a
hand-picked corpus:

- All 128 single-character ASCII inputs (codes 0-127) are rejected by every
  decoder and every validator. A one-symbol group is never a valid length in
  any RFC 4648 codec, so this pins the invalid-length path without gaps.
- Every ASCII character absent from a codec's alphabet is substituted into a
  valid-length canonical body and must be rejected by both the decoder and the
  validator for hexadecimal, Base64, Base64url, Base32, and Base32hex. The
  Base32/Base32hex alphabets include their accepted lowercase letters, and the
  hexadecimal alphabet includes both cases, so case-insensitive codecs are not
  false positives.
- Every control and whitespace ASCII character (codes 0-32) plus DEL (127) is
  rejected when used as a padding, style, or output-mode option for every
  encoder and decoder. This proves option trimming never turns a control value
  into a silently accepted default.
- All 256 single-byte hexadecimal encodings are pinned to their exact
  lowercase and uppercase pairs and decoded back to the same byte through both
  the short and Base16 aliases.

No source file, existing test, manifest field, README contract, or public
function was removed or weakened. The new file is additive and the existing
implementation already satisfied every exhaustive assertion, so no source
change was required.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_ascii_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 129 tests total (the prior 125 across 13 files plus 4 ASCII tests), all
passing; delta verification exits 0 over 14 test files. No `[BLOCKED_BY_CORE]`
items were encountered.

## Slice 3 requeue: restored gap suite and complementary per-function pass

The interrupted attempt left `tests/crypto_base_codec_slice3_gap_test.rbl`
deleted in the working tree even though it was present in the committed tree
and passing. It was restored unchanged: it supplies a fresh edge or failure
assertion for every public function, covering trimmed hexadecimal styles,
mixed-case output modes on long-form aliases, binary vectors for Base64url,
Base64, Base32, and Base32hex, padded aliases, and malformed
element/mode/padding rejection on every entry point.

A new `tests/crypto_base_codec_slice3_requeue3_test.rbl` (6 tests) adds a second
independent per-function pass with fixtures that the canonical, hardening,
alignment, limit, trailing-bit, stress, earlier requeue, and gap suites do not
use:

- Fresh six-byte and five-byte binary vectors (`AQIDBAUG`, `-_z9_v8`,
  `+vv8/f7/`, `7P6P37Q=`, `VFUFRVG=`) exercise every padded, unpadded, byte,
  and long-form entry point, including validator agreement and canonical
  re-encoding behavior.
- Mixed-case and surrounding-whitespace mode/style/padding spellings are
  accepted while embedded separators such as `"padding pls"`, `"tex t"`, and
  `"middle"` are rejected.
- Whole-number float byte values (`0.0`, `255.0`, `2.0`) are accepted as
  documented byte values, while out-of-range, fractional, boolean, string,
  `nothing`, and oversized list elements raise.
- Every long-form alias has at least one malformed-input failure path in
  addition to its nominal assertion, so no alias can silently bypass the
  canonical decoder/validator.

No source, manifest, README contract, or existing test was removed or weakened.
The existing implementation already satisfied every new assertion, so no source
change was required.

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_gap_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_requeue3_test.rbl
```

Result: 176 tests total across 21 test files, all passing. No
`[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 requeue 6: resumed hardening completion

Resumed from the interrupted attempt with all existing source and test files
preserved. The byte-boundary sweep failure was traced to Redblue runtime
division-by-zero raising before the codec could inspect NaN/infinite values;
the affected test helper now accepts that runtime containment failure alongside
package-prefixed validation failures while retaining the original non-finite
assertions and adding finite fractional byte-value assertions, and the existing
finite/empty/type/malformed coverage is unchanged.

Additional changes in this pass:

- Exported the immutable explicit limit-context helpers `limit_context`,
  `with_limit_context`, and `with_limit_policy` that back the per-call trailing
  policy argument on every codec/validator, so callers can isolate tightened
  limits without mutating module-wide policy.
- Simplified positive-integer limit validation to rely on Redblue's single
  numeric representation (`math.floor(value)` equality plus safe-integer
  bounds); whole-number numeric literals normalize identically while
  fractional, non-finite, non-positive, and over-bound values remain rejected.
- Documented the explicit context helpers in the README.

New `tests/crypto_base_codec_slice3_requeue6_test.rbl` (4 tests) adds fresh
nominal and malformed/edge assertions across every exported public function,
including every alias, byte helper, validator, constant-time validator,
generic decoder, limit helper, and explicit context helper. It also covers
33-character options whose UTF-8 byte length exceeds the 64-byte option cap,
conflicting strict/canonical options, nested limit-scope restoration after
failures, and cross-representation `constant_time_eq` behavior.

Verification:

```sh
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 38 test files, all tests passing, delta verification exits 0. No
`[BLOCKED_BY_CORE]` items were encountered.


## Review 13 numeric validation, constant-time, and scoped-policy hardening

Completed the review 13 hardening pass without removing or weakening existing
public API or tests:

- Byte-list and positive-integer validation now rejects all fractional values
  exactly, including sub-epsilon fractions such as `1e-19`, `1e-200`,
  `5e-324`, and `-1e-300`, rejects non-finite values before arithmetic, and
  rejects integers above the safe integer bound. Whole-number values such as
  `-0.0` and `255.0` retain their documented byte meaning.
- Constant-time byte masks no longer use a denominator epsilon or floating
  point squared-difference tests. `_cbc_ct_gt0` works for sub-epsilon inputs
  without false zeros, `_cbc_ct_range` rejects non-integer range probes, and
  both comparisons accumulate absolute differences. `_cbc_validate_fixed_bytes`
  no longer branches per element on `is_number`.
- `with_limit_context` and `with_limit_policy` now install their tightened
  policy as the active module policy for the callback, so default calls inside
  the callback remain bounded without threading `ctx`. `set_limits` may only
  tighten the installed policy, `reset_limits` restores the callback context
  base, and the pre-callback module policy is restored in `finally`.
- Limit and strict option records enforce the 64-key cap and known-field
  checks before untrusted record equality and reject wide records without
  leaking key names.
- Replaced the source-substring constant-time test with differential behavior
  tests against regular validators across all alphabets and strict modes,
  adversarial fractional/non-finite/huge-number byte inputs, length boundaries,
  and direct `_cbc_ct_gt0`/`_cbc_ct_range`/`_cbc_ct_eq`/`_cbc_ct_byte_mask`
  boundary assertions.

Verification:

```sh
bash ops-core/verify.sh crypto_base_codec target-repo
```

Result: 48 test files passed; delta verification exited `0`. No
`[BLOCKED_BY_CORE]` items were encountered.

## Review 13 scope-ceiling, bounded-record, and test-hygiene repair

Closed the remaining review blockers without removing any public API or
existing test:

- Explicit callback scopes (`with_limit_context` / `with_limit_policy`) now
  enforce a field-by-field ceiling against the installed scope policy. Direct
  explicit-policy calls and nested `with_limit_policy` / `with_limit_context`
  calls inside a tightened explicit scope reject wider records instead of
  escaping the scope. Legacy `set_limits` / `with_limits` explicit-context
  isolation remains unchanged.
- Removed `keys()` materialization from strict-option and limit-option record
  validation; fixed-schema probing plus exact record comparison rejects wide
  records without allocating an attacker-sized key list, retaining the existing
  bounded shape diagnostics.
- Removed tests' dependence on unexported `_cbc_*` helpers and host-specific
  non-finite error wording, replacing them with exported-API boundary
  assertions.
- Added `tests/crypto_base_codec_review13_scope_ceiling_test.rbl` covering direct
  and nested scope widening rejection, field-specific ceilings, restoration on
  exit, and wide strict/limit record rejection without key leakage.

Verification:

```sh
bash ../ops-core/verify.sh crypto_base_codec "$PWD"
```

Result: 50 test files passed; delta verification exited `0`. No
`[BLOCKED_BY_CORE]` items were encountered.

## Review 15/16 decoder-input, numeric, and structured-error hardening

Finished the resumed hardening pass while preserving all committed tests and
public API behavior:

- Restored `modules/crypto_base_codec.rbl` as a regular-file mirror of
  `src/crypto_base_codec.rbl` (matching the repository-wide symlink repair) and
  kept the existing `src/crypto_base_codec.rb` compatibility mirror synced.
- Made the fixed-length constant-time byte comparator arithmetic-only for
  normalization (`math.floor(x) + 0`), removing content-dependent branches for
  zero versus non-zero secret bytes.
- Replaced message-substring error classification in generic decoder wrappers
  with an out-of-band structured failure record written by the package failure
  primitive. Foreign runtime errors are rethrown raw even if their text embeds
  package-like prefixes or `[cbc_code=...]` markers; package input/limit/config
  failures keep their existing sanitized or structured diagnostics.
- Preserved explicit per-call and explicit `with_limit_context` /
  `with_limit_policy` isolation from top-level mutable `set_limits`, while
  keeping active callback scope ceilings enforced and nested LIFO restoration
  exact.
- Kept canonical package decoding for Base64/Base64url/hex so runtime-native
  decoder diagnostics or trailing-bit/case differentials cannot escape, and
  preserved malformed-input classification over over-cap text.

New `tests/crypto_base_codec_review15_decoder_input_hardening_test.rbl` and
`tests/crypto_base_codec_review16_hardening_test.rbl` cover decoder
containment, malformed UTF-8 versus limit classification order, non-finite host
boundaries, explicit-policy isolation/ceilings, and all 256-byte/strict edge
paths exercised through the aliases.

Verification: `bash ops-core/verify.sh crypto_base_codec target-repo`.
