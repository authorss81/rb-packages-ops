test "new builds a complex record from two numbers"
    import math_complex to C
    set z to C.new(3, 4)
    expect is_record(z) to be yes
    expect z.real to be 3
    expect z.imag to be 4
end
test "new accepts zero, negative, and fractional parts"
    import math_complex to C
    set z to C.new(-1.5, 0)
    expect z.real to be -1.5
    expect z.imag to be 0
end
test "add sums matching parts"
    import math_complex to C
    set sum to C.complex_add(C.new(1, 2), C.new(3, 4))
    expect sum.real to be 4
    expect sum.imag to be 6
end
test "add is commutative"
    import math_complex to C
    set a to C.new(2, -3)
    set b to C.new(-7, 11)
    set first to C.complex_add(a, b)
    set second to C.complex_add(b, a)
    expect first.real to be second.real
    expect first.imag to be second.imag
end
test "add with zero leaves a complex number unchanged"
    import math_complex to C
    set sum to C.complex_add(C.new(5, -8), C.new(0, 0))
    expect sum.real to be 5
    expect sum.imag to be -8
end
test "add accepts two-element list complex numbers"
    import math_complex to C
    set sum to C.complex_add([1, 2], [3, 4])
    expect sum.real to be 4
    expect sum.imag to be 6
    set mixed to C.complex_add([1, 2], C.new(3, 4))
    expect mixed.real to be 4
    expect mixed.imag to be 6
end
test "sub subtracts matching parts"
    import math_complex to C
    set difference to C.complex_sub(C.new(5, 7), C.new(2, 3))
    expect difference.real to be 3
    expect difference.imag to be 4
end
test "sub is not commutative"
    import math_complex to C
    set forward to C.complex_sub(C.new(5, 7), C.new(2, 3))
    set backward to C.complex_sub(C.new(2, 3), C.new(5, 7))
    expect forward.real to be 3
    expect forward.imag to be 4
    expect backward.real to be -3
    expect backward.imag to be -4
end
test "subtracting a value from itself gives zero"
    import math_complex to C
    set difference to C.complex_sub(C.new(-4, 9), C.new(-4, 9))
    expect difference.real to be 0
    expect difference.imag to be 0
end
test "mul multiplies two complex numbers"
    import math_complex to C
    set product to C.complex_mul(C.new(1, 2), C.new(3, 4))
    expect product.real to be -5
    expect product.imag to be 10
end
test "mul of the imaginary unit with itself is minus one"
    import math_complex to C
    set product to C.complex_mul(C.new(0, 1), C.new(0, 1))
    expect product.real to be -1
    expect product.imag to be 0
end
test "mul of one plus i with itself is two i"
    import math_complex to C
    set product to C.complex_mul(C.new(1, 1), C.new(1, 1))
    expect product.real to be 0
    expect product.imag to be 2
end
test "mul is commutative"
    import math_complex to C
    set a to C.new(2, -3)
    set b to C.new(-7, 11)
    set first to C.complex_mul(a, b)
    set second to C.complex_mul(b, a)
    expect first.real to be second.real
    expect first.imag to be second.imag
end
test "mul by one is the identity"
    import math_complex to C
    set product to C.complex_mul(C.new(3, -4), C.new(1, 0))
    expect product.real to be 3
    expect product.imag to be -4
end
test "mul accepts two-element list complex numbers"
    import math_complex to C
    set product to C.complex_mul([1, 2], [3, 4])
    expect product.real to be -5
    expect product.imag to be 10
end
test "div divides two complex numbers"
    import math_complex to C
    set quotient to C.complex_div(C.new(1, 2), C.new(3, 4))
    expect math.abs(quotient.real - 0.44) < 0.000000001 to be yes
    expect math.abs(quotient.imag - 0.08) < 0.000000001 to be yes
end
test "div of a complex number by itself is one"
    import math_complex to C
    set quotient to C.complex_div(C.new(2, -5), C.new(2, -5))
    expect math.abs(quotient.real - 1) < 0.000000001 to be yes
    expect math.abs(quotient.imag) < 0.000000001 to be yes
end
test "div by one is the identity"
    import math_complex to C
    set quotient to C.complex_div(C.new(-3, 8), C.new(1, 0))
    expect quotient.real to be -3
    expect quotient.imag to be 8
end
test "div inverts a pure imaginary number"
    import math_complex to C
    set quotient to C.complex_div(C.new(1, 0), C.new(0, 2))
    expect math.abs(quotient.real) < 0.000000001 to be yes
    expect math.abs(quotient.imag + 0.5) < 0.000000001 to be yes
end
test "div accepts two-element list complex numbers"
    import math_complex to C
    set quotient to C.complex_div([1, 2], [3, 4])
    expect math.abs(quotient.real - 0.44) < 0.000000001 to be yes
    expect math.abs(quotient.imag - 0.08) < 0.000000001 to be yes
end
test "div rejects division by zero"
    import math_complex to C
    set caught to no
    try
        set quotient to C.complex_div(C.new(1, 2), C.new(0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "abs of a 3-4-5 triangle is five"
    import math_complex to C
    expect C.complex_abs(C.new(3, 4)) to be 5
end
test "abs of a pure real value is its magnitude"
    import math_complex to C
    expect C.complex_abs(C.new(-7, 0)) to be 7
end
test "abs of a pure imaginary value is its magnitude"
    import math_complex to C
    expect C.complex_abs(C.new(0, -9)) to be 9
end
test "abs of zero is zero"
    import math_complex to C
    expect C.complex_abs(C.new(0, 0)) to be 0
end
test "abs squares negative parts"
    import math_complex to C
    expect C.complex_abs(C.new(-3, -4)) to be 5
end
test "abs of one plus i is the square root of two"
    import math_complex to C
    expect math.abs(C.complex_abs(C.new(1, 1)) - math.sqrt(2)) < 0.000000001 to be yes
end
test "abs accepts two-element list complex numbers"
    import math_complex to C
    expect C.complex_abs([3, 4]) to be 5
end
test "abs_squared returns the squared magnitude"
    import math_complex to C
    expect C.complex_abs_squared(C.new(3, 4)) to be 25
    expect C.complex_abs_squared(C.new(1, 1)) to be 2
end
test "arg of a positive real number is zero"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(5, 0))) < 0.000000001 to be yes
end
test "arg of the imaginary unit is half pi"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(0, 1)) - 1.5707963267948966) < 0.000000001 to be yes
end
test "arg of the negative imaginary unit is minus half pi"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(0, -1)) + 1.5707963267948966) < 0.000000001 to be yes
end
test "arg of a negative real number is pi"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(-1, 0)) - 3.141592653589793) < 0.000000001 to be yes
end
test "arg of one plus i is a quarter pi"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(1, 1)) - 0.7853981633974483) < 0.000000001 to be yes
end
test "arg in the third quadrant is negative"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(-1, -1)) + 2.356194490192345) < 0.000000001 to be yes
end
test "arg in the second quadrant is positive"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(-1, 1)) - 2.356194490192345) < 0.000000001 to be yes
end
test "arg of 3 plus 4 i matches atan2"
    import math_complex to C
    expect math.abs(C.complex_arg(C.new(3, 4)) - 0.9272952180016122) < 0.000000001 to be yes
end
test "arg of zero is zero"
    import math_complex to C
    expect C.complex_arg(C.new(0, 0)) to be 0
end
test "arg accepts two-element list complex numbers"
    import math_complex to C
    expect math.abs(C.complex_arg([0, 2]) - 1.5707963267948966) < 0.000000001 to be yes
end
test "conjugate flips the sign of the imaginary part"
    import math_complex to C
    set result to C.complex_conjugate(C.new(3, -4))
    expect result.real to be 3
    expect result.imag to be 4
end
test "scale multiplies both parts by a real factor"
    import math_complex to C
    set result to C.complex_scale(C.new(1, 2), 3)
    expect result.real to be 3
    expect result.imag to be 6
end
test "polar returns magnitude and argument"
    import math_complex to C
    set polar to C.complex_polar(C.new(3, 4))
    expect math.abs(polar.r - 5) < 0.000000001 to be yes
    expect math.abs(polar.theta - 0.9272952180016122) < 0.000000001 to be yes
end
test "from_polar builds a complex number from radius and angle"
    import math_complex to C
    set z to C.complex_from_polar(2, 0)
    expect math.abs(z.real - 2) < 0.000000001 to be yes
    expect math.abs(z.imag) < 0.000000001 to be yes
end
test "from_polar round trips through polar"
    import math_complex to C
    set polar to C.complex_polar(C.new(0, 5))
    set z to C.complex_from_polar(polar.r, polar.theta)
    expect math.abs(z.real) < 0.000000001 to be yes
    expect math.abs(z.imag - 5) < 0.000000001 to be yes
end
test "new rejects a non-number real part"
    import math_complex to C
    set caught to no
    try
        set z to C.new("1", 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new rejects a non-number imaginary part"
    import math_complex to C
    set caught to no
    try
        set z to C.new(1, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "add rejects a non-complex argument"
    import math_complex to C
    set caught to no
    try
        C.complex_add(5, C.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "mul rejects a record with a non-number part"
    import math_complex to C
    set caught to no
    try
        C.complex_mul({real: 1, imag: "2"}, C.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "div rejects a list with the wrong length"
    import math_complex to C
    set caught to no
    try
        C.complex_div([1, 2, 3], C.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "abs rejects a record missing the imaginary part"
    import math_complex to C
    set caught to no
    try
        C.complex_abs({real: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "arg rejects a non-complex value"
    import math_complex to C
    set caught to no
    try
        C.complex_arg("complex")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "polar rejects a list with a non-number element"
    import math_complex to C
    set caught to no
    try
        C.complex_polar([1, "2"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "from_polar rejects a non-number angle"
    import math_complex to C
    set caught to no
    try
        C.complex_from_polar(1, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
