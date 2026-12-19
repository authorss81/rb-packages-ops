# crypto_hkdf

HKDF-SHA256 key derivation written in pure Redblue.

The implementation follows RFC 5869 and uses HMAC-SHA256 as its underlying
pseudorandom function. HMAC, extraction, and expansion are assembled from
Redblue byte lists, and SHA-256 follows FIPS PUB 180-4 and RFC 6234 through a
self-contained local byte-level implementation. No built-in hash primitive,
native extensions, FFI bindings, or external processes are involved.

## Install and import

The package publishes its module from `src/crypto_hkdf.rb`; `modules/crypto_hkdf.rb`
is the import path used by `rb test` and `rb run` from the package directory.

```redblue
import crypto_hkdf to H
```

Every function that accepts key material, salt, info, or a pseudorandom key
takes either text, which is processed as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Outputs are always lists of byte
values.

## API

### `hkdf_extract(salt, ikm)`

Returns the 32-byte pseudorandom key (`PRK`) for the input keying material
(`ikm`) and optional `salt`. Pass `nothing` or an empty value for `salt` to use
the RFC 5869 default of `HashLen` zero bytes.

```redblue
set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
set salt to hex.decode("000102030405060708090a0b0c")
set prk to H.hkdf_extract(salt, ikm)
expect hex.encode(prk) to be "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5"
```

### `hkdf_expand(prk, info, length)`

Expands a pseudorandom key into `length` output bytes. `info` is optional
context-specific data; pass `[]`, `""`, or `nothing` when there is none.

```redblue
set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
set okm to H.hkdf_expand(prk, info, 42)
expect hex.encode(okm) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"
```

### `hkdf_derive(ikm, salt, info, length)`

Convenience wrapper that performs `hkdf_expand(hkdf_extract(salt, ikm), info, length)`.
The argument order is input keying material first, then salt, info, and output
length, matching common high-level HKDF APIs.

```redblue
expect hex.encode(H.hkdf_derive("password", "salt", "info", 40)) to be "38cfafc6eba0b5e2ae3b8e179ec92af63213abc9729f1c26c76ac5e8fb8637586c416f57b3fe81c0"
```

### `hkdf_sha256(ikm, salt, info, length)`

Alias for `hkdf_derive` that makes the SHA-256 PRF explicit. It returns exactly
the same bytes as `hkdf_derive`.

### Streaming SHA-256 helpers

The package also exports `sha256_init()`, `sha256_update(state, data)`,
`sha256_final(state)`, `sha256_digest(data)`, and `sha256_hex(data)` backed by
the same local byte-level SHA-256 implementation used by HKDF and HMAC. State
records are validated on every call. Accumulated SHA-256 input is capped at
`2,097,152` bytes and `32,768` aggregate compression blocks; a one-shot
2,097,152-byte digest needs 32,769 blocks and is refused before compression.
Forged or streaming state lengths up to `2^50` bytes (`2^53` bits) are accepted
for exact 64-bit length encoding, and larger states are rejected.

```redblue
expect H.hkdf_sha256("password", "salt", "info", 40) to be H.hkdf_derive("password", "salt", "info", 40)
```

## Behaviour and edge cases

- RFC 5869 test cases 1, 2, and 3 are covered, including empty salt and info.
- A `nothing` salt is treated as 32 zero bytes, and a `nothing` info value as
  empty info.
- An output length of `0` returns an empty byte list.
- The maximum output length is `255 * HashLen`, or `8160` bytes for SHA-256.
  Larger lengths are refused with a runtime error.
- Negative, fractional, text, and `nothing` lengths are refused with a runtime
  error.
- An empty pseudorandom key is refused with a runtime error, even when the
  requested output length is `0`. Per RFC 5869 section 2.3, `hkdf_expand`
  also requires the PRK to be at least `HashLen` (32 bytes for SHA-256);
  shorter keys are refused.
- SHA-256, HKDF extract, HKDF expand, and one-shot derive share one
  compression-block work budget of `32,768` blocks. It counts actual message
  compression blocks plus final padding blocks, and includes HMAC key and PRK
  normalization hashes for keys longer than 64 bytes. A large `info` combined
  with a large output length, a large salt plus large ikm, or an oversized PRK
  therefore cannot amplify CPU work unbounded; rejections happen before any
  compression work for the rejected operation.
- Non-finite numbers (`NaN`, `+Infinity`, `-Infinity`) are guarded explicitly
  in numeric validation helpers and cannot enter byte or length validation;
  Redblue's arithmetic rejects them before they reach the package.
- Validation order for `hkdf_derive` and its `hkdf_sha256` alias is
  deterministic: `ikm`, then `salt`, then `info`, then output length. The
  first invalid argument is always the one reported.
- Maximum-length output (`8160` bytes) is accepted with non-empty info, and
  block-counter boundaries at `253` blocks (`8096` and `8097` bytes) are
  covered independently.
- Byte lists must contain whole numbers in `0` to `255`; invalid text/list
  inputs are refused with a runtime error.
- Each salt, ikm, info, and PRK field is capped at 1,048,576 bytes. Over-limit
  text and list inputs are refused before hashing instead of exhausting the
  interpreter step budget; text is checked against its UTF-8 byte length.
- Local SHA-256 is checked against NIST/FIPS 180-4 vectors, including empty,
  one-block, and multi-block messages, plus padding boundaries at 55/56,
  63/64/65, and 119/120/128 bytes.
- Streaming SHA-256 updates are equivalent to one-shot digests across
  multi-block chunk splits, including single-byte and irregular chunk sizes.
- Malformed streaming state fields are rejected with package-prefixed errors
  without evaluating numeric operations on booleans or other non-numeric
  values; a validated 63-byte remainder crosses the 64-byte block boundary
  exactly, and states created by `sha256_init` remain independent of updates
  derived from them.
- SHA-256 accumulated input length is capped at `2,097,152` bytes, and state
  lengths up to `2^50` bytes (`2^53` bits, the largest exactly representable
  bit length) are encoded in the 64-bit big-endian length field; larger or
  inconsistent forged states are rejected before `*8` overflow or compression.
  The exported `sha256_update` and `sha256_digest` paths enforce both the input
  byte cap and an aggregate work budget of `32,768` compression blocks shared
  with the HKDF entry points.
- Long-length encoding checks forge states at `2^20`, `2^21`, `2^29`, and
  `2^50` bytes so the upper 32 bits of the bit length are exercised.
- Text inputs are preflighted in bounded chunks against their UTF-8 byte
  length, so oversized multi-byte text is rejected before the full encoding is
  materialized. Malformed text containing lone surrogates or other invalid
  Unicode scalar values is rejected with a package-prefixed runtime error
  before conversion.
- HMAC inner and outer pad-block states are precomputed once per HMAC key and
  reused across HKDF expansion blocks; SHA-256 compression uses bit-sliced
  arithmetic operations and exact integer reductions rather than the built-in
  `hash.sha256` primitive or secret-indexed lookup tables.
- Successful calls never mutate the caller's byte lists.
- Every byte value from `0` to `255` is accepted in salt, ikm, and info.
- Salts longer than the 64-byte HMAC block size are hashed first, as required by
  HMAC.
- Salt, pseudorandom-key, and input-keying-material lengths around the 64-byte
  HMAC block boundary (63, 64, 65, and larger) are covered explicitly.
- Info lengths around the 64-byte SHA-256 block boundary (63, 64, 65, 127, 128,
  129) are covered explicitly, including multi-block info.
- Outputs are deterministic and prefix-stable: expanding to a shorter length
  returns the exact prefix of a longer expansion with the same PRK and info.
- Text and byte-list inputs are interchangeable for salt, ikm, info, and PRK;
  text is always processed as its UTF-8 bytes.
- Stress cases cover a 1024-byte ikm with a 128-byte salt, 64-byte info, and
  512-byte output; multi-block ikm, salt, and info with 1024- and 4080-byte
  outputs; repeated deterministic derivations with independent reference
  hashes; and a 2048-byte ASCII text input.
- All arithmetic is pure Redblue. SHA-256, HMAC, HKDF extraction, and HKDF
  expansion all use the local byte-level SHA-256 implementation and exact
  integer arithmetic because Redblue has no bitwise operators.

## Side-channel and secret-lifecycle guarantees

- The SHA-256/HMAC/HKDF core uses no secret-indexed lookup tables. The former
  byte/nibble XOR, AND, Ch, Maj, and sigma tables have been removed; the
  compression function extracts words into bit lists with fixed arithmetic and
  evaluates Ch, Maj, and the four sigma functions with fixed arithmetic
  expressions. There are no secret-dependent memory indexes or secret-dependent
  branches in compression, message expansion, padding, or round processing.
- Control flow depends only on public lengths and fixed algorithm constants:
  SHA-256 always executes 64 schedule expansions and 64 rounds per block, HMAC
  XORs exactly 64 key-pad bytes, and padding counts depend only on the message
  byte length. The public round constants `_sx_k` and public power-of-two
  constants are indexed only by public round/rotation numbers.
- Validation errors, caps, and work-budget checks run before or around fixed
  work and never inspect secret bytes to choose a control-flow path. Text
  conversion preflights chunks by public code-point/byte counts.
- Secret lifecycle: keys, messages, states, and derived byte lists are ordinary
  Redblue values. The package does not log, persist, cache across calls, or
  mutate caller inputs; prepared HMAC pad states and bit-sliced temporaries are
  local to a call and become unreachable when it returns. Because Redblue has
  managed immutable/immutable-by-convention values, the package cannot promise
  zeroization of intermediate buffers or of caller-owned lists; callers in a
  memory-disclosure threat model should discard secrets promptly and rely on
  interpreter/OS memory protections.
- The guarantees are algorithmic and package-level. The patterned-vector
  tests check output equivalence only; they do not measure timing, branch
  behavior, cache access, or any other side channel, and do not establish a
  constant-time guarantee. The implementation does not make the Redblue
  interpreter, allocator, garbage collector, or underlying math library
  formally constant-time; performance timing that reveals only public input
  lengths or public work-budget outcomes is outside the secret bit-level
  scope.

## Testing

Run the full nominal, edge-case, malformed-input, and stress suite from the
package directory:

```sh
rb test tests/crypto_hkdf_test.rb
rb test tests/crypto_hkdf_slice3_spec_test.rbl
rb test tests/crypto_hkdf_slice3_malformed_test.rbl
rb test tests/crypto_hkdf_slice3_stress_test.rbl
rb test tests/crypto_hkdf_slice3_boundary_test.rbl
rb test tests/crypto_hkdf_slice3_edge_test.rbl
rb test tests/crypto_hkdf_slice3_additional_test.rbl
rb test tests/crypto_hkdf_slice3_hardening_test.rbl
rb test tests/crypto_hkdf_slice3_requeue_test.rbl
rb test tests/crypto_hkdf_slice3_requeue2_test.rbl
rb test tests/crypto_hkdf_slice3_requeue3_test.rbl
rb test tests/crypto_hkdf_slice3_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice3_nist_sha256_test.rbl
rb test tests/crypto_hkdf_slice3_final_edges_test.rbl
rb test tests/crypto_hkdf_slice3_requeue4_test.rbl
rb test tests/crypto_hkdf_slice3_patterned_vector_hardening_test.rbl
```

The suite covers RFC 5869 test cases 1, 2, and 3 end to end, block-boundary
inputs, maximum output length, prefix stability, every-byte and text/list
equivalence, input immutability, and runtime errors for malformed salt, ikm,
info, PRK, and output-length arguments. The Slice 3 files add independent
cross-checks, boundary sweeps, malformed-type coverage, bounded stress, and
edge cases for zero-length validation, whole-number float lengths at the
maximum, control-character text, zero-filled salts, block-sized text PRKs,
non-ASCII text at the HMAC key boundary, zero-length validation of oversized
key material, and size-limit error ordering in the derive/alias paths. The NIST
file adds local SHA-256 vectors, padding-boundary and streaming-update checks,
forged-state length bounds, size/work caps, and malformed Unicode rejection;
the review-hardening file covers the PRK minimum, the unified compression-block
work budget (including HMAC key/PRK normalization), runtime rejection of NaN
and infinity, reachable finite-range guards, UTF-8 text limits, and the
streaming export surface. The patterned-vector hardening file compares patterned
SHA-256 blocks, all-ones padding boundaries, streaming chunk splits, and
patterned HKDF/HMAC-key vectors against independent reference constants; these
are functional checks, not timing measurements or a constant-time guarantee.
