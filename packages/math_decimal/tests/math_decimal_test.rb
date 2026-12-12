// Tests for the math_decimal package.
test "parse_decimal reads whole and fractional text"
    import math_decimal to D
    set whole to D.parse_decimal("42")
    expect whole.coefficient to be 42
    expect whole.units to be 42
    expect whole.mantissa to be 42
    expect whole.scale to be 0
    expect whole.text to be "42"
    expect whole.fixed to be "42"
    expect whole.sign to be 1
    set value to D.parse_decimal("123.45")
    expect value.coefficient to be 12345
    expect value.scale to be 2
    expect value.text to be "123.45"
    expect value.fixed to be "123.45"
    expect value.sign to be 1
    expect D.parse_decimal("0").sign to be 0
    expect D.parse_decimal("0.00").fixed to be "0.00"
end
test "parse_decimal accepts signs leading zeros and incomplete parts"
    import math_decimal to D
    expect D.parse_decimal("+42").text to be "42"
    expect D.parse_decimal("-42").text to be "-42"
    expect D.parse_decimal("00123.4500").coefficient to be 1234500
    expect D.parse_decimal("00123.4500").scale to be 4
    expect D.parse_decimal("00123.4500").text to be "123.45"
    expect D.parse_decimal("00123.4500").fixed to be "123.4500"
    expect D.parse_decimal(".5").text to be "0.5"
    expect D.parse_decimal(".5").fixed to be "0.5"
    expect D.parse_decimal("-.5").text to be "-0.5"
    expect D.parse_decimal("+.5").text to be "0.5"
    expect D.parse_decimal("5.").text to be "5"
    expect D.parse_decimal("5.").scale to be 0
    expect D.parse_decimal("-0.0050").coefficient to be -50
    expect D.parse_decimal("-0.0050").scale to be 4
    expect D.parse_decimal("-0.0050").text to be "-0.005"
    expect D.parse_decimal("-0.0050").fixed to be "-0.0050"
end
test "parse_decimal trims surrounding whitespace"
    import math_decimal to D
    expect D.parse_decimal("  7.25  ").text to be "7.25"
    expect D.parse_decimal("\t-1.5\n").text to be "-1.5"
    expect D.parse_decimal(" 000 ").text to be "0"
end
test "parse_decimal normalises signed zero"
    import math_decimal to D
    set negative_zero to D.parse_decimal("-0")
    expect negative_zero.coefficient to be 0
    expect negative_zero.sign to be 0
    expect negative_zero.text to be "0"
    set scaled_zero to D.parse_decimal("-0.000")
    expect scaled_zero.coefficient to be 0
    expect scaled_zero.scale to be 3
    expect scaled_zero.text to be "0"
    expect scaled_zero.fixed to be "0.000"
    expect scaled_zero.sign to be 0
end
test "parse_decimal accepts numbers decimals and records"
    import math_decimal to D
    expect D.parse_decimal(12.5).text to be "12.5"
    expect D.parse_decimal(12.5).scale to be 1
    expect D.parse_decimal(-0.25).text to be "-0.25"
    expect D.parse_decimal(decimal.from_text("1.25")).text to be "1.25"
    expect D.parse_decimal(decimal.from_text("1.25")).scale to be 2
    expect D.parse_decimal({coefficient: 12345, scale: 2}).text to be "123.45"
    expect D.parse_decimal({units: 5, scale: 1}).text to be "0.5"
    expect D.parse_decimal({mantissa: -50, scale: 2}).text to be "-0.5"
    expect D.parse_decimal({value: decimal.from_text("1.25")}).text to be "1.25"
    expect D.parse_decimal({text: "1.20"}).fixed to be "1.20"
    expect D.parse_decimal({fixed: "1.20"}).scale to be 2
end
test "parse_decimal preserves the scale of an existing record"
    import math_decimal to D
    set first to D.parse_decimal("1.20")
    set second to D.parse_decimal(first)
    expect second.coefficient to be 120
    expect second.scale to be 2
    expect second.text to be "1.2"
    expect second.fixed to be "1.20"
    set third to D.parse_decimal({value: decimal.from_text("2.5"), scale: 3})
    expect third.coefficient to be 2500
    expect third.scale to be 3
    expect third.fixed to be "2.500"
end
test "parse_decimal returns nothing for malformed text"
    import math_decimal to D
    expect D.parse_decimal("") to be nothing
    expect D.parse_decimal("   ") to be nothing
    expect D.parse_decimal("+") to be nothing
    expect D.parse_decimal("-") to be nothing
    expect D.parse_decimal(".") to be nothing
    expect D.parse_decimal("+.") to be nothing
    expect D.parse_decimal("-.") to be nothing
    expect D.parse_decimal("--1") to be nothing
    expect D.parse_decimal("1.2.3") to be nothing
    expect D.parse_decimal("1e3") to be nothing
    expect D.parse_decimal("1E3") to be nothing
    expect D.parse_decimal("abc") to be nothing
    expect D.parse_decimal("1,000") to be nothing
    expect D.parse_decimal("0x10") to be nothing
    expect D.parse_decimal("1 2") to be nothing
    expect D.parse_decimal("1.-2") to be nothing
    expect D.parse_decimal("NaN") to be nothing
    expect D.parse_decimal("Infinity") to be nothing
end
test "parse_decimal returns nothing for unsupported values"
    import math_decimal to D
    expect D.parse_decimal(nothing) to be nothing
    expect D.parse_decimal([]) to be nothing
    expect D.parse_decimal([1, 2]) to be nothing
    expect D.parse_decimal({}) to be nothing
    expect D.parse_decimal({coefficient: 1.5, scale: 2}) to be nothing
    expect D.parse_decimal({coefficient: "1.5", scale: 2}) to be nothing
    expect D.parse_decimal({coefficient: 15, scale: -1}) to be nothing
    expect D.parse_decimal({coefficient: 15, scale: 1.5}) to be nothing
    expect D.parse_decimal({coefficient: 15, scale: "1"}) to be nothing
    expect D.parse_decimal({value: 1.5}) to be nothing
end
test "parse_decimal keeps very large and very small values exact"
    import math_decimal to D
    set large to D.parse_decimal("12345678901234567890.1234")
    expect large.coefficient to be decimal.from_text("123456789012345678901234")
    expect large.scale to be 4
    expect large.text to be "12345678901234567890.1234"
    set small to D.parse_decimal("0.000000000000000001")
    expect small.coefficient to be 1
    expect small.scale to be 18
    expect small.text to be "0.000000000000000001"
end
test "add_decimal adds values with matching scales"
    import math_decimal to D
    set sum to D.add_decimal("1.25", "2.75")
    expect sum.coefficient to be 400
    expect sum.scale to be 2
    expect sum.text to be "4"
    expect sum.fixed to be "4.00"
    expect D.add_decimal("0", "0").text to be "0"
end
test "add_decimal aligns differing scales"
    import math_decimal to D
    set sum to D.add_decimal("1.2", "3.45")
    expect sum.coefficient to be 465
    expect sum.scale to be 2
    expect sum.text to be "4.65"
    expect sum.fixed to be "4.65"
    set padded to D.add_decimal("1.20", "2.3")
    expect padded.coefficient to be 350
    expect padded.scale to be 2
    expect padded.text to be "3.5"
    expect padded.fixed to be "3.50"
    expect D.add_decimal("1", "2.5").text to be "3.5"
end
test "add_decimal avoids binary floating point drift"
    import math_decimal to D
    expect D.add_decimal("0.1", "0.2").text to be "0.3"
    expect D.add_decimal("0.1", "0.2").coefficient to be 3
    expect D.add_decimal("0.10", "0.20").fixed to be "0.30"
    expect D.add_decimal("0.001", "0.002").text to be "0.003"
    expect D.add_decimal("0.1", "0.7").text to be "0.8"
end
test "add_decimal handles signs and cancellation"
    import math_decimal to D
    set negative to D.add_decimal("-1.5", "1.25")
    expect negative.coefficient to be -25
    expect negative.scale to be 2
    expect negative.text to be "-0.25"
    expect negative.sign to be -1
    set cancelled to D.add_decimal("1.20", "-1.20")
    expect cancelled.coefficient to be 0
    expect cancelled.text to be "0"
    expect cancelled.fixed to be "0.00"
    expect cancelled.sign to be 0
    expect D.add_decimal("-2.5", "-3.5").text to be "-6"
end
test "add_decimal is commutative and associative"
    import math_decimal to D
    set left to D.add_decimal("1.25", "2.5")
    set right to D.add_decimal("2.5", "1.25")
    expect left.text to be right.text
    expect left.coefficient to be right.coefficient
    set first to D.add_decimal(D.add_decimal("1.1", "2.2"), "3.3")
    set second to D.add_decimal("1.1", D.add_decimal("2.2", "3.3"))
    expect first.text to be second.text
end
test "add_decimal stays exact beyond the safe integer range"
    import math_decimal to D
    set sum to D.add_decimal("99999999999999999999.99", "0.01")
    expect sum.text to be "100000000000000000000"
    expect sum.fixed to be "100000000000000000000.00"
    set large to D.add_decimal("12345678901234567890.12", "0.88")
    expect large.text to be "12345678901234567891"
    expect large.fixed to be "12345678901234567891.00"
end
test "add_decimal accepts numbers decimals and records"
    import math_decimal to D
    expect D.add_decimal(1, "2.5").text to be "3.5"
    expect D.add_decimal(decimal.from_text("1.25"), "2.5").text to be "3.75"
    expect D.add_decimal(D.parse_decimal("1.20"), D.parse_decimal("2.30")).fixed to be "3.50"
    expect D.add_decimal({coefficient: 125, scale: 2}, {units: 25, scale: 1}).text to be "3.75"
end
test "add_decimal rejects invalid operands"
    import math_decimal to D
    set first_bad to no
    try
        D.add_decimal("bad", "1")
    catch problem
        set first_bad to yes
    end
    set second_bad to no
    try
        D.add_decimal("1", nothing)
    catch problem
        set second_bad to yes
    end
    expect first_bad to be yes
    expect second_bad to be yes
end
test "sub_decimal subtracts and aligns scales"
    import math_decimal to D
    set difference to D.sub_decimal("5.50", "2.25")
    expect difference.coefficient to be 325
    expect difference.scale to be 2
    expect difference.text to be "3.25"
    expect D.sub_decimal("1.2", "3.45").text to be "-2.25"
    expect D.sub_decimal("1.20", "1.20").fixed to be "0.00"
    expect D.sub_decimal("0.1", "0.2").text to be "-0.1"
end
test "mul_decimal multiplies values and sums scales"
    import math_decimal to D
    set product to D.mul_decimal("1.5", "2")
    expect product.coefficient to be 30
    expect product.scale to be 1
    expect product.text to be "3"
    expect product.fixed to be "3.0"
    set padded to D.mul_decimal("1.20", "2.30")
    expect padded.coefficient to be 27600
    expect padded.scale to be 4
    expect padded.text to be "2.76"
    expect padded.fixed to be "2.7600"
    expect D.mul_decimal("0.1", "0.2").text to be "0.02"
    expect D.mul_decimal("123.45", "0.01").text to be "1.2345"
end
test "mul_decimal handles signs and zero"
    import math_decimal to D
    set negative to D.mul_decimal("-1.5", "2.5")
    expect negative.coefficient to be -375
    expect negative.scale to be 2
    expect negative.text to be "-3.75"
    expect negative.sign to be -1
    set double_negative to D.mul_decimal("-1.5", "-2.5")
    expect double_negative.text to be "3.75"
    set zero to D.mul_decimal("0", "5.5")
    expect zero.coefficient to be 0
    expect zero.scale to be 1
    expect zero.text to be "0"
    expect zero.fixed to be "0.0"
    expect zero.sign to be 0
end
test "mul_decimal is exact for large factors"
    import math_decimal to D
    set product to D.mul_decimal("999999999999.99", "999999999999.99")
    expect product.scale to be 4
    expect product.text to be "999999999999980000000000.0001"
    expect product.fixed to be "999999999999980000000000.0001"
    set big to D.mul_decimal("12345678901234567890", "10000000000000000000")
    expect big.text to be "123456789012345678900000000000000000000"
end
test "mul_decimal is commutative and distributes over addition"
    import math_decimal to D
    set left to D.mul_decimal("1.25", "2.4")
    set right to D.mul_decimal("2.4", "1.25")
    expect left.text to be right.text
    set distributed to D.add_decimal(D.mul_decimal("1.5", "2"), D.mul_decimal("1.5", "3"))
    set combined to D.mul_decimal("1.5", D.add_decimal("2", "3"))
    expect distributed.text to be combined.text
end
test "mul_decimal rejects invalid operands"
    import math_decimal to D
    set bad_text to no
    try
        D.mul_decimal("1.2", "x")
    catch problem
        set bad_text to yes
    end
    set bad_value to no
    try
        D.mul_decimal([], "1.2")
    catch problem
        set bad_value to yes
    end
    expect bad_text to be yes
    expect bad_value to be yes
end
test "format_decimal defaults to canonical text"
    import math_decimal to D
    expect D.format_decimal(D.parse_decimal("123.4500")) to be "123.45"
    expect D.format_decimal(D.parse_decimal("-0.0050")) to be "-0.005"
    expect D.format_decimal(D.parse_decimal("42")) to be "42"
    expect D.format_decimal(D.parse_decimal("0.00")) to be "0"
    expect D.format_decimal("1.20") to be "1.2"
    expect D.format_decimal(12.5) to be "12.5"
    expect D.format_decimal(decimal.from_text("1.25")) to be "1.25"
end
test "format_decimal pads to a requested number of places"
    import math_decimal to D
    expect D.format_decimal(D.parse_decimal("123.45"), 4) to be "123.4500"
    expect D.format_decimal(D.parse_decimal("123.45"), 2) to be "123.45"
    expect D.format_decimal(D.parse_decimal("1.2"), 3) to be "1.200"
    expect D.format_decimal(D.parse_decimal("42"), 2) to be "42.00"
    expect D.format_decimal(D.parse_decimal("0"), 3) to be "0.000"
    expect D.format_decimal("1.2", 3) to be "1.200"
    expect D.format_decimal(1.2, 3) to be "1.200"
end
test "format_decimal rounds half away from zero"
    import math_decimal to D
    expect D.format_decimal(D.parse_decimal("2.5"), 0) to be "3"
    expect D.format_decimal(D.parse_decimal("-2.5"), 0) to be "-3"
    expect D.format_decimal(D.parse_decimal("1.5"), 0) to be "2"
    expect D.format_decimal(D.parse_decimal("1.234"), 2) to be "1.23"
    expect D.format_decimal(D.parse_decimal("1.235"), 2) to be "1.24"
    expect D.format_decimal(D.parse_decimal("1.005"), 2) to be "1.01"
    expect D.format_decimal(D.parse_decimal("2.675"), 2) to be "2.68"
    expect D.format_decimal(D.parse_decimal("0.005"), 2) to be "0.01"
    expect D.format_decimal(D.parse_decimal("-0.005"), 2) to be "-0.01"
end
test "format_decimal normalises negative zero and carries"
    import math_decimal to D
    expect D.format_decimal(D.parse_decimal("0.004"), 2) to be "0.00"
    expect D.format_decimal(D.parse_decimal("-0.004"), 2) to be "0.00"
    expect D.format_decimal(D.parse_decimal("-0.0001"), 3) to be "0.000"
    expect D.format_decimal(D.parse_decimal("999.995"), 2) to be "1000.00"
    expect D.format_decimal(D.parse_decimal("-999.995"), 2) to be "-1000.00"
    expect D.format_decimal(D.parse_decimal("9.99"), 1) to be "10.0"
end
test "format_decimal keeps large values exact"
    import math_decimal to D
    set large to D.parse_decimal("12345678901234567890.1234")
    expect D.format_decimal(large) to be "12345678901234567890.1234"
    expect D.format_decimal(large, 2) to be "12345678901234567890.12"
    expect D.format_decimal(large, 6) to be "12345678901234567890.123400"
    expect D.format_decimal(D.parse_decimal("0.000000000000000001"), 18) to be "0.000000000000000001"
end
test "format_decimal pads maximum parsed values without rebuilding the coefficient"
    import math_decimal to D
    set maximum to D.parse_decimal("100000000000000000000000000000000000000")
    expect maximum.scale to be 0
    expect D.format_decimal(maximum, 2) to be "100000000000000000000000000000000000000.00"
    expect D.format_decimal(maximum, 18) to be "100000000000000000000000000000000000000.000000000000000000"
    set scaled to D.parse_decimal("100000000000000000000000000000000000.12")
    expect D.format_decimal(scaled, 4) to be "100000000000000000000000000000000000.1200"
end
test "format_decimal rejects invalid values and places"
    import math_decimal to D
    set bad_value to no
    try
        D.format_decimal("bad")
    catch problem
        set bad_value to yes
    end
    set negative_places to no
    try
        D.format_decimal("1.2", -1)
    catch problem
        set negative_places to yes
    end
    set fractional_places to no
    try
        D.format_decimal("1.2", 1.5)
    catch problem
        set fractional_places to yes
    end
    set text_places to no
    try
        D.format_decimal("1.2", "2")
    catch problem
        set text_places to yes
    end
    set nothing_value to no
    try
        D.format_decimal(nothing)
    catch problem
        set nothing_value to yes
    end
    expect bad_value to be yes
    expect negative_places to be yes
    expect fractional_places to be yes
    expect text_places to be yes
    expect nothing_value to be yes
end
test "div_decimal produces exact fixed-point quotients"
    import math_decimal to D
    expect D.format_decimal(D.div_decimal("1", "4"), 2) to be "0.25"
    expect D.format_decimal(D.div_decimal("10", "2"), 2) to be "5.00"
    expect D.format_decimal(D.div_decimal("-3", "4"), 3) to be "-0.750"
    expect D.format_decimal(D.div_decimal("1", "3"), 4) to be "0.3333"
    expect D.format_decimal(D.div_decimal("2", "3"), 4) to be "0.6667"
    expect D.format_decimal(D.div_decimal("1", "8", 5), 5) to be "0.12500"
    expect D.format_decimal(D.div_decimal("1", "8", 5)) to be "0.125"
end
test "div_decimal rounds without pre-rounding the quotient"
    import math_decimal to D
    expect D.div_decimal("6", "11", 17).fixed to be "0.54545454545454545"
    expect D.div_decimal("1", "22", 17).fixed to be "0.04545454545454545"
    expect D.div_decimal("8", "13", 17).fixed to be "0.61538461538461538"
    expect D.div_decimal("737527565.1005545978657", "-3797104.69068", 17).fixed to be "-194.23419293937754101"
end
test "div_decimal cancels common powers of ten"
    import math_decimal to D
    set large to "100000000000000000000000000000000000000"
    expect D.div_decimal(large, large, 2).fixed to be "1.00"
    expect D.div_decimal("100000000000000000000000000000000000006", "7", 0).fixed to be "14285714285714285714285714285714285715"
    expect D.div_decimal("100000000000000000000", "1000000000000000000", 3).fixed to be "100.000"
end
test "div_decimal rejects division by zero"
    import math_decimal to D
    set zero_text to no
    try
        D.div_decimal("1", "0")
    catch problem
        set zero_text to yes
    end
    set zero_record to no
    try
        D.div_decimal("1", D.parse_decimal("0.00"))
    catch problem
        set zero_record to yes
    end
    expect zero_text to be yes
    expect zero_record to be yes
end
test "compare_decimal orders numeric values"
    import math_decimal to D
    expect D.compare_decimal("1.2", "1.20") to be 0
    expect D.compare_decimal("1.2", "1.21") to be -1
    expect D.compare_decimal("1.21", "1.2") to be 1
    expect D.compare_decimal("-1.5", "-1.25") to be -1
    expect D.compare_decimal("-1.25", "-1.5") to be 1
    expect D.compare_decimal("0", "-0.00") to be 0
    expect D.compare_decimal("99999999999999999999.99", "99999999999999999999.98") to be 1
end
test "negate_decimal abs_decimal and is_zero_decimal preserve scale"
    import math_decimal to D
    set negative to D.negate_decimal("1.20")
    expect negative.text to be "-1.2"
    expect negative.fixed to be "-1.20"
    expect negative.scale to be 2
    set positive to D.negate_decimal("-1.20")
    expect positive.text to be "1.2"
    expect D.abs_decimal("-1.20").fixed to be "1.20"
    expect D.abs_decimal("1.20").fixed to be "1.20"
    expect D.is_zero_decimal("0.00") to be yes
    expect D.is_zero_decimal("-0.00") to be yes
    expect D.is_zero_decimal("0.01") to be no
end
test "rescale_decimal and round_decimal change the fixed scale"
    import math_decimal to D
    set two_places to D.rescale_decimal("1.236", 2)
    expect two_places.scale to be 2
    expect two_places.text to be "1.24"
    expect two_places.fixed to be "1.24"
    set four_places to D.rescale_decimal("1.2", 4)
    expect four_places.scale to be 4
    expect four_places.text to be "1.2"
    expect four_places.fixed to be "1.2000"
    expect D.round_decimal("2.5", 0).text to be "3"
    expect D.round_decimal("-2.5", 0).text to be "-3"
end
test "the required functions work together"
    import math_decimal to D
    set price to D.parse_decimal("19.99")
    set quantity to D.parse_decimal("3")
    set subtotal to D.mul_decimal(price, quantity)
    expect subtotal.text to be "59.97"
    expect D.format_decimal(subtotal, 2) to be "59.97"
    set tax to D.rescale_decimal(D.mul_decimal(subtotal, "0.0825"), 2)
    expect D.format_decimal(tax, 2) to be "4.95"
    set total to D.add_decimal(subtotal, tax)
    expect D.format_decimal(total, 2) to be "64.92"
    expect D.compare_decimal(total, "64.92") to be 0
end
test "repeated arithmetic keeps an exact running total"
    import math_decimal to D
    set total to D.parse_decimal("0.00")
    set index to 0
    while index < 100
        set total to D.add_decimal(total, "0.01")
        set index to index + 1
    end
    expect total.text to be "1"
    expect total.fixed to be "1.00"
    expect D.format_decimal(total, 2) to be "1.00"
end
test "parse_decimal enforces fractional place boundaries"
    import math_decimal to D
    expect D.parse_decimal("1.000000000000000000").scale to be 18
    expect D.parse_decimal("1.000000000000000000").fixed to be "1.000000000000000000"
    expect D.parse_decimal("1.123456789012345678").scale to be 18
    expect D.parse_decimal("1.123456789012345678").text to be "1.123456789012345678"
    expect D.parse_decimal("1.0000000000000000000") to be nothing
    expect D.parse_decimal("0.0000000000000000001") to be nothing
end
test "parse_decimal enforces record scale boundaries"
    import math_decimal to D
    expect D.parse_decimal({coefficient: 1, scale: 0}).scale to be 0
    expect D.parse_decimal({coefficient: 1, scale: 18}).fixed to be "0.000000000000000001"
    expect D.parse_decimal({coefficient: 1, scale: 19}) to be nothing
    expect D.parse_decimal({coefficient: 1, scale: 100000}) to be nothing
    expect D.parse_decimal({value: decimal.from_text("1.5"), scale: 19}) to be nothing
    expect D.parse_decimal({value: decimal.from_text("1.5"), scale: 18}).fixed to be "1.500000000000000000"
end
test "parse_decimal enforces the significant digit limit"
    import math_decimal to D
    set thirty_nine to "1"
    set index to 0
    while index < 38
        set thirty_nine to thirty_nine + "0"
        set index to index + 1
    end
    set forty to thirty_nine + "0"
    expect D.parse_decimal(thirty_nine).scale to be 0
    expect D.parse_decimal(thirty_nine).text to be thirty_nine
    expect D.parse_decimal(forty) to be nothing
    set raised to no
    try
        D.add_decimal(forty, "1")
    catch problem
        set raised to yes
    end
    expect raised to be yes
end
test "sub_decimal rejects invalid operands"
    import math_decimal to D
    set first_bad to no
    try
        D.sub_decimal("bad", "1")
    catch problem
        set first_bad to yes
    end
    set second_bad to no
    try
        D.sub_decimal("1", nothing)
    catch problem
        set second_bad to yes
    end
    expect first_bad to be yes
    expect second_bad to be yes
end
test "mul_decimal enforces the result scale limit"
    import math_decimal to D
    set twenty_places to no
    try
        D.mul_decimal("0.0000000001", "0.0000000001")
    catch problem
        set twenty_places to yes
    end
    set twenty_one_places to no
    try
        D.mul_decimal("0.000000000001", "0.000000001")
    catch problem
        set twenty_one_places to yes
    end
    expect twenty_places to be yes
    expect twenty_one_places to be yes
    set at_limit to D.mul_decimal("0.000000001", "0.000000001")
    expect at_limit.scale to be 18
    expect at_limit.fixed to be "0.000000000000000001"
end
test "mul_decimal reduces trailing zeros before rejecting scale overflow"
    import math_decimal to D
    expect D.mul_decimal("0.000000000000000001", "2.0").fixed to be "0.000000000000000002"
    expect D.mul_decimal("0.000000000000000002", "0.5").fixed to be "0.000000000000000001"
    expect D.mul_decimal("1.20", "2.30").fixed to be "2.7600"
    expect D.mul_decimal("0.000000000000000001", "2.0").scale to be 18
    expect D.mul_decimal("0.000000000000000001", "10.0").scale to be 18
    set raised to no
    try
        D.mul_decimal("0.0000000001", "0.0000000001")
    catch problem
        set raised to yes
    end
    expect raised to be yes
end
test "div_decimal rejects invalid places and operands"
    import math_decimal to D
    set negative_places to no
    try
        D.div_decimal("1", "3", -1)
    catch problem
        set negative_places to yes
    end
    set fractional_places to no
    try
        D.div_decimal("1", "3", 1.5)
    catch problem
        set fractional_places to yes
    end
    set text_places to no
    try
        D.div_decimal("1", "3", "2")
    catch problem
        set text_places to yes
    end
    set oversized_places to no
    try
        D.div_decimal("1", "3", 19)
    catch problem
        set oversized_places to yes
    end
    set huge_places to no
    try
        D.div_decimal("1", "3", 100000)
    catch problem
        set huge_places to yes
    end
    set bad_first to no
    try
        D.div_decimal("bad", "3", 2)
    catch problem
        set bad_first to yes
    end
    set bad_second to no
    try
        D.div_decimal("1", [], 2)
    catch problem
        set bad_second to yes
    end
    expect negative_places to be yes
    expect fractional_places to be yes
    expect text_places to be yes
    expect oversized_places to be yes
    expect huge_places to be yes
    expect bad_first to be yes
    expect bad_second to be yes
end
test "div_decimal rounds exactly at half away from zero"
    import math_decimal to D
    expect D.div_decimal("1", "8", 2).fixed to be "0.13"
    expect D.div_decimal("-1", "8", 2).fixed to be "-0.13"
    expect D.div_decimal("3", "8", 2).fixed to be "0.38"
    expect D.div_decimal("5", "8", 2).fixed to be "0.63"
    expect D.div_decimal("-5", "8", 2).fixed to be "-0.63"
end
test "div_decimal defaults to maximum supported precision"
    import math_decimal to D
    set eighteen_threes to "0."
    set index to 0
    while index < 18
        set eighteen_threes to eighteen_threes + "3"
        set index to index + 1
    end
    set quotient to D.div_decimal("0.0000000001", "0.0000000002")
    expect quotient.scale to be 18
    expect quotient.fixed to be "0.500000000000000000"
    expect D.div_decimal("1", "3").fixed to be eighteen_threes
    expect D.div_decimal("1", "3", 18).fixed to be eighteen_threes
    expect D.div_decimal("0.000000000000000001", "2").fixed to be "0.000000000000000001"
end
test "rescale_decimal and round_decimal reject invalid places and values"
    import math_decimal to D
    set negative_places to no
    try
        D.rescale_decimal("1.2", -1)
    catch problem
        set negative_places to yes
    end
    set fractional_places to no
    try
        D.rescale_decimal("1.2", 1.5)
    catch problem
        set fractional_places to yes
    end
    set text_places to no
    try
        D.rescale_decimal("1.2", "2")
    catch problem
        set text_places to yes
    end
    set oversized_places to no
    try
        D.rescale_decimal("1.2", 19)
    catch problem
        set oversized_places to yes
    end
    set round_oversized to no
    try
        D.round_decimal("1.2", 19)
    catch problem
        set round_oversized to yes
    end
    set bad_value to no
    try
        D.rescale_decimal("bad", 2)
    catch problem
        set bad_value to yes
    end
    expect negative_places to be yes
    expect fractional_places to be yes
    expect text_places to be yes
    expect oversized_places to be yes
    expect round_oversized to be yes
    expect bad_value to be yes
end
test "negate_decimal abs_decimal compare_decimal and is_zero_decimal reject invalid values"
    import math_decimal to D
    set negate_bad to no
    try
        D.negate_decimal("bad")
    catch problem
        set negate_bad to yes
    end
    set abs_bad to no
    try
        D.abs_decimal([])
    catch problem
        set abs_bad to yes
    end
    set compare_first_bad to no
    try
        D.compare_decimal("bad", "1")
    catch problem
        set compare_first_bad to yes
    end
    set compare_second_bad to no
    try
        D.compare_decimal("1", nothing)
    catch problem
        set compare_second_bad to yes
    end
    set zero_bad to no
    try
        D.is_zero_decimal("bad")
    catch problem
        set zero_bad to yes
    end
    expect negate_bad to be yes
    expect abs_bad to be yes
    expect compare_first_bad to be yes
    expect compare_second_bad to be yes
    expect zero_bad to be yes
end
test "arithmetic preserves the maximum supported scale"
    import math_decimal to D
    set first to D.parse_decimal("1.000000000000000001")
    set second to D.parse_decimal("2.000000000000000002")
    expect D.add_decimal(first, second).fixed to be "3.000000000000000003"
    expect D.sub_decimal(second, first).fixed to be "1.000000000000000001"
    expect D.negate_decimal(first).fixed to be "-1.000000000000000001"
    expect D.abs_decimal(D.negate_decimal(first)).fixed to be "1.000000000000000001"
end
test "format_decimal and rescale_decimal enforce the place limit"
    import math_decimal to D
    expect D.format_decimal("1.2", 0) to be "1"
    expect D.format_decimal("1.2", 18) to be "1.200000000000000000"
    expect D.rescale_decimal("1.2", 18).fixed to be "1.200000000000000000"
    set format_bad to no
    try
        D.format_decimal("1.2", 19)
    catch problem
        set format_bad to yes
    end
    set format_huge to no
    try
        D.format_decimal("1.2", 100000)
    catch problem
        set format_huge to yes
    end
    expect format_bad to be yes
    expect format_huge to be yes
end
