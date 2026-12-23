# ai_activations

Pure Redblue neural network activation functions. The package provides ReLU,
Leaky ReLU, Sigmoid, Tanh, Softmax, and Argmax with no FFI, C/Rust shim, or
host dependency.

Concept id: `ai.inference.activations`

## Install and import

The package exposes the module `ai_activations` from
`src/ai_activations.rb`.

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

Lists are limited to 131,072 entries per call. The cap keeps a single call inside
the Redblue VM step budget and prevents oversized adversarial inputs from
running unbounded. Lists are validated before use, so a list that contains a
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
non-positive arguments, so very large finite inputs do not overflow. Applied
elementwise to a list.

```redblue
expect A.sigmoid(0) to be 0.5
expect A.sigmoid(1000) to be 1
expect A.sigmoid(-1000) to be 0
```

### `tanh(value)`

Returns the hyperbolic tangent. The mathematical range is the open interval
`(-1, 1)`; at double precision, sufficiently large finite inputs saturate to
exactly `1` or `-1`. Tiny arguments use the series `x - x^3/3` so values near
zero keep their exact sign and magnitude instead of collapsing to `0`. Larger
arguments exponentiate `-abs(value)`, so very large finite inputs do not
overflow. Applied elementwise to a list.

```redblue
expect A.tanh(0) to be 0
expect A.tanh(1000) to be 1
expect A.tanh(-1000) to be -1
```

### `softmax(value)`

Returns a probability distribution with one entry per input score. The result is
non-negative and sums to `1` (within floating-point rounding). The maximum score
is subtracted before exponentiation, which keeps the calculation stable for
large finite scores.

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
- an empty list, or a list longer than 131,072 entries
- a non-finite number (`NaN` or infinity); the finiteness guard is defensive
  because the current runtime cannot construct such a number from source
- a negative, non-numeric, or non-finite `alpha` passed to `leaky_relu`
- a finite `leaky_relu` value and `alpha` whose product would leave the finite
  double range

The check is performed before any result is produced, so failed calls do not
modify the input and the module remains usable afterwards. Tests exercise the
reachable failure paths with `try` / `catch`, including the exact 131,072-entry
accept boundary and the 131,073-entry reject boundary for every public function,
then truncating the rejected list to 131,072 entries to prove the length cap is
the only failure cause.

## Attribution

Activation semantics follow PyTorch (BSD-3-Clause, https://pytorch.org).
Softmax uses the max-subtraction formulation from SciPy `special.softmax`
(BSD-3-Clause, https://scipy.org). Argmax tie handling follows NumPy
(BSD-3-Clause, https://numpy.org).

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_activations_test.rb
rb test tests/ai_activations_hardening_test.rbl
rb test tests/ai_activations_stress_test.rbl
```

The suite covers nominal values, elementwise vector behavior, numerical
stability for very large finite inputs, `leaky_relu` scalar and vector overflow
rejection, tiny-argument tanh series accuracy, softmax underflow and score-shift
equivalence, input immutability with output value checks, ties, malformed
scalar/list/record/boolean inputs, the exact list-length cap boundary for every
public function with a truncated-list success check after rejection, directly
called internal helpers, and bounded stress over thousands of elements. Every
public function has both nominal and failure-path coverage.

The additional `.rbl` suites add negative-zero handling, maximum-finite and
subnormal magnitudes, monotonicity and saturation checks, softmax
floor-adjacent contributions and extreme spread, malformed first/middle/last
elements for every function with replacement-success checks, repeated
malformed/valid calls, an 8,192-element gradient, 300 deterministic repeated
calls, mixed-magnitude and uniform 16,384-element softmax distributions, and a
1,000-iteration scalar call chain.
