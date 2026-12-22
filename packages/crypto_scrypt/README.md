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
`weak_parameters`; the helper `scrypt_recommended_params()` returns the
standard production profile `N=16384, r=8, p=1, dk_len=32` with
`min_work_factor=131072` (16 MiB modeled working memory, 4,194,304 `V`
elements). Successful result records also carry a `weak` flag comparing
`N*r*p` against the recommended minimum of 131,072, so callers can detect
low-work parameters without passing a guard. When `salt_len` is omitted the
validator assumes the 1,024-byte maximum salt; that conservative assumption
is why an `ok: yes` result guarantees derivation for any valid salt, while a
rejected result may still derive when the actual salt is shorter. Pass the
exact `salt_len` for verdict parity with `scrypt_kdf` at a specific salt
length.

```redblue
set profile to S.scrypt_recommended_params()
set checked to S.scrypt_params_validate(profile.N, profile.r, profile.p, profile.dk_len, nothing, profile.min_work_factor)
expect checked.weak to be no
```

```redblue
set good to S.scrypt_params_validate(16384, 8, 1, 32, 16)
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
Callers with a side-channel requirement must use a host-backed constant-time
comparison primitive; verification APIs do not treat timing as a security
boundary.

### `scrypt_verify(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Derives a key with `expected`'s length and compares it against the expected
digest. `expected` must be a byte list containing at least 16 bytes (matching
the PHC hash floor) and at most 32,768 bytes; a shorter digest is rejected as
`bad_length` and an oversized one as `input_too_large`, so a caller cannot
validate a 1-byte guess. The optional `min_work_factor` defaults to the
budget-compatible verification floor `16`; parameter sets below that floor are
rejected as `weak_parameters` unless the caller explicitly overrides the guard
with a lower numeric threshold (including `0` or `1`). Profiles with
`16 <= N*r*p < 131072` are flagged `weak: yes` because they are below the
recommended production floor. Returns `yes` or `no`; the boolean helper fails
closed whenever the result is not `ok` or its `weak` flag is `yes`, so even a
matching weak digest returns `no`. Use `scrypt_verify_result(...)` to audit a
weak match (`ok: yes, verified: yes, weak: yes`). Non-list, short, oversized,
non-byte, invalid-parameter, weak-parameter, or cap-rejected inputs return
`no`, matching `scrypt_verify_phc`, so verification never throws on rejected
parameters.

Verification also enforces untrusted-input caps of at most `4,194,304`
element-counted ROMix/B-buffer words before any derivation work, plus a hard
`N*r*p <= 131072` work ceiling matching the recommended production profile
`N=16384, r=8, p=1`. The *default* per-call verification work ceiling is
`1024` (`scrypt_default_limits().max_verify_work`), deliberately below the
interpreter's per-process step budget so untrusted PHC/direct input cannot
trigger a production-scale derivation by default. Heavier profiles require
explicit opt-in through `max_work_factor` or a `limits` record containing
`max_verify_work` up to the hard `131072` ceiling; an explicit higher
`max_work_factor` is still hard-capped at `131072`, and invalid values are
rejected as `bad_parameter`.

### `scrypt_verify_result(password, salt, N, r, p, expected, min_work_factor?, max_work_factor?, limits?)`

Typed companion to `scrypt_verify`. It wraps its entire body in outer
exception containment, never throws, and returns
`{ok, verified, match, weak, kind, error_code, detail, error, work_factor}`.
Unexpected host/runtime failures return an `internal_error` record with the
generic detail `unexpected internal failure`.
`kind: "ok"` with `verified: yes` and `weak: no` is a strong match; a
matching weak profile is `ok: yes, verified: yes, match: yes, weak: yes,
kind: "ok"`, which the boolean helpers reject; a wrong password is
`ok: yes, verified: no, kind: "mismatch", error_code: "mismatch"`; weak
parameters below the guard are `ok: no, kind: "weak_parameters"`; invalid
expected values, invalid parameters, and verification-cap rejections report
their typed `error_code` (`bad_type`, `bad_length`, `input_too_large`,
`weak_parameters`, `work_limit`, `memory_limit`, and so on).
`scrypt_verify(...)` returns `yes` only when the result is `ok`, verified, and
not weak.

The boolean helpers are fail-closed on weak profiles and collapse every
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
`min_work_factor` defaults to the budget-compatible floor `16`, matching
default verification's floor and the `1024` untrusted work ceiling so a
default encode -> default verify round-trip executes inside the interpreter
budget. The minted hash carries `weak: yes` whenever `N*r*p < 131072`, and
boolean verification fails closed on weak profiles while
`scrypt_verify_phc_result(...)` reports `verified: yes, weak: yes`. An explicit
`min_work_factor=0` is rejected as `bad_parameter` instead of silently minting
a trivially weak hash. Callers that deliberately need a weaker test vector
must pass an explicit positive lower guard such as `1`; production callers can
pass `131072` to enforce the recommended profile.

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
must decode to at least 16 bytes. Without `min_work_factor`, weak parameters
decode successfully with `weak: yes`; passing a numeric guard enforces the
minimum work factor. Malformed or oversized strings return `ok: no` with
`bad_format`, `bad_type`, `input_too_large`, `n_overflow`, `output_too_short`,
`output_overflow`, or `weak_parameters`. A `weak_parameters` rejection carries
`weak: yes` and preserves the parsed `n`, `N`, `r`, `p`, `ln`, `dk_len`, and
`work_factor` so callers can audit exactly which profile was rejected without
recomputing it.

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
to the budget-compatible verification floor `16`, so PHC parameter sets below
that floor are rejected as `weak_parameters` unless the caller explicitly
overrides the guard with a lower numeric threshold (including `0` or `1`).
Profiles with `16 <= N*r*p < 131072` are flagged `weak: yes`; the boolean
helper fails closed on weak profiles and returns `no` even on a matching
digest. The optional `max_work_factor` sets the per-call work budget for
attacker-controlled PHC records. When omitted, verification uses the default
untrusted ceiling `N*r*p <= 1024` (`scrypt_default_limits().max_verify_work`),
below the interpreter step budget; profiles above that ceiling require
explicit opt-in through `max_work_factor` or `limits.max_verify_work`, always
capped at the absolute `131072` ceiling. A lower explicit cap such as
`max_work_factor=4096` can tighten the budget. Returns `yes` or `no`;
malformed, invalid-parameter, weak-parameter, or verification-cap-rejected
strings return `no`, and a weak matching profile also returns `no` while
`scrypt_verify_phc_result(...)` exposes `verified: yes, weak: yes`.
`scrypt_verify_phc_result(password, value, min_work_factor?, max_work_factor?)`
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
production profile `N=16384, r=8, p=1`). The modeled `memory_bytes` field is
still reported as `N*r*128`. Verification paths use untrusted-input ceilings of
at most `4,194,304` element-counted words and a hard `N*r*p <= 131,072` work
ceiling, with a default untrusted ceiling of `1024` work units below the
interpreter budget. Callers explicitly opt into heavier profiles with
`max_work_factor` or `limits.max_verify_work`; either can lower the ceiling
below `1024` as well. Weak-parameter rejections preserve `weak: yes` and the
parsed PHC parameter provenance.

The 16 MiB / 131,072-work / 268,435,456-mixing-op ceilings are configurable
through an optional trailing `limits` record accepted by validation,
derivation, PHC encode/decode, and verification entry points. Supported fields
are `max_rows`, `max_alloc_nodes`, `max_mixing_ops`, `max_verify_work`,
`max_verify_elements`, and `max_verify_b_elements`; each must be a positive
finite whole number. `scrypt_default_limits()` returns the default record.
This lets applications opt into stronger profiles such as `N=32768, r=8,
p=1` (32 MiB modeled, `N*r*p=262,144`) without weakening the defaults applied
to untrusted PHC input. For verification, supplying a lower `max_verify_work`
in the limits record controls the per-call verification ceiling; the default
reported ceiling is the interpreter-safe `1024` (below the step budget) and
`max_verify_work=131072` opts into the recommended `N=16384, r=8, p=1`
profile up to the hard ceiling. The default verification floor is `16`. `scrypt_kdf_result` takes the limits record as its
ninth argument after the legacy ignored provenance-token argument, and
`scrypt_params_validate` takes it as its seventh argument.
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
operations. The mixing budget is 268,435,456 modeled operations, equivalent
to 131,072 work units, which accepts the recommended `N=16384, r=8, p=1`
profile and `scrypt_params_validate` reports the resulting `work_factor`,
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
In particular, `N=16384, r=8, p=2` is rejected with `work_limit`, while
`N=262144, r=1, p=1` is rejected with `memory_limit`; the default suite uses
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
`scrypt_equal_bytes` and the internal verification comparison are explicitly
best-effort fixed-iteration helpers, not constant-time primitives; their
length and element-type validation branches can be observable. Treat it as a
portable pure Redblue KDF rather than a side-channel-hardened implementation
for an adversary that can measure fine-grained cache or interpreter timing,
and use a host-backed constant-time comparison for verification if timing is
in scope.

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
- mandatory recommended-profile contracts in
  `tests/crypto_scrypt_kats_mandatory.rbl` that validate and decode the exact
  `N=16384, r=8, p=1` profile, assert the `1024` default untrusted
  verification ceiling and `scrypt_default_limits()` agreement, verify explicit
  opt-in up to the `131072` hard ceiling, and check that default/lower caps
  reject before heavy derivation;
- a mandatory independent `N=16, r=8, p=2` vector and a real
  default-encode -> default-verify PHC round-trip at a budget-compatible
  profile, including fail-closed boolean behavior on the weak result;
- a mandatory bounded default-verification regression vector in
  `tests/crypto_scrypt_pkg135_review_fix2_test.rbl` that exercises the default
  verification ceiling with an independent RFC 7914 vector and fixed PHC
  vector, plus default-floor rejection with preserved work factor;
- RFC 7914 vectors 2 and 3 (including the exact recommended profile
  `N=16384, r=8, p=1`) and an explicit heavy-opt-in PHC encode/verify
  round-trip in `tests/heavy/rfc7914_heavy_kats.rbl`, which is run explicitly
  with `REDBLUE_MAX_STEPS` raised because those full profiles exceed the
  interpreter's default per-process step budget and the default untrusted
  verification ceiling;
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
  (including acceptance of `N=16384, r=8, p=1`), real derivations at smaller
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
  errors, with readable legacy prefixes and direct import-reachable
  `_s2_error_result` spoof calls failing closed and no clock/random provenance
  token reliance, plus consistent UTF-8 byte-limit reporting across PHC,
  base64, split, password, and salt helpers;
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
