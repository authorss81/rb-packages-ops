# crypto_ed25519

Pure-Redblue Ed25519 signatures (RFC 8032): deterministic key generation,
deterministic signing, and strict verification.

## API

- `ed25519_keypair_from_seed(seed)` -> record `{seed, public_key, secret_key, private_key, expanded_secret_key}`
- `ed25519_public_key(seed)` -> 32-byte public key
- `ed25519_sign(secret, message)` -> 64-byte signature
- `ed25519_verify(public_key, message, signature)` -> bool
- `ed25519_verify_strict(public_key, message, signature)` -> bool

`seed` is exactly 32 bytes (byte list or 64-character hex text). `secret` may
be a 32-byte seed, a 64-byte private key (seed || public key), or a keypair
record `{seed: ...}`. For 64-byte private keys (list or 128-character hex), the
trailing 32-byte public key is validated against the seed and mismatched or
corrupted tails are rejected. `public_key` and `signature` may be byte lists or
their 64-character/128-character hex text forms. `message` accepts text or a
byte list up to 1,048,576 bytes; oversized messages are rejected before
materialization. Arguments are positional and are never auto-swapped.

Verification (both `ed25519_verify` and `ed25519_verify_strict`; the latter is
a compatibility alias with identical strict semantics) rejects:

- non-canonical `S` values (`S >= L`)
- non-canonical or undecodable point encodings
- small-order public keys, `R` points, and verification results
- public keys and `R` points with any torsion component, i.e. points not in
  the prime-order main subgroup (`[L]A != identity` or `[L]R != identity`)
- length, type, non-integer, record-shape, or oversized-message errors for
  seeds, public keys, signatures, messages, and secret keys

## Security notes

- Signing and scalar multiplication run in the Redblue interpreter and use
  variable-time field/scalar arithmetic and branch-on-bit loops. This package
  does not claim constant-time execution and should not be used where
  interpreter timing side channels are in scope.
- Declarative `export` lists the five public functions, and low-level
  arithmetic helpers retain validated wrappers that reject malformed limbs,
  points, sizes, and counts before any indexed or repeated arithmetic. The
  `_ce_f_*` wrappers additionally require canonical field elements below `p`,
  `_ce_point_*` wrappers require canonical coordinates and a non-zero `Z`, and
  `_ce_scalarmult*` wrappers require canonical scalars below `L` with no bits
  at or above bit 255, rather than silently truncating.

Field and scalar arithmetic use exact base-2^24 limbs, so every intermediate
product stays below 2^53 and no native big-integer or FFI support is required.

## Attribution

Algorithm per RFC 8032. Design and formulas reference SUPERCOP ref10 (public
domain), Go `crypto/ed25519` (BSD-3-Clause), libsodium (ISC), and
curve25519-dalek (BSD-3-Clause). The implementation is original pure Redblue.
