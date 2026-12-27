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
their 64-character/128-character hex text forms. Text inputs for seeds, keys,
signatures, and secrets are strictly hex of the exact required length; raw
ASCII text is never silently reinterpreted as byte material. `message` accepts
text or a byte list up to 1,048,576 bytes; oversized messages are rejected
before materialization. Arguments are positional and are never auto-swapped.
Numeric validation rejects non-finite values (NaN/±Infinity), fractions, and
out-of-range values explicitly rather than relying on vacuous comparisons.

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

- Signing validates and caps the untrusted message before any secret-dependent
  hash, key derivation, or scalar multiplication. Text messages are encoded in
  bounded code-point chunks (16384 characters) while accumulating the UTF-8
  byte count, so astral/multi-byte text can never split a character and cannot
  amplify memory beyond the 1 MiB cap plus one bounded chunk before rejection.
- Verification materializes and validates the full message (including UTF-8
  byte length for text, not just code-point count) before any key/signature
  parsing, canonical/S<L/decode/small-order short-circuit, or scalar
  multiplication. Well-typed malformed curve points/signatures return `no`
  without throwing, but type, length, byte-range, record-shape, and
  oversized-message contract violations always raise typed errors first. Full
  verification costs one fixed-base multiplication (`[S]B`), one windowed
  multiplication (`[k](-A)`), and one fixed-`[L]` subgroup multiplication for
  `A`; the separate `R` subgroup multiplication is omitted because the equation
  and `A`'s main-subgroup membership imply `R` lies in the same subgroup.
- Timing / side-channel scope: secret-scalar signing paths avoid obvious
  secret-dependent branches (fixed-iteration hex scanning, fixed-window scalar
  multiplication, masked table selection, fixed-shape branchless field
  addition/subtraction/negation and scalar reduction); public and namespace
  entry points validate types, lengths, limbs, and UTF-8 byte caps up front.
  This package does NOT make a formal constant-time guarantee: it runs in a
  high-level interpreter and uses arithmetic/table masks whose timing can vary
  with operands under different runtimes, JITs, or hardware. Callers that
  require a strict side-channel boundary must isolate it in a separate process
  or use a vetted constant-time implementation.
- `hash.sha512` currently returns hex text in the runtime; the package
  explicitly imports `hash` locally inside `_ce_sha512_bytes` (so caller-scope
  shadowing cannot redirect it) and validates the digest with a
  fixed-iteration hex-character mask before decoding, rejecting malformed
  runtime output with the documented error shape.
- Declarative `export` lists the five public functions. The Redblue runtime
  does not enforce module privacy by name, so `_ce_*` helpers remain reachable;
  the most dangerous helpers are hardened at their own entry points (bounded
  `_ce_zeroes`/slice allocation, validated limb/byte/point decoders, validated
  limb comparison), while `_ce_*_raw` arithmetic remains internal and is not a
  supported API. Tests include an export-boundary smoke test of the public
  surface and direct malformed-input checks on reachable helpers. The `_ce_f_*`
  wrappers additionally require canonical field elements below `p`,
  `_ce_point_*` wrappers require canonical coordinates and a non-zero `Z`, and
  `_ce_scalarmult*` wrappers require canonical scalars below `L` with no bits
  at or above bit 255, rather than silently truncating. Public limb subtraction
  wrappers reject underflow (`left < right`) instead of wrapping, and
  `_ce_limbs_to_bytes` rejects sizes that would silently drop non-zero high
  bytes. `ed25519_keypair_from_seed` returns independent list copies for every
  record field, so `secret_key`/`private_key` never alias each other or the
  caller's seed.

Field and scalar arithmetic use exact base-2^24 limbs, so every intermediate
product stays below 2^53 and no native big-integer or FFI support is required.

## Attribution

Algorithm per RFC 8032. Design and formulas reference SUPERCOP ref10 (public
domain), Go `crypto/ed25519` (BSD-3-Clause), libsodium (ISC), and
curve25519-dalek (BSD-3-Clause). The implementation is original pure Redblue.
