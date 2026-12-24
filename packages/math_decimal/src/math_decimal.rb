// math_decimal — pure Redblue fixed-point decimal arithmetic.
//
// A decimal value is a record with these fields:
//   coefficient / units / mantissa — the signed scaled integer
//   scale                          — the number of fractional digits
//   value                          — the exact decimal value
//   text                           — canonical text with trailing zeros removed
//   fixed                          — text with exactly `scale` fractional digits
//   sign                           — -1, 0, or 1
//
// parse_decimal accepts decimal text (an optional sign, digits, and at most one
// point), a Redblue number, a built-in decimal value, or another decimal
// record. add_decimal and mul_decimal preserve fixed-point scale: addition uses
// the larger operand scale and multiplication uses the sum of the scales.
// format_decimal renders canonical text by default, or exactly N fractional
// digits when N is supplied, rounding half away from zero.
//
// The exact arithmetic is built on Redblue's built-in decimal value, whose
// parsing and formatting behaviour was modelled on the Rust rust_decimal crate
// (MIT) and Go's shopspring/decimal package (MIT). This package is an original
// pure Redblue implementation: no FFI, C shim, or host process is involved.
//
// The host decimal supports at most 18 fractional places and roughly 39
// significant digits. Operations that would exceed those limits raise a
// catchable runtime error, while parse_decimal returns nothing.
module math_decimal
    constant MD_MAX_PLACES to 18
    set _md_dec_safe_max to decimal.from_text("9007199254740991")
    set _md_dec_safe_min to decimal.from_text("-9007199254740991")
    to _md_coefficient_value(coefficient)
        if coefficient <= _md_dec_safe_max and coefficient >= _md_dec_safe_min then
            give back decimal.to_number(coefficient)
        end
        give back coefficient
    end
    to _md_fail(reason)
        assert(no, "math_decimal: " + reason)
        give back nothing
    end
    to _md_has(record, field)
        if not is_record(record) then
            give back no
        end
        if contains(keys(record), field) then
            give back yes
        end
        give back no
    end
    to _md_zeros(count)
        if not is_number(count) then
            give back _md_fail("zero count must be a number")
        end
        if count is not math.floor(count) then
            give back _md_fail("zero count must be a whole number")
        end
        if count < 0 then
            give back _md_fail("zero count must not be negative")
        end
        set md_z_text to ""
        set md_z_index to 0
        while md_z_index < count
            set md_z_text to md_z_text + "0"
            set md_z_index to md_z_index + 1
        end
        give back md_z_text
    end
    to _md_zero_count(value)
        if not is_text(value) then
            give back _md_fail("zero count value must be a non-empty digit string")
        end
        if length(value) is 0 then
            give back _md_fail("zero count value must be a non-empty digit string")
        end
        set md_zc_probe to 0
        while md_zc_probe < length(value)
            if text.index_of("0123456789", text.slice(value, md_zc_probe, 1)) is nothing then
                give back _md_fail("zero count value must be a non-empty digit string")
            end
            set md_zc_probe to md_zc_probe + 1
        end
        set md_zc_index to length(value) - 1
        set md_zc_count to 0
        set md_zc_more to yes
        while md_zc_more
            if md_zc_index < 0 then
                set md_zc_more to no
            else
                if text.slice(value, md_zc_index, 1) is "0" then
                    set md_zc_count to md_zc_count + 1
                    set md_zc_index to md_zc_index - 1
                else
                    set md_zc_more to no
                end
            end
        end
        give back md_zc_count
    end
    to _md_leading_zero_strip(value)
        if not is_text(value) then
            give back _md_fail("zero-strip value must be a non-empty digit string")
        end
        if length(value) is 0 then
            give back _md_fail("zero-strip value must be a non-empty digit string")
        end
        set md_lz_probe to 0
        while md_lz_probe < length(value)
            if text.index_of("0123456789", text.slice(value, md_lz_probe, 1)) is nothing then
                give back _md_fail("zero-strip value must be a non-empty digit string")
            end
            set md_lz_probe to md_lz_probe + 1
        end
        set md_lz_index to 0
        while md_lz_index < length(value) - 1 and text.slice(value, md_lz_index, 1) is "0"
            set md_lz_index to md_lz_index + 1
        end
        give back text.slice(value, md_lz_index, length(value) - md_lz_index)
    end
    to _md_digit_value(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789", character)
    end
    to _md_is_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set md_id_index to 0
        while md_id_index < length(value)
            if _md_digit_value(text.slice(value, md_id_index, 1)) is nothing then
                give back no
            end
            set md_id_index to md_id_index + 1
        end
        give back yes
    end
    to _md_require_digits(value, label)
        if not _md_is_digits(value) then
            give back _md_fail(label + " must be a non-empty digit string")
        end
        give back value
    end
    to _md_big_compare(first, second)
        set md_bc_first to _md_leading_zero_strip(_md_require_digits(first, "first compared value"))
        set md_bc_second to _md_leading_zero_strip(_md_require_digits(second, "second compared value"))
        if length(md_bc_first) < length(md_bc_second) then
            give back -1
        end
        if length(md_bc_first) > length(md_bc_second) then
            give back 1
        end
        set md_bc_index to 0
        while md_bc_index < length(md_bc_first)
            set md_bc_first_digit to _md_digit_value(text.slice(md_bc_first, md_bc_index, 1))
            set md_bc_second_digit to _md_digit_value(text.slice(md_bc_second, md_bc_index, 1))
            if md_bc_first_digit < md_bc_second_digit then
                give back -1
            end
            if md_bc_first_digit > md_bc_second_digit then
                give back 1
            end
            set md_bc_index to md_bc_index + 1
        end
        give back 0
    end
    to _md_big_add(first, second)
        set md_ba_first to _md_leading_zero_strip(_md_require_digits(first, "first addend"))
        set md_ba_second to _md_leading_zero_strip(_md_require_digits(second, "second addend"))
        set md_ba_first_index to length(md_ba_first) - 1
        set md_ba_second_index to length(md_ba_second) - 1
        set md_ba_carry to 0
        set md_ba_result to ""
        while md_ba_first_index >= 0 or md_ba_second_index >= 0 or md_ba_carry > 0
            set md_ba_sum to md_ba_carry
            if md_ba_first_index >= 0 then
                set md_ba_sum to md_ba_sum + _md_digit_value(text.slice(md_ba_first, md_ba_first_index, 1))
                set md_ba_first_index to md_ba_first_index - 1
            end
            if md_ba_second_index >= 0 then
                set md_ba_sum to md_ba_sum + _md_digit_value(text.slice(md_ba_second, md_ba_second_index, 1))
                set md_ba_second_index to md_ba_second_index - 1
            end
            set md_ba_carry to math.floor(md_ba_sum / 10)
            set md_ba_result to to_text(md_ba_sum % 10) + md_ba_result
        end
        give back _md_leading_zero_strip(md_ba_result)
    end
    to _md_big_subtract(first, second)
        set md_bs_first to _md_leading_zero_strip(_md_require_digits(first, "minuend"))
        set md_bs_second to _md_leading_zero_strip(_md_require_digits(second, "subtrahend"))
        if _md_big_compare(md_bs_first, md_bs_second) < 0 then
            give back _md_fail("big subtraction would be negative")
        end
        set md_bs_first_index to length(md_bs_first) - 1
        set md_bs_second_index to length(md_bs_second) - 1
        set md_bs_borrow to 0
        set md_bs_result to ""
        while md_bs_first_index >= 0
            set md_bs_difference to _md_digit_value(text.slice(md_bs_first, md_bs_first_index, 1)) - md_bs_borrow
            if md_bs_second_index >= 0 then
                set md_bs_difference to md_bs_difference - _md_digit_value(text.slice(md_bs_second, md_bs_second_index, 1))
                set md_bs_second_index to md_bs_second_index - 1
            end
            if md_bs_difference < 0 then
                set md_bs_difference to md_bs_difference + 10
                set md_bs_borrow to 1
            else
                set md_bs_borrow to 0
            end
            set md_bs_result to to_text(md_bs_difference) + md_bs_result
            set md_bs_first_index to md_bs_first_index - 1
        end
        give back _md_leading_zero_strip(md_bs_result)
    end
    to _md_big_multiply_single(value, digit)
        set md_bms_value to _md_leading_zero_strip(_md_require_digits(value, "multiplicand"))
        if not is_number(digit) then
            give back _md_fail("multiplier digit must be a number")
        end
        if digit is not math.floor(digit) or digit < 0 or digit > 9 then
            give back _md_fail("multiplier digit must be a whole number from 0 to 9")
        end
        if digit is 0 or md_bms_value is "0" then
            give back "0"
        end
        set md_bms_index to length(md_bms_value) - 1
        set md_bms_carry to 0
        set md_bms_result to ""
        while md_bms_index >= 0 or md_bms_carry > 0
            set md_bms_sum to md_bms_carry
            if md_bms_index >= 0 then
                set md_bms_sum to md_bms_sum + _md_digit_value(text.slice(md_bms_value, md_bms_index, 1)) * digit
                set md_bms_index to md_bms_index - 1
            end
            set md_bms_carry to math.floor(md_bms_sum / 10)
            set md_bms_result to to_text(md_bms_sum % 10) + md_bms_result
        end
        give back _md_leading_zero_strip(md_bms_result)
    end
    to _md_big_multiply(first, second)
        set md_bm_first to _md_leading_zero_strip(_md_require_digits(first, "first factor"))
        set md_bm_second to _md_leading_zero_strip(_md_require_digits(second, "second factor"))
        if md_bm_first is "0" or md_bm_second is "0" then
            give back "0"
        end
        set md_bm_result to "0"
        set md_bm_index to length(md_bm_second) - 1
        set md_bm_shift to 0
        while md_bm_index >= 0
            set md_bm_digit to _md_digit_value(text.slice(md_bm_second, md_bm_index, 1))
            set md_bm_part to _md_big_multiply_single(md_bm_first, md_bm_digit)
            if md_bm_part is not "0" then
                set md_bm_part to md_bm_part + _md_zeros(md_bm_shift)
                set md_bm_result to _md_big_add(md_bm_result, md_bm_part)
            end
            set md_bm_shift to md_bm_shift + 1
            set md_bm_index to md_bm_index - 1
        end
        give back _md_leading_zero_strip(md_bm_result)
    end
    to _md_big_divmod(dividend, divisor)
        set md_bd_dividend to _md_leading_zero_strip(_md_require_digits(dividend, "dividend"))
        set md_bd_divisor to _md_leading_zero_strip(_md_require_digits(divisor, "divisor"))
        if md_bd_divisor is "0" then
            give back _md_fail("big division by zero")
        end
        set md_bd_remainder to "0"
        set md_bd_quotient to ""
        set md_bd_index to 0
        while md_bd_index < length(md_bd_dividend)
            set md_bd_digit to text.slice(md_bd_dividend, md_bd_index, 1)
            if md_bd_remainder is "0" then
                set md_bd_remainder to md_bd_digit
            else
                set md_bd_remainder to md_bd_remainder + md_bd_digit
            end
            set md_bd_remainder to _md_leading_zero_strip(md_bd_remainder)
            set md_bd_quotient_digit to 0
            while _md_big_compare(md_bd_remainder, md_bd_divisor) >= 0
                set md_bd_remainder to _md_big_subtract(md_bd_remainder, md_bd_divisor)
                set md_bd_quotient_digit to md_bd_quotient_digit + 1
            end
            set md_bd_quotient to md_bd_quotient + to_text(md_bd_quotient_digit)
            set md_bd_index to md_bd_index + 1
        end
        give back {quotient: _md_leading_zero_strip(md_bd_quotient), remainder: _md_leading_zero_strip(md_bd_remainder)}
    end
    to _md_require_scale(value)
        if not is_number(value) then
            give back _md_fail("scale must be a number")
        end
        if value is not math.floor(value) then
            give back _md_fail("scale must be a whole number")
        end
        if value < 0 then
            give back _md_fail("scale must not be negative")
        end
        if value > MD_MAX_PLACES then
            give back _md_fail("scale must be at most " + to_text(MD_MAX_PLACES) + " places")
        end
        give back value
    end
    to _md_pow10(places)
        set md_p10_places to _md_require_scale(places)
        give back decimal.from_text("1" + _md_zeros(md_p10_places))
    end
    to _md_make(coefficient, scale)
        set md_mk_scale to _md_require_scale(scale)
        set md_mk_coefficient to coefficient
        if is_number(coefficient) then
            try
                set md_mk_coefficient to decimal.from_number(coefficient)
            catch problem
                give back _md_fail("coefficient cannot be represented as a decimal")
            end
        else if type_of(coefficient) is not "decimal" then
            give back _md_fail("coefficient must be a number or decimal")
        end
        set md_mk_coeff_text to decimal.to_text(md_mk_coefficient)
        set md_mk_negative to no
        if text.slice(md_mk_coeff_text, 0, 1) is "-" then
            set md_mk_negative to yes
            set md_mk_coeff_text to text.slice(md_mk_coeff_text, 1, length(md_mk_coeff_text) - 1)
        end
        if length(md_mk_coeff_text) is 0 then
            set md_mk_coeff_text to "0"
        end
        if not _md_is_digits(md_mk_coeff_text) then
            give back _md_fail("coefficient must be a whole number")
        end
        set md_mk_digits to md_mk_coeff_text
        set md_mk_value_text to ""
        if md_mk_scale is 0 then
            set md_mk_value_text to md_mk_digits
        else
            if length(md_mk_digits) <= md_mk_scale then
                set md_mk_value_text to "0." + _md_zeros(md_mk_scale - length(md_mk_digits)) + md_mk_digits
            else
                set md_mk_split to length(md_mk_digits) - md_mk_scale
                set md_mk_value_text to text.slice(md_mk_digits, 0, md_mk_split) + "." + text.slice(md_mk_digits, md_mk_split, md_mk_scale)
            end
        end
        set md_mk_sign to 1
        if md_mk_digits is "0" then
            set md_mk_sign to 0
        else
            if md_mk_negative then
                set md_mk_value_text to "-" + md_mk_value_text
                set md_mk_sign to -1
            end
        end
        set md_mk_value to nothing
        try
            set md_mk_value to decimal.from_text(md_mk_value_text)
        catch problem
            give back _md_fail("value exceeds the supported decimal range")
        end
        set md_mk_coefficient_value to _md_coefficient_value(md_mk_coefficient)
        give back {coefficient: md_mk_coefficient_value, units: md_mk_coefficient_value, mantissa: md_mk_coefficient_value, scale: md_mk_scale, value: md_mk_value, text: decimal.to_text(md_mk_value), fixed: md_mk_value_text, sign: md_mk_sign}
    end
    to _md_parse_text(value)
        if not is_text(value) then
            give back nothing
        end
        set md_pt_text to trim(value)
        if length(md_pt_text) is 0 then
            give back nothing
        end
        set md_pt_negative to no
        set md_pt_first to text.slice(md_pt_text, 0, 1)
        if md_pt_first is "+" or md_pt_first is "-" then
            if md_pt_first is "-" then
                set md_pt_negative to yes
            end
            set md_pt_text to text.slice(md_pt_text, 1, length(md_pt_text) - 1)
        end
        if length(md_pt_text) is 0 then
            give back nothing
        end
        set md_pt_digits to ""
        set md_pt_scale to 0
        set md_pt_seen_point to no
        set md_pt_index to 0
        while md_pt_index < length(md_pt_text)
            set md_pt_character to text.slice(md_pt_text, md_pt_index, 1)
            if md_pt_character is "." then
                if md_pt_seen_point then
                    give back nothing
                end
                set md_pt_seen_point to yes
            else
                if text.index_of("0123456789", md_pt_character) is nothing then
                    give back nothing
                end
                set md_pt_digits to md_pt_digits + md_pt_character
                if md_pt_seen_point then
                    set md_pt_scale to md_pt_scale + 1
                end
            end
            set md_pt_index to md_pt_index + 1
        end
        if length(md_pt_digits) is 0 then
            give back nothing
        end
        if md_pt_scale > MD_MAX_PLACES then
            give back nothing
        end
        set md_pt_coeff_text to md_pt_digits
        if md_pt_negative then
            set md_pt_coeff_text to "-" + md_pt_coeff_text
        end
        set md_pt_coefficient to nothing
        try
            set md_pt_coefficient to decimal.from_text(md_pt_coeff_text)
        catch problem
            give back nothing
        end
        give back _md_make(md_pt_coefficient, md_pt_scale)
    end
    to _md_scalar_decimal(value, label)
        if type_of(value) is "decimal" then
            give back value
        end
        if is_number(value) then
            set md_sd_number to nothing
            try
                set md_sd_number to decimal.from_number(value)
            catch problem
                set md_sd_number to nothing
            end
            if md_sd_number is nothing then
                give back _md_fail(label + " cannot be represented as a decimal")
            end
            give back md_sd_number
        end
        if is_text(value) then
            set md_sd_record to _md_parse_text(value)
            if md_sd_record is nothing then
                give back _md_fail(label + " is not a decimal")
            end
            give back md_sd_record.value
        end
        give back _md_fail(label + " is not a decimal")
    end
    to _md_rescale_record(record, places)
        set md_rsc_scale to _md_require_scale(places)
        set md_rsc_coefficient to _md_scalar_decimal(record.coefficient, "coefficient")
        set md_rsc_text to decimal.to_text(md_rsc_coefficient)
        set md_rsc_negative to no
        if length(md_rsc_text) > 0 then
            if text.slice(md_rsc_text, 0, 1) is "-" then
                set md_rsc_negative to yes
                set md_rsc_text to text.slice(md_rsc_text, 1, length(md_rsc_text) - 1)
            end
        end
        if not _md_is_digits(md_rsc_text) then
            give back _md_fail("coefficient must be a whole number")
        end
        set md_rsc_text to _md_leading_zero_strip(md_rsc_text)
        if md_rsc_scale >= record.scale then
            set md_rsc_text to md_rsc_text + _md_zeros(md_rsc_scale - record.scale)
        else
            set md_rsc_trim to record.scale - md_rsc_scale
            set md_rsc_divisor to "1" + _md_zeros(md_rsc_trim)
            set md_rsc_parts to _md_big_divmod(md_rsc_text, md_rsc_divisor)
            set md_rsc_text to md_rsc_parts.quotient
            if _md_big_compare(md_rsc_parts.remainder, _md_big_subtract(md_rsc_divisor, md_rsc_parts.remainder)) >= 0 then
                set md_rsc_text to _md_big_add(md_rsc_text, "1")
            end
        end
        set md_rsc_text to _md_leading_zero_strip(md_rsc_text)
        if md_rsc_negative and md_rsc_text is not "0" then
            set md_rsc_text to "-" + md_rsc_text
        end
        set md_rsc_decimal to nothing
        try
            set md_rsc_decimal to decimal.from_text(md_rsc_text)
        catch problem
            give back _md_fail("value exceeds the supported decimal range")
        end
        give back _md_make(md_rsc_decimal, md_rsc_scale)
    end
    to _md_to_record(value)
        if is_record(value) then
            if _md_has(value, "coefficient") or _md_has(value, "units") or _md_has(value, "mantissa") then
                set md_tr_coefficient to nothing
                if _md_has(value, "coefficient") then
                    set md_tr_coefficient to value.coefficient
                else if _md_has(value, "units") then
                    set md_tr_coefficient to value.units
                else
                    set md_tr_coefficient to value.mantissa
                end
                set md_tr_scale to 0
                if _md_has(value, "scale") then
                    set md_tr_scale to value.scale
                end
                if is_text(md_tr_coefficient) then
                    set md_tr_coeff_probe to md_tr_coefficient
                    if length(md_tr_coeff_probe) > 0 then
                        set md_tr_coeff_first to text.slice(md_tr_coeff_probe, 0, 1)
                        if md_tr_coeff_first is "+" or md_tr_coeff_first is "-" then
                            set md_tr_coeff_probe to text.slice(md_tr_coeff_probe, 1, length(md_tr_coeff_probe) - 1)
                        end
                    end
                    if not _md_is_digits(md_tr_coeff_probe) then
                        give back _md_fail("coefficient must be a whole number")
                    end
                end
                set md_tr_coeff_dec to _md_scalar_decimal(md_tr_coefficient, "coefficient")
                if contains(decimal.to_text(md_tr_coeff_dec), ".") then
                    give back _md_fail("coefficient must be a whole number")
                end
                give back _md_make(md_tr_coeff_dec, md_tr_scale)
            end
            if _md_has(value, "value") then
                if type_of(value.value) is "decimal" then
                    if _md_has(value, "scale") then
                        set md_tr_value_scale to _md_require_scale(value.scale)
                        set md_tr_value_record to _md_parse_text(decimal.to_text(value.value))
                        if md_tr_value_record is nothing then
                            give back _md_fail("value exceeds the supported decimal range")
                        end
                        give back _md_rescale_record(md_tr_value_record, md_tr_value_scale)
                    end
                    give back _md_parse_text(decimal.to_text(value.value))
                end
            end
            if _md_has(value, "text") then
                give back _md_parse_text(value.text)
            end
            if _md_has(value, "fixed") then
                give back _md_parse_text(value.fixed)
            end
            give back _md_fail("a decimal record needs coefficient/scale, value, text, or fixed fields")
        end
        if type_of(value) is "decimal" then
            give back _md_parse_text(decimal.to_text(value))
        end
        if is_text(value) then
            give back _md_parse_text(value)
        end
        if is_number(value) then
            set md_tr_number_text to nothing
            try
                set md_tr_number_text to decimal.to_text(decimal.from_number(value))
            catch problem
                set md_tr_number_text to nothing
            end
            if md_tr_number_text is nothing then
                give back _md_fail("number cannot be represented as a decimal")
            end
            give back _md_parse_text(md_tr_number_text)
        end
        give back _md_fail("expected decimal text, a number, a decimal, or a decimal record")
    end
    to _md_require_record(value, label)
        set md_rr_record to _md_to_record(value)
        if md_rr_record is nothing then
            give back _md_fail(label + " is not a valid decimal")
        end
        give back md_rr_record
    end
    to _md_format_value(value, places)
        set md_fv_coefficient to math.round(value * _md_pow10(places))
        give back _md_make(md_fv_coefficient, places).fixed
    end
    to parse_decimal(value)
        set md_pd_record to nothing
        try
            set md_pd_record to _md_to_record(value)
        catch problem
            set md_pd_record to nothing
        end
        give back md_pd_record
    end
    to add_decimal(first, second)
        set md_add_first to _md_require_record(first, "first operand")
        set md_add_second to _md_require_record(second, "second operand")
        set md_add_scale to md_add_first.scale
        if md_add_second.scale > md_add_scale then
            set md_add_scale to md_add_second.scale
        end
        set md_add_value to md_add_first.value + md_add_second.value
        set md_add_coefficient to math.round(md_add_value * _md_pow10(md_add_scale))
        give back _md_make(md_add_coefficient, md_add_scale)
    end
    to sub_decimal(first, second)
        set md_sub_first to _md_require_record(first, "first operand")
        set md_sub_second to _md_require_record(second, "second operand")
        set md_sub_scale to md_sub_first.scale
        if md_sub_second.scale > md_sub_scale then
            set md_sub_scale to md_sub_second.scale
        end
        set md_sub_value to md_sub_first.value - md_sub_second.value
        set md_sub_coefficient to math.round(md_sub_value * _md_pow10(md_sub_scale))
        give back _md_make(md_sub_coefficient, md_sub_scale)
    end
    to mul_decimal(first, second)
        set md_mul_first to _md_require_record(first, "first operand")
        set md_mul_second to _md_require_record(second, "second operand")
        set md_mul_scale to md_mul_first.scale + md_mul_second.scale
        if md_mul_scale > MD_MAX_PLACES then
            if md_mul_first.sign is 0 or md_mul_second.sign is 0 then
                give back _md_make(0, MD_MAX_PLACES)
            end
            set md_mul_first_coefficient to math.abs(_md_scalar_decimal(md_mul_first.coefficient, "coefficient"))
            set md_mul_second_coefficient to math.abs(_md_scalar_decimal(md_mul_second.coefficient, "coefficient"))
            set md_mul_product_text to _md_big_multiply(decimal.to_text(md_mul_first_coefficient), decimal.to_text(md_mul_second_coefficient))
            set md_mul_trim to md_mul_scale - MD_MAX_PLACES
            if _md_zero_count(md_mul_product_text) < md_mul_trim then
                give back _md_fail("multiplication result needs " + to_text(md_mul_scale) + " fractional places; at most " + to_text(MD_MAX_PLACES) + " are supported")
            end
            set md_mul_product_text to text.slice(md_mul_product_text, 0, length(md_mul_product_text) - md_mul_trim)
            set md_mul_scale to md_mul_scale - md_mul_trim
            if md_mul_first.sign is not md_mul_second.sign then
                set md_mul_product_text to "-" + md_mul_product_text
            end
            set md_mul_coefficient to nothing
            try
                set md_mul_coefficient to decimal.from_text(md_mul_product_text)
            catch problem
                give back _md_fail("value exceeds the supported decimal range")
            end
            give back _md_make(md_mul_coefficient, md_mul_scale)
        end
        set md_mul_value to md_mul_first.value * md_mul_second.value
        set md_mul_coefficient to math.round(md_mul_value * _md_pow10(md_mul_scale))
        give back _md_make(md_mul_coefficient, md_mul_scale)
    end
    to div_decimal(first, second, places)
        set md_div_first to _md_require_record(first, "first operand")
        set md_div_second to _md_require_record(second, "second operand")
        if md_div_second.sign is 0 then
            give back _md_fail("cannot divide by zero")
        end
        set md_div_scale to 0
        if places is nothing then
            set md_div_scale to MD_MAX_PLACES
        else
            set md_div_scale to _md_require_scale(places)
        end
        if md_div_first.sign is 0 then
            give back _md_make(0, md_div_scale)
        end
        set md_div_first_coefficient to math.abs(_md_scalar_decimal(md_div_first.coefficient, "coefficient"))
        set md_div_second_coefficient to math.abs(_md_scalar_decimal(md_div_second.coefficient, "coefficient"))
        set md_div_numerator_text to decimal.to_text(md_div_first_coefficient) + _md_zeros(md_div_second.scale + md_div_scale)
        set md_div_denominator_text to decimal.to_text(md_div_second_coefficient) + _md_zeros(md_div_first.scale)
        set md_div_common to _md_zero_count(md_div_numerator_text)
        if _md_zero_count(md_div_denominator_text) < md_div_common then
            set md_div_common to _md_zero_count(md_div_denominator_text)
        end
        if md_div_common > 0 then
            set md_div_numerator_text to text.slice(md_div_numerator_text, 0, length(md_div_numerator_text) - md_div_common)
            set md_div_denominator_text to text.slice(md_div_denominator_text, 0, length(md_div_denominator_text) - md_div_common)
        end
        set md_div_parts to _md_big_divmod(md_div_numerator_text, md_div_denominator_text)
        set md_div_quotient_text to md_div_parts.quotient
        if _md_big_compare(md_div_parts.remainder, _md_big_subtract(md_div_denominator_text, md_div_parts.remainder)) >= 0 then
            set md_div_quotient_text to _md_big_add(md_div_quotient_text, "1")
        end
        if md_div_quotient_text is not "0" and md_div_first.sign is not md_div_second.sign then
            set md_div_quotient_text to "-" + md_div_quotient_text
        end
        set md_div_coefficient to nothing
        try
            set md_div_coefficient to decimal.from_text(md_div_quotient_text)
        catch problem
            give back _md_fail("value exceeds the supported decimal range")
        end
        give back _md_make(md_div_coefficient, md_div_scale)
    end
    to negate_decimal(value)
        set md_neg_record to _md_require_record(value, "value")
        set md_neg_value to md_neg_record.value * decimal.from_text("-1")
        set md_neg_coefficient to math.round(md_neg_value * _md_pow10(md_neg_record.scale))
        give back _md_make(md_neg_coefficient, md_neg_record.scale)
    end
    to abs_decimal(value)
        set md_abs_record to _md_require_record(value, "value")
        set md_abs_coefficient to math.round(math.abs(md_abs_record.value) * _md_pow10(md_abs_record.scale))
        give back _md_make(md_abs_coefficient, md_abs_record.scale)
    end
    to rescale_decimal(value, places)
        set md_rs_record to _md_require_record(value, "value")
        give back _md_rescale_record(md_rs_record, places)
    end
    to round_decimal(value, places)
        give back rescale_decimal(value, places)
    end
    to compare_decimal(first, second)
        set md_cmp_first to _md_require_record(first, "first operand")
        set md_cmp_second to _md_require_record(second, "second operand")
        if md_cmp_first.value < md_cmp_second.value then
            give back -1
        end
        if md_cmp_first.value > md_cmp_second.value then
            give back 1
        end
        give back 0
    end
    to is_zero_decimal(value)
        set md_zero_record to _md_require_record(value, "value")
        if md_zero_record.sign is 0 then
            give back yes
        end
        give back no
    end
    to format_decimal(value, places)
        set md_fmt_record to _md_require_record(value, "value")
        if places is nothing then
            give back md_fmt_record.text
        end
        set md_fmt_places to _md_require_scale(places)
        if md_fmt_places >= md_fmt_record.scale then
            if md_fmt_record.scale is 0 and md_fmt_places > 0 then
                give back md_fmt_record.fixed + "." + _md_zeros(md_fmt_places)
            end
            give back md_fmt_record.fixed + _md_zeros(md_fmt_places - md_fmt_record.scale)
        end
        give back _md_format_value(md_fmt_record.value, md_fmt_places)
    end
    export all
end
