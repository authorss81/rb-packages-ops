# ai_activations — Slice 3 Hardening Ledger

Package: `packages/ai_activations` (pkg-pkg-141)
Concept: `ai.inference.activations`

Scope: harden the existing pure-Redblue activation package with edge-case
handling, malformed-input rejection, spec-compliance coverage, and bounded
stress tests. All existing public functions, behavior, manifests, and original
tests are preserved. No C/Rust FFI, host process, placeholder, or TODO was
introduced.

## Public API (unchanged)

`src/ai_activations.rb` (mirrored through `modules/ai_activations.rb` and
`packages/ai_activations/modules/ai_activations.rb`) still exports:

- `relu(value)`
- `leaky_relu(value, alpha)`
- `sigmoid(value)`
- `tanh(value)`
- `softmax(value)`
- `argmax(value)`

Signatures, return shapes, elementwise list behavior, default `alpha` of `0.01`,
and tie-breaking (lowest index) are unchanged.

## Source hardening

- Replaced `export all` with an explicit export list for only the documented
  public functions. The list records the supported public surface, but in
  Redblue v0.16.0 `export` does **not** make non-exported members unreachable:
  the `_aa_*` helpers remain callable from outside the module. This is logged as
  a `[BLOCKED_BY_CORE]` runtime limitation (OOS-003 in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`). The helpers are pure and hardened, so
  exposing them does not bypass the length cap or alter public results.
- Hardened `_aa_activate_scalar` to dispatch explicitly on `mode` and reject an
  unknown mode with a catchable error. Previously any unrecognized mode silently
  fell through to the tanh branch. Because the helper is externally reachable
  under OOS-003, it now also validates its direct `value` and `alpha` arguments
  with package-level errors instead of relying on native math failures.
- `_aa_fail` call sites now use explicit `give back _aa_fail(...)` control flow.
  If assertions were ever compiled out, an invalid or over-cap value returns
  immediately instead of falling through and copying an oversized list. The
  unreachable trailing `give back nothing` was removed.
- Added `_aa_is_finite_number`: rejects non-numbers, `NaN`
  (`value is not value`), and infinities (`value - value is not 0`) before any
  arithmetic. This makes the documented "finite numbers" contract enforced even
  if a future runtime starts producing non-finite values from arithmetic.
- `leaky_relu` now applies an explicit overflow policy. `_aa_leaky_scale`
  isolates the decision and returns `nothing` when `alpha` is greater than `1`
  and `abs(value)` exceeds `AA_MAX_FINITE / alpha`, when the guarded
  multiplication raises, or when the product is not finite.
  `_aa_activate_scalar` converts `nothing` into the catchable package error, so
  the overflow policy is directly observable and unit-tested rather than only
  inferred from a caught native failure. The multiplication is still guarded
  defensively so an exact-boundary rounding case is converted to the same
  package error instead of a native overflow.
- `_aa_vector` distinguishes an over-limit list from a malformed list and
  reports the 131,072-entry cap in the catchable error. Validation rejects
  nested lists, records, booleans, `nothing`, text, and any non-finite element.
  It is now directly tested for a fresh-copy result, cap rejection, scalar
  rejection, empty-list rejection, and malformed-element rejection.
- The `relu` and `tanh` zero branches and the `leaky_relu` scaled-product path
  return the literal `0` when the mathematical result is zero, so a `-0`
  operand cannot leak a negative sign into sign-sensitive consumers. The
  negative-zero hardening test covers scalar and vector paths.
- `leaky_relu` validates `alpha` as a finite number before the existing
  non-negative check. Passing `nothing` still selects the `0.01` default.
- Replaced copy-on-`push` result construction in `_aa_vector`, `_aa_activate`,
  and `softmax` with in-place `append`. Large accepted vectors are now linear in
  their length instead of quadratic.
- Introduced `AA_MAX_VECTOR_LENGTH = 131072`, `AA_SOFTMAX_FLOOR = 745`,
  `AA_TANH_SERIES_LIMIT = 0.0001`, and `AA_MAX_FINITE` as named constants so the
  cap, the stable softmax underflow floor, the tanh series boundary, and the
  overflow threshold are documented in one place.
- `tanh` now uses the series `x - x^3/3` for `abs(x) < 0.0001` before falling
  back to the exp-based formula. The old formula lost all precision when
  `exp(-abs(x))` rounded to `1`, so tiny inputs such as `1e-17` collapsed to
  exactly `0` and lost their sign. Tiny inputs now keep their magnitude and sign.
- Removed the unreachable softmax zero-total guard; the maximum element always
  contributes `exp(0) = 1`, so the total cannot be zero.
- Kept the stable softmax formulation: subtract the maximum score before
  exponentiation and treat contributions more than 745 below the maximum as
  zero, which is below the smallest representable double and avoids underflow
  work without changing the distribution.

## Tests

`tests/ai_activations_test.rb`: all 36 original tests remain, with the weak
input-immutability and large-vector stress assertions extended to check output
values instead of only output lengths. The suite now has 55 tests: 19 more than
the original 36. The previous 200,000-entry cap test was replaced by
exact-boundary tests, and additional edge-case tests cover overflow, the
observable `_aa_leaky_scale` decision, direct `_aa_vector` behavior, and direct
helper validation.

Coverage includes:

- tiny-argument `tanh` values (`1e-8`, `1e-12`, `1e-14`, `1e-17`, `-1.7e-17`),
  sign preservation, the series/exp boundary, and elementwise tiny-vector input
- `sigmoid` and `softmax` accuracy for tiny arguments near the half/ uniform
  points
- exactly 131,072 entries accepted by all six public functions, with value,
  length, argmax, and softmax sum-to-one assertions
- exactly 131,073 entries rejected by all six public functions at the boundary,
  followed by truncating the same list to 131,072 entries and asserting every
  function succeeds, which isolates the cap as the only failure cause
- scalar, vector, and directly-called-helper `leaky_relu` overflow rejection for
  finite inputs whose scaled product would leave the finite double range, plus
  direct assertions that `_aa_leaky_scale` returns `nothing` on overflow and a
  finite product otherwise
- direct `_aa_vector` tests for a fresh copy, cap rejection, scalar rejection,
  empty-list rejection, and malformed-element rejection
- negative-zero normalization across scalar and vector `relu`, `leaky_relu`,
  `tanh`, and `_aa_leaky_scale` paths
- unknown internal activation modes rejected rather than silently treated as
  tanh, and direct helper calls rejecting malformed values and slopes
- nested lists, records, booleans, and `nothing` rejected by scalar activations,
  softmax, and argmax
- `leaky_relu` default slope when `alpha` is `nothing`; invalid text, boolean,
  list, and negative slopes
- input-list immutability with output-value checks for sigmoid, tanh,
  leaky_relu, softmax, relu, and argmax
- softmax underflow for distant scores, score-shift equivalence, and uniform
  output for equal negative and positive scores
- argmax repeated extrema, all-equal vectors, and input immutability
- bounded stress over a 4,096-element vector through every public function,
  including representative relu, leaky_relu, sigmoid, and tanh value checks plus
  a softmax sum-to-one check (the test asserts values rather than claiming a
  specific wall-clock complexity)

## Slice 3 follow-up hardening (pkg-pkg-141)

Additional edge-case, failure-path, and stress coverage was added on top of the
existing Slice 3 work. No existing public function, signature, behavior,
manifest, original test, or README contract was removed.

### Source hardening

- Added `_aa_checked_vector`, which validates a list in place (non-list, empty,
  over-cap, nested list, record, boolean, `nothing`, text, and non-finite
  element rejection) without allocating a copy. `_aa_activate`, `softmax`, and
  `argmax` now use it, so read-only and elementwise paths avoid the extra
  full-list copy that `_aa_vector` performs. `_aa_vector` now delegates to
  `_aa_checked_vector` and still returns a fresh copy for any direct caller.
- `softmax` now defensively rejects a non-finite or non-positive denominator
  before dividing. With finite bounded inputs the maximum always contributes
  `exp(0) = 1`, so this guard is unreachable in normal operation; it protects
  the division boundary if a future runtime changes `math.exp` behavior.
- Kept the existing stable formulation, 131,072-entry cap, explicit overflow
  policy for `leaky_relu`, tiny-argument `tanh` series, and finiteness checks.

### Additional tests

- `tests/ai_activations_hardening_test.rbl` — 25 tests using canonical `.rbl`:
  negative zero across every function, relu idempotence and maximum-finite
  magnitudes, `leaky_relu` slope `1`, maximum finite slope acceptance at
  `-1`/rejection at `-2`, default-vs-explicit slope equivalence, sigmoid
  monotonicity and saturation, tanh monotonicity/oddness/subnormal magnitudes,
  softmax uniform equal-maximum scores, constant-shift invariance, extreme
  score spread, underflow-floor behavior, a 2,048-element repeated score,
  argmax extreme/repeated maxima, malformed first/middle/last elements for all
  six functions with replacement-success isolation, direct
  `_aa_is_number_vector` position checks, input immutability after failure,
  `nothing`/boolean rejection for softmax and argmax, single-element vectors,
  and 200 alternating malformed/valid calls.
- `tests/ai_activations_stress_test.rbl` — 5 tests using canonical `.rbl`:
  an 8,192-element gradient through every activation with sampled value checks
  and a softmax sum-to-one check, 300 deterministic repeated calls, a
  512-element mixed-magnitude softmax, a 16,384-element uniform softmax, and a
  1,000-iteration scalar call chain.

### Verification (follow-up)

- `rb test` for all three test files: 85/85 passing (55 main + 25 hardening
  + 5 stress), exit 0.
- `rb lint` passes for the source and the new test files.
- `ops-core/verify.sh ai_activations` from the ops root: exit 0.

## Known limitations ([BLOCKED_BY_CORE])

- OOS-003: Redblue v0.16.0 does not enforce module-member visibility for an
  explicit `export` list. `A._aa_is_finite_number(1)` and
  `A._aa_activate_scalar(5, "bogus", 0)` are reachable from outside the module.
  Mitigation: all helpers are pure, bounded, reject unknown modes, and
  `_aa_activate_scalar` validates its direct `value` and `alpha` arguments with
  package-level errors; the hidden-helper claim in the previous ledger draft was
  incorrect and has been removed.
- OOS-004: `try` / `catch` delivers only the generic text `error` to the catch
  binding in this runtime, so tests cannot assert that the over-cap error
  message contains `131072`. Mitigation: the suite asserts exact-cap success and
  cap-plus-one rejection for all six functions, then truncates the rejected list
  to 131,072 entries and asserts every function succeeds, which isolates the cap
  path from unrelated errors and step-budget aborts.
- OOS-005: `rb compile` of a file that directly `import`s a local module succeeds,
  but running the resulting bytecode with `rb vm` fails with
  `Unknown function '_aa_*'` for the first public function called. `rb test` and
  the `rb bundle` workflow resolve the same imports, so this is a core
  compiler/import limitation and is recorded in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` rather than worked around in `src/`.
- The current runtime cannot construct `NaN` or infinity from source, so the
  finiteness guard is defensive and not directly exercised by a test. Overflow
  from finite `leaky_relu` operands is exercised and now rejected by the package
  through the directly tested `_aa_leaky_scale` helper before any overflowing
  arithmetic can escape.

## Verification (initial Slice 3)

- `rb test packages/ai_activations/tests/ai_activations_test.rb`: 55/55 passing,
  exit 0.
- `rb format --check` and `rb lint` pass for the source and test file.
- `ops-core/verify.sh ai_activations` from the ops root: exit 0.

No C/Rust FFI, shim, placeholder, or TODO is present in the package source.
