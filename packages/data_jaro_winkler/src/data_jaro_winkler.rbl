// data_jaro_winkler - pure Redblue Jaro and Jaro-Winkler similarity.
//
// Both metrics operate on Unicode code points and return a similarity in the
// closed interval 0..=1. Identical texts (including two empty texts) score 1;
// texts with no shared characters score 0. The Winkler boost is limited to the
// first four matching code points and the scaling factor is restricted to
// 0..=0.25 so the boosted score can never exceed 1.
//
// Every input is validated and capped at DJW_MAX_TEXT_LENGTH code points before
// any equality, empty-side, or decoding path runs. There is no operand swapping:
// scores are computed in the caller's argument order, matching the natural
// convention of strsim-rs. The metric is symmetric for the supported matcher.
//
// The Jaro matching and transposition conventions follow strsim-rs (MIT),
// including flooring the half-transposition count after division. This package
// intentionally diverges from Apache Commons Text by boosting only when the
// base Jaro score is strictly greater than 0.7; Apache boosts at 0.7 or above
// and keeps a fractional half-transposition count. Both cap the Winkler prefix
// at four code points. This is an original pure Redblue implementation with no
// FFI, native extension, or host process.

module data_jaro_winkler
    // The single authoritative per-input code-point cap. It is checked for
    // both operands before equality, empty-side, or UTF-8 decoding work.
    constant DJW_MAX_TEXT_LENGTH to 4096
    // Internal decoder memory bound: 4096 code points * at most 4 UTF-8 bytes.
    constant DJW_MAX_DECODED_BYTES to 16384
    constant DJW_MAX_FINITE to 1.7976931348623157e308
    constant DJW_MAX_PREFIX to 4
    constant DJW_DEFAULT_SCALING to 0.1
    constant DJW_MAX_SCALING to 0.25
    constant DJW_BOOST_THRESHOLD to 0.7
    constant DJW_DEFAULT_THRESHOLD to 0.7

    to _djw_fail(reason)
        // Unconditional fail-closed abort. Indexing an empty list raises a
        // catchable runtime failure in every runtime configuration, so a
        // rejected path can never return a fallback value even if assertion
        // checks are compiled out or disabled. The reason parameter documents
        // each rejection call site; no assert-based guard is used.
        set djw_fail_impossible to [][0]
        give back djw_fail_impossible
    end

    to _djw_text(value, label)
        if not is_text(value) then
            _djw_fail(label + " must be text")
        end
        give back value
    end

    to _djw_byte(value)
        if not is_number(value) then
            _djw_fail("input is not valid UTF-8")
        end
        if value != math.floor(value) then
            _djw_fail("input is not valid UTF-8")
        end
        if value < 0 or value > 255 then
            _djw_fail("input is not valid UTF-8")
        end
        give back value
    end

    to _djw_decode_bytes(djw_bytes)
        if not is_list(djw_bytes) then
            _djw_fail("decoder input must be a byte list")
        end
        if length(djw_bytes) > DJW_MAX_DECODED_BYTES then
            _djw_fail("input exceeds the maximum decoded byte length")
        end
        set djw_cp_result to []
        set djw_cp_index to 0
        set djw_cp_total to length(djw_bytes)
        while djw_cp_index < djw_cp_total
            // The single authoritative code-point cap is also enforced here so
            // direct calls to the exported decoder cannot accept more than
            // DJW_MAX_TEXT_LENGTH code points regardless of byte length.
            if length(djw_cp_result) >= DJW_MAX_TEXT_LENGTH then
                _djw_fail("input exceeds the maximum codepoint length")
            end
            set djw_cp_b0 to _djw_byte(djw_bytes[djw_cp_index])
            if djw_cp_b0 < 128 then
                append("djw_cp_result", djw_cp_b0)
                set djw_cp_index to djw_cp_index + 1
            else if djw_cp_b0 < 194 or djw_cp_b0 > 244 then
                _djw_fail("input is not valid UTF-8")
            else if djw_cp_b0 < 224 then
                if djw_cp_index + 1 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to _djw_byte(djw_bytes[djw_cp_index + 1])
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 192) * 64 + (djw_cp_b1 - 128))
                set djw_cp_index to djw_cp_index + 2
            else if djw_cp_b0 < 240 then
                if djw_cp_index + 2 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to _djw_byte(djw_bytes[djw_cp_index + 1])
                set djw_cp_b2 to _djw_byte(djw_bytes[djw_cp_index + 2])
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 or djw_cp_b2 < 128 or djw_cp_b2 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 == 224 and djw_cp_b1 < 160 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 == 237 and djw_cp_b1 > 159 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 224) * 4096 + (djw_cp_b1 - 128) * 64 + (djw_cp_b2 - 128))
                set djw_cp_index to djw_cp_index + 3
            else
                if djw_cp_index + 3 >= djw_cp_total then
                    _djw_fail("input is not valid UTF-8")
                end
                set djw_cp_b1 to _djw_byte(djw_bytes[djw_cp_index + 1])
                set djw_cp_b2 to _djw_byte(djw_bytes[djw_cp_index + 2])
                set djw_cp_b3 to _djw_byte(djw_bytes[djw_cp_index + 3])
                if djw_cp_b1 < 128 or djw_cp_b1 > 191 or djw_cp_b2 < 128 or djw_cp_b2 > 191 or djw_cp_b3 < 128 or djw_cp_b3 > 191 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 == 240 and djw_cp_b1 < 144 then
                    _djw_fail("input is not valid UTF-8")
                end
                if djw_cp_b0 == 244 and djw_cp_b1 > 143 then
                    _djw_fail("input is not valid UTF-8")
                end
                append("djw_cp_result", (djw_cp_b0 - 240) * 262144 + (djw_cp_b1 - 128) * 4096 + (djw_cp_b2 - 128) * 64 + (djw_cp_b3 - 128))
                set djw_cp_index to djw_cp_index + 4
            end
        end
        give back djw_cp_result
    end

    to _djw_codepoints(value)
        set djw_cp_bytes to bytes.from_text(value)
        give back _djw_decode_bytes(djw_cp_bytes)
    end

    to _djw_guard(first, second, operation)
        set djw_g_la to length(first)
        set djw_g_lb to length(second)
        if djw_g_la > DJW_MAX_TEXT_LENGTH or djw_g_lb > DJW_MAX_TEXT_LENGTH then
            _djw_fail(operation + " input must be at most " + to_text(DJW_MAX_TEXT_LENGTH) + " codepoints")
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
        // Single authoritative length cap runs before every fast path and
        // before decoding or allocating code-point arrays.
        _djw_guard(djw_p_a, djw_p_b, operation)
        // Decode and validate both operands before any equality or empty-side
        // shortcut so malformed input can never bypass UTF-8 checks.
        set djw_p_cpa to _djw_codepoints(djw_p_a)
        set djw_p_cpb to _djw_codepoints(djw_p_b)
        if _djw_compare(djw_p_cpa, djw_p_cpb) == 0 then
            give back {first: [], second: [], equal: yes, empty: length(djw_p_cpa) == 0}
        end
        if length(djw_p_cpa) == 0 or length(djw_p_cpb) == 0 then
            give back {first: [], second: [], equal: no, empty: yes}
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

        // Sort positions of both operands by (code point, index) so equal code
        // points form contiguous groups with ascending indices. Matching for
        // each code point is independent (a position in the second operand can
        // only be claimed by the same code point), so a single cursor per group
        // reproduces the traditional leftmost greedy match in O(n log n) time.
        // This avoids per-character collections maps, whose copy-on-put cost
        // is quadratic when built over thousands of distinct keys.
        set djw_j_records_a to []
        set djw_j_i to 0
        while djw_j_i < djw_j_la
            set djw_j_code to djw_j_cpa[djw_j_i]
            append("djw_j_records_a", {code: djw_j_code, pos: djw_j_i, key: djw_j_code * DJW_MAX_TEXT_LENGTH + djw_j_i})
            set djw_j_i to djw_j_i + 1
        end
        set djw_j_records_b to []
        set djw_j_j to 0
        while djw_j_j < djw_j_lb
            set djw_j_code to djw_j_cpb[djw_j_j]
            append("djw_j_records_b", {code: djw_j_code, pos: djw_j_j, key: djw_j_code * DJW_MAX_TEXT_LENGTH + djw_j_j})
            set djw_j_j to djw_j_j + 1
        end
        set djw_j_records_a to sort(djw_j_records_a, "key")
        set djw_j_records_b to sort(djw_j_records_b, "key")

        set djw_j_matched_a to []
        set djw_j_matched_b to []
        set djw_j_matches to 0
        set djw_j_ai to 0
        set djw_j_bi to 0
        while djw_j_ai < djw_j_la and djw_j_bi < djw_j_lb
            set djw_j_code_a to djw_j_records_a[djw_j_ai].code
            set djw_j_code_b to djw_j_records_b[djw_j_bi].code
            if djw_j_code_a < djw_j_code_b then
                set djw_j_ai to djw_j_ai + 1
            else if djw_j_code_a > djw_j_code_b then
                set djw_j_bi to djw_j_bi + 1
            else
                set djw_j_ai_end to djw_j_ai
                set djw_j_scan_a to yes
                while djw_j_ai_end < djw_j_la and djw_j_scan_a == yes
                    if djw_j_records_a[djw_j_ai_end].code == djw_j_code_a then
                        set djw_j_ai_end to djw_j_ai_end + 1
                    else
                        set djw_j_scan_a to no
                    end
                end
                set djw_j_bi_end to djw_j_bi
                set djw_j_scan_b to yes
                while djw_j_bi_end < djw_j_lb and djw_j_scan_b == yes
                    if djw_j_records_b[djw_j_bi_end].code == djw_j_code_b then
                        set djw_j_bi_end to djw_j_bi_end + 1
                    else
                        set djw_j_scan_b to no
                    end
                end
                set djw_j_cursor to djw_j_bi
                set djw_j_k to djw_j_ai
                while djw_j_k < djw_j_ai_end
                    set djw_j_i to djw_j_records_a[djw_j_k].pos
                    set djw_j_start to djw_j_i - djw_j_window
                    if djw_j_start < 0 then
                        set djw_j_start to 0
                    end
                    set djw_j_stop to djw_j_i + djw_j_window + 1
                    if djw_j_stop > djw_j_lb then
                        set djw_j_stop to djw_j_lb
                    end
                    set djw_j_advance to yes
                    while djw_j_cursor < djw_j_bi_end and djw_j_advance == yes
                        if djw_j_records_b[djw_j_cursor].pos < djw_j_start then
                            set djw_j_cursor to djw_j_cursor + 1
                        else
                            set djw_j_advance to no
                        end
                    end
                    if djw_j_cursor < djw_j_bi_end then
                        if djw_j_records_b[djw_j_cursor].pos < djw_j_stop then
                            append("djw_j_matched_a", djw_j_i)
                            append("djw_j_matched_b", djw_j_records_b[djw_j_cursor].pos)
                            set djw_j_matches to djw_j_matches + 1
                            set djw_j_cursor to djw_j_cursor + 1
                        end
                    end
                    set djw_j_k to djw_j_k + 1
                end
                set djw_j_ai to djw_j_ai_end
                set djw_j_bi to djw_j_bi_end
            end
        end

        if djw_j_matches == 0 then
            give back 0.0
        end

        set djw_j_matched_a to sort(djw_j_matched_a)
        set djw_j_matched_b to sort(djw_j_matched_b)
        set djw_j_transpositions to 0
        set djw_j_index to 0
        while djw_j_index < djw_j_matches
            if djw_j_cpa[djw_j_matched_a[djw_j_index]] != djw_j_cpb[djw_j_matched_b[djw_j_index]] then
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
        if not (value >= -DJW_MAX_FINITE) or not (value <= DJW_MAX_FINITE) then
            _djw_fail("prefix length must be a finite number")
        end
        if value < 0 then
            _djw_fail("prefix length must not be negative")
        end
        if value != math.floor(value) then
            _djw_fail("prefix length must be a whole number")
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
        if not (value >= 0) or not (value <= DJW_MAX_SCALING) then
            _djw_fail("scaling must be a finite number between 0 and 0.25")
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
        if not (value >= 0) or not (value <= 1) then
            _djw_fail("threshold must be a finite number between 0 and 1")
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
            if first[djw_pl_index] != second[djw_pl_index] then
                give back djw_pl_index
            end
            set djw_pl_index to djw_pl_index + 1
        end
        give back djw_pl_index
    end

    to _djw_winkler_from_base(prepared, base, prefix_limit, scaling)
        if base <= DJW_BOOST_THRESHOLD then
            give back base
        end
        set djw_w_prefix to _djw_prefix_length(prepared.first, prepared.second, prefix_limit)
        set djw_w_score to base + djw_w_prefix * scaling * (1 - base)
        if djw_w_score < 0.0 then
            set djw_w_score to 0.0
        end
        if djw_w_score > 1.0 then
            set djw_w_score to 1.0
        end
        give back djw_w_score
    end

    to _djw_winkler_prepared(prepared, prefix_limit, scaling)
        if prepared.equal then
            give back 1.0
        end
        if prepared.empty then
            give back 0.0
        end
        set djw_w_base to _djw_jaro_prepared(prepared)
        give back _djw_winkler_from_base(prepared, djw_w_base, prefix_limit, scaling)
    end

    to _djw_is_match_prepared(prepared, threshold, prefix_limit, scaling)
        if prepared.equal then
            give back yes
        end
        if prepared.empty then
            if threshold <= 0 then
                give back yes
            end
            give back no
        end
        set djw_im_base to _djw_jaro_prepared(prepared)
        if djw_im_base >= threshold then
            give back yes
        end
        if djw_im_base <= DJW_BOOST_THRESHOLD then
            give back no
        end
        set djw_im_score to _djw_winkler_from_base(prepared, djw_im_base, prefix_limit, scaling)
        if djw_im_score >= threshold then
            give back yes
        end
        give back no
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
        set djw_im_prepared to _djw_prepare(first, second, "jaro_is_match")
        give back _djw_is_match_prepared(djw_im_prepared, djw_im_threshold, DJW_MAX_PREFIX, DJW_DEFAULT_SCALING)
    end

    to jaro_is_match_with_prefix(first, second, prefix_length, threshold)
        set djw_imp_limit to _djw_prefix_limit(prefix_length)
        set djw_imp_threshold to _djw_threshold(threshold)
        set djw_imp_prepared to _djw_prepare(first, second, "jaro_is_match_with_prefix")
        give back _djw_is_match_prepared(djw_imp_prepared, djw_imp_threshold, djw_imp_limit, DJW_DEFAULT_SCALING)
    end

    to jaro_is_match_with_scaling(first, second, scaling, threshold)
        set djw_ims_scaling to _djw_scaling(scaling)
        set djw_ims_threshold to _djw_threshold(threshold)
        set djw_ims_prepared to _djw_prepare(first, second, "jaro_is_match_with_scaling")
        give back _djw_is_match_prepared(djw_ims_prepared, djw_ims_threshold, DJW_MAX_PREFIX, djw_ims_scaling)
    end

    // Exported for direct byte-level decoder tests; not part of the documented
    // public API. The public functions validate UTF-8 through this helper, and
    // the helper enforces both the byte and the authoritative code-point cap.
    export jaro, jaro_winkler, jaro_winkler_with_prefix, jaro_winkler_with_scaling, jaro_is_match, jaro_is_match_with_prefix, jaro_is_match_with_scaling, _djw_decode_bytes
end
