# crypto_aes_gcm

> **Production quarantine and backend split (normative):** the pure-Redblue
> implementation in this package is **educational/non-production**. It
> implements correct, authenticated, fail-closed AES-GCM semantics, but it is
> **not constant time and not side-channel resistant**. Do not present the
> educational backend as production AES-GCM. Deploy behind a
> platform-provided constant-time implementation wherever local cache, timing,
> or power observers are in scope. Query `aes_gcm_security_boundary()` and
> `aes_gcm_platform_backend_status()` at runtime.
>
> There are two production-facing paths:
>
> - `aes_gcm_educational_*` wrappers require an explicit educational
>   acknowledgment marker on every call and always execute the educational
>   pure-Redblue backend. The marker is **not a capability or security
>   boundary**: any caller can construct or forge an equivalent acknowledgment
>   record or call the exported `aes_gcm_educational_*` wrappers directly and
>   execute the non-constant-time backend. `aes_gcm_security_boundary()`
>   truthfully reports `acknowledgment_is_capability: no`,
>   `acknowledgment_forgeable: yes`,
>   `quarantine_blocks_deliberate_caller: no`, and
>   `quarantine_requires_external_deployment_policy: yes` under
>   `side_channel_policy`; production safety must be enforced by deployment
>   policy and a platform constant-time backend, not by trusting this module's
>   acknowledgment.
> - `aes_gcm_production_*` entry points require a platform/FFI constant-time
>   AES-GCM backend (OpenSSL libcrypto EVP AES-128/192/256-GCM through the host
>   `ffi` bridge) and fail closed before touching keys, nonces, or data whenever
>   that native backend is unavailable or cannot actually be invoked. They never
>   fall back to the educational pure-Redblue backend.
>   `aes_gcm_require_production_safe()` checks this platform backend and fails
>   closed with an explicit quarantine and backend-unavailable reason when it
>   cannot be used. On this Redblue build the FFI bridge validates declarations
>   and symbol handles but has no native invocation stage, so
>   `aes_gcm_platform_backend_status()` reports `available: no` and production
>   entry points fail closed until a host FFI backend with native invocation is
>   present.
>
> The legacy unprefixed `aes_gcm_encrypt` / `aes_gcm_decrypt` / `aes_gcm_seal`
> / `aes_gcm_open` names remain exported only as **fail-closed stubs** with a
> quarantine error. Functional pure-Redblue AEAD is available through the
> explicitly named `aes_gcm_educational_*` wrappers, which require an
> acknowledgment marker on every call.

AES-GCM authenticated encryption with an educational pure-Redblue backend and
platform/FFI production entry points.

The educational backend implements AES-128, AES-192, and AES-256 block
encryption from FIPS-197 together with GHASH and GCTR from NIST SP 800-38D
using Redblue integer arithmetic and text/list primitives. The production-facing
entry points (`aes_gcm_production_*`) bind to OpenSSL libcrypto EVP AES-GCM
through the host `ffi` bridge, require native FFI invocation, and fail closed
when that platform backend is unavailable; they never silently invoke the
educational backend. No external processes are involved.

## Install and import

The package publishes its module from `src/crypto_aes_gcm.rb`;
`modules/crypto_aes_gcm.rb` is the import path used by `rb test` and `rb run`.

```redblue
import crypto_aes_gcm to A
```

Keys, nonces, plaintexts, ciphertexts, tags, and additional authenticated data
accept either text, which is converted with strict UTF-8 byte-for-byte
encoding and exact `bytes.from_text`/`bytes.text` round-trip validation, or a
list of whole-number byte values from `0` to `255`. No Unicode normalization is
applied: NFC and NFD spellings remain distinct keys/nonces/AAD, and lossy
replacement or invalid-code-unit aliasing is rejected. Text is **never**
hex-decoded: a 32-character hex-looking text key is a 32-byte ASCII AES-256
key, not an intended 16-byte AES-128 key. Always call `hex.decode(...)`
explicitly for hex-encoded key material. Pure Redblue values (including the
byte lists and hex text produced by native FFI crossings) are immutable and
cannot be securely zeroized; only native FFI buffers are cleansed and freed.
Avoid retaining keys or plaintext, keep secrets out of logs and snapshots, and
for production use a platform implementation with process isolation, minimal
secret lifetime, and explicit host-level zeroization policy.

## API

### Educational acknowledgment marker

Call `aes_gcm_educational_acknowledgment()` to obtain the opt-in marker:

```redblue
set ack to A.aes_gcm_educational_acknowledgment()
```

The marker is a plain forgeable record (`acknowledged: yes`,
`classification: "educational-non-production"`, `production_ready: no`,
`side_channel_resistant: no`). It is **not a capability or security boundary**
and does not prevent deliberate misuse or integration bypass; it exists only to
slow accidental misuse. Every educational wrapper checks the marker **before**
validating keys, nonces, data, tags, or tag lengths, and fails closed on a
missing, malformed, or tampered marker with a `crypto_aes_gcm:`-prefixed error.
The educational wrappers remain exported, so a caller that ignores the
documented boundary can still execute the non-constant-time backend.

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

### `aes_gcm_nonce_tracker(ack)` / `aes_gcm_nonce_tracker_for_key(ack, key)` and tracked wrappers

`aes_gcm_nonce_tracker(ack)` creates fresh caller-threaded advisory nonce-reuse
state, and `aes_gcm_nonce_tracker_for_key(ack, key)` creates a fresh tracker
whose empty state is immediately bound to `key`. Trackers are **single-key**.
The tracker is a record with `entries` capped at 1024 key/nonce pairs; the cap
prevents unbounded growth and fails closed at the bound. Entries store only
fixed 32-byte HMAC-SHA256 key and key/nonce fingerprint digests (marker
`fingerprinted: yes`). Fingerprints and tracker MACs use domain-separated
HMAC-SHA256 subkeys derived from the caller key through a fixed public KDF key
and dedicated purpose labels (`key-id`, `pair-id`, `state-mac`,
`key-state-mac`): the raw AEAD key is never used directly as an HMAC key, raw
key material is never retained in returned tracker state, and persisted
fingerprints do not expose unkeyed offline hashes of keys or nonces.
Non-indexed/legacy caller-constructed trackers are rejected as unauthenticated
downgrade attempts; only trackers carrying the authenticated indexed schema
created by this module can advance.

Module-produced trackers carry a rolling `digest`, `count`, per-entry chain
link, an O(1) seen-pair lookup index, a `state_mac` field, and `key_macs`, plus
`indexed: yes`. A non-empty authenticated tracker must verify its full-state
`state_mac` under the caller key and verify the key MAC map before accepting an
update: every distinct entry key must be covered exactly once, every covered
key must have a matching entry, the caller's per-key MAC must match a fresh
computation, and only one caller key is supported. A populated tracker used
with a different key fails closed with an explicit single-key/cross-key
rejection instead of joining or rewriting state; start a fresh tracker per key.
The empty state is key-bound too: `aes_gcm_nonce_tracker_for_key(ack, key)`
mints a keyed empty-state MAC that only that key can advance, while the
one-argument `aes_gcm_nonce_tracker(ack)` uses a process-local single-use
bootstrap token that authorizes only a first transition with a new key and is
consumed only after the tracked operation succeeds (so a failed call leaves the
fresh tracker reusable, while replaying the old empty snapshot after first use
fails closed). The legacy public unkeyed empty sentinel, forged/unkeyed empty
MACs, truncated trackers, non-indexed records, and downgraded records are all
rejected fail-closed. `state_mac` is an HMAC-SHA256 tag keyed by the independent
`state-mac` derived subkey (legacy field name retained for compatibility) over a
bounded canonical length-prefixed encoding (schema `v9` with `indexed=yes`) of
fixed entry fields (32-byte fingerprinted key/nonce, chain), the rolling digest,
entry count/seen pair index, and the complete key MAC map. It never calls
`to_text` on caller records and ignores extra/nested record fields; fixed fields
are validated and encoded through bounded host operations with an explicit 1 MiB
serialized-size cap enforced incrementally before joining or hashing the
canonical state text. It detects edits, truncation, missing/forged seen-index
entries, or key-MAC edits in an indexed snapshot without knowledge of the caller
key. It remains **advisory and not a complete tamper-evidence or rollback
boundary**: no process-local secret is stored, the caller supplies the key, and
a deliberate caller can still create a fresh shorter tracker or replay an older
valid snapshot. Small indexed trackers (up to 64 entries) are fully revalidated
entry-by-entry, with chain links and rolling digest recomputed; larger indexed
trackers verify the derived-subkey state HMAC and chain head without re-running
intermediate chain steps. Because the state MAC encodes and hashes current
tracker state on each call, total work grows linearly with tracker size (bounded
by the 1024-entry cap) even though the seen-pair lookup itself is O(1); this is
not a constant-time or side-channel guarantee.

Caller-supplied tracker state is validated before use: the educational tracker
fields must be valid; `digest` must be 64 hexadecimal characters; `digest` and
`count` must be present together; `count` must be a finite, non-negative whole
number in the supported range and must equal the entries length; entries are
validated as fixed 32-byte fingerprinted key/nonce fields with a 64-hex chain;
seen maps must have valid outer and inner `[64-hex-pair, yes]` shapes; and
indexed state must carry a matching derived-subkey `state_mac` HMAC and valid
key MAC coverage. Every non-indexed/legacy record is rejected fail-closed with a
`crypto_aes_gcm:`-prefixed downgrade error. Malformed, edited, truncated,
wrong-key/wrong-MAC, forged-empty, or wrongly-classified trackers are rejected.

Trackers remain **advisory, mutable, and caller-controlled**: they are not
capabilities, not tamper-evident, and not rollback-resistant. The
derived-subkey `state_mac` detects accidental edits or truncation of an indexed
tracker snapshot without the caller key, but a caller holding the key can
create a fresh shorter tracker or replay an older valid snapshot. The tracker
only rejects a repeated key/nonce pair **within the exact tracker value supplied
on that call**; it does not provide globally guaranteed uniqueness or durable
cross-process/cross-thread replay prevention.

All internal `_ag_*` helpers (AES/GHASH/CTR primitives, tag comparison,
fingerprinting/HMAC, tracker state MAC, validation, and failure primitives) are
defined as nested closures inside `aes_gcm_educational_acknowledgment()` and
stored only in the module-private `ag_runtime` closure table. No `_ag_*`
helper is a module-level function; the remaining internal lookup
tables/constants and `ag_runtime` are module-internal declarations that are
neither callable nor readable through the import namespace (`A._ag_*` and
`A.ag_runtime` fail). No runtime process secret is stored by this module.
Production safety requires the platform FFI constant-time backend described
below; production entry points fail closed when that backend is unavailable.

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

A populated authenticated tracker binds its state to one key: using a different
key on the same tracker fails closed as cross-key tracker use (single-key
contract). Start a fresh tracker to use another key; GCM nonce uniqueness itself
is per key. Text and byte-list forms that encode the same bytes collide in the
tracker.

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

- `production_backend`: platform/FFI OpenSSL EVP AES-GCM mechanism, library
  candidates, untrusted libcrypto required symbols, trusted system libc
  candidates and required symbols (`statx`/`malloc`/`free`/`inet_ntop`/
  `mempcpy`/`open`/`close`, with `statx_provider: "trusted-system-libc"` and
  `system_library_validation_policy`), `statx_metadata_transport`,
  `descriptor_identity_policy`,
  `secret_material_crossing_policy`, availability export, production
  exports, native-invocation requirement, fail-closed-when-unavailable policy,
  tracker MAC key-separation description, single-key tracker scope, and explicit
  secret-lifetime metadata: `redblue_secret_lifetime_boundary`,
  `native_cleanup_scope`, `redblue_heap_zeroization_supported: no`,
  `production_ready_scope` (educational pure-Redblue backend only), and
  `platform_backend_production_ready_policy` (the complete real-FFI evidence
  requirement for the separate platform backend gate).
- `text_encoding_policy`: strict UTF-8 round-trip validation, lossy replacement
  rejection, no Unicode normalization, and byte-list support.
- `numeric_policy`: non-finite rejection and whole-float canonicalization.
- `side_channel_policy`: constant-time limitation of the educational backend,
  fixed-iteration tag compare (16 maximum positions, no early length return, no
  per-byte validity branch inside the loop), fail-closed legacy raw exports,
  educational wrapper exports, platform-backend production requirements, and
  the fact that the acknowledgment marker is forgeable and not a capability,
  plus explicit `quarantine_blocks_deliberate_caller: no`,
  `acknowledgment_security_boundary: no`, and
  `operational_backend_executable_after_forged_ack: yes` flags documenting
  what pure Redblue cannot enforce.
- `nonce_policy`: probabilistic CSPRNG generator, removed deterministic
  nonce-source seam (not exported), probabilistic random-nonce wrappers (not
  uniqueness-enforcing), advisory/rollback-prone tracker limitations,
  domain-separated derived-subkey HMAC fingerprints and state MAC metadata,
  and explicit helper-visibility metadata.
- `short_tag_policy`: 16-byte default, 12-byte minimum, explicit caller opt-in
  required, and byte-list tag enforcement (text tags refused).
- `limits`: all resource caps, exact combined work accounting with a fixed
  16-byte GHASH length block (caller `tag_length` validated separately; tag
  mask/encryption constant-block approximation documented), direct fixed-field
  record validation (no record key enumeration), truthful unenforced
  record-key limit metadata, tracker state serialization size cap/policy,
  strict UTF-8 key encoding policy, and zeroization limitations.

Hosts can gate deployment without parsing documentation.

### `aes_gcm_platform_backend_status()`

Reports platform/FFI backend evidence as a fresh record: mechanism
(`ffi-openssl-evp-aes-gcm`), provider, library candidates, untrusted libcrypto
required symbols, trusted system libc candidates/required symbols,
`statx_provider: "trusted-system-libc"`, `statx_metadata_transport`,
`descriptor_identity_policy`, `secret_material_crossing_policy`, single-key
tracker scope, conformance
mode and evidence flags (`conformance_mode`, `real_ffi_conformance_executed`,
`real_ffi_conformance_passed`, `production_ready_claim`,
`production_ready_scope`, and `platform_backend_production_ready_policy`),
whether the library opened and all symbols resolved, whether native invocation
is supported by this host build, whether NIST known-answer vectors
(AES-128/192/256, empty plaintext, non-96-bit nonce, truncated tags, and
tag/AAD tamper rejection) passed, `available`, `constant_time` (reported `yes`
only after the full NIST/tamper probe succeeds, otherwise `no`), pinned-handle
reuse status, `fail_closed_when_unavailable: yes`, tracker MAC key-separation
description, explicit secret-lifetime metadata
(`redblue_secret_lifetime_boundary`, `native_cleanup_scope`,
`redblue_heap_zeroization_supported: no`), and a failure `reason`.
`conformance_mode` reports the execution path (`real-ffi` unless a
simulator-backed probe ran, which sets `in-module-simulator`), while
`real_ffi_conformance_executed`/`real_ffi_conformance_passed` truthfully record
whether actual host FFI probes ran and passed; simulator probes always keep
both flags `no` and `production_ready_claim: no`. `production_ready_claim` is
`yes` only when the complete real-FFI evidence set passed
(`available`, `constant_time`, `native_invocation`, `native_supported_by_host`,
`roundtrip_probe_passed`, `nist_known_answer_probe_passed`,
`pinned_handle_reused`, `real_ffi_conformance_executed`,
`real_ffi_conformance_passed`, and `conformance_mode: "real-ffi"` all agree);
it is a platform-backend evidence claim, not a change to the module-level
educational `production_ready: no` classification. Library candidates are
restricted to fixed trusted absolute paths; symlink candidates, bare loader
sonames, relative paths, and parent traversal are rejected, and the path is
canonicalized with `realpath`. The canonical path must remain under a trusted
system root (`/usr/lib/`, `/usr/lib64/`, `/lib/`, `/lib64/`, excluding
`/usr/local/lib/`), be a regular non-symlink file, and keep the same
dev/ino/size/mode/owner identity across the open and probe completion. Trusted
system libc candidates themselves are canonicalized and checked with
`path.lstat` (regular non-symlink file under a trusted root with non-symlink
ancestor directories) before `ffi.open`; because that handle supplies
`statx(2)`, its root ownership/mode/ancestor and descriptor-identity checks
complete immediately after open, before the handle is cached or trusted for any
symbol call, and rejected handles are closed rather than cached. After
opening, ownership/mode are verified via `statx(2)` resolved from a fixed
absolute **trusted system libc** handle, never from the untrusted libcrypto
handle whose metadata is being verified, using statx's fixed
architecture-independent layout (safe on x86_64 and aarch64, with no hardcoded
`struct stat` offsets): the library must be a regular file owned by root uid 0
(caller/effective-uid ownership is never accepted) with no group/other write
bits, and every ancestor directory from `/` through its parent must be a
root-owned directory not writable by group or other users, otherwise loading
fails closed. Statx metadata buffers are allocated, freed, offset, and decoded
only through trusted system libc (`malloc`/`free`, `mempcpy`, `inet_ntop`);
untrusted libcrypto allocation or hex conversion symbols are never used for
stat metadata. Path metadata is also cross-checked against
`statx(AT_EMPTY_PATH)` on a freshly opened
`O_RDONLY|O_NOFOLLOW|O_CLOEXEC` descriptor of the canonical path; uid, mode,
inode, size, and dev major/minor must match exactly and the descriptor is
closed in `finally`. Non-zero `statx(2)` return codes, incomplete metadata
masks, descriptor identity mismatches, and non-positive size/inode metadata are
rejected, as are non-regular library modes and non-directory or
group/other-writable ancestors at any level including `/`. The host FFI bridge
exposes an opaque library handle rather than its file descriptor, so the
verified handle still relies on pre/post-open and post-probe metadata equality
and is process-pinned; rejected probe handles are closed. The resolved OpenSSL version must pass a 3.x version range policy (EOL
1.1 or unsupported future majors are rejected fail-closed). On this Redblue
build FFI declarations and symbol handles can be validated when `--allow-ffi`
is granted, but `ffi.call` reports that the build has no native invocation
stage, so the backend honestly reports `available: no` and
`native_invocation: no`. The native path keeps one `try/finally` cleanup that
cleanses and frees EVP buffers (key, nonce, tag, AAD, input, output/plaintext,
final block, and length buffers), frees the EVP context, and retains the
`OPENSSL_buf2hexstr` allocation as a pointer handle owned by an `ASN1_STRING`
holder (`ASN1_STRING_new`/`ASN1_STRING_set0`), reads it with
`ASN1_STRING_get0_data`, cleanses it through `OPENSSL_cleanse`, and releases it
with `ASN1_STRING_free` (with a `CRYPTO_free` fallback on ownership-transfer or
symbol failure) so output, length, and tag extraction cannot leak sensitive
native memory. Only native FFI buffers are cleansed; Redblue byte-list/hex
copies made during FFI crossings are immutable and cannot be wiped (see
`secret_material_crossing_policy`), so production deployments must provide
process isolation, minimal secret lifetime, and host-level zeroization policy. `aes_gcm_platform_conformance_selftest()`
deterministically exercises this production orchestration through an isolated
native-call simulator, including hostile paths, root-only owner/mode and
ancestor-directory cases, pinned-handle reuse, NIST vectors, truncated-tag/tamper
rejection, and forced cleanup/symbol failures, without weakening fail-closed
production behavior on hosts lacking native invocation. Public tests also
include gated real native-FFI conformance assertions: when the host reports the
native backend available they run OpenSSL EVP NIST AES-128/192/256 vectors,
truncated tags, and tamper rejection through the production exports, and when
it is unavailable they assert explicit module-prefixed fail-closed behavior for
every production export. The selftest report itself explicitly marks
`conformance_mode: "in-module-simulator"`,
`real_ffi_conformance_executed: no`, `real_ffi_conformance_passed: no`,
`production_ready_claim: no`, and `production_evidence: no`;
simulator results are never accepted as real-FFI production evidence.
`aes_gcm_require_real_ffi_conformance()` is a dedicated real-FFI gate that
returns a passing record only after status evidence from actual host
`ffi.open`/`ffi.symbol`/`ffi.call` probes against the trusted libcrypto
backend executed and passed, and otherwise fails closed with an explicit
production-readiness downgrade reason.

### `aes_gcm_require_production_safe()`

Production gate. It queries `aes_gcm_platform_backend_status()` and returns
`yes` only when the native platform constant-time AES-GCM backend has the
complete consistent real-FFI evidence set: `available`, `constant_time`,
`native_invocation`, `native_supported_by_host`, `roundtrip_probe_passed`,
`nist_known_answer_probe_passed`, `pinned_handle_reused`,
`real_ffi_conformance_executed`, `real_ffi_conformance_passed`,
`conformance_mode: "real-ffi"`, and `production_ready_claim` are all `yes`.
Otherwise it fails closed with a `crypto_aes_gcm:`-prefixed quarantine and
backend-unavailable or incomplete-evidence downgrade reason; it never falls
back to the educational backend and never silently claims production safety.
The pure-Redblue educational backend remains `production_ready: no`.

### `aes_gcm_require_real_ffi_conformance()`

Real-FFI conformance gate. Unlike
`aes_gcm_platform_conformance_selftest()`, which uses an in-module simulator
and is not production evidence, this gate requires status evidence from actual
host `ffi.open`/`ffi.symbol`/`ffi.call` execution and the real NIST
known-answer/tamper/truncated-tag probe to have passed. When the trusted
libcrypto backend cannot be loaded or native invocation is unsupported, it
fails closed with an explicit production-readiness downgrade message. When
real FFI conformance passes it returns the complete evidence record with
`conformance_mode: "real-ffi"`, `real_ffi_conformance_executed: yes`,
`real_ffi_conformance_passed: yes`, and `production_ready_claim: yes` (from the
consistent real-FFI status evidence, while the module's educational backend
classification remains `production_ready: no`).

### `aes_gcm_production_encrypt` / `_decrypt` / `_seal` / `_open`

Production-facing entry points. Each one invokes
`aes_gcm_require_production_safe()` before validating or converting any key,
nonce, plaintext, ciphertext, tag, or AAD. When the platform/FFI backend is
unavailable (including the current host build), they fail closed with the
quarantine reason before argument validation and can never execute the
educational backend. When a host FFI backend with native invocation is present,
they delegate AES-GCM encryption/decryption/tag generation and verification to
OpenSSL libcrypto EVP through that backend.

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
  `pad16(data) + pad16(AAD) + 16-byte length block` plus J0 nonce-hashing
  work, where a 12-byte nonce adds 0 GHASH bytes and any other nonce adds
  `pad16(nonce) + 16` bytes (up to 272 bytes at the 256-byte nonce cap). The
  GHASH length block is fixed at 16 bytes regardless of the requested
  truncated `tag_length` from 12 to 16; caller-supplied `tag_bytes` is
  validated separately and never substituted for the length block.
  Tag-mask/encryption adds one constant 16-byte AES block independent of input
  size, a documented deliberate approximation outside the byte-scaled GHASH
  cap. Partial tail blocks are counted at their padded size, so unaligned
  lengths cannot understate the cap. Total hashing/encryption work therefore
  stays bounded even when each individual cap is satisfied. For example, a 16-byte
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
  as whole byte values and canonicalized before use, and must round-trip exactly
  through `bytes.text(...) is value`; lossy replacement or invalid-code-unit
  aliasing fails closed with a module-prefixed error. Unicode normalization is
  deliberately not applied, so NFC and NFD spellings are distinct inputs.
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
- The internal fixed-iteration tag comparison validates both tag byte lists up
  front as whole numbers in 0..255, then always iterates all 16 maximum tag
  positions with masked out-of-range positions and accumulates a squared
  difference; length/range validity is evaluated only after the loop. There is
  no early length-mismatch return and no per-byte validity branch inside the
  loop. Malformed elements still fail closed instead of raising or propagating
  NaN. Pure Redblue still executes secret-dependent interpreter operations and
  is not constant-time. Public decrypt validates tags before comparison and
  rejects strings, negatives, out-of-range values, fractional floats, NaN, and
  Infinity with a module-prefixed error.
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
  12-16 byte tags in a structurally fixed 16-iteration loop with no early exit.
  Length validity is checked only after the loop and byte validity is rejected
  up front outside it. The loop still executes secret-dependent interpreter
  operations and is not constant-time or side-channel hardened (see the
  boundary below). Supplied prefixes, extensions, and mismatched lengths are
  rejected.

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
- The tag comparison uses a structurally fixed 16-iteration loop without an
  early length-mismatch exit and without per-byte validity branches inside the
  loop, but that is only fixed-iteration in interpreter operation count. The
  interpreter does not guarantee constant-time arithmetic or memory access, and
  tag comparison timing does not make AES or GHASH constant-time. All raw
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
`constant_time: no` for the educational backend, and `side_channel_policy`
details. `aes_gcm_require_production_safe()` and the `aes_gcm_production_*`
entry points require the platform/FFI constant-time OpenSSL EVP backend and
fail closed whenever that backend is unavailable; they never silently execute
the educational backend. The legacy raw names `aes_gcm_encrypt`,
`aes_gcm_decrypt`, `aes_gcm_seal`, and `aes_gcm_open` are fail-closed stubs and
execute no cryptographic operations.

## Attribution

The algorithms follow FIPS-197 (AES) and NIST SP 800-38D (GCM). The API shapes
are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and OpenSSL EVP AEAD
(Apache-2.0). Test vectors are the NIST SP 800-38D and McGrew-Viega GCM vectors,
plus independently generated reference-GCM known answers covering key, nonce,
message, and AAD boundaries.
