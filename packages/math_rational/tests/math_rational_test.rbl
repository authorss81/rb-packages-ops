test "gcd returns the greatest common divisor"
    import math_rational to R
    expect R.gcd(48, 18) to be 6
    expect R.gcd(270, 192) to be 6
    expect R.gcd(1071, 462) to be 21
    expect R.gcd(100, 75) to be 25
    expect R.gcd(17, 13) to be 1
    expect R.gcd(1, 1) to be 1
end
test "gcd is symmetric"
    import math_rational to R
    expect R.gcd(18, 48) to be R.gcd(48, 18)
    expect R.gcd(13, 17) to be R.gcd(17, 13)
    expect R.gcd(84, 30) to be R.gcd(30, 84)
end
test "gcd handles zero and one"
    import math_rational to R
    expect R.gcd(0, 0) to be 0
    expect R.gcd(0, 5) to be 5
    expect R.gcd(5, 0) to be 5
    expect R.gcd(0, -5) to be 5
    expect R.gcd(-5, 0) to be 5
    expect R.gcd(1, 0) to be 1
    expect R.gcd(0, 1) to be 1
end
test "gcd ignores signs"
    import math_rational to R
    expect R.gcd(-12, 18) to be 6
    expect R.gcd(12, -18) to be 6
    expect R.gcd(-12, -18) to be 6
    expect R.gcd(-7, -13) to be 1
end
test "gcd of coprime values is one"
    import math_rational to R
    expect R.gcd(35, 64) to be 1
    expect R.gcd(101, 103) to be 1
    expect R.gcd(7919, 104729) to be 1
end
test "gcd divides both inputs"
    import math_rational to R
    set divisor to R.gcd(462, 1071)
    expect 462 % divisor to be 0
    expect 1071 % divisor to be 0
end
test "gcd rejects a fractional input"
    import math_rational to R
    set caught to no
    try
        R.gcd(4.5, 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "gcd rejects text input"
    import math_rational to R
    set caught to no
    try
        R.gcd("4", 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "gcd rejects nothing"
    import math_rational to R
    set caught to no
    try
        R.gcd(nothing, 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "lcm returns the least common multiple"
    import math_rational to R
    expect R.lcm(4, 6) to be 12
    expect R.lcm(21, 6) to be 42
    expect R.lcm(13, 17) to be 221
    expect R.lcm(1, 1) to be 1
end
test "lcm handles zero"
    import math_rational to R
    expect R.lcm(0, 5) to be 0
    expect R.lcm(5, 0) to be 0
    expect R.lcm(0, 0) to be 0
end
test "lcm ignores signs"
    import math_rational to R
    expect R.lcm(-4, 6) to be 12
    expect R.lcm(4, -6) to be 12
    expect R.lcm(-4, -6) to be 12
end
test "lcm and gcd satisfy the product identity"
    import math_rational to R
    set a to 84
    set b to 30
    expect R.gcd(a, b) * R.lcm(a, b) to be 84 * 30
end
test "lcm rejects a fractional input"
    import math_rational to R
    set caught to no
    try
        R.lcm(4, 6.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new reduces a fraction to canonical form"
    import math_rational to R
    set value to R.new(6, 8)
    expect value.numerator to be 3
    expect value.denominator to be 4
end
test "rational_reduce reduces a record"
    import math_rational to R
    set value to R.rational_reduce({numerator: 18, denominator: 24})
    expect value.numerator to be 3
    expect value.denominator to be 4
end
test "rational_reduce accepts two arguments"
    import math_rational to R
    set value to R.rational_reduce(10, 4)
    expect value.numerator to be 5
    expect value.denominator to be 2
end
test "rational_reduce accepts a two-element list"
    import math_rational to R
    set value to R.rational_reduce([15, 35])
    expect value.numerator to be 3
    expect value.denominator to be 7
end
test "rational_reduce accepts short num and den fields"
    import math_rational to R
    set value to R.rational_reduce({num: 9, den: 12})
    expect value.numerator to be 3
    expect value.denominator to be 4
end
test "rational_reduce treats a whole number as n over one"
    import math_rational to R
    set value to R.rational_reduce(7)
    expect value.numerator to be 7
    expect value.denominator to be 1
end
test "rational_reduce normalises a negative denominator"
    import math_rational to R
    set value to R.rational_reduce(3, -9)
    expect value.numerator to be -1
    expect value.denominator to be 3
end
test "rational_reduce normalises two negative signs"
    import math_rational to R
    set value to R.rational_reduce(-6, -8)
    expect value.numerator to be 3
    expect value.denominator to be 4
end
test "rational_reduce canonicalises zero to zero over one"
    import math_rational to R
    set value to R.rational_reduce(0, 9)
    expect value.numerator to be 0
    expect value.denominator to be 1
end
test "rational_reduce leaves an already reduced fraction unchanged"
    import math_rational to R
    set value to R.rational_reduce(17, 19)
    expect value.numerator to be 17
    expect value.denominator to be 19
end
test "rational_reduce handles large values"
    import math_rational to R
    set value to R.rational_reduce(1000000, 2500000)
    expect value.numerator to be 2
    expect value.denominator to be 5
end
test "rational_reduce rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce(1, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a record with a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce({numerator: 1, denominator: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a fractional numerator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce(1.5, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a fractional denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce(1, 2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a list with the wrong length"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce([1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a record missing the denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce({numerator: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects text input"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce("1/2")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_add adds fractions with unlike denominators"
    import math_rational to R
    set value to R.rational_add({numerator: 1, denominator: 2}, {numerator: 1, denominator: 3})
    expect value.numerator to be 5
    expect value.denominator to be 6
end
test "rational_add reduces the result"
    import math_rational to R
    set value to R.rational_add({numerator: 1, denominator: 6}, {numerator: 1, denominator: 3})
    expect value.numerator to be 1
    expect value.denominator to be 2
end
test "rational_add is commutative"
    import math_rational to R
    set first to R.rational_add({numerator: 2, denominator: 5}, {numerator: 3, denominator: 7})
    set second to R.rational_add({numerator: 3, denominator: 7}, {numerator: 2, denominator: 5})
    expect first.numerator to be second.numerator
    expect first.denominator to be second.denominator
end
test "rational_add with zero is the identity"
    import math_rational to R
    set value to R.rational_add({numerator: 5, denominator: 9}, 0)
    expect value.numerator to be 5
    expect value.denominator to be 9
end
test "rational_add accepts mixed representations and whole numbers"
    import math_rational to R
    set value to R.rational_add([1, 2], 1)
    expect value.numerator to be 3
    expect value.denominator to be 2
    set short to R.rational_add({num: 1, den: 4}, {numerator: 1, denominator: 4})
    expect short.numerator to be 1
    expect short.denominator to be 2
end
test "rational_add handles negative values"
    import math_rational to R
    set value to R.rational_add({numerator: 1, denominator: 4}, {numerator: -3, denominator: 4})
    expect value.numerator to be -1
    expect value.denominator to be 2
end
test "rational_add normalises a negative input denominator"
    import math_rational to R
    set value to R.rational_add({numerator: 1, denominator: -2}, {numerator: 1, denominator: 2})
    expect value.numerator to be 0
    expect value.denominator to be 1
end
test "rational_add rejects an invalid operand"
    import math_rational to R
    set caught to no
    try
        R.rational_add({numerator: 1, denominator: 2}, "1/3")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_add rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_add({numerator: 1, denominator: 0}, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_sub subtracts fractions"
    import math_rational to R
    set value to R.rational_sub({numerator: 3, denominator: 4}, {numerator: 1, denominator: 4})
    expect value.numerator to be 1
    expect value.denominator to be 2
end
test "rational_sub can produce a negative result"
    import math_rational to R
    set value to R.rational_sub({numerator: 1, denominator: 3}, {numerator: 1, denominator: 2})
    expect value.numerator to be -1
    expect value.denominator to be 6
end
test "rational_mul multiplies and reduces fractions"
    import math_rational to R
    set value to R.rational_mul({numerator: 2, denominator: 3}, {numerator: 9, denominator: 10})
    expect value.numerator to be 3
    expect value.denominator to be 5
end
test "rational_mul handles negative values"
    import math_rational to R
    set value to R.rational_mul({numerator: -2, denominator: 5}, {numerator: 3, denominator: 4})
    expect value.numerator to be -3
    expect value.denominator to be 10
end
test "rational_div divides fractions"
    import math_rational to R
    set value to R.rational_div({numerator: 1, denominator: 2}, {numerator: 3, denominator: 4})
    expect value.numerator to be 2
    expect value.denominator to be 3
end
test "rational_div rejects division by zero"
    import math_rational to R
    set caught to no
    try
        R.rational_div({numerator: 1, denominator: 2}, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_compare reports equality"
    import math_rational to R
    expect R.rational_compare({numerator: 1, denominator: 2}, {numerator: 2, denominator: 4}) to be 0
    expect R.rational_compare(3, {numerator: 3, denominator: 1}) to be 0
end
test "rational_compare reports less than"
    import math_rational to R
    expect R.rational_compare({numerator: 1, denominator: 3}, {numerator: 1, denominator: 2}) to be -1
    expect R.rational_compare(-5, 1) to be -1
end
test "rational_compare reports greater than"
    import math_rational to R
    expect R.rational_compare({numerator: 3, denominator: 4}, {numerator: 2, denominator: 3}) to be 1
    expect R.rational_compare(5, {numerator: 9, denominator: 2}) to be 1
end
test "rational_compare handles negative fractions"
    import math_rational to R
    expect R.rational_compare({numerator: -3, denominator: 4}, {numerator: -2, denominator: 3}) to be -1
    expect R.rational_compare({numerator: -1, denominator: 2}, {numerator: 1, denominator: 2}) to be -1
end
test "rational_compare accepts mixed representations"
    import math_rational to R
    expect R.rational_compare([1, 2], {num: 2, den: 4}) to be 0
    expect R.rational_compare({numerator: 5, denominator: -2}, -2) to be -1
end
test "rational_compare rejects an invalid operand"
    import math_rational to R
    set caught to no
    try
        R.rational_compare({numerator: 1, denominator: 2}, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_equal reports structural equality after reduction"
    import math_rational to R
    expect R.rational_equal({numerator: 1, denominator: 2}, [3, 6]) to be yes
    expect R.rational_equal({numerator: 1, denominator: 2}, [1, 3]) to be no
end
test "rational_numerator and rational_denominator normalise first"
    import math_rational to R
    expect R.rational_numerator([6, 8]) to be 3
    expect R.rational_denominator([6, 8]) to be 4
end
test "rational_to_number converts a fraction to a decimal"
    import math_rational to R
    expect R.rational_to_number({numerator: 3, denominator: 4}) to be 0.75
    expect R.rational_to_number(7) to be 7
end
test "rational_is_integer detects whole values"
    import math_rational to R
    expect R.rational_is_integer({numerator: 8, denominator: 4}) to be yes
    expect R.rational_is_integer({numerator: 3, denominator: 4}) to be no
end
test "rational_negate flips the sign of the numerator"
    import math_rational to R
    set value to R.rational_negate({numerator: 3, denominator: 5})
    expect value.numerator to be -3
    expect value.denominator to be 5
    set zero to R.rational_negate(0)
    expect zero.numerator to be 0
    expect zero.denominator to be 1
end
test "new rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.new(1, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_add fails fast when the denominator product exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.rational_add([1, 100000007], [1, 100000009])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_sub fails fast when the denominator product exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.rational_sub([1, 100000007], [1, 100000009])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_mul fails fast when the numerator product exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.rational_mul([100000007, 1], [100000009, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_div fails fast when the quotient product exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.rational_div([100000007, 1], [1, 100000009])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_compare compares large cross products exactly"
    import math_rational to R
    expect R.rational_compare([100000007, 100000009], [100000009, 100000007]) to be -1
    expect R.rational_compare([100000009, 100000007], [100000007, 100000009]) to be 1
end
test "rational_compare handles unequal fractions at the safe boundary"
    import math_rational to R
    expect R.rational_compare([1, 9007199254740991], [2, 9007199254740991]) to be -1
    expect R.rational_compare([9007199254740991, 2], [9007199254740990, 2]) to be 1
    expect R.rational_compare([9007199254740991, 1], [1, 9007199254740991]) to be 1
    expect R.rational_compare([1, 9007199254740991], [9007199254740991, 1]) to be -1
    expect R.rational_compare([-9007199254740991, 1], [1, 9007199254740991]) to be -1
    expect R.rational_compare([-1, 9007199254740991], [-2, 9007199254740991]) to be 1
end
test "rational_add and rational_sub keep representable results when the lcm denominator overflows"
    import math_rational to R
    set p to 2251799813685247
    set sum to R.rational_add([1, 2 * p], [(p - 3) / 2, 3 * p])
    expect sum.numerator to be 1
    expect sum.denominator to be 6
    set difference to R.rational_sub([1, 2 * p], [0 - (p - 3) / 2, 3 * p])
    expect difference.numerator to be 1
    expect difference.denominator to be 6
end
test "lcm fails fast when the multiple exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.lcm(100000007, 100000009)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "large fractions stay exact when all products fit"
    import math_rational to R
    set sum to R.rational_add([1, 1000003], [1, 1000033])
    expect sum.numerator to be 2000036
    expect sum.denominator to be 1000036000099
    set difference to R.rational_sub([1, 1000003], [1, 1000033])
    expect difference.numerator to be 30
    expect difference.denominator to be 1000036000099
    expect R.rational_compare([1, 1000003], [1, 1000033]) to be 1
    set product to R.rational_mul([1000003, 1000033], [1000033, 1000003])
    expect product.numerator to be 1
    expect product.denominator to be 1
end
test "lcm accepts the largest safe multiple"
    import math_rational to R
    expect R.lcm(1, 9007199254740991) to be 9007199254740991
    expect R.lcm(9007199254740991, 1) to be 9007199254740991
    expect R.lcm(9007199254740991, 9007199254740991) to be 9007199254740991
end
test "new rejects an unsafe whole number"
    import math_rational to R
    set caught to no
    try
        R.new(9007199254740992, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects an unsafe whole number"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce(9007199254740992)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_div rejects an invalid operand"
    import math_rational to R
    set caught to no
    try
        R.rational_div({numerator: 1, denominator: 2}, "1/3")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_div rejects a divisor with a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_div({numerator: 1, denominator: 2}, [1, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_sub rejects an invalid operand"
    import math_rational to R
    set caught to no
    try
        R.rational_sub({numerator: 1, denominator: 2}, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_sub rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_sub({numerator: 1, denominator: 2}, {numerator: 1, denominator: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_mul rejects an invalid operand"
    import math_rational to R
    set caught to no
    try
        R.rational_mul({numerator: 1, denominator: 2}, "1/3")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_mul rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_mul({numerator: 1, denominator: 0}, {numerator: 1, denominator: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_compare rejects a zero denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_compare({numerator: 1, denominator: 2}, [1, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new rejects fractional components"
    import math_rational to R
    set numerator_caught to no
    try
        R.new(1.5, 2)
    catch problem
        set numerator_caught to yes
    end
    set denominator_caught to no
    try
        R.new(1, 2.5)
    catch problem
        set denominator_caught to yes
    end
    expect numerator_caught to be yes
    expect denominator_caught to be yes
end
test "new rejects text and nothing components"
    import math_rational to R
    set text_numerator_caught to no
    try
        R.new("1", 2)
    catch problem
        set text_numerator_caught to yes
    end
    set text_denominator_caught to no
    try
        R.new(1, "2")
    catch problem
        set text_denominator_caught to yes
    end
    set nothing_numerator_caught to no
    try
        R.new(nothing, 2)
    catch problem
        set nothing_numerator_caught to yes
    end
    set nothing_denominator_caught to no
    try
        R.new(1, nothing)
    catch problem
        set nothing_denominator_caught to yes
    end
    expect text_numerator_caught to be yes
    expect text_denominator_caught to be yes
    expect nothing_numerator_caught to be yes
    expect nothing_denominator_caught to be yes
end
test "gcd rejects invalid second arguments"
    import math_rational to R
    set fractional_caught to no
    try
        R.gcd(6, 4.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        R.gcd(6, "4")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        R.gcd(6, nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "lcm rejects invalid first arguments"
    import math_rational to R
    set fractional_caught to no
    try
        R.lcm(4.5, 6)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        R.lcm("4", 6)
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        R.lcm(nothing, 6)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "lcm rejects invalid second arguments"
    import math_rational to R
    set text_caught to no
    try
        R.lcm(6, "4")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        R.lcm(6, nothing)
    catch problem
        set nothing_caught to yes
    end
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "rational_reduce rejects an empty list"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_reduce rejects a short record missing the denominator"
    import math_rational to R
    set caught to no
    try
        R.rational_reduce({num: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "rational_sub handles zero one and negative denominators"
    import math_rational to R
    set zero_case to R.rational_sub({numerator: 5, denominator: 9}, 0)
    expect zero_case.numerator to be 5
    expect zero_case.denominator to be 9
    set one_case to R.rational_sub({numerator: 3, denominator: 2}, 1)
    expect one_case.numerator to be 1
    expect one_case.denominator to be 2
    set equal_case to R.rational_sub({numerator: 3, denominator: 4}, {numerator: 6, denominator: 8})
    expect equal_case.numerator to be 0
    expect equal_case.denominator to be 1
    set negative_case to R.rational_sub({numerator: 1, denominator: 2}, {numerator: 1, denominator: -2})
    expect negative_case.numerator to be 1
    expect negative_case.denominator to be 1
end
test "rational_mul handles zero one and negative denominators"
    import math_rational to R
    set zero_case to R.rational_mul({numerator: 5, denominator: 9}, 0)
    expect zero_case.numerator to be 0
    expect zero_case.denominator to be 1
    set one_case to R.rational_mul({numerator: 5, denominator: 9}, 1)
    expect one_case.numerator to be 5
    expect one_case.denominator to be 9
    set negative_case to R.rational_mul({numerator: 1, denominator: -2}, {numerator: 3, denominator: 4})
    expect negative_case.numerator to be -3
    expect negative_case.denominator to be 8
    set zero_numerator_case to R.rational_mul({numerator: 0, denominator: 5}, {numerator: -3, denominator: 7})
    expect zero_numerator_case.numerator to be 0
    expect zero_numerator_case.denominator to be 1
end
test "rational_div handles a zero dividend one and negative denominators"
    import math_rational to R
    set zero_dividend to R.rational_div({numerator: 0, denominator: 5}, {numerator: -3, denominator: 7})
    expect zero_dividend.numerator to be 0
    expect zero_dividend.denominator to be 1
    set one_case to R.rational_div({numerator: 5, denominator: 9}, 1)
    expect one_case.numerator to be 5
    expect one_case.denominator to be 9
    set negative_case to R.rational_div({numerator: 1, denominator: 2}, {numerator: 1, denominator: -2})
    expect negative_case.numerator to be -1
    expect negative_case.denominator to be 1
    set negative_divisor to R.rational_div({numerator: 3, denominator: 4}, {numerator: -3, denominator: 4})
    expect negative_divisor.numerator to be -1
    expect negative_divisor.denominator to be 1
end
test "rational_compare handles zero one and negative denominators"
    import math_rational to R
    expect R.rational_compare(0, 0) to be 0
    expect R.rational_compare(0, 1) to be -1
    expect R.rational_compare(0, -1) to be 1
    expect R.rational_compare(1, {numerator: 1, denominator: 1}) to be 0
    expect R.rational_compare({numerator: 2, denominator: 2}, 1) to be 0
    expect R.rational_compare({numerator: 1, denominator: -2}, {numerator: -1, denominator: 2}) to be 0
    expect R.rational_compare({numerator: -1, denominator: -2}, {numerator: 1, denominator: 2}) to be 0
end
test "rational_to_number handles negative and zero values"
    import math_rational to R
    expect R.rational_to_number({numerator: -3, denominator: 4}) to be -0.75
    expect R.rational_to_number(0) to be 0
    expect R.rational_to_number({numerator: 0, denominator: -9}) to be 0
end
test "rational_negate handles negative denominators and double negation"
    import math_rational to R
    set negative_both to R.rational_negate({numerator: -3, denominator: -5})
    expect negative_both.numerator to be -3
    expect negative_both.denominator to be 5
    set negative_denominator to R.rational_negate({numerator: 3, denominator: -5})
    expect negative_denominator.numerator to be 3
    expect negative_denominator.denominator to be 5
    set negative_numerator to R.rational_negate({numerator: -3, denominator: 5})
    expect negative_numerator.numerator to be 3
    expect negative_numerator.denominator to be 5
    set twice to R.rational_negate(R.rational_negate({numerator: 3, denominator: 5}))
    expect twice.numerator to be 3
    expect twice.denominator to be 5
end
test "rational_equal rejects malformed operands"
    import math_rational to R
    set invalid_operand to no
    try
        R.rational_equal({numerator: 1, denominator: 2}, nothing)
    catch problem
        set invalid_operand to yes
    end
    set text_operand to no
    try
        R.rational_equal("1/2", {numerator: 1, denominator: 2})
    catch problem
        set text_operand to yes
    end
    set zero_denominator to no
    try
        R.rational_equal([1, 0], {numerator: 1, denominator: 2})
    catch problem
        set zero_denominator to yes
    end
    expect invalid_operand to be yes
    expect text_operand to be yes
    expect zero_denominator to be yes
end
test "arithmetic at the safe integer ceiling stays exact"
    import math_rational to R
    set reduced to R.new(9007199254740991, 9007199254740991)
    expect reduced.numerator to be 1
    expect reduced.denominator to be 1
    set sum to R.rational_add([1, 9007199254740991], [1, 9007199254740991])
    expect sum.numerator to be 2
    expect sum.denominator to be 9007199254740991
    set product to R.rational_mul([9007199254740991, 1], [1, 9007199254740991])
    expect product.numerator to be 1
    expect product.denominator to be 1
    set difference to R.rational_sub([9007199254740991, 1], [0, 1])
    expect difference.numerator to be 9007199254740991
    expect difference.denominator to be 1
end
test "rational_equal and rational_compare handle equal fractions with large parts"
    import math_rational to R
    expect R.rational_equal([100000007, 100000009], [100000007, 100000009]) to be yes
    expect R.rational_equal([100000007, 100000009], [200000014, 200000018]) to be yes
    expect R.rational_equal([100000007, 100000009], [100000009, 100000007]) to be no
    expect R.rational_compare([100000007, 100000009], [100000007, 100000009]) to be 0
    expect R.rational_compare([200000014, 200000018], [100000007, 100000009]) to be 0
end
test "rational_add and rational_sub keep representable results with large intermediates"
    import math_rational to R
    set sum to R.rational_add([9007199254740991, 3], [-6004799503160661, 2])
    expect sum.numerator to be -1
    expect sum.denominator to be 6
    set difference to R.rational_sub([9007199254740991, 3], [6004799503160661, 2])
    expect difference.numerator to be -1
    expect difference.denominator to be 6
end
test "rational_add reduces a large intermediate that shares a denominator factor"
    import math_rational to R
    set value to R.rational_add([9007199254740991, 2], [9007199254740991, 2])
    expect value.numerator to be 9007199254740991
    expect value.denominator to be 1
end
test "rational_add still fails when the reduced numerator exceeds the safe range"
    import math_rational to R
    set caught to no
    try
        R.rational_add([9007199254740991, 3], [9007199254740991, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "gcd and lcm handle the safe integer boundary with signs and zero"
    import math_rational to R
    expect R.gcd(-9007199254740991, 9007199254740991) to be 9007199254740991
    expect R.gcd(9007199254740991, -9007199254740991) to be 9007199254740991
    expect R.lcm(-9007199254740991, 0) to be 0
    expect R.lcm(0, -9007199254740991) to be 0
    expect R.lcm(-9007199254740991, -9007199254740991) to be 9007199254740991
end
test "rational_reduce treats an explicit nothing denominator as the single-argument form"
    import math_rational to R
    set value to R.rational_reduce([6, 8], nothing)
    expect value.numerator to be 3
    expect value.denominator to be 4
    set whole to R.rational_reduce(7, nothing)
    expect whole.numerator to be 7
    expect whole.denominator to be 1
end
test "the required functions are callable together"
    import math_rational to R
    set common to R.gcd(12, 18)
    set multiple to R.lcm(12, 18)
    set sum to R.rational_add([1, common], [1, multiple])
    set reduced to R.rational_reduce(sum)
    expect reduced.numerator to be 7
    expect reduced.denominator to be 36
    expect R.rational_compare(reduced, [7, 36]) to be 0
end
test "binary arithmetic rejects an empty list operand"
    import math_rational to R
    set add_caught to no
    try
        R.rational_add([], 1)
    catch problem
        set add_caught to yes
    end
    set sub_caught to no
    try
        R.rational_sub([], 1)
    catch problem
        set sub_caught to yes
    end
    set mul_caught to no
    try
        R.rational_mul([], 1)
    catch problem
        set mul_caught to yes
    end
    set div_caught to no
    try
        R.rational_div([], 1)
    catch problem
        set div_caught to yes
    end
    set compare_caught to no
    try
        R.rational_compare([], 1)
    catch problem
        set compare_caught to yes
    end
    set equal_caught to no
    try
        R.rational_equal([], 1)
    catch problem
        set equal_caught to yes
    end
    expect add_caught to be yes
    expect sub_caught to be yes
    expect mul_caught to be yes
    expect div_caught to be yes
    expect compare_caught to be yes
    expect equal_caught to be yes
end
test "rational_to_number rejects nothing text and records without fields"
    import math_rational to R
    set nothing_caught to no
    try
        R.rational_to_number(nothing)
    catch problem
        set nothing_caught to yes
    end
    set text_caught to no
    try
        R.rational_to_number("1/2")
    catch problem
        set text_caught to yes
    end
    set record_caught to no
    try
        R.rational_to_number({})
    catch problem
        set record_caught to yes
    end
    expect nothing_caught to be yes
    expect text_caught to be yes
    expect record_caught to be yes
end
test "rational_is_integer rejects nothing text and records without fields"
    import math_rational to R
    set nothing_caught to no
    try
        R.rational_is_integer(nothing)
    catch problem
        set nothing_caught to yes
    end
    set text_caught to no
    try
        R.rational_is_integer("1/2")
    catch problem
        set text_caught to yes
    end
    set record_caught to no
    try
        R.rational_is_integer({})
    catch problem
        set record_caught to yes
    end
    expect nothing_caught to be yes
    expect text_caught to be yes
    expect record_caught to be yes
end
test "rational_negate rejects nothing text and records without fields"
    import math_rational to R
    set nothing_caught to no
    try
        R.rational_negate(nothing)
    catch problem
        set nothing_caught to yes
    end
    set text_caught to no
    try
        R.rational_negate("1/2")
    catch problem
        set text_caught to yes
    end
    set record_caught to no
    try
        R.rational_negate({})
    catch problem
        set record_caught to yes
    end
    expect nothing_caught to be yes
    expect text_caught to be yes
    expect record_caught to be yes
end
test "rational_numerator rejects nothing text and records without fields"
    import math_rational to R
    set nothing_caught to no
    try
        R.rational_numerator(nothing)
    catch problem
        set nothing_caught to yes
    end
    set text_caught to no
    try
        R.rational_numerator("1/2")
    catch problem
        set text_caught to yes
    end
    set record_caught to no
    try
        R.rational_numerator({})
    catch problem
        set record_caught to yes
    end
    expect nothing_caught to be yes
    expect text_caught to be yes
    expect record_caught to be yes
end
test "rational_denominator rejects nothing text and records without fields"
    import math_rational to R
    set nothing_caught to no
    try
        R.rational_denominator(nothing)
    catch problem
        set nothing_caught to yes
    end
    set text_caught to no
    try
        R.rational_denominator("1/2")
    catch problem
        set text_caught to yes
    end
    set record_caught to no
    try
        R.rational_denominator({})
    catch problem
        set record_caught to yes
    end
    expect nothing_caught to be yes
    expect text_caught to be yes
    expect record_caught to be yes
end
test "gcd rejects values outside the safe integer range"
    import math_rational to R
    set high_first_caught to no
    try
        R.gcd(9007199254740992, 1)
    catch problem
        set high_first_caught to yes
    end
    set high_second_caught to no
    try
        R.gcd(1, 9007199254740992)
    catch problem
        set high_second_caught to yes
    end
    set low_first_caught to no
    try
        R.gcd(-9007199254740992, 1)
    catch problem
        set low_first_caught to yes
    end
    set low_second_caught to no
    try
        R.gcd(1, -9007199254740992)
    catch problem
        set low_second_caught to yes
    end
    expect high_first_caught to be yes
    expect high_second_caught to be yes
    expect low_first_caught to be yes
    expect low_second_caught to be yes
end
test "lcm rejects values outside the safe integer range"
    import math_rational to R
    set high_first_caught to no
    try
        R.lcm(9007199254740992, 1)
    catch problem
        set high_first_caught to yes
    end
    set high_second_caught to no
    try
        R.lcm(1, 9007199254740992)
    catch problem
        set high_second_caught to yes
    end
    set low_first_caught to no
    try
        R.lcm(-9007199254740992, 1)
    catch problem
        set low_first_caught to yes
    end
    set low_second_caught to no
    try
        R.lcm(1, -9007199254740992)
    catch problem
        set low_second_caught to yes
    end
    expect high_first_caught to be yes
    expect high_second_caught to be yes
    expect low_first_caught to be yes
    expect low_second_caught to be yes
end
