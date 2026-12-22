# crypto_x25519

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
from `0` to `255`, 64-character hexadecimal text, or 32 ASCII bytes of text.
Ambiguous encodings must be made explicit with `{hex: "..."}`, `{text: "..."}`
(the text is UTF-8 encoded and must be exactly 32 bytes), or `{bytes: [...]}`.

> **Warning: length-based text ambiguity.** A plain 64-character text value
> is always interpreted as a 32-byte hexadecimal key when every character is
> hexadecimal. If it contains any non-hex character, it raises instead of
> falling back to raw text. A plain 32-character text value whose characters
> all look hexadecimal is likewise rejected as ambiguous. Always use explicit
> `{hex: "..."}` for hexadecimal keys and `{bytes: [...]}` or `{text: "..."}`
> for raw 32-byte material; never pass secret material as ambiguous implicit
> text.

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

### `x25519_keypair(seed)`

Returns a record with `private_key`, `secret_key`, and `seed` (the raw 32-byte
input), `scalar`, `clamped_scalar`, and `private_key_clamped` (the clamped
scalar), plus `public_key` and `public` (the Curve25519 public key). Each field
is an independent copy. When `seed` is omitted, 32 bytes are derived via
SHA-256 from operating-system CSPRNG random UUID samples. The live path reads
`/proc/sys/kernel/random/uuid` (the Linux kernel CSPRNG text interface) and
requires strictly canonical UUIDv4 output; there is no `uuid_generate()`
fallback because that API is not guaranteed CSPRNG-backed across hosts and may
emit predictable time/MAC-based UUIDv1 values. Three distinct v4 samples are
hashed as lowercase canonical hex with SHA-256; malformed, non-v4, missing,
extra, or repeated samples fail closed and are retried a bounded number of
times. The `_x_secure_random_from`, `_x_secure_random_bytes_from`, and
`_x_secure_random_check` deterministic seams keep the same strict canonical-v4
contract for fixed vectors and failure-injection tests, without bypassing
validation. Live samples use `_x_secure_random_check_live`, which is also
strict canonical v4 and rejects predictable UUID versions. A supplied seed
must be exactly 32 bytes and is stored unmodified; clamping is applied when the
key is used and is also exposed in `scalar`.

```redblue
set keypair to X.x25519_keypair(hex.decode("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"))
expect hex.encode(keypair.public_key) to be "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
expect keypair.private_key to be keypair.seed
```

### `x25519_is_all_zero(value)`

Returns `yes` when `value` is an exactly 32-byte list, text, or 64-character
hexadecimal text whose bytes are all zero, and `no` otherwise. A 32-character
hex-looking string is ambiguous (raw 32-byte text versus a 16-byte hex form) and
is therefore reported as `no` rather than being guessed. This predicate is
deliberately total and never raises, so it differs from the key-parsing entry
points (`x25519`, `x25519_base`, `x25519_clamp_scalar`, `x25519_keypair`),
which reject that same ambiguous implicit text with a catchable error; use
explicit records with this predicate too if you need to avoid the ambiguity.
Shorter or longer
containers are rejected without scanning. Explicit `{hex:...}`, `{text:...}`,
and `{bytes:...}` records are intentionally not unwrapped by this predicate and
return `no`; pass the record's contained list or text directly. This is the
check used before a shared secret is returned.

```redblue
expect X.x25519_is_all_zero(hex.decode("0000000000000000000000000000000000000000000000000000000000000000")) to be yes
expect X.x25519_is_all_zero([0, 0, 0]) to be no
```

## Behavior and errors

- Error contract: the exported key-agreement, scalar-clamping, and keypair
  functions raise catchable `crypto_x25519:` runtime errors for invalid types,
  shapes, lengths, ranges, record conflicts, low-order all-zero shared
  secrets, and entropy failures; they do not return `nothing` as a success
  sentinel. `x25519_is_all_zero` is the one documented non-raising public
  predicate and returns `no` for malformed input. Module-visible internal
  helpers are unexported test/hot-path seams: most validate their exact inputs
  and raise via the same `_x_fail` helper, while a few defensive internal
  guards return `nothing` only if an internal invariant is unexpectedly
  violated. Internal callers treat `nothing` as failure and fail closed, and
  callers should not rely on unexported helper signatures.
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
- The Montgomery ladder hot path (`_x_ladder_core_unchecked`) delegates every
  secret-derived operation to guard-free fixed-width `*_raw` cores
  (`_x_add_canonical_raw`, `_x_sub_canonical_raw`, `_x_mul_loop_raw`,
  `_x_sq_loop_raw`, `_x_sq_n_loop_raw`, `_x_mul_scalar_loop_raw`,
  `_x_inv_loop_raw`, `_x_cswap_loop_raw`, `_x_fold_255_fixed_raw`,
  `_x_cond_sub_p_11_raw_noguard`, `_x_encode_limbs_ladder_raw`,
  `_x_carry_11_extra1_raw`, `_x_carry_12_extra1_raw`,
  `_x_carry_21_extra2_raw`, `_x_reduce_product_21_raw`, and
  `_x_reduce_scalar_raw`). The older `*_unchecked` names remain as validated
  compatibility cores. Because Redblue has no module privacy, every
  module-visible `*_raw` and `*_unchecked` helper enforces its own public-shape
  precondition guard before its fixed schedule: list width, whole-number limb
  or coefficient range (limbs strictly below `2^24`, coefficients at or below
  the exactness bound, bounded counts/factors/swap bits), and fixed-width
  carry/fold/canonicality invariants where the core truncates or folds. These
  guards depend only on public structure/range and fail closed on malformed
  direct calls instead of indexing out of bounds or emitting silently wrong
  arithmetic; valid ladder inputs keep the fixed 255-step schedule and
  arithmetic conditional swaps. Input clamping and canonicalization still
  happen at the `_x_ladder` boundary wrapper, and both the module-visible
  `_x_ladder_core` and `_x_guard_ladder_inputs` reject non-canonical
  u-coordinates before the ladder arithmetic. `_x_ladder_hot_path_contract()`
  reports this structural contract (`raw_helper_guards: yes`,
  `unchecked_helper_guards: yes`, `guard_model: "fixed_shape_public_only"`, and that no native constant-time
  binding, no interpreter timing guarantee, and no formal verification is
  claimed; `constant_time_verified` is explicitly `no`), and
  `_x_constant_time_limitations()` enumerates the residual risks
  (`interpreter_statement_dispatch_timing`, `allocator_and_gc_timing`,
  `no_native_constant_time_primitive`, `not_formally_verified`). Callers that
  require a verified constant-time primitive must wrap this package in a native
  implementation; the enforceable properties here are fixed schedules,
  fixed-width reductions, arithmetic conditional swaps, and no secret-value
  branches once inputs pass the public-shape guards. `_x_copy` rejects
  non-lists and widths above 4096. Caller-controlled record field names in
  diagnostics are rendered through `_x_diag_text`, which bounds the input
  length before UTF-8 encoding, caps output at 32 printable-ASCII characters,
  and replaces control characters, quotes, and backslashes, so megabyte-scale
  or hostile key names cannot inflate or inject into error messages. The
  existing module-visible checked wrappers (`_x_mul_loop`, `_x_sq_loop`,
  `_x_cswap_loop`, `_x_add_canonical_loop`, `_x_sub_canonical_loop`,
  `_x_encode_limbs_ladder`, etc.) remain as validating entry points and still
  fail closed on malformed direct calls. `_x_between_mask` compares validated
  finite operands directly instead of subtracting them, so wide finite ranges
  such as `-1.0e308..1.0e308` cannot overflow to infinity and produce false
  negatives.
- `x25519_is_all_zero` accepts exactly 32 bytes (or a 64-character hexadecimal
  string) and returns `no` for short, oversized, malformed containers, and
  explicit `{hex:...}`/`{text:...}`/`{bytes:...}` records without scanning
  them. Scalar multiplication uses a fail-closed rejection check whose reason
  distinguishes malformed/wrong-width/non-byte ladder output from a genuine
  low-order all-zero shared secret instead of conflating the causes.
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
- The deterministic CSPRNG seam and the live path both accept exactly three
  canonical v4 UUIDs, reject non-v4/time-based versions and case-insensitive
  duplicates, and hash lowercase canonical hex. The entropy seam accepts only
  literal `yes` or `no` and rejects other values such as `1` or `"yes"` with a
  distinct error instead of falling through to the live path. The live path
  reads only the
  kernel CSPRNG source `/proc/sys/kernel/random/uuid`, retries malformed,
  non-v4, or duplicate host samples a bounded four times, and fails closed.
  Candidate UUID text passed to `_x_os_random_uuid_from` is length-bounded to
  128 characters before `trim()` so an oversized caller-controlled whitespace
  string cannot force an unbounded trim/copy. Keypair construction from raw
  bytes is exposed as `_x_keypair_from_raw` for
  deterministic tests; it and `_x_keypair_record_parts` are documented
  internal seams because Redblue has no module privacy modifier.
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
  instead of truncating them. `_x_cond_sub_p_11_fast`/`_x_cond_sub_p_11_fast_core`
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
  number in `[1, 64]`. All-zero scans check the fixed width first and then
  accumulate byte squares in a separate branch-free numeric loop over the
  validated bytes, still without claiming interpreter-level constant time.
  Byte outputs normalize IEEE-754 negative zero to positive zero. The
  `*_fast_core` hot-path functions are documented non-production seams: they
  validate inputs at every module-visible entry and intentionally skip repeated
  per-limb validation only inside internal ladder steps.
- Known limitation: Redblue provides no explicit secret-zeroization or secure
  memory-wiping primitive for lists/strings, and interpreter garbage collection
  timing is not under package control. Key material copies created by
  `_x_keypair_from_raw`/`x25519_keypair` and Montgomery-ladder locals remain in
  process memory until collected or the process exits. Callers with strict
  memory-disclosure requirements should account for this at the runtime/host
  level.
- Hex validation/decoding (`_x_hex_nibble`, `_x_hex_parse`,
  `_x_is_hex_text`) and byte-mask helpers (`_x_ge0_mask`, `_x_le0_mask`,
  `_x_between_mask`) are implemented with explicit Redblue comparisons. They
  scan every character/byte and return aggregate validity, but they are not
  branchless at the bytecode level and are not advertised as constant-time
  secret decoding. Callers requiring timing guarantees should account for the
  interpreter itself; the package makes no formal constant-time claim.
- Only the five public functions are exported; implementation constants are
  module-level immutable `constant` values.

## Attribution

The behavior follows RFC 7748. API shapes and edge-case handling are modeled on
Go `x/crypto/curve25519` (BSD-3-Clause), libsodium `crypto_scalarmult` (ISC),
Monocypher (BSD-2-Clause/CC0), and the Rust `curve25519-dalek` x25519 module
(BSD-3-Clause). The implementation is original pure Redblue.
