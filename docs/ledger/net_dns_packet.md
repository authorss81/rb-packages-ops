# net_dns_packet — Review Hardening Ledger

Package: `packages/net_dns_packet` (pkg-fix-369)
Concept: `net_dns_packet.protocols.dns_packet`

Scope: address review findings for class-aware RDATA validation, strict
sequence consumption, behavioral security tests, and explicit documentation of
core/runtime blockers. The package remains pure Redblue with no FFI, native
shims, external processes, placeholders, or TODO markers.

## Canonical source and mirrors

- `src/net_dns_packet.rbl` is the single canonical source entry; `package.json`
  `main` and `rb.toml` `main` point at it.
- `modules/net_dns_packet.rbl` and `modules/net_dns_packet.rb` are synchronized
  copies of the canonical source; `src/net_dns_packet.rb` remains the thin
  compatibility entry containing `net_dns_packet.rbl`.
- `tests/modules/net_dns_packet.rbl` is the symlink to the canonical source.
- The leftover placeholder test `tests/zz_tmp_split_test.rbl` was removed.

## Review fixes

- CSYNC now validates the 32-bit SOA serial, the 16-bit flags field (only bit 0
  is defined; reserved bits 1-15 must be zero), and the NSEC-style type bitmap
  with strict window/block ordering and canonical-trailing-byte checks.
- WKS validates a 4-byte IPv4 address, protocol byte, and non-empty bitmap with
  no trailing all-zero octets.
- CERT validates certificate type against the IANA registry values, key tag,
  DNSSEC algorithm, and structured certificate body: DER SEQUENCE for
  X.509/SPKI-family types, DER OBJECT IDENTIFIER TLV with minimal DER length
  encoding for type 254, and printable ASCII for URI type 253.
- LOC validates exact 16-byte length, version 0, mantissa/exponent nibble
  domains for size/horizontal/vertical precision, and geographic latitude and
  longitude bounds around the 2^31 bias; altitude is decoded as unsigned 32-bit
  centimetre offset.
- DHCID validates identifier types 1 (client identifier) and 2 (DUID), digest
  type 1 (SHA-256), and an exact 32-byte digest; other identifier or digest
  types fail closed.
- Class handling now accepts class-independent record formats for CH (3) and
  HS (4) in addition to IN (1), while rejecting IN-specific A, WKS, AAAA, A6,
  and APL outside class IN. OPT/TKEY/TSIG remain class-independent meta
  records; other classes fail closed.
- Strict raw/name `decode_qname_sequence` calls with a positive `count` must
  consume the complete canonical wire unless `allow_trailing` is truthy.
  Header-mode calls remain bounded lookups within a validated packet scan, and
  zero-count calls retain documented boundary/end-offset semantics.
- `constant_time_text_equal` no longer early-returns on type or length
  mismatch; it normalizes inputs into byte lists, marks validity/length
  mismatches arithmetically, accumulates XOR byte differences, and branches
  only on loop bounds. Actual seal digests are fixed-width 64-character hex.
- `_NDP_CONTEXT_SEAL_KEY_FACTORY` collects 16 distinct canonical UUID v4
  samples from `uuid.generate()` with bounded retries, runs the RFC 4231
  HMAC-SHA256 self-check, and rejects constant/prefix-only/low-variation
  series using per-position distinct-character and alphabet-coverage checks
  before deriving the 32-byte domain-separated HMAC key.

## Tests

- `tests/net_dns_packet_review_369_test.rbl` — replaced source-grep-based
  security assertions with runtime/behavioral tests: export allowlist runtime
  probes, in-memory UUID format/variation sampling, public seal-backed cache
  isolation and accounting, forged packet/pointer/reserved/truncated/count
  attacks after cache population, mutable snapshot isolation, strict sequence
  consumption, CSYNC/WKS/CERT/LOC/DHCID validators, and CH/HS class handling.
- `tests/net_dns_packet_edge_test.rbl` — updated non-IN class expectations to
  accept valid CH/HS TXT records while rejecting framing errors, IN-specific
  records, and unsupported classes.
- `tests/net_dns_packet_hardening_test.rbl` — aligned strict raw sequence
  expectations with explicit `allow_trailing=yes` for prefix decoding; all
  existing hardening coverage preserved.
- `tests/net_dns_packet_test.rbl` — original nominal suite unchanged.

## Known limitations ([BLOCKED_BY_CORE])

- `[BLOCKED_BY_CORE]` Branchless/constant-time primitive: pure Redblue exposes
  no verified branchless machine-word comparison primitive, and the runtime may
  branch on types, lengths, and loop control. The package removes data-dependent
  early returns and per-byte mismatch branches for valid fixed-width seal
  digests and accumulates XOR differences arithmetically, but cannot guarantee
  execution time independent of secret inputs. A core/runtime branchless
  constant-time equality primitive is required for a strict constant-time
  contract.
- `[BLOCKED_BY_CORE]` Cryptographic entropy attestation: pure Redblue has no
  direct host CSPRNG/entropy-source primitive or attestation API. The package
  uses `uuid.generate()` (documented as the runtime's OS-backed v4 UUID
  generator), enforces canonical v4 shape, 16 distinct samples, per-position
  variation, and alphabet coverage, and mixes all samples into a
  domain-separated HMAC-SHA256 key. This rejects formatting stubs, constants,
  and simple prefix/counter generators, but cannot cryptographically prove
  unpredictability against an adversarial deterministic generator that emits
  varied v4-shaped values. A verified core CSPRNG primitive is required to
  close this residual gap.

## Follow-up review hardening

- Fail-closed `safe_text_to_bytes` wraps every untrusted `bytes_from_text` path
  (`label_is_valid`, `wire_length_of`, `encode_qname`, `validate_domain`,
  `parse_canonical_offset_key`, `seal_digest_text`, `constant_time_text_equal`),
  rejecting host encoding exceptions, non-byte entries, and lossy round-trips;
  `validate_domain` checks the complete UTF-8 byte representation before
  character-length shortcuts.
- `stats_saturating_add` clamps all cache and budget counters at
  `DNS_DECODE_STATS_MAX` (1e15, within exact integer precision), including
  caller-influenced `ndp_budget_work_units` and all limit-hit counters.
- Cache telemetry and work-note hooks remain internal; only bounded
  `decode_cache_stats` and `clear_decode_cache` are exported, with snapshots
  isolated from live state.
- `decode_resource_records_at` resets sealed budgets per validation phase so
  near-limit packets are not asymmetrically rejected by double-spent work while
  every phase remains bounded.
- `tests/net_dns_packet_review_369_test.rbl` replaces exact internal
  byte/node accounting constants with invariant assertions and adds
  adversarial Unicode property tests, near-limit record-at budget tests, and
  cache statistics/memory-growth fuzz coverage.

## Verification

- `bash ops-core/verify.sh net_dns_packet .`: exit 0, all 4 `.rbl`
  test files pass (148 tests total: nominal 13, edge 14, hardening 102,
  review 19).
- No UTF-8 BOMs, placeholders, or newly created `.rb` files.
