# data_levenshtein — Review Hardening Ledger

Package: `packages/data_levenshtein` (pkg-data-110)
Scope: adversarial review hardening. Existing public behavior and all 28
original tests are preserved; new guard, edge-case, and bounded-stress coverage
was added.

## Changes

Source (`src/data_levenshtein.rb`, mirrored through both module symlinks):

- Materialized each input's Unicode code points once with `bytes.from_text` and
  an explicit UTF-8 decoder. The dynamic programs now index integer code-point
  lists instead of calling linear-time `text.slice` inside their inner loops.
- Replaced copy-on-`push` row construction with in-place `append` in the
  Levenshtein, Damerau-Levenshtein, and banded threshold inner loops.
- Moved the length guard after the identical-input check but before the
  empty-side shortcuts. Non-identical inputs with one empty side can no longer
  bypass the 4096-code-point cap.
- Lowered the Levenshtein, Damerau-Levenshtein, and threshold work caps to
  1,000,000 comparison cells so the worst allowed call stays below the fixed
  32,000,000-step VM budget.
- Added a threshold band-cell guard (1,000,000 cells) before the banded program
  starts. The guard normalizes the operands so the shorter text supplies the
  row dimension, making the accept/reject decision independent of argument
  order. Length-difference and `limit >= max(length)` short-circuits still run
  first as documented.
- Damerau-Levenshtein now puts the shorter text in the row position and
  encodes both inputs into dense integer character codes. Per-cell transposition
  lookups use plain lists instead of growth-sensitive dictionary lookups, so
  unique-character inputs stay linear in the number of comparison cells.
- The per-character row-history size is pre-checked against the 1,000,000-cell
  cache cap using the larger distinct-code-point count across both inputs, so
  the guard is argument-order independent and over-limit caches fail catchably
  and immediately. The retained full row matrix is bounded by the 1,000,000-cell
  comparison cap plus fewer than 9000 row-overhead cells.
- Added a 4096-code-point guard to `hamming`. Its scan is now linear over
  materialized code points rather than quadratic per-position slicing.
- Removed the unused `_dl_display` helper and its display-only constants.

## Tests

- `tests/data_levenshtein_test.rb` — original 28 tests unchanged and passing.
- `tests/data_levenshtein_hardening_test.rb` — 6 tests covering empty-side
  guard bypasses at 4096/4097 code points, identical over-limit exemptions,
  hamming at and above its cap, comparison-cell rejections for
  Levenshtein/Damerau/normalized, symmetric Damerau rolling-cache rejection in
  both argument orders (including unequal-length inputs), and threshold
  length/band rejections.
- `tests/data_levenshtein_stress_test.rb` — 5 tests covering a Levenshtein call
  at exactly 1,000,000 comparison cells, a `levenshtein_within` band just
  inside its 1,000,000-cell boundary, both argument orders of an asymmetric
  threshold at that boundary, and a Damerau-Levenshtein pair with many
  distinct characters just below its row-history cache boundary.
- `tests/data_levenshtein_edge_test.rbl` — 6 canonical `.rbl` edge tests
  covering combining marks and astral/joined emoji across every public
  function, Unicode Hamming length rejection in both argument orders, empty
  and empty-side behavior, Damerau repeated-character vectors and symmetry,
  and threshold agreement (including swapped operands) on curated boundaries.
- `tests/data_levenshtein_test.rbl` — canonical `.rbl` nominal and edge tests
  for all five public functions, including a deterministic pseudo-random
  threshold sweep over empty and Unicode operands in both argument orders.

## Verification

- `rb test` for all test files: 58/58 passing.
- `bash ops-core/verify.sh data_levenshtein` (run from the ops root): exit 0.
- `rb lint` passes for the source and all test files.

## Known limitation

The fixed 32,000,000-step VM budget remains a core runtime limit; see
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002 for the related bulk-work
concern. This package now rejects every over-limit input with a catchable
package error before the expensive work starts, and the largest advertised
single call fits safely inside that budget.
