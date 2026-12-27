# data_jaro_winkler — Implementation Ledger

Package: `packages/data_jaro_winkler` (pkg-data-111)

## Scope

Pure Redblue Jaro and Jaro-Winkler similarity over Unicode code points. No FFI,
native shims, placeholders, or host processes.

## Public surface

- `jaro(first, second)`
- `jaro_winkler(first, second)`
- `jaro_winkler_with_prefix(first, second, prefix_length)`
- `jaro_winkler_with_scaling(first, second, scaling)`
- `jaro_is_match(first, second, threshold)`

The last three arguments are optional in Redblue: omitting them uses a prefix
cap of four, scaling `0.1`, and threshold `0.7` respectively.

## Implementation notes

- Inputs are decoded once into integer Unicode code-point lists with
  `bytes.from_text`, so matching and prefix scans index integers rather than
  slicing text in inner loops. The manual decoder validates lead,
  continuation-byte, overlong, surrogate, and maximum-code-point bounds so it
  cannot read past the buffer or score malformed byte sequences if the runtime
  UTF-8 invariant ever loosens.
- Public similarity functions score in the caller's argument order; the
  matcher is symmetric because matching depends only on equal code points and
  the symmetric window `floor(max(length) / 2) - 1`.
- Matching uses the conventional Jaro window `floor(max(length) / 2) - 1`,
  clamped to zero. Positions of each operand are sorted by
  `(code point, index)`, then each code-point group is matched with a single
  cursor. This reproduces the leftmost greedy match in `O(n log n)` time and
  avoids `collections` copy-on-put maps, which became quadratic on max-cap
  4096-code-point adversarial inputs.
- Transpositions are counted over the ordered matched subsequences and floored
  after division by two, matching strsim-rs. Apache Commons Text instead keeps
  the fractional half-transposition count.
- The Winkler boost is applied only when the base Jaro score is strictly
  greater than `0.7`; Apache Commons Text boosts at `>= 0.7`, so borderline
  pairs can score differently. The prefix is capped at four code points in both
  implementations. Scaling must be finite and in `0..=0.25`, which bounds the
  boost by `1 - base` and keeps the final score at or below `1`.
- Prefix lengths above four are clamped to four; negative, fractional, and
  non-numeric prefix lengths raise catchable package errors. Redblue v0.16.1
  refuses to materialize NaN or infinity (overflowing literals and invalid math
  results raise catchably), so the finite-number checks on prefix, scaling, and
  threshold are defensive; the hardening suite verifies that non-finite
  construction cannot reach the public API.
- `jaro_is_match` compares `jaro_winkler(first, second) >= threshold`
  inclusively. The name is historical; it scores Jaro-Winkler, not plain Jaro.
  Thresholds outside `0..=1` raise catchable package errors.
- Inputs longer than 4096 code points raise catchable package errors. The
  authoritative per-input cap runs before every equality, empty-side, or UTF-8
  decoding path. There is no separate code-point product cap.

## Verification

- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_test.rb`: 19/19
  passing from the repository root.
- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_hardening_test.rb`:
  10/10 passing, covering omitted-argument defaults, float-whole and clamped
  prefix values, non-finite construction rejection, exact 4096-code-point and
  1000000-cell inclusive boundaries, over-limit guards for every entry point,
  the identical/empty-side exemptions, odd-transposition flooring, strsim
  reference pairs, and Unicode boundary code points.
- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_edge_test.rbl`:
  10/10 passing, canonical `.rbl` coverage for the MARTHA/MARHTA reference
  scores, empty and one-sided extremes, zero-overlap pairs, the four-code-point
  prefix cap, inclusive `0` and `0.25` scaling, out-of-range scaling and prefix
  errors, validation-before-identical ordering, the inclusive match threshold,
  and symmetric bounded Unicode scores.
- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_realworld_test.rbl`:
  6/6 passing, additional real-world Latin name, typo, diacritic, separator,
  German sharp-s, identifier, CJK, Cyrillic, and emoji pairs whose expected
  values were produced by an independent reference implementation, plus
  prefix/scaling and inclusive-threshold checks on those pairs.
- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_acceptance_test.rbl`:
  8/8 passing, direct acceptance coverage for the exported surface, the classic
  MARTHA/MARHTA scores, empty and disjoint extremes, the four-code-point prefix
  cap measured in code points for CJK and emoji, inclusive scaling boundaries,
  explicit out-of-range errors, inclusive threshold matching, and symmetric
  bounded panic-free Unicode scores.
- `rb test packages/data_jaro_winkler/tests/data_jaro_winkler_reference_test.rbl`:
  3/3 passing, independent-reference pairs for repeated-letter windows,
  common-prefix variation, and transposition-heavy inputs
  (`PENNSYLVANIA`/`PENNSILVANIA`, `AGCA`/`AGC`, `ab`/`aab`, `aaab`/`baaa`,
  `banana`/`ananas`, `lexical`/`lexicality`, `test`/`tset`,
  `abcdef`/`badcfe`, `abcd`/`dcba`), plus symmetry, bounds, and inclusive
  threshold checks over those pairs.
- `tests/data_jaro_winkler_gap_test.rbl` (10 tests) and
  `tests/data_jaro_winkler_final_gap_test.rbl` (5 tests): per-function gap
  coverage for zero-width windows, strict 0.7 boost boundary, prefix clamping,
  boolean/list option rejection, and zero-threshold matching.
- `tests/data_jaro_winkler_review_hardening_test.rbl` (7 tests) and
  `tests/data_jaro_winkler_final_hardening_test.rbl` (5 tests): malformed UTF-8
  rejection, WTF-8/surrogate checks, memory and length caps, value equality,
  max-cap adversarial timing (`< 5s`, now ~1.6s for the file after replacing
  quadratic `collections.put` loops with sorted group matching), and generated
  symmetry/range sweeps.
- `tests/data_jaro_winkler_resumed_gap_test.rbl` (5 tests): additional distinct
  per-function cases for repeated-character Jaro matching, suffix-only
  non-boosting, whole-zero prefix/scaling, inclusive plain-Jaro threshold
  matching, and boolean/record option rejection.
- `bash ops-core/verify.sh data_jaro_winkler target-repo`: exit 0 (11 test
  files, 89 tests total).

No `[BLOCKED_BY_CORE]` findings.
