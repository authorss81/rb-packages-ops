# crypto_siphash — Hardening Ledger

Package: `packages/crypto_siphash` (pkg-crypto-137)
Concept: `crypto_crypto_siphash`

Scope: pure-Redblue SipHash-1-3 and SipHash-2-4 with 128-bit keys. Preserved
the existing `src/crypto_siphash.rbl` implementation and all three pre-existing
test files (`crypto_siphash_test.rbl`, `crypto_siphash_edge_test.rbl`,
`crypto_siphash_vectors_test.rbl`) and added one hardening test file.

## Issues found and fixed

1. `siphash_hash` called `_sp_make_state_record` with 8 arguments instead of 9,
   so the state expiry argument was missing (`nothing`) on every streaming
   update. `_sp_int_to_bytes(nothing, 4)` then crashed with
   `RuntimeError: Cannot divide non-numbers` before any test could run.
   Fixed by passing the snapshot expiry from the guarded state.
2. The state token encoding packed each streaming state through an HMAC-SHA256
   + keystream XOR + base64 scheme on every update and unpacked it the same
   way. In pure Redblue this exhausted the interpreter's step budget on the
   mixed-chunk streaming test. Replaced the token body with an opaque
   `siphash1:<serial>:<uuid nonce>` handle backed by a private module registry
   (matching the README contract): tokens carry no key material, serial and
   nonce must match the stored snapshot exactly, and forged, substituted,
   malformed, tampered or expired tokens raise typed errors.
3. Removed the dead crypto-packing helpers left behind by that replacement
   (no key material or HMAC state remains in the module).

## Behaviour verified

- Official SipHash-2-4 vectors and SipHash-1-3 vectors for every tail length.
- High-byte (`0xff`) tails of length 0..7 for both variants, all-`0xff` keys,
  40-byte messages, and multibyte UTF-8 keys of exactly 16 bytes.
- Emoji/4-byte UTF-8 text streamed across chunk boundaries matches one-shot.
- Wrong-length keys (text, list and key records) raise typed `RuntimeError`s.
- Variant aliases and style names are trimmed/case-folded; unknown, malformed
  and oversized variants/styles are rejected.
- `siphash_hash` on an empty state may switch variant; after data is absorbed
  neither `siphash_hash` nor `siphash_finish` may change the variant.
- Finishing is idempotent, branching a state is safe, and `record`/`number`/
  `little_bytes` styles match the decimal/hex/bytes renderings.
- `ops-core/verify.sh crypto_siphash` exits 0 with all 4 test files passing.

Not blocked; no `[BLOCKED_BY_CORE]` entries.
