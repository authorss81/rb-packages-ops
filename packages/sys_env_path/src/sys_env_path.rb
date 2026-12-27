module sys_env_path
    constant SEP_DEFAULT_SEPARATOR to ":"
    constant SEP_MAX_TEXT_LENGTH to 8388608
    constant SEP_MAX_ENVIRONMENT_ENTRIES to 100000
    constant SEP_MAX_PATH_ENTRIES to 1000000
    constant SEP_MAX_EXPANSION_OPERATIONS to 100000
    constant SEP_MAX_ASSIGNMENT_COPY_CHARS to 100000
    constant SEP_MAX_ERROR_FRAGMENT to 256
    constant SEP_ENVIRONMENT_OVERLAY_LIMIT to 256

    to _safe_error_text(sep_set_message)
        set sep_set_safe to sep_set_message
        if length(sep_set_safe) > SEP_MAX_ERROR_FRAGMENT then
            set sep_set_safe to text.slice(sep_set_safe, 0, SEP_MAX_ERROR_FRAGMENT)
        end
        set sep_set_safe to text.replace(sep_set_safe, "\n", "\\n")
        set sep_set_safe to text.replace(sep_set_safe, "\r", "\\r")
        set sep_set_safe to text.replace(sep_set_safe, "\t", "\\t")
        set sep_set_controls to ["\u0000", "\u0001", "\u0002", "\u0003", "\u0004", "\u0005", "\u0006", "\u0007", "\u0008", "\u000b", "\u000c", "\u000e", "\u000f", "\u0010", "\u0011", "\u0012", "\u0013", "\u0014", "\u0015", "\u0016", "\u0017", "\u0018", "\u0019", "\u001a", "\u001b", "\u001c", "\u001d", "\u001e", "\u001f", "\u007f"]
        set sep_set_index to 0
        while sep_set_index < length(sep_set_controls)
            set sep_set_safe to text.replace(sep_set_safe, sep_set_controls[sep_set_index], "?")
            set sep_set_index to sep_set_index + 1
        end
        give back sep_set_safe
    end

    to _sep_fail(sep_fail_reason)
        assert(no, "sys_env_path: " + _safe_error_text(sep_fail_reason))
        give back nothing
    end

    to _require_text(sep_rt_value, sep_rt_label)
        if not is_text(sep_rt_value) then
            _sep_fail(sep_rt_label + " must be text")
        end
        if length(sep_rt_value) > SEP_MAX_TEXT_LENGTH then
            _sep_fail(sep_rt_label + " must be at most " + to_text(SEP_MAX_TEXT_LENGTH) + " characters")
        end
        if text.index_of(sep_rt_value, "\u0000") is not nothing then
            _sep_fail(sep_rt_label + " must not contain NUL")
        end
        give back sep_rt_value
    end

    to _require_separator(sep_rs_separator)
        if not is_text(sep_rs_separator) then
            _sep_fail("separator must be text")
        end
        if length(sep_rs_separator) is 0 then
            _sep_fail("separator must not be empty")
        end
        if length(sep_rs_separator) > SEP_MAX_TEXT_LENGTH then
            _sep_fail("separator must be at most " + to_text(SEP_MAX_TEXT_LENGTH) + " characters")
        end
        if text.index_of(sep_rs_separator, "\u0000") is not nothing then
            _sep_fail("separator must not contain NUL")
        end
        give back sep_rs_separator
    end

    to _require_text_length(sep_rtl_value, sep_rtl_label)
        if length(sep_rtl_value) > SEP_MAX_TEXT_LENGTH then
            _sep_fail(sep_rtl_label + " must be at most " + to_text(SEP_MAX_TEXT_LENGTH) + " characters")
        end
        give back sep_rtl_value
    end

    to _is_name_start(sep_ns_character)
        if sep_ns_character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_", sep_ns_character) is nothing then
            give back no
        end
        give back yes
    end

    to _is_name_character(sep_nc_character)
        if sep_nc_character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789", sep_nc_character) is nothing then
            give back no
        end
        give back yes
    end

    to _name_end_in_text(sep_neit_value, sep_neit_allow_digit)
        set sep_neit_total to length(sep_neit_value)
        if sep_neit_total is 0 then
            give back 0
        end
        set sep_neit_first to text.slice(sep_neit_value, 0, 1)
        if sep_neit_allow_digit then
            if not _is_name_character(sep_neit_first) then
                give back 0
            end
        else
            if not _is_name_start(sep_neit_first) then
                give back 0
            end
        end
        if sep_neit_total <= 256 then
            set sep_neit_index to 1
            while sep_neit_index < sep_neit_total
                if not _is_name_character(text.slice(sep_neit_value, sep_neit_index, 1)) then
                    give back sep_neit_index
                end
                set sep_neit_index to sep_neit_index + 1
            end
            give back sep_neit_total
        end
        set sep_neit_filtered to sep_neit_value
        set sep_neit_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789"
        set sep_neit_index to 0
        while sep_neit_index < length(sep_neit_allowed)
            set sep_neit_filtered to text.replace(sep_neit_filtered, text.slice(sep_neit_allowed, sep_neit_index, 1), "")
            set sep_neit_index to sep_neit_index + 1
        end
        if sep_neit_filtered is "" then
            give back sep_neit_total
        end
        set sep_neit_bad to text.slice(sep_neit_filtered, 0, 1)
        give back text.index_of(sep_neit_value, sep_neit_bad)
    end

    to _is_valid_name(sep_vn_name)
        if not is_text(sep_vn_name) then
            give back no
        end
        if length(sep_vn_name) is 0 then
            give back no
        end
        if _name_end_in_text(sep_vn_name, no) is length(sep_vn_name) then
            give back yes
        end
        give back no
    end

    to _dedupe_pairs(sep_dp_names, sep_dp_values)
        if length(sep_dp_names) is 0 then
            give back {names: [], values: []}
        end
        set sep_dp_entries to []
        set sep_dp_index to 0
        while sep_dp_index < length(sep_dp_names)
            append("sep_dp_entries", {name: sep_dp_names[sep_dp_index], value: sep_dp_values[sep_dp_index]})
            set sep_dp_index to sep_dp_index + 1
        end
        set sep_dp_sorted to sort(sep_dp_entries, "name")
        set sep_dp_result_names to []
        set sep_dp_result_values to []
        set sep_dp_index to 0
        while sep_dp_index < length(sep_dp_sorted)
            set sep_dp_last to yes
            if sep_dp_index + 1 < length(sep_dp_sorted) then
                if sep_dp_sorted[sep_dp_index + 1].name is sep_dp_sorted[sep_dp_index].name then
                    set sep_dp_last to no
                end
            end
            if sep_dp_last then
                append("sep_dp_result_names", sep_dp_sorted[sep_dp_index].name)
                append("sep_dp_result_values", sep_dp_sorted[sep_dp_index].value)
            end
            set sep_dp_index to sep_dp_index + 1
        end
        give back {names: sep_dp_result_names, values: sep_dp_result_values}
    end

    to _environment_from_parts(sep_efp_names, sep_efp_values)
        give back {base: collections.namedtuple(sep_efp_names, sep_efp_values), names: sep_efp_names, values: sep_efp_values}
    end

    to _normalize_environment(sep_nenv_environment)
        if sep_nenv_environment is nothing then
            give back _environment_from_parts([], [])
        end
        if is_record(sep_nenv_environment) then
            set sep_nenv_names to keys(sep_nenv_environment)
            if length(sep_nenv_names) > SEP_MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(SEP_MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            set sep_nenv_values to []
            for each sep_nenv_name in sep_nenv_names
                if not is_text(sep_nenv_name) then
                    _sep_fail("environment keys must be text")
                end
                _require_text_length(sep_nenv_name, "environment key")
                if text.index_of(sep_nenv_name, "\u0000") is not nothing then
                    _sep_fail("environment keys must not contain NUL")
                end
                if not _is_valid_name(sep_nenv_name) then
                    _sep_fail("invalid environment variable name '" + sep_nenv_name + "'")
                end
                set sep_nenv_raw to collections.field(sep_nenv_environment, sep_nenv_name)
                if is_text(sep_nenv_raw) then
                    _require_text_length(sep_nenv_raw, "environment value for '" + sep_nenv_name + "'")
                    if text.index_of(sep_nenv_raw, "\u0000") is not nothing then
                        _sep_fail("environment value for '" + sep_nenv_name + "' must not contain NUL")
                    end
                    append("sep_nenv_values", sep_nenv_raw)
                else if is_number(sep_nenv_raw) then
                    append("sep_nenv_values", to_text(sep_nenv_raw))
                else
                    _sep_fail("environment value for '" + sep_nenv_name + "' must be text or a number")
                end
            end
            give back _environment_from_parts(sep_nenv_names, sep_nenv_values)
        end
        if is_list(sep_nenv_environment) then
            if length(sep_nenv_environment) > SEP_MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(SEP_MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            set sep_nenv_names to []
            set sep_nenv_values to []
            for each sep_nenv_item in sep_nenv_environment
                if not is_text(sep_nenv_item) then
                    _sep_fail("environment list entries must be text")
                end
                _require_text_length(sep_nenv_item, "environment list entry")
                set sep_nenv_equals_at to text.index_of(sep_nenv_item, "=")
                if sep_nenv_equals_at is nothing then
                    _sep_fail("environment entry must contain '='")
                end
                if sep_nenv_equals_at is 0 then
                    _sep_fail("environment entry must have a non-empty name")
                end
                set sep_nenv_name to text.slice(sep_nenv_item, 0, sep_nenv_equals_at)
                if not _is_valid_name(sep_nenv_name) then
                    _sep_fail("invalid environment variable name '" + sep_nenv_name + "'")
                end
                set sep_nenv_raw to text.slice(sep_nenv_item, sep_nenv_equals_at + 1, length(sep_nenv_item) - sep_nenv_equals_at - 1)
                if text.index_of(sep_nenv_raw, "\u0000") is not nothing then
                    _sep_fail("environment value for '" + sep_nenv_name + "' must not contain NUL")
                end
                append("sep_nenv_names", sep_nenv_name)
                append("sep_nenv_values", sep_nenv_raw)
            end
            set sep_nenv_unique to _dedupe_pairs(sep_nenv_names, sep_nenv_values)
            give back _environment_from_parts(sep_nenv_unique.names, sep_nenv_unique.values)
        end
        _sep_fail("environment must be a record or a list")
        give back _environment_from_parts([], [])
    end

    to _validate_environment(sep_ve_environment)
        if sep_ve_environment is nothing then
            give back nothing
        end
        if is_record(sep_ve_environment) then
            set sep_ve_names to keys(sep_ve_environment)
            if length(sep_ve_names) > SEP_MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(SEP_MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            for each sep_ve_name in sep_ve_names
                if not is_text(sep_ve_name) then
                    _sep_fail("environment keys must be text")
                end
                _require_text_length(sep_ve_name, "environment key")
                if text.index_of(sep_ve_name, "\u0000") is not nothing then
                    _sep_fail("environment keys must not contain NUL")
                end
                if not _is_valid_name(sep_ve_name) then
                    _sep_fail("invalid environment variable name '" + sep_ve_name + "'")
                end
                set sep_ve_raw to collections.field(sep_ve_environment, sep_ve_name)
                if is_text(sep_ve_raw) then
                    _require_text_length(sep_ve_raw, "environment value for '" + sep_ve_name + "'")
                    if text.index_of(sep_ve_raw, "\u0000") is not nothing then
                        _sep_fail("environment value for '" + sep_ve_name + "' must not contain NUL")
                    end
                else if not is_number(sep_ve_raw) then
                    _sep_fail("environment value for '" + sep_ve_name + "' must be text or a number")
                end
            end
            give back nothing
        end
        if is_list(sep_ve_environment) then
            if length(sep_ve_environment) > SEP_MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(SEP_MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            for each sep_ve_item in sep_ve_environment
                if not is_text(sep_ve_item) then
                    _sep_fail("environment list entries must be text")
                end
                _require_text_length(sep_ve_item, "environment list entry")
                set sep_ve_equals_at to text.index_of(sep_ve_item, "=")
                if sep_ve_equals_at is nothing then
                    _sep_fail("environment entry must contain '='")
                end
                if sep_ve_equals_at is 0 then
                    _sep_fail("environment entry must have a non-empty name")
                end
                set sep_ve_name to text.slice(sep_ve_item, 0, sep_ve_equals_at)
                if not _is_valid_name(sep_ve_name) then
                    _sep_fail("invalid environment variable name '" + sep_ve_name + "'")
                end
                set sep_ve_raw to text.slice(sep_ve_item, sep_ve_equals_at + 1, length(sep_ve_item) - sep_ve_equals_at - 1)
                if text.index_of(sep_ve_raw, "\u0000") is not nothing then
                    _sep_fail("environment value for '" + sep_ve_name + "' must not contain NUL")
                end
            end
            give back nothing
        end
        _sep_fail("environment must be a record or a list")
        give back nothing
    end

    to _environment_lookup(sep_el_base, sep_el_overlay_names, sep_el_overlay_values, sep_el_name)
        set sep_el_index to length(sep_el_overlay_names) - 1
        while sep_el_index >= 0
            if sep_el_overlay_names[sep_el_index] is sep_el_name then
                give back {found: yes, value: sep_el_overlay_values[sep_el_index]}
            end
            set sep_el_index to sep_el_index - 1
        end
        set sep_el_value to might fail collections.field(sep_el_base, sep_el_name)
        if sep_el_value is nothing then
            give back {found: no, value: ""}
        end
        give back {found: yes, value: sep_el_value}
    end

    to _environment_fold(sep_ef_base, sep_ef_base_names, sep_ef_base_values, sep_ef_overlay_names, sep_ef_overlay_values)
        if length(sep_ef_overlay_names) is 0 then
            give back {base: sep_ef_base, names: sep_ef_base_names, values: sep_ef_base_values}
        end
        set sep_ef_unique to _dedupe_pairs(sep_ef_overlay_names, sep_ef_overlay_values)
        set sep_ef_overlay_base to collections.namedtuple(sep_ef_unique.names, sep_ef_unique.values)
        set sep_ef_names to []
        set sep_ef_values to []
        set sep_ef_index to 0
        while sep_ef_index < length(sep_ef_base_names)
            set sep_ef_name to sep_ef_base_names[sep_ef_index]
            set sep_ef_override to might fail collections.field(sep_ef_overlay_base, sep_ef_name)
            append("sep_ef_names", sep_ef_name)
            if sep_ef_override is nothing then
                append("sep_ef_values", sep_ef_base_values[sep_ef_index])
            else
                append("sep_ef_values", sep_ef_override)
            end
            set sep_ef_index to sep_ef_index + 1
        end
        set sep_ef_index to 0
        while sep_ef_index < length(sep_ef_unique.names)
            set sep_ef_name to sep_ef_unique.names[sep_ef_index]
            set sep_ef_existing to might fail collections.field(sep_ef_base, sep_ef_name)
            if sep_ef_existing is nothing then
                append("sep_ef_names", sep_ef_name)
                append("sep_ef_values", sep_ef_unique.values[sep_ef_index])
            end
            set sep_ef_index to sep_ef_index + 1
        end
        give back _environment_from_parts(sep_ef_names, sep_ef_values)
    end

    to _expansion_tokens(sep_xt_source)
        set sep_xt_marker to "\u0000"
        set sep_xt_marked to text.replace(sep_xt_source, "$", sep_xt_marker + "$")
        set sep_xt_marked to text.replace(sep_xt_marked, "\\", sep_xt_marker + "\\")
        set sep_xt_marked to text.replace(sep_xt_marked, "{", sep_xt_marker + "{")
        set sep_xt_marked to text.replace(sep_xt_marked, "}", sep_xt_marker + "}")
        give back text.split(sep_xt_marked, sep_xt_marker)
    end

    to _tokens_range_text(sep_trt_tokens, sep_trt_start, sep_trt_offset, sep_trt_stop)
        set sep_trt_parts to []
        set sep_trt_used to 0
        set sep_trt_truncated to no
        set sep_trt_index to sep_trt_start
        while sep_trt_index < sep_trt_stop
            set sep_trt_token to sep_trt_tokens[sep_trt_index]
            set sep_trt_from to 0
            if sep_trt_index is sep_trt_start then
                set sep_trt_from to sep_trt_offset
            end
            if sep_trt_from < length(sep_trt_token) then
                set sep_trt_available to length(sep_trt_token) - sep_trt_from
                set sep_trt_remaining to SEP_MAX_ERROR_FRAGMENT - sep_trt_used
                set sep_trt_take to sep_trt_available
                if sep_trt_take > sep_trt_remaining then
                    set sep_trt_take to sep_trt_remaining
                    set sep_trt_truncated to yes
                end
                if sep_trt_take > 0 then
                    append("sep_trt_parts", text.slice(sep_trt_token, sep_trt_from, sep_trt_take))
                    set sep_trt_used to sep_trt_used + sep_trt_take
                end
            end
            if sep_trt_used >= SEP_MAX_ERROR_FRAGMENT then
                set sep_trt_truncated to yes
                break
            end
            set sep_trt_index to sep_trt_index + 1
        end
        set sep_trt_result to text.join(sep_trt_parts, "")
        if sep_trt_truncated then
            set sep_trt_result to sep_trt_result + "..."
        end
        give back sep_trt_result
    end

    to _brace_close_map(sep_bcm_tokens)
        set sep_bcm_total to length(sep_bcm_tokens)
        set sep_bcm_pairs to []
        set sep_bcm_stack to collections.deque([])
        set sep_bcm_opens to 0
        set sep_bcm_index to 0
        while sep_bcm_index < sep_bcm_total
            set sep_bcm_token to sep_bcm_tokens[sep_bcm_index]
            if sep_bcm_token is "" then
                set sep_bcm_index to sep_bcm_index + 1
                skip
            end
            set sep_bcm_first to text.slice(sep_bcm_token, 0, 1)
            if sep_bcm_first is "\\" then
                if length(sep_bcm_token) is 1 then
                    set sep_bcm_index to sep_bcm_index + 2
                else
                    set sep_bcm_index to sep_bcm_index + 1
                end
                skip
            end
            if sep_bcm_first is "$" then
                if length(sep_bcm_token) > 1 then
                    set sep_bcm_index to sep_bcm_index + 1
                    skip
                end
                if sep_bcm_index + 1 < sep_bcm_total then
                    set sep_bcm_next to sep_bcm_tokens[sep_bcm_index + 1]
                    if sep_bcm_next is "" then
                        set sep_bcm_index to sep_bcm_index + 1
                        skip
                    end
                    set sep_bcm_next_first to text.slice(sep_bcm_next, 0, 1)
                    if sep_bcm_next_first is "$" then
                        set sep_bcm_index to sep_bcm_index + 2
                        skip
                    else if sep_bcm_next_first is "{" then
                        set sep_bcm_opens to sep_bcm_opens + 1
                        if sep_bcm_opens > SEP_MAX_EXPANSION_OPERATIONS then
                            _sep_fail("variable expansion is too complex")
                        end
                        if length(sep_bcm_stack) >= SEP_MAX_EXPANSION_OPERATIONS then
                            _sep_fail("variable expansion is too complex")
                        end
                        set sep_bcm_stack to collections.push_right(sep_bcm_stack, sep_bcm_index + 1)
                        set sep_bcm_index to sep_bcm_index + 2
                        skip
                    end
                end
                set sep_bcm_index to sep_bcm_index + 1
                skip
            end
            if sep_bcm_first is "}" then
                if length(sep_bcm_stack) > 0 then
                    set sep_bcm_popped to collections.pop_right(sep_bcm_stack)
                    set sep_bcm_stack to sep_bcm_popped.deque
                    append("sep_bcm_pairs", {open: sep_bcm_popped.value, close: sep_bcm_index})
                end
                set sep_bcm_index to sep_bcm_index + 1
                skip
            end
            set sep_bcm_index to sep_bcm_index + 1
        end
        set sep_bcm_sorted to sort(sep_bcm_pairs, "open")
        set sep_bcm_opens_list to []
        set sep_bcm_closes_list to []
        set sep_bcm_index to 0
        while sep_bcm_index < length(sep_bcm_sorted)
            append("sep_bcm_opens_list", sep_bcm_sorted[sep_bcm_index].open)
            append("sep_bcm_closes_list", sep_bcm_sorted[sep_bcm_index].close)
            set sep_bcm_index to sep_bcm_index + 1
        end
        give back {opens: sep_bcm_opens_list, closes: sep_bcm_closes_list}
    end

    to _word_outcome(sep_wo_open, sep_wo_rest_length, sep_wo_word_start_rest, sep_wo_close)
        if sep_wo_word_start_rest >= sep_wo_rest_length then
            give back {kind: "word", start_token: sep_wo_open + 1, start_offset: 0, stop_token: sep_wo_close}
        end
        give back {kind: "word", start_token: sep_wo_open, start_offset: 1 + sep_wo_word_start_rest, stop_token: sep_wo_close}
    end

    to _assign_outcome(sep_ao_open, sep_ao_rest_length, sep_ao_word_start_rest, sep_ao_close, sep_ao_name)
        set sep_ao_word to _word_outcome(sep_ao_open, sep_ao_rest_length, sep_ao_word_start_rest, sep_ao_close)
        give back {kind: "assign", name: sep_ao_name, start_token: sep_ao_word.start_token, start_offset: sep_ao_word.start_offset, stop_token: sep_ao_word.stop_token}
    end

    to _braced_outcome(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_tokens, sep_bo_open, sep_bo_close)
        set sep_bo_head to sep_bo_tokens[sep_bo_open]
        set sep_bo_rest to text.slice(sep_bo_head, 1, length(sep_bo_head) - 1)
        set sep_bo_rest_length to length(sep_bo_rest)
        if sep_bo_rest_length is 0 then
            _sep_fail("empty variable expansion")
        end
        if text.slice(sep_bo_rest, 0, 1) is "#" then
            set sep_bo_length_name to text.slice(sep_bo_rest, 1, sep_bo_rest_length - 1)
            if not _is_valid_name(sep_bo_length_name) then
                _sep_fail("invalid variable name in $" + "{" + _tokens_range_text(sep_bo_tokens, sep_bo_open, 1, sep_bo_close) + "}")
            end
            if sep_bo_open + 1 is not sep_bo_close then
                _sep_fail("invalid variable name in $" + "{" + _tokens_range_text(sep_bo_tokens, sep_bo_open, 1, sep_bo_close) + "}")
            end
            set sep_bo_length_entry to _environment_lookup(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_length_name)
            give back {kind: "literal", text: to_text(length(sep_bo_length_entry.value))}
        end
        set sep_bo_name_end to _name_end_in_text(sep_bo_rest, no)
        if sep_bo_name_end is 0 then
            _sep_fail("invalid variable name in $" + "{" + _tokens_range_text(sep_bo_tokens, sep_bo_open, 1, sep_bo_close) + "}")
        end
        set sep_bo_name to text.slice(sep_bo_rest, 0, sep_bo_name_end)
        set sep_bo_entry to _environment_lookup(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_name)
        set sep_bo_value to sep_bo_entry.value
        set sep_bo_found to sep_bo_entry.found
        set sep_bo_nonempty to no
        if sep_bo_found then
            if sep_bo_value is not "" then
                set sep_bo_nonempty to yes
            end
        end
        if sep_bo_name_end >= sep_bo_rest_length then
            if sep_bo_open + 1 is not sep_bo_close then
                _sep_fail("malformed variable expansion $" + "{" + _tokens_range_text(sep_bo_tokens, sep_bo_open, 1, sep_bo_close) + "}")
            end
            give back {kind: "literal", text: sep_bo_value}
        end
        set sep_bo_first to text.slice(sep_bo_rest, sep_bo_name_end, 1)
        set sep_bo_second to ""
        if sep_bo_name_end + 1 < sep_bo_rest_length then
            set sep_bo_second to text.slice(sep_bo_rest, sep_bo_name_end + 1, 1)
        end
        if sep_bo_first is ":" then
            if sep_bo_second is "-" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                give back _word_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 2, sep_bo_close)
            end
            if sep_bo_second is "+" then
                if sep_bo_nonempty then
                    give back _word_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 2, sep_bo_close)
                end
                give back {kind: "literal", text: ""}
            end
            if sep_bo_second is "=" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                give back _assign_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 2, sep_bo_close, sep_bo_name)
            end
            if sep_bo_second is "?" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                set sep_bo_message to _tokens_range_text(sep_bo_tokens, sep_bo_open, 1 + sep_bo_name_end + 2, sep_bo_close)
                if sep_bo_message is "" then
                    set sep_bo_message to sep_bo_name + " is unset or empty"
                end
                _sep_fail(sep_bo_message)
            end
        else if sep_bo_first is "-" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            give back _word_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 1, sep_bo_close)
        else if sep_bo_first is "+" then
            if sep_bo_found then
                give back _word_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 1, sep_bo_close)
            end
            give back {kind: "literal", text: ""}
        else if sep_bo_first is "=" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            give back _assign_outcome(sep_bo_open, sep_bo_rest_length, sep_bo_name_end + 1, sep_bo_close, sep_bo_name)
        else if sep_bo_first is "?" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            set sep_bo_message to _tokens_range_text(sep_bo_tokens, sep_bo_open, 1 + sep_bo_name_end + 1, sep_bo_close)
            if sep_bo_message is "" then
                set sep_bo_message to sep_bo_name + " is unset"
            end
            _sep_fail(sep_bo_message)
        end
        _sep_fail("malformed variable expansion $" + "{" + _tokens_range_text(sep_bo_tokens, sep_bo_open, 1, sep_bo_close) + "}")
        give back {kind: "literal", text: ""}
    end

    to _checked_output_length(sep_col_current, sep_col_addition)
        set sep_col_total to sep_col_current + length(sep_col_addition)
        if sep_col_total > SEP_MAX_TEXT_LENGTH then
            _sep_fail("expanded text must be at most " + to_text(SEP_MAX_TEXT_LENGTH) + " characters")
        end
        give back sep_col_total
    end

    to _join_chunks_from(sep_jcf_chunks, sep_jcf_start)
        set sep_jcf_parts to []
        set sep_jcf_index to sep_jcf_start
        while sep_jcf_index < length(sep_jcf_chunks)
            append("sep_jcf_parts", sep_jcf_chunks[sep_jcf_index])
            set sep_jcf_index to sep_jcf_index + 1
        end
        give back text.join(sep_jcf_parts, "")
    end

    to _push_text_frame(sep_ptf_pending, sep_ptf_tokens, sep_ptf_start_token, sep_ptf_start_offset, sep_ptf_stop_token)
        set sep_ptf_token to sep_ptf_start_token
        set sep_ptf_offset to sep_ptf_start_offset
        while sep_ptf_token < sep_ptf_stop_token
            if sep_ptf_offset < length(sep_ptf_tokens[sep_ptf_token]) then
                give back collections.push_right(sep_ptf_pending, {kind: "text", start_token: sep_ptf_token, start_offset: sep_ptf_offset, stop_token: sep_ptf_stop_token})
            end
            set sep_ptf_token to sep_ptf_token + 1
            set sep_ptf_offset to 0
        end
        give back sep_ptf_pending
    end

    to _expand_text(sep_et_source, sep_et_base, sep_et_base_names, sep_et_base_values)
        if not text.contains(sep_et_source, "$") and not text.contains(sep_et_source, "\\") then
            give back sep_et_source
        end
        set sep_et_specials to text.count(sep_et_source, "$") + text.count(sep_et_source, "\\") + text.count(sep_et_source, "{") + text.count(sep_et_source, "}")
        if sep_et_specials > SEP_MAX_EXPANSION_OPERATIONS then
            _sep_fail("variable expansion is too complex")
        end
        set sep_et_tokens to _expansion_tokens(sep_et_source)
        set sep_et_brace_map to _brace_close_map(sep_et_tokens)
        set sep_et_pending to _push_text_frame(collections.deque([]), sep_et_tokens, 0, 0, length(sep_et_tokens))
        set sep_et_chunks to []
        set sep_et_length to 0
        set sep_et_base to sep_et_base
        set sep_et_base_names to sep_et_base_names
        set sep_et_base_values to sep_et_base_values
        set sep_et_overlay_names to []
        set sep_et_overlay_values to []
        set sep_et_operations to 0
        set sep_et_assignment_copies to 0
        set sep_et_open_cursor to 0
        while length(sep_et_pending) > 0
            set sep_et_popped to collections.pop_right(sep_et_pending)
            set sep_et_pending to sep_et_popped.deque
            set sep_et_frame to sep_et_popped.value
            if sep_et_frame.kind is "assign" then
                set sep_et_copy_length to sep_et_length - sep_et_frame.start_length
                if sep_et_copy_length < 0 then
                    set sep_et_copy_length to 0
                end
                set sep_et_assignment_copies to sep_et_assignment_copies + sep_et_copy_length
                if sep_et_assignment_copies > sep_et_length + SEP_MAX_ASSIGNMENT_COPY_CHARS then
                    _sep_fail("variable expansion assignment work is too complex")
                end
                set sep_et_assigned to _join_chunks_from(sep_et_chunks, sep_et_frame.start_chunk)
                append("sep_et_overlay_names", sep_et_frame.name)
                append("sep_et_overlay_values", sep_et_assigned)
                if length(sep_et_overlay_names) >= SEP_ENVIRONMENT_OVERLAY_LIMIT then
                    set sep_et_folded to _environment_fold(sep_et_base, sep_et_base_names, sep_et_base_values, sep_et_overlay_names, sep_et_overlay_values)
                    set sep_et_base to sep_et_folded.base
                    set sep_et_base_names to sep_et_folded.names
                    set sep_et_base_values to sep_et_folded.values
                    set sep_et_overlay_names to []
                    set sep_et_overlay_values to []
                end
            else
                set sep_et_token_index to sep_et_frame.start_token
                set sep_et_offset to sep_et_frame.start_offset
                while sep_et_token_index < sep_et_frame.stop_token
                    if sep_et_token_index > 0 then
                        set sep_et_operations to sep_et_operations + 1
                        if sep_et_operations > SEP_MAX_EXPANSION_OPERATIONS then
                            _sep_fail("variable expansion is too complex")
                        end
                    end
                    set sep_et_token to sep_et_tokens[sep_et_token_index]
                    set sep_et_token_length to length(sep_et_token)
                    if sep_et_offset > 0 then
                        set sep_et_run to text.slice(sep_et_token, sep_et_offset, sep_et_token_length - sep_et_offset)
                        if sep_et_run is not "" then
                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_run)
                            append("sep_et_chunks", sep_et_run)
                        end
                        set sep_et_token_index to sep_et_token_index + 1
                        set sep_et_offset to 0
                    else if sep_et_token_index is 0 then
                        if sep_et_token is not "" then
                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_token)
                            append("sep_et_chunks", sep_et_token)
                        end
                        set sep_et_token_index to sep_et_token_index + 1
                    else
                        set sep_et_special to text.slice(sep_et_token, 0, 1)
                        set sep_et_rest to text.slice(sep_et_token, 1, sep_et_token_length - 1)
                        if sep_et_special is "\\" then
                            if sep_et_token_length > 1 then
                                set sep_et_next_character to text.slice(sep_et_rest, 0, 1)
                                if sep_et_next_character is "$" or sep_et_next_character is "\\" or sep_et_next_character is "{" or sep_et_next_character is "}" then
                                    set sep_et_length to _checked_output_length(sep_et_length, sep_et_next_character)
                                    append("sep_et_chunks", sep_et_next_character)
                                    set sep_et_remainder to text.slice(sep_et_rest, 1, length(sep_et_rest) - 1)
                                    if sep_et_remainder is not "" then
                                        set sep_et_length to _checked_output_length(sep_et_length, sep_et_remainder)
                                        append("sep_et_chunks", sep_et_remainder)
                                    end
                                else
                                    set sep_et_length to _checked_output_length(sep_et_length, "\\")
                                    append("sep_et_chunks", "\\")
                                    set sep_et_length to _checked_output_length(sep_et_length, sep_et_rest)
                                    append("sep_et_chunks", sep_et_rest)
                                end
                                set sep_et_token_index to sep_et_token_index + 1
                            else
                                if sep_et_token_index + 1 < sep_et_frame.stop_token then
                                    set sep_et_next_token to sep_et_tokens[sep_et_token_index + 1]
                                    set sep_et_next_special to text.slice(sep_et_next_token, 0, 1)
                                    if sep_et_next_special is "$" or sep_et_next_special is "\\" or sep_et_next_special is "{" or sep_et_next_special is "}" then
                                        set sep_et_length to _checked_output_length(sep_et_length, sep_et_next_special)
                                        append("sep_et_chunks", sep_et_next_special)
                                        set sep_et_remainder to text.slice(sep_et_next_token, 1, length(sep_et_next_token) - 1)
                                        if sep_et_remainder is not "" then
                                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_remainder)
                                            append("sep_et_chunks", sep_et_remainder)
                                        end
                                        set sep_et_token_index to sep_et_token_index + 2
                                    else
                                        set sep_et_length to _checked_output_length(sep_et_length, "\\")
                                        append("sep_et_chunks", "\\")
                                        set sep_et_token_index to sep_et_token_index + 1
                                    end
                                else
                                    set sep_et_length to _checked_output_length(sep_et_length, "\\")
                                    append("sep_et_chunks", "\\")
                                    set sep_et_token_index to sep_et_token_index + 1
                                end
                            end
                            set sep_et_offset to 0
                        else if sep_et_special is "$" then
                            if sep_et_token_length > 1 then
                                if _is_name_start(text.slice(sep_et_rest, 0, 1)) then
                                    set sep_et_name_end to _name_end_in_text(sep_et_rest, no)
                                    set sep_et_name to text.slice(sep_et_rest, 0, sep_et_name_end)
                                    set sep_et_entry to _environment_lookup(sep_et_base, sep_et_overlay_names, sep_et_overlay_values, sep_et_name)
                                    set sep_et_length to _checked_output_length(sep_et_length, sep_et_entry.value)
                                    if sep_et_entry.value is not "" then
                                        append("sep_et_chunks", sep_et_entry.value)
                                    end
                                    set sep_et_remainder to text.slice(sep_et_rest, sep_et_name_end, length(sep_et_rest) - sep_et_name_end)
                                    if sep_et_remainder is not "" then
                                        set sep_et_length to _checked_output_length(sep_et_length, sep_et_remainder)
                                        append("sep_et_chunks", sep_et_remainder)
                                    end
                                else
                                    set sep_et_length to _checked_output_length(sep_et_length, "$")
                                    append("sep_et_chunks", "$")
                                    set sep_et_length to _checked_output_length(sep_et_length, sep_et_rest)
                                    append("sep_et_chunks", sep_et_rest)
                                end
                                set sep_et_token_index to sep_et_token_index + 1
                            else
                                if sep_et_token_index + 1 < sep_et_frame.stop_token then
                                    set sep_et_next_token to sep_et_tokens[sep_et_token_index + 1]
                                    set sep_et_next_special to text.slice(sep_et_next_token, 0, 1)
                                    if sep_et_next_special is "$" then
                                        set sep_et_length to _checked_output_length(sep_et_length, "$")
                                        append("sep_et_chunks", "$")
                                        set sep_et_remainder to text.slice(sep_et_next_token, 1, length(sep_et_next_token) - 1)
                                        if sep_et_remainder is not "" then
                                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_remainder)
                                            append("sep_et_chunks", sep_et_remainder)
                                        end
                                        set sep_et_token_index to sep_et_token_index + 2
                                    else if sep_et_next_special is "{" then
                                        set sep_et_open to sep_et_token_index + 1
                                        while sep_et_open_cursor < length(sep_et_brace_map.opens)
                                            if sep_et_brace_map.opens[sep_et_open_cursor] < sep_et_open then
                                                set sep_et_open_cursor to sep_et_open_cursor + 1
                                            else
                                                break
                                            end
                                        end
                                        set sep_et_close to nothing
                                        if sep_et_open_cursor < length(sep_et_brace_map.opens) then
                                            if sep_et_brace_map.opens[sep_et_open_cursor] is sep_et_open then
                                                set sep_et_close to sep_et_brace_map.closes[sep_et_open_cursor]
                                            end
                                        end
                                        if sep_et_close is nothing then
                                            _sep_fail("unterminated variable expansion")
                                        end
                                        set sep_et_outcome to _braced_outcome(sep_et_base, sep_et_overlay_names, sep_et_overlay_values, sep_et_tokens, sep_et_open, sep_et_close)
                                        if sep_et_outcome.kind is "word" then
                                            set sep_et_pending to _push_text_frame(sep_et_pending, sep_et_tokens, sep_et_close, 1, sep_et_frame.stop_token)
                                            set sep_et_pending to _push_text_frame(sep_et_pending, sep_et_tokens, sep_et_outcome.start_token, sep_et_outcome.start_offset, sep_et_outcome.stop_token)
                                            set sep_et_token_index to sep_et_frame.stop_token
                                            set sep_et_offset to 0
                                            break
                                        else if sep_et_outcome.kind is "assign" then
                                            set sep_et_pending to _push_text_frame(sep_et_pending, sep_et_tokens, sep_et_close, 1, sep_et_frame.stop_token)
                                            set sep_et_pending to collections.push_right(sep_et_pending, {kind: "assign", name: sep_et_outcome.name, start_chunk: length(sep_et_chunks), start_length: sep_et_length})
                                            set sep_et_pending to _push_text_frame(sep_et_pending, sep_et_tokens, sep_et_outcome.start_token, sep_et_outcome.start_offset, sep_et_outcome.stop_token)
                                            set sep_et_token_index to sep_et_frame.stop_token
                                            set sep_et_offset to 0
                                            break
                                        else
                                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_outcome.text)
                                            if sep_et_outcome.text is not "" then
                                                append("sep_et_chunks", sep_et_outcome.text)
                                            end
                                            set sep_et_token_index to sep_et_close
                                            set sep_et_offset to 1
                                        end
                                    else
                                        set sep_et_length to _checked_output_length(sep_et_length, "$")
                                        append("sep_et_chunks", "$")
                                        set sep_et_token_index to sep_et_token_index + 1
                                    end
                                else
                                    set sep_et_length to _checked_output_length(sep_et_length, "$")
                                    append("sep_et_chunks", "$")
                                    set sep_et_token_index to sep_et_token_index + 1
                                end
                            end
                        else
                            set sep_et_length to _checked_output_length(sep_et_length, sep_et_special)
                            append("sep_et_chunks", sep_et_special)
                            if sep_et_rest is not "" then
                                set sep_et_length to _checked_output_length(sep_et_length, sep_et_rest)
                                append("sep_et_chunks", sep_et_rest)
                            end
                            set sep_et_token_index to sep_et_token_index + 1
                        end
                    end
                end
            end
        end
        give back text.join(sep_et_chunks, "")
    end

    to _checked_split(sep_cs_source, sep_cs_separator)
        set sep_cs_entries to text.count(sep_cs_source, sep_cs_separator) + 1
        if sep_cs_entries > SEP_MAX_PATH_ENTRIES then
            _sep_fail("path list must have at most " + to_text(SEP_MAX_PATH_ENTRIES) + " entries")
        end
        set sep_cs_result to text.split(sep_cs_source, sep_cs_separator)
        if length(sep_cs_result) > SEP_MAX_PATH_ENTRIES then
            _sep_fail("path list must have at most " + to_text(SEP_MAX_PATH_ENTRIES) + " entries")
        end
        give back sep_cs_result
    end

    to split_path_with(sep_spw_value, sep_spw_separator)
        set sep_spw_source to _require_text(sep_spw_value, "path list")
        set sep_spw_chosen to _require_separator(sep_spw_separator)
        give back _checked_split(sep_spw_source, sep_spw_chosen)
    end

    to split_path(sep_sp_value)
        set sep_sp_source to _require_text(sep_sp_value, "path list")
        give back _checked_split(sep_sp_source, SEP_DEFAULT_SEPARATOR)
    end

    to join_path_with(sep_jpw_entries, sep_jpw_separator)
        if not is_list(sep_jpw_entries) then
            _sep_fail("path entries must be a list")
        end
        if length(sep_jpw_entries) > SEP_MAX_PATH_ENTRIES then
            _sep_fail("path entries must have at most " + to_text(SEP_MAX_PATH_ENTRIES) + " entries")
        end
        set sep_jpw_chosen to _require_separator(sep_jpw_separator)
        set sep_jpw_checked to []
        set sep_jpw_total to 0
        set sep_jpw_position to 0
        for each sep_jpw_entry in sep_jpw_entries
            if not is_text(sep_jpw_entry) then
                _sep_fail("path entry must be text")
            end
            _require_text_length(sep_jpw_entry, "path entry")
            if text.index_of(sep_jpw_entry, "\u0000") is not nothing then
                _sep_fail("path entry must not contain NUL")
            end
            if sep_jpw_position > 0 then
                set sep_jpw_total to sep_jpw_total + length(sep_jpw_chosen)
            end
            set sep_jpw_total to sep_jpw_total + length(sep_jpw_entry)
            if sep_jpw_total > SEP_MAX_TEXT_LENGTH then
                _sep_fail("joined path must be at most " + to_text(SEP_MAX_TEXT_LENGTH) + " characters")
            end
            append("sep_jpw_checked", sep_jpw_entry)
            set sep_jpw_position to sep_jpw_position + 1
        end
        give back text.join(sep_jpw_checked, sep_jpw_chosen)
    end

    to join_path(sep_jp_entries)
        give back join_path_with(sep_jp_entries, SEP_DEFAULT_SEPARATOR)
    end

    to normalize(sep_n_path)
        set sep_n_source to _require_text(sep_n_path, "path")
        if sep_n_source is "" then
            give back "."
        end
        set sep_n_absolute to text.starts_with(sep_n_source, "/")
        set sep_n_segments to _checked_split(sep_n_source, "/")
        set sep_n_stack to collections.deque([])
        set sep_n_index to 0
        while sep_n_index < length(sep_n_segments)
            set sep_n_segment to sep_n_segments[sep_n_index]
            if sep_n_segment is "." then
                set sep_n_segment to ""
            else if sep_n_segment is ".." then
                if length(sep_n_stack) > 0 then
                    set sep_n_peeked to collections.pop_right(sep_n_stack)
                    set sep_n_stack to sep_n_peeked.deque
                    if sep_n_peeked.value is not ".." then
                        set sep_n_segment to ""
                    else
                        set sep_n_stack to collections.push_right(sep_n_stack, sep_n_peeked.value)
                        if sep_n_absolute then
                            set sep_n_segment to ""
                        end
                    end
                else if sep_n_absolute then
                    set sep_n_segment to ""
                end
            end
            if sep_n_segment is not "" then
                if length(sep_n_stack) >= SEP_MAX_PATH_ENTRIES then
                    _sep_fail("path must have at most " + to_text(SEP_MAX_PATH_ENTRIES) + " components")
                end
                set sep_n_stack to collections.push_right(sep_n_stack, sep_n_segment)
            end
            set sep_n_index to sep_n_index + 1
        end
        set sep_n_components to []
        while length(sep_n_stack) > 0
            set sep_n_popped to collections.pop_left(sep_n_stack)
            set sep_n_stack to sep_n_popped.deque
            append("sep_n_components", sep_n_popped.value)
        end
        if length(sep_n_components) is 0 then
            if sep_n_absolute then
                give back "/"
            end
            give back "."
        end
        set sep_n_result to text.join(sep_n_components, "/")
        if sep_n_absolute then
            set sep_n_result to "/" + sep_n_result
        end
        _require_text_length(sep_n_result, "normalized path")
        give back sep_n_result
    end

    to expand_vars(sep_ev_value, sep_ev_environment)
        set sep_ev_source to _require_text(sep_ev_value, "path")
        if not text.contains(sep_ev_source, "$") and not text.contains(sep_ev_source, "\\") then
            _validate_environment(sep_ev_environment)
            give back sep_ev_source
        end
        set sep_ev_state to _normalize_environment(sep_ev_environment)
        give back _expand_text(sep_ev_source, sep_ev_state.base, sep_ev_state.names, sep_ev_state.values)
    end

    to is_absolute(sep_ia_path)
        set sep_ia_source to _require_text(sep_ia_path, "path")
        give back text.starts_with(sep_ia_source, "/")
    end

    export split_path, split_path_with, join_path, join_path_with, normalize, expand_vars, is_absolute
end
