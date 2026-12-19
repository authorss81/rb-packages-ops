// math_prime_sieve — pure Redblue prime sieve and number-theory helpers.
//
// The public surface is prime_sieve, is_prime, nth_prime, and prime_factors.
// The sieve marks composites with the Sieve of Eratosthenes. Primality testing
// uses deterministic trial division for small values and a deterministic
// Miller-Rabin test for large values. Factorization uses trial division for
// small values and Brent's variant of Pollard's rho with a per-call work
// ceiling for large values. Inputs must be whole numbers in the IEEE-754 safe
// integer range; invalid inputs fail through Redblue's normal try/catch
// mechanism.
module math_prime_sieve
    constant MPS_SAFE_MAX to 9007199254740991
    constant MPS_MAX_SIEVE_LIMIT to 1000000
    constant MPS_MAX_NTH_POSITION to 50000
    constant MPS_TRIAL_PRIME_LIMIT to 1000000000000
    constant MPS_TRIAL_FACTOR_LIMIT to 1000000000000
    constant MPS_RHO_ATTEMPTS to 8
    constant MPS_RHO_BATCH to 128
    constant MPS_RHO_ATTEMPT_STEPS to 250000
    constant MPS_RHO_TOTAL_STEPS to 2000000
    set mps_rw_work to 0
    constant MPS_SMALL_PRIMES to [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37]
    constant MPS_MR_BASES to [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37]
    to _mps_fail(reason)
        assert(no, "math_prime_sieve: " + reason)
        give back nothing
    end
    to _mps_is_finite(value)
        if not is_number(value) then
            give back no
        end
        // Reject NaN and both infinities. Infinity minus itself is NaN;
        // negative zero compares equal to zero without any division.
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mps_require_whole(value, label)
        if not is_number(value) then
            _mps_fail(label + " must be a number")
        end
        if not _mps_is_finite(value) then
            _mps_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            _mps_fail(label + " must be a whole number")
        end
        if value > MPS_SAFE_MAX or value < 0 - MPS_SAFE_MAX then
            _mps_fail(label + " must be within the safe integer range")
        end
        give back value
    end
    to _mps_integer_sqrt(value)
        set mps_isq_value to _mps_require_whole(value, "value")
        if mps_isq_value < 0 then
            _mps_fail("value must be a non-negative whole number")
        end
        set mps_isq_root to math.floor(math.sqrt(mps_isq_value))
        while (mps_isq_root + 1) * (mps_isq_root + 1) <= mps_isq_value
            set mps_isq_root to mps_isq_root + 1
        end
        while mps_isq_root * mps_isq_root > mps_isq_value
            set mps_isq_root to mps_isq_root - 1
        end
        give back mps_isq_root
    end
    to _mps_small_primes(limit)
        set mps_sp_limit to _mps_require_whole(limit, "limit")
        if mps_sp_limit > MPS_MAX_SIEVE_LIMIT then
            _mps_fail("limit must be at most " + to_text(MPS_MAX_SIEVE_LIMIT))
        end
        set mps_sp_primes to []
        if mps_sp_limit < 2 then
            give back mps_sp_primes
        end
        append("mps_sp_primes", 2)
        set mps_sp_candidate to 3
        while mps_sp_candidate <= mps_sp_limit
            set mps_sp_is_prime to yes
            for each mps_sp_factor in mps_sp_primes
                if mps_sp_factor * mps_sp_factor > mps_sp_candidate then
                    break
                end
                if mps_sp_candidate % mps_sp_factor is 0 then
                    set mps_sp_is_prime to no
                    break
                end
            end
            if mps_sp_is_prime then
                append("mps_sp_primes", mps_sp_candidate)
            end
            set mps_sp_candidate to mps_sp_candidate + 2
        end
        give back mps_sp_primes
    end
    to _mps_add_mod(first, second, modulus)
        set mps_am_first to first
        if mps_am_first >= modulus then
            set mps_am_first to mps_am_first % modulus
        end
        set mps_am_second to second
        if mps_am_second >= modulus then
            set mps_am_second to mps_am_second % modulus
        end
        if mps_am_first >= modulus - mps_am_second then
            give back mps_am_first - (modulus - mps_am_second)
        end
        give back mps_am_first + mps_am_second
    end
    to _mps_mul_mod(first, second, modulus)
        // Exact repeated-doubling modular multiplication: every intermediate
        // stays below 2^53, so no ambient decimal precision is required.
        set mps_mm_a to first % modulus
        if mps_mm_a < 0 then
            set mps_mm_a to mps_mm_a + modulus
        end
        set mps_mm_b to second % modulus
        if mps_mm_b < 0 then
            set mps_mm_b to mps_mm_b + modulus
        end
        set mps_mm_result to 0
        while mps_mm_b > 0
            if mps_mm_b % 2 is 1 then
                set mps_mm_result to _mps_add_mod(mps_mm_result, mps_mm_a, modulus)
            end
            set mps_mm_a to _mps_add_mod(mps_mm_a, mps_mm_a, modulus)
            set mps_mm_b to math.floor(mps_mm_b / 2)
        end
        give back mps_mm_result
    end
    to _mps_pow_mod(base, exponent, modulus)
        set mps_pm_result to 1
        set mps_pm_base to base % modulus
        set mps_pm_exponent to exponent
        while mps_pm_exponent > 0
            if mps_pm_exponent % 2 is 1 then
                set mps_pm_result to _mps_mul_mod(mps_pm_result, mps_pm_base, modulus)
            end
            set mps_pm_base to _mps_mul_mod(mps_pm_base, mps_pm_base, modulus)
            set mps_pm_exponent to math.floor(mps_pm_exponent / 2)
        end
        give back mps_pm_result
    end
    to _mps_mr_witness(value, base)
        if base % value is 0 then
            give back no
        end
        set mps_mw_odd to value - 1
        set mps_mw_twos to 0
        while mps_mw_odd % 2 is 0
            set mps_mw_odd to math.floor(mps_mw_odd / 2)
            set mps_mw_twos to mps_mw_twos + 1
        end
        set mps_mw_power to _mps_pow_mod(base, mps_mw_odd, value)
        if mps_mw_power is 1 or mps_mw_power is value - 1 then
            give back no
        end
        set mps_mw_round to 1
        while mps_mw_round < mps_mw_twos
            set mps_mw_power to _mps_mul_mod(mps_mw_power, mps_mw_power, value)
            if mps_mw_power is value - 1 then
                give back no
            end
            if mps_mw_power is 1 then
                give back yes
            end
            set mps_mw_round to mps_mw_round + 1
        end
        give back yes
    end
    to _mps_miller_rabin(value)
        set mps_mrb_value to _mps_require_whole(value, "value")
        if mps_mrb_value < 2 then
            give back no
        end
        for each mps_mrb_base in MPS_MR_BASES
            if _mps_mr_witness(mps_mrb_value, mps_mrb_base) then
                give back no
            end
        end
        give back yes
    end
    to _mps_gcd(first, second)
        set mps_gc_first to first
        set mps_gc_second to second
        while mps_gc_second is not 0
            set mps_gc_remainder to mps_gc_first % mps_gc_second
            set mps_gc_first to mps_gc_second
            set mps_gc_second to mps_gc_remainder
        end
        give back mps_gc_first
    end
    to _mps_rho_step(value, increment, modulus)
        give back _mps_add_mod(_mps_mul_mod(value, value, modulus), increment, modulus)
    end
    to _mps_work_used()
        give back mps_rw_work
    end
    to _mps_pollard_rho_budgeted(value)
        set mps_rh_value to _mps_require_whole(value, "value")
        if mps_rh_value < 2 then
            _mps_fail("value must be at least 2")
        end
        if value % 2 is 0 then
            give back 2
        end
        if value % 3 is 0 then
            give back 3
        end
        set mps_rh_root to _mps_integer_sqrt(value)
        if mps_rh_root * mps_rh_root is value then
            give back mps_rh_root
        end
        set mps_rh_work to 0
        set mps_rh_attempt to 1
        while mps_rh_attempt <= MPS_RHO_ATTEMPTS
            set mps_rh_constant to mps_rh_attempt
            set mps_rh_y to 2
            set mps_rh_round to 1
            set mps_rh_product to 1
            set mps_rh_divisor to 1
            set mps_rh_saved to mps_rh_y
            set mps_rh_x to mps_rh_y
            set mps_rh_attempt_work to 0
            while mps_rh_divisor is 1 and mps_rh_attempt_work < MPS_RHO_ATTEMPT_STEPS and mps_rh_work < MPS_RHO_TOTAL_STEPS
                set mps_rh_x to mps_rh_y
                set mps_rh_index to 0
                while mps_rh_index < mps_rh_round
                    set mps_rh_y to _mps_rho_step(mps_rh_y, mps_rh_constant, value)
                    set mps_rh_index to mps_rh_index + 1
                end
                set mps_rh_offset to 0
                while mps_rh_offset < mps_rh_round and mps_rh_divisor is 1
                    set mps_rh_saved to mps_rh_y
                    set mps_rh_batch to MPS_RHO_BATCH
                    if mps_rh_round - mps_rh_offset < mps_rh_batch then
                        set mps_rh_batch to mps_rh_round - mps_rh_offset
                    end
                    set mps_rh_index to 0
                    while mps_rh_index < mps_rh_batch
                        set mps_rh_y to _mps_rho_step(mps_rh_y, mps_rh_constant, value)
                        if mps_rh_x >= mps_rh_y then
                            set mps_rh_difference to mps_rh_x - mps_rh_y
                        else
                            set mps_rh_difference to mps_rh_y - mps_rh_x
                        end
                        set mps_rh_product to _mps_mul_mod(mps_rh_product, mps_rh_difference, value)
                        set mps_rh_index to mps_rh_index + 1
                    end
                    set mps_rh_divisor to _mps_gcd(mps_rh_product, value)
                    set mps_rh_offset to mps_rh_offset + MPS_RHO_BATCH
                    set mps_rh_attempt_work to mps_rh_attempt_work + mps_rh_batch
                    set mps_rh_work to mps_rh_work + mps_rh_batch
                end
                set mps_rh_round to mps_rh_round * 2
            end
            if mps_rh_divisor is value then
                set mps_rh_divisor to 1
                set mps_rh_y to mps_rh_saved
                set mps_rh_fallback to 0
                while mps_rh_divisor is 1 and mps_rh_fallback < MPS_RHO_ATTEMPT_STEPS and mps_rh_work < MPS_RHO_TOTAL_STEPS
                    set mps_rh_y to _mps_rho_step(mps_rh_y, mps_rh_constant, value)
                    if mps_rh_x >= mps_rh_y then
                        set mps_rh_difference to mps_rh_x - mps_rh_y
                    else
                        set mps_rh_difference to mps_rh_y - mps_rh_x
                    end
                    set mps_rh_divisor to _mps_gcd(mps_rh_difference, value)
                    set mps_rh_fallback to mps_rh_fallback + 1
                    set mps_rh_work to mps_rh_work + 1
                end
            end
            if mps_rh_divisor is not 1 and mps_rh_divisor is not value then
                set mps_rw_work to mps_rh_work
                give back mps_rh_divisor
            end
            set mps_rh_attempt to mps_rh_attempt + 1
        end
        set mps_rw_work to mps_rh_work
        _mps_fail("factorization exceeded the work limit")
        give back value
    end
    to _mps_pollard_rho(value)
        set mps_rw_work to 0
        set mps_pr_factor to _mps_pollard_rho_budgeted(value)
        give back mps_pr_factor
    end
    to is_prime(value)
        set mps_ip_n to _mps_require_whole(value, "value")
        if mps_ip_n < 2 then
            give back no
        end
        for each mps_ip_small in MPS_SMALL_PRIMES
            if mps_ip_n is mps_ip_small then
                give back yes
            end
            if mps_ip_n % mps_ip_small is 0 then
                give back no
            end
        end
        if mps_ip_n <= MPS_TRIAL_PRIME_LIMIT then
            set mps_ip_divisor to 41
            set mps_ip_steps to 0
            while mps_ip_divisor * mps_ip_divisor <= mps_ip_n
                if mps_ip_n % mps_ip_divisor is 0 then
                    give back no
                end
                if mps_ip_n % (mps_ip_divisor + 2) is 0 then
                    give back no
                end
                set mps_ip_divisor to mps_ip_divisor + 6
                set mps_ip_steps to mps_ip_steps + 1
                if mps_ip_steps > 200000 then
                    give back _mps_miller_rabin(mps_ip_n)
                end
            end
            give back yes
        end
        give back _mps_miller_rabin(mps_ip_n)
    end
    to prime_sieve(limit)
        set mps_ps_limit to _mps_require_whole(limit, "limit")
        if mps_ps_limit > MPS_MAX_SIEVE_LIMIT then
            _mps_fail("limit must be at most " + to_text(MPS_MAX_SIEVE_LIMIT))
        end
        if mps_ps_limit < 2 then
            give back []
        end
        // Bounded-memory mark map: at most one entry per composite, no
        // duplicate lists and no O(m log m) sort.
        set mps_ps_composites to collections.defaultdict(no)
        set mps_ps_factor to 2
        while mps_ps_factor * mps_ps_factor <= mps_ps_limit
            if collections.get(mps_ps_composites, mps_ps_factor).value is no then
                set mps_ps_multiple to mps_ps_factor * mps_ps_factor
                while mps_ps_multiple <= mps_ps_limit
                    set mps_ps_composites to collections.put(mps_ps_composites, mps_ps_multiple, yes)
                    set mps_ps_multiple to mps_ps_multiple + mps_ps_factor
                end
            end
            set mps_ps_factor to mps_ps_factor + 1
        end
        set mps_ps_primes to []
        set mps_ps_candidate to 2
        while mps_ps_candidate <= mps_ps_limit
            if collections.get(mps_ps_composites, mps_ps_candidate).value is no then
                append("mps_ps_primes", mps_ps_candidate)
            end
            set mps_ps_candidate to mps_ps_candidate + 1
        end
        give back mps_ps_primes
    end
    to sieve_primes(limit)
        give back prime_sieve(limit)
    end
    to next_prime(value)
        set mps_np_n to _mps_require_whole(value, "value")
        if mps_np_n >= MPS_SAFE_MAX then
            _mps_fail("value must be below the safe integer ceiling")
        end
        if mps_np_n < 2 then
            give back 2
        end
        if mps_np_n is 2 then
            give back 3
        end
        set mps_np_candidate to mps_np_n + 1
        set mps_np_remainder to mps_np_candidate % 6
        if mps_np_remainder is 0 then
            set mps_np_candidate to mps_np_candidate + 1
        else if mps_np_remainder is 2 then
            set mps_np_candidate to mps_np_candidate + 3
        else if mps_np_remainder is 3 then
            set mps_np_candidate to mps_np_candidate + 2
        else if mps_np_remainder is 4 then
            set mps_np_candidate to mps_np_candidate + 1
        end
        if mps_np_candidate > MPS_SAFE_MAX then
            _mps_fail("next prime exceeds the safe integer range")
        end
        while not is_prime(mps_np_candidate)
            if mps_np_candidate % 6 is 1 then
                set mps_np_candidate to mps_np_candidate + 4
            else
                set mps_np_candidate to mps_np_candidate + 2
            end
            if mps_np_candidate > MPS_SAFE_MAX then
                _mps_fail("next prime exceeds the safe integer range")
            end
        end
        give back mps_np_candidate
    end
    to nth_prime(position)
        set mps_nth_position to _mps_require_whole(position, "position")
        if mps_nth_position < 1 then
            _mps_fail("position must be at least 1")
        end
        if mps_nth_position > MPS_MAX_NTH_POSITION then
            _mps_fail("position must be at most " + to_text(MPS_MAX_NTH_POSITION))
        end
        // Bounded sieve path: nth prime p_n < n (ln n + ln ln n) for n>=6.
        // For n<=50000 this is < 700000, well within the sieve cap.
        set mps_nth_bound to 20
        if mps_nth_position >= 6 then
            set mps_nth_ln to math.log(mps_nth_position)
            set mps_nth_bound to math.ceil(mps_nth_position * (mps_nth_ln + math.log(mps_nth_ln)))
        end
        if mps_nth_bound < 15 then
            set mps_nth_bound to 20
        end
        if mps_nth_bound > MPS_MAX_SIEVE_LIMIT then
            set mps_nth_bound to MPS_MAX_SIEVE_LIMIT
        end
        set mps_nth_primes to prime_sieve(mps_nth_bound)
        while length(mps_nth_primes) < mps_nth_position and mps_nth_bound < MPS_MAX_SIEVE_LIMIT
            set mps_nth_bound to mps_nth_bound * 2
            if mps_nth_bound > MPS_MAX_SIEVE_LIMIT then
                set mps_nth_bound to MPS_MAX_SIEVE_LIMIT
            end
            set mps_nth_primes to prime_sieve(mps_nth_bound)
        end
        if length(mps_nth_primes) < mps_nth_position then
            _mps_fail("position exceeds the supported sieve range")
        end
        give back mps_nth_primes[mps_nth_position - 1]
    end
    to prime_factors(value)
        set mps_rw_work to 0
        set mps_pf_n to _mps_require_whole(value, "value")
        if mps_pf_n < 1 then
            _mps_fail("value must be a positive whole number")
        end
        if mps_pf_n is 1 then
            give back []
        end
        if mps_pf_n <= MPS_TRIAL_FACTOR_LIMIT then
            set mps_pf_factors to []
            set mps_pf_remaining to mps_pf_n
            while mps_pf_remaining % 2 is 0 and mps_pf_remaining >= 2
                append("mps_pf_factors", 2)
                set mps_pf_remaining to math.floor(mps_pf_remaining / 2)
            end
            set mps_pf_divisor to 3
            while mps_pf_divisor * mps_pf_divisor <= mps_pf_remaining
                while mps_pf_remaining % mps_pf_divisor is 0
                    append("mps_pf_factors", mps_pf_divisor)
                    set mps_pf_remaining to math.floor(mps_pf_remaining / mps_pf_divisor)
                end
                set mps_pf_divisor to mps_pf_divisor + 2
            end
            if mps_pf_remaining > 1 then
                append("mps_pf_factors", mps_pf_remaining)
            end
            give back mps_pf_factors
        end
        set mps_pf_pending to [mps_pf_n]
        set mps_pf_out to []
        set mps_pf_index to 0
        while mps_pf_index < length(mps_pf_pending)
            set mps_pf_current to mps_pf_pending[mps_pf_index]
            set mps_pf_index to mps_pf_index + 1
            if mps_pf_current > 1 then
                if is_prime(mps_pf_current) then
                    append("mps_pf_out", mps_pf_current)
                else
                    set mps_pf_divisor to _mps_pollard_rho_budgeted(mps_pf_current)
                    if mps_pf_divisor is mps_pf_current or mps_pf_divisor is 1 then
                        _mps_fail("could not factor value")
                    end
                    set mps_pf_pending to push(mps_pf_pending, mps_pf_divisor)
                    set mps_pf_pending to push(mps_pf_pending, math.floor(mps_pf_current / mps_pf_divisor))
                end
            end
        end
        give back sort(mps_pf_out)
    end
    to is_composite(value)
        set mps_ic_n to _mps_require_whole(value, "value")
        if mps_ic_n < 4 then
            give back no
        end
        give back not is_prime(mps_ic_n)
    end
    to count_primes(limit)
        give back length(prime_sieve(limit))
    end
    to largest_prime_factor(value)
        set mps_lpf_factors to prime_factors(value)
        if length(mps_lpf_factors) is 0 then
            give back nothing
        end
        give back mps_lpf_factors[length(mps_lpf_factors) - 1]
    end
    to is_twin_prime(value)
        set mps_tp_n to _mps_require_whole(value, "value")
        if mps_tp_n > MPS_SAFE_MAX - 2 or mps_tp_n < 0 - MPS_SAFE_MAX + 2 then
            _mps_fail("value must be within two of the safe integer range")
        end
        if not is_prime(mps_tp_n) then
            give back no
        end
        if is_prime(mps_tp_n + 2) or is_prime(mps_tp_n - 2) then
            give back yes
        end
        give back no
    end
    export prime_sieve, sieve_primes, is_prime, next_prime, nth_prime, prime_factors
    export is_composite, count_primes, largest_prime_factor, is_twin_prime
    export MPS_SAFE_MAX, MPS_MAX_SIEVE_LIMIT, MPS_MAX_NTH_POSITION
end
