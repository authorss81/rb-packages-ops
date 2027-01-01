# ai_activations

Pure Redblue neural network activation functions. The package provides ReLU,
Leaky ReLU, Sigmoid, Tanh, Softmax, and Argmax with no FFI, C/Rust shim, or
host dependency.

Concept id: `ai.inference.activations`

## Install and import

The package exposes the module `ai_activations` from
`src/ai_activations.rbl` (with a compatibility `.rb` symlink).

```redblue
import ai_activations to A

set scores to A.softmax([1, 2, 3])
say scores
say A.argmax([1, 2, 3])
```

## Representation

`relu`, `leaky_relu`, `sigmoid`, and `tanh` accept either a single finite number
or a non-empty list of finite numbers. A list is processed elementwise and a new
list of the same length is returned. `softmax` and `argmax` require a non-empty
list of finite numbers. No function modifies its arguments.

Lists are limited to 131,072 entries per call. `tanh` has a lower work-bounded
cap of 16,384 entries because its double-double polynomial path costs far more
VM steps per element than the other activations. The cap is accounted against
the true worst-case branch: an element in `(0.5, 20)` evaluates the `[4/4]`
polynomial once and then performs up to six double-double duplication steps,
which costs about twice an all-Taylor `0.25` element; a cap-sized vector of
those worst-case elements stays inside the VM step budget, and the test suite
pins both Taylor and rational-branch cap-sized vectors. Polynomial coefficients
are constructed as fresh local lists per call, never as shared mutable module
constants, so neither caller aliasing nor helper mutation can poison later
`tanh` calls. Lists are validated before use, so a list that contains a
nested list, record, boolean, `nothing`, or any non-finite value is rejected
rather than partially processed. Elementwise activations and `softmax`/`argmax`
validate the input in place without copying it; result lists are built with
in-place `append`, so large accepted inputs stay linear in their length.

`leaky_relu` checks the scaled result before multiplying when `alpha` is greater
than `1`. A finite value/`alpha` pair whose product would leave the finite
double range raises a catchable package error instead of aborting with a native
arithmetic overflow.

## API

### `relu(value)`

Returns `value` when it is positive and `0` otherwise. Applied elementwise to a
list.

```redblue
expect A.relu(3) to be 3
expect A.relu(-3) to be 0
expect A.relu([-2, 0, 4]) to be [0, 0, 4]
```

### `leaky_relu(value, alpha)`

Returns `value` when it is positive and `alpha * value` otherwise. `alpha`
defaults to `0.01` when omitted and must be a non-negative number. Applied
elementwise to a list. If the scaled result would overflow the finite double
range, the call raises a catchable package error rather than producing a native
overflow failure.

```redblue
expect A.leaky_relu(2) to be 2
expect math.abs(A.leaky_relu(-2) - (-0.02)) < 0.000000001 to be yes
expect math.abs(A.leaky_relu(-2, 0.1) - (-0.2)) < 0.000000001 to be yes
```

### `sigmoid(value)`

Returns the logistic sigmoid `1 / (1 + exp(-value))`. The mathematical range is
the open interval `(0, 1)`; at double precision, sufficiently large finite
inputs saturate to exactly `1` or `0`. The implementation only exponentiates
non-positive arguments, so very large finite inputs do not overflow. Host
`math.exp` calls in `sigmoid` and `softmax` go through a validated helper that
returns `0` for exponents guaranteed to round to zero (`<= -745.1332191019412`) without
invoking host underflow behavior, and wraps any host exception in a catchable
package error so results fail consistently across hosts. Applied elementwise
to a list.

```redblue
expect A.sigmoid(0) to be 0.5
expect A.sigmoid(1000) to be 1
expect A.sigmoid(-1000) to be 0
```

### `tanh(value)`

Returns the hyperbolic tangent. The mathematical range is the open interval
`(-1, 1)`; at double precision, sufficiently large finite inputs saturate to
exactly `1` or `-1`. Arguments with `abs(value) <= 0.5` evaluate
double-double `[4/3]` and `[3/3]` rational Pade approximants (approximation
error below `2e-19`), keeping values near zero exact in sign and magnitude
instead of collapsing to `0`. Larger magnitudes are repeatedly halved into
that range and reconstructed with the exact duplication identity
`tanh(2y) = 2t / (1 + t^2)` in double-double arithmetic, saturating to exactly
`1` for `abs(value) >= 20`. This keeps results within two ULPs of correctly
rounded `tanh` and non-decreasing across adjacent doubles throughout `(0, 1)`
and across the `0.5` seam, without any dependence on host `math.exp`
accuracy or monotonicity. Large finite inputs never overflow. Signed zero
inputs are preserved unchanged. Applied elementwise to a list.

```redblue
expect A.tanh(0) to be 0
expect A.tanh(1000) to be 1
expect A.tanh(-1000) to be -1
```

### `softmax(value)`

Returns a probability distribution with one entry per input score. The result is
non-negative and sums to `1` (within floating-point rounding). The maximum score
is subtracted before exponentiation, which keeps the calculation stable for
large finite scores; only contributions whose rounded exponential is guaranteed
to be zero (score differences at or below `-745.1332191019412`) are skipped.

```redblue
set probabilities to A.softmax([1, 2, 3])
expect math.abs(probabilities[0] - 0.09003057317038046) < 0.000000001 to be yes
expect math.abs(probabilities[1] - 0.24472847105479764) < 0.000000001 to be yes
expect math.abs(probabilities[2] - 0.6652409557748219) < 0.000000001 to be yes
```

### `argmax(value)`

Returns the zero-based index of the largest score. Ties resolve to the lowest
index.

```redblue
expect A.argmax([1, 3, 2]) to be 1
expect A.argmax([3, 3, 1]) to be 0
expect A.argmax([-5, -2, -9]) to be 1
```

## Error behavior

The following conditions raise a Redblue runtime error and can be recovered with
`try` / `catch`:

- a non-numeric scalar, list, or list element
- a nested list, record, boolean, `nothing`, or other non-number value
- an empty list, or a list longer than 131,072 entries (16,384 entries for
  `tanh`)
- a non-finite number (`NaN` or infinity); the finiteness guard is defensive
  because the current runtime traps non-finite construction at the host
  boundary and cannot produce such a number from source. Production accepts
  only finite numbers and has no fixture-specific branch: tests pin the
  deterministic host-boundary rejection of overflow/division/domain/text
  constructions, probe every finiteness predicate branch directly (including
  the NaN-identity and infinity-difference branches), and verify that records
  and other non-numbers are rejected by the type check.
- a negative, non-numeric, or non-finite `alpha` passed to `leaky_relu`
- a finite `leaky_relu` value and `alpha` whose product would leave the finite
  double range

Diagnostic messages echo at most a bounded prefix of caller-supplied labels,
modes, and reasons. Sanitization iterates Unicode scalar values one codepoint
at a time, verifies the rebuilt prefix to fail closed on code-unit splitting,
and replaces C0/C1 controls and bidirectional or invisible formatting
characters, including U+061C, U+200B-U+200F, U+2060-U+206F, U+E0001,
U+E0020-U+E007F, U+FEFF, and all Unicode Cc/Cf characters, plus soft/hangul/
interlinear format characters, so error paths cannot allocate unbounded
strings, corrupt astral text, or inject terminal controls. Reachable
underscore helpers validate their arguments and result finiteness and enforce
the same length caps and sanitization when called directly.

The check is performed before any result is produced, so failed calls do not
modify the input and the module remains usable afterwards. Tests exercise the
reachable failure paths with `try` / `catch`, including the exact 131,072-entry
accept boundary and the 131,073-entry reject boundary for every public function
(16,384 accepted / 16,385 rejected for `tanh`), then truncating a rejected list
to prove the length cap is the only failure cause.

## Attribution

Activation semantics follow PyTorch (BSD-3-Clause, https://pytorch.org).
Softmax uses the max-subtraction formulation from SciPy `special.softmax`
(BSD-3-Clause, https://scipy.org) with Neumaier compensated summation for the
denominator. Argmax tie handling follows NumPy
(BSD-3-Clause, https://numpy.org).

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_activations_test.rbl
rb test tests/ai_activations_hardening_test.rbl
rb test tests/ai_activations_stress_test.rbl
rb test tests/ai_activations_tanh_precision_test.rbl
rb test tests/ai_activations_tanh_seam_test.rbl
rb test tests/ai_activations_review_remediation_test.rbl
rb test tests/ai_activations_review_fix_test.rbl
rb test tests/ai_activations_nonfinite_guard_test.rbl
rb test tests/ai_activations_diagnostics_boundary_test.rbl
rb test tests/ai_activations_tanh_work_budget_test.rbl
rb test tests/ai_activations_review_closure_test.rbl
rb test tests/ai_activations_adversarial_helpers_test.rbl
rb test tests/ai_activations_review_round2_test.rbl
```

The suite covers nominal values, elementwise vector behavior, numerical
stability for very large finite inputs, `leaky_relu` scalar and vector overflow
rejection, tiny-argument tanh accuracy, tanh ULP-bounded references with exact
regressions and adjacent-double sweeps across `(0, 1)`, monotonicity across the
`0.5`, `1`, and `2` seams, direct finiteness-predicate branch probes and
deterministic host-boundary non-finite construction rejection, adversarial
direct-helper validation, Neumaier-compensated softmax summation, astral/tag control
sanitization in diagnostics, softmax
underflow and score-shift equivalence, input immutability with output value
checks, ties, malformed
scalar/list/record/boolean inputs, the exact list-length cap boundary for every
public function with a truncated-list success check after rejection, directly
called internal helpers, and bounded stress over thousands of elements. Every
public function has both nominal and failure-path coverage.

The additional `.rbl` suites add negative-zero handling, maximum-finite and
subnormal magnitudes, monotonicity and saturation checks, softmax
floor-adjacent contributions and extreme spread, malformed first/middle/last
elements for every function with replacement-success checks, repeated
malformed/valid calls, an 8,192-element gradient, 300 deterministic repeated
calls, mixed-magnitude and uniform 16,384-element softmax distributions, a
1,000-iteration scalar call chain, and worst-case 16,384-element `tanh`
polynomial-branch vectors (positive, negative, and 0.5-seam values) and
rational-branch vectors (`19.9`) with cap+1 rejection. Review-round2 coverage
adds coefficient mutation-isolation checks, a signed-zero sign-bit probe, and
safe host-exponential underflow bounds.
