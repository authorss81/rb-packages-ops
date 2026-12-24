# math_vec2

Pure Redblue 2D vector math. The package builds vectors, adds and subtracts
them, computes dot products, measures length, and normalizes vectors without
any FFI, C shim, or host dependency.

Concept id: `math_math_vec2`

## Install and import

The package exposes the module `math_vec2` from `src/math_vec2.rb`.

```redblue
import math_vec2 to V

set a to V.new(3, 4)
```

## Representation

A vector is a record with numeric `x` and `y` fields. Every public function
also accepts a two-element list `[x, y]`. Functions that return a vector
(`new`, `vec2_add`, `vec2_sub`, `vec2_normalize`) always return a record.

## API

### `new(x, y)`

Creates a vector record from two numbers.

```redblue
set v to V.new(1, 2)
expect v.x to be 1
expect v.y to be 2
```

A non-number component raises a runtime error.

### `vec2_add(first, second)`

Returns the component-wise sum.

```redblue
set sum to V.vec2_add(V.new(1, 2), V.new(3, 4))
expect sum.x to be 4
expect sum.y to be 6
```

### `vec2_sub(first, second)`

Returns the component-wise difference `first - second`.

```redblue
set difference to V.vec2_sub(V.new(5, 7), V.new(2, 3))
expect difference.x to be 3
expect difference.y to be 4
```

### `vec2_dot(first, second)`

Returns the scalar dot product `ax*bx + ay*by`.

```redblue
expect V.vec2_dot(V.new(1, 2), V.new(3, 4)) to be 11
expect V.vec2_dot(V.new(1, 0), V.new(0, 1)) to be 0
```

### `vec2_length(vector)`

Returns the Euclidean length `sqrt(x*x + y*y)`.

```redblue
expect V.vec2_length(V.new(3, 4)) to be 5
expect V.vec2_length(V.new(0, 0)) to be 0
```

### `vec2_normalize(vector)`

Returns a unit vector pointing in the same direction.

```redblue
set n to V.vec2_normalize(V.new(3, 4))
expect n.x to be 0.6
expect n.y to be 0.8
```

Normalizing the zero vector raises a runtime error because it has no
direction.

## Error behavior

Non-vector arguments, records missing a numeric `x` or `y` field, lists whose
length is not two, lists containing non-number elements, and normalizing the
zero vector all raise a Redblue runtime error. Tests exercise these cases with
`try` / `catch`.

## Attribution

The API semantics follow the Vec2 type from the battle-proven `glam` crate
(MIT OR Apache-2.0), https://github.com/bitshifter/glam-rs. This package is an
original pure Redblue implementation.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_vec2_test.rb
```
