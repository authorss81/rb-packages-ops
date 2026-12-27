# media_ogg_page — Ogg Page Codec

Package: `packages/media_ogg_page` (pkg-media-121)
Concept id: `media_media_ogg_page`

## Implementation

Canonical source: `src/media_ogg_page.rbl`. The compatibility path
`src/media_ogg_page.rb` is a symlink to the canonical source so the two paths
can never drift. Both the package-local and repository-root `modules/` trees
expose the module through `.rbl` and `.rb` symlinks, with `.rbl` preferred by
the package metadata.

Exports:

- `parse_page_header` — parses one `OggS` page from the start of a buffer,
  validates the capture pattern, version 0, header-type bits, segment table
  size, lacing-derived body length, and (by default) the Ogg CRC-32. Failures
  return structured records rather than raising.
- `parse_page` — parses a page at a byte offset inside a larger stream.
- `compute_crc32` — non-reflected Ogg CRC-32 (polynomial `0x04C11DB7`, initial
  value 0, final value 0). Complete `OggS` pages have their checksum field
  zeroed automatically unless the caller forces the behaviour.
- `validate_crc` — validates every concatenated page in a buffer and rejects
  trailing bytes, bad structure, nonzero versions, reserved header-type bits,
  and mismatched checksums.
- `validate_crc_chunks` — validates page-aligned chunks within bounded limits.
- `lacing_segments` / `page_lacing` — report lacing count, body length,
  continuation indices (`255` values), continuation count, packet count, and
  whether the final packet is complete.
- `build_page` — serializes a page, derives lacing from the body when needed,
  rejects segment counts above 255 and body/lacing mismatches, preserves
  continuation/BOS/EOS flags, serial, sequence, and granule position, and
  writes the computed checksum.

Attribution and upstream references live in `rb.toml`.

## Tests

- `tests/media_ogg_page_test.rbl` — canonical preserved suite;
  `tests/media_ogg_page_test.rb` is a symlink to it so the compatibility path
  cannot duplicate or drift from the canonical suite.
- `tests/media_ogg_page_acceptance_test.rbl` — focused acceptance coverage for
  the known Opus fixture CRC, `255` lacing continuation, continued-flag and
  sequence round-trips, flipped-body checksum rejection, structured header
  errors, and lacing/body mismatch rejection.
- `tests/media_ogg_page_stream_test.rb` — real OpusHead fixture with a golden
  Ogg CRC, continued-page flags, lacing derivation, truncation at every byte,
  and offset parsing.
- `tests/media_ogg_page_hardening_test.rb` — maximum-size pages, input caps,
  signed granule positions, reserved header bits, and sanitized conversion
  errors.
- `tests/media_ogg_page_review_test.rb` — lacing/page disambiguation, unsafe
  bare-number granule positions, structural CRC validation, and CRC caps.
- `tests/media_ogg_page_review2_test.rb` through
  `tests/media_ogg_page_review5_test.rb` — empty-lacing edge cases, hardened
  internal helper inputs, linear fragmented stream validation, immutable
  capture/build whitelists, and stream option alias validation.
- `tests/media_ogg_page_round2_test.rb` through
  `tests/media_ogg_page_round6_test.rb` — documented chunk/stream budgets, UTF-8
  byte accounting, absolute offsets, option aliases, and boundary inputs.
- `tests/media_ogg_page_edges_test.rbl` — edge-case coverage for lacing, CRC,
  chunk emptiness, and conversion behavior.
- `tests/media_ogg_page_slice2_hardening_test.rbl` — granule sentinel/EOS and
  unsigned monotonicity invariants, unified empty-chunk semantics, pending
  buffer immutability, and independent correctness-checked CRC table views.
- `tests/media_ogg_page_slice15_hardening_test.rbl` — zero-segment pages,
  CRC-skipped offset parsing, UTF-8 text lacing, structurally invalid OggS
  pages with recomputed checksums, interleaved stream serials, and incremental
  stream-state boundary cases across every exported function.
- `tests/media_ogg_page_slice16_hardening_test.rbl` — stream seal process
  identity lifecycle: 192 distinct deterministic state seals, replay-equivalent
  final seals, pending cursor lineage binding, field-by-field tamper and
  foreign-lineage rejection, malformed-argument side-effect-free rejection,
  cumulative 64-page acceptance / 65th-page rejection / tampered accounting
  rejection, fragmented header/body cursor handling, uncached procfs source
  invariants, and fail-closed process identity.
- `tests/media_ogg_page_utf8_byte_authority_test.rbl` — byte-authoritative
  UTF-8 hardening with exact cap/cap+1 boundaries for 2/3/4-byte scalars and
  grapheme clusters, 262,144-byte input cap parity, scalar-safe astral text
  crossing the old 4096-unit boundary, malformed UTF-8 and lone surrogate
  unified error-contract parity across conversion/builder/validator/chunk/
  stream/step/parse/is_ogg_page entries, and chunk-validator byte-budget parity.

Acceptance coverage includes the known Ogg fixture, lacing values containing
`255`, a single flipped body byte failing CRC validation, and structured errors
for bad capture patterns, nonzero versions, and truncated segment tables.

`ops-core/verify.sh media_ogg_page` runs all suites and exits 0.

No `[BLOCKED_BY_CORE]` items.

## Slice 16 review fix — stream identity, cumulative budgets, scalar-safe UTF-8

- Removed every portable, PID-only, and `/proc/self/status` fallback. Stream
  seal identity requires a live procfs PID plus matching `/proc/self/stat`
  process start time on every seal, failing closed on hosts without procfs so a
  forked child can never reuse inherited parent keys.
- Stream seal keys are derived deterministically from an immutable module-load
  CSPRNG secret and the live process identity, and the complete process/seal
  context is published only after validation. Concurrent callers converge on
  identical keys and a validation failure leaves the previous complete context
  untouched.
- Added sealed cumulative stream accounting: state carries cumulative wire
  bytes and page count bound into the `ogg-stream-state-v4|` HMAC, enforcing
  the 1 MiB byte and 38,836-page budgets across every `stream_state_step` call.
  Rejected over-budget steps are side-effect-free and preserve state/pending.
- Replaced host-unit UTF-8 slicing with scalar-safe validation of the complete
  bounded scalar stream. Unified invalid-UTF-8 and malformed-byte handling:
  conversion/builder/validator/chunk/stream/step entry points raise catchable
  `media_ogg_page:` `Runtime` diagnostics; parse entry points return structured
  `bad_type`/`bad_encoding`/`too_large` records; `is_ogg_page` remains total and
  returns `no`.
- Strengthened `tests/media_ogg_page_slice16_hardening_test.rbl` with pairwise
  distinct per-step seals, deterministic replay, foreign-lineage and
  field-by-field tamper rejection, side-effect-free failed steps, cumulative
  budget exhaustion, and fragmented cursor coverage, plus scalar-safe astral
  boundary and unified invalid-UTF-8 contract parity tests in
  `tests/media_ogg_page_utf8_byte_authority_test.rbl`.
