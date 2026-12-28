# math_root_finding

Pure Redblue scalar root finding with bracketing and derivative-based methods.
Concept id: `math_math_root_finding`.

The package provides `bisection`, `newton_raphson`, `secant`, `brentq`, and the
general dispatcher `find_root`. Every solver has an explicit convergence
tolerance and iteration cap, validates brackets and derivatives, and detects
non-finite function evaluations. There is no FFI, C/Rust shim, placeholder, or
host dependency.

## Install and import

The canonical entry point is `src/math_root_finding.rbl`; an importable mirror
is kept under `modules/`.

```redblue
import math_root_finding to R

set root to R.bisection(to(x) give back x * x - 2, 0, 2)
expect math.abs(root - math.sqrt(2)) < 0.0000000001 to be yes
```

## Return values

The four low-level solvers return the root number on success. Pass an options
record with `details: yes` to receive a structured result instead. Failures
raise a catchable Redblue error whose message contains a stable error code.
`find_root` returns the structured result by default; use `structured: no` to
receive the root number on success.

A structured result record contains:

- `ok`, `success`, `converged`, `valid` and `status`;
- `method`, `root`, `value`, `x`;
- `residual`, `iterations`, `iteration`, `max_iterations`, `tolerance`;
- `error_code`, `code`, `error`, `reason`, `detail`, and `message`.

```redblue
set result to R.bisection(to(x) give back x * x - 2, 0, 2, {details: yes})
expect result.ok to be yes
expect math.abs(result.root - math.sqrt(2)) < 0.0000000001 to be yes
expect math.abs(result.residual) < 0.0000000001 to be yes
expect result.iterations > 0 to be yes
```

## Options

The optional options record accepts:

- `tol` / `tolerance`: finite positive convergence tolerance (default `1e-12`);
- `max_iter` / `max_iterations`: iteration cap (default `200`, capped at `1e6`);
- `details` / `structured` / `return_result`: return the structured record;
- `raise`: raise on failure instead of returning the record (`find_root`);
- `method`: `bisection`, `newton_raphson` / `newton`, `secant`, `brentq` /
  `brent`, or `auto` (`find_root`);
- `df` / `derivative`: derivative function for Newton;
- `x0` and `x1`: initial estimates for Newton and secant.

Tolerance and iteration cap may also be supplied positionally after the
method-specific arguments.

## Functions

### `bisection(f, a, b, ...)`

Requires `f(a)` and `f(b)` to be finite and of opposite sign. Endpoint roots
are returned immediately. Reversed endpoints are accepted and normalised.
A bracket with no sign change raises `invalid-bracket`.

Note that `[1, 2]` *is* a valid bracket for `x^2 - 2` because
`f(1) = -1` and `f(2) = 2`; it converges to `sqrt(2)`. A true no-sign-change
bracket such as `x^2 + 2` on `[1, 2]` raises `invalid-bracket`.

### `newton_raphson(f, df, x0, ...)`

Uses an explicit derivative function. If `df` is `nothing`, a central finite
difference is used. A zero derivative raises `derivative-zero`; a non-finite
update raises `non-finite`.

### `secant(f, x0, x1, ...)`

Uses two distinct finite initial estimates. A zero secant slope raises
`derivative-zero`; reaching the iteration cap raises `non-convergence`.

### `brentq(f, a, b, ...)`

Uses Brent's zeroin method, combining inverse quadratic interpolation with
bisection. It requires the same sign-change bracket as `bisection` and raises
`invalid-bracket` or `non-convergence` when appropriate.

### `find_root(f, a, b, ...)`

Dispatches to any of the above methods. The default method is `brentq`;
`auto` falls back to the secant method when a bracket cannot be formed.

```redblue
set result to R.find_root(to(x) give back x * x - 2, 0, 2, {method: "bisection"})
expect result.ok to be yes
expect math.abs(result.root - math.sqrt(2)) < 0.0000000001 to be yes
```

## Errors

Failures use stable codes:

- `invalid-bracket`: endpoints do not bracket a sign change or are equal;
- `derivative-zero`: Newton derivative or secant slope is zero;
- `non-convergence`: the iteration cap was reached;
- `non-finite`: a function evaluation or update was not finite;
- `invalid-argument`: a malformed function, tolerance, cap, or estimate.

```redblue
set caught to no
try
    R.brentq(to(x) give back x * x + 2, -1, 1)
catch error of Runtime
    set caught to contains(to_text(error.message), "invalid-bracket")
end
expect caught to be yes
```

## Attribution

Bisection, Newton-Raphson, secant, and Brent zeroin behavior follows SciPy
Optimize (BSD-3-Clause, https://scipy.org) and the classic Numerical Recipes
bisection/Brent descriptions (MIT-compatible public algorithms). This is an
original pure Redblue implementation with no copied upstream source, FFI, or
native shim.
