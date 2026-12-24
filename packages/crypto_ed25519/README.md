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
- Verification rejects cheap message type/size contract violations first
  (type plus list-length or text code-point cap), then performs bounded
  structural key/signature checks before touching the potentially 1 MiB
  message, so malformed credentials cannot force full message encoding or
  allocation. Structurally valid credentials then trigger full message
  validation (including UTF-8 byte length and byte ranges) before any
  cryptographic short-circuit or scalar multiplication. Well-typed malformed
  curve points/signatures return `no` without throwing, but type, length,
  byte-range, record-shape, and oversized-message contract violations raise
  typed errors. Full verification costs one fixed-base multiplication (`[S]B`),
  one windowed multiplication (`[k](-A)`), and one fixed-`[L]` subgroup
  multiplication for `A`; the separate `R` subgroup multiplication is omitted
  because the equation and `A`'s main-subgroup membership imply `R` lies in
  the same subgroup.
- Timing / side-channel scope and production isolation contract: signing uses
  branchless arithmetic-mask byte validation for secret/key material,
  fixed-iteration hex scanning, fixed-window scalar multiplication, masked
  table selection, fixed-shape branchless field arithmetic and scalar
  reduction, and validates/encodes the untrusted message before any
  secret-dependent hash or scalar work. This package does NOT provide a formal
  constant-time guarantee in the Redblue interpreter: interpreter dispatch,
  allocation, GC, numeric operators, division/floor/ceil masks, and runtime
  `hash.sha512` may still exhibit operand- or platform-dependent timing. The
  signing APIs are therefore supported for production secret keys ONLY when
  invoked inside an external process-isolation boundary or replaced by a
  vetted constant-time backend; do not expose `ed25519_sign` as a direct
  co-resident timing oracle on untrusted shared hosts.
- `hash.sha512` currently returns hex text in the runtime; the package
  explicitly imports `hash` locally inside `_ce_sha512_bytes_validated` (so
  caller-scope shadowing cannot redirect it) and validates the digest with a
  fixed-iteration hex-character mask before decoding, rejecting malformed
  runtime output with the documented error shape. Internal callers that have
  already validated up to 1 MiB of message bytes pass an unforgeable
  module-private capability to avoid a redundant full scan; direct calls
  without that capability always receive full byte-range validation.
- Declarative `export` lists the five public functions. Redblue v0.37.0 does
  not enforce module privacy by name, so top-level `_ce_*` helpers are reachable
  through the host module namespace; they are formally treated as a
  defensively validated, unsupported-extension surface for all future changes.
  Every directly reachable helper validates types, lengths, limb/byte ranges,
  and allocation bounds at its own entry point, and tests include direct
  malformed-input checks across the helper surface. The `_ce_f_*` wrappers
  additionally require canonical field elements below `p`, standalone
  `_ce_field_from_bytes*` wrappers reject non-canonical 32-byte encodings
  (value >= p or bit 255 set) instead of silently masking them, while point
  decoding still consumes bit 255 as the RFC 8032 x-sign bit. The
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
