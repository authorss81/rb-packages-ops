// Slice 2 hardening tests for the math_rational package.
//
// These tests extend the original suite without changing it. They cover
// canonical-form edge cases, every accepted input shape, malformed and unsafe
// operands for every public entry point, the extended helper API, exact
// arithmetic at the safe-integer boundary, and deterministic stress sweeps
// over algebraic identities.

test "canonical form is enforced across zero sign and boundary inputs"
    import math_rational to R
    set cases to [
        [0, 1, 0, 1],
        [0, -1, 0, 1],
        [-0, 5, 0, 1],
        [0, -9007199254740991, 0, 1],
        [6, 8, 3, 4],
        [-6, 8, -3, 4],
        [6, -8, -3, 4],
        [-6, -8, 3, 4],
        [7, 1, 7, 1],
        [-7, 1, -7, 1],
        [9007199254740991, 9007199254740991, 1, 1],
        [-9007199254740991, 9007199254740991, -1, 1],
        [9007199254740991, -9007199254740991, -1, 1],
        [9007199254740990, 2, 4503599627370495, 1],
        [2, 9007199254740990, 1, 4503599627370495]
    ]
    for each entry in cases
        set reduced to R.rational_reduce(entry[0], entry[1])
        expect reduced.numerator to be entry[2]
        expect reduced.denominator to be entry[3]
    end
end

test "every accepted input shape normalises to the same canonical value"
    import math_rational to R
    set expected to R.new(3, 4)
    set forms to [
        {numerator: 6, denominator: 8},
        {numerator: -6, denominator: -8},
        {num: 6, den: 8},
        {numerator: 6, denominator: 8, label: "with extras"},
        {num: 6, den: 8, note: yes},
        [6, 8],
        [-6, -8]
    ]
    for each form in forms
        set reduced to R.rational_reduce(form)
        expect reduced.numerator to be expected.numerator
        expect reduced.denominator to be expected.denominator
    end
    set precedence to R.rational_reduce({num: 1, den: 2, numerator: 6, denominator: 8})
    expect precedence.numerator to be 3
    expect precedence.denominator to be 4
    set whole to R.rational_reduce(7)
    expect whole.numerator to be 7
    expect whole.denominator to be 1
end

test "all arithmetic entry points reject malformed and unsafe operands"
    import math_rational to R
    to mr_reject_binary(operation, first, second)
        try
            if operation is "add" then
                R.rational_add(first, second)
            end
            if operation is "sub" then
                R.rational_sub(first, second)
            end
            if operation is "mul" then
                R.rational_mul(first, second)
            end
            if operation is "div" then
                R.rational_div(first, second)
            end
            if operation is "compare" then
                R.rational_compare(first, second)
            end
            if operation is "equal" then
                R.rational_equal(first, second)
            end
            if operation is "min" then
                R.rational_min(first, second)
            end
            if operation is "max" then
                R.rational_max(first, second)
            end
            if operation is "pow" then
                R.rational_pow(first, second)
            end
        catch problem
            give back yes
        end
        give back no
    end
    set bad_operands to [
        "1/2",
        nothing,
        yes,
        1.5,
        9007199254740992,
        -9007199254740992,
        [],
        [1],
        [1, 2, 3],
        {numerator: 1},
        {num: 1},
        {},
        [1, 0],
        {numerator: 1, denominator: "2"}
    ]
    set failures to 0
    for each bad in bad_operands
        for each operation in ["add", "sub", "mul", "div", "compare", "equal", "min", "max", "pow"]
            if mr_reject_binary(operation, bad, 1) is not yes then
                set failures to failures + 1
            end
            if mr_reject_binary(operation, 1, bad) is not yes then
                set failures to failures + 1
            end
        end
    end
    expect failures to be 0
end

test "all unary helpers reject malformed and unsafe operands"
    import math_rational to R
    to mr_reject_unary(operation, operand)
        try
            if operation is "numerator" then
                R.rational_numerator(operand)
            end
            if operation is "denominator" then
                R.rational_denominator(operand)
            end
            if operation is "to_number" then
                R.rational_to_number(operand)
            end
            if operation is "is_integer" then
                R.rational_is_integer(operand)
            end
            if operation is "negate" then
                R.rational_negate(operand)
            end
            if operation is "abs" then
                R.rational_abs(operand)
            end
            if operation is "is_zero" then
                R.rational_is_zero(operand)
            end
            if operation is "reciprocal" then
                R.rational_reciprocal(operand)
            end
            if operation is "floor" then
                R.rational_floor(operand)
            end
            if operation is "ceil" then
                R.rational_ceil(operand)
            end
            if operation is "trunc" then
                R.rational_trunc(operand)
            end
            if operation is "to_text" then
                R.rational_to_text(operand)
            end
        catch problem
            give back yes
        end
        give back no
    end
    set bad_operands to [
        "1/2",
        nothing,
        yes,
        1.5,
        9007199254740992,
        -9007199254740992,
        [],
        [1],
        [1, 2, 3],
        {numerator: 1},
        {num: 1},
        {},
        [1, 0],
        {numerator: 1, denominator: "2"}
    ]
    set operations to [
        "numerator", "denominator", "to_number", "is_integer", "negate",
        "abs", "is_zero", "reciprocal", "floor", "ceil", "trunc", "to_text"
    ]
    set failures to 0
    for each bad in bad_operands
        for each operation in operations
            if mr_reject_unary(operation, bad) is not yes then
                set failures to failures + 1
            end
        end
    end
    expect failures to be 0
end

test "gcd and lcm satisfy invariants across a deterministic sweep"
    import math_rational to R
    set failures to 0
    set value to 1
    while value <= 60
        set other to ((value * 7) % 61) + 1
        set divisor to R.gcd(value, other)
        if divisor < 1 then
            set failures to failures + 1
        end
        if value % divisor is not 0 then
            set failures to failures + 1
        end
        if other % divisor is not 0 then
            set failures to failures + 1
        end
        if R.gcd(other, value) is not divisor then
            set failures to failures + 1
        end
        set multiple to R.lcm(value, other)
        if multiple is not (value * other) / divisor then
            set failures to failures + 1
        end
        if R.lcm(other, value) is not multiple then
            set failures to failures + 1
        end
        if R.gcd(0 - value, other) is not divisor then
            set failures to failures + 1
        end
        if R.lcm(0 - value, other) is not multiple then
            set failures to failures + 1
        end
        if R.gcd(value, 0) is not value then
            set failures to failures + 1
        end
        if R.lcm(value, 0) is not 0 then
            set failures to failures + 1
        end
        set value to value + 1
    end
    expect failures to be 0
end

test "gcd and lcm handle the safe boundary signs and overflow"
    import math_rational to R
    set safe to 9007199254740991
    expect R.gcd(safe, 0) to be safe
    expect R.gcd(0, safe) to be safe
    expect R.gcd(-safe, 0) to be safe
    expect R.gcd(0, -safe) to be safe
    expect R.gcd(safe, safe) to be safe
    expect R.gcd(-safe, safe) to be safe
    expect R.lcm(safe, 0) to be 0
    expect R.lcm(0, -safe) to be 0
    expect R.lcm(-safe, 1) to be safe
    expect R.lcm(1, -safe) to be safe
    expect R.lcm(-safe, -safe) to be safe
    set positive_overflow to no
    try
        R.lcm(100000007, 100000009)
    catch problem
        set positive_overflow to yes
    end
    set negative_overflow to no
    try
        R.lcm(-100000007, 100000009)
    catch problem
        set negative_overflow to yes
    end
    set mixed_overflow to no
    try
        R.lcm(-100000009, -100000007)
    catch problem
        set mixed_overflow to yes
    end
    expect positive_overflow to be yes
    expect negative_overflow to be yes
    expect mixed_overflow to be yes
end

test "abs is_zero and reciprocal handle canonical edge cases"
    import math_rational to R
    set negative to R.rational_abs({numerator: -3, denominator: 4})
    expect negative.numerator to be 3
    expect negative.denominator to be 4
    set negative_denominator to R.rational_abs({numerator: 3, denominator: -4})
    expect negative_denominator.numerator to be 3
    expect negative_denominator.denominator to be 4
    set zero_value to R.rational_abs({numerator: 0, denominator: -9})
    expect zero_value.numerator to be 0
    expect zero_value.denominator to be 1
    set whole to R.rational_abs(-7)
    expect whole.numerator to be 7
    expect whole.denominator to be 1
    expect R.rational_is_zero(0) to be yes
    expect R.rational_is_zero([0, 5]) to be yes
    expect R.rational_is_zero({numerator: 0, denominator: -7}) to be yes
    expect R.rational_is_zero([1, 2]) to be no
    expect R.rational_is_zero(-1) to be no
    set reciprocal to R.rational_reciprocal({numerator: 3, denominator: -4})
    expect reciprocal.numerator to be -4
    expect reciprocal.denominator to be 3
    set reciprocal_whole to R.rational_reciprocal(5)
    expect reciprocal_whole.numerator to be 1
    expect reciprocal_whole.denominator to be 5
    set reciprocal_negative_whole to R.rational_reciprocal(-5)
    expect reciprocal_negative_whole.numerator to be -1
    expect reciprocal_negative_whole.denominator to be 5
    set zero_reciprocal_caught to no
    try
        R.rational_reciprocal([0, -9])
    catch problem
        set zero_reciprocal_caught to yes
    end
    expect zero_reciprocal_caught to be yes
end

test "pow covers zero negative and boundary exponents"
    import math_rational to R
    set cube to R.rational_pow({numerator: 2, denominator: 3}, 3)
    expect cube.numerator to be 8
    expect cube.denominator to be 27
    set negative_cube to R.rational_pow({numerator: -2, denominator: 3}, 3)
    expect negative_cube.numerator to be -8
    expect negative_cube.denominator to be 27
    set inverse_square to R.rational_pow({numerator: -2, denominator: 3}, -2)
    expect inverse_square.numerator to be 9
    expect inverse_square.denominator to be 4
    set inverse_cube to R.rational_pow({numerator: -2, denominator: 3}, -3)
    expect inverse_cube.numerator to be -27
    expect inverse_cube.denominator to be 8
    set first_power to R.rational_pow({numerator: 2, denominator: 3}, 1)
    expect first_power.numerator to be 2
    expect first_power.denominator to be 3
    set zero_power to R.rational_pow({numerator: 2, denominator: 3}, 0)
    expect zero_power.numerator to be 1
    expect zero_power.denominator to be 1
    set zero_base to R.rational_pow([0, 5], 7)
    expect zero_base.numerator to be 0
    expect zero_base.denominator to be 1
    set zero_base_zero to R.rational_pow([0, 5], 0)
    expect zero_base_zero.numerator to be 1
    expect zero_base_zero.denominator to be 1
    set negative_unit to R.rational_pow(-1, 9007199254740991)
    expect negative_unit.numerator to be -1
    expect negative_unit.denominator to be 1
    set positive_unit to R.rational_pow(1, -9007199254740991)
    expect positive_unit.numerator to be 1
    expect positive_unit.denominator to be 1
    set negative_power_caught to no
    try
        R.rational_pow([0, 5], -1)
    catch problem
        set negative_power_caught to yes
    end
    set fractional_power_caught to no
    try
        R.rational_pow([2, 3], 1.5)
    catch problem
        set fractional_power_caught to yes
    end
    set unsafe_power_caught to no
    try
        R.rational_pow([2, 3], 9007199254740992)
    catch problem
        set unsafe_power_caught to yes
    end
    set overflow_caught to no
    try
        R.rational_pow([1000000000, 1], 2)
    catch problem
        set overflow_caught to yes
    end
    expect negative_power_caught to be yes
    expect fractional_power_caught to be yes
    expect unsafe_power_caught to be yes
    expect overflow_caught to be yes
end

test "min and max select by exact rational comparison"
    import math_rational to R
    set minimum to R.rational_min([1, 2], [1, 3])
    expect minimum.numerator to be 1
    expect minimum.denominator to be 3
    set maximum to R.rational_max([1, 2], [1, 3])
    expect maximum.numerator to be 1
    expect maximum.denominator to be 2
    set negative_minimum to R.rational_min({numerator: -1, denominator: 2}, {numerator: -1, denominator: 3})
    expect negative_minimum.numerator to be -1
    expect negative_minimum.denominator to be 2
    set negative_maximum to R.rational_max({numerator: -1, denominator: 2}, {numerator: -1, denominator: 3})
    expect negative_maximum.numerator to be -1
    expect negative_maximum.denominator to be 3
    set zero_minimum to R.rational_min(0, {numerator: -1, denominator: 5})
    expect zero_minimum.numerator to be -1
    expect zero_minimum.denominator to be 5
    set zero_maximum to R.rational_max(0, {numerator: -1, denominator: 5})
    expect zero_maximum.numerator to be 0
    expect zero_maximum.denominator to be 1
    set equal_minimum to R.rational_min([2, 4], [1, 2])
    expect equal_minimum.numerator to be 1
    expect equal_minimum.denominator to be 2
end

test "floor ceil and truncate agree with integer division for every sign"
    import math_rational to R
    set cases to [
        [7, 3, 2, 3, 2],
        [-7, 3, -3, -2, -2],
        [7, -3, -3, -2, -2],
        [-7, -3, 2, 3, 2],
        [7, 2, 3, 4, 3],
        [-7, 2, -4, -3, -3],
        [6, 3, 2, 2, 2],
        [-6, 3, -2, -2, -2],
        [0, 9, 0, 0, 0],
        [1, 3, 0, 1, 0],
        [-1, 3, -1, 0, 0]
    ]
    for each entry in cases
        set parts to R.new(entry[0], entry[1])
        expect R.rational_floor(parts) to be entry[2]
        expect R.rational_ceil(parts) to be entry[3]
        expect R.rational_trunc(parts) to be entry[4]
    end
end

test "to_text produces a stable canonical spelling"
    import math_rational to R
    expect R.rational_to_text([3, 4]) to be "3/4"
    expect R.rational_to_text([6, 8]) to be "3/4"
    expect R.rational_to_text([-6, 8]) to be "-3/4"
    expect R.rational_to_text([6, -8]) to be "-3/4"
    expect R.rational_to_text([-6, -8]) to be "3/4"
    expect R.rational_to_text(5) to be "5"
    expect R.rational_to_text(-7) to be "-7"
    expect R.rational_to_text([0, -9]) to be "0"
end

test "algebraic identities hold across a deterministic sweep"
    import math_rational to R
    set failures to 0
    set index to -40
    while index <= 40
        set first_den to (index * 7) % 11
        if first_den < 0 then
            set first_den to 0 - first_den
        end
        set first_den to first_den + 1
        set second_den to (index * 5) % 13
        if second_den < 0 then
            set second_den to 0 - second_den
        end
        set second_den to second_den + 1
        set a to R.rational_reduce(index, first_den)
        set b to R.rational_reduce(index + 3, second_den)
        if R.rational_compare(R.rational_add(a, b), R.rational_add(b, a)) is not 0 then
            set failures to failures + 1
        end
        if R.rational_compare(R.rational_mul(a, b), R.rational_mul(b, a)) is not 0 then
            set failures to failures + 1
        end
        if R.rational_is_zero(R.rational_sub(a, a)) is not yes then
            set failures to failures + 1
        end
        if R.rational_compare(R.rational_add(a, 0), a) is not 0 then
            set failures to failures + 1
        end
        if R.rational_compare(R.rational_mul(a, 1), a) is not 0 then
            set failures to failures + 1
        end
        if R.rational_is_zero(R.rational_mul(a, 0)) is not yes then
            set failures to failures + 1
        end
        if R.rational_compare(R.rational_sub(R.rational_add(a, b), b), a) is not 0 then
            set failures to failures + 1
        end
        if R.rational_is_zero(a) is not yes then
            set quotient to R.rational_div(a, a)
            expect quotient.numerator to be 1
            expect quotient.denominator to be 1
            set reciprocal_product to R.rational_mul(a, R.rational_reciprocal(a))
            if R.rational_compare(reciprocal_product, 1) is not 0 then
                set failures to failures + 1
            end
        end
        if R.rational_is_zero(b) is not yes then
            if R.rational_compare(R.rational_div(R.rational_mul(a, b), b), a) is not 0 then
                set failures to failures + 1
            end
        end
        set forward to R.rational_compare(a, b)
        set backward to R.rational_compare(b, a)
        if forward is not (0 - backward) then
            set failures to failures + 1
        end
        if forward is 0 then
            if R.rational_equal(a, b) is not yes then
                set failures to failures + 1
            end
        else
            if R.rational_equal(a, b) is not no then
                set failures to failures + 1
            end
        end
        set index to index + 1
    end
    expect failures to be 0
end

test "deterministic pseudo-random arithmetic keeps every invariant"
    import math_rational to R
    set state to 987654321
    set failures to 0
    set iteration to 0
    while iteration < 250
        set state to (state * 1103515245 + 12345) % 2147483648
        set first_num to (state % 4001) - 2000
        set state to (state * 1103515245 + 12345) % 2147483648
        set first_den to (state % 1999) - 999
        if first_den is 0 then
            set first_den to 1
        end
        set state to (state * 1103515245 + 12345) % 2147483648
        set second_num to (state % 4001) - 2000
        set state to (state * 1103515245 + 12345) % 2147483648
        set second_den to (state % 1999) - 999
        if second_den is 0 then
            set second_den to 1
        end
        set a to R.rational_reduce(first_num, first_den)
        set b to R.rational_reduce(second_num, second_den)
        if a.denominator < 1 then
            set failures to failures + 1
        end
        if b.denominator < 1 then
            set failures to failures + 1
        end
        if R.rational_is_zero(a) is not yes then
            if R.gcd(a.numerator, a.denominator) is not 1 then
                set failures to failures + 1
            end
        end
        set sum to R.rational_add(a, b)
        set difference to R.rational_sub(a, b)
        set product to R.rational_mul(a, b)
        if sum.denominator < 1 then
            set failures to failures + 1
        end
        if difference.denominator < 1 then
            set failures to failures + 1
        end
        if product.denominator < 1 then
            set failures to failures + 1
        end
        if R.rational_is_zero(sum) is not yes then
            if R.gcd(sum.numerator, sum.denominator) is not 1 then
                set failures to failures + 1
            end
        end
        if R.rational_is_zero(product) is not yes then
            if R.gcd(product.numerator, product.denominator) is not 1 then
                set failures to failures + 1
            end
        end
        if R.rational_compare(sum, R.rational_add(b, a)) is not 0 then
            set failures to failures + 1
        end
        if R.rational_compare(product, R.rational_mul(b, a)) is not 0 then
            set failures to failures + 1
        end
        if R.rational_compare(R.rational_sub(sum, b), a) is not 0 then
            set failures to failures + 1
        end
        if R.rational_is_zero(b) is not yes then
            if R.rational_compare(R.rational_div(product, b), a) is not 0 then
                set failures to failures + 1
            end
        end
        set iteration to iteration + 1
    end
    expect failures to be 0
end

test "compare and equality agree with exact cross multiplication"
    import math_rational to R
    set failures to 0
    set first_num to -15
    while first_num <= 15
        set second_num to -15
        while second_num <= 15
            set first_den to ((first_num % 5) + 5) % 5 + 1
            set second_den to ((second_num % 7) + 7) % 7 + 1
            set left_product to first_num * second_den
            set right_product to second_num * first_den
            set expected to 0
            if left_product < right_product then
                set expected to -1
            end
            if left_product > right_product then
                set expected to 1
            end
            if R.rational_compare([first_num, first_den], [second_num, second_den]) is not expected then
                set failures to failures + 1
            end
            if expected is 0 then
                if R.rational_equal([first_num, first_den], [second_num, second_den]) is not yes then
                    set failures to failures + 1
                end
            else
                if R.rational_equal([first_num, first_den], [second_num, second_den]) is not no then
                    set failures to failures + 1
                end
            end
            set second_num to second_num + 1
        end
        set first_num to first_num + 1
    end
    expect failures to be 0
end

test "large reductions and cancellations stay exact at the boundary"
    import math_rational to R
    set safe to 9007199254740991
    set opposite_sum to R.rational_add([safe, 2], [0 - safe, 2])
    expect opposite_sum.numerator to be 0
    expect opposite_sum.denominator to be 1
    set symmetric_difference to R.rational_sub([4503599627370495, 2], [-4503599627370495, 2])
    expect symmetric_difference.numerator to be 4503599627370495
    expect symmetric_difference.denominator to be 1
    set cancelled_product to R.rational_mul([safe, 3], [3, safe])
    expect cancelled_product.numerator to be 1
    expect cancelled_product.denominator to be 1
    set scaled_product to R.rational_mul([safe, 3], [6, safe])
    expect scaled_product.numerator to be 2
    expect scaled_product.denominator to be 1
    set cancelled_quotient to R.rational_div([safe, 3], [safe, 3])
    expect cancelled_quotient.numerator to be 1
    expect cancelled_quotient.denominator to be 1
    set scaled_quotient to R.rational_div([safe, 3], [safe, 6])
    expect scaled_quotient.numerator to be 2
    expect scaled_quotient.denominator to be 1
    expect R.rational_compare([safe, safe - 1], [safe - 1, safe]) to be 1
    expect R.rational_compare([0 - safe, safe - 1], [0 - (safe - 1), safe]) to be -1
    set powered to R.rational_pow([safe, safe], 100)
    expect powered.numerator to be 1
    expect powered.denominator to be 1
end

test "division and reciprocal reject every zero representation"
    import math_rational to R
    set failures to 0
    set zero_divisors to [
        0,
        [0, 1],
        [0, -9],
        {numerator: 0, denominator: 5},
        {num: 0, den: -7}
    ]
    for each divisor in zero_divisors
        set divided to no
        try
            R.rational_div([1, 2], divisor)
        catch problem
            set divided to yes
        end
        set reciprocated to no
        try
            R.rational_reciprocal(divisor)
        catch problem
            set reciprocated to yes
        end
        if divided is not yes then
            set failures to failures + 1
        end
        if reciprocated is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end

test "returned records are independent of the caller's input"
    import math_rational to R
    set source to {numerator: 6, denominator: 8}
    set reduced to R.rational_reduce(source)
    expect source.numerator to be 6
    expect source.denominator to be 8
    expect reduced.numerator to be 3
    expect reduced.denominator to be 4
    set listed to [6, 8]
    set from_list to R.rational_reduce(listed)
    expect listed[0] to be 6
    expect listed[1] to be 8
    expect from_list.numerator to be 3
    expect from_list.denominator to be 4
end

test "internal helpers reject malformed direct calls without hanging"
    import math_rational to R
    set fractional_gcd_caught to no
    try
        R._mr_gcd_positive(1, 0.3)
    catch problem
        set fractional_gcd_caught to yes
    end
    expect fractional_gcd_caught to be yes
    set unsafe_gcd_caught to no
    try
        R._mr_gcd_positive(9007199254740992, 2)
    catch problem
        set unsafe_gcd_caught to yes
    end
    expect unsafe_gcd_caught to be yes
    set fractional_division_caught to no
    try
        R._mr_udivmod_positive(1, 0.3)
    catch problem
        set fractional_division_caught to yes
    end
    expect fractional_division_caught to be yes
    set underflow_caught to no
    try
        R._mr_udigits_sub([1], [2])
    catch problem
        set underflow_caught to yes
    end
    expect underflow_caught to be yes
end

test "direct limb helpers resolve their internal dependencies"
    import math_rational to R
    set divided to R._mr_udigits_divmod_by_number([1], 1)
    expect divided.quotient[0] to be 1
    expect divided.remainder to be 0
    expect R._mr_limbs_to_number([1, 2], "value") to be 134217729
end
