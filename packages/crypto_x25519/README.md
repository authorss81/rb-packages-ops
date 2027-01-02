# crypto_x25519

> **Production quarantine (normative):** this package is a **pure-Redblue
> non-production implementation**. It implements correct, fail-closed RFC 7748
> X25519 semantics and fixed-schedule fixed-width internal arithmetic cores, but
> Redblue provides no audited native constant-time backend, no interpreter
> timing guarantee, no branchlessness guarantee, and no secret zeroization. Do not present it as production
> X25519. Query `x25519_security_boundary()` at runtime, or call
> `x25519_require_production_safe()`, which always fails closed. The
> `x25519_production_*` entry points (including
> `x25519_production_keypair_random()`) route through the fail-closed
> `x25519_require_constant_time_capability()` gate before validating or touching
> any key material or entropy source, so production callers cannot accidentally
> execute the pure-VM backend through them. Unprefixed legacy names
> (`x25519`, `x25519_base`, `x25519_keypair`, `x25519_keypair_random`, and the
> remaining legacy compatibility aliases) remain callable only for RFC 7748
> vector/diagnostic compatibility and are explicitly reported by
> `x25519_security_boundary()` as blocked production paths. `x25519_constant_time_capability()` never mints
> a capability in pure Redblue and `x25519_constant_time_backend_status()`
> reports `available: no`. Production deployments must supply and call an
> audited platform-native constant-time X25519 backend with documented secret
> zeroization.
>
> Deterministic entropy/keypair test seams are permanently disabled: pure
> Redblue has no unforgeable test-process signal, so no argv, `/proc`, or
> environment heuristic is trusted. `x25519_test_seam_capability()` always fails
> closed and the static marker record is never accepted. Production key
> generation is gated by `x25519_os_random_capability_probe()`, which probes the
> runtime getrandom-backed canonical v4 `uuid.generate()` ABI and fails closed
> before sampling if the provider is unavailable, malformed, or repeats samples.

RFC 7748 X25519 key agreement written in pure Redblue. The package performs
X25519 scalar multiplication with scalar clamping, Montgomery-ladder
evaluation, canonical reduction modulo `2^255 - 19`, RFC masking of the peer
u-coordinate, and rejection of all-zero low-order shared secrets. It uses only
Redblue integers and lists, with no FFI, native extensions, external processes,
or big-number placeholders.

## Install and import

The package publishes its module from `src/crypto_x25519.rbl`, which is also
the entry point used by `rb test` and `rb run` from the package directory.

```redblue
import crypto_x25519 to X
```

All key, scalar, and coordinate arguments accept a list of 32 whole numbers
from `0` to `255` or raw UTF-8 text that encodes to exactly 32 bytes. Explicit
forms `{hex: "..."}` (64 hexadecimal characters for 32 bytes), `{text: "..."}`
(raw UTF-8 text that must encode to exactly 32 bytes), and `{bytes: [...]}`
are also accepted.

> **Single unconditional text policy.** Plain text is always raw UTF-8 material
> and is never implicitly interpreted as hexadecimal. A 32-character
> hex-looking string is raw ASCII bytes, while a 64-character hex-looking
> string is 64 bytes and is rejected as the wrong length. Hexadecimal keys
> must always use the explicit `{hex: "..."}` record form; raw material may use
> plain text or `{text: "..."}` / `{bytes: [...]}`.

Inputs are length-checked before any copying or full conversion.
Results are always 32-byte lists, so they can be passed directly to
`hex.encode`.

## Required API

### `x25519_clamp_scalar(scalar)`

Clears the low three bits of the first byte, clears the most significant bit of
the last byte, and sets the second-most-significant bit of the last byte, as
required by RFC 7748. Clamping is idempotent.

```redblue
expect hex.encode(X.x25519_clamp_scalar(hex.decode("a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4"))) to be "a046e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449a44"
```

### `x25519_base(scalar)`

Clamps `scalar` and multiplies the Curve25519 base point `u = 9`, returning the
32-byte public key.

```redblue
set alice_private to hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a")
expect hex.encode(X.x25519_base(alice_private)) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
```

### `x25519(scalar, peer_public_key)`

Clamps `scalar`, masks the most significant bit of the peer u-coordinate,
reduces non-canonical coordinates modulo `2^255 - 19`, and returns the 32-byte
shared secret. A low-order peer key produces an all-zero result, which is
reported as a catchable `crypto_x25519:` error instead of being returned.

```redblue
set bob_public to hex.decode("de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f")
expect hex.encode(X.x25519(alice_private, bob_public)) to be "4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742"
```

### `x25519_keypair(seed)` and `x25519_keypair_random()`

`x25519_keypair(seed)` requires an explicit 32-byte seed and returns a record
with `private_key`, `secret_key`, and `seed` (the raw 32-byte input), `scalar`,
`clamped_scalar`, and `private_key_clamped` (the clamped scalar), plus
`public_key` and `pub` (the Curve25519 public key). Every alias field is an
independent copy of the validated raw, clamped, or public value list, and the
caller-supplied seed is copied, so mutating one alias binding cannot affect
sibling aliases or the caller's input. A nil/missing seed fails closed with a
catchable error rather than silently generating random material; use
`x25519_keypair_random()` when fresh operating-system randomness is desired.

`x25519_keypair_random()` derives 32 bytes via SHA-256 from operating-system
CSPRNG random UUID samples. Module import does not call `uuid.generate()` or
touch any host entropy binding: the test-seam marker is a static non-secret
string, and the host CSPRNG is queried lazily inside a guarded retry only when
a random API is invoked. If the binding is unavailable or raises at call time,
the random API fails closed with a sanitized `crypto_x25519:` error instead of
failing module import. The live path requires strictly canonical UUIDv4 output;
there is no `uuid_generate()` fallback because that API is not guaranteed
CSPRNG-backed across hosts and may emit predictable time/MAC-based UUIDv1
values. Four independent v4 samples are validated structurally (exact sample
count, canonical v4 UUID shape, case-insensitive distinctness, raw hexadecimal
shape) and hashed as lowercase canonical hex with SHA-256; malformed, non-v4,
missing, extra, or repeated samples fail closed and are retried a bounded
number of times. Canonical UUID validation is strict lowercase v4 in every
entropy and canonicalization helper, so helpers such as
`_x_uuid_hex_from_valid_text` cannot canonicalize weak v1/time/MAC UUIDs; the
lower-level `_x_is_uuid_text(value, strict_v4)` structural seam honors its mode
but its non-v4 mode is never used for entropy canonicalization. No ad-hoc statistical entropy-health screening is applied
to valid CSPRNG output; trust still rests indirectly on the host
getrandom(2)/arc4random/BCryptGenRandom binding behind `uuid.generate()`, which
is why this package remains explicitly quarantined from production use. The
contract reports `entropy_health_check: no`, `statistical_screening_enabled: no`,
`entropy_health_check_is_proof: no`, `direct_os_csprng_binding: no`, and
`module_import_requires_uuid_binding: no`. The `_x_secure_random_from`,
`_x_secure_random_bytes_from`, and `_x_secure_random_check` deterministic seams
keep the same strict canonical-v4 contract for fixed vectors and
failure-injection tests, without bypassing validation, and require a per-call
test-only capability from `x25519_test_seam_capability(...)`; because pure
Redblue has no unforgeable runtime test signal, that capability is permanently
disabled and omitted, malformed, or forged capabilities fail closed before
sample inspection. The static non-secret marker record is never accepted. Live
samples use `_x_secure_random_check_live`, which is also strict canonical v4 and
rejects predictable UUID versions, and `_x_os_random_uuid_from` rejects padded,
trimmed, uppercase, or otherwise non-canonical host output without trimming. A supplied seed must be exactly 32 bytes and is
stored unmodified; clamping is applied when the key is used and is also exposed
in `scalar`.

```redblue
set keypair to X.x25519_keypair(hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"))
expect hex.encode(keypair.public_key) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
expect keypair.private_key to be keypair.seed
```

### `x25519_is_all_zero(value)` and `x25519_is_all_zero_total(value)`

`x25519_is_all_zero(value)` returns `yes` when `value` is an exactly 32-byte
list, raw UTF-8 text encoding to exactly 32 bytes, or a validated `{hex:...}`,
`{text:...}`, or `{bytes:...}` record encoding exactly 32 bytes, and `no` for a
valid non-zero value. A 32-character string is always raw UTF-8 text, even when
its characters are hexadecimal (so an ASCII `"0000..."` string is accepted as
raw text and returns `no`, because ASCII `0` is byte 48, not byte zero), and
plain 64-character hexadecimal strings are never implicitly decoded. The
predicate fails closed: malformed, wrong-width, non-byte, conflicting-record,
or unsupported inputs raise a catchable `crypto_x25519:` error instead of
returning `no`, so `if not x25519_is_all_zero(secret)` is safe as a standalone
rejection guard.

`x25519_is_all_zero_total(value)` is the explicitly named legacy total/raw
predicate: it returns `no` for malformed, wrong-width, or record inputs
without raising, and never scans invalid containers. Use it only when a
non-raising raw probe is specifically required; the public `x25519()` path
continues to use `_x_shared_secret_rejected` / `_x_shared_secret_rejection_reason`
for fail-closed rejection decisions.

```redblue
expect X.x25519_is_all_zero(hex.decode("0000000000000000000000000000000000000000000000000000000000000000")) to be yes
expect X.x25519_is_all_zero_total([0, 0, 0]) to be no
```

## Behavior and errors

- Error contract: the exported key-agreement, scalar-clamping, and keypair
  functions raise catchable `crypto_x25519:` runtime errors for invalid types,
  shapes, lengths, ranges, record conflicts, low-order all-zero shared
  secrets, and entropy failures; they do not return `nothing` as a success
  sentinel. `x25519_is_all_zero` also fails closed and raises on malformed
  input; `x25519_is_all_zero_total` is the explicit non-raising raw companion.
  Module-visible internal
  helpers are exported test/hot-path seams for callers that need direct
  coverage of the exact arithmetic and validation boundaries: most validate
  their exact inputs and raise via the same `_x_fail` helper, while a few
  defensive internal guards return `nothing` only if an internal invariant is
  unexpectedly violated. Internal callers treat `nothing` as failure and fail
  closed, and callers should not rely on these internal helper signatures as
  stable API.
- Scalars and peer coordinates must be exactly 32 bytes; malformed lengths,
  fractional or out-of-range byte values, and unsupported argument types raise
  catchable `crypto_x25519:` errors.
- The most significant bit of the peer u-coordinate is ignored per RFC 7748;
  non-canonical coordinates are reduced modulo `2^255 - 19` before use.
- All-zero shared secrets from low-order or invalid peer keys are rejected with
  a catchable error.
- Scalar clamping is applied inside `x25519` and `x25519_base`, and is
  idempotent when applied explicitly.
- Field arithmetic uses 11 base-`2^24` limbs. All products stay exact in
  Redblue numeric arithmetic. Carry normalization is fixed-width: a validated
  N-limb coefficient list always yields exactly N + 2 bounded limbs, with a
  fixed number of carry rounds and fail-closed overflow instead of a
  magnitude-dependent continuation loop. Scalar and product reductions use
  fixed round schedules and fixed intermediate widths (13 -> 12 limbs for
  scalar products; 23 -> 13 -> 12 limbs for 21-coefficient products) before a
  fixed 12-limb fold feeds a fixed 11-limb conditional subtraction, so no
  carry/reduction loop count or limb-list shape depends on secret coefficient
  magnitudes. Every reachable limb helper validates its input shape and integer
  bounds, returns whole limbs in `[0, _x_base)`, and fails closed instead of
  indexing, truncating, or accepting coefficients above the exactness bound
  `(2^24 - 1) * 2^29` (including `_x_scale_limbs`/`_x_mul_scalar`, which
  additionally reject scale factors above `2^29`). The Montgomery ladder uses
  fixed 255 iterations and arithmetic conditional swaps rather than branching
  on scalar bits. Direct compatibility wrappers `_x_fold_255` and
  `_x_cond_sub_p` still accept either 11 or 12 limb input shapes; that branch is
  on the explicit caller-provided container width, while the scalar
  multiplication path always passes fixed widths. What remains
  interpreter-dependent: Redblue makes no formal constant-time guarantee and
  the interpreter does not promise data-independent execution timing, so fixed
  loop counts and fixed list widths reduce algorithmic leakage but do not prove
  timing invariance of the interpreter itself.
- The Montgomery ladder hot path (`_x_ladder_branchless`) fixes the 255-step
  algorithmic schedule and uses arithmetic conditional swaps, but makes no
  branchless or constant-time guarantee. Entry validation occurs at every
  module-visible boundary: `_x_ladder_branchless` validates the 32 clamped
  scalar bytes and canonical `u` coordinate, every module-visible
  `_x_bl_*`/`_x_blc_*`/`*_noguard` helper and every `_x_hot_*_core` validates
  its exact limb widths, finite/integer ranges, canonicality, counts, factors,
  and swap bits at entry, and malformed direct calls fail closed with
  sanitized `crypto_x25519:` diagnostics. Public `x25519`/`x25519_base` decode
  32-byte peer coordinates per RFC 7748: the high bit of the last byte is
  masked and non-canonical values are reduced modulo `p = 2^255 - 19` before
  entering the ladder. Module-visible internal ladder seams
  (`_x_ladder_branchless`, `_x_ladder_core`, `_x_bl_ladder_run`, and the
  guarded `_x_blc_*` cores) enforce a stricter internal contract requiring an
  already canonical 11-limb field element strictly below `p`;
  non-canonical limb inputs fail closed there by design.
  `x25519_coordinate_decoding_contract()` publishes both sides of this
  contract. Because Redblue has no module privacy every reachable seam
  enforces its own public boundary directly: hot reduction/fold cores reject
  non-zero residual carries and extra-limb overflow fail-closed instead of
  discarding them, and every hot core fails closed on malformed inputs.
  `_x_ladder_hot_path_contract()` honestly reports
  `validation_in_hot_path: yes` (the internal arithmetic helpers validate
  every call because they are module-visible), `truly_branchless_core:
  "none"`, `branchless_core_claimed: no`, `secret_rejection_branchless: no`,
  `record_validation_uses_branchless_ladder: no`,
  `secret_dependent_branches:
  "boundary_entry_validation_guards_are_value_dependent_and_runtime_timing_is_not_guaranteed"`,
  `native_constant_time_binding: no`, `interpreter_timing_guaranteed: no`,
  and `constant_time_verified: no`. `_x_constant_time_limitations()` reports
  `secret_value_branches_in_branchless_internal_cores: yes` alongside the
  residual interpreter/allocator/native-backend risks. There is no
  caller-supplied seal or bypass token on the arithmetic cores: every
  `_x_hot_*_core` and `_x_hot_*_core_impl` validates its own boundary on every
  call. The enforceable properties are fixed loop counts, fixed-width
  reductions, arithmetic conditional swaps, and fail-closed invariant checks,
  never interpreter timing or branchlessness.

- Production boundary: `x25519_security_boundary()` returns
  `classification: "non-production-pure-vm"`, `production_ready: no`,
  `production_api_demoted: yes`, `production_secret_use_allowed: no`,
  `native_constant_time_backend_bundled: no`,
  `native_constant_time_backend_required: yes`, and the production guard name.
  `x25519_hardened_backend_available()` returns `no`,
  `x25519_hardened_backend_requirement()` describes the required audited native
  backend properties, and `x25519_require_production_safe()` always raises a
  fail-closed `crypto_x25519:` error. The `x25519_production_shared_secret`,
  `x25519_production_public_key`, `x25519_production_keypair`, and
  `x25519_production_keypair_random` entry points call that gate before any
  argument validation, scalar work, or entropy work.
  The boundary record also advertises `legacy_api_contract` and
  `secret_hygiene_contract` names, `zeroization_supported: no`, and
  `secret_wipe_helper: "x25519_zero_replacement"`, `legacy_wipe_alias: "x25519_wipe"`, and `legacy_wipe_alias_status: "disabled_fail_closed"`. The legacy unprefixed API remains
  available only for non-production testing, RFC 7748 reference vectors, and
  interoperability diagnostics; `x25519_legacy_api_contract()` records that
  status and why legacy entry points remain callable in a module-privacy-free
  runtime.
- `x25519_is_all_zero` accepts exactly 32 bytes, raw UTF-8 text encoding to
  exactly 32 bytes, or validated `{hex:...}`/`{text:...}`/`{bytes:...}` records
  encoding exactly 32 bytes, and raises for short, oversized, malformed,
  conflicting, unknown-field, or unsupported containers; plain text is never
  implicitly hexadecimal; `x25519_is_all_zero_total` is the explicit
  non-raising raw companion. Scalar multiplication uses a fail-closed rejection check whose
  reason distinguishes malformed/wrong-width/non-byte ladder output from a
  genuine low-order all-zero shared secret instead of conflating the causes.
- Hex validation (`_x_is_hex_text`) rejects text longer than 128 characters
  before allocating or scanning bytes, and numeric helpers (`_x_between_mask`,
  `_x_hex_nibble`) fail closed to `0` for non-numbers and inverted bounds
  rather than raising or producing a truthy mask.
- Secret alias equality uses a fixed-length accumulator comparison with
  per-byte validation and an aggregate equality check; keypair records are
  rejected unless all aliases agree and the public key
  matches the Curve25519 base-point multiplication of the clamped scalar.
  Record arguments are resolved once per call, so validation adds at most one
  base-point ladder before the requested operation.
- Random seams share one strict structural validation contract (exact sample
  count, canonical v4 UUID shape, case-insensitive distinctness, raw
  hexadecimal shape, and SHA-256 derivation of 32 bytes). The production
  keypair path draws exactly four independent canonical v4 UUIDs (128 bits each)
  from the host getrandom-backed CSPRNG binding via a lazily evaluated
  `uuid.generate()` call and hashes their raw lowercase hex encoding with
  SHA-256; the deterministic/live compatibility seam draws exactly three v4
  UUIDs. The production host sampler and validator live in a nested
  module-private core inside `_x_host_random_bytes_result`, so no top-level
  unguarded helper accepts caller-supplied entropy and the production path
  never consumes a caller-supplied sample list or capability. There is no
  ad-hoc statistical screening (no distinct-byte floor, mean window,
  residue/octant screen, repeated-half or adjacent-step screen). The accepted
  sample-count contract is 1..4 (4 * 16 = 64 bytes, the fixed-width hex parser
  maximum); counts 5..16 fail closed as invalid sample-count contracts instead
  of being accepted and then misreported as malformed hex. Canonical UUID
  validation is strict lowercase v4-only: `_x_is_canonical_uuid_text`,
  `_x_is_uuid_v4_text`, `_x_uuid_hex_from_valid_text`, and every downstream
  entropy caller reject versions 1-3 and 5-8, uppercase text, padding, and
  non-RFC variants. The lower-level `_x_is_uuid_text(value, strict_v4)` seam
  honors its mode: `strict_v4: yes` requires v4, while `strict_v4: no`
  structurally accepts RFC versions 1-8 but is never used for entropy
  canonicalization. The
  legacy `min_distinct` parameter is retained for call compatibility but has no
  acceptance effect and must still be finite.
- Every deterministic entropy/keypair seam and module-visible validation helper
  (`_x_random_samples_validate`, `_x_random_samples_check`,
  `_x_secure_random_check_mode`, `_x_secure_random_check`,
  `_x_secure_random_check_live`, `_x_secure_random_from`,
  `_x_secure_random_bytes_from`, `_x_os_random_bytes_validate`,
  `_x_os_random_bytes_check`, `_x_os_random_bytes_from`, and
  `_x_keypair_from_raw`) requires an explicit per-call test-only capability
  with the exact scope `test-only-non-production-seams`; omitted, malformed, or
  forged capabilities fail closed before any caller material is inspected.
  `x25519_test_seam_capability` never mints this marker (deterministic seams are
  permanently disabled without an unforgeable test-runner signal), and the
  contract reports `capability_publicly_mintable: no` and
  `capability_provides_security_isolation: no`. Internal-seam entry points are
  permanently closed for every caller. Malformed, non-v4, duplicate, or
  wrong-count host samples are retried a bounded number of times and then fail
  closed. Caller-supplied `source`/`unit` diagnostic strings are rendered
  through the bounded printable-ASCII sanitizer (`_x_diag_text`, 64-character
  cap) before interpolation; non-text values fail closed with fixed short
  reasons. Candidate UUID text passed to `_x_os_random_uuid_from` is
  length-bounded to 128 characters and must be exact canonical lowercase v4
  text; padded, trimmed, uppercase, or weak-version values are rejected without
  trimming. Keypair construction from
  raw bytes is exposed as `_x_keypair_from_raw` for deterministic tests behind
  the same explicit test-only capability guard; it and
  `_x_keypair_record_parts` are documented internal seams because Redblue has
  no module privacy modifier. Public keypair generation inlines its validated
  seed-to-keypair construction rather than exposing an unguarded raw
  construction core. Record capability and shape validation use exact record
  comparisons directly instead of materializing `keys(record)` lists, so
  hostile wide records fail closed without field-name list allocation before
  the 16-field bound is applied.

- Module-visible arithmetic cores and raw loop helpers (`_x_fold_255_fixed`,
  `_x_reduce_*_fixed`, `_x_mul_scalar_fast_core`, `_x_cond_sub_p_11` and
  `_x_cond_sub_p_11_fast*`, `_x_encode_limbs` and `_x_encode_limbs_ladder`,
  `_x_sq_n_loop`, `_x_fold_255_fixed_loop`, `_x_mul_scalar_loop`, and the other
  `*_loop`/`*_core` helpers) enforce their exact shapes, finite/integer limb
  bounds, canonicality where promised, and bounded loop counts directly, not
  only in convenience wrappers. The `*_unchecked` primitives are ladder-only
  fixed-schedule cores; each one still enforces its public-shape precondition
  guard (list width, whole-number limb/coefficient range, bounded count/factor/
  swap bit) and fixed-width carry/fold/canonicality invariants before emitting a
  result, and fails closed on malformed direct calls instead of relying on
  index/type errors or silently truncating. `_x_fold_255_fixed_unchecked` and
  the shared 21-coefficient product reduction enforce zero residual carry, the
  fixed 12-limb width with zero top limb, and canonical output; scalar
  reduction shares its checked body with `_x_reduce_scalar_loop`.
  `_x_encode_limbs` and `_x_encode_limbs_ladder` reject non-canonical limbs
  instead of truncating them; every module-visible ladder encoder
  (`_x_encode_limbs_ladder_unchecked`, `_x_encode_limbs_ladder_core`,
  `_x_encode_limbs_ladder_raw`, and `_x_encode_limbs_ladder`) fails closed on
  values at or above `p` or `2^255`, matching the maintained canonical encoder.
  `_x_ladder` parses its scalar through the same key parser as `x25519`, so
  plain text is raw UTF-8 identically and implicit hexadecimal is rejected.
  Public record validation never calls `keys(record)` on caller-controlled
  records: `_x_key_bytes`, `_x_is_material_record`, `_x_is_keypair_record`,
  `_x_scalar_value`, and `_x_public_value` probe only known canonical fields
  and verify exact shapes with constant-count equality, so oversized arbitrary
  records fail closed before any field enumeration. The module-visible
  `_x_bounded_record_names` compatibility seam likewise recognizes only known
  exact shapes with constant probes and returns `nothing` for all others. `_x_cond_sub_p_11_fast`/`_x_cond_sub_p_11_fast_core`
  route through the canonicalizing fold so bounded inputs at or above `2p`
  cannot escape non-canonical. `_x_ladder` canonicalizes its `u` input at the
  boundary and copies its `_x_one`/`_x_zero` constants instead of aliasing
  module constants.
  `_x_mul_loop`, `_x_sq_loop`, `_x_add_raw_loop`, `_x_sub_raw_loop`,
  `_x_cond_sub_loop`, `_x_carry_fixed_loop`, `_x_reduce_product_loop`,
  `_x_reduce_scalar_loop`, `_x_cswap_loop`, `_x_data_bit_fast_core`, and every
  module-visible `_x_reduce_*` helper validate shapes, finite integer ranges,
  bits, and canonicality where promised and fail closed on malformed input.
  `_x_add_canonical_loop` and `_x_sub_canonical_loop` require canonical
  operands and verify canonical outputs. `_x_hex_parse`, `_x_hex_bytes`, and
  `_x_material_bytes` validate their declared `expected` byte width as a whole
  number in `[1, 64]`. Numeric byte and all-zero masks are evaluated with
  arithmetic-only `_x_bl_nonzero_mask`, `_x_bl_nonneg_mask`, and
  `_x_bl_byte_mask` helpers (no value-dependent `if` branches), while the
  fixed-width all-zero scan accumulates byte squares in a separate numeric loop
  over validated bytes; keypair alias and public-key consistency checks use
  `_x_bl_bytes_equal`, `_x_bl_clamp_bytes`, and the fixed-schedule ladder
  core. This reduces some source-level branches but still makes no
  branchlessness or interpreter-level constant-time claim. Secret byte and limb validation paths (`_x_is_byte`,
  `_x_material_bytes`, `_x_validate_limbs`, `_x_validate_field_limbs`,
  `_x_validate_bounded_limbs`, `_x_validate_coeffs`, `_x_guard_limbs`,
  `_x_guard_canonical_field`, `_x_guard_below_2p_field`, and
  `_x_is_canonical_ok`) aggregate validity through arithmetic masks and
  fixed-schedule subtraction borrows, then branch once on the aggregate
  failure result; diagnostic indices are computed arithmetically without
  branch-per-byte/per-limb value tests. `_x_validate_limbs` enforces the strict
  base-`2^24` bound (`limb < 16777216`) and rejects huge finite values such as
  `1.0e308` instead of admitting values that would overflow limb arithmetic.
  Byte outputs normalize IEEE-754 negative zero to positive zero. These
  source-level mask properties are not a bytecode- or interpreter-level
  constant-time guarantee (`constant_time_verified: no`); timing validation
  requires an audited native backend and the pure-VM entry points remain
  non-production. The `*_fast_core` hot-path functions are documented
  non-production seams: they and their module-visible internal helpers
  validate inputs at entry, and no branchlessness or constant-time property is
  claimed. `_x_ladder_hot_path_contract()` reports
  `secret_rejection_branchless: no`,
  `secret_rejection_core: "_x_bl_byte_mask"`,
  `secret_rejection_arithmetic_masks` (the three arithmetic mask helpers), and
  `record_validation_uses_branchless_ladder: no`: arithmetic masks reduce
  source-level branches but do not establish constant-time or branchless
  execution.
- Known limitation: Redblue provides no explicit secret-zeroization or secure
  memory-wiping primitive for lists/strings, and interpreter garbage collection
  timing is not under package control. Key material copies created by
  `_x_keypair_from_raw`/`x25519_keypair` and Montgomery-ladder locals remain in
  process memory until collected or the process exits. `x25519_zeroization_supported()`
  returns `no`; `x25519_zero_replacement(list)` returns a fresh zero-filled
  list of the same bounded length without erasing its input, cannot scrub the
  original immutable value or GC memory, and rejects non-list secrets.
  `x25519_wipe(list)` is retained only as a disabled legacy name: it fails
  closed with a `crypto_x25519:` error instead of returning a non-destructive
  zero replacement, so callers must use `x25519_zero_replacement` explicitly.
  Keypair records expose six compatibility secret alias fields and two public
  alias fields built from the same validated raw/clamped/public value lists
  without construction-time active secret copies; callers should still avoid
  retaining keypair records longer than necessary.
  `x25519_secret_hygiene_contract()` describes these limits.
  Callers with strict memory-disclosure requirements should account for this at
  the runtime/host level.
- Hex validation/decoding (`_x_hex_nibble`, `_x_hex_parse`,
  `_x_is_hex_text`) and the range helper `_x_between_mask` use explicit Redblue
  comparisons. `_x_ge0_mask`, `_x_le0_mask`, `_x_nz_mask`, and
  `_x_is_byte_mask` delegate numeric evaluation to arithmetic-only `_x_bl_*`
  masks, but they are still not advertised as constant-time at the bytecode or
  interpreter level. These helpers scan every character/byte and return
  aggregate validity without a formal constant-time claim. Callers requiring
  timing guarantees should account for the interpreter itself.
- The seven legacy pure-VM API functions (`x25519_clamp_scalar`,
  `x25519_is_all_zero`, `x25519_is_all_zero_total`, `x25519`, `x25519_base`,
  `x25519_keypair`, and `x25519_keypair_random`) are exported for
  non-production reference/testing use, alongside the fail-closed production
  policy surface (`x25519_security_boundary`, `x25519_require_production_safe`,
  `x25519_hardened_backend_available`, `x25519_hardened_backend_requirement`,
  `x25519_production_secret_use_allowed`, `x25519_production_shared_secret`,
  `x25519_production_public_key`, and `x25519_production_keypair`), plus the
  non-erasure hygiene/policy helpers (`x25519_zero_replacement`, `x25519_wipe`,
  `x25519_zeroization_supported`, `x25519_secret_hygiene_contract`,
  `x25519_legacy_api_contract`, `x25519_coordinate_decoding_contract`, and
  `x25519_random_source_contract`), together with the module-visible internal
  seam helpers exercised by the package tests; implementation constants are module-level
  immutable `constant` values. The legacy contract explicitly states that
  pure-VM validation is not constant-time
  (`secret_validation_constant_time_claim: no`), and the security boundary
  continues to deny production use and native constant-time guarantees.

## Attribution

The behavior follows RFC 7748. API shapes and edge-case handling are modeled on
Go `x/crypto/curve25519` (BSD-3-Clause), libsodium `crypto_scalarmult` (ISC),
Monocypher (BSD-2-Clause/CC0), and the Rust `curve25519-dalek` x25519 module
(BSD-3-Clause). The implementation is original pure Redblue.
