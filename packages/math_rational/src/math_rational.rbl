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
    constant MR_MAX_LIMBS to 8
    to _mr_fail(reason)
        set mr_msg to "math_rational: " + reason
        assert(no, mr_msg)
        // Hard fallback: guarantee failure even if assertions are bypassed.
        set mr_dead to []
        give back mr_dead[length(mr_dead) + 1]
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
    to _mr_list_set_core(values, index, value)
        set mr_lsc_out to []
        set mr_lsc_position to 0
        for each mr_lsc_item in values
            if mr_lsc_position is index then
                set mr_lsc_out to push(mr_lsc_out, value)
            else
                set mr_lsc_out to push(mr_lsc_out, mr_lsc_item)
            end
            set mr_lsc_position to mr_lsc_position + 1
        end
        give back mr_lsc_out
    end
    to _mr_list_set(values, index, value)
        if not is_list(values) then
            give back _mr_fail("limb list must be a list")
        end
        set mr_ls_index to _mr_require_whole(index, "limb list index")
        if mr_ls_index < 0 or mr_ls_index >= length(values) then
            give back _mr_fail("limb list index must be within the list")
        end
        set mr_ls_value to _mr_require_whole(value, "limb replacement value")
        if mr_ls_value < 0 or mr_ls_value >= MR_LIMB_BASE then
            give back _mr_fail("limb replacement value must be between 0 and " + to_text(MR_LIMB_BASE - 1))
        end
        give back _mr_list_set_core(values, mr_ls_index, mr_ls_value)
    end
    to _mr_udigits_count_check(digits, label)
        if length(digits) > MR_MAX_LIMBS then
            give back _mr_fail(label + " limb count exceeds the safe limit")
        end
        give back yes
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
    to _mr_udigits_trim_core(digits)
        set mr_utc_size to length(digits)
        while mr_utc_size > 1
            if digits[mr_utc_size - 1] is not 0 then
                break
            end
            set mr_utc_size to mr_utc_size - 1
        end
        set mr_utc_out to []
        set mr_utc_index to 0
        while mr_utc_index < mr_utc_size
            set mr_utc_out to push(mr_utc_out, digits[mr_utc_index])
            set mr_utc_index to mr_utc_index + 1
        end
        give back mr_utc_out
    end
    to _mr_udigits_trim_raw(digits)
        if not is_list(digits) then
            give back _mr_fail("limb digits must be a list")
        end
        if length(digits) is 0 then
            give back _mr_fail("limb digits must not be empty")
        end
        _mr_udigits_count_check(digits, "limb digits")
        set mr_utr_check to 0
        while mr_utr_check < length(digits)
            set mr_utr_digit to digits[mr_utr_check]
            if not is_number(mr_utr_digit) then
                give back _mr_fail("limb digit must be a number")
            end
            if mr_utr_digit < 0 or mr_utr_digit >= MR_LIMB_BASE then
                give back _mr_fail("limb digit must be between 0 and " + to_text(MR_LIMB_BASE - 1))
            end
            if mr_utr_digit is not math.floor(mr_utr_digit) then
                give back _mr_fail("limb digit must be a whole number")
            end
            set mr_utr_check to mr_utr_check + 1
        end
        give back _mr_udigits_trim_core(digits)
    end
    to _mr_udigits_trim(digits)
        give back _mr_udigits_trim_raw(digits)
    end
    to _mr_udigits_validate(digits, label)
        if not is_list(digits) then
            give back _mr_fail(label + " limb input must be a list")
        end
        if length(digits) is 0 then
            give back _mr_fail(label + " limb input must not be empty")
        end
        _mr_udigits_count_check(digits, label)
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
    to _mr_udigits_checked(digits, label)
        _mr_udigits_validate(digits, label)
        give back _mr_udigits_trim_core(digits)
    end
    to _mr_udigits_result_check(digits, label)
        // Output-side companion to the input cap: a helper may accept two
        // valid limb vectors whose product/addends need more limbs than the
        // package promises to handle. Reject those results instead of leaking
        // an oversized vector to callers.
        if not is_list(digits) then
            give back _mr_fail(label + " limb result must be a list")
        end
        if length(digits) is 0 then
            give back _mr_fail(label + " limb result must not be empty")
        end
        set mr_urc_trimmed to _mr_udigits_trim_core(digits)
        if length(mr_urc_trimmed) > MR_MAX_LIMBS then
            give back _mr_fail(label + " limb result exceeds the safe limit")
        end
        give back mr_urc_trimmed
    end
    to _mr_udigits_compare_core(first, second)
        // Defensive: tolerate untrimmed inputs by ignoring trailing zero limbs.
        set mr_ucc_n to length(first)
        while mr_ucc_n > 1 and first[mr_ucc_n - 1] is 0
            set mr_ucc_n to mr_ucc_n - 1
        end
        set mr_ucc_m to length(second)
        while mr_ucc_m > 1 and second[mr_ucc_m - 1] is 0
            set mr_ucc_m to mr_ucc_m - 1
        end
        if mr_ucc_n < mr_ucc_m then
            give back 0 - 1
        end
        if mr_ucc_n > mr_ucc_m then
            give back 1
        end
        set mr_ucc_index to mr_ucc_n - 1
        while mr_ucc_index >= 0
            if first[mr_ucc_index] < second[mr_ucc_index] then
                give back 0 - 1
            end
            if first[mr_ucc_index] > second[mr_ucc_index] then
                give back 1
            end
            set mr_ucc_index to mr_ucc_index - 1
        end
        give back 0
    end
    to _mr_udigits_compare_raw(first, second)
        set mr_uc_a to _mr_udigits_trim_raw(first)
        set mr_uc_b to _mr_udigits_trim_raw(second)
        give back _mr_udigits_compare_core(mr_uc_a, mr_uc_b)
    end
    to _mr_udigits_compare(first, second)
        set mr_ucw_a to _mr_udigits_checked(first, "compare first")
        set mr_ucw_b to _mr_udigits_checked(second, "compare second")
        give back _mr_udigits_compare_core(mr_ucw_a, mr_ucw_b)
    end
    to _mr_udigits_multiply_core(first, second)
        set mr_umc_size to length(first) + length(second) + 1
        set mr_umc_out to []
        set mr_umc_fill to 0
        while mr_umc_fill < mr_umc_size
            set mr_umc_out to push(mr_umc_out, 0)
            set mr_umc_fill to mr_umc_fill + 1
        end
        set mr_umc_i to 0
        while mr_umc_i < length(first)
            set mr_umc_carry to 0
            set mr_umc_j to 0
            while mr_umc_j < length(second)
                set mr_umc_position to mr_umc_i + mr_umc_j
                set mr_umc_value to mr_umc_out[mr_umc_position] + first[mr_umc_i] * second[mr_umc_j] + mr_umc_carry
                set mr_umc_high to math.floor(mr_umc_value / MR_LIMB_BASE)
                set mr_umc_out to _mr_list_set_core(mr_umc_out, mr_umc_position, mr_umc_value - mr_umc_high * MR_LIMB_BASE)
                set mr_umc_carry to mr_umc_high
                set mr_umc_j to mr_umc_j + 1
            end
            set mr_umc_position to mr_umc_i + length(second)
            while mr_umc_carry > 0
                set mr_umc_value to mr_umc_out[mr_umc_position] + mr_umc_carry
                set mr_umc_high to math.floor(mr_umc_value / MR_LIMB_BASE)
                set mr_umc_out to _mr_list_set_core(mr_umc_out, mr_umc_position, mr_umc_value - mr_umc_high * MR_LIMB_BASE)
                set mr_umc_carry to mr_umc_high
                set mr_umc_position to mr_umc_position + 1
            end
            set mr_umc_i to mr_umc_i + 1
        end
        give back _mr_udigits_trim_core(mr_umc_out)
    end
    to _mr_udigits_multiply_raw(first, second)
        set mr_um_a to _mr_udigits_trim_raw(first)
        set mr_um_b to _mr_udigits_trim_raw(second)
        give back _mr_udigits_result_check(_mr_udigits_multiply_core(mr_um_a, mr_um_b), "multiply result")
    end
    to _mr_udigits_multiply(first, second)
        set mr_umw_a to _mr_udigits_checked(first, "multiply first")
        set mr_umw_b to _mr_udigits_checked(second, "multiply second")
        give back _mr_udigits_result_check(_mr_udigits_multiply_core(mr_umw_a, mr_umw_b), "multiply result")
    end
    to _mr_udigits_add_core(first, second)
        set mr_uac_size to length(first)
        if length(second) > mr_uac_size then
            set mr_uac_size to length(second)
        end
        set mr_uac_out to []
        set mr_uac_carry to 0
        set mr_uac_index to 0
        while mr_uac_index < mr_uac_size or mr_uac_carry > 0
            set mr_uac_left to 0
            if mr_uac_index < length(first) then
                set mr_uac_left to first[mr_uac_index]
            end
            set mr_uac_right to 0
            if mr_uac_index < length(second) then
                set mr_uac_right to second[mr_uac_index]
            end
            set mr_uac_sum to mr_uac_left + mr_uac_right + mr_uac_carry
            set mr_uac_high to math.floor(mr_uac_sum / MR_LIMB_BASE)
            set mr_uac_out to push(mr_uac_out, mr_uac_sum - mr_uac_high * MR_LIMB_BASE)
            set mr_uac_carry to mr_uac_high
            set mr_uac_index to mr_uac_index + 1
        end
        give back _mr_udigits_trim_core(mr_uac_out)
    end
    to _mr_udigits_add_raw(first, second)
        set mr_ua_a to _mr_udigits_trim_raw(first)
        set mr_ua_b to _mr_udigits_trim_raw(second)
        give back _mr_udigits_result_check(_mr_udigits_add_core(mr_ua_a, mr_ua_b), "add result")
    end
    to _mr_udigits_add(first, second)
        set mr_uaw_a to _mr_udigits_checked(first, "add first")
        set mr_uaw_b to _mr_udigits_checked(second, "add second")
        give back _mr_udigits_result_check(_mr_udigits_add_core(mr_uaw_a, mr_uaw_b), "add result")
    end
    to _mr_udigits_sub_core(first, second)
        if _mr_udigits_compare_core(first, second) < 0 then
            give back _mr_fail("limb subtraction underflow")
        end
        set mr_usc_out to []
        set mr_usc_borrow to 0
        set mr_usc_index to 0
        while mr_usc_index < length(first)
            set mr_usc_left to first[mr_usc_index]
            set mr_usc_right to 0
            if mr_usc_index < length(second) then
                set mr_usc_right to second[mr_usc_index]
            end
            set mr_usc_difference to mr_usc_left - mr_usc_right - mr_usc_borrow
            if mr_usc_difference < 0 then
                set mr_usc_difference to mr_usc_difference + MR_LIMB_BASE
                set mr_usc_borrow to 1
            else
                set mr_usc_borrow to 0
            end
            set mr_usc_out to push(mr_usc_out, mr_usc_difference)
            set mr_usc_index to mr_usc_index + 1
        end
        give back _mr_udigits_trim_core(mr_usc_out)
    end
    to _mr_udigits_sub_raw(first, second)
        set mr_us_a to _mr_udigits_trim_raw(first)
        set mr_us_b to _mr_udigits_trim_raw(second)
        give back _mr_udigits_sub_core(mr_us_a, mr_us_b)
    end
    to _mr_udigits_sub(first, second)
        set mr_usw_a to _mr_udigits_checked(first, "subtract first")
        set mr_usw_b to _mr_udigits_checked(second, "subtract second")
        give back _mr_udigits_sub_core(mr_usw_a, mr_usw_b)
    end
    to _mr_signed_add_limbs_core(first, second, first_sign, second_sign)
        set mr_slc_a to first
        set mr_slc_b to second
        set mr_slc_order to _mr_udigits_compare_core(mr_slc_a, mr_slc_b)
        if mr_slc_order is 0 then
            if first_sign is second_sign then
                give back {limbs: _mr_udigits_add_core(mr_slc_a, mr_slc_b), sign: first_sign}
            end
            give back {limbs: [0], sign: 1}
        end
        if mr_slc_order > 0 then
            set mr_slc_big to mr_slc_a
            set mr_slc_big_sign to first_sign
            set mr_slc_small to mr_slc_b
            set mr_slc_small_sign to second_sign
        else
            set mr_slc_big to mr_slc_b
            set mr_slc_big_sign to second_sign
            set mr_slc_small to mr_slc_a
            set mr_slc_small_sign to first_sign
        end
        if mr_slc_big_sign is mr_slc_small_sign then
            give back {limbs: _mr_udigits_add_core(mr_slc_big, mr_slc_small), sign: mr_slc_big_sign}
        end
        give back {limbs: _mr_udigits_sub_core(mr_slc_big, mr_slc_small), sign: mr_slc_big_sign}
    end
    to _mr_signed_add_limbs(first, first_sign, second, second_sign)
        if not is_number(first_sign) or not _mr_is_finite(first_sign) or first_sign is not 1 and first_sign is not 0 - 1 then
            give back _mr_fail("signed add first sign must be 1 or -1")
        end
        if not is_number(second_sign) or not _mr_is_finite(second_sign) or second_sign is not 1 and second_sign is not 0 - 1 then
            give back _mr_fail("signed add second sign must be 1 or -1")
        end
        set mr_sl_a to _mr_udigits_checked(first, "signed add first")
        set mr_sl_b to _mr_udigits_checked(second, "signed add second")
        set mr_sl_order to _mr_udigits_compare_core(mr_sl_a, mr_sl_b)
        if mr_sl_order is 0 then
            if first_sign is second_sign then
                give back {limbs: _mr_udigits_result_check(_mr_udigits_add_core(mr_sl_a, mr_sl_b), "signed add result"), sign: first_sign}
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
            give back {limbs: _mr_udigits_result_check(_mr_udigits_add_core(mr_sl_big, mr_sl_small), "signed add result"), sign: mr_sl_big_sign}
        end
        give back {limbs: _mr_udigits_sub_core(mr_sl_big, mr_sl_small), sign: mr_sl_big_sign}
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
        set mr_dp_product to _mr_udigits_multiply_core(_mr_udigits(mr_dp_quotient), _mr_udigits(mr_dp_b))
        while _mr_udigits_compare_core(mr_dp_product, mr_dp_a_digits) > 0
            set mr_dp_quotient to mr_dp_quotient - 1
            set mr_dp_product to _mr_udigits_multiply_core(_mr_udigits(mr_dp_quotient), _mr_udigits(mr_dp_b))
        end
        set mr_dp_remainder to mr_dp_a - mr_dp_quotient * mr_dp_b
        while mr_dp_remainder >= mr_dp_b
            set mr_dp_quotient to mr_dp_quotient + 1
            set mr_dp_remainder to mr_dp_remainder - mr_dp_b
        end
        give back {quotient: mr_dp_quotient, remainder: mr_dp_remainder}
    end
    to _mr_limbs_to_number_core(digits, label)
        set mr_lnc_index to length(digits) - 1
        set mr_lnc_value to 0
        while mr_lnc_index >= 0
            set mr_lnc_limit to _mr_udivmod_positive(MR_SAFE_MAX - digits[mr_lnc_index], MR_LIMB_BASE).quotient
            if mr_lnc_value > mr_lnc_limit then
                give back _mr_fail(label + " exceeds the safe integer range")
            end
            set mr_lnc_value to mr_lnc_value * MR_LIMB_BASE + digits[mr_lnc_index]
            set mr_lnc_index to mr_lnc_index - 1
        end
        give back mr_lnc_value
    end
    to _mr_limbs_to_number(limbs, label)
        if not is_list(limbs) then
            give back _mr_fail(label + " limb input must be a list")
        end
        if length(limbs) is 0 then
            give back _mr_fail(label + " limb input must not be empty")
        end
        _mr_udigits_validate(limbs, label)
        give back _mr_limbs_to_number_core(_mr_udigits_trim_core(limbs), label)
    end
    to _mr_udigits_divmod_by_number_core(digits, divisor)
        set mr_dnc_divisor to _mr_require_whole(divisor, "divisor")
        set mr_dnc_divisor to _mr_abs(mr_dnc_divisor)
        if mr_dnc_divisor is 0 then
            give back _mr_fail("division by zero")
        end
        set mr_dnc_size to length(digits)
        set mr_dnc_quotient to []
        set mr_dnc_fill to 0
        while mr_dnc_fill < mr_dnc_size
            set mr_dnc_quotient to push(mr_dnc_quotient, 0)
            set mr_dnc_fill to mr_dnc_fill + 1
        end
        set mr_dnc_remainder to 0
        set mr_dnc_index to mr_dnc_size - 1
        while mr_dnc_index >= 0
            set mr_dnc_base_limbs to _mr_udigits_multiply_core(_mr_udigits(mr_dnc_remainder), _mr_udigits(MR_LIMB_BASE))
            set mr_dnc_value to _mr_udigits_add_core(mr_dnc_base_limbs, _mr_udigits(digits[mr_dnc_index]))
            set mr_dnc_low to 0
            set mr_dnc_high to MR_LIMB_BASE - 1
            set mr_dnc_digit to 0
            while mr_dnc_low <= mr_dnc_high
                set mr_dnc_middle to math.floor((mr_dnc_low + mr_dnc_high) / 2)
                set mr_dnc_product to _mr_udigits_multiply_core(_mr_udigits(mr_dnc_middle), _mr_udigits(mr_dnc_divisor))
                if _mr_udigits_compare_core(mr_dnc_product, mr_dnc_value) <= 0 then
                    set mr_dnc_digit to mr_dnc_middle
                    set mr_dnc_low to mr_dnc_middle + 1
                else
                    set mr_dnc_high to mr_dnc_middle - 1
                end
            end
            set mr_dnc_product to _mr_udigits_multiply_core(_mr_udigits(mr_dnc_digit), _mr_udigits(mr_dnc_divisor))
            set mr_dnc_remainder_limbs to _mr_udigits_sub_core(mr_dnc_value, mr_dnc_product)
            set mr_dnc_remainder to _mr_limbs_to_number_core(mr_dnc_remainder_limbs, "remainder")
            set mr_dnc_quotient to _mr_list_set_core(mr_dnc_quotient, mr_dnc_index, mr_dnc_digit)
            set mr_dnc_index to mr_dnc_index - 1
        end
        give back {quotient: _mr_udigits_trim_core(mr_dnc_quotient), remainder: mr_dnc_remainder}
    end
    to _mr_udigits_divmod_by_number_raw(dividend, divisor)
        set mr_dnr_digits to _mr_udigits_trim_raw(dividend)
        give back _mr_udigits_divmod_by_number_core(mr_dnr_digits, divisor)
    end
    to _mr_udigits_divmod_by_number(dividend, divisor)
        set mr_dnw_digits to _mr_udigits_checked(dividend, "divide dividend")
        give back _mr_udigits_divmod_by_number_core(mr_dnw_digits, divisor)
    end
    to _mr_exact_div(value, divisor)
        set mr_ed_value to _mr_require_whole(value, "value")
        set mr_ed_divisor to _mr_require_whole(divisor, "divisor")
        if mr_ed_divisor is 0 then
            give back _mr_fail("division by zero")
        end
        set mr_ed_parts to _mr_udivmod_positive(mr_ed_value, mr_ed_divisor)
        if mr_ed_parts.remainder is not 0 then
            give back _mr_fail("value must be exactly divisible by divisor")
        end
        if mr_ed_value < 0 and mr_ed_divisor > 0 or mr_ed_value > 0 and mr_ed_divisor < 0 then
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
        set mr_lg_limbs to _mr_udigits_checked(limbs, "gcd limbs")
        set mr_lg_factor to _mr_require_whole(factor, "gcd factor")
        set mr_lg_remainder to _mr_udigits_divmod_by_number_core(mr_lg_limbs, mr_lg_factor).remainder
        give back _mr_gcd_positive(mr_lg_remainder, mr_lg_factor)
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
        set mr_as_a_limbs to _mr_udigits_multiply_core(_mr_udigits(_mr_abs(mr_as_a.numerator)), _mr_udigits(mr_as_right_den))
        set mr_as_b_limbs to _mr_udigits_multiply_core(_mr_udigits(_mr_abs(mr_as_b_numerator)), _mr_udigits(mr_as_left_den))
        set mr_as_sum to _mr_signed_add_limbs_core(mr_as_a_limbs, mr_as_b_limbs, _mr_sign_of(mr_as_a.numerator), _mr_sign_of(mr_as_b_numerator))
        set mr_as_num_limbs to mr_as_sum.limbs
        set mr_as_divisor_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_divisor)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number_core(mr_as_num_limbs, mr_as_divisor_common).quotient
        set mr_as_divisor to _mr_exact_div(mr_as_divisor, mr_as_divisor_common)
        set mr_as_left_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_left_den)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number_core(mr_as_num_limbs, mr_as_left_common).quotient
        set mr_as_left_den to _mr_exact_div(mr_as_left_den, mr_as_left_common)
        set mr_as_right_common to _mr_limbs_gcd_with_number(mr_as_num_limbs, mr_as_right_den)
        set mr_as_num_limbs to _mr_udigits_divmod_by_number_core(mr_as_num_limbs, mr_as_right_common).quotient
        set mr_as_right_den to _mr_exact_div(mr_as_right_den, mr_as_right_common)
        set mr_as_den_limbs to _mr_udigits_multiply_core(_mr_udigits(mr_as_divisor), _mr_udigits(mr_as_left_den))
        set mr_as_den_limbs to _mr_udigits_multiply_core(mr_as_den_limbs, _mr_udigits(mr_as_right_den))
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
        set mr_cmp_left to _mr_udigits_multiply_core(_mr_udigits(_mr_abs(mr_cmp_a.numerator)), _mr_udigits(mr_cmp_b.denominator))
        set mr_cmp_right to _mr_udigits_multiply_core(_mr_udigits(_mr_abs(mr_cmp_b.numerator)), _mr_udigits(mr_cmp_a.denominator))
        set mr_cmp_order to _mr_udigits_compare_core(mr_cmp_left, mr_cmp_right)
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
    // Returns an IEEE-754 floating-point approximation of the rational.
    // This may lose integer precision for very large numerators/denominators
    // (values beyond 2^53). For exact integer decomposition use
    // rational_quotrem(value), which returns {quotient, remainder, denominator}.
    to rational_to_number(value)
        set mr_num_parts to _mr_norm(value)
        give back mr_num_parts.numerator / mr_num_parts.denominator
    end
    // Exact integer decomposition: value = quotient + remainder/denominator,
    // with |remainder| < denominator and remainder having the same sign as
    // numerator (or zero). No floating-point rounding.
    to rational_quotrem(value)
        set mr_qr_parts to _mr_norm(value)
        set mr_qr_divmod to _mr_udivmod_positive(mr_qr_parts.numerator, mr_qr_parts.denominator)
        set mr_qr_quotient to mr_qr_divmod.quotient
        set mr_qr_remainder to mr_qr_divmod.remainder
        if mr_qr_parts.numerator < 0 then
            set mr_qr_quotient to 0 - mr_qr_quotient
            set mr_qr_remainder to 0 - mr_qr_remainder
        end
        give back {quotient: mr_qr_quotient, remainder: mr_qr_remainder, denominator: mr_qr_parts.denominator}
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
    export rational_numerator, rational_denominator, rational_to_number, rational_quotrem
    export rational_is_integer, rational_negate, rational_abs, rational_is_zero
    export rational_reciprocal, rational_pow, rational_min, rational_max
    export rational_floor, rational_ceil, rational_trunc, rational_to_text
    // Internal helpers exported for defensive testing/hardening contracts.
    export _mr_fail, _mr_is_finite, _mr_udigits, _mr_udigits_trim, _mr_udigits_trim_raw
    export _mr_udigits_validate, _mr_udigits_compare, _mr_udigits_compare_raw
    export _mr_udigits_multiply, _mr_udigits_multiply_raw, _mr_udigits_add, _mr_udigits_add_raw
    export _mr_udigits_sub, _mr_udigits_sub_raw, _mr_udigits_divmod_by_number, _mr_udigits_divmod_by_number_raw
    export _mr_signed_add_limbs, _mr_limbs_to_number, _mr_limbs_gcd_with_number
    export _mr_list_set, _mr_exact_div, _mr_safe_mul, _mr_mul_fits, _mr_add_fits
    export _mr_gcd_positive, _mr_udivmod_positive
end
