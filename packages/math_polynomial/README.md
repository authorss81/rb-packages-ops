# math_polynomial

Pure Redblue polynomial arithmetic. Coefficients are stored in **ascending
order**: index `0` is the constant term, index `1` is the coefficient of `x`,
and so on. For example `[1, 2, 3]` represents `1 + 2*x + 3*x^2`.

Concept id: `math_math_polynomial`

## Install and import

The canonical entry point is `src/math_polynomial.rbl`.

```redblue
import math_polynomial to P

set value to P.poly_eval([1, 2, 3], 2)
```

## Representation

- A polynomial is a list of finite numbers.
- An empty list `[]` is the zero polynomial.
- Results are degree-trimmed: zero-valued leading (highest-order)
  coefficients are removed. The derivative of a constant is therefore `[]`.
- Inputs are never modified; every result is a fresh list or record.

## Functions

### `poly_eval(coefficients, x)`

Evaluates the polynomial at `x` with Horner's method. The zero polynomial
evaluates to `0`.

```redblue
expect P.poly_eval([1, 2, 3], 2) to be 17
```

### `poly_add(first, second)` / `poly_sub(first, second)`

Adds or subtracts two polynomials, zero-padding the shorter one and trimming
the result.

```redblue
expect P.poly_add([1, 2], [0, 3, 4]) to be [1, 5, 4]
```

### `poly_mul(first, second)`

Multiplies two polynomials and trims zero leading coefficients.

```redblue
expect P.poly_mul([1, 1], [1, -1]) to be [1, 0, -1]
```

### `poly_derivative(coefficients)`

Returns the formal derivative. The derivative of the zero polynomial or any
constant polynomial is `[]`.

```redblue
expect P.poly_derivative([5]) to be []
expect P.poly_derivative([1, 2, 3]) to be [2, 6]
```

### `poly_divmod(dividend, divisor)`

Performs polynomial long division and returns a record:

```redblue
set result to P.poly_divmod([1, 0, -1], [1, -1])
expect result.quotient to be [1, 1]
expect result.remainder to be []
```

The divisor must not be the zero polynomial. Division by `[]` or by a list
whose coefficients are all zero raises a catchable Redblue error. If the
dividend has lower degree than the divisor, the quotient is `[]` and the
remainder is the trimmed dividend. Empty and single-term inputs are accepted
without panics.

## Errors and validation

Every coefficient must be a finite number (NaN and infinities are rejected),
and polynomials must be lists. Invalid inputs fail through Redblue's normal
`assert`/`try`/`catch` path rather than returning corrupt values.

## Attribution

The API follows the coefficient ordering, trimming, evaluation, and long
division conventions of NumPy's polynomial module (BSD-3-Clause,
https://numpy.org) and CPython's documented polynomial examples (PSF-2.0).
This is an original pure Redblue implementation with no copied upstream source
and no FFI, C, or Rust shims.
