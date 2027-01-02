test "gcd returns the greatest common divisor"
    import math_num_integer to N
    expect N.gcd(48, 18) to be 6
    expect N.gcd(270, 192) to be 6
    expect N.gcd(1071, 462) to be 21
    expect N.gcd(100, 75) to be 25
    expect N.gcd(17, 13) to be 1
    expect N.gcd(1, 1) to be 1
    expect N.gcd(240, 46) to be 2
end
test "gcd is symmetric"
    import math_num_integer to N
    expect N.gcd(18, 48) to be N.gcd(48, 18)
    expect N.gcd(13, 17) to be N.gcd(17, 13)
    expect N.gcd(84, 30) to be N.gcd(30, 84)
    expect N.gcd(7919, 104729) to be N.gcd(104729, 7919)
end
test "gcd handles zero and one"
    import math_num_integer to N
    expect N.gcd(0, 0) to be 0
    expect N.gcd(0, 5) to be 5
    expect N.gcd(5, 0) to be 5
    expect N.gcd(0, -5) to be 5
    expect N.gcd(-5, 0) to be 5
    expect N.gcd(1, 0) to be 1
    expect N.gcd(0, 1) to be 1
    expect N.gcd(1, 1) to be 1
end
test "gcd ignores signs"
    import math_num_integer to N
    expect N.gcd(-12, 18) to be 6
    expect N.gcd(12, -18) to be 6
    expect N.gcd(-12, -18) to be 6
    expect N.gcd(-7, -13) to be 1
    expect N.gcd(-9007199254740991, 9007199254740991) to be 9007199254740991
end
test "gcd of coprime values is one"
    import math_num_integer to N
    expect N.gcd(35, 64) to be 1
    expect N.gcd(101, 103) to be 1
    expect N.gcd(7919, 104729) to be 1
    expect N.gcd(9007199254740991, 9007199254740990) to be 1
end
test "gcd divides both inputs"
    import math_num_integer to N
    set divisor to N.gcd(462, 1071)
    expect 462 % divisor to be 0
    expect 1071 % divisor to be 0
    set large_divisor to N.gcd(9007199254740991, 9007199254740991)
    expect 9007199254740991 % large_divisor to be 0
end
test "gcd handles the safe integer boundary"
    import math_num_integer to N
    expect N.gcd(9007199254740991, 9007199254740991) to be 9007199254740991
    expect N.gcd(9007199254740991, 0) to be 9007199254740991
    expect N.gcd(0, 9007199254740991) to be 9007199254740991
    expect N.gcd(-9007199254740991, 0) to be 9007199254740991
end
test "gcd rejects a fractional first argument"
    import math_num_integer to N
    set caught to no
    try
        N.gcd(4.5, 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "gcd rejects a fractional second argument"
    import math_num_integer to N
    set caught to no
    try
        N.gcd(6, 4.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "gcd rejects text and nothing arguments"
    import math_num_integer to N
    set text_first to no
    try
        N.gcd("4", 6)
    catch problem
        set text_first to yes
    end
    set text_second to no
    try
        N.gcd(6, "4")
    catch problem
        set text_second to yes
    end
    set nothing_first to no
    try
        N.gcd(nothing, 6)
    catch problem
        set nothing_first to yes
    end
    set nothing_second to no
    try
        N.gcd(6, nothing)
    catch problem
        set nothing_second to yes
    end
    expect text_first to be yes
    expect text_second to be yes
    expect nothing_first to be yes
    expect nothing_second to be yes
end
test "gcd rejects values outside the safe integer range"
    import math_num_integer to N
    set high_first to no
    try
        N.gcd(9007199254740992, 1)
    catch problem
        set high_first to yes
    end
    set high_second to no
    try
        N.gcd(1, 9007199254740992)
    catch problem
        set high_second to yes
    end
    set low_first to no
    try
        N.gcd(-9007199254740992, 1)
    catch problem
        set low_first to yes
    end
    set low_second to no
    try
        N.gcd(1, -9007199254740992)
    catch problem
        set low_second to yes
    end
    expect high_first to be yes
    expect high_second to be yes
    expect low_first to be yes
    expect low_second to be yes
end
test "lcm returns the least common multiple"
    import math_num_integer to N
    expect N.lcm(4, 6) to be 12
    expect N.lcm(21, 6) to be 42
    expect N.lcm(13, 17) to be 221
    expect N.lcm(1, 1) to be 1
    expect N.lcm(240, 46) to be 5520
end
test "lcm is symmetric"
    import math_num_integer to N
    expect N.lcm(4, 6) to be N.lcm(6, 4)
    expect N.lcm(21, 6) to be N.lcm(6, 21)
    expect N.lcm(13, 17) to be N.lcm(17, 13)
end
test "lcm handles zero"
    import math_num_integer to N
    expect N.lcm(0, 5) to be 0
    expect N.lcm(5, 0) to be 0
    expect N.lcm(0, 0) to be 0
    expect N.lcm(0, -5) to be 0
end
test "lcm ignores signs"
    import math_num_integer to N
    expect N.lcm(-4, 6) to be 12
    expect N.lcm(4, -6) to be 12
    expect N.lcm(-4, -6) to be 12
end
test "lcm and gcd satisfy the product identity"
    import math_num_integer to N
    set a to 84
    set b to 30
    expect N.gcd(a, b) * N.lcm(a, b) to be 84 * 30
    set c to 1071
    set d to 462
    expect N.gcd(c, d) * N.lcm(c, d) to be 1071 * 462
end
test "lcm handles the safe integer boundary"
    import math_num_integer to N
    expect N.lcm(1, 9007199254740991) to be 9007199254740991
    expect N.lcm(9007199254740991, 1) to be 9007199254740991
    expect N.lcm(9007199254740991, 9007199254740991) to be 9007199254740991
    expect N.lcm(-9007199254740991, 9007199254740991) to be 9007199254740991
    expect N.lcm(-9007199254740991, 0) to be 0
end
test "lcm rejects a result beyond the safe integer range"
    import math_num_integer to N
    set caught to no
    try
        N.lcm(9007199254740991, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set consecutive to no
    try
        N.lcm(9007199254740991, 9007199254740990)
    catch problem
        set consecutive to yes
    end
    expect consecutive to be yes
end
test "lcm rejects a fractional first argument"
    import math_num_integer to N
    set caught to no
    try
        N.lcm(4.5, 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "lcm rejects a fractional second argument"
    import math_num_integer to N
    set caught to no
    try
        N.lcm(4, 6.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "lcm rejects text and nothing arguments"
    import math_num_integer to N
    set text_first to no
    try
        N.lcm("4", 6)
    catch problem
        set text_first to yes
    end
    set text_second to no
    try
        N.lcm(6, "4")
    catch problem
        set text_second to yes
    end
    set nothing_first to no
    try
        N.lcm(nothing, 6)
    catch problem
        set nothing_first to yes
    end
    set nothing_second to no
    try
        N.lcm(6, nothing)
    catch problem
        set nothing_second to yes
    end
    expect text_first to be yes
    expect text_second to be yes
    expect nothing_first to be yes
    expect nothing_second to be yes
end
test "lcm rejects values outside the safe integer range"
    import math_num_integer to N
    set high_first to no
    try
        N.lcm(9007199254740992, 1)
    catch problem
        set high_first to yes
    end
    set high_second to no
    try
        N.lcm(1, 9007199254740992)
    catch problem
        set high_second to yes
    end
    set low_first to no
    try
        N.lcm(-9007199254740992, 1)
    catch problem
        set low_first to yes
    end
    set low_second to no
    try
        N.lcm(1, -9007199254740992)
    catch problem
        set low_second to yes
    end
    expect high_first to be yes
    expect high_second to be yes
    expect low_first to be yes
    expect low_second to be yes
end
test "extended_gcd returns known Bezout coefficients"
    import math_num_integer to N
    set result to N.extended_gcd(240, 46)
    expect result.gcd to be 2
    expect result.x to be -9
    expect result.y to be 47
    expect result.x * 240 + result.y * 46 to be result.gcd
    set simple to N.extended_gcd(10, 4)
    expect simple.gcd to be 2
    expect simple.x to be 1
    expect simple.y to be -2
    set coprime to N.extended_gcd(8, 9)
    expect coprime.gcd to be 1
    expect coprime.x to be -1
    expect coprime.y to be 1
end
test "extended_gcd satisfies the Bezout identity"
    import math_num_integer to N
    set cases to [[1071, 462], [84, 30], [17, 13], [100, 75], [3, 11], [17, 3120]]
    for each pair in cases
        set result to N.extended_gcd(pair[0], pair[1])
        expect result.gcd to be N.gcd(pair[0], pair[1])
        expect result.x * pair[0] + result.y * pair[1] to be result.gcd
    end
end
test "extended_gcd handles zero inputs"
    import math_num_integer to N
    set left to N.extended_gcd(0, 5)
    expect left.gcd to be 5
    expect left.x to be 0
    expect left.y to be 1
    expect left.x * 0 + left.y * 5 to be left.gcd
    set right to N.extended_gcd(5, 0)
    expect right.gcd to be 5
    expect right.x to be 1
    expect right.y to be 0
    expect right.x * 5 + right.y * 0 to be right.gcd
    set both to N.extended_gcd(0, 0)
    expect both.gcd to be 0
    expect both.x * 0 + both.y * 0 to be both.gcd
end
test "extended_gcd handles negative inputs"
    import math_num_integer to N
    set left to N.extended_gcd(-240, 46)
    expect left.gcd to be 2
    expect left.x * -240 + left.y * 46 to be left.gcd
    set right to N.extended_gcd(240, -46)
    expect right.gcd to be 2
    expect right.x * 240 + right.y * -46 to be right.gcd
    set both to N.extended_gcd(-240, -46)
    expect both.gcd to be 2
    expect both.x * -240 + both.y * -46 to be both.gcd
end
test "extended_gcd handles large safe coefficients exactly"
    import math_num_integer to N
    set result to N.extended_gcd(9007199254740991, 9007199254740990)
    expect result.gcd to be 1
    expect result.x to be 1
    expect result.y to be -1
    set wide to N.extended_gcd(9007199254740991, 7)
    expect wide.gcd to be 1
    set left to decimal.from_number(wide.x) * decimal.from_number(9007199254740991)
    set right to decimal.from_number(wide.y) * decimal.from_number(7)
    expect decimal.to_text(left + right) to be "1"
end
test "extended_gcd handles the safe integer maximum"
    import math_num_integer to N
    set result to N.extended_gcd(9007199254740991, 9007199254740991)
    expect result.gcd to be 9007199254740991
    expect result.x * 9007199254740991 + result.y * 9007199254740991 to be result.gcd
    set zero_case to N.extended_gcd(0, 9007199254740991)
    expect zero_case.gcd to be 9007199254740991
    expect zero_case.x to be 0
    expect zero_case.y to be 1
end
test "extended_gcd rejects a fractional first argument"
    import math_num_integer to N
    set caught to no
    try
        N.extended_gcd(4.5, 6)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "extended_gcd rejects a fractional second argument"
    import math_num_integer to N
    set caught to no
    try
        N.extended_gcd(6, 4.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "extended_gcd rejects text and nothing arguments"
    import math_num_integer to N
    set text_caught to no
    try
        N.extended_gcd("6", 4)
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        N.extended_gcd(6, nothing)
    catch problem
        set nothing_caught to yes
    end
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "extended_gcd rejects values outside the safe integer range"
    import math_num_integer to N
    set high_first to no
    try
        N.extended_gcd(9007199254740992, 1)
    catch problem
        set high_first to yes
    end
    set high_second to no
    try
        N.extended_gcd(1, 9007199254740992)
    catch problem
        set high_second to yes
    end
    set low_first to no
    try
        N.extended_gcd(-9007199254740992, 1)
    catch problem
        set low_first to yes
    end
    set low_second to no
    try
        N.extended_gcd(1, -9007199254740992)
    catch problem
        set low_second to yes
    end
    expect high_first to be yes
    expect high_second to be yes
    expect low_first to be yes
    expect low_second to be yes
end
test "mod_inverse returns canonical inverses"
    import math_num_integer to N
    expect N.mod_inverse(3, 11) to be 4
    expect N.mod_inverse(10, 17) to be 12
    expect N.mod_inverse(17, 3120) to be 2753
    expect N.mod_inverse(1, 13) to be 1
    expect N.mod_inverse(12, 13) to be 12
end
test "mod_inverse normalises negative values"
    import math_num_integer to N
    expect N.mod_inverse(-3, 11) to be 7
    expect N.mod_inverse(-1, 11) to be 10
    expect N.mod_inverse(-10, 17) to be 5
end
test "mod_inverse handles a modulus of one"
    import math_num_integer to N
    expect N.mod_inverse(0, 1) to be 0
    expect N.mod_inverse(5, 1) to be 0
    expect N.mod_inverse(-5, 1) to be 0
end
test "mod_inverse accepts a negative modulus and normalises it"
    import math_num_integer to N
    expect N.mod_inverse(3, -11) to be 4
    expect N.mod_inverse(-3, -11) to be 7
end
test "mod_inverse handles large safe values"
    import math_num_integer to N
    expect N.mod_inverse(2, 9007199254740991) to be 4503599627370496
    expect N.mod_inverse(123456789, 1000000007) to be 18633540
end
test "mod_inverse results satisfy the modular identity"
    import math_num_integer to N
    set cases to [[3, 11], [10, 17], [123, 1009], [17, 3120], [999, 1000]]
    for each pair in cases
        set inverse to N.mod_inverse(pair[0], pair[1])
        expect inverse >= 0 to be yes
        expect inverse < pair[1] to be yes
        expect pair[0] * inverse % pair[1] to be 1
    end
end
test "mod_inverse rejects a non-coprime value"
    import math_num_integer to N
    set caught to no
    try
        N.mod_inverse(6, 9)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set zero_value to no
    try
        N.mod_inverse(0, 5)
    catch problem
        set zero_value to yes
    end
    expect zero_value to be yes
    set equal_case to no
    try
        N.mod_inverse(11, 11)
    catch problem
        set equal_case to yes
    end
    expect equal_case to be yes
end
test "mod_inverse rejects a zero modulus"
    import math_num_integer to N
    set caught to no
    try
        N.mod_inverse(3, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "mod_inverse rejects fractional text and nothing arguments"
    import math_num_integer to N
    set fraction_value to no
    try
        N.mod_inverse(3.5, 11)
    catch problem
        set fraction_value to yes
    end
    set fraction_modulus to no
    try
        N.mod_inverse(3, 11.5)
    catch problem
        set fraction_modulus to yes
    end
    set text_value to no
    try
        N.mod_inverse("3", 11)
    catch problem
        set text_value to yes
    end
    set text_modulus to no
    try
        N.mod_inverse(3, "11")
    catch problem
        set text_modulus to yes
    end
    set nothing_value to no
    try
        N.mod_inverse(nothing, 11)
    catch problem
        set nothing_value to yes
    end
    set nothing_modulus to no
    try
        N.mod_inverse(3, nothing)
    catch problem
        set nothing_modulus to yes
    end
    expect fraction_value to be yes
    expect fraction_modulus to be yes
    expect text_value to be yes
    expect text_modulus to be yes
    expect nothing_value to be yes
    expect nothing_modulus to be yes
end
test "mod_inverse rejects values outside the safe integer range"
    import math_num_integer to N
    set high_value to no
    try
        N.mod_inverse(9007199254740992, 11)
    catch problem
        set high_value to yes
    end
    set high_modulus to no
    try
        N.mod_inverse(3, 9007199254740992)
    catch problem
        set high_modulus to yes
    end
    set low_value to no
    try
        N.mod_inverse(-9007199254740992, 11)
    catch problem
        set low_value to yes
    end
    set low_modulus to no
    try
        N.mod_inverse(3, -9007199254740992)
    catch problem
        set low_modulus to yes
    end
    expect high_value to be yes
    expect high_modulus to be yes
    expect low_value to be yes
    expect low_modulus to be yes
end
test "gcd_lcm returns both values"
    import math_num_integer to N
    set result to N.gcd_lcm(84, 30)
    expect result.gcd to be 6
    expect result.lcm to be 420
    set zero_case to N.gcd_lcm(0, 9)
    expect zero_case.gcd to be 9
    expect zero_case.lcm to be 0
end
test "is_coprime reports the gcd relationship"
    import math_num_integer to N
    expect N.is_coprime(8, 9) to be yes
    expect N.is_coprime(17, 3120) to be yes
    expect N.is_coprime(6, 9) to be no
    expect N.is_coprime(0, 0) to be no
    expect N.is_coprime(0, 1) to be yes
end
test "the required functions work together"
    import math_num_integer to N
    set common to N.gcd(252, 105)
    set multiple to N.lcm(252, 105)
    expect common to be 21
    expect multiple to be 1260
    set result to N.extended_gcd(common, multiple)
    expect result.gcd to be common
    expect result.x * common + result.y * multiple to be common
    set inverse to N.mod_inverse(common, 11)
    expect common * inverse % 11 to be 1
end
