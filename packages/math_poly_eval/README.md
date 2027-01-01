# math_poly_eval

Univariate polynomial algebra library written in pure Redblue.

Polynomials are represented in ascending-power coefficient lists `[c0, c1, c2, ...]` representing `c0 + c1*x + c2*x^2 + ...`.

## Features

- `normalize`, `degree`, `is_zero`, `format`
- `eval` (Horner's method), `eval_with_deriv` (simultaneous value & derivative)
- `add`, `sub`, `scale`, `mul`, `pow_poly`, `compose`
- `divmod` (polynomial long division), `gcd` (Euclidean GCD)
- `derivative`, `antiderivative`, `definite_integral`
- `newton_root`, `find_all_real_roots` (deflation + bracketing/Newton)
- `lagrange_interpolate` (exact polynomial interpolation from `(x, y)` points)
