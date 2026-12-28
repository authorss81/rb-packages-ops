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
compatibility with RFC 7914 vector 1 (there is no hidden raw-KDF salt floor).
Password-hash minting and parsing enforce a documented 16-decoded-byte
minimum in `scrypt_encode_phc` and `scrypt_decode_phc`. Caller-provided lists
are not mutated, and ROMix defensively copies its initial word state before
storing it as `V[0]` so the V table never aliases caller input. Malformed
password and salt inputs use the same `bad_input` taxonomy across both
`scrypt_kdf` and `scrypt_kdf_result`.

## Key derivation

### `scrypt_kdf(password, salt, N, r, p, dk_len, min_work_factor?, limits?)`

Derives and returns a list of `dk_len` key bytes. `N` must be a power of two
greater than 1. `r`, `p`, and `dk_len` must be positive whole numbers. Invalid
parameters raise a catchable `crypto_scrypt:`-prefixed runtime error before any
memory-hard buffer is allocated.

```redblue
set key to S.scrypt_kdf("password", "salt", 16, 2, 5, 32)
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
- `n_overflow` when `N >= 2^32` (RFC 7914 requires `N < 2^32`);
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
  Rejected results preserve the computed `work_factor`, `salsa_calls`,
  `quarter_rounds`, and `mixing_ops`, and `weak_parameters` rejections carry
  `weak: yes` so audit callers can see the weakness without recomputing it.

An optional sixth argument `min_work_factor` rejects weak parameter sets with
`weak_parameters`; the helper `scrypt_recommended_params()` returns the
pure-Redblue recommended baseline profile `N=64, r=8, p=1, dk_len=32` with
`min_work_factor=512` (65,536 modeled working-memory bytes, 16,384 `V`
elements). This profile is small enough to derive and verify end-to-end inside
the mandatory interpreter test budget. Stronger RFC 7914 profiles such as
`N=16384, r=8, p=1` (131,072 work units) and the explicit hard-ceiling headroom
profile `N=16384, r=8, p=2` (262,144 work units) are accepted by validation and
minting up to the documented ceilings. Successful result records also carry a
`weak` flag comparing `N*r*p` against the recommended minimum of 512, so
callers can detect low-work parameters without passing a guard. When
`salt_len` is omitted the validator assumes the 1,024-byte maximum salt; that
conservative assumption is why an `ok: yes` result guarantees derivation for
any valid salt, while a rejected result may still derive when the actual salt
is shorter. Pass the exact `salt_len` for verdict parity with `scrypt_kdf` at
a specific salt length.

```redblue
set profile to S.scrypt_recommended_params()
set checked to S.scrypt_params_validate(profile.N, profile.r, profile.p, profile.dk_len, nothing, profile.min_work_factor)
expect checked.weak to be no
```

```redblue
set good to S.scrypt_params_validate(64, 8, 1, 32, 16)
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
`V` array is allocated. Public ROMix calls additionally enforce a per-call
work cap of `N*r <= 4096` work units so one primitive call cannot consume the
full derivation mixing budget; internal derivation bypasses this per-call cap
and is bounded by the derivation-wide envelope instead. Both mixing helpers
report `bad_type` for non-lists or invalid element types at the expected
length, and `bad_length` for lists whose length does not match `128*r` bytes
or `32*r` words.

## Verification and PHC strings

### `scrypt_verification_contract()`

Returns an explicit machine-readable isolation record for production
password-verification decisions: `default_comparison:
"fixed_iteration_best_effort"`, `default_constant_time: no`, `timing_safe: no`,
`side_channel_hardened: no`, `security_context_verification_supported: no`,
`verify_in_security_context_allowed: no`, `ct_api_available: no`,
`ct_api_failure_kind: "constant_time_unavailable"`, and
`production_verification_requires_external_constant_time_backend: yes`. Its
`note` carries the formal `NO-VERIFY-IN-SECURITY-CONTEXT CONTRACT`: the
default `scrypt_verify*` APIs are portable best-effort verification only, never
a hard constant-time or side-channel-hardened verification boundary, and must
not be used for verification inside a security context. Callers with production
timing requirements must perform verification with a genuine external
host-backed constant-time backend; the package's `*_ct` helpers fail closed
rather than claim that guarantee.

### `scrypt_equal_bytes(left, right)`

Compares two byte lists and returns `yes` when they match and are non-empty.
Empty comparisons fail closed: `scrypt_equal_bytes([], [])`,
`scrypt_equal_bytes([], [0])`, and `scrypt_equal_bytes([0], [])` all return
`no`, matching the verification-path comparator's one-byte minimum. The direct
verification path additionally enforces a 16-byte minimum expected digest.
Equal-length, non-empty comparisons scan every byte without early exit on byte
values. Type errors, non-byte elements, empty pairs, and unequal lengths
return `no` through separate branches, while inputs above the 32,768-byte
public ceiling raise `input_too_large`. Contract: this is a best-effort fixed-iteration comparison
in an interpreter, **not** a hard constant-time guarantee. Length and
element-type checks can branch, and interpreter list access/timing is not
side-channel hardened. The internal verification-path comparison
(`_s2_verify_equal_fixed`) always scans the longer operand and folds length
and type mismatches into the same accumulator instead of stopping at the
first differing byte, but still does not provide a strict timing boundary.
Callers with a side-channel requirement must use the explicit host-backed
comparison APIs: `scrypt_equal_bytes_with_comparator(left, right, contract)`,
`scrypt_verify_result_ct(..., contract, ...)`,
`scrypt_verify_ct(...)`, `scrypt_verify_phc_result_ct(...)`, and
`scrypt_verify_phc_ct(...)`. The comparator argument would need a non-forgeable
host-issued constant-time capability. Pure Redblue cannot verify host backing
for an arbitrary interpreter callback and exposes no such capability, so
`scrypt_host_comparator_contract(compare)` never mints a usable
`constant_time: yes` contract: non-callables are rejected explicitly and
callables return a fail-closed `constant_time_unavailable` record. Forged
self-attested `{kind: "host_constant_time_v1", compare: ...}` records and raw
callback functions are rejected before derivation or comparison. These APIs
fail closed (`kind: "constant_time_unavailable"` / boolean `no`), and portable
verification reports `comparison: "fixed_iteration_best_effort"` with
`constant_time: no`. The portable comparison validates list shape,
bounds, equal length, and byte range outside the fixed-count fold and uses a
branchless equal-length fold, but interpreter list access and timing remain
outside a hard timing boundary; the package therefore enforces the
no-verify-in-security-context contract above.

### `scrypt_verify(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Derives a key with `expected`'s length and compares it against the expected
digest. `expected` must be a byte list containing at least 16 bytes (matching
the PHC hash floor) and at most 32,768 bytes; a shorter digest is rejected as
`bad_length` and an oversized one as `input_too_large`, so a caller cannot
validate a 1-byte guess. The optional `min_work_factor` defaults to the
recommended pure-Redblue floor `512`; parameter sets below the floor are
rejected fail-closed as `weak_parameters` unless the caller explicitly
overrides the guard with a lower numeric threshold (including `0` or `1` for
weak-vector auditing). Profiles below the recommended `512` work floor are
flagged `weak: yes`. Returns `yes` or `no`; the boolean helper fails closed on
any rejected result and also refuses successes below the absolute boolean
floor `16`, even when an explicit lower `min_work_factor` override was passed.
Use `scrypt_verify_result(...)` to audit a weak match (`ok: yes, verified: yes,
weak: yes`) and `scrypt_verify_strict(...)` when a boolean must also reject
weak matches. Non-list, short, oversized, non-byte, invalid-parameter,
weak-parameter, or cap-rejected inputs return `no`, matching
`scrypt_verify_phc`, so verification never throws on rejected parameters.

Verification also enforces untrusted-input caps of at most `4,194,304`
element-counted ROMix/B-buffer words before any derivation work, plus a hard
`N*r*p <= 262144` verification work ceiling (512x the recommended 512-work
profile). The *default* per-call verification work ceiling is `512`
(`scrypt_default_limits().max_verify_work`), anchored at the recommended
profile so untrusted PHC records cannot trigger production-scale CPU or memory
work by default. Callers can tighten the ceiling with `max_work_factor` or a
`limits` record containing `max_verify_work`, or explicitly opt in to stronger
profiles above the default cap up to the `262144` hard ceiling (for example
`N=16384, r=8, p=1` with `max_work_factor=131072`, or `N=16384, r=8, p=2` with
`max_work_factor=262144`). Invalid values are rejected as `bad_parameter`.

### `scrypt_verify_result(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Typed companion to `scrypt_verify`. It wraps its entire body in outer
exception containment, never throws, and returns
`{ok, verified, match, weak, kind, error_code, detail, error, work_factor}`.
Unexpected host/runtime failures return an `internal_error` record with the
generic detail `unexpected internal failure`.
`kind: "ok"` with `verified: yes` and `weak: no` is a strong match; with an
explicit weak override a matching weak profile is `ok: yes, verified: yes,
match: yes, weak: yes, kind: "ok"`, which strict helpers reject; a wrong
password is `ok: no, verified: no, match: no, kind: "mismatch", error_code:
"mismatch"`; weak parameters below the guard (including the default `512`
guard) are `ok: no, kind: "weak_parameters"`; invalid expected values, invalid
parameters, and verification-cap rejections report their typed `error_code`
(`bad_type`, `bad_length`, `input_too_large`, `weak_parameters`, `work_limit`,
`memory_limit`, and so on). `scrypt_verify(...)` returns `yes` only when the
result is `ok`, verified, and at or above the absolute boolean work floor
`16`; omitted guards already reject weak profiles as `weak_parameters`.

The boolean helpers are fail-closed on rejected results and collapse every
rejection, including internal faults, to `no`. Two companions make those cases
observable: `scrypt_verify_status(...)` (and `scrypt_verify_phc_status(...)`)
returns the typed outcome `kind` text from the result record (for example
`"ok"`, `"mismatch"`, `"weak_parameters"`, `"work_limit"`, or
`"internal_error"`) so callers can alert on internal faults without parsing
detail text, while `scrypt_verify_strict(...)` (and
`scrypt_verify_phc_strict(...)`) return `yes` only for an `ok`, verified,
non-weak match.

### `scrypt_encode_phc(password, salt, N, r, p, dk_len, min_work_factor?, limits?)`

Returns a PHC-style `$scrypt$ln=...,r=...,p=...$<salt>$<hash>` string using
unpadded standard base64 for the salt and derived key. PHC salts must be at
least 16 decoded bytes and PHC hashes at least 16 decoded bytes. When omitted,
`min_work_factor` defaults to the recommended pure-Redblue floor `512`, so
weaker profiles are rejected fail-closed as `weak_parameters` instead of being
minted silently, and the recommended `N=64, r=8, p=1` profile works coherently
with default verification. Stronger profiles up to the `262144` hard
verification ceiling (including `N=16384, r=8, p=1` and `N=16384, r=8, p=2`)
pass the default minting floor and require explicit verification opt-in above
the default `512`-work verification cap. History/documentation compatibility: the
old budget-compatible floor `16` now requires an explicit positive
`min_work_factor` override. The minted hash carries `weak: yes` whenever
`N*r*p < 512`. An explicit `min_work_factor=0` is rejected as `bad_parameter`
instead of minting a trivially weak hash. Callers that deliberately need a
weaker test vector must pass an explicit positive lower guard such as `1`.

### `scrypt_decode_phc(value, min_work_factor?, limits?)`

Parses a PHC scrypt string into a record with `ok`, `weak`, `n`, `N`, `ln`,
`r`, `p`, `dk_len`, `salt`, `hash`, and `work_factor`. Parameter pairs are
parsed by key so any order of `ln`, `r`, and `p` is accepted; duplicate or
unknown keys and unsigned decimal values with leading zeros are rejected.
Parameter ranges, decoded size estimates, and PBKDF2 work
budgets are validated from the field lengths before either base64 field is
decoded, and malformed `$`/`,` fields are rejected with bounded scans. PHC
strings are capped at 45,131 characters (derived from the 1,366-character salt
field, 43,691-character unpadded base64 hash field, 64-character parameter
field, and fixed syntax), salt must decode to at least 16 bytes, and hashes
must decode to at least 16 bytes. Structural/base64 format validation runs
before the weak-floor check, so malformed records still report `bad_format`.
Without `min_work_factor`, the recommended floor `512` is enforced and weaker
parameters are rejected as `weak_parameters`; passing an explicit lower numeric
guard such as `0` or `1` allows auditing weak vectors with `weak: yes`. Malformed or
oversized strings return `ok: no` with `bad_format`, `bad_type`,
`input_too_large`, `n_overflow`, `output_too_short`, `output_overflow`, or
`weak_parameters`. A `weak_parameters` rejection carries `weak: yes` and
preserves the parsed `n`, `N`, `r`, `p`, `ln`, `dk_len`, and `work_factor` so
callers can audit exactly which profile was rejected without recomputing it.

### `scrypt_base64_encode(data)` and `scrypt_base64_decode(value)`

Encode text or a byte list as unpadded standard base64, and decode unpadded
standard base64 back to bytes. The encoder builds bounded hex-string chunks
with linear `append` growth before one `text.join` and final decode; the
decoder scans UTF-8 bytes with strict alphabet, canonical trailing-bit, and
bounded output checks. Empty decode input is rejected with `bad_length` (the
encoder still accepts empty data and returns `""`). Non-text or non-canonical
input raises a catchable `crypto_scrypt:`-prefixed failure.

### `scrypt_verify_phc(password, value, min_work_factor?, max_work_factor?, limits?)`

Decodes a PHC scrypt string and verifies `password` against its stored hash
with the verification-path comparator. The optional `min_work_factor` defaults
to the recommended pure-Redblue floor `512`, so weaker PHC parameter sets are
rejected fail-closed as `weak_parameters` by default unless the caller
explicitly overrides the guard with a lower numeric threshold (including `0`
or `1`). Profiles below the recommended floor are flagged `weak: yes`; the
boolean helper also enforces the absolute boolean work floor `16` even under
an explicit weak override, while strict helpers reject any `weak: yes` match.
The optional `max_work_factor` sets the per-call work budget for
attacker-controlled PHC records. When omitted, verification uses the default
untrusted ceiling `N*r*p <= 512`
(`scrypt_default_limits().max_verify_work`); callers may tighten it through
`max_work_factor` or `limits.max_verify_work`, or opt in to stronger profiles
up to the absolute `262144` hard ceiling. A lower explicit cap such as
`max_work_factor=256` can tighten the budget. Typed PHC error records carry
`reason_code` alongside `kind`/`error_code`; mixing-op-budget rejections use
`reason_code: "mixing_op_budget"` so verification-cap precedence never parses
human-readable detail text.
Returns `yes` or `no`; malformed, invalid-parameter, weak-parameter, or
verification-cap-rejected strings return `no`, and with an explicit weak
override `scrypt_verify_phc_result(...)` exposes `verified: yes, weak: yes`.
`scrypt_verify_phc_result(password, value, min_work_factor?, max_work_factor?, limits?)`
is the typed companion with the same record fields and distinctions as
`scrypt_verify_result`, together with the same outer exception containment, so
callers can separate `weak_parameters`, cap rejections, malformed input, and
`mismatch`.

## Bounds

Pure Redblue lists make large memory-hard buffers expensive, so the default
budget is expressed in real allocation nodes plus an explicit row cap rather
than trusting byte counts alone: `N <= 131,072` rows,
`N*r*32 <= 4,194,304` ROMix `V` allocation nodes, and
`p*r*32 <= 4,194,304` B-buffer allocation nodes (still permitting the standard
production profile `N=16384, r=8, p=1` and the explicit headroom profile
`N=16384, r=8, p=2`). The modeled `memory_bytes` field is reported as
`N*r*128`. Verification paths use untrusted-input ceilings of at most
`4,194,304` element-counted words and a hard `N*r*p <= 262,144` work ceiling,
with the default untrusted ceiling at `512` work units so the recommended
profile works by default while stronger production profiles require explicit
opt-in. Callers can tighten the ceiling through `max_work_factor` or
`limits.max_verify_work`, or opt in up to the `262144` hard ceiling. Weak-parameter rejections preserve `weak: yes`
and the parsed PHC parameter provenance; PHC comparator-failure paths also
preserve parsed `n`/`N`/`r`/`p`/`ln`/`dk_len`/`work_factor`/`weak` provenance.

The 131,072-row / 4,194,304-allocation-node / 512-default-verification-work
/ 536,870,912-mixing-op ceilings are configurable through an optional trailing
`limits` record accepted by validation, derivation, PHC encode/decode, and
verification entry points. Supported fields are `max_rows`, `max_alloc_nodes`,
`max_mixing_ops`, `max_verify_work`, `max_verify_elements`, and
`max_verify_b_elements`; each must be a positive finite whole number. Caller
limits may only tighten the compile-time hard ceilings; `scrypt_default_limits()`
returns `{max_rows: 131072, max_alloc_nodes: 4194304, max_mixing_ops: 536870912,
max_verify_work: 512, max_verify_elements: 4194304, max_verify_b_elements:
4194304}`. Validation inspects only those six named fields directly and checks
the record shape without materializing `keys()`, so oversized or unknown-field
records reject in bounded work. This lets applications tighten resource budgets
per call without weakening default password-hash policy. For verification,
supplying a lower `max_verify_work` in the limits record controls the per-call
verification ceiling; the default reported ceiling is `512`, with an explicit
opt-in up to the `262144` hard ceiling. The default
password-hash/verification `min_work_factor` floor is `512`; explicit overrides
allow weak-vector auditing, and boolean verification still refuses work factors
below `16`.
`scrypt_kdf_result` takes the limits record as its ninth argument after the
legacy ignored provenance-token argument, and `scrypt_params_validate` takes it
as its seventh argument.
All default security ceilings are declared as immutable `constant` module
values. Import-reachable internal byte/word helpers share the same
4,194,304-element boxed-allocation budget (`_s2_max_internal_bytes`) instead of
the larger 16 MiB byte-size parameter bound, so direct calls to conversion,
HMAC, append, XOR, word, and slice helpers reject over-budget allocations
before constructing them.
Mixing work is bounded with an explicit operation
cost model rather than a bare `N * r * p` count: one `N * r * p` work unit
expands to `4 * N * r * p` Salsa20/8 calls (`2 * N` BlockMix calls per lane,
`2 * r` Salsa calls per BlockMix, and `p` lanes), each Salsa20/8 call performs
32 quarter-rounds, and each quarter-round is estimated at 16 interpreter
operations. The mixing budget is 536,870,912 modeled operations, equivalent
to 262,144 work units, which accepts the standard production
`N=16384, r=8, p=1` profile (131,072 work units) and the explicit headroom
`N=16384, r=8, p=2` profile (262,144 work units) while rejecting
`N=16384, r=8, p=3`; `scrypt_params_validate` reports the resulting `work_factor`,
`salsa_calls`, `quarter_rounds`, and `mixing_ops` fields. Because derivation
runs in the pure Redblue interpreter, the maximum accepted profile is much
slower than native scrypt implementations; validation and cost records are
cheap, while real derivations at production parameters are intentionally
expensive. The internal `scrypt_blockmix` per-call ceiling remains capped at
`r <= 128`, and `scrypt_params_validate` and derivation enforce the same
`r <= 128` bound so validation always matches executable parameters.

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
In particular, `N=16384, r=8, p=2` is accepted as the hard verification-ceiling
headroom profile (262,144 work units, 536,870,912 mixing ops) and requires
explicit `max_work_factor=262144` or `limits.max_verify_work=262144` opt-in for
verification because the default verification cap is 512 (`N=16384, r=8, p=1`
similarly needs `max_work_factor=131072` opt-in); `N=16384, r=8,
p=3` is rejected with `work_limit`, while `N=262144, r=1, p=1` is rejected with
`memory_limit`; the default suite uses
RFC 7914 vector 1 plus smaller independent vectors that exercise the same
PBKDF2, Salsa20/8, BlockMix, ROMix, and multi-lane paths, including a
known-answer PHC encode/decode/verify round-trip, inside the normal budget.

## Side-channel and memory-zeroization notes

The XOR/AND mixing helpers use fixed-count integer arithmetic and do not index
secret-derived values into precomputed lookup tables; the earlier
secret-indexed byte-XOR cache has been removed. This package still makes no
hard constant-time guarantee: it runs on a general-purpose Redblue interpreter,
ROMix inherently performs secret-indexed table accesses into its `V` array, and
interpreter-level timing may vary with inputs. In particular,
`scrypt_equal_bytes` and the default internal verification comparison are
explicitly best-effort fixed-iteration helpers, not constant-time primitives;
their length and element-type validation branches can be observable. Treat
the default APIs as a portable pure Redblue KDF rather than a
side-channel-hardened implementation for an adversary that can measure
fine-grained cache or interpreter timing. For timing-sensitive verification,
use the explicit `*_ct` APIs and `scrypt_equal_bytes_with_comparator` with an
attested comparator contract record built by `scrypt_host_comparator_contract`;
those APIs fail closed with `constant_time_unavailable` (or boolean `no`)
unless a non-forgeable host-issued capability is available; pure Redblue
cannot verify host backing for arbitrary interpreter callbacks, so the
package never mints `constant_time: yes` from caller-supplied records or
functional probes.

This package does not explicitly zeroize secret material: converted password
bytes, salts, derived keys, PBKDF2 intermediate pads, mixed lane buffers, and
the ROMix `V` array are ordinary Redblue lists or text values managed by the
interpreter and are not wiped after use. Redblue currently exposes no portable
secure-wipe primitive. Callers with zeroization requirements should isolate
derivations in short-lived processes, avoid retaining or logging derived
keys and password buffers, and treat process teardown as the erase boundary.

## Test vectors

The test suite covers:

- RFC 7914 vector 1 with `N=16`, `r=1`, `p=1`, and 64-byte output, in the
  mandatory normal gate (`tests/crypto_scrypt_test.rbl` and
  `tests/crypto_scrypt_kats_mandatory.rbl`);
- a mandatory recommended-profile end-to-end known-answer test in
  `tests/crypto_scrypt_kats_mandatory.rbl` that actually derives, encodes,
  decodes, and verifies the pure-Redblue `N=64, r=8, p=1, dk_len=32` profile
  (independent `hashlib.scrypt` KAT), asserts the `512` default untrusted
  verification ceiling and `scrypt_default_limits()` agreement, verifies
  explicit headroom acceptance at the `262144` hard verification ceiling,
  verifies caller caps tighten before derivation, and checks fail-closed
  rejection of weak profiles unless an explicit weak override is passed;
- a mandatory independent `N=16, r=8, p=2` vector and explicit weak-override
  PHC round-trips, plus a dedicated
  `tests/crypto_scrypt_pkg135_harden_default_test.rbl` asserting weak profiles
  are rejected by default on encode/decode/verify while explicit weak
  overrides work for auditing;
- a mandatory bounded default-verification regression vector in
  `tests/crypto_scrypt_pkg135_review_fix2_test.rbl` that exercises the default
  verification ceiling with an independent RFC 7914 vector and fixed PHC
  vector, plus default-floor rejection with preserved work factor;
- a very-large-field-count limits-record regression in
  `tests/crypto_scrypt_pkg135_edge_test.rbl` confirming bounded rejection
  without a `keys(limits)` scan;
- RFC 7914 vectors 2 and 3 (including the production `N=16384, r=8, p=1`
  profile) and an explicit heavy-opt-in PHC encode/verify round-trip in
  `tests/heavy/rfc7914_heavy_kats.rbl`, which is run explicitly with
  `REDBLUE_MAX_STEPS` raised because those full profiles exceed the
  interpreter's default per-process step budget;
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
- work-factor budget rejection, explicit mixing cost model fields and boundary
  (including acceptance of `N=16384, r=8, p=1` and `N=16384, r=8, p=2`),
  real derivations at smaller
  work factors, real BlockMix at the maximum accepted `r=128`, one-above
  rejection, memory cap recalibration, minimum-work guard, PHC
  encode/decode/verify known-answer vectors, weak-verification rejection with
  explicit `min_work_factor` override, typed verification-result
  distinction between mismatch, weak guards, malformed input, and
  verification-cap rejection, verification work/element cap boundaries,
  product-vs-factor cap checks, and best-effort fixed-iteration equality
  checks with empty comparisons failing closed;
- the real 32,768-byte output ceiling with successful maximum-output
  derivation and typed rejection at 32,769 bytes;
- allocation-node and row-cap boundaries, configurable stronger-profile
  limits across validation, PHC decoding, and verification, hardened internal
  `_s2_fail` text bounds, and builtin SHA-256/HMAC-SHA256 known-answer tests;
- strict marker-only typed internal failure parsing for caught derivation
  errors bound to per-call wrapper-local nonces (no module-global provenance
  state), with readable legacy prefixes and direct import-reachable
  `_s2_error_result` spoof calls failing closed, plus consistent UTF-8
  byte-limit reporting across PHC, base64, split, password, and salt helpers;
- weak-parameter validation provenance (`weak: yes`, preserved work-factor
  cost fields), fail-closed mismatch `ok: no` records, true copy/ROMix
  mutation-independence checks, explicit attested host-backed constant-time
  verification contract acceptance/rejection paths, and PHC comparator-failure
  provenance preservation;
- unified 4,194,304-element ceilings for import-reachable byte helpers,
  non-finite runtime boundary probes across result APIs, outer containment for
  hostile verification result matrices, and fixed-shape verification compare
  checks;
- UTF-8 conversion and data-limit checks across 65,536-code-point chunk
  boundaries with multibyte and astral scalars preserved intact;
- multi-character separator splitting, non-ASCII/astral/combining/NUL inputs,
  and finite/overflow numeric validation across public and internal helpers;
- chunked base64 encoder/decoder round-trips at chunk and maximum-output
  boundaries with malformed alphabet/length/trailing-bit rejection;
- power-of-two rejection, type errors, zero and negative sizes, overflow
  guards, memory and output ceilings, and catchable failure paths;
- direct Salsa20/8, BlockMix, and ROMix vectors, maximum-word equivalence,
  minimum-N ROMix, and malformed public-helper edge cases;
- per-function edge cases for fractional/zero parameters, short PHC salts
  below 16 bytes and short hashes, PHC field tampering with trailing/leading
  separators, key-ordered PHC parameters, duplicate/unknown PHC parameter
  rejection, exact 43,691/43,692-character and astral base64 boundaries, and
  the recommended-profile one-above guard;
- caller input immutability.

Run the suite with:

```sh
rb test packages/crypto_scrypt/tests/
```
