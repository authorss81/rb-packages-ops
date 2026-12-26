# crypto_hkdf

HKDF-SHA256 key derivation written in pure Redblue.

The implementation follows RFC 5869 and uses HMAC-SHA256 as its underlying
pseudorandom function. Streaming SHA-256 and the internal compression helpers
follow FIPS PUB 180-4 and RFC 6234 through a self-contained local byte-level
implementation. The one-shot `sha256_digest`/`sha256_hex` entry points and the
HKDF/HMAC fast paths delegate message hashing to the Redblue runtime
`hash.sha256` primitive so that maximum-size inputs stay within the
interpreter step budget. That host binding is verified lazily on the first
host-backed call against the independent local SHA-256 core using padding
boundary, deterministic fuzz, pinned-vector, and secret per-process challenge
probes, plus deterministic pinned large-size boundary audits at 256, 1,024,
4,096, and 16,384 bytes, followed by periodic differential audits over all
accepted input sizes, including multi-block and bulk inputs (empty inputs are
audited on every tick). Any raising host call, malformed hex/non-32-byte
output, or digest mismatch is normalized to a package-prefixed `crypto_hkdf:`
error; no native extensions, FFI bindings, or external processes are
involved.

## Install and import

The package publishes its module from `src/crypto_hkdf.rb`; `modules/crypto_hkdf.rb`
is the import path used by `rb test` and `rb run` from the package directory.

```redblue
import crypto_hkdf to H
```

Every function that accepts key material, salt, info, or a pseudorandom key
takes either text, which is processed as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Outputs are always lists of byte
values.

## API

### `hkdf_extract(salt, ikm)`

Returns the 32-byte pseudorandom key (`PRK`) for the input keying material
(`ikm`) and optional `salt`. Pass `nothing` or an empty value for `salt` to use
the RFC 5869 default of `HashLen` zero bytes.

```redblue
set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
set salt to hex.decode("000102030405060708090a0b0c")
set prk to H.hkdf_extract(salt, ikm)
expect hex.encode(prk) to be "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5"
```

### `hkdf_expand(prk, info, length)`

Expands a pseudorandom key into `length` output bytes. `info` is optional
context-specific data; pass `[]`, `""`, or `nothing` when there is none.

```redblue
set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
set okm to H.hkdf_expand(prk, info, 42)
expect hex.encode(okm) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"
```

### `hkdf_derive(ikm, salt, info, length)`

Convenience wrapper that performs `hkdf_expand(hkdf_extract(salt, ikm), info, length)`.
The argument order is input keying material first, then salt, info, and output
length, matching common high-level HKDF APIs.

```redblue
expect hex.encode(H.hkdf_derive("password", "salt", "info", 40)) to be "38cfafc6eba0b5e2ae3b8e179ec92af63213abc9729f1c26c76ac5e8fb8637586c416f57b3fe81c0"
```

### `hkdf_sha256(ikm, salt, info, length)`

Alias for `hkdf_derive` that makes the SHA-256 PRF explicit. It returns exactly
the same bytes as `hkdf_derive`.

### Streaming SHA-256 helpers

The package also exports `sha256_init()`, `sha256_update(state, data)`,
`sha256_final(state)`, `sha256_digest(data)`, and `sha256_hex(data)` backed by
the same local byte-level SHA-256 implementation used by HKDF and HMAC. State
records are validated on every call. Once at least one block has been
compressed (`work > 0`), states are stateless authenticated capability records
whose `auth` field is a 48-byte value carrying the cumulative transition
overhead (4 bytes, big-endian), a 12-byte CSPRNG-derived raw nonce, and the
complete 32-byte HMAC-SHA256 tag over the full state tuple. The HMAC key is a
per-process 64-byte secret and nonces are raw bytes drawn through the explicit
OS CSPRNG byte primitive. The pinned host contract is Redblue v0.49.x, whose
`uuid.generate()` binding is backed by the Rust `getrandom` crate (the OS
CSPRNG on Linux and platform entropy source elsewhere); canonical UUIDv4
shape, version/variant, repeat, and low-diversity checks are defense-in-depth
complementary guards, not a claim that format checks prove entropy, and any
unavailable, throwing, malformed, repeated, or low-diversity sample fails
closed with a prefixed `crypto_hkdf:` error. The full 32-byte tag is compared,
not a truncated prefix. The capability is verified statelessly, so any number
of unrelated live streams coexist and no registry capacity limit or live-token
eviction exists. A generation-scoped exact replay map records only
capabilities that were authenticated and then actually superseded by an
update or consumed by finalization. The replay map has no fixed process-global
capacity ceiling: attacker churn cannot exhaust a quota and block unrelated
streams, and entries are never evicted, so revocations remain exact. There is
no saturating Bloom filter, no false-positive eviction, and no caller-reachable
ledger mutation helper. Abandoned live capabilities are never stored,
inspected, or reclaimed. Capability keying and replay state are bound to a
process generation derived solely from the first field of `/proc/self/stat` on
procfs hosts; there is no CSPRNG fallback token. If `/proc/self/stat` is
missing, unreadable, or malformed, transitions fail closed with the prefixed
error `process generation source unavailable` (all host I/O and parse failures
are normalized). Missing, malformed, modified, transplanted, or
caller-reconstructed tokens are rejected with a prefixed `crypto_hkdf:` error,
so callers cannot forge a nonzero-work state. All internal helpers live in
nested closures behind the private `_sx_runtime` value and are unreachable
through the module handle; the three test-only fault-injection seams and the
revocation-mutation helper from earlier revisions were removed.
Public lists are detached on return, and a valid state tuple may be copied and
round-tripped within the same process (copy all fields including `auth`).
**Trust boundary:** authenticated states are process-local capabilities bound
to the process secret and must not be serialized or accepted from an untrusted
source across process boundaries. Validation enforces the record shape, byte
ranges, buffer/length/work consistency, and pins the hash to the SHA-256 IV
whenever no full block has been processed (`work = 0`). Accumulated SHA-256
input is capped at `65,527` bytes and the calibrated aggregate
compression-block work budget of `1,024` blocks; a one-shot 65,528-byte digest
needs 1,025 blocks and is refused before compression. State lengths above
`65,527` bytes are rejected by the structural guard before any work or hash
checks; lengths within that reachable cap are encoded exactly in the 64-bit
big-endian length field.

```redblue
expect H.hkdf_sha256("password", "salt", "info", 40) to be H.hkdf_derive("password", "salt", "info", 40)
```

## Behaviour and edge cases

- RFC 5869 test cases 1, 2, and 3 are covered, including empty salt and info.
- A `nothing` salt is treated as 32 zero bytes, and a `nothing` info value as
  empty info.
- An output length of `0` returns an empty byte list. `hkdf_expand` validates
  its PRK and info first; `hkdf_derive` validates `ikm`, `salt`, `info`, and
  the length, then returns `[]` without performing extract or expand
  compression work.
- The maximum output length is `255 * HashLen`, or `8160` bytes for SHA-256.
  Larger lengths are refused with a runtime error.
- Negative, fractional, text, and `nothing` lengths are refused with a runtime
  error.
- An empty pseudorandom key is refused with a runtime error, even when the
  requested output length is `0`. Per RFC 5869 section 2.3, `hkdf_expand`
  also requires the PRK to be at least `HashLen` (32 bytes for SHA-256);
  shorter keys are refused. **Interoperability note:** RFC 5869 itself only
  requires a non-empty PRK, so implementations that pass a shorter (for
  example 16-byte) PRK to `hkdf_expand` will be rejected here. This
  HashLen minimum is an intentional hardening policy, not an RFC mandate;
  use `hkdf_extract` (or a full 32-byte PRK) when interoperating with such
  callers.
- Streaming SHA-256 states must contain `hash`, `buffer`, `length`, and
  `work`. The `work` counter is not caller-trusted bookkeeping: it must equal
  the number of full blocks implied by `length` and `buffer`
  (`floor((length - length(buffer)) / 64)`). Missing or inconsistent counters
  are refused, so a caller cannot reset or extend the aggregate streaming
  budget by stripping or lowering `work`.
- Once a state has compressed at least one block (`work > 0`), it carries an
  `auth` list of 48 authenticated bytes: signed cumulative transition overhead,
  a validated 12-byte raw OS CSPRNG nonce, and the complete 32-byte
  HMAC-SHA256 tag over the state tuple under a per-process secret. Verification
  is stateless, so no number of unrelated live streams can evict or corrupt one
  another. Missing, truncated, modified, unknown, or transplanted tokens are
  rejected with a prefixed `crypto_hkdf:` error before untrusted input is
  converted. No public helper can mint a token for an arbitrary tuple,
  recompute an accepted tag, or mutate replay state; superseded and finalized
  capabilities are recorded in an exact generation-scoped replay map only
  after authentication and actual use, never in a saturating Bloom ledger and
  never with caller-addressable mutation. That replay map has no fixed
  process-global capacity ceiling and never evicts entries, so exact
  revocations stay retained while unrelated streams cannot be blocked by
  churn. Unrelated live capabilities are never recorded or reclaimed. States
  with `work = 0` need no token because their hash is pinned to the SHA-256
  IV.
- Every non-empty streaming transition persists one block of accountable
  overhead in the signed capability, charged alongside compression blocks and
  final padding against the same `1,024`-block aggregate budget. Repeated tiny
  updates therefore accumulate overhead and fail closed once the budget is
  exhausted, instead of resetting per update; empty updates remain no-ops.
- SHA-256, HKDF extract, HKDF expand, and one-shot derive share one
  calibrated compression-block work budget of `1,024` blocks. It counts actual
  message compression blocks plus final padding blocks, and includes HMAC key
  and PRK normalization hashes for keys longer than 64 bytes. A large `info`
  combined with a large output length, a large salt plus large ikm, or an
  oversized PRK therefore cannot amplify CPU work unbounded; rejections happen
  before any compression work for the rejected operation. The cap is calibrated
  for the interpreted bit-level SHA-256 core: a worst-case accepted call runs
  at most 1,024 blocks (about 64 KiB of hashing), keeping one request inside a
  bounded CPU budget while still permitting the 8,160-byte maximum output with
  small info. Exact-cap acceptance and one-block-over rejection are pinned for
  `hkdf_extract`, `hkdf_expand`, and `hkdf_derive`.
- Non-finite numbers (`NaN`, `+Infinity`, `-Infinity`) are guarded explicitly
  in numeric validation helpers and cannot enter byte or length validation;
  Redblue's arithmetic rejects them before they reach the package.
- Validation order for `hkdf_derive` and its `hkdf_sha256` alias is
  deterministic: `ikm`, then `salt`, then `info`, then output length. The
  first invalid argument is always the one reported.
- Maximum-length output (`8160` bytes) is accepted with non-empty info, and
  block-counter boundaries at `253` blocks (`8096` and `8097` bytes) are
  covered independently.
- Byte lists must contain whole numbers in `0` to `255`; invalid text/list
  inputs are refused with a runtime error.
- Each salt, ikm, info, and PRK field is capped at `65,335` bytes (strict
  `>`). This is the largest single-field size that the 1,024-block work budget
  can actually hash (1,021 padded message blocks plus three HMAC pad/digest
  blocks), so the documented limit is reachable for real extract/expand/derive
  calls instead of being a validation-only ceiling. Over-limit text and list
  inputs are refused before hashing instead of exhausting the interpreter step
  budget; text is checked against its UTF-8 byte length. Exactly 65,335-byte
  inputs are accepted for the roles that fit the budget, including two-byte and
  four-byte Unicode scalars crossing the preflight chunk boundary.
- Validation work is also bounded independently of compression: one HKDF call
  may validate and copy at most `131,072` bytes across all of its fields. The
  bound is checked before conversion with scalar/item counts and again against
  actual UTF-8 bytes, so zero-output calls cannot repeatedly trigger
  multi-megabyte interpreted validation work outside the CPU budget.
- Local SHA-256 is checked against NIST/FIPS 180-4 vectors, including empty,
  one-block, and multi-block messages, plus padding boundaries at 55/56,
  63/64/65, and 119/120/128 bytes.
- Streaming SHA-256 updates are equivalent to one-shot digests across
  multi-block chunk splits, including single-byte and irregular chunk sizes.
- Malformed streaming state fields are rejected with package-prefixed errors
  without evaluating numeric operations on booleans or other non-numeric
  values; a validated 63-byte remainder crosses the 64-byte block boundary
  exactly, and states created by `sha256_init` remain independent of updates
  derived from them. Unprocessed (`work = 0`) states whose hash is not the
  SHA-256 IV are rejected; states that have already compressed blocks carry an
  opaque `auth` capability token and are rejected if the token is missing,
  unknown, or does not match the complete registered state tuple.
- Host text-conversion failures and runtime problems are normalized to
  package-prefixed `crypto_hkdf:` validation errors. Non-finite number guards
  have deterministic coverage for all host-constructible values; Redblue
  0.17/0.20 hosts raise before NaN or infinity values can be constructed, which
  is documented and pinned by boundary tests instead of a conditional guard
  branch.
- Host `hash.sha256` failures (including raising calls on malformed byte
  inputs), malformed hex or non-32-byte output, and any mismatch against the
  local SHA-256 cross-check are reported as prefixed `crypto_hkdf:` errors
  instead of unprefixed host failures. The first-use self-check probes host
  behavior on padding boundaries, pinned 256/1,024/4,096/16,384-byte bulk
  boundary vectors, and secret randomized challenges; periodic differential
  audits cross-check short actual inputs with the local core. Arbitrary bulk
  inputs above that audit window are explicitly pinned to the vetted runtime
  `hash.sha256` primitive as the documented trust boundary.
- `sha256_hex` binds the host `hex.encode` result to the computed digest bytes:
  the output must be 64 lowercase hex characters that decode exactly to the
  32-byte digest, so a syntactically valid but unrelated host hex string is
  refused with a prefixed `crypto_hkdf:` error.
- SHA-256 accumulated input length is capped at `65,527` bytes, the largest
  input reachable inside the calibrated 1,024-block budget (1,023 full message
  blocks plus one padding block). Oversized text and byte lists are rejected
  before conversion/copying by cheap scalar/item-count bounds, and near-cap
  updates reject on remaining work before validating incoming bytes. The
  structural state guard rejects state lengths above `65,527` bytes before any
  work or hash checks, and the length encoder encodes reachable lengths
  exactly in the 64-bit big-endian field. The exported `sha256_update` and
  `sha256_digest` paths enforce both the input byte cap and the calibrated
  aggregate work budget of `1,024` compression blocks shared with the HKDF
  entry points.
- Oversized state lengths are rejected by the structural guard at `2^20` and
  above (`1,048,576` and `1,125,899,906,842,625` bytes), pinning both the
  reachable cap and the guard ordering before length encoding or compression.
- Text inputs are preflighted in bounded chunks against their UTF-8 byte
  length, so oversized multi-byte text is rejected before the full encoding is
  materialized. HKDF field validation preflights each text argument once,
  charges its real UTF-8 byte count against the aggregate validation budget,
  and then converts it once without a second preflight pass. The preflight
  probes `length`/`text.slice` for Unicode scalar indexing and, if a runtime
  indexes by code units or bytes instead, rejects declared over-limit lengths
  before conversion and otherwise validates the whole string once rather than
  risk splitting a multi-byte scalar at a chunk boundary.
  Malformed text containing lone surrogates or other invalid Unicode scalar
  values is rejected with a package-prefixed runtime error before conversion.
- HMAC key normalization runs once per HMAC key and the prepared inner/outer
  pad blocks are reused across HKDF expansion blocks. The local streaming
  SHA-256 compression uses bit-sliced arithmetic operations and exact integer
  reductions without secret-indexed lookup tables; the public one-shot and
  HKDF/HMAC paths use the runtime `hash.sha256` fast path after validating and
  cross-checking it against the local core. Side-channel behavior inside that
  runtime primitive remains outside this package's guarantees.
- Negative-zero inputs are accepted where zero is valid and normalized to
  positive zero: `-0.0` byte-list elements hash and derive identically to `0`,
  `-0.0` output lengths return empty output, and state counters `-0.0` behave
  as `0`.
- Successful calls never mutate the caller's byte lists.
- An empty `sha256_update(state, "")` or `sha256_update(state, [])` is a true
  no-op: it validates the state and its capability token, returns a detached
  copy with the same hash, buffer, length, work, and auth field, and does not
  charge new block or transition-overhead work. A genuine state at the
  streaming cap (`65,394` bytes) therefore still accepts a final empty flush
  before `sha256_final`.
- Slice 8 adds review-hardening coverage for guarded internal helpers, forged
  nonzero-work streaming states, negative-zero numeric boundaries, and
  caller-owned hash/buffer list reuse. Slice 9 adds one fresh edge/failure
  assertion per exported function covering trailing NUL semantics, sub-HashLen
  PRK rejection at zero output, boolean derive lengths, malformed salt alias
  errors, `sha256_init` state freshness, exact 128-byte streaming updates,
  non-mutating `sha256_final`, NUL-byte digest parity, and one-shot/streaming
  SHA-256 agreement across block boundaries.
- Slice 7 adds one fresh edge/failure assertion per exported function: fresh
  `sha256_init` state shape, UTF-8 byte accounting and malformed state lengths in
  `sha256_update`, repeatable `sha256_final` without state mutation, malformed
  `sha256_digest` inputs, binary `sha256_hex` parity, boolean `hkdf_extract` salt,
  boolean info and fractional PRK in `hkdf_expand`, oversized field validation at
  zero-output `hkdf_derive`, and alias length rejection in `hkdf_sha256`.
- Every byte value from `0` to `255` is accepted in salt, ikm, and info.
- Salts longer than the 64-byte HMAC block size are hashed first, as required by
  HMAC.
- Salt, pseudorandom-key, and input-keying-material lengths around the 64-byte
  HMAC block boundary (63, 64, 65, and larger) are covered explicitly.
- Info lengths around the 64-byte SHA-256 block boundary (63, 64, 65, 127, 128,
  129) are covered explicitly, including multi-block info.
- Outputs are deterministic and prefix-stable: expanding to a shorter length
  returns the exact prefix of a longer expansion with the same PRK and info.
- Text and byte-list inputs are interchangeable for salt, ikm, info, and PRK;
  text is always processed as its UTF-8 bytes.
- Stress cases cover a 1024-byte ikm with a 128-byte salt, 64-byte info, and
  512-byte output; multi-block ikm, salt, and info with 1024- and 4080-byte
  outputs; repeated deterministic derivations with independent reference
  hashes; and a 2048-byte ASCII text input.
- All algorithms are pure Redblue with exact integer arithmetic because
  Redblue has no bitwise operators. Streaming SHA-256 and internal compression
  use the local byte-level SHA-256 implementation; one-shot digest/hex and
  HKDF/HMAC message hashing use the runtime `hash.sha256` primitive as noted
  above.

## Side-channel and secret-lifecycle guarantees

- **Scope:** the algorithmic guarantees below apply to the package's local
  streaming SHA-256 core, internal compression helpers, validation, and
  padding logic. Public one-shot `sha256_digest`/`sha256_hex` and HKDF/HMAC
  message hashing call the Redblue runtime `hash.sha256` primitive as a fast
  path; the package does not control or claim side-channel properties for that
  runtime primitive.
- The local SHA-256/core path uses no secret-indexed lookup tables. The former
  byte/nibble XOR, AND, Ch, Maj, and sigma tables have been removed; the local
  compression function extracts words into bit lists with fixed arithmetic and
  evaluates Ch, Maj, and the four sigma functions with fixed arithmetic
  expressions. There are no secret-dependent memory indexes or secret-dependent
  branches in local compression, message expansion, padding, or round
  processing.
- Control flow depends only on public lengths and fixed algorithm constants:
  SHA-256 always executes 64 schedule expansions and 64 rounds per block, HMAC
  XORs exactly 64 key-pad bytes, and padding counts depend only on the message
  byte length. The public round constants `_sx_k` are indexed only by fixed
  public round numbers; dead unexported rotation/shift and XOR helper remnants
  have been removed.
- Validation errors, caps, and work-budget checks run before or around fixed
  work and never inspect secret bytes to choose a control-flow path. Text
  conversion preflights chunks by public code-point/byte counts. Work-block
  budgets require finite, non-negative, bounded whole numbers, like state work
  validation, so fractional block counts are rejected defensively.
- Secret lifecycle: keys, messages, states, and derived byte lists are ordinary
  Redblue values. The package does not log, persist, cache across calls, or
  mutate caller inputs; prepared HMAC pad byte lists and bit-sliced temporaries
  are local to a call and become unreachable when it returns. Because Redblue has
  managed immutable/immutable-by-convention values, the package cannot promise
  zeroization of intermediate buffers or of caller-owned lists; callers in a
  memory-disclosure threat model should discard secrets promptly and rely on
  interpreter/OS memory protections.
- The guarantees are algorithmic and package-level. The patterned-vector
  tests check output equivalence only; they do not measure timing, branch
  behavior, cache access, or any other side channel, and do not establish a
  constant-time guarantee. The implementation does not make the Redblue
  interpreter, allocator, garbage collector, or underlying math library
  formally constant-time; performance timing that reveals only public input
  lengths or public work-budget outcomes is outside the secret bit-level
  scope.

## Testing

Run the full nominal, edge-case, malformed-input, and stress suite from the
package directory:

```sh
rb test tests/crypto_hkdf_test.rb
rb test tests/crypto_hkdf_slice3_spec_test.rbl
rb test tests/crypto_hkdf_slice3_malformed_test.rbl
rb test tests/crypto_hkdf_slice3_stress_test.rbl
rb test tests/crypto_hkdf_slice3_boundary_test.rbl
rb test tests/crypto_hkdf_slice3_edge_test.rbl
rb test tests/crypto_hkdf_slice3_additional_test.rbl
rb test tests/crypto_hkdf_slice3_hardening_test.rbl
rb test tests/crypto_hkdf_slice3_requeue_test.rbl
rb test tests/crypto_hkdf_slice3_requeue2_test.rbl
rb test tests/crypto_hkdf_slice3_requeue3_test.rbl
rb test tests/crypto_hkdf_slice3_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice3_nist_sha256_test.rbl
rb test tests/crypto_hkdf_slice3_final_edges_test.rbl
rb test tests/crypto_hkdf_slice3_requeue4_test.rbl
rb test tests/crypto_hkdf_slice3_patterned_vector_hardening_test.rbl
rb test tests/crypto_hkdf_slice3_final_requeue_test.rbl
rb test tests/crypto_hkdf_slice4_scalar_chunk_boundary_test.rbl
rb test tests/crypto_hkdf_slice5_exact_limits_test.rbl
rb test tests/crypto_hkdf_slice5_nonzero_boundary_test.rbl
rb test tests/crypto_hkdf_slice5_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice6_edge_test.rbl
rb test tests/crypto_hkdf_slice6_review_fixes_test.rbl
rb test tests/crypto_hkdf_slice7_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice8_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice9_edge_coverage_test.rbl
rb test tests/crypto_hkdf_slice10_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice11_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice12_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice13_edge_test.rbl
rb test tests/crypto_hkdf_slice14_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice15_review_hardening_test.rbl
rb test tests/crypto_hkdf_slice16_export_edge_test.rbl
rb test tests/crypto_hkdf_slice17_edge_test.rbl
rb test tests/crypto_hkdf_slice18_review_hardening_test.rbl
```

The suite covers RFC 5869 test cases 1, 2, and 3 end to end, block-boundary
inputs, maximum output length, prefix stability, every-byte and text/list
equivalence, input immutability, and runtime errors for malformed salt, ikm,
info, PRK, and output-length arguments. The Slice 3 files add independent
cross-checks, boundary sweeps, malformed-type coverage, bounded stress, and
edge cases for zero-length validation, whole-number float lengths at the
maximum, control-character text, zero-filled salts, block-sized text PRKs,
non-ASCII text at the HMAC key boundary, zero-length validation of oversized
key material, and size-limit error ordering in the derive/alias paths. The NIST
file adds local SHA-256 vectors, padding-boundary and streaming-update checks,
forged-state length bounds, size/work caps, and malformed Unicode rejection;
the review-hardening file covers the PRK minimum, the unified compression-block
work budget (including HMAC key/PRK normalization), runtime rejection of NaN
and infinity, reachable finite-range guards, UTF-8 text limits, and the
streaming export surface. The slice4 scalar-boundary file covers in-limit
two-byte and four-byte astral text straddling the 4096-character preflight
chunk boundary across SHA-256, HKDF extract/expand, and byte-length limits.
The slice5 exact-limits file pins acceptance of exactly 65,335-byte salt,
ikm, prk, and info inputs (including multi-byte/astral scalars crossing the
chunk boundary), one-scalar-over rejection for every role, and the aggregate
validation budget for zero-output calls. The nonzero-boundary file pins the
role-specific exact 1,024-block acceptances (65,271-byte salt/PRK, 65,079-byte
derive ikm) and one-block-over rejections with nonzero output. The slice5
review-hardening file covers zero-block SHA-256 state independence, a 4-byte
scalar straddling the preflight chunk boundary, and rejection of lone
surrogates, overlong, truncated, and out-of-range UTF-8 sequences. The patterned-vector hardening file
compares patterned SHA-256 blocks, all-ones padding boundaries, streaming chunk
splits, and patterned HKDF/HMAC-key vectors against independent reference
constants; these are functional checks, not timing measurements or a
constant-time guarantee. The slice8 file covers guarded internal helpers,
forged nonzero-work streaming states, negative-zero boundaries, and reusable
caller-owned lists; slice9 adds trailing-NUL and per-exported-function edge
coverage including fast-path/streaming parity. See the side-channel guarantees
above: the package explicitly does not claim constant-time execution, and its
runtime `hash.sha256` fast path is outside the local-core side-channel scope.

Slice 10 closes the remaining review findings. HMAC expansion now charges both
pad compressions and both digests for every counter block, so the advertised
1,024-block budget matches the host `hash.sha256` work exactly (maximum 65,335
byte info is therefore only reachable with zero-length output). One-shot
hashing delegates to the host `hash.sha256` primitive after prefixed error
normalization and a lazy first-use local-oracle self-check; the budget assumes
that primitive is standard SHA-256 and a host that shadows it with unbounded
work would bypass the cap. The historical Slice 10 state-tag design was later
replaced: the final implementation uses stateless authenticated capability
tokens (48-byte values signed with a process-secret HMAC-SHA256 over the full
state tuple and cumulative transition overhead, with a validated raw CSPRNG
nonce and a bounded, fail-closed exact generation-scoped replay map for
authenticated superseded/consumed tokens; no live registry, saturating Bloom
filter, or eviction), while work-zero states remain plain IV-pinned records. The state guard returns a fresh detached record instead of mutating
the caller's record, text validation charges real UTF-8 bytes during preflight,
and the scalar-index probe also checks offset>0 slices. Slice 10 tests pin
multi-block expand/derive block boundaries, max-info nonzero-output rejection,
>4096-char and chunk-straddling text, tampered/missing/transplanted state tags,
live-state survival across unrelated streams, non-mutating guards, `nothing`
coercion, and the 32-byte HashLen PRK floor. Slice 11 adds host/local SHA-256
agreement across block boundaries, prefixed normalization of malformed host
digest output, negative-zero byte/length normalization, and further per-state
authentication coverage. `_sx_read32`, `_sx_take_block`, `_sx_compress`, and
`_hk_hmac_prepared_bytes` were dead internal surface and have been removed.
Slice 26 review hardening binds `hex.encode` output to the computed digest
bytes, makes the native SHA-256 self-check explicitly lazy first-use with the
local core as oracle for boundary/fuzz/secret-challenge probes plus periodic
differential audits, adds raising/malformed host hash boundary tests, rejects
fixed/predictable/raising token sources, and verifies >256 interleaved stream
capabilities without live-token eviction.

Slice 28 review hardening removes the importable raw process-secret, arbitrary
signing/tag-minting, and global-ledger mutation helpers; the capability HMAC
now lives inline in `sha256_update`/verification and routes every internal hash
through the same validated, live-probed host boundary as public digests. The
historical 256-entry FIFO ledger was later replaced by the exact
generation-scoped replay map described above. Slice 31 removes all test
fault-injection seams and the reachable revocation mutator, binds secrets and
nonces to a validated raw-byte OS CSPRNG primitive with the full 32-byte tag
compared, and adds pinned 256/1,024/4,096/16,384-byte host audit vectors.
Tests now exercise the public API plus negative checks that removed dangerous
helpers/seams are unreachable and regression checks for full-tag tampering,
CSPRNG validation, read-only replay queries, and large-size host audits.
Slice 32 review round-2 hardening added the portable CSPRNG process-generation
fallback, strict UUIDv4/repeat/diversity guards, shared finite/byte auth
validation with negative-zero normalization, bounded constant-time comparators,
internal ceilings, and nested guards for prefixed errors. Slice 34 follow-up
review fixes removed the replay capacity cap and CSPRNG generation fallback:
the exact generation-scoped replay map has no global capacity ceiling, never
evicts, and cannot be exhausted by churn; process generation is read from
`/proc/self/stat` only and fails closed with `process generation source
unavailable` when unavailable; periodic host differential audits cover
multi-block and bulk inputs on every tick; all internal helpers (including
`_sx_host_sha256_fast`, `_sx_host_digest_from_hex`, and `_hk_equal_*`) are
nested closures stored in the private `_sx_runtime` value, so they are not
reachable through the module handle; and the scalar comparator uses two
16-bit limbs whose squared differences stay within IEEE-754 exact-integer
range. Redblue does not enforce `export` visibility for underscore helpers
(tracked in the ops out-of-scope ledger), so this package uses an explicit
private nested-closure runtime instead of relying on declarative privacy.
