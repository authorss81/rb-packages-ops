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
whole-number byte values from `0` to `255`. Empty passwords are valid when the
salt is valid, and empty salts are accepted for compatibility with RFC 7914
vector 1. Caller-provided lists are not mutated.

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
"<message>", bytes: [], key: []}` for invalid parameters or byte data.

## Parameter validation

### `scrypt_params_validate(N, r, p, dk_len)`

Validates parameters without deriving a key. On success it returns a record
with `ok`, `valid`, `n`, `N`, `r`, `p`, `dk_len`, `dklen`, `output_length`,
`block_bytes`, `block_size`, `memory_bytes`, `memory_size`, `b_bytes`, and
`work_bytes`.

On failure it returns `ok: no`, `valid: no`, and a typed `error_code`/`kind`:

- `bad_parameter` for non-numeric, fractional, or otherwise malformed values;
- `n_too_small` when `N < 2`;
- `n_not_power_of_two` when `N` is not a power of two;
- `n_overflow` when `N` exceeds the supported 32-bit range;
- `r_too_small`, `p_too_small`, or `output_too_short` for non-positive sizes;
- `size_overflow` when `r` or `p` would make size arithmetic unsafe;
- `memory_limit` when `N * r * 128` exceeds the memory ceiling;
- `parallelism_limit` when `p * r * 128` exceeds the input buffer ceiling;
- `output_overflow` when `dk_len` exceeds the output ceiling.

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
`V` array is allocated.

## Bounds

Pure Redblue lists make large memory-hard buffers expensive, so the package
rejects configurations above 16 MiB for `N * r * 128` and above 16 MiB for
`p * r * 128`. Derived output is limited to 1 MiB per call. These limits are
checked before allocation so oversized requests return typed errors rather than
attempting an unsafe allocation.

Redblue v0.16.1 also enforces a fixed 32,000,000-step interpreter budget.
Configurations that pass validation can still exceed that work budget: RFC
7914's large `N=1024, r=8, p=16` vector needs a higher
`REDBLUE_MAX_STEPS` and several minutes even on a fast host. The default test
suite therefore uses RFC 7914 vector 1 plus smaller independent vectors that
exercise the same PBKDF2, Salsa20/8, BlockMix, ROMix, and multi-lane paths
without exhausting the interpreter budget.

## Test vectors

The test suite covers:

- RFC 7914 vector 1 with `N=16`, `r=1`, `p=1`, and 64-byte output;
- the prefix property for a 32-byte output with the same RFC parameters;
- empty passwords with the non-empty salt `"salt"`;
- multiple `N`, `r`, `p`, and output-length combinations checked against
  independent reference results;
- power-of-two rejection, type errors, zero and negative sizes, overflow
  guards, memory and output ceilings, and catchable failure paths;
- direct Salsa20/8, BlockMix, and ROMix vectors;
- caller input immutability.

Run the suite with:

```sh
rb test packages/crypto_scrypt/tests/
```
