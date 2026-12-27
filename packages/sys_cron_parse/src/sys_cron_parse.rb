// sys_cron_parse - pure Redblue cron expression parsing and evaluation.
//
// The public surface is parse_cron, validate_cron, next_after and
// matches_time. Five-field expressions use the classic
// minute/hour/day-of-month/month/day-of-week layout. Six-field expressions add
// a leading seconds field. Macros such as @daily and @hourly are expanded.
//
// Evaluation is deterministic and always uses UTC unless the supplied time
// record carries a utc_offset (minutes east of UTC). Epoch seconds are plain
// Redblue numbers, so no native clock, timezone database, or FFI is needed.
//
// The grammar and Vixie star-prefixed day-of-month / day-of-week intersection
// and unstarred union rule are modelled on the isochron crate (MIT OR
// Apache-2.0), cron-parser (MIT OR Apache-2.0), tpt-cron-parse (MIT OR
// Apache-2.0), and the crontab(5) manual. This is an original pure Redblue
// implementation with no upstream source code copied.
module sys_cron_parse
    constant SCP_SECONDS_PER_DAY to 86400
    constant SCP_SEARCH_DAYS to 146400
    constant SCP_WHITESPACE to " \t\n\r"
    constant SCP_MAX_EXPRESSION_LENGTH to 4096
    constant SCP_MAX_FIELD_LENGTH to 1024
    constant SCP_MAX_LIST_ITEMS to 256
    constant SCP_MAX_TIME_TEXT_LENGTH to 256
    constant SCP_MAX_NUMBER_DIGITS to 308
    constant SCP_MAX_OFFSET_MINUTES to 1439
    constant SCP_MIN_YEAR to -999999
    constant SCP_MAX_YEAR to 999999
    constant SCP_MIN_EPOCH to -9000000000000000
    constant SCP_MAX_EPOCH to 9000000000000000
    constant SCP_MONTH_NAMES to {jan: 1, january: 1, feb: 2, february: 2, mar: 3, march: 3, apr: 4, april: 4, may: 5, jun: 6, june: 6, jul: 7, july: 7, aug: 8, august: 8, sep: 9, sept: 9, september: 9, oct: 10, october: 10, nov: 11, november: 11, dec: 12, december: 12}
    constant SCP_DAY_NAMES to {sun: 0, sunday: 0, mon: 1, monday: 1, tue: 2, tues: 2, tuesday: 2, wed: 3, weds: 3, wednesday: 3, thu: 4, thur: 4, thurs: 4, thursday: 4, fri: 5, friday: 5, sat: 6, saturday: 6}
    to _scp_fail(reason)
        assert(no, "sys_cron_parse: " + reason)
        give back nothing
    end
    to _scp_is_digit(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", character) is not nothing
    end
    to _scp_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set scp_iad_index to 0
        while scp_iad_index < length(value)
            if not _scp_is_digit(text.slice(value, scp_iad_index, 1)) then
                give back no
            end
            set scp_iad_index to scp_iad_index + 1
        end
        give back yes
    end
    to _scp_char_code(character)
        set scp_cc_bytes to bytes.from_text(character)
        if length(scp_cc_bytes) is 1 then
            give back scp_cc_bytes[0]
        end
        if length(scp_cc_bytes) is 2 then
            give back (scp_cc_bytes[0] - 192) * 64 + (scp_cc_bytes[1] - 128)
        end
        if length(scp_cc_bytes) is 3 then
            give back (scp_cc_bytes[0] - 224) * 4096 + (scp_cc_bytes[1] - 128) * 64 + (scp_cc_bytes[2] - 128)
        end
        if length(scp_cc_bytes) is 4 then
            give back (scp_cc_bytes[0] - 240) * 262144 + (scp_cc_bytes[1] - 128) * 4096 + (scp_cc_bytes[2] - 128) * 64 + (scp_cc_bytes[3] - 128)
        end
        give back -1
    end
    to _scp_hex_code(value, width)
        set scp_hc_hex to "0123456789abcdef"
        set scp_hc_result to ""
        set scp_hc_remaining to value
        set scp_hc_index to 0
        while scp_hc_index < width
            set scp_hc_digit to scp_hc_remaining % 16
            set scp_hc_result to text.slice(scp_hc_hex, scp_hc_digit, 1) + scp_hc_result
            set scp_hc_remaining to math.floor(scp_hc_remaining / 16)
            set scp_hc_index to scp_hc_index + 1
        end
        give back scp_hc_result
    end
    to _scp_is_unsafe_fragment_code(code)
        if code < 0 then
            give back yes
        end
        if code < 32 then
            give back yes
        end
        if code >= 127 and code <= 159 then
            give back yes
        end
        if code is 173 then
            give back yes
        end
        if code >= 1536 and code <= 1541 then
            give back yes
        end
        if code is 1564 then
            give back yes
        end
        if code is 1757 then
            give back yes
        end
        if code is 1807 then
            give back yes
        end
        if code >= 2192 and code <= 2193 then
            give back yes
        end
        if code is 2274 then
            give back yes
        end
        if code is 6158 then
            give back yes
        end
        if code is 160 then
            give back yes
        end
        if code is 5760 then
            give back yes
        end
        if code >= 8192 and code <= 8202 then
            give back yes
        end
        if code >= 8203 and code <= 8207 then
            give back yes
        end
        if code is 8232 or code is 8233 then
            give back yes
        end
        if code >= 8234 and code <= 8238 then
            give back yes
        end
        if code is 8239 then
            give back yes
        end
        if code >= 8288 and code <= 8292 then
            give back yes
        end
        if code >= 8294 and code <= 8303 then
            give back yes
        end
        if code is 8287 then
            give back yes
        end
        if code is 12288 then
            give back yes
        end
        if code is 65279 then
            give back yes
        end
        if code >= 65529 and code <= 65531 then
            give back yes
        end
        if code >= 78896 and code <= 78911 then
            give back yes
        end
        if code is 69821 or code is 69837 then
            give back yes
        end
        if code >= 113824 and code <= 113827 then
            give back yes
        end
        if code >= 119155 and code <= 119162 then
            give back yes
        end
        if code is 917505 then
            give back yes
        end
        if code >= 917536 and code <= 917631 then
            give back yes
        end
        give back no
    end
    to _scp_sanitize_fragment(value)
        if not is_text(value) then
            give back ""
        end
        set scp_sf_result to ""
        set scp_sf_index to 0
        while scp_sf_index < length(value)
            set scp_sf_character to text.slice(value, scp_sf_index, 1)
            set scp_sf_code to _scp_char_code(scp_sf_character)
            if scp_sf_code < 0 then
                set scp_sf_result to scp_sf_result + bytes.text([92]) + "ufffd"
            else if scp_sf_code is 92 then
                set scp_sf_result to scp_sf_result + bytes.text([92]) + bytes.text([92])
            else if scp_sf_code is 34 then
                set scp_sf_result to scp_sf_result + bytes.text([92]) + bytes.text([34])
            else if scp_sf_code is 39 then
                set scp_sf_result to scp_sf_result + bytes.text([92]) + "'"
            else if _scp_is_unsafe_fragment_code(scp_sf_code) then
                if scp_sf_code < 32 or scp_sf_code is 127 then
                    set scp_sf_result to scp_sf_result + bytes.text([92]) + "x" + _scp_hex_code(scp_sf_code, 2)
                else if scp_sf_code >= 128 and scp_sf_code <= 159 then
                    set scp_sf_result to scp_sf_result + bytes.text([92]) + "u00" + _scp_hex_code(scp_sf_code, 2)
                else if scp_sf_code <= 65535 then
                    set scp_sf_result to scp_sf_result + bytes.text([92]) + "u" + _scp_hex_code(scp_sf_code, 4)
                else
                    set scp_sf_result to scp_sf_result + bytes.text([92]) + "U" + _scp_hex_code(scp_sf_code, 8)
                end
            else
                set scp_sf_result to scp_sf_result + scp_sf_character
            end
            set scp_sf_index to scp_sf_index + 1
        end
        give back scp_sf_result
    end
    to _scp_digits_to_number(text_value, label)
        set scp_dtn_digits to text_value
        while length(scp_dtn_digits) > 1 and text.slice(scp_dtn_digits, 0, 1) is "0"
            set scp_dtn_digits to text.slice(scp_dtn_digits, 1, length(scp_dtn_digits) - 1)
        end
        if length(scp_dtn_digits) > SCP_MAX_NUMBER_DIGITS then
            _scp_fail(label + " is too large")
        end
        give back to_number(scp_dtn_digits)
    end
    to _scp_is_finite_number(value)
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
    to _scp_is_integer(value)
        if not _scp_is_finite_number(value) then
            give back no
        end
        give back math.floor(value) is value
    end
    to _scp_integer_in_range(value, min_value, max_value)
        if not _scp_is_integer(value) then
            give back no
        end
        if value < min_value or value > max_value then
            give back no
        end
        give back yes
    end
    to _scp_require_integer_in_range(value, label, min_value, max_value)
        if not _scp_integer_in_range(value, min_value, max_value) then
            _scp_fail(label + " must be a whole number from " + to_text(min_value) + " to " + to_text(max_value))
        end
        give back value
    end
    to _scp_require_offset(value, label)
        give back _scp_require_integer_in_range(value, label, 0 - SCP_MAX_OFFSET_MINUTES, SCP_MAX_OFFSET_MINUTES)
    end
    to _scp_require_epoch(value, label)
        give back _scp_require_integer_in_range(value, label, SCP_MIN_EPOCH, SCP_MAX_EPOCH)
    end
    to _scp_valid_values_array(values, min_value, max_value)
        if not is_list(values) then
            give back no
        end
        if length(values) is 0 then
            give back no
        end
        set scp_vva_previous to nothing
        for each scp_vva_value in values
            if not _scp_integer_in_range(scp_vva_value, min_value, max_value) then
                give back no
            end
            if scp_vva_previous is not nothing then
                if scp_vva_value <= scp_vva_previous then
                    give back no
                end
            end
            set scp_vva_previous to scp_vva_value
        end
        give back yes
    end
    to _scp_optional_values_valid(record, name, min_value, max_value)
        if not (name is in keys(record)) then
            give back yes
        end
        give back _scp_valid_values_array(collections.field(record, name), min_value, max_value)
    end
    to _scp_expected_field_names(has_seconds)
        if has_seconds is yes then
            give back ["second", "minute", "hour", "day_of_month", "month", "day_of_week"]
        end
        give back ["minute", "hour", "day_of_month", "month", "day_of_week"]
    end
    to _scp_field_bounds(name)
        if name is "second" or name is "minute" then
            give back [0, 59]
        end
        if name is "hour" then
            give back [0, 23]
        end
        if name is "day_of_month" then
            give back [1, 31]
        end
        if name is "month" then
            give back [1, 12]
        end
        give back [0, 6]
    end
    to _scp_valid_field_metadata(fields, has_seconds)
        if not is_list(fields) then
            give back no
        end
        set scp_vfm_names to _scp_expected_field_names(has_seconds)
        if length(fields) is not length(scp_vfm_names) then
            give back no
        end
        set scp_vfm_index to 0
        while scp_vfm_index < length(fields)
            set scp_vfm_field to fields[scp_vfm_index]
            if not is_record(scp_vfm_field) then
                give back no
            end
            if not ("name" is in keys(scp_vfm_field)) then
                give back no
            end
            if not is_text(scp_vfm_field.name) then
                give back no
            end
            if scp_vfm_field.name is not scp_vfm_names[scp_vfm_index] then
                give back no
            end
            if not ("values" is in keys(scp_vfm_field)) then
                give back no
            end
            set scp_vfm_bounds to _scp_field_bounds(scp_vfm_field.name)
            if not _scp_valid_values_array(scp_vfm_field.values, scp_vfm_bounds[0], scp_vfm_bounds[1]) then
                give back no
            end
            if "wildcard" is in keys(scp_vfm_field) then
                if not (scp_vfm_field.wildcard is yes or scp_vfm_field.wildcard is no) then
                    give back no
                end
            end
            if "star" is in keys(scp_vfm_field) then
                if not (scp_vfm_field.star is yes or scp_vfm_field.star is no) then
                    give back no
                end
            end
            if "text" is in keys(scp_vfm_field) and not is_text(scp_vfm_field.text) then
                give back no
            end
            if "raw" is in keys(scp_vfm_field) and not is_text(scp_vfm_field.raw) then
                give back no
            end
            if "field_type" is in keys(scp_vfm_field) and not is_text(scp_vfm_field.field_type) then
                give back no
            end
            set scp_vfm_index to scp_vfm_index + 1
        end
        give back yes
    end
    to _scp_mod(value, divisor)
        give back value - math.floor(value / divisor) * divisor
    end
    to _scp_split_whitespace(value)
        set scp_sw_result to []
        set scp_sw_start to 0
        set scp_sw_in_token to no
        set scp_sw_index to 0
        while scp_sw_index < length(value)
            set scp_sw_character to text.slice(value, scp_sw_index, 1)
            if text.index_of(SCP_WHITESPACE, scp_sw_character) is nothing then
                if not scp_sw_in_token then
                    set scp_sw_start to scp_sw_index
                    set scp_sw_in_token to yes
                end
            else
                if scp_sw_in_token then
                    set scp_sw_result to push(scp_sw_result, text.slice(value, scp_sw_start, scp_sw_index - scp_sw_start))
                    set scp_sw_in_token to no
                end
            end
            set scp_sw_index to scp_sw_index + 1
        end
        if scp_sw_in_token then
            set scp_sw_result to push(scp_sw_result, text.slice(value, scp_sw_start, length(value) - scp_sw_start))
        end
        give back scp_sw_result
    end
    to _scp_trim(value)
        if not is_text(value) then
            give back value
        end
        set scp_tr_start to 0
        set scp_tr_finish to length(value)
        set scp_tr_scanning to yes
        while scp_tr_scanning
            if scp_tr_start >= scp_tr_finish then
                set scp_tr_scanning to no
            else if text.index_of(SCP_WHITESPACE, text.slice(value, scp_tr_start, 1)) is nothing then
                set scp_tr_scanning to no
            else
                set scp_tr_start to scp_tr_start + 1
            end
        end
        set scp_tr_scanning to yes
        while scp_tr_scanning
            if scp_tr_finish <= scp_tr_start then
                set scp_tr_scanning to no
            else if text.index_of(SCP_WHITESPACE, text.slice(value, scp_tr_finish - 1, 1)) is nothing then
                set scp_tr_scanning to no
            else
                set scp_tr_finish to scp_tr_finish - 1
            end
        end
        if scp_tr_start is scp_tr_finish then
            give back ""
        end
        give back text.slice(value, scp_tr_start, scp_tr_finish - scp_tr_start)
    end
    to _scp_macro_expand(value)
        set scp_me_name to lowercase(_scp_trim(value))
        if scp_me_name is "@yearly" or scp_me_name is "@annually" then
            give back {text: "0 0 1 1 *", has_seconds: no}
        end
        if scp_me_name is "@monthly" then
            give back {text: "0 0 1 * *", has_seconds: no}
        end
        if scp_me_name is "@weekly" then
            give back {text: "0 0 * * 0", has_seconds: no}
        end
        if scp_me_name is "@daily" or scp_me_name is "@midnight" then
            give back {text: "0 0 * * *", has_seconds: no}
        end
        if scp_me_name is "@hourly" then
            give back {text: "0 * * * *", has_seconds: no}
        end
        if scp_me_name is "@minutely" then
            give back {text: "* * * * *", has_seconds: no}
        end
        if scp_me_name is "@secondly" then
            give back {text: "* * * * * *", has_seconds: yes}
        end
        if scp_me_name is "@weekdays" then
            give back {text: "0 0 * * 1-5", has_seconds: no}
        end
        if scp_me_name is "@weekends" then
            give back {text: "0 0 * * 0,6", has_seconds: no}
        end
        _scp_fail("unknown cron macro '" + _scp_sanitize_fragment(_scp_trim(value)) + "'")
        give back nothing
    end
    to _scp_field_value(token, label, min_value, max_value, names)
        set scp_fv_text to lowercase(_scp_trim(token))
        if scp_fv_text is "" then
            _scp_fail(label + " contains an empty value")
        end
        set scp_fv_value to nothing
        if _scp_is_all_digits(scp_fv_text) then
            set scp_fv_value to _scp_digits_to_number(scp_fv_text, label + " value")
        else
            if names is nothing then
                _scp_fail(label + " value '" + _scp_sanitize_fragment(token) + "' is not numeric")
            end
            if not (scp_fv_text is in keys(names)) then
                _scp_fail(label + " value '" + _scp_sanitize_fragment(token) + "' is not recognised")
            end
            set scp_fv_value to collections.field(names, scp_fv_text)
        end
        if scp_fv_value < min_value or scp_fv_value > max_value then
            _scp_fail(label + " value " + to_text(scp_fv_value) + " is outside " + to_text(min_value) + "-" + to_text(max_value))
        end
        give back scp_fv_value
    end
    to _scp_add_field_value(values, value, is_dow)
        set scp_afv_value to value
        if is_dow then
            if scp_afv_value is 7 then
                set scp_afv_value to 0
            end
        end
        if scp_afv_value is in values then
            give back values
        end
        give back push(values, scp_afv_value)
    end
    to _scp_parse_field(raw, label, min_value, max_value, names, is_dow)
        if not is_text(raw) then
            _scp_fail(label + " field must be text")
        end
        set scp_pf_text to lowercase(_scp_trim(raw))
        if scp_pf_text is "" then
            _scp_fail(label + " field must not be empty")
        end
        if length(scp_pf_text) > SCP_MAX_FIELD_LENGTH then
            _scp_fail(label + " field is too long")
        end
        if text.index_of(scp_pf_text, "?") is not nothing then
            if not is_dow and label is not "day_of_month" then
                _scp_fail(label + " does not support '?' wildcard")
            end
        end
        set scp_pf_wildcard to no
        if scp_pf_text is "*" or scp_pf_text is "?" then
            set scp_pf_wildcard to yes
        end
        set scp_pf_star to no
        if starts_with(scp_pf_text, "*") or starts_with(scp_pf_text, "?") then
            set scp_pf_star to yes
        end
        set scp_pf_values to []
        set scp_pf_parts to text.split(scp_pf_text, ",")
        if length(scp_pf_parts) > SCP_MAX_LIST_ITEMS then
            _scp_fail(label + " field has too many list items")
        end
        for each scp_pf_raw_part in scp_pf_parts
            set scp_pf_part to _scp_trim(scp_pf_raw_part)
            if scp_pf_part is "" then
                _scp_fail(label + " field contains an empty list item")
            end
            set scp_pf_step to 1
            set scp_pf_has_step to no
            set scp_pf_slash to text.index_of(scp_pf_part, "/")
            set scp_pf_base to scp_pf_part
            if scp_pf_slash is not nothing then
                set scp_pf_step_text to text.slice(scp_pf_part, scp_pf_slash + 1, length(scp_pf_part) - scp_pf_slash - 1)
                if not _scp_is_all_digits(scp_pf_step_text) then
                    _scp_fail(label + " step must be a positive whole number")
                end
                set scp_pf_step to _scp_digits_to_number(scp_pf_step_text, label + " step")
                if scp_pf_step < 1 then
                    _scp_fail(label + " step must be at least 1")
                end
                set scp_pf_base to text.slice(scp_pf_part, 0, scp_pf_slash)
                if scp_pf_base is "" then
                    _scp_fail(label + " step is missing a base value")
                end
                set scp_pf_has_step to yes
            end
            set scp_pf_low to nothing
            set scp_pf_high to nothing
            if scp_pf_base is "*" or scp_pf_base is "?" then
                set scp_pf_low to min_value
                set scp_pf_high to max_value
            else
                set scp_pf_dash to text.index_of(scp_pf_base, "-")
                if scp_pf_dash is not nothing then
                    set scp_pf_left to text.slice(scp_pf_base, 0, scp_pf_dash)
                    set scp_pf_right to text.slice(scp_pf_base, scp_pf_dash + 1, length(scp_pf_base) - scp_pf_dash - 1)
                    if scp_pf_left is "" or scp_pf_right is "" then
                        _scp_fail(label + " range must have two endpoints")
                    end
                    set scp_pf_low to _scp_field_value(scp_pf_left, label, min_value, max_value, names)
                    set scp_pf_high to _scp_field_value(scp_pf_right, label, min_value, max_value, names)
                    if scp_pf_low > scp_pf_high then
                        _scp_fail(label + " range must not wrap")
                    end
                else
                    set scp_pf_low to _scp_field_value(scp_pf_base, label, min_value, max_value, names)
                    if scp_pf_has_step then
                        set scp_pf_high to max_value
                    else
                        set scp_pf_high to scp_pf_low
                    end
                end
            end
            if is_dow and scp_pf_has_step and not (scp_pf_base is "*" or scp_pf_base is "?") then
                if text.index_of(scp_pf_base, "-") is nothing and scp_pf_low is 7 then
                    _scp_fail(label + " step cannot start from the Sunday alias 7")
                end
            end
            set scp_pf_cursor to scp_pf_low
            while scp_pf_cursor <= scp_pf_high
                set scp_pf_values to _scp_add_field_value(scp_pf_values, scp_pf_cursor, is_dow)
                set scp_pf_cursor to scp_pf_cursor + scp_pf_step
            end
        end
        if length(scp_pf_values) is 0 then
            _scp_fail(label + " field has no values")
        end
        set scp_pf_values to sort(scp_pf_values)
        give back {name: label, field_type: label, raw: raw, text: scp_pf_text, values: scp_pf_values, min: min_value, max: max_value, wildcard: scp_pf_wildcard, star: scp_pf_star}
    end
    to _scp_is_parsed(value)
        if not is_record(value) then
            give back no
        end
        set scp_ip_required to ["kind", "has_seconds", "second", "minute", "hour", "day_of_month", "month", "day_of_week", "dom_restricted", "dow_restricted"]
        for each scp_ip_key in scp_ip_required
            if not (scp_ip_key is in keys(value)) then
                give back no
            end
        end
        if value.kind is not "cron" then
            give back no
        end
        if "day_of_month_restricted" is in keys(value) then
            set scp_ip_dmr to value.day_of_month_restricted
            if scp_ip_dmr is yes then
                set scp_ip_dmr to yes
            else if scp_ip_dmr is no then
                set scp_ip_dmr to no
            else
                give back no
            end
        end
        if "day_of_week_restricted" is in keys(value) then
            set scp_ip_dwr to value.day_of_week_restricted
            if scp_ip_dwr is yes then
                set scp_ip_dwr to yes
            else if scp_ip_dwr is no then
                set scp_ip_dwr to no
            else
                give back no
            end
        end
        if "source" is in keys(value) and not is_text(value.source) then
            give back no
        end
        if "raw" is in keys(value) and not is_text(value.raw) then
            give back no
        end
        if "text" is in keys(value) and not is_text(value.text) then
            give back no
        end
        if "expression" is in keys(value) and not is_text(value.expression) then
            give back no
        end
        if "macro" is in keys(value) then
            if value.macro is not nothing and not is_text(value.macro) then
                give back no
            end
        end
        if "epoch" is in keys(value) then
            if not _scp_integer_in_range(value.epoch, SCP_MIN_EPOCH, SCP_MAX_EPOCH) then
                give back no
            end
        end
        if "timestamp" is in keys(value) then
            if not _scp_integer_in_range(value.timestamp, SCP_MIN_EPOCH, SCP_MAX_EPOCH) then
                give back no
            end
        end
        if "epoch" is in keys(value) and "timestamp" is in keys(value) then
            if value.epoch is not value.timestamp then
                give back no
            end
        end
        if "fields" is in keys(value) and not is_list(value.fields) then
            give back no
        end
        if "day_of_month_star" is in keys(value) then
            set scp_ip_dms to value.day_of_month_star
            if scp_ip_dms is yes then
                set scp_ip_dms to yes
            else if scp_ip_dms is no then
                set scp_ip_dms to no
            else
                give back no
            end
        end
        if "day_of_week_star" is in keys(value) then
            set scp_ip_dws to value.day_of_week_star
            if scp_ip_dws is yes then
                set scp_ip_dws to yes
            else if scp_ip_dws is no then
                set scp_ip_dws to no
            else
                give back no
            end
        end
        set scp_ip_hs to value.has_seconds
        if scp_ip_hs is yes then
            set scp_ip_hs to yes
        else if scp_ip_hs is no then
            set scp_ip_hs to no
        else
            give back no
        end
        if "fields" is in keys(value) then
            if not _scp_valid_field_metadata(value.fields, value.has_seconds) then
                give back no
            end
        end
        set scp_ip_domr to value.dom_restricted
        if scp_ip_domr is yes then
            set scp_ip_domr to yes
        else if scp_ip_domr is no then
            set scp_ip_domr to no
        else
            give back no
        end
        set scp_ip_dowr to value.dow_restricted
        if scp_ip_dowr is yes then
            set scp_ip_dowr to yes
        else if scp_ip_dowr is no then
            set scp_ip_dowr to no
        else
            give back no
        end
        if "dom_star" is in keys(value) then
            set scp_ip_doms to value.dom_star
            if scp_ip_doms is yes then
                set scp_ip_doms to yes
            else if scp_ip_doms is no then
                set scp_ip_doms to no
            else
                give back no
            end
            if scp_ip_doms is no and value.dom_restricted is no then
                give back no
            end
        end
        if "dow_star" is in keys(value) then
            set scp_ip_dows to value.dow_star
            if scp_ip_dows is yes then
                set scp_ip_dows to yes
            else if scp_ip_dows is no then
                set scp_ip_dows to no
            else
                give back no
            end
            if scp_ip_dows is no and value.dow_restricted is no then
                give back no
            end
        end
        if "day_of_month_star" is in keys(value) then
            if "dom_star" is in keys(value) then
                if value.day_of_month_star is not value.dom_star then
                    give back no
                end
            else
                set scp_ip_derived_dom_star to not value.dom_restricted
                if value.day_of_month_star is not scp_ip_derived_dom_star then
                    give back no
                end
            end
        end
        if "day_of_week_star" is in keys(value) then
            if "dow_star" is in keys(value) then
                if value.day_of_week_star is not value.dow_star then
                    give back no
                end
            else
                set scp_ip_derived_dow_star to not value.dow_restricted
                if value.day_of_week_star is not scp_ip_derived_dow_star then
                    give back no
                end
            end
        end
        if not _scp_valid_values_array(value.second, 0, 59) then
            give back no
        end
        if not _scp_valid_values_array(value.minute, 0, 59) then
            give back no
        end
        if not _scp_valid_values_array(value.hour, 0, 23) then
            give back no
        end
        if not _scp_valid_values_array(value.day_of_month, 1, 31) then
            give back no
        end
        if not _scp_valid_values_array(value.month, 1, 12) then
            give back no
        end
        if not _scp_valid_values_array(value.day_of_week, 0, 6) then
            give back no
        end
        if value.has_seconds is no then
            if length(value.second) is not 1 or value.second[0] is not 0 then
                give back no
            end
        end
        if value.dom_restricted is no and length(value.day_of_month) is not 31 then
            give back no
        end
        if value.dow_restricted is no and length(value.day_of_week) is not 7 then
            give back no
        end
        if "day_of_month_restricted" is in keys(value) then
            if value.day_of_month_restricted is not value.dom_restricted then
                give back no
            end
        end
        if "day_of_week_restricted" is in keys(value) then
            if value.day_of_week_restricted is not value.dow_restricted then
                give back no
            end
        end
        if not _scp_optional_values_valid(value, "seconds", 0, 59) then
            give back no
        end
        if not _scp_optional_values_valid(value, "minutes", 0, 59) then
            give back no
        end
        if not _scp_optional_values_valid(value, "hours", 0, 23) then
            give back no
        end
        if not _scp_optional_values_valid(value, "days_of_month", 1, 31) then
            give back no
        end
        if not _scp_optional_values_valid(value, "dom", 1, 31) then
            give back no
        end
        if not _scp_optional_values_valid(value, "months", 1, 12) then
            give back no
        end
        if not _scp_optional_values_valid(value, "days_of_week", 0, 6) then
            give back no
        end
        if not _scp_optional_values_valid(value, "dow", 0, 6) then
            give back no
        end
        if "utc_offset" is in keys(value) then
            if not _scp_integer_in_range(value.utc_offset, 0 - SCP_MAX_OFFSET_MINUTES, SCP_MAX_OFFSET_MINUTES) then
                give back no
            end
        end
        if "offset_minutes" is in keys(value) then
            if not _scp_integer_in_range(value.offset_minutes, 0 - SCP_MAX_OFFSET_MINUTES, SCP_MAX_OFFSET_MINUTES) then
                give back no
            end
        end
        if "utc_offset" is in keys(value) and "offset_minutes" is in keys(value) then
            if value.utc_offset is not value.offset_minutes then
                give back no
            end
        end
        give back yes
    end
    to _scp_parse_text(expression)
        if length(expression) > SCP_MAX_EXPRESSION_LENGTH then
            _scp_fail("expression is too long")
        end
        set scp_pt_source to _scp_trim(expression)
        if scp_pt_source is "" then
            _scp_fail("expression must not be empty")
        end
        set scp_pt_expression to scp_pt_source
        set scp_pt_macro to nothing
        if starts_with(scp_pt_source, "@") then
            set scp_pt_expanded to _scp_macro_expand(scp_pt_source)
            set scp_pt_expression to scp_pt_expanded.text
            set scp_pt_macro to lowercase(scp_pt_source)
        end
        set scp_pt_parts to _scp_split_whitespace(scp_pt_expression)
        set scp_pt_count to length(scp_pt_parts)
        set scp_pt_has_seconds to no
        if scp_pt_count is 6 then
            set scp_pt_has_seconds to yes
        else if scp_pt_count is not 5 then
            _scp_fail("expression must have 5 or 6 fields, found " + to_text(scp_pt_count))
        end
        set scp_pt_offset to 0
        if scp_pt_has_seconds then
            set scp_pt_second to _scp_parse_field(scp_pt_parts[0], "second", 0, 59, nothing, no)
            set scp_pt_offset to 1
        else
            set scp_pt_second to _scp_parse_field("0", "second", 0, 59, nothing, no)
        end
        set scp_pt_minute to _scp_parse_field(scp_pt_parts[scp_pt_offset], "minute", 0, 59, nothing, no)
        set scp_pt_hour to _scp_parse_field(scp_pt_parts[scp_pt_offset + 1], "hour", 0, 23, nothing, no)
        set scp_pt_dom to _scp_parse_field(scp_pt_parts[scp_pt_offset + 2], "day_of_month", 1, 31, nothing, no)
        set scp_pt_month to _scp_parse_field(scp_pt_parts[scp_pt_offset + 3], "month", 1, 12, SCP_MONTH_NAMES, no)
        set scp_pt_dow to _scp_parse_field(scp_pt_parts[scp_pt_offset + 4], "day_of_week", 0, 7, SCP_DAY_NAMES, yes)
        set scp_pt_dom_restricted to not scp_pt_dom.wildcard
        set scp_pt_dow_restricted to not scp_pt_dow.wildcard
        set scp_pt_dom_star to scp_pt_dom.star
        set scp_pt_dow_star to scp_pt_dow.star
        set scp_pt_fields to []
        if scp_pt_has_seconds then
            set scp_pt_fields to push(scp_pt_fields, scp_pt_second)
        end
        set scp_pt_fields to push(scp_pt_fields, scp_pt_minute)
        set scp_pt_fields to push(scp_pt_fields, scp_pt_hour)
        set scp_pt_fields to push(scp_pt_fields, scp_pt_dom)
        set scp_pt_fields to push(scp_pt_fields, scp_pt_month)
        set scp_pt_fields to push(scp_pt_fields, scp_pt_dow)
        give back {kind: "cron", source: _scp_trim(expression), raw: _scp_trim(expression), text: scp_pt_source, expression: scp_pt_expression, macro: scp_pt_macro, fields: scp_pt_fields, has_seconds: scp_pt_has_seconds, second: scp_pt_second.values, seconds: scp_pt_second.values, minute: scp_pt_minute.values, minutes: scp_pt_minute.values, hour: scp_pt_hour.values, hours: scp_pt_hour.values, day_of_month: scp_pt_dom.values, days_of_month: scp_pt_dom.values, dom: scp_pt_dom.values, month: scp_pt_month.values, months: scp_pt_month.values, day_of_week: scp_pt_dow.values, days_of_week: scp_pt_dow.values, dow: scp_pt_dow.values, second_field: scp_pt_second, minute_field: scp_pt_minute, hour_field: scp_pt_hour, day_of_month_field: scp_pt_dom, month_field: scp_pt_month, day_of_week_field: scp_pt_dow, dom_restricted: scp_pt_dom_restricted, dow_restricted: scp_pt_dow_restricted, day_of_month_restricted: scp_pt_dom_restricted, day_of_week_restricted: scp_pt_dow_restricted, dom_star: scp_pt_dom_star, dow_star: scp_pt_dow_star, day_of_month_star: scp_pt_dom_star, day_of_week_star: scp_pt_dow_star}
    end
    to parse_cron(expression)
        if _scp_is_parsed(expression) then
            give back expression
        end
        if is_record(expression) then
            _scp_fail("expression record must be produced by parse_cron")
        end
        if not is_text(expression) then
            _scp_fail("expression must be text or a parsed cron record")
        end
        give back _scp_parse_text(expression)
    end
    to validate_cron(expression)
        set scp_vc_valid to yes
        try
            set scp_vc_parsed to parse_cron(expression)
            set scp_vc_valid to scp_vc_parsed is not nothing
        catch scp_vc_problem
            set scp_vc_valid to no
        end
        give back scp_vc_valid
    end
    to _scp_days_from_civil(year, month, day)
        set scp_dfc_year to year
        if month <= 2 then
            set scp_dfc_year to year - 1
        end
        set scp_dfc_era to math.floor(scp_dfc_year / 400)
        set scp_dfc_yoe to scp_dfc_year - scp_dfc_era * 400
        set scp_dfc_mp to month + 9
        if month > 2 then
            set scp_dfc_mp to month - 3
        end
        set scp_dfc_doy to math.floor((153 * scp_dfc_mp + 2) / 5) + day - 1
        set scp_dfc_doe to scp_dfc_yoe * 365 + math.floor(scp_dfc_yoe / 4) - math.floor(scp_dfc_yoe / 100) + scp_dfc_doy
        give back scp_dfc_era * 146097 + scp_dfc_doe - 719468
    end
    to _scp_civil_from_days(days)
        set scp_cfd_z to days + 719468
        set scp_cfd_era to math.floor(scp_cfd_z / 146097)
        set scp_cfd_doe to scp_cfd_z - scp_cfd_era * 146097
        set scp_cfd_yoe to math.floor((scp_cfd_doe - math.floor(scp_cfd_doe / 1460) + math.floor(scp_cfd_doe / 36524) - math.floor(scp_cfd_doe / 146096)) / 365)
        set scp_cfd_year to scp_cfd_yoe + scp_cfd_era * 400
        set scp_cfd_doy to scp_cfd_doe - (365 * scp_cfd_yoe + math.floor(scp_cfd_yoe / 4) - math.floor(scp_cfd_yoe / 100))
        set scp_cfd_mp to math.floor((5 * scp_cfd_doy + 2) / 153)
        set scp_cfd_day to scp_cfd_doy - math.floor((153 * scp_cfd_mp + 2) / 5) + 1
        set scp_cfd_month to scp_cfd_mp + 3
        if scp_cfd_mp >= 10 then
            set scp_cfd_month to scp_cfd_mp - 9
        end
        if scp_cfd_month <= 2 then
            set scp_cfd_year to scp_cfd_year + 1
        end
        give back {year: scp_cfd_year, month: scp_cfd_month, day: scp_cfd_day}
    end
    to _scp_components_from_epoch(epoch, offset_minutes)
        set scp_cfe_epoch to math.floor(epoch)
        set scp_cfe_local to scp_cfe_epoch + offset_minutes * 60
        set scp_cfe_days to math.floor(scp_cfe_local / SCP_SECONDS_PER_DAY)
        set scp_cfe_remainder to scp_cfe_local - scp_cfe_days * SCP_SECONDS_PER_DAY
        set scp_cfe_civil to _scp_civil_from_days(scp_cfe_days)
        set scp_cfe_hour to math.floor(scp_cfe_remainder / 3600)
        set scp_cfe_after_hour to scp_cfe_remainder - scp_cfe_hour * 3600
        set scp_cfe_minute to math.floor(scp_cfe_after_hour / 60)
        set scp_cfe_second to scp_cfe_after_hour - scp_cfe_minute * 60
        set scp_cfe_weekday to _scp_mod(scp_cfe_days + 4, 7)
        give back {epoch: scp_cfe_epoch, year: scp_cfe_civil.year, month: scp_cfe_civil.month, day: scp_cfe_civil.day, hour: scp_cfe_hour, minute: scp_cfe_minute, second: scp_cfe_second, weekday: scp_cfe_weekday, day_of_week: scp_cfe_weekday, days_since_epoch: scp_cfe_days, utc_offset: offset_minutes}
    end
    to _scp_epoch_from_components(year, month, day, hour, minute, second, offset_minutes)
        set scp_efc_days to _scp_days_from_civil(year, month, day)
        set scp_efc_local to scp_efc_days * SCP_SECONDS_PER_DAY + hour * 3600 + minute * 60 + second
        give back scp_efc_local - offset_minutes * 60
    end
    to _scp_parse_offset(value)
        if not is_text(value) then
            _scp_fail("UTC offset must be text")
        end
        set scp_po_text to _scp_trim(value)
        if length(scp_po_text) < 2 then
            _scp_fail("UTC offset is too short")
        end
        set scp_po_sign to 1
        set scp_po_first to text.slice(scp_po_text, 0, 1)
        if scp_po_first is "-" then
            set scp_po_sign to -1
        else if scp_po_first is not "+" then
            _scp_fail("UTC offset must start with + or -")
        end
        set scp_po_body to text.slice(scp_po_text, 1, length(scp_po_text) - 1)
        set scp_po_hours to 0
        set scp_po_minutes to 0
        set scp_po_colon to text.index_of(scp_po_body, ":")
        if scp_po_colon is not nothing then
            set scp_po_hour_text to text.slice(scp_po_body, 0, scp_po_colon)
            set scp_po_minute_text to text.slice(scp_po_body, scp_po_colon + 1, length(scp_po_body) - scp_po_colon - 1)
            if not _scp_is_all_digits(scp_po_hour_text) or not _scp_is_all_digits(scp_po_minute_text) then
                _scp_fail("UTC offset must contain digits")
            end
            if length(scp_po_hour_text) is not 2 or length(scp_po_minute_text) is not 2 then
                _scp_fail("UTC offset must be HH, HHMM, or HH:MM")
            end
            set scp_po_hours to _scp_digits_to_number(scp_po_hour_text, "UTC offset hours")
            set scp_po_minutes to _scp_digits_to_number(scp_po_minute_text, "UTC offset minutes")
        else if length(scp_po_body) is 4 then
            if not _scp_is_all_digits(scp_po_body) then
                _scp_fail("UTC offset must contain digits")
            end
            set scp_po_hours to _scp_digits_to_number(text.slice(scp_po_body, 0, 2), "UTC offset hours")
            set scp_po_minutes to _scp_digits_to_number(text.slice(scp_po_body, 2, 2), "UTC offset minutes")
        else if length(scp_po_body) is 2 then
            if not _scp_is_all_digits(scp_po_body) then
                _scp_fail("UTC offset must contain digits")
            end
            set scp_po_hours to _scp_digits_to_number(scp_po_body, "UTC offset hours")
        else
            _scp_fail("UTC offset must be HH, HHMM, or HH:MM")
        end
        if scp_po_hours > 23 or scp_po_minutes > 59 then
            _scp_fail("UTC offset is outside the valid range")
        end
        give back scp_po_sign * (scp_po_hours * 60 + scp_po_minutes)
    end
    to _scp_parse_iso_datetime(value, default_offset)
        if length(value) > SCP_MAX_TIME_TEXT_LENGTH then
            _scp_fail("time text is too long")
        end
        set scp_pid_text to _scp_trim(value)
        if length(scp_pid_text) > SCP_MAX_TIME_TEXT_LENGTH then
            _scp_fail("time text is too long")
        end
        if length(scp_pid_text) < 10 then
            _scp_fail("time text must be an ISO 8601 date or date-time")
        end
        set scp_pid_offset to default_offset
        set scp_pid_explicit_zone to no
        set scp_pid_work to scp_pid_text
        set scp_pid_had_z to no
        if ends_with(scp_pid_work, "z") or ends_with(scp_pid_work, "Z") then
            set scp_pid_had_z to yes
            set scp_pid_work to text.slice(scp_pid_work, 0, length(scp_pid_work) - 1)
        end
        set scp_pid_separator to text.index_of(scp_pid_work, "T")
        if scp_pid_separator is nothing then
            set scp_pid_separator to text.index_of(scp_pid_work, "t")
        end
        if scp_pid_separator is nothing then
            set scp_pid_separator to text.index_of(scp_pid_work, " ")
        end
        set scp_pid_date to scp_pid_work
        set scp_pid_time to "00:00:00"
        if scp_pid_separator is not nothing then
            set scp_pid_date to text.slice(scp_pid_work, 0, scp_pid_separator)
            set scp_pid_time to text.slice(scp_pid_work, scp_pid_separator + 1, length(scp_pid_work) - scp_pid_separator - 1)
        end
        set scp_pid_plus to text.index_of(scp_pid_time, "+")
        set scp_pid_minus to text.last_index_of(scp_pid_time, "-")
        if scp_pid_plus is not nothing and text.last_index_of(scp_pid_time, "+") is not scp_pid_plus then
            _scp_fail("time text has multiple UTC offsets")
        end
        if scp_pid_minus is not nothing and text.index_of(scp_pid_time, "-") is not scp_pid_minus then
            _scp_fail("time text has multiple UTC offsets")
        end
        if scp_pid_plus is not nothing and scp_pid_minus is not nothing then
            _scp_fail("time text has conflicting UTC offsets")
        end
        set scp_pid_zone_at to nothing
        if scp_pid_plus is not nothing then
            set scp_pid_zone_at to scp_pid_plus
        else if scp_pid_minus is not nothing then
            set scp_pid_zone_at to scp_pid_minus
        end
        if scp_pid_zone_at is not nothing then
            if scp_pid_had_z then
                _scp_fail("time text must not combine Z with a UTC offset")
            end
            set scp_pid_offset to _scp_parse_offset(text.slice(scp_pid_time, scp_pid_zone_at, length(scp_pid_time) - scp_pid_zone_at))
            set scp_pid_time to text.slice(scp_pid_time, 0, scp_pid_zone_at)
            set scp_pid_explicit_zone to yes
        else if scp_pid_had_z then
            set scp_pid_offset to 0
            set scp_pid_explicit_zone to yes
        end
        set scp_pid_date_parts to text.split(scp_pid_date, "-")
        if length(scp_pid_date_parts) is not 3 then
            _scp_fail("time text date must use YYYY-MM-DD")
        end
        if length(scp_pid_date_parts[0]) is not 4 or length(scp_pid_date_parts[1]) is not 2 or length(scp_pid_date_parts[2]) is not 2 then
            _scp_fail("time text date must use YYYY-MM-DD")
        end
        if not _scp_is_all_digits(scp_pid_date_parts[0]) or not _scp_is_all_digits(scp_pid_date_parts[1]) or not _scp_is_all_digits(scp_pid_date_parts[2]) then
            _scp_fail("time text date must use digits")
        end
        set scp_pid_year to to_number(scp_pid_date_parts[0])
        set scp_pid_month to to_number(scp_pid_date_parts[1])
        set scp_pid_day to to_number(scp_pid_date_parts[2])
        if scp_pid_month < 1 or scp_pid_month > 12 then
            _scp_fail("time text month is outside 1-12")
        end
        if scp_pid_day < 1 or scp_pid_day > 31 then
            _scp_fail("time text day is outside 1-31")
        end
        set scp_pid_time_parts to text.split(scp_pid_time, ":")
        if length(scp_pid_time_parts) < 2 or length(scp_pid_time_parts) > 3 then
            _scp_fail("time text clock must use HH:MM or HH:MM:SS")
        end
        if not _scp_is_all_digits(scp_pid_time_parts[0]) or length(scp_pid_time_parts[0]) is not 2 then
            _scp_fail("time text hours must be two digits")
        end
        if not _scp_is_all_digits(scp_pid_time_parts[1]) or length(scp_pid_time_parts[1]) is not 2 then
            _scp_fail("time text minutes must be two digits")
        end
        set scp_pid_hour to to_number(scp_pid_time_parts[0])
        set scp_pid_minute to to_number(scp_pid_time_parts[1])
        set scp_pid_second to 0
        if length(scp_pid_time_parts) is 3 then
            set scp_pid_second_text to scp_pid_time_parts[2]
            set scp_pid_dot to text.index_of(scp_pid_second_text, ".")
            if scp_pid_dot is not nothing then
                set scp_pid_fraction to text.slice(scp_pid_second_text, scp_pid_dot + 1, length(scp_pid_second_text) - scp_pid_dot - 1)
                if not _scp_is_all_digits(scp_pid_fraction) then
                    _scp_fail("time text fractional seconds must be digits")
                end
                set scp_pid_second_text to text.slice(scp_pid_second_text, 0, scp_pid_dot)
            end
            if not _scp_is_all_digits(scp_pid_second_text) or length(scp_pid_second_text) is not 2 then
                _scp_fail("time text seconds must be two digits")
            end
            set scp_pid_second to to_number(scp_pid_second_text)
        end
        if scp_pid_hour > 23 or scp_pid_minute > 59 or scp_pid_second > 59 then
            _scp_fail("time text clock is outside the valid range")
        end
        set scp_pid_epoch to _scp_epoch_from_components(scp_pid_year, scp_pid_month, scp_pid_day, scp_pid_hour, scp_pid_minute, scp_pid_second, scp_pid_offset)
        set scp_pid_check to _scp_components_from_epoch(scp_pid_epoch, scp_pid_offset)
        if scp_pid_check.year is not scp_pid_year or scp_pid_check.month is not scp_pid_month or scp_pid_check.day is not scp_pid_day then
            _scp_fail("time text date does not exist")
        end
        if scp_pid_explicit_zone then
            give back _scp_components_from_epoch(scp_pid_epoch, 0)
        end
        give back _scp_components_from_epoch(scp_pid_epoch, scp_pid_offset)
    end
    to _scp_time_info(value, default_offset)
        if is_number(value) then
            if not _scp_is_finite_number(value) then
                _scp_fail("time epoch must be a finite number")
            end
            if not _scp_is_integer(value) then
                _scp_fail("time epoch must be a whole number")
            end
            if value < SCP_MIN_EPOCH or value > SCP_MAX_EPOCH then
                _scp_fail("time epoch is outside the supported range")
            end
            give back _scp_components_from_epoch(value, default_offset)
        end
        if is_text(value) then
            give back _scp_parse_iso_datetime(value, default_offset)
        end
        if is_record(value) then
            set scp_ti_offset to default_offset
            set scp_ti_record_offset to nothing
            if "utc_offset" is in keys(value) then
                set scp_ti_record_offset to _scp_require_offset(value.utc_offset, "utc_offset")
            end
            if "offset_minutes" is in keys(value) then
                set scp_ti_alias_offset to _scp_require_offset(value.offset_minutes, "offset_minutes")
                if scp_ti_record_offset is not nothing and scp_ti_alias_offset is not scp_ti_record_offset then
                    _scp_fail("time record has conflicting utc_offset and offset_minutes")
                end
                set scp_ti_record_offset to scp_ti_alias_offset
            end
            if scp_ti_record_offset is not nothing then
                set scp_ti_offset to scp_ti_record_offset
            end
            set scp_ti_epoch_value to nothing
            if "epoch" is in keys(value) then
                set scp_ti_epoch_value to _scp_require_epoch(value.epoch, "epoch")
            end
            if "timestamp" is in keys(value) then
                set scp_ti_stamp_value to _scp_require_epoch(value.timestamp, "timestamp")
                if scp_ti_epoch_value is not nothing and scp_ti_stamp_value is not scp_ti_epoch_value then
                    _scp_fail("time record has conflicting epoch and timestamp")
                end
                if scp_ti_epoch_value is nothing then
                    set scp_ti_epoch_value to scp_ti_stamp_value
                end
            end
            if scp_ti_epoch_value is not nothing then
                give back _scp_components_from_epoch(scp_ti_epoch_value, scp_ti_offset)
            end
            if "year" is in keys(value) and "month" is in keys(value) and "day" is in keys(value) then
                set scp_ti_year to _scp_require_integer_in_range(value.year, "year", SCP_MIN_YEAR, SCP_MAX_YEAR)
                set scp_ti_month to _scp_require_integer_in_range(value.month, "month", 1, 12)
                set scp_ti_day to _scp_require_integer_in_range(value.day, "day", 1, 31)
                set scp_ti_hour to 0
                set scp_ti_minute to 0
                set scp_ti_second to 0
                if "hour" is in keys(value) then
                    set scp_ti_hour to _scp_require_integer_in_range(value.hour, "hour", 0, 23)
                end
                if "minute" is in keys(value) then
                    set scp_ti_minute to _scp_require_integer_in_range(value.minute, "minute", 0, 59)
                end
                if "second" is in keys(value) then
                    set scp_ti_second to _scp_require_integer_in_range(value.second, "second", 0, 59)
                end
                set scp_ti_epoch to _scp_epoch_from_components(scp_ti_year, scp_ti_month, scp_ti_day, scp_ti_hour, scp_ti_minute, scp_ti_second, scp_ti_offset)
                set scp_ti_check to _scp_components_from_epoch(scp_ti_epoch, scp_ti_offset)
                if scp_ti_check.year is not scp_ti_year or scp_ti_check.month is not scp_ti_month or scp_ti_check.day is not scp_ti_day then
                    _scp_fail("time record does not describe a real calendar date")
                end
                if scp_ti_check.hour is not scp_ti_hour or scp_ti_check.minute is not scp_ti_minute or scp_ti_check.second is not scp_ti_second then
                    _scp_fail("time record clock is outside the valid range")
                end
                give back _scp_components_from_epoch(scp_ti_epoch, scp_ti_offset)
            end
            _scp_fail("time record needs epoch, timestamp, or year/month/day fields")
        end
        _scp_fail("time must be epoch seconds, ISO 8601 text, or a time record")
        give back nothing
    end
    to _scp_parsed_offset(parsed, fallback)
        set scp_po_offset to fallback
        if "utc_offset" is in keys(parsed) then
            set scp_po_offset to _scp_require_offset(parsed.utc_offset, "parsed utc_offset")
        end
        if "offset_minutes" is in keys(parsed) then
            set scp_po_alias to _scp_require_offset(parsed.offset_minutes, "parsed offset_minutes")
            if "utc_offset" is in keys(parsed) and scp_po_alias is not scp_po_offset then
                _scp_fail("parsed cron has conflicting utc_offset and offset_minutes")
            end
            set scp_po_offset to scp_po_alias
        end
        give back scp_po_offset
    end
    to _scp_dom_star(parsed)
        if "dom_star" is in keys(parsed) then
            give back parsed.dom_star
        end
        give back not parsed.dom_restricted
    end
    to _scp_dow_star(parsed)
        if "dow_star" is in keys(parsed) then
            give back parsed.dow_star
        end
        give back not parsed.dow_restricted
    end
    to _scp_date_matches(parsed, month, day, weekday)
        if not (month is in parsed.month) then
            give back no
        end
        set scp_dm_dom to day is in parsed.day_of_month
        set scp_dm_dow to weekday is in parsed.day_of_week
        if _scp_dom_star(parsed) or _scp_dow_star(parsed) then
            give back scp_dm_dom and scp_dm_dow
        end
        give back scp_dm_dom or scp_dm_dow
    end
    to _scp_max_days(month)
        if month is 2 then
            give back 29
        end
        if month is 4 or month is 6 or month is 9 or month is 11 then
            give back 30
        end
        give back 31
    end
    to _scp_day_possible(parsed)
        if not _scp_dom_star(parsed) and not _scp_dow_star(parsed) then
            give back yes
        end
        for each scp_dp_month in parsed.month
            set scp_dp_max to _scp_max_days(scp_dp_month)
            for each scp_dp_day in parsed.day_of_month
                if scp_dp_day <= scp_dp_max then
                    give back yes
                end
            end
        end
        give back no
    end
    to matches_time(expression, time)
        set scp_mt_parsed to parse_cron(expression)
        set scp_mt_info to _scp_time_info(time, _scp_parsed_offset(scp_mt_parsed, 0))
        if not (scp_mt_info.second is in scp_mt_parsed.second) then
            give back no
        end
        if not (scp_mt_info.minute is in scp_mt_parsed.minute) then
            give back no
        end
        if not (scp_mt_info.hour is in scp_mt_parsed.hour) then
            give back no
        end
        give back _scp_date_matches(scp_mt_parsed, scp_mt_info.month, scp_mt_info.day, scp_mt_info.weekday)
    end
    to next_after(expression, time)
        set scp_na_parsed to parse_cron(expression)
        if not _scp_day_possible(scp_na_parsed) then
            _scp_fail("schedule has no possible calendar date")
        end
        set scp_na_info to _scp_time_info(time, _scp_parsed_offset(scp_na_parsed, 0))
        set scp_na_offset to scp_na_info.utc_offset
        set scp_na_after to scp_na_info.epoch
        set scp_na_local_after to scp_na_after + scp_na_offset * 60
        set scp_na_day to math.floor(scp_na_local_after / SCP_SECONDS_PER_DAY)
        set scp_na_checked to 0
        while scp_na_checked <= SCP_SEARCH_DAYS
            set scp_na_civil to _scp_civil_from_days(scp_na_day)
            set scp_na_weekday to _scp_mod(scp_na_day + 4, 7)
            if _scp_date_matches(scp_na_parsed, scp_na_civil.month, scp_na_civil.day, scp_na_weekday) then
                for each scp_na_hour in scp_na_parsed.hour
                    for each scp_na_minute in scp_na_parsed.minute
                        for each scp_na_second in scp_na_parsed.second
                            set scp_na_candidate_local to scp_na_day * SCP_SECONDS_PER_DAY + scp_na_hour * 3600 + scp_na_minute * 60 + scp_na_second
                            set scp_na_candidate to scp_na_candidate_local - scp_na_offset * 60
                            if scp_na_candidate > scp_na_after then
                                if scp_na_candidate > SCP_MAX_EPOCH then
                                    _scp_fail("next occurrence is outside the supported epoch range")
                                end
                                give back scp_na_candidate
                            end
                        end
                    end
                end
            end
            set scp_na_day to scp_na_day + 1
            set scp_na_checked to scp_na_checked + 1
        end
        _scp_fail("no matching time found within the search horizon")
        give back nothing
    end
    to next_after_components(expression, time)
        set scp_nac_next to next_after(expression, time)
        set scp_nac_parsed to parse_cron(expression)
        set scp_nac_info to _scp_time_info(time, _scp_parsed_offset(scp_nac_parsed, 0))
        set scp_nac_components to _scp_components_from_epoch(scp_nac_next, scp_nac_info.utc_offset)
        if scp_nac_components.year < SCP_MIN_YEAR or scp_nac_components.year > SCP_MAX_YEAR then
            _scp_fail("next occurrence is outside the supported calendar range")
        end
        give back scp_nac_components
    end
    to matches_cron(expression, time)
        give back matches_time(expression, time)
    end
    to parse(expression)
        give back parse_cron(expression)
    end
    to validate(expression)
        give back validate_cron(expression)
    end
    export all
end
