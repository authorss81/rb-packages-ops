# ai_cosine_sim — Slice 2 Hardening Ledger

Package: `packages/ai_cosine_sim` (pkg-ai-191)
Concept: `ai_ai_cosine_sim`

Scope: harden the existing pure-Redblue cosine similarity scorer with
edge-case handling, malformed-input rejection, spec-compliance coverage, and
bounded stress tests. The original public API, manifests, README contract, and
original test suite are preserved. No C/Rust FFI, shim, placeholder, or TODO was
added.

## Repository state found

The package already shipped `src/ai_cosine_sim.rb`, `tests/ai_cosine_sim_test.rb`
(51 passing tests), a `modules/ai_cosine_sim.rb` import symlink, and matching
`package.json`/`rb.toml` metadata. The nominal suite already covered dot product,
L2 norm, normalization, cosine similarity, ranking, aliases, limits, candidate
aliases, malformed records, ties, immutability, and a 2,000-candidate stress
case.

## Public API (unchanged)

`src/ai_cosine_sim.rbl` is now the canonical entry point and
`src/ai_cosine_sim.rb` is kept byte-identical for legacy import resolution. Both
`modules/ai_cosine_sim.rbl` and the existing `modules/ai_cosine_sim.rb` symlink
are present.

- `dot_product(first, second)`
- `vector_norm(vector)`
- `normalize_vector(vector)`
- `cosine_similarity(first, second)`
- `rank_by_score(query, candidates, options)` — stable descending-score ranking
  of vectors, vector records, raw scores, or pre-scored records
- aliases `dot`, `norm`, `normalize`, `cosine`, and `rank`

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
- Dot products whose individual component products would overflow are detected
  before multiplication and recomputed with both inputs scaled by their largest
  component magnitude. This keeps cancellation cases such as
  `[1e308, 1e308] · [1e308, -1e308]` exact (`0`) while still rejecting results
  whose true value exceeds the finite range.
- Sums use compensated (Kahan) accumulation for high-dimensional accuracy.
- Replaced copy-on-`push` result construction with in-place `append` so large
  accepted vectors and candidate corpora stay linear.
- Normalization preserves exact already-unit components while mapping both
  positive and negative zero to the literal `0`, so a negative sign cannot leak
  into sign-sensitive consumers.
- Ranking validates limits (`limit`, `top_k`, `topk`, `k`), rejects non-finite,
  negative, or fractional limits, skips `nothing` aliases, ignores unknown option
  fields, and rejects malformed candidate records and non-finite scores.
- Every internal failure path returns `_acs_fail(...)` directly instead of
  falling through, so a caught assertion cannot continue with a malformed
  vector, a mismatched pair, a zero scale, or a non-finite result.
- The direct compensated dot-product accumulation is wrapped in a recoverable
  `try`/`catch`. If a partial sum (or an intermediate product the pre-check did
  not catch) leaves the finite range before later terms cancel, the scale-aware
  path is used instead of surfacing a spurious error. Genuine overflow still
  fails through `_acs_fail`. This recovers results such as
  `dot_product([1e308, 1e308, 1e308], [1.7, 1.7, -1.7]) == 1.7e308` and
  `dot_product([1e308, 1e308, 1e308, 1e308], [1.7, 1.7, -1.7, -1.7]) == 0`
  while `dot_product([1e308, 1e308, 1e308], [1.7, 1.7, 1.7])` still raises.

## Tests

Original suite preserved and passing:

- `tests/ai_cosine_sim_test.rb` — 51 nominal, contract, alias, ranking,
  immutability, and failure-isolation tests.
- `tests/ai_cosine_sim_test.rbl` — byte-identical canonical `.rbl` mirror of the
  original nominal suite, kept alongside the legacy `.rb` file.

Additive hardening suites:

- `tests/ai_cosine_sim_hardening_test.rbl` — 13 tests: negative zero, maximum
  finite normalization, exact 131,072-component cap acceptance followed by
  cap-plus-one rejection for all four required functions, malformed elements at
  first/middle/last positions, nested/record/nothing elements, invalid limit
  aliases, invalid score records and candidate aliases, empty-corpus limit
  validation, raw-score ties, argument immutability after failures, and
  dot-product cancellation when intermediate products overflow.
- `tests/ai_cosine_sim_edge_cases_test.rbl` — 12 boundary and
  error-propagation tests: single-component and single-zero vectors,
  zero/equal-length/beyond-length limits, all-`nothing` options, invalid earlier
  alias precedence, nested metadata preservation for vector and pre-scored
  candidates, alias error propagation, non-vector argument shapes, integer
  arithmetic, stable ties under truncation and repetition, scaled/subnormal
  direction retention, and failed-ranking immutability.
- `tests/ai_cosine_sim_spec_compliance_test.rbl` — 12 spec-compliance and
  extreme-value tests: subnormal direction/unit length, mixed-scale dot
  products, finite-maximum acceptance with overflow rejection, exact extreme
  cosine values, extreme candidate normalization with metadata retention,
  non-vector query rejection, first-non-`nothing` limit precedence with a zero
  limit, candidate alias fallback versus invalid-value rejection, pre-scored
  record metadata, alias-surface immutability, empty/single-element corpus
  limits, and a bounded 400-candidate extreme ranking determinism check.
- `tests/ai_cosine_sim_stress_test.rbl` — 5 bounded stress tests:
  8,192-component primitives with expected norm/dot values, 2,000-candidate
  stable ranking with top-k, 300 deterministic repeated calls,
  mixed-magnitude stability, and 200 alternating success/failure calls.
- `tests/ai_cosine_sim_extra_hardening_test.rbl` — 7 additional recovery-focused
  tests: finite results when partial sums overflow before later cancellation,
  mixed positive/negative cancellation with large tails, genuine positive,
  negative, and single-component overflow rejection, finite-maximum acceptance,
  argument immutability across recovered and rejected calls, 50 alternating
  recovered/normal/rejected dot products, zero/single-component/cross-scale
  vectors under the fallback path, and norm/ranking extremes remaining
  consistent with dot recovery.

## Verification

- `rb test` across all seven test files: 151/151 passing (51 original `.rb` + 51
  canonical `.rbl` mirror + 13 hardening + 12 edge cases + 12 spec compliance +
  5 stress + 7 extra hardening), exit 0.
- `rb lint` passes for the source and the new extra-hardening test file.
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (7 test files).

## Known limitations

- The runtime cannot construct NaN or infinity from source (division by zero
  raises), so the finiteness guard is defensive and not directly exercised by a
  test. Finite overflow paths are exercised and rejected.
- `try` / `catch` exposes only the generic text `error` (OOS-004 in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`), so tests isolate failure causes by
  rejecting one condition at a time and then asserting the same call succeeds
  after the offending value is removed.

No core compiler or stdlib blocker affected this package.

# ai_cosine_sim — Slice 3 Hardening Ledger

Package: `packages/ai_cosine_sim` (pkg-ai-201)
Concept: `ai_ai_cosine_sim`

Scope: extend the Slice 2 package with residual-preserving dot products,
ranking contract ordering, alias precedence, oversized-input rejection, and
bounded stress coverage. All earlier public APIs, manifests, source files, and
tests are preserved. No C/Rust FFI, shim, placeholder, or TODO was added.

## Source hardening

- Replaced the scale-per-vector dot fallback with the residual-preserving
  algorithm already proven in the sibling `ai_cosine_similarity` package:
  finite products are kept exactly, products that would overflow are multiplied
  in a power-of-two scaled domain, and groups are combined with a non-overflowing
  partial-sum accumulator.
- Direct compensated accumulation now falls back to the scale-aware path when
  its finite result is exactly zero, so a low-order residual is recovered after
  a huge exact cancellation. Examples:
  `dot_product([1e308, 5e-324, -1e308], [1, 1, 1]) == 5e-324`,
  `dot_product([1e308, 1e-300, -1e308], [1e308, 1e308, 1e308]) == 1e8`, and
  `dot_product([1e308, 2e-300, 3e-300, -1e308], [1, 1, 1, 1]) == 5e-300`.
- Genuine dot-product overflow is still rejected, exact-zero identities still
  return plain `0`, and every earlier finite-cancellation and maximum-finite
  case continues to pass.
- Added the power-of-two scaling, expansion-sum, and overflow-threshold helpers
  used by the residual-preserving path. Public APIs, validation rules, ranking
  stability, metadata preservation, and catchable error behavior are unchanged.
- `src/ai_cosine_sim.rbl` remains the canonical entry point and
  `src/ai_cosine_sim.rb` is kept byte-identical for legacy import resolution.

## Tests

Added `tests/ai_cosine_sim_slice3_hardening_test.rbl` with 15 additive tests:

- subnormal residual recovery and multiple low-order terms after huge
  cancellation
- finite residuals that survive alongside overflowing product groups, including
  mirrored and reordered inputs
- exact-zero and maximum-finite dot identities plus genuine overflow rejection
- maximum-finite and negative-zero limits, exact/oversized boundaries, and
  fractional subnormal limit rejection in vector and raw-score modes
- empty and zero-vector query rejection before empty-corpus returns
- zero-limit validation of queries, candidates, raw scores, and zero candidates
- raw-score records that also carry vector payloads, plus maximum-finite stable
  raw-score truncation
- candidate and limit alias precedence independent of record key order
- oversized query/candidate rejection and dimension mismatches at every corpus
  position
- signed-zero/subnormal normalization and dot identities
- deterministic generated-vector invariants and generated ranking invariants
- bounded cancellation/ranking stress with overflow isolation

Added `tests/ai_cosine_sim_edge_paths_test.rbl` with 8 more additive tests:

- candidate aliases fall through `nothing` to the next valid field independent
  of record key order
- invalid option shapes and values (text, fractional, negative, boolean, list,
  nested records, non-numeric aliases) are rejected while empty/unknown records
  remain unlimited
- vector and raw-score result shapes expose the documented `{index, score,
  vector, value}` and `{index, score, value}` fields
- raw-score maximum/zero/minimum extremes keep stable descending order under
  truncation
- maximum-finite normalization stays unit length and cosine stays clamped at
  `-1`/`1` with a zero orthogonal result
- limit alias validation and precedence hold for `limit`, `top_k`, `topk`, and
  `k`, including skipped `nothing` values
- record-candidate dimension mismatches fail at the first, middle, and last
  corpus position and for the query
- 200 alternating successful/failing ranking calls keep inputs immutable and
  leave the module usable

## Verification

- `rb test tests/ai_cosine_sim_slice3_hardening_test.rbl`: 15/15 passing.
- `rb test tests/ai_cosine_sim_edge_paths_test.rbl`: 8/8 passing.
- Full package `rb test` set: 174/174 passing, exit 0 (151 previous tests + 15
  Slice 3 tests + 8 edge-path tests).
- `rb lint` passes for the source and the new Slice 3 and edge-path test files.
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (9 test files).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Final Hardening (pkg-ai-201)

Scope: re-verify the delivered Slice 3 package and add a final additive
edge-case suite. No existing source, manifest, README contract, or test was
removed or weakened. No C/Rust FFI, shim, placeholder, or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_final_hardening_test.rbl` with 15 additive
tests:

- a `nothing` limit alias still validates a later text, negative, or fractional
  alias and rejects it
- vector-path candidates ignore unrelated (including invalid) `score` fields,
  while `embedding` still outranks `vec` per the documented alias order
- oversized vectors in `vector`, `embedding`, and `vec` record aliases are all
  rejected before scoring
- raw-score mode preserves stable descending order across interleaved numbers
  and pre-scored records, including under a `top_k` truncation
- fractional-free floating limits such as `2.0`, `0.0`, `3.0`, and `1.0` are
  accepted as whole numbers in both vector and raw-score modes
- unknown-only option records (including `{}`) remain unlimited
- subnormal identical, opposite, and orthogonal cosine pairs stay clamped and a
  mixed-scale subnormal/huge dot product resolves to its finite value
- the first valid limit alias wins even when a later alias is invalid, and
  all-`nothing` aliases fall through to a later valid alias
- huge finite whole-number limits such as `1e308` behave as unlimited in both
  vector and raw-score modes without overflowing the truncation path
- candidate alias priority holds across all three fields (`vector`, then
  `embedding`, then `vec`) when every alias carries a different direction
- raw-score mode rejects nested-list rows and records without a score, while
  pre-scored records keep their metadata and original scores untouched
- vector mode rejects records that carry only a `score` and rejects zero
  candidate vectors instead of returning a silently wrong rank
- empty raw-score lists return `[]` for valid limits but still validate and
  reject a negative limit
- tie order stays stable across interleaved numeric scores and pre-scored
  records with identical values
- an empty `vector` alias is rejected instead of falling through to a valid
  `embedding` alias

## Verification

- `rb test tests/ai_cosine_sim_slice3_final_hardening_test.rbl`: 15/15 passing.
- Full package `rb test` set: 189/189 passing, exit 0 (174 previous tests + 15
  final-hardening tests).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (10 test files).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 2 Final Edge Verification (pkg-ai-191)

Scope: re-run the ops delta gate against the existing Slice 2/3 implementation
and add one last additive edge-contract suite. No source, manifest, README
contract, or earlier test was deleted, weakened, or reordered. No C/Rust FFI,
shim, placeholder, or TODO was introduced.

## Source status

The implementation already contained the Slice 2 hardening plus Slice 3
residual-preserving dot product, so no new source defect was found and no source
file required a behavioural change. `src/ai_cosine_sim.rbl` remains the
canonical entry point and `src/ai_cosine_sim.rb` remains byte-identical for
legacy import resolution.

## Tests

Added `tests/ai_cosine_sim_slice2_final_edge_test.rbl` with 8 additive
cross-path tests:

- cosine similarity is invariant under positive component scaling from
  subnormal magnitudes through the largest finite magnitudes
- normalization is idempotent for subnormal, maximum-finite, and already-unit
  vectors while staying unit length
- residual-preserving dot products are symmetric after exact cancellation and
  agree with the finite mixed-scale value
- ranked records expose exactly four public keys (`index`, `score`, `vector`,
  `value`) on the vector path and exactly three (`index`, `score`, `value`) on
  the raw-score path, with no internal `neg` key leak
- negative-zero raw scores tie with positive zero and keep stable input order
- every primitive alias and the ranking alias agree with their canonical
  function on the full result surface
- candidate aliases fall through `nothing` for `vector` and `embedding` to a
  valid final `vec` field
- a successful ranking leaves the corpus order and nested metadata untouched
  while returning the expected descending order

## Verification

- `rb test tests/ai_cosine_sim_slice2_final_edge_test.rbl`: 8/8 passing.
- `rb lint tests/ai_cosine_sim_slice2_final_edge_test.rbl`: exit 0.
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (11 test files, 197 total assertions across the preserved and additive
  suites).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Boundary Hardening (pkg-ai-201)

Scope: re-verify the delivered Slice 3 package against `ops-core/verify.sh` and
add one final additive suite for the maximum-finite boundary, where finite
results require intermediate-overflow recovery, exact cancellation, correct
rounding, and range rejection. No existing source, manifest, README contract,
or test was removed or weakened. No C/Rust FFI, shim, placeholder, or TODO was
added. No source change was needed: the residual-preserving implementation
already handles these cases.

## Tests

Added `tests/ai_cosine_sim_slice3_boundary_hardening_test.rbl` with 12 additive
tests:

- dot products whose intermediate accumulation overflows but whose true result
  is exactly the maximum finite value (and its negative) are accepted
- dot products whose true result rounds just beyond the maximum finite value
  are rejected, including small and large positive tails after cancellation
- finite dot products just below the maximum round consistently with the direct
  non-overflowing path and stay below the maximum
- `vector_norm` accepts a single maximum finite component and rejects norms
  whose true value exceeds the finite range, including mixed-sign inputs
- normalization of maximum finite vectors stays unit length with the expected
  component signs
- cosine similarity of maximum finite identical, opposite, and orthogonal pairs
  stays clamped and exact
- boolean, list, nested-record, and bare-list limit shapes are rejected instead
  of coerced
- invalid non-`nothing` `vector`/`embedding` aliases (bad element, text, empty
  list) never fall through to a later valid alias
- vector ranking rejects `nothing`, numeric, text, and record queries
- raw-score ranking rejects `nothing`, boolean, nested-list, and non-numeric
  record rows
- a dimension mismatch in the middle of a corpus leaves every nested corpus
  vector untouched
- maximum finite ranking preserves descending order, exact `1`/`0`/`-1` scores,
  and candidate metadata

## Verification

- `rb test tests/ai_cosine_sim_slice3_boundary_hardening_test.rbl`: 12/12
  passing.
- `rb lint tests/ai_cosine_sim_slice3_boundary_hardening_test.rbl`: exit 0.
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (12 test files, 209 total assertions across the preserved and additive
  suites).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Additive Edge and Stress (pkg-ai-201)

Scope: re-verify the delivered Slice 3 package and add a final additive suite
for single-component maximum-finite behavior, mixed vector/record tie handling,
scalar candidate rejection, empty raw-score limit validation, all-`nothing`
limit aliases, maximum-finite ranking metadata, and bounded determinism. No
existing source, manifest, README contract, or test was removed or weakened. No
source change was needed: the residual-preserving implementation already handles
these cases. No C/Rust FFI, shim, placeholder, or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_edge_stress_test.rbl` with 11 additive tests:

- single maximum-finite components are exact in `dot_product`, `vector_norm`,
  and `normalize_vector`, while its squared product is still rejected
- maximum-finite opposite vectors stay orthogonal under scaling, and a failed
  `dot_product` leaves the module reusable
- `rank_by_score` keeps stable tie order across mixed raw-vector and
  vector-record candidates while preserving their metadata
- single-component queries rank purely by sign with stable ties and correct
  truncation
- vector ranking rejects scalar, boolean, empty-list, and `nothing` candidate
  shapes
- raw-score ranking validates limits against an empty list and rejects negative
  or fractional aliases
- a zero raw-score limit truncates otherwise rankable records while larger
  limits keep descending order
- all-`nothing` limit aliases mean unlimited in both ranking modes
- maximum-finite candidate corpora normalize to unit length and rank with exact
  `1`, `0`, and `-1` scores while keeping metadata
- a 500-candidate mixed-direction corpus ranks deterministically under `top_k`
  without mutating the corpus
- 100 alternating malformed calls leave primitives and ranking usable

## Verification

- `rb test tests/ai_cosine_sim_slice3_edge_stress_test.rbl`: 11/11 passing.
- `rb lint src/ai_cosine_sim.rbl`: exit 0.
- `rb lint tests/ai_cosine_sim_slice3_edge_stress_test.rbl`: exit 0.
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (13 test files, 220 total assertions across the preserved and additive
  suites).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Malformed/Property/Stress (pkg-ai-201)

Scope: re-verify the delivered Slice 3 package against `ops-core/verify.sh` and
add one final additive suite that cross-checks mathematical invariants against
the documented API and exercises malformed inputs across every primitive,
ranking mode, option shape, and candidate alias. No existing source, manifest,
README contract, or test was removed, weakened, or reordered. No source change
was needed: the residual-preserving implementation already satisfies these
cases. No C/Rust FFI, shim, placeholder, or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_malformed_property_test.rbl` with 16 additive
tests:

- dot product agrees with the squared norm and the Cauchy-Schwarz bound across
  tiny, ordinary, and huge positive scales
- cosine similarity is symmetric, sign-aware, and invariant under reciprocal
  tiny/huge positive scaling while remaining parallel/opposite at extremes
- normalization of generated mixed-magnitude vectors is unit length, preserves
  dimensions, and reproduces the original direction
- ranked vector scores equal direct cosine scores, normalized outputs are unit
  length, metadata is retained, and scores stay in descending order
- text, boolean, record, nested-list, and `nothing` elements are rejected at the
  first, middle, and last position of dot, norm, normalize, and cosine
- dimension mismatches are rejected for dot and cosine at one-, two-, and
  three-component boundaries
- text, boolean, list, nested-record, non-numeric, negative, and fractional
  option shapes are rejected instead of coerced while unknown-only records stay
  unlimited
- candidate aliases accept only valid lists, honor `vector` then `embedding`
  then `vec` precedence, and fall through `nothing`
- raw score mode ignores invalid vector/embedding payloads, preserves nested
  metadata, and ranks mixed numbers and scored records stably under a limit
- over-cap vectors are rejected by norms, dot products, and the `vec` alias
  while the module remains usable
- one thousand mixed vector/embedding/vec candidates rank deterministically
  under `top_k` with descending non-increasing scores and no corpus mutation
- 200 alternating malformed and valid calls stay isolated across primitives and
  both ranking modes
- primitive and ranking aliases agree with their canonical functions and
  propagate malformed-vector and zero-normalization failures
- normalization preserves exact zero components, keeps dimensions, and is
  idempotent for ordinary, subnormal, and huge mixed-sign vectors
- 512-component alternating-sign vectors keep dot/norm identity, dot symmetry,
  and opposite-direction cosine clamped to negative one
- equal vector scores retain stable input order under `limit`, preserve the
  original record objects, and leave nested candidate vectors untouched

## Verification

- `rb test tests/ai_cosine_sim_slice3_malformed_property_test.rbl`: 16/16
  passing.
- `rb lint tests/ai_cosine_sim_slice3_malformed_property_test.rbl`: exit 0.
- Full package `rb test` set: 236/236 passing (220 previous assertions + 16
  additive).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (14 test files).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Auto-Remediation Verification (pkg-ai-201)

Scope: re-run the single-target delta gate against the delivered Slice 3
package and fix only the remaining spec-compliance gap found by the added
edge-case suite. No existing source, manifest, README contract, or test was
removed or weakened. No C/Rust FFI, shim, placeholder, or TODO was added.

## Source fix

The cosine denominator was computed as two independent square roots:
`sqrt(first_total) * sqrt(second_total)`. For equal-direction vectors such as
`[1, 0, 2]` this could round to `0.9999999999999998` even though the vectors are
identical, violating the documented "parallel vectors return 1" contract. The
denominator now uses the algebraically equivalent, better-rounded
`sqrt(first_total * second_total)`. Each scaled total is at least `1` and at
most the vector-length cap, so the product can neither underflow nor overflow.
Identical and opposite vectors now return exact `1` and `-1`, including
non-power-of-two and scalar-multiple inputs, while all earlier scores and
tolerances remain unchanged.

## Tests

Added `tests/ai_cosine_sim_slice3_remediation_test.rbl` with 12 additive tests:

- semantic search with zero query/candidate components, exact parallel and
  opposite cosine values, negative scaling, and normalized zero components
- direction-based ranking across scaled duplicates and orthogonal candidates
  with exact ties, truncation, normalized outputs, and metadata preservation
- finite residuals after huge cancellation, maximum-finite norms, and genuine
  overflow rejection
- maximum-finite candidate aliases (`vector`, then `embedding`, then `vec`)
  keeping exact `1`, `0`, and `-1` scores and original metadata
- limit boundary forms (`-0.0`, `0.0`, `2.0`, `1e308`, all-`nothing` plus a
  valid alias, and a whole-float raw-score limit)
- three-way candidate alias precedence plus rejection of an invalid earlier
  non-`nothing` alias
- mixed raw numbers and pre-scored records ranked stably under a `top_k` limit
- malformed shapes rejected across every primitive and both ranking modes
- a mid-corpus failure leaving the corpus untouched and the module reusable
- 64 deterministic generated vector rounds checking dot commutativity, cosine
  symmetry/bounds, norm-square identity, and normalization invariants
- 100 generated mixed-scale candidates whose ranked scores match direct cosine
  and whose normalized vectors stay unit length
- 3,000-candidate deterministic ranking under `top_k` with stable indexes,
  stable scores, and an immutable corpus

## Verification

- `rb test tests/ai_cosine_sim_slice3_remediation_test.rbl`: 12/12 passing.
- `rb lint src/ai_cosine_sim.rbl`: exit 0.
- `rb lint tests/ai_cosine_sim_slice3_remediation_test.rbl`: exit 0.
- Full package `rb test` set: 248/248 passing (236 previous assertions + 12
  additive).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (15 test files).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Residual Edge Verification (pkg-ai-201)

Scope: re-run the single-target delta gate against the delivered Slice 3
package and add one final additive suite for single-component finite-range
boundaries, signed maximum-finite normalization, reciprocal extreme magnitudes,
and cross-path ranking contracts. No existing source, manifest, README
contract, or test was removed, weakened, or reordered. The already-delivered
`cosine_similarity` denominator fix remains the only source change. No C/Rust
FFI, shim, placeholder, or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_residual_edge_test.rbl` with 11 additive
tests:

- a single maximum-finite component stays exact in `dot_product` under `1` and
  `-1`, while multiplying it by `1.1` in either sign is rejected
- single signed maximum-finite and minimum-subnormal components produce positive
  norms and exact `1`/`-1` normalization
- reciprocal tiny/huge cosine pairs keep exact `1` and `-1`, and mixed-axis
  extreme pairs stay orthogonal
- raw-score ranking orders maximum-finite, zero, minimum-finite, and duplicate
  maximum values stably, including under truncation
- maximum-finite record candidates return exact `1`, `0`, and `-1` scores with
  normalized vectors and preserved metadata
- a valid `vector` alias ignores malformed later `embedding`/`vec` aliases,
  while an invalid first alias still fails even when later aliases are valid
- first valid limit-alias precedence holds for whole floats, `-0.0`, skipped
  `nothing` aliases, and a later invalid alias
- rejected negative and fractional limits leave the corpus untouched and the
  module usable
- a zero limit still validates zero candidates, malformed candidate records,
  and malformed raw-score rows before truncating
- 100 alternating maximum-finite and malformed calls stay isolated, leaving
  primitives, aliases, and ranking usable

## Verification

- `rb test tests/ai_cosine_sim_slice3_residual_edge_test.rbl`: 11/11 passing.
- `rb lint tests/ai_cosine_sim_slice3_residual_edge_test.rbl`: exit 0.
- Full package `rb test` set: 259/259 passing (248 previous assertions + 11
  additive).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (16 test files).

No core compiler or stdlib blocker affected this slice.

# ai_cosine_sim — Slice 3 Auto-Remediation Final Verification (pkg-ai-201)

Scope: re-run the single-target delta gate against the delivered Slice 3
package and add one final additive suite that cross-checks residual-preserving
dot products, reciprocal extreme scaling, signed maximum-finite normalization,
raw-score versus vector-path separation, malformed option/alias shapes, and
failure isolation. No existing source, manifest, README contract, or test was
removed, weakened, or reordered. The verification gate already passed, so no
source change was needed. No C/Rust FFI, shim, placeholder, or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_autoremediation_test.rbl` with 15 additive
tests:

- realistic semantic search across numeric, `embedding`, and `vec` candidates
  ranks by direction, normalizes outputs, keeps metadata, and leaves the corpus
  untouched
- finite products whose naive sum overflows keep their residual in both operand
  orders, including maximum-finite cancellation and exact-zero identities
- crossing low-order residuals survive alongside overflowing product groups
- cosine similarity is symmetric and invariant under reciprocal `1e-150` /
  `1e150` independent scaling while staying anti-parallel at extreme scales
- maximum-finite mixed-sign and uniform vectors normalize to unit length with
  the expected component values, and true norm overflow is rejected
- raw-score mode ignores invalid `vector`/`embedding`/`vec` payloads, preserves
  metadata, and leaves original records unchanged
- skipped `nothing` limit aliases still reject later boolean, list, text, and
  record values while unknown-only records stay unlimited
- vector mode rejects scalar, boolean, `nothing`, empty, empty-vector-alias,
  zero-vector, and malformed-element candidates, and a mid-corpus mismatch
  leaves every nested vector intact
- candidate alias precedence is independent of record key order, a valid
  `vector` ignores malformed later aliases, and an invalid first alias fails
- raw-score ties stay stable across interleaved numbers and pre-scored records
  under a `top_k` limit
- maximum-finite raw extremes with a positive subnormal truncate in strict
  descending order
- signed zero and subnormal components keep plain directions and unit length
- oversized vectors are rejected by every primitive and by `vector`,
  `embedding`, and `vec` aliases before scoring, leaving the module usable
- 100 alternating recovered-residual and genuine-overflow dot products stay
  isolated, deterministic, and do not mutate their arguments
- limit extremes (`-0.0`, zero, whole floats, `1e308`), empty corpora, and empty
  queries validate before truncation or failure

## Verification

- `rb test tests/ai_cosine_sim_slice3_autoremediation_test.rbl`: 15/15 passing.
- `rb lint src/ai_cosine_sim.rbl`: exit 0.
- `rb lint tests/ai_cosine_sim_slice3_autoremediation_test.rbl`: exit 0.
- Full package `rb test` set: 274/274 passing (259 previous assertions + 15
  additive).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (17 test files).

No core compiler or stdlib blocker affected this slice.


# ai_cosine_sim — Slice 3 Contract, Malformed-Input, and Stress Verification (pkg-ai-201)

Scope: re-run the single-target delta gate against the delivered Slice 3
package and add one final additive suite that exercises signed-zero and
maximum-finite single components, finite residuals after exact cancellation,
limit-alias precedence independent of record key order, malformed option
records, invalid candidate aliases that must not fall through, raw-score and
vector-path field isolation, mid-corpus failure isolation, generated-vector
invariants, mixed-scale ranking, and a 4,000-candidate mixed-alias stress case.
No existing source, manifest, README contract, or test was removed, weakened,
or reordered. No source change was needed: the residual-preserving
implementation already satisfies these cases. No C/Rust FFI, shim, placeholder,
or TODO was added.

## Tests

Added `tests/ai_cosine_sim_slice3_contract_stress_test.rbl` with 13 additive
tests:

- single-component signed-zero, maximum-finite, and zero-vector contract values
  remain exact, including positive/negative maximum-finite normalization
- maximum-finite dot identities return exact `1.7e308`/`0` while a genuine
  three-term overflow is rejected and leaves the module reusable
- finite cancellation residuals (`5e-324`, `1e-300`) survive in either operand
  order and exact cancellation returns plain `0`
- limit aliases honor fixed `limit`, `top_k`, `topk`, `k` precedence regardless
  of record key order, including skipped `nothing`, signed zero, and whole-float
  limits
- malformed option records and limit shapes (lists, nested records, booleans,
  text, list values) are rejected without coercion while empty/unknown records
  stay unlimited
- invalid first/second/third candidate aliases fail instead of silently falling
  through, while an all-`nothing` chain still reaches a valid `vec`
- raw-score mode ignores malformed vector payloads and keeps record metadata,
  and vector mode ignores unrelated invalid `score` fields
- a mid-corpus malformed candidate leaves every nested vector untouched and the
  module usable for both vector and raw-score ranking
- 200 generated 16-component vectors keep dot commutativity, norm-square
  identity, cosine bounds/symmetry, normalization length, and ranked-score
  agreement with direct cosine
- 300 generated mixed-scale candidates rank 25 deterministic results whose
  scores match direct cosine and whose normalized vectors are unit length
- 4,000 mixed `vector`/`embedding`/`vec` candidates rank with stable tie order
  under an exact `top_k`, preserving metadata and corpus immutability
- alternating malformed and valid calls leave every primitive, alias, and both
  ranking modes usable

## Verification

- `rb test tests/ai_cosine_sim_slice3_contract_stress_test.rbl`: 13/13 passing.
- `rb lint src/ai_cosine_sim.rbl`: exit 0.
- `rb lint tests/ai_cosine_sim_slice3_contract_stress_test.rbl`: exit 0.
- Full package `rb test` set: 296/296 passing (283 previous assertions + 13
  additive).
- `ops-core/verify.sh ai_cosine_sim target-repo` from the ops root: exit 0
  (19 test files).

No core compiler or stdlib blocker affected this slice.
