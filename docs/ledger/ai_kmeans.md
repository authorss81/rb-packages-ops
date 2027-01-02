# ai_kmeans — Slice 3 Hardening Ledger

Package: `packages/ai_kmeans` (pkg-ai-158)
Concept: `ai_ai_kmeans`
Scope: extend the existing pure-Redblue K-Means package with edge-case
hardening, malformed-input coverage, documented spec compliance, and bounded
stress tests. The original public API, manifests, README contract, and original
test suite are preserved. No C/Rust FFI, shim, placeholder, or TODO was added.

## Public API (unchanged)

`src/ai_kmeans.rbl` remains the canonical entry point and `src/ai_kmeans.rb` is
kept byte-identical for legacy import resolution. The documented surface is
unchanged:

- `euclidean_dist(first, second)`
- `assign_cluster(point, centroids)` / `assign_cluster_reversed(centroids, point)`
- `assign_clusters(points, centroids)`
- `compute_centroids(points, ...)`
- `inertia(points, ...)`
- `kmeans_fit(points, k, options)`
- `predict(point, model)`
- `silhouette_nearest(point, centroids)`

Existing deterministic seeding, tie-breaking (lowest index), empty-cluster
stability, option aliases, model aliases, and scikit-learn-style record fields
are retained.

## Source hardening

- Added `AKM_SAFE_SQUARE_LOW = 1.0e-100` and extended k-means++ D² sampling to
  rescale when the largest nearest-centroid distance is subnormal-scale as well
  as when it is huge. Previously, distances around `1.0e-200` squared to `0`,
  making every sampling weight zero and forcing the cyclic fallback instead of
  the intended weighted pick. Tiny-coordinate k-means++ now selects the dominant
  far point deterministically.
- Kept the overflow-side scaling at `AKM_SAFE_SQUARE = 1.0e100`, so both huge
  and tiny finite inputs normalize into a safe sampling range.
- Kept all existing validation gates: finite-number checks before arithmetic,
  non-empty vector and point-list checks, equal dimensions, integer-only `k`
  and assignment indexes, range checks, 1,048,576-coordinate vector cap,
  non-negative limits, record-only options, and catchable failures.
- Kept the scaled Euclidean norm for very large and very small coordinates and
  the overflow-safe incremental centroid mean. Distances whose true result
  exceeds the finite double range (for example `1.0e308` to `-1.0e308`) fail
  through the normal catch path instead of leaking a non-finite value.
- Added explicit finiteness guards around the Euclidean peak/result and the
  accumulated inertia, so range overflow is reported as a deterministic,
  catchable `ai_kmeans:` failure even on runtimes that would otherwise carry a
  non-finite value silently.
- `inertia` now accepts an explicit `nothing` sentinel for the omitted
  assignments argument when centroids are supplied second. This is equivalent to
  the existing auto-assignment form, while `nothing` without any centroids still
  fails through the documented missing-centroid path.
- `kmeans_fit` now rejects a `centroids` or `initial_centroids` option key whose
  value is `nothing`, matching the existing rule that known option keys holding
  `nothing` are malformed. A valid first explicit-centroid key still takes
  precedence over a malformed later alias.

## Tests

Existing suites preserved and passing:

- `tests/ai_kmeans_test.rbl` — 80 original tests.
- `tests/ai_kmeans_edge_test.rbl` — 31 edge tests.
- `tests/ai_kmeans_slice3_edge_cases_test.rbl` — 15 tests.
- `tests/ai_kmeans_slice3_error_paths_test.rbl` — 9 tests.
- `tests/ai_kmeans_slice3_spec_compliance_test.rbl` — 19 tests.
- `tests/ai_kmeans_slice3_stress_test.rbl` — 8 tests.
- `tests/ai_kmeans_slice3_hardening_extra_test.rbl` — 12 tests covering:

- subnormal-scale k-means++ sampling and deterministic tiny-coordinate fitting
- subnormal nearest-centroid assignment and subnormal diagonal distances
- high-dimensional `1.0e300` coordinates through the scaled norm
- catchable failures for unrepresentable distances and inertia, followed by
  fresh successful calls from the same module instance
- alternating maximum-magnitude centroid means and stable huge previous
  centroids for empty clusters
- integral floating-point labels and negative-zero assignments
- fractional labels just above a whole number rejected in both compute and
  inertia paths
- huge finite points with a representable spread producing exact inertia
- malformed elements at the first, middle, and last vector position rejected
  before arithmetic, with a successful call afterward

Added `tests/ai_kmeans_slice3_additional_hardening_test.rbl` — 12 tests covering:

- non-finite iteration and tolerance options rejected
- near-integer and negative-zero `k` values rejected
- non-text/non-list `init` values and mismatched init centroid lists rejected
- integral floating-point iteration and tolerance options accepted
- empty and non-vector previous-centroid lists rejected
- silhouette ties resolved through the lowest own-centroid index
- assignment gaps inferred with a deterministic empty-cluster fallback
- empty nested point vectors rejected
- every init mode handling identical points with `k` equal to the point count
- failures across multiple entry points leaving the module fully usable

Added `tests/ai_kmeans_slice3_contract_matrix_test.rbl` — 13 tests covering:

- rejecting a silently ignored fourth argument when a previous-centroid list is
  supplied as the third argument
- previous centroids replacing only empty clusters and leaving populated means
  untouched
- `predict` precedence when `centroids` is valid while later aliases are invalid
- one-dimensional fits recovering ordered cluster means and labels
- scaled Euclidean norms across 256 huge and 256 tiny dimensions
- text, record, and boolean point values rejected by every data-set entry point
- integral floating-point and signed-zero assignment labels accepted
- malformed inertia centroid dimensions and assignment containers rejected
- zero-tolerance convergence with explicit stable centroids
- huge finite silhouette distances kept finite
- empty and record previous-centroid values rejected in inferred-k form
- a 40-point, 128-dimensional two-blob fit with stable labels

Added `tests/ai_kmeans_slice3_final_hardening_test.rbl` — 10 tests covering:

- malformed previous-centroid vectors rejected at the first, middle, and last
  position
- inertia centroid-dimension mismatches rejected in both argument orders
- ragged data rejected before an explicit seed is honored
- many-way assignment ties resolved to the lowest centroid index
- silhouette point validation and dimension mismatch paths
- malformed points rejected for every `predict` model alias
- explicit centroids taking precedence over an unknown init name
- first and last empty clusters preserved from previous centroids
- inferred-k leading gaps replaced only for the empty clusters
- controlled numeric failures leaving all entry points usable

Added `tests/ai_kmeans_slice3_remediation_test.rbl` — 12 tests covering:

- empty explicit centroid lists rejected in both `centroids` and `init` slots
- missing options and an empty options record producing identical defaults
- wrong-dimension previous centroids rejected in inferred-k form
- empty centroid lists rejected by `inertia` in both argument orders
- records with no usable centroid alias and empty alias lists rejected by
  `predict`
- a malformed final centroid rejected by `assign_clusters` without mutating
  either input list
- duplicate centroids resolving to the first index for `assign_cluster`
- `silhouette_nearest` returning zero for duplicate centroids
- non-finite previous centroids rejected in both the third and fourth argument
  positions
- empty points hidden inside an explicit seed rejected before fitting
- repeated malformed calls leaving a later fit deterministic
- exact zero distances for equal extreme vectors

Added `tests/ai_kmeans_slice3_robustness_extra_test.rbl` — 9 tests covering:

- canonical option names taking precedence over their aliases for iterations,
  tolerance, and explicit centroids
- negative tolerance and fractional or negative iteration values rejected
- ambiguous `inertia` input where both arguments look like vector lists rejected
- `compute_centroids` and `inertia` leaving their point, assignment, centroid,
  and previous-centroid inputs unmodified
- `predict` rejecting an empty `centroids` field before later model aliases
- `silhouette_nearest` handling three centroids with duplicates and lowest-index
  own-centroid ties
- integral floating-point `k` combined with previous centroids in `k` form

Added `tests/ai_kmeans_slice3_contract_extra_test.rbl` — 13 tests covering:

- the new `inertia` omitted-assignment `nothing` sentinel plus rejection when no
  centroids are supplied
- every documented init alias on a single-point data set
- signed-zero tolerance and integral floating-point iteration limits
- `nothing` values for every known option key rejected
- an explicit `nothing` inferred-`k` slot in `compute_centroids`
- deterministic fallback and previous-centroid retention for trailing empty
  clusters
- assignments-only inertia with a trailing cluster gap
- one-cluster fitting back to the global mean for every init mode
- `silhouette_nearest` selecting the nearest non-adjacent other centroid
- deterministic fitting of one thousand points and stable assignment boundaries
  over ten thousand points

Added `tests/ai_kmeans_slice3_per_function_gap_test.rbl` — 13 tests covering:

- `nothing` and boolean values rejected in both `euclidean_dist` argument slots
- `nothing` point/centroid values rejected by `assign_cluster`,
  `assign_cluster_reversed`, and `assign_clusters`
- `compute_centroids` inferred-k previous centroids supplied in the fourth slot,
  malformed previous values in that same slot, and an explicit `nothing` fourth
  slot with previous centroids third
- assignments-only `inertia` with an explicit `nothing` sentinel and missing
  points rejected
- explicit `kmeans_fit` centroids taking precedence over an invalid `init`
  value, plus `nothing` values for `centroids`/`initial_centroids` rejected
- `predict` rejecting `nothing` centroid alias fields before later aliases
- `silhouette_nearest` selecting from the second of exactly two centroids and
  rejecting `nothing` plus empty centroid vectors

The legacy `.rb` test mirror `tests/ai_kmeans_test.rb` is also preserved and
passes.

## Verification

- `bash ops-core/verify.sh ai_kmeans target-repo`: exit 0,
  `[PASS] Package 'ai_kmeans' passed delta verification (16 test file(s))`.
- `rb test` on the fifteen `.rbl` test files: 265/265 passing.
- `rb lint` passes for the canonical source, legacy source mirror, and both new
  test files.

No `[BLOCKED_BY_CORE]` items were encountered. The package never edits the
shared `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Attribution

K-Means semantics and convergence conventions follow scikit-learn `KMeans`
(BSD-3-Clause, https://scikit-learn.org) and NumPy `linalg.norm`
(BSD-3-Clause, https://numpy.org).


## Slice 25 Review-Blocker Hardening

- Bound alias pre-flight scans and structural comparisons to the caller's
  active initialization/fit work limit in addition to the package node
  ceiling. Exported `_akm_initial` with a tiny limit now fails with the alias
  work-budget message instead of walking up to 524,288 nodes first.
- Reconcile `kmeans_fit` labels and centroids after the main loop. On a
  tolerance/converged stop, labels and centroids are reconciled to a fixed
  point (with a stable fallback if floating-point means oscillate); on a
  non-converged iteration cap, the loop centroids are kept and one final
  assignment pass updates labels. Returned assignments now match
  `predict`/`assign_clusters` against the returned centroids, and inertia is
  recomputed for that consistent pairing. Reconciliation work is charged to
  the cumulative fit budget and is covered by the pre-initialization reserve.
- Added an allowlist-probing fast path in `_akm_options` so valid option
  records are validated without calling `keys()`, avoiding full key-list
  materialization for every normal call.
- Added `tests/ai_kmeans_slice25_review_blockers_test.rbl` with adversarial
  tests for caller-limit-capped alias scans and large-tolerance /
  one-iteration label-centroid reconciliation.

## Slice 26 Review-Blocker Follow-up

- Unified strict inertia underflow across `kmeans_fit` as well: a fit whose
  nonzero squared distances all underflow to zero now fails with
  `ai_kmeans: inertia underflows the finite numeric range` instead of returning
  `inertia: 0` while public `inertia` and `_akm_inertia_value` raised.
- Restored exact, sanitized option-key diagnostics (`options contains
  unsupported key '<safe key>'`, `options keys must not exceed 64 characters`,
  `options must contain at most 64 keys`, and `options keys must be valid
  text`) and restored the original assertions that the interrupted attempt had
  weakened.
- Added a regression test in `tests/ai_kmeans_slice25_review_blockers_test.rbl`
  proving `kmeans_fit` rejects underflowed inertia catchably and remains usable
  afterward.

Eliminated the remaining pre-cap key enumeration: `_akm_key_scan` and
`_akm_options` now use bounded candidate field probes plus native record
equality against a record built from the fetched value references, so unknown
or over-wide option records are rejected without calling `keys()` or
materializing a key list. Unknown-key diagnostics are now a bounded generic
message with redacted key material. Added regression coverage in
`tests/ai_kmeans_slice25_review_blockers_test.rbl` checking that the source
contains no builtin key enumeration call and that wide records reject without
echoing key names.

Verification after these changes: `bash ../ops-core/verify.sh ai_kmeans .`
returns exit code 0 with all 58 test files passing.

## Resumed Final Coverage (Slice 3 / pkg-ai-158)

- Added `tests/ai_kmeans_slice3_pkg158_resumed_final_coverage_test.rbl` with
  one focused malformed-input edge assertion for every public entry point:
  `euclidean_dist`, `assign_cluster`, `assign_cluster_reversed`,
  `assign_clusters`, `compute_centroids`, `inertia`, `kmeans_fit`, `predict`,
  `silhouette_nearest`, and `silhouette_nearest_distance`. Each failure test
  also verifies the module remains usable for a subsequent valid call.
- Re-ran `bash ops-core/verify.sh ai_kmeans .`: exit code 0 with all 59 test
  files passing.

## Resumed Edge Gaps (Slice 3 / pkg-ai-158)

- Added `tests/ai_kmeans_slice3_pkg158_resume_edge_gaps_test.rbl` with one new
  distinct edge/failure test for every documented public function:
  `euclidean_dist` (nested record coordinate), `assign_cluster` (1025-centroid
  cap), `assign_cluster_reversed` (ragged trailing centroid after exact match),
  `assign_clusters` (centroid cap), `compute_centroids` (detached copy of
  previous empty-cluster seed), `inertia` (opposite-sign maximum finite
  distance overflow), `kmeans_fit` (flat init list and explicit nothing
  options), `predict` (nested record inside model centroid), `silhouette_nearest`
  (nested record point coordinate), and `silhouette_nearest_distance` (flat
  centroid list and boolean point).
- Added `tests/modules/ai_kmeans.rbl` symlink so test-local module resolution
  finds the package source consistently in the delta verification harness.

## Slice 31 Review-Blocker Finalization

- Removed the last `keys(record)` path from option/key probing:
  `_akm_probe_record_fields` inspects only the fixed allowlist of supported
  option names via `collections.field` probes, compares shape with native
  record equality, and never enumerates or materializes record keys. The
  source assertion in `tests/ai_kmeans_slice27_review_blockers_fix_test.rbl`
  now scans every source line and rejects any actual `keys(...)` call.
- Corrected cumulative fit-budget accounting for convergence reconciliation:
  the pre-initialization reserve now preserves one loop iteration, one
  reconciliation probe assignment, one fallback relabel assignment, and the
  trailing inertia pass. Each additional reconciliation pass is charged
  dynamically only while the fallback relabel and inertia floor remain, so
  multi-pass reconciliation cannot fail spuriously or starve finalization.
  Budget exhaustion and floating-point cycle fallback restore the loop
  centroids and relabel against them so labels, `predict`, and inertia remain
  consistent with the returned model.
- Removed the by-value mutation hazard in `_akm_apply_value_comparison`: it now
  returns a fresh merged budget record instead of mutating its argument.
- Added `tests/ai_kmeans_slice31_review_finalization_test.rbl` covering a
  one-million-key option record rejected fail-closed by `_akm_key_scan`,
  `_akm_capped_keys`, `kmeans_fit`, and `_akm_initial` without echoing keys;
  exact boundary-budget multi-pass reconciliation (tight fallback and full
  reconciliation at adjacent integer limits); exact boundary cycle fallback;
  and one additional distinct failure edge for every public function.
- Updated `README.md` to document the actual fail-closed key-scan statuses,
  reconciliation reserve, and budget/cycle fallback consistency semantics.

Verification: `bash ../ops-core/verify.sh ai_kmeans .` returns exit code 0
with all 67 test files passing.

## Resumed Closing Edge Review (Slice 3 / pkg-ai-158)

- Added `tests/ai_kmeans_slice3_pkg158_resume_closing_edges_test.rbl` with
  one additional distinct edge/failure assertion for every public function:
  `euclidean_dist` (3-4-5 diagonal at the tiny scaling threshold, both signs),
  `assign_cluster` (malformed-point precedence over malformed centroids),
  `assign_cluster_reversed` (1025-centroid cap), `assign_clusters` (empty middle
  point vector with immutable input), `compute_centroids` (detached populated
  means and previous seeds), `inertia` (text assignment labels in
  assignments-only form), `kmeans_fit` (safe-integer k boundaries around
  `2^53 - 1` and `2^53`), `predict` (1025-centroid model cap),
  `silhouette_nearest` (1025-centroid cap), and `silhouette_nearest_distance`
  (1025-centroid cap).
- Preserved all existing package source, tests, manifests, and attribution;
  no source rewrite was required beyond the existing passing hardened
  implementation.

Verification: `bash ../ops-core/verify.sh ai_kmeans .` returns exit code 0
with all 69 test files passing.
