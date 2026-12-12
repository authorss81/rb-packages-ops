# media_qr_encode — Slice 3 Hardening Ledger

Package: `packages/media_qr_encode` (pkg-media-199)
Scope: Slice 3 hardening. Existing public API and all original plus Slice 2
tests are preserved unchanged. New edge-case, malformed-input, spec-compliance,
and bounded stress coverage was added.

## Changes

Canonical source (`src/media_qr_encode.rbl`):

- `_qr_is_integer()` now rejects NaN (`value is not value`) and infinities
  (`value - value is not 0`) explicitly before touching `math.floor()`, and it
  still probes `math.floor()` inside `try`/`catch` as a final safety net. This
  keeps non-finite `version`, `mask`, `quiet`, and byte-list values on the
  package's own assertion path instead of leaking a raw VM numeric error.
- No public signatures, return shapes, option semantics, matrix output, text
  rendering, or SVG rendering inside the supported range were changed.
- The original `src/media_qr_encode.rb` compatibility copy is intentionally
  preserved unchanged, as are the `modules/` symlinks.

## Tests

- Existing `media_qr_encode_test.rb` / `.rbl`, `_dump_test.rb`,
  `simple_test.rb`, and all six Slice 2 `.rbl` suites remain in place and
  passing.
- `tests/media_qr_encode_slice3_hardening_test.rbl` — 11 tests covering
  malformed option keys and ECC value types, per-field `nothing` defaults,
  fractional/non-finite numeric options, quiet-zone dimensions 0–16, quiet-zone
  module invariance, text/byte equivalence at forced versions, byte-list
  capacity transitions, oversized forced-version payloads through all four
  entry points, empty vs NUL payloads, option key order, call independence, and
  malformed byte positions.
- `tests/media_qr_encode_slice3_spec_compliance_test.rbl` — 8 tests with
  independent Python `qrcode` (BSD-2-Clause) byte-mode checksums for all
  versions 1–10 at all four ECC levels, all eight masks at versions 2 and 7,
  both format-information copies, version-information words for versions 7–10,
  alignment patterns, finder separators, timing patterns, and dark modules.
- `tests/media_qr_encode_slice3_stress_test.rbl` — 4 tests covering exact
  capacity encodes for versions 4 H, 7 Q, and 10 L, one-byte-overflow rejects,
  repeated deterministic version 2 encodes across all masks with interleaved
  noise, automatic mask stability across mixed text/byte payloads, and full
  byte-length version-selection sweeps for M and Q.
- `tests/media_qr_encode_slice3_extra_edge_cases_test.rbl` — 8 additional
  tests covering non-finite numeric options through every entry point,
  non-finite byte-list entries, huge finite values outside the supported
  ranges, whole-number float options at version 10, forced boundary versions at
  every ECC level, exact version 10 L/H text/byte capacities, multibyte
  byte-count accounting at the version 10 L limit, and recovery after failed
  non-finite encodes.
- `tests/media_qr_encode_slice3_additional_edge_cases_test.rbl` — 5 tests
  covering omitted trailing options versus explicit defaults, signed-zero and
  exponent-spelled numeric spellings, exact text/SVG bounds at the maximum
  1024-module quiet zone, forced-capacity rejection for versions 5 M, 6 Q, 8 H,
  and 9 M, and quiet-independent forced/automatic mask selection across all ECC
  levels.
- `tests/media_qr_encode_slice3_final_edge_cases_test.rbl` — 5 tests covering
  empty-list versus empty-text equivalence at all ECC levels, a complete 0..255
  byte alphabet at version 10 L, non-coercible/null/fractional/out-of-range data
  rejection through all four entry points, ECC spelling normalization, and
  quiet-zone boundary plus signed-zero normalization.
- `tests/media_qr_encode_slice3_regression_test.rbl` — 16 tests covering
  automatic-selection versus forced re-encoding for every version and ECC
  level, automatic version growth across the L and H capacity ranges,
  pre-scan rejection of oversized valid lists through all four entry points,
  finder/timing/alignment/dark-module structure for every version, and durable
  recovery after malformed payload and option failures. The version 6-10 loops
  are intentionally split into separate `6-8` and `9-10` cases so no individual
  test exceeds the VM step budget; every original version and assertion is
  retained.

## Slice 2 Follow-up Hardening

Additional edge-case work after the Slice 3 pass, with all earlier tests and the
public API preserved:

- `src/media_qr_encode.rbl` now defines `MAX_QUIET = 1024` and rejects larger
  quiet zones before text/SVG rendering, preventing pathological widths such as
  `1e300` from attempting unbounded allocation. The compatibility `.rb` copy is
  still preserved unchanged.
- `tests/media_qr_encode_slice2_resource_unicode_test.rbl` adds seven tests for
  Unicode text versus explicit UTF-8 bytes (astral, combining, NUL, accented),
  long multibyte payloads, exactly integral float options, quiet-zone widths
  from 0 through 256 plus the 1024 maximum, rejection of widths above the limit
  through all four entry points, and error recovery that leaves later
  deterministic encodes unchanged.
- The root `modules/media_qr_encode.rbl` symlink points at the canonical source
  so root-level `rb test packages/media_qr_encode/tests/...` also exercises the
  hardened implementation.

## Final Slice 3 Verification Pass

The existing canonical source and all earlier suites were re-verified before
adding coverage. Forced-mask matrices were spot-checked against an independent
Python `qrcode` (BSD-2-Clause) byte-mode encoder across versions 1-10, all ECC
levels, and all eight masks, and automatic mask selection was compared with
Project Nayuki `qrcodegen` (MIT). No mismatches were found, so no functional
source changes were required for this pass.

## Verification

- `rb test` for all three original Slice 3 files: 23/23 passing.
- `rb test` for the extra Slice 3 edge-case file: 8/8 passing.
- `rb test` for the Slice 2 follow-up file: 7/7 passing.
- `rb test` for the additional Slice 3 edge-case file: 5/5 passing.
- `rb test` for the final Slice 3 edge-case file: 5/5 passing.
- `rb test` for the Slice 3 regression file: 16/16 passing.
- `bash ops-core/verify.sh media_qr_encode target-repo`: exit 0, `[PASS]
  Package 'media_qr_encode' passed delta verification (17 test file(s))`.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Behavior continues to follow ISO/IEC 18004:2015 QR Code Model 2 and the
permissively licensed references recorded in `rb.toml`: Project Nayuki
`qrcodegen` (MIT), Kazuhiko Arase `qrcode-generator` (MIT), with independent
golden vectors from Python `qrcode` (BSD-2-Clause). This package remains an
original pure-Redblue implementation with no copied upstream source, FFI shims,
native extensions, or external processes.
