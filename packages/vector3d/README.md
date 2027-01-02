# vector3d

Pure Redblue 3D spatial vector math. The package builds vectors, computes dot
and cross products, measures magnitude, and normalizes vectors without any FFI,
C shim, or host dependency.

Concept id: `math.linear_algebra.vector3d`

## Install and import

The package exposes the module `vector3d` from `src/vector3d.rbl`. The
`modules/vector3d.rbl` entry point is the import path used by `rb test` and
`rb run`; the legacy `src/vector3d.rb` and `modules/vector3d.rb` paths remain
supported.

```redblue
import vector3d to V

set a to V.new(1, 2, 3)
```

## Representation

A vector is a record with finite numeric `x`, `y`, and `z` fields. Every public
function also accepts a three-element list `[x, y, z]` of finite numbers.
Functions that return a vector (`new`, `cross`, `normalize`) always return a
record, and magnitude/normalize scale by the largest component to avoid
overflow and underflow. `dot` and `cross` evaluate products in a scaled domain
when an intermediate product overflows or underflows toward zero, preserving
exact cancellation and subnormal contributions instead of rejecting or rounding
them away. Returned zero components are canonical positive zero.

## API

### `new(x, y, z)`

Creates a vector record from three numbers.

```redblue
set v to V.new(1, 2, 3)
expect v.x to be 1
expect v.y to be 2
expect v.z to be 3
```

A non-number component raises a runtime error.

### `dot(first, second)`

Returns the scalar dot product `ax*bx + ay*by + az*bz`.

```redblue
expect V.dot(V.new(1, 2, 3), V.new(4, 5, 6)) to be 32
expect V.dot(V.new(1, 0, 0), V.new(0, 1, 0)) to be 0
```

### `cross(first, second)`

Returns the vector cross product using the right-hand rule.

```redblue
set c to V.cross(V.new(1, 0, 0), V.new(0, 1, 0))
expect c.x to be 0
expect c.y to be 0
expect c.z to be 1
```

The cross product is anti-commutative, and parallel vectors produce the zero
vector.

### `magnitude(vector)`

Returns the Euclidean length `sqrt(x*x + y*y + z*z)`.

```redblue
expect V.magnitude(V.new(3, 4, 0)) to be 5
expect V.magnitude(V.new(0, 0, 0)) to be 0
```

### `normalize(vector)`

Returns a unit vector pointing in the same direction.

```redblue
set n to V.normalize(V.new(3, 4, 0))
expect n.x to be 0.6
expect n.y to be 0.8
expect n.z to be 0
```

Normalizing the zero vector raises a runtime error because it has no direction.

## Error behavior

Non-vector arguments, records missing a numeric `x`, `y`, or `z` field, lists
whose length is not three, lists containing non-number elements, and
normalizing the zero vector all raise a Redblue runtime error. Tests exercise
these cases with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/vector3d_test.rb
```

The suite covers nominal construction, dot and cross products, magnitude,
normalization, list input, and failure paths for every public function.
