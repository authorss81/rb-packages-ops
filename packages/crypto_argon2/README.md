# crypto_argon2

Argon2d, Argon2i, and Argon2id password hashing written in pure Redblue.

The implementation follows RFC 9106 and the public Argon2 reference
implementation for block filling, indexing, compression, and PHC encoding. It
uses only Redblue integer arithmetic and list/text primitives. 64-bit words are
represented as pairs of 32-bit limbs so every intermediate value stays inside
Redblue's exact integer range.

## Install and import

The package publishes its module from `src/crypto_argon2.rbl`;
`modules/crypto_argon2.rbl` is the import path used by `rb test` and `rb run`
from the package directory.

```redblue
import crypto_argon2 to A
```

Passwords, salts, secrets, and associated data may be text, which is converted
with UTF-8, or lists of whole-number byte values from `0` to `255`.

## API

### `argon2_hash(password, salt, type, m_cost, t_cost, parallelism, hash_length, secret, associated_data, mode)`

Hashes `password` with the selected Argon2 type. `type` may be `"argon2d"`,
`"argon2i"`, `"argon2id"`, `"d"`, `"i"`, `"id"`, or `0`, `1`, `2`. The default
mode returns the PHC-encoded string. Pass `"raw"` (or boolean `yes`) to receive
the raw tag as a byte list, boolean `no` for the encoded string, or `"record"`
for a record containing `tag`, `hash`, `encoded`, `type`, `m_cost`, `t_cost`,
`parallelism`, `hash_length`, and `salt`.

```redblue
set encoded to A.argon2_hash("password", "saltsalt", "argon2id", 32, 3, 1, 32)
set tag to A.argon2_hash("password", "saltsalt", "argon2id", 32, 3, 1, 32, nothing, nothing, "raw")
```

### `argon2id_hash`, `argon2i_hash`, `argon2d_hash`

Convenience wrappers with the same cost, output-length, secret, associated-data,
and mode arguments but a fixed Argon2 type.

```redblue
set encoded to A.argon2id_hash("password", "saltsalt", 32, 3, 1, 32)
```

### `argon2_hash_raw`, `argon2id_hash_raw`, `argon2i_hash_raw`, `argon2d_hash_raw`

Return the raw tag as a list of bytes from `0` to `255`.

### `argon2_verify(password, encoded, secret, associated_data, max_m_cost, max_t_cost)`

Recomputes the tag from a PHC-encoded hash and compares it with the encoded tag
in constant time. Returns `yes` when the password matches and `no` for a wrong
password or any malformed or invalid encoded hash. It never panics on malformed
input. The optional `max_m_cost` and `max_t_cost` arguments bound the
verification work before hashing; they default to the package limits of 4096 KiB
and 64 iterations, and values above those limits are rejected.

```redblue
expect A.argon2_verify("password", encoded) to be yes
expect A.argon2_verify("passwore", encoded) to be no
```

### `argon2_params_validate(m_cost, t_cost, parallelism, salt, hash_length, secret, associated_data)`

Validates parameters without hashing. On success it returns a record with
`ok: yes`, the normalised costs, `memory_blocks`, `lane_length`,
`segment_length`, and the salt bytes. On failure it returns `ok: no` and a
typed `error_code` such as `memory_too_little`, `time_too_small`,
`lanes_too_few`, `salt_required`, `salt_too_short`, `output_too_short`,
`output_too_long`, `memory_limit`, or `bad_type`.

```redblue
set params to A.argon2_params_validate(32, 3, 4, "saltsalt", 32)
expect params.ok to be yes
expect params.memory_blocks to be 32

set bad to A.argon2_params_validate(32, 0, 1, "saltsalt", 32)
expect bad.error_code to be "time_too_small"
```

### `argon2_decode(encoded)` and `argon2_encode(type, m_cost, t_cost, parallelism, salt, tag)`

Decode a PHC string to a record with `type`, `version`, `m_cost`, `t_cost`,
`parallelism`, `salt`, and `tag`, or encode a tag into a PHC string. Decoding
rejects malformed fields, unsupported versions, impossible base64, invalid
costs, short salts, and short or oversized tags with catchable package errors.

## Behaviour and edge cases

- Memory cost must be at least 8 KiB, provide at least 8 KiB per lane, and
  partition into at least two blocks per segment.
- Time cost must be between 1 and 64; parallelism must be between 1 and
  16777215; hash output must be between 16 and 4096 bytes. Salts must be between
  8 and 1024 bytes, and encoded PHC inputs are limited to 16384 characters.
  Historical PHC strings with 4-15 byte tags can still be decoded for
  inspection, but hashing and encoding reject them and verification refuses
  them so the package cannot mint hashes its own verifier rejects.
- Hashing, decoding, and verification enforce a combined work budget of
  `m_cost * t_cost <= 4096` in addition to the individual ceilings, so values
  such as `m=4096,t=64` are rejected with `work_limit` before any allocation.
  A second bounded budget accounts for per-lane H'1024 block setup (64 work
  units per lane for the two BLAKE2b-long derivations) and H0 input hashing
  (password/salt/secret/associated-data bytes), so extreme parallelism such as
  `m=4096,t=1,p=512` and maximum-size optional inputs are rejected before
  allocation rather than exceeding the pure-Redblue step budget.
  Caller-supplied verification ceilings are applied exactly; values above the
  package ceilings are rejected (returning `no` from `argon2_verify`) rather
  than silently clamped. Verification also enforces minimum floors (8 KiB
  memory, 1 iteration, and a 16-byte tag) so stored PHC hashes cannot be
  downgraded to short cheap tags.
- Rejected hash/decode/validation paths raise catchable runtime failures via a
  host-independent empty-list indexing abort, so assertions cannot be disabled
  to bypass validation.
- The pure-Redblue implementation caps memory at 4096 KiB. Larger requests are
  rejected with `memory_limit` before any memory is allocated. Values beyond
  2^32-1 and side lengths that would overflow block indices are rejected with
  typed errors before hashing.
- PHC base64 fields use canonical unpadded encoding with zero discarded trailing
  bits, so each byte sequence has exactly one accepted representation. PHC
  parsing is intentionally strict: parameters must appear in `m,t,p` order with
  canonical decimal digits, and padded or non-canonical base64 is rejected.
  Interoperability tests lock in rejection of reordered `t,m,p` or padded
  foreign PHC strings rather than silently accepting alternate encodings.
- Salts are required and must be at least 8 bytes. Empty passwords are accepted.
- Parameter validation rejects missing or undersized memory, excessive time or
  memory costs, zero iterations, invalid lanes, missing or overlong salts, short
  or oversized outputs, non-byte data, and memory sizes beyond the implementation
  budget before allocation.
- Verification uses a constant-time byte comparison and returns `no` instead of
  raising an error for malformed PHC strings, wrong versions, bad base64, or
  missing fields.
- The RFC 9106 Argon2id and Argon2d test vectors are covered, including secret
  and associated data, and the expected Argon2id PHC-encoded string. One-byte
  password changes, optional secret/associated-data binding, maximum
  parallelism overflow, output-length boundaries, and malformed PHC decoding
  are covered by regression tests.

## Attribution

RFC 9106 and the public Argon2 reference implementation (CC0-1.0 /
Apache-2.0). The PHC string format comes from the Password Hashing Competition
specification.
