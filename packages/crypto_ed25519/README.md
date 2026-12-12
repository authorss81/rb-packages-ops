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
record. `message` accepts text or a byte list up to 1,048,576 bytes.

Strict verification rejects:

- non-canonical `S` values (`S >= L`)
- non-canonical or undecodable point encodings
- small-order public keys, `R` points, and verification results
- length or type errors for seeds, public keys, signatures, and messages

Field and scalar arithmetic use exact base-2^24 limbs, so every intermediate
product stays below 2^53 and no native big-integer or FFI support is required.

## Attribution

Algorithm per RFC 8032. Design and formulas reference SUPERCOP ref10 (public
domain), Go `crypto/ed25519` (BSD-3-Clause), libsodium (ISC), and
curve25519-dalek (BSD-3-Clause). The implementation is original pure Redblue.
