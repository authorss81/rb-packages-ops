// web_range_parser - pure Redblue HTTP Range and If-Range parsing.
//
// The package implements the byte-range grammar from RFC 7233 and the
// behaviour of the npm jshttp/range-parser package (MIT): a single range,
// several ranges, open-ended ranges, and suffix ranges are supported. Ranges
// are normalized, clamped to the resource length, and can be merged with
// merge_ranges. A syntactically invalid header is reported separately from a
// valid header whose ranges are all unsatisfiable, so callers can choose
// between a 400-style syntax failure and the 416 metadata required by HTTP.
//
// This is an original pure Redblue implementation. No FFI, C shim, native
// dependency, or external process is used.

module web_range_parser
    constant WRP_SAFE_MAX to 9007199254740991
    constant WRP_MAX_SAFE_DIV_10 to 900719925474099
    constant WRP_MAX_RANGES to 100
    constant WRP_MAX_HEADER_LENGTH to 8192
    constant WRP_MAX_RECORD_KEYS to 64
    constant WRP_MAX_RECORD_KEY_LENGTH to 64
    constant WRP_MAX_SCALAR_TEXT_LENGTH to 256
    constant WRP_MAX_VALUE_DEPTH to 32
    constant WRP_MAX_VALUE_BUDGET to 4096
    // RFC 850 two-digit years are resolved with RFC 7231's rule: start in the
    // reference year's century and, if that appears more than 50 years in the
    // future, subtract 100 years. Callers can pin deterministic behaviour with
    // parse_if_range's third argument; invalid explicit reference years are
    // rejected.

    to _wrp_fail(reason)
        assert(no, "web_range_parser: " + reason)
        give back nothing
    end

    to _wrp_is_int(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        // Check the safe range before subtraction/floor so host-supplied
        // +/-Infinity is rejected without performing non-finite arithmetic.
        if value > WRP_SAFE_MAX or value < 0 - WRP_SAFE_MAX then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    to _wrp_resource_length(value)
        if value is nothing then
            give back nothing
        end
        if not _wrp_is_int(value) then
            _wrp_fail("resource length must be a non-negative whole number in the safe integer range")
        end
        if value < 0 then
            _wrp_fail("resource length must be a non-negative whole number in the safe integer range")
        end
        give back value
    end

    to _wrp_record_keys(record)
        if not is_record(record) then
            _wrp_fail("record value must be a record")
        end
        set wrp_rk_keys to nothing
        try
            set wrp_rk_keys to keys(record)
        catch error of Runtime failure
            _wrp_fail("record fields could not be enumerated")
        end
        if not is_list(wrp_rk_keys) then
            _wrp_fail("record fields could not be enumerated")
        end
        // `keys()` is the only runtime enumeration entry point and necessarily
        // materializes the key list. Reject an oversized key set immediately
        // after that single enumeration, before any per-key or value work.
        if length(wrp_rk_keys) > WRP_MAX_RECORD_KEYS then
            _wrp_fail("record must not contain more than " + to_text(WRP_MAX_RECORD_KEYS) + " fields")
        end
        for each wrp_rk_key in wrp_rk_keys
            if not is_text(wrp_rk_key) then
                _wrp_fail("record field names must be text")
            end
            if length(wrp_rk_key) > WRP_MAX_RECORD_KEY_LENGTH then
                _wrp_fail("record field names must not exceed " + to_text(WRP_MAX_RECORD_KEY_LENGTH) + " characters")
            end
        end
        give back wrp_rk_keys
    end

    to _wrp_has(record, name)
        // Callers validate record caps once at public boundaries; probe a
        // field directly so repeated lookups do not re-enumerate every key.
        if not is_record(record) then
            give back no
        end
        try
            set wrp_h_value to collections.field(record, name)
            give back yes
        catch error of Runtime failure
            give back no
        end
    end

    to _wrp_is_nothing(value)
        if is_list(value) or is_record(value) then
            give back no
        end
        give back value is nothing
    end

    to _wrp_values_equal_bounded(left, right, depth, budget)
        if depth > WRP_MAX_VALUE_DEPTH then
            _wrp_fail("record alias values are too deeply nested to compare")
        end
        if not _wrp_is_int(budget) or budget <= 0 then
            _wrp_fail("record alias values exceed the comparison budget")
        end
        // Reserve one unit for the root task, then charge every child task and
        // every text character before enqueuing or comparing it. This keeps the
        // work deque size bounded by the remaining budget.
        set wrp_veb_remaining to budget - 1
        set wrp_veb_work to collections.deque([[left, right, depth]])
        while length(wrp_veb_work) > 0
            set wrp_veb_popped to collections.pop_right(wrp_veb_work)
            set wrp_veb_work to wrp_veb_popped.deque
            set wrp_veb_task to wrp_veb_popped.value
            set wrp_veb_left to wrp_veb_task[0]
            set wrp_veb_right to wrp_veb_task[1]
            set wrp_veb_depth to wrp_veb_task[2]
            if wrp_veb_depth > WRP_MAX_VALUE_DEPTH then
                _wrp_fail("record alias values are too deeply nested to compare")
            end
            if is_text(wrp_veb_left) or is_text(wrp_veb_right) then
                if not is_text(wrp_veb_left) or not is_text(wrp_veb_right) then
                    give back {equal: no, budget: wrp_veb_remaining}
                end
                set wrp_veb_text_length to length(wrp_veb_left)
                if wrp_veb_text_length is not length(wrp_veb_right) then
                    give back {equal: no, budget: wrp_veb_remaining}
                end
                if wrp_veb_text_length > WRP_MAX_SCALAR_TEXT_LENGTH then
                    _wrp_fail("record alias text values must not exceed " + to_text(WRP_MAX_SCALAR_TEXT_LENGTH) + " characters")
                end
                if wrp_veb_text_length > wrp_veb_remaining then
                    _wrp_fail("record alias values exceed the comparison budget")
                end
                set wrp_veb_remaining to wrp_veb_remaining - wrp_veb_text_length
                if wrp_veb_left is not wrp_veb_right then
                    give back {equal: no, budget: wrp_veb_remaining}
                end
            else if is_list(wrp_veb_left) and is_list(wrp_veb_right) then
                set wrp_veb_left_length to length(wrp_veb_left)
                if wrp_veb_left_length is not length(wrp_veb_right) then
                    give back {equal: no, budget: wrp_veb_remaining}
                end
                if wrp_veb_left_length > wrp_veb_remaining then
                    _wrp_fail("record alias values exceed the comparison budget")
                end
                set wrp_veb_remaining to wrp_veb_remaining - wrp_veb_left_length
                set wrp_veb_index to 0
                while wrp_veb_index < wrp_veb_left_length
                    set wrp_veb_work to collections.push_right(wrp_veb_work, [wrp_veb_left[wrp_veb_index], wrp_veb_right[wrp_veb_index], wrp_veb_depth + 1])
                    set wrp_veb_index to wrp_veb_index + 1
                end
            else if is_list(wrp_veb_left) or is_list(wrp_veb_right) then
                give back {equal: no, budget: wrp_veb_remaining}
            else if is_record(wrp_veb_left) and is_record(wrp_veb_right) then
                set wrp_veb_lkeys to _wrp_record_keys(wrp_veb_left)
                set wrp_veb_rkeys to _wrp_record_keys(wrp_veb_right)
                if length(wrp_veb_lkeys) is not length(wrp_veb_rkeys) then
                    give back {equal: no, budget: wrp_veb_remaining}
                end
                set wrp_veb_key_cost to 0
                for each wrp_veb_cost_key in wrp_veb_lkeys
                    set wrp_veb_key_cost to wrp_veb_key_cost + length(wrp_veb_cost_key)
                end
                set wrp_veb_record_cost to wrp_veb_key_cost + length(wrp_veb_lkeys)
                if wrp_veb_record_cost > wrp_veb_remaining then
                    _wrp_fail("record alias values exceed the comparison budget")
                end
                set wrp_veb_remaining to wrp_veb_remaining - wrp_veb_record_cost
                set wrp_veb_index to 0
                while wrp_veb_index < length(wrp_veb_lkeys)
                    set wrp_veb_key to wrp_veb_lkeys[wrp_veb_index]
                    if not contains(wrp_veb_rkeys, wrp_veb_key) then
                        give back {equal: no, budget: wrp_veb_remaining}
                    end
                    set wrp_veb_left_value to nothing
                    set wrp_veb_right_value to nothing
                    try
                        set wrp_veb_left_value to collections.field(wrp_veb_left, wrp_veb_key)
                        set wrp_veb_right_value to collections.field(wrp_veb_right, wrp_veb_key)
                    catch error of Runtime failure
                        _wrp_fail("record field access failed during comparison")
                    end
                    set wrp_veb_work to collections.push_right(wrp_veb_work, [wrp_veb_left_value, wrp_veb_right_value, wrp_veb_depth + 1])
                    set wrp_veb_index to wrp_veb_index + 1
                end
            else if is_record(wrp_veb_left) or is_record(wrp_veb_right) then
                give back {equal: no, budget: wrp_veb_remaining}
            else if wrp_veb_left is not wrp_veb_right then
                give back {equal: no, budget: wrp_veb_remaining}
            end
        end
        give back {equal: yes, budget: wrp_veb_remaining}
    end

    to _wrp_values_equal(left, right)
        set wrp_ve_result to _wrp_values_equal_bounded(left, right, 0, WRP_MAX_VALUE_BUDGET)
        give back wrp_ve_result.equal
    end

    to _wrp_field(record, names, fallback)
        set wrp_f_found to no
        set wrp_f_selected to fallback
        if is_record(record) then
            for each wrp_f_name in names
                set wrp_f_present to no
                set wrp_f_value to nothing
                try
                    set wrp_f_value to collections.field(record, wrp_f_name)
                    set wrp_f_present to yes
                catch error of Runtime failure
                    set wrp_f_present to no
                end
                if wrp_f_present is yes and _wrp_is_nothing(wrp_f_value) is no then
                    if wrp_f_found is yes and _wrp_values_equal(wrp_f_selected, wrp_f_value) is no then
                        _wrp_fail("record contains conflicting aliases for the same field")
                    end
                    if wrp_f_found is no then
                        set wrp_f_selected to wrp_f_value
                        set wrp_f_found to yes
                    end
                end
            end
        end
        give back wrp_f_selected
    end

    to _wrp_uint(value)
        if not is_text(value) then
            give back {ok: no, overflow: no, value: nothing}
        end
        set wrp_u_source to bytes.from_text(value)
        if length(wrp_u_source) is 0 then
            give back {ok: no, overflow: no, value: nothing}
        end
        set wrp_u_total to 0
        set wrp_u_index to 0
        while wrp_u_index < length(wrp_u_source)
            set wrp_u_byte to wrp_u_source[wrp_u_index]
            if wrp_u_byte < 48 or wrp_u_byte > 57 then
                give back {ok: no, overflow: no, value: nothing}
            end
            set wrp_u_digit to wrp_u_byte - 48
            if wrp_u_total > WRP_MAX_SAFE_DIV_10 then
                give back {ok: no, overflow: yes, value: nothing}
            end
            set wrp_u_total to wrp_u_total * 10 + wrp_u_digit
            if wrp_u_total > WRP_SAFE_MAX then
                give back {ok: no, overflow: yes, value: nothing}
            end
            set wrp_u_index to wrp_u_index + 1
        end
        give back {ok: yes, overflow: no, value: wrp_u_total}
    end

    to _wrp_has_forbidden_bytes(value, allow_tab)
        if not is_text(value) then
            give back yes
        end
        set wrp_fb_source to bytes.from_text(value)
        set wrp_fb_index to 0
        while wrp_fb_index < length(wrp_fb_source)
            set wrp_fb_byte to wrp_fb_source[wrp_fb_index]
            if wrp_fb_byte < 32 then
                if allow_tab is no or wrp_fb_byte is not 9 then
                    give back yes
                end
            end
            if wrp_fb_byte is 127 then
                give back yes
            end
            if wrp_fb_byte > 126 then
                give back yes
            end
            set wrp_fb_index to wrp_fb_index + 1
        end
        give back no
    end

    to _wrp_byte_length(value)
        // Redblue text length and slices count characters, while network
        // limits and byte-oriented helpers count UTF-8 bytes. Validate caps on
        // bytes before trimming or slicing.
        give back length(bytes.from_text(value))
    end

    to _wrp_range(start, last)
        give back collections.namedtuple(["start", "end", "first", "last"], [start, last, start, last])
    end

    to _wrp_suffix_range(suffix)
        give back collections.namedtuple(["start", "end", "first", "last", "suffix", "suffix_length"], [nothing, nothing, nothing, nothing, suffix, suffix])
    end

    to _wrp_range_start(record)
        give back _wrp_field(record, ["start", "first"], nothing)
    end

    to _wrp_range_end(record)
        give back _wrp_field(record, ["end", "last"], nothing)
    end

    to _wrp_range_suffix(record)
        give back _wrp_field(record, ["suffix", "suffix_length"], nothing)
    end

    to _wrp_copy_range(record)
        set wrp_cr_suffix to _wrp_range_suffix(record)
        if wrp_cr_suffix is not nothing then
            give back _wrp_suffix_range(wrp_cr_suffix)
        end
        give back _wrp_range(_wrp_range_start(record), _wrp_range_end(record))
    end

    to _wrp_range_rank(record)
        if _wrp_range_suffix(record) is not nothing then
            give back 1
        end
        give back 0
    end

    to _wrp_range_less(left, right)
        set wrp_rl_left_rank to _wrp_range_rank(left)
        set wrp_rl_right_rank to _wrp_range_rank(right)
        if wrp_rl_left_rank is not wrp_rl_right_rank then
            give back wrp_rl_left_rank < wrp_rl_right_rank
        end
        if wrp_rl_left_rank is 1 then
            set wrp_rl_left_suffix to _wrp_range_suffix(left)
            set wrp_rl_right_suffix to _wrp_range_suffix(right)
            if wrp_rl_left_suffix is not nothing and wrp_rl_right_suffix is not nothing and wrp_rl_left_suffix is not wrp_rl_right_suffix then
                give back wrp_rl_left_suffix < wrp_rl_right_suffix
            end
            give back no
        end
        set wrp_rl_left_start to _wrp_range_start(left)
        set wrp_rl_right_start to _wrp_range_start(right)
        if wrp_rl_left_start is nothing then
            give back no
        end
        if wrp_rl_right_start is nothing then
            give back yes
        end
        if wrp_rl_left_start is not wrp_rl_right_start then
            give back wrp_rl_left_start < wrp_rl_right_start
        end
        give back no
    end

    to _wrp_insert_sorted(items, item)
        set wrp_is_out to []
        set wrp_is_done to no
        for each wrp_is_existing in items
            if wrp_is_done is no and _wrp_range_less(item, wrp_is_existing) then
                set wrp_is_out to push(wrp_is_out, item)
                set wrp_is_done to yes
            end
            set wrp_is_out to push(wrp_is_out, wrp_is_existing)
        end
        if wrp_is_done is no then
            set wrp_is_out to push(wrp_is_out, item)
        end
        give back wrp_is_out
    end

    to _wrp_sort_ranges(items)
        set wrp_sr_out to []
        for each wrp_sr_item in items
            set wrp_sr_out to _wrp_insert_sorted(wrp_sr_out, wrp_sr_item)
        end
        give back wrp_sr_out
    end

    to _wrp_ranges_equivalent(left, right)
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        set wrp_re_index to 0
        while wrp_re_index < length(left)
            if not is_record(left[wrp_re_index]) or not is_record(right[wrp_re_index]) then
                give back no
            end
            if _wrp_range_start(left[wrp_re_index]) is not _wrp_range_start(right[wrp_re_index]) then
                give back no
            end
            if _wrp_range_end(left[wrp_re_index]) is not _wrp_range_end(right[wrp_re_index]) then
                give back no
            end
            if _wrp_range_suffix(left[wrp_re_index]) is not _wrp_range_suffix(right[wrp_re_index]) then
                give back no
            end
            set wrp_re_index to wrp_re_index + 1
        end
        give back yes
    end

    to _wrp_validate_flag(record, name, expected)
        if _wrp_has_supplied(record, name) then
            set wrp_vf_actual to collections.field(record, name)
            if wrp_vf_actual is not expected then
                _wrp_fail("parsed result '" + name + "' field conflicts with its kind")
            end
        end
    end

    to _wrp_has_supplied(record, name)
        // Explicit `nothing` is treated as an absent field across both range
        // records and parsed results, matching _wrp_field's alias handling.
        if _wrp_has(record, name) is no then
            give back no
        end
        if _wrp_is_nothing(collections.field(record, name)) then
            give back no
        end
        give back yes
    end

    to _wrp_has_result_marker(record)
        set wrp_hrm_markers to [
            "ranges", "merged", "merged_ranges", "valid", "ok", "malformed",
            "unsatisfiable", "satisfiable", "ignored", "ignore", "error",
            "status", "status_code", "content_range", "content_ranges",
            "content_length", "range_count", "merged_count", "unit",
            "untrusted_unit", "reason", "message", "should_use_range",
            "etag", "date", "weak", "strong", "matches", "use_range", "empty"
        ]
        for each wrp_hrm_name in wrp_hrm_markers
            if _wrp_has_supplied(record, wrp_hrm_name) then
                give back yes
            end
        end
        give back no
    end

    to _wrp_validate_result_invariants(record, kind, total, merged_raw, merged_supplied)
        // Validate every supplied representation of a parse result against the
        // ranges it claims to describe. Minimal synthetic records may omit
        // derived fields, but a supplied field must agree with the rest.
        if not is_list(merged_raw) then
            _wrp_fail("merged ranges field must be a list")
        end
        if kind is not nothing then
            if kind is not "ranges" and kind is not "unsatisfiable" and kind is not "malformed" and kind is not "unsupported" then
                _wrp_fail("unknown parsed result kind")
            end
            set wrp_vri_expected_unit to nothing
            if kind is "ranges" or kind is "unsatisfiable" then
                set wrp_vri_expected_unit to "bytes"
            end
            if _wrp_has_supplied(record, "unit") then
                if collections.field(record, "unit") is not wrp_vri_expected_unit then
                    _wrp_fail("parsed result 'unit' field conflicts with its kind")
                end
            end
        end
        set wrp_vri_has_ranges to _wrp_has_supplied(record, "ranges")
        set wrp_vri_canonical_ranges to []
        set wrp_vri_canonical_merged to []
        if wrp_vri_has_ranges then
            set wrp_vri_raw_ranges to collections.field(record, "ranges")
            if not is_list(wrp_vri_raw_ranges) then
                _wrp_fail("ranges field must be a list")
            end
            if kind is not nothing and kind is not "ranges" and length(wrp_vri_raw_ranges) > 0 then
                _wrp_fail(kind + " content range result must not contain ranges")
            end
            set wrp_vri_canonical_ranges to _wrp_normalize_list(wrp_vri_raw_ranges, total)
            set wrp_vri_derived_merged to _wrp_merge_normalized(wrp_vri_canonical_ranges)
            if kind is "ranges" and length(wrp_vri_canonical_ranges) is 0 then
                _wrp_fail("ranges content range result must contain at least one range")
            end
            if merged_supplied is yes then
                set wrp_vri_supplied_merged to _wrp_normalize_list(merged_raw, total)
                if _wrp_ranges_equivalent(wrp_vri_supplied_merged, wrp_vri_derived_merged) is no then
                    _wrp_fail("parsed result ranges conflict with merged ranges")
                end
                set wrp_vri_canonical_merged to wrp_vri_supplied_merged
            else
                set wrp_vri_canonical_merged to wrp_vri_derived_merged
            end
        else
            set wrp_vri_canonical_merged to _wrp_normalize_list(merged_raw, total)
        end
        if kind is not nothing and kind is not "ranges" and length(merged_raw) > 0 then
            _wrp_fail(kind + " content range result must not contain ranges")
        end
        if _wrp_has_supplied(record, "content_range") then
            set wrp_vri_actual_content_range to collections.field(record, "content_range")
            set wrp_vri_expected_content_range to nothing
            if kind is "unsatisfiable" then
                if total is not nothing then
                    set wrp_vri_expected_content_range to "bytes */" + to_text(total)
                end
            else if kind is "ranges" or kind is nothing then
                set wrp_vri_expected_content_range to _wrp_content_range_for(wrp_vri_canonical_merged, total)
            end
            if wrp_vri_actual_content_range is not wrp_vri_expected_content_range then
                _wrp_fail("content_range field conflicts with parsed result")
            end
        end
        if _wrp_has_supplied(record, "content_ranges") then
            set wrp_vri_actual_content_ranges to collections.field(record, "content_ranges")
            if not is_list(wrp_vri_actual_content_ranges) then
                _wrp_fail("content_ranges field must be a list")
            end
            set wrp_vri_expected_content_ranges to []
            if kind is "ranges" and total is not nothing then
                for each wrp_vri_range in wrp_vri_canonical_merged
                    set wrp_vri_start to _wrp_range_start(wrp_vri_range)
                    set wrp_vri_end to _wrp_range_end(wrp_vri_range)
                    if wrp_vri_start is not nothing and wrp_vri_end is not nothing then
                        set wrp_vri_expected_content_ranges to push(wrp_vri_expected_content_ranges, "bytes " + to_text(wrp_vri_start) + "-" + to_text(wrp_vri_end) + "/" + to_text(total))
                    end
                end
            end
            if length(wrp_vri_actual_content_ranges) is not length(wrp_vri_expected_content_ranges) then
                _wrp_fail("content_ranges field conflicts with parsed result")
            end
            set wrp_vri_index to 0
            while wrp_vri_index < length(wrp_vri_expected_content_ranges)
                if wrp_vri_actual_content_ranges[wrp_vri_index] is not wrp_vri_expected_content_ranges[wrp_vri_index] then
                    _wrp_fail("content_ranges field conflicts with parsed result")
                end
                set wrp_vri_index to wrp_vri_index + 1
            end
        end
        if _wrp_has_supplied(record, "content_length") then
            set wrp_vri_actual_content_length to collections.field(record, "content_length")
            set wrp_vri_expected_content_length to nothing
            if kind is "unsatisfiable" then
                set wrp_vri_expected_content_length to 0
            else if kind is "ranges" or kind is nothing then
                set wrp_vri_expected_content_length to _wrp_total_size(wrp_vri_canonical_merged)
            end
            if wrp_vri_actual_content_length is not wrp_vri_expected_content_length then
                _wrp_fail("content_length field conflicts with parsed result")
            end
        end
        if _wrp_has_supplied(record, "range_count") then
            set wrp_vri_actual_range_count to collections.field(record, "range_count")
            set wrp_vri_expected_range_count to length(wrp_vri_canonical_merged)
            if wrp_vri_has_ranges then
                set wrp_vri_expected_range_count to length(wrp_vri_canonical_ranges)
            end
            if wrp_vri_actual_range_count is not wrp_vri_expected_range_count then
                _wrp_fail("range_count field conflicts with parsed result")
            end
        end
        if _wrp_has_supplied(record, "merged_count") then
            set wrp_vri_actual_merged_count to collections.field(record, "merged_count")
            if wrp_vri_actual_merged_count is not length(wrp_vri_canonical_merged) then
                _wrp_fail("merged_count field conflicts with parsed result")
            end
        end
        if kind is not nothing then
            set wrp_vri_expected_status to nothing
            if kind is "ranges" then
                set wrp_vri_expected_status to 206
            else if kind is "unsatisfiable" then
                set wrp_vri_expected_status to 416
            else if kind is "malformed" then
                set wrp_vri_expected_status to 400
            else if kind is "unsupported" then
                set wrp_vri_expected_status to 200
            end
            if wrp_vri_expected_status is not nothing then
                if _wrp_has_supplied(record, "status") or _wrp_has_supplied(record, "status_code") then
                    set wrp_vri_actual_status to _wrp_field(record, ["status", "status_code"], nothing)
                    if wrp_vri_actual_status is not wrp_vri_expected_status then
                        _wrp_fail("status field conflicts with parsed result kind")
                    end
                end
                set wrp_vri_expected_ok to no
                set wrp_vri_expected_valid to yes
                set wrp_vri_expected_malformed to no
                set wrp_vri_expected_unsatisfiable to no
                set wrp_vri_expected_satisfiable to no
                set wrp_vri_expected_ignored to no
                set wrp_vri_expected_error to nothing
                if kind is "ranges" then
                    set wrp_vri_expected_ok to yes
                    set wrp_vri_expected_satisfiable to yes
                else if kind is "unsatisfiable" then
                    set wrp_vri_expected_unsatisfiable to yes
                    set wrp_vri_expected_error to "unsatisfiable"
                else if kind is "malformed" then
                    set wrp_vri_expected_valid to no
                    set wrp_vri_expected_malformed to yes
                    set wrp_vri_expected_error to "syntax"
                else if kind is "unsupported" then
                    set wrp_vri_expected_ignored to yes
                    set wrp_vri_expected_error to "unsupported"
                end
                _wrp_validate_flag(record, "ok", wrp_vri_expected_ok)
                _wrp_validate_flag(record, "valid", wrp_vri_expected_valid)
                _wrp_validate_flag(record, "malformed", wrp_vri_expected_malformed)
                _wrp_validate_flag(record, "unsatisfiable", wrp_vri_expected_unsatisfiable)
                _wrp_validate_flag(record, "satisfiable", wrp_vri_expected_satisfiable)
                _wrp_validate_flag(record, "ignored", wrp_vri_expected_ignored)
                _wrp_validate_flag(record, "ignore", wrp_vri_expected_ignored)
                if _wrp_has_supplied(record, "error") then
                    if collections.field(record, "error") is not wrp_vri_expected_error then
                        _wrp_fail("parsed result 'error' field conflicts with its kind")
                    end
                end
            end
        end
        give back wrp_vri_canonical_merged
    end

    to _wrp_extract_ranges(value, explicit_total)
        if is_list(value) then
            give back {ranges: value, total: explicit_total}
        end
        if is_record(value) then
            // Validate the untrusted record's key cap and key names once;
            // later field probes use direct access rather than keys() scans.
            _wrp_record_keys(value)
            set wrp_er_result_kind to _wrp_field(value, ["kind", "type"], nothing)
            if wrp_er_result_kind is not nothing then
                if wrp_er_result_kind is not "ranges" and wrp_er_result_kind is not "unsatisfiable" and wrp_er_result_kind is not "malformed" and wrp_er_result_kind is not "unsupported" then
                    _wrp_fail("unknown parsed result kind")
                end
            end
            set wrp_er_has_ranges to _wrp_has_supplied(value, "ranges")
            set wrp_er_has_shape to _wrp_has_supplied(value, "start") or _wrp_has_supplied(value, "first") or _wrp_has_supplied(value, "end") or _wrp_has_supplied(value, "last") or _wrp_has_supplied(value, "suffix") or _wrp_has_supplied(value, "suffix_length")
            if wrp_er_has_ranges then
                if wrp_er_has_shape then
                    _wrp_fail("record must not combine ranges and range-shape fields")
                end
                if wrp_er_result_kind is nothing then
                    _wrp_fail("parse result record must contain a kind")
                end
                set wrp_er_total to _wrp_field(value, ["resource_length", "total"], nothing)
                if wrp_er_total is not nothing then
                    set wrp_er_total to _wrp_resource_length(wrp_er_total)
                    if explicit_total is not nothing and wrp_er_total is not explicit_total then
                        _wrp_fail("explicit resource length conflicts with parsed content range total")
                    end
                end
                set wrp_er_effective_total to explicit_total
                if wrp_er_effective_total is nothing then
                    set wrp_er_effective_total to wrp_er_total
                end
                set wrp_er_ranges to collections.field(value, "ranges")
                if not is_list(wrp_er_ranges) then
                    _wrp_fail("ranges field must be a list")
                end
                set wrp_er_merged_supplied to no
                set wrp_er_merged to _wrp_field(value, ["merged", "merged_ranges"], nothing)
                if wrp_er_merged is not nothing then
                    set wrp_er_merged_supplied to yes
                else
                    set wrp_er_merged to []
                end
                if not is_list(wrp_er_merged) then
                    _wrp_fail("merged ranges field must be a list")
                end
                _wrp_validate_result_invariants(value, wrp_er_result_kind, wrp_er_total, wrp_er_merged, wrp_er_merged_supplied)
                give back {ranges: wrp_er_ranges, total: wrp_er_effective_total}
            end
            set wrp_er_result_marker to wrp_er_result_kind is not nothing or _wrp_has_result_marker(value)
            if wrp_er_has_shape then
                if wrp_er_result_marker then
                    _wrp_fail("record must not mix parsed result and range fields")
                end
                set wrp_er_total to _wrp_field(value, ["resource_length", "total"], nothing)
                if wrp_er_total is not nothing then
                    set wrp_er_total to _wrp_resource_length(wrp_er_total)
                    if explicit_total is not nothing and wrp_er_total is not explicit_total then
                        _wrp_fail("explicit resource length conflicts with record total")
                    end
                end
                set wrp_er_effective_total to explicit_total
                if wrp_er_effective_total is nothing then
                    set wrp_er_effective_total to wrp_er_total
                end
                give back {ranges: [value], total: wrp_er_effective_total}
            end
            if wrp_er_result_marker then
                _wrp_fail("parse result record must contain a ranges list")
            end
        end
        _wrp_fail("expected a range list, range record, or parse result")
        give back {ranges: [], total: explicit_total}
    end

    to _wrp_normalize_list(raw, total)
        if not is_list(raw) then
            _wrp_fail("ranges must be a list")
        end
        if length(raw) > WRP_MAX_RANGES then
            _wrp_fail("range list contains too many ranges; maximum is " + to_text(WRP_MAX_RANGES))
        end
        set wrp_nl_out to []
        for each wrp_nl_range in raw
            if not is_record(wrp_nl_range) then
                _wrp_fail("each range must be a record")
            end
            _wrp_record_keys(wrp_nl_range)
            if _wrp_field(wrp_nl_range, ["kind", "type"], nothing) is not nothing or _wrp_has_result_marker(wrp_nl_range) then
                _wrp_fail("record must not mix parsed result and range fields")
            end
            set wrp_nl_suffix to _wrp_range_suffix(wrp_nl_range)
            set wrp_nl_start to _wrp_range_start(wrp_nl_range)
            set wrp_nl_end to _wrp_range_end(wrp_nl_range)
            set wrp_nl_has_suffix to no
            if _wrp_is_nothing(wrp_nl_suffix) is no then
                set wrp_nl_has_suffix to yes
            end
            if wrp_nl_has_suffix is yes then
                if _wrp_is_nothing(wrp_nl_start) is no then
                    _wrp_fail("range record must not combine suffix and start/end fields")
                end
                if _wrp_is_nothing(wrp_nl_end) is no then
                    _wrp_fail("range record must not combine suffix and start/end fields")
                end
            end
            set wrp_nl_keep to yes
            set wrp_nl_first to wrp_nl_start
            set wrp_nl_last to wrp_nl_end
            if wrp_nl_has_suffix is yes then
                if not _wrp_is_int(wrp_nl_suffix) then
                    _wrp_fail("suffix length must be a non-negative whole number in the safe integer range")
                end
                if wrp_nl_suffix < 0 then
                    _wrp_fail("suffix length must be a non-negative whole number in the safe integer range")
                end
                set wrp_nl_first to nothing
                set wrp_nl_last to nothing
                if wrp_nl_suffix is 0 then
                    set wrp_nl_keep to no
                else if total is not nothing then
                    if total is 0 then
                        set wrp_nl_keep to no
                    else
                        set wrp_nl_first to total - wrp_nl_suffix
                        if wrp_nl_first < 0 then
                            set wrp_nl_first to 0
                        end
                        set wrp_nl_last to total - 1
                    end
                end
            else
                if not _wrp_is_int(wrp_nl_start) then
                    _wrp_fail("range start must be a non-negative whole number in the safe integer range")
                end
                if wrp_nl_start < 0 then
                    _wrp_fail("range start must be a non-negative whole number in the safe integer range")
                end
                if _wrp_is_nothing(wrp_nl_end) is no then
                    if not _wrp_is_int(wrp_nl_end) then
                        _wrp_fail("range end must be a non-negative whole number in the safe integer range")
                    end
                    if wrp_nl_end < 0 then
                        _wrp_fail("range end must be a non-negative whole number in the safe integer range")
                    end
                    if wrp_nl_end < wrp_nl_start then
                        set wrp_nl_keep to no
                    end
                else if total is not nothing then
                    set wrp_nl_last to total - 1
                end
                if total is not nothing then
                    if wrp_nl_start >= total then
                        set wrp_nl_keep to no
                    else if wrp_nl_last is not nothing and wrp_nl_last >= total then
                        set wrp_nl_last to total - 1
                    end
                end
            end
            if wrp_nl_keep is yes then
                if wrp_nl_has_suffix is yes and total is nothing then
                    set wrp_nl_out to push(wrp_nl_out, _wrp_suffix_range(wrp_nl_suffix))
                else
                    set wrp_nl_out to push(wrp_nl_out, _wrp_range(wrp_nl_first, wrp_nl_last))
                end
            end
        end
        give back _wrp_sort_ranges(wrp_nl_out)
    end

    to _wrp_merge_normalized(ranges)
        set wrp_mn_out to []
        for each wrp_mn_range in ranges
            if length(wrp_mn_out) is 0 then
                set wrp_mn_out to push(wrp_mn_out, _wrp_copy_range(wrp_mn_range))
            else
                set wrp_mn_last to wrp_mn_out[length(wrp_mn_out) - 1]
                set wrp_mn_last_start to _wrp_range_start(wrp_mn_last)
                set wrp_mn_last_end to _wrp_range_end(wrp_mn_last)
                set wrp_mn_start to _wrp_range_start(wrp_mn_range)
                set wrp_mn_end to _wrp_range_end(wrp_mn_range)
                set wrp_mn_merge to no
                if wrp_mn_last_start is not nothing and wrp_mn_start is not nothing then
                    if wrp_mn_last_end is nothing then
                        set wrp_mn_merge to yes
                    else if wrp_mn_last_end >= WRP_SAFE_MAX then
                        set wrp_mn_merge to yes
                    else if wrp_mn_end is nothing then
                        if wrp_mn_start <= wrp_mn_last_end + 1 then
                            set wrp_mn_merge to yes
                        end
                    else if wrp_mn_start <= wrp_mn_last_end + 1 then
                        set wrp_mn_merge to yes
                    end
                end
                if wrp_mn_merge is yes then
                    set wrp_mn_new_start to wrp_mn_last_start
                    if wrp_mn_start < wrp_mn_new_start then
                        set wrp_mn_new_start to wrp_mn_start
                    end
                    set wrp_mn_new_end to wrp_mn_last_end
                    if wrp_mn_new_end is not nothing then
                        if wrp_mn_end is nothing then
                            set wrp_mn_new_end to nothing
                        else if wrp_mn_end > wrp_mn_new_end then
                            set wrp_mn_new_end to wrp_mn_end
                        end
                    end
                    set wrp_mn_out to _wrp_replace_last(wrp_mn_out, _wrp_range(wrp_mn_new_start, wrp_mn_new_end))
                else
                    set wrp_mn_out to push(wrp_mn_out, _wrp_copy_range(wrp_mn_range))
                end
            end
        end
        give back wrp_mn_out
    end

    to _wrp_replace_last(items, value)
        set wrp_rl_out to []
        set wrp_rl_index to 0
        while wrp_rl_index < length(items)
            if wrp_rl_index is length(items) - 1 then
                set wrp_rl_out to push(wrp_rl_out, value)
            else
                set wrp_rl_out to push(wrp_rl_out, items[wrp_rl_index])
            end
            set wrp_rl_index to wrp_rl_index + 1
        end
        give back wrp_rl_out
    end

    to _wrp_range_size(record)
        set wrp_rs_start to _wrp_range_start(record)
        set wrp_rs_end to _wrp_range_end(record)
        if wrp_rs_start is nothing or wrp_rs_end is nothing then
            give back nothing
        end
        if not _wrp_is_int(wrp_rs_start) or not _wrp_is_int(wrp_rs_end) or wrp_rs_end < wrp_rs_start then
            give back nothing
        end
        if wrp_rs_end - wrp_rs_start > WRP_SAFE_MAX - 1 then
            give back nothing
        end
        set wrp_rs_size to wrp_rs_end - wrp_rs_start + 1
        if wrp_rs_size > WRP_SAFE_MAX then
            give back nothing
        end
        give back wrp_rs_size
    end

    to _wrp_total_size(ranges)
        set wrp_ts_out to nothing
        for each wrp_ts_range in ranges
            set wrp_ts_size to _wrp_range_size(wrp_ts_range)
            if wrp_ts_size is nothing then
                give back nothing
            end
            if wrp_ts_size > WRP_SAFE_MAX or wrp_ts_size < 0 then
                give back nothing
            end
            if wrp_ts_out is nothing then
                set wrp_ts_out to wrp_ts_size
            else
                if wrp_ts_out > WRP_SAFE_MAX - wrp_ts_size then
                    give back nothing
                end
                set wrp_ts_out to wrp_ts_out + wrp_ts_size
            end
        end
        give back wrp_ts_out
    end

    to _wrp_copy_ranges(items)
        set wrp_crs_out to []
        for each wrp_crs_item in items
            set wrp_crs_out to push(wrp_crs_out, _wrp_copy_range(wrp_crs_item))
        end
        give back wrp_crs_out
    end

    to _wrp_content_range_for(ranges, total)
        if length(ranges) is not 1 or total is nothing then
            give back nothing
        end
        set wrp_crf_start to _wrp_range_start(ranges[0])
        set wrp_crf_end to _wrp_range_end(ranges[0])
        if wrp_crf_start is nothing or wrp_crf_end is nothing then
            give back nothing
        end
        give back "bytes " + to_text(wrp_crf_start) + "-" + to_text(wrp_crf_end) + "/" + to_text(total)
    end

    to _wrp_malformed(reason, total)
        give back {
            ok: no,
            valid: no,
            kind: "malformed",
            type: "malformed",
            malformed: yes,
            unsatisfiable: no,
            satisfiable: no,
            unit: nothing,
            ranges: [],
            merged: [],
            merged_ranges: [],
            content_ranges: [],
            resource_length: total,
            total: total,
            content_length: nothing,
            range_count: 0,
            merged_count: 0,
            status: 400,
            status_code: 400,
            error: "syntax",
            reason: reason,
            message: "web_range_parser: " + reason,
            content_range: nothing
        }
    end

    to _wrp_unsupported(unit, total)
        set wrp_uu_reason to "unsupported range unit; only 'bytes' is supported"
        give back {
            ok: no,
            valid: yes,
            kind: "unsupported",
            type: "unsupported",
            malformed: no,
            unsatisfiable: no,
            satisfiable: no,
            ignored: yes,
            ignore: yes,
            unit: nothing,
            untrusted_unit: unit,
            ranges: [],
            merged: [],
            merged_ranges: [],
            content_ranges: [],
            resource_length: total,
            total: total,
            content_length: nothing,
            range_count: 0,
            merged_count: 0,
            status: 200,
            status_code: 200,
            error: "unsupported",
            reason: wrp_uu_reason,
            message: "web_range_parser: " + wrp_uu_reason,
            content_range: nothing
        }
    end

    to _wrp_unsatisfiable(total)
        set wrp_un_metadata to nothing
        if total is not nothing then
            set wrp_un_metadata to "bytes */" + to_text(total)
        end
        give back {
            ok: no,
            valid: yes,
            kind: "unsatisfiable",
            type: "unsatisfiable",
            malformed: no,
            unsatisfiable: yes,
            satisfiable: no,
            unit: "bytes",
            ranges: [],
            merged: [],
            merged_ranges: [],
            content_ranges: [],
            resource_length: total,
            total: total,
            content_length: 0,
            range_count: 0,
            merged_count: 0,
            status: 416,
            status_code: 416,
            error: "unsatisfiable",
            reason: "no byte range is satisfiable for the resource length",
            message: "web_range_parser: no byte range is satisfiable for the resource length",
            content_range: wrp_un_metadata
        }
    end

    to _wrp_ranges_result(ranges, merged, total)
        set wrp_rr_ranges to _wrp_copy_ranges(ranges)
        set wrp_rr_merged to _wrp_copy_ranges(merged)
        set wrp_rr_merged_ranges to _wrp_copy_ranges(merged)
        set wrp_rr_content_length to _wrp_total_size(wrp_rr_merged)
        set wrp_rr_content_range to _wrp_content_range_for(wrp_rr_merged, total)
        set wrp_rr_content_ranges to []
        if total is not nothing then
            for each wrp_rr_range in wrp_rr_merged
                set wrp_rr_start to _wrp_range_start(wrp_rr_range)
                set wrp_rr_end to _wrp_range_end(wrp_rr_range)
                if wrp_rr_start is not nothing and wrp_rr_end is not nothing then
                    set wrp_rr_content_ranges to push(wrp_rr_content_ranges, "bytes " + to_text(wrp_rr_start) + "-" + to_text(wrp_rr_end) + "/" + to_text(total))
                end
            end
        end
        give back {
            ok: yes,
            valid: yes,
            kind: "ranges",
            type: "ranges",
            malformed: no,
            unsatisfiable: no,
            satisfiable: yes,
            unit: "bytes",
            ranges: wrp_rr_ranges,
            merged: wrp_rr_merged,
            merged_ranges: wrp_rr_merged_ranges,
            content_ranges: wrp_rr_content_ranges,
            resource_length: total,
            total: total,
            content_length: wrp_rr_content_length,
            range_count: length(wrp_rr_ranges),
            merged_count: length(wrp_rr_merged),
            status: 206,
            status_code: 206,
            error: nothing,
            reason: nothing,
            message: nothing,
            content_range: wrp_rr_content_range
        }
    end

    to _wrp_is_token(value)
        if not is_text(value) then
            give back no
        end
        set wrp_it_source to bytes.from_text(value)
        if length(wrp_it_source) is 0 then
            give back no
        end
        set wrp_it_index to 0
        while wrp_it_index < length(wrp_it_source)
            set wrp_it_byte to wrp_it_source[wrp_it_index]
            set wrp_it_valid to no
            if wrp_it_byte >= 48 and wrp_it_byte <= 57 then
                set wrp_it_valid to yes
            end
            if wrp_it_byte >= 65 and wrp_it_byte <= 90 then
                set wrp_it_valid to yes
            end
            if wrp_it_byte >= 97 and wrp_it_byte <= 122 then
                set wrp_it_valid to yes
            end
            if contains([33, 35, 36, 37, 38, 39, 42, 43, 45, 46, 94, 95, 96, 124, 126], wrp_it_byte) then
                set wrp_it_valid to yes
            end
            if wrp_it_valid is no then
                give back no
            end
            set wrp_it_index to wrp_it_index + 1
        end
        give back yes
    end

    to _wrp_parse_spec(part)
        set wrp_ps_text to text.trim(part)
        if length(wrp_ps_text) is 0 then
            give back {ok: no, reason: "empty byte range"}
        end
        set wrp_ps_halves to split(wrp_ps_text, "-")
        if length(wrp_ps_halves) is not 2 then
            give back {ok: no, reason: "byte range must contain exactly one '-'"}
        end
        set wrp_ps_left to wrp_ps_halves[0]
        set wrp_ps_right to wrp_ps_halves[1]
        if length(wrp_ps_left) is 0 and length(wrp_ps_right) is 0 then
            give back {ok: no, reason: "byte range must contain a first or last position"}
        end
        if length(wrp_ps_left) is 0 then
            set wrp_ps_suffix to _wrp_uint(wrp_ps_right)
            if wrp_ps_suffix.ok is no then
                if wrp_ps_suffix.overflow is yes then
                    give back {ok: no, reason: "suffix length overflows the safe integer range"}
                end
                give back {ok: no, reason: "suffix length must contain only decimal digits"}
            end
            give back {ok: yes, range: _wrp_suffix_range(wrp_ps_suffix.value)}
        end
        set wrp_ps_first to _wrp_uint(wrp_ps_left)
        if wrp_ps_first.ok is no then
            if wrp_ps_first.overflow is yes then
                give back {ok: no, reason: "first byte position overflows the safe integer range"}
            end
            give back {ok: no, reason: "first byte position must contain only decimal digits"}
        end
        if length(wrp_ps_right) is 0 then
            give back {ok: yes, range: _wrp_range(wrp_ps_first.value, nothing)}
        end
        set wrp_ps_last to _wrp_uint(wrp_ps_right)
        if wrp_ps_last.ok is no then
            if wrp_ps_last.overflow is yes then
                give back {ok: no, reason: "last byte position overflows the safe integer range"}
            end
            give back {ok: no, reason: "last byte position must contain only decimal digits"}
        end
        give back {ok: yes, range: _wrp_range(wrp_ps_first.value, wrp_ps_last.value)}
    end

    to parse_range_header(value, resource_length)
        set wrp_pr_total to _wrp_resource_length(resource_length)
        if not is_text(value) then
            give back _wrp_malformed("Range header must be text", wrp_pr_total)
        end
        if _wrp_byte_length(value) > WRP_MAX_HEADER_LENGTH then
            give back _wrp_malformed("Range header is too long", wrp_pr_total)
        end
        if _wrp_has_forbidden_bytes(value, yes) then
            give back _wrp_malformed("Range header contains a control, NUL, non-ASCII, or header-injection byte", wrp_pr_total)
        end
        set wrp_pr_trimmed to text.trim(value)
        if length(wrp_pr_trimmed) is 0 then
            give back _wrp_malformed("Range header must not be empty", wrp_pr_total)
        end
        if _wrp_byte_length(wrp_pr_trimmed) > WRP_MAX_HEADER_LENGTH then
            give back _wrp_malformed("Range header is too long", wrp_pr_total)
        end
        if _wrp_has_forbidden_bytes(wrp_pr_trimmed, yes) then
            give back _wrp_malformed("Range header contains a control, NUL, non-ASCII, or header-injection byte", wrp_pr_total)
        end
        // The forbidden-byte check above admits ASCII only, so character
        // offsets and byte offsets coincide for every slice below.
        set wrp_pr_equals to text.index_of(wrp_pr_trimmed, "=")
        if wrp_pr_equals is nothing then
            give back _wrp_malformed("Range header must contain '=' after the range unit", wrp_pr_total)
        end
        set wrp_pr_unit_text to text.trim(text.slice(wrp_pr_trimmed, 0, wrp_pr_equals))
        if length(wrp_pr_unit_text) is 0 then
            give back _wrp_malformed("Range header must name a range unit before '='", wrp_pr_total)
        end
        if _wrp_is_token(wrp_pr_unit_text) is no then
            give back _wrp_malformed("Range header range unit must be an HTTP token", wrp_pr_total)
        end
        set wrp_pr_unit to lowercase(wrp_pr_unit_text)
        if wrp_pr_unit is not "bytes" then
            give back _wrp_unsupported(wrp_pr_unit, wrp_pr_total)
        end
        set wrp_pr_spec_text to text.slice(wrp_pr_trimmed, wrp_pr_equals + 1, length(wrp_pr_trimmed) - wrp_pr_equals - 1)
        if length(text.trim(wrp_pr_spec_text)) is 0 then
            give back _wrp_malformed("Range header must contain at least one byte range", wrp_pr_total)
        end
        set wrp_pr_parts to split(wrp_pr_spec_text, ",")
        if length(wrp_pr_parts) > WRP_MAX_RANGES then
            give back _wrp_malformed("Range header contains too many ranges; maximum is " + to_text(WRP_MAX_RANGES), wrp_pr_total)
        end
        set wrp_pr_raw to []
        set wrp_pr_index to 0
        while wrp_pr_index < length(wrp_pr_parts)
            set wrp_pr_spec to _wrp_parse_spec(wrp_pr_parts[wrp_pr_index])
            if wrp_pr_spec.ok is no then
                give back _wrp_malformed("range " + to_text(wrp_pr_index + 1) + ": " + wrp_pr_spec.reason, wrp_pr_total)
            end
            set wrp_pr_raw to push(wrp_pr_raw, wrp_pr_spec.range)
            set wrp_pr_index to wrp_pr_index + 1
        end
        if wrp_pr_total is nothing then
            set wrp_pr_sorted to _wrp_normalize_list(wrp_pr_raw, nothing)
            if length(wrp_pr_sorted) is 0 then
                give back _wrp_unsatisfiable(nothing)
            end
            set wrp_pr_merged to _wrp_merge_normalized(wrp_pr_sorted)
            give back _wrp_ranges_result(wrp_pr_sorted, wrp_pr_merged, nothing)
        end
        set wrp_pr_normalized to _wrp_normalize_list(wrp_pr_raw, wrp_pr_total)
        if length(wrp_pr_normalized) is 0 then
            give back _wrp_unsatisfiable(wrp_pr_total)
        end
        set wrp_pr_merged to _wrp_merge_normalized(wrp_pr_normalized)
        give back _wrp_ranges_result(wrp_pr_normalized, wrp_pr_merged, wrp_pr_total)
    end

    to parse_range_header_strict(value, resource_length)
        set wrp_prs_result to parse_range_header(value, resource_length)
        if wrp_prs_result.malformed is yes then
            _wrp_fail(wrp_prs_result.reason)
        end
        give back wrp_prs_result
    end

    to normalize_ranges(value, resource_length)
        set wrp_nr_total to _wrp_resource_length(resource_length)
        set wrp_nr_extracted to _wrp_extract_ranges(value, wrp_nr_total)
        give back _wrp_normalize_list(wrp_nr_extracted.ranges, wrp_nr_extracted.total)
    end

    to merge_ranges(value, resource_length)
        set wrp_mr_total to _wrp_resource_length(resource_length)
        set wrp_mr_extracted to _wrp_extract_ranges(value, wrp_mr_total)
        set wrp_mr_normalized to _wrp_normalize_list(wrp_mr_extracted.ranges, wrp_mr_extracted.total)
        give back _wrp_merge_normalized(wrp_mr_normalized)
    end

    to is_satisfiable(value, resource_length)
        set wrp_is_total to _wrp_resource_length(resource_length)
        if is_text(value) then
            set wrp_is_result to parse_range_header(value, wrp_is_total)
            give back wrp_is_result.satisfiable
        end
        set wrp_is_extracted to _wrp_extract_ranges(value, wrp_is_total)
        set wrp_is_normalized to _wrp_normalize_list(wrp_is_extracted.ranges, wrp_is_extracted.total)
        if length(wrp_is_normalized) is 0 then
            give back no
        end
        give back yes
    end

    to _wrp_tokens(value)
        set wrp_t_out to []
        set wrp_t_source to bytes.from_text(value)
        set wrp_t_bytes to []
        set wrp_t_index to 0
        while wrp_t_index < length(wrp_t_source)
            set wrp_t_byte to wrp_t_source[wrp_t_index]
            if wrp_t_byte is 32 or wrp_t_byte is 9 then
                if length(wrp_t_bytes) > 0 then
                    set wrp_t_out to push(wrp_t_out, bytes.text(wrp_t_bytes))
                    set wrp_t_bytes to []
                end
            else
                set wrp_t_bytes to push(wrp_t_bytes, wrp_t_byte)
            end
            set wrp_t_index to wrp_t_index + 1
        end
        if length(wrp_t_bytes) > 0 then
            set wrp_t_out to push(wrp_t_out, bytes.text(wrp_t_bytes))
        end
        give back wrp_t_out
    end

    to _wrp_is_digits(value, min_length, max_length)
        if not is_text(value) then
            give back no
        end
        set wrp_id_source to bytes.from_text(value)
        if length(wrp_id_source) < min_length or length(wrp_id_source) > max_length then
            give back no
        end
        set wrp_id_index to 0
        while wrp_id_index < length(wrp_id_source)
            set wrp_id_byte to wrp_id_source[wrp_id_index]
            if wrp_id_byte < 48 or wrp_id_byte > 57 then
                give back no
            end
            set wrp_id_index to wrp_id_index + 1
        end
        give back yes
    end

    to _wrp_strip_comma(value)
        if not is_text(value) or length(value) is 0 then
            give back value
        end
        if text.slice(value, length(value) - 1, 1) is "," then
            give back text.slice(value, 0, length(value) - 1)
        end
        give back value
    end

    to _wrp_valid_weekday(value)
        set wrp_vw_name to lowercase(_wrp_strip_comma(value))
        if contains(["mon", "tue", "wed", "thu", "fri", "sat", "sun"], wrp_vw_name) then
            give back yes
        end
        give back no
    end

    to _wrp_valid_long_weekday(value)
        set wrp_vlw_name to lowercase(_wrp_strip_comma(value))
        if contains(["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"], wrp_vlw_name) then
            give back yes
        end
        give back no
    end

    to _wrp_weekday_number(value)
        if not is_text(value) then
            give back nothing
        end
        set wrp_wn_name to lowercase(_wrp_strip_comma(value))
        if wrp_wn_name is "mon" or wrp_wn_name is "monday" then
            give back 1
        end
        if wrp_wn_name is "tue" or wrp_wn_name is "tuesday" then
            give back 2
        end
        if wrp_wn_name is "wed" or wrp_wn_name is "wednesday" then
            give back 3
        end
        if wrp_wn_name is "thu" or wrp_wn_name is "thursday" then
            give back 4
        end
        if wrp_wn_name is "fri" or wrp_wn_name is "friday" then
            give back 5
        end
        if wrp_wn_name is "sat" or wrp_wn_name is "saturday" then
            give back 6
        end
        if wrp_wn_name is "sun" or wrp_wn_name is "sunday" then
            give back 0
        end
        give back nothing
    end

    to _wrp_join_space(items)
        set wrp_js_out to ""
        set wrp_js_index to 0
        while wrp_js_index < length(items)
            if wrp_js_index > 0 then
                set wrp_js_out to wrp_js_out + " "
            end
            set wrp_js_out to wrp_js_out + items[wrp_js_index]
            set wrp_js_index to wrp_js_index + 1
        end
        give back wrp_js_out
    end

    to _wrp_weekday_matches(weekday_text, day_text, month_name, year_number)
        set wrp_wm_expected to _wrp_weekday_number(weekday_text)
        if wrp_wm_expected is nothing then
            give back no
        end
        if not _wrp_is_int(year_number) then
            give back no
        end
        set wrp_wm_month to _wrp_month_number(month_name)
        if wrp_wm_month is nothing then
            give back no
        end
        set wrp_wm_day to to_number(day_text)
        set wrp_wm_year to year_number
        if wrp_wm_month < 3 then
            set wrp_wm_year to wrp_wm_year - 1
        end
        set wrp_wm_offsets to [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        set wrp_wm_actual to (wrp_wm_year + math.floor(wrp_wm_year / 4) - math.floor(wrp_wm_year / 100) + math.floor(wrp_wm_year / 400) + wrp_wm_offsets[wrp_wm_month - 1] + wrp_wm_day) % 7
        if wrp_wm_actual is wrp_wm_expected then
            give back yes
        end
        give back no
    end

    to _wrp_valid_month(value)
        set wrp_vm_name to lowercase(value)
        if contains(["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"], wrp_vm_name) then
            give back yes
        end
        give back no
    end

    to _wrp_valid_time(value)
        if not is_text(value) or length(value) is not 8 then
            give back no
        end
        if text.slice(value, 2, 1) is not ":" or text.slice(value, 5, 1) is not ":" then
            give back no
        end
        if not _wrp_is_digits(text.slice(value, 0, 2), 2, 2) then
            give back no
        end
        if not _wrp_is_digits(text.slice(value, 3, 2), 2, 2) then
            give back no
        end
        if not _wrp_is_digits(text.slice(value, 6, 2), 2, 2) then
            give back no
        end
        if to_number(text.slice(value, 0, 2)) > 23 then
            give back no
        end
        if to_number(text.slice(value, 3, 2)) > 59 then
            give back no
        end
        if to_number(text.slice(value, 6, 2)) > 59 then
            give back no
        end
        give back yes
    end

    to _wrp_valid_day(day_text, month_name, year_number)
        if not _wrp_is_digits(day_text, 1, 2) then
            give back no
        end
        set wrp_vday to to_number(day_text)
        if wrp_vday < 1 then
            give back no
        end
        set wrp_vmonth to _wrp_month_number(month_name)
        set wrp_vlimit to 31
        if wrp_vmonth is 4 or wrp_vmonth is 6 or wrp_vmonth is 9 or wrp_vmonth is 11 then
            set wrp_vlimit to 30
        else if wrp_vmonth is 2 then
            set wrp_vlimit to 28
            if _wrp_is_leap_year(year_number) is yes then
                set wrp_vlimit to 29
            end
        end
        if wrp_vday > wrp_vlimit then
            give back no
        end
        give back yes
    end

    to _wrp_is_leap_year(year_number)
        if not _wrp_is_int(year_number) then
            give back no
        end
        if year_number % 400 is 0 then
            give back yes
        end
        if year_number % 100 is 0 then
            give back no
        end
        if year_number % 4 is 0 then
            give back yes
        end
        give back no
    end

    to _wrp_reference_year_from_time_value(value)
        set wrp_ryt_seconds to nothing
        if is_record(value) then
            _wrp_record_keys(value)
            if not _wrp_has(value, "seconds") then
                _wrp_fail("time.now() record must contain seconds")
            end
            set wrp_ryt_seconds to collections.field(value, "seconds")
        else if is_number(value) then
            set wrp_ryt_seconds to value
        else
            _wrp_fail("time.now() must provide integer seconds")
        end
        if not is_number(wrp_ryt_seconds) then
            _wrp_fail("time.now() seconds must be an integer")
        end
        if wrp_ryt_seconds is not wrp_ryt_seconds then
            _wrp_fail("time.now() seconds must be finite")
        end
        // Bound +/-Infinity before subtraction/floor so non-finite host values
        // follow the deterministic safe-range rejection path.
        if wrp_ryt_seconds > WRP_SAFE_MAX or wrp_ryt_seconds < 0 - WRP_SAFE_MAX then
            _wrp_fail("time.now() seconds must be within the safe integer range")
        end
        if wrp_ryt_seconds - wrp_ryt_seconds is not 0 then
            _wrp_fail("time.now() seconds must be finite")
        end
        if wrp_ryt_seconds is not math.floor(wrp_ryt_seconds) then
            _wrp_fail("time.now() seconds must be an integer")
        end
        // Convert Unix seconds to a proleptic Gregorian year using Howard
        // Hinnant's civil_from_days algorithm so the default RFC 850 window
        // follows the host UTC clock rather than a compile-time constant.
        set wrp_cy_days to math.floor(wrp_ryt_seconds / 86400)
        set wrp_cy_z to wrp_cy_days + 719468
        set wrp_cy_era to math.floor(wrp_cy_z / 146097)
        set wrp_cy_doe to wrp_cy_z - wrp_cy_era * 146097
        set wrp_cy_yoe to math.floor((wrp_cy_doe - math.floor(wrp_cy_doe / 1460) + math.floor(wrp_cy_doe / 36524) - math.floor(wrp_cy_doe / 146096)) / 365)
        set wrp_cy_year to wrp_cy_yoe + wrp_cy_era * 400
        set wrp_cy_doy to wrp_cy_doe - (365 * wrp_cy_yoe + math.floor(wrp_cy_yoe / 4) - math.floor(wrp_cy_yoe / 100))
        set wrp_cy_mp to math.floor((5 * wrp_cy_doy + 2) / 153)
        set wrp_cy_month to wrp_cy_mp + 3
        if wrp_cy_month > 12 then
            set wrp_cy_month to wrp_cy_month - 12
        end
        set wrp_cy_result to wrp_cy_year
        if wrp_cy_month <= 2 then
            set wrp_cy_result to wrp_cy_year + 1
        end
        if not _wrp_is_int(wrp_cy_result) or wrp_cy_result < 1 or wrp_cy_result > 9999 then
            _wrp_fail("time.now() produced an out-of-range reference year")
        end
        give back wrp_cy_result
    end

    to _wrp_current_reference_year()
        give back _wrp_reference_year_from_time_value(time.now())
    end

    to _wrp_reference_year(value)
        if value is nothing then
            give back _wrp_current_reference_year()
        end
        if not _wrp_is_int(value) then
            _wrp_fail("reference year must be a whole number between 1 and 9999")
        end
        if value < 1 or value > 9999 then
            _wrp_fail("reference year must be a whole number between 1 and 9999")
        end
        give back value
    end

    to _wrp_full_year(year_text, reference_year)
        if not is_text(year_text) then
            give back nothing
        end
        if length(year_text) is 2 then
            if not _wrp_is_digits(year_text, 2, 2) then
                give back nothing
            end
            set wrp_fy_year to to_number(year_text)
            set wrp_fy_reference to _wrp_reference_year(reference_year)
            // RFC 7231 section 7.1.1.1: interpret a timestamp that appears to
            // be more than 50 years in the future as the most recent year in
            // the past with the same last two digits. Start in the reference
            // century; subtract a century only when that is >50 years ahead.
            set wrp_fy_candidate to math.floor(wrp_fy_reference / 100) * 100 + wrp_fy_year
            if wrp_fy_candidate - wrp_fy_reference > 50 then
                set wrp_fy_candidate to wrp_fy_candidate - 100
            end
            if wrp_fy_candidate < 1 or wrp_fy_candidate > 9999 then
                give back nothing
            end
            give back wrp_fy_candidate
        end
        give back nothing
    end

    to _wrp_valid_http_date(value, reference_year)
        set wrp_vhd_tokens to _wrp_tokens(value)
        if length(wrp_vhd_tokens) is 6 then
            if not _wrp_valid_weekday(wrp_vhd_tokens[0]) then
                give back no
            end
            if text.slice(wrp_vhd_tokens[0], length(wrp_vhd_tokens[0]) - 1, 1) is not "," then
                give back no
            end
            if _wrp_join_space(wrp_vhd_tokens) is not value then
                give back no
            end
            if not _wrp_is_digits(wrp_vhd_tokens[1], 2, 2) then
                give back no
            end
            if not _wrp_valid_month(wrp_vhd_tokens[2]) then
                give back no
            end
            if not _wrp_is_digits(wrp_vhd_tokens[3], 4, 4) then
                give back no
            end
            set wrp_vhd_year to to_number(wrp_vhd_tokens[3])
            if wrp_vhd_year < 1 or wrp_vhd_year > 9999 then
                give back no
            end
            if not _wrp_valid_day(wrp_vhd_tokens[1], wrp_vhd_tokens[2], wrp_vhd_year) then
                give back no
            end
            if not _wrp_weekday_matches(wrp_vhd_tokens[0], wrp_vhd_tokens[1], wrp_vhd_tokens[2], wrp_vhd_year) then
                give back no
            end
            if not _wrp_valid_time(wrp_vhd_tokens[4]) then
                give back no
            end
            if lowercase(wrp_vhd_tokens[5]) is not "gmt" then
                give back no
            end
            give back yes
        end
        if length(wrp_vhd_tokens) is 4 then
            if not _wrp_valid_long_weekday(wrp_vhd_tokens[0]) then
                give back no
            end
            if text.slice(wrp_vhd_tokens[0], length(wrp_vhd_tokens[0]) - 1, 1) is not "," then
                give back no
            end
            if _wrp_join_space(wrp_vhd_tokens) is not value then
                give back no
            end
            set wrp_vhd_date to split(wrp_vhd_tokens[1], "-")
            if length(wrp_vhd_date) is not 3 then
                give back no
            end
            if not _wrp_is_digits(wrp_vhd_date[0], 2, 2) then
                give back no
            end
            if not _wrp_valid_month(wrp_vhd_date[1]) then
                give back no
            end
            if not _wrp_is_digits(wrp_vhd_date[2], 2, 2) then
                give back no
            end
            set wrp_vhd_rfc850_year to _wrp_full_year(wrp_vhd_date[2], reference_year)
            if wrp_vhd_rfc850_year is nothing then
                give back no
            end
            if not _wrp_valid_day(wrp_vhd_date[0], wrp_vhd_date[1], wrp_vhd_rfc850_year) then
                give back no
            end
            if not _wrp_weekday_matches(wrp_vhd_tokens[0], wrp_vhd_date[0], wrp_vhd_date[1], wrp_vhd_rfc850_year) then
                give back no
            end
            if not _wrp_valid_time(wrp_vhd_tokens[2]) then
                give back no
            end
            if lowercase(wrp_vhd_tokens[3]) is not "gmt" then
                give back no
            end
            give back yes
        end
        if length(wrp_vhd_tokens) is 5 then
            if not _wrp_valid_weekday(wrp_vhd_tokens[0]) then
                give back no
            end
            if text.slice(wrp_vhd_tokens[0], length(wrp_vhd_tokens[0]) - 1, 1) is "," then
                give back no
            end
            if not _wrp_valid_month(wrp_vhd_tokens[1]) then
                give back no
            end
            if length(wrp_vhd_tokens[2]) is 1 then
                if not _wrp_is_digits(wrp_vhd_tokens[2], 1, 1) then
                    give back no
                end
                set wrp_vhd_join to wrp_vhd_tokens[0] + " " + wrp_vhd_tokens[1] + "  " + wrp_vhd_tokens[2] + " " + wrp_vhd_tokens[3] + " " + wrp_vhd_tokens[4]
            else
                if not _wrp_is_digits(wrp_vhd_tokens[2], 2, 2) then
                    give back no
                end
                set wrp_vhd_join to _wrp_join_space(wrp_vhd_tokens)
            end
            if wrp_vhd_join is not value then
                give back no
            end
            if not _wrp_is_digits(wrp_vhd_tokens[4], 4, 4) then
                give back no
            end
            set wrp_vhd_asctime_year to to_number(wrp_vhd_tokens[4])
            if wrp_vhd_asctime_year < 1 or wrp_vhd_asctime_year > 9999 then
                give back no
            end
            if not _wrp_valid_day(wrp_vhd_tokens[2], wrp_vhd_tokens[1], wrp_vhd_asctime_year) then
                give back no
            end
            if not _wrp_weekday_matches(wrp_vhd_tokens[0], wrp_vhd_tokens[2], wrp_vhd_tokens[1], wrp_vhd_asctime_year) then
                give back no
            end
            if not _wrp_valid_time(wrp_vhd_tokens[3]) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _wrp_needs_reference_year(value)
        // RFC 850 is the only HTTP-date form with a two-digit year whose
        // interpretation depends on the pivot year.
        if not is_text(value) then
            give back no
        end
        set wrp_nry_tokens to _wrp_tokens(value)
        if length(wrp_nry_tokens) is not 4 then
            give back no
        end
        set wrp_nry_date to split(wrp_nry_tokens[1], "-")
        if length(wrp_nry_date) is 3 then
            if length(wrp_nry_date[2]) is 2 then
                give back yes
            end
        end
        give back no
    end

    to _wrp_looks_like_date(value, reference_year)
        if not is_text(value) then
            give back no
        end
        if _wrp_byte_length(value) < 10 then
            give back no
        end
        if _wrp_byte_length(value) > 64 then
            give back no
        end
        if text.index_of(value, ":") is nothing then
            give back no
        end
        give back _wrp_valid_http_date(value, reference_year)
    end

    to _wrp_month_number(value)
        set wrp_mn_names to {jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12}
        set wrp_mn_key to lowercase(value)
        if wrp_mn_key is in keys(wrp_mn_names) then
            give back collections.field(wrp_mn_names, wrp_mn_key)
        end
        give back nothing
    end

    to _wrp_http_date_parts(value, reference_year)
        set wrp_hdp_tokens to _wrp_tokens(value)
        set wrp_hdp_day to nothing
        set wrp_hdp_month to nothing
        set wrp_hdp_year to nothing
        set wrp_hdp_time to nothing
        if length(wrp_hdp_tokens) is 6 then
            set wrp_hdp_day to wrp_hdp_tokens[1]
            set wrp_hdp_month to wrp_hdp_tokens[2]
            set wrp_hdp_year to wrp_hdp_tokens[3]
            set wrp_hdp_time to wrp_hdp_tokens[4]
        else if length(wrp_hdp_tokens) is 4 then
            set wrp_hdp_date to split(wrp_hdp_tokens[1], "-")
            if length(wrp_hdp_date) is not 3 then
                give back nothing
            end
            set wrp_hdp_day to wrp_hdp_date[0]
            set wrp_hdp_month to wrp_hdp_date[1]
            set wrp_hdp_year to wrp_hdp_date[2]
            set wrp_hdp_time to wrp_hdp_tokens[2]
        else if length(wrp_hdp_tokens) is 5 then
            set wrp_hdp_month to wrp_hdp_tokens[1]
            set wrp_hdp_day to wrp_hdp_tokens[2]
            set wrp_hdp_time to wrp_hdp_tokens[3]
            set wrp_hdp_year to wrp_hdp_tokens[4]
        else
            give back nothing
        end
        if wrp_hdp_day is nothing or wrp_hdp_month is nothing or wrp_hdp_year is nothing or wrp_hdp_time is nothing then
            give back nothing
        end
        set wrp_hdp_year_number to to_number(wrp_hdp_year)
        if length(wrp_hdp_year) is 2 then
            set wrp_hdp_year_number to _wrp_full_year(wrp_hdp_year, reference_year)
        end
        if not _wrp_is_int(wrp_hdp_year_number) or wrp_hdp_year_number < 1 or wrp_hdp_year_number > 9999 then
            give back nothing
        end
        give back {
            year: wrp_hdp_year_number,
            month: _wrp_month_number(wrp_hdp_month),
            day: to_number(wrp_hdp_day),
            hour: to_number(text.slice(wrp_hdp_time, 0, 2)),
            minute: to_number(text.slice(wrp_hdp_time, 3, 2)),
            second: to_number(text.slice(wrp_hdp_time, 6, 2))
        }
    end

    to _wrp_same_http_date(left, right, reference_year)
        set wrp_shd_reference to reference_year
        if wrp_shd_reference is nothing and (_wrp_needs_reference_year(left) or _wrp_needs_reference_year(right)) then
            set wrp_shd_reference to _wrp_current_reference_year()
        end
        if _wrp_looks_like_date(left, wrp_shd_reference) is no or _wrp_looks_like_date(right, wrp_shd_reference) is no then
            give back no
        end
        set wrp_shd_left to _wrp_http_date_parts(left, wrp_shd_reference)
        set wrp_shd_right to _wrp_http_date_parts(right, wrp_shd_reference)
        if wrp_shd_left is nothing or wrp_shd_right is nothing then
            give back no
        end
        if wrp_shd_left.year is not wrp_shd_right.year then
            give back no
        end
        if wrp_shd_left.month is not wrp_shd_right.month then
            give back no
        end
        if wrp_shd_left.day is not wrp_shd_right.day then
            give back no
        end
        if wrp_shd_left.hour is not wrp_shd_right.hour then
            give back no
        end
        if wrp_shd_left.minute is not wrp_shd_right.minute then
            give back no
        end
        if wrp_shd_left.second is not wrp_shd_right.second then
            give back no
        end
        give back yes
    end

    to _wrp_valid_etag_inner(value)
        if not is_text(value) then
            give back no
        end
        set wrp_vei_source to bytes.from_text(value)
        set wrp_vei_index to 0
        while wrp_vei_index < length(wrp_vei_source)
            set wrp_vei_byte to wrp_vei_source[wrp_vei_index]
            if wrp_vei_byte is not 33 then
                if wrp_vei_byte < 35 or wrp_vei_byte > 126 then
                    give back no
                end
            end
            set wrp_vei_index to wrp_vei_index + 1
        end
        give back yes
    end

    to _wrp_if_range_result(kind, valid, etag, date, weak, strong, matches, reason)
        set wrp_ifr_status to nothing
        set wrp_ifr_use_range to nothing
        set wrp_ifr_error to nothing
        if kind is "malformed" or kind is "empty" then
            set wrp_ifr_error to "syntax"
        end
        if matches is yes then
            set wrp_ifr_status to 206
            set wrp_ifr_use_range to yes
        else if matches is no then
            set wrp_ifr_status to 200
            set wrp_ifr_use_range to no
        end
        give back {
            ok: valid,
            valid: valid,
            kind: kind,
            type: kind,
            malformed: (kind is "malformed"),
            empty: (kind is "empty"),
            etag: etag,
            date: date,
            weak: weak,
            strong: strong,
            matches: matches,
            use_range: wrp_ifr_use_range,
            should_use_range: wrp_ifr_use_range,
            status: wrp_ifr_status,
            status_code: wrp_ifr_status,
            error: wrp_ifr_error,
            reason: reason,
            message: reason
        }
    end

    to _wrp_matches_validator(kind, tag, date, weak, current, reference_year)
        if current is nothing then
            give back nothing
        end
        if not is_text(current) then
            give back no
        end
        if _wrp_byte_length(current) > 256 then
            give back no
        end
        if _wrp_has_forbidden_bytes(current, yes) then
            give back no
        end
        set wrp_mv_current to text.trim(current)
        if _wrp_byte_length(wrp_mv_current) > 256 then
            give back no
        end
        if _wrp_has_forbidden_bytes(wrp_mv_current, no) then
            give back no
        end
        // ASCII was validated above, so character offsets equal byte offsets.
        if weak is yes then
            give back no
        end
        if kind is "etag" then
            set wrp_mv_etag_prefix to ""
            if length(wrp_mv_current) >= 2 then
                set wrp_mv_etag_prefix to text.slice(wrp_mv_current, 0, 2)
            end
            if wrp_mv_etag_prefix is "W/" then
                give back no
            end
            // Entity-tags are public HTTP validators, not secrets. Use ordinary
            // equality intentionally rather than claiming constant-time
            // protection that string length checks and interpreted execution
            // cannot provide; callers comparing secret tokens should use a
            // dedicated constant-time primitive.
            if wrp_mv_current is tag then
                give back yes
            end
            give back no
        end
        if kind is "date" then
            if wrp_mv_current is date then
                give back yes
            end
            give back _wrp_same_http_date(date, wrp_mv_current, reference_year)
        end
        give back no
    end

    to parse_if_range(value, current_validator, reference_year)
        // Validate an explicit reference year eagerly, but defer time.now()
        // resolution until an RFC 850 year or HTTP-date comparison needs it so
        // ETag, empty, and malformed inputs never touch the clock.
        set wrp_pir_reference to reference_year
        if reference_year is not nothing then
            set wrp_pir_reference to _wrp_reference_year(reference_year)
        end
        if value is nothing then
            give back _wrp_if_range_result("empty", no, nothing, nothing, no, no, nothing, "If-Range header is empty")
        end
        if not is_text(value) then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range header must be text")
        end
        if _wrp_byte_length(value) > 256 then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range header is too long")
        end
        if _wrp_has_forbidden_bytes(value, yes) then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range header contains a control, NUL, non-ASCII, or header-injection byte")
        end
        set wrp_pir_text to text.trim(value)
        if length(wrp_pir_text) is 0 then
            give back _wrp_if_range_result("empty", no, nothing, nothing, no, no, nothing, "If-Range header is empty")
        end
        if _wrp_byte_length(wrp_pir_text) > 256 then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range header is too long")
        end
        if _wrp_has_forbidden_bytes(wrp_pir_text, no) then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range header contains a control, NUL, non-ASCII, or header-injection byte")
        end
        // The forbidden-byte check above admits ASCII only, so character
        // offsets and byte offsets coincide for every slice below.
        set wrp_pir_weak to no
        set wrp_pir_tag_text to wrp_pir_text
        set wrp_pir_prefix to ""
        if length(wrp_pir_tag_text) >= 2 then
            set wrp_pir_prefix to text.slice(wrp_pir_tag_text, 0, 2)
        end
        if wrp_pir_prefix is "W/" then
            set wrp_pir_weak to yes
            set wrp_pir_tag_text to text.slice(wrp_pir_tag_text, 2, length(wrp_pir_tag_text) - 2)
        end
        set wrp_pir_first_char to ""
        if length(wrp_pir_tag_text) >= 1 then
            set wrp_pir_first_char to text.slice(wrp_pir_tag_text, 0, 1)
        end
        if wrp_pir_first_char is "\"" then
            if length(wrp_pir_tag_text) < 2 then
                give back _wrp_if_range_result("malformed", no, nothing, nothing, wrp_pir_weak, no, nothing, "If-Range entity-tag is missing its closing quote")
            end
            if text.slice(wrp_pir_tag_text, length(wrp_pir_tag_text) - 1, 1) is not "\"" then
                give back _wrp_if_range_result("malformed", no, nothing, nothing, wrp_pir_weak, no, nothing, "If-Range entity-tag is missing its closing quote")
            end
            set wrp_pir_inner to text.slice(wrp_pir_tag_text, 1, length(wrp_pir_tag_text) - 2)
            if text.index_of(wrp_pir_inner, "\"") is not nothing then
                give back _wrp_if_range_result("malformed", no, nothing, nothing, wrp_pir_weak, no, nothing, "If-Range entity-tag contains an unescaped quote")
            end
            if _wrp_valid_etag_inner(wrp_pir_inner) is no then
                give back _wrp_if_range_result("malformed", no, nothing, nothing, wrp_pir_weak, no, nothing, "If-Range entity-tag contains an invalid character")
            end
            set wrp_pir_matches to _wrp_matches_validator("etag", wrp_pir_tag_text, nothing, wrp_pir_weak, current_validator, wrp_pir_reference)
            set wrp_pir_strong to no
            if wrp_pir_weak is no then
                set wrp_pir_strong to yes
            end
            give back _wrp_if_range_result("etag", yes, wrp_pir_tag_text, nothing, wrp_pir_weak, wrp_pir_strong, wrp_pir_matches, nothing)
        end
        if wrp_pir_weak is yes then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, yes, no, nothing, "If-Range weak validator is missing an entity-tag")
        end
        if wrp_pir_reference is nothing and _wrp_needs_reference_year(wrp_pir_text) then
            set wrp_pir_reference to _wrp_current_reference_year()
        end
        if _wrp_looks_like_date(wrp_pir_text, wrp_pir_reference) is no then
            give back _wrp_if_range_result("malformed", no, nothing, nothing, no, no, nothing, "If-Range validator must be a quoted entity-tag or an HTTP-date")
        end
        set wrp_pir_date_matches to _wrp_matches_validator("date", nothing, wrp_pir_text, no, current_validator, wrp_pir_reference)
        give back _wrp_if_range_result("date", yes, nothing, wrp_pir_text, no, no, wrp_pir_date_matches, nothing)
    end

    to _wrp_format_range_text(first, last, total)
        if not _wrp_is_int(first) then
            _wrp_fail("content range start must be a non-negative whole number in the safe integer range")
        end
        if first < 0 then
            _wrp_fail("content range start must be a non-negative whole number in the safe integer range")
        end
        if not _wrp_is_int(last) then
            _wrp_fail("content range end must be a non-negative whole number in the safe integer range")
        end
        if last < 0 then
            _wrp_fail("content range end must be a non-negative whole number in the safe integer range")
        end
        if last < first then
            _wrp_fail("content range end must not be less than its start")
        end
        if last - first > WRP_SAFE_MAX - 1 then
            _wrp_fail("content range span exceeds the safe integer range")
        end
        if total is not nothing then
            set wrp_frt_total to _wrp_resource_length(total)
            if last >= wrp_frt_total then
                _wrp_fail("content range end must be less than the resource length")
            end
        end
        set wrp_frt_total_text to "*"
        if total is not nothing then
            set wrp_frt_total_text to to_text(total)
        end
        give back "bytes " + to_text(first) + "-" + to_text(last) + "/" + wrp_frt_total_text
    end

    to format_content_range(first, second, third, fourth)
        if fourth is not nothing then
            _wrp_fail("format_content_range takes at most three arguments")
        end
        if is_record(first) and third is not nothing then
            _wrp_fail("format_content_range with a record takes at most two arguments")
        end
        if is_record(first) then
            _wrp_record_keys(first)
        end
        set wrp_fcr_kind to nothing
        if is_record(first) then
            set wrp_fcr_kind to _wrp_field(first, ["kind", "type"], nothing)
        end
        if is_record(first) and wrp_fcr_kind is not nothing then
            if _wrp_has_supplied(first, "start") or _wrp_has_supplied(first, "first") or _wrp_has_supplied(first, "end") or _wrp_has_supplied(first, "last") or _wrp_has_supplied(first, "suffix") or _wrp_has_supplied(first, "suffix_length") then
                _wrp_fail("record must not mix parsed result and range fields")
            end
            set wrp_fcr_total to _wrp_field(first, ["resource_length", "total"], nothing)
            if wrp_fcr_total is not nothing then
                set wrp_fcr_total to _wrp_resource_length(wrp_fcr_total)
            end
            if second is not nothing then
                set wrp_fcr_explicit_total to _wrp_resource_length(second)
                if wrp_fcr_total is not nothing and wrp_fcr_total is not wrp_fcr_explicit_total then
                    _wrp_fail("explicit resource length conflicts with parsed content range total")
                end
                set wrp_fcr_total to wrp_fcr_explicit_total
            end
            set wrp_fcr_merged_supplied to no
            set wrp_fcr_ranges to _wrp_field(first, ["merged", "merged_ranges"], nothing)
            if wrp_fcr_ranges is not nothing then
                set wrp_fcr_merged_supplied to yes
            else
                set wrp_fcr_ranges to _wrp_field(first, ["ranges"], [])
            end
            if not is_list(wrp_fcr_ranges) then
                _wrp_fail("content range result merged ranges must be a list")
            end
            if length(wrp_fcr_ranges) > WRP_MAX_RANGES then
                _wrp_fail("range list contains too many ranges; maximum is " + to_text(WRP_MAX_RANGES))
            end
            for each wrp_fcr_candidate in wrp_fcr_ranges
                if not is_record(wrp_fcr_candidate) then
                    _wrp_fail("content range result range entry must be a range record")
                end
            end
            if wrp_fcr_kind is "unsatisfiable" then
                if length(wrp_fcr_ranges) > 0 then
                    _wrp_fail("unsatisfiable content range result must not contain ranges")
                end
                if wrp_fcr_total is nothing then
                    _wrp_fail("unsatisfiable content range needs a resource length")
                end
                _wrp_validate_result_invariants(first, wrp_fcr_kind, wrp_fcr_total, wrp_fcr_ranges, wrp_fcr_merged_supplied)
                give back "bytes */" + to_text(wrp_fcr_total)
            end
            if wrp_fcr_kind is not "ranges" then
                _wrp_validate_result_invariants(first, wrp_fcr_kind, wrp_fcr_total, wrp_fcr_ranges, wrp_fcr_merged_supplied)
                if wrp_fcr_kind is "malformed" then
                    _wrp_fail("cannot format a content range for a malformed parse result")
                end
                _wrp_fail("cannot format a content range for a " + wrp_fcr_kind + " parse result")
            end
            set wrp_fcr_validated_merged to _wrp_validate_result_invariants(first, wrp_fcr_kind, wrp_fcr_total, wrp_fcr_ranges, wrp_fcr_merged_supplied)
            set wrp_fcr_ranges to wrp_fcr_validated_merged
            if length(wrp_fcr_ranges) is not 1 then
                _wrp_fail("content range can be formatted for exactly one merged range")
            end
            if not is_record(wrp_fcr_ranges[0]) then
                _wrp_fail("content range result range entry must be a range record")
            end
            set wrp_fcr_entry to wrp_fcr_ranges[0]
            set wrp_fcr_entry_start to _wrp_range_start(wrp_fcr_entry)
            set wrp_fcr_entry_end to _wrp_range_end(wrp_fcr_entry)
            if _wrp_range_suffix(wrp_fcr_entry) is not nothing then
                if wrp_fcr_entry_start is not nothing or wrp_fcr_entry_end is not nothing then
                    _wrp_fail("range record must not combine suffix and start/end fields")
                end
                _wrp_fail("content range result range entry must not be a suffix range")
            end
            give back _wrp_format_range_text(wrp_fcr_entry_start, wrp_fcr_entry_end, wrp_fcr_total)
        end
        if is_record(first) then
            if _wrp_has_result_marker(first) then
                _wrp_fail("record must not mix parsed result and range fields")
            end
            set wrp_fcr_start to _wrp_range_start(first)
            set wrp_fcr_end to _wrp_range_end(first)
            set wrp_fcr_suffix to _wrp_range_suffix(first)
            if wrp_fcr_suffix is not nothing then
                if wrp_fcr_start is not nothing or wrp_fcr_end is not nothing then
                    _wrp_fail("range record must not combine suffix and start/end fields")
                end
                _wrp_fail("content range record must not be a suffix range")
            end
            set wrp_fcr_total to _wrp_field(first, ["resource_length", "total"], nothing)
            if wrp_fcr_total is not nothing then
                set wrp_fcr_total to _wrp_resource_length(wrp_fcr_total)
            end
            if second is not nothing then
                set wrp_fcr_explicit_total to _wrp_resource_length(second)
                if wrp_fcr_total is not nothing and wrp_fcr_total is not wrp_fcr_explicit_total then
                    _wrp_fail("explicit resource length conflicts with record total")
                end
                set wrp_fcr_total to wrp_fcr_explicit_total
            end
        else
            set wrp_fcr_start to first
            set wrp_fcr_end to second
            set wrp_fcr_total to third
        end
        give back _wrp_format_range_text(wrp_fcr_start, wrp_fcr_end, wrp_fcr_total)
    end

    export parse_range_header, normalize_ranges, is_satisfiable, merge_ranges, parse_if_range, format_content_range
    export parse_range_header_strict
end
