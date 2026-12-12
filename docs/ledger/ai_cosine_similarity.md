# ai_cosine_similarity — Slice 3 Hardening Ledger

Package: `packages/ai_cosine_similarity` (pkg-ai-181)
Concept: `ai_ai_cosine_similarity`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. Every existing public API, source
function, and test assertion from the Slice 2 snapshot is preserved unchanged.
The package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 additional edge coverage (pkg-ai-181 re-verification)

Re-verified the delivered package against
`ops-core/verify.sh ai_cosine_similarity target-repo`: exit 0 (17 test files)
before any change. No source, manifest, README contract, or earlier test was
deleted or weakened, and no blocker was found.

Added `tests/ai_cosine_similarity_slice3_additional_edge_test.rbl` with 5
additive tests:

- vector mode ignores non-numeric pre-scored candidate fields while ranking by
  cosine score and preserving candidate metadata;
- vector mode rejects plain-number, zero-vector, and empty-vector candidates at
  first and last corpus positions;
- raw-score mode accepts an integer-valued float limit, rejects a negative
  fractional limit, honors a zero limit, falls back across a `nothing` limit
  alias to a later `k`, and ignores unknown option fields;
- signed-zero components behave like positive zero in dot products, norms,
  cosine similarity, and normalization;
- subnormal vectors normalize to unit length while preserving relative
  magnitude, and raw-score ranking truncates maximum-finite values stably.

Verification after the addition:

- `rb test tests/ai_cosine_similarity_slice3_additional_edge_test.rbl`: 5/5
  passing, exit 0.
- `rb lint` passes for the new test file.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (18 test files).

## Slice 3 source change

`src/ai_cosine_similarity.rbl`:

- `dot_product` now falls back to a scale-aware computation when the direct
  compensated loop raises a finite-range overflow on an intermediate product or
  partial sum. The new `_acs_scaled_dot` helper normalizes each vector by its
  largest component magnitude, accumulates the normalized dot with Kahan
  compensation, and tries three multiplication orders before declaring true
  overflow. Ordinary in-range inputs still use the original direct path, so
  exact results such as `dot_product([1, 2, 3], [4, 5, 6]) is 32` are unchanged.
- This recovers finite true sums that previously failed because only an
  intermediate product overflowed. For example
  `dot_product([1e308, 1e308], [2, -1])` now returns `1e308`,
  `dot_product([1e308, 1e308], [1e308, -1e308])` returns `0`, and
  `dot_product([1e308, 1e308], [2, -2])` returns `0`.
- Genuine overflow is still rejected with the same catchable package error:
  `dot_product([1e308, 1e308], [2, 2])`,
  `dot_product([-1e308, -1e308], [2, 2])`, and
  `dot_product([1.7e308], [2])` all raise.
- Validation order is unchanged: non-list, empty, oversized, malformed, and
  length-mismatched vectors still fail before any numeric work.

## Slice 3 residual hardening (additional)

The first scale-aware fallback normalized each whole vector by its largest
component. That lost low-order components when huge terms cancelled and a small
product determined the finite result, for example
`dot_product([1e308, 1e-300, -1e308], [1e308, 1e308, 1e308])` returned `0`
instead of `1e8`.

`_acs_scaled_dot` now classifies every term instead of scaling whole vectors:

- Terms whose direct product is finite are collected unchanged and summed by
  `_acs_sum_values`, a power-of-two magnitude-partitioned compensated expansion
  (the same Shewchuk/`math.fsum` technique used by `stats_descriptive`). This
  preserves small residuals and handles finite products whose naive partial sum
  overflows but whose true sum cancels, such as
  `[1e308, 1e308, -1e308, -1e308]`.
- Only genuinely overflowing products are rescaled by the exact power-of-two
  factor `2^-600` per factor (`2^-1200` per product). The two groups are
  combined in the scaled domain and only rescaled back once, so the old
  three-order multiplication fallback is no longer needed.
- If the overflowing group cancels exactly to zero, the finite group is returned
  at full precision, recovering `1e8` and `2e8` residuals. If the overflowing
  group is nonzero, finite terms are mapped into the same `2^-1200` domain and
  added before one guarded rescale.
- Genuine overflow is still rejected, and `dot_product([1, 2, 3], [4, 5, 6])`
  and all earlier in-range exact results are unchanged because the direct
  compensated path still runs first.

New additive test file `tests/ai_cosine_similarity_slice3_residual_test.rbl`
covers: overflowing products that cancel leaving a low-order residual in both
argument orders; crossed low/high terms where both residuals survive; finite
products whose naive sum overflows but cancels to zero; finite products whose
naive sum overflows while keeping a small residual; genuine overflow rejection
for positive and negative finite products; and 100 repeatable residual/overflow
iterations with isolation back to ordinary calls.

## Slice 3 final cancellation refinement (additional)

The direct `dot_product` compensated loop can return an exact finite zero even
when the true finite sum is a nonzero low-order residual. For example
`dot_product([1e308, 5e-324, -1e308], [1, 1, 1])` dropped `5e-324` because it is
below the ULP of the `1e308` partial, so the previous implementation returned
`0`.

`dot_product` now re-evaluates an exact-zero direct result through the existing
`_acs_scaled_dot` classifier and Shewchuk/`math.fsum` expansion. This recovers
the residual `5e-324` for all argument orders and for multiple low-order terms
(for example `2e-300 + 3e-300`), while genuine exact cancellations such as
`dot_product([1, -1], [1, 1])`, `dot_product([0], [42])`, and
`dot_product([1.7e308, 1.7e308], [1, -1])` still return plain `0`. Nonzero
direct results remain on the original fast path, so all earlier exact results
are preserved.

## Slice 3 tests

- `tests/ai_cosine_similarity_slice3_hardening_test.rbl` — 13 additive tests:
  extreme-scale cancellation recovery; finite results when only intermediate
  products overflow; commutativity of the fallback; genuine overflow rejection
  for positive, negative, and single-component cases; malformed-input ordering
  around the fallback; vector-mode ranking ignoring pre-scored candidate fields;
  candidate length mismatches at first/middle/last positions; raw-score limit
  validation with empty input; recognized limit-alias precedence and rejected
  list/record alias values; unknown option fields not masking invalid aliases;
  empty/nested candidate vectors; extreme normalization and cosine-distance
  identities; and failure isolation after a recovered overflow attempt.
- `tests/ai_cosine_similarity_slice3_stress_test.rbl` — 3 bounded stress tests:
  4,000-component catastrophic-cancellation dot product in both argument orders
  plus a finite nonzero mixed-magnitude dot; 200 repeated fallback calls
  alternating with expected overflow failures; and deterministic top-k ranking
  over 600 extreme-magnitude candidates.
- `tests/ai_cosine_similarity_slice3_edge_test.rbl` — 10 additional edge tests:
  empty options and negative-zero limits; positional ranking indexes staying
  independent of record metadata; a valid earlier candidate alias winning over
  invalid later aliases; positive fractional subnormal limit rejection for both
  vector and raw-score modes; subnormal and maximum-finite direction/identity
  checks; maximum-finite raw-score truncation with stable ties; independent
  limit/query validation on an empty corpus; limit-alias precedence that skips
  `nothing` but honors zero; candidate alias fallback past `nothing`; and
  vector-mode rejection of score-only records while ignoring pre-scored vector
  records.

- `tests/ai_cosine_similarity_slice3_contract_test.rbl` — 8 additional contract
  tests: empty query rejection before an empty corpus returns; zero-limit calls
  still validating queries, candidates, and raw scores; raw score records with
  vector payloads ranking by score rather than vector mode; maximum-finite norm
  acceptance and true norm/dot overflow rejection; zero-vector failures under a
  zero limit; candidate and limit alias precedence independent of record key
  order; and single-component maximum/subnormal sign and cosine identities.

- `tests/ai_cosine_similarity_slice3_invariants_test.rbl` — 3 additional
  invariant tests over deterministically generated finite vectors: 40 mixed
  decimal-scale vectors checking unit norm, self-cosine, and dot/cosine
  symmetry; extreme mixed maximum/subnormal directions checking range bounds and
  unit length; and a 60-candidate ranking check for non-increasing scores,
  normalized candidate vectors, preserved metadata, and top-k prefix stability.

- `tests/ai_cosine_similarity_slice3_final_hardening_test.rbl` — 10 additional
  contract tests for cosine-distance identities, `rank` alias modes, rejected
  options list/boolean/text shapes, non-list candidates, malformed raw scores,
  query validation ordering, missing candidate vector fields, alias error
  behavior, oversized-vector rejection, and per-call result independence.

- `tests/ai_cosine_similarity_slice3_extended_edge_test.rbl` — 6 additional
  edge tests: signed-zero components normalizing to plain zero; boolean scores
  rejected in raw number and record modes; boolean, text, and list limit aliases
  rejected even on an empty corpus; finite residuals surviving alongside an
  overflowing term group in both argument orders; oversized queries rejected
  before candidate scoring; and record-shaped candidate vector aliases rejected.

- `tests/ai_cosine_similarity_slice3_cancellation_edge_test.rbl` — 9 additional
  cancellation and boundary tests: subnormal residual recovery after an exact
  finite cancellation in all argument orders; multiple low-order terms surviving
  a huge cancellation (with a mirrored order); genuine exact-zero dot products
  remaining plain zero; maximum-finite whole limits accepted with exact and
  oversized boundaries; all-`nothing` aliases and unknown option fields leaving
  results untruncated; cosine-distance identities at maximum finite scale; zero
  vector failures followed by successful ordinary calls; zero limits still
  validating every raw score and vector candidate; and 100 cancellation
  iterations with periodic overflow failures and ordinary-call isolation.

## Verification

- `rb test` for all fifteen test files: 155/155 passing (38 main + 12 hardening
  + 7 extra hardening + 13 edge cases + 5 stress + 12 spec compliance + 13
  Slice 3 hardening + 3 Slice 3 stress + 10 Slice 3 edge + 6 Slice 3 residual +
  8 Slice 3 contract + 3 Slice 3 invariants + 10 Slice 3 final hardening + 6
  Slice 3 extended edge + 9 Slice 3 cancellation), exit 0.
- `rb lint` passes for the source and the new test files.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (15 test files).

## Slice 2 baseline

The following records the Slice 2 state that Slice 3 preserves.

## Repository state found

The capability registry in `authorss81/rb-pkg` already registered
`ai_cosine_similarity@0.1.0` (`index/ai/_c/ai_cosine_similarity.json`,
`capabilities/ai_ai_cosine_similarity.json`, taxonomy entry with required
functions `dot_product`, `vector_norm`, `normalize_vector`,
`cosine_similarity`). The `target-repo` snapshot did not contain the package
directory or any of its source/tests, so the package was implemented from the
registered concept spec and kept wire-compatible with the sibling
`ai_cosine_sim` primitives (the same four metric functions plus aliases).

## Public API

`src/ai_cosine_similarity.rbl` exports:

- `dot_product(first, second)`
- `vector_norm(vector)`
- `normalize_vector(vector)`
- `cosine_similarity(first, second)`
- `rank_by_score(query, candidates, options)` — stable descending-score ranking
  of vectors, vector records, raw scores, or pre-scored records
- aliases `dot`, `norm`, `normalize`, `cosine`, `cosine_sim`, `cosine_distance`,
  and `rank`

Vectors are non-empty lists of finite numbers. Caller metadata is preserved on
the ranking path, ties keep input order, and every function is pure.

## Source hardening

- Added `_acs_is_finite_number`; NaN (`value is not value`) and infinities
  (`value - value is not 0`) are rejected before arithmetic even if a future
  runtime starts producing them.
- Added `ACS_MAX_VECTOR_LENGTH = 131072` and reject over-limit vectors with a
  catchable package error before the expensive work starts, keeping a single
  call inside the VM step budget.
- Norm and cosine similarity scale by the largest component magnitude before
  squaring, so huge and tiny finite vectors do not overflow/underflow
  prematurely. Normalization divides scaled components directly and is stable
  even when the true norm exceeds the finite range.
- Norms whose true value leaves the finite number range are guard-checked and
  rejected with a catchable package error. Dot products and cosine results whose
  true value leaves the finite number range are rejected through the runtime's
  catchable overflow path instead of leaking a non-finite value.
- Sums use compensated (Kahan) accumulation for high-dimensional accuracy.
- Replaced copy-on-`push` result construction with in-place `append` so large
  accepted vectors and candidate corpora stay linear.
- Normalizes a component that is exactly zero (including negative zero) to the
  literal `0` so a negative sign cannot leak into sign-sensitive consumers.
- Ranking validates limits (`limit`, `top_k`, `topk`, `k`), rejects negative or
  fractional limits, skips `nothing` aliases, ignores unknown option fields, and
  rejects malformed candidate records and non-numeric scores.
- Replaced the ambiguous `_acs_is_vector`-only error path with
  `_acs_check_vector`, which distinguishes over-limit from malformed input.
- Every internal failure path now returns `_acs_fail(...)` directly instead of
  falling through, so a caught assertion cannot continue with a malformed
  vector, a mismatched pair, a zero scale, or a non-finite result.

## Tests

- `tests/ai_cosine_similarity_test.rbl` — 38 nominal, contract, alias, ranking,
  immutability, and failure-isolation tests.
- `tests/ai_cosine_similarity_hardening_test.rbl` — 12 edge-case tests:
  negative zero, maximum-finite normalization, exact 131,072-component cap
  acceptance followed by cap-plus-one rejection for all four required functions,
  malformed elements at first/middle/last positions, nested/record/nothing
  elements, invalid limit aliases, invalid score records and candidate aliases,
  empty-corpus limit validation, raw-score ties, and argument immutability after
  failures.
- `tests/ai_cosine_similarity_stress_test.rbl` — 5 bounded stress tests:
  8,192-component primitives with expected norm/dot values, 2,000-candidate
  stable ranking with top-k, 300 deterministic repeated calls, mixed-magnitude
  stability, and 200 alternating success/failure calls.
- `tests/ai_cosine_similarity_extra_hardening_test.rbl` — 7 additive tests:
  cosine distance, alias ranking and limits, candidate alias precedence,
  query validation before empty-corpus return, malformed second vectors,
  unknown option fields, and invalid candidate/options types.
- `tests/ai_cosine_similarity_edge_cases_test.rbl` — 13 additional boundary and
  error-propagation tests: distance range/symmetry, single-component and
  single-zero vectors, zero/equal-length/beyond-length limits, all-`nothing`
  options, invalid earlier alias precedence, nested metadata preservation for
  vector and pre-scored candidates, alias error propagation, non-vector
  argument shapes for every primitive, integer-valued components, stable ties
  under truncation and repetition, scaled/subnormal direction retention, and
  argument immutability after failed ranking.
- `tests/ai_cosine_similarity_spec_compliance_test.rbl` — 12 spec-compliance
  and extreme-value tests: subnormal direction/unit length, mixed-scale dot
  products, finite-maximum acceptance with overflow rejection, exact extreme
  cosine values, normalization of extreme candidates with metadata retention,
  non-vector query rejection, first-non-`nothing` limit precedence with a zero
  limit, candidate alias fallback versus invalid-value rejection, pre-scored
  record metadata, alias-surface immutability, empty/single-element corpus
  limits, and a bounded 400-candidate extreme ranking determinism check.

## Verification

- `rb test` for all six test files: 87/87 passing (38 main + 12 hardening +
  7 extra hardening + 13 edge cases + 5 stress + 12 spec compliance), exit 0.
- `rb lint` passes for the source and all test files.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (6 test files).

## Known limitations

- The runtime cannot construct NaN or infinity from source (division by zero
  raises), so the finiteness guard is defensive and not directly exercised by a
  test. Finite overflow paths are exercised and rejected.
- `try` / `catch` exposes only the generic text `error` (OOS-004 in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`), so tests isolate failure causes by
  rejecting one condition at a time and then asserting the same call succeeds
  after the offending value is removed.

No `[BLOCKED_BY_CORE]` condition blocked this package.

## Slice 2 auto-remediation re-verification (pkg-ai-128)

Scope: confirm the already-delivered package against
`ops-core/verify.sh ai_cosine_similarity target-repo` and add only additive
real-world edge coverage. No source, public API, manifest, README contract, or
earlier test was deleted or weakened. No FFI, shim, placeholder, or TODO exists.

Added `tests/ai_cosine_similarity_realworld_edge_test.rbl` with 6 additive
tests:

- proportional opposite vectors are anti-parallel at extreme tiny/large scales
  in both argument orders, with `cosine_distance` staying at `2`;
- cosine similarity is invariant under independent positive scaling of either
  argument;
- skipped `nothing` limit aliases still validate a later text, list, or boolean
  alias value;
- maximum-finite single components normalize to `±1`, keep their norm, and keep
  cosine/`cosine_distance` identities;
- maximum-finite mixed signs normalize symmetrically to `±sqrt(0.5)` with unit
  length;
- record `embedding` ranking preserves nested metadata, stable tie order, and
  original positional indexes across repeated `top_k` calls without mutating the
  corpus.

Verification:

- `rb test tests/ai_cosine_similarity_realworld_edge_test.rbl`: 6/6 passing,
  exit 0.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (16 test files, 161 tests).

## Slice 2 boundary hardening (pkg-ai-128, second pass)

Scope: extend the already-passing package with finite-range boundary handling
and additional failure-path coverage. No existing source function, public API,
manifest field, README contract, or test was removed or weakened. The package
remains pure Redblue with no FFI, native shims, external processes, placeholders,
or TODOs. No `[BLOCKED_BY_CORE]` condition was encountered.

### Source hardening

`src/ai_cosine_similarity.rbl`:

- `_acs_sum_values` now checks the early fast-path total for finiteness before
  returning it, so a runtime that produces a non-finite value from an
  overflowing accumulation fails through the same catchable package error as
  the partitioned path instead of leaking a non-finite dot product.
- `_acs_scaled_dot` now validates the overflowing-term group total and the
  combined scaled total before rescaling. Genuine overflow of a finite-product
  sum such as `dot_product([1e308, 1e308, 1e308], [1, 1, 1])` is still rejected,
  while finite near-maximum sums continue to flow through unchanged.

### Additional tests

`tests/ai_cosine_similarity_slice2_hardening_test.rbl` adds 9 tests:

- finite products whose true sum overflows are rejected after the fallback, with
  a normal call still succeeding afterwards;
- near-maximum finite dot sums survive intermediate partial-sum overflow,
  including mixed signs and an exact maximum cancellation;
- huge-term cancellation keeps a subnormal or low-order residual after the
  fallback, in both argument orders and with multiple low-order terms;
- near-maximum finite norms are accepted, normalization stays unit length, and a
  true norm above the finite range is rejected;
- cosine similarity and cosine distance stay exact near maximum finite scale;
- subnormal dot accumulation and normalization stay finite and directionally
  correct;
- 50 repeated near-maximum overflow failures remain isolated from ordinary dot
  product and norm calls, followed by a successful near-maximum residual;
- zero limits still validate malformed queries, candidate records, and later
  limit aliases before returning an empty list;
- near-maximum `embedding` ranking preserves metadata, stable ties, normalized
  vectors, original indexes, repeated-call determinism, and corpus immutability.

### Verification

- `rb test tests/ai_cosine_similarity_slice2_hardening_test.rbl`: 9/9 passing,
  exit 0.
- `rb lint` passes for the modified source and the new test file.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (17 test files, 170 tests).
