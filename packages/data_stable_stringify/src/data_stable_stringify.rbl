// data_stable_stringify - deterministic JSON canonical serialization.
//
// stable_stringify and canonicalize serialize JSON-compatible Redblue values
// with object keys sorted lexicographically at every level, arrays kept in
// input order, and numbers rendered in ECMAScript-compatible form. sort_keys
// returns a recursively key-sorted copy of a value, and escape_json_string
// escapes one text as a JavaScript-compatible JSON string literal.
//
// The design follows RFC 8785 (JSON Canonicalization Scheme) and the MIT
// licensed json-stable-stringify package. The implementation is original pure
// Redblue and uses no host-language bindings.

module data_stable_stringify
    constant DS_MAX_DEPTH to 512
    constant DS_HEX_DIGITS to "0123456789abcdef"
    constant DS_ZERO_EXPONENT to 1000000000000000000000
    constant DS_SMALL_EXPONENT to 0.000001

    to _ds_fail(reason)
        assert(no, "data_stable_stringify: " + reason)
        give back nothing
    end

    to _ds_char_code(character)
        set ds_cc_bytes to bytes_from_text(character)
        if length(ds_cc_bytes) is 1 then
            give back ds_cc_bytes[0]
        end
        if length(ds_cc_bytes) is 2 then
            give back (ds_cc_bytes[0] - 192) * 64 + (ds_cc_bytes[1] - 128)
        end
        if length(ds_cc_bytes) is 3 then
            give back (ds_cc_bytes[0] - 224) * 4096 + (ds_cc_bytes[1] - 128) * 64 + (ds_cc_bytes[2] - 128)
        end
        if length(ds_cc_bytes) is 4 then
            give back (ds_cc_bytes[0] - 240) * 262144 + (ds_cc_bytes[1] - 128) * 4096 + (ds_cc_bytes[2] - 128) * 64 + (ds_cc_bytes[3] - 128)
        end
        give back -1
    end

    to _ds_hex4_digits(code)
        set ds_hex_high to math.floor(code / 4096) % 16
        set ds_hex_mid1 to math.floor(code / 256) % 16
        set ds_hex_mid2 to math.floor(code / 16) % 16
        set ds_hex_low to code % 16
        give back text.slice(DS_HEX_DIGITS, ds_hex_high, 1) + text.slice(DS_HEX_DIGITS, ds_hex_mid1, 1) + text.slice(DS_HEX_DIGITS, ds_hex_mid2, 1) + text.slice(DS_HEX_DIGITS, ds_hex_low, 1)
    end

    to _ds_hex4(code)
        give back "\\u" + _ds_hex4_digits(code)
    end

    to _ds_utf16_sort_key(value)
        set ds_u16_out to ""
        set ds_u16_index to 0
        while ds_u16_index is less than length(value)
            set ds_u16_character to text.slice(value, ds_u16_index, 1)
            set ds_u16_code to _ds_char_code(ds_u16_character)
            if ds_u16_code is less than 0 then
                set ds_u16_code to 65533
            end
            if ds_u16_code is greater than 65535 then
                set ds_u16_offset to ds_u16_code - 65536
                set ds_u16_high to math.floor(ds_u16_offset / 1024) + 55296
                set ds_u16_low to (ds_u16_offset % 1024) + 56320
                set ds_u16_out to ds_u16_out + _ds_hex4_digits(ds_u16_high) + _ds_hex4_digits(ds_u16_low)
            else
                set ds_u16_out to ds_u16_out + _ds_hex4_digits(ds_u16_code)
            end
            set ds_u16_index to ds_u16_index + 1
        end
        give back ds_u16_out
    end

    to _ds_sorted_keys(value)
        set ds_sort_raw to keys(value)
        set ds_sort_pairs to []
        set ds_sort_index to 0
        while ds_sort_index is less than length(ds_sort_raw)
            set ds_sort_name to ds_sort_raw[ds_sort_index]
            set ds_sort_pairs to push(ds_sort_pairs, {key: ds_sort_name, encoded: _ds_utf16_sort_key(ds_sort_name)})
            set ds_sort_index to ds_sort_index + 1
        end
        set ds_sort_pairs to sort(ds_sort_pairs, "encoded")
        set ds_sort_out to []
        set ds_sort_index to 0
        while ds_sort_index is less than length(ds_sort_pairs)
            set ds_sort_out to push(ds_sort_out, ds_sort_pairs[ds_sort_index].key)
            set ds_sort_index to ds_sort_index + 1
        end
        give back ds_sort_out
    end

    to _ds_trim_zeroes(digits)
        set ds_tz_end to length(digits)
        while ds_tz_end is greater than 1
            if text.slice(digits, ds_tz_end - 1, 1) is not "0" then
                break
            end
            set ds_tz_end to ds_tz_end - 1
        end
        give back text.slice(digits, 0, ds_tz_end)
    end

    to _ds_mantissa(digits)
        if length(digits) is 1 then
            give back digits
        end
        give back text.slice(digits, 0, 1) + "." + text.slice(digits, 1, length(digits) - 1)
    end

    to _ds_scientific_large(body)
        set ds_lg_parts to text.split(body, ".")
        set ds_lg_integer to ds_lg_parts[0]
        set ds_lg_fraction to ""
        if length(ds_lg_parts) is greater than 1 then
            set ds_lg_fraction to ds_lg_parts[1]
        end
        set ds_lg_digits to _ds_trim_zeroes(ds_lg_integer + ds_lg_fraction)
        set ds_lg_exponent to length(ds_lg_integer) - 1
        give back _ds_mantissa(ds_lg_digits) + "e+" + to_text(ds_lg_exponent)
    end

    to _ds_scientific_small(body)
        set ds_sm_parts to text.split(body, ".")
        set ds_sm_fraction to ""
        if length(ds_sm_parts) is greater than 1 then
            set ds_sm_fraction to ds_sm_parts[1]
        end
        set ds_sm_start to 0
        while ds_sm_start is less than length(ds_sm_fraction)
            if text.slice(ds_sm_fraction, ds_sm_start, 1) is not "0" then
                break
            end
            set ds_sm_start to ds_sm_start + 1
        end
        if ds_sm_start is greater than or equal to length(ds_sm_fraction) then
            give back "0"
        end
        set ds_sm_digits to text.slice(ds_sm_fraction, ds_sm_start, length(ds_sm_fraction) - ds_sm_start)
        set ds_sm_digits to _ds_trim_zeroes(ds_sm_digits)
        set ds_sm_exponent to 0 - (ds_sm_start + 1)
        give back _ds_mantissa(ds_sm_digits) + "e" + to_text(ds_sm_exponent)
    end

    to _ds_number_text(value)
        if not is_number(value) then
            _ds_fail("TypeError: number formatting needs a number")
        end
        if value is 0 then
            give back "0"
        end
        if value is not value then
            _ds_fail("NonFiniteError: NaN is not JSON-compatible")
        end
        set ds_nt_raw to to_text(value)
        set ds_nt_lower to lowercase(ds_nt_raw)
        if text.contains(ds_nt_lower, "nan") then
            _ds_fail("NonFiniteError: NaN is not JSON-compatible")
        end
        if text.contains(ds_nt_lower, "inf") then
            _ds_fail("NonFiniteError: infinity is not JSON-compatible")
        end
        set ds_nt_negative to text.starts_with(ds_nt_raw, "-")
        set ds_nt_body to ds_nt_raw
        if ds_nt_negative then
            set ds_nt_body to text.slice(ds_nt_raw, 1, length(ds_nt_raw) - 1)
        end
        set ds_nt_absolute to math.abs(value)
        if ds_nt_absolute is greater than or equal to DS_ZERO_EXPONENT then
            set ds_nt_body to _ds_scientific_large(ds_nt_body)
        else if ds_nt_absolute is less than DS_SMALL_EXPONENT then
            set ds_nt_body to _ds_scientific_small(ds_nt_body)
        end
        if ds_nt_negative then
            give back "-" + ds_nt_body
        end
        give back ds_nt_body
    end

    to escape_json_string(value, quoted)
        if not is_text(value) then
            _ds_fail("TypeError: escape_json_string needs text")
        end
        set ej_wrap to yes
        if quoted is no then
            set ej_wrap to no
        end
        if is_text(quoted) then
            set ej_word to lowercase(quoted)
            if ej_word is "no" or ej_word is "false" or ej_word is "unquoted" then
                set ej_wrap to no
            end
        end
        set ej_out to ""
        set ej_index to 0
        while ej_index is less than length(value)
            set ej_character to text.slice(value, ej_index, 1)
            set ej_code to _ds_char_code(ej_character)
            if ej_character is "\"" then
                set ej_out to ej_out + "\\\""
            else if ej_character is "\\" then
                set ej_out to ej_out + "\\\\"
            else if ej_code is 8 then
                set ej_out to ej_out + "\\b"
            else if ej_code is 9 then
                set ej_out to ej_out + "\\t"
            else if ej_code is 10 then
                set ej_out to ej_out + "\\n"
            else if ej_code is 12 then
                set ej_out to ej_out + "\\f"
            else if ej_code is 13 then
                set ej_out to ej_out + "\\r"
            else if ej_code is less than 32 then
                set ej_out to ej_out + _ds_hex4(ej_code)
            else
                set ej_out to ej_out + ej_character
            end
            set ej_index to ej_index + 1
        end
        if ej_wrap then
            give back "\"" + ej_out + "\""
        end
        give back ej_out
    end

    to _ds_push_reversed(work, tasks)
        set ds_pr_index to length(tasks) - 1
        while ds_pr_index is greater than or equal to 0
            set work to collections.push_right(work, tasks[ds_pr_index])
            set ds_pr_index to ds_pr_index - 1
        end
        give back work
    end

    to stable_stringify(value)
        set ds_ss_work to collections.deque([["value", value, 0]])
        set ds_ss_out to []
        while length(ds_ss_work) is greater than 0
            set ds_ss_popped to collections.pop_right(ds_ss_work)
            set ds_ss_work to ds_ss_popped.deque
            set ds_ss_task to ds_ss_popped.value
            if ds_ss_task[0] is "text" then
                set ds_ss_out to push(ds_ss_out, ds_ss_task[1])
            else
                set ds_ss_value to ds_ss_task[1]
                set ds_ss_depth to ds_ss_task[2]
                if ds_ss_depth is greater than DS_MAX_DEPTH then
                    _ds_fail("CycleError: circular reference or nesting deeper than " + to_text(DS_MAX_DEPTH) + " levels")
                end
                if ds_ss_value is nothing then
                    set ds_ss_out to push(ds_ss_out, "null")
                else if type_of(ds_ss_value) is "yes/no" then
                    if ds_ss_value then
                        set ds_ss_out to push(ds_ss_out, "true")
                    else
                        set ds_ss_out to push(ds_ss_out, "false")
                    end
                else if is_text(ds_ss_value) then
                    set ds_ss_out to push(ds_ss_out, escape_json_string(ds_ss_value))
                else if is_number(ds_ss_value) then
                    set ds_ss_out to push(ds_ss_out, _ds_number_text(ds_ss_value))
                else if is_list(ds_ss_value) then
                    set ds_ss_children to [["text", "["]]
                    set ds_ss_index to 0
                    while ds_ss_index is less than length(ds_ss_value)
                        if ds_ss_index is greater than 0 then
                            set ds_ss_children to push(ds_ss_children, ["text", ","])
                        end
                        set ds_ss_children to push(ds_ss_children, ["value", ds_ss_value[ds_ss_index], ds_ss_depth + 1])
                        set ds_ss_index to ds_ss_index + 1
                    end
                    set ds_ss_children to push(ds_ss_children, ["text", "]"])
                    set ds_ss_work to _ds_push_reversed(ds_ss_work, ds_ss_children)
                else if is_record(ds_ss_value) then
                    set ds_ss_keys to _ds_sorted_keys(ds_ss_value)
                    set ds_ss_children to [["text", "{"]]
                    set ds_ss_index to 0
                    while ds_ss_index is less than length(ds_ss_keys)
                        if ds_ss_index is greater than 0 then
                            set ds_ss_children to push(ds_ss_children, ["text", ","])
                        end
                        set ds_ss_key to ds_ss_keys[ds_ss_index]
                        set ds_ss_children to push(ds_ss_children, ["text", escape_json_string(ds_ss_key) + ":"])
                        set ds_ss_children to push(ds_ss_children, ["value", collections.field(ds_ss_value, ds_ss_key), ds_ss_depth + 1])
                        set ds_ss_index to ds_ss_index + 1
                    end
                    set ds_ss_children to push(ds_ss_children, ["text", "}"])
                    set ds_ss_work to _ds_push_reversed(ds_ss_work, ds_ss_children)
                else
                    _ds_fail("TypeError: " + type_of(ds_ss_value) + " is not JSON-compatible")
                end
            end
        end
        give back join(ds_ss_out, "")
    end

    to canonicalize(value)
        give back stable_stringify(value)
    end

    to sort_keys(value)
        set ds_sk_work to collections.deque([["visit", value, 0]])
        set ds_sk_results to collections.deque([])
        while length(ds_sk_work) is greater than 0
            set ds_sk_popped to collections.pop_right(ds_sk_work)
            set ds_sk_work to ds_sk_popped.deque
            set ds_sk_task to ds_sk_popped.value
            if ds_sk_task[0] is "visit" then
                set ds_sk_value to ds_sk_task[1]
                set ds_sk_depth to ds_sk_task[2]
                if ds_sk_depth is greater than DS_MAX_DEPTH then
                    _ds_fail("CycleError: circular reference or nesting deeper than " + to_text(DS_MAX_DEPTH) + " levels")
                end
                if is_record(ds_sk_value) then
                    set ds_sk_keys to _ds_sorted_keys(ds_sk_value)
                    set ds_sk_children to []
                    set ds_sk_index to 0
                    while ds_sk_index is less than length(ds_sk_keys)
                        set ds_sk_key to ds_sk_keys[ds_sk_index]
                        set ds_sk_children to push(ds_sk_children, ["visit", collections.field(ds_sk_value, ds_sk_key), ds_sk_depth + 1])
                        set ds_sk_index to ds_sk_index + 1
                    end
                    set ds_sk_work to collections.push_right(ds_sk_work, ["build_record", ds_sk_keys, length(ds_sk_keys)])
                    set ds_sk_work to _ds_push_reversed(ds_sk_work, ds_sk_children)
                else if is_list(ds_sk_value) then
                    set ds_sk_children to []
                    set ds_sk_index to 0
                    while ds_sk_index is less than length(ds_sk_value)
                        set ds_sk_children to push(ds_sk_children, ["visit", ds_sk_value[ds_sk_index], ds_sk_depth + 1])
                        set ds_sk_index to ds_sk_index + 1
                    end
                    set ds_sk_work to collections.push_right(ds_sk_work, ["build_list", length(ds_sk_value)])
                    set ds_sk_work to _ds_push_reversed(ds_sk_work, ds_sk_children)
                else if ds_sk_value is nothing or type_of(ds_sk_value) is "yes/no" or is_text(ds_sk_value) or is_number(ds_sk_value) then
                    if is_number(ds_sk_value) then
                        _ds_number_text(ds_sk_value)
                    end
                    set ds_sk_results to collections.push_right(ds_sk_results, ds_sk_value)
                else
                    _ds_fail("TypeError: " + type_of(ds_sk_value) + " is not JSON-compatible")
                end
            else if ds_sk_task[0] is "build_record" then
                set ds_sk_keys to ds_sk_task[1]
                set ds_sk_count to ds_sk_task[2]
                set ds_sk_values to []
                set ds_sk_index to 0
                while ds_sk_index is less than ds_sk_count
                    set ds_sk_popped to collections.pop_right(ds_sk_results)
                    set ds_sk_results to ds_sk_popped.deque
                    set ds_sk_values to push(ds_sk_values, ds_sk_popped.value)
                    set ds_sk_index to ds_sk_index + 1
                end
                set ds_sk_values to reverse(ds_sk_values)
                set ds_sk_results to collections.push_right(ds_sk_results, collections.namedtuple(ds_sk_keys, ds_sk_values))
            else if ds_sk_task[0] is "build_list" then
                set ds_sk_count to ds_sk_task[1]
                set ds_sk_values to []
                set ds_sk_index to 0
                while ds_sk_index is less than ds_sk_count
                    set ds_sk_popped to collections.pop_right(ds_sk_results)
                    set ds_sk_results to ds_sk_popped.deque
                    set ds_sk_values to push(ds_sk_values, ds_sk_popped.value)
                    set ds_sk_index to ds_sk_index + 1
                end
                set ds_sk_values to reverse(ds_sk_values)
                set ds_sk_results to collections.push_right(ds_sk_results, ds_sk_values)
            end
        end
        set ds_sk_popped to collections.pop_right(ds_sk_results)
        give back ds_sk_popped.value
    end

    export all
end
