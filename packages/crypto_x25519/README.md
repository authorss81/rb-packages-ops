# crypto_x25519

RFC 7748 X25519 key agreement written in pure Redblue. The package performs
X25519 scalar multiplication with scalar clamping, Montgomery-ladder
evaluation, canonical reduction modulo `2^255 - 19`, RFC masking of the peer
u-coordinate, and rejection of all-zero low-order shared secrets. It uses only
Redblue integers and lists, with no FFI, native extensions, external processes,
or big-number placeholders.

## Install and import

The package publishes its module from `src/crypto_x25519.rbl`;
`modules/crypto_x25519.rbl` is the import path used by `rb test` and `rb run`
from the package directory.

```redblue
import crypto_x25519 to X
```

All key, scalar, and coordinate arguments accept either a list of 32 whole
numbers from `0` to `255`, 32 bytes of text, or a 64-character hexadecimal
text. Results are always 32-byte lists, so they can be passed directly to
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
scalar), plus `public_key` and `public` (the Curve25519 public key). When
`seed` is omitted, 32 bytes are generated from Redblue's random source. A
supplied seed must be exactly 32 bytes and is stored unmodified; clamping is
applied when the key is used and is also exposed in `scalar`.

```redblue
set keypair to X.x25519_keypair(hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"))
expect hex.encode(keypair.public_key) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
expect keypair.private_key to be keypair.seed
```

### `x25519_is_all_zero(value)`

Returns `yes` when `value` is a non-empty list, text, or hexadecimal text whose
bytes are all zero, and `no` otherwise. This is the check used before a shared
secret is returned.

```redblue
expect X.x25519_is_all_zero([0, 0, 0]) to be yes
expect X.x25519_is_all_zero([0, 1, 0]) to be no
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
  Redblue numeric arithmetic, and the Montgomery ladder uses arithmetic
  conditional swaps rather than branching on scalar bits.

## Attribution

The behavior follows RFC 7748. API shapes and edge-case handling are modeled on
Go `x/crypto/curve25519` (BSD-3-Clause), libsodium `crypto_scalarmult` (ISC),
Monocypher (BSD-2-Clause/CC0), and the Rust `curve25519-dalek` x25519 module
(BSD-3-Clause). The implementation is original pure Redblue.
