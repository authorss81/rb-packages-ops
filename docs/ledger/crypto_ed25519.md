# crypto_ed25519

## Status
Implemented and passing. The previous `[BLOCKED_BY_CORE]` note is superseded:
Ed25519 no longer depends on native arbitrary-precision integers. Field and
scalar arithmetic use exact base-2^24 limbs, chosen so every accumulated
product stays below 2^53.

## Delivered
- RFC 8032 key generation, deterministic signing, and verification.
- Required functions: `ed25519_keypair_from_seed`, `ed25519_public_key`,
  `ed25519_sign`, `ed25519_verify`, `ed25519_verify_strict`.
- Strict verification rejects non-canonical `S` (`S >= L`), undecodable or
  non-canonical point encodings, small-order public keys and `R` points, and
  malleable verification results.
- Canonical little-endian point encoding with sign bit, canonical scalar
  encoding of `S` modulo `L`, and an efficient field inversion / square-root
  addition chain.
- Empty messages, maximum-length messages (1,048,576 bytes), all-zero seeds,
  hex-text and byte-list inputs, and invalid seed/public-key/signature lengths
  with explicit errors.
- RFC 8032 test vectors 1, 2, and 3.

## Verification
`ops-core/verify.sh crypto_ed25519 target-repo` exits 0 across all package test
files, including the edge/failure suite in
`packages/crypto_ed25519/tests/crypto_ed25519_edge_test.rbl`.

## Attribution
RFC 8032; formulas and behavior modeled on SUPERCOP ref10 (public domain), Go
`crypto/ed25519` (BSD-3-Clause), libsodium (ISC), and curve25519-dalek
(BSD-3-Clause). Implementation is original pure Redblue.
