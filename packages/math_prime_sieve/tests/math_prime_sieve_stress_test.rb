// Slice 2 stress tests for math_prime_sieve.
//
// These tests exercise the documented maximum limits and broad invariants
// while staying inside the interpreter step budget. Expected values are
// independent mathematical references, not values produced by this package.
test "prime_sieve reaches the advertised maximum limit"
    import math_prime_sieve to P
    set primes to P.prime_sieve(1000000)
    expect length(primes) to be 78498
    expect primes[0] to be 2
    expect primes[78497] to be 999983
    set index to 1
    set ascending to yes
    while index < length(primes)
        if primes[index] <= primes[index - 1] then
            set ascending to no
        end
        set index to index + 1
    end
    expect ascending to be yes
end
test "prime_sieve agrees with is_prime across five thousand values"
    import math_prime_sieve to P
    set primes to P.prime_sieve(5000)
    set index to 0
    set prime_index to 0
    set disagreements to 0
    while index <= 5000
        if prime_index < length(primes) then
            if primes[prime_index] is index then
                set prime_index to prime_index + 1
            end
        end
        set expected to no
        if prime_index > 0 then
            if primes[prime_index - 1] is index then
                set expected to yes
            end
        end
        if P.is_prime(index) is not expected then
            set disagreements to disagreements + 1
        end
        set index to index + 1
    end
    expect disagreements to be 0
end
test "count_primes matches sieve lengths at medium limits"
    import math_prime_sieve to P
    expect P.count_primes(100000) to be 9592
    expect P.count_primes(200000) to be 17984
    expect length(P.prime_sieve(200000)) to be 17984
end
test "nth_prime reaches ten thousand and matches the sieve"
    import math_prime_sieve to P
    expect P.nth_prime(9999) to be 104723
    expect P.nth_prime(10000) to be 104729
    set primes to P.prime_sieve(104729)
    expect length(primes) to be 10000
    expect primes[9999] to be 104729
end
test "prime_factors validates a dense interval of factorizations"
    import math_prime_sieve to P
    set value to 2
    set failures to 0
    while value <= 2000
        set factors to P.prime_factors(value)
        set product to 1
        set previous to 0
        set valid to yes
        for each factor in factors
            set product to product * factor
            if not P.is_prime(factor) then
                set valid to no
            end
            if factor < previous then
                set valid to no
            end
            set previous to factor
        end
        if product is not value then
            set valid to no
        end
        if valid is no then
            set failures to failures + 1
        end
        set value to value + 1
    end
    expect failures to be 0
end
test "prime_factors handles factorial and prime-power stress"
    import math_prime_sieve to P
    set factorial_factors to P.prime_factors(6402373705728000)
    expect length(factorial_factors) to be 32
    set product to 1
    for each factor in factorial_factors
        set product to product * factor
        expect P.is_prime(factor) to be yes
    end
    expect product to be 6402373705728000
    set power_factors to P.prime_factors(1125899906842624)
    expect length(power_factors) to be 50
    for each factor in power_factors
        expect factor to be 2
    end
    set three_factors to P.prime_factors(205891132094649)
    expect length(three_factors) to be 30
    for each factor in three_factors
        expect factor to be 3
    end
end
test "prime_factors factors a large semiprime near the safe ceiling"
    import math_prime_sieve to P
    set value to 94906001 * 94906051
    expect value to be 9007153771112051
    set factors to P.prime_factors(value)
    expect factors to be [94906001, 94906051]
    set product to 1
    for each factor in factors
        set product to product * factor
        expect P.is_prime(factor) to be yes
    end
    expect product to be value
end
test "prime_factors completes on hard near-ceiling regression values"
    import math_prime_sieve to P
    set square to 94381613 * 94381613
    expect square to be 8907888872481769
    expect P.prime_factors(square) to be [94381613, 94381613]
    expect P.largest_prime_factor(square) to be 94381613
    set close_pair to 94063843 * 94689703
    expect close_pair to be 8906877356708629
    expect P.prime_factors(close_pair) to be [94063843, 94689703]
    expect P.largest_prime_factor(close_pair) to be 94689703
    expect P.prime_factors(1000003 * 1000003) to be [1000003, 1000003]
    set portfolio to [90000049 * 99999989, 94906001 * 94906051, 31622743 * 31622777, 10670053 * 32010157, 9007199254740991]
    for each value in portfolio
        set factors to P.prime_factors(value)
        set product to 1
        for each factor in factors
            set product to product * factor
            expect P.is_prime(factor) to be yes
        end
        expect product to be value
    end
end
test "nth_prime reaches the advertised position cap"
    import math_prime_sieve to P
    expect P.nth_prime(50000) to be 611953
    set message to ""
    try
        P.nth_prime(50001)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "math_prime_sieve: position must be at most 50000") to be yes
end
test "next_prime walks high values and large gaps"
    import math_prime_sieve to P
    set pairs to [[1000000, 1000003], [1000000000, 1000000007], [1000000000000, 1000000000039], [1000000000039, 1000000000061], [9007199254740880, 9007199254740881]]
    for each pair in pairs
        set found to P.next_prime(pair[0])
        expect found to be pair[1]
        expect P.is_prime(found) to be yes
    end
    set caught to no
    try
        P.next_prime(9007199254740881)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_twin_prime agrees with is_prime over a large interval"
    import math_prime_sieve to P
    set value to 0
    set disagreements to 0
    while value <= 5000
        set expected to no
        if P.is_prime(value) then
            if P.is_prime(value + 2) then
                set expected to yes
            end
            if P.is_prime(value - 2) then
                set expected to yes
            end
        end
        if P.is_twin_prime(value) is not expected then
            set disagreements to disagreements + 1
        end
        set value to value + 1
    end
    expect disagreements to be 0
end
