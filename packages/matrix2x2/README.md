# matrix2x2

A pure Redblue implementation of 2x2 matrix transformations, determinants, and inverses.

## Matrix representation

A matrix is a record with four numeric coefficients in row-major order:

```redblue
set m to matrix2x2.new(1, 2, 3, 4)
```

This represents the matrix:

```text
| 1  2 |
| 3  4 |
```

The coefficients are available as `m.a`, `m.b`, `m.c`, and `m.d`.

## Install and import

The package publishes its module from `src/matrix2x2.rb`.

```redblue
import matrix2x2 to M
```

## Required API

### `new(a, b, c, d)`

Creates a matrix from four numeric coefficients. Any non-number coefficient is refused with a runtime error.

```redblue
set m to M.new(1, 2, 3, 4)
```

### `multiply(left, right)`

Returns the matrix product `left * right`. Multiplication is not commutative, and both operands must be valid matrices.

```redblue
set product to M.multiply(M.new(1, 2, 3, 4), M.new(5, 6, 7, 8))
expect product.a to be 19
```

### `determinant(matrix)`

Returns `a * d - b * c`. A singular matrix has a determinant of zero.

```redblue
expect M.determinant(M.new(1, 2, 3, 4)) to be 0 - 2
```

### `inverse(matrix)`

Returns the multiplicative inverse of a non-singular matrix. A singular matrix, including the zero matrix, is refused with a runtime error.

```redblue
set inv to M.inverse(M.new(1, 2, 3, 4))
expect inv.a to be 0 - 2
```

### `transpose(matrix)`

Returns the matrix with its rows and columns exchanged, so `b` and `c` swap.

```redblue
set t to M.transpose(M.new(1, 2, 3, 4))
expect t.b to be 3
expect t.c to be 2
```

## Additional helpers

- `identity()` returns the 2x2 identity matrix.
- `apply(matrix, x, y)` transforms a point and returns a record with `x` and `y` fields.
- `same(left, right)` reports structural coefficient equality.

## Behaviour

All coefficients are ordinary Redblue numbers, so integer and fractional matrices are both supported. The implementation is pure Redblue and uses only records, lists, and arithmetic. Invalid operands and singular inverses fail through Redblue's normal `try`/`catch` mechanism rather than returning partial results.
