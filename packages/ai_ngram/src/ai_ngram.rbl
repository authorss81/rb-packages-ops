module ai_ngram
    constant ANG_MAX_INPUT_CHARS to 100000
    constant ANG_MAX_TOKENS to 100000
    constant ANG_MAX_N to 100000
    constant ANG_MAX_OUTPUT_GRAMS to 200000
    constant ANG_MAX_OUTPUT_CHARS to 2000000
    constant ANG_MAX_SEPARATOR_CHARS to 1024
    constant ANG_MAX_OPTION_CHARS to 1024
    constant ANG_MAX_SAFE_INTEGER to 9007199254740991
    constant ANG_HEX_DIGITS to "0123456789abcdef"
    constant ANG_RESERVED_KEYS to ["index", "count", "_fields", "_asdict", "_replace", "_make"]
    constant ANG_HEX_ALPHABET to "0123456789abcdef~"

    to _ang_fail(reason)
        set ang_fail_message to "ai_ngram: InvalidInputError: " + reason
        // Trigger an unconditional Runtime failure whose message carries the
        // package-prefixed typed error. This does not rely on assertions, so
        // builds that strip assertions cannot fail open.
        set ang_fail_record to {}
        set ang_fail_guard to collections.field(ang_fail_record, ang_fail_message)
        // Independent fatal guard if a host ever returns from field lookup.
        set ang_fail_empty to []
        set ang_fail_bounds to length(ang_fail_empty) + 1
        set ang_fail_guard to ang_fail_empty[ang_fail_bounds]
        give back ang_fail_guard
    end

    to _ang_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        try
            if value is not value then
                give back no
            end
            if value - value is not 0 then
                give back no
            end
            give back yes
        catch problem
            give back no
        end
        give back no
    end

    to _ang_is_whole_number(value)
        if not _ang_is_finite_number(value) then
            give back no
        end
        try
            if value < -ANG_MAX_SAFE_INTEGER or value > ANG_MAX_SAFE_INTEGER then
                give back no
            end
            set ang_iw_floor to math.floor(value)
            if value < ang_iw_floor or value > ang_iw_floor then
                give back no
            end
            give back yes
        catch problem
            give back no
        end
        give back no
    end

    to _ang_checked_length(value, label)
        set ang_cl_length to length(value)
        if not _ang_is_whole_number(ang_cl_length) then
            _ang_fail(label + " length is invalid")
        end
        if ang_cl_length < 0 then
            _ang_fail(label + " length is invalid")
        end
        give back math.floor(ang_cl_length)
    end

    to _ang_utf8_cont(byte)
        if not _ang_is_whole_number(byte) then
            give back no
        end
        if byte < 128 or byte > 191 then
            give back no
        end
        give back yes
    end

    to _ang_validate_utf8_bytes(value)
        if not is_list(value) then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_vub_count to _ang_checked_length(value, "text bytes")
        set ang_vub_i to 0
        while ang_vub_i < ang_vub_count
            set ang_vub_b0 to value[ang_vub_i]
            if not _ang_is_whole_number(ang_vub_b0) then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 < 0 or ang_vub_b0 > 255 then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 < 128 then
                set ang_vub_i to ang_vub_i + 1
            else if ang_vub_b0 >= 194 and ang_vub_b0 <= 223 then
                if ang_vub_i + 1 >= ang_vub_count then
                    _ang_fail("text must be valid UTF-8")
                end
                if not _ang_utf8_cont(value[ang_vub_i + 1]) then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_i to ang_vub_i + 2
            else if ang_vub_b0 >= 224 and ang_vub_b0 <= 239 then
                if ang_vub_i + 2 >= ang_vub_count then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_b1 to value[ang_vub_i + 1]
                set ang_vub_b2 to value[ang_vub_i + 2]
                if not _ang_utf8_cont(ang_vub_b1) or not _ang_utf8_cont(ang_vub_b2) then
                    _ang_fail("text must be valid UTF-8")
                end
                if ang_vub_b0 is 224 and ang_vub_b1 < 160 then
                    _ang_fail("text must be valid UTF-8")
                end
                if ang_vub_b0 is 237 and ang_vub_b1 > 159 then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_i to ang_vub_i + 3
            else if ang_vub_b0 >= 240 and ang_vub_b0 <= 244 then
                if ang_vub_i + 3 >= ang_vub_count then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_b1 to value[ang_vub_i + 1]
                set ang_vub_b2 to value[ang_vub_i + 2]
                set ang_vub_b3 to value[ang_vub_i + 3]
                if not _ang_utf8_cont(ang_vub_b1) or not _ang_utf8_cont(ang_vub_b2) or not _ang_utf8_cont(ang_vub_b3) then
                    _ang_fail("text must be valid UTF-8")
                end
                if ang_vub_b0 is 240 and ang_vub_b1 < 144 then
                    _ang_fail("text must be valid UTF-8")
                end
                if ang_vub_b0 is 244 and ang_vub_b1 > 143 then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_i to ang_vub_i + 4
            else
                _ang_fail("text must be valid UTF-8")
            end
        end
        give back nothing
    end

    to _ang_validate_utf8(value)
        set ang_vu_bytes to nothing
        try
            set ang_vu_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_vu_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        _ang_validate_utf8_bytes(ang_vu_bytes)
        give back nothing
    end

    to _ang_require_text(value, label)
        if not is_text(value) then
            _ang_fail(label + " must be text")
        end
        set ang_rt_len to _ang_checked_length(value, label)
        if ang_rt_len > ANG_MAX_INPUT_CHARS then
            _ang_fail(label + " must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
        end
        _ang_validate_utf8(value)
        give back value
    end

    to _ang_size(value, label)
        if not _ang_is_whole_number(value) then
            _ang_fail(label + " must be a whole number")
        end
        if value < 1 then
            _ang_fail(label + " must be at least 1")
        end
        if value > ANG_MAX_N then
            _ang_fail(label + " must be at most " + to_text(ANG_MAX_N))
        end
        give back math.floor(value)
    end

    to _ang_check_options(options)
        if options is nothing then
            give back nothing
        end
        if is_text(options) then
            if _ang_checked_length(options, "options") > ANG_MAX_OPTION_CHARS then
                _ang_fail("options text must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
            end
            _ang_validate_utf8(options)
            give back nothing
        end
        if is_record(options) then
            give back nothing
        end
        _ang_fail("options must be text, a record, or nothing")
        give back nothing
    end

    to _ang_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _ang_bool_option(options, names, label, fallback)
        set ang_bo_seen to nothing
        if is_record(options) then
            for each ang_bo_name in names
                if ang_bo_name is in keys(options) then
                    set ang_bo_value to collections.field(options, ang_bo_name)
                    if ang_bo_value is not yes and ang_bo_value is not no then
                        _ang_fail(label + " must be yes or no")
                    end
                    if ang_bo_seen is not nothing and ang_bo_seen is not ang_bo_value then
                        _ang_fail(label + " options conflict")
                    end
                    set ang_bo_seen to ang_bo_value
                end
            end
        end
        if ang_bo_seen is nothing then
            give back fallback
        end
        give back ang_bo_seen
    end

    to _ang_lower(options)
        give back _ang_bool_option(options, ["lowercase", "lower"], "lowercase", no)
    end

    to _ang_separator(options)
        set ang_sep_value to " "
        set ang_sep_has_separator to no
        set ang_sep_has_joiner to no
        set ang_sep_separator to nothing
        set ang_sep_joiner to nothing
        if is_record(options) then
            set ang_sep_option_keys to keys(options)
            if "separator" is in ang_sep_option_keys then
                set ang_sep_has_separator to yes
                set ang_sep_separator to collections.field(options, "separator")
            end
            if "joiner" is in ang_sep_option_keys then
                set ang_sep_has_joiner to yes
                set ang_sep_joiner to collections.field(options, "joiner")
            end
        end
        if ang_sep_has_separator then
            set ang_sep_value to ang_sep_separator
        else if ang_sep_has_joiner then
            set ang_sep_value to ang_sep_joiner
        end
        if not is_text(ang_sep_value) then
            _ang_fail("separator must be text")
        end
        if ang_sep_has_joiner and not is_text(ang_sep_joiner) then
            _ang_fail("separator must be text")
        end
        if ang_sep_has_separator then
            if _ang_checked_length(ang_sep_separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
            _ang_validate_utf8(ang_sep_separator)
        end
        if ang_sep_has_joiner then
            if _ang_checked_length(ang_sep_joiner, "separator") > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
            _ang_validate_utf8(ang_sep_joiner)
        end
        if ang_sep_has_separator and ang_sep_has_joiner then
            if ang_sep_separator is not ang_sep_joiner then
                _ang_fail("separator options conflict")
            end
        end
        _ang_validate_utf8(ang_sep_value)
        if _ang_checked_length(ang_sep_value, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        give back ang_sep_value
    end

    to _ang_is_unsafe_codepoint(cp)
        if cp < 32 then
            give back yes
        end
        if cp >= 127 and cp <= 159 then
            give back yes
        end
        if cp is 1564 then
            give back yes
        end
        if cp >= 8203 and cp <= 8207 then
            give back yes
        end
        if cp >= 8232 and cp <= 8238 then
            give back yes
        end
        if cp >= 8288 and cp <= 8303 then
            give back yes
        end
        if cp is 65279 then
            give back yes
        end
        if cp >= 65529 and cp <= 65531 then
            give back yes
        end
        if cp >= 917505 and cp <= 917631 then
            give back yes
        end
        give back no
    end

    to _ang_safe_error_text(value)
        set ang_se_parts to []
        set ang_se_length to _ang_checked_length(value, "text")
        set ang_se_index to 0
        while ang_se_index < ang_se_length
            set ang_se_char to text.slice(value, ang_se_index, 1)
            set ang_se_cp to _ang_codepoint(ang_se_char)
            if _ang_is_unsafe_codepoint(ang_se_cp) then
                append("ang_se_parts", "\\u" + _ang_hex_text(ang_se_char))
            else
                append("ang_se_parts", ang_se_char)
            end
            set ang_se_index to ang_se_index + 1
        end
        give back join(ang_se_parts, "")
    end

    to _ang_mode_text(value)
        if not is_text(value) then
            _ang_fail("mode must be text")
        end
        if _ang_checked_length(value, "mode") > ANG_MAX_OPTION_CHARS then
            _ang_fail("mode must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_utf8(value)
        set ang_mt_value to lowercase(text.trim(value))
        if _ang_checked_length(ang_mt_value, "mode") > ANG_MAX_OPTION_CHARS then
            _ang_fail("mode must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_utf8(ang_mt_value)
        if ang_mt_value is "char" or ang_mt_value is "chars" or ang_mt_value is "character" or ang_mt_value is "characters" then
            give back "char"
        end
        if ang_mt_value is "word" or ang_mt_value is "words" or ang_mt_value is "token" or ang_mt_value is "tokens" then
            give back "word"
        end
        if ang_mt_value is "auto" or ang_mt_value is "" then
            give back "auto"
        end
        _ang_fail("unknown ngram mode: " + _ang_safe_error_text(ang_mt_value))
        give back "auto"
    end

    to _ang_mode(options)
        if options is nothing then
            give back "auto"
        end
        if is_text(options) then
            give back _ang_mode_text(options)
        end
        if not is_record(options) then
            _ang_fail("options must be text, a record, or nothing")
        end
        set ang_m_option_keys to keys(options)
        set ang_m_has_mode to "mode" is in ang_m_option_keys
        set ang_m_has_by to "by" is in ang_m_option_keys
        if not ang_m_has_mode and not ang_m_has_by then
            give back "auto"
        end
        set ang_m_mode_value to nothing
        set ang_m_by_value to nothing
        if ang_m_has_mode then
            set ang_m_mode_value to _ang_mode_text(collections.field(options, "mode"))
        end
        if ang_m_has_by then
            set ang_m_by_value to _ang_mode_text(collections.field(options, "by"))
        end
        if ang_m_has_mode and ang_m_has_by then
            if ang_m_mode_value is not ang_m_by_value then
                _ang_fail("mode options conflict")
            end
        end
        if ang_m_has_mode then
            give back ang_m_mode_value
        end
        give back ang_m_by_value
    end

    to _ang_check_function_mode(options, expected, label)
        set ang_cfm_mode to _ang_mode(options)
        if ang_cfm_mode is not "auto" and ang_cfm_mode is not expected then
            _ang_fail(label + " supports only " + expected + " mode")
        end
        give back nothing
    end

    to _ang_checked_whole_count(value, label)
        if not _ang_is_whole_number(value) then
            _ang_fail(label + " must be a whole number")
        end
        if value < 0 then
            _ang_fail(label + " must not be negative")
        end
        give back math.floor(value)
    end

    to _ang_check_gram_budget(windows, label)
        set ang_cgb_windows to _ang_checked_whole_count(windows, label + " windows")
        if ang_cgb_windows > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail(label + " would produce too many n-grams")
        end
        give back ang_cgb_windows
    end

    to _ang_check_char_budget(windows, scalar_count, size, label)
        set ang_ccb_windows to _ang_check_gram_budget(windows, label)
        if ang_ccb_windows > 0 and scalar_count > 0 then
            if size > math.floor(ANG_MAX_OUTPUT_CHARS / scalar_count) then
                _ang_fail(label + " output is too large")
            end
        end
        give back ang_ccb_windows
    end

    to _ang_check_sep_budget(size, sep_length, label)
        if size > 1 and sep_length > 0 then
            if size - 1 > math.floor(ANG_MAX_OUTPUT_CHARS / sep_length) then
                _ang_fail(label + " output is too large")
            end
        end
        give back nothing
    end

    to _ang_token_text(value, label)
        if not is_text(value) then
            _ang_fail(label + " must be text")
        end
        set ang_tt_length to _ang_checked_length(value, label)
        if ang_tt_length is 0 then
            _ang_fail(label + " must not be empty")
        end
        if ang_tt_length > ANG_MAX_INPUT_CHARS then
            _ang_fail(label + " is too long")
        end
        _ang_validate_utf8(value)
        give back value
    end

    to _ang_token_list(value, label)
        set ang_tl_items to []
        if is_text(value) then
            _ang_require_text(value, label)
            set ang_tl_items to to_list(value)
        else if is_list(value) then
            set ang_tl_count to _ang_checked_length(value, label)
            if ang_tl_count > ANG_MAX_TOKENS then
                _ang_fail(label + " must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
            end
        else
            _ang_fail(label + " must be text or a list of tokens")
        end
        set ang_tl_out to []
        set ang_tl_total_chars to 0
        if is_list(value) then
            for each ang_tl_item in value
                set ang_tl_token to _ang_token_text(ang_tl_item, "tokens")
                set ang_tl_total_chars to ang_tl_total_chars + _ang_checked_length(ang_tl_token, "token")
                if ang_tl_total_chars > ANG_MAX_INPUT_CHARS then
                    _ang_fail(label + " contains too many token characters")
                end
                append("ang_tl_out", ang_tl_token)
            end
        else
            if length(ang_tl_items) > ANG_MAX_TOKENS then
                _ang_fail(label + " must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
            end
            for each ang_tl_item in ang_tl_items
                set ang_tl_token to _ang_token_text(ang_tl_item, "tokens")
                set ang_tl_total_chars to ang_tl_total_chars + _ang_checked_length(ang_tl_token, "token")
                append("ang_tl_out", ang_tl_token)
            end
        end
        give back ang_tl_out
    end

    to _ang_lower_tokens(tokens)
        set ang_lt_out to []
        set ang_lt_total to 0
        for each ang_lt_item in tokens
            set ang_lt_lowered to lowercase(ang_lt_item)
            _ang_validate_utf8(ang_lt_lowered)
            set ang_lt_len to _ang_checked_length(ang_lt_lowered, "token")
            if ang_lt_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("token is too long")
            end
            set ang_lt_total to ang_lt_total + ang_lt_len
            if ang_lt_total > ANG_MAX_INPUT_CHARS then
                _ang_fail("tokens contain too many characters")
            end
            append("ang_lt_out", ang_lt_lowered)
        end
        give back ang_lt_out
    end

    to _ang_token_total_chars(tokens)
        set ang_ttc_total to 0
        for each ang_ttc_item in tokens
            set ang_ttc_total to ang_ttc_total + _ang_checked_length(ang_ttc_item, "token")
        end
        give back ang_ttc_total
    end

    to _ang_token_output_chars(tokens, size, sep_length)
        set ang_toc_total to length(tokens)
        set ang_toc_windows to ang_toc_total - size + 1
        set ang_toc_chars to ang_toc_windows * (size - 1) * sep_length
        set ang_toc_i to 0
        while ang_toc_i < ang_toc_total
            set ang_toc_start to ang_toc_i - size + 1
            if ang_toc_start < 0 then
                set ang_toc_start to 0
            end
            set ang_toc_end to ang_toc_i
            set ang_toc_max_start to ang_toc_total - size
            if ang_toc_end > ang_toc_max_start then
                set ang_toc_end to ang_toc_max_start
            end
            if ang_toc_end >= ang_toc_start then
                set ang_toc_coverage to ang_toc_end - ang_toc_start + 1
                set ang_toc_chars to ang_toc_chars + _ang_checked_length(tokens[ang_toc_i], "token") * ang_toc_coverage
            end
            set ang_toc_i to ang_toc_i + 1
        end
        give back ang_toc_chars
    end

    to _ang_check_token_budget(tokens, size, sep_length, label)
        set ang_ctb_total to _ang_checked_length(tokens, label + " tokens")
        if size > ang_ctb_total then
            give back 0
        end
        set ang_ctb_windows to _ang_check_gram_budget(ang_ctb_total - size + 1, label)
        _ang_check_sep_budget(size, sep_length, label)
        set ang_ctb_chars to _ang_token_output_chars(tokens, size, sep_length)
        if ang_ctb_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(label + " output is too large")
        end
        give back ang_ctb_windows
    end

    to _ang_token_ngrams(tokens, size, joiner)
        set ang_tn_out to []
        set ang_tn_total to _ang_checked_length(tokens, "tokens")
        if size > ang_tn_total then
            give back ang_tn_out
        end
        set ang_tn_joiner_len to _ang_checked_length(joiner, "separator")
        _ang_check_token_budget(tokens, size, ang_tn_joiner_len, "word_ngrams")
        set ang_tn_index to 0
        while ang_tn_index + size <= ang_tn_total
            set ang_tn_parts to []
            set ang_tn_offset to 0
            while ang_tn_offset < size
                append("ang_tn_parts", tokens[ang_tn_index + ang_tn_offset])
                set ang_tn_offset to ang_tn_offset + 1
            end
            append("ang_tn_out", join(ang_tn_parts, joiner))
            set ang_tn_index to ang_tn_index + 1
        end
        give back ang_tn_out
    end

    to _ang_codepoint(char)
        set ang_cp_bytes to nothing
        try
            set ang_cp_bytes to bytes.from_text(char)
        catch problem
            _ang_fail("text contains an invalid scalar value")
        end
        if not is_list(ang_cp_bytes) then
            _ang_fail("text contains an invalid scalar value")
        end
        set ang_cp_len to _ang_checked_length(ang_cp_bytes, "character bytes")
        if ang_cp_len < 1 or ang_cp_len > 4 then
            _ang_fail("text contains an invalid scalar value")
        end
        set ang_cp_check to 0
        while ang_cp_check < ang_cp_len
            set ang_cp_byte to ang_cp_bytes[ang_cp_check]
            if not _ang_is_whole_number(ang_cp_byte) or ang_cp_byte < 0 or ang_cp_byte > 255 then
                _ang_fail("text contains an invalid scalar value")
            end
            set ang_cp_check to ang_cp_check + 1
        end
        set ang_cp_b0 to ang_cp_bytes[0]
        if ang_cp_len is 1 then
            give back ang_cp_b0
        end
        if ang_cp_len is 2 then
            give back (ang_cp_b0 - 192) * 64 + (ang_cp_bytes[1] - 128)
        end
        if ang_cp_len is 3 then
            give back (ang_cp_b0 - 224) * 4096 + (ang_cp_bytes[1] - 128) * 64 + (ang_cp_bytes[2] - 128)
        end
        give back (ang_cp_b0 - 240) * 262144 + (ang_cp_bytes[1] - 128) * 4096 + (ang_cp_bytes[2] - 128) * 64 + (ang_cp_bytes[3] - 128)
    end

    to _ang_is_regional_indicator(cp)
        give back cp >= 127462 and cp <= 127487
    end

    to _ang_is_extend_codepoint(cp)
        if cp < 768 then
            give back no
        end
        if cp > 917999 then
            give back no
        end
        if cp >= 768 and cp <= 879 then
            give back yes
        end
        if cp >= 1155 and cp <= 1161 then
            give back yes
        end
        if cp >= 1425 and cp <= 1469 then
            give back yes
        end
        if cp >= 1552 and cp <= 1562 then
            give back yes
        end
        if cp >= 1611 and cp <= 1631 then
            give back yes
        end
        if cp >= 1750 and cp <= 1764 then
            give back yes
        end
        if cp >= 1809 and cp <= 1809 then
            give back yes
        end
        if cp >= 1840 and cp <= 1866 then
            give back yes
        end
        if cp >= 2250 and cp <= 2307 then
            give back yes
        end
        if cp >= 2362 and cp <= 2364 then
            give back yes
        end
        if cp >= 2366 and cp <= 2383 then
            give back yes
        end
        if cp >= 2402 and cp <= 2403 then
            give back yes
        end
        if cp >= 2433 and cp <= 2435 then
            give back yes
        end
        if cp >= 2492 and cp <= 2500 then
            give back yes
        end
        if cp >= 2503 and cp <= 2504 then
            give back yes
        end
        if cp >= 2507 and cp <= 2509 then
            give back yes
        end
        if cp >= 2519 and cp <= 2519 then
            give back yes
        end
        if cp >= 2530 and cp <= 2531 then
            give back yes
        end
        if cp >= 2558 and cp <= 2558 then
            give back yes
        end
        if cp >= 2561 and cp <= 2563 then
            give back yes
        end
        if cp >= 2620 and cp <= 2620 then
            give back yes
        end
        if cp >= 2622 and cp <= 2626 then
            give back yes
        end
        if cp >= 2631 and cp <= 2637 then
            give back yes
        end
        if cp >= 2641 and cp <= 2641 then
            give back yes
        end
        if cp >= 2672 and cp <= 2673 then
            give back yes
        end
        if cp >= 2689 and cp <= 2691 then
            give back yes
        end
        if cp >= 2748 and cp <= 2765 then
            give back yes
        end
        if cp >= 2786 and cp <= 2787 then
            give back yes
        end
        if cp >= 2810 and cp <= 2815 then
            give back yes
        end
        if cp >= 2876 and cp <= 2884 then
            give back yes
        end
        if cp >= 2887 and cp <= 2888 then
            give back yes
        end
        if cp >= 2891 and cp <= 2893 then
            give back yes
        end
        if cp >= 2899 and cp <= 2903 then
            give back yes
        end
        if cp >= 2914 and cp <= 2915 then
            give back yes
        end
        if cp >= 2946 and cp <= 2946 then
            give back yes
        end
        if cp >= 3006 and cp <= 3021 then
            give back yes
        end
        if cp >= 3031 and cp <= 3031 then
            give back yes
        end
        if cp >= 3072 and cp <= 3076 then
            give back yes
        end
        if cp >= 3132 and cp <= 3140 then
            give back yes
        end
        if cp >= 3142 and cp <= 3149 then
            give back yes
        end
        if cp >= 3157 and cp <= 3158 then
            give back yes
        end
        if cp >= 3170 and cp <= 3171 then
            give back yes
        end
        if cp >= 3201 and cp <= 3203 then
            give back yes
        end
        if cp >= 3260 and cp <= 3268 then
            give back yes
        end
        if cp >= 3270 and cp <= 3277 then
            give back yes
        end
        if cp >= 3285 and cp <= 3286 then
            give back yes
        end
        if cp >= 3298 and cp <= 3299 then
            give back yes
        end
        if cp >= 3328 and cp <= 3331 then
            give back yes
        end
        if cp >= 3387 and cp <= 3388 then
            give back yes
        end
        if cp >= 3390 and cp <= 3405 then
            give back yes
        end
        if cp >= 3415 and cp <= 3415 then
            give back yes
        end
        if cp >= 3426 and cp <= 3427 then
            give back yes
        end
        if cp >= 3457 and cp <= 3459 then
            give back yes
        end
        if cp >= 3530 and cp <= 3542 then
            give back yes
        end
        if cp >= 3544 and cp <= 3551 then
            give back yes
        end
        if cp >= 3570 and cp <= 3571 then
            give back yes
        end
        if cp >= 3633 and cp <= 3642 then
            give back yes
        end
        if cp >= 3655 and cp <= 3662 then
            give back yes
        end
        if cp >= 3761 and cp <= 3761 then
            give back yes
        end
        if cp >= 3764 and cp <= 3772 then
            give back yes
        end
        if cp >= 3784 and cp <= 3790 then
            give back yes
        end
        if cp >= 3864 and cp <= 3865 then
            give back yes
        end
        if cp >= 3893 and cp <= 3897 then
            give back yes
        end
        if cp >= 3902 and cp <= 3903 then
            give back yes
        end
        if cp >= 3953 and cp <= 3972 then
            give back yes
        end
        if cp >= 3974 and cp <= 3975 then
            give back yes
        end
        if cp >= 3981 and cp <= 4028 then
            give back yes
        end
        if cp >= 4139 and cp <= 4158 then
            give back yes
        end
        if cp >= 4182 and cp <= 4185 then
            give back yes
        end
        if cp >= 4190 and cp <= 4196 then
            give back yes
        end
        if cp >= 4199 and cp <= 4205 then
            give back yes
        end
        if cp >= 4209 and cp <= 4212 then
            give back yes
        end
        if cp >= 4226 and cp <= 4237 then
            give back yes
        end
        if cp >= 4250 and cp <= 4253 then
            give back yes
        end
        if cp >= 4957 and cp <= 4959 then
            give back yes
        end
        if cp >= 5906 and cp <= 5909 then
            give back yes
        end
        if cp >= 5938 and cp <= 5940 then
            give back yes
        end
        if cp >= 5970 and cp <= 5971 then
            give back yes
        end
        if cp >= 6002 and cp <= 6003 then
            give back yes
        end
        if cp >= 6068 and cp <= 6099 then
            give back yes
        end
        if cp >= 6109 and cp <= 6109 then
            give back yes
        end
        if cp >= 6155 and cp <= 6159 then
            give back yes
        end
        if cp >= 6277 and cp <= 6278 then
            give back yes
        end
        if cp >= 6313 and cp <= 6313 then
            give back yes
        end
        if cp >= 6432 and cp <= 6443 then
            give back yes
        end
        if cp >= 6448 and cp <= 6459 then
            give back yes
        end
        if cp >= 6679 and cp <= 6683 then
            give back yes
        end
        if cp >= 6741 and cp <= 6750 then
            give back yes
        end
        if cp >= 6752 and cp <= 6780 then
            give back yes
        end
        if cp >= 6783 and cp <= 6783 then
            give back yes
        end
        if cp >= 6832 and cp <= 6896 then
            give back yes
        end
        if cp >= 6912 and cp <= 6916 then
            give back yes
        end
        if cp >= 6964 and cp <= 6980 then
            give back yes
        end
        if cp >= 7019 and cp <= 7027 then
            give back yes
        end
        if cp >= 7040 and cp <= 7042 then
            give back yes
        end
        if cp >= 7073 and cp <= 7085 then
            give back yes
        end
        if cp >= 7142 and cp <= 7155 then
            give back yes
        end
        if cp >= 7204 and cp <= 7223 then
            give back yes
        end
        if cp >= 7376 and cp <= 7378 then
            give back yes
        end
        if cp >= 7380 and cp <= 7400 then
            give back yes
        end
        if cp >= 7412 and cp <= 7417 then
            give back yes
        end
        if cp >= 7616 and cp <= 7679 then
            give back yes
        end
        if cp >= 8203 and cp <= 8207 then
            give back yes
        end
        if cp >= 8232 and cp <= 8238 then
            give back yes
        end
        if cp >= 8288 and cp <= 8303 then
            give back yes
        end
        if cp >= 8400 and cp <= 8432 then
            give back yes
        end
        if cp >= 11503 and cp <= 11505 then
            give back yes
        end
        if cp >= 11647 and cp <= 11647 then
            give back yes
        end
        if cp >= 11744 and cp <= 11775 then
            give back yes
        end
        if cp >= 12330 and cp <= 12335 then
            give back yes
        end
        if cp >= 12441 and cp <= 12442 then
            give back yes
        end
        if cp >= 42607 and cp <= 42621 then
            give back yes
        end
        if cp >= 42654 and cp <= 42655 then
            give back yes
        end
        if cp >= 42736 and cp <= 42737 then
            give back yes
        end
        if cp >= 43010 and cp <= 43014 then
            give back yes
        end
        if cp >= 43019 and cp <= 43019 then
            give back yes
        end
        if cp >= 43043 and cp <= 43047 then
            give back yes
        end
        if cp >= 43136 and cp <= 43137 then
            give back yes
        end
        if cp >= 43188 and cp <= 43205 then
            give back yes
        end
        if cp >= 43232 and cp <= 43249 then
            give back yes
        end
        if cp >= 43263 and cp <= 43263 then
            give back yes
        end
        if cp >= 43302 and cp <= 43309 then
            give back yes
        end
        if cp >= 43335 and cp <= 43347 then
            give back yes
        end
        if cp >= 43392 and cp <= 43395 then
            give back yes
        end
        if cp >= 43443 and cp <= 43456 then
            give back yes
        end
        if cp >= 43493 and cp <= 43493 then
            give back yes
        end
        if cp >= 43561 and cp <= 43574 then
            give back yes
        end
        if cp >= 43587 and cp <= 43587 then
            give back yes
        end
        if cp >= 43596 and cp <= 43597 then
            give back yes
        end
        if cp >= 43643 and cp <= 43645 then
            give back yes
        end
        if cp >= 43696 and cp <= 43700 then
            give back yes
        end
        if cp >= 43703 and cp <= 43704 then
            give back yes
        end
        if cp >= 43710 and cp <= 43711 then
            give back yes
        end
        if cp >= 43713 and cp <= 43713 then
            give back yes
        end
        if cp >= 43755 and cp <= 43766 then
            give back yes
        end
        if cp >= 44003 and cp <= 44013 then
            give back yes
        end
        if cp >= 65024 and cp <= 65039 then
            give back yes
        end
        if cp >= 65056 and cp <= 65071 then
            give back yes
        end
        if cp >= 65440 and cp <= 65440 then
            give back yes
        end
        if cp >= 65520 and cp <= 65531 then
            give back yes
        end
        if cp >= 66045 and cp <= 66045 then
            give back yes
        end
        if cp >= 66272 and cp <= 66272 then
            give back yes
        end
        if cp >= 66422 and cp <= 66426 then
            give back yes
        end
        if cp >= 68097 and cp <= 68111 then
            give back yes
        end
        if cp >= 68152 and cp <= 68159 then
            give back yes
        end
        if cp >= 68325 and cp <= 68326 then
            give back yes
        end
        if cp >= 68900 and cp <= 68903 then
            give back yes
        end
        if cp >= 68969 and cp <= 68973 then
            give back yes
        end
        if cp >= 69291 and cp <= 69292 then
            give back yes
        end
        if cp >= 69323 and cp <= 69327 then
            give back yes
        end
        if cp >= 69360 and cp <= 69375 then
            give back yes
        end
        if cp >= 69446 and cp <= 69456 then
            give back yes
        end
        if cp >= 69506 and cp <= 69509 then
            give back yes
        end
        if cp >= 69632 and cp <= 69634 then
            give back yes
        end
        if cp >= 69688 and cp <= 69702 then
            give back yes
        end
        if cp >= 69744 and cp <= 69748 then
            give back yes
        end
        if cp >= 69759 and cp <= 69762 then
            give back yes
        end
        if cp >= 69808 and cp <= 69818 then
            give back yes
        end
        if cp >= 69821 and cp <= 69821 then
            give back yes
        end
        if cp >= 69826 and cp <= 69826 then
            give back yes
        end
        if cp >= 69837 and cp <= 69837 then
            give back yes
        end
        if cp >= 69888 and cp <= 69890 then
            give back yes
        end
        if cp >= 69927 and cp <= 69940 then
            give back yes
        end
        if cp >= 69957 and cp <= 69958 then
            give back yes
        end
        if cp >= 70003 and cp <= 70003 then
            give back yes
        end
        if cp >= 70016 and cp <= 70018 then
            give back yes
        end
        if cp >= 70067 and cp <= 70080 then
            give back yes
        end
        if cp >= 70089 and cp <= 70095 then
            give back yes
        end
        if cp >= 70188 and cp <= 70199 then
            give back yes
        end
        if cp >= 70206 and cp <= 70206 then
            give back yes
        end
        if cp >= 70209 and cp <= 70209 then
            give back yes
        end
        if cp >= 70367 and cp <= 70378 then
            give back yes
        end
        if cp >= 70400 and cp <= 70403 then
            give back yes
        end
        if cp >= 70459 and cp <= 70460 then
            give back yes
        end
        if cp >= 70462 and cp <= 70468 then
            give back yes
        end
        if cp >= 70471 and cp <= 70477 then
            give back yes
        end
        if cp >= 70487 and cp <= 70487 then
            give back yes
        end
        if cp >= 70498 and cp <= 70499 then
            give back yes
        end
        if cp >= 70502 and cp <= 70508 then
            give back yes
        end
        if cp >= 70512 and cp <= 70516 then
            give back yes
        end
        if cp >= 70584 and cp <= 70592 then
            give back yes
        end
        if cp >= 70594 and cp <= 70594 then
            give back yes
        end
        if cp >= 70597 and cp <= 70597 then
            give back yes
        end
        if cp >= 70599 and cp <= 70602 then
            give back yes
        end
        if cp >= 70604 and cp <= 70608 then
            give back yes
        end
        if cp >= 70610 and cp <= 70610 then
            give back yes
        end
        if cp >= 70625 and cp <= 70626 then
            give back yes
        end
        if cp >= 70709 and cp <= 70726 then
            give back yes
        end
        if cp >= 70750 and cp <= 70750 then
            give back yes
        end
        if cp >= 70832 and cp <= 70851 then
            give back yes
        end
        if cp >= 71087 and cp <= 71093 then
            give back yes
        end
        if cp >= 71096 and cp <= 71104 then
            give back yes
        end
        if cp >= 71132 and cp <= 71133 then
            give back yes
        end
        if cp >= 71216 and cp <= 71232 then
            give back yes
        end
        if cp >= 71339 and cp <= 71351 then
            give back yes
        end
        if cp >= 71453 and cp <= 71467 then
            give back yes
        end
        if cp >= 71724 and cp <= 71738 then
            give back yes
        end
        if cp >= 71984 and cp <= 71989 then
            give back yes
        end
        if cp >= 71991 and cp <= 71998 then
            give back yes
        end
        if cp >= 72000 and cp <= 72003 then
            give back yes
        end
        if cp >= 72145 and cp <= 72160 then
            give back yes
        end
        if cp >= 72164 and cp <= 72164 then
            give back yes
        end
        if cp >= 72193 and cp <= 72202 then
            give back yes
        end
        if cp >= 72243 and cp <= 72254 then
            give back yes
        end
        if cp >= 72263 and cp <= 72263 then
            give back yes
        end
        if cp >= 72273 and cp <= 72283 then
            give back yes
        end
        if cp >= 72330 and cp <= 72345 then
            give back yes
        end
        if cp >= 72544 and cp <= 72551 then
            give back yes
        end
        if cp >= 72751 and cp <= 72767 then
            give back yes
        end
        if cp >= 72850 and cp <= 72886 then
            give back yes
        end
        if cp >= 73009 and cp <= 73031 then
            give back yes
        end
        if cp >= 73098 and cp <= 73111 then
            give back yes
        end
        if cp >= 73200 and cp <= 73200 then
            give back yes
        end
        if cp >= 73459 and cp <= 73462 then
            give back yes
        end
        if cp >= 73472 and cp <= 73475 then
            give back yes
        end
        if cp >= 73524 and cp <= 73538 then
            give back yes
        end
        if cp >= 73562 and cp <= 73562 then
            give back yes
        end
        if cp >= 78896 and cp <= 78933 then
            give back yes
        end
        if cp >= 90398 and cp <= 90415 then
            give back yes
        end
        if cp >= 92912 and cp <= 92982 then
            give back yes
        end
        if cp >= 94031 and cp <= 94098 then
            give back yes
        end
        if cp >= 94180 and cp <= 94193 then
            give back yes
        end
        if cp >= 113821 and cp <= 113827 then
            give back yes
        end
        if cp >= 118528 and cp <= 118598 then
            give back yes
        end
        if cp >= 119079 and cp <= 119170 then
            give back yes
        end
        if cp >= 119173 and cp <= 119179 then
            give back yes
        end
        if cp >= 119210 and cp <= 119213 then
            give back yes
        end
        if cp >= 119362 and cp <= 119364 then
            give back yes
        end
        if cp >= 119376 and cp <= 119425 then
            give back yes
        end
        if cp >= 119424 and cp <= 119425 then
            give back yes
        end
        if cp >= 121344 and cp <= 121519 then
            give back yes
        end
        if cp >= 122880 and cp <= 122922 then
            give back yes
        end
        if cp >= 123023 and cp <= 123190 then
            give back yes
        end
        if cp >= 123566 and cp <= 123631 then
            give back yes
        end
        if cp >= 124140 and cp <= 124143 then
            give back yes
        end
        if cp >= 124398 and cp <= 124399 then
            give back yes
        end
        if cp >= 124643 and cp <= 124646 then
            give back yes
        end
        if cp >= 124654 and cp <= 124661 then
            give back yes
        end
        if cp >= 125136 and cp <= 125142 then
            give back yes
        end
        if cp >= 125252 and cp <= 125258 then
            give back yes
        end
        if cp >= 917504 and cp <= 917631 then
            give back yes
        end
        if cp >= 917760 and cp <= 917999 then
            give back yes
        end
        if cp >= 127995 and cp <= 127999 then
            give back yes
        end
        if cp >= 65024 and cp <= 65039 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_l(cp)
        if cp >= 4352 and cp <= 4447 then
            give back yes
        end
        if cp >= 43360 and cp <= 43388 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_v(cp)
        if cp >= 4448 and cp <= 4519 then
            give back yes
        end
        if cp >= 55216 and cp <= 55238 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_t(cp)
        if cp >= 4520 and cp <= 4607 then
            give back yes
        end
        if cp >= 55243 and cp <= 55291 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_lv(cp)
        give back cp >= 44032 and cp <= 55203 and (cp - 44032) % 28 is 0
    end

    to _ang_is_hangul_lvt(cp)
        give back cp >= 44032 and cp <= 55203 and (cp - 44032) % 28 is not 0
    end

    to _ang_should_attach_hangul(prev_cp, cp)
        if _ang_is_hangul_l(prev_cp) then
            if _ang_is_hangul_l(cp) or _ang_is_hangul_v(cp) or _ang_is_hangul_lv(cp) or _ang_is_hangul_lvt(cp) then
                give back yes
            end
        end
        if _ang_is_hangul_lv(prev_cp) or _ang_is_hangul_v(prev_cp) then
            if _ang_is_hangul_v(cp) or _ang_is_hangul_t(cp) then
                give back yes
            end
        end
        if _ang_is_hangul_lvt(prev_cp) or _ang_is_hangul_t(prev_cp) then
            if _ang_is_hangul_t(cp) then
                give back yes
            end
        end
        give back no
    end

    to _ang_is_control_codepoint(cp)
        if cp < 32 then
            give back yes
        end
        if cp >= 127 and cp <= 159 then
            give back yes
        end
        if cp is 8232 or cp is 8233 then
            give back yes
        end
        give back no
    end

    to _ang_is_extended_pictographic(cp)
        if cp is 169 or cp is 174 then
            give back yes
        end
        if cp is 8252 or cp is 8265 then
            give back yes
        end
        if cp is 8482 or cp is 8505 then
            give back yes
        end
        if cp >= 8596 and cp <= 8601 then
            give back yes
        end
        if cp >= 8617 and cp <= 8618 then
            give back yes
        end
        if cp >= 8986 and cp <= 8987 then
            give back yes
        end
        if cp is 9000 then
            give back yes
        end
        if cp is 9167 then
            give back yes
        end
        if cp >= 9193 and cp <= 9203 then
            give back yes
        end
        if cp >= 9208 and cp <= 9210 then
            give back yes
        end
        if cp is 9410 then
            give back yes
        end
        if cp >= 9654 and cp <= 9655 then
            give back yes
        end
        if cp is 9664 then
            give back yes
        end
        if cp >= 9723 and cp <= 9726 then
            give back yes
        end
        if cp >= 9728 and cp <= 10175 then
            give back yes
        end
        if cp >= 10548 and cp <= 10549 then
            give back yes
        end
        if cp >= 11013 and cp <= 11015 then
            give back yes
        end
        if cp >= 11035 and cp <= 11036 then
            give back yes
        end
        if cp is 11088 or cp is 11093 then
            give back yes
        end
        if cp is 12336 or cp is 12349 then
            give back yes
        end
        if cp >= 12951 and cp <= 12953 then
            give back yes
        end
        if cp >= 126976 and cp <= 131071 then
            give back yes
        end
        give back no
    end

    to _ang_is_prepend_codepoint(cp)
        if cp >= 1536 and cp <= 1541 then
            give back yes
        end
        if cp is 1757 then
            give back yes
        end
        if cp is 1807 then
            give back yes
        end
        if cp >= 2192 and cp <= 2193 then
            give back yes
        end
        if cp is 2274 then
            give back yes
        end
        if cp is 3406 then
            give back yes
        end
        if cp is 69821 or cp is 69837 then
            give back yes
        end
        if cp >= 70082 and cp <= 70083 then
            give back yes
        end
        if cp is 71999 or cp is 72001 then
            give back yes
        end
        if cp is 72250 then
            give back yes
        end
        if cp >= 72324 and cp <= 72329 then
            give back yes
        end
        if cp is 73030 then
            give back yes
        end
        if cp is 73474 then
            give back yes
        end
        give back no
    end

    to _ang_is_incb_linker(cp)
        if cp is 2381 or cp is 2509 or cp is 2637 or cp is 2765 then
            give back yes
        end
        if cp is 2893 or cp is 3021 or cp is 3149 or cp is 3277 then
            give back yes
        end
        if cp is 3405 or cp is 3530 then
            give back yes
        end
        give back no
    end

    to _ang_is_incb_consonant(cp)
        if cp < 2304 or cp > 3455 then
            give back no
        end
        set ang_iic_block to math.floor((cp - 2304) / 128)
        set ang_iic_off to cp - 2304 - ang_iic_block * 128
        if ang_iic_off >= 21 and ang_iic_off <= 57 then
            give back yes
        end
        if ang_iic_block is 0 then
            if ang_iic_off >= 88 and ang_iic_off <= 95 then
                give back yes
            end
            if ang_iic_off >= 120 and ang_iic_off <= 127 then
                give back yes
            end
        end
        if ang_iic_block is 1 then
            if ang_iic_off >= 92 and ang_iic_off <= 95 then
                give back yes
            end
            if ang_iic_off >= 112 and ang_iic_off <= 113 then
                give back yes
            end
        end
        if ang_iic_block is 2 then
            if ang_iic_off >= 89 and ang_iic_off <= 94 then
                give back yes
            end
        end
        if ang_iic_block is 4 then
            if ang_iic_off >= 92 and ang_iic_off <= 93 then
                give back yes
            end
            if ang_iic_off is 95 or ang_iic_off is 113 then
                give back yes
            end
        end
        give back no
    end

    to _ang_is_incb_extend_codepoint(cp)
        if cp is 8204 or cp is 8205 then
            give back yes
        end
        if cp < 2304 or cp > 3455 then
            give back no
        end
        if _ang_is_incb_linker(cp) then
            give back no
        end
        give back _ang_is_extend_codepoint(cp)
    end

    to _ang_graphemes(value)
        set ang_gr_out to []
        set ang_gr_length to _ang_checked_length(value, "text")
        if ang_gr_length is 0 then
            give back ang_gr_out
        end
        set ang_gr_raw to regex.split(value, "")
        // Fast path for ASCII: no combining marks, joiners, or regional
        // indicators can merge clusters; only CRLF pairs stay together.
        if not regex.is_match(value, "[^\\x00-\\x7F]") then
            set ang_gra_current to ""
            set ang_gra_index to 0
            set ang_gra_count to length(ang_gr_raw)
            while ang_gra_index < ang_gra_count
                set ang_gra_char to ang_gr_raw[ang_gra_index]
                if ang_gra_char is not "" then
                    if ang_gra_current is "" then
                        set ang_gra_current to ang_gra_char
                    else if ang_gra_current is "\r" and ang_gra_char is "\n" then
                        set ang_gra_current to ang_gra_current + ang_gra_char
                        append("ang_gr_out", ang_gra_current)
                        set ang_gra_current to ""
                    else
                        append("ang_gr_out", ang_gra_current)
                        set ang_gra_current to ang_gra_char
                    end
                end
                set ang_gra_index to ang_gra_index + 1
            end
            if ang_gra_current is not "" then
                append("ang_gr_out", ang_gra_current)
            end
            give back ang_gr_out
        end
        set ang_gr_parts to []
        set ang_gr_has_current to no
        set ang_gr_prev_cp to -1
        set ang_gr_join_next to no
        set ang_gr_extpict to no
        set ang_gr_incb_cons to no
        set ang_gr_incb_linker to no
        set ang_gr_ri_count to 0
        set ang_gr_index to 0
        set ang_gr_count to length(ang_gr_raw)
        while ang_gr_index < ang_gr_count
            set ang_gr_char to ang_gr_raw[ang_gr_index]
            if ang_gr_char is not "" then
                set ang_gr_cp to _ang_codepoint(ang_gr_char)
                if not ang_gr_has_current then
                    set ang_gr_parts to [ang_gr_char]
                    set ang_gr_has_current to yes
                    if _ang_is_regional_indicator(ang_gr_cp) then
                        set ang_gr_ri_count to 1
                    else
                        set ang_gr_ri_count to 0
                    end
                    set ang_gr_prev_cp to ang_gr_cp
                    set ang_gr_join_next to no
                    set ang_gr_extpict to _ang_is_extended_pictographic(ang_gr_cp)
                    set ang_gr_incb_cons to _ang_is_incb_consonant(ang_gr_cp)
                    set ang_gr_incb_linker to no
                else
                    set ang_gr_attach to no
                    if ang_gr_join_next and _ang_is_extended_pictographic(ang_gr_cp) then
                        set ang_gr_attach to yes
                    else if ang_gr_prev_cp is 13 and ang_gr_cp is 10 then
                        set ang_gr_attach to yes
                    else if _ang_is_control_codepoint(ang_gr_prev_cp) then
                        set ang_gr_attach to no
                    else if _ang_is_control_codepoint(ang_gr_cp) then
                        set ang_gr_attach to no
                    else if _ang_is_extend_codepoint(ang_gr_cp) then
                        set ang_gr_attach to yes
                    else if _ang_is_prepend_codepoint(ang_gr_prev_cp) then
                        set ang_gr_attach to yes
                    else if _ang_is_incb_consonant(ang_gr_cp) and ang_gr_incb_cons and ang_gr_incb_linker then
                        set ang_gr_attach to yes
                    else if _ang_should_attach_hangul(ang_gr_prev_cp, ang_gr_cp) then
                        set ang_gr_attach to yes
                    else if _ang_is_regional_indicator(ang_gr_cp) and _ang_is_regional_indicator(ang_gr_prev_cp) and ang_gr_ri_count % 2 is 1 then
                        set ang_gr_attach to yes
                    end
                    if ang_gr_attach then
                        append("ang_gr_parts", ang_gr_char)
                        if _ang_is_regional_indicator(ang_gr_cp) then
                            set ang_gr_ri_count to ang_gr_ri_count + 1
                        else if not _ang_is_extend_codepoint(ang_gr_cp) and ang_gr_cp is not 8205 then
                            set ang_gr_ri_count to 0
                        end
                        if ang_gr_cp is 8205 then
                            set ang_gr_join_next to ang_gr_extpict
                            set ang_gr_extpict to no
                        else if _ang_is_extended_pictographic(ang_gr_cp) then
                            set ang_gr_extpict to yes
                            set ang_gr_join_next to no
                        else if _ang_is_extend_codepoint(ang_gr_cp) then
                            set ang_gr_join_next to no
                        else
                            set ang_gr_extpict to no
                            set ang_gr_join_next to no
                        end
                        if _ang_is_incb_consonant(ang_gr_cp) then
                            set ang_gr_incb_cons to yes
                            set ang_gr_incb_linker to no
                        else if _ang_is_incb_linker(ang_gr_cp) then
                            if ang_gr_incb_cons then
                                set ang_gr_incb_linker to yes
                            end
                        else if _ang_is_incb_extend_codepoint(ang_gr_cp) then
                            // preserve Indic conjunct state across extenders
                        else
                            set ang_gr_incb_cons to no
                            set ang_gr_incb_linker to no
                        end
                    else
                        append("ang_gr_out", join(ang_gr_parts, ""))
                        set ang_gr_parts to [ang_gr_char]
                        if _ang_is_regional_indicator(ang_gr_cp) then
                            set ang_gr_ri_count to 1
                        else
                            set ang_gr_ri_count to 0
                        end
                        set ang_gr_join_next to no
                        set ang_gr_extpict to _ang_is_extended_pictographic(ang_gr_cp)
                        set ang_gr_incb_cons to _ang_is_incb_consonant(ang_gr_cp)
                        set ang_gr_incb_linker to no
                    end
                    set ang_gr_prev_cp to ang_gr_cp
                end
            end
            set ang_gr_index to ang_gr_index + 1
        end
        if ang_gr_has_current then
            append("ang_gr_out", join(ang_gr_parts, ""))
        end
        give back ang_gr_out
    end

    to _ang_char_ngrams(text_value, size, options)
        set ang_cc_text to text_value
        if _ang_lower(options) then
            set ang_cc_text to lowercase(ang_cc_text)
            _ang_validate_utf8(ang_cc_text)
            if _ang_checked_length(ang_cc_text, "text") > ANG_MAX_INPUT_CHARS then
                _ang_fail("char_ngrams text must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
            end
        end
        _ang_validate_utf8(ang_cc_text)
        set ang_cc_scalar_count to _ang_checked_length(ang_cc_text, "text")
        if size > ang_cc_scalar_count then
            give back []
        end
        set ang_cc_clusters to _ang_graphemes(ang_cc_text)
        set ang_cc_total to _ang_checked_length(ang_cc_clusters, "clusters")
        set ang_cc_out to []
        if size > ang_cc_total then
            give back ang_cc_out
        end
        set ang_cc_windows to ang_cc_total - size + 1
        set ang_cc_output_chars to _ang_token_output_chars(ang_cc_clusters, size, 0)
        if ang_cc_output_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail("char_ngrams output is too large")
        end
        set ang_cc_index to 0
        while ang_cc_index + size <= ang_cc_total
            set ang_cc_parts to []
            set ang_cc_offset to 0
            while ang_cc_offset < size
                append("ang_cc_parts", ang_cc_clusters[ang_cc_index + ang_cc_offset])
                set ang_cc_offset to ang_cc_offset + 1
            end
            append("ang_cc_out", join(ang_cc_parts, ""))
            set ang_cc_index to ang_cc_index + 1
        end
        give back ang_cc_out
    end

    to char_ngrams(value, n, options)
        _ang_check_options(options)
        _ang_check_function_mode(options, "char", "char_ngrams")
        _ang_separator(options)
        _ang_require_text(value, "char_ngrams text")
        set ang_cn_n to n
        if ang_cn_n is nothing then
            set ang_cn_n to 2
        end
        set ang_cn_size to _ang_size(ang_cn_n, "char_ngrams n")
        give back _ang_char_ngrams(value, ang_cn_size, options)
    end

    to word_ngrams(value, n, options)
        _ang_check_options(options)
        _ang_check_function_mode(options, "word", "word_ngrams")
        set ang_wn_lower to _ang_lower(options)
        set ang_wn_separator to _ang_separator(options)
        set ang_wn_n to n
        if ang_wn_n is nothing then
            set ang_wn_n to 2
        end
        set ang_wn_size to _ang_size(ang_wn_n, "word_ngrams n")
        set ang_wn_tokens to _ang_token_list(value, "word_ngrams value")
        if ang_wn_lower then
            set ang_wn_tokens to _ang_lower_tokens(ang_wn_tokens)
        end
        give back _ang_token_ngrams(ang_wn_tokens, ang_wn_size, ang_wn_separator)
    end

    to _ang_hex_text(value)
        set ang_ht_bytes to nothing
        try
            set ang_ht_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        set ang_ht_parts to []
        for each ang_ht_byte in ang_ht_bytes
            set ang_ht_high to math.floor(ang_ht_byte / 16)
            set ang_ht_low to ang_ht_byte - ang_ht_high * 16
            append("ang_ht_parts", text.slice(ANG_HEX_DIGITS, ang_ht_high, 1) + text.slice(ANG_HEX_DIGITS, ang_ht_low, 1))
        end
        give back join(ang_ht_parts, "")
    end

    to _ang_has_unsafe_key_char(value)
        set ang_huk_length to _ang_checked_length(value, "key")
        set ang_huk_index to 0
        while ang_huk_index < ang_huk_length
            set ang_huk_char to text.slice(value, ang_huk_index, 1)
            if _ang_is_unsafe_codepoint(_ang_codepoint(ang_huk_char)) then
                give back yes
            end
            set ang_huk_index to ang_huk_index + 1
        end
        give back no
    end

    to _ang_is_reserved_key(value)
        give back value is in ANG_RESERVED_KEYS
    end

    to _ang_key_raw(value)
        set ang_kr_len to _ang_checked_length(value, "key")
        if ang_kr_len is 0 then
            give back "~e"
        end
        if text.starts_with(value, "~") or text.starts_with(value, "_") then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_is_reserved_key(value) then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_has_unsafe_key_char(value) then
            give back "~e" + _ang_hex_text(value)
        end
        give back value
    end

    to _ang_separator_is_structural(separator)
        set ang_sis_length to _ang_checked_length(separator, "separator")
        if ang_sis_length is 0 then
            give back yes
        end
        if _ang_has_unsafe_key_char(separator) then
            give back yes
        end
        set ang_sis_index to 0
        while ang_sis_index < ang_sis_length
            set ang_sis_char to text.slice(separator, ang_sis_index, 1)
            if text.index_of(ANG_HEX_ALPHABET, ang_sis_char) is not nothing then
                give back yes
            end
            set ang_sis_index to ang_sis_index + 1
        end
        give back no
    end

    to _ang_token_key_part(token, separator, structural)
        set ang_tkp_length to _ang_checked_length(token, "token")
        if ang_tkp_length is 0 then
            give back "~e"
        end
        if text.starts_with(token, "~") or text.starts_with(token, "_") then
            give back "~e" + _ang_hex_text(token)
        end
        if _ang_has_unsafe_key_char(token) then
            give back "~e" + _ang_hex_text(token)
        end
        if not structural then
            if text.contains(token, separator) then
                give back "~e" + _ang_hex_text(token)
            end
        end
        give back token
    end

    to _ang_final_key(composed)
        if _ang_is_reserved_key(composed) then
            give back "~e" + _ang_hex_text(composed)
        end
        give back composed
    end

    to _ang_utf8_byte_count(value)
        set ang_ubc_bytes to nothing
        try
            set ang_ubc_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_ubc_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        give back _ang_checked_length(ang_ubc_bytes, "text bytes")
    end

    to _ang_key_token_part_chars(token, separator, structural)
        set ang_ktpc_len to _ang_checked_length(token, "token")
        if structural then
            set ang_ktpc_length_text to to_text(ang_ktpc_len)
            give back _ang_checked_length(ang_ktpc_length_text, "token length") + 1 + 2 * _ang_utf8_byte_count(token)
        end
        if ang_ktpc_len is 0 then
            give back 1
        end
        if text.starts_with(token, "~") or text.starts_with(token, "_") then
            give back 2 + 2 * _ang_utf8_byte_count(token)
        end
        if _ang_is_reserved_key(token) then
            give back 2 + 2 * _ang_utf8_byte_count(token)
        end
        if _ang_has_unsafe_key_char(token) then
            give back 2 + 2 * _ang_utf8_byte_count(token)
        end
        if text.contains(token, separator) then
            give back 2 + 2 * _ang_utf8_byte_count(token)
        end
        give back ang_ktpc_len
    end

    to _ang_check_key_budget(tokens, size, separator, label)
        set ang_ckb_total to _ang_checked_length(tokens, label + " tokens")
        if size > ang_ckb_total then
            give back nothing
        end
        set ang_ckb_windows to _ang_check_gram_budget(ang_ckb_total - size + 1, label)
        set ang_ckb_structural to _ang_separator_is_structural(separator)
        set ang_ckb_sep_len to _ang_checked_length(separator, "separator")
        set ang_ckb_total_chars to 0
        if ang_ckb_structural then
            set ang_ckb_header to "~m" + to_text(ang_ckb_total) + ":"
            set ang_ckb_header_chars to _ang_checked_length(ang_ckb_header, "key header")
            set ang_ckb_total_chars to ang_ckb_windows * (ang_ckb_header_chars + size)
        else if size > 1 and ang_ckb_sep_len > 0 then
            _ang_check_sep_budget(size, ang_ckb_sep_len, label)
            set ang_ckb_total_chars to ang_ckb_windows * (size - 1) * ang_ckb_sep_len
        end
        set ang_ckb_max_start to ang_ckb_total - size
        set ang_ckb_index to 0
        while ang_ckb_index < ang_ckb_total
            set ang_ckb_start to ang_ckb_index - size + 1
            if ang_ckb_start < 0 then
                set ang_ckb_start to 0
            end
            set ang_ckb_end to ang_ckb_index
            if ang_ckb_end > ang_ckb_max_start then
                set ang_ckb_end to ang_ckb_max_start
            end
            if ang_ckb_end >= ang_ckb_start then
                set ang_ckb_coverage to ang_ckb_end - ang_ckb_start + 1
                set ang_ckb_part_chars to _ang_key_token_part_chars(tokens[ang_ckb_index], separator, ang_ckb_structural)
                set ang_ckb_total_chars to ang_ckb_total_chars + ang_ckb_part_chars * ang_ckb_coverage
                if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail(label + " output is too large")
                end
            end
            set ang_ckb_index to ang_ckb_index + 1
        end
        if not ang_ckb_structural and size <= 8 then
            set ang_ckb_window_index to 0
            set ang_ckb_window_count to ang_ckb_total - size + 1
            while ang_ckb_window_index < ang_ckb_window_count
                set ang_ckb_raw_parts to []
                set ang_ckb_offset to 0
                while ang_ckb_offset < size
                    if ang_ckb_offset > 0 then
                        append("ang_ckb_raw_parts", separator)
                    end
                    append("ang_ckb_raw_parts", _ang_token_key_part(tokens[ang_ckb_window_index + ang_ckb_offset], separator, no))
                    set ang_ckb_offset to ang_ckb_offset + 1
                end
                set ang_ckb_raw_key to join(ang_ckb_raw_parts, "")
                if _ang_is_reserved_key(ang_ckb_raw_key) then
                    set ang_ckb_final_len to 2 + 2 * _ang_utf8_byte_count(ang_ckb_raw_key)
                    set ang_ckb_raw_len to _ang_checked_length(ang_ckb_raw_key, "key")
                    set ang_ckb_total_chars to ang_ckb_total_chars + ang_ckb_final_len - ang_ckb_raw_len
                    if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
                        _ang_fail(label + " output is too large")
                    end
                end
                set ang_ckb_window_index to ang_ckb_window_index + 1
            end
        end
        if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(label + " output is too large")
        end
        give back nothing
    end

    to _ang_key_for_tokens(tokens, separator)
        set ang_kft_structural to _ang_separator_is_structural(separator)
        set ang_kft_parts to []
        if ang_kft_structural then
            append("ang_kft_parts", "~m" + to_text(length(tokens)) + ":")
        end
        set ang_kft_index to 0
        while ang_kft_index < length(tokens)
            set ang_kft_token to tokens[ang_kft_index]
            if ang_kft_structural then
                append("ang_kft_parts", to_text(_ang_checked_length(ang_kft_token, "token")) + ":" + _ang_hex_text(ang_kft_token))
            else
                set ang_kft_part to _ang_token_key_part(ang_kft_token, separator, no)
                if ang_kft_index > 0 then
                    append("ang_kft_parts", separator)
                end
                append("ang_kft_parts", ang_kft_part)
            end
            set ang_kft_index to ang_kft_index + 1
        end
        if ang_kft_structural then
            give back join(ang_kft_parts, ",")
        end
        give back _ang_final_key(join(ang_kft_parts, ""))
    end

    to _ang_count_put(counter, key)
        set ang_cp_found to collections.get(counter, key)
        set ang_cp_count to ang_cp_found.value + 1
        set counter to collections.put(counter, key, ang_cp_count)
        give back counter
    end

    to _ang_count_token_ngrams(tokens, size, separator)
        set ang_ctn_counter to collections.defaultdict(0)
        set ang_ctn_total to _ang_checked_length(tokens, "tokens")
        if size > ang_ctn_total then
            give back ang_ctn_counter
        end
        set ang_ctn_joiner_len to _ang_checked_length(separator, "separator")
        _ang_check_token_budget(tokens, size, ang_ctn_joiner_len, "ngram_frequencies")
        _ang_check_key_budget(tokens, size, separator, "ngram_frequencies")
        set ang_ctn_index to 0
        while ang_ctn_index + size <= ang_ctn_total
            set ang_ctn_parts to []
            set ang_ctn_offset to 0
            while ang_ctn_offset < size
                append("ang_ctn_parts", tokens[ang_ctn_index + ang_ctn_offset])
                set ang_ctn_offset to ang_ctn_offset + 1
            end
            set ang_ctn_key to _ang_key_for_tokens(ang_ctn_parts, separator)
            set ang_ctn_counter to _ang_count_put(ang_ctn_counter, ang_ctn_key)
            set ang_ctn_index to ang_ctn_index + 1
        end
        give back ang_ctn_counter
    end

    to _ang_count_raw_ngrams(grams)
        set ang_cr_counter to collections.defaultdict(0)
        set ang_cr_total to _ang_checked_length(grams, "ngrams")
        if ang_cr_total > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("ngram_frequencies would produce too many n-grams")
        end
        set ang_cr_key_chars to 0
        for each ang_cr_gram in grams
            set ang_cr_key to _ang_key_raw(_ang_token_text(ang_cr_gram, "grams"))
            set ang_cr_key_chars to ang_cr_key_chars + _ang_checked_length(ang_cr_key, "key")
            if ang_cr_key_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("ngram_frequencies output is too large")
            end
            set ang_cr_counter to _ang_count_put(ang_cr_counter, ang_cr_key)
        end
        give back ang_cr_counter
    end

    to _ang_counter_result(counter)
        set ang_cres_names to []
        set ang_cres_counts to []
        for each ang_cres_entry in counter.entries
            append("ang_cres_names", ang_cres_entry[0])
            append("ang_cres_counts", ang_cres_entry[1])
        end
        give back collections.namedtuple(ang_cres_names, ang_cres_counts)
    end

    to ngram_frequencies(value, n, options)
        _ang_check_options(options)
        set ang_nf_separator to _ang_separator(options)
        set ang_nf_lower to _ang_lower(options)
        set ang_nf_mode to _ang_mode(options)
        set ang_nf_counter to nothing
        if is_text(value) then
            _ang_require_text(value, "ngram_frequencies value")
            set ang_nf_size to 1
            if n is not nothing then
                set ang_nf_size to _ang_size(n, "ngram_frequencies n")
            end
            if ang_nf_mode is "char" then
                set ang_nf_counter to _ang_count_raw_ngrams(_ang_char_ngrams(value, ang_nf_size, options))
            else
                set ang_nf_tokens to _ang_token_list(value, "ngram_frequencies value")
                if ang_nf_lower then
                    set ang_nf_tokens to _ang_lower_tokens(ang_nf_tokens)
                end
                if ang_nf_size <= 1 then
                    set ang_nf_counter to _ang_count_raw_ngrams(ang_nf_tokens)
                else
                    set ang_nf_counter to _ang_count_token_ngrams(ang_nf_tokens, ang_nf_size, ang_nf_separator)
                end
            end
        else if is_list(value) then
            set ang_nf_size to 1
            if n is not nothing then
                set ang_nf_size to _ang_size(n, "ngram_frequencies n")
            end
            if ang_nf_mode is "char" then
                _ang_fail("ngram_frequencies char mode requires text value")
            end
            set ang_nf_tokens to _ang_token_list(value, "ngram_frequencies value")
            if ang_nf_lower then
                set ang_nf_tokens to _ang_lower_tokens(ang_nf_tokens)
            end
            if ang_nf_size <= 1 then
                set ang_nf_counter to _ang_count_raw_ngrams(ang_nf_tokens)
            else
                set ang_nf_counter to _ang_count_token_ngrams(ang_nf_tokens, ang_nf_size, ang_nf_separator)
            end
        else
            _ang_fail("ngram_frequencies value must be text or a list")
        end
        give back _ang_counter_result(ang_nf_counter)
    end

    export char_ngrams, word_ngrams, ngram_frequencies
end
