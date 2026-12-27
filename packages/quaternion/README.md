# quaternion

Pure Redblue Hamiltonian quaternion arithmetic and normalized 3D rotation
helpers. The package implements construction, conjugation, the Hamilton
product, norm, normalization, inversion, axis-angle conversion, and vector
rotation with no FFI, C shim, or host dependency.

Concept id: `math.linear_algebra.quaternion`

## Install and import

The package exposes the module `quaternion` from `src/quaternion.rb`.

```redblue
import quaternion to Q

set q to Q.new(1, 2, 3, 4)
```

## Representation

A quaternion is a record with numeric `w`, `x`, `y`, and `z` fields using the
Hamilton convention `w + xi + yj + zk`. Every public function also accepts a
four-element list `[w, x, y, z]`. Functions that return a quaternion (`new`,
`identity`, `conjugate`, `add`, `subtract`, `multiply`, `scale`, `normalize`,
`inverse`, and `from_axis_angle`) always return a record. Rotation helpers
accept a vector as a record with `x`, `y`, and `z` fields or as a
three-element list `[x, y, z]`.

## API

### `new(w, x, y, z)`

Creates a quaternion record from four numbers.

```redblue
set q to Q.new(1, 2, 3, 4)
expect q.w to be 1
expect q.x to be 2
expect q.y to be 3
expect q.z to be 4
```

A non-number part raises a runtime error.

### `identity()`

Returns the multiplicative identity `1 + 0i + 0j + 0k`.

### `conjugate(value)`

Returns `w - xi - yj - zk`.

```redblue
set c to Q.conjugate(Q.new(1, 2, 3, 4))
expect c.w to be 1
expect c.x to be -2
expect c.y to be -3
expect c.z to be -4
```

### `add(first, second)` and `subtract(first, second)`

Add or subtract matching `w`, `x`, `y`, and `z` parts.

### `multiply(first, second)`

Returns the Hamilton product:

```text
w = aw*bw - ax*bx - ay*by - az*bz
x = aw*bx + ax*bw + ay*bz - az*by
y = aw*by - ax*bz + ay*bw + az*bx
z = aw*bz + ax*by - ay*bx + az*bw
```

```redblue
set product to Q.multiply(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8))
expect product.w to be -60
expect product.x to be 12
expect product.y to be 30
expect product.z to be 24
```

The imaginary units follow `i*i = j*j = k*k = -1`, `i*j = k`, and
`j*i = -k`.

### `scale(value, factor)`

Multiplies every part by a real numeric factor.

### `dot(first, second)`

Returns the four-dimensional dot product
`aw*bw + ax*bx + ay*by + az*bz`.

### `norm_squared(value)`

Returns `w*w + x*x + y*y + z*z` without a square root.

Underflow contract: `norm_squared` and `dot` accumulate with exponent
tracking and return exact `0` when the true squared magnitude falls below the
smallest representable positive double (`5e-324`). For example,
`norm_squared([1e-200, 0, 0, 0])` is `0` even though `norm([1e-200, 0, 0, 0])`
is `1e-200`: `norm` scales by the largest component first and therefore does
not underflow at that scale. Callers that need the identity
`math.sqrt(norm_squared(q)) == norm(q)` must handle the documented squared
underflow band explicitly (or use `norm` directly).

### `norm(value)`

Returns the Euclidean norm `sqrt(w*w + x*x + y*y + z*z)`.

```redblue
expect Q.norm(Q.new(0, 3, 4, 0)) to be 5
expect Q.norm(Q.new(1, 2, 2, 4)) to be 5
expect Q.norm(Q.new(0, 0, 0, 0)) to be 0
```

### `normalize(value)`

Returns the quaternion divided by its norm, giving unit length.

```redblue
set n to Q.normalize(Q.new(1, 2, 2, 4))
expect math.abs(Q.norm(n) - 1) < 0.000000001 to be yes
```

Normalizing the zero quaternion raises a runtime error.

### `inverse(value)`

Returns the conjugate divided by the squared norm. For a unit quaternion this
is simply the conjugate. Inverting the zero quaternion raises a runtime error.

### `from_axis_angle(axis, angle)`

Builds a unit quaternion for a rotation of `angle` radians around `axis`.

```redblue
set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
expect math.abs(Q.norm(q) - 1) < 0.000000001 to be yes
```

The axis is normalized internally. A zero axis or a non-number angle raises a
runtime error.

### `rotate(vector, rotation)`

Rotates a 3D vector by a quaternion using the standard sandwich formula with
the normalized rotation quaternion.

```redblue
set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
set result to Q.rotate([1, 0, 0], q)
expect math.abs(result.x) < 0.000000001 to be yes
expect math.abs(result.y - 1) < 0.000000001 to be yes
```

A zero rotation or a malformed vector raises a runtime error.

### `same(left, right)` and `close(left, right, tolerance)`

`same` compares all four parts exactly. `close` compares them within an
absolute tolerance and rejects a negative tolerance.

## Error behavior

Non-quaternion arguments, records missing a numeric `w`, `x`, `y`, or `z`
field, lists whose length is not four, lists containing non-number elements,
non-number scalar factors, zero-norm normalization or inversion, zero axis
vectors, malformed vectors, and negative tolerances all raise a Redblue
runtime error. Numeric parts are also checked by defensive finite-number
guards, but Redblue already rejects non-finite literals and the arithmetic
results that would produce `inf` or `NaN` before such a value can reach these
guards. That branch is therefore defense in depth rather than a separately
exercisable path; tests exercise the reachable rejection cases with `try` /
`catch`.

## Hardening

Norm, normalization, inversion, and axis normalization scale by the largest
absolute component first, so tiny and huge quaternions avoid premature
overflow or underflow. Dot products and Hamilton products decompose every
factor into a mantissa and a power-of-two exponent, partition the resulting
terms by magnitude, and accumulate each partition with Neumaier compensation.
This keeps small representable terms after huge cancellation and allows
intermediate products above the floating-point ceiling when the final result is
finite. Vector rotation builds the rotation-matrix coefficients with the same
compensated accumulation, snaps each sub-epsilon coefficient relative to the
magnitude of its own product terms (and snaps a sub-epsilon scalar part
relative to the vector norm) so canonical quarter and half turns stay exact
without erasing genuine tiny-angle rotations on huge vectors, and then applies
the matrix with the same
mixed-scale summation. Inverse divides by the squared norm before applying the
component scale, keeping the `1.4e-309` multi-component band representable.
`close` compares opposite-sign components without subtracting them directly,
so extreme values such as `1e308` and `-1e308` return `no` for a small
tolerance instead of raising. Every quaternion-returning entry point also
re-validates all four output components with the same finite-number guard used
for inputs, so any host arithmetic that produced `inf` or `NaN` would still
surface as a catchable Redblue runtime error. The package exports only the
documented public functions; internal validation helpers remain private.

The test suite includes Hamilton algebra identities, malformed-input and error
paths across every public entry point, axis-angle and rotation spec checks,
overflow-safe tolerance cases, and bounded stress runs (inverse round trips,
unit multiplications, rotation length sweeps, and angle sweeps).

The canonical `.rbl` hardening suite adds explicit boundary coverage for
zero/negative-zero parts, the largest finite and smallest subnormal values,
tolerance boundaries and opposite-sign comparisons, subnormal normalization
and axis inputs, negated axes, list/record rotation forms, hugely scaled
rotations, catchable overflow errors across arithmetic entry points, module
reuse after a failed call, and deterministic stress runs (conjugate
involution, normalization idempotence, add/subtract round trips, rotation
length preservation, Hamilton associativity, mixed-scale inverse round trips,
and composed quarter turns).

## Attribution

The API semantics and Hamilton-convention rotation formulas follow the
battle-proven `three.js` quaternion implementation (MIT),
https://github.com/mrdoob/three.js/blob/dev/src/math/Quaternion.js. This
package is an original pure Redblue implementation using the standard
Hamilton product.

## Tests

Run the package tests from this directory:

```bash
rb test tests/quaternion_legacy_coverage_test.rbl
rb test tests/quaternion_test.rbl
rb test tests/quaternion_hardening_test.rbl
rb test tests/quaternion_spec_stress_test.rbl
rb test tests/quaternion_edge_matrix_test.rbl
rb test tests/quaternion_slice3_edge_test.rbl
rb test tests/quaternion_slice3_function_edge_test.rbl
rb test tests/quaternion_slice3_contract_test.rbl
rb test tests/quaternion_slice3_hardening_test.rbl
rb test tests/quaternion_slice3_extra_hardening_test.rbl
rb test tests/quaternion_slice3_stress_edge_test.rbl
rb test tests/quaternion_slice3_retirement_edge_test.rbl
rb test tests/quaternion_slice3_final_edge_test.rbl
rb test tests/quaternion_slice3_spec_edge_test.rbl
rb test tests/quaternion_slice3_additional_edge_test.rbl
rb test tests/quaternion_slice3_tiny_rotation_test.rbl
```

Or from the repository root:

```bash
rb test packages/quaternion/tests/quaternion_legacy_coverage_test.rbl
rb test packages/quaternion/tests/quaternion_test.rbl
rb test packages/quaternion/tests/quaternion_hardening_test.rbl
rb test packages/quaternion/tests/quaternion_spec_stress_test.rbl
rb test packages/quaternion/tests/quaternion_edge_matrix_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_function_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_contract_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_hardening_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_extra_hardening_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_stress_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_retirement_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_final_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_spec_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_additional_edge_test.rbl
rb test packages/quaternion/tests/quaternion_slice3_tiny_rotation_test.rbl
```
