// data_duration_parse - Go-style signed duration parsing and formatting.
//
// Parses duration strings such as "1h30m", "250ms", and "-2.5s" into signed
// integer nanoseconds. Supported units are ns, us, ms, s, m, and h. Signs may
// appear only once at the start. Whitespace, bare numbers, unknown units,
// malformed decimals, and values outside the signed int64 nanosecond range are
// rejected with catchable errors. Fractional components are truncated toward
// zero using exact decimal string arithmetic.
//
// The grammar follows Go time.ParseDuration (BSD-3-Clause). The implementation
// is original pure Redblue with no FFI, native shims, or external processes.

module data_duration_parse
    constant DDP_MAX_TEXT_LENGTH to 1048576
    constant DDP_INT64_POS_MAX to "9223372036854775807"
    constant DDP_INT64_NEG_MAX to "9223372036854775808"
    constant DDP_DIGITS to "0123456789"
    constant DDP_LETTERS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

    to _ddp_fail(reason)
        assert(no, "data_duration_parse: " + reason)
        give back nothing
    end

    to _ddp_is_digit(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        give back text.index_of(DDP_DIGITS, character) is not nothing
    end

    to _ddp_is_letter(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        give back text.index_of(DDP_LETTERS, character) is not nothing
    end

    to _ddp_is_space(character)
        if character is " " or character is "\t" or character is "\n" or character is "\r" then
            give back yes
        end
        give back no
    end

    to _ddp_is_finite_number(value)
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

    to _ddp_norm(digits)
        set ddp_n_index to 0
        set ddp_n_total to length(digits)
        while ddp_n_index < ddp_n_total
            if text.slice(digits, ddp_n_index, 1) is not "0" then
                break
            end
            set ddp_n_index to ddp_n_index + 1
        end
        if ddp_n_index >= ddp_n_total then
            give back "0"
        end
        give back text.slice(digits, ddp_n_index, ddp_n_total - ddp_n_index)
    end

    to _ddp_compare(left, right)
        set ddp_c_left to _ddp_norm(left)
        set ddp_c_right to _ddp_norm(right)
        if length(ddp_c_left) < length(ddp_c_right) then
            give back -1
        end
        if length(ddp_c_left) > length(ddp_c_right) then
            give back 1
        end
        set ddp_c_index to 0
        while ddp_c_index < length(ddp_c_left)
            set ddp_c_a to text.index_of(DDP_DIGITS, text.slice(ddp_c_left, ddp_c_index, 1))
            set ddp_c_b to text.index_of(DDP_DIGITS, text.slice(ddp_c_right, ddp_c_index, 1))
            if ddp_c_a < ddp_c_b then
                give back -1
            end
            if ddp_c_a > ddp_c_b then
                give back 1
            end
            set ddp_c_index to ddp_c_index + 1
        end
        give back 0
    end

    to _ddp_add(left, right)
        set ddp_a_left to _ddp_norm(left)
        set ddp_a_right to _ddp_norm(right)
        set ddp_a_i to length(ddp_a_left) - 1
        set ddp_a_j to length(ddp_a_right) - 1
        set ddp_a_carry to 0
        set ddp_a_parts to []
        while ddp_a_i >= 0 or ddp_a_j >= 0 or ddp_a_carry > 0
            set ddp_a_sum to ddp_a_carry
            if ddp_a_i >= 0 then
                set ddp_a_sum to ddp_a_sum + text.index_of(DDP_DIGITS, text.slice(ddp_a_left, ddp_a_i, 1))
                set ddp_a_i to ddp_a_i - 1
            end
            if ddp_a_j >= 0 then
                set ddp_a_sum to ddp_a_sum + text.index_of(DDP_DIGITS, text.slice(ddp_a_right, ddp_a_j, 1))
                set ddp_a_j to ddp_a_j - 1
            end
            append("ddp_a_parts", to_text(ddp_a_sum % 10))
            set ddp_a_carry to math.floor(ddp_a_sum / 10)
        end
        give back _ddp_norm(text.join(reverse(ddp_a_parts), ""))
    end

    to _ddp_mul_small(digits, multiplier)
        set ddp_m_digits to _ddp_norm(digits)
        if ddp_m_digits is "0" or multiplier is 0 then
            give back "0"
        end
        set ddp_m_parts to []
        set ddp_m_carry to 0
        set ddp_m_index to length(ddp_m_digits) - 1
        while ddp_m_index >= 0
            set ddp_m_digit to text.index_of(DDP_DIGITS, text.slice(ddp_m_digits, ddp_m_index, 1))
            set ddp_m_product to ddp_m_digit * multiplier + ddp_m_carry
            append("ddp_m_parts", to_text(ddp_m_product % 10))
            set ddp_m_carry to math.floor(ddp_m_product / 10)
            set ddp_m_index to ddp_m_index - 1
        end
        while ddp_m_carry > 0
            append("ddp_m_parts", to_text(ddp_m_carry % 10))
            set ddp_m_carry to math.floor(ddp_m_carry / 10)
        end
        give back _ddp_norm(text.join(reverse(ddp_m_parts), ""))
    end

    to _ddp_truncate_pow10(digits, places)
        set ddp_t_digits to _ddp_norm(digits)
        if places <= 0 then
            give back ddp_t_digits
        end
        if length(ddp_t_digits) <= places then
            give back "0"
        end
        give back _ddp_norm(text.slice(ddp_t_digits, 0, length(ddp_t_digits) - places))
    end

    to _ddp_unit_multiplier(unit)
        if unit is "ns" then
            give back 1
        end
        if unit is "us" then
            give back 1000
        end
        if unit is "ms" then
            give back 1000000
        end
        if unit is "s" then
            give back 1000000000
        end
        if unit is "m" then
            give back 60000000000
        end
        if unit is "h" then
            give back 3600000000000
        end
        _ddp_fail("unknown duration unit '" + unit + "'; supported units are ns, us, ms, s, m, h")
        give back 0
    end

    to _ddp_parse_component(source, start_index)
        set ddp_pc_total to length(source)
        set ddp_pc_index to start_index
        set ddp_pc_whole_start to ddp_pc_index
        while ddp_pc_index < ddp_pc_total
            if _ddp_is_digit(text.slice(source, ddp_pc_index, 1)) then
                set ddp_pc_index to ddp_pc_index + 1
            else
                break
            end
        end
        set ddp_pc_whole to text.slice(source, ddp_pc_whole_start, ddp_pc_index - ddp_pc_whole_start)
        set ddp_pc_fraction to ""
        if ddp_pc_index < ddp_pc_total then
            if text.slice(source, ddp_pc_index, 1) is "." then
                set ddp_pc_index to ddp_pc_index + 1
                set ddp_pc_fraction_start to ddp_pc_index
                while ddp_pc_index < ddp_pc_total
                    if _ddp_is_digit(text.slice(source, ddp_pc_index, 1)) then
                        set ddp_pc_index to ddp_pc_index + 1
                    else
                        break
                    end
                end
                set ddp_pc_fraction to text.slice(source, ddp_pc_fraction_start, ddp_pc_index - ddp_pc_fraction_start)
                if ddp_pc_fraction is "" then
                    _ddp_fail("duration contains an invalid number")
                end
            end
        end
        if ddp_pc_whole is "" and ddp_pc_fraction is "" then
            _ddp_fail("duration component must start with a number")
        end
        set ddp_pc_unit_start to ddp_pc_index
        while ddp_pc_index < ddp_pc_total
            if _ddp_is_letter(text.slice(source, ddp_pc_index, 1)) then
                set ddp_pc_index to ddp_pc_index + 1
            else
                break
            end
        end
        set ddp_pc_unit to text.slice(source, ddp_pc_unit_start, ddp_pc_index - ddp_pc_unit_start)
        if ddp_pc_unit is "" then
            _ddp_fail("duration component must have a unit")
        end
        give back {whole: ddp_pc_whole, fraction: ddp_pc_fraction, unit: ddp_pc_unit, finish: ddp_pc_index}
    end

    to _ddp_component_nanos(component)
        set ddp_cn_multiplier to _ddp_unit_multiplier(component.unit)
        set ddp_cn_whole to _ddp_norm(component.whole)
        if length(ddp_cn_whole) > 19 then
            _ddp_fail("duration overflows int64 nanoseconds")
        end
        set ddp_cn_part to _ddp_mul_small(ddp_cn_whole, ddp_cn_multiplier)
        if component.fraction is not "" then
            set ddp_cn_product to _ddp_mul_small(component.fraction, ddp_cn_multiplier)
            set ddp_cn_fraction_nanos to _ddp_truncate_pow10(ddp_cn_product, length(component.fraction))
            set ddp_cn_part to _ddp_add(ddp_cn_part, ddp_cn_fraction_nanos)
        end
        give back ddp_cn_part
    end

    to parse_duration(source)
        if not is_text(source) then
            _ddp_fail("duration must be text")
        end
        if length(source) > DDP_MAX_TEXT_LENGTH then
            _ddp_fail("duration text is too long")
        end
        if source is "" then
            _ddp_fail("duration must not be empty")
        end

        set ddp_pd_index to 0
        set ddp_pd_negative to no
        set ddp_pd_first to text.slice(source, 0, 1)
        if ddp_pd_first is "-" or ddp_pd_first is "+" then
            if ddp_pd_first is "-" then
                set ddp_pd_negative to yes
            end
            set ddp_pd_index to 1
            if ddp_pd_index >= length(source) then
                _ddp_fail("duration must include a value")
            end
            set ddp_pd_second to text.slice(source, ddp_pd_index, 1)
            if ddp_pd_second is "-" or ddp_pd_second is "+" then
                _ddp_fail("duration must not contain repeated signs")
            end
        end

        set ddp_pd_total to "0"
        set ddp_pd_seen to no
        set ddp_pd_limit to DDP_INT64_POS_MAX
        if ddp_pd_negative then
            set ddp_pd_limit to DDP_INT64_NEG_MAX
        end
        while ddp_pd_index < length(source)
            set ddp_pd_character to text.slice(source, ddp_pd_index, 1)
            if _ddp_is_space(ddp_pd_character) then
                _ddp_fail("durations must not contain whitespace")
            end
            if not _ddp_is_digit(ddp_pd_character) and ddp_pd_character is not "." then
                _ddp_fail("unexpected character '" + ddp_pd_character + "' in duration")
            end
            set ddp_pd_component to _ddp_parse_component(source, ddp_pd_index)
            set ddp_pd_index to ddp_pd_component.finish
            set ddp_pd_total to _ddp_add(ddp_pd_total, _ddp_component_nanos(ddp_pd_component))
            if _ddp_compare(ddp_pd_total, ddp_pd_limit) > 0 then
                _ddp_fail("duration overflows int64 nanoseconds")
            end
            set ddp_pd_seen to yes
        end
        if not ddp_pd_seen then
            _ddp_fail("duration must contain a number")
        end
        if ddp_pd_total is "0" then
            give back 0
        end
        if ddp_pd_negative then
            give back -to_number(ddp_pd_total)
        end
        give back to_number(ddp_pd_total)
    end

    to _ddp_require_nanos(value)
        if not _ddp_is_finite_number(value) then
            _ddp_fail("duration nanoseconds must be a finite number")
        end
        if value is not math.floor(value) then
            _ddp_fail("duration nanoseconds must be a whole number")
        end
        if value > 0 and value >= 9223372036854775808 then
            _ddp_fail("duration overflows int64 nanoseconds")
        end
        if value < 0 and value < -9223372036854775808 then
            _ddp_fail("duration overflows int64 nanoseconds")
        end
        give back value
    end

    to duration_to_nanos(value)
        if is_text(value) then
            give back parse_duration(value)
        end
        give back _ddp_require_nanos(value)
    end

    to format_duration(nanos)
        set ddp_fd_total to _ddp_require_nanos(nanos)
        if ddp_fd_total is 0 then
            give back "0s"
        end
        set ddp_fd_negative to no
        set ddp_fd_remaining to ddp_fd_total
        if ddp_fd_total < 0 then
            set ddp_fd_negative to yes
            set ddp_fd_remaining to 0 - ddp_fd_total
        end
        set ddp_fd_units to ["h", "m", "s", "ms", "us", "ns"]
        set ddp_fd_factors to [3600000000000, 60000000000, 1000000000, 1000000, 1000, 1]
        set ddp_fd_parts to []
        set ddp_fd_index to 0
        while ddp_fd_index < length(ddp_fd_factors)
            set ddp_fd_factor to ddp_fd_factors[ddp_fd_index]
            set ddp_fd_count to math.floor(ddp_fd_remaining / ddp_fd_factor)
            if ddp_fd_count > 0 then
                set ddp_fd_remaining to ddp_fd_remaining - ddp_fd_count * ddp_fd_factor
                append("ddp_fd_parts", to_text(ddp_fd_count) + ddp_fd_units[ddp_fd_index])
            end
            set ddp_fd_index to ddp_fd_index + 1
        end
        set ddp_fd_text to text.join(ddp_fd_parts, "")
        if ddp_fd_negative then
            give back "-" + ddp_fd_text
        end
        give back ddp_fd_text
    end

    to validate_duration(value)
        try
            if is_text(value) then
                parse_duration(value)
            else
                _ddp_require_nanos(value)
            end
        catch ddp_vd_problem
            give back no
        end
        give back yes
    end

    export parse_duration, format_duration, duration_to_nanos, validate_duration
end
