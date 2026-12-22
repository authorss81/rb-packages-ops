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
with UTF-8, or lists of whole-number byte values from `0` to `255`. Integral
float costs such as `8.0`, `1.0`, or `64.0` are normalized to integer values
before validation, PHC formatting, and arithmetic.

## API

### `argon2_hash(password, salt, type, m_cost, t_cost, parallelism, hash_length, secret, associated_data, mode)`

Hashes `password` with the selected Argon2 type. `type` may be `"argon2d"`,
`"argon2i"`, `"argon2id"`, `"d"`, `"i"`, `"id"`, or `0`, `1`, `2`. Omitted or
`nothing` cost, parallelism, and hash-length arguments use pure-VM calibrated
defaults: 32 KiB memory, 2 iterations, parallelism 1, and a 32-byte hash. The default
mode returns the PHC-encoded string. Pass `"raw"` (or boolean `yes`) to receive
the raw tag as a byte list, boolean `no` for the encoded string, or `"record"`
for a record containing `tag`, `hash`, `encoded`, `type`, `m_cost`, `t_cost`,
`parallelism`, `hash_length`, and `salt`.

```redblue
set encoded to A.argon2_hash("password", "saltsalt", "argon2id", 32, 2, 1, 32)
set tag to A.argon2_hash("password", "saltsalt", "argon2id", 32, 2, 1, 32, nothing, nothing, "raw")
```

### `argon2id_hash`, `argon2i_hash`, `argon2d_hash`

Convenience wrappers with the same cost, output-length, secret, associated-data,
and mode arguments but a fixed Argon2 type.

```redblue
set encoded to A.argon2id_hash("password", "saltsalt", 32, 2, 1, 32)
```

### `argon2_hash_raw`, `argon2id_hash_raw`, `argon2i_hash_raw`, `argon2d_hash_raw`

Return the raw tag as a list of bytes from `0` to `255`.

### `argon2_verify(password, encoded, secret, associated_data, max_m_cost, max_t_cost, min_m_cost, min_t_cost, min_tag_length, expected_type)`

Recomputes the tag from a PHC-encoded hash and compares it with the encoded tag
using a fixed-budget comparison loop with a length-mismatch flag and a small
XOR accumulator (Redblue VM timing is not a hardware constant-time guarantee).
It returns `yes` when the password matches and `no` for a wrong
password or any malformed, weak, or invalid encoded hash. It never raises on
malformed input. An optional `expected_type` pins the accepted PHC variant
(`"argon2id"`, `"argon2i"`, `"argon2d"`, or their numeric equivalents) so a
stored hash cannot be downgraded to a different variant; invalid pin values
return `no`.

By default, verification enforces calibrated pure-VM minimums of 32 KiB
memory, 2 iterations, and a 16-byte tag, and rejects stored hashes downgraded
below those floors. Callers with legacy or interoperability requirements can
opt in to lower floors by passing explicit `min_m_cost`, `min_t_cost`, and
`min_tag_length` values. Optional `max_m_cost` and `max_t_cost` ceilings default
to the package limits of 64 KiB and 12 iterations. Floors and ceilings are
applied exactly; non-integral or out-of-range values are rejected with `no`
rather than silently clamped, and integral floats are normalized.

```redblue
expect A.argon2_verify("password", encoded) to be yes
expect A.argon2_verify("passwore", encoded) to be no
// Legacy/low-cost opt-in for an explicit 8 KiB, 1-iteration test hash:
expect A.argon2_verify("password", encoded, nothing, nothing, nothing, nothing, 8, 1) to be yes
```

### `argon2_verify_policy()`

Returns a record describing the verification and default hashing policy:
`ok`, `min_memory_kib` (32), `min_time_cost` (2), `min_tag_length` (16),
`max_memory_kib` (64), `max_time_cost` (12), `default_memory_kib` (32),
`default_time_cost` (2), `default_parallelism` (1), `default_hash_length` (32),
`max_work_units` (96), and `max_total_work_units` (20600).

### `argon2_params_validate(m_cost, t_cost, parallelism, salt, hash_length, secret, associated_data)`

Validates parameters without hashing. Omitted or `nothing` cost, parallelism,
and hash-length arguments use the modern defaults. Validation reserves the
worst-case legal input sizes (65536 bytes each for password, secret, and
associated data) in the total work budget, so every parameter set returned with
`ok: yes` is guaranteed hashable and verifiable for every accepted input length
under the calibrated cap. On success it returns a record with `ok: yes`, the
normalized costs, `memory_blocks`, `lane_length`, `segment_length`, and the
salt bytes. On failure it returns `ok: no` together
with structured `error_code` and `error` detail fields such as
`memory_too_little`, `time_too_small`, `lanes_too_few`, `salt_required`,
`salt_too_short`, `salt_too_long`, `output_too_short`, `output_too_long`,
`memory_limit`, `time_limit`, `work_limit`, `bad_type`, or `bad_parameter`.

```redblue
set params to A.argon2_params_validate(32, 2, 4, "saltsalt", 32)
expect params.ok to be yes
expect params.memory_blocks to be 32

set bad to A.argon2_params_validate(32, 0, 1, "saltsalt", 32)
expect bad.error_code to be "time_too_small"
```

### `argon2_decode(encoded)` and `argon2_encode(type, m_cost, t_cost, parallelism, salt, tag)`

Decode a PHC string to a record with `type`, `version`, `m_cost`, `t_cost`,
`parallelism`, `salt`, and `tag`, or encode a tag into a PHC string. Decoding
rejects malformed fields, unsupported versions, impossible base64, invalid
costs, short salts, and short or oversized tags with catchable package errors
whose runtime messages contain `crypto_argon2: <error_code>: <detail>`.

## Behaviour and edge cases

- Memory cost must be at least 8 KiB, provide at least 8 KiB per lane, and
  partition into at least two blocks per segment. The pure-VM default is
  32 KiB and the supported ceiling is 64 KiB; this is intentionally
  calibrated to the Redblue interpreter cost of allocating and copying
  256-limb blocks rather than native Argon2 throughput.
- Time cost must be between 1 and 12 (default 2); parallelism must be between
  1 and 16777215 nominally, with a hard package ceiling of 6 lanes (default 1);
  hash output must be between 16 and 4096 bytes (default 32). Salts must be between 8 and 1024 bytes, password, secret, and
  associated data are each limited to 65536 UTF-8 bytes, and encoded PHC
  inputs are limited to 16384 characters. Historical PHC strings with 4-15
  byte tags can still be decoded for inspection, but hashing and encoding
  reject them and verification refuses them, including when a caller passes a
  `min_tag_length` below 16 (which is rejected with `no`).
- Hashing, decoding, and validation enforce a combined memory-time fill budget
  of `m_cost * t_cost <= 96` in addition to the individual ceilings (the
  RFC 9106 32 KiB x 3-pass vector sits at this bound). A second total work
  budget limits actual VM allocation/copy, per-lane H'1024 setup, H0 input
  work, and H' output derivation:
  `m*t + 256*m + 650*parallelism + (ceil(H0_input_bytes/128)+1) +
  13*ceil(hash_length/32) <= 20600`, where `H0_input_bytes` is the password,
  salt, secret, and associated-data byte lengths plus fixed framing. Every API
  path (validate, encode, decode, hash, verify) charges the full output
  derivation term so a 4096-byte tag cannot amplify BLAKE2b work outside the
  budget. `argon2_params_validate` charges worst-case 65536-byte password,
  secret, and associated-data inputs up front; hashing and verification charge
  the actual supplied lengths (always within the reserved envelope). An
  `ok: yes` preflight therefore holds for every accepted input length, not just
  the exact short inputs used in a particular call.
  Extreme parallelism such as `m=32768,t=1,p=4096`, maximum-size optional
  inputs, or oversized H0 inputs are rejected before allocation rather than
  exceeding the pure-Redblue step budget. During block filling, lanes within
  one slice are gathered and the outer lane list is replaced once per slice
  rather than once per segment, keeping multi-lane bookkeeping linear in the
  lane count.
- Caller-supplied verification ceilings are applied exactly; values above the
  package ceilings are rejected (returning `no` from `argon2_verify`) rather
  than silently clamped. Verification enforces caller-configurable minimum
  floors whose defaults are calibrated to the same pure-VM budget: 32 KiB
  memory, 2 iterations, and a 16-byte tag, so stored PHC hashes cannot be
  silently downgraded to cheap parameters. Explicit floors allow legacy callers to opt
  in while still refusing non-integral or out-of-range values.
- Rejected hash/decode/validation/encode paths raise catchable runtime errors
  carrying a stable `error_code` and detail in the message prefix
  `crypto_argon2: <error_code>: <detail>`, with a fail-closed fallback so
  assertions cannot be disabled to bypass validation. Parameter validation
  returns the same structured codes and details in its result record without
  parsing exception text.
- The pure-Redblue implementation supports up to 64 KiB of memory with
  explicit `memory_limit` errors for larger requests. Values beyond 2^32-1 and
  side lengths that would overflow block indices are rejected with typed errors
  before hashing.
- PHC base64 fields use canonical unpadded encoding with zero discarded trailing
  bits, so each byte sequence has exactly one accepted representation. PHC
  parsing is intentionally strict: parameters must appear in `m,t,p` order with
  canonical decimal digits, and padded or non-canonical base64 is rejected.
  Interoperability tests lock in rejection of reordered `t,m,p` or padded
  foreign PHC strings rather than silently accepting alternate encodings.
- Salts are required and must be at least 8 bytes. Empty passwords are accepted,
  NUL bytes are supported in raw byte lists, and malformed UTF-8 byte lists are
  accepted as raw bytes with distinct bindings rather than being silently
  re-encoded.
- Parameter validation rejects missing or undersized memory, excessive time or
  memory costs, zero iterations, invalid lanes, missing or overlong salts, short
  or oversized outputs, non-byte data, non-finite numbers, fractional or
  non-integral costs, and work beyond the implementation budgets before
  allocation.
- Verification uses a constant-time byte comparison and returns `no` instead of
  raising an error for malformed PHC strings, wrong versions, bad base64,
  missing fields, weak tags, wrong secrets, or wrong associated data.
- The RFC 9106 Argon2id and Argon2d test vectors are covered, including secret
  and associated data, and the expected Argon2id PHC-encoded string. One-byte
  password changes, optional secret/associated-data binding, integral float
  cost normalization, configurable verification policy and explicit legacy
  opt-in, structured error codes and reasons, NUL and malformed UTF-8 inputs,
  interoperability rejection, maximum parallelism overflow, output-length
  boundaries, and malformed PHC decoding are covered by regression tests.

## Attribution

RFC 9106 and the public Argon2 reference implementation (CC0-1.0 /
Apache-2.0). The PHC string format comes from the Password Hashing Competition
specification.
