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

Acceptance coverage includes the known Ogg fixture, lacing values containing
`255`, a single flipped body byte failing CRC validation, and structured errors
for bad capture patterns, nonzero versions, and truncated segment tables.

`ops-core/verify.sh media_ogg_page` runs all suites and exits 0.

No `[BLOCKED_BY_CORE]` items.
