# crypto_x25519

RFC 7748 X25519 key agreement written in pure Redblue. The package performs
X25519 scalar multiplication with scalar clamping, Montgomery-ladder
evaluation, canonical reduction modulo `2^255 - 19`, RFC masking of the peer
u-coordinate, and rejection of all-zero low-order shared secrets. It uses only
Redblue integers and lists, with no FFI, native extensions, external processes,
or big-number placeholders.

## Install and import

The package publishes its module from `src/crypto_x25519.rbl`, which is also
the entry point used by `rb test` and `rb run` from the package directory.

```redblue
import crypto_x25519 to X
```

All key, scalar, and coordinate arguments accept a list of 32 whole numbers
from `0` to `255`, 64-character hexadecimal text, or 32 ASCII bytes of text.
Ambiguous encodings must be made explicit with `{hex: "..."}`, `{text: "..."}`
(the text is UTF-8 encoded and must be exactly 32 bytes), or `{bytes: [...]}`.
In particular, a 32-character text value whose characters all look
hexadecimal is rejected as ambiguous instead of being silently treated as raw
bytes; use `{text: "..."}` for those bytes or `{hex: "..."}` for a 64-character
hex key. Inputs are length-checked before any copying or full conversion.
Results are always 32-byte lists, so they can be passed directly to
`hex.encode`.

## Required API

### `x25519_clamp_scalar(scalar)`

Clears the low three bits of the first byte, clears the most significant bit of
the last byte, and sets the second-most-significant bit of the last byte, as
required by RFC 7748. Clamping is idempotent.

```redblue
expect hex.encode(X.x25519_clamp_scalar(hex.decode("a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4"))) to be "a046e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449a44"
```

### `x25519_base(scalar)`

Clamps `scalar` and multiplies the Curve25519 base point `u = 9`, returning the
32-byte public key.

```redblue
set alice_private to hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a")
expect hex.encode(X.x25519_base(alice_private)) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
```

### `x25519(scalar, peer_public_key)`

Clamps `scalar`, masks the most significant bit of the peer u-coordinate,
reduces non-canonical coordinates modulo `2^255 - 19`, and returns the 32-byte
shared secret. A low-order peer key produces an all-zero result, which is
reported as a catchable `crypto_x25519:` error instead of being returned.

```redblue
set bob_public to hex.decode("de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f")
expect hex.encode(X.x25519(alice_private, bob_public)) to be "4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742"
```

### `x25519_keypair(seed)`

Returns a record with `private_key`, `secret_key`, and `seed` (the raw 32-byte
input), `scalar`, `clamped_scalar`, and `private_key_clamped` (the clamped
scalar), plus `public_key` and `public` (the Curve25519 public key). Each field
is an independent copy. When `seed` is omitted, 32 bytes are derived via
SHA-256 from operating-system CSPRNG bytes read by `uuid_generate`. The live
path collects three canonical, distinct UUID v4 values (366 bits of host OS
CSPRNG entropy from `/dev/urandom` / `getrandom`) and hashes their lowercase
hex with SHA-256; malformed, missing, extra, non-v4, or repeated UUIDs fail
closed. The `_x_secure_random_from` and `_x_secure_random_bytes_from` seams
accept the same three-UUID list for deterministic and failure-injection tests,
without bypassing validation. A supplied seed must be exactly 32 bytes and is
stored unmodified; clamping is applied when the key is used and is also
exposed in `scalar`.

```redblue
set keypair to X.x25519_keypair(hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"))
expect hex.encode(keypair.public_key) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
expect keypair.private_key to be keypair.seed
```

### `x25519_is_all_zero(value)`

Returns `yes` when `value` is an exactly 32-byte list, text, or 64-character
hexadecimal text whose bytes are all zero, and `no` otherwise. A 32-character
hex-looking string is ambiguous (raw 32-byte text versus a 16-byte hex form) and
is therefore reported as `no` rather than being guessed. Shorter or longer
containers are rejected without scanning. Explicit `{hex:...}`, `{text:...}`,
and `{bytes:...}` records are intentionally not unwrapped by this predicate and
return `no`; pass the record's contained list or text directly. This is the
check used before a shared secret is returned.

```redblue
expect X.x25519_is_all_zero(hex.decode("0000000000000000000000000000000000000000000000000000000000000000")) to be yes
expect X.x25519_is_all_zero([0, 0, 0]) to be no
```

## Behavior and errors

- Scalars and peer coordinates must be exactly 32 bytes; malformed lengths,
  fractional or out-of-range byte values, and unsupported argument types raise
  catchable `crypto_x25519:` errors.
- The most significant bit of the peer u-coordinate is ignored per RFC 7748;
  non-canonical coordinates are reduced modulo `2^255 - 19` before use.
- All-zero shared secrets from low-order or invalid peer keys are rejected with
  a catchable error.
- Scalar clamping is applied inside `x25519` and `x25519_base`, and is
  idempotent when applied explicitly.
- Field arithmetic uses 11 base-`2^24` limbs. All products stay exact in
  Redblue numeric arithmetic. Carry normalization is fixed-width: a validated
  N-limb coefficient list always yields exactly N + 2 bounded limbs, with a
  fixed number of carry rounds and fail-closed overflow instead of a
  magnitude-dependent continuation loop. Scalar and product reductions use
  fixed round schedules and fixed intermediate widths (13 -> 12 limbs for
  scalar products; 23 -> 13 -> 12 limbs for 21-coefficient products) before a
  fixed 12-limb fold feeds a fixed 11-limb conditional subtraction, so no
  carry/reduction loop count or limb-list shape depends on secret coefficient
  magnitudes. Every reachable limb helper validates its input shape and integer
  bounds, returns whole limbs in `[0, _x_base)`, and fails closed instead of
  indexing, truncating, or accepting coefficients above the exactness bound
  `(2^24 - 1) * 2^29` (including `_x_scale_limbs`/`_x_mul_scalar`, which
  additionally reject scale factors above `2^29`). The Montgomery ladder uses
  fixed 255 iterations and arithmetic conditional swaps rather than branching
  on scalar bits. Direct compatibility wrappers `_x_fold_255` and
  `_x_cond_sub_p` still accept either 11 or 12 limb input shapes; that branch is
  on the explicit caller-provided container width, while the scalar
  multiplication path always passes fixed widths. What remains
  interpreter-dependent: Redblue makes no formal constant-time guarantee and
  the interpreter does not promise data-independent execution timing, so fixed
  loop counts and fixed list widths reduce algorithmic leakage but do not prove
  timing invariance of the interpreter itself.
- `x25519_is_all_zero` accepts exactly 32 bytes (or a 64-character hexadecimal
  string) and returns `no` for short, oversized, malformed containers, and
  explicit `{hex:...}`/`{text:...}`/`{bytes:...}` records without scanning
  them. Scalar multiplication uses a fail-closed internal companion instead, so
  a malformed ladder result is rejected exactly like a low-order all-zero
  shared secret.
- Secret alias equality uses a fixed-length, branchless accumulator comparison;
  keypair records are rejected unless all aliases agree and the public key
  matches the Curve25519 base-point multiplication of the clamped scalar.
  Record arguments are resolved once per call, so validation adds at most one
  base-point ladder before the requested operation.
- The CSPRNG seam accepts exactly three canonical v4 UUIDs, rejects
  case-insensitive duplicates, and hashes lowercase canonical hex. Host
  `uuid_generate()` values are validated before use, malformed or duplicate
  host samples are retried a bounded four times, and failure fails closed.
  Keypair construction from raw bytes is exposed as `_x_keypair_from_raw` for
  deterministic tests; it and `_x_keypair_record_parts` are documented
  internal seams because Redblue has no module privacy modifier.
- Only the five public functions are exported; implementation constants are
  module-level immutable `constant` values.

## Attribution

The behavior follows RFC 7748. API shapes and edge-case handling are modeled on
Go `x/crypto/curve25519` (BSD-3-Clause), libsodium `crypto_scalarmult` (ISC),
Monocypher (BSD-2-Clause/CC0), and the Rust `curve25519-dalek` x25519 module
(BSD-3-Clause). The implementation is original pure Redblue.
