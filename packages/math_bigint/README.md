# math_bigint

Pure Redblue signed arbitrary-precision integers. Values are exchanged as
canonical decimal strings, so arithmetic is exact beyond the IEEE-754 safe
integer range. The package contains no FFI, C shim, native extension, or host
dependency.

Concept id: `math_math_bigint`

## Install and import

The canonical entry point is `src/math_bigint.rbl`.

```redblue
import math_bigint to B

set total to B.bigint_add("99999999999999999999", "1")
```

## Representation and canonical form

Every accepted input is an optional leading `+` or `-` followed by one or more
ASCII decimal digits. Empty text, a lone sign, whitespace, decimal points,
exponents, underscores, hexadecimal notation, and any other non-digit are
rejected with a catchable runtime error. Leading zeros are accepted on input.

Every returned value is canonical:

- zero is exactly `"0"` (never `"-0"` or a long run of zeros),
- a non-zero value has no leading zeros,
- the minus sign is present only for negative values.

## API

### `bigint_add(first, second)`

Returns the exact signed sum.

```redblue
expect B.bigint_add("99999999999999999999", "1") to be "100000000000000000000"
expect B.bigint_add("-5", "5") to be "0"
```

### `bigint_sub(first, second)`

Returns the exact signed difference, `first - second`.

```redblue
expect B.bigint_sub("5", "17") to be "-12"
expect B.bigint_sub("100000000000000000000", "1") to be "99999999999999999999"
```

### `bigint_mul(first, second)`

Returns the exact signed product.

```redblue
expect B.bigint_mul("-123456789", "987654321") to be "-121932631112635269"
```

### `bigint_divmod(first, second)`

Returns a record with `quotient` and `remainder` fields. Division is exact
integer division with the quotient truncated toward zero. For `a / b`:

- `a = quotient * b + remainder`,
- `|remainder| < |b|`,
- the quotient sign is `sign(a) * sign(b)`,
- a non-zero remainder has the sign of the dividend `a`,
- a zero quotient or zero remainder is returned as `"0"` with no sign.

```redblue
set parts to B.bigint_divmod("17", "5")
expect parts.quotient to be "3"
expect parts.remainder to be "2"

set negative to B.bigint_divmod("-17", "5")
expect negative.quotient to be "-3"
expect negative.remainder to be "-2"

set mixed to B.bigint_divmod("17", "-5")
expect mixed.quotient to be "-3"
expect mixed.remainder to be "2"
```

A zero divisor, including `"0"` or `"-0"`, raises an error.

### `bigint_pow(base, exponent)`

Raises `base` to a non-negative whole-number `exponent`. The exponent may be a
safe whole Redblue number or decimal text. Negative exponents, fractional
exponents, malformed exponents, and exponents beyond the safe integer range
raise an error. By convention `0 ^ 0` is `"1"` and `0 ^ n` is `"0"` for
positive `n`.

```redblue
expect B.bigint_pow("2", 100) to be "1267650600228229401496703205376"
expect B.bigint_pow("-2", 3) to be "-8"
expect B.bigint_pow("-2", 4) to be "16"
```

### `bigint_compare(first, second)`

Returns `-1` when the first value is smaller, `0` when they are numerically
equal, and `1` when the first value is larger. Canonical equivalents such as
`"000123"`, `"+123"`, and `"123"` compare equal.

```redblue
expect B.bigint_compare("-2", "1") to be -1
expect B.bigint_compare("000123", "123") to be 0
expect B.bigint_compare("100000000000000000000", "99999999999999999999") to be 1
```

### Size limits

`bigint_get_max_digits()` returns the current decimal-digit limit and
`bigint_set_max_digits(limit)` changes it, returning the new value. The default
is `100000` digits and the maximum configurable value is `10000000`. Limits
must be whole numbers from `1` through the cap.

The limit is checked before parsing an oversized input and after every result,
so arithmetic that would exceed it fails instead of consuming unbounded
memory. This protects against memory-exhaustion attacks from hostile input or
large exponents.

```redblue
B.bigint_set_max_digits(20)
set caught to no
try
    B.bigint_add("123456789012345678901", "1")
catch problem
    set caught to yes
end
expect caught to be yes
B.bigint_set_max_digits(100000)
```

## Implementation notes

Internally the package stores base-1e7 limbs in little-endian order. Addition,
subtraction, schoolbook multiplication, and exact long division are implemented
from scratch in pure Redblue. Signed division semantics and non-negative
exponentiation were informed by CPython arbitrary-precision integers
(PSF-2.0) and the Rust `num-bigint` crate (MIT OR Apache-2.0); see `rb.toml`
for attribution. No upstream source code or native code is used.
