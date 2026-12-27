# crypto_chacha20_poly1305

RFC 8439 ChaCha20-Poly1305 authenticated encryption written in pure Redblue.

The package implements the ChaCha20 block function and stream cipher, Poly1305
with exact integer arithmetic, and the RFC 8439 section 2.8 AEAD construction.
It uses only Redblue integer, text, and list primitives: no native extensions,
FFI bindings, or external processes are involved.

## Production status

This package is **non-production-only**. Pure interpreted Redblue cannot
provide a formal constant-time execution guarantee or in-place memory
zeroization, and no hardened backend is bundled. All `chacha20_poly1305_production_*`
entry points fail closed and are marked non-production-only in
`chacha20_poly1305_security_profile()` (`production_ready: no`,
`non_production_only: yes`, `production_secret_use_allowed: no`,
`hardened_backend_available: no`). Production secret use requires a separate
platform-hardened constant-time backend with documented memory wiping; see
`chacha20_poly1305_hardened_backend_requirement()`.

## Install and import

The canonical module is `src/crypto_chacha20_poly1305.rbl`;
`modules/crypto_chacha20_poly1305.rbl` is the import path used by `rb test` and
`rb run`.

```redblue
import crypto_chacha20_poly1305 to C
```

Keys, nonces, plaintexts, ciphertexts, tags, and additional authenticated data
accept either text, which is converted with UTF-8, or a list of whole-number
byte values from `0` to `255`.

## API

### Non-production acknowledgment token

Every raw cryptographic entry point (block, XOR, Poly1305, AEAD, detached and
combined variants, result companions, unique-nonce helpers, and tracked
encryption helpers) requires the exact trailing `non_production_ack` token
returned by `chacha20_poly1305_non_production_acknowledgment()`:

```redblue
set ack to C.chacha20_poly1305_non_production_acknowledgment()
```

Missing, malformed, guessed, or wrong tokens fail closed. Throwing entry points
raise `non_production_acknowledgment_required`; result companions and tracked
wrappers return `error_code: "non_production_acknowledgment_required"` with
safe empty output fields. Production entry points remain fail-closed separately
through the hardened-backend gate and never execute the pure interpreter path.

### `chacha20_poly1305_encrypt(key, nonce, plaintext, aad, non_production_ack)`

Encrypts `plaintext` and returns a record with `ciphertext` and `tag`, both byte
lists. `aad` is optional; omit it or pass `nothing` for no additional data. The
first ChaCha20 block at counter `0` supplies the one-time Poly1305 key, and
payload encryption starts at counter `1`.

```redblue
set key to hex.decode("808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f")
set nonce to hex.decode("070000004041424344454647")
set aad to hex.decode("50515253c0c1c2c3c4c5c6c7")
set ack to C.chacha20_poly1305_non_production_acknowledgment()
set result to C.chacha20_poly1305_encrypt(key, nonce, "message", aad, ack)
expect length(result.tag) to be 16
```

### `chacha20_poly1305_decrypt(key, nonce, ciphertext, tag, aad, non_production_ack)`

Verifies the 16-byte tag and returns the plaintext as a byte list. On any
authentication failure it raises a catchable `authentication_failed` error and
never returns unauthenticated plaintext. Tag comparison does not exit early.

### `chacha20_block(key, counter, nonce, non_production_ack)`

Returns one 64-byte ChaCha20 keystream block for a 32-byte key, a 12-byte
nonce, and a 32-bit counter from `0` to `4294967295`. Counters outside that
range raise `counter_overflow` or `invalid_counter`.

### `chacha20_xor(key, counter, nonce, data, non_production_ack)`

XORs `data` with the ChaCha20 keystream starting at the supplied 32-bit
`counter` and returns a byte list. The whole message must fit in the remaining
counter space; otherwise it raises `counter_overflow`. `chacha20_xor_result`
exposes the same operation as a non-throwing `{ok, bytes, error_code, error}`
record.

### `poly1305_mac(key, message, non_production_ack)`

Returns the 16-byte Poly1305 tag for a 32-byte one-time key and a text or byte
list message.

### Detached and combined helpers

- `chacha20_poly1305_seal_detached` and `chacha20_poly1305_open_detached` are
  aliases for the separated ciphertext/tag API.
- `chacha20_poly1305_seal` returns `ciphertext || tag` as one byte list.
- `chacha20_poly1305_open` splits the final 16 bytes as the tag, verifies it,
  and returns the plaintext.
- `chacha20_poly1305_seal_result` and `chacha20_poly1305_open_result` are the
  non-throwing combined companions; they preserve distinct `invalid_tag`
  framing errors and `authentication_failed` MAC errors.

### Non-throwing result companions

Each operation has a `*_result` variant:

- `chacha20_block_result`
- `chacha20_xor_result`
- `poly1305_mac_result`
- `chacha20_poly1305_encrypt_result`
- `chacha20_poly1305_decrypt_result`
- `chacha20_poly1305_seal_detached_result`
- `chacha20_poly1305_open_detached_result`
- `chacha20_poly1305_seal_result`
- `chacha20_poly1305_open_result`

Results use `{ok: yes|no, error_code: "...", error: "..."}` plus the operation's
normal output fields. On failure the output field is an empty list. Codes include
`authentication_failed`, `counter_overflow`, `length_limit`, `work_limit`,
`invalid_key`, `invalid_nonce`, `invalid_tag`, `invalid_counter`, `invalid_data`,
`invalid_input`, and `internal_error`. Malformed key, nonce, and tag values
(including wrong types or oversized text) report `invalid_key`, `invalid_nonce`,
and `invalid_tag` respectively rather than a generic `invalid_data`.
Unexpected/internal exceptions are reported distinctly as `internal_error`
with a non-empty detail rather than being mislabeled as invalid input.

`chacha20_poly1305_max_accepted_plaintext()` (equal to
`chacha20_poly1305_max_work_bytes()`, `4096`) reports the largest plaintext/AAD
size actually accepted per call. `chacha20_poly1305_max_plaintext()` returns
the framing/validation ceiling `65536` bytes (64 KiB) for plaintext, ciphertext,
and AAD; it is intentionally distinct from the accepted operational maximum,
and inputs above it are rejected with `length_limit` before any MAC or stream
work begins. `chacha20_poly1305_check_length(n)` enforces the actual operational
contract: whole non-negative lengths up to `chacha20_poly1305_max_work_bytes()`
(`4096` bytes) return `ok: yes`; lengths from `4097` through `65536` return
`ok: no` with `error_code: "work_limit"`; lengths above `65536` (or malformed
values) return `length_limit`. It never allocates or processes `n` bytes. The
internal Poly1305 message validation limit covers the maximum padded AEAD MAC
input (`2 * CP_MAX_PLAINTEXT + 16` = `131088` bytes), while the same `4096`-byte work
budget is also enforced on standalone `poly1305_mac` and `chacha20_xor`/`_result`
inputs.

`chacha20_poly1305_production_secret_use_allowed()` returns `no`, and
`chacha20_poly1305_security_profile()` returns a stable record
(`production_ready`, `production_secret_use_allowed`,
`constant_time_guarantee`, `memory_zeroization_guarantee`,
`nonce_reuse_safe`, `backend`, `threat_model`,
`requires_hardened_backend_for_production`, `hardened_backend_available`,
`production_entry_points_fail_closed`) for deployment policy and audit
tooling. The profile also reports `production_ready_blockers` (missing
platform-hardened constant-time binding, missing memory-zeroization primitive,
and interpreter execution not being a formal constant-time guarantee), making
the demotion machine-readable. `chacha20_poly1305_hardened_backend_available()` returns `no`, and
`chacha20_poly1305_hardened_backend_requirement()` returns the machine-readable
external backend contract (constant-time execution, documented memory wiping,
and the production entry-point list). The `chacha20_poly1305_production_*`
entry points (`_encrypt`, `_decrypt`, `_seal`, `_open`, `_encrypt_unique`,
`_seal_unique`, `_tracked_encrypt`, `_tracked_seal`) route every call through
the always-failing hardened-backend gate before validating or converting any
key, nonce, tracker, tag, AAD, or payload. They therefore fail closed with
`non_production` and can never execute the pure-interpreter backend. The raw
non-production APIs remain available for interoperability and test vectors.

Text inputs are measured in UTF-8 bytes with native regex width-class counting
against these byte limits before any byte list is constructed, so oversized
ASCII or multibyte text fails closed with `length_limit`/`work_limit` without
triggering an unbounded UTF-8 byte-list conversion. Invalid text conversions
are caught and returned as typed
`invalid_data`/`invalid_key`/`invalid_nonce`/`invalid_tag` errors rather than raw
runtime failures.

Pure-Redblue Poly1305 processing is resource-intensive, so each call is also
bounded by an explicit work budget: at most 256 padded 16-byte Poly1305 data
blocks (`chacha20_poly1305_max_work_bytes()` returns the corresponding `4096`
bytes) across AAD plus ciphertext, plus one fixed 16-byte AEAD length block
(so an accepted AEAD call performs at most 257 Poly1305 block absorptions in
total). List inputs enforce the framing and work budgets before byte-by-byte
validation/conversion, matching text inputs; validation precedence is key,
nonce, primary payload framing, tag framing, AAD framing, combined work budget,
then byte values. The same
`4096`-byte ceiling bounds `chacha20_xor`/`chacha20_xor_result` stream data and
`poly1305_mac`/`poly1305_mac_result` messages. Inputs within the 64 KiB framing
ceiling but above that per-call budget fail closed with `work_limit` before
stream encryption or MAC reduction begins. For AEAD text inputs (AAD,
plaintext, ciphertext, and sealed data), the individual and combined padded
block budget is enforced after exact regex-based byte measurement and before
any UTF-8 byte-list conversion. The ChaCha20 block counter itself still
accepts the full 32-bit range.

## Behaviour and edge cases

- Keys must be exactly 32 bytes and nonces exactly 12 bytes.
- Tags are exactly 16 bytes.
- Empty plaintext, empty AAD, nil AAD (normalized to empty, including in
  `_cp_tag`), and empty plaintext with non-empty AAD are supported; the tag
  still authenticates the AAD and the zero length fields.
- The AEAD plaintext/ciphertext/AAD validation limit is 64 KiB (`65536`
  bytes). Larger values and malformed lengths are rejected with `length_limit`
  instead of wrapping or consuming unbounded CPU/memory; values above the
  practical per-call Poly1305 work budget report `work_limit` before any
  stream or MAC work starts.
- The ChaCha20 counter is a full 32-bit value. A block request above
  `4294967295`, or a message that would run past the end of the counter space,
  raises `counter_overflow` rather than wrapping.
- Byte lists are validated eagerly; negative, fractional, or out-of-range
  values raise a catchable package error. Negative zero (`-0`) is normalized
  to positive zero everywhere it can enter a byte, counter, or length field.
- Authentication failure covers modified ciphertext, tag, AAD, nonce, or key
  and never exposes a plaintext result.
- Caller-supplied lists are copied and are not mutated.

## Side-channel and timing model

This package does not make a formal constant-time or branch-free guarantee,
because Redblue is an interpreter over immutable runtime values and its host
timing/cache behaviour is not controlled. Directly reachable helper seams also
validate operand types/ranges/carries with data-dependent branches, including
on Poly1305 limb values, so secret-independent control flow is NOT claimed.
Within that explicit non-production limit, the implementation avoids
secret-indexed lookup tables and uses fixed-iteration loops in byte XOR and
Poly1305 limb arithmetic:

- Tag comparison (`_cp_constant_equal`) iterates all bytes without early exit
  for equal-length prevalidated byte lists. Type/range checks and
  unequal-length inputs return early, so the helper is not independently
  constant-time; decrypt callers prevalidate the fixed 16-byte tag length and
  byte values before comparison.
- Byte XOR in the cipher core no longer uses a lookup table. `_cp_xor8` /
  `_cp_xor32` decompose operands bitwise with fixed-iteration arithmetic loops.
  Directly reachable helper seams validate operands fail-closed before the
  arithmetic, so these functions are not branch-free. HMAC block-pad
  derivation uses fixed unrolled arithmetic XOR (no secret-indexed lookup
  table), though the validation dispatch and interpreter still prevent any
  formal constant-time claim for HMAC-derived tracker authenticators.
- Poly1305 normalization and reduction use fixed-width (`CP_WIDE_LIMBS = 30`)
  limb arrays, fixed iteration counts, fixed fold/normalize rounds, and an
  arithmetic-mask final subtraction modulo `2^130 - 5`. However, the reachable
  normalization/low-byte/padding seams validate limb values with
  data-dependent branches, so this path is explicitly not claimed branch-free
  or constant-time. Secret limb values can therefore influence those
  validation branches; production secret use remains prohibited.
- Message/block loop counts depend on public input lengths. Host interpreter
  and arithmetic implementation details may still vary by platform.

**Non-production security boundary:** this implementation is suitable for
interoperability, RFC test vectors, and deployments where local
microarchitectural side channels and process-memory inspection are outside the
threat model (for example, remote network attackers or trusted runtimes). It is
not a hardened production cryptographic backend for side-channel-sensitive or
zeroization-sensitive deployments. **It MUST NOT be used with production secret
keys or for production secret deployment.** Production secret use requires a
platform-hardened constant-time cryptographic backend/binding with documented
memory wiping. The exported
`chacha20_poly1305_production_secret_use_allowed()` policy check always returns
`no`, and `chacha20_poly1305_security_profile()` reports
`production_ready: no`, `constant_time_guarantee: no`, and
`memory_zeroization_guarantee: no`.

Callers must use a fresh, unpredictable nonce for every encryption under the
same key. Reusing a nonce with ChaCha20-Poly1305 is catastrophic for both
confidentiality and authenticity.

### Nonce management and production gate

Nonce generation has **no mutable module-global state** and does not export a
mutating finalize seam:

- `chacha20_poly1305_nonce_generator()` returns a caller-threaded immutable
  generator state record `{kind, version, counter, history}` with an initially
  empty bounded history.
- `chacha20_poly1305_generate_nonce_with_state(generator)` returns a typed
  result `{ok, nonce, generator, error_code, error}`. The successor `generator`
  carries an incremented monotonic counter and a bounded repeat-detection
  history of at most 256 nonces; generation fails closed with
  `random_source_failed` if the derived nonce appears anywhere in that history
  (not just as the immediately previous output), and malformed/over-cap state
  fails with `invalid_generator_state` without emitting a nonce. On any failure
  the input state is returned unchanged. Callers must thread the successor
  state into the next call sequentially, or use distinct generator instances
  for independent threads. Concurrent updates to one shared state are not
  serialized by this package.
- `chacha20_poly1305_generate_nonce()` remains as a stateless compatibility
  export returning a fresh 12-byte nonce derived from three validated,
  distinct operating-system CSPRNG UUIDv4 values hashed with SHA-256 and mixed
  with per-call clock/host-PRNG context. It intentionally keeps no process-wide
  counter or repeat history, so its guarantee covers only a fresh unpredictable
  sample per call; forks, sticky RNGs, and concurrent processes must still
  enforce uniqueness with a tracker or trusted datastore.
- `chacha20_poly1305_encrypt_unique(key, plaintext, aad, non_production_ack)` and
  `chacha20_poly1305_seal_unique(key, plaintext, aad, non_production_ack)` mint a fresh nonce,
  encrypt, and return `{nonce, ciphertext, tag}` or `{nonce, sealed}`. Callers
  must persist the returned nonce with the ciphertext/tag.
- `chacha20_poly1305_nonce_tracker()` creates caller-threaded immutable
  nonce-reuse state (tracker format version 3, with all tracker secret/KDF/header/entry-MAC domains derived from one canonical `v3` version constant). The tracker header is
  `{kind, version, secret, entries, mac}`: `secret` is a per-tracker 32-byte
  hex secret and `mac` is an HMAC-SHA256 over a canonical digest of the complete
  structurally-valid entry list. Header authentication runs after structural
  validation and capacity prechecks but before duplicate scanning or per-key
  cryptographic work, so unauthorized insertion, tampering, or foreign-entry
  flooding without the tracker secret is rejected with `invalid_tracker`.
- Tracker entries store only a domain-separated keyed fingerprint (`key_id`),
  the canonical lowercase nonce hex, and an RFC 2104 HMAC-SHA256 entry
  authenticator (`mac`), never raw key material. Independent 32-byte subkeys
  for `key_id` and `entry_mac` are derived from the AEAD key through a
  domain-separated HMAC-SHA256 KDF; the AEAD key is never used directly as an
  HMAC key. The per-tracker secret is combined with the process secret held in a
  module-scoped binding that is not readable through the imported namespace
  (the namespace exposes module functions, not bindings/constants) when
  authenticating or re-authenticating tracker headers, so copying
  `tracker.secret` alone is not sufficient to forge a valid header; no external
  header-signing, runtime-secret, provenance-minting, or generator-state-MAC
  signing oracle helper is exposed. Key fingerprints are deterministic, so AEAD keys MUST have at least
  128 bits of unpredictable entropy; low-entropy keys permit offline guessing
  of `key_id`.
- Malformed trackers/headers, wrong kind/version, non-canonical hex,
  extra/missing fields, duplicate entries, bad header MACs, and tampered
  entries for the supplied key fail closed with `invalid_tracker`. The hard
  1024-entry capacity is pre-checked before any entry scan, header-MAC
  computation, or key derivation, so oversized hostile/deserialized trackers
  fail immediately; duplicate detection uses bounded O(1) map lookups after
  the cap check.
- `chacha20_poly1305_tracked_encrypt` / `_tracked_seal` /
  `_tracked_encrypt_result` / `_tracked_seal_result` reject a reused
  key+nonce pair with `error_code: "nonce_reuse"` before any crypto work;
  `_tracked_seal_unique` mints, records, and returns a fresh nonce. Tracked
  result companions always return complete typed result records with safe
  empty output fields on failure (including `nonce: [], sealed: [],
  ciphertext: [], tag: []` for `_tracked_seal_unique` failures), preserve/echo
  the caller-threaded tracker on every pre-registration and post-registration
  error and exception path so a transient failure cannot wipe consumed nonces,
  and catch unexpected internal errors as `internal_error`. Each call returns
  the updated tracker, and the input tracker value is never mutated. Trackers
  are capped at 1024 entries (`tracker_limit`), after which callers should
  rotate keys and start a new tracker. The earliest entry's key is the primary
  owner; additional keys are bounded secondary tenants (at most 8 distinct
  secondary keys and 64 total secondary entries), so flooding under arbitrary
  fresh keys cannot exhaust the primary owner's capacity.
- **Tracker threat model:** the tracker record, including its header secret, is
  trusted caller-threaded state. The header MAC protects entries against
  modification or flooding by parties who do not know the tracker secret, but
  an attacker who can supply an arbitrary tracker (or replace its secret) can
  cause fail-closed `invalid_tracker`/denial of service, and rollback to an
  older tracker snapshot cannot be detected by the base tracked APIs. Those
  cases are outside this package's integrity model; production use requires a
  trusted atomic external nonce store and protection of the tracker
  value/secret.
- **Trusted-store enforced APIs:** `chacha20_poly1305_trusted_store_contract()`
  is retained only as a descriptive legacy token (`adapter_bound: no`) and is
  rejected by the enforced APIs. `chacha20_poly1305_enforced_tracked_seal()`
  and `chacha20_poly1305_enforced_tracked_encrypt()` require a contract minted
  by `chacha20_poly1305_trusted_store_contract_with_adapter(adapter)` that
  binds a process-MAC token to a caller-supplied durable store adapter. The
  adapter must be a record with `kind:
  "chacha20_poly1305_trusted_store_adapter"`, `version: 1`, a non-empty
  `store_id`, the exact capabilities list (`atomic_compare_and_swap`,
  `durable_monotonic_version`, `trusted_process_bound_store`), an `identity()`
  function returning a stable non-empty text identity, a `read()` function
  returning `{ok: yes, version: <whole monotonic version>, entries: [<unique
  pair strings>]}`, and a `cas(request)` function that atomically compares
  `request.expected_version`/`request.expected_entries` and appends
  `request.pair`, returning `{ok: yes, version: expected_version + 1, entries:
  expected_entries + [request.pair]}`. The package calls `read` before
  encryption and verifies the `cas` response shape/version/entries (stale,
  failing, or history-dropping adapters fail closed with
  `trusted_store_conflict`). Replay identity is key fingerprint + nonce only,
  independent of tracker handle, tracker secret, and contract id, so a fresh
  tracker/contract cannot bypass replay state. The adapter is the caller's
  durability trust anchor: across processes/restarts, security depends on the
  adapter really persisting the monotonic version and consumed entries in an
  atomic external store. Consumed identities are never silently evicted; any
  adapter/package capacity bound fails closed with `tracker_limit` rather than
  rotating out old nonces. Concurrent callers must still serialize calls into
  this non-production package or rely on the external atomic store for real
  thread safety. The internal process-local planner/ledger helpers are retained
  for compatibility tests only and likewise fail closed at their caps; they
  are not the enforcement path for these APIs.
- Authenticated tracked results use exact canonical key-set validation and a
  process-secret HMAC-SHA256 over every field (including tracker entries,
  generator state, nonce, sealed/ciphertext/tag bytes, and error text).
  Extra/unknown fields are rejected outright, and `result_mac` attachment or
  trusted-store recording always returns a freshly rebuilt canonical record
  without mutating or aliasing caller-supplied records.
- `chacha20_poly1305_require_production_safe()` always fails closed with
  `non_production`, reinforcing that this package must deploy behind a
  platform-hardened constant-time backend with documented memory wiping for
  production secrets.
- `chacha20_poly1305_security_profile()` now also reports
  `nonce_reuse_guard_available: yes`, the nonce generator/tracker exports, the
  enforced trusted-store contract exports/fields (including
  `trusted_store_contract_required_for_enforced_apis: yes`,
  `trusted_store_contract_requires_adapter: yes`,
  `trusted_store_contract_without_adapter_rejected: yes`,
  `enforced_apis_adapter_backed_rollback_ledger: yes`,
  `enforced_apis_process_local_rollback_ledger: no`,
  `enforced_apis_cross_process_rollback_requires_store: yes`, and
  `production_nonce_reuse_safe: no`), and a `nonce_policy` record.
  `nonce_reuse_safe` remains `no` for the raw API, which still accepts
  arbitrary caller nonces.
- The module-scope process secret is initialized lazily on first authenticated
  state use through guarded UUID/digest bootstrap helpers, so import performs no
  host CSPRNG/hash/regex work and any host anomaly or malformed bootstrap sample
  leaves a fail-closed unavailable secret; no exposed helper returns the
  process-secret hex. Directly reachable `_cp_copy_list`,
  `_cp_slice`, and `_cp_wipe` list helpers hard-bound input length to 4112
  entries (maximum accepted payload plus tag) and reject malformed, negative,
  non-whole, or oversized inputs before any copy loop.
- `chacha20_poly1305_hardened_backend_binding()` explicitly reports the
  production backend boundary: `available: no`, `fail_closed: yes`,
  `constant_time_guarantee: no`, and `zeroization_guarantee: no`.
  `chacha20_poly1305_hardened_backend_requirement()` describes the external
  hardened contract, and all `chacha20_poly1305_production_*` entry points fail
  closed with `non_production`.

## Error-state handling and reentrancy

Failures are propagated explicitly through typed internal result records rather
than through shared mutable module-global error variables. A failed call cannot
leave stale state that changes the result of a later call, including
`chacha20_poly1305_check_length`, which never reads or mutates operation error
state. Result companions always report their own non-empty `error_code` and
`error` on failure and empty strings on success; unexpected caught exceptions
map to the distinct code `internal_error`. Throwing entry points raise a
catchable package assertion tagged with the same typed code and detail, with an
assert-independent empty-list index fallback so a host that disables assertion
checks still fails closed instead of returning an empty success sentinel.

Malformed numeric lengths and counters (fractions, negatives, booleans, text,
lists, out-of-range values, and numeric-looking strings such as `"NaN"` or
`"Infinity"`) fail closed with typed package errors. Package-level regression
tests drive `chacha20_poly1305_check_length` and
`chacha20_poly1305_check_aead_length` with malformed and out-of-range values
using typed boundary assertions. If a host permits materializing non-finite
numbers such as `NaN` or infinity, the package guards must reject them with
typed errors; hosts such as Redblue v0.19 that reject non-finite literals or
overflowing expressions at evaluation time never let such values reach the
package boundary. The `_cp_is_whole` and `_cp_is_byte` guards remain as defense
in depth for any runtime that allows non-finite values to cross a call
boundary.

## Sensitive input handling and zeroization

Keys, nonces, plaintexts, ciphertexts, tags, AAD, and message lists are copied
into fresh byte lists for processing, and caller-supplied lists are never
mutated. Failed decryption and authentication return or raise with no plaintext
output.

This pure Redblue package makes **no secure-memory overwrite or zeroization
claim** and is **non-production for memory-remanence threats**. Redblue lists
are immutable values managed by the runtime. The
internal `_cp_wipe` helper returns a fresh zero-filled list; it does **not**
mutate, overwrite, or scrub the original list or its backing memory. Rebinding
internal locals (keyed ChaCha20 schedule/working blocks, the one-time Poly1305
key, the Poly1305 `r`/`s` schedules, accumulator/reduction limbs, and
intermediate message copies) to that fresh list is only reference-dropping
hygiene and cannot erase runtime-retained values. Original backing allocations,
VM/runtime memory, and garbage-collected values may still persist in process
memory. Callers that require zeroization must clear or discard their own
sensitive buffers promptly and use a runtime/hardware environment that provides
memory-wiping guarantees. Do not rely on this package to scrub caller-held
keys or plaintext. If key/plaintext zeroization is a requirement, deploy behind
a runtime and cryptographic backend that provide documented memory wiping.

## Attribution

The construction, block counter rules, key derivation, and test vectors follow
RFC 8439. API shapes are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and
OpenSSL EVP AEAD (Apache-2.0). Cross-check vectors were generated with the
Python `cryptography` package (Apache-2.0/BSD-3-Clause) at test time only.
