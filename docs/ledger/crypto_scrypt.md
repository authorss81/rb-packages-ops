# crypto_scrypt — Delivery Ledger

Package: `packages/crypto_scrypt` (pkg-crypto-135)
Scope: pure Redblue scrypt password-based key derivation following RFC 7914,
with PBKDF2-HMAC-SHA256, Salsa20/8, BlockMix, ROMix, typed parameter
validation, overflow guards, and a non-throwing result companion.

## Implementation

- `src/crypto_scrypt.rbl` is the canonical implementation. The
  `modules/crypto_scrypt.rbl` symlink mirrors it, and the repository-root
  `modules/crypto_scrypt.rbl` link supports `rb test` from the repository
  root.
- Public API: `scrypt_kdf`, `scrypt_derive`, `scrypt_kdf_result`,
  `scrypt_params_validate`, `scrypt_salsa20_8`, `scrypt_blockmix`, and
  `scrypt_romix`.
- Passwords and salts accept UTF-8 text or whole-number byte lists. Caller
  lists are copied and never mutated.
- Validation rejects malformed values before allocation with typed
  `error_code`/`kind` results: `bad_parameter`, `n_too_small`,
  `n_not_power_of_two`, `n_overflow`, `r_too_small`, `p_too_small`,
  `output_too_short`, `size_overflow`, `memory_limit`,
  `parallelism_limit`, `work_limit`, and `output_overflow`.
- SHA-256 and PBKDF2 use the runtime's `hash.sha256` builtin for the hash
  primitive; Salsa20/8, BlockMix, ROMix, byte/word conversion, and all
  memory-hard mixing are implemented in pure Redblue.
- Bounds: `N * r * 128 <= 16 MiB`, `p * r * 128 <= 16 MiB`,
  `N * r * p <= 65,536`, output `<= 1 MiB`, first PBKDF2 byte work
  `salt_bytes * (4 * p * r) <= 131,072`, final PBKDF2 byte work
  `(p * r * 128) * ceil(output_length / 32) <= 131,072`, and PBKDF2 byte work
  `salt_bytes * ceil(output_length / 32) * iterations <= 131,072` alongside
  the corresponding block/iteration cap. `scrypt_params_validate` accepts an
  optional `salt_len`; omitting it budgets the 1,024-byte maximum salt so
  validated parameters always derive with any valid salt.
- Composition regression tests cover max `p * r` with max output length,
  large derived salts with large outputs, and byte-XOR length/type mismatches.
- XOR mixing uses fixed-count integer arithmetic rather than secret-indexed
  lookup tables; remaining interpreter/ROMix timing considerations are
  documented in the package README.
- `scrypt_kdf` and `scrypt_kdf_result` share the `bad_input` taxonomy for
  malformed password and salt data; typed derivation failures raised internally
  are propagated by `scrypt_kdf_result` as their original `kind`/`error_code`
  (for example `work_limit`), with only unexpected failures reported as
  `internal_error`.

## Tests

`tests/crypto_scrypt_test.rbl` has 14 tests covering:

- RFC 7914 vector 1 and its 32-byte prefix;
- empty passwords, empty salts, and non-empty salts;
- multiple `N`, `r`, `p`, and output lengths, including `r=2`, `r=4`, `p=2`,
  and `p=3`, checked against independent Python `hashlib.scrypt` vectors;
- byte-list passwords and salts, including arbitrary binary values;
- typed validation success fields and typed failure codes;
- excessive-parameter rejection before allocation;
- catchable `scrypt_kdf` failures and `scrypt_kdf_result` error records;
- direct Salsa20/8, BlockMix, and ROMix word/byte vectors;
- invalid byte data and invalid primitive shapes;
- caller input immutability.

## Verification

- `rb test packages/crypto_scrypt/tests/crypto_scrypt_test.rbl`: 14/14
  passing.
- `bash ops-core/verify.sh crypto_scrypt target-repo` from the ops workspace
  root: exit 0, `[PASS] Package 'crypto_scrypt' passed delta verification`.
- `rb lint packages/crypto_scrypt/src/crypto_scrypt.rbl` and the test file:
  exit 0.

## Core limitation

`[BLOCKED_BY_CORE]` RFC 7914 vector 2 (`password` / `NaCl`,
`N=1024, r=8, p=16`, 64-byte output) cannot complete under Redblue v0.16.1's
default 32,000,000-step budget. The same limit applies to smaller large
parameters: `N=1024, r=8, p=1` needs roughly 126 seconds and about 75 million
interpreter steps on this host, so the full vector would need roughly 1.2
billion steps. This is the fixed VM step-budget limitation recorded as OOS-002
in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`, compounded by Redblue lacking cheap
bitwise operations. The package accepts these parameters; callers that need
them must raise `REDBLUE_MAX_STEPS` and allow the corresponding runtime. The
default test suite deliberately stays inside the normal budget.

Reproduction:

```sh
cd target-repo
printf 'import crypto_scrypt to S\nsay hex.encode(S.scrypt_kdf("password", "NaCl", 1024, 8, 1, 64))\n' > _scrypt_probe.rbl
REDBLUE_MAX_STEPS=32000000 rb _scrypt_probe.rbl
rm _scrypt_probe.rbl
```

## Attribution

RFC 7914 (scrypt), RFC 8018 (PBKDF2), FIPS PUB 180-4 (SHA-256), Colin
Percival's scrypt reference implementation (BSD-2-Clause), and Go
`x/crypto/scrypt` (BSD-3-Clause). This is an original pure-Redblue
implementation with no copied upstream source, FFI shims, subprocesses, or
runtime dependencies.
