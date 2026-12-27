// Slice 2 hardening tests for math_prime_sieve.
//
// These tests pin down edge cases, malformed inputs, safe-integer boundaries,
// deterministic primality pitfalls, and large factorization paths. The
// original nominal suite is preserved separately and remains unchanged.
test "prime_sieve handles tiny limits and exact boundaries"
    import math_prime_sieve to P
    expect P.prime_sieve(-9007199254740991) to be []
    expect P.prime_sieve(-2) to be []
    expect P.prime_sieve(-1) to be []
    expect P.prime_sieve(0) to be []
    expect P.prime_sieve(1) to be []
    expect P.prime_sieve(2) to be [2]
    expect P.prime_sieve(3) to be [2, 3]
    expect P.prime_sieve(4) to be [2, 3]
    expect P.prime_sieve(5) to be [2, 3, 5]
    expect P.prime_sieve(6) to be [2, 3, 5]
    expect P.prime_sieve(7) to be [2, 3, 5, 7]
    expect P.prime_sieve(8) to be [2, 3, 5, 7]
    expect P.prime_sieve(9) to be [2, 3, 5, 7]
end
test "prime_sieve rejects values above its documented cap"
    import math_prime_sieve to P
    set cap_caught to no
    try
        P.prime_sieve(1000001)
    catch problem
        set cap_caught to yes
    end
    set large_caught to no
    try
        P.prime_sieve(10000000)
    catch problem
        set large_caught to yes
    end
    set safe_caught to no
    try
        P.prime_sieve(9007199254740991)
    catch problem
        set safe_caught to yes
    end
    set huge_caught to no
    try
        P.prime_sieve(1000000000000000000)
    catch problem
        set huge_caught to yes
    end
    expect cap_caught to be yes
    expect large_caught to be yes
    expect safe_caught to be yes
    expect huge_caught to be yes
end
test "is_prime identifies Carmichael numbers and strong pseudoprimes"
    import math_prime_sieve to P
    set composites to [341, 561, 1105, 1729, 2465, 2821, 6601, 8911, 41041, 825265, 321197185]
    for each value in composites
        expect P.is_prime(value) to be no
        expect P.is_composite(value) to be yes
    end
    expect P.is_prime(3215031751) to be no
    expect P.is_composite(3215031751) to be yes
    expect P.is_prime(341550071728321) to be no
    expect P.is_composite(341550071728321) to be yes
end
test "is_prime handles values around the trial-division boundary"
    import math_prime_sieve to P
    expect P.is_prime(999999999989) to be yes
    expect P.is_prime(1000000000000) to be no
    expect P.is_prime(1000000000039) to be yes
    expect P.is_prime(999985999949) to be no
    expect P.is_prime(1000036000099) to be no
    expect P.is_prime(1000006000009) to be no
end
test "is_prime handles the largest safe prime and safe ceiling"
    import math_prime_sieve to P
    expect P.is_prime(9007199254740881) to be yes
    expect P.is_prime(9007199254740991) to be no
    expect P.is_prime(9007199254740990) to be no
    set high_caught to no
    try
        P.is_prime(9007199254740992)
    catch problem
        set high_caught to yes
    end
    set low_caught to no
    try
        P.is_prime(-9007199254740992)
    catch problem
        set low_caught to yes
    end
    expect high_caught to be yes
    expect low_caught to be yes
end
test "prime_factors factors prime powers and factorials"
    import math_prime_sieve to P
    set twos to P.prime_factors(1099511627776)
    expect length(twos) to be 40
    for each factor in twos
        expect factor to be 2
    end
    set threes to P.prime_factors(847288609443)
    expect length(threes) to be 25
    for each factor in threes
        expect factor to be 3
    end
    expect P.prime_factors(1307674368000) to be [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 5, 5, 5, 7, 7, 11, 13]
    set trillion_expected to []
    set index to 0
    while index < 12
        append("trillion_expected", 2)
        set index to index + 1
    end
    set index to 0
    while index < 12
        append("trillion_expected", 5)
        set index to index + 1
    end
    expect P.prime_factors(1000000000000) to be trillion_expected
end
test "prime_factors factors large semiprimes and the safe ceiling"
    import math_prime_sieve to P
    expect P.prime_factors(1000036000099) to be [1000003, 1000033]
    expect P.prime_factors(999985999949) to be [999983, 1000003]
    expect P.prime_factors(999998950017311) to be [31622743, 31622777]
    expect P.prime_factors(9000003909999461) to be [90000049, 99999989]
    expect P.prime_factors(341550071728321) to be [10670053, 32010157]
    expect P.prime_factors(9007199254740991) to be [6361, 69431, 20394401]
    expect P.prime_factors(1000000000039) to be [1000000000039]
end
test "prime_factors rejects non-positive and malformed inputs"
    import math_prime_sieve to P
    set zero_caught to no
    try
        P.prime_factors(0)
    catch problem
        set zero_caught to yes
    end
    set negative_caught to no
    try
        P.prime_factors(-9007199254740991)
    catch problem
        set negative_caught to yes
    end
    set unsafe_caught to no
    try
        P.prime_factors(9007199254740992)
    catch problem
        set unsafe_caught to yes
    end
    set decimal_caught to no
    try
        P.prime_factors(decimal.from_text("12"))
    catch problem
        set decimal_caught to yes
    end
    expect zero_caught to be yes
    expect negative_caught to be yes
    expect unsafe_caught to be yes
    expect decimal_caught to be yes
end
test "next_prime crosses large prime gaps"
    import math_prime_sieve to P
    set pairs to [[2, 3], [3, 5], [7, 11], [89, 97], [113, 127], [523, 541], [887, 907], [1129, 1151], [1327, 1361], [9551, 9587]]
    for each pair in pairs
        expect P.next_prime(pair[0]) to be pair[1]
    end
    expect P.next_prime(999999999999) to be 1000000000039
    expect P.next_prime(1000036000099) to be 1000036000123
end
test "next_prime rejects unsafe search ceilings"
    import math_prime_sieve to P
    expect P.next_prime(9007199254740880) to be 9007199254740881
    set top_caught to no
    try
        P.next_prime(9007199254740881)
    catch problem
        set top_caught to yes
    end
    set near_caught to no
    try
        P.next_prime(9007199254740990)
    catch problem
        set near_caught to yes
    end
    set max_caught to no
    try
        P.next_prime(9007199254740991)
    catch problem
        set max_caught to yes
    end
    expect top_caught to be yes
    expect near_caught to be yes
    expect max_caught to be yes
end
test "nth_prime handles known positions and its position cap"
    import math_prime_sieve to P
    expect P.nth_prime(1) to be 2
    expect P.nth_prime(2) to be 3
    expect P.nth_prime(3) to be 5
    expect P.nth_prime(4) to be 7
    expect P.nth_prime(25) to be 97
    expect P.nth_prime(100) to be 541
    expect P.nth_prime(1000) to be 7919
    expect P.nth_prime(5000) to be 48611
    set cap_caught to no
    try
        P.nth_prime(50001)
    catch problem
        set cap_caught to yes
    end
    set safe_caught to no
    try
        P.nth_prime(9007199254740991)
    catch problem
        set safe_caught to yes
    end
    expect cap_caught to be yes
    expect safe_caught to be yes
end
test "count_primes and sieve_primes agree on edge limits"
    import math_prime_sieve to P
    expect P.count_primes(-5) to be 0
    expect P.count_primes(0) to be 0
    expect P.count_primes(1) to be 0
    expect P.count_primes(2) to be 1
    expect P.count_primes(3) to be 2
    expect P.count_primes(4) to be 2
    expect P.sieve_primes(-5) to be []
    expect P.sieve_primes(2) to be [2]
    expect P.sieve_primes(3) to be [2, 3]
    set cap_caught to no
    try
        P.count_primes(1000001)
    catch problem
        set cap_caught to yes
    end
    expect cap_caught to be yes
end
test "is_composite handles unit, zero, negatives, and large values"
    import math_prime_sieve to P
    expect P.is_composite(-9007199254740991) to be no
    expect P.is_composite(-12) to be no
    expect P.is_composite(-1) to be no
    expect P.is_composite(0) to be no
    expect P.is_composite(1) to be no
    expect P.is_composite(2) to be no
    expect P.is_composite(3) to be no
    expect P.is_composite(4) to be yes
    expect P.is_composite(9007199254740881) to be no
    expect P.is_composite(9007199254740991) to be yes
end
test "is_twin_prime handles large twins and safe boundaries"
    import math_prime_sieve to P
    expect P.is_twin_prime(1000000000061) to be yes
    expect P.is_twin_prime(1000000000063) to be yes
    expect P.is_twin_prime(1000000000065) to be no
    expect P.is_twin_prime(1000000000059) to be no
    expect P.is_twin_prime(-3) to be no
    expect P.is_twin_prime(-1) to be no
    expect P.is_twin_prime(0) to be no
    expect P.is_twin_prime(1) to be no
    expect P.is_twin_prime(2) to be no
    expect P.is_twin_prime(9007199254740989) to be no
    set high_caught to no
    try
        P.is_twin_prime(9007199254740990)
    catch problem
        set high_caught to yes
    end
    set max_caught to no
    try
        P.is_twin_prime(9007199254740991)
    catch problem
        set max_caught to yes
    end
    set low_caught to no
    try
        P.is_twin_prime(-9007199254740991)
    catch problem
        set low_caught to yes
    end
    expect high_caught to be yes
    expect max_caught to be yes
    expect low_caught to be yes
end
test "largest_prime_factor handles unit, primes, and large values"
    import math_prime_sieve to P
    expect P.largest_prime_factor(1) to be nothing
    expect P.largest_prime_factor(2) to be 2
    expect P.largest_prime_factor(1000000000039) to be 1000000000039
    expect P.largest_prime_factor(9000003909999461) to be 99999989
    expect P.largest_prime_factor(9007199254740991) to be 20394401
end
test "numeric entry points reject booleans, containers, and decimals"
    import math_prime_sieve to P
    set bads to [yes, no, [2, 3], {value: 7}, decimal.from_text("7")]
    for each bad in bads
        set sieve_caught to no
        try
            P.prime_sieve(bad)
        catch problem
            set sieve_caught to yes
        end
        set prime_caught to no
        try
            P.is_prime(bad)
        catch problem
            set prime_caught to yes
        end
        set next_caught to no
        try
            P.next_prime(bad)
        catch problem
            set next_caught to yes
        end
        set nth_caught to no
        try
            P.nth_prime(bad)
        catch problem
            set nth_caught to yes
        end
        set factors_caught to no
        try
            P.prime_factors(bad)
        catch problem
            set factors_caught to yes
        end
        set composite_caught to no
        try
            P.is_composite(bad)
        catch problem
            set composite_caught to yes
        end
        set count_caught to no
        try
            P.count_primes(bad)
        catch problem
            set count_caught to yes
        end
        set largest_caught to no
        try
            P.largest_prime_factor(bad)
        catch problem
            set largest_caught to yes
        end
        set twin_caught to no
        try
            P.is_twin_prime(bad)
        catch problem
            set twin_caught to yes
        end
        expect sieve_caught to be yes
        expect prime_caught to be yes
        expect next_caught to be yes
        expect nth_caught to be yes
        expect factors_caught to be yes
        expect composite_caught to be yes
        expect count_caught to be yes
        expect largest_caught to be yes
        expect twin_caught to be yes
    end
end
test "rejections expose the package-prefixed diagnostic message"
    import math_prime_sieve to P
    set message to ""
    try
        P.prime_sieve(1000001)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: limit must be at most 1000000") to be yes
    set message to ""
    try
        P.prime_sieve(10.5)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: limit must be a whole number") to be yes
    set message to ""
    try
        P.prime_sieve("10")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: limit must be a number") to be yes
    set message to ""
    try
        P.is_prime(2.5)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be a whole number") to be yes
    set message to ""
    try
        P.is_prime(9007199254740992)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be within the safe integer range") to be yes
    set message to ""
    try
        P.nth_prime(0)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: position must be at least 1") to be yes
    set message to ""
    try
        P.next_prime(9007199254740991)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be below the safe integer ceiling") to be yes
    set message to ""
    try
        P.next_prime(9007199254740881)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: next prime exceeds the safe integer range") to be yes
    set message to ""
    try
        P.prime_factors(0)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be a positive whole number") to be yes
    set message to ""
    try
        P.prime_factors(9007199254740992)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be within the safe integer range") to be yes
    set message to ""
    try
        P.is_twin_prime(9007199254740991)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: value must be within two of the safe integer range") to be yes
end
