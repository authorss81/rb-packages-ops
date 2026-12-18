// data_jaro_winkler - pure Redblue Jaro and Jaro-Winkler similarity.
//
// Both metrics operate on Unicode code points and return a similarity in the
// closed interval 0..=1. Identical texts (including two empty texts) score 1;
// texts with no shared characters score 0. The Winkler boost is limited to the
// first four matching code points and the scaling factor is restricted to
// 0..=0.25 so the boosted score can never exceed 1.
//
// The Jaro matching and transposition conventions follow strsim-rs (MIT),
// including flooring the half-transposition count after division. This package
// intentionally diverges from Apache Commons Text by boosting only when the
// base Jaro score is strictly greater than 0.7; Apache boosts at 0.7 or above
// and keeps a fractional half-transposition count. Both cap the Winkler prefix
// at four code points. This is an original pure Redblue implementation with no
// FFI, native extension, or host process.

module data_jaro_winkler
    constant DJW_MAX_TEXT_LENGTH to 4096
    // Conservative product-of-lengths cap, not a count of the linear matching work.
    constant DJW_MAX_COMPARISON_CELLS to 1000000
    constant DJW_MAX_PREFIX to 4
    constant DJW_DEFAULT_SCALING to 0.1
    constant DJW_MAX_SCALING to 0.25
    constant DJW_BOOST_THRESHOLD to 0.7
    constant DJW_DEFAULT_THRESHOLD to 0.7

    to _djw_fail(reason)
        assert(no, "data_jaro_winkler: " + reason)
        give back nothing
    end

    to _djw_text(value, label)
        if not is_text(value) then
            _djw_fail(label + " must be text")
        end
        give back value
    end

    to _djw_codepoints(value)
        set djw_cp_bytes to bytes.from_text(value)
        set djw_cp_result to []
        set djw_cp_index to 0
        set djw_cp_total to length(djw_cp_bytes)
        while djw_cp_index < djw_cp_total
            set djw_cp_b0 to djw_cp_bytes[djw_cp_index]
            if djw_cp_b0 < 128 then
                append("djw_cp_result", djw_cp_b0)
                set djw_cp_index to djw_cp_index + 1
            else if djw_cp_b0 < 194 or djw_cp_b0 > 244 then
                _djw_fail("input is not valid UTF-8")
            else if djw_cp_b0 < 224 then
                if djw_cp_index + 1 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to djw_cp_bytes[djw_cp_index + 1]
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 192) * 64 + (djw_cp_b1 - 128))
                set djw_cp_index to djw_cp_index + 2
            else if djw_cp_b0 < 240 then
                if djw_cp_index + 2 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to djw_cp_bytes[djw_cp_index + 1]
                set djw_cp_b2 to djw_cp_bytes[djw_cp_index + 2]
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 or djw_cp_b2 < 128 or djw_cp_b2 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 is 224 and djw_cp_b1 < 160 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 is 237 and djw_cp_b1 > 159 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 224) * 4096 + (djw_cp_b1 - 128) * 64 + (djw_cp_b2 - 128))
                set djw_cp_index to djw_cp_index + 3
            else
                if djw_cp_index + 3 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to djw_cp_bytes[djw_cp_index + 1]
                set djw_cp_b2 to djw_cp_bytes[djw_cp_index + 2]
                set djw_cp_b3 to djw_cp_bytes[djw_cp_index + 3]
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 or djw_cp_b2 < 128 or djw_cp_b2 > 191 or djw_cp_b3 < 128 or djw_cp_b3 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 is 240 and djw_cp_b1 < 144 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 is 244 and djw_cp_b1 > 143 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 240) * 262144 + (djw_cp_b1 - 128) * 4096 + (djw_cp_b2 - 128) * 64 + (djw_cp_b3 - 128))
                set djw_cp_index to djw_cp_index + 4
            end
        end
        give back djw_cp_result
    end

    to _djw_guard(first, second, operation)
        set djw_g_la to length(first)
        set djw_g_lb to length(second)
        if djw_g_la > DJW_MAX_TEXT_LENGTH or djw_g_lb > DJW_MAX_TEXT_LENGTH then
            _djw_fail(operation + " input must be at most " + to_text(DJW_MAX_TEXT_LENGTH) + " codepoints")
        end
        if djw_g_la * djw_g_lb > DJW_MAX_COMPARISON_CELLS then
            _djw_fail(operation + " input requires more than " + to_text(DJW_MAX_COMPARISON_CELLS) + " comparison cells")
        end
        give back nothing
    end

    to _djw_compare(first, second)
        set djw_cmp_i to 0
        while djw_cmp_i < length(first) and djw_cmp_i < length(second)
            if first[djw_cmp_i] < second[djw_cmp_i] then
                give back -1
            end
            if first[djw_cmp_i] > second[djw_cmp_i] then
                give back 1
            end
            set djw_cmp_i to djw_cmp_i + 1
        end
        if length(first) < length(second) then
            give back -1
        end
        if length(first) > length(second) then
            give back 1
        end
        give back 0
    end

    to _djw_prepare(first, second, operation)
        set djw_p_a to _djw_text(first, "first")
        set djw_p_b to _djw_text(second, "second")
        if djw_p_a is djw_p_b then
            give back {first: [], second: [], equal: yes, empty: length(djw_p_a) is 0}
        end
        set djw_p_la to length(djw_p_a)
        set djw_p_lb to length(djw_p_b)
        if djw_p_la is 0 or djw_p_lb is 0 then
            give back {first: [], second: [], equal: no, empty: yes}
        end
        _djw_guard(djw_p_a, djw_p_b, operation)
        set djw_p_cpa to _djw_codepoints(djw_p_a)
        set djw_p_cpb to _djw_codepoints(djw_p_b)
        if _djw_compare(djw_p_cpa, djw_p_cpb) > 0 then
            set djw_p_swap to djw_p_cpa
            set djw_p_cpa to djw_p_cpb
            set djw_p_cpb to djw_p_swap
        end
        give back {first: djw_p_cpa, second: djw_p_cpb, equal: no, empty: no}
    end

    to _djw_jaro_prepared(prepared)
        if prepared.equal then
            give back 1.0
        end
        if prepared.empty then
            give back 0.0
        end
        set djw_j_cpa to prepared.first
        set djw_j_cpb to prepared.second
        set djw_j_la to length(djw_j_cpa)
        set djw_j_lb to length(djw_j_cpb)
        set djw_j_span to djw_j_la
        if djw_j_lb > djw_j_span then
            set djw_j_span to djw_j_lb
        end
        set djw_j_window to math.floor(djw_j_span / 2) - 1
        if djw_j_window < 0 then
            set djw_j_window to 0
        end

        set djw_j_positions to collections.defaultdict(0)
        set djw_j_j to 0
        while djw_j_j < djw_j_lb
            set djw_j_code to djw_j_cpb[djw_j_j]
            set djw_j_list to collections.get(djw_j_positions, djw_j_code).value
            if djw_j_list is 0 then
                set djw_j_list to []
            end
            append("djw_j_list", djw_j_j)
            set djw_j_positions to collections.put(djw_j_positions, djw_j_code, djw_j_list)
            set djw_j_j to djw_j_j + 1
        end

        set djw_j_cursors to collections.defaultdict(0)
        set djw_j_used to collections.defaultdict(0)
        set djw_j_matched_a to []
        set djw_j_matches to 0
        set djw_j_i to 0
        while djw_j_i < djw_j_la
            set djw_j_start to djw_j_i - djw_j_window
            if djw_j_start < 0 then
                set djw_j_start to 0
            end
            set djw_j_stop to djw_j_i + djw_j_window + 1
            if djw_j_stop > djw_j_lb then
                set djw_j_stop to djw_j_lb
            end
            set djw_j_char to djw_j_cpa[djw_j_i]
            set djw_j_list to collections.get(djw_j_positions, djw_j_char).value
            if djw_j_list is not 0 then
                set djw_j_cursor to collections.get(djw_j_cursors, djw_j_char).value
                set djw_j_searching to yes
                while djw_j_cursor < length(djw_j_list) and djw_j_searching is yes
                    set djw_j_other to djw_j_list[djw_j_cursor]
                    if djw_j_other < djw_j_start then
                        set djw_j_cursor to djw_j_cursor + 1
                    else if djw_j_other >= djw_j_stop then
                        set djw_j_searching to no
                    else if collections.get(djw_j_used, djw_j_other).value is 1 then
                        set djw_j_cursor to djw_j_cursor + 1
                    else
                        set djw_j_used to collections.put(djw_j_used, djw_j_other, 1)
                        append("djw_j_matched_a", djw_j_i)
                        set djw_j_matches to djw_j_matches + 1
                        set djw_j_cursor to djw_j_cursor + 1
                        set djw_j_searching to no
                    end
                end
                set djw_j_cursors to collections.put(djw_j_cursors, djw_j_char, djw_j_cursor)
            end
            set djw_j_i to djw_j_i + 1
        end

        if djw_j_matches is 0 then
            give back 0.0
        end

        set djw_j_matched_b to []
        set djw_j_j to 0
        while djw_j_j < djw_j_lb
            if collections.get(djw_j_used, djw_j_j).value is 1 then
                append("djw_j_matched_b", djw_j_j)
            end
            set djw_j_j to djw_j_j + 1
        end

        set djw_j_transpositions to 0
        set djw_j_index to 0
        while djw_j_index < djw_j_matches
            if djw_j_cpa[djw_j_matched_a[djw_j_index]] is not djw_j_cpb[djw_j_matched_b[djw_j_index]] then
                set djw_j_transpositions to djw_j_transpositions + 1
            end
            set djw_j_index to djw_j_index + 1
        end
        set djw_j_transpositions to math.floor(djw_j_transpositions / 2)

        set djw_j_score to ((djw_j_matches / djw_j_la) + (djw_j_matches / djw_j_lb) + ((djw_j_matches - djw_j_transpositions) / djw_j_matches)) / 3
        if djw_j_score < 0.0 then
            set djw_j_score to 0.0
        end
        if djw_j_score > 1.0 then
            set djw_j_score to 1.0
        end
        give back djw_j_score
    end

    to _djw_prefix_limit(value)
        if value is nothing then
            give back DJW_MAX_PREFIX
        end
        if not is_number(value) then
            _djw_fail("prefix length must be a number")
        end
        if value is not value or value - value is not 0 then
            _djw_fail("prefix length must be a finite number")
        end
        if value is not math.floor(value) then
            _djw_fail("prefix length must be a whole number")
        end
        if value < 0 then
            _djw_fail("prefix length must not be negative")
        end
        if value > DJW_MAX_PREFIX then
            set value to DJW_MAX_PREFIX
        end
        give back value
    end

    to _djw_scaling(value)
        if value is nothing then
            give back DJW_DEFAULT_SCALING
        end
        if not is_number(value) then
            _djw_fail("scaling must be a number")
        end
        if value is not value or value - value is not 0 then
            _djw_fail("scaling must be a finite number")
        end
        if value < 0 or value > DJW_MAX_SCALING then
            _djw_fail("scaling must be between 0 and 0.25")
        end
        give back value
    end

    to _djw_threshold(value)
        if value is nothing then
            give back DJW_DEFAULT_THRESHOLD
        end
        if not is_number(value) then
            _djw_fail("threshold must be a number")
        end
        if value is not value or value - value is not 0 then
            _djw_fail("threshold must be a finite number")
        end
        if value < 0 or value > 1 then
            _djw_fail("threshold must be between 0 and 1")
        end
        give back value
    end

    to _djw_prefix_length(first, second, limit)
        set djw_pl_max to limit
        if djw_pl_max > DJW_MAX_PREFIX then
            set djw_pl_max to DJW_MAX_PREFIX
        end
        set djw_pl_index to 0
        while djw_pl_index < djw_pl_max and djw_pl_index < length(first) and djw_pl_index < length(second)
            if first[djw_pl_index] is not second[djw_pl_index] then
                give back djw_pl_index
            end
            set djw_pl_index to djw_pl_index + 1
        end
        give back djw_pl_index
    end

    to _djw_winkler_prepared(prepared, prefix_limit, scaling)
        if prepared.equal then
            give back 1.0
        end
        if prepared.empty then
            give back 0.0
        end
        set djw_w_base to _djw_jaro_prepared(prepared)
        if djw_w_base <= DJW_BOOST_THRESHOLD then
            give back djw_w_base
        end
        set djw_w_prefix to _djw_prefix_length(prepared.first, prepared.second, prefix_limit)
        set djw_w_score to djw_w_base + djw_w_prefix * scaling * (1 - djw_w_base)
        if djw_w_score < 0.0 then
            set djw_w_score to 0.0
        end
        if djw_w_score > 1.0 then
            set djw_w_score to 1.0
        end
        give back djw_w_score
    end

    to jaro(first, second)
        give back _djw_jaro_prepared(_djw_prepare(first, second, "jaro"))
    end

    to jaro_winkler(first, second)
        give back _djw_winkler_prepared(_djw_prepare(first, second, "jaro_winkler"), DJW_MAX_PREFIX, DJW_DEFAULT_SCALING)
    end

    to jaro_winkler_with_prefix(first, second, prefix_length)
        set djw_wp_limit to _djw_prefix_limit(prefix_length)
        give back _djw_winkler_prepared(_djw_prepare(first, second, "jaro_winkler_with_prefix"), djw_wp_limit, DJW_DEFAULT_SCALING)
    end

    to jaro_winkler_with_scaling(first, second, scaling)
        set djw_ws_scaling to _djw_scaling(scaling)
        give back _djw_winkler_prepared(_djw_prepare(first, second, "jaro_winkler_with_scaling"), DJW_MAX_PREFIX, djw_ws_scaling)
    end

    to jaro_is_match(first, second, threshold)
        set djw_im_threshold to _djw_threshold(threshold)
        set djw_im_score to _djw_winkler_prepared(_djw_prepare(first, second, "jaro_is_match"), DJW_MAX_PREFIX, DJW_DEFAULT_SCALING)
        if djw_im_score >= djw_im_threshold then
            give back yes
        end
        give back no
    end

    export jaro, jaro_winkler, jaro_winkler_with_prefix, jaro_winkler_with_scaling, jaro_is_match
end
