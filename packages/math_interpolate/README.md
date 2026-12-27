# math_interpolate

Pure Redblue one-dimensional interpolation. The package provides linear,
Newton polynomial, barycentric, and natural cubic spline interpolation with
strict input validation and exact reproduction of knot values. It contains no
FFI, C shim, host dependency, placeholder, or unfinished marker.

Concept id: `math_math_interpolate`

## Install and import

The canonical module is `src/math_interpolate.rbl`; an importable mirror is
available under `modules/`. A byte-for-byte `.rb` mirror of the same source is
kept for legacy tooling.

```redblue
import math_interpolate to I

set y to I.linear_interpolate([[0, 0], [2, 4]], 1)
expect y to be 2
```

## Input forms

Every data-taking function accepts any of these forms:

- a list of points, where each point is `[x, y]` or `{x, y}`;
- two equal-length lists, `xs` and `ys`;
- a record `{xs: [...], ys: [...]}`, `{x: [...], y: [...]}`, or
  `{points: [...]}`.

With a scalar target the result is a scalar. With a list of targets the result
is a list of values. When no target is supplied the function returns a model
record; pass it to `evaluate(model, x)` or back to the original function.

```redblue
set model to I.cubic_spline([[0, 0], [1, 1], [2, 4], [3, 9]])
expect I.evaluate(model, 1.5) to be I.cubic_spline(model, 1.5)
```

## API

### `linear_interpolate(points, x)`

Evaluates the piecewise linear interpolant. The acceptance example
`linear_interpolate([[0, 0], [2, 4]], 1)` returns `2`. Values outside the data
range use the first or last segment, so extrapolation is linear.

### `polynomial_interpolate(points, x)`

Builds the Newton form of the unique polynomial through the knots and evaluates
it with nested multiplication. The polynomial extrapolates naturally beyond the
data range. A single point or an empty dataset raises an insufficient-data
error; polynomial interpolation requires at least two points.

### `divided_differences(points)`

Returns the Newton divided-difference coefficients for the supplied knots. The
result is a list whose first entry is the constant coefficient, followed by the
successive divided differences used by `polynomial_interpolate`.

```redblue
expect I.divided_differences([[0, 0], [1, 1], [2, 4]]) to be [0, 1, 1]
```

### `barycentric_interpolate(points, x)`

Evaluates the barycentric form of the polynomial interpolant. Weights are
normalized by their largest magnitude before evaluation to limit overflow.
The formula extrapolates naturally beyond the data range.

### `cubic_spline(points, x)`

Evaluates a natural cubic spline: the second derivative is zero at both outer
knots. Two knots reduce to linear interpolation; three or more use the natural
tridiagonal system. Outside the data range the first or last cubic segment is
extended. Every knot value is reproduced exactly.

```redblue
set knots to [[0, 0], [1, 1], [2, 4], [3, 9]]
for each knot in knots
    expect I.cubic_spline(knots, knot[0]) to be knot[1]
end
```

## Validation and errors

All abscissae must be finite numbers in strictly increasing order. The package
rejects:

- duplicate x values with a `duplicate abscissa` error;
- out-of-order x values with an `unsorted abscissae` error;
- fewer than two knots with an `insufficient data` error;
- `NaN`, infinities, and non-numeric samples with a `finite number` error;
- malformed points or records;
- zero or non-finite divisors and pivots with a `singular system` error.

Errors use Redblue's normal `assert` / `try` / `catch` path and include the
`math_interpolate:` prefix.
