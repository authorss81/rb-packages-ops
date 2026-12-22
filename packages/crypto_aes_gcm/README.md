# crypto_aes_gcm

> **Production quarantine (normative):** this package is
> **educational/non-production**. It implements correct, authenticated,
> fail-closed AES-GCM semantics, but it is **not constant time and not
> side-channel resistant**. Do not present it as production AES-GCM. Deploy
> behind a platform-provided constant-time implementation wherever local cache,
> timing, or power observers are in scope. Query `aes_gcm_security_boundary()` at
> runtime, or call `aes_gcm_require_production_safe()`, which always fails
> closed. The `aes_gcm_production_*` entry points route through that gate before
> touching any key, nonce, or data, so production callers cannot accidentally
> execute the educational backend through them.
>
> The legacy unprefixed `aes_gcm_encrypt` / `aes_gcm_decrypt` / `aes_gcm_seal`
> / `aes_gcm_open` names remain exported only as **fail-closed stubs** with a
> quarantine error. Functional AEAD is available through the explicitly named
> `aes_gcm_educational_*` wrappers, which require an acknowledgment marker on
> every call.

AES-GCM authenticated encryption written in pure Redblue.

The package implements AES-128, AES-192, and AES-256 block encryption from
FIPS-197 together with GHASH and GCTR from NIST SP 800-38D. It uses only
Redblue integer arithmetic and text/list primitives: no native extensions,
FFI bindings, or external processes are involved.

## Install and import

The package publishes its module from `src/crypto_aes_gcm.rb`;
`modules/crypto_aes_gcm.rb` is the import path used by `rb test` and `rb run`.

```redblue
import crypto_aes_gcm to A
```

Keys, nonces, plaintexts, ciphertexts, tags, and additional authenticated data
accept either text, which is converted with UTF-8 byte-for-byte, or a list of
whole-number byte values from `0` to `255`. Text is **never** hex-decoded: a
32-character hex-looking text key is a 32-byte ASCII AES-256 key, not an
intended 16-byte AES-128 key. Always call `hex.decode(...)` explicitly for
hex-encoded key material. Pure Redblue values are immutable and cannot be
securely zeroized; avoid retaining keys or plaintext, keep secrets out of logs
and snapshots, and use a platform implementation with explicit zeroization for
production use.

## API

### Educational acknowledgment marker

Call `aes_gcm_educational_acknowledgment()` to obtain the opt-in marker:

```redblue
set ack to A.aes_gcm_educational_acknowledgment()
```

The marker is a plain forgeable record (`acknowledged: yes`,
`classification: "educational-non-production"`, `production_ready: no`,
`side_channel_resistant: no`). It is **not a capability or security boundary**;
it exists only to slow accidental misuse. Every educational wrapper checks the
marker **before** validating keys, nonces, data, tags, or tag lengths, and
fails closed on a missing, malformed, or tampered marker with a
`crypto_aes_gcm:`-prefixed error.

### `aes_gcm_educational_encrypt(key, nonce, plaintext, aad, ack)`

Encrypts `plaintext` and returns a record with `ciphertext` and `tag`, both byte
lists. `aad` is optional; omit it or pass `nothing` for no additional data.

```redblue
set key to hex.decode("00000000000000000000000000000000")
set nonce to hex.decode("000000000000000000000000")
set ack to A.aes_gcm_educational_acknowledgment()
set result to A.aes_gcm_educational_encrypt(key, nonce, hex.decode("00000000000000000000000000000000"), nothing, ack)
expect hex.encode(result.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78"
expect hex.encode(result.tag) to be "ab6e47d42cec13bdf53a67b21257bddf"
```

### `aes_gcm_educational_decrypt(key, nonce, ciphertext, tag, aad, tag_length, ack)`

Verifies the authentication tag and returns the plaintext as a byte list.
`ciphertext` may also be the record returned by
`aes_gcm_educational_encrypt`, in which case `tag` must be omitted or
`nothing`. A record whose `tag` field holds a real tag cannot be combined with a
separate `tag` argument; that ambiguous call is rejected. A record with
`{tag: nothing}` may be completed with an explicit tag argument, which is
useful when the caller strips and re-supplies the tag.

The tag length is fixed by the caller, never inferred from the untrusted tag.
By default exactly 16 bytes are required. To verify a legacy truncated GCM tag,
pass an explicit `tag_length` from 12 to 15 (or 16) as the sixth argument; the
supplied tag must be exactly that length. This opt-in prevents an attacker from
downgrading a 128-bit tag protocol to a shorter tag. Tags shorter than 12 bytes,
longer than 16 bytes, or not matching the requested `tag_length` are refused.
Authentication tags must be supplied as a byte list (for example the `tag`
returned by `aes_gcm_educational_encrypt`, `hex.decode(tag_hex)`, or
`bytes.from_text(...)`). Text tags are refused before decoding so a hex-looking
string is never silently misinterpreted as ASCII bytes or implicitly
hex-decoded.

When passing `aad` with a record, the `tag` position must be filled with
`nothing`: `aes_gcm_educational_decrypt(key, nonce, record, nothing, aad,
tag_length, ack)`. Passing `aad` in the `tag` position is a caller error and
fails closed regardless of the AAD length, so a full 16-byte AAD is never
silently reinterpreted as the tag.

```redblue
expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, nothing, nothing, ack) to be hex.decode("00000000000000000000000000000000")
expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, nothing, nothing, ack) to be hex.decode("00000000000000000000000000000000")
expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, truncated_tag, nothing, 12, ack) to be hex.decode("00000000000000000000000000000000")
```

Authentication failure, including a modified ciphertext, tag, nonce, key, or
additional data, raises a runtime error rather than returning unauthenticated
plaintext.

### `aes_gcm_educational_seal(key, nonce, plaintext, aad, tag_length, ack)`

Convenience wrapper that returns `ciphertext || tag` as one byte list, following
the combined-output shape used by Go's `AEAD.Seal`. `aad` is optional. By
default the full 16-byte tag is appended. Pass an explicit `tag_length` from 12
to 16 to emit a matching truncated tag for legacy combined-output protocols.

```redblue
set sealed to A.aes_gcm_educational_seal(key, nonce, "attack at dawn", nothing, nothing, ack)
set plaintext to A.aes_gcm_educational_open(key, nonce, sealed, nothing, nothing, ack)
expect plaintext to be bytes.from_text("attack at dawn")
set legacy to A.aes_gcm_educational_seal(key, nonce, "attack at dawn", nothing, 12, ack)
expect A.aes_gcm_educational_open(key, nonce, legacy, nothing, 12, ack) to be bytes.from_text("attack at dawn")
```

### `aes_gcm_educational_open(key, nonce, sealed, aad, tag_length, ack)`

Splits the final tag as the tag, verifies it, and returns the plaintext as a
byte list. The tag is 16 bytes by default; pass the same explicit `tag_length`
(from 12 to 16) that was used with `aes_gcm_educational_seal`. A truncated
combined payload is never opened accidentally by the default 16-byte path. It
raises a runtime error for short or tampered input.

### Legacy raw exports: `aes_gcm_encrypt` / `aes_gcm_decrypt` / `aes_gcm_seal` / `aes_gcm_open`

These unprefixed names remain exported for compatibility only and are
**always-failing fail-closed stubs**. Calling any of them raises a
`crypto_aes_gcm:` quarantine error before argument validation, key expansion,
nonce processing, or authentication work. They do not provide functional AEAD,
even for valid arguments, regardless of the arguments' validity. Use the
acknowledged `aes_gcm_educational_*` wrappers above for educational use, and a
platform constant-time implementation for production.

### `aes_gcm_nonce_tracker(ack)` and tracked wrappers

`aes_gcm_nonce_tracker(ack)` creates caller-threaded advisory nonce-reuse state.
The tracker is a record with `entries` capped at 1024 key/nonce pairs; the cap
prevents unbounded growth and fails closed at the bound. Entries store only
fixed 32-byte HMAC-SHA256 key and key/nonce fingerprint digests (marker
`fingerprinted: yes`), keyed by the caller's key with domain-separation salts;
raw key material is never retained in returned tracker state and persisted
fingerprints do not expose unkeyed offline hashes of keys or nonces. Legacy raw
entries supplied in a caller-constructed tracker are validated and converted to
keyed fingerprints. A rolling `digest`, `count`, per-entry chain link, and an
O(1) seen-pair index let module-produced trackers advance in constant time per
call instead of revalidating and rehashing the entire history on every update.

Caller-supplied tracker state is validated before use: the educational tracker
fields must be valid; `digest` must be 64 hexadecimal characters; `digest` and
`count` must be present together; `count` must be a finite, non-negative whole
number in the supported range and must equal the entries length; entries are
validated as fixed key/nonce fields. Module-produced state is verified against
its count, chain head, and seen-pair index before advancing; caller-constructed
or legacy trackers without the indexed shape are fully revalidated, normalized,
and their digest recomputed and compared before the tracker is advanced.
Malformed, tampered, or wrongly-classified trackers are rejected with
`crypto_aes_gcm:`-prefixed errors.

Trackers remain **advisory, mutable, and caller-controlled**: they are not
capabilities, not tamper-evident, and not rollback-resistant. A caller can
forge, truncate, or replay an older tracker value. The tracker only rejects a
repeated key/nonce pair **within the exact tracker value supplied on that
call**; it does not provide globally guaranteed uniqueness or durable
cross-process/cross-thread replay prevention.

- `aes_gcm_tracked_encrypt(tracker, key, nonce, plaintext, aad)` rejects a
  reused key/nonce pair within the supplied tracker before crypto work and
  returns `{result, tracker}`.
- `aes_gcm_tracked_seal(tracker, key, nonce, plaintext, aad, tag_length)`
  rejects reuse and returns `{sealed, tracker}`.
- `aes_gcm_tracked_encrypt_unique(tracker, key, plaintext, aad)` mints a fresh
  probabilistic nonce, records it, and returns
  `{nonce, ciphertext, tag, tracker}`.
- `aes_gcm_tracked_seal_unique(tracker, key, plaintext, aad, tag_length)` mints
  a fresh probabilistic nonce, records it, and returns
  `{nonce, sealed, tracker}`.

Reuse under a different key is allowed because GCM nonce uniqueness is per key.
Text and byte-list forms that encode the same bytes collide in the tracker.

### `aes_gcm_generate_nonce()`

Returns a fresh 12-byte (96-bit) nonce derived from host `uuid_generate()`
UUIDv4 values (expected OS CSPRNG), validated for format and distinctness,
concatenated, and hashed with SHA-256. Every call returns an independent byte
list and attempts to reject invalid/duplicate UUID candidates; after four
failed attempts it fails closed with a module-prefixed error.

Freshness is **probabilistic only, not guaranteed unique by construction**:
96-bit nonce collisions remain possible at the birthday bound (about 50% near
2^48 nonces), and host RNG failure, fork, clone, or snapshot replay is outside
module control. Callers that require deterministic uniqueness across processes
must persist an external counter or ledger.

### Random-nonce wrappers

- `aes_gcm_encrypt_random_nonce(ack, key, plaintext, aad)` requires the
  educational acknowledgment, mints an **untracked** random nonce with
  `aes_gcm_generate_nonce()`, and returns `{nonce, ciphertext, tag}`.
- `aes_gcm_seal_random_nonce(ack, key, plaintext, aad, tag_length)` requires the
  educational acknowledgment, mints an **untracked** random nonce, and returns
  `{nonce, sealed}`.

These names are deliberately explicit: the wrappers are probabilistic and do
**not** enforce per-key uniqueness. The generated nonce must be stored alongside
the output so the recipient can decrypt or open it. The old
`aes_gcm_encrypt_unique` / `aes_gcm_seal_unique` names were removed because they
implied a uniqueness guarantee the implementation does not provide.

### `aes_gcm_security_boundary()`

Returns the machine-readable quarantine record for this module:
`classification: "educational-non-production"`, `production_ready: no`,
`side_channel_resistant: no`, `constant_time: no`, `educational: yes`, plus the
threat-model and required-mitigation text. It also exposes machine-readable
policy records:

- `numeric_policy`: non-finite rejection and whole-float canonicalization.
- `side_channel_policy`: constant-time limitation, fixed-iteration tag compare,
  fail-closed legacy raw exports, educational wrapper exports, and the fact
  that the acknowledgment marker is forgeable and not a capability.
- `nonce_policy`: probabilistic CSPRNG generator, removed deterministic
  nonce-source seam (not exported), probabilistic random-nonce wrappers (not
  uniqueness-enforcing), and advisory/forgeable tracker limitations.
- `short_tag_policy`: 16-byte default, 12-byte minimum, explicit caller opt-in
  required, and byte-list tag enforcement (text tags refused).
- `limits`: all resource caps, exact combined work accounting, direct
  fixed-field record validation (no record key enumeration), truthful
  unenforced record-key limit metadata, UTF-8 key encoding policy, and
  zeroization limitations.

Hosts can gate deployment without parsing documentation.

### `aes_gcm_require_production_safe()`

An always-failing production gate. Callers that require production-grade
side-channel resistance must call this before encrypting; it raises a runtime
error with the quarantine reason instead of silently using this module.

### `aes_gcm_production_encrypt` / `_decrypt` / `_seal` / `_open`

Production-facing entry points. Each one invokes
`aes_gcm_require_production_safe()` before validating or converting any key,
nonce, plaintext, ciphertext, tag, or AAD. They therefore always fail closed
with the quarantine reason and can never execute the educational backend, even
when called with deliberately invalid arguments.

### `aes_gcm_is_finite(value)` / `aes_gcm_is_valid_byte(value)`

Host-independent numeric probes. `aes_gcm_is_finite` exposes the module's own
`value - value is 0` finite check and returns `no` for every non-number.
`aes_gcm_is_valid_byte` exposes the whole-number 0–255 byte check used for
keys, nonces, plaintexts, ciphertexts, tags, AAD, and sealed data. Tests use
these probes so numeric coverage cannot pass on a constructor error alone.

## Behaviour and edge cases

- Keys must be exactly 16, 24, or 32 bytes for AES-128, AES-192, and AES-256.
- Nonces are caller-supplied in the educational API and capped at 256 bytes;
  over-limit values are refused before byte conversion. The standard 96-bit
  nonce is handled directly; any other nonce length uses the SP 800-38D GHASH
  derivation of `J0`. Real-world nonces are far below this cap.
  `aes_gcm_generate_nonce()` mints probabilistic 96-bit nonces, the
  `*_random_nonce` and `aes_gcm_tracked_*_unique` wrappers mint and return one
  automatically, and `aes_gcm_nonce_tracker` plus the `aes_gcm_tracked_*`
  wrappers reject reused key/nonce pairs within the exact supplied tracker
  value. Callers must not reuse a
  nonce under the same key; GCM nonce reuse is catastrophic.
- The deterministic nonce-source seam is removed from the public module
  surface. Only the host CSPRNG-backed `aes_gcm_generate_nonce()` is exported;
  deterministic nonce injection is not available and is not predictable.
- Resource caps are practical and configurable as source-level constants near
  the top of `src/crypto_aes_gcm.rbl`: plaintext/ciphertext 4096 bytes,
  combined sealed data 4096 + requested tag length (4108–4112 bytes),
  additional authenticated data 4096 bytes, nonce 256 bytes, key 32 bytes,
  and tag 16 bytes. A single combined work cap of 8208 bytes
  (`_ag_max_combined_bytes`) bounds exact GHASH work in one call:
  `pad16(data) + pad16(AAD) + tag_bytes` (the 16-byte length-block baseline is
  accounted as the caller tag contribution: 16 for full-tag operations, or the
  requested `tag_length` from 12 to 16 for explicit truncated-tag verification)
  plus J0 nonce-hashing work, where a 12-byte nonce adds 0 GHASH bytes and any
  other nonce adds `pad16(nonce) + 16` bytes (up to 272 bytes at the 256-byte
  nonce cap). Partial tail blocks are counted at their padded size, so
  unaligned lengths cannot understate the cap. Total hashing/encryption work therefore stays
  bounded even when each individual cap is satisfied. For example, a 16-byte
  nonce with maximum 4096-byte data and maximum 4096-byte AAD exceeds the
  combined cap and is rejected before key expansion. Pure Redblue interprets
  AES and GHASH per block/bit, so these caps keep worst-case CPU and memory
  bounded under the runtime step budget and reject untrusted input before any
  hashing or encryption starts. Hosts with a larger execution budget can raise
  the constants in source.
- Byte caps are enforced on encoded byte length, not character count. For text
  inputs a character-count pre-filter bounds UTF-8 conversion work, but it is
  not treated as a byte bound; the encoded byte length is checked immediately
  after conversion, before any byte-list copy, hashing, or encryption.
  Multi-byte text cannot bypass a cap. Host text-conversion output is validated
  as whole byte values and canonicalized before use.
- Empty plaintext, empty additional data, and messages spanning counter blocks
  within the 4096-byte cap are supported. Empty additional data is the default.
- Tags are exactly 16 bytes by default. Truncated tags from 12 to 15 bytes are
  accepted only when the caller passes an explicit matching `tag_length`; the
  same opt-in applies to `aes_gcm_educational_seal` and
  `aes_gcm_educational_open`. Shorter tags, over-long tags, mismatched tag
  lengths, and non-byte tags are refused before any plaintext is returned. Text
  tags are rejected explicitly rather than UTF-8 encoded, so a hex-looking
  string is never silently read as ASCII. The requested `tag_length` is
  validated before key expansion, nonce processing, or data conversion, so
  malformed tag lengths fail fast even when other arguments are also invalid.
- Ciphertext records may carry the tag inline, omit the `tag` field and supply
  the tag separately, or set `tag: nothing` and supply it separately. An inline
  tag combined with a separate non-`nothing` tag is rejected as ambiguous, and a
  record with neither an inline tag nor a separate tag fails closed.
- Records (ciphertext/tracker/acknowledgment records and tracker entries) are
  validated by direct access to fixed known required fields. The module never
  calls `keys()` on caller records and never performs record key enumeration or
  linear key scans. Extra fields are ignored rather than triggering a
  field-count scan, so arbitrarily large records cannot cause unbounded key
  materialization. Required fields are still type/value validated: missing or
  malformed required fields fail closed even when extra fields are present.
  Records accept unlimited extra fields by design; the legacy
  `max_record_keys` and `max_tracker_entry_keys` metadata fields are therefore
  `nothing` with explicit `max_record_keys_enforced: no` and
  `max_tracker_entry_keys_enforced: no` flags, alongside
  `record_key_limit_policy` and `record_key_scan_policy` documenting this
  no-enumeration behavior.
- Tracker `count` validation rejects non-numbers, non-finite values (NaN and
  ±Infinity where constructible), negative values, and fractional values; it
  accepts whole-number floats such as `0.0` and `1.0` and negative zero `-0`,
  canonicalizing them to ordinary non-negative integers, and then requires the
  canonical count to equal the normalized entries length within the 1024-entry
  cap.
- The internal fixed-iteration tag comparison validates both tag byte lists as
  whole numbers in 0..255 before subtracting, so malformed elements fail closed
  instead of raising or propagating NaN. The loop visits all bytes without an
  early exit, but it branches on byte validity and executes secret-dependent
  interpreter operations; it is not constant-time. Public decrypt validates
  tags before comparison and rejects strings, negatives, out-of-range values,
  fractional floats, NaN, and Infinity with a module-prefixed error.
- Byte lists and numeric arguments are validated eagerly with explicit
  always-on errors: negative, fractional, out-of-range, non-finite (NaN or
  Infinity), and oversized values raise a runtime error before crypto work.
  Non-finite rejection uses an explicit `value - value is 0` check rather than
  NaN comparisons, because NaN compares false against both range bounds. The
  internal failure helper never returns a value on any host: it asserts and then
  calls an independent fail-closed abort that both converts its non-numeric
  package-prefixed message with `to_number` and indexes an empty list, so
  failures always raise in bounded time even if a host disables assertion
  checks or makes one coercion lenient.
  Accepted whole-number floats (for example `12.0`) and negative zero (`-0`)
  are canonicalized to ordinary integer byte values (`12` and `0`) across
  keys, nonces, plaintexts, ciphertexts, tags, AAD, and combined sealed data.
- All arithmetic is pure Redblue. Redblue has no bitwise operators, so byte XOR
  uses a nibble lookup table and GF(2^128) multiplication uses exact integer
  shifts and XORs over 16-byte values. A branchless arithmetic-mask rewrite of
  GF(2^128) and xtime was evaluated but doubled interpreter step counts past
  the 32M budget on the maximum combined input, so the branch-based helpers are
  retained to preserve full-cap correctness; this is another reason production
  quarantine remains in force. GHASH accepts only whole 16-byte blocks and
  fails closed on a partial trailing block instead of silently dropping bytes.
  Module constants are copied before being returned or used as mutable state,
  so callers can never share or corrupt internal constants.
- The educational API never generates a nonce for caller-supplied nonce
  arguments. Callers must use a fresh, unpredictable nonce for every encryption
  under the same key; reusing a nonce with GCM is catastrophic for
  confidentiality and authenticity. Use `aes_gcm_generate_nonce()`, the
  explicitly probabilistic `*_random_nonce` wrappers, or the advisory tracked
  wrappers to mint and/or check nonce freshness. None of these guarantees
  globally unique or production-grade nonce uniqueness.
- Only the documented public functions are exported; all helpers are internal.
  Mutable shared-table caches were removed in favour of immutable module
  constants.
- `src/crypto_aes_gcm.rb`, `src/crypto_aes_gcm.rbl`, and the `modules/`
  artifacts are byte-identical and enforced by a source-parity test, so a fix
  cannot land on only one load path.
- Authentication tag comparison is a private exact-length primitive: callers
  truncate the computed tag to the caller-selected `tag_length`, then compare
  equal-length 12-16 byte tags in a fixed-iteration loop with no early exit.
  The loop still branches on byte validity and is not constant-time or
  side-channel hardened (see the boundary below). Supplied prefixes,
  extensions, and mismatched lengths are rejected.

## Side-channel usage boundary (normative)

This package is **not side-channel resistant** and MUST NOT be treated as a
constant-time AES-GCM implementation. Its boundary is explicit and normative:

- The AES S-box (`_ag_sbox`), nibble XOR table (`_ag_xor_table`), GF(2^128)
  helpers, and list indexing execute secret-dependent interpreter operations
  and memory accesses. A co-resident attacker able to observe cache, timing,
  power, or other microarchitectural signals could in principle recover key,
  plaintext, or authentication material. A branchless arithmetic-mask rewrite
  of GF(2^128) and xtime was evaluated but exceeded the interpreter step budget
  on the maximum combined input, so it was not retained; the quarantine remains
  in force.
- The tag comparison uses a fixed-iteration loop without an early exit, but
  that is only fixed-iteration in interpreter operation count. The interpreter
  does not guarantee constant-time arithmetic or memory access, and tag
  comparison timing does not make AES or GHASH constant-time. All raw
  arithmetic helpers therefore remain non-production.
- **Required deployment boundary:** callers MUST use this package only where
  local fine-grained timing/cache/power side channels are outside the threat
  model (for example, remote network attackers or a trusted isolated runtime),
  OR MUST place it behind a platform-provided constant-time AES-GCM
  implementation for threat models that include local side-channel attackers.
  Pure Redblue cannot enforce this boundary at runtime; this README and the
  `NORMATIVE SECURITY BOUNDARY` source comment define the contract deployers
  must enforce. The `aes_gcm_production_*` entry points enforce the gate for
  production-facing callers, while the `aes_gcm_educational_*` wrappers and
  fail-closed legacy names remain educational-only.

The educational wrappers (`aes_gcm_educational_encrypt`,
`aes_gcm_educational_decrypt`, `aes_gcm_educational_seal`,
`aes_gcm_educational_open`) provide authenticated-encryption correctness and
fail-closed validation, not side-channel resistance. This limitation is
enforced as a production quarantine, not merely documented:
`aes_gcm_security_boundary()` reports `production_ready: no`,
`constant_time: no`, and `side_channel_policy` details, while
`aes_gcm_require_production_safe()` and the `aes_gcm_production_*` entry points
always fail closed for callers that require production-grade crypto. The legacy
raw names `aes_gcm_encrypt`, `aes_gcm_decrypt`, `aes_gcm_seal`, and
`aes_gcm_open` are fail-closed stubs and execute no cryptographic operations.

## Attribution

The algorithms follow FIPS-197 (AES) and NIST SP 800-38D (GCM). The API shapes
are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and OpenSSL EVP AEAD
(Apache-2.0). Test vectors are the NIST SP 800-38D and McGrew-Viega GCM vectors,
plus independently generated reference-GCM known answers covering key, nonce,
message, and AAD boundaries.
