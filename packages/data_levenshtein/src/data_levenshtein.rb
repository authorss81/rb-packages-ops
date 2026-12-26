module data_levenshtein
    constant DL_MAX_TEXT_LENGTH to 4096
    constant DL_MAX_LEVENSHTEIN_CELLS to 1000000
    // Damerau retains the full DP matrix and a per-row union cache, so its
    // true worst-case work is much heavier per cell than two-row Levenshtein.
    // These caps stay comfortably inside the interpreter's fixed step budget.
    constant DL_MAX_DAMERAU_CELLS to 100000
    constant DL_MAX_DAMERAU_CACHE_CELLS to 100000
    constant DL_MAX_WITHIN_CELLS to 1000000

    to _dl_fail(reason)
        assert(no, "data_levenshtein: " + reason)
        // Defense in depth: guarantee a catchable runtime failure even if a host
        // disables assertion checks, rather than returning a usable value.
        set dl_dead to []
        give back dl_dead[length(dl_dead) + 1]
    end

    to _dl_text(value, label)
        if not is_text(value) then
            _dl_fail(label + " must be text")
        end
        give back value
    end

    to _dl_is_finite_number(value)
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

    to _dl_decode_bytes(dl_cp_bytes)
        if not is_list(dl_cp_bytes) then
            _dl_fail("UTF-8 input must be a list of bytes")
        end
        if length(dl_cp_bytes) > DL_MAX_TEXT_LENGTH * 4 then
            _dl_fail("UTF-8 input must be at most " + to_text(DL_MAX_TEXT_LENGTH * 4) + " bytes")
        end
        set dl_cp_validate to 0
        while dl_cp_validate < length(dl_cp_bytes)
            set dl_cp_byte to dl_cp_bytes[dl_cp_validate]
            if not _dl_is_finite_number(dl_cp_byte) then
                _dl_fail("UTF-8 byte must be an integer from 0 to 255")
            end
            if dl_cp_byte is not math.floor(dl_cp_byte) then
                _dl_fail("UTF-8 byte must be an integer from 0 to 255")
            end
            if dl_cp_byte < 0 or dl_cp_byte > 255 then
                _dl_fail("UTF-8 byte must be an integer from 0 to 255")
            end
            set dl_cp_validate to dl_cp_validate + 1
        end
        set dl_cp_result to []
        set dl_cp_index to 0
        set dl_cp_total to length(dl_cp_bytes)
        while dl_cp_index < dl_cp_total
            set dl_cp_b0 to dl_cp_bytes[dl_cp_index]
            if dl_cp_b0 < 128 then
                append("dl_cp_result", dl_cp_b0)
                set dl_cp_index to dl_cp_index + 1
            else if dl_cp_b0 >= 194 and dl_cp_b0 <= 223 then
                if dl_cp_index + 1 >= dl_cp_total then
                    _dl_fail("input contains a truncated UTF-8 sequence")
                end
                set dl_cp_b1 to dl_cp_bytes[dl_cp_index + 1]
                if dl_cp_b1 < 128 or dl_cp_b1 > 191 then
                    _dl_fail("input contains an invalid UTF-8 continuation byte")
                end
                append("dl_cp_result", (dl_cp_b0 - 192) * 64 + (dl_cp_b1 - 128))
                set dl_cp_index to dl_cp_index + 2
            else if dl_cp_b0 >= 224 and dl_cp_b0 <= 239 then
                if dl_cp_index + 2 >= dl_cp_total then
                    _dl_fail("input contains a truncated UTF-8 sequence")
                end
                set dl_cp_b1 to dl_cp_bytes[dl_cp_index + 1]
                set dl_cp_b2 to dl_cp_bytes[dl_cp_index + 2]
                if dl_cp_b1 < 128 or dl_cp_b1 > 191 or dl_cp_b2 < 128 or dl_cp_b2 > 191 then
                    _dl_fail("input contains an invalid UTF-8 continuation byte")
                end
                if dl_cp_b0 is 224 and dl_cp_b1 < 160 then
                    _dl_fail("input contains an overlong UTF-8 encoding")
                end
                if dl_cp_b0 is 237 and dl_cp_b1 > 159 then
                    _dl_fail("input contains a UTF-8 encoded surrogate")
                end
                append("dl_cp_result", (dl_cp_b0 - 224) * 4096 + (dl_cp_b1 - 128) * 64 + (dl_cp_b2 - 128))
                set dl_cp_index to dl_cp_index + 3
            else if dl_cp_b0 >= 240 and dl_cp_b0 <= 244 then
                if dl_cp_index + 3 >= dl_cp_total then
                    _dl_fail("input contains a truncated UTF-8 sequence")
                end
                set dl_cp_b1 to dl_cp_bytes[dl_cp_index + 1]
                set dl_cp_b2 to dl_cp_bytes[dl_cp_index + 2]
                set dl_cp_b3 to dl_cp_bytes[dl_cp_index + 3]
                if dl_cp_b1 < 128 or dl_cp_b1 > 191 or dl_cp_b2 < 128 or dl_cp_b2 > 191 or dl_cp_b3 < 128 or dl_cp_b3 > 191 then
                    _dl_fail("input contains an invalid UTF-8 continuation byte")
                end
                if dl_cp_b0 is 240 and dl_cp_b1 < 144 then
                    _dl_fail("input contains an overlong UTF-8 encoding")
                end
                if dl_cp_b0 is 244 and dl_cp_b1 > 143 then
                    _dl_fail("input contains a UTF-8 code point above U+10FFFF")
                end
                append("dl_cp_result", (dl_cp_b0 - 240) * 262144 + (dl_cp_b1 - 128) * 4096 + (dl_cp_b2 - 128) * 64 + (dl_cp_b3 - 128))
                set dl_cp_index to dl_cp_index + 4
            else
                _dl_fail("input contains an invalid UTF-8 leading byte")
            end
        end
        if length(dl_cp_result) > DL_MAX_TEXT_LENGTH then
            _dl_fail("UTF-8 input must decode to at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        give back dl_cp_result
    end

    to _dl_codepoints(value)
        set dl_cp_text to _dl_text(value, "input")
        if length(dl_cp_text) > DL_MAX_TEXT_LENGTH then
            _dl_fail("input must be at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        give back _dl_decode_bytes(bytes.from_text(dl_cp_text))
    end

    to _dl_guard_length(first, second, operation)
        if length(first) > DL_MAX_TEXT_LENGTH or length(second) > DL_MAX_TEXT_LENGTH then
            _dl_fail(operation + " input must be at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        give back nothing
    end

    to _dl_guard_levenshtein_work(first, second, operation)
        _dl_guard_length(first, second, operation)
        if length(first) * length(second) > DL_MAX_LEVENSHTEIN_CELLS then
            _dl_fail(operation + " input requires more than " + to_text(DL_MAX_LEVENSHTEIN_CELLS) + " comparison cells")
        end
        give back nothing
    end

    to _dl_guard_damerau_work(first, second, operation)
        _dl_guard_length(first, second, operation)
        if length(first) * length(second) > DL_MAX_DAMERAU_CELLS then
            _dl_fail(operation + " input requires more than " + to_text(DL_MAX_DAMERAU_CELLS) + " comparison cells")
        end
        give back nothing
    end

    to _dl_validate_codes(values, label)
        if not is_list(values) then
            _dl_fail(label + " must be a list of Unicode code points")
        end
        set dl_vc_index to 0
        while dl_vc_index < length(values)
            set dl_vc_value to values[dl_vc_index]
            if not _dl_is_finite_number(dl_vc_value) then
                _dl_fail(label + " must contain only integer Unicode code points")
            end
            if dl_vc_value is not math.floor(dl_vc_value) then
                _dl_fail(label + " must contain only integer Unicode code points")
            end
            if dl_vc_value < 0 or dl_vc_value > 1114111 then
                _dl_fail(label + " contains a code point outside 0..1114111")
            end
            if dl_vc_value >= 55296 and dl_vc_value <= 57343 then
                _dl_fail(label + " contains a surrogate code point")
            end
            set dl_vc_index to dl_vc_index + 1
        end
        give back nothing
    end

    to _dl_distinct_count(values)
        set dl_dc_seen to collections.defaultdict(0)
        set dl_dc_total to 0
        set dl_dc_index to 0
        while dl_dc_index < length(values)
            set dl_dc_value to values[dl_dc_index]
            if collections.get(dl_dc_seen, dl_dc_value).value is 0 then
                set dl_dc_total to dl_dc_total + 1
                set dl_dc_seen to collections.put(dl_dc_seen, dl_dc_value, 1)
            end
            set dl_dc_index to dl_dc_index + 1
        end
        give back dl_dc_total
    end

    to _dl_union_distinct_count(first, second)
        if not is_list(first) or not is_list(second) then
            _dl_fail("union input must be a list of Unicode code points")
        end
        if length(first) > DL_MAX_TEXT_LENGTH or length(second) > DL_MAX_TEXT_LENGTH then
            _dl_fail("union input must be at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        set dl_ud_seen to collections.defaultdict(0)
        set dl_ud_total to 0
        set dl_ud_index to 0
        while dl_ud_index < length(first)
            set dl_ud_value to first[dl_ud_index]
            if collections.get(dl_ud_seen, dl_ud_value).value is 0 then
                set dl_ud_total to dl_ud_total + 1
                set dl_ud_seen to collections.put(dl_ud_seen, dl_ud_value, 1)
            end
            set dl_ud_index to dl_ud_index + 1
        end
        set dl_ud_index to 0
        while dl_ud_index < length(second)
            set dl_ud_value to second[dl_ud_index]
            if collections.get(dl_ud_seen, dl_ud_value).value is 0 then
                set dl_ud_total to dl_ud_total + 1
                set dl_ud_seen to collections.put(dl_ud_seen, dl_ud_value, 1)
            end
            set dl_ud_index to dl_ud_index + 1
        end
        give back dl_ud_total
    end

    to _dl_dense_codes(first, second)
        _dl_validate_codes(first, "first")
        _dl_validate_codes(second, "second")
        _dl_guard_damerau_work(first, second, "damerau_levenshtein")
        set dl_dc_map to collections.defaultdict(-1)
        set dl_dc_first to []
        set dl_dc_second to []
        set dl_dc_count to 0
        set dl_dc_index to 0
        while dl_dc_index < length(first)
            set dl_dc_value to first[dl_dc_index]
            set dl_dc_code to collections.get(dl_dc_map, dl_dc_value).value
            if dl_dc_code < 0 then
                set dl_dc_code to dl_dc_count
                set dl_dc_map to collections.put(dl_dc_map, dl_dc_value, dl_dc_code)
                set dl_dc_count to dl_dc_count + 1
            end
            append("dl_dc_first", dl_dc_code)
            set dl_dc_index to dl_dc_index + 1
        end
        set dl_dc_index to 0
        while dl_dc_index < length(second)
            set dl_dc_value to second[dl_dc_index]
            set dl_dc_code to collections.get(dl_dc_map, dl_dc_value).value
            if dl_dc_code < 0 then
                set dl_dc_code to dl_dc_count
                set dl_dc_map to collections.put(dl_dc_map, dl_dc_value, dl_dc_code)
                set dl_dc_count to dl_dc_count + 1
            end
            append("dl_dc_second", dl_dc_code)
            set dl_dc_index to dl_dc_index + 1
        end
        give back {first: dl_dc_first, second: dl_dc_second, count: dl_dc_count}
    end

    to _dl_min2(first, second)
        if first < second then
            give back first
        end
        give back second
    end

    to _dl_min3(first, second, third)
        give back _dl_min2(_dl_min2(first, second), third)
    end

    to _dl_trim_codepoints(first, second)
        // Common prefix and suffix are distance-neutral for both Levenshtein
        // and unrestricted Damerau-Levenshtein, so strip them before any
        // dynamic program to keep the work on long near-identical inputs small.
        if not is_list(first) or not is_list(second) then
            _dl_fail("trim input must be a list of Unicode code points")
        end
        if length(first) > DL_MAX_TEXT_LENGTH or length(second) > DL_MAX_TEXT_LENGTH then
            _dl_fail("trim input must be at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        set dl_tc_limit to length(first)
        if length(second) < dl_tc_limit then
            set dl_tc_limit to length(second)
        end
        set dl_tc_prefix to 0
        set dl_tc_scan to yes
        while dl_tc_scan and dl_tc_prefix < dl_tc_limit
            if first[dl_tc_prefix] is second[dl_tc_prefix] then
                set dl_tc_prefix to dl_tc_prefix + 1
            else
                set dl_tc_scan to no
            end
        end
        set dl_tc_room to dl_tc_limit - dl_tc_prefix
        set dl_tc_suffix to 0
        set dl_tc_suffix_scan to yes
        while dl_tc_suffix_scan and dl_tc_suffix < dl_tc_room
            if first[length(first) - 1 - dl_tc_suffix] is second[length(second) - 1 - dl_tc_suffix] then
                set dl_tc_suffix to dl_tc_suffix + 1
            else
                set dl_tc_suffix_scan to no
            end
        end
        set dl_tc_first to []
        set dl_tc_index to dl_tc_prefix
        set dl_tc_first_end to length(first) - dl_tc_suffix
        while dl_tc_index < dl_tc_first_end
            append("dl_tc_first", first[dl_tc_index])
            set dl_tc_index to dl_tc_index + 1
        end
        set dl_tc_second to []
        set dl_tc_index to dl_tc_prefix
        set dl_tc_second_end to length(second) - dl_tc_suffix
        while dl_tc_index < dl_tc_second_end
            append("dl_tc_second", second[dl_tc_index])
            set dl_tc_index to dl_tc_index + 1
        end
        give back {first: dl_tc_first, second: dl_tc_second}
    end

    to _dl_shares_codepoint(first, second)
        if not is_list(first) or not is_list(second) then
            _dl_fail("shared-code-point input must be a list of Unicode code points")
        end
        if length(first) > DL_MAX_TEXT_LENGTH or length(second) > DL_MAX_TEXT_LENGTH then
            _dl_fail("shared-code-point input must be at most " + to_text(DL_MAX_TEXT_LENGTH) + " codepoints")
        end
        set dl_sh_seen to collections.defaultdict(0)
        set dl_sh_index to 0
        while dl_sh_index < length(first)
            set dl_sh_seen to collections.put(dl_sh_seen, first[dl_sh_index], 1)
            set dl_sh_index to dl_sh_index + 1
        end
        set dl_sh_index to 0
        while dl_sh_index < length(second)
            if collections.get(dl_sh_seen, second[dl_sh_index]).value is not 0 then
                give back yes
            end
            set dl_sh_index to dl_sh_index + 1
        end
        give back no
    end

    to _dl_levenshtein_codes(lev_cp_a, lev_cp_b)
        _dl_validate_codes(lev_cp_a, "first")
        _dl_validate_codes(lev_cp_b, "second")
        _dl_guard_levenshtein_work(lev_cp_a, lev_cp_b, "levenshtein")
        set lev_la to length(lev_cp_a)
        set lev_lb to length(lev_cp_b)
        if lev_la is 0 then
            give back lev_lb
        end
        if lev_lb is 0 then
            give back lev_la
        end
        set lev_trimmed to _dl_trim_codepoints(lev_cp_a, lev_cp_b)
        set lev_cp_a to lev_trimmed.first
        set lev_cp_b to lev_trimmed.second
        set lev_la to length(lev_cp_a)
        set lev_lb to length(lev_cp_b)
        if lev_la is 0 then
            give back lev_lb
        end
        if lev_lb is 0 then
            give back lev_la
        end
        if not _dl_shares_codepoint(lev_cp_a, lev_cp_b) then
            if lev_la > lev_lb then
                give back lev_la
            end
            give back lev_lb
        end
        if lev_la < lev_lb then
            set lev_swap to lev_cp_a
            set lev_cp_a to lev_cp_b
            set lev_cp_b to lev_swap
            set lev_swap_length to lev_la
            set lev_la to lev_lb
            set lev_lb to lev_swap_length
        end

        set lev_previous to []
        set lev_column to 0
        while lev_column <= lev_lb
            append("lev_previous", lev_column)
            set lev_column to lev_column + 1
        end

        set lev_row to 1
        while lev_row <= lev_la
            set lev_current to [lev_row]
            set lev_char to lev_cp_a[lev_row - 1]
            set lev_column to 1
            while lev_column <= lev_lb
                set lev_other to lev_cp_b[lev_column - 1]
                set lev_cost to 1
                if lev_char is lev_other then
                    set lev_cost to 0
                end
                set lev_best to lev_previous[lev_column] + 1
                set lev_insert to lev_current[lev_column - 1] + 1
                if lev_insert < lev_best then
                    set lev_best to lev_insert
                end
                set lev_change to lev_previous[lev_column - 1] + lev_cost
                if lev_change < lev_best then
                    set lev_best to lev_change
                end
                append("lev_current", lev_best)
                set lev_column to lev_column + 1
            end
            set lev_previous to lev_current
            set lev_row to lev_row + 1
        end

        give back lev_previous[lev_lb]
    end

    to levenshtein(first, second)
        set lev_a to _dl_text(first, "first")
        set lev_b to _dl_text(second, "second")
        // Enforce the absolute length cap before decoding UTF-8, then decode
        // before the identity fast path so malformed text is never accepted.
        _dl_guard_length(lev_a, lev_b, "levenshtein")
        set lev_cp_a to _dl_codepoints(lev_a)
        set lev_cp_b to _dl_codepoints(lev_b)
        if lev_a is lev_b then
            give back 0
        end
        give back _dl_levenshtein_codes(lev_cp_a, lev_cp_b)
    end

    to damerau_levenshtein(first, second)
        set dam_a to _dl_text(first, "first")
        set dam_b to _dl_text(second, "second")
        // Enforce the absolute length cap before decoding UTF-8, then decode
        // before the identity fast path so malformed text is never accepted.
        _dl_guard_length(dam_a, dam_b, "damerau_levenshtein")
        set dam_cp_a to _dl_codepoints(dam_a)
        set dam_cp_b to _dl_codepoints(dam_b)
        if dam_a is dam_b then
            give back 0
        end
        _dl_guard_damerau_work(dam_cp_a, dam_cp_b, "damerau_levenshtein")
        set dam_la to length(dam_cp_a)
        set dam_lb to length(dam_cp_b)
        if dam_la is 0 then
            give back dam_lb
        end
        if dam_lb is 0 then
            give back dam_la
        end
        set dam_short_len to dam_la
        set dam_long_len to dam_lb
        if dam_short_len > dam_long_len then
            set dam_short_len to dam_lb
            set dam_long_len to dam_la
        end
        // The algorithm retains every processed row of length (longer + 2),
        // including the two seeded rows, so guard the actual matrix cells.
        if (dam_short_len + 2) * (dam_long_len + 2) > DL_MAX_DAMERAU_CELLS then
            _dl_fail("damerau_levenshtein input needs more than " + to_text(DL_MAX_DAMERAU_CELLS) + " retained matrix cells")
        end
        if dam_la > dam_lb then
            set dam_swap to dam_cp_a
            set dam_cp_a to dam_cp_b
            set dam_cp_b to dam_swap
            set dam_swap_length to dam_la
            set dam_la to dam_lb
            set dam_lb to dam_swap_length
        end

        set dam_union to _dl_union_distinct_count(dam_cp_a, dam_cp_b)
        // After swapping above, dam_la is the shorter (row) dimension, so the
        // per-row cache work is the union alphabet times the processed rows.
        if dam_union * (dam_la + 2) > DL_MAX_DAMERAU_CACHE_CELLS then
            _dl_fail("damerau_levenshtein input needs more than " + to_text(DL_MAX_DAMERAU_CACHE_CELLS) + " cached comparison cells")
        end

        // Trim only after the retained-matrix and cache guards so the
        // documented work caps keep applying to the caller's original inputs.
        set dam_trimmed to _dl_trim_codepoints(dam_cp_a, dam_cp_b)
        set dam_cp_a to dam_trimmed.first
        set dam_cp_b to dam_trimmed.second
        set dam_la to length(dam_cp_a)
        set dam_lb to length(dam_cp_b)
        if dam_la is 0 then
            give back dam_lb
        end
        if dam_lb is 0 then
            give back dam_la
        end
        if not _dl_shares_codepoint(dam_cp_a, dam_cp_b) then
            if dam_la > dam_lb then
                give back dam_la
            end
            give back dam_lb
        end
        if dam_la > dam_lb then
            set dam_swap to dam_cp_a
            set dam_cp_a to dam_cp_b
            set dam_cp_b to dam_swap
            set dam_swap_length to dam_la
            set dam_la to dam_lb
            set dam_lb to dam_swap_length
        end

        set dam_maxdist to dam_la + dam_lb

        set dam_row0 to []
        set dam_column to 0
        while dam_column <= dam_lb + 1
            append("dam_row0", dam_maxdist)
            set dam_column to dam_column + 1
        end

        set dam_previous to [dam_maxdist]
        set dam_column to 0
        while dam_column <= dam_lb
            append("dam_previous", dam_column)
            set dam_column to dam_column + 1
        end

        set dam_encoded to _dl_dense_codes(dam_cp_a, dam_cp_b)
        set dam_codes_a to dam_encoded.first
        set dam_codes_b to dam_encoded.second
        set dam_code_count to dam_encoded.count
        set dam_last to []
        set dam_code_index to 0
        while dam_code_index < dam_code_count
            append("dam_last", 0)
            set dam_code_index to dam_code_index + 1
        end
        set dam_rows to [dam_row0, dam_previous]

        set dam_row to 1
        while dam_row <= dam_la
            set dam_current to [dam_maxdist, dam_row]
            set dam_db to 0
            set dam_char to dam_codes_a[dam_row - 1]
            set dam_column to 1
            while dam_column <= dam_lb
                set dam_other to dam_codes_b[dam_column - 1]
                set dam_k to dam_last[dam_other]
                set dam_l to dam_db
                set dam_cost to 1
                if dam_char is dam_other then
                    set dam_cost to 0
                    set dam_db to dam_column
                end
                set dam_change to dam_previous[dam_column] + dam_cost
                set dam_insert to dam_current[dam_column] + 1
                set dam_delete to dam_previous[dam_column + 1] + 1
                set dam_k_row to dam_row0
                if dam_k is not 0 then
                    set dam_k_row to dam_rows[dam_k]
                end
                set dam_transpose to dam_k_row[dam_l] + (dam_row - dam_k - 1) + 1 + (dam_column - dam_l - 1)
                set dam_best to dam_change
                if dam_insert < dam_best then
                    set dam_best to dam_insert
                end
                if dam_delete < dam_best then
                    set dam_best to dam_delete
                end
                if dam_transpose < dam_best then
                    set dam_best to dam_transpose
                end
                append("dam_current", dam_best)
                set dam_column to dam_column + 1
            end
            append("dam_rows", dam_current)
            set dam_previous to dam_current
            set dam_next_last to []
            set dam_code_index to 0
            while dam_code_index < dam_code_count
                if dam_code_index is dam_char then
                    append("dam_next_last", dam_row)
                else
                    append("dam_next_last", dam_last[dam_code_index])
                end
                set dam_code_index to dam_code_index + 1
            end
            set dam_last to dam_next_last
            set dam_row to dam_row + 1
        end

        give back dam_previous[dam_lb + 1]
    end

    to hamming(first, second)
        set ham_a to _dl_text(first, "first")
        set ham_b to _dl_text(second, "second")
        // Enforce the length cap before decoding UTF-8.
        _dl_guard_length(ham_a, ham_b, "hamming")
        set ham_cp_a to _dl_codepoints(ham_a)
        set ham_cp_b to _dl_codepoints(ham_b)
        if length(ham_cp_a) is not length(ham_cp_b) then
            _dl_fail("hamming distance requires equal-length text")
        end
        if ham_a is ham_b then
            give back 0
        end
        set ham_total to 0
        set ham_index to 0
        while ham_index < length(ham_cp_a)
            if ham_cp_a[ham_index] is not ham_cp_b[ham_index] then
                set ham_total to ham_total + 1
            end
            set ham_index to ham_index + 1
        end
        give back ham_total
    end

    to levenshtein_normalized(first, second)
        set nrm_a to _dl_text(first, "first")
        set nrm_b to _dl_text(second, "second")
        // Enforce the absolute length cap before decoding UTF-8, then decode
        // before the identity fast path so malformed text is never accepted.
        _dl_guard_length(nrm_a, nrm_b, "levenshtein_normalized")
        set nrm_cp_a to _dl_codepoints(nrm_a)
        set nrm_cp_b to _dl_codepoints(nrm_b)
        if nrm_a is nrm_b then
            give back 0.0
        end
        set nrm_span to length(nrm_cp_a)
        if length(nrm_cp_b) > nrm_span then
            set nrm_span to length(nrm_cp_b)
        end
        if nrm_span is 0 then
            give back 0.0
        end
        give back _dl_levenshtein_codes(nrm_cp_a, nrm_cp_b) / nrm_span
    end

    to levenshtein_within(first, second, limit)
        set wth_a to _dl_text(first, "first")
        set wth_b to _dl_text(second, "second")
        if not _dl_is_finite_number(limit) then
            _dl_fail("limit must be a finite number")
        end
        set wth_limit to math.floor(limit)
        // Enforce the length cap before decoding UTF-8, including identical
        // inputs, before any shortcut that could bypass the cap.
        _dl_guard_length(wth_a, wth_b, "levenshtein_within")
        set wth_cp_a to _dl_codepoints(wth_a)
        set wth_cp_b to _dl_codepoints(wth_b)
        set wth_la to length(wth_cp_a)
        set wth_lb to length(wth_cp_b)
        if wth_limit < 0 then
            give back no
        end
        if wth_a is wth_b then
            give back yes
        end
        if math.abs(wth_la - wth_lb) > wth_limit then
            give back no
        end
        set wth_longer to wth_la
        if wth_lb > wth_longer then
            set wth_longer to wth_lb
        end
        if wth_limit >= wth_longer then
            give back yes
        end
        if wth_la > wth_lb then
            set wth_swap to wth_a
            set wth_a to wth_b
            set wth_b to wth_swap
            set wth_swap_length to wth_la
            set wth_la to wth_lb
            set wth_lb to wth_swap_length
            set wth_cp_swap to wth_cp_a
            set wth_cp_a to wth_cp_b
            set wth_cp_b to wth_cp_swap
        end
        set wth_band to wth_limit * 2 + 1
        if wth_band > wth_lb + 1 then
            set wth_band to wth_lb + 1
        end
        if wth_la * wth_band > DL_MAX_WITHIN_CELLS then
            _dl_fail("levenshtein_within input requires more than " + to_text(DL_MAX_WITHIN_CELLS) + " comparison cells")
        end
        // Trim only after the band guard so the documented work cap keeps
        // applying to the caller's original inputs.
        set wth_trimmed to _dl_trim_codepoints(wth_cp_a, wth_cp_b)
        set wth_cp_a to wth_trimmed.first
        set wth_cp_b to wth_trimmed.second
        set wth_la to length(wth_cp_a)
        set wth_lb to length(wth_cp_b)
        if wth_la > wth_lb then
            set wth_cp_swap to wth_cp_a
            set wth_cp_a to wth_cp_b
            set wth_cp_b to wth_cp_swap
            set wth_swap_length to wth_la
            set wth_la to wth_lb
            set wth_lb to wth_swap_length
        end
        if wth_la is 0 then
            if wth_lb <= wth_limit then
                give back yes
            end
            give back no
        end
        if wth_limit >= wth_lb then
            give back yes
        end
        if not _dl_shares_codepoint(wth_cp_a, wth_cp_b) then
            give back no
        end

        set wth_inf to wth_la + wth_lb + 1
        set wth_prev_lo to 0
        set wth_prev_hi to wth_lb
        if wth_limit < wth_prev_hi then
            set wth_prev_hi to wth_limit
        end
        set wth_previous to []
        set wth_j to 0
        while wth_j <= wth_prev_hi
            append("wth_previous", wth_j)
            set wth_j to wth_j + 1
        end

        set wth_i to 1
        while wth_i <= wth_la
            set wth_lo to wth_i - wth_limit
            if wth_lo < 0 then
                set wth_lo to 0
            end
            set wth_hi to wth_i + wth_limit
            if wth_hi > wth_lb then
                set wth_hi to wth_lb
            end
            set wth_current to []
            set wth_min to wth_inf
            set wth_char to wth_cp_a[wth_i - 1]
            set wth_j to wth_lo
            while wth_j <= wth_hi
                set wth_value to wth_inf
                if wth_j is 0 then
                    set wth_value to wth_i
                else
                    set wth_other to wth_cp_b[wth_j - 1]
                    set wth_cost to 1
                    if wth_char is wth_other then
                        set wth_cost to 0
                    end
                    set wth_delete to wth_inf
                    if wth_j >= wth_prev_lo and wth_j <= wth_prev_hi then
                        set wth_delete to wth_previous[wth_j - wth_prev_lo] + 1
                    end
                    set wth_insert to wth_inf
                    if wth_j > wth_lo then
                        set wth_insert to wth_current[length(wth_current) - 1] + 1
                    end
                    set wth_change to wth_inf
                    if wth_j - 1 >= wth_prev_lo and wth_j - 1 <= wth_prev_hi then
                        set wth_change to wth_previous[wth_j - 1 - wth_prev_lo] + wth_cost
                    end
                    set wth_value to _dl_min3(wth_delete, wth_insert, wth_change)
                end
                if wth_value < wth_min then
                    set wth_min to wth_value
                end
                append("wth_current", wth_value)
                set wth_j to wth_j + 1
            end
            if wth_min > wth_limit then
                give back no
            end
            set wth_previous to wth_current
            set wth_prev_lo to wth_lo
            set wth_prev_hi to wth_hi
            set wth_i to wth_i + 1
        end

        if wth_lb < wth_prev_lo or wth_lb > wth_prev_hi then
            give back no
        end
        if wth_previous[wth_lb - wth_prev_lo] <= wth_limit then
            give back yes
        end
        give back no
    end

    export levenshtein, damerau_levenshtein, hamming, levenshtein_normalized, levenshtein_within
end
