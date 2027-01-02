test "prime_sieve returns an empty list below two"
    import math_prime_sieve to P
    expect P.prime_sieve(-100) to be []
    expect P.prime_sieve(0) to be []
    expect P.prime_sieve(1) to be []
end
test "prime_sieve lists primes up to the limit"
    import math_prime_sieve to P
    expect P.prime_sieve(2) to be [2]
    expect P.prime_sieve(3) to be [2, 3]
    expect P.prime_sieve(10) to be [2, 3, 5, 7]
    expect P.prime_sieve(20) to be [2, 3, 5, 7, 11, 13, 17, 19]
    expect P.prime_sieve(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
end
test "prime_sieve handles limits exactly on composites and primes"
    import math_prime_sieve to P
    expect P.prime_sieve(9) to be [2, 3, 5, 7]
    expect P.prime_sieve(11) to be [2, 3, 5, 7, 11]
    expect P.prime_sieve(49) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47]
    set primes to P.prime_sieve(53)
    expect length(primes) to be 16
    expect primes[15] to be 53
end
test "prime_sieve matches known counts"
    import math_prime_sieve to P
    expect length(P.prime_sieve(100)) to be 25
    expect length(P.prime_sieve(1000)) to be 168
    expect length(P.prime_sieve(10000)) to be 1229
end
test "prime_sieve agrees with is_prime for every value in range"
    import math_prime_sieve to P
    set primes to P.prime_sieve(200)
    set candidate to 0
    while candidate <= 200
        set expected to no
        for each prime in primes
            if prime is candidate then
                set expected to yes
            end
        end
        expect P.is_prime(candidate) to be expected
        set candidate to candidate + 1
    end
end
test "prime_sieve rejects a fractional limit"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_sieve(10.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_sieve rejects text input"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_sieve("10")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_sieve rejects nothing"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_sieve(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sieve_primes aliases prime_sieve"
    import math_prime_sieve to P
    expect P.sieve_primes(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
    expect P.sieve_primes(1) to be []
end
test "is_prime recognises small and large primes"
    import math_prime_sieve to P
    expect P.is_prime(2) to be yes
    expect P.is_prime(3) to be yes
    expect P.is_prime(5) to be yes
    expect P.is_prime(7) to be yes
    expect P.is_prime(11) to be yes
    expect P.is_prime(97) to be yes
    expect P.is_prime(101) to be yes
    expect P.is_prime(7919) to be yes
    expect P.is_prime(104729) to be yes
end
test "is_prime rejects composites"
    import math_prime_sieve to P
    expect P.is_prime(4) to be no
    expect P.is_prime(6) to be no
    expect P.is_prime(8) to be no
    expect P.is_prime(9) to be no
    expect P.is_prime(15) to be no
    expect P.is_prime(21) to be no
    expect P.is_prime(25) to be no
    expect P.is_prime(49) to be no
    expect P.is_prime(100) to be no
    expect P.is_prime(1001) to be no
end
test "is_prime rejects zero, one, and negative numbers"
    import math_prime_sieve to P
    expect P.is_prime(0) to be no
    expect P.is_prime(1) to be no
    expect P.is_prime(-1) to be no
    expect P.is_prime(-7) to be no
    expect P.is_prime(-97) to be no
end
test "is_prime rejects a fractional input"
    import math_prime_sieve to P
    set caught to no
    try
        P.is_prime(2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_prime rejects text input"
    import math_prime_sieve to P
    set caught to no
    try
        P.is_prime("7")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_prime rejects nothing"
    import math_prime_sieve to P
    set caught to no
    try
        P.is_prime(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "nth_prime returns the one-based sequence"
    import math_prime_sieve to P
    expect P.nth_prime(1) to be 2
    expect P.nth_prime(2) to be 3
    expect P.nth_prime(3) to be 5
    expect P.nth_prime(4) to be 7
    expect P.nth_prime(5) to be 11
    expect P.nth_prime(6) to be 13
    expect P.nth_prime(25) to be 97
    expect P.nth_prime(100) to be 541
    expect P.nth_prime(1000) to be 7919
end
test "nth_prime agrees with prime_sieve"
    import math_prime_sieve to P
    set primes to P.prime_sieve(100)
    set position to 1
    while position <= length(primes)
        expect P.nth_prime(position) to be primes[position - 1]
        set position to position + 1
    end
end
test "nth_prime rejects positions below one"
    import math_prime_sieve to P
    set caught to no
    try
        P.nth_prime(0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.nth_prime(-5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "nth_prime rejects a fractional position"
    import math_prime_sieve to P
    set caught to no
    try
        P.nth_prime(1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "nth_prime rejects text input"
    import math_prime_sieve to P
    set caught to no
    try
        P.nth_prime("10")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors handles one and primes"
    import math_prime_sieve to P
    expect P.prime_factors(1) to be []
    expect P.prime_factors(2) to be [2]
    expect P.prime_factors(3) to be [3]
    expect P.prime_factors(97) to be [97]
    expect P.prime_factors(7919) to be [7919]
end
test "prime_factors includes repeated factors in ascending order"
    import math_prime_sieve to P
    expect P.prime_factors(4) to be [2, 2]
    expect P.prime_factors(8) to be [2, 2, 2]
    expect P.prime_factors(12) to be [2, 2, 3]
    expect P.prime_factors(360) to be [2, 2, 2, 3, 3, 5]
    expect P.prime_factors(1024) to be [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
end
test "prime_factors factors semiprimes and composite products"
    import math_prime_sieve to P
    expect P.prime_factors(1001) to be [7, 11, 13]
    expect P.prime_factors(999) to be [3, 3, 3, 37]
    expect P.prime_factors(10403) to be [101, 103]
    expect P.prime_factors(104729) to be [104729]
end
test "prime_factors rejects zero"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_factors(0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors rejects negative numbers"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_factors(-12)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors rejects fractional and text inputs"
    import math_prime_sieve to P
    set caught to no
    try
        P.prime_factors(12.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.prime_factors("12")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.prime_factors(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "next_prime is strictly greater than its input"
    import math_prime_sieve to P
    expect P.next_prime(-100) to be 2
    expect P.next_prime(0) to be 2
    expect P.next_prime(1) to be 2
    expect P.next_prime(2) to be 3
    expect P.next_prime(3) to be 5
    expect P.next_prime(7) to be 11
    expect P.next_prime(89) to be 97
    expect P.next_prime(97) to be 101
end
test "count_primes matches the sieve length"
    import math_prime_sieve to P
    expect P.count_primes(1) to be 0
    expect P.count_primes(2) to be 1
    expect P.count_primes(10) to be 4
    expect P.count_primes(100) to be 25
    expect P.count_primes(1000) to be 168
end
test "is_composite distinguishes composite numbers"
    import math_prime_sieve to P
    expect P.is_composite(0) to be no
    expect P.is_composite(1) to be no
    expect P.is_composite(2) to be no
    expect P.is_composite(3) to be no
    expect P.is_composite(4) to be yes
    expect P.is_composite(9) to be yes
    expect P.is_composite(97) to be no
    expect P.is_composite(100) to be yes
end
test "largest_prime_factor returns the last factor"
    import math_prime_sieve to P
    expect P.largest_prime_factor(1) to be nothing
    expect P.largest_prime_factor(2) to be 2
    expect P.largest_prime_factor(12) to be 3
    expect P.largest_prime_factor(1001) to be 13
    expect P.largest_prime_factor(97) to be 97
end
test "is_twin_prime detects prime pairs two apart"
    import math_prime_sieve to P
    expect P.is_twin_prime(3) to be yes
    expect P.is_twin_prime(5) to be yes
    expect P.is_twin_prime(11) to be yes
    expect P.is_twin_prime(17) to be yes
    expect P.is_twin_prime(2) to be no
    expect P.is_twin_prime(23) to be no
    expect P.is_twin_prime(4) to be no
end
test "next_prime rejects fractional, text, and nothing"
    import math_prime_sieve to P
    set fractional_caught to no
    try
        P.next_prime(10.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.next_prime("10")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.next_prime(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "is_composite rejects fractional, text, and nothing"
    import math_prime_sieve to P
    set fractional_caught to no
    try
        P.is_composite(10.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.is_composite("10")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.is_composite(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "count_primes rejects fractional, text, and nothing"
    import math_prime_sieve to P
    set fractional_caught to no
    try
        P.count_primes(10.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.count_primes("10")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.count_primes(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "largest_prime_factor rejects invalid inputs"
    import math_prime_sieve to P
    set zero_caught to no
    try
        P.largest_prime_factor(0)
    catch problem
        set zero_caught to yes
    end
    set negative_caught to no
    try
        P.largest_prime_factor(-12)
    catch problem
        set negative_caught to yes
    end
    set fractional_caught to no
    try
        P.largest_prime_factor(12.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.largest_prime_factor("12")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.largest_prime_factor(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect zero_caught to be yes
    expect negative_caught to be yes
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "is_twin_prime rejects fractional, text, and nothing"
    import math_prime_sieve to P
    set fractional_caught to no
    try
        P.is_twin_prime(10.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.is_twin_prime("11")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.is_twin_prime(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "nth_prime rejects nothing"
    import math_prime_sieve to P
    set caught to no
    try
        P.nth_prime(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sieve_primes rejects invalid inputs"
    import math_prime_sieve to P
    set fractional_caught to no
    try
        P.sieve_primes(10.5)
    catch problem
        set fractional_caught to yes
    end
    set text_caught to no
    try
        P.sieve_primes("10")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        P.sieve_primes(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect fractional_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "numeric entry points reject unsafe integers"
    import math_prime_sieve to P
    set sieve_caught to no
    try
        P.prime_sieve(9007199254740992)
    catch problem
        set sieve_caught to yes
    end
    set alias_caught to no
    try
        P.sieve_primes(9007199254740992)
    catch problem
        set alias_caught to yes
    end
    set prime_caught to no
    try
        P.is_prime(9007199254740992)
    catch problem
        set prime_caught to yes
    end
    set nth_caught to no
    try
        P.nth_prime(9007199254740992)
    catch problem
        set nth_caught to yes
    end
    set factors_caught to no
    try
        P.prime_factors(9007199254740992)
    catch problem
        set factors_caught to yes
    end
    set next_caught to no
    try
        P.next_prime(9007199254740992)
    catch problem
        set next_caught to yes
    end
    set composite_caught to no
    try
        P.is_composite(9007199254740992)
    catch problem
        set composite_caught to yes
    end
    set count_caught to no
    try
        P.count_primes(9007199254740992)
    catch problem
        set count_caught to yes
    end
    set largest_caught to no
    try
        P.largest_prime_factor(9007199254740992)
    catch problem
        set largest_caught to yes
    end
    set twin_caught to no
    try
        P.is_twin_prime(9007199254740992)
    catch problem
        set twin_caught to yes
    end
    expect sieve_caught to be yes
    expect alias_caught to be yes
    expect prime_caught to be yes
    expect nth_caught to be yes
    expect factors_caught to be yes
    expect next_caught to be yes
    expect composite_caught to be yes
    expect count_caught to be yes
    expect largest_caught to be yes
    expect twin_caught to be yes
end
test "safe ceiling guards reject searches that would overflow"
    import math_prime_sieve to P
    set next_caught to no
    try
        P.next_prime(9007199254740991)
    catch problem
        set next_caught to yes
    end
    set nth_caught to no
    try
        P.nth_prime(9007199254740991)
    catch problem
        set nth_caught to yes
    end
    set twin_caught to no
    try
        P.is_twin_prime(9007199254740991)
    catch problem
        set twin_caught to yes
    end
    expect next_caught to be yes
    expect nth_caught to be yes
    expect twin_caught to be yes
end
