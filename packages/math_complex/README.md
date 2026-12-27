# math_complex

Pure Redblue complex number arithmetic and polar helpers. The package adds,
subtracts, multiplies, and divides complex numbers, computes magnitude and
argument, and converts between rectangular and polar form without any FFI,
C shim, or host dependency.

Concept id: `math_math_complex`

## Install and import

The package exposes the module `math_complex` from `src/math_complex.rb`.

```redblue
import math_complex to C

set z to C.new(3, 4)
```

## Representation

A complex number is a record with numeric `real` and `imag` fields. Every
public function also accepts a two-element list `[real, imag]`. Functions
that return a complex number (`new`, `complex_add`, `complex_sub`,
`complex_mul`, `complex_div`, `complex_conjugate`, `complex_scale`, and
`complex_from_polar`) always return a record.

## API

### `new(real, imag)`

Creates a complex record from two numbers.

```redblue
set z to C.new(3, 4)
expect z.real to be 3
expect z.imag to be 4
```

A non-number part raises a runtime error.

### `complex_add(first, second)`

Returns `(a + c) + (b + d)i`.

```redblue
set sum to C.complex_add(C.new(1, 2), C.new(3, 4))
expect sum.real to be 4
expect sum.imag to be 6
```

### `complex_sub(first, second)`

Returns `(a - c) + (b - d)i`.

```redblue
set difference to C.complex_sub(C.new(5, 7), C.new(2, 3))
expect difference.real to be 3
expect difference.imag to be 4
```

### `complex_mul(first, second)`

Returns `(ac - bd) + (ad + bc)i`.

```redblue
set product to C.complex_mul(C.new(1, 2), C.new(3, 4))
expect product.real to be -5
expect product.imag to be 10
```

### `complex_div(first, second)`

Returns `((ac + bd) + (bc - ad)i) / (c*c + d*d)`.

```redblue
set quotient to C.complex_div(C.new(1, 2), C.new(3, 4))
expect math.abs(quotient.real - 0.44) < 0.000000001 to be yes
expect math.abs(quotient.imag - 0.08) < 0.000000001 to be yes
```

Dividing by zero raises a runtime error.

### `complex_abs(value)`

Returns the magnitude `sqrt(a*a + b*b)`.

```redblue
expect C.complex_abs(C.new(3, 4)) to be 5
expect C.complex_abs(C.new(0, 0)) to be 0
```

### `complex_arg(value)`

Returns the argument in radians on the interval `(-pi, pi]`.

```redblue
expect math.abs(C.complex_arg(C.new(1, 1)) - 0.7853981633974483) < 0.000000001 to be yes
expect math.abs(C.complex_arg(C.new(0, 1)) - 1.5707963267948966) < 0.000000001 to be yes
```

Redblue's `math` module does not expose `atan2`, so the package computes the
inverse tangent with argument reduction and a Maclaurin series using only
arithmetic and `math.sqrt`. The zero complex number has argument zero.

### `complex_abs_squared(value)`

Returns `a*a + b*b`, avoiding a square root.

### `complex_conjugate(value)`

Returns `a - bi`.

### `complex_scale(value, factor)`

Multiplies both parts by a real numeric factor.

### `complex_polar(value)`

Returns a record `{r, theta}` with the magnitude and argument.

```redblue
set polar to C.complex_polar(C.new(3, 4))
expect math.abs(polar.r - 5) < 0.000000001 to be yes
```

### `complex_from_polar(radius, angle)`

Builds a complex number from a radius and an angle in radians using
`math.cos` and `math.sin`.

```redblue
set z to C.complex_from_polar(2, 0)
expect math.abs(z.real - 2) < 0.000000001 to be yes
```

## Error behavior

Non-complex arguments, records missing a numeric `real` or `imag` field,
lists whose length is not two, lists containing non-number elements,
non-number scalar factors, division by zero, and non-number polar inputs all
raise a Redblue runtime error. Tests exercise these cases with `try` /
`catch`.

## Attribution

The API semantics follow the battle-proven `num-complex` crate
(MIT OR Apache-2.0), https://github.com/rust-num/num-complex. This package is
an original pure Redblue implementation.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_complex_test.rb
```
