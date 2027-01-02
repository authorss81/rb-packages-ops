import regex
import math
import collections
import bytes
import text

module ai_ngram
    constant ANG_MAX_INPUT_CHARS to 100000
    constant ANG_MAX_TOKENS to 100000
    constant ANG_MAX_N to 100000
    constant ANG_MAX_OUTPUT_GRAMS to 200000
    constant ANG_MAX_OUTPUT_CHARS to 2000000
    constant ANG_MAX_ENCODED_KEY_CHARS to 2000000
    constant ANG_MAX_SEPARATOR_CHARS to 1024
    constant ANG_MAX_OPTION_CHARS to 1024
    constant ANG_MAX_OPTION_KEYS to 64
    constant ANG_MAX_SAFE_INTEGER to 9007199254740991
    // Covers validating/decoding the largest canonical keys admitted by the
    // 2,000,000-character output/encoded-key caps (including max-size
    // structural ~m keys with 100,000 parts and max-size encoded ~e keys),
    // plus grouping/result sort work for outputs up to 2,000,000 characters.
    constant ANG_MAX_CANONICAL_CANDIDATE_WORK to 100000000
    // Worst-case linear grapheme walk for the 100,000-character input cap:
    // every scalar pays base (8) + loop (1) + uncached table classification
    // (1024) work, so 100,000 * 1033 = 103,300,000 units. Distinct-scalar
    // classification can never reject a valid input within the public cap.
    constant ANG_MAX_GRAPHEME_WORK to 103300000
    constant ANG_GRAPHEME_BASE_WORK to 8
    constant ANG_GRAPHEME_CLASS_WORK to 1024
    constant ANG_MAX_RANGE_TABLE_RANGES to 2048
    constant ANG_MAX_RANGE_TABLE_CHARS to 28672
    constant ANG_HEX_DIGITS to "0123456789abcdef"
    constant ANG_HEX_PAIRS to "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"
    constant ANG_RESERVED_KEYS to "index|count|_fields|_asdict|_replace|_make"
    constant ANG_HEX_ALPHABET to "0123456789abcdef~"
    constant ANG_OPTION_KEYS to "lowercase|lower|separator|joiner|mode|by"
    constant ANG_SAFE_KEY_FAST_PATTERN to "\\A[ -~\\u4E00-\\u9FFF]*\\z"
    constant ANG_ASCII_SAFE_PATTERN to "\\A[ -~]*\\z"
    constant ANG_UTF8_PREFLIGHT_CHUNK_CHARS to 16384
    // Single Unicode 18.0.0 unsafe-scalar table covering C0/C1 controls,
    // surrogates, Cf format controls, Default_Ignorable_Code_Point
    // (including U+E0000..U+E0FFF tags, variation selectors, and reserved
    // default-ignorable slots), and GCB=Control ranges. Generated and checked
    // by tools/gen_unicode_tables.py against pinned UCD inputs.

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
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value < -ANG_MAX_SAFE_INTEGER or value > ANG_MAX_SAFE_INTEGER then
            give back no
        end
        try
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

    to _ang_parse_range_decimal(slice_text)
        if not is_text(slice_text) or length(slice_text) is not 7 then
            _ang_fail("range table is invalid")
        end
        if not regex.is_match(slice_text, "\\A[0-9][0-9][0-9][0-9][0-9][0-9][0-9]\\z") then
            _ang_fail("range table is invalid")
        end
        set ang_prd_value to 0
        try
            set ang_prd_value to to_number(slice_text)
        catch problem
            _ang_fail("range table is invalid")
        end
        if not _ang_is_whole_number(ang_prd_value) or ang_prd_value < 0 then
            _ang_fail("range table is invalid")
        end
        give back ang_prd_value
    end

    to _ang_decode_ranges(encoded)
        // Decode an immutable 7-digit fixed-width decimal range table into a
        // fresh mutable list only for read-only caller getters.
        if not is_text(encoded) then
            _ang_fail("range table must be text")
        end
        set ang_dr_len to length(encoded)
        if not _ang_is_whole_number(ang_dr_len) or ang_dr_len < 0 or ang_dr_len > ANG_MAX_RANGE_TABLE_CHARS then
            _ang_fail("range table is invalid")
        end
        if ang_dr_len % 7 is not 0 then
            _ang_fail("range table is invalid")
        end
        if math.floor(ang_dr_len / 14) > ANG_MAX_RANGE_TABLE_RANGES then
            _ang_fail("range table is invalid")
        end
        set ang_dr_out to []
        set ang_dr_index to 0
        while ang_dr_index < ang_dr_len
            append("ang_dr_out", _ang_parse_range_decimal(text.slice(encoded, ang_dr_index, 7)))
            set ang_dr_index to ang_dr_index + 7
        end
        if length(ang_dr_out) % 2 is not 0 then
            _ang_fail("range table is invalid")
        end
        set ang_dr_prev_end to -1
        set ang_dr_pair to 0
        while ang_dr_pair < length(ang_dr_out)
            set ang_dr_start to ang_dr_out[ang_dr_pair]
            set ang_dr_end to ang_dr_out[ang_dr_pair + 1]
            if ang_dr_start > ang_dr_end or ang_dr_start <= ang_dr_prev_end then
                _ang_fail("range table is invalid")
            end
            set ang_dr_prev_end to ang_dr_end
            set ang_dr_pair to ang_dr_pair + 2
        end
        give back ang_dr_out
    end

    to _ang_ranges_contains_encoded(encoded, cp)
        if not is_text(encoded) then
            _ang_fail("range table must be text")
        end
        if not _ang_is_whole_number(cp) then
            _ang_fail("codepoint must be a whole number")
        end
        set ang_rce_len to length(encoded)
        if not _ang_is_whole_number(ang_rce_len) or ang_rce_len < 0 or ang_rce_len > ANG_MAX_RANGE_TABLE_CHARS then
            _ang_fail("range table is invalid")
        end
        if ang_rce_len % 14 is not 0 then
            _ang_fail("range table is invalid")
        end
        set ang_rce_count to math.floor(ang_rce_len / 14)
        if ang_rce_count > ANG_MAX_RANGE_TABLE_RANGES then
            _ang_fail("range table is invalid")
        end
        set ang_rce_prev_end to -1
        set ang_rce_index to 0
        while ang_rce_index < ang_rce_count
            set ang_rce_start to _ang_parse_range_decimal(text.slice(encoded, ang_rce_index * 14, 7))
            set ang_rce_end to _ang_parse_range_decimal(text.slice(encoded, ang_rce_index * 14 + 7, 7))
            if ang_rce_start > ang_rce_end or ang_rce_start <= ang_rce_prev_end then
                _ang_fail("range table is invalid")
            end
            set ang_rce_prev_end to ang_rce_end
            set ang_rce_index to ang_rce_index + 1
        end
        give back _ang_ranges_contains_encoded_trusted(encoded, cp)
    end

    to _ang_ranges_contains_encoded_trusted(encoded, cp)
        if not _ang_is_whole_number(cp) then
            give back no
        end
        set ang_rcet_len to length(encoded)
        if ang_rcet_len is 0 then
            give back no
        end
        set ang_rcet_low to 0
        set ang_rcet_high to math.floor(ang_rcet_len / 14) - 1
        set ang_rcet_cp to cp
        if cp is 0 then
            set ang_rcet_cp to 0
        end
        while ang_rcet_low <= ang_rcet_high
            set ang_rcet_mid to math.floor((ang_rcet_low + ang_rcet_high) / 2)
            set ang_rcet_start to to_number(text.slice(encoded, ang_rcet_mid * 14, 7))
            set ang_rcet_end to to_number(text.slice(encoded, ang_rcet_mid * 14 + 7, 7))
            if ang_rcet_cp < ang_rcet_start then
                set ang_rcet_high to ang_rcet_mid - 1
            else if ang_rcet_cp > ang_rcet_end then
                set ang_rcet_low to ang_rcet_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _ang_ranges_contains(ranges, cp)
        if not _ang_is_whole_number(cp) then
            give back no
        end
        if is_text(ranges) then
            give back _ang_ranges_contains_encoded(ranges, cp)
        end
        if not is_list(ranges) then
            _ang_fail("range table must be text or a list")
        end
        set ang_rc_len to length(ranges)
        if not _ang_is_whole_number(ang_rc_len) or ang_rc_len < 0 or ang_rc_len > ANG_MAX_RANGE_TABLE_CHARS then
            _ang_fail("range table is invalid")
        end
        if ang_rc_len % 2 is not 0 then
            _ang_fail("range table is invalid")
        end
        set ang_rc_count to math.floor(ang_rc_len / 2)
        if ang_rc_count > ANG_MAX_RANGE_TABLE_RANGES then
            _ang_fail("range table is invalid")
        end
        set ang_rc_prev_end to -1
        set ang_rc_index to 0
        while ang_rc_index < ang_rc_count
            set ang_rc_start to ranges[ang_rc_index * 2]
            set ang_rc_end to ranges[ang_rc_index * 2 + 1]
            if not _ang_is_whole_number(ang_rc_start) or not _ang_is_whole_number(ang_rc_end) then
                _ang_fail("range table is invalid")
            end
            if ang_rc_start < 0 or ang_rc_end < 0 then
                _ang_fail("range table is invalid")
            end
            if ang_rc_start > ang_rc_end or ang_rc_start <= ang_rc_prev_end then
                _ang_fail("range table is invalid")
            end
            set ang_rc_prev_end to ang_rc_end
            set ang_rc_index to ang_rc_index + 1
        end
        set ang_rc_cp to cp
        if cp is 0 then
            set ang_rc_cp to 0
        end
        set ang_rc_low to 0
        set ang_rc_high to ang_rc_count - 1
        while ang_rc_low <= ang_rc_high
            set ang_rc_mid to math.floor((ang_rc_low + ang_rc_high) / 2)
            set ang_rc_start to ranges[ang_rc_mid * 2]
            set ang_rc_end to ranges[ang_rc_mid * 2 + 1]
            if ang_rc_cp < ang_rc_start then
                set ang_rc_high to ang_rc_mid - 1
            else if ang_rc_cp > ang_rc_end then
                set ang_rc_low to ang_rc_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _ang_is_unsafe_codepoint(cp)
        import ai_ngram_error_sanitizer to ANG_SAN
        give back ANG_SAN.is_unsafe_codepoint(cp)
    end

    to _ang_unsafe_codepoint_ranges()
        import ai_ngram_error_sanitizer to ANG_SAN
        give back ANG_SAN.unsafe_codepoint_ranges()
    end

    to _ang_fail_codepoint_scalar()
        // Explicit always-on typed failure primitive. The trailing impossible
        // record field access is defense in depth for hosts with assertions
        // disabled; this function never returns a sentinel or bogus number.
        set ang_fcss_message to "ai_ngram: InvalidInputError: codepoint must be a whole scalar value"
        assert(no, ang_fcss_message)
        give back collections.field({}, ang_fcss_message)
    end

    to _ang_format_codepoint_escape(cp)
        import ai_ngram_error_sanitizer to ANG_SAN
        give back ANG_SAN.format_codepoint_escape(cp)
    end

    to _ang_sanitize_error_text(value, max_chars)
        // Single linear, UTF-8 validated sanitizer shared by _ang_fail and
        // _ang_safe_error_text. Delegates to the verified helper module.
        import ai_ngram_error_sanitizer to ANG_SAN
        give back ANG_SAN.sanitize_error_text(value, max_chars)
    end

    to _ang_fail(reason)
        set ang_fail_reason to reason
        if not is_text(ang_fail_reason) then
            set ang_fail_reason to "invalid input"
        end
        set ang_fail_safe to _ang_sanitize_error_text(ang_fail_reason, 4096)
        if not is_text(ang_fail_safe) then
            set ang_fail_safe to "invalid input"
        end
        set ang_fail_message to "ai_ngram: InvalidInputError: " + ang_fail_safe
        // Explicit always-on typed failure primitive (never a numeric
        // sentinel/conversion side effect). The impossible field access is an
        // independent fail-closed runtime failure if assertion checks are off.
        assert(no, ang_fail_message)
        give back collections.field({}, ang_fail_message)
    end

    to _ang_label_text(label)
        if not is_text(label) then
            _ang_fail("label must be text")
        end
        set ang_lt_label_len to length(label)
        if ang_lt_label_len < 1 or ang_lt_label_len > ANG_MAX_OPTION_CHARS then
            _ang_fail("label must contain between 1 and " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        give back label
    end

    to _ang_checked_length(value, label)
        set ang_cl_label to _ang_label_text(label)
        set ang_cl_length to length(value)
        if not _ang_is_whole_number(ang_cl_length) then
            _ang_fail(ang_cl_label + " length is invalid")
        end
        if ang_cl_length < 0 then
            _ang_fail(ang_cl_label + " length is invalid")
        end
        give back math.floor(ang_cl_length)
    end

    to _ang_utf8_cont(byte)
        if not is_number(byte) then
            give back no
        end
        if byte is not byte then
            give back no
        end
        if byte < 128 or byte > 191 then
            give back no
        end
        if byte is not math.floor(byte) then
            give back no
        end
        give back yes
    end

    to _ang_validate_utf8_bytes(value)
        if not is_list(value) then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_vub_count to _ang_checked_length(value, "text bytes")
        if ang_vub_count > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_vub_i to 0
        while ang_vub_i < ang_vub_count
            set ang_vub_b0 to value[ang_vub_i]
            if not is_number(ang_vub_b0) or ang_vub_b0 is not ang_vub_b0 or ang_vub_b0 < 0 or ang_vub_b0 > 255 or ang_vub_b0 is not math.floor(ang_vub_b0) then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 < 128 then
                set ang_vub_i to ang_vub_i + 1
            else if ang_vub_b0 >= 194 and ang_vub_b0 <= 223 then
                if ang_vub_i + 1 >= ang_vub_count then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_b1 to value[ang_vub_i + 1]
                if not is_number(ang_vub_b1) or ang_vub_b1 is not ang_vub_b1 or ang_vub_b1 < 128 or ang_vub_b1 > 191 or ang_vub_b1 is not math.floor(ang_vub_b1) then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_i to ang_vub_i + 2
            else if ang_vub_b0 >= 224 and ang_vub_b0 <= 239 then
                if ang_vub_i + 2 >= ang_vub_count then
                    _ang_fail("text must be valid UTF-8")
                end
                set ang_vub_b1 to value[ang_vub_i + 1]
                set ang_vub_b2 to value[ang_vub_i + 2]
                if not is_number(ang_vub_b1) or ang_vub_b1 is not ang_vub_b1 or ang_vub_b1 < 128 or ang_vub_b1 > 191 or ang_vub_b1 is not math.floor(ang_vub_b1) then
                    _ang_fail("text must be valid UTF-8")
                end
                if not is_number(ang_vub_b2) or ang_vub_b2 is not ang_vub_b2 or ang_vub_b2 < 128 or ang_vub_b2 > 191 or ang_vub_b2 is not math.floor(ang_vub_b2) then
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
                if not is_number(ang_vub_b1) or ang_vub_b1 is not ang_vub_b1 or ang_vub_b1 < 128 or ang_vub_b1 > 191 or ang_vub_b1 is not math.floor(ang_vub_b1) then
                    _ang_fail("text must be valid UTF-8")
                end
                if not is_number(ang_vub_b2) or ang_vub_b2 is not ang_vub_b2 or ang_vub_b2 < 128 or ang_vub_b2 > 191 or ang_vub_b2 is not math.floor(ang_vub_b2) then
                    _ang_fail("text must be valid UTF-8")
                end
                if not is_number(ang_vub_b3) or ang_vub_b3 is not ang_vub_b3 or ang_vub_b3 < 128 or ang_vub_b3 > 191 or ang_vub_b3 is not math.floor(ang_vub_b3) then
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

    to _ang_utf8_preflight_result(value, max_chars, max_bytes, overflow_reason)
        // Validate UTF-8 and count bytes in bounded character chunks so a
        // near-limit supplementary-plane string cannot allocate an oversized
        // byte list before the package byte cap is enforced. For values at or
        // below the chunk limit the validated byte list is returned so callers
        // that need a scalar scan can reuse it instead of allocating twice.
        set ang_up_len to _ang_checked_length(value, "text")
        if not _ang_is_whole_number(max_chars) then
            _ang_fail("text must be valid UTF-8")
        end
        if ang_up_len > max_chars then
            _ang_fail("text must be valid UTF-8")
        end
        if not _ang_is_whole_number(max_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        if max_bytes < 0 then
            _ang_fail("text must be valid UTF-8")
        end
        if ang_up_len is 0 then
            give back {bytes_len: 0, bytes: []}
        end
        if ang_up_len > max_bytes then
            _ang_fail(overflow_reason)
        end
        if ang_up_len <= ANG_UTF8_PREFLIGHT_CHUNK_CHARS then
            set ang_up_fast_bytes to nothing
            try
                set ang_up_fast_bytes to bytes.from_text(value)
            catch problem
                _ang_fail("text must be valid UTF-8")
            end
            if not is_list(ang_up_fast_bytes) then
                _ang_fail("text must be valid UTF-8")
            end
            set ang_up_fast_total to _ang_checked_length(ang_up_fast_bytes, "text bytes")
            if ang_up_fast_total > max_bytes then
                _ang_fail(overflow_reason)
            end
            give back {bytes_len: ang_up_fast_total, bytes: ang_up_fast_bytes}
        end
        set ang_up_total to 0
        set ang_up_index to 0
        while ang_up_index < ang_up_len
            set ang_up_remaining_chars to ang_up_len - ang_up_index
            set ang_up_remaining_bytes to max_bytes - ang_up_total
            set ang_up_chunk_chars to ANG_UTF8_PREFLIGHT_CHUNK_CHARS
            if ang_up_chunk_chars > ang_up_remaining_chars then
                set ang_up_chunk_chars to ang_up_remaining_chars
            end
            if ang_up_remaining_bytes >= 0 then
                set ang_up_budget_chars to math.floor(ang_up_remaining_bytes / 4)
                if ang_up_budget_chars < 1 then
                    set ang_up_budget_chars to 1
                end
                if ang_up_chunk_chars > ang_up_budget_chars then
                    set ang_up_chunk_chars to ang_up_budget_chars
                end
            end
            set ang_up_chunk to nothing
            try
                set ang_up_chunk to text.slice(value, ang_up_index, ang_up_chunk_chars)
            catch problem
                _ang_fail("text must be valid UTF-8")
            end
            if not is_text(ang_up_chunk) then
                _ang_fail("text must be valid UTF-8")
            end
            set ang_up_bytes to nothing
            try
                set ang_up_bytes to bytes.from_text(ang_up_chunk)
            catch problem
                _ang_fail("text must be valid UTF-8")
            end
            if not is_list(ang_up_bytes) then
                _ang_fail("text must be valid UTF-8")
            end
            set ang_up_total to ang_up_total + _ang_checked_length(ang_up_bytes, "text bytes")
            if ang_up_total > max_bytes then
                _ang_fail(overflow_reason)
            end
            set ang_up_index to ang_up_index + ang_up_chunk_chars
        end
        give back {bytes_len: ang_up_total, bytes: nothing}
    end

    to _ang_utf8_preflight(value, max_chars, max_bytes, overflow_reason)
        give back _ang_utf8_preflight_result(value, max_chars, max_bytes, overflow_reason).bytes_len
    end

    to _ang_validate_utf8_limited(value, max_chars)
        if not is_text(value) then
            _ang_fail("text must be valid UTF-8")
        end
        _ang_utf8_preflight(value, max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        give back nothing
    end

    to _ang_validate_text(value)
        // Explicit public-text UTF-8 cap: never escalates based on a leading
        // marker such as "~".
        _ang_validate_utf8_limited(value, ANG_MAX_INPUT_CHARS)
        give back nothing
    end

    to _ang_validate_encoded_key(value)
        // Explicit encoded-key UTF-8 cap for canonical key paths only.
        _ang_validate_utf8_limited(value, ANG_MAX_ENCODED_KEY_CHARS)
        give back nothing
    end

    to _ang_require_text(value, label)
        set ang_rt_label to _ang_label_text(label)
        if not is_text(value) then
            _ang_fail(ang_rt_label + " must be text")
        end
        set ang_rt_len to _ang_checked_length(value, ang_rt_label)
        if ang_rt_len > ANG_MAX_INPUT_CHARS then
            _ang_fail(ang_rt_label + " must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
        end
        // Plain API text always uses the 100,000-character limit even when it
        // begins with "~"; never hand public text to the encoded-key budget.
        _ang_validate_text(value)
        give back value
    end

    to _ang_size(value, label)
        set ang_sz_label to _ang_label_text(label)
        if not _ang_is_whole_number(value) then
            _ang_fail(ang_sz_label + " must be a whole number")
        end
        if value < 1 then
            _ang_fail(ang_sz_label + " must be at least 1")
        end
        if value > ANG_MAX_N then
            _ang_fail(ang_sz_label + " must be at most " + to_text(ANG_MAX_N))
        end
        give back math.floor(value)
    end

    to _ang_has_unsafe_validated_key_bytes(ang_hub_bytes)
        // Caller has already validated UTF-8; scan scalars for unsafe ranges.
        if not is_list(ang_hub_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_hub_count to _ang_checked_length(ang_hub_bytes, "key bytes")
        if ang_hub_count > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_hub_index to 0
        while ang_hub_index < ang_hub_count
            set ang_hub_b0 to ang_hub_bytes[ang_hub_index]
            if ang_hub_b0 < 128 then
                if ang_hub_b0 < 32 or ang_hub_b0 is 127 then
                    give back yes
                end
                set ang_hub_index to ang_hub_index + 1
            else
                set ang_hub_cp to 0
                if ang_hub_b0 < 224 then
                    set ang_hub_cp to (ang_hub_b0 - 192) * 64 + (ang_hub_bytes[ang_hub_index + 1] - 128)
                    set ang_hub_index to ang_hub_index + 2
                else if ang_hub_b0 < 240 then
                    set ang_hub_cp to (ang_hub_b0 - 224) * 4096 + (ang_hub_bytes[ang_hub_index + 1] - 128) * 64 + (ang_hub_bytes[ang_hub_index + 2] - 128)
                    set ang_hub_index to ang_hub_index + 3
                else
                    set ang_hub_cp to (ang_hub_b0 - 240) * 262144 + (ang_hub_bytes[ang_hub_index + 1] - 128) * 4096 + (ang_hub_bytes[ang_hub_index + 2] - 128) * 64 + (ang_hub_bytes[ang_hub_index + 3] - 128)
                    set ang_hub_index to ang_hub_index + 4
                end
                // CJK ideographs and the wide gap between U+1D4C0 and
                // U+DFFFF contain no unsafe ranges in the pinned Unicode 18
                // table; keep large emoji/astral payloads linear and cheap.
                if not ((ang_hub_cp >= 19968 and ang_hub_cp <= 40959) or (ang_hub_cp >= 120000 and ang_hub_cp <= 917263)) then
                    if _ang_is_unsafe_codepoint(ang_hub_cp) then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to _ang_has_unsafe_key_bytes(ang_hub_bytes)
        _ang_validate_utf8_bytes(ang_hub_bytes)
        give back _ang_has_unsafe_validated_key_bytes(ang_hub_bytes)
    end

    to _ang_preflight_and_unsafe_budgeted(value, max_chars, work)
        // Combined, fully budgeted UTF-8 preflight + safe fast path + unsafe
        // scalar scan. Charges preflight and scan using the validated byte
        // length before performing them, and never re-runs preflight inside
        // the unsafe scan. Returns work in the caller's cumulative budget.
        set ang_pub_work to _ang_checked_whole_count(work, "canonical work")
        if ang_pub_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {exceeded: yes, unsafe: yes, work: ang_pub_work, bytes_len: 0}
        end
        if not is_text(value) then
            _ang_fail("text must be valid UTF-8")
        end
        if not _ang_is_whole_number(max_chars) or max_chars < 0 then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_pub_max_chars to math.floor(max_chars)
        set ang_pub_len to _ang_checked_length(value, "key")
        if ang_pub_len > ang_pub_max_chars then
            _ang_fail("text must contain at most " + to_text(ang_pub_max_chars) + " characters")
        end
        // Charge bounded UTF-8 preflight at worst-case four bytes per scalar
        // before any conversion or validation scan runs.
        set ang_pub_work to _ang_saturating_add(ang_pub_work, _ang_saturating_add(_ang_saturating_mul(ang_pub_len, 4), 16))
        if ang_pub_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {exceeded: yes, unsafe: yes, work: ang_pub_work, bytes_len: 0}
        end
        set ang_pub_pre to _ang_utf8_preflight_result(value, ang_pub_max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set ang_pub_bytes_len to ang_pub_pre.bytes_len
        // Charge safe fast-path matching using the validated byte length
        // before running the regex; ASCII/CJK keys stop here without any
        // whole-key byte allocation or unsafe table lookups.
        set ang_pub_fast_cost to _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(ang_pub_bytes_len, 2), _ang_saturating_mul(ang_pub_len, 2)), 16)
        set ang_pub_work to _ang_saturating_add(ang_pub_work, ang_pub_fast_cost)
        if ang_pub_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {exceeded: yes, unsafe: yes, work: ang_pub_work, bytes_len: ang_pub_bytes_len}
        end
        set ang_pub_fast_ok to no
        try
            set ang_pub_fast_ok to regex.is_match(value, ANG_SAFE_KEY_FAST_PATTERN)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if ang_pub_fast_ok then
            give back {exceeded: no, unsafe: no, work: ang_pub_work, bytes_len: ang_pub_bytes_len}
        end
        // Non-fast text pays for byte conversion plus worst-case per-scalar
        // unsafe table classification before the allocation/scan runs.
        set ang_pub_unsafe_cost to _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(ang_pub_len, 512), _ang_saturating_mul(ang_pub_bytes_len, 8)), 16)
        set ang_pub_work to _ang_saturating_add(ang_pub_work, ang_pub_unsafe_cost)
        if ang_pub_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {exceeded: yes, unsafe: yes, work: ang_pub_work, bytes_len: ang_pub_bytes_len}
        end
        set ang_pub_bytes to ang_pub_pre.bytes
        if ang_pub_bytes is nothing then
            try
                set ang_pub_bytes to bytes.from_text(value)
            catch problem
                _ang_fail("text must be valid UTF-8")
            end
        end
        if not is_list(ang_pub_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        give back {exceeded: no, unsafe: _ang_has_unsafe_validated_key_bytes(ang_pub_bytes), work: ang_pub_work, bytes_len: ang_pub_bytes_len}
    end

    to _ang_text_has_unsafe_bytes_limited(value, max_chars)
        if not is_text(value) then
            _ang_fail("text must be text")
        end
        set ang_thub_len to length(value)
        if ang_thub_len > max_chars then
            _ang_fail("text must contain at most " + to_text(max_chars) + " characters")
        end
        // At four UTF-8 bytes per scalar, short values cannot exceed the
        // encoded byte cap; only longer values need the chunked preflight
        // before the safe fast path. Printable ASCII and CJK ideographs are
        // stable safe scalars: matching the fast pattern proves both UTF-8
        // validity and byte safety without allocating a byte list, so large
        // frequency tables stay linear and cheap.
        set ang_thub_preflighted to no
        if ang_thub_len > math.floor(ANG_MAX_ENCODED_KEY_CHARS / 4) then
            _ang_utf8_preflight(value, max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
            set ang_thub_preflighted to yes
        end
        set ang_thub_fast_ok to no
        try
            set ang_thub_fast_ok to regex.is_match(value, ANG_SAFE_KEY_FAST_PATTERN)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if ang_thub_fast_ok then
            give back no
        end
        // Non-fast-path text is UTF-8 preflighted once and byte-capped before
        // any whole-value byte allocation so malformed text fails closed.
        if not ang_thub_preflighted then
            _ang_utf8_preflight(value, max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        end
        set ang_thub_bytes to nothing
        try
            set ang_thub_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_thub_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        give back _ang_has_unsafe_validated_key_bytes(ang_thub_bytes)
    end

    to _ang_text_has_unsafe_bytes(value)
        // Explicit public-text entry point with a fixed 100,000-character cap.
        give back _ang_text_has_unsafe_bytes_limited(value, ANG_MAX_INPUT_CHARS)
    end

    to _ang_encoded_key_has_unsafe_bytes(value)
        // Explicit encoded-key entry point (canonical keys may exceed 100k).
        give back _ang_text_has_unsafe_bytes_limited(value, ANG_MAX_ENCODED_KEY_CHARS)
    end

    to _ang_mode_text(value)
        if not is_text(value) then
            _ang_fail("mode must be text")
        end
        if _ang_checked_length(value, "mode") > ANG_MAX_OPTION_CHARS then
            _ang_fail("mode must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_text(value)
        set ang_mt_value to nothing
        try
            set ang_mt_value to text.lowercase(text.trim(value))
        catch problem
            _ang_fail("mode could not be normalized")
        end
        if not is_text(ang_mt_value) then
            _ang_fail("mode could not be normalized")
        end
        if _ang_checked_length(ang_mt_value, "mode") > ANG_MAX_OPTION_CHARS then
            _ang_fail("mode must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_text(ang_mt_value)
        if ang_mt_value is "char" or ang_mt_value is "chars" or ang_mt_value is "character" or ang_mt_value is "characters" then
            give back "char"
        end
        if ang_mt_value is "word" or ang_mt_value is "words" or ang_mt_value is "token" or ang_mt_value is "tokens" then
            give back "word"
        end
        if ang_mt_value is "auto" or ang_mt_value is "" then
            give back "auto"
        end
        _ang_fail("unknown ngram mode: " + ang_mt_value)
        give back "auto"
    end

    to _ang_check_options(options)
        // Options/separators are validated as UTF-8 text and reject unsafe
        // control/format/bidi bytes so raw joins and structural keys share the
        // same safety contract.
        if options is nothing then
            give back nothing
        end
        if is_text(options) then
            if _ang_checked_length(options, "options") > ANG_MAX_OPTION_CHARS then
                _ang_fail("options text must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
            end
            _ang_validate_text(options)
            // Text options are a mode alias; validate the mode contract here
            // so every helper shares the same fail-closed option behavior.
            _ang_mode_text(options)
            give back nothing
        end
        if is_record(options) then
            set ang_co_keys to keys(options)
            if not _ang_is_whole_number(length(ang_co_keys)) or length(ang_co_keys) > ANG_MAX_OPTION_KEYS then
                _ang_fail("options must contain at most " + to_text(ANG_MAX_OPTION_KEYS) + " keys")
            end
            for each ang_co_key in ang_co_keys
                if not is_text(ang_co_key) then
                    _ang_fail("option names must be text")
                end
                set ang_co_key_len to _ang_checked_length(ang_co_key, "option name")
                if ang_co_key_len < 1 then
                    _ang_fail("option names must not be empty")
                end
                if ang_co_key_len > ANG_MAX_OPTION_CHARS then
                    _ang_fail("option names must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
                end
                _ang_validate_text(ang_co_key)
                if _ang_text_has_unsafe_bytes(ang_co_key) then
                    _ang_fail("option names must not contain unsafe characters")
                end
                if not (ang_co_key is "lowercase" or ang_co_key is "lower" or ang_co_key is "separator" or ang_co_key is "joiner" or ang_co_key is "mode" or ang_co_key is "by") then
                    _ang_fail("unknown option key: " + ang_co_key)
                end
            end
            // Validate every option value up front. Helpers such as
            // _ang_lower/_ang_separator can then never silently ignore a
            // malformed value in another recognized option slot.
            set ang_co_has_lowercase to "lowercase" is in ang_co_keys
            set ang_co_has_lower to "lower" is in ang_co_keys
            if ang_co_has_lowercase or ang_co_has_lower then
                set ang_co_lower_seen to nothing
                if ang_co_has_lowercase then
                    set ang_co_lower_value to collections.field(options, "lowercase")
                    if ang_co_lower_value is not yes and ang_co_lower_value is not no then
                        _ang_fail("lowercase must be yes or no")
                    end
                    set ang_co_lower_seen to ang_co_lower_value
                end
                if ang_co_has_lower then
                    set ang_co_lower_value to collections.field(options, "lower")
                    if ang_co_lower_value is not yes and ang_co_lower_value is not no then
                        _ang_fail("lowercase must be yes or no")
                    end
                    if ang_co_lower_seen is not nothing and ang_co_lower_seen is not ang_co_lower_value then
                        _ang_fail("lowercase options conflict")
                    end
                    set ang_co_lower_seen to ang_co_lower_value
                end
            end
            set ang_co_has_separator to "separator" is in ang_co_keys
            set ang_co_has_joiner to "joiner" is in ang_co_keys
            if ang_co_has_separator or ang_co_has_joiner then
                set ang_co_separator_item to nothing
                set ang_co_joiner_item to nothing
                if ang_co_has_separator then
                    set ang_co_separator_item to collections.field(options, "separator")
                    if not is_text(ang_co_separator_item) then
                        _ang_fail("separator must be text")
                    end
                    if _ang_checked_length(ang_co_separator_item, "separator") > ANG_MAX_SEPARATOR_CHARS then
                        _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
                    end
                end
                if ang_co_has_joiner then
                    set ang_co_joiner_item to collections.field(options, "joiner")
                    if not is_text(ang_co_joiner_item) then
                        _ang_fail("separator must be text")
                    end
                    if _ang_checked_length(ang_co_joiner_item, "separator") > ANG_MAX_SEPARATOR_CHARS then
                        _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
                    end
                end
                if ang_co_has_separator and ang_co_has_joiner then
                    if ang_co_separator_item is not ang_co_joiner_item then
                        _ang_fail("separator options conflict")
                    end
                end
                if ang_co_has_separator then
                    _ang_validate_separator_text(ang_co_separator_item)
                end
                if ang_co_has_joiner then
                    _ang_validate_separator_text(ang_co_joiner_item)
                end
            end
            set ang_co_has_mode to "mode" is in ang_co_keys
            set ang_co_has_by to "by" is in ang_co_keys
            if ang_co_has_mode or ang_co_has_by then
                set ang_co_mode_value to nothing
                set ang_co_by_value to nothing
                if ang_co_has_mode then
                    set ang_co_mode_value to _ang_mode_text(collections.field(options, "mode"))
                end
                if ang_co_has_by then
                    set ang_co_by_value to _ang_mode_text(collections.field(options, "by"))
                end
                if ang_co_has_mode and ang_co_has_by then
                    if ang_co_mode_value is not ang_co_by_value then
                        _ang_fail("mode options conflict")
                    end
                end
            end
            give back nothing
        end
        _ang_fail("options must be text, a record, or nothing")
        give back nothing
    end

    to _ang_bool_option(options, names, label, fallback)
        _ang_check_options(options)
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

    to _ang_validate_separator_text(value)
        // Shared separator/joiner safety contract for every public and
        // reachable internal seam: text type, length cap, valid UTF-8, and
        // rejection of unsafe control/format/bidi scalars.
        if not is_text(value) then
            _ang_fail("separator must be text")
        end
        set ang_vst_len to _ang_checked_length(value, "separator")
        if ang_vst_len > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_text(value)
        if _ang_text_has_unsafe_bytes(value) then
            _ang_fail("separator must not contain unsafe characters")
        end
        give back ang_vst_len
    end

    to _ang_separator(options)
        // Separators/joiners are validated as text, length-bounded,
        // UTF-8-validated, and reject unsafe/control/format/bidi bytes to keep
        // joined output and structural key handling on the same safety contract.
        _ang_check_options(options)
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
        if ang_sep_has_separator and ang_sep_has_joiner then
            if ang_sep_separator is not ang_sep_joiner then
                _ang_fail("separator options conflict")
            end
        end
        _ang_validate_separator_text(ang_sep_value)
        if ang_sep_has_separator then
            _ang_validate_separator_text(ang_sep_separator)
        end
        if ang_sep_has_joiner then
            _ang_validate_separator_text(ang_sep_joiner)
        end
        give back ang_sep_value
    end

    to _ang_codepoint(char)
        if not is_text(char) then
            _ang_fail("text contains an invalid scalar value")
        end
        if _ang_checked_length(char, "character") is not 1 then
            _ang_fail("text contains an invalid scalar value")
        end
        _ang_validate_text(char)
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

    to _ang_hex_encode_validated_bytes(byte_values)
        set ang_heb_parts to []
        for each ang_heb_byte in byte_values
            append("ang_heb_parts", text.slice(ANG_HEX_PAIRS, ang_heb_byte * 2, 2))
        end
        give back join(ang_heb_parts, "")
    end

    to _ang_hex_encode_bytes(byte_values)
        if not is_list(byte_values) then
            _ang_fail("bytes must be a list")
        end
        set ang_heb_count to _ang_checked_length(byte_values, "bytes")
        set ang_heb_max_bytes to math.floor(ANG_MAX_ENCODED_KEY_CHARS / 2)
        if ang_heb_count > ang_heb_max_bytes then
            _ang_fail("bytes must contain at most " + to_text(ang_heb_max_bytes) + " values")
        end
        _ang_validate_utf8_bytes(byte_values)
        give back _ang_hex_encode_validated_bytes(byte_values)
    end

    to _ang_hex_encode_text(value)
        if not is_text(value) then
            _ang_fail("text must be text")
        end
        if _ang_checked_length(value, "text") > ANG_MAX_INPUT_CHARS then
            _ang_fail("text must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
        end
        _ang_utf8_preflight(value, ANG_MAX_INPUT_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set ang_he_bytes to nothing
        try
            set ang_he_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_he_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        _ang_validate_utf8_bytes(ang_he_bytes)
        give back _ang_hex_encode_validated_bytes(ang_he_bytes)
    end

    to _ang_hex_text(value)
        if not is_text(value) then
            _ang_fail("text must be text")
        end
        if _ang_checked_length(value, "text") > ANG_MAX_INPUT_CHARS then
            _ang_fail("text must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
        end
        give back _ang_hex_encode_text(value)
    end

    to _ang_hex_text_encoded(value)
        if not is_text(value) then
            _ang_fail("text must be text")
        end
        if _ang_checked_length(value, "text") > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("text must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
        end
        set ang_hte_max_bytes to math.floor(ANG_MAX_ENCODED_KEY_CHARS / 2)
        _ang_utf8_preflight(value, ANG_MAX_ENCODED_KEY_CHARS, ang_hte_max_bytes, "text must contain at most " + to_text(ang_hte_max_bytes) + " UTF-8 bytes")
        set ang_hte_bytes to nothing
        try
            set ang_hte_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_hte_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        if _ang_checked_length(ang_hte_bytes, "text bytes") > ang_hte_max_bytes then
            _ang_fail("text must contain at most " + to_text(ang_hte_max_bytes) + " UTF-8 bytes")
        end
        _ang_validate_utf8_bytes(ang_hte_bytes)
        give back _ang_hex_encode_validated_bytes(ang_hte_bytes)
    end

    to _ang_encoded_fallback_key(value)
        // Encode a composed-key fallback payload with an explicit preflight
        // proving "~e" + 2*UTF-8-bytes fits the encoded-key/output cap before
        // any byte list or hex output is allocated. Accepts encoded inputs up
        // to ANG_MAX_ENCODED_KEY_CHARS (not just the public input cap).
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_efk_len to _ang_checked_length(value, "key")
        if text.starts_with(value, "~") then
            if ang_efk_len > ANG_MAX_ENCODED_KEY_CHARS then
                _ang_fail("key must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
            end
        else
            if ang_efk_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("key must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
            end
        end
        set ang_efk_max_bytes to math.floor((ANG_MAX_ENCODED_KEY_CHARS - 2) / 2)
        // Preflight proves size/UTF-8 without allocating the full hex string.
        set ang_efk_bytes_len to _ang_utf8_preflight(value, ANG_MAX_ENCODED_KEY_CHARS, ang_efk_max_bytes, "key output is too large")
        if _ang_saturating_add(2, _ang_saturating_mul(ang_efk_bytes_len, 2)) > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("key output is too large")
        end
        // Single encode pass (preflight already bounded size/UTF-8).
        set ang_efk_bytes to nothing
        try
            set ang_efk_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_efk_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        _ang_validate_utf8_bytes(ang_efk_bytes)
        give back "~e" + _ang_hex_encode_validated_bytes(ang_efk_bytes)
    end

    to _ang_codepoint_escape(cp)
        if not _ang_is_whole_number(cp) then
            _ang_fail("codepoint must be a whole scalar value")
        end
        if cp < 0 or cp > 1114111 then
            _ang_fail("codepoint must be a whole scalar value")
        end
        if cp >= 55296 and cp <= 57343 then
            _ang_fail("codepoint must be a whole scalar value")
        end
        give back _ang_format_codepoint_escape(cp)
    end

    to _ang_safe_error_text(value)
        if not is_text(value) then
            _ang_fail("error text must be text")
        end
        set ang_se_length to _ang_checked_length(value, "text")
        if ang_se_length > ANG_MAX_INPUT_CHARS then
            _ang_fail("error text is too long")
        end
        _ang_validate_text(value)
        set ang_se_cap to ang_se_length
        if ang_se_cap < 64 then
            set ang_se_cap to 64
        end
        set ang_se_safe to _ang_sanitize_error_text(value, ang_se_cap)
        if not is_text(ang_se_safe) then
            _ang_fail("text must be valid UTF-8")
        end
        give back ang_se_safe
    end

    to _ang_mode(options)
        _ang_check_options(options)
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
        set ang_cfm_label to _ang_label_text(label)
        set ang_cfm_mode to _ang_mode(options)
        if ang_cfm_mode is not "auto" and ang_cfm_mode is not expected then
            _ang_fail(ang_cfm_label + " supports only " + expected + " mode")
        end
        give back nothing
    end

    to _ang_checked_whole_count(value, label)
        set ang_cwc_label to _ang_label_text(label)
        if not _ang_is_whole_number(value) then
            _ang_fail(ang_cwc_label + " must be a whole number")
        end
        if value < 0 then
            _ang_fail(ang_cwc_label + " must not be negative")
        end
        if value is 0 then
            give back 0
        end
        give back math.floor(value)
    end

    to _ang_check_gram_budget(windows, label)
        set ang_cgb_label to _ang_label_text(label)
        set ang_cgb_windows to _ang_checked_whole_count(windows, ang_cgb_label + " windows")
        if ang_cgb_windows > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail(ang_cgb_label + " would produce too many n-grams")
        end
        give back ang_cgb_windows
    end

    to _ang_check_sep_budget(size, sep_length, label)
        set ang_csb_label to _ang_label_text(label)
        set ang_csb_size to _ang_size(size, "separator budget n")
        set ang_csb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_csb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if ang_csb_size > 1 and ang_csb_sep > 0 then
            if ang_csb_size - 1 > math.floor(ANG_MAX_OUTPUT_CHARS / ang_csb_sep) then
                _ang_fail(ang_csb_label + " output is too large")
            end
        end
        give back nothing
    end

    to _ang_sat_safe_floor(value)
        if not _ang_is_whole_number(value) or value < 0 then
            _ang_fail("budget arithmetic requires non-negative whole numbers")
        end
        if value is 0 then
            give back 0
        end
        give back math.floor(value)
    end

    to _ang_saturating_add(left, right)
        set ang_sa_left to _ang_sat_safe_floor(left)
        set ang_sa_right to _ang_sat_safe_floor(right)
        if ang_sa_left < 0 or ang_sa_right < 0 then
            _ang_fail("budget arithmetic requires non-negative whole numbers")
        end
        if ang_sa_left > ANG_MAX_SAFE_INTEGER - ang_sa_right then
            give back ANG_MAX_SAFE_INTEGER
        end
        give back ang_sa_left + ang_sa_right
    end

    to _ang_saturating_mul(left, right)
        set ang_sm_left to _ang_sat_safe_floor(left)
        set ang_sm_right to _ang_sat_safe_floor(right)
        if ang_sm_left < 0 or ang_sm_right < 0 then
            _ang_fail("budget arithmetic requires non-negative whole numbers")
        end
        if ang_sm_left is 0 or ang_sm_right is 0 then
            give back 0
        end
        if ang_sm_left > math.floor(ANG_MAX_SAFE_INTEGER / ang_sm_right) then
            give back ANG_MAX_SAFE_INTEGER
        end
        give back math.floor(ang_sm_left * ang_sm_right)
    end

    to _ang_enforce_flag(value)
        if value is not yes and value is not no then
            _ang_fail("enforce flag must be yes or no")
        end
        give back value
    end

    to _ang_structural_flag(value)
        if value is not yes and value is not no then
            _ang_fail("structural flag must be yes or no")
        end
        give back value
    end

    to _ang_add_encoded_part_decode_work(part, work)
        // Charge the full decode/validate/re-encode pipeline before any hex
        // decoding work runs. This mirrors the structural-part accounting.
        set ang_aepdw_work to _ang_checked_whole_count(work, "canonical work")
        if is_text(part) then
            set ang_aepdw_len to _ang_checked_length(part, "encoded key part")
            set ang_aepdw_work to _ang_saturating_add(ang_aepdw_work, _ang_saturating_add(_ang_saturating_mul(ang_aepdw_len, 10), 16))
        end
        give back ang_aepdw_work
    end

    to _ang_validate_canonical_hex_end(value, hex_end, value_len)
        if not _ang_is_whole_number(hex_end) then
            _ang_fail("key hex end must be a whole number between 2 and key length")
        end
        if hex_end < 2 or hex_end > value_len then
            _ang_fail("key hex end must be a whole number between 2 and key length")
        end
        give back math.floor(hex_end)
    end

    to _ang_validate_canonical_separator(separator)
        // Canonical decode paths share the full separator/joiner contract:
        // text type, length cap, UTF-8 validation, and unsafe-scalar rejection.
        give back _ang_validate_separator_text(separator)
    end

    to _ang_token_text(value, label)
        set ang_tt_label to _ang_label_text(label)
        if not is_text(value) then
            _ang_fail(ang_tt_label + " must be text")
        end
        set ang_tt_length to _ang_checked_length(value, ang_tt_label)
        if ang_tt_length is 0 then
            _ang_fail(ang_tt_label + " must not be empty")
        end
        if ang_tt_length > ANG_MAX_INPUT_CHARS then
            _ang_fail(ang_tt_label + " is too long")
        end
        _ang_validate_text(value)
        // Raw token payloads preserve all valid scalar values verbatim.
        // Unsafe control/format scalars are encoded as lowercase hex in any
        // emitted key by the key sanitization pipeline instead of rejecting
        // the caller's token text.
        give back value
    end

    to _ang_token_list(value, label)
        set ang_tl_label to _ang_label_text(label)
        set ang_tl_items to []
        if is_text(value) then
            _ang_require_text(value, ang_tl_label)
            set ang_tl_items to to_list(value)
        else if is_list(value) then
            set ang_tl_count to _ang_checked_length(value, ang_tl_label)
            if ang_tl_count > ANG_MAX_TOKENS then
                _ang_fail(ang_tl_label + " must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
            end
        else
            _ang_fail(ang_tl_label + " must be text or a list of tokens")
        end
        set ang_tl_out to []
        set ang_tl_total_chars to 0
        if is_list(value) then
            for each ang_tl_item in value
                set ang_tl_token to _ang_token_text(ang_tl_item, "tokens")
                set ang_tl_total_chars to ang_tl_total_chars + _ang_checked_length(ang_tl_token, "token")
                if ang_tl_total_chars > ANG_MAX_INPUT_CHARS then
                    _ang_fail(ang_tl_label + " contains too many token characters")
                end
                append("ang_tl_out", ang_tl_token)
            end
        else
            if length(ang_tl_items) > ANG_MAX_TOKENS then
                _ang_fail(ang_tl_label + " must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
            end
            for each ang_tl_item in ang_tl_items
                set ang_tl_token to _ang_token_text(ang_tl_item, "tokens")
                set ang_tl_total_chars to ang_tl_total_chars + _ang_checked_length(ang_tl_token, "token")
                if ang_tl_total_chars > ANG_MAX_INPUT_CHARS then
                    _ang_fail(ang_tl_label + " contains too many token characters")
                end
                append("ang_tl_out", ang_tl_token)
            end
        end
        give back ang_tl_out
    end

    to _ang_token_total_chars(tokens, label)
        set ang_ttc_label to _ang_label_text(label)
        if not is_list(tokens) then
            _ang_fail(ang_ttc_label + " tokens must be a list")
        end
        set ang_ttc_count to _ang_checked_length(tokens, ang_ttc_label + " tokens")
        if ang_ttc_count > ANG_MAX_TOKENS then
            _ang_fail(ang_ttc_label + " tokens must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        set ang_ttc_token_label to "tokens"
        if ang_ttc_label is "token output" then
            set ang_ttc_token_label to "token"
        end
        set ang_ttc_total to 0
        for each ang_ttc_item in tokens
            set ang_ttc_token to _ang_token_text(ang_ttc_item, ang_ttc_token_label)
            set ang_ttc_total to ang_ttc_total + _ang_checked_length(ang_ttc_token, "token")
            if ang_ttc_total > ANG_MAX_INPUT_CHARS then
                _ang_fail(ang_ttc_label + " tokens contain too many characters")
            end
        end
        give back ang_ttc_total
    end

    to _ang_lower_tokens(tokens)
        if not is_list(tokens) then
            _ang_fail("tokens must be a list")
        end
        if _ang_checked_length(tokens, "tokens") > ANG_MAX_TOKENS then
            _ang_fail("tokens must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        set ang_lt_out to []
        set ang_lt_input_total to 0
        set ang_lt_total to 0
        for each ang_lt_item in tokens
            if not is_text(ang_lt_item) then
                _ang_fail("tokens must be text")
            end
            set ang_lt_input_len to _ang_checked_length(ang_lt_item, "token")
            if ang_lt_input_len < 1 then
                _ang_fail("tokens must not be empty")
            end
            if ang_lt_input_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("token is too long")
            end
            set ang_lt_input_total to ang_lt_input_total + ang_lt_input_len
            if ang_lt_input_total > ANG_MAX_INPUT_CHARS then
                _ang_fail("tokens contain too many characters")
            end
            set ang_lt_lowered to nothing
            try
                set ang_lt_lowered to text.lowercase(ang_lt_item)
            catch problem
                _ang_fail("tokens could not be lowercased")
            end
            if not is_text(ang_lt_lowered) then
                _ang_fail("tokens could not be lowercased")
            end
            _ang_validate_text(ang_lt_lowered)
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

    to _ang_token_output_chars(tokens, size, sep_length)
        if not is_list(tokens) then
            _ang_fail("tokens must be a list")
        end
        set ang_toc_size to _ang_size(size, "token window size")
        set ang_toc_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_toc_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        set ang_toc_total to _ang_checked_length(tokens, "tokens")
        if ang_toc_total > ANG_MAX_TOKENS then
            _ang_fail("tokens must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        _ang_token_total_chars(tokens, "token output")
        set ang_toc_windows to ang_toc_total - ang_toc_size + 1
        if ang_toc_windows < 0 then
            set ang_toc_windows to 0
        end
        set ang_toc_chars to _ang_saturating_mul(_ang_saturating_mul(ang_toc_windows, ang_toc_size - 1), ang_toc_sep)
        set ang_toc_i to 0
        while ang_toc_i < ang_toc_total
            set ang_toc_token to tokens[ang_toc_i]
            if not is_text(ang_toc_token) then
                _ang_fail("token must be text")
            end
            set ang_toc_token_len to _ang_checked_length(ang_toc_token, "token")
            if ang_toc_token_len < 1 then
                _ang_fail("token must not be empty")
            end
            if ang_toc_token_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("token is too long")
            end
            set ang_toc_start to ang_toc_i - ang_toc_size + 1
            if ang_toc_start < 0 then
                set ang_toc_start to 0
            end
            set ang_toc_end to ang_toc_i
            set ang_toc_max_start to ang_toc_total - ang_toc_size
            if ang_toc_end > ang_toc_max_start then
                set ang_toc_end to ang_toc_max_start
            end
            if ang_toc_end >= ang_toc_start then
                set ang_toc_coverage to ang_toc_end - ang_toc_start + 1
                set ang_toc_chars to _ang_saturating_add(ang_toc_chars, _ang_saturating_mul(ang_toc_token_len, ang_toc_coverage))
            end
            set ang_toc_i to ang_toc_i + 1
        end
        give back ang_toc_chars
    end

    to _ang_check_token_budget(tokens, size, sep_length, label)
        set ang_ctb_label to _ang_label_text(label)
        if not is_list(tokens) then
            _ang_fail(ang_ctb_label + " tokens must be a list")
        end
        set ang_ctb_size to _ang_size(size, ang_ctb_label + " n")
        set ang_ctb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_ctb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_token_total_chars(tokens, ang_ctb_label)
        set ang_ctb_total to _ang_checked_length(tokens, ang_ctb_label + " tokens")
        if ang_ctb_size > ang_ctb_total then
            give back 0
        end
        set ang_ctb_windows to _ang_check_gram_budget(ang_ctb_total - ang_ctb_size + 1, ang_ctb_label)
        _ang_check_sep_budget(ang_ctb_size, ang_ctb_sep, ang_ctb_label)
        set ang_ctb_chars to _ang_token_output_chars(tokens, ang_ctb_size, ang_ctb_sep)
        if ang_ctb_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(ang_ctb_label + " output is too large")
        end
        give back ang_ctb_windows
    end

    to _ang_token_ngrams(tokens, size, joiner)
        set ang_tn_out to []
        set ang_tn_size to _ang_size(size, "word_ngrams n")
        if not is_list(tokens) then
            _ang_fail("word_ngrams tokens must be a list")
        end
        set ang_tn_valid_tokens to _ang_token_list(tokens, "word_ngrams tokens")
        set ang_tn_joiner_len to _ang_validate_separator_text(joiner)
        set ang_tn_total to _ang_checked_length(ang_tn_valid_tokens, "tokens")
        if ang_tn_size > ang_tn_total then
            give back ang_tn_out
        end
        _ang_check_token_budget(ang_tn_valid_tokens, ang_tn_size, ang_tn_joiner_len, "word_ngrams")
        set ang_tn_index to 0
        while ang_tn_index + ang_tn_size <= ang_tn_total
            set ang_tn_parts to []
            set ang_tn_offset to 0
            while ang_tn_offset < ang_tn_size
                append("ang_tn_parts", ang_tn_valid_tokens[ang_tn_index + ang_tn_offset])
                set ang_tn_offset to ang_tn_offset + 1
            end
            append("ang_tn_out", join(ang_tn_parts, joiner))
            set ang_tn_index to ang_tn_index + 1
        end
        give back ang_tn_out
    end

    constant ANG_UNICODE_VERSION to "18.0.0"
    // Grapheme/InCB/Extended_Pictographic range tables below are generated
    // from pinned Unicode 18.0.0 UCD files by tools/gen_unicode_tables.py.
    // InCB Linker/Consonant also include explicit documented legacy
    // compatibility extras for Gurmukhi/Tamil/Sinhala conjuncts.
    // Unicode 18.0.0 GCB=Control plus CR/LF (handled by GB4/GB5).
    constant ANG_GCB_CONTROL_RANGES to "00000000000031000012700001590000173000017300015640001564000615800061580008203000820300082060008207000823200082380008288000830300652790065279006552000655310078896007891100789120078912007891900789330113824011382701191550119162091750409175350917632091775909180000921599"
    to _ang_control_codepoint_ranges()
        // The live table is immutable text; decode a fresh list per call.
        give back _ang_decode_ranges(ANG_GCB_CONTROL_RANGES)
    end

    // Unicode 18.0.0 GCB=Prepend ranges.
    constant ANG_GCB_PREPEND_RANGES to "000153600015410001757000175700018070001807000219200021930002274000227400034060003406006982100698210069837006983700700820070083007060900706090071999007199900720010072001007232400723290073030007303000734740073474"
    // Unicode 18.0.0 GCB=Extend ranges.
    constant ANG_GCB_EXTEND_RANGES to "000076800008790001155000116100014250001469000147100014710001473000147400014760001477000147900014810001552000156200016110001631000164800016480001750000175600017590001764000176700017680001770000177300018090001809000184000018660001958000196800020270002035000204500020450002070000207300020750002083000208500020870002089000209300021370002139000219900022070002250000227300022750002306000236200023620002364000236400023690002376000238100023810002385000239100024020002403000243300024330002492000249200024940002494000249700025000002509000250900025190002519000253000025310002558000255800025610002562000262000026200002625000262600026310002632000263500026370002641000264100026720002673000267700026770002689000269000027480002748000275300027570002759000276000027650002765000278600027870002810000281500028170002817000287600028760002878000287900028810002884000289300028930002899000290300029140002915000294600029460003006000300600030080003008000302100030210003031000303100030720003072000307600030760003132000313200031340003136000314200031440003146000314900031570003158000317000031710003201000320100032600003260000326300032640003266000326600032700003272000327400032770003285000328600032980003299000332800033290003387000338800033900003390000339300033960003405000340500034150003415000342600034270003457000345700035300003530000353500035350003538000354000035420003542000355100035510003633000363300036360003642000365500036620003761000376100037640003772000378400037900003864000386500038930003893000389500038950003897000389700039530003966000396800039720003974000397500039810003991000399300040280004038000403800041410004144000414600041510004153000415400041570004158000418400041850004190000419200042090004212000422600042260004229000423000042370004237000425300042530004957000495900059060005909000593800059400005970000597100060020006003000606800060690006071000607700060860006086000608900060990006109000610900061550006157000615900061590006277000627800063130006313000643200064340006439000644000064500006450000645700064590006679000668000066830006683000674200067420006744000675000067520006752000675400067540006757000676400067710006780000678300067830006832000689600069120006915000696400069730006978000698000070190007027000704000070410007074000707700070800007085000714200071420007144000714500071490007149000715100071550007212000721900072220007223000737600073780007380000739200073940007400000740500074050007412000741200074160007417000761600076790008204000820400084000008432001150300115050011647001164700117440011775001233000123350012441001244200426070042610004261200426210042654004265500427360042737004301000430100043014004301400430190043019004304500430460043052004305200432040043205004323200432490043263004326300433020043309004333500433450043347004334700433920043394004344300434430043446004344900434520043453004345600434560043493004349300435610043566004356900435700043573004357400435870043587004359600435960043644004364400436960043696004369800437000043703004370400437100043711004371300437130043756004375700437660043766004400500440050044008004400800440130044013006428600642860065024006503900650560065071006543800654390066045006604500662720066272006642200664260068097006809900681010068102006810800681110068152006815400681590068159006832500683260068900006890300689690068973006929100692920069323006932700693600069375006944600694560069506006950900696330069633006968800697020069744006974400697470069748006975900697610069811006981400698170069818006982600698260069888006989000699270069931006993300699400070003007000300700160070017007007000700780070080007008000700890070092007009500700950070191007019300701960070199007020600702060070209007020900703670070367007037100703780070400007040100704590070460007046200704620070464007046400704770070477007048700704870070502007050800705120070516007058400705840070587007059200705940070594007059700705970070599007060100706060070608007061000706100070625007062600707120070719007072200707240070726007072600707500070750007083200708320070835007084000708420070842007084500708450070847007084800708500070851007108700710870071090007109300711000071101007110300711040071132007113300712190071226007122900712290071231007123200713390071339007134100713410071344007135100714530071453007145500714550071458007146100714630071467007172700717350071737007173800719840071984007199500719980072003007200300721480072151007215400721550072160007216000721930072202007224300722480072251007225400722630072263007227300722780072281007228300723300072342007234400723450072544007254400725460072548007255000725500072752007275800727600072765007276700727670072850007287100728740072880007288200728830072885007288600730090073014007301800730180073020007302100730230073029007303100730310073104007310500731090073109007311100731110073200007320000734590073460007347200734730073526007353000735360073538007356200735620078912007891200789190078933009039800904090090413009041500929120092916009297600929820094031009403100940950094098009418000941800094192009419301138210113822011852801185730118576011859801190790119080011914101191450119149011915401191630119170011917301191790119210011921301193620119364011937601193780119387011938801193910119391011942401194250121344012139801214030121452012146101214610121476012147601214990121503012150501215190122880012288601228880122904012290701229130122915012291601229180122922012302301230230123184012319001235660123566012362801236310124140012414301243980124399012464301246430124646012464601246540124655012466101246610125136012514201252520125258012799501279990917536091763109177600917999"
    // Unicode 18.0.0 GCB=SpacingMark ranges.
    constant ANG_GCB_SPACING_MARK_RANGES to "0002307000230700023630002363000236600023680002377000238000023820002383000243400024350002495000249600025030002504000250700025080002563000256300026220002624000269100026910002750000275200027610002761000276300027640002818000281900028800002880000288700028880002891000289200030070003007000300900030100003014000301600030180003020000307300030750003137000314000032020003203000326200032620003265000326500032670003268000331500033150003330000333100033910003392000339800034000003402000340400034580003459000353600035370003544000355000035700003571000363500036350003763000376300039020003903000396700039670004145000414500041550004156000418200041830004228000422800060700006070000607800060850006087000608800064350006438000644100064430006448000644900064510006456000668100066820006741000674100067430006743000676500067700006916000691600069740006977000704200070420007073000707300070780007079000714300071430007146000714800071500007150000720400072110007220000722100073930007393000741500074150043043004304400430470043047004313600431370043188004320300433460043346004339500433950043444004344500434500043451004345400434550043567004356800435710043572004359700435970043755004375500437580043759004376500437650044003004400400440060044007004400900440100044012004401200696320069632006963400696340069762006976200698080069810006981500698160069932006993200699570069958007001800700180070067007006900700790070079007009400700940070188007019000701940070195007036800703700070402007040300704630070463007046500704680070471007047200704750070476007049800704990070585007058600706020070602007060400706050070709007071100707200070721007072500707250070833007083400708410070841007084300708440070846007084600708490070849007108800710890071096007109900711020071102007121600712180071227007122800712300071230007134000713400071342007134300714540071454007146200714620071724007172600717360071736007198500719890071991007199200720000072000007200200720020072145007214700721560072159007216400721640072249007224900722790072280007234300723430072545007254500725490072549007255100725510072751007275100727660072766007287300728730072881007288100728840072884007309800731020073107007310800731100073110007346100734620073475007347500735240073525007353400735350090410009041200940330094087"
    // Unicode 18.0.0 GCB=L ranges.
    constant ANG_GCB_HANGUL_L_RANGES to "0004352000444700433600043388"
    // Unicode 18.0.0 GCB=V ranges.
    constant ANG_GCB_HANGUL_V_RANGES to "00044480004519005521600552380093539009353900935430093546"
    // Unicode 18.0.0 GCB=T ranges.
    constant ANG_GCB_HANGUL_T_RANGES to "0004520000460700552430055291"
    // Unicode 18.0.0 GCB=Regional_Indicator ranges.
    constant ANG_GCB_REGIONAL_INDICATOR_RANGES to "01274620127487"
    // Unicode 18.0.0 emoji-data.txt Extended_Pictographic ranges.
    constant ANG_EXTENDED_PICTOGRAPHIC_RANGES to "000016900001690000174000017400082520008252000826500082650008482000848200085050008505000859600086010008617000861800089860008987000900000090000009167000916700091930009203000920800092100009410000941000096420009643000965400096540009664000966400097230009726000972800097320009742000974200097450009745000974800097490009752000975200097570009757000976000097600009762000976300097660009766000977000097700009774000977500097840009786000979200097920009794000979400098000009811000982300098240009827000982700098290009830000983200098320009851000985100098540009855000987400098790009881000988100098830009884000988800098890009895000989500098980009899000990400099050009917000991800099240009925000992800099280009934000993500099370009937000993900099400009961000996200099680009973000997500099780009981000998100099860009986000998900099890009992000999700099990009999001000200100020010004001000400100060010006001001300100130010017001001700100240010024001003500100360010052001005200100550010055001006000100600010062001006200100670010069001007100100710010083001008400101330010135001014500101450010160001016000101750010175001054800105490011013001101500110350011036001108800110880011093001109300123360012336001234900123490012951001295100129530012953012698001269800127020012702301271240127135012715101271520127168012716801271830127184012722201272310127344012734501273580127359012737401273740127377012738601274070127461012748901275030127514012751401275350127535012753801275460127548012755101275610127583012759001277770127780012789101278940127895012789701278990127902012798401279870127989012799101279940128000012825301282550128317012832901283340128336012835901283670128368012837101283780128391012839101283940128397012840001284000128405012840601284200128421012842401284240128433012843401284440128444012845001284520128465012846701284760128478012848101284810128483012848301284880128488012849501284950128499012849901285060128591012864001287090128715012872201287250128741012874501287450128747012875201287550128767012898801290080129036012903901290960129103012911401291190129160012916701291980129199012921201292150129218012923101292410129279012929201293380129340012934901293510129535012962401296310129646012979101300480131069"
    // Unicode 18.0.0 InCB=Linker plus legacy Gurmukhi/Tamil/Sinhala linkers.
    constant ANG_INCB_LINKER_RANGES to "00023810002381000250900025090002637000263700027650002765000289300028930003021000302100031490003149000340500034050003530000353000041530004153000609800060980006752000675200069800006980000708300070830007413000741400434560043456004376600437660068159006815900699390069939007060800706080071998007199800722500072250007226300722630072345007234500735380073538"
    // Unicode 18.0.0 InCB=Consonant plus legacy Gurmukhi/Tamil/Sinhala consonants.
    constant ANG_INCB_CONSONANT_RANGES to "000232500023610002392000239900024240002431000245300024720002474000248000024820002482000248600024890002524000252500025270002527000254400025450002581000261700027090002728000273000027360002738000273900027410002745000280900028090002837000285600028580002864000286600028670002869000287300029080002909000291100029110002929000292900029650003001000309300031120003114000312900031600003162000334900033860003482000350500035070003515000351700035170003520000352600040960004138000415900041590004176000418100041860004189000419300041930004197000419800042060004208000421300042250004238000423800060160006067000668800067400006923000692400069310006963000698100069880007043000707200070860007087000709900071010043401004340300434070043442004348800434920043495004350300435140043518004361600436310043633004363500436420043642004364600436470043744004375400439680043994006809600680960068112006811500681170068119006812100681490069891006992600699560069956006995900699590070528007053700705390070539007054200705420070544007058100719360071942007194500719450071948007195500719570071958007196000719830072192007219200722030072242007227200722720072284007232300724580072458007320100732010073476007348800734900073523"
    // Unicode 18.0.0 InCB=Extend (includes ZWJ U+200D; ZWNJ U+200C is GCB=Extend only).
    constant ANG_INCB_EXTEND_RANGES to "0000768000087900011550001161000142500014690001471000147100014730001474000147600014770001479000148100015520001562000161100016310001648000164800017500001756000175900017640001767000176800017700001773000180900018090001840000186600019580001968000202700020350002045000204500020700002073000207500020830002085000208700020890002093000213700021390002199000220700022500002273000227500023060002362000236200023640002364000236900023760002385000239100024020002403000243300024330002492000249200024940002494000249700025000002519000251900025300002531000255800025580002561000256200026200002620000262500026260002631000263200026350002637000264100026410002672000267300026770002677000268900026900002748000274800027530002757000275900027600002786000278700028100002815000281700028170002876000287600028780002879000288100028840002899000290300029140002915000294600029460003006000300600030080003008000302100030210003031000303100030720003072000307600030760003132000313200031340003136000314200031440003146000314800031570003158000317000031710003201000320100032600003260000326300032640003266000326600032700003272000327400032770003285000328600032980003299000332800033290003387000338800033900003390000339300033960003415000341500034260003427000345700034570003530000353000035350003535000353800035400003542000354200035510003551000363300036330003636000364200036550003662000376100037610003764000377200037840003790000386400038650003893000389300038950003895000389700038970003953000396600039680003972000397400039750003981000399100039930004028000403800040380004141000414400041460004151000415400041540004157000415800041840004185000419000041920004209000421200042260004226000422900042300004237000423700042530004253000495700049590005906000590900059380005940000597000059710006002000600300060680006069000607100060770006086000608600060890006097000609900060990006109000610900061550006157000615900061590006277000627800063130006313000643200064340006439000644000064500006450000645700064590006679000668000066830006683000674200067420006744000675000067540006754000675700067640006771000678000067830006783000683200068960006912000691500069640006973000697800069790007019000702700070400007041000707400070770007080000708200070840007085000714200071420007144000714500071490007149000715100071550007212000721900072220007223000737600073780007380000739200073940007400000740500074050007412000741200074160007417000761600076790008205000820500084000008432001150300115050011647001164700117440011775001233000123350012441001244200426070042610004261200426210042654004265500427360042737004301000430100043014004301400430190043019004304500430460043052004305200432040043205004323200432490043263004326300433020043309004333500433450043347004334700433920043394004344300434430043446004344900434520043453004349300434930043561004356600435690043570004357300435740043587004358700435960043596004364400436440043696004369600436980043700004370300437040043710004371100437130043713004375600437570044005004400500440080044008004401300440130064286006428600650240065039006505600650710065438006543900660450066045006627200662720066422006642600680970068099006810100681020068108006811100681520068154006832500683260068900006890300689690068973006929100692920069323006932700693600069375006944600694560069506006950900696330069633006968800697020069744006974400697470069748006975900697610069811006981400698170069818006982600698260069888006989000699270069931006993300699380069940006994000700030070003007001600700170070070007007800700800070080007008900700920070095007009500701910070193007019600701990070206007020600702090070209007036700703670070371007037800704000070401007045900704600070462007046200704640070464007047700704770070487007048700705020070508007051200705160070584007058400705870070592007059400705940070597007059700705990070601007060600706070070610007061000706250070626007071200707190070722007072400707260070726007075000707500070832007083200708350070840007084200708420070845007084500708470070848007085000708510071087007108700710900071093007110000711010071103007110400711320071133007121900712260071229007122900712310071232007133900713390071341007134100713440071351007145300714530071455007145500714580071461007146300714670071727007173500717370071738007198400719840071995007199700720030072003007214800721510072154007215500721600072160007219300722020072243007224800722510072254007227300722780072281007228300723300072342007234400723440072544007254400725460072548007255000725500072752007275800727600072765007276700727670072850007287100728740072880007288200728830072885007288600730090073014007301800730180073020007302100730230073029007303100730310073104007310500731090073109007311100731110073200007320000734590073460007347200734730073526007353000735360073537007356200735620078912007891200789190078933009039800904090090413009041500929120092916009297600929820094031009403100940950094098009418000941800094192009419301138210113822011852801185730118576011859801190790119080011914101191450119149011915401191630119170011917301191790119210011921301193620119364011937601193780119387011938801193910119391011942401194250121344012139801214030121452012146101214610121476012147601214990121503012150501215190122880012288601228880122904012290701229130122915012291601229180122922012302301230230123184012319001235660123566012362801236310124140012414301243980124399012464301246430124646012464601246540124655012466101246610125136012514201252520125258012799501279990917536091763109177600917999"

    to _ang_is_regional_indicator(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_REGIONAL_INDICATOR_RANGES, cp)
    end

    to _ang_is_extend_codepoint(cp)
        // GCB=Extend plus ZWJ (GB9 attaches both to the preceding cluster).
        if _ang_ranges_contains_encoded_trusted(ANG_GCB_EXTEND_RANGES, cp) then
            give back yes
        end
        if _ang_is_whole_number(cp) and cp is 8205 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_l(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_HANGUL_L_RANGES, cp)
    end

    to _ang_is_hangul_v(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_HANGUL_V_RANGES, cp)
    end

    to _ang_is_hangul_t(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_HANGUL_T_RANGES, cp)
    end

    to _ang_is_hangul_lv(cp)
        if not _ang_is_whole_number(cp) then
            give back _ang_fail_codepoint_scalar()
        end
        give back cp >= 44032 and cp <= 55203 and (cp - 44032) % 28 is 0
    end

    to _ang_is_hangul_lvt(cp)
        if not _ang_is_whole_number(cp) then
            give back _ang_fail_codepoint_scalar()
        end
        give back cp >= 44032 and cp <= 55203 and (cp - 44032) % 28 is not 0
    end

    to _ang_should_attach_hangul(prev_cp, cp)
        if not _ang_is_whole_number(prev_cp) or not _ang_is_whole_number(cp) then
            give back _ang_fail_codepoint_scalar()
        end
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
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_CONTROL_RANGES, cp)
    end

    to _ang_is_spacing_mark_codepoint(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_SPACING_MARK_RANGES, cp)
    end

    to _ang_is_extended_pictographic(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_EXTENDED_PICTOGRAPHIC_RANGES, cp)
    end

    to _ang_is_prepend_codepoint(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_GCB_PREPEND_RANGES, cp)
    end

    to _ang_is_incb_linker(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_INCB_LINKER_RANGES, cp)
    end

    to _ang_is_incb_consonant(cp)
        give back _ang_ranges_contains_encoded_trusted(ANG_INCB_CONSONANT_RANGES, cp)
    end

    to _ang_is_incb_extend_codepoint(cp)
        // Linkers are tracked as their own GB9c state; ZWNJ/ZWJ extend the state.
        if _ang_ranges_contains_encoded_trusted(ANG_INCB_LINKER_RANGES, cp) then
            give back no
        end
        give back _ang_ranges_contains_encoded_trusted(ANG_INCB_EXTEND_RANGES, cp)
    end

    to _ang_grapheme_class(cp)
        if not _ang_is_whole_number(cp) then
            give back _ang_fail_codepoint_scalar()
        end
        // Per-codepoint grapheme properties computed once and cached locally
        // by the splitter, keeping long mixed Unicode inputs within the VM
        // step budget while preserving the exact Unicode tables above.
        set ang_gc_hl to _ang_is_hangul_l(cp)
        set ang_gc_hv to _ang_is_hangul_v(cp)
        set ang_gc_ht to _ang_is_hangul_t(cp)
        give back {
            control: _ang_is_control_codepoint(cp),
            prepend: _ang_is_prepend_codepoint(cp),
            extend: _ang_is_extend_codepoint(cp),
            spacing: _ang_is_spacing_mark_codepoint(cp),
            extpict: _ang_is_extended_pictographic(cp),
            ri: _ang_is_regional_indicator(cp),
            incb_cons: _ang_is_incb_consonant(cp),
            incb_linker: _ang_is_incb_linker(cp),
            incb_extend: _ang_is_incb_extend_codepoint(cp),
            hl: ang_gc_hl,
            hv: ang_gc_hv,
            ht: ang_gc_ht,
            hlv: _ang_is_hangul_lv(cp),
            hlvt: _ang_is_hangul_lvt(cp)
        }
    end

    to _ang_graphemes_validated_label(value, label)
        set ang_gr_valid_label to _ang_label_text(label)
        _ang_require_text(value, ang_gr_valid_label)
        set ang_gr_out to []
        set ang_gr_length to _ang_checked_length(value, ang_gr_valid_label)
        if ang_gr_length is 0 then
            give back ang_gr_out
        end
        set ang_gr_raw to nothing
        try
            set ang_gr_raw to regex.split(value, "")
        catch problem
            _ang_fail("text contains an invalid scalar value")
        end
        if not is_list(ang_gr_raw) then
            _ang_fail("text contains an invalid scalar value")
        end
        // Fast path for pure CJK unified ideographs: every scalar has
        // Grapheme_Cluster_Break=Other and can never combine with a neighbor,
        // so each non-empty split token is its own cluster. This avoids the
        // per-codepoint property cache walk for large CJK tables.
        if regex.is_match(value, "\\A[\\u4E00-\\u9FFF]+\\z") then
            set ang_gr_cjk_index to 0
            set ang_gr_cjk_count to length(ang_gr_raw)
            while ang_gr_cjk_index < ang_gr_cjk_count
                set ang_gr_cjk_char to ang_gr_raw[ang_gr_cjk_index]
                if ang_gr_cjk_char is not "" then
                    append("ang_gr_out", ang_gr_cjk_char)
                end
                set ang_gr_cjk_index to ang_gr_cjk_index + 1
            end
            give back ang_gr_out
        end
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
        set ang_gr_cps to []
        set ang_gr_scan_bytes to nothing
        try
            set ang_gr_scan_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_gr_scan_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        set ang_gr_scan_index to 0
        set ang_gr_scan_count to length(ang_gr_scan_bytes)
        while ang_gr_scan_index < ang_gr_scan_count
            set ang_gr_scan_b0 to ang_gr_scan_bytes[ang_gr_scan_index]
            set ang_gr_scan_cp to 0
            if ang_gr_scan_b0 < 128 then
                set ang_gr_scan_cp to ang_gr_scan_b0
                set ang_gr_scan_index to ang_gr_scan_index + 1
            else if ang_gr_scan_b0 < 224 then
                set ang_gr_scan_cp to (ang_gr_scan_b0 - 192) * 64 + (ang_gr_scan_bytes[ang_gr_scan_index + 1] - 128)
                set ang_gr_scan_index to ang_gr_scan_index + 2
            else if ang_gr_scan_b0 < 240 then
                set ang_gr_scan_cp to (ang_gr_scan_b0 - 224) * 4096 + (ang_gr_scan_bytes[ang_gr_scan_index + 1] - 128) * 64 + (ang_gr_scan_bytes[ang_gr_scan_index + 2] - 128)
                set ang_gr_scan_index to ang_gr_scan_index + 3
            else
                set ang_gr_scan_cp to (ang_gr_scan_b0 - 240) * 262144 + (ang_gr_scan_bytes[ang_gr_scan_index + 1] - 128) * 4096 + (ang_gr_scan_bytes[ang_gr_scan_index + 2] - 128) * 64 + (ang_gr_scan_bytes[ang_gr_scan_index + 3] - 128)
                set ang_gr_scan_index to ang_gr_scan_index + 4
            end
            append("ang_gr_cps", ang_gr_scan_cp)
        end
        if ang_gr_scan_index is not ang_gr_scan_count then
            _ang_fail("text contains an invalid scalar value")
        end
        // Normalize the split into single-scalar tokens and prove exact
        // alignment with the byte-decoded codepoint walk before indexing.
        set ang_gr_chars to []
        set ang_gr_raw_count to length(ang_gr_raw)
        set ang_gr_raw_index to 0
        while ang_gr_raw_index < ang_gr_raw_count
            set ang_gr_raw_char to ang_gr_raw[ang_gr_raw_index]
            if ang_gr_raw_char is not "" then
                append("ang_gr_chars", ang_gr_raw_char)
            end
            set ang_gr_raw_index to ang_gr_raw_index + 1
        end
        if length(ang_gr_chars) is not length(ang_gr_cps) then
            _ang_fail("text contains an invalid scalar value")
        end
        set ang_gr_chars_count to length(ang_gr_chars)
        if ang_gr_chars_count is not length(ang_gr_cps) then
            _ang_fail("text contains an invalid scalar value")
        end
        set ang_gr_join_ok to yes
        try
            if join(ang_gr_chars, "") is not value then
                set ang_gr_join_ok to no
            end
        catch problem
            set ang_gr_join_ok to no
        end
        if not ang_gr_join_ok then
            _ang_fail("text contains an invalid scalar value")
        end
        // Deterministic work budget for the non-fast-path grapheme walk.
        // Every scalar pays a small validation/alignment charge, and every
        // uncached scalar classification pays the worst-case cost of the
        // multi-table binary searches in _ang_grapheme_class. This bounds
        // adversarial near-limit mixed Unicode without penalizing repeated or
        // fast-path text.
        set ang_gr_work to _ang_saturating_mul(ang_gr_chars_count, ANG_GRAPHEME_BASE_WORK)
        if ang_gr_work > ANG_MAX_GRAPHEME_WORK then
            _ang_fail(ang_gr_valid_label + " grapheme segmentation exceeds work budget")
        end
        // Also bound total per-scalar loop steps to keep worst-case scans
        // deterministic even when every scalar is a cheap cached classification.
        if ang_gr_chars_count > ANG_MAX_GRAPHEME_WORK then
            _ang_fail(ang_gr_valid_label + " grapheme segmentation exceeds work budget")
        end
        set ang_gr_class_cache to collections.defaultdict(nothing)
        set ang_gr_parts to []
        set ang_gr_has_current to no
        set ang_gr_prev_cp to -1
        set ang_gr_prev_class to {control: no, prepend: no, extend: no, spacing: no, extpict: no, ri: no, incb_cons: no, incb_linker: no, incb_extend: no, hl: no, hv: no, ht: no, hlv: no, hlvt: no}
        set ang_gr_cached_cp to -1
        set ang_gr_cached_class to ang_gr_prev_class
        set ang_gr_join_next to no
        set ang_gr_extpict to no
        set ang_gr_incb_cons to no
        set ang_gr_incb_linker to no
        set ang_gr_ri_count to 0
        set ang_gr_index to 0
        set ang_gr_cp_index to 0
        set ang_gr_count to length(ang_gr_chars)
        while ang_gr_index < ang_gr_count
            set ang_gr_char to ang_gr_chars[ang_gr_index]
            if ang_gr_char is not "" then
                set ang_gr_work to _ang_saturating_add(ang_gr_work, 1)
                if ang_gr_work > ANG_MAX_GRAPHEME_WORK then
                    _ang_fail(ang_gr_valid_label + " grapheme segmentation exceeds work budget")
                end
                set ang_gr_cp to ang_gr_cps[ang_gr_cp_index]
                set ang_gr_cp_index to ang_gr_cp_index + 1
                if ang_gr_cp is ang_gr_cached_cp then
                    set ang_gr_class to ang_gr_cached_class
                else
                    set ang_gr_cache_key to to_text(ang_gr_cp)
                    set ang_gr_cache_hit to collections.get(ang_gr_class_cache, ang_gr_cache_key)
                    set ang_gr_class to ang_gr_cache_hit.value
                    if ang_gr_class is nothing then
                        set ang_gr_work to _ang_saturating_add(ang_gr_work, ANG_GRAPHEME_CLASS_WORK)
                        if ang_gr_work > ANG_MAX_GRAPHEME_WORK then
                            _ang_fail(ang_gr_valid_label + " grapheme segmentation exceeds work budget")
                        end
                        set ang_gr_class to _ang_grapheme_class(ang_gr_cp)
                        set ang_gr_class_cache to collections.put(ang_gr_class_cache, ang_gr_cache_key, ang_gr_class)
                    end
                    set ang_gr_cached_cp to ang_gr_cp
                    set ang_gr_cached_class to ang_gr_class
                end
                // U+4E00..U+9FFF are Grapheme_Cluster_Break=Other: each starts
                // a fresh cluster, except GB9b keeps it attached after Prepend.
                if ang_gr_cp >= 19968 and ang_gr_cp <= 40959 and not (ang_gr_has_current and ang_gr_prev_class.prepend) then
                    if ang_gr_has_current then
                        if length(ang_gr_parts) is 1 then
                            append("ang_gr_out", ang_gr_parts[0])
                        else
                            append("ang_gr_out", join(ang_gr_parts, ""))
                        end
                    end
                    set ang_gr_parts to [ang_gr_char]
                    set ang_gr_has_current to yes
                    set ang_gr_ri_count to 0
                    set ang_gr_prev_cp to ang_gr_cp
                    set ang_gr_prev_class to ang_gr_class
                    set ang_gr_join_next to no
                    set ang_gr_extpict to no
                    set ang_gr_incb_cons to no
                    set ang_gr_incb_linker to no
                else if not ang_gr_has_current then
                    set ang_gr_parts to [ang_gr_char]
                    set ang_gr_has_current to yes
                    if ang_gr_class.ri then
                        set ang_gr_ri_count to 1
                    else
                        set ang_gr_ri_count to 0
                    end
                    set ang_gr_prev_cp to ang_gr_cp
                    set ang_gr_prev_class to ang_gr_class
                    set ang_gr_join_next to no
                    set ang_gr_extpict to ang_gr_class.extpict
                    set ang_gr_incb_cons to ang_gr_class.incb_cons
                    // A fresh cluster can only arm linker state after a
                    // leading InCB Consonant; a leading linker stays unarmed.
                    set ang_gr_incb_linker to no
                else
                    set ang_gr_attach to no
                    if ang_gr_prev_cp is 13 and ang_gr_cp is 10 then
                        set ang_gr_attach to yes
                    else if ang_gr_prev_class.control then
                        set ang_gr_attach to no
                    else if ang_gr_class.control then
                        set ang_gr_attach to no
                    else if ang_gr_join_next and ang_gr_class.extpict then
                        set ang_gr_attach to yes
                    else if ang_gr_class.extend then
                        set ang_gr_attach to yes
                    else if ang_gr_class.spacing then
                        set ang_gr_attach to yes
                    else if ang_gr_prev_class.prepend then
                        set ang_gr_attach to yes
                    else if ang_gr_class.incb_cons and ang_gr_incb_linker then
                        set ang_gr_attach to yes
                    else if ang_gr_prev_class.hl then
                        if ang_gr_class.hl or ang_gr_class.hv or ang_gr_class.hlv or ang_gr_class.hlvt then
                            set ang_gr_attach to yes
                        end
                    else if ang_gr_prev_class.hlv or ang_gr_prev_class.hv then
                        if ang_gr_class.hv or ang_gr_class.ht then
                            set ang_gr_attach to yes
                        end
                    else if ang_gr_prev_class.hlvt or ang_gr_prev_class.ht then
                        if ang_gr_class.ht then
                            set ang_gr_attach to yes
                        end
                    else if ang_gr_class.ri and ang_gr_prev_class.ri and ang_gr_ri_count % 2 is 1 then
                        set ang_gr_attach to yes
                    end
                    if ang_gr_attach then
                        append("ang_gr_parts", ang_gr_char)
                        if ang_gr_class.ri then
                            set ang_gr_ri_count to ang_gr_ri_count + 1
                        else if not ang_gr_class.extend and ang_gr_cp is not 8205 then
                            set ang_gr_ri_count to 0
                        end
                        if ang_gr_cp is 8205 then
                            set ang_gr_join_next to ang_gr_extpict
                            set ang_gr_extpict to no
                        else if ang_gr_class.extpict then
                            set ang_gr_extpict to yes
                            set ang_gr_join_next to no
                        else if ang_gr_class.extend then
                            set ang_gr_join_next to no
                        else
                            set ang_gr_extpict to no
                            set ang_gr_join_next to no
                        end
                        if ang_gr_class.incb_cons then
                            set ang_gr_incb_cons to yes
                            set ang_gr_incb_linker to no
                        else if ang_gr_class.incb_linker then
                            // GB9c arms linker state only inside a sequence
                            // that already began with an InCB Consonant.
                            if ang_gr_incb_cons then
                                set ang_gr_incb_linker to yes
                            else
                                set ang_gr_incb_linker to no
                            end
                        else if ang_gr_class.incb_extend then
                            // preserve Indic conjunct state across extenders
                        else
                            set ang_gr_incb_cons to no
                            set ang_gr_incb_linker to no
                        end
                    else
                        if length(ang_gr_parts) is 1 then
                            append("ang_gr_out", ang_gr_parts[0])
                        else
                            append("ang_gr_out", join(ang_gr_parts, ""))
                        end
                        set ang_gr_parts to [ang_gr_char]
                        if ang_gr_class.ri then
                            set ang_gr_ri_count to 1
                        else
                            set ang_gr_ri_count to 0
                        end
                        set ang_gr_join_next to no
                        set ang_gr_extpict to ang_gr_class.extpict
                        set ang_gr_incb_cons to ang_gr_class.incb_cons
                        set ang_gr_incb_linker to no
                    end
                    set ang_gr_prev_cp to ang_gr_cp
                    set ang_gr_prev_class to ang_gr_class
                end
            end
            set ang_gr_index to ang_gr_index + 1
        end
        if ang_gr_has_current then
            if length(ang_gr_parts) is 1 then
                append("ang_gr_out", ang_gr_parts[0])
            else
                append("ang_gr_out", join(ang_gr_parts, ""))
            end
        end
        if ang_gr_cp_index is not length(ang_gr_cps) then
            _ang_fail("text contains an invalid scalar value")
        end
        give back ang_gr_out
    end

    to _ang_graphemes(value)
        give back _ang_graphemes_validated(value)
    end

    to _ang_graphemes_validated(value)
        give back _ang_graphemes_validated_label(value, "text")
    end

    to _ang_char_ngrams(text_value, size, options)
        _ang_check_options(options)
        _ang_check_function_mode(options, "char", "char_ngrams")
        _ang_separator(options)
        if not is_text(text_value) then
            _ang_fail("char_ngrams text must be text")
        end
        set ang_cc_size to _ang_size(size, "char_ngrams n")
        set ang_cc_text to text_value
        if _ang_lower(options) then
            set ang_cc_text to _ang_require_text(text_value, "char_ngrams text")
            set ang_cc_lowered to nothing
            try
                set ang_cc_lowered to text.lowercase(ang_cc_text)
            catch problem
                _ang_fail("char_ngrams text could not be lowercased")
            end
            if not is_text(ang_cc_lowered) then
                _ang_fail("char_ngrams text could not be lowercased")
            end
            set ang_cc_text to ang_cc_lowered
        end
        _ang_require_text(ang_cc_text, "char_ngrams text")
        set ang_cc_scalar_count to length(ang_cc_text)
        if ang_cc_size > ang_cc_scalar_count then
            give back []
        end
        // Fast path for text whose scalars each form exactly one grapheme
        // cluster (ASCII without CRLF pairs, or a pure CJK run). Compute the
        // output budget before allocating any cluster or result lists.
        set ang_cc_flat_clusters to no
        if regex.is_match(ang_cc_text, "\\A[\\x00-\\x7F]*\\z") then
            if not text.contains(ang_cc_text, "\r\n") then
                set ang_cc_flat_clusters to yes
            end
        else if regex.is_match(ang_cc_text, "\\A[\\u4E00-\\u9FFF]+\\z") then
            set ang_cc_flat_clusters to yes
        end
        if ang_cc_flat_clusters then
            set ang_cc_flat_windows to ang_cc_scalar_count - ang_cc_size + 1
            if ang_cc_flat_windows > math.floor(ANG_MAX_OUTPUT_CHARS / ang_cc_size) then
                _ang_fail("char_ngrams output is too large")
            end
            set ang_cc_flat_out to []
            set ang_cc_flat_index to 0
            while ang_cc_flat_index < ang_cc_flat_windows
                append("ang_cc_flat_out", text.slice(ang_cc_text, ang_cc_flat_index, ang_cc_size))
                set ang_cc_flat_index to ang_cc_flat_index + 1
            end
            give back ang_cc_flat_out
        end
        set ang_cc_clusters to _ang_graphemes_validated_label(ang_cc_text, "char_ngrams text")
        set ang_cc_total to length(ang_cc_clusters)
        set ang_cc_out to []
        if ang_cc_size > ang_cc_total then
            give back ang_cc_out
        end
        set ang_cc_windows to ang_cc_total - ang_cc_size + 1
        // Clusters were produced by the validated grapheme splitter; compute
        // their window coverage inline without re-validating every cluster.
        set ang_cc_output_chars to 0
        set ang_cc_calc_index to 0
        while ang_cc_calc_index < ang_cc_total
            set ang_cc_calc_start to ang_cc_calc_index - ang_cc_size + 1
            if ang_cc_calc_start < 0 then
                set ang_cc_calc_start to 0
            end
            set ang_cc_calc_end to ang_cc_calc_index
            set ang_cc_calc_max to ang_cc_total - ang_cc_size
            if ang_cc_calc_end > ang_cc_calc_max then
                set ang_cc_calc_end to ang_cc_calc_max
            end
            if ang_cc_calc_end >= ang_cc_calc_start then
                set ang_cc_calc_cov to ang_cc_calc_end - ang_cc_calc_start + 1
                set ang_cc_cluster_chars to length(ang_cc_clusters[ang_cc_calc_index])
                // Saturate-free exact accounting: both factors are bounded
                // below the threshold before multiplying, so the product stays
                // well within safe-integer precision.
                if ang_cc_cluster_chars > ANG_MAX_OUTPUT_CHARS or ang_cc_calc_cov > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("char_ngrams output is too large")
                end
                set ang_cc_term to ang_cc_cluster_chars * ang_cc_calc_cov
                if ang_cc_term > ANG_MAX_OUTPUT_CHARS - ang_cc_output_chars then
                    _ang_fail("char_ngrams output is too large")
                end
                set ang_cc_output_chars to ang_cc_output_chars + ang_cc_term
            end
            set ang_cc_calc_index to ang_cc_calc_index + 1
        end
        set ang_cc_index to 0
        while ang_cc_index + ang_cc_size <= ang_cc_total
            set ang_cc_parts to []
            set ang_cc_offset to 0
            while ang_cc_offset < ang_cc_size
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
        set ang_cn_n to n
        if ang_cn_n is nothing then
            set ang_cn_n to 2
        end
        give back _ang_char_ngrams(value, ang_cn_n, options)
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

    to _ang_has_unsafe_key_char(value)
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_huk_length to _ang_checked_length(value, "key")
        if ang_huk_length > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is too long")
        end
        give back _ang_text_has_unsafe_bytes(value)
    end

    to _ang_is_reserved_key(value)
        if not is_text(value) then
            give back no
        end
        // Explicit immutable comparisons avoid any mutable shared reserved
        // table that could otherwise be tampered with in place.
        give back value is "index" or value is "count" or value is "_fields" or value is "_asdict" or value is "_replace" or value is "_make"
    end

    to _ang_split_key_literal(value, separator)
        // Split validated text on a single literal separator character.
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_skl_len to _ang_checked_length(value, "key")
        if ang_skl_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is too long")
        end
        _ang_validate_text(value)
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        set ang_skl_sep_len to _ang_checked_length(separator, "separator")
        if ang_skl_sep_len > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if ang_skl_sep_len is not 1 then
            _ang_fail("separator must be a single character")
        end
        _ang_validate_separator_text(separator)
        if ang_skl_len is 0 then
            give back [""]
        end
        set ang_skl_parts to nothing
        try
            set ang_skl_parts to text.split(value, separator)
        catch problem
            _ang_fail("key could not be split")
        end
        if not is_list(ang_skl_parts) then
            _ang_fail("key could not be split")
        end
        give back ang_skl_parts
    end

    to _ang_decode_lower_hex_bytes(raw_bytes, start_index, hex_length)
        if not is_list(raw_bytes) then
            _ang_fail("encoded key bytes must be a list")
        end
        if not _ang_is_whole_number(start_index) or not _ang_is_whole_number(hex_length) then
            _ang_fail("encoded key bounds must be whole numbers")
        end
        set ang_dlh_raw_len to _ang_checked_length(raw_bytes, "encoded key bytes")
        if ang_dlh_raw_len > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("encoded key bytes must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " values")
        end
        if start_index < 0 or hex_length < 0 then
            _ang_fail("encoded key bounds must not be negative")
        end
        if start_index > ANG_MAX_ENCODED_KEY_CHARS or hex_length > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("encoded key bounds must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " values")
        end
        if hex_length % 2 is not 0 then
            give back nothing
        end
        if start_index + hex_length > ang_dlh_raw_len then
            give back nothing
        end
        set ang_dlh_out to []
        set ang_dlh_i to 0
        while ang_dlh_i < hex_length
            set ang_dlh_b0 to raw_bytes[start_index + ang_dlh_i]
            set ang_dlh_b1 to raw_bytes[start_index + ang_dlh_i + 1]
            if not is_number(ang_dlh_b0) or ang_dlh_b0 is not ang_dlh_b0 or ang_dlh_b0 < 0 or ang_dlh_b0 > 255 or ang_dlh_b0 is not math.floor(ang_dlh_b0) then
                _ang_fail("encoded key bytes must be whole numbers between 0 and 255")
            end
            if not is_number(ang_dlh_b1) or ang_dlh_b1 is not ang_dlh_b1 or ang_dlh_b1 < 0 or ang_dlh_b1 > 255 or ang_dlh_b1 is not math.floor(ang_dlh_b1) then
                _ang_fail("encoded key bytes must be whole numbers between 0 and 255")
            end
            set ang_dlh_hi to -1
            set ang_dlh_lo to -1
            if ang_dlh_b0 >= 48 and ang_dlh_b0 <= 57 then
                set ang_dlh_hi to ang_dlh_b0 - 48
            else if ang_dlh_b0 >= 97 and ang_dlh_b0 <= 102 then
                set ang_dlh_hi to ang_dlh_b0 - 87
            end
            if ang_dlh_b1 >= 48 and ang_dlh_b1 <= 57 then
                set ang_dlh_lo to ang_dlh_b1 - 48
            else if ang_dlh_b1 >= 97 and ang_dlh_b1 <= 102 then
                set ang_dlh_lo to ang_dlh_b1 - 87
            end
            if ang_dlh_hi < 0 or ang_dlh_lo < 0 then
                give back nothing
            end
            append("ang_dlh_out", ang_dlh_hi * 16 + ang_dlh_lo)
            set ang_dlh_i to ang_dlh_i + 2
        end
        give back ang_dlh_out
    end

    to _ang_hex_token_text(hex_value)
        // Decode lowercase UTF-8 hex bytes into text or return nothing.
        if not is_text(hex_value) then
            _ang_fail("encoded key hex must be text")
        end
        set ang_htt_len to _ang_checked_length(hex_value, "encoded key hex")
        if ang_htt_len > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("encoded key hex must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
        end
        _ang_validate_utf8_limited(hex_value, ANG_MAX_ENCODED_KEY_CHARS)
        if ang_htt_len % 2 is not 0 then
            give back nothing
        end
        set ang_htt_raw to nothing
        try
            set ang_htt_raw to bytes.from_text(hex_value)
        catch problem
            give back nothing
        end
        if not is_list(ang_htt_raw) then
            give back nothing
        end
        if length(ang_htt_raw) is not ang_htt_len then
            give back nothing
        end
        set ang_htt_bytes to _ang_decode_lower_hex_bytes(ang_htt_raw, 0, ang_htt_len)
        if ang_htt_bytes is nothing then
            give back nothing
        end
        set ang_htt_text to nothing
        try
            _ang_validate_utf8_bytes(ang_htt_bytes)
            set ang_htt_text to bytes.text(ang_htt_bytes)
        catch problem
            give back nothing
        end
        if not is_text(ang_htt_text) then
            give back nothing
        end
        give back ang_htt_text
    end

    to _ang_kmp_prefix_suffix(pattern_bytes, text_bytes, reverse_scan)
        // Linear KMP check for a non-empty suffix of text equal to a prefix
        // of pattern. With reverse_scan the text bytes are consumed backwards
        // so the same table computes prefix-of-text/suffix-of-pattern overlap.
        if not is_list(pattern_bytes) or not is_list(text_bytes) then
            _ang_fail("pattern bytes and text bytes must be lists")
        end
        if reverse_scan is not yes and reverse_scan is not no then
            _ang_fail("reverse scan flag must be yes or no")
        end
        set ang_kps_m to _ang_checked_length(pattern_bytes, "pattern bytes")
        set ang_kps_text_len to _ang_checked_length(text_bytes, "text bytes")
        if ang_kps_m > ANG_MAX_SEPARATOR_CHARS * 4 then
            _ang_fail("pattern bytes must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS * 4) + " bytes")
        end
        if ang_kps_text_len > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("text bytes must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " bytes")
        end
        if _ang_saturating_add(_ang_saturating_mul(_ang_saturating_add(ang_kps_m, ang_kps_text_len), 2), 1) > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("canonical candidate exceeds work budget")
        end
        set ang_kps_v to 0
        while ang_kps_v < ang_kps_m
            set ang_kps_b to pattern_bytes[ang_kps_v]
            if not is_number(ang_kps_b) or ang_kps_b is not ang_kps_b or ang_kps_b < 0 or ang_kps_b > 255 or ang_kps_b is not math.floor(ang_kps_b) then
                _ang_fail("pattern bytes must contain whole numbers between 0 and 255")
            end
            set ang_kps_v to ang_kps_v + 1
        end
        set ang_kps_v to 0
        while ang_kps_v < ang_kps_text_len
            set ang_kps_b to text_bytes[ang_kps_v]
            if not is_number(ang_kps_b) or ang_kps_b is not ang_kps_b or ang_kps_b < 0 or ang_kps_b > 255 or ang_kps_b is not math.floor(ang_kps_b) then
                _ang_fail("text bytes must contain whole numbers between 0 and 255")
            end
            set ang_kps_v to ang_kps_v + 1
        end
        if ang_kps_m < 1 then
            give back no
        end
        if ang_kps_text_len < 1 then
            give back no
        end
        if ang_kps_m is 1 then
            if reverse_scan then
                give back text_bytes[0] is pattern_bytes[0]
            end
            give back text_bytes[ang_kps_text_len - 1] is pattern_bytes[0]
        end
        set ang_kps_pi to [0]
        set ang_kps_i to 1
        set ang_kps_j to 0
        while ang_kps_i < ang_kps_m
            while ang_kps_j > 0 and pattern_bytes[ang_kps_i] is not pattern_bytes[ang_kps_j]
                set ang_kps_j to ang_kps_pi[ang_kps_j - 1]
            end
            if pattern_bytes[ang_kps_i] is pattern_bytes[ang_kps_j] then
                set ang_kps_j to ang_kps_j + 1
            end
            append("ang_kps_pi", ang_kps_j)
            set ang_kps_i to ang_kps_i + 1
        end
        set ang_kps_q to 0
        set ang_kps_t to 0
        while ang_kps_t < ang_kps_text_len
            set ang_kps_byte to nothing
            if reverse_scan then
                set ang_kps_byte to text_bytes[ang_kps_text_len - 1 - ang_kps_t]
            else
                set ang_kps_byte to text_bytes[ang_kps_t]
            end
            while ang_kps_q > 0 and ang_kps_byte is not pattern_bytes[ang_kps_q]
                set ang_kps_q to ang_kps_pi[ang_kps_q - 1]
            end
            if ang_kps_byte is pattern_bytes[ang_kps_q] then
                set ang_kps_q to ang_kps_q + 1
            end
            if ang_kps_q is ang_kps_m then
                if ang_kps_t is ang_kps_text_len - 1 then
                    give back yes
                end
                set ang_kps_q to ang_kps_pi[ang_kps_q - 1]
            end
            set ang_kps_t to ang_kps_t + 1
        end
        give back ang_kps_q > 0
    end

    to _ang_part_separator_overlap_budgeted(part, separator, work, enforce)
        // Linear overlap scan charged deterministically to the canonical
        // work budget before any byte scanning occurs.
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {overlap: no, exceeded: yes, work: work}
        end
        if not is_text(part) or not is_text(separator) then
            _ang_fail("key part and separator must be text")
        end
        set ang_psob_sep_len to _ang_checked_length(separator, "separator")
        set ang_psob_part_len to _ang_checked_length(part, "key part")
        if ang_psob_sep_len > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if ang_psob_part_len > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("key part must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
        end
        _ang_validate_separator_text(separator)
        // Charge preflight validation at its 4-byte-per-scalar worst case
        // before any UTF-8 byte conversion or substring scan runs.
        set ang_psob_work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(ang_psob_part_len, 4), _ang_saturating_mul(ang_psob_sep_len, 4)), 1))
        if ang_psob_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {overlap: no, exceeded: yes, work: ang_psob_work}
        end
        set ang_psob_part_bytes_len to 0
        set ang_psob_sep_bytes_len to 0
        set ang_psob_preflight_ok to yes
        try
            set ang_psob_part_bytes_len to _ang_utf8_preflight(part, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
            set ang_psob_sep_bytes_len to _ang_utf8_preflight(separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        catch problem
            set ang_psob_preflight_ok to no
        end
        if not ang_psob_preflight_ok then
            _ang_fail("text must be valid UTF-8")
        end
        // Charge the byte-based worst-case native scan multiplicity before
        // any substring/boundary scan. UTF-8 can inflate character lengths by
        // up to 4 bytes per scalar, so product costs must use byte lengths.
        set ang_psob_cost to _ang_saturating_mul(ang_psob_part_bytes_len, ang_psob_sep_bytes_len)
        if ang_psob_sep_len is 1 then
            set ang_psob_cost to _ang_saturating_add(ang_psob_cost, _ang_saturating_add(_ang_saturating_add(ang_psob_part_bytes_len, ang_psob_sep_bytes_len), 1))
        else
            set ang_psob_cost to _ang_saturating_add(ang_psob_cost, _ang_saturating_add(_ang_saturating_mul(_ang_saturating_add(ang_psob_part_bytes_len, ang_psob_sep_bytes_len), 3), 1))
        end
        set ang_psob_work to _ang_saturating_add(ang_psob_work, ang_psob_cost)
        if ang_psob_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {overlap: no, exceeded: yes, work: ang_psob_work}
        end
        if ang_psob_sep_len is 0 or ang_psob_part_len is 0 then
            give back {overlap: no, exceeded: no, work: ang_psob_work}
        end
        if text.contains(part, separator) then
            give back {overlap: yes, exceeded: no, work: ang_psob_work}
        end
        // A one-character separator has no proper non-empty boundary overlap.
        if ang_psob_sep_len is 1 then
            give back {overlap: no, exceeded: no, work: ang_psob_work}
        end
        set ang_psob_part_bytes to nothing
        set ang_psob_sep_bytes to nothing
        try
            set ang_psob_part_bytes to bytes.from_text(part)
            set ang_psob_sep_bytes to bytes.from_text(separator)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_psob_part_bytes) or not is_list(ang_psob_sep_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        if _ang_kmp_prefix_suffix(ang_psob_sep_bytes, ang_psob_part_bytes, no) then
            give back {overlap: yes, exceeded: no, work: ang_psob_work}
        end
        set ang_psob_rev_sep to []
        set ang_psob_rev_index to length(ang_psob_sep_bytes) - 1
        while ang_psob_rev_index >= 0
            append("ang_psob_rev_sep", ang_psob_sep_bytes[ang_psob_rev_index])
            set ang_psob_rev_index to ang_psob_rev_index - 1
        end
        if _ang_kmp_prefix_suffix(ang_psob_rev_sep, ang_psob_part_bytes, yes) then
            give back {overlap: yes, exceeded: no, work: ang_psob_work}
        end
        give back {overlap: no, exceeded: no, work: ang_psob_work}
    end

    to _ang_part_separator_overlap(part, separator)
        // A non-structural part must be encoded when it contains the separator
        // or overlaps either join boundary: ending with a non-empty prefix of
        // the separator, or starting with a non-empty suffix of it.
        set ang_pso_res to _ang_part_separator_overlap_budgeted(part, separator, 0, yes)
        if ang_pso_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        if ang_pso_res.overlap then
            give back yes
        end
        give back no
    end

    to _ang_separator_allows_marker(separator)
        // A non-structural composed key marks its first part with "~e<hex>"
        // when the separator is safe text that cannot be swallowed by the
        // leading hex capture (so it must not begin with a hex digit and must
        // not itself be a one-character hex-alphabet separator).
        if not is_text(separator) then
            give back no
        end
        set ang_sam_len to length(separator)
        if ang_sam_len < 1 or ang_sam_len > ANG_MAX_SEPARATOR_CHARS then
            give back no
        end
        _ang_validate_separator_text(separator)
        if _ang_has_unsafe_key_char(separator) then
            give back no
        end
        set ang_sam_first to text.slice(separator, 0, 1)
        if text.index_of(ANG_HEX_DIGITS, ang_sam_first) is not nothing then
            give back no
        end
        if ang_sam_len is 1 and text.index_of(ANG_HEX_ALPHABET, separator) is not nothing then
            give back no
        end
        give back yes
    end

    to _ang_decoded_part_is_canonical_budgeted(text_value, separator, structural, work, enforce)
        set structural to _ang_structural_flag(structural)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if separator is not nothing and not is_text(separator) then
            _ang_fail("separator must be text")
        end
        if not is_text(text_value) then
            give back {ok: no, exceeded: no, work: work}
        end
        // Empty parts are never canonical: public generators reject empty
        // tokens/grams and the standalone "~e" sentinel is non-decodable.
        if text_value is "" then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_dpib_len to _ang_checked_length(text_value, "key part")
        if ang_dpib_len > ANG_MAX_INPUT_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        if text.starts_with(text_value, "~") or text.starts_with(text_value, "_") then
            give back {ok: yes, exceeded: no, work: work}
        end
        if _ang_is_reserved_key(text_value) then
            give back {ok: yes, exceeded: no, work: work}
        end
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_dpib_len, 12), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if _ang_text_has_unsafe_bytes(text_value) then
            give back {ok: yes, exceeded: no, work: work}
        end
        if not structural and is_text(separator) then
            set ang_dpib_ov to _ang_part_separator_overlap_budgeted(text_value, separator, work, enforce)
            set work to ang_dpib_ov.work
            if ang_dpib_ov.exceeded then
                give back {ok: no, exceeded: yes, work: work}
            end
            if ang_dpib_ov.overlap then
                give back {ok: yes, exceeded: no, work: work}
            end
        end
        give back {ok: no, exceeded: no, work: work}
    end

    to _ang_decoded_part_is_canonical(text_value, separator, structural)
        set ang_dpi_res to _ang_decoded_part_is_canonical_budgeted(text_value, separator, structural, 0, yes)
        if ang_dpi_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_dpi_res.ok
    end

    to _ang_canonical_encoded_part_text(part)
        if not is_text(part) or not text.starts_with(part, "~e") then
            give back nothing
        end
        set ang_cep_len to _ang_checked_length(part, "encoded key part")
        set ang_cep_hex to text.slice(part, 2, ang_cep_len - 2)
        set ang_cep_text to _ang_hex_token_text(ang_cep_hex)
        if ang_cep_text is nothing or ang_cep_text is "" then
            give back nothing
        end
        if _ang_checked_length(ang_cep_text, "decoded key part") > ANG_MAX_INPUT_CHARS then
            give back nothing
        end
        give back ang_cep_text
    end

    to _ang_encoded_part_decoded_budgeted(part, separator, structural, work, enforce)
        // Budgeted decode plus canonical classification. Callers get the
        // decoded payload without performing any pre-budget hex decode.
        set structural to _ang_structural_flag(structural)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, decoded: nothing, exceeded: yes, work: work}
        end
        if separator is not nothing and not is_text(separator) then
            _ang_fail("separator must be text")
        end
        set work to _ang_add_encoded_part_decode_work(part, work)
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, decoded: nothing, exceeded: yes, work: work}
        end
        set ang_epdb_text to _ang_canonical_encoded_part_text(part)
        if ang_epdb_text is nothing then
            give back {ok: no, decoded: nothing, exceeded: no, work: work}
        end
        set ang_epdb_res to _ang_decoded_part_is_canonical_budgeted(ang_epdb_text, separator, structural, work, enforce)
        give back {ok: ang_epdb_res.ok, decoded: ang_epdb_text, exceeded: ang_epdb_res.exceeded, work: ang_epdb_res.work}
    end

    to _ang_encoded_part_is_canonical_budgeted(part, separator, structural, work, enforce)
        // "~e<hex>" is canonical only when the decoded text must be encoded:
        // empty, reserved/unsafe/prefix, or (non-structural) contains separator.
        set ang_epcb_dec to _ang_encoded_part_decoded_budgeted(part, separator, structural, work, enforce)
        give back {ok: ang_epcb_dec.ok, exceeded: ang_epcb_dec.exceeded, work: ang_epcb_dec.work}
    end

    to _ang_encoded_part_is_canonical(part, separator, structural)
        set ang_epc_res to _ang_encoded_part_is_canonical_budgeted(part, separator, structural, 0, yes)
        if ang_epc_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_epc_res.ok
    end

    to _ang_decimal_exceeds_limit(digits_text, limit)
        if not is_text(digits_text) or digits_text is "" then
            give back yes
        end
        if not _ang_is_whole_number(limit) or limit < 0 then
            _ang_fail("decimal limit must be a non-negative whole number")
        end
        set ang_del_limit to math.floor(limit)
        set ang_del_limit_text to to_text(ang_del_limit)
        if length(digits_text) > length(ang_del_limit_text) then
            give back yes
        end
        if length(digits_text) < length(ang_del_limit_text) then
            give back no
        end
        give back to_number(digits_text) > ang_del_limit
    end

    to _ang_is_canonical_structural_key_budgeted(value, work)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_icsb_len to _ang_checked_length(value, "key")
        if ang_icsb_len < 4 or ang_icsb_len > ANG_MAX_ENCODED_KEY_CHARS or not text.starts_with(value, "~m") then
            give back {ok: no, exceeded: no, work: work}
        end
        // Charge UTF-8 validation before copying/scanning the candidate.
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_icsb_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_icsb_bytes_len to _ang_utf8_preflight(value, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_icsb_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_icsb_colon to text.index_of(value, ":")
        if ang_icsb_colon is nothing then
            give back {ok: no, exceeded: no, work: work}
        end
        if ang_icsb_colon <= 2 then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_icsb_count_text to text.slice(value, 2, ang_icsb_colon - 2)
        if not regex.is_match(ang_icsb_count_text, "\\A[0-9]+\\z") then
            give back {ok: no, exceeded: no, work: work}
        end
        if text.starts_with(ang_icsb_count_text, "0") or _ang_decimal_exceeds_limit(ang_icsb_count_text, ANG_MAX_TOKENS) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_icsb_rest_len to ang_icsb_len - ang_icsb_colon - 1
        if ang_icsb_rest_len < 1 then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_icsb_rest to text.slice(value, ang_icsb_colon + 1, ang_icsb_rest_len)
        // Charge separator counting and split allocation before both run.
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_icsb_rest_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if text.count(ang_icsb_rest, ",") + 1 > ANG_MAX_N then
            give back {ok: no, exceeded: no, work: work}
        end
        // Native split scans UTF-8 bytes; charge the validated byte length
        // before invoking text.split.
        set work to _ang_saturating_add(work, _ang_saturating_mul(ang_icsb_bytes_len, 2))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_icsb_parts to text.split(ang_icsb_rest, ",")
        if to_text(length(ang_icsb_parts)) is not ang_icsb_count_text then
            give back {ok: no, exceeded: no, work: work}
        end
        if length(ang_icsb_parts) > ANG_MAX_TOKENS or length(ang_icsb_parts) > ANG_MAX_N then
            give back {ok: no, exceeded: no, work: work}
        end
        for each ang_icsb_part in ang_icsb_parts
            if not is_text(ang_icsb_part) or ang_icsb_part is "" then
                give back {ok: no, exceeded: no, work: work}
            end
            set ang_icsb_part_len to _ang_checked_length(ang_icsb_part, "key part")
            // Charge all per-part scans, regexes, hex decode and re-encode.
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_icsb_part_len, 10), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {ok: no, exceeded: yes, work: work}
            end
            set ang_icsb_pcolon to text.index_of(ang_icsb_part, ":")
            if ang_icsb_pcolon is nothing then
                give back {ok: no, exceeded: no, work: work}
            end
            if ang_icsb_pcolon <= 0 then
                give back {ok: no, exceeded: no, work: work}
            end
            set ang_icsb_pdigits to text.slice(ang_icsb_part, 0, ang_icsb_pcolon)
            if text.starts_with(ang_icsb_pdigits, "0") then
                give back {ok: no, exceeded: no, work: work}
            end
            if not regex.is_match(ang_icsb_pdigits, "\\A[0-9]+\\z") then
                give back {ok: no, exceeded: no, work: work}
            end
            if _ang_decimal_exceeds_limit(ang_icsb_pdigits, ANG_MAX_INPUT_CHARS) then
                give back {ok: no, exceeded: no, work: work}
            end
            set ang_icsb_phex to text.slice(ang_icsb_part, ang_icsb_pcolon + 1, ang_icsb_part_len - ang_icsb_pcolon - 1)
            if ang_icsb_phex is "" or length(ang_icsb_phex) % 2 is not 0 then
                give back {ok: no, exceeded: no, work: work}
            end
            if not regex.is_match(ang_icsb_phex, "\\A[0-9a-f]+\\z") then
                give back {ok: no, exceeded: no, work: work}
            end
            set ang_icsb_ptext to _ang_hex_token_text(ang_icsb_phex)
            if ang_icsb_ptext is nothing or ang_icsb_ptext is "" then
                give back {ok: no, exceeded: no, work: work}
            end
            if _ang_checked_length(ang_icsb_ptext, "decoded key part") > ANG_MAX_INPUT_CHARS then
                give back {ok: no, exceeded: no, work: work}
            end
            if to_text(length(ang_icsb_ptext)) is not ang_icsb_pdigits then
                give back {ok: no, exceeded: no, work: work}
            end
        end
        give back {ok: yes, exceeded: no, work: work}
    end

    to _ang_is_canonical_structural_key(value)
        set ang_icsb_res to _ang_is_canonical_structural_key_budgeted(value, 0)
        if ang_icsb_res.exceeded then
            give back no
        end
        give back ang_icsb_res.ok
    end

    to _ang_is_canonical_concat_key_budgeted(value, work)
        // Canonical marker for multi-part non-structural keys when the
        // separator is empty (or otherwise cannot delimit parts safely):
        // ~c<count>:<char-len>:<hex>,... Every part must decode to a non-empty
        // token; the legacy empty marker "~e" is not canonical generator output.
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_iccb_len to _ang_checked_length(value, "key")
        if ang_iccb_len < 4 or ang_iccb_len > ANG_MAX_ENCODED_KEY_CHARS or not text.starts_with(value, "~c") then
            give back {ok: no, exceeded: no, work: work}
        end
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_iccb_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_iccb_bytes_len to _ang_utf8_preflight(value, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_iccb_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_iccb_colon to text.index_of(value, ":")
        if ang_iccb_colon is nothing or ang_iccb_colon <= 2 then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_iccb_count_text to text.slice(value, 2, ang_iccb_colon - 2)
        if not regex.is_match(ang_iccb_count_text, "\\A[0-9]+\\z") then
            give back {ok: no, exceeded: no, work: work}
        end
        if text.starts_with(ang_iccb_count_text, "0") or _ang_decimal_exceeds_limit(ang_iccb_count_text, ANG_MAX_TOKENS) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_iccb_rest_len to ang_iccb_len - ang_iccb_colon - 1
        if ang_iccb_rest_len < 1 then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_iccb_rest to text.slice(value, ang_iccb_colon + 1, ang_iccb_rest_len)
        set work to _ang_saturating_add(work, _ang_saturating_add(ang_iccb_rest_len, 1))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if text.count(ang_iccb_rest, ",") + 1 > ANG_MAX_N then
            give back {ok: no, exceeded: no, work: work}
        end
        // Native split scans UTF-8 bytes; charge the validated byte length
        // before invoking text.split.
        set work to _ang_saturating_add(work, _ang_saturating_mul(ang_iccb_bytes_len, 2))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_iccb_parts to text.split(ang_iccb_rest, ",")
        if to_text(length(ang_iccb_parts)) is not ang_iccb_count_text then
            give back {ok: no, exceeded: no, work: work}
        end
        if length(ang_iccb_parts) > ANG_MAX_TOKENS or length(ang_iccb_parts) > ANG_MAX_N then
            give back {ok: no, exceeded: no, work: work}
        end
        if length(ang_iccb_parts) < 2 then
            give back {ok: no, exceeded: no, work: work}
        end
        for each ang_iccb_part in ang_iccb_parts
            if not is_text(ang_iccb_part) or ang_iccb_part is "" then
                give back {ok: no, exceeded: no, work: work}
            end
            set ang_iccb_part_len to _ang_checked_length(ang_iccb_part, "key part")
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_iccb_part_len, 10), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {ok: no, exceeded: yes, work: work}
            end
            if ang_iccb_part is "~e" then
                give back {ok: no, exceeded: no, work: work}
            end
            if ang_iccb_part is not "~e" then
                set ang_iccb_pcolon to text.index_of(ang_iccb_part, ":")
                if ang_iccb_pcolon is nothing or ang_iccb_pcolon <= 0 then
                    give back {ok: no, exceeded: no, work: work}
                end
                set ang_iccb_pdigits to text.slice(ang_iccb_part, 0, ang_iccb_pcolon)
                if text.starts_with(ang_iccb_pdigits, "0") then
                    give back {ok: no, exceeded: no, work: work}
                end
                if not regex.is_match(ang_iccb_pdigits, "\\A[0-9]+\\z") then
                    give back {ok: no, exceeded: no, work: work}
                end
                if _ang_decimal_exceeds_limit(ang_iccb_pdigits, ANG_MAX_INPUT_CHARS) then
                    give back {ok: no, exceeded: no, work: work}
                end
                set ang_iccb_phex to text.slice(ang_iccb_part, ang_iccb_pcolon + 1, ang_iccb_part_len - ang_iccb_pcolon - 1)
                if ang_iccb_phex is "" or length(ang_iccb_phex) % 2 is not 0 then
                    give back {ok: no, exceeded: no, work: work}
                end
                if not regex.is_match(ang_iccb_phex, "\\A[0-9a-f]+\\z") then
                    give back {ok: no, exceeded: no, work: work}
                end
                set ang_iccb_ptext to _ang_hex_token_text(ang_iccb_phex)
                if ang_iccb_ptext is nothing or ang_iccb_ptext is "" then
                    give back {ok: no, exceeded: no, work: work}
                end
                if _ang_checked_length(ang_iccb_ptext, "decoded key part") > ANG_MAX_INPUT_CHARS then
                    give back {ok: no, exceeded: no, work: work}
                end
                if to_text(length(ang_iccb_ptext)) is not ang_iccb_pdigits then
                    give back {ok: no, exceeded: no, work: work}
                end
            end
        end
        give back {ok: yes, exceeded: no, work: work}
    end

    to _ang_canonical_rest_with_sep_budgeted(value, hex_end, separator, work, enforce)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_ccws_len to _ang_checked_length(value, "key")
        set ang_ccws_max_len to ANG_MAX_INPUT_CHARS
        if text.starts_with(value, "~") then
            set ang_ccws_max_len to ANG_MAX_ENCODED_KEY_CHARS
        end
        if ang_ccws_len > ang_ccws_max_len then
            give back {ok: no, exceeded: no, work: work}
        end
        set hex_end to _ang_validate_canonical_hex_end(value, hex_end, ang_ccws_len)
        set ang_ccws_sep_len to _ang_validate_canonical_separator(separator)
        if ang_ccws_sep_len < 1 or ang_ccws_sep_len > ANG_MAX_SEPARATOR_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        if hex_end + ang_ccws_sep_len > ang_ccws_len then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccws_rest_len to ang_ccws_len - hex_end - ang_ccws_sep_len
        if ang_ccws_rest_len < 1 then
            give back {ok: no, exceeded: no, work: work}
        end
        // Charge prefix scans, separator validation/counting, and the native
        // split before any substring is sliced or allocated. Use saturated
        // arithmetic so oversized values fail closed before allocation.
        set ang_ccws_work to _ang_saturating_add(work, _ang_saturating_mul(ang_ccws_len, 4))
        set ang_ccws_work to _ang_saturating_add(ang_ccws_work, _ang_saturating_mul(ang_ccws_sep_len, 12))
        set ang_ccws_work to _ang_saturating_add(ang_ccws_work, _ang_saturating_add(ang_ccws_rest_len, 32))
        if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: ang_ccws_work}
        end
        set ang_ccws_bytes_len to _ang_utf8_preflight(value, ang_ccws_max_len, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set ang_ccws_sep_bytes_len to _ang_utf8_preflight(separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set ang_ccws_split_cost to _ang_saturating_mul(ang_ccws_bytes_len, ang_ccws_sep_bytes_len)
        set ang_ccws_work to _ang_saturating_add(ang_ccws_work, _ang_saturating_mul(ang_ccws_split_cost, 2))
        if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: ang_ccws_work}
        end
        if text.slice(value, hex_end, ang_ccws_sep_len) is not separator then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        if _ang_has_unsafe_key_char(separator) then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        if ang_ccws_sep_len is 1 and text.index_of(ANG_HEX_ALPHABET, separator) is not nothing then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        set ang_ccws_rest to text.slice(value, hex_end + ang_ccws_sep_len, ang_ccws_rest_len)
        if text.starts_with(ang_ccws_rest, "_") then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        if text.starts_with(ang_ccws_rest, separator) then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        if text.count(ang_ccws_rest, separator) + 1 > ANG_MAX_N then
            give back {ok: no, exceeded: no, work: ang_ccws_work}
        end
        set ang_ccws_parts to text.split(ang_ccws_rest, separator)
        set ang_ccws_work to _ang_saturating_add(ang_ccws_work, _ang_saturating_mul(ang_ccws_sep_bytes_len, length(ang_ccws_parts)))
        if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: ang_ccws_work}
        end
        for each ang_ccws_part in ang_ccws_parts
            if not is_text(ang_ccws_part) or ang_ccws_part is "" then
                give back {ok: no, exceeded: no, work: ang_ccws_work}
            end
            if text.starts_with(ang_ccws_part, "~") then
                if ang_ccws_part is "~e" then
                    give back {ok: no, exceeded: no, work: ang_ccws_work}
                end
                set ang_ccws_enc_res to _ang_encoded_part_is_canonical_budgeted(ang_ccws_part, separator, no, ang_ccws_work, enforce)
                set ang_ccws_work to ang_ccws_enc_res.work
                if ang_ccws_enc_res.exceeded then
                    give back {ok: no, exceeded: yes, work: ang_ccws_work}
                end
                if not ang_ccws_enc_res.ok then
                    give back {ok: no, exceeded: no, work: ang_ccws_work}
                end
            else
                if text.starts_with(ang_ccws_part, "_") then
                    give back {ok: no, exceeded: no, work: ang_ccws_work}
                end
                if ang_ccws_part is "index" or ang_ccws_part is "count" or ang_ccws_part is "_fields" or ang_ccws_part is "_asdict" or ang_ccws_part is "_replace" or ang_ccws_part is "_make" then
                    give back {ok: no, exceeded: no, work: ang_ccws_work}
                end
                set ang_ccws_part_len to length(ang_ccws_part)
                set ang_ccws_work to ang_ccws_work + ang_ccws_part_len * 12 + 16
                if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ccws_work}
                end
                set ang_ccws_ascii_ok to no
                try
                    set ang_ccws_ascii_ok to regex.is_match(ang_ccws_part, ANG_ASCII_SAFE_PATTERN)
                catch problem
                    set ang_ccws_ascii_ok to no
                end
                if ang_ccws_ascii_ok and ang_ccws_sep_len is 1 then
                    // Exact equivalent of the over-budget and overlap charges
                    // for a validated single-scalar separator; avoids repeated
                    // helper calls across large split result sets.
                    set ang_ccws_work to ang_ccws_work + (ang_ccws_part_len * 4 + ang_ccws_sep_len * 4 + 1)
                    if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        give back {ok: no, exceeded: yes, work: ang_ccws_work}
                    end
                    set ang_ccws_work to ang_ccws_work + (ang_ccws_part_len * ang_ccws_sep_bytes_len + ang_ccws_part_len + ang_ccws_sep_bytes_len + 1)
                    if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        give back {ok: no, exceeded: yes, work: ang_ccws_work}
                    end
                    if text.contains(ang_ccws_part, separator) then
                        give back {ok: no, exceeded: no, work: ang_ccws_work}
                    end
                else
                    if not ang_ccws_ascii_ok and _ang_text_has_unsafe_bytes(ang_ccws_part) then
                        give back {ok: no, exceeded: no, work: ang_ccws_work}
                    end
                    set ang_ccws_ov to _ang_part_separator_overlap_budgeted(ang_ccws_part, separator, ang_ccws_work, enforce)
                    set ang_ccws_work to ang_ccws_ov.work
                    if ang_ccws_ov.exceeded then
                        give back {ok: no, exceeded: yes, work: ang_ccws_work}
                    end
                    if ang_ccws_ov.overlap then
                        give back {ok: no, exceeded: no, work: ang_ccws_work}
                    end
                end
            end
        end
        give back {ok: yes, exceeded: no, work: ang_ccws_work}
    end

    to _ang_canonical_rest_with_sep(value, hex_end, separator)
        set ang_ccws_res to _ang_canonical_rest_with_sep_budgeted(value, hex_end, separator, 0, yes)
        if ang_ccws_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_ccws_res.ok
    end

    to _ang_canonical_composed_with_sep_decoded_budgeted(value, first_decoded, hex_end, separator, structural, work, enforce)
        set structural to _ang_structural_flag(structural)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_ccwdb_len to _ang_checked_length(value, "key")
        set hex_end to _ang_validate_canonical_hex_end(value, hex_end, ang_ccwdb_len)
        set ang_ccwdb_sep_len to _ang_validate_canonical_separator(separator)
        if ang_ccwdb_sep_len < 1 or ang_ccwdb_sep_len > ANG_MAX_SEPARATOR_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        if not is_text(first_decoded) then
            _ang_fail("decoded key part must be text")
        end
        if first_decoded is "" then
            // No public generator emits an empty token or empty char n-gram;
            // marker-composed keys must reject an empty first encoded part.
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccwdb_first_res to _ang_decoded_part_is_canonical_budgeted(first_decoded, separator, structural, work, enforce)
        set ang_ccwdb_work to ang_ccwdb_first_res.work
        if ang_ccwdb_first_res.exceeded then
            give back {ok: no, exceeded: yes, work: ang_ccwdb_work}
        end
        if not ang_ccwdb_first_res.ok then
            // In marker form the first plain-safe part is always encoded so
            // plain keys containing the separator cannot be ambiguous.
            if not is_text(first_decoded) or not _ang_separator_allows_marker(separator) then
                give back {ok: no, exceeded: no, work: ang_ccwdb_work}
            end
        end
        give back _ang_canonical_rest_with_sep_budgeted(value, hex_end, separator, ang_ccwdb_work, enforce)
    end

    to _ang_canonical_composed_with_sep_decoded(value, first_decoded, hex_end, separator, structural)
        set ang_ccwd_res to _ang_canonical_composed_with_sep_decoded_budgeted(value, first_decoded, hex_end, separator, structural, 0, yes)
        if ang_ccwd_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_ccwd_res.ok
    end

    to _ang_canonical_composed_with_sep(value, hex_end, separator, structural)
        set structural to _ang_structural_flag(structural)
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_ccws_len to _ang_checked_length(value, "key")
        set hex_end to _ang_validate_canonical_hex_end(value, hex_end, ang_ccws_len)
        set ang_ccws_sep_len to _ang_validate_canonical_separator(separator)
        if ang_ccws_sep_len < 1 or ang_ccws_sep_len > ANG_MAX_SEPARATOR_CHARS then
            give back no
        end
        if _ang_add_encoded_part_decode_work(value, 0) > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("canonical candidate exceeds work budget")
        end
        set ang_ccws_first to text.slice(value, 0, hex_end)
        set ang_ccws_first_decoded to _ang_canonical_encoded_part_text(ang_ccws_first)
        if ang_ccws_first_decoded is nothing then
            give back no
        end
        give back _ang_canonical_composed_with_sep_decoded(value, ang_ccws_first_decoded, hex_end, separator, structural)
    end

    to _ang_is_canonical_encoded_key_budgeted(value, separator, work)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if separator is not nothing then
            _ang_validate_separator_text(separator)
        end
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ice_len to _ang_checked_length(value, "key")
        if ang_ice_len > ANG_MAX_ENCODED_KEY_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ice_work to _ang_saturating_add(_ang_saturating_mul(ang_ice_len, 4), _ang_saturating_add(work, 1))
        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: ang_ice_work}
        end
        if text.starts_with(value, "_") then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if _ang_is_reserved_key(value) then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if not text.starts_with(value, "~") then
            set ang_ice_plain_ok to yes
            try
                _ang_validate_text(value)
                if _ang_text_has_unsafe_bytes(value) then
                    set ang_ice_plain_ok to no
                end
            catch problem
                set ang_ice_plain_ok to no
            end
            if not ang_ice_plain_ok then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            if separator is not nothing then
                set ang_ice_plain_ov to _ang_part_separator_overlap_budgeted(value, separator, ang_ice_work, yes)
                set ang_ice_work to ang_ice_plain_ov.work
                if ang_ice_plain_ov.exceeded then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                if ang_ice_plain_ov.overlap then
                    give back {ok: no, exceeded: no, work: ang_ice_work}
                end
            end
            give back {ok: yes, exceeded: no, work: ang_ice_work}
        end
        if not text.starts_with(value, "~e") and not text.starts_with(value, "~m") and not text.starts_with(value, "~c") then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        set ang_ice_utf8_ok to yes
        try
            _ang_validate_encoded_key(value)
        catch problem
            set ang_ice_utf8_ok to no
        end
        if not ang_ice_utf8_ok then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if text.starts_with(value, "~m") then
            set ang_ice_struct_res to _ang_is_canonical_structural_key_budgeted(value, ang_ice_work)
            if ang_ice_struct_res.exceeded then
                give back {ok: no, exceeded: yes, work: ang_ice_struct_res.work}
            end
            give back {ok: ang_ice_struct_res.ok, exceeded: no, work: ang_ice_struct_res.work}
        end
        if text.starts_with(value, "~c") then
            // Multi-part non-structural keys use the ~c schema only when the
            // separator cannot safely carry the ~e marker; otherwise ~c is a
            // non-canonical alternate encoding.
            if is_text(separator) and separator is not "" and _ang_separator_allows_marker(separator) then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            set ang_ice_concat_res to _ang_is_canonical_concat_key_budgeted(value, ang_ice_work)
            if ang_ice_concat_res.exceeded then
                give back {ok: no, exceeded: yes, work: ang_ice_concat_res.work}
            end
            give back {ok: ang_ice_concat_res.ok, exceeded: no, work: ang_ice_concat_res.work}
        end
        if ang_ice_len is 2 then
            // Generators never emit an empty token/gram, so the old standalone
            // empty marker "~e" (like fabricated "~x"/"~~"/"~a") is not a
            // canonical key and must fail closed at every seam.
            if value is "~e" then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        // Scan the leading lowercase hex run with one native regex capture.
        set ang_ice_hex to regex.capture(value, "\\A~e([0-9a-f]*)", 1)
        if not is_text(ang_ice_hex) then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        set ang_ice_hex_end to 2 + length(ang_ice_hex)
        // A whole-key encoded part may be canonical even when an explicit
        // separator is supplied (its decoded text must require encoding or
        // contain that separator).
        if ang_ice_hex_end is ang_ice_len then
            set ang_ice_single_part to text.slice(value, 0, ang_ice_hex_end)
            set ang_ice_work to _ang_add_encoded_part_decode_work(ang_ice_single_part, ang_ice_work)
            if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {ok: no, exceeded: yes, work: ang_ice_work}
            end
            set ang_ice_single_text to _ang_canonical_encoded_part_text(ang_ice_single_part)
            if ang_ice_single_text is not nothing then
                if ang_ice_single_text is "" then
                    give back {ok: no, exceeded: no, work: ang_ice_work}
                end
                if text.starts_with(ang_ice_single_text, "~") or text.starts_with(ang_ice_single_text, "_") then
                    give back {ok: yes, exceeded: no, work: ang_ice_work}
                end
                if _ang_is_reserved_key(ang_ice_single_text) then
                    give back {ok: yes, exceeded: no, work: ang_ice_work}
                end
                if _ang_text_has_unsafe_bytes(ang_ice_single_text) then
                    give back {ok: yes, exceeded: no, work: ang_ice_work}
                end
                if is_text(separator) then
                    if separator is not "" then
                        set ang_ice_single_chars to _ang_checked_length(ang_ice_single_text, "decoded key part")
                        set ang_ice_single_sep_chars to _ang_checked_length(separator, "separator")
                        set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(ang_ice_single_chars, 4), _ang_saturating_mul(ang_ice_single_sep_chars, 4)), 1))
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        set ang_ice_single_bytes_len to 0
                        set ang_ice_single_sep_bytes_len to 0
                        set ang_ice_single_pre_ok to yes
                        try
                            set ang_ice_single_bytes_len to _ang_utf8_preflight(ang_ice_single_text, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
                            set ang_ice_single_sep_bytes_len to _ang_utf8_preflight(separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
                        catch problem
                            set ang_ice_single_pre_ok to no
                        end
                        if not ang_ice_single_pre_ok then
                            give back {ok: no, exceeded: no, work: ang_ice_work}
                        end
                        set ang_ice_single_contains_cost to _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(ang_ice_single_bytes_len, ang_ice_single_sep_bytes_len), _ang_saturating_add(ang_ice_single_bytes_len, ang_ice_single_sep_bytes_len)), 1)
                        set ang_ice_work to _ang_saturating_add(ang_ice_work, ang_ice_single_contains_cost)
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        if text.contains(ang_ice_single_text, separator) then
                            give back {ok: yes, exceeded: no, work: ang_ice_work}
                        end
                        set ang_ice_single_ov to _ang_part_separator_overlap_budgeted(ang_ice_single_text, separator, ang_ice_work, yes)
                        set ang_ice_work to ang_ice_single_ov.work
                        if ang_ice_single_ov.exceeded then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        if ang_ice_single_ov.overlap then
                            give back {ok: yes, exceeded: no, work: ang_ice_work}
                        end
                    end
                end
            end
            // The whole key is one encoded part whose decoded text is plain
            // safe; an encoded envelope here is non-canonical and cannot be
            // reinterpreted as an inferred composed key.
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if separator is not nothing and not is_text(separator) then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if is_text(separator) and separator is not "" then
            set ang_ice_sep_len_x to _ang_checked_length(separator, "separator")
            if ang_ice_sep_len_x < 1 or ang_ice_sep_len_x > ANG_MAX_SEPARATOR_CHARS then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(ang_ice_sep_len_x, 1))
            if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {ok: no, exceeded: yes, work: ang_ice_work}
            end
            set ang_ice_sep_hex_run to regex.capture(separator, "\\A([0-9a-f]*)", 1)
            set ang_ice_sep_hex_len to 0
            if is_text(ang_ice_sep_hex_run) then
                set ang_ice_sep_hex_len to length(ang_ice_sep_hex_run)
            end
            if ang_ice_sep_hex_len < ang_ice_sep_len_x then
                // The separator contains a non-hex character; the greedy hex
                // run ends at that character inside the separator, so the
                // actual encoded-part boundary lies earlier by the separator's
                // leading hex prefix length.
                set ang_ice_boundary to ang_ice_hex_end - ang_ice_sep_hex_len
                if ang_ice_boundary >= 2 and (ang_ice_boundary - 2) % 2 is 0 and ang_ice_boundary + ang_ice_sep_len_x <= ang_ice_len then
                    if text.slice(value, ang_ice_boundary, ang_ice_sep_len_x) is separator then
                        set ang_ice_first_part to text.slice(value, 0, ang_ice_boundary)
                        set ang_ice_work to _ang_add_encoded_part_decode_work(ang_ice_first_part, ang_ice_work)
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                        if ang_ice_text is not nothing then
                            set ang_ice_sup_res to _ang_canonical_composed_with_sep_decoded_budgeted(value, ang_ice_text, ang_ice_boundary, separator, no, ang_ice_work, yes)
                            if ang_ice_sup_res.exceeded then
                                give back {ok: no, exceeded: yes, work: ang_ice_sup_res.work}
                            end
                            if ang_ice_sup_res.ok then
                                give back {ok: yes, exceeded: no, work: ang_ice_sup_res.work}
                            end
                            set ang_ice_work to ang_ice_sup_res.work
                        end
                    end
                end
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            // All-hex separator: try every even hex boundary where the
            // separator occurs before the greedy run ends.
            set ang_ice_boundary to 2
            set ang_ice_boundary_max to ang_ice_len - ang_ice_sep_len_x - 1
            if ang_ice_boundary_max > ang_ice_hex_end then
                set ang_ice_boundary_max to ang_ice_hex_end
            end
            while ang_ice_boundary <= ang_ice_boundary_max
                set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(ang_ice_sep_len_x, 4))
                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                if text.slice(value, ang_ice_boundary, ang_ice_sep_len_x) is separator then
                    set ang_ice_first_part to text.slice(value, 0, ang_ice_boundary)
                    set ang_ice_work to _ang_add_encoded_part_decode_work(ang_ice_first_part, ang_ice_work)
                    if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        give back {ok: no, exceeded: yes, work: ang_ice_work}
                    end
                    set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                    if ang_ice_text is not nothing then
                        set ang_ice_sup_res to _ang_canonical_composed_with_sep_decoded_budgeted(value, ang_ice_text, ang_ice_boundary, separator, no, ang_ice_work, yes)
                        set ang_ice_work to ang_ice_sup_res.work
                        if ang_ice_sup_res.exceeded then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        if ang_ice_sup_res.ok then
                            give back {ok: yes, exceeded: no, work: ang_ice_work}
                        end
                    end
                end
                set ang_ice_boundary to ang_ice_boundary + 2
            end
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        if separator is not nothing then
            // Empty explicit separator: only whole-key single parts can be
            // canonical (already checked above).
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        // Inferred separator parsing. Try the maximal hex boundary and earlier
        // even hex boundaries that could begin a hex-leading separator whose
        // leading hex prefix was swallowed by the greedy capture.
        set ang_ice_hex_len_val to ang_ice_hex_end - 2
        set ang_ice_max_m to ang_ice_hex_len_val
        if ang_ice_max_m > ANG_MAX_SEPARATOR_CHARS - 1 then
            set ang_ice_max_m to ANG_MAX_SEPARATOR_CHARS - 1
        end
        set ang_ice_m to 0
        while ang_ice_m <= ang_ice_max_m
            set ang_ice_boundary to ang_ice_hex_end - ang_ice_m
            if ang_ice_boundary >= 2 and (ang_ice_boundary - 2) % 2 is 0 then
                set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_mul(ang_ice_boundary, 3), 8))
                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                set ang_ice_first_part to text.slice(value, 0, ang_ice_boundary)
                set ang_ice_work to _ang_add_encoded_part_decode_work(ang_ice_first_part, ang_ice_work)
                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                // Every canonical key part is non-empty; never accept an
                // empty encoded prefix (for example "~e!foo").
                if ang_ice_text is "" then
                    set ang_ice_text to nothing
                end
                if ang_ice_text is not nothing then
                    set ang_ice_prefix_base to no
                    if text.starts_with(ang_ice_text, "~") or text.starts_with(ang_ice_text, "_") then
                        set ang_ice_prefix_base to yes
                    else if _ang_is_reserved_key(ang_ice_text) then
                        set ang_ice_prefix_base to yes
                    else if _ang_text_has_unsafe_bytes(ang_ice_text) then
                        set ang_ice_prefix_base to yes
                    end
                    set ang_ice_decoded_len to _ang_checked_length(ang_ice_text, "decoded key part")
                    set ang_ice_tail_len to ang_ice_len - ang_ice_boundary
                    set ang_ice_max_l to ang_ice_len - ang_ice_boundary - 1
                    if ang_ice_max_l > ANG_MAX_SEPARATOR_CHARS then
                        set ang_ice_max_l to ANG_MAX_SEPARATOR_CHARS
                    end
                    set ang_ice_l to 1
                    if ang_ice_m > 0 then
                        set ang_ice_l to ang_ice_m + 1
                    end
                    set ang_ice_prefix_dead to no
                    while ang_ice_l <= ang_ice_max_l and not ang_ice_prefix_dead
                        set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_add(ang_ice_l, ang_ice_tail_len), 1))
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        set ang_ice_sep to text.slice(value, ang_ice_boundary, ang_ice_l)
                        if ang_ice_l is 1 and text.index_of(ANG_HEX_ALPHABET, ang_ice_sep) is not nothing then
                            set ang_ice_l to ang_ice_l + 1
                        else
                            set ang_ice_prefix_ok to ang_ice_prefix_base
                            if not ang_ice_prefix_ok then
                                set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(_ang_saturating_mul(ang_ice_decoded_len, ang_ice_l), 16), _ang_saturating_mul(ang_ice_l, 4)), 1))
                                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                                end
                                if text.contains(ang_ice_text, ang_ice_sep) then
                                    set ang_ice_prefix_ok to yes
                                else if _ang_separator_allows_marker(ang_ice_sep) then
                                    set ang_ice_prefix_ok to yes
                                else
                                    set ang_ice_prefix_dead to yes
                                end
                            end
                            if ang_ice_prefix_ok and not ang_ice_prefix_dead then
                                set ang_ice_rest_res to _ang_canonical_rest_with_sep_budgeted(value, ang_ice_boundary, ang_ice_sep, ang_ice_work, yes)
                                set ang_ice_work to ang_ice_rest_res.work
                                if ang_ice_rest_res.exceeded then
                                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                                end
                                if ang_ice_rest_res.ok then
                                    give back {ok: yes, exceeded: no, work: ang_ice_work}
                                end
                                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                                end
                            end
                            set ang_ice_l to ang_ice_l + 1
                        end
                    end
                end
            end
            set ang_ice_m to ang_ice_m + 1
        end
        // All-hex inferred separators do not contain a non-hex anchor inside
        // the greedy run, so probe even hex boundaries for a matching prefix.
        set ang_ice_boundary to 2
        while ang_ice_boundary <= ang_ice_hex_end
            set ang_ice_all_hex_max_l to ang_ice_hex_end - ang_ice_boundary
            if ang_ice_hex_end is ang_ice_len then
                set ang_ice_all_hex_max_l to ang_ice_len - ang_ice_boundary - 1
            end
            if ang_ice_all_hex_max_l > ANG_MAX_SEPARATOR_CHARS then
                set ang_ice_all_hex_max_l to ANG_MAX_SEPARATOR_CHARS
            end
            if ang_ice_all_hex_max_l >= 2 then
                set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_mul(ang_ice_boundary, 3), 8))
                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                set ang_ice_first_part to text.slice(value, 0, ang_ice_boundary)
                set ang_ice_work to _ang_add_encoded_part_decode_work(ang_ice_first_part, ang_ice_work)
                if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {ok: no, exceeded: yes, work: ang_ice_work}
                end
                set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                if ang_ice_text is "" then
                    set ang_ice_text to nothing
                end
                if ang_ice_text is not nothing then
                    set ang_ice_prefix_base to no
                    if text.starts_with(ang_ice_text, "~") or text.starts_with(ang_ice_text, "_") then
                        set ang_ice_prefix_base to yes
                    else if _ang_is_reserved_key(ang_ice_text) then
                        set ang_ice_prefix_base to yes
                    else if _ang_text_has_unsafe_bytes(ang_ice_text) then
                        set ang_ice_prefix_base to yes
                    end
                    set ang_ice_decoded_len to _ang_checked_length(ang_ice_text, "decoded key part")
                    set ang_ice_tail_len to ang_ice_len - ang_ice_boundary
                    set ang_ice_l to 2
                    set ang_ice_prefix_dead to no
                    while ang_ice_l <= ang_ice_all_hex_max_l and not ang_ice_prefix_dead
                        set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_add(ang_ice_l, ang_ice_tail_len), 1))
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        set ang_ice_sep to text.slice(value, ang_ice_boundary, ang_ice_l)
                        set ang_ice_prefix_ok to ang_ice_prefix_base
                        if not ang_ice_prefix_ok then
                            set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_add(_ang_saturating_mul(_ang_saturating_mul(ang_ice_decoded_len, ang_ice_l), 16), _ang_saturating_mul(ang_ice_l, 4)), 1))
                            if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                give back {ok: no, exceeded: yes, work: ang_ice_work}
                            end
                            if text.contains(ang_ice_text, ang_ice_sep) then
                                set ang_ice_prefix_ok to yes
                            else if _ang_separator_allows_marker(ang_ice_sep) then
                                set ang_ice_prefix_ok to yes
                            else
                                set ang_ice_prefix_dead to yes
                            end
                        end
                        if ang_ice_prefix_ok and not ang_ice_prefix_dead then
                            set ang_ice_rest_res to _ang_canonical_rest_with_sep_budgeted(value, ang_ice_boundary, ang_ice_sep, ang_ice_work, yes)
                            set ang_ice_work to ang_ice_rest_res.work
                            if ang_ice_rest_res.exceeded then
                                give back {ok: no, exceeded: yes, work: ang_ice_work}
                            end
                            if ang_ice_rest_res.ok then
                                give back {ok: yes, exceeded: no, work: ang_ice_work}
                            end
                            if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                give back {ok: no, exceeded: yes, work: ang_ice_work}
                            end
                        end
                        set ang_ice_l to ang_ice_l + 1
                    end
                end
            end
            set ang_ice_boundary to ang_ice_boundary + 2
        end
        give back {ok: no, exceeded: no, work: ang_ice_work}
    end

    to _ang_is_canonical_encoded_key(value, separator)
        set ang_ice_res to _ang_is_canonical_encoded_key_budgeted(value, separator, 0)
        if ang_ice_res.exceeded then
            give back no
        end
        give back ang_ice_res.ok
    end

    to _ang_is_sanitized_key_shape_budgeted(value, separator, work)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if separator is not nothing then
            _ang_validate_separator_text(separator)
        end
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_isks_len to _ang_checked_length(value, "key")
        if ang_isks_len < 2 then
            give back {ok: no, exceeded: no, work: work}
        end
        if not text.starts_with(value, "~") then
            give back {ok: no, exceeded: no, work: work}
        end
        give back _ang_is_canonical_encoded_key_budgeted(value, separator, work)
    end

    to _ang_is_sanitized_key_shape(value, separator)
        set ang_isks_res to _ang_is_sanitized_key_shape_budgeted(value, separator, 0)
        if ang_isks_res.exceeded then
            give back no
        end
        give back ang_isks_res.ok
    end

    to _ang_sanitize_key_part_budgeted(part, separator, structural, work, enforce)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {part: nothing, exceeded: yes, work: work}
        end
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        set ang_skpb_sep_len to _ang_checked_length(separator, "separator")
        if ang_skpb_sep_len > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_sep_len, 12), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {part: nothing, exceeded: yes, work: work}
        end
        _ang_validate_separator_text(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        if not is_text(part) then
            _ang_fail("key parts must be text")
        end
        set ang_skpb_len to _ang_checked_length(part, "key part")
        if ang_skpb_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key part is too long")
        end
        // Charge worst-case UTF-8 validation at 4 bytes per scalar plus scan
        // overhead before validating or touching the payload bytes.
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_len, 4), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {part: nothing, exceeded: yes, work: work}
        end
        _ang_validate_text(part)
        if ang_skpb_len is 0 then
            _ang_fail("key parts must not be empty")
        end
        if text.starts_with(part, "~") or text.starts_with(part, "_") or _ang_is_reserved_key(part) then
            // Raw token parts are always literal payloads; only the final
            // composed key may accept a canonical pre-sanitized shape.
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_len, 16), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {part: nothing, exceeded: yes, work: work}
            end
            set ang_skpb_encoded to "~e" + _ang_hex_text(part)
            if ang_skpb_encoded is "~e" then
                _ang_fail("key parts must not be empty")
            end
            give back {part: ang_skpb_encoded, exceeded: no, work: work}
        end
        // Charge the unsafe-byte scan (conversion, validation, and scalar
        // scan) before running it.
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_len, 12), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {part: nothing, exceeded: yes, work: work}
        end
        if _ang_has_unsafe_key_char(part) then
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_len, 16), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {part: nothing, exceeded: yes, work: work}
            end
            set ang_skpb_encoded to "~e" + _ang_hex_text(part)
            if ang_skpb_encoded is "~e" then
                _ang_fail("key parts must not be empty")
            end
            give back {part: ang_skpb_encoded, exceeded: no, work: work}
        end
        if not structural then
            set ang_skpb_ov to _ang_part_separator_overlap_budgeted(part, separator, work, enforce)
            set work to ang_skpb_ov.work
            if ang_skpb_ov.exceeded then
                give back {part: nothing, exceeded: yes, work: work}
            end
            if ang_skpb_ov.overlap then
                set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_skpb_len, 16), 16))
                if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {part: nothing, exceeded: yes, work: work}
                end
                set ang_skpb_encoded to "~e" + _ang_hex_text(part)
                if ang_skpb_encoded is "~e" then
                    _ang_fail("key parts must not be empty")
                end
                give back {part: ang_skpb_encoded, exceeded: no, work: work}
            end
        end
        give back {part: part, exceeded: no, work: work}
    end

    to _ang_sanitize_key_part(part, separator, structural)
        set ang_skp_res to _ang_sanitize_key_part_budgeted(part, separator, structural, 0, yes)
        if ang_skp_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_skp_res.part
    end

    to _ang_hex_decoded_bytes(value)
        // value is "~e" + lowercase hex; return byte list or nothing.
        if not is_text(value) then
            _ang_fail("encoded key must be text")
        end
        set ang_hdb_len to _ang_checked_length(value, "encoded key")
        if ang_hdb_len > ANG_MAX_ENCODED_KEY_CHARS then
            _ang_fail("encoded key must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
        end
        _ang_validate_encoded_key(value)
        if not text.starts_with(value, "~e") then
            give back nothing
        end
        set ang_hdb_rest_len to ang_hdb_len - 2
        if ang_hdb_rest_len % 2 is not 0 then
            give back nothing
        end
        set ang_hdb_raw to nothing
        try
            set ang_hdb_raw to bytes.from_text(value)
        catch problem
            give back nothing
        end
        if not is_list(ang_hdb_raw) then
            give back nothing
        end
        if length(ang_hdb_raw) is not ang_hdb_len then
            give back nothing
        end
        give back _ang_decode_lower_hex_bytes(ang_hdb_raw, 2, ang_hdb_rest_len)
    end

    to _ang_sanitize_composed_key_budgeted(value, separator, work, enforce)
        set enforce to _ang_enforce_flag(enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {key: nothing, exceeded: yes, work: work}
        end
        set ang_sckb_sep_len to 0
        set ang_sckb_sep_bytes_len to 0
        if separator is not nothing then
            if not is_text(separator) then
                _ang_fail("separator must be text")
            end
            set ang_sckb_sep_len to _ang_checked_length(separator, "separator")
            if ang_sckb_sep_len > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sckb_sep_len, 12), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {key: nothing, exceeded: yes, work: work}
            end
            set ang_sckb_sep_bytes_len to _ang_utf8_preflight(separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        end
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_sck_len to _ang_checked_length(value, "key")
        if text.starts_with(value, "~") then
            if ang_sck_len > ANG_MAX_ENCODED_KEY_CHARS then
                _ang_fail("key must contain at most " + to_text(ANG_MAX_ENCODED_KEY_CHARS) + " characters")
            end
        else
            if ang_sck_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("key must contain at most " + to_text(ANG_MAX_INPUT_CHARS) + " characters")
            end
        end
        // Charge worst-case UTF-8 validation before touching payload bytes.
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 4), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {key: nothing, exceeded: yes, work: work}
        end
        if text.starts_with(value, "~") then
            set ang_sck_bytes_len to _ang_utf8_preflight(value, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        else
            set ang_sck_bytes_len to _ang_utf8_preflight(value, ANG_MAX_INPUT_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        end
        if ang_sck_len is 0 then
            _ang_fail("key must not be empty")
        end
        if text.starts_with(value, "~") then
            set ang_sck_shape_res to {ok: no, exceeded: no, work: work}
            if ang_sck_len >= 2 then
                set ang_sck_shape_res to _ang_is_canonical_encoded_key_budgeted(value, separator, work)
            end
            set work to ang_sck_shape_res.work
            if ang_sck_shape_res.exceeded then
                give back {key: nothing, exceeded: yes, work: work}
            end
            if ang_sck_shape_res.ok then
                // Mirrors the 2*joined_len preflight join charge accumulated
                // by _ang_key_window before allocation; total budget unchanged.
                set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 10), 16))
                if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {key: nothing, exceeded: yes, work: work}
                end
                if _ang_encoded_key_has_unsafe_bytes(value) then
                    set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 16), 16))
                    if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        give back {key: nothing, exceeded: yes, work: work}
                    end
                    give back {key: _ang_encoded_fallback_key(value), exceeded: no, work: work}
                end
                give back {key: value, exceeded: no, work: work}
            end
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 16), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {key: nothing, exceeded: yes, work: work}
            end
            give back {key: _ang_encoded_fallback_key(value), exceeded: no, work: work}
        end
        if text.starts_with(value, "_") or _ang_is_reserved_key(value) then
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 16), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {key: nothing, exceeded: yes, work: work}
            end
            give back {key: _ang_encoded_fallback_key(value), exceeded: no, work: work}
        end
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 12), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {key: nothing, exceeded: yes, work: work}
        end
        if _ang_text_has_unsafe_bytes(value) then
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 16), 16))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {key: nothing, exceeded: yes, work: work}
            end
            give back {key: _ang_encoded_fallback_key(value), exceeded: no, work: work}
        end
        if separator is not nothing then
            set ang_sck_ov to _ang_part_separator_overlap_budgeted(value, separator, work, enforce)
            set work to ang_sck_ov.work
            if ang_sck_ov.exceeded then
                give back {key: nothing, exceeded: yes, work: work}
            end
            if ang_sck_ov.overlap then
                if _ang_separator_allows_marker(separator) then
                    // Charge both the pre-split count scan and text.split at
                    // their native UTF-8 byte-product cost before either runs.
                    set ang_sck_split_cost to _ang_saturating_mul(ang_sck_bytes_len, ang_sckb_sep_bytes_len)
                    set work to _ang_saturating_add(work, _ang_saturating_mul(ang_sck_split_cost, 2))
                    set work to _ang_saturating_add(work, _ang_saturating_add(ang_sck_bytes_len, _ang_saturating_add(ang_sckb_sep_bytes_len, 16)))
                    if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        give back {key: nothing, exceeded: yes, work: work}
                    end
                    if text.count(value, separator) + 1 > ANG_MAX_TOKENS then
                        _ang_fail("canonical candidate exceeds work budget")
                    end
                    set ang_sck_split to text.split(value, separator)
                    set ang_sck_split_len to length(ang_sck_split)
                    if ang_sck_split_len > ANG_MAX_TOKENS then
                        _ang_fail("canonical candidate exceeds work budget")
                    end
                    if ang_sck_split_len > 1 then
                        set ang_sck_parts to []
                        set ang_sck_index to 0
                        set ang_sck_valid to yes
                        for each ang_sck_part in ang_sck_split
                            if ang_sck_part is "" then
                                set ang_sck_valid to no
                            else
                                set ang_sck_part_res to _ang_sanitize_key_part_budgeted(ang_sck_part, separator, no, work, enforce)
                                set work to ang_sck_part_res.work
                                if ang_sck_part_res.exceeded then
                                    give back {key: nothing, exceeded: yes, work: work}
                                end
                                set ang_sck_clean to ang_sck_part_res.part
                                if ang_sck_index is 0 and not text.starts_with(ang_sck_clean, "~") then
                                    set ang_sck_clean_len to _ang_checked_length(ang_sck_clean, "key part")
                                    set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_clean_len, 16), 16))
                                    if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                        give back {key: nothing, exceeded: yes, work: work}
                                    end
                                    set ang_sck_clean to _ang_encoded_fallback_key(ang_sck_clean)
                                end
                                if ang_sck_clean is "~e" then
                                    set ang_sck_valid to no
                                end
                                append("ang_sck_parts", ang_sck_clean)
                                set ang_sck_index to ang_sck_index + 1
                            end
                        end
                        if ang_sck_valid then
                            // Charge the sanitized candidate join before allocating it.
                            set ang_sck_join_chars to 0
                            for each ang_sck_join_part in ang_sck_parts
                                set ang_sck_join_chars to _ang_saturating_add(ang_sck_join_chars, _ang_checked_length(ang_sck_join_part, "key part"))
                            end
                            set ang_sck_join_chars to _ang_saturating_add(ang_sck_join_chars, _ang_saturating_mul(length(ang_sck_parts) - 1, ang_sckb_sep_len))
                            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_join_chars, 2), 16))
                            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                give back {key: nothing, exceeded: yes, work: work}
                            end
                            set ang_sck_candidate to join(ang_sck_parts, separator)
                            set ang_sck_can_res to _ang_is_canonical_encoded_key_budgeted(ang_sck_candidate, separator, work)
                            set work to ang_sck_can_res.work
                            if ang_sck_can_res.exceeded then
                                give back {key: nothing, exceeded: yes, work: work}
                            end
                            if ang_sck_can_res.ok then
                                give back {key: ang_sck_candidate, exceeded: no, work: work}
                            end
                        end
                    end
                end
                set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_sck_len, 16), 16))
                if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    give back {key: nothing, exceeded: yes, work: work}
                end
                give back {key: _ang_encoded_fallback_key(value), exceeded: no, work: work}
            end
        end
        give back {key: value, exceeded: no, work: work}
    end

    to _ang_sanitize_composed_key(value, separator)
        set ang_sck_res to _ang_sanitize_composed_key_budgeted(value, separator, 0, yes)
        if ang_sck_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_sck_res.key
    end

    to _ang_key_raw(value)
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_kr_len to length(value)
        if ang_kr_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is too long")
        end
        // UTF-8 validity and byte caps are enforced by _ang_hex_text on the
        // encoded branches and by _ang_text_has_unsafe_bytes on the plain
        // branch before any key is returned.
        if ang_kr_len is 0 then
            _ang_fail("key must not be empty")
        end
        if text.starts_with(value, "~") or text.starts_with(value, "_") then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_is_reserved_key(value) then
            give back "~e" + _ang_hex_text(value)
        end
        // Inline fast safe scan: most generated grams are short printable
        // ASCII or CJK text. Regex failures fail closed with a typed error.
        set ang_kr_fast_ok to no
        try
            set ang_kr_fast_ok to regex.is_match(value, ANG_SAFE_KEY_FAST_PATTERN)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if ang_kr_fast_ok then
            give back value
        end
        if _ang_text_has_unsafe_bytes(value) then
            give back "~e" + _ang_hex_text(value)
        end
        give back value
    end

    to _ang_key_raw_without_validation(value)
        // Reachable helpers must validate independently; keep this name as a
        // validated compatibility seam for older internal callers.
        give back _ang_key_raw(value)
    end

    to _ang_separator_is_structural(separator)
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        set ang_sis_length to _ang_checked_length(separator, "separator")
        if ang_sis_length > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_separator_text(separator)
        if ang_sis_length is 0 then
            give back yes
        end
        if ang_sis_length > 1 then
            give back yes
        end
        if _ang_has_unsafe_key_char(separator) then
            give back yes
        end
        if text.index_of(ANG_HEX_ALPHABET, separator) is not nothing then
            give back yes
        end
        give back no
    end

    to _ang_token_key_part(token, separator, structural)
        if not is_text(token) then
            _ang_fail("token must be text")
        end
        _ang_validate_separator_text(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        set ang_tkp_length to _ang_checked_length(token, "token")
        if ang_tkp_length > ANG_MAX_INPUT_CHARS then
            _ang_fail("token is too long")
        end
        _ang_validate_utf8_limited(token, ANG_MAX_INPUT_CHARS)
        if ang_tkp_length is 0 then
            _ang_fail("token must not be empty")
        end
        if text.starts_with(token, "~") or text.starts_with(token, "_") then
            give back "~e" + _ang_hex_text(token)
        end
        if _ang_is_reserved_key(token) then
            give back "~e" + _ang_hex_text(token)
        end
        if _ang_has_unsafe_key_char(token) then
            give back "~e" + _ang_hex_text(token)
        end
        if not structural then
            if _ang_part_separator_overlap(token, separator) then
                give back "~e" + _ang_hex_text(token)
            end
        end
        give back token
    end

    to _ang_token_key_parts(tokens, separator, structural)
        if not is_list(tokens) then
            _ang_fail("tokens must be a list")
        end
        if _ang_checked_length(tokens, "tokens") > ANG_MAX_TOKENS then
            _ang_fail("tokens must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        _ang_validate_separator_text(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        _ang_token_total_chars(tokens, "token key")
        set ang_tkps_out to []
        set ang_tkps_total_chars to 0
        for each ang_tkps_token in tokens
            set ang_tkps_part to nothing
            if structural then
                set ang_tkps_len_text to to_text(_ang_checked_length(ang_tkps_token, "token"))
                set ang_tkps_part to ang_tkps_len_text + ":" + _ang_hex_text(ang_tkps_token)
            else
                set ang_tkps_part to _ang_token_key_part(ang_tkps_token, separator, no)
            end
            set ang_tkps_total_chars to ang_tkps_total_chars + _ang_checked_length(ang_tkps_part, "token key part")
            if ang_tkps_total_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("key output is too large")
            end
            append("ang_tkps_out", ang_tkps_part)
        end
        give back ang_tkps_out
    end

    to _ang_check_key_budget(parts, size, sep_length, structural, label)
        set ang_ckb_label to _ang_label_text(label)
        if not is_list(parts) then
            _ang_fail(ang_ckb_label + " key parts must be a list")
        end
        set ang_ckb_size to _ang_size(size, ang_ckb_label + " n")
        set ang_ckb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_ckb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        set ang_ckb_total to _ang_checked_length(parts, ang_ckb_label + " tokens")
        if ang_ckb_total > ANG_MAX_TOKENS then
            _ang_fail(ang_ckb_label + " key parts must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        set ang_ckb_validate_index to 0
        while ang_ckb_validate_index < ang_ckb_total
            if not is_text(parts[ang_ckb_validate_index]) then
                _ang_fail(ang_ckb_label + " key parts must be text")
            end
            set ang_ckb_validate_index to ang_ckb_validate_index + 1
        end
        if ang_ckb_size > ang_ckb_total then
            give back nothing
        end
        set ang_ckb_windows to _ang_check_gram_budget(ang_ckb_total - ang_ckb_size + 1, ang_ckb_label)
        set ang_ckb_total_chars to 0
        if structural then
            set ang_ckb_header to "~m" + to_text(ang_ckb_size) + ":"
            set ang_ckb_header_chars to _ang_checked_length(ang_ckb_header, "key header")
            set ang_ckb_total_chars to _ang_saturating_mul(ang_ckb_windows, _ang_saturating_add(ang_ckb_header_chars, ang_ckb_size - 1))
        else if ang_ckb_size > 1 and ang_ckb_sep > 0 then
            _ang_check_sep_budget(ang_ckb_size, ang_ckb_sep, ang_ckb_label)
            set ang_ckb_total_chars to _ang_saturating_mul(_ang_saturating_mul(ang_ckb_windows, ang_ckb_size - 1), ang_ckb_sep)
        end
        set ang_ckb_max_start to ang_ckb_total - ang_ckb_size
        set ang_ckb_index to 0
        while ang_ckb_index < ang_ckb_total
            if not is_text(parts[ang_ckb_index]) then
                _ang_fail(ang_ckb_label + " key parts must be text")
            end
            set ang_ckb_start to ang_ckb_index - ang_ckb_size + 1
            if ang_ckb_start < 0 then
                set ang_ckb_start to 0
            end
            set ang_ckb_end to ang_ckb_index
            if ang_ckb_end > ang_ckb_max_start then
                set ang_ckb_end to ang_ckb_max_start
            end
            if ang_ckb_end >= ang_ckb_start then
                set ang_ckb_coverage to ang_ckb_end - ang_ckb_start + 1
                set ang_ckb_part_chars to _ang_checked_length(parts[ang_ckb_index], "token key part")
                set ang_ckb_total_chars to _ang_saturating_add(ang_ckb_total_chars, _ang_saturating_mul(ang_ckb_part_chars, ang_ckb_coverage))
                if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail(ang_ckb_label + " output is too large")
                end
            end
            set ang_ckb_index to ang_ckb_index + 1
        end
        if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(ang_ckb_label + " output is too large")
        end
        give back nothing
    end

    to _ang_key_window(parts, start, size, separator, structural)
        if not is_list(parts) then
            _ang_fail("key parts must be a list")
        end
        set ang_kw_total to _ang_checked_length(parts, "key parts")
        if not _ang_is_whole_number(start) or start < 0 then
            _ang_fail("key start must be a non-negative whole number")
        end
        set ang_kw_start to math.floor(start)
        set ang_kw_size to _ang_size(size, "key window size")
        if ang_kw_start > ang_kw_total or ang_kw_start + ang_kw_size > ang_kw_total then
            _ang_fail("key window is out of range")
        end
        set ang_kw_sep_len to _ang_validate_separator_text(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        if not structural then
            _ang_check_sep_budget(ang_kw_size, ang_kw_sep_len, "key")
            // Raw output length is a hard pre-check so an oversized plain
            // window fails deterministically before any canonical work.
            set ang_kw_raw_len to 0
            set ang_kw_raw_index to 0
            while ang_kw_raw_index < ang_kw_size
                set ang_kw_raw_check to parts[ang_kw_start + ang_kw_raw_index]
                if not is_text(ang_kw_raw_check) then
                    _ang_fail("key parts must be text")
                end
                if ang_kw_raw_index > 0 then
                    set ang_kw_raw_len to _ang_saturating_add(ang_kw_raw_len, ang_kw_sep_len)
                end
                set ang_kw_raw_len to _ang_saturating_add(ang_kw_raw_len, _ang_checked_length(ang_kw_raw_check, "key part"))
                if ang_kw_raw_len > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("key output is too large")
                end
                set ang_kw_raw_index to ang_kw_raw_index + 1
            end
        end
        // Validate and normalize every selected part at this reachable seam so
        // direct calls cannot inject reserved or non-canonical composed keys.
        set ang_kw_composed to ""
        set ang_kw_work to 0
        if structural then
            // Structural keys must use the exact generator schema. Re-encode
            // raw selected parts through the same token descriptor encoder.
            set ang_kw_selected to []
            set ang_kw_offset to 0
            while ang_kw_offset < ang_kw_size
                set ang_kw_sel_part to parts[ang_kw_start + ang_kw_offset]
                if not is_text(ang_kw_sel_part) then
                    _ang_fail("key parts must be text")
                end
                if _ang_checked_length(ang_kw_sel_part, "key part") is 0 then
                    _ang_fail("key parts must not be empty")
                end
                append("ang_kw_selected", ang_kw_sel_part)
                set ang_kw_offset to ang_kw_offset + 1
            end
            set ang_kw_parts to _ang_token_key_parts(ang_kw_selected, separator, yes)
            set ang_kw_header to "~m" + to_text(ang_kw_size) + ":"
            set ang_kw_joined_len to _ang_checked_length(ang_kw_header, "key header")
            set ang_kw_offset to 0
            while ang_kw_offset < length(ang_kw_parts)
                if ang_kw_offset > 0 then
                    set ang_kw_joined_len to ang_kw_joined_len + 1
                end
                set ang_kw_part_len to _ang_checked_length(ang_kw_parts[ang_kw_offset], "token key part")
                set ang_kw_joined_len to ang_kw_joined_len + ang_kw_part_len
                if ang_kw_joined_len > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("key output is too large")
                end
                set ang_kw_offset to ang_kw_offset + 1
            end
            // Preflight the final join plus the sanitizer's deterministic
            // validation work before allocating the joined key. Estimate matches
            // the canonical ~m sanitizer path (initial preflight + canonical
            // return charge) so valid generated keys are never pre-rejected.
            set ang_kw_join_work to _ang_saturating_mul(ang_kw_joined_len, 2)
            set ang_kw_sanitize_estimate to _ang_saturating_mul(ang_kw_joined_len, 16)
            set ang_kw_preflight to _ang_saturating_add(ang_kw_work, _ang_saturating_add(ang_kw_join_work, ang_kw_sanitize_estimate))
            if ang_kw_preflight > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("canonical candidate exceeds work budget")
            end
            set ang_kw_work to _ang_saturating_add(ang_kw_work, ang_kw_join_work)
            set ang_kw_composed to ang_kw_header + join(ang_kw_parts, ",")
        else if ang_kw_size > 1 and not _ang_separator_allows_marker(separator) then
            // Multi-part keys whose separator cannot safely carry the ~e
            // marker (empty, hex-leading, unsafe, or ambiguous) use the
            // self-describing ~c encoding so distinct windows cannot collide.
            set ang_kw_parts to []
            set ang_kw_header to "~c" + to_text(ang_kw_size) + ":"
            set ang_kw_joined_len to _ang_checked_length(ang_kw_header, "key header")
            set ang_kw_offset to 0
            while ang_kw_offset < ang_kw_size
                set ang_kw_raw_part to parts[ang_kw_start + ang_kw_offset]
                if not is_text(ang_kw_raw_part) then
                    _ang_fail("key parts must be text")
                end
                set ang_kw_part_len to _ang_checked_length(ang_kw_raw_part, "key part")
                if ang_kw_part_len is 0 then
                    _ang_fail("key parts must not be empty")
                end
                if ang_kw_part_len > ANG_MAX_INPUT_CHARS then
                    _ang_fail("key part is too long")
                end
                set ang_kw_work to _ang_saturating_add(ang_kw_work, _ang_saturating_add(_ang_saturating_mul(ang_kw_part_len, 2), 16))
                if ang_kw_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    _ang_fail("canonical candidate exceeds work budget")
                end
                _ang_validate_text(ang_kw_raw_part)
                set ang_kw_work to _ang_saturating_add(ang_kw_work, _ang_saturating_add(_ang_saturating_mul(ang_kw_part_len, 8), 16))
                if ang_kw_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    _ang_fail("canonical candidate exceeds work budget")
                end
                if ang_kw_part_len is 0 then
                    _ang_fail("key parts must not be empty")
                else
                    set ang_kw_segment to to_text(ang_kw_part_len) + ":" + _ang_hex_text(ang_kw_raw_part)
                end
                if ang_kw_offset > 0 then
                    set ang_kw_joined_len to ang_kw_joined_len + 1
                end
                set ang_kw_joined_len to ang_kw_joined_len + _ang_checked_length(ang_kw_segment, "key part")
                if ang_kw_joined_len > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("key output is too large")
                end
                append("ang_kw_parts", ang_kw_segment)
                set ang_kw_offset to ang_kw_offset + 1
            end
            set ang_kw_join_work to _ang_saturating_mul(ang_kw_joined_len, 2)
            set ang_kw_sanitize_estimate to _ang_saturating_mul(ang_kw_joined_len, 16)
            set ang_kw_preflight to _ang_saturating_add(ang_kw_work, _ang_saturating_add(ang_kw_join_work, ang_kw_sanitize_estimate))
            if ang_kw_preflight > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("canonical candidate exceeds work budget")
            end
            set ang_kw_work to _ang_saturating_add(ang_kw_work, ang_kw_join_work)
            set ang_kw_composed to ang_kw_header + join(ang_kw_parts, ",")
        else
            set ang_kw_parts to []
            set ang_kw_joined_len to 0
            set ang_kw_marker to no
            if ang_kw_size > 1 and _ang_separator_allows_marker(separator) then
                set ang_kw_marker to yes
            end
            set ang_kw_offset to 0
            while ang_kw_offset < ang_kw_size
                set ang_kw_raw_part to parts[ang_kw_start + ang_kw_offset]
                if not is_text(ang_kw_raw_part) then
                    _ang_fail("key parts must be text")
                end
                if _ang_checked_length(ang_kw_raw_part, "key part") is 0 then
                    _ang_fail("key parts must not be empty")
                end
                set ang_kw_part_res to _ang_sanitize_key_part_budgeted(ang_kw_raw_part, separator, no, ang_kw_work, yes)
                set ang_kw_work to ang_kw_part_res.work
                if ang_kw_part_res.exceeded then
                    _ang_fail("canonical candidate exceeds work budget")
                end
                set ang_kw_part to ang_kw_part_res.part
                if ang_kw_marker and ang_kw_offset is 0 and not text.starts_with(ang_kw_part, "~") then
                    set ang_kw_work to _ang_saturating_add(ang_kw_work, _ang_saturating_add(_ang_saturating_mul(_ang_checked_length(ang_kw_part, "key part"), 8), 16))
                    if ang_kw_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                        _ang_fail("canonical candidate exceeds work budget")
                    end
                    set ang_kw_part to "~e" + _ang_hex_text(ang_kw_part)
                end
                set ang_kw_part_len to _ang_checked_length(ang_kw_part, "key part")
                if ang_kw_offset > 0 then
                    set ang_kw_joined_len to ang_kw_joined_len + ang_kw_sep_len
                end
                set ang_kw_joined_len to ang_kw_joined_len + ang_kw_part_len
                if ang_kw_joined_len > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("key output is too large")
                end
                append("ang_kw_parts", ang_kw_part)
                set ang_kw_offset to ang_kw_offset + 1
            end
            set ang_kw_join_work to _ang_saturating_mul(ang_kw_joined_len, 2)
            set ang_kw_sanitize_estimate to _ang_saturating_mul(ang_kw_joined_len, 16)
            set ang_kw_preflight to _ang_saturating_add(ang_kw_work, _ang_saturating_add(ang_kw_join_work, ang_kw_sanitize_estimate))
            if ang_kw_preflight > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("canonical candidate exceeds work budget")
            end
            set ang_kw_work to _ang_saturating_add(ang_kw_work, ang_kw_join_work)
            set ang_kw_composed to join(ang_kw_parts, separator)
        end
        set ang_kw_san_res to _ang_sanitize_composed_key_budgeted(ang_kw_composed, separator, ang_kw_work, yes)
        if ang_kw_san_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        set ang_kw_composed to ang_kw_san_res.key
        if _ang_checked_length(ang_kw_composed, "key") > ANG_MAX_OUTPUT_CHARS then
            _ang_fail("key output is too large")
        end
        give back ang_kw_composed
    end

    to _ang_count_put(counter, key)
        if not is_record(counter) then
            _ang_fail("counter must be a record")
        end
        if not is_text(key) then
            _ang_fail("counter key must be text")
        end
        set ang_cp_key_len to _ang_checked_length(key, "counter key")
        if ang_cp_key_len is 0 then
            _ang_fail("counter key must not be empty")
        end
        if text.starts_with(key, "~") then
            if ang_cp_key_len > ANG_MAX_ENCODED_KEY_CHARS then
                _ang_fail("counter key is too long")
            end
        else
            if ang_cp_key_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("counter key is too long")
            end
        end
        _ang_validate_encoded_key(key)
        if _ang_is_reserved_key(key) then
            _ang_fail("counter key must not be reserved")
        end
        if text.starts_with(key, "_") then
            _ang_fail("counter key must not start with reserved prefixes")
        end
        if text.starts_with(key, "~") then
            if not _ang_is_sanitized_key_shape(key, nothing) then
                _ang_fail("counter key must not start with reserved prefixes")
            end
        end
        if _ang_encoded_key_has_unsafe_bytes(key) then
            _ang_fail("counter key must not contain unsafe characters")
        end
        set ang_cp_found to nothing
        try
            set ang_cp_found to collections.get(counter, key)
        catch problem
            _ang_fail("counter must support key lookup")
        end
        if not is_record(ang_cp_found) then
            _ang_fail("counter lookup is invalid")
        end
        set ang_cp_value to nothing
        try
            set ang_cp_value to ang_cp_found.value
        catch problem
            _ang_fail("counter lookup is invalid")
        end
        if not _ang_is_whole_number(ang_cp_value) or ang_cp_value < 0 then
            _ang_fail("counter value must be a non-negative whole number")
        end
        set ang_cp_count to ang_cp_value + 1
        if not _ang_is_whole_number(ang_cp_count) or ang_cp_count > ANG_MAX_SAFE_INTEGER then
            _ang_fail("counter count is too large")
        end
        set ang_cp_updated to nothing
        try
            set ang_cp_updated to collections.put(counter, key, ang_cp_count)
        catch problem
            _ang_fail("counter update failed")
        end
        if not is_record(ang_cp_updated) then
            _ang_fail("counter update failed")
        end
        give back ang_cp_updated
    end

    to _ang_group_validated_keys(keys, work)
        // Deterministic comparison-sort grouping. Native sorts handle the
        // linearithmic key and first-appearance ordering without quadratic
        // dictionary copies, and their worst-case comparison bound is charged
        // against ANG_MAX_CANONICAL_CANDIDATE_WORK before either sort runs.
        set ang_gvk_work to _ang_checked_whole_count(work, "canonical work")
        if ang_gvk_work >= ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("keys exceed canonical work budget")
        end
        set ang_gvk_total to _ang_checked_length(keys, "keys")
        set ang_gvk_key_len_sum to 0
        for each ang_gvk_len_key in keys
            if not is_text(ang_gvk_len_key) then
                _ang_fail("keys must be text")
            end
            set ang_gvk_key_len to length(ang_gvk_len_key)
            if ang_gvk_key_len is 0 then
                _ang_fail("keys must not be empty")
            end
            set ang_gvk_key_len_sum to ang_gvk_key_len_sum + ang_gvk_key_len
            if ang_gvk_key_len_sum > ANG_MAX_SAFE_INTEGER then
                _ang_fail("keys exceed canonical work budget")
            end
        end
        set ang_gvk_log to 1
        set ang_gvk_pow to 2
        while ang_gvk_pow < ang_gvk_total
            set ang_gvk_log to ang_gvk_log + 1
            set ang_gvk_pow to _ang_saturating_mul(ang_gvk_pow, 2)
        end
        // Comparison sorts can compare a shared-prefix length on each of
        // O(log n) levels, so worst-case compared characters can reach
        // key_len_sum * log2(n). Charge that full prefix factor plus 1.5x
        // n*log2(n) comparison overhead before either native sort runs.
        set ang_gvk_compare_factor to ang_gvk_log
        if ang_gvk_compare_factor < 1 then
            set ang_gvk_compare_factor to 1
        end
        set ang_gvk_total_log to _ang_saturating_mul(ang_gvk_total, ang_gvk_log)
        set ang_gvk_half_nlog to math.floor(ang_gvk_total_log / 2)
        set ang_gvk_sort_cost to _ang_saturating_add(_ang_saturating_mul(ang_gvk_key_len_sum, ang_gvk_compare_factor), _ang_saturating_add(ang_gvk_total_log, ang_gvk_half_nlog))
        set ang_gvk_work to _ang_saturating_add(ang_gvk_work, ang_gvk_sort_cost)
        if ang_gvk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("keys exceed canonical work budget")
        end
        set ang_gvk_sortable to []
        set ang_gvk_index to 0
        for each ang_gvk_key in keys
            append("ang_gvk_sortable", {key: ang_gvk_key, first: ang_gvk_index})
            set ang_gvk_index to ang_gvk_index + 1
        end
        set ang_gvk_sorted to sort(ang_gvk_sortable, "key")
        set ang_gvk_groups to []
        set ang_gvk_have to no
        set ang_gvk_cur_key to ""
        set ang_gvk_cur_count to 0
        set ang_gvk_cur_first to 0
        for each ang_gvk_item in ang_gvk_sorted
            if ang_gvk_have and ang_gvk_item.key is ang_gvk_cur_key then
                set ang_gvk_cur_count to ang_gvk_cur_count + 1
                if ang_gvk_item.first < ang_gvk_cur_first then
                    set ang_gvk_cur_first to ang_gvk_item.first
                end
            else
                if ang_gvk_have then
                    append("ang_gvk_groups", {key: ang_gvk_cur_key, count: ang_gvk_cur_count, first: ang_gvk_cur_first})
                end
                set ang_gvk_have to yes
                set ang_gvk_cur_key to ang_gvk_item.key
                set ang_gvk_cur_count to 1
                set ang_gvk_cur_first to ang_gvk_item.first
            end
        end
        if ang_gvk_have then
            append("ang_gvk_groups", {key: ang_gvk_cur_key, count: ang_gvk_cur_count, first: ang_gvk_cur_first})
        end
        set ang_gvk_ordered to sort(ang_gvk_groups, "first")
        set ang_gvk_entries to []
        for each ang_gvk_group in ang_gvk_ordered
            append("ang_gvk_entries", [ang_gvk_group.key, ang_gvk_group.count])
        end
        give back {entries: ang_gvk_entries}
    end

    to _ang_count_keys(keys)
        if not is_list(keys) then
            _ang_fail("keys must be a list")
        end
        set ang_ck_total to _ang_checked_length(keys, "keys")
        if ang_ck_total > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("keys must contain at most " + to_text(ANG_MAX_OUTPUT_GRAMS) + " keys")
        end
        set ang_ck_total_chars to 0
        set ang_ck_canonical_work to 0
        set ang_ck_index to 0
        for each ang_ck_key in keys
            if not is_text(ang_ck_key) then
                _ang_fail("keys must be text")
            end
            set ang_ck_key_len to length(ang_ck_key)
            if ang_ck_key_len is 0 then
                _ang_fail("keys must not be empty")
            end
            if text.starts_with(ang_ck_key, "~") then
                if ang_ck_key_len > ANG_MAX_ENCODED_KEY_CHARS then
                    _ang_fail("key is too long")
                end
            else
                if ang_ck_key_len > ANG_MAX_INPUT_CHARS then
                    _ang_fail("key is too long")
                end
            end
            if _ang_is_reserved_key(ang_ck_key) then
                _ang_fail("keys must not be reserved")
            end
            if text.starts_with(ang_ck_key, "_") then
                _ang_fail("keys must not start with reserved prefixes")
            end
            if text.starts_with(ang_ck_key, "~") then
                set ang_ck_shape_res to _ang_is_sanitized_key_shape_budgeted(ang_ck_key, nothing, ang_ck_canonical_work)
                set ang_ck_canonical_work to ang_ck_shape_res.work
                if ang_ck_shape_res.exceeded then
                    _ang_fail("keys must not start with reserved prefixes")
                end
                if not ang_ck_shape_res.ok then
                    _ang_fail("keys must not start with reserved prefixes")
                end
            end
            if _ang_encoded_key_has_unsafe_bytes(ang_ck_key) then
                _ang_fail("keys must not contain unsafe characters")
            end
            set ang_ck_total_chars to ang_ck_total_chars + ang_ck_key_len
            if ang_ck_total_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("keys are too large")
            end
            // Charge deterministic per-key work before the budgeted sort.
            set ang_ck_canonical_work to _ang_saturating_add(ang_ck_canonical_work, _ang_saturating_add(_ang_saturating_mul(ang_ck_key_len, 2), 16))
            if ang_ck_canonical_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("keys exceed canonical work budget")
            end
            set ang_ck_index to ang_ck_index + 1
        end
        give back _ang_group_validated_keys(keys, ang_ck_canonical_work)
    end

    to _ang_count_token_ngrams(tokens, size, separator)
        if not is_list(tokens) then
            _ang_fail("ngram_frequencies tokens must be a list")
        end
        set ang_ctn_size to _ang_size(size, "ngram_frequencies n")
        set ang_ctn_joiner_len to _ang_validate_separator_text(separator)
        set ang_ctn_keys to []
        set ang_ctn_total to _ang_checked_length(tokens, "tokens")
        _ang_check_token_budget(tokens, ang_ctn_size, ang_ctn_joiner_len, "ngram_frequencies")
        if ang_ctn_size > ang_ctn_total then
            give back _ang_count_keys(ang_ctn_keys)
        end
        // Canonical token keys always use the self-describing structural
        // schema, independent of separator, n, or token contents.
        set ang_ctn_structural to yes
        set ang_ctn_parts to _ang_token_key_parts(tokens, separator, ang_ctn_structural)
        _ang_check_key_budget(ang_ctn_parts, ang_ctn_size, ang_ctn_joiner_len, ang_ctn_structural, "ngram_frequencies")
        set ang_ctn_key_chars to 0
        set ang_ctn_index to 0
        while ang_ctn_index + ang_ctn_size <= ang_ctn_total
            set ang_ctn_window to []
            set ang_ctn_offset to 0
            while ang_ctn_offset < ang_ctn_size
                append("ang_ctn_window", tokens[ang_ctn_index + ang_ctn_offset])
                set ang_ctn_offset to ang_ctn_offset + 1
            end
            set ang_ctn_key to _ang_key_window(ang_ctn_window, 0, ang_ctn_size, separator, ang_ctn_structural)
            set ang_ctn_key_chars to ang_ctn_key_chars + _ang_checked_length(ang_ctn_key, "key")
            if ang_ctn_key_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("ngram_frequencies output is too large")
            end
            append("ang_ctn_keys", ang_ctn_key)
            set ang_ctn_index to ang_ctn_index + 1
        end
        give back _ang_group_generated_keys(ang_ctn_keys)
    end

    to _ang_count_sanitized_keys(keys)
        // Group canonical keys in first-appearance order. This seam is
        // directly reachable by module callers, so enforce the same key
        // invariants and aggregate work/character budgets as the public path.
        if not is_list(keys) then
            _ang_fail("keys must be a list")
        end
        set ang_csk_total to _ang_checked_length(keys, "keys")
        if ang_csk_total > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("keys must contain at most " + to_text(ANG_MAX_OUTPUT_GRAMS) + " keys")
        end
        set ang_csk_index to 0
        set ang_csk_total_chars to 0
        set ang_csk_canonical_work to 0
        for each ang_csk_key in keys
            if not is_text(ang_csk_key) then
                _ang_fail("keys must be text")
            end
            set ang_csk_key_len to length(ang_csk_key)
            if ang_csk_key_len is 0 then
                _ang_fail("keys must not be empty")
            end
            set ang_csk_is_tilde to text.starts_with(ang_csk_key, "~")
            if ang_csk_is_tilde then
                if ang_csk_key_len > ANG_MAX_ENCODED_KEY_CHARS then
                    _ang_fail("key is too long")
                end
            else if ang_csk_key_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("key is too long")
            end
            if ang_csk_key is "index" or ang_csk_key is "count" or ang_csk_key is "_fields" or ang_csk_key is "_asdict" or ang_csk_key is "_replace" or ang_csk_key is "_make" then
                _ang_fail("keys must not be reserved")
            end
            if text.starts_with(ang_csk_key, "_") then
                _ang_fail("keys must not start with reserved prefixes")
            end
            if ang_csk_is_tilde then
                set ang_csk_shape_res to _ang_is_sanitized_key_shape_budgeted(ang_csk_key, nothing, ang_csk_canonical_work)
                set ang_csk_canonical_work to ang_csk_shape_res.work
                if ang_csk_shape_res.exceeded then
                    _ang_fail("keys must not start with reserved prefixes")
                end
                if not ang_csk_shape_res.ok then
                    _ang_fail("keys must not start with reserved prefixes")
                end
            end
            set ang_csk_fast_ok to no
            try
                set ang_csk_fast_ok to regex.is_match(ang_csk_key, ANG_SAFE_KEY_FAST_PATTERN)
            catch problem
                _ang_fail("keys must not contain unsafe characters")
            end
            if not ang_csk_fast_ok then
                if _ang_encoded_key_has_unsafe_bytes(ang_csk_key) then
                    _ang_fail("keys must not contain unsafe characters")
                end
            end
            set ang_csk_total_chars to ang_csk_total_chars + ang_csk_key_len
            if ang_csk_total_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("keys are too large")
            end
            // Deterministic per-key charge plus budgeted comparison-sort grouping.
            set ang_csk_canonical_work to ang_csk_canonical_work + ang_csk_key_len + 1
            if ang_csk_canonical_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("keys exceed canonical work budget")
            end
            set ang_csk_index to ang_csk_index + 1
        end
        give back _ang_group_validated_keys(keys, ang_csk_canonical_work)
    end

    to _ang_group_generated_keys(keys)
        // Module-reachable seam: never trust caller shape. Route through the
        // same full validation, canonical-shape checks, work budget, and
        // linear first-appearance grouping as _ang_count_sanitized_keys.
        give back _ang_count_sanitized_keys(keys)
    end

    to _ang_generated_counter_result(counter)
        // Reachable seam: even generated counters must pass the same
        // structural, canonical-shape, reserved-key, and uniqueness checks as
        // every other public counter result rather than trusting caller data.
        give back _ang_counter_result_impl(counter, yes)
    end

    to _ang_count_raw_ngrams_trusted(grams)
        // Reachable trusted alias validates every raw gram and sanitizes it
        // through the same key encoder before canonical key validation.
        if not is_list(grams) then
            _ang_fail("ngram_frequencies grams must be a list")
        end
        set ang_crt_keys to []
        set ang_crt_total to _ang_checked_length(grams, "ngrams")
        if ang_crt_total > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("ngram_frequencies would produce too many n-grams")
        end
        set ang_crt_key_chars to 0
        for each ang_crt_gram in grams
            if not is_text(ang_crt_gram) then
                _ang_fail("grams must be text")
            end
            set ang_crt_len to length(ang_crt_gram)
            if ang_crt_len is 0 then
                _ang_fail("grams must not be empty")
            end
            if ang_crt_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("grams is too long")
            end
            set ang_crt_key to _ang_key_raw(ang_crt_gram)
            set ang_crt_key_chars to ang_crt_key_chars + length(ang_crt_key)
            if ang_crt_key_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("ngram_frequencies output is too large")
            end
            append("ang_crt_keys", ang_crt_key)
        end
        give back _ang_group_generated_keys(ang_crt_keys)
    end

    to _ang_counter_result_impl(counter, trusted)
        if trusted is not yes and trusted is not no then
            _ang_fail("counter trust flag must be yes or no")
        end
        if not is_record(counter) then
            _ang_fail("counter must be a record")
        end
        set ang_cres_entries to nothing
        try
            set ang_cres_entries to counter.entries
        catch problem
            _ang_fail("counter must expose entries")
        end
        if not is_list(ang_cres_entries) then
            _ang_fail("counter entries must be a list")
        end
        if _ang_checked_length(ang_cres_entries, "counter entries") > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("counter has too many entries")
        end
        set ang_cres_names to []
        set ang_cres_counts to []
        set ang_cres_pairs to []
        set ang_cres_name_chars to 0
        set ang_cres_canonical_work to 0
        for each ang_cres_entry in ang_cres_entries
            if not is_list(ang_cres_entry) then
                _ang_fail("counter entries must be pairs")
            end
            if _ang_checked_length(ang_cres_entry, "counter entry") is not 2 then
                _ang_fail("counter entries must be pairs")
            end
            set ang_cres_name to ang_cres_entry[0]
            if not is_text(ang_cres_name) then
                _ang_fail("counter entry names must be text")
            end
            set ang_cres_name_len to _ang_checked_length(ang_cres_name, "counter entry name")
            if ang_cres_name_len is 0 then
                _ang_fail("counter entry names must not be empty")
            end
            if text.starts_with(ang_cres_name, "~") then
                if ang_cres_name_len > ANG_MAX_ENCODED_KEY_CHARS then
                    _ang_fail("counter entry name is too long")
                end
            else if ang_cres_name_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("counter entry name is too long")
            end
            set ang_cres_name_chars to ang_cres_name_chars + ang_cres_name_len
            if ang_cres_name_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("counter entry names are too large")
            end
            set ang_cres_canonical_work to _ang_saturating_add(ang_cres_canonical_work, _ang_saturating_add(ang_cres_name_len, 1))
            if ang_cres_canonical_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("counter entry names exceed canonical work budget")
            end
            set ang_cres_count to _ang_checked_whole_count(ang_cres_entry[1], "counter entry count")
            append("ang_cres_pairs", [ang_cres_name, ang_cres_count])
        end
        for each ang_cres_pair in ang_cres_pairs
            set ang_cres_name to ang_cres_pair[0]
            if _ang_is_reserved_key(ang_cres_name) then
                _ang_fail("counter entry names must not be reserved")
            end
            if text.starts_with(ang_cres_name, "_") then
                _ang_fail("counter entry names must not start with reserved prefixes")
            end
            if text.starts_with(ang_cres_name, "~") then
                // Internal sanitized keys start with "~e" (hex encoded, possibly
                // composed with safe tokens) or "~m" (structural token key); all
                // other "~" prefixes require the strict public counter path.
                if trusted is not yes then
                    _ang_fail("counter entry names must not start with reserved prefixes")
                end
                set ang_cres_shape_res to _ang_is_sanitized_key_shape_budgeted(ang_cres_name, nothing, ang_cres_canonical_work)
                set ang_cres_canonical_work to ang_cres_shape_res.work
                if ang_cres_shape_res.exceeded then
                    _ang_fail("counter entry names exceed canonical work budget")
                end
                if not ang_cres_shape_res.ok then
                    _ang_fail("counter entry names must not start with reserved prefixes")
                end
            end
            if _ang_encoded_key_has_unsafe_bytes(ang_cres_name) then
                _ang_fail("counter entry names must not contain unsafe characters")
            end
            append("ang_cres_names", ang_cres_name)
            append("ang_cres_counts", ang_cres_pair[1])
        end
        // Deterministic sort-based duplicate detection with a comparison work
        // charge; avoids quadratic dictionary copies on large result tables.
        set ang_cres_dup_log to 1
        set ang_cres_dup_pow to 2
        set ang_cres_count to length(ang_cres_names)
        while ang_cres_dup_pow < ang_cres_count
            set ang_cres_dup_log to ang_cres_dup_log + 1
            set ang_cres_dup_pow to _ang_saturating_mul(ang_cres_dup_pow, 2)
        end
        // Comparison sort and duplicate-detection proof scans cost
        // O(compared characters): scale the name length sum by log(n), then
        // add the linear duplicate-proof scan.
        set ang_cres_sort_cost to _ang_saturating_add(_ang_saturating_mul(ang_cres_name_chars, ang_cres_dup_log), ang_cres_name_chars)
        set ang_cres_canonical_work to _ang_saturating_add(ang_cres_canonical_work, ang_cres_sort_cost)
        if ang_cres_canonical_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("counter entry names exceed canonical work budget")
        end
        set ang_cres_sorted_names to sort(ang_cres_names)
        set ang_cres_prev_name to nothing
        for each ang_cres_dup_name in ang_cres_sorted_names
            if ang_cres_prev_name is ang_cres_dup_name then
                _ang_fail("counter entry names must be unique")
            end
            set ang_cres_prev_name to ang_cres_dup_name
        end
        set ang_cres_result to nothing
        try
            set ang_cres_result to collections.namedtuple(ang_cres_names, ang_cres_counts)
        catch problem
            _ang_fail("counter entries are invalid")
        end
        give back ang_cres_result
    end

    to _ang_counter_result(counter)
        give back _ang_counter_result_impl(counter, no)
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
                set ang_nf_counter to _ang_count_raw_ngrams_trusted(_ang_char_ngrams(value, ang_nf_size, options))
            else
                set ang_nf_tokens to _ang_token_list(value, "ngram_frequencies value")
                if ang_nf_lower then
                    set ang_nf_tokens to _ang_lower_tokens(ang_nf_tokens)
                end
                set ang_nf_counter to _ang_count_token_ngrams(ang_nf_tokens, ang_nf_size, ang_nf_separator)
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
            set ang_nf_counter to _ang_count_token_ngrams(ang_nf_tokens, ang_nf_size, ang_nf_separator)
        else
            _ang_fail("ngram_frequencies value must be text or a list")
        end
        give back _ang_generated_counter_result(ang_nf_counter)
    end

    to _ang_decode_ngram_key_part(part, work, allow_empty_marker)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("key validation exceeds canonical work budget")
        end
        if not is_text(part) or part is "" then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_part_len to _ang_checked_length(part, "key part")
        // Charge worst-case UTF-8 validation at four bytes per scalar before
        // validating; re-check the cumulative budget so repeated parts cannot
        // multiply uncharged validation work.
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_dnkh_part_len, 4), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("key validation exceeds canonical work budget")
        end
        _ang_validate_utf8_limited(part, ANG_MAX_ENCODED_KEY_CHARS)
        // Charge regex, slicing, and hex decode work before touching payload.
        set work to _ang_saturating_add(work, _ang_saturating_add(_ang_saturating_mul(ang_dnkh_part_len, 12), 16))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("key validation exceeds canonical work budget")
        end
        if part is "~e" then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_colon to text.index_of(part, ":")
        if ang_dnkh_colon is nothing or ang_dnkh_colon <= 0 then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_digits to text.slice(part, 0, ang_dnkh_colon)
        if text.starts_with(ang_dnkh_digits, "0") or not regex.is_match(ang_dnkh_digits, "\\A[0-9]+\\z") then
            _ang_fail("key is not a canonical ngram key")
        end
        if _ang_decimal_exceeds_limit(ang_dnkh_digits, ANG_MAX_INPUT_CHARS) then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_hex to text.slice(part, ang_dnkh_colon + 1, ang_dnkh_part_len - ang_dnkh_colon - 1)
        if ang_dnkh_hex is "" or length(ang_dnkh_hex) % 2 is not 0 then
            _ang_fail("key is not a canonical ngram key")
        end
        if not regex.is_match(ang_dnkh_hex, "\\A[0-9a-f]+\\z") then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_token to _ang_hex_token_text(ang_dnkh_hex)
        if ang_dnkh_token is nothing then
            _ang_fail("key is not a canonical ngram key")
        end
        if ang_dnkh_token is "" then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnkh_token_len to _ang_checked_length(ang_dnkh_token, "decoded key part")
        if ang_dnkh_token_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is not a canonical ngram key")
        end
        if to_text(ang_dnkh_token_len) is not ang_dnkh_digits then
            _ang_fail("key is not a canonical ngram key")
        end
        give back {token: ang_dnkh_token, work: work}
    end

    to _ang_decode_result(key, kind, tokens, separator)
        if not is_list(tokens) then
            _ang_fail("decoded key tokens are invalid")
        end
        set ang_dr_count to _ang_checked_length(tokens, "decoded tokens")
        if ang_dr_count > ANG_MAX_TOKENS then
            _ang_fail("decoded key has too many tokens")
        end
        set ang_dr_sep_len to _ang_validate_separator_text(separator)
        set ang_dr_total to 0
        for each ang_dr_token in tokens
            if not is_text(ang_dr_token) then
                _ang_fail("decoded key tokens are invalid")
            end
            set ang_dr_len to _ang_checked_length(ang_dr_token, "decoded token")
            if ang_dr_len is 0 then
                _ang_fail("key is not a canonical ngram key")
            end
            if ang_dr_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("decoded key token is too long")
            end
            set ang_dr_total to _ang_saturating_add(ang_dr_total, ang_dr_len)
            if ang_dr_total > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("decoded key output is too large")
            end
        end
        if ang_dr_count > 1 then
            set ang_dr_total to _ang_saturating_add(ang_dr_total, _ang_saturating_mul(ang_dr_count - 1, ang_dr_sep_len))
            if ang_dr_total > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("decoded key output is too large")
            end
        end
        set ang_dr_text to join(tokens, separator)
        if not is_text(ang_dr_text) or _ang_checked_length(ang_dr_text, "decoded text") > ANG_MAX_OUTPUT_CHARS then
            _ang_fail("decoded key output is too large")
        end
        give back {key: key, kind: kind, text: ang_dr_text, tokens: tokens}
    end

    to decode_ngram_key(key, options)
        // Decode any canonical key emitted by ngram_frequencies back to its
        // original n-gram text and token list. Structural keys (~m/~c) are
        // separator-independent; options.separator/joiner controls only how
        // decoded tokens are joined into the `text` field.
        _ang_check_options(options)
        set ang_dnk_separator to _ang_separator(options)
        if not is_text(key) then
            _ang_fail("key must be text")
        end
        set ang_dnk_len to _ang_checked_length(key, "key")
        if ang_dnk_len is 0 then
            _ang_fail("key must not be empty")
        end
        if text.starts_with(key, "~") then
            if ang_dnk_len > ANG_MAX_ENCODED_KEY_CHARS then
                _ang_fail("key is too long")
            end
        else if ang_dnk_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is too long")
        end
        set ang_dnk_work to 0
        set ang_dnk_pre_res to _ang_preflight_and_unsafe_budgeted(key, ANG_MAX_ENCODED_KEY_CHARS, ang_dnk_work)
        set ang_dnk_work to ang_dnk_pre_res.work
        if ang_dnk_pre_res.exceeded then
            _ang_fail("key validation exceeds canonical work budget")
        end
        if ang_dnk_pre_res.unsafe then
            _ang_fail("key must not contain unsafe characters")
        end
        set ang_dnk_key_bytes_len to ang_dnk_pre_res.bytes_len
        if _ang_is_reserved_key(key) or text.starts_with(key, "_") then
            _ang_fail("key is not a canonical ngram key")
        end
        if not text.starts_with(key, "~") then
            // Validate plain keys through the same canonical shape contract as
            // encoded keys. A whole plain key is one token, so overlap with
            // the output separator is legal (public char generators emit such
            // plain keys), but its scan work is still charged deterministically.
            set ang_dnk_plain_res to _ang_is_canonical_encoded_key_budgeted(key, nothing, ang_dnk_work)
            set ang_dnk_work to ang_dnk_plain_res.work
            if ang_dnk_plain_res.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if not ang_dnk_plain_res.ok then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_plain_ov to _ang_part_separator_overlap_budgeted(key, ang_dnk_separator, ang_dnk_work, yes)
            set ang_dnk_work to ang_dnk_plain_ov.work
            if ang_dnk_plain_ov.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            give back _ang_decode_result(key, "plain", [key], ang_dnk_separator)
        end
        if not text.starts_with(key, "~e") and not text.starts_with(key, "~m") and not text.starts_with(key, "~c") then
            _ang_fail("key is not a canonical ngram key")
        end
        if key is "~e" then
            _ang_fail("key is not a canonical ngram key")
        end
        if text.starts_with(key, "~m") then
            set ang_dnk_shape to _ang_is_sanitized_key_shape_budgeted(key, nothing, ang_dnk_work)
            set ang_dnk_work to ang_dnk_shape.work
            if ang_dnk_shape.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if not ang_dnk_shape.ok then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_colon to text.index_of(key, ":")
            if ang_dnk_colon is nothing or ang_dnk_colon <= 2 then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_count_text to text.slice(key, 2, ang_dnk_colon - 2)
            set ang_dnk_rest_len to ang_dnk_len - ang_dnk_colon - 1
            if ang_dnk_rest_len < 1 then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_rest to text.slice(key, ang_dnk_colon + 1, ang_dnk_rest_len)
            set ang_dnk_parts to text.split(ang_dnk_rest, ",")
            if to_text(length(ang_dnk_parts)) is not ang_dnk_count_text then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_tokens to []
            for each ang_dnk_part in ang_dnk_parts
                set ang_dnk_part_res to _ang_decode_ngram_key_part(ang_dnk_part, ang_dnk_work, no)
                set ang_dnk_work to ang_dnk_part_res.work
                append("ang_dnk_tokens", ang_dnk_part_res.token)
            end
            give back _ang_decode_result(key, "structural", ang_dnk_tokens, ang_dnk_separator)
        end
        if text.starts_with(key, "~c") then
            // Structural ~c keys are separator-independent: validate their
            // canonical concat shape without consulting the output separator.
            set ang_dnk_shape to _ang_is_sanitized_key_shape_budgeted(key, nothing, ang_dnk_work)
            set ang_dnk_work to ang_dnk_shape.work
            if ang_dnk_shape.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if not ang_dnk_shape.ok then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_colon to text.index_of(key, ":")
            if ang_dnk_colon is nothing or ang_dnk_colon <= 2 then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_count_text to text.slice(key, 2, ang_dnk_colon - 2)
            set ang_dnk_rest_len to ang_dnk_len - ang_dnk_colon - 1
            if ang_dnk_rest_len < 1 then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_rest to text.slice(key, ang_dnk_colon + 1, ang_dnk_rest_len)
            set ang_dnk_parts to text.split(ang_dnk_rest, ",")
            if to_text(length(ang_dnk_parts)) is not ang_dnk_count_text then
                _ang_fail("key is not a canonical ngram key")
            end
            set ang_dnk_tokens to []
            for each ang_dnk_part in ang_dnk_parts
                set ang_dnk_part_res to _ang_decode_ngram_key_part(ang_dnk_part, ang_dnk_work, no)
                set ang_dnk_work to ang_dnk_part_res.work
                append("ang_dnk_tokens", ang_dnk_part_res.token)
            end
            give back _ang_decode_result(key, "composed", ang_dnk_tokens, ang_dnk_separator)
        end
        // Single encoded token (~e<hex>) or marker-composed key
        // (~e<hex><sep><part>...) where options.separator identifies the split.
        set ang_dnk_hex_candidate to text.slice(key, 2, ang_dnk_len - 2)
        if ang_dnk_hex_candidate is not "" and length(ang_dnk_hex_candidate) % 2 is 0 and regex.is_match(ang_dnk_hex_candidate, "\\A[0-9a-f]+\\z") then
            // Validate the canonical shape (which budgets and performs its
            // own decode) before any payload decode for output.
            set ang_dnk_single_shape to _ang_is_sanitized_key_shape_budgeted(key, nothing, ang_dnk_work)
            set ang_dnk_work to ang_dnk_single_shape.work
            if ang_dnk_single_shape.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if ang_dnk_single_shape.ok then
                set ang_dnk_work to _ang_add_encoded_part_decode_work(key, ang_dnk_work)
                if ang_dnk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    _ang_fail("key validation exceeds canonical work budget")
                end
                set ang_dnk_single_decoded to _ang_hex_token_text(ang_dnk_hex_candidate)
                if ang_dnk_single_decoded is not nothing then
                    give back _ang_decode_result(key, "encoded", [ang_dnk_single_decoded], ang_dnk_separator)
                end
            end
            // A single encoded part may be canonical only because its
            // decoded token contains or overlaps the supplied separator.
            set ang_dnk_single_shape_sep to _ang_is_sanitized_key_shape_budgeted(key, ang_dnk_separator, ang_dnk_work)
            set ang_dnk_work to ang_dnk_single_shape_sep.work
            if ang_dnk_single_shape_sep.exceeded then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if ang_dnk_single_shape_sep.ok then
                set ang_dnk_work to _ang_add_encoded_part_decode_work(key, ang_dnk_work)
                if ang_dnk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                    _ang_fail("key validation exceeds canonical work budget")
                end
                set ang_dnk_single_decoded to _ang_hex_token_text(ang_dnk_hex_candidate)
                if ang_dnk_single_decoded is not nothing then
                    give back _ang_decode_result(key, "encoded", [ang_dnk_single_decoded], ang_dnk_separator)
                end
            end
        end
        // Marker-composed: ~e<hex><separator><rest...>
        set ang_dnk_sep_len to _ang_checked_length(ang_dnk_separator, "separator")
        if ang_dnk_sep_len < 1 then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnk_sep_bytes_len to _ang_utf8_preflight(ang_dnk_separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        set ang_dnk_shape2 to _ang_is_sanitized_key_shape_budgeted(key, ang_dnk_separator, ang_dnk_work)
        set ang_dnk_work to ang_dnk_shape2.work
        if ang_dnk_shape2.exceeded then
            _ang_fail("key validation exceeds canonical work budget")
        end
        if not ang_dnk_shape2.ok then
            _ang_fail("key is not a canonical ngram key")
        end
        set ang_dnk_probe to 2
        set ang_dnk_matched to no
        set ang_dnk_tokens to []
        while ang_dnk_probe <= ang_dnk_len and not ang_dnk_matched
            // Charge every separator probe against the canonical work budget
            // so all-hex/oversized separators cannot amplify CPU work.
            set ang_dnk_work to _ang_saturating_add(ang_dnk_work, _ang_saturating_add(ang_dnk_sep_len, 8))
            if ang_dnk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                _ang_fail("key validation exceeds canonical work budget")
            end
            if ang_dnk_probe + ang_dnk_sep_len <= ang_dnk_len then
                set ang_dnk_maybe_sep to text.slice(key, ang_dnk_probe, ang_dnk_sep_len)
                if ang_dnk_maybe_sep is ang_dnk_separator then
                    set ang_dnk_hex to text.slice(key, 2, ang_dnk_probe - 2)
                    if ang_dnk_hex is not "" and length(ang_dnk_hex) % 2 is 0 and regex.is_match(ang_dnk_hex, "\\A[0-9a-f]+\\z") then
                        // Charge the first-part hex decode before it runs.
                        set ang_dnk_work to _ang_add_encoded_part_decode_work("~e" + ang_dnk_hex, ang_dnk_work)
                        if ang_dnk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            _ang_fail("key validation exceeds canonical work budget")
                        end
                        set ang_dnk_first to _ang_hex_token_text(ang_dnk_hex)
                        if ang_dnk_first is not nothing and ang_dnk_first is not "" then
                            set ang_dnk_rest_candidate_len to ang_dnk_len - ang_dnk_probe - ang_dnk_sep_len
                            // Charge the native split using validated UTF-8 byte
                            // widths (conservatively bounded by whole-key bytes).
                            set ang_dnk_work to _ang_saturating_add(ang_dnk_work, _ang_saturating_add(_ang_saturating_mul(ang_dnk_key_bytes_len, _ang_saturating_add(ang_dnk_sep_bytes_len, 1)), 16))
                            if ang_dnk_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                                _ang_fail("key validation exceeds canonical work budget")
                            end
                            set ang_dnk_rest to text.slice(key, ang_dnk_probe + ang_dnk_sep_len, ang_dnk_rest_candidate_len)
                            if ang_dnk_rest is not "" then
                                set ang_dnk_parts to text.split(ang_dnk_rest, ang_dnk_separator)
                                    set ang_dnk_ok to yes
                                    set ang_dnk_tokens to [ang_dnk_first]
                                    for each ang_dnk_part in ang_dnk_parts
                                        if ang_dnk_ok then
                                            if not is_text(ang_dnk_part) or ang_dnk_part is "" then
                                                set ang_dnk_ok to no
                                            else if text.starts_with(ang_dnk_part, "~e") then
                                                if ang_dnk_part is "~e" then
                                                    set ang_dnk_ok to no
                                                else
                                                    // Budgeted decode + canonical check runs before
                                                    // any payload is decoded for output.
                                                    set ang_dnk_ep_res to _ang_encoded_part_decoded_budgeted(ang_dnk_part, ang_dnk_separator, no, ang_dnk_work, yes)
                                                    set ang_dnk_work to ang_dnk_ep_res.work
                                                    if ang_dnk_ep_res.exceeded then
                                                        _ang_fail("key validation exceeds canonical work budget")
                                                    end
                                                    if not ang_dnk_ep_res.ok or ang_dnk_ep_res.decoded is nothing or ang_dnk_ep_res.decoded is "" then
                                                        set ang_dnk_ok to no
                                                    else
                                                        // Only accept encoded part when canonical for this separator/context.
                                                        // Unsafe decoded scalars are canonical encoded payloads and are preserved raw.
                                                        append("ang_dnk_tokens", ang_dnk_ep_res.decoded)
                                                    end
                                                end
                                            else
                                                set ang_dnk_plain_bad to no
                                                if text.starts_with(ang_dnk_part, "~") or text.starts_with(ang_dnk_part, "_") or _ang_is_reserved_key(ang_dnk_part) then
                                                    set ang_dnk_plain_bad to yes
                                                else
                                                    set ang_dnk_part_pre to _ang_preflight_and_unsafe_budgeted(ang_dnk_part, ANG_MAX_INPUT_CHARS, ang_dnk_work)
                                                    set ang_dnk_work to ang_dnk_part_pre.work
                                                    if ang_dnk_part_pre.exceeded then
                                                        _ang_fail("key validation exceeds canonical work budget")
                                                    end
                                                    if ang_dnk_part_pre.unsafe then
                                                        set ang_dnk_plain_bad to yes
                                                    end
                                                end
                                                if ang_dnk_plain_bad then
                                                    set ang_dnk_ok to no
                                                else
                                                    set ang_dnk_plain_ov to _ang_part_separator_overlap_budgeted(ang_dnk_part, ang_dnk_separator, ang_dnk_work, yes)
                                                    set ang_dnk_work to ang_dnk_plain_ov.work
                                                    if ang_dnk_plain_ov.exceeded then
                                                        _ang_fail("key validation exceeds canonical work budget")
                                                    end
                                                    if ang_dnk_plain_ov.overlap then
                                                        set ang_dnk_ok to no
                                                    else
                                                        append("ang_dnk_tokens", ang_dnk_part)
                                                    end
                                                end
                                            end
                                        end
                                    end
                                    if ang_dnk_ok then
                                        // Confirm this boundary is a canonical match for this separator.
                                        set ang_dnk_bound_res to _ang_canonical_composed_with_sep_decoded_budgeted(key, ang_dnk_first, ang_dnk_probe, ang_dnk_separator, no, ang_dnk_work, yes)
                                        set ang_dnk_work to ang_dnk_bound_res.work
                                        if ang_dnk_bound_res.exceeded then
                                            _ang_fail("key validation exceeds canonical work budget")
                                        end
                                        if ang_dnk_bound_res.ok then
                                            set ang_dnk_matched to yes
                                        else
                                            set ang_dnk_tokens to []
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            set ang_dnk_probe to ang_dnk_probe + 2
        end
        if ang_dnk_matched then
            give back _ang_decode_result(key, "encoded_composed", ang_dnk_tokens, ang_dnk_separator)
        end
        _ang_fail("key is not a canonical ngram key")
    end


    export char_ngrams, word_ngrams, ngram_frequencies, decode_ngram_key
end
