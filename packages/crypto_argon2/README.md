# crypto_argon2

> **`[BLOCKED_BY_CORE]` — production backend boundary is absent.**
> Redblue v0.16.x exposes no non-shadowable host-issued hardened-backend
> capability, no audited fd-anchored verified-inode loader, and no raw
> byte-buffer secret transport primitive. Redblue module imports are
> shadowable/rebindable and records/strings are forgeable, so the structured
> attestation/capability seam in this package is **not** a security boundary.
> The shipped production bridge (`src/crypto_argon2_ffi_bridge.rbl`) therefore
> fails closed: `hardened_backend_capability()` / `loader_path_anchored()` are
> unavailable, `argon2_production_hash` and `argon2_production_verify`
> unconditionally reject with `non_production`, and
> `argon2_facade_status().production_ready` is `no`. Test-only mocks may emulate
> a host capability to check fail-closed validation ordering; they do not prove
> deployment readiness. Production activation requires an upstream core
> primitive; see `docs/ledger/crypto_argon2.md` and
> `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` (OOS-006).

Argon2d, Argon2i, and Argon2id package that is **explicitly scoped as
non-production** under the shipped fail-closed bridge. It ships a non-production
pure Redblue test-vector implementation and a host-native FFI libargon2 facade
whose production-named entry points are gated behind an explicit structured
hardened-backend attestation contract (`hardened_backend_contract`,
`audited_constant_time_zeroizing_backend`, `constant_time_guarantee`,
`memory_zeroization_guarantee`, fd-anchored loader fields, and
`loader_path_anchored()`). The shipped production bridge honestly reports
`ok: no` / no hardened attestation, so with the shipped bridge
`argon2_production_hash` and `argon2_production_verify` unconditionally reject
with `non_production` and the package remains demoted from production API
status. Only a host-provided bridge that actually attests the complete audited
fd-anchored constant-time/zeroizing backend contract activates the production
hash/verify path (executing libargon2 over the fd-anchored handle with native
temporary buffer cleansing before free); test coverage exercises both that
active path and the default fail-closed boundary. Use an independently audited
native Argon2 backend for production deployments.

> **Security scope (non-production pure-VM limits):** This package is a
> pure-Redblue implementation whose pure-VM code is confined to tests/support
> and is NOT shipped in the deployable package surface whose default and maximum costs are intentionally
> capped at **32 KiB / 2 iterations (defaults)** and **64 KiB / 12 iterations
> (hard ceilings)** so tests and untrusted PHC inputs stay within interpreter
> step and memory budgets. These ceilings and defaults are **not suitable for
> production password storage**; they are non-production test-vector limits and
> are far below modern Argon2 guidance (RFC 9106 recommends at least 19 MiB).
> Production deployments must use a native/host Argon2 backend with
> production-calibrated memory/time costs (for example 64 MiB and 3 passes or
> higher) rather than these bounded pure-VM limits. The companion fixed-budget
> tag comparison is also only best-effort: the Redblue VM is not a hardware
> constant-time primitive, so this package does not claim side-channel
> resistance. `argon2_verify_policy()` exposes `production_grade: no`,
> `scope: "non-production-test-vector-only"`, and `constant_time_guarantee: no`
> so callers can assert the scope explicitly.
>
> **Non-production diagnostic binding and fail-closed production gate:** the
> deployable `crypto_argon2` facade binds the host's `libargon2` (`argon2_hash`,
> `argon2_verify`, `argon2_error_message`) through the constrained FFI bridge,
> using fixed canonicalized system library paths and `libcrypto`
> (`OPENSSL_hexstr2buf`, `OPENSSL_buf2hexstr`, `CRYPTO_malloc`, `CRYPTO_free`,
> `OPENSSL_cleanse`) for native buffer exchange and explicit cleansing before
> free. Native hex export retains caller ownership through copy-semantics
> `ASN1_STRING_set`, so every error/throw path cleanses and frees the
> `OPENSSL_buf2hexstr` allocation exactly once; the copied ASN1 holder contents
> are also cleansed with the exact requested copy length before
> `ASN1_STRING_free` even when `ASN1_STRING_length` metadata is malformed,
> inconsistent, or throws. Path checks (fixed canonical paths, root ownership,
> non-symlink, mode, stable metadata) are best-effort pathname validation only:
> the host FFI exposes no fd-anchored `openat`/`fstat`/`dlopen` handoff, so
> pathname-to-load TOCTOU cannot be eliminated and library integrity is
> explicitly reported as not verified. Sensitive opens require the bridge's
> structured fd-anchored attestation and `fd_anchored_open` capability; the
> shipped production bridge reports no such capability and fails closed. The
> module identity/attestation check is accidental-misuse/ABI-drift defense,
> not an in-process security boundary. Production hashing and verification are
> strictly Argon2id-only; Argon2d/Argon2i remain in the explicitly
> non-production namespace. Cleanse/free failures are hard cleanup failures. Runtime status
> probes run a fixed Argon2id KAT plus explicit cleanse verification and only then
> report native FFI invocation and native temporary-buffer cleansing callable;
> under the shipped bridge they never
> report `production_ready: yes`, `production_api: yes`,
> `hardened_backend_available: yes`, `production_secret_use_allowed: yes`, or
> `zeroization_supported: yes` while the hardened attestation is absent
> (`production_api: no`,
> `facade_production_api: no`, `facade_demoted_from_production: yes`,
> `production_backend_available: no`). With the shipped bridge,
> `argon2_production_hash(...)` and
> `argon2_production_verify(...)` unconditionally reject with a structured
> `non_production` error before inspecting any credential, even when the native
> binding itself is callable; only a bridge that attests the complete audited
> hardened fd-anchored backend contract activates the production path. Policy descriptors and export isolation
> remain machine-readable through `argon2_facade_status()`,
> `argon2_api_isolation_policy()`, `argon2_security_profile()`, and
> `argon2_hardened_backend_requirement()`. Native diagnostic probe helpers are
> not exported from the production facade at all; probe coverage lives only in
> the test-support-only module `crypto_argon2_diagnostic_probe` under
> `tests/support/`. The facade never exports the pure-VM hashing,
> verification, PHC encode/decode, or parameter-validation API; those live only
> behind the explicitly non-production namespace
> `crypto_argon2_non_production` (`import crypto_argon2_non_production to A`).
> The non-production opt-in marker below is an accidental-use guard, **not** a
> security capability or per-consumer isolation boundary.
> `argon2_hardened_backend_requirement()` publishes the external backend
> contract and production KDF policy (Argon2id, >= 19456 KiB memory, >= 2
> iterations, >= 16-byte tag; 64 MiB / 3 passes recommended per RFC 9106 /
> OWASP guidance), intentionally distinct from this package's pure-VM 64 KiB
> test-vector ceilings.
>
> **Secret-material retention and zeroization:** on the native backend path,
> temporary allocated password, salt, and tag buffers live in native memory,
> are cleansed with `OPENSSL_cleanse`, and are freed in `finally` cleanup even
> on failure. Immutable Redblue input and returned byte-list values remain
> runtime-managed copies and cannot be wiped in place; heap copies, GC arenas,
> snapshots, or crash dumps may retain them. On the pure-VM test-support path,
> converted password/secret/associated-data byte lists, materialized H0 input,
> and derived tags/verification intermediates are ordinary immutable Redblue
> values and `argon2_zeroization_supported()` remains `no`;
> `argon2_wipe(values)` fails closed with an `unsupported` error because
> immutable values cannot be erased in place, and
> `argon2_non_erasure_zero_copy(values)` only returns a fresh zero-filled flat
> list as explicitly named non-erasure hygiene and never mutates or scrubs the
> original input.

The implementation follows RFC 9106 and the public Argon2 reference
implementation for block filling, indexing, compression, and PHC encoding. It
uses only Redblue integer arithmetic and list/text primitives. 64-bit words are
represented as pairs of 32-bit limbs so every intermediate value stays inside
Redblue's exact integer range.

## Install and import

The deployable facade is `src/crypto_argon2.rbl`, which imports its thin
internal FFI/path bridge `src/crypto_argon2_ffi_bridge.rbl`; these are the only
entries in `modules/` (test builds use a narrow `tests/modules/` forwarding seam to
an explicitly test-support-only mock module that defaults to the deployed
production bridge and can inject deterministic mock libraries for adversarial
tests). Under the shipped bridge the facade's
production-named hashing and verification entry points remain fail-closed
compatibility guards; they activate only when a bridge structurally attests the
complete audited hardened fd-anchored constant-time/zeroization backend
contract. The isolated pure-VM non-production test-vector
implementation lives at `tests/support/crypto_argon2_non_production.rbl` and is
resolved for package tests through `tests/modules/`; it is deliberately absent
from `src/` and from the package `modules/` directory so callers of a deployed
package cannot import the pure-VM Argon2 implementation. Policy descriptors
publish `pure_vm_module_deployed: no`, `pure_vm_module_shipping_scope:
"test-support-only-not-in-package-modules"`, and a deployable module surface
of `"facade-only"`; with the shipped unattested bridge the hardened production
contract is unmet even when the native FFI diagnostic binding is callable.

```redblue
// Demoted non-production facade: policy helpers and fail-closed guards only.
import crypto_argon2 to A

// Explicit non-production pure-VM namespace for tests, RFC vectors, and
// decode-only PHC inspection. Never use for production secrets.
import crypto_argon2_non_production to V
// Accidental-use marker: mint an explicit non-production opt-in marker and
// pass it to each conventional pure-VM API call. There is no mutable
// process-global opt-in state.
set capability to V.argon2_non_production_opt_in("non-production-test-vector-only")
set encoded to V.argon2id_hash("password", "saltsalt", 32, 2, 1, 32, nothing, nothing, nothing, capability)
```

The non-production module enforces this per-call marker at runtime for every
conventional hashing, verification, parameter-validation, and PHC API. Without
a structurally valid marker containing the exact non-production scope those
entry points fail closed with the structured error
`crypto_argon2: non_production_opt_in_required: ...` before inspecting any
input. **Security contract:** Redblue records are immutable public values, so
this marker is copyable and reconstructible by construction; it is NOT
unforgeable, consumer-bound, or a security/isolation boundary. It only prevents
conventional production-looking calls from succeeding by accident. Markers are
never stored in module-global state, and the facade `crypto_argon2` never
enables or re-exports this opt-in. Use a host-backed production Argon2 backend
for any actual security boundary.

Passwords, salts, secrets, and associated data may be text, which is converted
with strict UTF-8 scalar validation, or lists of whole-number byte values from
`0` to `255`. Text conversion is verified by round-tripping the encoded bytes
back to the exact input text, so a host that lossily substitutes U+FFFD for
lone surrogates or invalid UTF-16 is rejected fail-closed instead of hashing
different bytes. Raw malformed UTF-8 byte sequences remain accepted verbatim
only when supplied as explicit byte lists. Integral float costs such as `8.0`,
`1.0`, or `64.0` are normalized to integer values before validation, PHC
formatting, and arithmetic.

## API

### `argon2_hash(password, salt, type, m_cost, t_cost, parallelism, hash_length, secret, associated_data, mode)`

Hashes `password` with the selected Argon2 type. `type` may be `"argon2d"`,
`"argon2i"`, `"argon2id"`, `"d"`, `"i"`, `"id"`, or `0`, `1`, `2`. Omitted or
`nothing` cost, parallelism, and hash-length arguments use pure-VM calibrated
defaults: 32 KiB memory, 2 iterations, parallelism 1, and a 32-byte hash. The default
mode returns the PHC-encoded string. Pass `"encoded"` (or `"phc"`), or boolean
`no`, to explicitly request the encoded string; `"raw"` (or boolean `yes`) to receive
the raw tag as a byte list; or `"record"`
for a record containing `tag`, `hash`, `encoded`, `type`, `m_cost`, `t_cost`,
`parallelism`, `hash_length`, and `salt`. Text `type` and `mode` selectors are
validated as well-formed, bounded UTF-8 (16-character/16-byte cap) before
trimming or case folding; oversized or ill-formed selector text fails closed
with a structured `bad_type` / `bad_parameter` error instead of an unstructured
host error.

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
`ok`, `production_grade` (`no`), `scope`
(`"non-production-test-vector-only"`), `constant_time_guarantee` (`no`), `min_memory_kib` (32), `min_time_cost` (2), `min_tag_length` (16),
`max_memory_kib` (64), `max_time_cost` (12), `default_memory_kib` (32),
`default_time_cost` (2), `default_parallelism` (1), `default_hash_length` (32),
`max_work_units` (96), `max_total_work_units` (212000), and the primitive
work coefficients `blake2b_compression_units` (96), `fill_block_work_units`
(128), `hprime_1024_compressions` (31),
`address_generation_fill_blocks_per_lane_pass` (8),
`block_alloc_cost` (256), and `parallelism_work_cost` (5952). The policy also
states `work_budget_scope: "primitive-hashing-and-memory-operations-only"`,
`input_conversion_copy_and_compare_costs_charged: no`,
`excluded_costs_bounded_by_hard_input_caps: yes`, and
`work_budget_excludes` listing text-to-UTF-8 conversion, byte-sequence copies,
H0 buffer chain assembly, and the fixed-budget tag compare.

### Non-production gate and zeroization helpers

- `argon2_production_hash(...)` and `argon2_production_verify(...)` are
  fail-closed compatibility guards under the shipped non-production bridge:
  they unconditionally reject with `crypto_argon2: non_production: ...` before
  opening libraries or touching any credential, even when the diagnostic
  native FFI libargon2 binding is callable. A bridge that attests the complete
  audited hardened fd-anchored contract activates the production libargon2
  path with native temporary buffer cleansing before free.
- `argon2_facade_status()` publishes the machine-readable readiness or demotion
  record (`production_api: no`, `facade_production_api: no`,
  `facade_demoted_from_production: yes`, `production_ready: no`, and
  `demotion_reason`), explicitly scoping the package as non-production.
- `argon2_require_production_safe()`, `argon2_production_secret_use_allowed()`,
  `argon2_hardened_backend_available()`, and `argon2_zeroization_supported()`
  represent the production contract gate: under the shipped unattested bridge
  they remain fail-closed (`no`/raising), and diagnostic native invocation alone
  never enables production use. Only the complete structured hardened
  attestation enables the first three; whole-memory Redblue value zeroization
  remains unsupported (`zeroization_supported: no`) because immutable runtime
  values cannot be erased in place.
- `argon2_hardened_backend_requirement()` returns the required backend class
  and the production KDF policy (Argon2id, 19456 KiB minimum / 65536 KiB
  recommended memory, 2 minimum / 3 recommended passes, 1+ lanes, 16+ byte
  tags); these values are never served by the pure-VM backend itself.
- `argon2_security_profile()` returns a stable machine-readable security
  descriptor including `production_ready: no`,
  `constant_time_guarantee: no`, `memory_zeroization_guarantee: no`, retained
  secret-material categories, and zeroization guidance.
- `argon2_wipe(values)` fails closed with a structured `unsupported` error for
  every input because immutable Redblue values cannot be erased in place and no
  in-place erasure or zeroization guarantee is available.
- `argon2_non_erasure_zero_copy(values)` is the explicitly named non-erasure
  hygiene helper: it returns a fresh zero-filled flat list and does not mutate
  or scrub the immutable input. Each top-level byte contributes one scalar
  zero, and each top-level nested byte list is validated (its elements count
  toward the 65536-entry cap) but flattened to a single scalar zero in the
  returned list; deeper nesting is rejected. Non-list inputs (including secret
  text) fail closed with a structured `bad_type` error; combined lists over
  65536 entries fail closed with a structured `too_long` error. This return
  value is not erasure proof and must not be used as one.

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

### `argon2_decode(encoded)`, `argon2_decode_inspect(encoded)`, `argon2_legacy_tag_policy()`, and `argon2_encode(type, m_cost, t_cost, parallelism, salt, tag)`

These pure-VM helpers are exported by `crypto_argon2_non_production` only.
Decode a PHC string to a record with `type`, `version`, `m_cost`, `t_cost`,
`parallelism`, `salt`, and `tag`, or encode a tag into a PHC string. Decoding
rejects malformed fields, unsupported versions, impossible base64, invalid
costs, short salts, and short or oversized tags with catchable package errors
whose runtime messages contain `crypto_argon2: <error_code>: <detail>`.
Historical 4..15-byte tags and historical PHC version forms (`v=16` or a
versionless record, reported as version 16 with `version_present: no`) are
accepted only for decode-only inspection. Decoded historical records report
`historical_version: yes`, `verification_supported: no`, and
`encoding_supported: no`; `argon2_verify` remains fail-closed to `v=19` and
hashing/encoding always emit `v=19`. `argon2_decode_inspect(encoded)` returns
explicit `profile: "decode-only-inspection"`, `legacy_short_tag`,
`historical_version`, `verification_supported`, `encoding_supported`, and
`tag_length` fields, and `argon2_legacy_tag_policy()` publishes the tag
contract machine-readably. Such tags cannot be re-encoded or
verified, even when a caller passes `min_tag_length` below 16 (which is
rejected as invalid verifier configuration).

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
  byte tags can still be decoded for inspection via `argon2_decode` /
  `argon2_decode_inspect`, but hashing and encoding reject them and verification
  refuses them, including when a caller passes a `min_tag_length` below 16
  (which is rejected with `no`).
- Hashing, validation, encoding, and verification admission enforce a combined
  memory-time fill budget of `m_cost * t_cost <= 96` in addition to the
  individual ceilings (the RFC 9106 32 KiB x 3-pass vector sits at this bound).
  A second total work budget is accounted in real primitive operations rather
  than pseudo-work units: `96` units per BLAKE2b compression, `128` units per
  Argon2 fill block, worst-case address-generation fill blocks per lane/pass,
  `256` units per allocated/copied block, exact H0 compression count, and exact
  H' output compression count. This is a **primitive-only** budget, not a
  canonical total VM-step count: deterministic text-to-UTF-8 conversion,
  byte-sequence copy/validation, H0 buffer chain assembly, and the fixed
  4096-iteration tag comparison are bounded by the hard input/tag caps but are
  not each charged as individual work units. The canonical primitive total for
  `(m,t,p,salt-length,output-length)` must not exceed `max_total_work_units`
  (`212000`); this admits the RFC 9106 `m=32,t=3,p=4` vector (204992 with
  worst-case H0 reservation) and the maximum-salt `m=64,t=1,p=4` execution
  boundary (201664), while rejecting over-cap adversarial metadata such as
  `m=64,t=1,p=6` (214848) or a 4096-byte tag at the near-boundary `m=64,p=4`
  configuration (213760). Every execution API path (validate, encode, hash,
  verify) charges the same canonical worst-case 65536-byte password, secret,
  and associated-data envelope through `_a2_budget_h0_input_bytes`; concrete
  input lengths are validated/capped separately but never discount the
  reservation. Encode (which hashes no password) and verify (which may observe
  real or maximum-length inputs) therefore agree on admission for the same
  `m,t,p,salt-length,output-length` configuration. An `ok: yes` preflight
  therefore holds for every accepted input length, not just the exact short
  inputs used in a particular call.
  Bounded structural PHC decoding (`argon2_decode` / `argon2_decode_inspect`)
  is intentionally separated from execution admission: it applies syntax,
  base64, salt/tag, and safe parser/decimal structural bounds, so historical
  large-cost metadata such as `$argon2id$v=16$m=19456,t=2,p=1$...` remains
  inspectable, while `argon2_verify`, hashing, validation, and encoding still
  enforce the execution ceilings and budgets fail-closed. Decoded capability
  metadata (`encoding_supported`, `verification_supported`, plus explicit
  `default_encoding_supported` / `default_verification_supported` aliases and
  policy echo fields) is computed from the same full execution-admission
  predicates as actual `argon2_encode` and default `argon2_verify`, so
  oversized/over-budget records report `no` instead of overclaiming support.
  Callers that override verification ceilings/floors via `argon2_verify`
  should consult those explicit caller arguments; the record metadata only
  describes the default policy.
  Extreme parallelism such as `m=32768,t=1,p=4096`, maximum-size optional
  inputs, or oversized H0 inputs are rejected before allocation on execution
  paths rather than exceeding the pure-Redblue step budget. During block filling, lanes within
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
  re-encoded. Text inputs use one centralized bounded UTF-8 conversion path
  (chunked at `min(8192, floor(max_bytes/4))` characters with surrogate-pair
  boundary retry and caught conversion errors) shared by hashing, validation,
  encoding, decoding, and verification; invalid/unconvertible text fails closed
  with a structured error, while lone-surrogate/invalid byte sequences are only
  accepted through explicit byte-list inputs and are never materialized as text
  or silently normalized.
- Parameter validation rejects missing or undersized memory, excessive time or
  memory costs, zero iterations, invalid lanes, missing or overlong salts, short
  or oversized outputs, non-byte data, non-finite numbers, fractional or
  non-integral costs, and work beyond the implementation budgets before
  allocation. Regression suites cover runtime NaN/+/-Infinity construction
  probes in every numeric/option slot, host-independent non-finite markers,
  and huge finite floats (`1e308` / `-1e308`) across cost, byte-list, type,
  mode, and verification-policy arguments.
- Verification uses a best-effort fixed-budget byte comparison (no early exit
  and a loop count independent of tag lengths) and returns `no` instead of
  raising an error for malformed PHC strings, wrong versions, bad base64,
  missing fields, weak tags, wrong secrets, or wrong associated data. Because
  the Redblue interpreter is not a hardware constant-time execution model,
  tamper/wrong-password tests cover correctness only and are not side-channel
  coverage; use a native backend where side-channel resistance is required.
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
