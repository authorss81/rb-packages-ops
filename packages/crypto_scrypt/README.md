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
salts are accepted only by the raw KDF and direct verification paths for
compatibility with RFC 7914 vector 1. Password-hash minting and parsing
enforce a 16-decoded-byte minimum salt/hash floor. Caller-provided lists are
not mutated, and ROMix defensively copies its initial word state before
storing it as `V[0]` so the V table never aliases caller input. Malformed
password and salt inputs use the same `bad_input` taxonomy across both
`scrypt_kdf` and `scrypt_kdf_result`.

## Key derivation

### `scrypt_kdf(password, salt, N, r, p, dk_len, min_work_factor?, limits?)`

Derives and returns a list of `dk_len` key bytes. `N` must be a power of two
greater than 1, `r` and `p` must be positive whole numbers, and RFC 7914's
bound `N < 2^(16*r)` is enforced. Invalid parameters raise a catchable
`crypto_scrypt:`-prefixed runtime error before any memory-hard buffer is
allocated.

```redblue
set key to S.scrypt_kdf("password", "salt", 16, 2, 5, 32)
set hex_key to hex.encode(key)
```

### `scrypt_derive(...)`

Alias of `scrypt_kdf` with the same argument order.

### `scrypt_kdf_result(password, salt, N, r, p, dk_len, min_work_factor?, legacy_token?, limits?)`

Non-throwing companion for callers that prefer explicit values. Returns
`{ok: yes, kind: "ok", error_code: "", detail: "", bytes: [...], key: [...]}`
on success, or `{ok: no, kind: "<error>", error_code: "<error>", detail:
"<message>", bytes: [], key: []}` for invalid parameters, budget rejections,
or malformed password/salt data. Unexpected failures are reported distinctly
as `kind: "internal_error"` instead of being mislabeled `bad_input`.

## Parameter validation

### `scrypt_params_validate(N, r, p, dk_len, salt_len?, min_work_factor?, limits?)`

Validates parameters without deriving a key. The optional `salt_len` budgets
the exact password-salt byte length for the first PBKDF2 call; when omitted it
defaults conservatively to the 1,024-byte maximum salt length. Invalid
`salt_len` values return `bad_parameter` or `input_too_large`. On success it
returns a record with `ok`, `valid`, `weak`, `n`, `N`, `r`, `p`, `dk_len`,
`dklen`, `output_length`, `salt_length`, `salt_assumed`, `block_bytes`,
`block_size`, `memory_bytes`, `memory_size`, `v_words`, `b_bytes`, `work_bytes`,
`work_factor`, `salsa_calls`, `quarter_rounds`, and `mixing_ops`.

On failure it returns `ok: no`, `valid: no`, and a typed
`error_code`/`kind`:

- `bad_parameter` for non-numeric, fractional, or otherwise malformed values;
- `n_too_small` when `N < 2`;
- `n_not_power_of_two` when `N` is not a power of two;
- `n_too_large` when RFC 7914's `N < 2^(16*r)` bound is violated;
- `n_overflow` when `N >= 2^32`;
- `r_too_small`, `p_too_small`, or `output_too_short` for non-positive sizes;
- `size_overflow` when `r` or `p` would make size arithmetic unsafe;
- `memory_limit` when row/allocation-node caps or the memory ceiling are
  exceeded;
- `work_limit` when the modeled mixing cost (`4 * N * r * p` Salsa calls, 32
  quarter-rounds per call, 16 interpreter operations per quarter-round), the
  PBKDF2 block budgets, or the derived-salt work exceeds budget;
- `output_overflow` when `dk_len` exceeds the 32,768-byte output ceiling;
- `weak_parameters` when a guard rejects a weak profile. Rejected results
  preserve the computed `work_factor`, `salsa_calls`, `quarter_rounds`, and
  `mixing_ops`, and `weak_parameters` rejections carry `weak: yes`.

### `scrypt_recommended_params()`

Returns the RFC-typical recommended production profile
`N=16384, r=8, p=1, dk_len=32` with `work_factor=131072`,
`min_work_factor=131072`, `memory_bytes=16777216`, and `v_words=4194304`.
Default PHC encode/decode/verification guards enforce the profile floor
`N >= 16384`, `r >= 8`, and `N*r*p >= 131072`; weaker profiles are rejected
fail-closed as `weak_parameters` unless the caller supplies an explicit
positive lower `min_work_factor` override for auditing. Profiles up to the
`N=16384, r=8, p=2` headroom profile (262,144 work units) are accepted by
validation and minting up to the documented ceilings. Successful result
records carry a `weak` flag indicating a profile below the recommended
production floor.

```redblue
set profile to S.scrypt_recommended_params()
set checked to S.scrypt_params_validate(profile.N, profile.r, profile.p, profile.dk_len, nothing, profile.min_work_factor)
expect checked.weak to be no
```

## Mixing primitives

### `scrypt_salsa20_8(input)`

Runs the Salsa20/8 core. `input` may be 16 unsigned 32-bit words or 64 bytes;
the result uses the same representation as the input.

### `scrypt_blockmix(input, r)`

Runs BlockMix over `2*r` 64-byte blocks. `input` may be `128*r` bytes or `32*r`
32-bit words; the result uses the same representation as the input. `r` is
capped at 128.

### `scrypt_romix(input, N, r)`

Runs ROMix with `N` iterations and `r` blocks per iteration. `input` may be
`128*r` bytes or `32*r` 32-bit words; the result uses the same representation
as the input. Memory-size, RFC `N < 2^(16*r)`, and power-of-two checks run
before the `V` array is allocated. Public ROMix calls enforce a per-call work
cap of `N*r <= 4096` work units; internal derivation bypasses this per-call
cap and is bounded by the derivation-wide envelope instead. Both mixing
helpers report `bad_type` for invalid inputs and `bad_length` for wrong list
lengths.

## Verification and PHC strings

### `scrypt_verification_contract()`

Returns a machine-readable verification contract:
`default_comparison: "fixed_iteration_best_effort"`,
`default_verification_fails_closed: no`,
`default_verification_available: yes`,
`insecure_opt_in_comparison: "fixed_iteration_best_effort"`,
`default_constant_time: no`, `timing_safe: no`, `side_channel_hardened: no`,
`security_context_verification_supported: no`,
`verify_in_security_context_allowed: no`,
`insecure_opt_in_required_for_authentication: no`,
`insecure_opt_in_available: yes`, `ct_api_available: yes`,
`ct_host_primitive_available: no`,
`ct_pure_redblue_contract_available: no`,
`ct_apis_fail_closed_without_host_constant_time_primitive: yes`,
`non_constant_time_comparator_api_available: yes`, `ct_api_failure_kind:
"constant_time_unavailable"`, `production_verification_available: no`,
`production_verification_scope: "none_without_external_constant_time_backend"`, and
`production_verification_requires_external_constant_time_backend: yes`. Its
`note` explicitly records that pure-Redblue verification is available for
audit/test use with full-length fixed-iteration comparison (`constant_time:
no`), that production verification is not available without an external
host-backed constant-time backend, that `scrypt_host_comparator_contract`
issues only an explicitly caller-trusted `pure_redblue_fixed_iteration`
record after finite behavioral probing (not an unforgeable capability), and
that hard timing guarantees require an external host-backed constant-time
primitive.

Default `scrypt_verify*` APIs validate inputs and caps, preserve typed
validation/cap errors, apply the absolute 16-work verifier floor in boolean
and status helpers (a below-floor affirmative match reports
`weak_parameters` instead of `ok`), and then perform full-length
fixed-iteration comparison
(`comparison: "fixed_iteration_best_effort"`, `constant_time: no`). The
legacy `*_insecure` companions remain as explicit aliases for the same
best-effort comparison. Explicit `*_with_comparator` APIs accept a contract
returned by `scrypt_host_comparator_contract(compare)`; they report
`comparison: "pure_redblue_comparator_contract"`, `constant_time: no`, and
`non_constant_time_opt_in: yes`, never claiming host constant-time attestation
or an unforgeable capability. All `*_ct` result and boolean APIs fail closed
as `constant_time_unavailable` unless a real host-attested `constant_time:
yes` comparator contract is available; pure-Redblue non-CT contracts can
never authenticate through a `*_ct` entry point. The contract record is an
explicit caller-trusted assertion: a caller-built record with matching fields
and a behaviorally probed callback is accepted as the caller statement that
the callback is trusted. Raw callbacks, unsupported kinds, non-callables,
malformed records, and callbacks failing the finite probe fail closed as
`constant_time_unavailable`. Affirmative callback results are additionally
cross-checked by the internal validated fixed-count fold, so a probe-evading
or forged affirmative callback cannot authenticate unequal bytes. The
finite probe cannot prove behavior for every length; callers must trust the
callback they supply. No pure-Redblue comparison can hide ROMix
data-dependent indexing or interpreter timing, so hard constant-time
guarantees require an external native implementation.

### `scrypt_equal_bytes(left, right)`

Performs full-length fixed-iteration byte equality: returns `yes` for equal
non-empty byte lists, `no` for unequal, empty, malformed, or out-of-range
inputs, and raises `input_too_large` above the 32,768-byte public ceiling.
This is a branchless fixed-count best-effort comparison in an interpreter,
not a hard constant-time guarantee. `scrypt_equal_bytes_best_effort(left,
right)` is the retained explicit alias with the same behavior.

`scrypt_host_comparator_contract(compare)` behaviorally probes `compare` and
issues an explicitly scoped contract record
(`kind: "pure_redblue_comparator_contract_v1"`,
`scope: "pure_redblue_fixed_iteration"`, `coverage: "full_length"`,
`max_bytes: 32768`, `host_attested: no`, `constant_time: no`,
`caller_trusted_assertion: yes`, `unforgeable_capability: no`,
`security_boundary: no`) for callbacks that pass finite sample equality
checks. Non-callables, non-boolean returns, always-true, first-byte/prefix/
truncating/skipping, cancelling, and raising callbacks fail closed with
`ok: no` and `kind: "constant_time_unavailable"`, but a callback that evades
the finite probe is a caller trust decision: the record is not an
unforgeable capability and does not claim to reject every forged record
with matching fields. Records of unsupported kinds, malformed records, and
records whose callbacks fail re-probing are rejected.
`scrypt_equal_bytes_with_comparator(left, right, comparator)` (and its
compatibility alias `scrypt_equal_bytes_with_comparator_unavailable`) uses
only a valid caller-trusted contract record, rejects raw callbacks, returns
`no` for malformed/unequal/empty operands, cross-checks affirmative callback
results against the internal validated equality fold, and still raises typed
errors for oversized inputs.

### `scrypt_verify(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Optional boolean wrapper over the default verification result. The default
performs portable full-length fixed-iteration comparison
(`constant_time: no`) and returns `yes` for a matching credential and `no`
for a mismatch or error. It enforces the 16-byte expected-digest floor,
rejects weak profiles below the default floor as `weak_parameters` (unless an
explicit positive lower `min_work_factor` is passed), and requires at least
16 work units for any positive boolean result. `scrypt_verify_insecure(...)`
is retained as a legacy alias for the same portable best-effort verification;
`*_ct` variants fail closed as `constant_time_unavailable` without a real
host-attested constant-time comparator; `*_with_comparator` variants expose
explicit non-constant-time comparator verification (`constant_time: no`,
`non_constant_time_opt_in: yes`).

### `scrypt_verify_result(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Typed companion that never throws. It validates expected bytes (16 to 32,768
bytes), password/salt data, parameters, RFC bounds, and verification caps,
then derives and compares. Result records expose `{ok, verified, match, weak,
kind, error_code, detail, error, work_factor, n, N, r, p, dk_len, comparison,
constant_time}`. Default and `*_insecure` results use
`comparison: "fixed_iteration_best_effort"`, `constant_time: no`, with
`kind: "ok"` for a match and `kind: "mismatch"` for a wrong password.
`*_with_comparator` results require a valid scoped comparator contract and use
`comparison: "pure_redblue_comparator_contract"`, `constant_time: no`, and
`non_constant_time_opt_in: yes`. All `*_ct` result APIs fail closed with
`kind: "constant_time_unavailable"` unless a host-attested `constant_time:
yes` contract exists. Weak or malformed
inputs retain typed rejection provenance. All `scrypt_verify_result*`
variants apply the documented verification ceilings: the default per-call
cap is `131072` work units (`scrypt_default_limits().max_verify_work`), the
hard ceiling is `262144`, and callers may tighten the cap with
`max_work_factor` or `limits.max_verify_work`.

### `scrypt_encode_phc(password, salt, N, r, p, dk_len, min_work_factor?, limits?)`

Returns a canonical PHC-style `$scrypt$ln=...,r=...,p=...$<salt>$<hash>`
string using unpadded standard base64. PHC salts and hashes must each contain
at least 16 decoded bytes. When `min_work_factor` is omitted, the RFC-typical
production floor is enforced, so weak profiles are rejected as
`weak_parameters` before derivation. A deliberately weak audit vector requires
an explicit positive override such as `min_work_factor=1`; explicit `0` is
rejected as `bad_parameter`.

### `scrypt_decode_phc(value, min_work_factor?, limits?)`

Parses a PHC scrypt string into `{ok, weak, n, N, ln, r, p, dk_len, salt,
hash, work_factor}`. Parameter pairs must appear in canonical `ln,r,p` order;
duplicate, unknown, reordered, leading-zero, or malformed fields are rejected.
Ranges, RFC `N < 2^(16*r)`, size estimates, and PBKDF2 budgets are validated
before base64 decoding. PHC strings are capped at 45,131 characters. Without
`min_work_factor`, weak profiles below the RFC-typical floor are rejected as
`weak_parameters` (preserving `weak: yes` and parsed parameter/cost
provenance); an explicit lower numeric guard allows auditing weak vectors.

### `scrypt_verify_phc_result(password, encoded, min_work_factor?, max_work_factor?, limits?)`

Decodes the PHC string and verifies the password. Preflight errors and
weak-profile guards are preserved; otherwise the default performs portable
full-length fixed-iteration comparison (`comparison:
"fixed_iteration_best_effort"`, `constant_time: no`). Explicit
`scrypt_verify_phc_result_insecure` is a retained alias for the same
best-effort comparison. Boolean and status companions (`scrypt_verify_phc`,
`scrypt_verify_phc_status`, `scrypt_verify_phc_strict` and their `*_insecure`
variants) expose the same typed outcome kinds (`ok`, `mismatch`,
`weak_parameters`, `work_limit`, `n_too_large`, `bad_format`,
`constant_time_unavailable`, etc.). `*_with_comparator` variants require a
valid scoped `scrypt_host_comparator_contract` and report `constant_time: no`
with `non_constant_time_opt_in: yes`; all `*_ct` variants fail closed as
`constant_time_unavailable` without a host-attested constant-time contract.
Typed PHC errors carry `reason_code`
alongside `kind`/`error_code`; mixing-op-budget rejections use
`reason_code: "mixing_op_budget"`.

### `scrypt_base64_encode(data)` and `scrypt_base64_decode(value)`

Encode text or a byte list as unpadded standard base64, and decode unpadded
standard base64 back to bytes. Empty encode input returns `""`; empty decode
input is rejected with `bad_length`. Non-text or non-canonical input raises a
catchable typed error with bounded character and byte limits.

## Bounds

Pure Redblue lists make large memory-hard buffers expensive, so validation
uses real allocation budgets: the default row cap is `N <= 131,072`, ROMix
`V` uses `N*r*32 <= 4,194,304` allocation nodes, and the B buffer uses
`p*r*32 <= 4,194,304` nodes. The modeled mixing budget is 536,870,912
operations (262,144 work units), which accepts `N=16384, r=8, p=1` (131,072
work units) and the explicit headroom profile `N=16384, r=8, p=2` (262,144
work units) while rejecting `N=16384, r=8, p=3`. The per-call BlockMix/ROMix
`r` ceiling is 128, and public ROMix additionally caps `N*r <= 4096`.

Verification defaults to `max_verify_work = 131072` (the RFC-typical profile)
with a hard ceiling of `262144`; `N*1024*128` element budgets bound
attacker-controlled PHC inputs before allocation. `scrypt_default_limits()`
returns `{max_rows: 131072, max_alloc_nodes: 4194304, max_mixing_ops:
536870912, max_verify_work: 131072, max_verify_elements: 4194304,
max_verify_b_elements: 4194304}`. The optional `limits` record accepted by
validation, derivation, PHC encode/decode, and verification APIs can only
tighten these compile-time ceilings. Limits validation inspects only the six
supported fields directly, rejecting oversized or unknown-field records in
bounded work without materializing `keys()`.

The final PBKDF2 budget requires
`(p * r * 128) * ceil(output_length / 32) <= 131,072`, making 32,768 bytes the
real public output ceiling (`output_overflow` beyond it). Password and salt
inputs are each limited to 1,024 bytes, and PBKDF2 block/byte-work budgets are
checked before allocation or hashing. All default security ceilings are
immutable module `constant` values. Import-reachable internal byte/word
helpers share the 4,194,304-element boxed-allocation budget and reject
over-budget allocations before constructing them.

## Side-channel and memory-zeroization notes

The XOR/AND mixing helpers use fixed-count integer arithmetic and do not index
secret-derived values into precomputed lookup tables. This package makes no
hard constant-time guarantee: it runs on a general-purpose Redblue
interpreter, ROMix accesses its `V` table at secret-derived indices, and
interpreter-level timing may vary with inputs. Default and `*_insecure`
verification use portable best-effort fixed-iteration comparison
(`constant_time: no`), while `*_with_comparator` APIs use a caller-trusted,
finitely probed pure-Redblue comparator contract that also reports
`constant_time: no` with `non_constant_time_opt_in: yes` and cross-checks
affirmative results with the internal validated fold; `*_ct` APIs fail closed
without a real host-attested constant-time backend. For
hard constant-time requirements, use an external native host-backed
implementation; production verification is not advertised as available
without one.

This package does not explicitly zeroize secret material: converted password
bytes, salts, derived keys, PBKDF2 intermediate pads, mixed lane buffers, and
the ROMix `V` array are ordinary Redblue lists or text values managed by the
interpreter and are not wiped after use. Callers with zeroization requirements
should isolate derivations in short-lived processes and avoid retaining or
logging secret material.

## Test vectors

The test suite covers:

- RFC 7914 vector 1 (`N=16, r=1, p=1`, 64-byte output) and independent
  `N=16, r=8, p=2` / `r=2` / `p=2` vectors in the mandatory gate;
- RFC-typical recommended-profile metadata (`N=16384, r=8, p=1`), default
  encode/decode/verify rejection of weak profiles, and explicit weak audit
  overrides with preserved `weak: yes` provenance;
- the RFC 7914 `N < 2^(16*r)` boundary across validation, verification, and
  PHC decode (`N=32768, r=1` accepted; `N=65536, r=1` rejected as
  `n_too_large`);
- default authentication verification using portable full-length
  `fixed_iteration_best_effort` comparison (`constant_time: no`) with legacy
  `*_insecure` aliases, finite-probed caller-trusted
  `pure_redblue_comparator_contract` `*_with_comparator` paths
  (`constant_time: no`, `non_constant_time_opt_in: yes`) with internal fold
  cross-check, fail-closed `*_ct` APIs that never authenticate non-CT
  comparators, and fail-closed rejection of raw callbacks, hostile callbacks,
  malformed records, and unsupported-kind records (including probe-evasion
  tests documenting caller-trust semantics);
- full-length fixed-iteration `scrypt_equal_bytes` (and
  `scrypt_equal_bytes_best_effort` alias) plus scoped-contract
  `scrypt_equal_bytes_with_comparator`, PHC header semantic provenance
  rejection, and capped salt-length error provenance;
- derivation/primitive correctness, UTF-8/NUL/astral inputs, word/byte
  equivalence, PBKDF2 budgets, mixing cost boundaries, allocation caps, PHC
  canonical parsing, base64 boundaries, hostile input containment, and
  immutable caller inputs;
- full production vectors 2 and 3 (`N=16384, r=8, p=1`) in
  `tests/heavy/rfc7914_heavy_kats.rbl`, run explicitly with
  `REDBLUE_MAX_STEPS` raised because those heavy derivations exceed the
  interpreter's default per-process step budget.

Run the suite with:

```sh
rb test packages/crypto_scrypt/tests/
```
