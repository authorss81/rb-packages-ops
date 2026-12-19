# crypto_scrypt

scrypt password-based key derivation written in pure Redblue. The package
implements PBKDF2-HMAC-SHA256, the Salsa20/8 core, BlockMix, and ROMix as
specified by RFC 7914, with typed parameter validation before any large
allocation.

The algorithm follows RFC 7914 and the public scrypt reference
implementations: Colin Percival's scrypt (BSD-2-Clause) and Go
`x/crypto/scrypt` (BSD-3-Clause). PBKDF2 follows RFC 8018 and SHA-256 follows
FIPS PUB 180-4. There are no native extensions, FFI shims, subprocesses, or
external runtime dependencies.

## Install and import

```redblue
import crypto_scrypt to S
```

`packages/crypto_scrypt/modules/crypto_scrypt.rbl` mirrors
`src/crypto_scrypt.rbl` for package-local test runs, and the repository-root
`modules/crypto_scrypt.rbl` link supports `rb test` from the repository root.

## Data inputs

Passwords and salts accept either text, processed as UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Each password and salt is capped
at 1,024 bytes; larger inputs are rejected with `input_too_large` before any
derivation work. Empty passwords are valid when the salt is valid, and empty
salts are accepted for compatibility with RFC 7914 vector 1. Caller-provided
lists are not mutated. Malformed password and salt inputs use the same
`bad_input` taxonomy across both `scrypt_kdf` and `scrypt_kdf_result`.

## Key derivation

### `scrypt_kdf(password, salt, N, r, p, dk_len)`

Derives and returns a list of `dk_len` key bytes. `N` must be a power of two
greater than 1. `r`, `p`, and `dk_len` must be positive whole numbers. Invalid
parameters raise a catchable `crypto_scrypt:`-prefixed runtime error before any
memory-hard buffer is allocated.

```redblue
set key to S.scrypt_kdf("password", "NaCl", 1024, 8, 16, 64)
set hex_key to hex.encode(key)
```

### `scrypt_derive(...)`

Alias of `scrypt_kdf` with the same argument order.

### `scrypt_kdf_result(password, salt, N, r, p, dk_len)`

Non-throwing companion for callers that prefer explicit values. Returns
`{ok: yes, kind: "ok", error_code: "", detail: "", bytes: [...], key: [...]}`
on success, or `{ok: no, kind: "<error>", error_code: "<error>", detail:
"<message>", bytes: [], key: []}` for invalid parameters, budget rejections,
or malformed password/salt data. Password and salt inputs, including all
validation and conversion steps, are contained inside the non-throwing
wrapper; an unexpected failure anywhere in validation or the derivation itself
is reported distinctly as `kind: "internal_error"` with
`error_code: "internal_error"` instead of being mislabeled `bad_input`.

## Parameter validation

### `scrypt_params_validate(N, r, p, dk_len, salt_len?)`

Validates parameters without deriving a key. The optional `salt_len` lets callers budget the exact password-salt byte length for the first PBKDF2 call; when omitted it defaults conservatively to the 1,024-byte maximum salt length so every `ok: yes` validation result derives with any valid salt. Invalid `salt_len` values return `bad_parameter` or `input_too_large`. On success it returns a record
with `ok`, `valid`, `weak`, `n`, `N`, `r`, `p`, `dk_len`, `dklen`,
`output_length`, `salt_length`, `salt_assumed`, `block_bytes`, `block_size`,
`memory_bytes`, `memory_size`, `v_words`, `b_bytes`, `work_bytes`,
`work_factor`, `salsa_calls`, `quarter_rounds`, and `mixing_ops`.

On failure it returns `ok: no`, `valid: no`, and a typed `error_code`/`kind`:

- `bad_parameter` for non-numeric, fractional, or otherwise malformed values;
- `n_too_small` when `N < 2`;
- `n_not_power_of_two` when `N` is not a power of two;
- `n_overflow` when `N` exceeds the supported 32-bit range;
- `r_too_small`, `p_too_small`, or `output_too_short` for non-positive sizes;
- `size_overflow` when `r` or `p` would make size arithmetic unsafe;
- `memory_limit` when `N * r * 128` exceeds the memory ceiling;
- `parallelism_limit` when `p * r * 128` exceeds the input buffer ceiling;
- `work_limit` when the modeled mixing cost (`4 * N * r * p` Salsa calls,
  32 quarter-rounds per call, and 16 interpreter operations per quarter-round),
  the first PBKDF2 output blocks, the salt length times first PBKDF2 blocks,
  the final derived-salt byte work, or the final PBKDF2 work exceeds budget;
- `output_overflow` when `dk_len` exceeds the 32,768-byte output ceiling;
- `weak_parameters` when an explicit `min_work_factor` rejects `N*r*p`.

An optional sixth argument `min_work_factor` rejects weak parameter sets with
`weak_parameters`; the helper `scrypt_recommended_params()` returns a profile
with `N=256, r=1, p=1, dk_len=32` and `min_work_factor=256`, the strongest
profile inside the mixing budget. Successful
result records also carry a `weak` flag so callers can detect low-work
parameters without passing a guard.

```redblue
set profile to S.scrypt_recommended_params()
set checked to S.scrypt_params_validate(profile.N, profile.r, profile.p, profile.dk_len, nothing, profile.min_work_factor)
expect checked.weak to be no
```

```redblue
set good to S.scrypt_params_validate(1024, 8, 16, 64)
expect good.ok to be yes

set bad to S.scrypt_params_validate(3, 1, 1, 16)
expect bad.error_code to be "n_not_power_of_two"
```

## Mixing primitives

### `scrypt_salsa20_8(input)`

Runs the Salsa20/8 core. `input` may be 16 unsigned 32-bit words or 64 bytes;
the result uses the same representation as the input.

### `scrypt_blockmix(input, r)`

Runs BlockMix over `2*r` 64-byte blocks. `input` may be `128*r` bytes or `32*r`
32-bit words; the result uses the same representation as the input.

### `scrypt_romix(input, N, r)`

Runs ROMix with `N` iterations and `r` blocks per iteration. `input` may be
`128*r` bytes or `32*r` 32-bit words; the result uses the same representation
as the input. The memory-size and power-of-two checks are applied before the
`V` array is allocated. Both mixing helpers report `bad_type` for non-lists or
invalid element types at the expected length, and `bad_length` for lists whose
length does not match `128*r` bytes or `32*r` words.

## Verification and PHC strings

### `scrypt_equal_bytes(left, right)`

Compares two valid, equal-length, non-empty byte lists without early exit on
the byte values and returns `yes` when they match, otherwise `no`. Type
errors, empty inputs, non-byte elements, and length mismatches return `no`
through separate branches, so the constant-flow comparison applies only to
fixed-length byte lists, not across differing lengths or invalid types.

### `scrypt_verify(password, salt, N, r, p, expected, min_work_factor?)`

Derives a key with `expected`'s length and compares it with `scrypt_equal_bytes`.
Returns `yes` or `no`. Non-list, empty, oversized (above the 32,768-byte
output ceiling), non-byte, invalid-parameter, or weak-parameter inputs return `no`,
matching `scrypt_verify_phc` so verification never throws on rejected
parameters.

### `scrypt_encode_phc(password, salt, N, r, p, dk_len, min_work_factor?)`

Returns a PHC-style `$scrypt$ln=...,r=...,p=...$<salt>$<hash>` string using
unpadded standard base64 for the salt and derived key.

### `scrypt_decode_phc(value)`

Parses a PHC scrypt string into a record with `ok`, `n`, `N`, `ln`, `r`, `p`,
`dk_len`, `salt`, and `hash`. Only the canonical ordered `ln=...,r=...,p=...`
form with unsigned decimal values without leading zeros is accepted. Parameter
ranges, decoded size estimates, and PBKDF2 work budgets are validated from the
field lengths before either base64 field is decoded, and malformed `$`/`,`
fields are rejected with bounded scans. PHC strings are capped at 45,131
characters (derived from the 1,366-character salt field, 43,691-character
unpadded base64 hash field, 64-character parameter field, and fixed syntax),
salt starts at 4 decoded bytes, and hashes start at 16 decoded bytes. Malformed
or oversized strings return `ok: no` with `bad_format`, `bad_type`,
`input_too_large`, `n_overflow`, `output_too_short`, or `output_overflow`.

### `scrypt_base64_encode(data)` and `scrypt_base64_decode(value)`

Encode text or a byte list as unpadded standard base64, and decode unpadded
standard base64 back to bytes. The encoder accumulates `push`ed characters
into bounded chunks before joining, and the decoder scans UTF-8 bytes and
`push`es decoded output bytes with strict alphabet and canonical trailing-bit
checks. Non-text or non-canonical input raises a catchable
`crypto_scrypt:`-prefixed failure.

### `scrypt_verify_phc(password, value, min_work_factor?)`

Decodes a PHC scrypt string and verifies `password` against its stored hash in
constant time via `scrypt_equal_bytes`. Returns `yes` or `no`; malformed or
rejected strings return `no`.

## Bounds

Pure Redblue lists make large memory-hard buffers expensive, so the package
rejects configurations above 4 MiB for `N * r * 128` (recalibrated for
boxed-list `V` allocation, capping `v_words` at 1,048,576 words) and above
16 MiB for `p * r * 128`. Mixing work is bounded with an explicit operation
cost model rather than a bare `N * r * p` count: one `N * r * p` work unit
expands to `4 * N * r * p` Salsa20/8 calls (`2 * N` BlockMix calls per lane,
`2 * r` Salsa calls per BlockMix, and `p` lanes), each Salsa20/8 call performs
32 quarter-rounds, and each quarter-round is estimated at 16 interpreter
operations. The mixing budget is 524,288 modeled operations, equivalent to
256 work units (about 10 seconds on the reference host for a real
derivation), and `scrypt_params_validate` reports the resulting `work_factor`,
`salsa_calls`, `quarter_rounds`, and `mixing_ops` fields. The internal
`scrypt_blockmix` ceiling matches the modeled budget at `r <= 128`.

The final PBKDF2 budget requires
`(p * r * 128) * ceil(output_length / 32) <= 131,072`. Since `p * r >= 1`
makes the derived salt at least 128 bytes, the real public output ceiling is
`ceil(output_length / 32) <= 1,024`, or 32,768 bytes; larger `dk_len` values
are rejected with `output_overflow` before allocation or hashing. Password
and salt inputs are each limited to 1,024 bytes. The first PBKDF2 byte-work
budget requires `salt_bytes * (4 * p * r) <= 131,072`, and PBKDF2 itself
requires both `iterations * ceil(output_length / 32) <= 131,072` and
`salt_bytes * ceil(output_length / 32) * iterations <= 131,072`. These caps
apply to caller-provided password and salt inputs; the internal PBKDF2 call
that consumes the derived mixed salt is separately bounded by the internal
byte ceiling, so valid combinations with `p * r * 128 > 1024` still derive
correctly when the byte-work budget permits. These limits are checked before
allocation or key stretching so oversized requests return typed errors rather
than attempting an unsafe allocation or burning through the interpreter step
budget. PBKDF2 derives the HMAC inner and outer pads once per call rather than
rehashing the key on every block and iteration, and internal
PBKDF2/derivation/mixing helpers validate their own parameters before looping.
In particular, `N=1024, r=8, p=16` and `N=131072, r=1, p=1` are rejected with
`work_limit`, and the default suite uses RFC 7914 vector 1 plus smaller
independent vectors that exercise the same PBKDF2, Salsa20/8, BlockMix, ROMix,
and multi-lane paths inside the normal budget.

## Side-channel notes

The XOR/AND mixing helpers use fixed-count integer arithmetic and do not index
secret-derived values into precomputed lookup tables; the earlier
secret-indexed byte-XOR cache has been removed. This package still makes no
hard constant-time guarantee: it runs on a general-purpose Redblue interpreter,
ROMix inherently performs secret-indexed table accesses into its `V` array, and
interpreter-level timing may vary with inputs. Treat it as a portable pure
Redblue KDF rather than a side-channel-hardened implementation for an
adversary that can measure fine-grained cache or interpreter timing.

## Test vectors

The test suite covers:

- RFC 7914 vector 1 with `N=16`, `r=1`, `p=1`, and 64-byte output;
- the prefix property for a 32-byte output with the same RFC parameters;
- valid derivations whose derived mixed salt exceeds 1,024 bytes
  (`N=16, r=2, p=5`);
- the UTF-8 byte-length cap for multi-byte input whose code-point count is
  below 1,024 but encoded byte length is above 1,024;
- empty passwords with the non-empty salt `"salt"`;
- multiple `N`, `r`, `p`, and output-length combinations checked against
  independent reference results;
- multi-byte UTF-8, non-BMP, embedded-NUL, and high-byte password/salt inputs;
- word-list and byte-list primitive inputs for BlockMix and ROMix;
- work-factor budget rejection, explicit mixing cost model fields and boundary,
  real derivation at the accepted maximum work factor, real BlockMix at the
  maximum accepted `r=128`, one-above rejection, memory cap recalibration,
  minimum-work guard, PHC encode/decode/verify round-trips, and
  constant-time equality checks including empty-input rejection;
- the real 32,768-byte output ceiling with successful maximum-output
  derivation and typed rejection at 32,769 bytes;
- stateless per-call token-authenticated error provenance masking forged or
  replayed `crypto_scrypt:` markers, nested/shadowed-token calls, and UTF-8
  character/byte limit reporting across PHC, base64, and split helpers;
- multi-character separator splitting, non-ASCII/astral/combining/NUL inputs,
  and finite/overflow numeric validation across public and internal helpers;
- push-based base64 encoder/decoder round-trips at chunk and maximum-output
  boundaries with malformed alphabet/length/trailing-bit rejection;
- power-of-two rejection, type errors, zero and negative sizes, overflow
  guards, memory and output ceilings, and catchable failure paths;
- direct Salsa20/8, BlockMix, and ROMix vectors, maximum-word equivalence,
  minimum-N ROMix, and malformed public-helper edge cases;
- per-function edge cases for fractional/zero parameters, short PHC encode
  inputs, PHC field tampering with trailing/leading separators, canonical
  unpadded base64 boundaries, and the recommended-profile one-above guard;
- caller input immutability.

Run the suite with:

```sh
rb test packages/crypto_scrypt/tests/
```
