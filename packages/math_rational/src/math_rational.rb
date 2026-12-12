// math_rational — pure Redblue rational arithmetic.
//
// A rational value is a record with numerator and denominator fields. The
// public functions also accept a two-element list [numerator, denominator],
// a record using the short fields {num, den}, or a whole number. Every result
// is returned in canonical form: the denominator is positive, the fraction is
// fully reduced, zero is 0/1, and the sign lives on the numerator.
//
// All arithmetic is done with Redblue numbers and math.floor, so there are no
// C or Rust FFI shims. Redblue numbers are IEEE-754 doubles, so every input
// must be a whole number in the safe integer range. Arithmetic that would
// exceed that range raises a runtime error instead of returning a corrupted
// rational. Invalid inputs fail through Redblue's normal try/catch mechanism.
module math_rational
    constant MR_SAFE_MAX to 9007199254740991
    constant MR_LIMB_BASE to 67108864
    to _mr_fail(reason)
        assert(no, "math_rational: " + reason)
    end
    to _mr_abs(value)
        if value < 0 then
            give back 0 - value
        end
        give back value
    end
    to _mr_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mr_require_whole(value, label)
        if not is_number(value) then
            give back _mr_fail(label + " must be a number")
        end
        if not _mr_is_finite(value) then
            give back _mr_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            give back _mr_fail(label + " must be a whole number")
        end
        if value > MR_SAFE_MAX or value < 0 - MR_SAFE_MAX then
            give back _mr_fail(label + " must be within the safe integer range")
        end
        give back value
    end
    to _mr_list_set(values, index, value)
        set mr_ls_out to []
        set mr_ls_position to 0
        for each mr_ls_item in values
            if mr_ls_position is index then
                set mr_ls_out to push(mr_ls_out, value)
            else
                set mr_ls_out to push(mr_ls_out, mr_ls_item)
            end
            set mr_ls_position to mr_ls_position + 1
        end
        give back mr_ls_out
    end
    to _mr_udigits(value)
        set mr_ud_remaining to _mr_abs(_mr_require_whole(value, "limb value"))
        set mr_ud_out to []
        if mr_ud_remaining is 0 then
            give back [0]
        end
        while mr_ud_remaining > 0
            set mr_ud_high to math.floor(mr_ud_remaining / MR_LIMB_BASE)
            set mr_ud_out to push(mr_ud_out, mr_ud_remaining - mr_ud_high * MR_LIMB_BASE)
            set mr_ud_remaining to mr_ud_high
        end
        give back mr_ud_out
    end
    to _mr_udigits_trim(digits)
        if not is_list(digits) then
            give back _mr_fail("limb digits must be a list")
        end
        if length(digits) is 0 then
            give back _mr_fail("limb digits must not be empty")
        end
        set mr_ut_size to length(digits)
        while mr_ut_size > 1
            if digits[mr_ut_size - 1] is not 0 then
                break
            end
            set mr_ut_size to mr_ut_size - 1
        end
        set mr_ut_out to []
        set mr_ut_index to 0
        while mr_ut_index < mr_ut_size
            set mr_ut_out to push(mr_ut_out, digits[mr_ut_index])
            set mr_ut_index to mr_ut_index + 1
        end
        give back mr_ut_out
    end
    to _mr_udigits_validate(digits, label)
        if not is_list(digits) then
            give back _mr_fail(label + " limb input must be a list")
        end
        if length(digits) is 0 then
            give back _mr_fail(label + " limb input must not be empty")
        end
        set mr_uv_index to 0
        while mr_uv_index < length(digits)
            set mr_uv_digit to _mr_require_whole(digits[mr_uv_index], label + " limb digit")
            if mr_uv_digit < 0 or mr_uv_digit >= MR_LIMB_BASE then
                give back _mr_fail(label + " limb digit must be between 0 and " + to_text(MR_LIMB_BASE - 1))
            end
            set mr_uv_index to mr_uv_index + 1
        end
        give back yes
    end
    to _mr_udigits_compare(first, second)
        set mr_uc_a to _mr_udigits_trim(first)
        set mr_uc_b to _mr_udigits_trim(second)
        if length(mr_uc_a) < length(mr_uc_b) then
            give back 0 - 1
        end
        if length(mr_uc_a) > length(mr_uc_b) then
            give back 1
        end
        set mr_uc_index to length(mr_uc_a) - 1
        while mr_uc_index >= 0
            if mr_uc_a[mr_uc_index] < mr_uc_b[mr_uc_index] then
                give back 0 - 1
            end
            if mr_uc_a[mr_uc_index] > mr_uc_b[mr_uc_index] then
                give back 1
            end
            set mr_uc_index to mr_uc_index - 1
        end
        give back 0
    end
    to _mr_udigits_multiply(first, second)
        set mr_um_a to _mr_udigits_trim(first)
        set mr_um_b to _mr_udigits_trim(second)
        set mr_um_size to length(mr_um_a) + length(mr_um_b) + 1
        set mr_um_out to []
        set mr_um_fill to 0
        while mr_um_fill < mr_um_size
            set mr_um_out to push(mr_um_out, 0)
            set mr_um_fill to mr_um_fill + 1
        end
        set mr_um_i to 0
        while mr_um_i < length(mr_um_a)
            set mr_um_carry to 0
            set mr_um_j to 0
            while mr_um_j < length(mr_um_b)
                set mr_um_position to mr_um_i + mr_um_j
                set mr_um_value to mr_um_out[mr_um_position] + mr_um_a[mr_um_i] * mr_um_b[mr_um_j] + mr_um_carry
                set mr_um_high to math.floor(mr_um_value / MR_LIMB_BASE)
                set mr_um_out to _mr_list_set(mr_um_out, mr_um_position, mr_um_value - mr_um_high * MR_LIMB_BASE)
                set mr_um_carry to mr_um_high
                set mr_um_j to mr_um_j + 1
            end
            set mr_um_position to mr_um_i + length(mr_um_b)
            while mr_um_carry > 0
                set mr_um_value to mr_um_out[mr_um_position] + mr_um_carry
                set mr_um_high to math.floor(mr_um_value / MR_LIMB_BASE)
                set mr_um_out to _mr_list_set(mr_um_out, mr_um_position, mr_um_value - mr_um_high * MR_LIMB_BASE)
                set mr_um_carry to mr_um_high
                set mr_um_position to mr_um_position + 1
            end
            set mr_um_i to mr_um_i + 1
        end
        give back _mr_udigits_trim(mr_um_out)
    end
    to _mr_udigits_add(first, second)
        set mr_ua_a to _mr_udigits_trim(first)
        set mr_ua_b to _mr_udigits_trim(second)
        set mr_ua_size to length(mr_ua_a)
        if length(mr_ua_b) > mr_ua_size then
            set mr_ua_size to length(mr_ua_b)
        end
        set mr_ua_out to []
        set mr_ua_carry to 0
        set mr_ua_index to 0
        while mr_ua_index < mr_ua_size or mr_ua_carry > 0
            set mr_ua_left to 0
            if mr_ua_index < length(mr_ua_a) then
                set mr_ua_left to mr_ua_a[mr_ua_index]
            end
            set mr_ua_right to 0
            if mr_ua_index < length(mr_ua_b) then
                set mr_ua_right to mr_ua_b[mr_ua_index]
            end
            set mr_ua_sum to mr_ua_left + mr_ua_right + mr_ua_carry
            set mr_ua_high to math.floor(mr_ua_sum / MR_LIMB_BASE)
            set mr_ua_out to push(mr_ua_out, mr_ua_sum - mr_ua_high * MR_LIMB_BASE)
            set mr_ua_carry to mr_ua_high
            set mr_ua_index to mr_ua_index + 1
        end
        give back _mr_udigits_trim(mr_ua_out)
    end
    to _mr_udigits_sub(first, second)
        set mr_us_a to _mr_udigits_trim(first)
        set mr_us_b to _mr_udigits_trim(second)
        if _mr_udigits_compare(mr_us_a, mr_us_b) < 0 then
            give back _mr_fail("limb subtraction underflow")
        end
        set mr_us_out to []
        set mr_us_borrow to 0
        set mr_us_index to 0
        while mr_us_index < length(mr_us_a)
            set mr_us_left to mr_us_a[mr_us_index]
            set mr_us_right to 0
            if mr_us_index < length(mr_us_b) then
                set mr_us_right to mr_us_b[mr_us_index]
            end
            set mr_us_difference to mr_us_left - mr_us_right - mr_us_borrow
            if mr_us_difference < 0 then
                set mr_us_difference to mr_us_difference + MR_LIMB_BASE
                set mr_us_borrow to 1
            else
                set mr_us_borrow to 0
            end
            set mr_us_out to push(mr_us_out, mr_us_difference)
            set mr_us_index to mr_us_index + 1
        end
        give back _mr_udigits_trim(mr_us_out)
    end
    to _mr_signed_add_limbs(first, first_sign, second, second_sign)
        set mr_sl_a to _mr_udigits_trim(first)
        set mr_sl_b to _mr_udigits_trim(second)
        set mr_sl_order to _mr_udigits_compare(mr_sl_a, mr_sl_b)
        if mr_sl_order is 0 then
            if first_sign is second_sign then
                give back {limbs: _mr_udigits_add(mr_sl_a, mr_sl_b), sign: first_sign}
            end
            give back {limbs: [0], sign: 1}
        end
        if mr_sl_order > 0 then
            set mr_sl_big to mr_sl_a
            set mr_sl_big_sign to first_sign
            set mr_sl_small to mr_sl_b
            set mr_sl_small_sign to second_sign
        else
            set mr_sl_big to mr_sl_b
            set mr_sl_big_sign to second_sign
            set mr_sl_small to mr_sl_a
            set mr_sl_small_sign to first_sign
        end
        if mr_sl_big_sign is mr_sl_small_sign then
            give back {limbs: _mr_udigits_add(mr_sl_big, mr_sl_small), sign: mr_sl_big_sign}
        end
        give back {limbs: _mr_udigits_sub(mr_sl_big, mr_sl_small), sign: mr_sl_big_sign}
    end
    to _mr_udivmod_positive(first, second)
        set mr_dp_first to _mr_require_whole(first, "first")
        set mr_dp_second to _mr_require_whole(second, "second")
        set mr_dp_a to _mr_abs(mr_dp_first)
        set mr_dp_b to _mr_abs(mr_dp_second)
        if mr_dp_b is 0 then
            give back _mr_fail("division by zero")
        end
        set mr_dp_quotient to math.floor(mr_dp_a / mr_dp_b)
        set mr_dp_a_digits to _mr_udigits(mr_dp_a)
        set mr_dp_product to _mr_udigits_multiply(_mr_udigits(mr_dp_quotient), _mr_udigits(mr_dp_b))
        while _mr_udigits_compare(mr_dp_product, mr_dp_a_digits) > 0
            set mr_dp_quotient to mr_dp_quotient - 1
            set mr_dp_product to _mr_udigits_multiply(_mr_udigits(mr_dp_quotient), _mr_udigits(mr_dp_b))
        end
        set mr_dp_remainder to mr_dp_a - mr_dp_quotient * mr_dp_b
        while mr_dp_remainder >= mr_dp_b
            set mr_dp_quotient to mr_dp_quotient + 1
            set mr_dp_remainder to mr_dp_remainder - mr_dp_b
        end
        give back {quotient: mr_dp_quotient, remainder: mr_dp_remainder}
    end
    to _mr_limbs_to_number(limbs, label)
        if not is_list(limbs) then
            give back _mr_fail(label + " limb input must be a list")
        end
        if length(limbs) is 0 then
            give back _mr_fail(label + " limb input must not be empty")
        end
        _mr_udigits_validate(limbs, label)
        set mr_ln_digits to _mr_udigits_trim(limbs)
        set mr_ln_index to length(mr_ln_digits) - 1
        set mr_ln_value to 0
        while mr_ln_index >= 0
            set mr_ln_limit to _mr_udivmod_positive(MR_SAFE_MAX - mr_ln_digits[mr_ln_index], MR_LIMB_BASE).quotient
            if mr_ln_value > mr_ln_limit then
                give back _mr_fail(label + " exceeds the safe integer range")
            end
            set mr_ln_value to mr_ln_value * MR_LIMB_BASE + mr_ln_digits[mr_ln_index]
            set mr_ln_index to mr_ln_index - 1
        end
        give back mr_ln_value
    end
    to _mr_udigits_divmod_by_number(dividend, divisor)
        set mr_dn_digits to _mr_udigits_trim(dividend)
        set mr_dn_divisor to _mr_require_whole(divisor, "divisor")
        set mr_dn_divisor to _mr_abs(mr_dn_divisor)
        if mr_dn_divisor is 0 then
            give back _mr_fail("division by zero")
        end
        set mr_dn_size to length(mr_dn_digits)
        set mr_dn_quotient to []
        set mr_dn_fill to 0
        while mr_dn_fill < mr_dn_size
            set mr_dn_quotient to push(mr_dn_quotient, 0)
            set mr_dn_fill to mr_dn_fill + 1
        end
        set mr_dn_remainder to 0
        set mr_dn_index to mr_dn_size - 1
        while mr_dn_index >= 0
            set mr_dn_base_limbs to _mr_udigits_multiply(_mr_udigits(mr_dn_remainder), _mr_udigits(MR_LIMB_BASE))
            set mr_dn_value to _mr_udigits_add(mr_dn_base_limbs, _mr_udigits(mr_dn_digits[mr_dn_index]))
            set mr_dn_low to 0
            set mr_dn_high to MR_LIMB_BASE - 1
            set mr_dn_digit to 0
            while mr_dn_low <= mr_dn_high
                set mr_dn_middle to math.floor((mr_dn_low + mr_dn_high) / 2)
                set mr_dn_product to _mr_udigits_multiply(_mr_udigits(mr_dn_middle), _mr_udigits(mr_dn_divisor))
                if _mr_udigits_compare(mr_dn_product, mr_dn_value) <= 0 then
                    set mr_dn_digit to mr_dn_middle
                    set mr_dn_low to mr_dn_middle + 1
                else
                    set mr_dn_high to mr_dn_middle - 1
                end
            end
            set mr_dn_product to _mr_udigits_multiply(_mr_udigits(mr_dn_digit), _mr_udigits(mr_dn_divisor))
            set mr_dn_remainder_limbs to _mr_udigits_sub(mr_dn_value, mr_dn_product)
            set mr_dn_remainder to _mr_limbs_to_number(mr_dn_remainder_limbs, "remainder")
            set mr_dn_quotient to _mr_list_set(mr_dn_quotient, mr_dn_index, mr_dn_digit)
            set mr_dn_index to mr_dn_index - 1
        end
        give back {quotient: _mr_udigits_trim(mr_dn_quotient), remainder: mr_dn_remainder}
    end
    to _mr_exact_div(value, divisor)
        set mr_ed_parts to _mr_udivmod_positive(value, divisor)
        if value < 0 then
            give back 0 - mr_ed_parts.quotient
        end
        give back mr_ed_parts.quotient
    end
    to _mr_safe_mul(first, second, label)
        set mr_sm_first to _mr_require_whole(first, "first")
        set mr_sm_second to _mr_require_whole(second, "second")
        if mr_sm_first is 0 or mr_sm_second is 0 then
            give back 0
        end
        set mr_sm_limit to _mr_udivmod_positive(MR_SAFE_MAX, _mr_abs(mr_sm_second))
        if _mr_abs(mr_sm_first) > mr_sm_limit.quotient then
            give back _mr_fail(label + " exceeds the safe integer range")
        end
        give back mr_sm_first * mr_sm_second
    end
    to _mr_mul_fits(first, second)
        set mr_mf_a to _mr_abs(_mr_require_whole(first, "first"))
        set mr_mf_b to _mr_abs(_mr_require_whole(second, "second"))
        if mr_mf_a is 0 or mr_mf_b is 0 then
            give back yes
        end
        set mr_mf_limit to _mr_udivmod_positive(MR_SAFE_MAX, mr_mf_b).quotient
        if mr_mf_a > mr_mf_limit then
            give back no
        end
        give back yes
    end
    to _mr_add_fits(first, second)
        set mr_af_a to _mr_abs(_mr_require_whole(first, "first"))
        set mr_af_b to _mr_abs(_mr_require_whole(second, "second"))
        if first >= 0 and second >= 0 or first <= 0 and second <= 0 then
            if mr_af_a > MR_SAFE_MAX - mr_af_b then
                give back no
            end
        end
        give back yes
    end
    to _mr_sign_of(value)
        if value < 0 then
            give back 0 - 1
        end
        give back 1
    end
    to _mr_gcd_positive(first, second)
        set mr_gcd_first to _mr_require_whole(first, "first")
        set mr_gcd_second to _mr_require_whole(second, "second")
        set mr_gcd_a to _mr_abs(mr_gcd_first)
        set mr_gcd_b to _mr_abs(mr_gcd_second)
        while mr_gcd_b is not 0
            set mr_gcd_parts to _mr_udivmod_positive(mr_gcd_a, mr_gcd_b)
            set mr_gcd_a to mr_gcd_b
            set mr_gcd_b to mr_gcd_parts.remainder
        end
        give back mr_gcd_a
    end
    to _mr_has(record, key)
        if key is in keys(record) then
            give back yes
        end
        give back no
    end
    to _mr_parts(value)
        if is_record(value) then
            if _mr_has(value, "numerator") and _mr_has(value, "denominator") then
                give back {numerator: value.numerator, denominator: value.denominator}
            end
            if _mr_has(value, "num") and _mr_has(value, "den") then
                give back {numerator: value.num, denominator: value.den}
            end
            give back _mr_fail("a rational record needs numerator and denominator fields")
        end
        if is_list(value) then
            if length(value) is not 2 then
                give back _mr_fail("a rational list must have exactly two elements")
            end
            give back {numerator: value[0], denominator: value[1]}
        end
        if is_number(value) then
            give back {numerator: value, denominator: 1}
        end
        give back _mr_fail("expected a rational record, a two-element list, or a whole number")
    end
    to _mr_reduce_parts(numerator, denominator)
        set mr_red_n to _mr_require_whole(numerator, "numerator")
        set mr_red_d to _mr_require_whole(denominator, "denominator")
        if mr_red_d is 0 then
            give back _mr_fail("denominator must not be zero")
        end
        if mr_red_d < 0 then
            set mr_red_n to 0 - mr_red_n
            set mr_red_d to 0 - mr_red_d
        end
        if mr_red_n is 0 then
            give back {numerator: 0, denominator: 1}
        end
        set mr_red_divisor to _mr_gcd_positive(mr_red_n, mr_red_d)
        give back {numerator: _mr_exact_div(mr_red_n, mr_red_divisor), denominator: _mr_exact_div(mr_red_d, mr_red_divisor)}
    end
    to _mr_norm(value)
        set mr_norm_parts to _mr_parts(value)
        give back _mr_reduce_parts(mr_norm_parts.numerator, mr_norm_parts.denominator)
    end
    to gcd(first, second)
        set mr_gcd_first to _mr_require_whole(first, "first")
        set mr_gcd_second to _mr_require_whole(second, "second")
        give back _mr_gcd_positive(mr_gcd_first, mr_gcd_second)
    end
    to lcm(first, second)
        set mr_lcm_first to _mr_require_whole(first, "first")
        set mr_lcm_second to _mr_require_whole(second, "second")
        if mr_lcm_first is 0 or mr_lcm_second is 0 then
            give back 0
        end
        set mr_lcm_divisor to _mr_gcd_positive(mr_lcm_first, mr_lcm_second)
        set mr_lcm_reduced to _mr_exact_div(mr_lcm_first, mr_lcm_divisor)
        give back _mr_abs(_mr_safe_mul(mr_lcm_reduced, mr_lcm_second, "lcm"))
    end
    to new(numerator, denominator)
        give back _mr_reduce_parts(numerator, denominator)
    end
    to rational_reduce(value, denominator)
        if denominator is not nothing then
            give back _mr_reduce_parts(value, denominator)
        end
        give back _mr_norm(value)
    end
    to _mr_limbs_gcd_with_number(limbs, factor)
        set mr_lg_remainder to _mr_udigits_divmod_by_number(limbs, factor).remainder
        give back _mr_gcd_positive(mr_lg_remainder, factor)
    end
    to _mr_add_sub_reduce(first, second, second_sign, label)
        set mr_as_a to _mr_norm(first)
        set mr_as_b to _mr_norm(second)
        set mr_as_divisor to _mr_gcd_positive(mr_as_a.denominator, mr_as_b.denominator)
        set mr_as_left_den to _mr_exact_div(mr_as_a.denominator, mr_as_divisor)
        set mr_as_right_den to _mr_exact_div(mr_as_b.denominator, mr_as_divisor)
        set mr_as_b_numerator to mr_as_b.numerator * second_sign
        if _mr_mul_fits(mr_as_left_den, mr_as_b.denominator) then
            set mr_as_den to mr_as_left_den * mr_as_b.denominator
            set mr_as_left to _mr_exact_div(mr_as_den, mr_as_a.denominator)
            set mr_as_right to _mr_exact_div(mr_as_den, mr_as_b.denominator)
            if _mr_mul_fits(mr_as_a.numerator, mr_as_left) and _mr_mul_fits(mr_as_b_numerator, mr_as_right) then
                set mr_as_term_a to mr_as_a.numerator * mr_as_left
                set mr_as_term_b to mr_as_b_numerator * mr_as_right
                if _mr_add_fits(mr_as_term_a, mr_as_term_b) then
                    give back _mr_reduce_parts(mr_as_term_a + mr_as_term_b, mr_as_den)
                end
            end
        end
        set mr_as_a_limbs to _mr_udigits_multiply(_mr_udigits(_mr_abs(mr_as_a.numerator)), _mr_udigits(mr_as_right_den))
        set mr_as_b_limbs to _mr_udigits_multiply(_mr_udigits(_mr_abs(mr_as_b_numerator)), _mr_udigits(mr_as_left_den))
        set mr_as_sum to _mr_signed_add_limbs(mr_as_a_limbs, _mr_sign_of(mr_as_a.numerator), mr_as_b_limbs, _mr_sign_of(mr_as_b_numerator))
        set mr_as_num_limbs to mr_as_sum.limbs
        set mr_as_divisor_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_divisor)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number(mr_as_num_limbs, mr_as_divisor_common).quotient
        set mr_as_divisor to _mr_exact_div(mr_as_divisor, mr_as_divisor_common)
        set mr_as_left_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_left_den)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number(mr_as_num_limbs, mr_as_left_common).quotient
        set mr_as_left_den to _mr_exact_div(mr_as_left_den, mr_as_left_common)
        set mr_as_right_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_right_den)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number(mr_as_num_limbs, mr_as_right_common).quotient
        set mr_as_right_den to _mr_exact_div(mr_as_right_den, mr_as_right_common)
        set mr_as_den_limbs to _mr_udigits_multiply(_mr_udigits(mr_as_divisor), _mr_udigits(mr_as_left_den))
        set mr_as_den_limbs to _mr_udigits_multiply(mr_as_den_limbs, _mr_udigits(mr_as_right_den))
        set mr_as_numerator to _mr_limbs_to_number(mr_as_num_limbs, label + " numerator")
        if mr_as_sum.sign < 0 then
            set mr_as_numerator to 0 - mr_as_numerator
        end
        give back _mr_reduce_parts(mr_as_numerator, _mr_limbs_to_number(mr_as_den_limbs, label + " denominator"))
    end
    to rational_add(first, second)
        give back _mr_add_sub_reduce(first, second, 1, "sum")
    end
    to rational_sub(first, second)
        give back _mr_add_sub_reduce(first, second, 0 - 1, "difference")
    end
    to rational_mul(first, second)
        set mr_mul_a to _mr_norm(first)
        set mr_mul_b to _mr_norm(second)
        set mr_mul_gcd_a to _mr_gcd_positive(mr_mul_a.numerator, mr_mul_b.denominator)
        set mr_mul_gcd_b to _mr_gcd_positive(mr_mul_b.numerator, mr_mul_a.denominator)
        set mr_mul_left_num to _mr_exact_div(mr_mul_a.numerator, mr_mul_gcd_a)
        set mr_mul_right_num to _mr_exact_div(mr_mul_b.numerator, mr_mul_gcd_b)
        set mr_mul_left_den to _mr_exact_div(mr_mul_a.denominator, mr_mul_gcd_b)
        set mr_mul_right_den to _mr_exact_div(mr_mul_b.denominator, mr_mul_gcd_a)
        give back _mr_reduce_parts(_mr_safe_mul(mr_mul_left_num, mr_mul_right_num, "product numerator"), _mr_safe_mul(mr_mul_left_den, mr_mul_right_den, "product denominator"))
    end
    to rational_div(first, second)
        set mr_div_a to _mr_norm(first)
        set mr_div_b to _mr_norm(second)
        if mr_div_b.numerator is 0 then
            give back _mr_fail("cannot divide by zero")
        end
        set mr_div_gcd_a to _mr_gcd_positive(mr_div_a.numerator, mr_div_b.numerator)
        set mr_div_gcd_b to _mr_gcd_positive(mr_div_b.denominator, mr_div_a.denominator)
        set mr_div_left_num to _mr_exact_div(mr_div_a.numerator, mr_div_gcd_a)
        set mr_div_right_num to _mr_exact_div(mr_div_b.numerator, mr_div_gcd_a)
        set mr_div_left_den to _mr_exact_div(mr_div_a.denominator, mr_div_gcd_b)
        set mr_div_right_den to _mr_exact_div(mr_div_b.denominator, mr_div_gcd_b)
        give back _mr_reduce_parts(_mr_safe_mul(mr_div_left_num, mr_div_right_den, "quotient numerator"), _mr_safe_mul(mr_div_left_den, mr_div_right_num, "quotient denominator"))
    end
    to rational_compare(first, second)
        set mr_cmp_a to _mr_norm(first)
        set mr_cmp_b to _mr_norm(second)
        if mr_cmp_a.numerator is mr_cmp_b.numerator and mr_cmp_a.denominator is mr_cmp_b.denominator then
            give back 0
        end
        if mr_cmp_a.numerator < 0 and mr_cmp_b.numerator >= 0 then
            give back 0 - 1
        end
        if mr_cmp_a.numerator >= 0 and mr_cmp_b.numerator < 0 then
            give back 1
        end
        if mr_cmp_a.denominator is mr_cmp_b.denominator then
            if mr_cmp_a.numerator < mr_cmp_b.numerator then
                give back 0 - 1
            end
            if mr_cmp_a.numerator > mr_cmp_b.numerator then
                give back 1
            end
            give back 0
        end
        set mr_cmp_left to _mr_udigits_multiply(_mr_udigits(_mr_abs(mr_cmp_a.numerator)), _mr_udigits(mr_cmp_b.denominator))
        set mr_cmp_right to _mr_udigits_multiply(_mr_udigits(_mr_abs(mr_cmp_b.numerator)), _mr_udigits(mr_cmp_a.denominator))
        set mr_cmp_order to _mr_udigits_compare(mr_cmp_left, mr_cmp_right)
        if mr_cmp_a.numerator < 0 then
            give back 0 - mr_cmp_order
        end
        give back mr_cmp_order
    end
    to rational_equal(first, second)
        set mr_eq_a to _mr_norm(first)
        set mr_eq_b to _mr_norm(second)
        if mr_eq_a.numerator is mr_eq_b.numerator and mr_eq_a.denominator is mr_eq_b.denominator then
            give back yes
        end
        give back no
    end
    to rational_numerator(value)
        give back _mr_norm(value).numerator
    end
    to rational_denominator(value)
        give back _mr_norm(value).denominator
    end
    to rational_to_number(value)
        set mr_num_parts to _mr_norm(value)
        give back mr_num_parts.numerator / mr_num_parts.denominator
    end
    to rational_is_integer(value)
        if _mr_norm(value).denominator is 1 then
            give back yes
        end
        give back no
    end
    to rational_negate(value)
        set mr_neg_parts to _mr_norm(value)
        give back {numerator: 0 - mr_neg_parts.numerator, denominator: mr_neg_parts.denominator}
    end
    to rational_abs(value)
        set mr_abs_parts to _mr_norm(value)
        if mr_abs_parts.numerator < 0 then
            give back {numerator: 0 - mr_abs_parts.numerator, denominator: mr_abs_parts.denominator}
        end
        give back mr_abs_parts
    end
    to rational_is_zero(value)
        if _mr_norm(value).numerator is 0 then
            give back yes
        end
        give back no
    end
    to rational_reciprocal(value)
        set mr_recip_parts to _mr_norm(value)
        if mr_recip_parts.numerator is 0 then
            give back _mr_fail("cannot take the reciprocal of zero")
        end
        give back _mr_reduce_parts(mr_recip_parts.denominator, mr_recip_parts.numerator)
    end
    to rational_pow(value, exponent)
        set mr_pow_exponent to _mr_require_whole(exponent, "exponent")
        set mr_pow_base to _mr_norm(value)
        if mr_pow_exponent is 0 then
            give back {numerator: 1, denominator: 1}
        end
        if mr_pow_base.numerator is 0 then
            if mr_pow_exponent < 0 then
                give back _mr_fail("cannot raise zero to a negative power")
            end
            give back {numerator: 0, denominator: 1}
        end
        if mr_pow_exponent < 0 then
            set mr_pow_exponent to 0 - mr_pow_exponent
            set mr_pow_base to _mr_reduce_parts(mr_pow_base.denominator, mr_pow_base.numerator)
        end
        set mr_pow_result to {numerator: 1, denominator: 1}
        while mr_pow_exponent > 0
            if mr_pow_exponent % 2 is 1 then
                set mr_pow_result to rational_mul(mr_pow_result, mr_pow_base)
            end
            set mr_pow_exponent to math.floor(mr_pow_exponent / 2)
            if mr_pow_exponent > 0 then
                set mr_pow_base to rational_mul(mr_pow_base, mr_pow_base)
            end
        end
        give back mr_pow_result
    end
    to rational_min(first, second)
        set mr_min_first to _mr_norm(first)
        set mr_min_second to _mr_norm(second)
        if rational_compare(mr_min_first, mr_min_second) <= 0 then
            give back mr_min_first
        end
        give back mr_min_second
    end
    to rational_max(first, second)
        set mr_max_first to _mr_norm(first)
        set mr_max_second to _mr_norm(second)
        if rational_compare(mr_max_first, mr_max_second) >= 0 then
            give back mr_max_first
        end
        give back mr_max_second
    end
    to rational_floor(value)
        set mr_floor_parts to _mr_norm(value)
        set mr_floor_divmod to _mr_udivmod_positive(mr_floor_parts.numerator, mr_floor_parts.denominator)
        if mr_floor_parts.numerator < 0 then
            set mr_floor_value to 0 - mr_floor_divmod.quotient
            if mr_floor_divmod.remainder is not 0 then
                set mr_floor_value to mr_floor_value - 1
            end
            give back mr_floor_value
        end
        give back mr_floor_divmod.quotient
    end
    to rational_ceil(value)
        set mr_ceil_parts to _mr_norm(value)
        set mr_ceil_divmod to _mr_udivmod_positive(mr_ceil_parts.numerator, mr_ceil_parts.denominator)
        if mr_ceil_parts.numerator < 0 then
            give back 0 - mr_ceil_divmod.quotient
        end
        set mr_ceil_value to mr_ceil_divmod.quotient
        if mr_ceil_divmod.remainder is not 0 then
            set mr_ceil_value to mr_ceil_value + 1
        end
        give back mr_ceil_value
    end
    to rational_trunc(value)
        set mr_trunc_parts to _mr_norm(value)
        set mr_trunc_divmod to _mr_udivmod_positive(mr_trunc_parts.numerator, mr_trunc_parts.denominator)
        if mr_trunc_parts.numerator < 0 then
            give back 0 - mr_trunc_divmod.quotient
        end
        give back mr_trunc_divmod.quotient
    end
    to rational_to_text(value)
        set mr_text_parts to _mr_norm(value)
        if mr_text_parts.denominator is 1 then
            give back to_text(mr_text_parts.numerator)
        end
        give back to_text(mr_text_parts.numerator) + "/" + to_text(mr_text_parts.denominator)
    end
    export gcd, lcm, new, rational_reduce
    export rational_add, rational_sub, rational_mul, rational_div
    export rational_compare, rational_equal
    export rational_numerator, rational_denominator, rational_to_number
    export rational_is_integer, rational_negate, rational_abs, rational_is_zero
    export rational_reciprocal, rational_pow, rational_min, rational_max
    export rational_floor, rational_ceil, rational_trunc, rational_to_text
end
