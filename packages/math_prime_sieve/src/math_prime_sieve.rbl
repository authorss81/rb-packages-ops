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
    constant MPS_RHO_ATTEMPT_STEPS to 50000
    constant MPS_RHO_TOTAL_STEPS to 250000
    constant MPS_TRIAL_FACTOR_STEPS to 2000
    constant MPS_SMALL_PRIMES_LIMIT to 10000
    constant MPS_SMALL_PRIMES_WORK_LIMIT to 200000
    constant MPS_NEXT_PRIME_CANDIDATE_LIMIT to 4096
    set mps_rw_work to 0
    set mps_work_depth to 0
    to _mps_add_pair(pair)
        give back pair[0] + pair[1]
    end
    to _mps_is_unique_group(group)
        give back length(group.items) is 1
    end
    to _mps_group_key(group)
        give back group.key
    end
    to _mps_lower_bound(items, target)
        set mps_lb_low to 0
        set mps_lb_high to length(items)
        while mps_lb_low < mps_lb_high
            set mps_lb_mid to math.floor((mps_lb_low + mps_lb_high) / 2)
            if items[mps_lb_mid] < target then
                set mps_lb_low to mps_lb_mid + 1
            else
                set mps_lb_high to mps_lb_mid
            end
        end
        give back mps_lb_low
    end
    to _mps_upper_bound(items, target)
        set mps_ub_low to 0
        set mps_ub_high to length(items)
        while mps_ub_low < mps_ub_high
            set mps_ub_mid to math.floor((mps_ub_low + mps_ub_high) / 2)
            if items[mps_ub_mid] <= target then
                set mps_ub_low to mps_ub_mid + 1
            else
                set mps_ub_high to mps_ub_mid
            end
        end
        give back mps_ub_low
    end
    set mps_cache_primes to []
    set mps_cache_limit to 0
    to _mps_primes_upper_bound(items, target)
        set mps_pub_low to 0
        set mps_pub_high to length(items)
        while mps_pub_low < mps_pub_high
            set mps_pub_mid to math.floor((mps_pub_low + mps_pub_high) / 2)
            if items[mps_pub_mid] <= target then
                set mps_pub_low to mps_pub_mid + 1
            else
                set mps_pub_high to mps_pub_mid
            end
        end
        give back mps_pub_low
    end
    // Internal tables are rebuilt from literals on every access. Callers can
    // mutate the returned list without aliasing or corrupting module state.
    to _mps_wheel_210()
        give back [1, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 121, 127, 131, 137, 139, 143, 149, 151, 157, 163, 167, 169, 173, 179, 181, 187, 191, 193, 197, 199, 209]
    end
    to _mps_small_primes_table()
        give back [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37]
    end
    to _mps_mr_bases()
        give back [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37]
    end
    to _mps_mr_base_count(value)
        if value < 1373653 then
            give back 2
        end
        if value < 25326001 then
            give back 3
        end
        if value < 3215031751 then
            give back 4
        end
        if value < 2152302898747 then
            give back 5
        end
        if value < 3474749660383 then
            give back 6
        end
        if value < 341550071728321 then
            give back 7
        end
        give back 9
    end
    to _mps_fail(reason)
        // Unconditional runtime failure: never rely on assertions (which a
        // build may strip). to_number on non-numeric text always raises and
        // preserves the namespaced message in the host failure text.
        set mps_fail_reason_text to to_text(reason)
        if starts_with(mps_fail_reason_text, "math_prime_sieve: ") then
            set mps_fail_message to mps_fail_reason_text
        else
            set mps_fail_message to "math_prime_sieve: " + mps_fail_reason_text
        end
        set mps_fail_converted to to_number("x" + mps_fail_message)
        // Structurally non-returning fallback independent of to_number.
        set mps_fail_divisor to 0
        set mps_fail_result to 1 / mps_fail_divisor
        give back mps_fail_result
    end
    to _mps_failure_reason(message)
        // Host failures wrap the namespaced reason text. Extract the raw
        // reason so catch/finally re-fail paths never nest the package prefix.
        set mps_fr_text to to_text(message)
        set mps_fr_marker to "math_prime_sieve: "
        set mps_fr_at to text.index_of(mps_fr_text, mps_fr_marker)
        if mps_fr_at is nothing then
            give back mps_fr_text
        end
        set mps_fr_start to mps_fr_at + length(mps_fr_marker)
        set mps_fr_rest to text.slice(mps_fr_text, mps_fr_start, length(mps_fr_text) - mps_fr_start)
        set mps_fr_suffix to "' as a number"
        set mps_fr_end to text.index_of(mps_fr_rest, mps_fr_suffix)
        if mps_fr_end is nothing then
            give back mps_fr_rest
        end
        give back text.slice(mps_fr_rest, 0, mps_fr_end)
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
        if mps_sp_limit > MPS_SMALL_PRIMES_LIMIT then
            _mps_fail("limit must be at most " + to_text(MPS_SMALL_PRIMES_LIMIT))
        end
        set mps_sp_primes to []
        if mps_sp_limit < 2 then
            give back mps_sp_primes
        end
        append("mps_sp_primes", 2)
        set mps_sp_candidate to 3
        set mps_sp_work to 0
        while mps_sp_candidate <= mps_sp_limit
            set mps_sp_work to mps_sp_work + 1
            if mps_sp_work > MPS_SMALL_PRIMES_WORK_LIMIT then
                _mps_fail("small primes exceeded the work limit")
            end
            set mps_sp_is_prime to yes
            for each mps_sp_factor in mps_sp_primes
                if mps_sp_factor * mps_sp_factor > mps_sp_candidate then
                    break
                end
                set mps_sp_work to mps_sp_work + 1
                if mps_sp_work > MPS_SMALL_PRIMES_WORK_LIMIT then
                    _mps_fail("small primes exceeded the work limit")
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
        set mps_am_first_input to _mps_require_whole(first, "first")
        set mps_am_second_input to _mps_require_whole(second, "second")
        set mps_am_modulus to _mps_require_whole(modulus, "modulus")
        if mps_am_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        set mps_am_first to mps_am_first_input % mps_am_modulus
        if mps_am_first < 0 then
            set mps_am_first to mps_am_first + mps_am_modulus
        end
        set mps_am_second to mps_am_second_input % mps_am_modulus
        if mps_am_second < 0 then
            set mps_am_second to mps_am_second + mps_am_modulus
        end
        if mps_am_first >= mps_am_modulus - mps_am_second then
            give back mps_am_first - (mps_am_modulus - mps_am_second)
        end
        give back mps_am_first + mps_am_second
    end
    to _mps_add_mod_unchecked(first, second, modulus)
        set mps_amu_first to _mps_require_whole(first, "first")
        set mps_amu_second to _mps_require_whole(second, "second")
        set mps_amu_modulus to _mps_require_whole(modulus, "modulus")
        if mps_amu_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        // Normalize defensively so directly imported callers can supply
        // negative or out-of-range operands without breaking the [0, m)
        // result contract.
        set mps_amu_first to mps_amu_first % mps_amu_modulus
        if mps_amu_first < 0 then
            set mps_amu_first to mps_amu_first + mps_amu_modulus
        end
        set mps_amu_second to mps_amu_second % mps_amu_modulus
        if mps_amu_second < 0 then
            set mps_amu_second to mps_amu_second + mps_amu_modulus
        end
        if mps_amu_first >= mps_amu_modulus - mps_amu_second then
            give back mps_amu_first - (mps_amu_modulus - mps_amu_second)
        end
        give back mps_amu_first + mps_amu_second
    end
    to _mps_mul_mod_unchecked(first, second, modulus)
        set mps_mmu_first to _mps_require_whole(first, "first")
        set mps_mmu_second to _mps_require_whole(second, "second")
        set mps_mmu_modulus to _mps_require_whole(modulus, "modulus")
        if mps_mmu_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        // Normalize both operands to a canonical non-negative residue before
        // the exact bigint product so negative inputs never yield a negative
        // remainder.
        set mps_mmu_first to mps_mmu_first % mps_mmu_modulus
        if mps_mmu_first < 0 then
            set mps_mmu_first to mps_mmu_first + mps_mmu_modulus
        end
        set mps_mmu_second to mps_mmu_second % mps_mmu_modulus
        if mps_mmu_second < 0 then
            set mps_mmu_second to mps_mmu_second + mps_mmu_modulus
        end
        // bigint arithmetic is exact arbitrary precision, so a product near
        // 2^106 can never be rounded and reduced incorrectly.
        set mps_mmu_product to bigint.from_number(mps_mmu_first) * bigint.from_number(mps_mmu_second)
        set mps_mmu_remainder to mps_mmu_product % bigint.from_number(mps_mmu_modulus)
        if mps_mmu_remainder < 0 then
            set mps_mmu_remainder to mps_mmu_remainder + bigint.from_number(mps_mmu_modulus)
        end
        give back bigint.to_number(mps_mmu_remainder)
    end
    to _mps_mul_mod(first, second, modulus)
        set mps_mm_first_input to _mps_require_whole(first, "first")
        set mps_mm_second_input to _mps_require_whole(second, "second")
        set mps_mm_modulus to _mps_require_whole(modulus, "modulus")
        if mps_mm_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        set mps_mm_left to mps_mm_first_input % mps_mm_modulus
        if mps_mm_left < 0 then
            set mps_mm_left to mps_mm_left + mps_mm_modulus
        end
        set mps_mm_right to mps_mm_second_input % mps_mm_modulus
        if mps_mm_right < 0 then
            set mps_mm_right to mps_mm_right + mps_mm_modulus
        end
        // Exact binary modular multiplication: every intermediate is reduced
        // modulo the modulus before it can approach the safe-integer ceiling.
        // This avoids decimal context precision entirely.
        give back _mps_mul_mod_unchecked(mps_mm_left, mps_mm_right, mps_mm_modulus)
    end
    to _mps_pow_mod(base, exponent, modulus)
        set mps_pm_base_input to _mps_require_whole(base, "base")
        set mps_pm_exponent_input to _mps_require_whole(exponent, "exponent")
        set mps_pm_modulus to _mps_require_whole(modulus, "modulus")
        if mps_pm_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        if mps_pm_exponent_input < 0 then
            _mps_fail("exponent must be non-negative")
        end
        if mps_pm_modulus is 1 then
            give back 0
        end
        set mps_pm_result to 1
        set mps_pm_base to mps_pm_base_input % mps_pm_modulus
        if mps_pm_base < 0 then
            set mps_pm_base to mps_pm_base + mps_pm_modulus
        end
        set mps_pm_exponent to mps_pm_exponent_input
        while mps_pm_exponent > 0
            if mps_pm_exponent % 2 is 1 then
                set mps_pm_result to _mps_mul_mod_unchecked(mps_pm_result, mps_pm_base, mps_pm_modulus)
            end
            set mps_pm_base to _mps_mul_mod_unchecked(mps_pm_base, mps_pm_base, mps_pm_modulus)
            set mps_pm_exponent to math.floor(mps_pm_exponent / 2)
        end
        give back mps_pm_result
    end
    to _mps_mr_witness(value, base)
        set mps_mw_value to _mps_require_whole(value, "value")
        set mps_mw_base to _mps_require_whole(base, "base")
        if mps_mw_value < 3 then
            give back no
        end
        if mps_mw_base % mps_mw_value is 0 then
            give back no
        end
        set mps_mw_odd to mps_mw_value - 1
        set mps_mw_twos to 0
        while mps_mw_odd % 2 is 0
            set mps_mw_odd to math.floor(mps_mw_odd / 2)
            set mps_mw_twos to mps_mw_twos + 1
        end
        set mps_mw_power to _mps_pow_mod(mps_mw_base, mps_mw_odd, mps_mw_value)
        if mps_mw_power is 1 or mps_mw_power is mps_mw_value - 1 then
            give back no
        end
        set mps_mw_round to 1
        while mps_mw_round < mps_mw_twos
            set mps_mw_power to _mps_mul_mod(mps_mw_power, mps_mw_power, mps_mw_value)
            if mps_mw_power is mps_mw_value - 1 then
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
        set mps_mrb_bases to _mps_mr_bases()
        set mps_mrb_index to 0
        set mps_mrb_count to _mps_mr_base_count(mps_mrb_value)
        while mps_mrb_index < mps_mrb_count
            if _mps_mr_witness(mps_mrb_value, mps_mrb_bases[mps_mrb_index]) then
                give back no
            end
            set mps_mrb_index to mps_mrb_index + 1
        end
        give back yes
    end
    to _mps_validate_budget(budget)
        if not is_record(budget) then
            _mps_fail("budget must be a record")
        end
        if not ("used" is in keys(budget)) then
            _mps_fail("budget.used must be a whole number")
        end
        if not ("limit" is in keys(budget)) then
            _mps_fail("budget.limit must be a whole number")
        end
        if not ("rho_used" is in keys(budget)) then
            _mps_fail("budget.rho_used must be a whole number")
        end
        set mps_vb_used to _mps_require_whole(budget.used, "budget.used")
        set mps_vb_limit to _mps_require_whole(budget.limit, "budget.limit")
        set mps_vb_rho to _mps_require_whole(budget.rho_used, "budget.rho_used")
        if mps_vb_used < 0 then
            _mps_fail("budget.used must be non-negative")
        end
        if mps_vb_limit < 0 then
            _mps_fail("budget.limit must be non-negative")
        end
        if mps_vb_rho < 0 then
            _mps_fail("budget.rho_used must be non-negative")
        end
        if mps_vb_rho > mps_vb_used then
            _mps_fail("budget.rho_used must not exceed budget.used")
        end
        if mps_vb_used > mps_vb_limit then
            _mps_fail("budget.used must not exceed budget.limit")
        end
        give back {used: mps_vb_used, limit: mps_vb_limit, rho_used: mps_vb_rho}
    end
    to _mps_budget_charge_unchecked(budget, amount)
        set mps_bcu_budget to _mps_validate_budget(budget)
        set mps_bcu_amount to _mps_require_whole(amount, "amount")
        if mps_bcu_amount < 0 then
            _mps_fail("amount must be non-negative")
        end
        if mps_bcu_amount > mps_bcu_budget.limit - mps_bcu_budget.used then
            _mps_fail("factorization exceeded the work limit")
        end
        give back {used: mps_bcu_budget.used + mps_bcu_amount, limit: mps_bcu_budget.limit, rho_used: mps_bcu_budget.rho_used}
    end
    to _mps_pow_mod_budgeted(base, exponent, modulus, budget)
        set mps_pmb_base_input to _mps_require_whole(base, "base")
        set mps_pmb_exponent_input to _mps_require_whole(exponent, "exponent")
        set mps_pmb_modulus to _mps_require_whole(modulus, "modulus")
        set mps_pmb_budget to _mps_validate_budget(budget)
        if mps_pmb_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        if mps_pmb_exponent_input < 0 then
            _mps_fail("exponent must be non-negative")
        end
        if mps_pmb_modulus is 1 then
            give back {value: 0, budget: mps_pmb_budget}
        end
        set mps_pmb_result to 1
        set mps_pmb_base to mps_pmb_base_input % mps_pmb_modulus
        if mps_pmb_base < 0 then
            set mps_pmb_base to mps_pmb_base + mps_pmb_modulus
        end
        set mps_pmb_exponent to mps_pmb_exponent_input
        while mps_pmb_exponent > 0
            if mps_pmb_exponent % 2 is 1 then
                set mps_pmb_budget to _mps_budget_charge_unchecked(mps_pmb_budget, 1)
                set mps_pmb_result to _mps_mul_mod_unchecked(mps_pmb_result, mps_pmb_base, mps_pmb_modulus)
            end
            set mps_pmb_budget to _mps_budget_charge_unchecked(mps_pmb_budget, 1)
            set mps_pmb_base to _mps_mul_mod_unchecked(mps_pmb_base, mps_pmb_base, mps_pmb_modulus)
            set mps_pmb_exponent to math.floor(mps_pmb_exponent / 2)
        end
        give back {value: mps_pmb_result, budget: mps_pmb_budget}
    end
    to _mps_mr_witness_budgeted(value, base, budget)
        set mps_mwb_value to _mps_require_whole(value, "value")
        set mps_mwb_base to _mps_require_whole(base, "base")
        set mps_mwb_budget to _mps_validate_budget(budget)
        if mps_mwb_value < 3 then
            give back {witness: no, budget: mps_mwb_budget}
        end
        if mps_mwb_base % mps_mwb_value is 0 then
            give back {witness: no, budget: mps_mwb_budget}
        end
        set mps_mwb_odd to mps_mwb_value - 1
        set mps_mwb_twos to 0
        while mps_mwb_odd % 2 is 0
            set mps_mwb_odd to math.floor(mps_mwb_odd / 2)
            set mps_mwb_twos to mps_mwb_twos + 1
        end
        set mps_mwb_power_result to _mps_pow_mod_budgeted(mps_mwb_base, mps_mwb_odd, mps_mwb_value, mps_mwb_budget)
        set mps_mwb_budget to mps_mwb_power_result.budget
        set mps_mwb_power to mps_mwb_power_result.value
        if mps_mwb_power is 1 or mps_mwb_power is mps_mwb_value - 1 then
            give back {witness: no, budget: mps_mwb_budget}
        end
        set mps_mwb_round to 1
        while mps_mwb_round < mps_mwb_twos
            set mps_mwb_budget to _mps_budget_charge_unchecked(mps_mwb_budget, 1)
            set mps_mwb_power to _mps_mul_mod_unchecked(mps_mwb_power, mps_mwb_power, mps_mwb_value)
            if mps_mwb_power is mps_mwb_value - 1 then
                give back {witness: no, budget: mps_mwb_budget}
            end
            if mps_mwb_power is 1 then
                give back {witness: yes, budget: mps_mwb_budget}
            end
            set mps_mwb_round to mps_mwb_round + 1
        end
        give back {witness: yes, budget: mps_mwb_budget}
    end
    to _mps_miller_rabin_budgeted(value, budget)
        set mps_mrbb_value to _mps_require_whole(value, "value")
        set mps_mrbb_budget to _mps_validate_budget(budget)
        if mps_mrbb_value < 2 then
            give back {prime: no, budget: mps_mrbb_budget}
        end
        set mps_mrbb_bases to _mps_mr_bases()
        set mps_mrbb_index to 0
        set mps_mrbb_count to _mps_mr_base_count(mps_mrbb_value)
        while mps_mrbb_index < mps_mrbb_count
            set mps_mrbb_result to _mps_mr_witness_budgeted(mps_mrbb_value, mps_mrbb_bases[mps_mrbb_index], mps_mrbb_budget)
            set mps_mrbb_budget to mps_mrbb_result.budget
            if mps_mrbb_result.witness then
                give back {prime: no, budget: mps_mrbb_budget}
            end
            set mps_mrbb_index to mps_mrbb_index + 1
        end
        give back {prime: yes, budget: mps_mrbb_budget}
    end
    to _mps_gcd(first, second)
        set mps_gc_first to _mps_require_whole(first, "first")
        if mps_gc_first < 0 then
            set mps_gc_first to 0 - mps_gc_first
        end
        set mps_gc_second to _mps_require_whole(second, "second")
        if mps_gc_second < 0 then
            set mps_gc_second to 0 - mps_gc_second
        end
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
    to _mps_rho_step_unchecked(value, increment, modulus)
        set mps_rsu_value to _mps_require_whole(value, "value")
        set mps_rsu_increment to _mps_require_whole(increment, "increment")
        set mps_rsu_modulus to _mps_require_whole(modulus, "modulus")
        if mps_rsu_modulus < 1 then
            _mps_fail("modulus must be at least 1")
        end
        // Normalize both inputs so the unchecked rho step always returns a
        // canonical residue in [0, modulus), even when invocations pass
        // negative values or an unreduced increment.
        set mps_rsu_value to mps_rsu_value % mps_rsu_modulus
        if mps_rsu_value < 0 then
            set mps_rsu_value to mps_rsu_value + mps_rsu_modulus
        end
        set mps_rsu_increment to mps_rsu_increment % mps_rsu_modulus
        if mps_rsu_increment < 0 then
            set mps_rsu_increment to mps_rsu_increment + mps_rsu_modulus
        end
        set mps_rsu_product to bigint.from_number(mps_rsu_value) * bigint.from_number(mps_rsu_value)
        set mps_rsu_squared to bigint.to_number(mps_rsu_product % bigint.from_number(mps_rsu_modulus))
        if mps_rsu_squared < 0 then
            set mps_rsu_squared to mps_rsu_squared + mps_rsu_modulus
        end
        set mps_rsu_sum to _mps_add_mod_unchecked(mps_rsu_squared, mps_rsu_increment, mps_rsu_modulus)
        give back mps_rsu_sum
    end
    to _mps_work_used()
        give back mps_rw_work
    end
    to _mps_work_begin()
        // Top-level calls reset the compatibility telemetry to zero. Nested
        // reentrant calls leave the outer call's telemetry untouched until the
        // outer call finishes.
        if mps_work_depth is 0 then
            set mps_rw_work to 0
        end
        set mps_work_depth to mps_work_depth + 1
    end
    to _mps_work_end(work, succeeded)
        if mps_work_depth > 0 then
            set mps_work_depth to mps_work_depth - 1
        end
        if mps_work_depth is 0 and succeeded then
            set mps_rw_work to work
        end
    end
    to _mps_rho_take_step_unchecked(budget)
        set mps_rts_budget to _mps_validate_budget(budget)
        if mps_rts_budget.used >= mps_rts_budget.limit then
            _mps_fail("factorization exceeded the work limit")
        end
        give back {used: mps_rts_budget.used + 1, limit: mps_rts_budget.limit, rho_used: mps_rts_budget.rho_used + 1}
    end
    to _mps_rho_take_step(budget)
        give back _mps_rho_take_step_unchecked(_mps_validate_budget(budget))
    end
    to _mps_pollard_rho_core(value, budget)
        set mps_rh_budget to _mps_validate_budget(budget)
        set mps_rh_value to _mps_require_whole(value, "value")
        if mps_rh_value < 2 then
            _mps_fail("value must be at least 2")
        end
        if mps_rh_value % 2 is 0 then
            give back {factor: 2, budget: mps_rh_budget}
        end
        if mps_rh_value % 3 is 0 then
            give back {factor: 3, budget: mps_rh_budget}
        end
        set mps_rh_root to _mps_integer_sqrt(mps_rh_value)
        if mps_rh_root * mps_rh_root is mps_rh_value then
            give back {factor: mps_rh_root, budget: mps_rh_budget}
        end
        // Extract small prime divisors directly so large composites with
        // small factors never depend on rho cycle alignment.
        for each mps_rh_small in _mps_small_primes_table()
            if mps_rh_small >= 5 and mps_rh_value % mps_rh_small is 0 and mps_rh_small is not mps_rh_value then
                give back {factor: mps_rh_small, budget: mps_rh_budget}
            end
        end
        set mps_rh_attempt to 1
        set mps_rh_found to no
        set mps_rh_factor to 0
        while mps_rh_attempt <= MPS_RHO_ATTEMPTS and mps_rh_found is no and mps_rh_budget.used < mps_rh_budget.limit
            set mps_rh_constant to mps_rh_attempt
            set mps_rh_y to 2
            set mps_rh_round to 1
            set mps_rh_product to 1
            set mps_rh_divisor to 1
            set mps_rh_saved to mps_rh_y
            set mps_rh_x to mps_rh_y
            set mps_rh_attempt_work to 0
            while mps_rh_divisor is 1 and mps_rh_attempt_work < MPS_RHO_ATTEMPT_STEPS and mps_rh_budget.used < mps_rh_budget.limit
                set mps_rh_x to mps_rh_y
                set mps_rh_index to 0
                while mps_rh_index < mps_rh_round and mps_rh_attempt_work < MPS_RHO_ATTEMPT_STEPS and mps_rh_budget.used < mps_rh_budget.limit
                    if mps_rh_budget.used >= mps_rh_budget.limit then
                        _mps_fail("factorization exceeded the work limit")
                    end
                    set mps_rh_budget to {used: mps_rh_budget.used + 1, limit: mps_rh_budget.limit, rho_used: mps_rh_budget.rho_used + 1}
                    set mps_rh_attempt_work to mps_rh_attempt_work + 1
                    set mps_rh_y_squared to bigint.to_number((bigint.from_number(mps_rh_y) * bigint.from_number(mps_rh_y)) % bigint.from_number(mps_rh_value))
                    if mps_rh_y_squared >= mps_rh_value - mps_rh_constant then
                        set mps_rh_y to mps_rh_y_squared - (mps_rh_value - mps_rh_constant)
                    else
                        set mps_rh_y to mps_rh_y_squared + mps_rh_constant
                    end
                    set mps_rh_index to mps_rh_index + 1
                end
                set mps_rh_offset to 0
                while mps_rh_offset < mps_rh_round and mps_rh_divisor is 1 and mps_rh_attempt_work < MPS_RHO_ATTEMPT_STEPS and mps_rh_budget.used < mps_rh_budget.limit
                    set mps_rh_saved to mps_rh_y
                    set mps_rh_batch to MPS_RHO_BATCH
                    if mps_rh_round - mps_rh_offset < mps_rh_batch then
                        set mps_rh_batch to mps_rh_round - mps_rh_offset
                    end
                    set mps_rh_remaining_attempt to MPS_RHO_ATTEMPT_STEPS - mps_rh_attempt_work
                    if mps_rh_batch > mps_rh_remaining_attempt then
                        set mps_rh_batch to mps_rh_remaining_attempt
                    end
                    set mps_rh_remaining_total to mps_rh_budget.limit - mps_rh_budget.used
                    if mps_rh_batch > mps_rh_remaining_total then
                        set mps_rh_batch to mps_rh_remaining_total
                    end
                    set mps_rh_index to 0
                    while mps_rh_index < mps_rh_batch
                        if mps_rh_budget.used >= mps_rh_budget.limit then
                            _mps_fail("factorization exceeded the work limit")
                        end
                        set mps_rh_budget to {used: mps_rh_budget.used + 1, limit: mps_rh_budget.limit, rho_used: mps_rh_budget.rho_used + 1}
                        set mps_rh_attempt_work to mps_rh_attempt_work + 1
                        set mps_rh_y_squared to bigint.to_number((bigint.from_number(mps_rh_y) * bigint.from_number(mps_rh_y)) % bigint.from_number(mps_rh_value))
                        if mps_rh_y_squared >= mps_rh_value - mps_rh_constant then
                            set mps_rh_y to mps_rh_y_squared - (mps_rh_value - mps_rh_constant)
                        else
                            set mps_rh_y to mps_rh_y_squared + mps_rh_constant
                        end
                        if mps_rh_x >= mps_rh_y then
                            set mps_rh_difference to mps_rh_x - mps_rh_y
                        else
                            set mps_rh_difference to mps_rh_y - mps_rh_x
                        end
                        set mps_rh_product to bigint.to_number((bigint.from_number(mps_rh_product) * bigint.from_number(mps_rh_difference)) % bigint.from_number(mps_rh_value))
                        set mps_rh_index to mps_rh_index + 1
                    end
                    set mps_rh_divisor to _mps_gcd(mps_rh_product, mps_rh_value)
                    set mps_rh_offset to mps_rh_offset + mps_rh_batch
                end
                set mps_rh_round to mps_rh_round * 2
            end
            if mps_rh_divisor is mps_rh_value then
                set mps_rh_divisor to 1
                set mps_rh_y to mps_rh_saved
                set mps_rh_fallback to 0
                while mps_rh_divisor is 1 and mps_rh_fallback < MPS_RHO_ATTEMPT_STEPS and mps_rh_attempt_work < MPS_RHO_ATTEMPT_STEPS and mps_rh_budget.used < mps_rh_budget.limit
                    if mps_rh_budget.used >= mps_rh_budget.limit then
                        _mps_fail("factorization exceeded the work limit")
                    end
                    set mps_rh_budget to {used: mps_rh_budget.used + 1, limit: mps_rh_budget.limit, rho_used: mps_rh_budget.rho_used + 1}
                    set mps_rh_attempt_work to mps_rh_attempt_work + 1
                    set mps_rh_fallback to mps_rh_fallback + 1
                    set mps_rh_y_squared to bigint.to_number((bigint.from_number(mps_rh_y) * bigint.from_number(mps_rh_y)) % bigint.from_number(mps_rh_value))
                    if mps_rh_y_squared >= mps_rh_value - mps_rh_constant then
                        set mps_rh_y to mps_rh_y_squared - (mps_rh_value - mps_rh_constant)
                    else
                        set mps_rh_y to mps_rh_y_squared + mps_rh_constant
                    end
                    if mps_rh_x >= mps_rh_y then
                        set mps_rh_difference to mps_rh_x - mps_rh_y
                    else
                        set mps_rh_difference to mps_rh_y - mps_rh_x
                    end
                    set mps_rh_divisor to _mps_gcd(mps_rh_difference, mps_rh_value)
                end
            end
            if mps_rh_divisor is not 1 and mps_rh_divisor is not mps_rh_value then
                set mps_rh_found to yes
                set mps_rh_factor to mps_rh_divisor
            else
                set mps_rh_attempt to mps_rh_attempt + 1
            end
        end
        if mps_rh_found then
            give back {factor: mps_rh_factor, budget: mps_rh_budget}
        end
        _mps_fail("factorization exceeded the work limit")
        give back {factor: mps_rh_value, budget: mps_rh_budget}
    end
    to _mps_pollard_rho_budgeted(value)
        _mps_work_begin()
        set mps_prb_success to no
        set mps_prb_worked to 0
        set mps_prb_factor to 0
        set mps_prb_caught to no
        set mps_prb_failure to ""
        try
            set mps_prb_budget to {used: 0, limit: MPS_RHO_TOTAL_STEPS, rho_used: 0}
            set mps_prb_result to _mps_pollard_rho_core(value, mps_prb_budget)
            set mps_prb_factor to mps_prb_result.factor
            set mps_prb_worked to mps_prb_result.budget.rho_used
            set mps_prb_success to yes
        catch error of Runtime failure
            set mps_prb_caught to yes
            set mps_prb_failure to failure.message
        finally
            _mps_work_end(mps_prb_worked, mps_prb_success)
        end
        if mps_prb_caught then
            _mps_fail(_mps_failure_reason(mps_prb_failure))
        end
        give back mps_prb_factor
    end
    to _mps_pollard_rho(value)
        give back _mps_pollard_rho_budgeted(value)
    end
    to is_prime(value)
        set mps_ip_n to _mps_require_whole(value, "value")
        if mps_ip_n < 2 then
            give back no
        end
        for each mps_ip_small in _mps_small_primes_table()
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
                if mps_ip_steps > 2000 then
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
        if mps_ps_limit < 11 then
            set mps_ps_small to [2]
            if mps_ps_limit >= 3 then
                append("mps_ps_small", 3)
            end
            if mps_ps_limit >= 5 then
                append("mps_ps_small", 5)
            end
            if mps_ps_limit >= 7 then
                append("mps_ps_small", 7)
            end
            give back mps_ps_small
        end
        if mps_ps_limit <= mps_cache_limit then
            give back take(mps_cache_primes, _mps_primes_upper_bound(mps_cache_primes, mps_ps_limit))
        end
        // Geometric cache growth: nearby increasing limits reuse the cached
        // sieve instead of rebuilding on every call. Growth starts with a
        // small bucket and doubles the covered range up to the hard cap.
        // Returned lists are copies, so callers cannot corrupt the cache.
        set mps_ps_target to mps_ps_limit
        set mps_ps_grown to 1024
        if mps_cache_limit > 0 then
            set mps_ps_grown to mps_cache_limit * 2
        end
        if mps_ps_grown < 1024 then
            set mps_ps_grown to 1024
        end
        if mps_ps_grown > MPS_MAX_SIEVE_LIMIT then
            set mps_ps_grown to MPS_MAX_SIEVE_LIMIT
        end
        if mps_ps_target < mps_ps_grown then
            set mps_ps_target to mps_ps_grown
        end
        if mps_ps_target > MPS_MAX_SIEVE_LIMIT then
            set mps_ps_target to MPS_MAX_SIEVE_LIMIT
        end
        // Wheel-210 candidate generation: only residues coprime to 2*3*5*7
        // are candidate primes. Built-in product/map constructs the candidate
        // list in bulk, and groupby computes the set difference against the
        // composite marks.
        set mps_ps_root to _mps_integer_sqrt(mps_ps_target)
        set mps_ps_base to _mps_small_primes(mps_ps_root)
        set mps_ps_wheel to _mps_wheel_210()
        set mps_ps_blocks to []
        set mps_ps_block to 0
        while mps_ps_block <= mps_ps_target
            append("mps_ps_blocks", mps_ps_block)
            set mps_ps_block to mps_ps_block + 210
        end
        set mps_ps_all to map(product(mps_ps_blocks, mps_ps_wheel), _mps_add_pair)
        set mps_ps_start to _mps_lower_bound(mps_ps_all, 8)
        set mps_ps_end to _mps_upper_bound(mps_ps_all, mps_ps_target)
        set mps_ps_candidates to take(skip(mps_ps_all, mps_ps_start), mps_ps_end - mps_ps_start)
        set mps_ps_candidate_count to length(mps_ps_candidates)
        set mps_ps_marks to []
        for each mps_ps_factor in mps_ps_base
            if mps_ps_factor >= 11 then
                set mps_ps_kmax to math.floor(mps_ps_target / mps_ps_factor)
                set mps_ps_start_at to _mps_lower_bound(mps_ps_candidates, mps_ps_factor)
                set mps_ps_end_at to _mps_upper_bound(mps_ps_candidates, mps_ps_kmax)
                if mps_ps_end_at > mps_ps_start_at then
                    // Capture the factor in a call-local closure instead of a
                    // module-global, keeping concurrent/reentrant sieves
                    // isolated from one another.
                    set mps_ps_factor_local to mps_ps_factor
                    set mps_ps_scaled to map(take(skip(mps_ps_candidates, mps_ps_start_at), mps_ps_end_at - mps_ps_start_at), to (mps_ps_mark_value) give back mps_ps_factor_local * mps_ps_mark_value end)
                    set mps_ps_marks to chain(mps_ps_marks, mps_ps_scaled)
                end
            end
        end
        set mps_ps_groups to groupby(chain(mps_ps_candidates, mps_ps_marks))
        set mps_ps_unique to filter(mps_ps_groups, _mps_is_unique_group)
        set mps_ps_wheel_primes to map(mps_ps_unique, _mps_group_key)
        set mps_ps_primes to chain([2, 3, 5, 7], mps_ps_wheel_primes)
        set mps_cache_primes to mps_ps_primes
        set mps_cache_limit to mps_ps_target
        give back take(mps_ps_primes, _mps_primes_upper_bound(mps_ps_primes, mps_ps_limit))
    end
    to _mps_sieve_cache_info()
        give back {limit: mps_cache_limit, count: length(mps_cache_primes)}
    end
    to sieve_primes(limit)
        give back prime_sieve(limit)
    end
    to _mps_next_prime_bounded(value, candidate_budget)
        set mps_np_n to _mps_require_whole(value, "value")
        set mps_np_budget to _mps_require_whole(candidate_budget, "candidate budget")
        if mps_np_budget < 1 then
            _mps_fail("candidate budget must be at least 1")
        end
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
        set mps_np_checked to 0
        set mps_np_found to no
        while mps_np_found is no
            if mps_np_checked >= mps_np_budget then
                _mps_fail("next prime exceeded the candidate budget")
            end
            set mps_np_checked to mps_np_checked + 1
            if is_prime(mps_np_candidate) then
                set mps_np_found to yes
            else
                if mps_np_candidate % 6 is 1 then
                    set mps_np_candidate to mps_np_candidate + 4
                else
                    set mps_np_candidate to mps_np_candidate + 2
                end
                if mps_np_candidate > MPS_SAFE_MAX then
                    _mps_fail("next prime exceeds the safe integer range")
                end
            end
        end
        give back mps_np_candidate
    end
    to next_prime(value)
        give back _mps_next_prime_bounded(value, MPS_NEXT_PRIME_CANDIDATE_LIMIT)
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
    to _mps_prime_factors_impl(value)
        set mps_pfi_n to _mps_require_whole(value, "value")
        if mps_pfi_n < 1 then
            _mps_fail("value must be a positive whole number")
        end
        if mps_pfi_n is 1 then
            give back {factors: [], work: 0}
        end
        // One cumulative budget covers trial division, Miller-Rabin, and rho.
        set mps_pfi_budget to {used: 0, limit: MPS_RHO_TOTAL_STEPS, rho_used: 0}
        set mps_pfi_out to []
        if mps_pfi_n <= MPS_TRIAL_FACTOR_LIMIT then
            set mps_pfi_remaining to mps_pfi_n
            while mps_pfi_remaining % 2 is 0 and mps_pfi_remaining >= 2
                set mps_pfi_budget to _mps_budget_charge_unchecked(mps_pfi_budget, 1)
                append("mps_pfi_out", 2)
                set mps_pfi_remaining to math.floor(mps_pfi_remaining / 2)
            end
            set mps_pfi_divisor to 3
            while mps_pfi_divisor * mps_pfi_divisor <= mps_pfi_remaining and mps_pfi_budget.used < MPS_TRIAL_FACTOR_STEPS and mps_pfi_budget.used < mps_pfi_budget.limit
                set mps_pfi_budget to _mps_budget_charge_unchecked(mps_pfi_budget, 1)
                while mps_pfi_remaining % mps_pfi_divisor is 0
                    set mps_pfi_budget to _mps_budget_charge_unchecked(mps_pfi_budget, 1)
                    append("mps_pfi_out", mps_pfi_divisor)
                    set mps_pfi_remaining to math.floor(mps_pfi_remaining / mps_pfi_divisor)
                end
                set mps_pfi_divisor to mps_pfi_divisor + 2
            end
            if mps_pfi_divisor * mps_pfi_divisor > mps_pfi_remaining then
                if mps_pfi_remaining > 1 then
                    append("mps_pfi_out", mps_pfi_remaining)
                end
                give back {factors: mps_pfi_out, work: mps_pfi_budget.used}
            end
            set mps_pfi_pending to [mps_pfi_remaining]
        else
            set mps_pfi_pending to [mps_pfi_n]
        end
        set mps_pfi_index to 0
        while mps_pfi_index < length(mps_pfi_pending)
            set mps_pfi_current to mps_pfi_pending[mps_pfi_index]
            set mps_pfi_index to mps_pfi_index + 1
            if mps_pfi_current > 1 then
                set mps_pfi_mr to _mps_miller_rabin_budgeted(mps_pfi_current, mps_pfi_budget)
                set mps_pfi_budget to mps_pfi_mr.budget
                if mps_pfi_mr.prime then
                    append("mps_pfi_out", mps_pfi_current)
                else
                    set mps_pfi_result to _mps_pollard_rho_core(mps_pfi_current, mps_pfi_budget)
                    set mps_pfi_budget to mps_pfi_result.budget
                    set mps_pfi_divisor to mps_pfi_result.factor
                    if mps_pfi_divisor is mps_pfi_current or mps_pfi_divisor is 1 then
                        _mps_fail("could not factor value")
                    end
                    set mps_pfi_pending to push(mps_pfi_pending, mps_pfi_divisor)
                    set mps_pfi_pending to push(mps_pfi_pending, math.floor(mps_pfi_current / mps_pfi_divisor))
                end
            end
        end
        give back {factors: sort(mps_pfi_out), work: mps_pfi_budget.used}
    end
    to prime_factors(value)
        _mps_work_begin()
        set mps_pf_success to no
        set mps_pf_factors to []
        set mps_pf_worked to 0
        set mps_pf_caught to no
        set mps_pf_failure to ""
        try
            set mps_pf_outcome to _mps_prime_factors_impl(value)
            set mps_pf_factors to mps_pf_outcome.factors
            set mps_pf_worked to mps_pf_outcome.work
            set mps_pf_success to yes
        catch error of Runtime failure
            set mps_pf_caught to yes
            set mps_pf_failure to failure.message
        finally
            _mps_work_end(mps_pf_worked, mps_pf_success)
        end
        if mps_pf_caught then
            _mps_fail(_mps_failure_reason(mps_pf_failure))
        end
        give back mps_pf_factors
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
