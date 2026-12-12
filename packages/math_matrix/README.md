# math_matrix

Pure Redblue dense real matrix algebra. Matrices are rectangular lists of
rows in row-major order:

```redblue
set matrix to [[1, 2], [3, 4]]
```

The package validates every row, column count, and entry before it builds a
result. Ragged matrices, incompatible dimensions, non-finite values, and
singular inversions raise explicit Redblue runtime errors through `try` /
`catch`. It contains no FFI, C shim, or host dependency.

Concept id: `math_math_matrix`

## Install and import

The canonical entry point is `src/math_matrix.rbl`; an importable mirror lives
at `modules/math_matrix.rbl`.

```redblue
import math_matrix to M
```

## API

### `matrix_multiply(left, right)`

Multiplies an `m x n` matrix by an `n x p` matrix and returns an `m x p`
matrix. The left column count must equal the right row count.

```redblue
expect M.matrix_multiply([[1, 2]], [[3], [4]]) to be [[11]]
expect M.matrix_multiply([[1, 2], [3, 4]], [[5, 6], [7, 8]]) to be [[19, 22], [43, 50]]
```

### `matrix_transpose(matrix)`

Returns the transpose. The transpose of an `m x n` matrix is `n x m`, and
transposing twice restores the original matrix. The empty `0 x 0` matrix `[]`
transposes to `[]`.

```redblue
expect M.matrix_transpose([[1, 2, 3], [4, 5, 6]]) to be [[1, 4], [2, 5], [3, 6]]
```

### `matrix_determinant(matrix)`

Returns the determinant of a square matrix using LU decomposition with partial
pivoting. A singular matrix has determinant `0`. One-by-one matrices are
supported, and row swaps correctly flip the sign.

```redblue
expect M.matrix_determinant([[1, 2], [3, 4]]) to be -2
expect M.matrix_determinant([[0, 1], [1, 0]]) to be -1
expect M.matrix_determinant([[1, 2], [2, 4]]) to be 0
```

### `matrix_inverse(matrix)`

Returns the inverse of a square, non-singular matrix using the same
partial-pivoted LU decomposition followed by forward and back substitution.
A singular matrix raises a singular-matrix error instead of returning a
partially computed result.

```redblue
expect M.matrix_inverse([[0, 1], [1, 0]]) to be [[0, 1], [1, 0]]
expect M.matrix_inverse([[1, 2], [3, 4]]) to be [[-2, 1.5], [1, -0.5]]
```

### `matrix_identity(size)`

Returns the `size x size` identity matrix. `matrix_identity(0)` is `[]`.

```redblue
expect M.matrix_identity(3) to be [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
```

Short aliases `multiply`, `transpose`, `determinant`, `inverse`, and
`identity` delegate to the required `matrix_*` functions.

## Error behavior

The following inputs raise a package-prefixed Redblue runtime error:

- a matrix that is not a list of rows,
- an empty matrix where an operation needs at least one row and column,
- an empty row or a ragged row length,
- a non-number, `NaN`, or infinite entry,
- a non-square matrix passed to determinant or inverse,
- a left column count that differs from the right row count in multiplication,
- a singular matrix passed to inverse,
- a non-whole, negative, or non-finite identity size,
- a computed result that would contain a non-finite value.

All validation completes before a result is returned, so failures never emit a
partially written matrix.

## Attribution

The row-major layout, rectangular shape checks, multiplication, transpose,
identity construction, and partial-pivoted LU semantics follow JAMA (public
domain), NumPy `linalg` (BSD-3-Clause), and Golub & Van Loan's *Matrix
Computations*. This package is an original pure Redblue implementation and
contains no upstream source code.

## Tests

Run from this directory:

```bash
rb test tests/math_matrix_test.rbl
```
