# math_geo_distance — Slice 2 Hardening Ledger

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

Scope: additive Slice 2 hardening for edge cases, malformed inputs,
specification compliance, and deterministic stress coverage. The existing
public API, canonical `.rbl` source, mirrored `.rb` sources, and every prior
test are preserved. The package remains pure Redblue with no C/Rust FFI,
native shims, external processes, placeholders, or unfinished markers.

## Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte to
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`; the package
`modules/math_geo_distance.rbl` remains a symlink to the canonical source):

- Vincenty's reduced latitudes now use the local `_geo_atan2` helper on
  `(1 - f) * sin(phi)` and `cos(phi)` instead of dividing `sin(phi)` by
  `cos(phi)` before calling `_geo_atan`. This is mathematically equivalent for
  ordinary latitudes but removes the near-zero cosine division at the poles,
  so exact and near-polar inputs stay finite and stable.

No public function names, signatures, return shapes, validation rules, or
documented behaviour changed. Haversine, initial bearing, destination point,
Vincenty distance, longitude/bearing normalisation, and the catchable
`math_geo_distance:` validation errors all retain their prior contracts.

## Tests

Existing suites (preserved unchanged, all passing):

- `tests/math_geo_distance_test.rb` — 59 tests.
- `tests/math_geo_distance_test.rbl` — 59 tests.
- `tests/math_geo_distance_edge_cases_test.rbl` — 14 tests.
- `tests/math_geo_distance_hardening_test.rbl` — 14 tests.
- `tests/math_geo_distance_slice2_hardening_test.rbl` — 12 tests.
- `tests/math_geo_distance_spec_compliance_test.rbl` — 12 tests.
- `tests/math_geo_distance_stress_test.rbl` — 6 tests.

New Slice 2 suite:

- `tests/math_geo_distance_slice2_edge_extra_test.rbl` — 14 tests:
  - non-finite and malformed values rejected in every `destination_point`
    argument position, plus coordinates just beyond each boundary;
  - exact same-point contracts at both poles and across the antimeridian for
    haversine, Vincenty, and initial bearing;
  - pole-to-equator, pole-to-pole, and equatorial-quarter Vincenty references;
  - antimeridian destination round trips, whole/double circumference returns,
    and half-circumference antipode placement;
  - boundary starts across every cardinal/intercardinal bearing and several
    distances, keeping results finite and bounded;
  - finite-number helper boundaries and malformed-type rejection;
  - longitude and bearing normalisation range invariants over positive,
    negative, zero, half-turn, and multiple-turn inputs;
  - malformed direct helper calls and a mixed valid/invalid stress loop that
    leaves every public function usable;
  - a deterministic 200-case coordinate grid checking finite, bounded,
    symmetric distance and normalised bearing results.

Additional Slice 2 suite:

- `tests/math_geo_distance_slice2_pole_invariants_test.rbl` — 5 tests:
  - pole-to-pole haversine and Vincenty distances stay symmetric and match
    their reference magnitudes;
  - zero-distance destination calls preserve latitude at ordinary and polar
    starts while keeping longitude bounded for every bearing, including
    extremely large positive and negative bearings;
  - longitude and bearing normalisation are stable exactly at the
    antimeridian and multiple-turn boundaries;
  - initial bearings from both poles follow the meridian;
  - a repeated mixed valid/invalid loop confirms every public function still
    produces its documented result after 50 rounds of caught failures.

## Verification

No `[BLOCKED_BY_CORE]` findings apply. From the ops workspace:

```bash
ops-core/verify.sh math_geo_distance target-repo
```

exits `0` after running all 9 `.rbl` and `.rb` test files (195 tests).

## Residual hardening run (2026-12-11)

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

The gate already passed before this run, so every existing public API, source
path, and test was preserved. This pass adds one zero-distance fix and one new
canonical `.rbl` suite.

### Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte into
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`; the package
`modules/math_geo_distance.rbl` symlink still resolves to the canonical source):

- `destination_point` now returns the start point directly when the requested
  distance is exactly zero (including `-0.0`). The latitude is returned exactly
  instead of through `asin(sin(lat))`, and the longitude is normalized to the
  documented `(-180, 180]` range. Every bearing is accepted, including extreme
  finite values, and malformed bearings/distances are still rejected before the
  short circuit. Nonzero distances keep the existing spherical projection
  formula unchanged.

No public function names, signatures, return shapes, validation rules, or
behavior for nonzero distances changed.

### Tests

New suite: `tests/math_geo_distance_slice2_residual_hardening_test.rbl`
(10 tests), additive only:

- exact zero-distance identity at ordinary, polar, antimeridian, boundary, and
  signed-zero starts for cardinal, full-turn, negative, and extreme finite
  bearings, including `-0.0` distance;
- zero-distance exactness after repeated rejected coordinate/bearing/distance
  calls, leaving the module usable;
- subnormal and nanometre destination distances staying finite and bounded;
- tiny positive destination round trips at ordinary and near-polar starts;
- physical equivalence of `180` and `-180` starts for projection, haversine,
  Vincenty, and initial bearing;
- local `atan2` quadrant, odd-symmetry, axis, and signed-zero invariants;
- package-prefixed `math_geo_distance:` validation messages with the expected
  field label for each public entry point and a direct helper;
- longitude/bearing normalization range invariants for extreme finite values
  and exact multiple-turn constants;
- an antimeridian latitude grid checking distance symmetry, nonnegativity, and
  boundedness plus normalized bearings;
- equatorial antipodal Vincenty fallback parity with haversine.

Preserved suites (unchanged): the 59-test `.rb` and 59-test `.rbl` originals,
the three edge/hardening 14-test suites, the two 5-test suites, the two 12-test
suites, and the 6-test stress suite.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (11 test
  file(s))`, 210/210 tests passing.
- `rb lint` passes for the canonical source and the new test file.
- The `.rb` and module mirrors are byte-for-byte copies of the canonical source.
- No `[BLOCKED_BY_CORE]` condition was encountered.

### Attribution

Haversine, initial bearing, and destination-point formulas continue to follow
standard spherical-earth geodesy as implemented by mapado/haversine (MIT).
Vincenty inverse continues to follow Thaddeus Vincenty (1975) as implemented in
geopy's distance module (MIT). This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.

## Adversarial hardening run (2026-12-11)

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

Existing APIs, sources, and tests were preserved. This pass hardens the
Vincenty degenerate branch and adds an adversarial edge-case suite.

### Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte into
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`):

- Vincenty's inverse iteration now falls back to `haversine_distance` when the
  computed `sin_sigma` underflows to exactly zero. The old branch returned `0`,
  which could misclassify numerically degenerate but distinct points (for
  example, near-antipodal or polar pairs) as identical. Exact same-point inputs
  are still caught before the loop, so their `0` contract is unchanged. This
  matches the documented rule that non-convergent near-antipodal inputs use the
  haversine fallback.

No public function names, signatures, return shapes, validation rules, or
ordinary-coordinate results changed.

### Tests

New suite: `tests/math_geo_distance_slice2_adversarial_test.rbl` (6 tests),
additive only:

- polar-start destination sweeps across every cardinal/intercardinal bearing,
  negative/full-turn bearings, and distances up to a full circumference,
  asserting finite, bounded latitude/longitude;
- huge finite destination distances (`1e12` through `1e308`) from ordinary,
  polar, and antimeridian starts staying finite and bounded;
- exact zero-distance identity at ordinary, polar, and antimeridian starts for
  all bearings including extreme finite values, with `0` and `-0.0` distances;
- `asin`/`acos` complement and range invariants plus `atan` odd-symmetry over
  subnormal, ordinary, and large finite probes;
- distinct coordinates (poles, antipodes, near-antipodes, dateline) never
  producing a zero or negative Vincenty result when haversine is positive;
- an extreme latitude/antimeridian grid checking distance finiteness,
  nonnegativity, boundedness, and forward/reverse symmetry.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (12 test
  file(s))`, 216/216 tests passing.
- The `.rb` and module mirrors are byte-for-byte copies of the canonical source.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening run (2026-12-11)

Package: `packages/math_geo_distance` (pkg-math-220)
Concept: `math_math_geo_distance`

Existing APIs, source paths, and tests were preserved. This pass adds defensive
output guards plus a comprehensive Slice 3 edge/failure/spec/stress suite.

### Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte into
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`):

- `destination_point` now clamps the computed latitude to `[-90, 90]` before
  returning. The projection already produced in-range values for all tested
  inputs, so this only guards against floating-point drift at the poles and
  cannot change ordinary results.
- `vincenty_distance` now falls back to `haversine_distance` if the computed
  ellipsoidal distance is non-finite or negative. Converged, ordinary
  coordinates are unchanged; degenerate numeric results remain finite,
  nonnegative, and consistent with the documented fallback behavior.

No public function names, signatures, return shapes, validation rules, or
ordinary-coordinate results changed.

### Tests

New additive suite: `tests/math_geo_distance_slice3_hardening_test.rbl`
(12 tests):

- malformed-type rejection in every argument position of all four public
  functions, using empty, numeric-looking, boolean, null, array, and record
  values;
- negative-infinity rejection in every argument position of all four public
  functions;
- package-prefixed validation messages naming every offending field
  (`lat1`, `lon1`, `lat2`, `lon2`, `lat`, `lon`, `bearing_deg`,
  `distance_m`);
- integer versus floating-point argument equivalence for all four functions;
- authoritative geodesic reference ranges for NYC-London, JFK-LHR,
  Paris-Berlin, one degree east at 60N, one degree east at the equator,
  one degree north at the equator, and one degree north at 45N;
- bounded destination projections over eight ordinary, polar, and
  antimeridian starts crossed with cardinal, negative, full-turn, and extreme
  finite bearings and distances from zero through `1e308`;
- destination round trips within 5 cm from ordinary, polar, and antimeridian
  starts over a deterministic distance/bearing sweep;
- a Vincenty boundary grid covering both poles, the antimeridian, and the
  equator, asserting finiteness, nonnegativity, forward/reverse symmetry, and
  upper bounds;
- a near-antipodal Vincenty sweep asserting finite positive results within 3
  percent of haversine and symmetric in both directions;
- inverse-trig, degree/radian round-trip, clamp, longitude, bearing, and
  same-point helper contracts;
- extreme finite inputs (`1e308` through `5e-324`, both signs) never leaking
  non-finite projection or normalization results;
- forty rounds of mixed failures followed by success checks across every public
  function, including exact zero-distance identity at the antimeridian.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (13 test
  file(s))`, 228/228 tests passing.
- `rb lint` passes for the canonical source and the new Slice 3 test file.
- The `.rb` and module mirrors are byte-for-byte copies of the canonical source.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Exact-pole projection hardening run (2026-12-11)

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

Existing APIs, sources, and tests were preserved. This pass fixes the
numerically singular exact-pole branch of `destination_point` and adds a
canonical `.rbl` suite covering deterministic polar projections.

### Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte into
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`; the package
`modules/math_geo_distance.rbl` symlink still resolves to the canonical source):

- `destination_point` now defines a stable longitude when the start latitude is
  exactly `90` or `-90`. At the poles the general projection has a `0/0`
  longitude term because `cos(lat)` is zero, which previously quantized
  non-axis bearings to arbitrary values such as `90` or `-90`. The returned
  longitude is now `normalize(start_longitude + normalized_bearing)` in
  `(-180, 180]`, while the latitude remains the exact distance-along-meridian
  result. Zero-distance identity, validation, and all non-polar results are
  unchanged.
- The destination start longitude is stored in `geo_start_lon` rather than
  `geo_lon`. Redblue helper variables are reachable across calls, and the
  local `_geo_normalize_lon` helper also uses `geo_lon`; the rename prevents
  that helper from clobbering the caller's start longitude before the pole
  branch. No public signature or behavior outside this branch changed.

### Tests

New additive suite: `tests/math_geo_distance_slice2_pole_projection_test.rbl`
(7 tests):

- exact north/south pole projections across cardinal, intercardinal, negative,
  full-turn, and multiple-turn bearings, asserting the documented
  `start_longitude + bearing` longitude;
- pole start-longitude and antimeridian wrapping, including `179.5`, `170`,
  `-180`, and `180`;
- pole destinations landing on the requested haversine distance circle for
  distances from `1` m through `9000` km;
- circumference multiples and extreme finite bearings/distances staying finite
  and bounded, with a full-circumference polar return to the pole latitude;
- bearing-equivalence checks at the pole for `30`, `390`, and `-330` degrees;
- agreement between polar `destination_point` results and Vincenty distance,
  including forward/reverse symmetry;
- zero-distance exact identity at both poles after caught validation failures,
  plus a final south-pole projection check.

Preserved suites (unchanged): every prior `.rb`/`.rbl` nominal, edge,
hardening, spec-compliance, adversarial, pole-invariant, residual, slice 2,
and slice 3 suite.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (15 test
  file(s))`, 242/242 tests passing.
- The `.rb` and module mirrors are byte-for-byte copies of the canonical source.
- No `[BLOCKED_BY_CORE]` condition was encountered.

### Attribution

Haversine, initial bearing, and destination-point formulas continue to follow
standard spherical-earth geodesy as implemented by mapado/haversine (MIT).
Vincenty inverse continues to follow Thaddeus Vincenty (1975) as implemented in
geopy's distance module (MIT). This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.

## Pole-limit consistency and crossing run (2026-12-11)

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

This pass preserves every prior API, source path, and test while correcting the
exact-pole longitude convention from the earlier pole harden pass and extending
polar coverage across the opposite-pole crossing. The earlier
`normalize(start_longitude + bearing)` rule for both poles was not the finite
limit of the general destination formula at the north pole and did not agree
with `initial_bearing`.

### Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte into
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`; the package
`modules/math_geo_distance.rbl` symlink still resolves to the canonical source):

- Exact-pole `destination_point` longitudes now use the finite limit of the
  general formula as the start latitude approaches the pole:
  - north pole: `normalize(start_longitude + 180 - normalized_bearing)`;
  - south pole: `normalize(start_longitude + normalized_bearing)`;
  - both wrapped to `(-180, 180]`.
- If the normalized central angle exceeds half a circumference
  (`geo_delta > pi`), the path has crossed the opposite pole and the longitude
  is advanced by another `180` degrees. Latitude still comes from the requested
  spherical distance, so quarter, half, three-quarter, and multiple
  circumference paths remain deterministic.
- This also makes exact-pole `destination_point` consistent with
  `initial_bearing`, which already returns the finite north-pole limit
  `180 - longitude_difference`. Zero-distance identity, validation, and all
  non-polar results are unchanged.

### Tests

New additive suite: `tests/math_geo_distance_pole_crossing_test.rbl`
(5 tests):

- exact-pole projections invert `initial_bearing` for a latitude/longitude grid
  at both poles;
- exact-pole longitudes match the near-pole general formula over cardinal,
  intercardinal, negative, and multiple-turn bearings at distances from about
  one degree through `9000` km;
- three-quarter-circumference paths cross the opposite pole, land on the
  equator, and advance longitude by `180` degrees;
- a 24-bearing by 12-distance crossing stress grid, including just below, at,
  and just above half a circumference, verifies finite bounded coordinates and
  the piecewise longitude rule;
- antimeridian starts (`170`, `179.5`, `-180`, `180`) keep crossing results in
  the documented normalized longitude range.

`tests/math_geo_distance_slice2_pole_projection_test.rbl` was preserved but its
north-pole expectations were corrected to the same finite-limit convention;
the south-pole expectations and all other prior suites are unchanged.

Preserved suites: all prior `.rb`/`.rbl` nominal, edge, hardening,
spec-compliance, adversarial, pole-invariant, residual, slice 2, and slice 3
suites.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (16 test
  file(s))`, 247/247 tests passing.
- `rb lint` passes for the canonical source and both pole test suites.
- The `.rb` and module mirrors are byte-for-byte copies of the canonical source.
- No `[BLOCKED_BY_CORE]` condition was encountered.

### Attribution

Haversine, initial bearing, and destination-point formulas continue to follow
standard spherical-earth geodesy as implemented by mapado/haversine (MIT).
Vincenty inverse continues to follow Thaddeus Vincenty (1975) as implemented in
geopy's distance module (MIT). This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.

## Slice 3 edge-extra run (2026-12-11)

Additive `tests/math_geo_distance_slice3_edge_extra_test.rbl` (6 tests) extends
the hardening coverage without changing the canonical source or any prior
test:

- haversine and Vincenty distances grow strictly with latitude along a
  meridian from the equator to the south pole;
- projected destinations agree with the requested departure bearing for
  ordinary, antimeridian, and large/negative/normalized bearings;
- cardinal projections move latitude or longitude in the expected direction;
- a dateline-crossing short arc matches the equivalent non-dateline arc for
  both haversine and Vincenty;
- zero-distance destinations preserve latitude exactly and normalize longitude
  to `(-180, 180]` at every coordinate boundary, including `-0.0`;
- a deterministic 200-case mixed sweep checks finite nonnegative distances,
  Vincenty symmetry, normalized bearings, bounded projected coordinates, and
  spherical round-trip distance agreement.

### Verification

- `bash ops-core/verify.sh math_geo_distance target-repo`: exit 0,
  `[PASS] Package 'math_geo_distance' passed delta verification (17 test
  file(s))`, 253/253 tests passing.
- The canonical source and its `.rb`/module mirrors are unchanged.
- No existing suite was deleted or weakened; no `[BLOCKED_BY_CORE]` condition
  was encountered.
