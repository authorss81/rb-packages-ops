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
  `scrypt_params_validate`, `scrypt_salsa20_8`, `scrypt_blockmix`,
  `scrypt_romix`, `scrypt_equal_bytes`, `scrypt_verify`, `scrypt_encode_phc`,
  `scrypt_decode_phc`, `scrypt_verify_phc`, `scrypt_recommended_params`,
  `scrypt_base64_encode`, and `scrypt_base64_decode`.
- Passwords and salts accept UTF-8 text or whole-number byte lists. Caller
  lists are copied and never mutated. Text limit checks report character-count
  pre-checks and UTF-8 byte-limit rejections consistently.
- Validation rejects malformed values before allocation with typed
  `error_code`/`kind` results: `bad_input`, `bad_type`, `bad_parameter`,
  `n_too_small`, `n_not_power_of_two`, `n_overflow`, `r_too_small`,
  `p_too_small`, `output_too_short`, `size_overflow`, `memory_limit`,
  `parallelism_limit`, `work_limit`, `output_overflow`, and
  `weak_parameters`.
- SHA-256 and PBKDF2 use the runtime's `hash.sha256` builtin for the hash
  primitive; Salsa20/8, BlockMix, ROMix, byte/word conversion, and all
  memory-hard mixing are implemented in pure Redblue.
- Bounds: `N * r * 128 <= 4 MiB` (`v_words <= 1,048,576`),
  `p * r * 128 <= 16 MiB`, password and salt inputs `<= 1,024` bytes each,
  and output `<= 32,768` bytes. The output ceiling is derived from the final
  PBKDF2 byte-work budget: the derived salt is at least `p * r * 128 >= 128`
  bytes and `(p * r * 128) * ceil(dk_len / 32) <= 131,072`, so
  `ceil(dk_len / 32) <= 1,024` and `dk_len <= 32,768`; larger outputs return
  `output_overflow` before allocation or hashing.
- Mixing work uses an explicit interpreter-operation cost model instead of a
  bare `N * r * p` heuristic: one `N * r * p` work unit expands to `4 * N * r
  * p` Salsa20/8 calls, 32 quarter-rounds per Salsa20/8 call, and 16 estimated
  interpreter operations per quarter-round. The mixing budget is 524,288
  modeled operations (equivalent to 256 work units and measured at roughly
  10 seconds on the reference host), and `scrypt_params_validate` reports
  `work_factor`, `salsa_calls`, `quarter_rounds`, and `mixing_ops`. A real
  derivation at the maximum accepted work factor and a BlockMix at the
  maximum accepted parameter `r=128` are covered by regression tests.
- PBKDF2 budgets: first PBKDF2 byte work
  `salt_bytes * (4 * p * r) <= 131,072`, final derived-salt byte work
  `(p * r * 128) * ceil(output_length / 32) <= 131,072`, and PBKDF2 byte work
  `salt_bytes * ceil(output_length / 32) * iterations <= 131,072` alongside
  the corresponding block/iteration cap. `scrypt_params_validate` accepts an
  optional `salt_len`; omitting it budgets the 1,024-byte maximum salt so
  validated parameters always derive with any valid salt.
- PHC limits are derived from the output and input ceilings: the maximum
  unpadded base64 hash field is 43,691 characters, the salt field is capped at
  1,366 characters, parameter fields at 64 characters, the complete encoded
  string at 45,131 characters, minimum decoded salt is 4 bytes, and minimum
  decoded hash is 16 bytes. `scrypt_decode_phc` validates field lengths and
  parameter budgets before decoding either base64 field.
- Base64 helpers use `push`-based chunks for encoding and byte-indexed
  `push`-based decoding with strict standard alphabet and canonical trailing
  bit validation. No per-character quadratic text slicing is used for input
  scanning. Import-reachable internal base64 helpers share the 32,768-byte /
  43,691-character ceilings so direct helper calls cannot decode or encode
  multi-megabyte inputs.
- Import-reachable CPU/work ceilings are explicit: `_s2_split_bounded` accepts
  at most five fields, and PBKDF2 accepts at most 1,024 output blocks (32 KiB)
  and 1,024 block-iterations per call, rejecting oversized helper requests
  before entering HMAC, XOR, or splitting loops. `scrypt_encode_phc` checks
  `output_length` with `_s2_is_finite_number` before `math.floor` and the PHC
  minimum-hash precheck; non-finite expressions raise catchable core errors,
  and huge finite values reject through the typed parameter path.
- `scrypt_equal_bytes` rejects non-lists, empty inputs, non-byte elements, and
  length mismatches with `no`; equal-length byte comparisons use fixed-count
  integer arithmetic without early exit on byte values.
- XOR mixing uses fixed-count integer arithmetic rather than secret-indexed
  lookup tables; remaining interpreter/ROMix timing considerations are
  documented in the package README.
- `scrypt_kdf_result` propagates typed derivation failures raised by `_s2_fail`
  only when the caught message matches the exact tokenized signature produced
  by the most recent `_s2_fail` call, and consumes that trusted state once.
  Arbitrary runtime errors containing `crypto_scrypt: <kind>:` markers are
  structurally masked as `internal_error` with a fixed detail string. The
  outer catch also returns that fixed detail instead of exposing raw
  interpreter messages.

## Tests

`tests/crypto_scrypt_test.rbl` has 21 tests,
`tests/crypto_scrypt_edge_test.rbl` has 16 tests, and
`tests/crypto_scrypt_hardening_test.rbl` has 45 tests covering:

- RFC 7914 vector 1 and its 32-byte prefix;
- empty passwords, empty salts, and non-empty salts;
- multiple `N`, `r`, `p`, and output lengths, including `r=2`, `r=4`, `p=2`,
  and `p=3`, checked against independent Python `hashlib.scrypt` vectors;
- byte-list passwords and salts, including arbitrary binary values;
- typed validation success fields and typed failure codes;
- excessive-parameter rejection before allocation, mixing cost model fields,
  real derivation at the accepted 256-work mixing ceiling and rejection one
  step above, real BlockMix at `r=128` and rejection at `r=129`, and the
  max-output 32,768-byte derivation versus 32,769-byte rejection;
- catchable `scrypt_kdf` failures, `scrypt_kdf_result` error records,
  stateless token-authenticated error-provenance masking, and UTF-8
  character/byte limit reporting;
- multi-character separator split boundaries and non-ASCII/NUL/astral/
  combining UTF-8 handling in PHC and base64 helpers;
- numeric finiteness and huge finite/overflow rejection across public and
  internal helpers, including non-finite PHC encode expressions, oversized
  split field limits, internal base64 input ceilings, and PBKDF2 block and
  block-iteration boundary rejection before loops;
- push-based base64 encoder/decoder round-trips, malformed input rejection,
  and boundary sizes;
- PHC encode/decode/verify round-trips, canonical base64 rules, derived PHC
  length limits, and pre-decode parameter/separator validation;
- direct Salsa20/8, BlockMix, and ROMix word/byte vectors;
- invalid byte data and invalid primitive shapes;
- caller input immutability and empty-input `scrypt_equal_bytes` rejection.

## Verification

- `rb test packages/crypto_scrypt/tests/crypto_scrypt_test.rbl`: 21/21
  passing.
- `rb test packages/crypto_scrypt/tests/crypto_scrypt_hardening_test.rbl`:
  all hardening tests passing (including token-scoped error provenance,
  real work/BlockMix ceiling derivation, multi-character separator splitting,
  UTF-8/NUL PHC and base64 boundaries, and numeric finiteness guards).
- `bash ops-core/verify.sh crypto_scrypt target-repo` from the ops workspace
  root: exit 0, `[PASS] Package 'crypto_scrypt' passed delta verification`.
- `rb lint packages/crypto_scrypt/src/crypto_scrypt.rbl` and the test files:
  exit 0 (the `_s2_error_token` parameter shadows the module default name and
  triggers only an informational shadow warning).

## Core limitation

`[BLOCKED_BY_CORE]` RFC 7914 vector 2 (`password` / `NaCl`,
`N=1024, r=8, p=16`, 64-byte output) cannot complete under Redblue v0.16.1's
default 32,000,000-step budget. The same limit applies to smaller large
parameters: `N=1024, r=8, p=1` needs roughly 126 seconds and about 75 million
interpreter steps on this host, so the full vector would need roughly 1.2
billion steps. This is the fixed VM step-budget limitation recorded as OOS-002
in the upstream orchestration findings ledger, compounded by Redblue lacking
cheap bitwise operations. The package accepts these parameters within the
mixing budget; callers that need heavy parameters must raise
`REDBLUE_MAX_STEPS` and allow the corresponding runtime. The default test
suite deliberately stays inside the normal budget.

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
