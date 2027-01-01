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
    constant ANG_MAX_SAFE_INTEGER to 9007199254740991
    constant ANG_MAX_CANONICAL_CANDIDATE_WORK to 4000000
    constant ANG_HEX_DIGITS to "0123456789abcdef"
    constant ANG_RESERVED_KEYS to ["index", "count", "_fields", "_asdict", "_replace", "_make"]
    constant ANG_HEX_ALPHABET to "0123456789abcdef~"
    constant ANG_OPTION_KEYS to ["lowercase", "lower", "separator", "joiner", "mode", "by"]
    constant ANG_SAFE_KEY_FAST_PATTERN to "\\A[ -~\\u4E00-\\u9FFF]*\\z"
    constant ANG_UTF8_PREFLIGHT_CHUNK_CHARS to 16384
    // Single Unicode 18.0.0 unsafe-scalar table covering C0/C1 controls,
    // surrogates, Cf format controls, default-ignorable tags/variation
    // selectors, and combining fillers. GCB=Control ranges are a subset.
    constant ANG_UNSAFE_CODEPOINT_RANGES to [
        0, 31, 127, 159, 173, 173, 847, 847, 1536, 1541, 1564, 1564,
        1757, 1757, 1807, 1807, 2192, 2193, 2274, 2274, 4447, 4448,
        6068, 6069, 6155, 6159, 8203, 8207, 8232, 8238, 8288, 8303,
        12644, 12644, 55296, 57343, 65024, 65039, 65279, 65279,
        65440, 65440, 65520, 65531, 69821, 69821, 69837, 69837,
        78896, 78975, 113824, 113827, 119155, 119162, 917504, 921599
    ]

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

    to _ang_ranges_contains(ranges, cp)
        if not _ang_is_whole_number(cp) then
            give back no
        end
        set ang_rc_low to 0
        set ang_rc_high to math.floor(length(ranges) / 2) - 1
        while ang_rc_low <= ang_rc_high
            set ang_rc_mid to math.floor((ang_rc_low + ang_rc_high) / 2)
            set ang_rc_start to ranges[ang_rc_mid * 2]
            set ang_rc_end to ranges[ang_rc_mid * 2 + 1]
            if cp < ang_rc_start then
                set ang_rc_high to ang_rc_mid - 1
            else if cp > ang_rc_end then
                set ang_rc_low to ang_rc_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to _ang_is_unsafe_codepoint(cp)
        // CJK unified ideographs are stable text scalars outside every
        // unsafe range; keep their hot path tiny.
        if cp >= 19968 and cp <= 40959 then
            give back no
        end
        give back _ang_ranges_contains(ANG_UNSAFE_CODEPOINT_RANGES, cp)
    end

    to _ang_unsafe_codepoint_ranges()
        give back ANG_UNSAFE_CODEPOINT_RANGES
    end

    to _ang_fail_codepoint_scalar()
        // Defined before _ang_fail in module order; use the same single
        // deterministic non-numeric conversion failure primitive directly.
        set ang_fcss_message to "ai_ngram: InvalidInputError: codepoint must be a whole scalar value"
        set ang_fcss_guard to to_number(ang_fcss_message)
        give back ang_fcss_guard
    end

    to _ang_format_codepoint_escape(cp)
        if not _ang_is_whole_number(cp) then
            give back _ang_fail_codepoint_scalar()
        end
        if cp < 0 or cp > 1114111 then
            give back _ang_fail_codepoint_scalar()
        end
        if cp >= 55296 and cp <= 57343 then
            give back _ang_fail_codepoint_scalar()
        end
        set ang_fce_width to 4
        set ang_fce_prefix to "\\u"
        if cp > 65535 then
            set ang_fce_width to 8
            set ang_fce_prefix to "\\U"
        end
        set ang_fce_parts to []
        set ang_fce_remaining to math.floor(cp)
        set ang_fce_divisor to 1
        set ang_fce_step to 1
        while ang_fce_step < ang_fce_width
            set ang_fce_divisor to ang_fce_divisor * 16
            set ang_fce_step to ang_fce_step + 1
        end
        set ang_fce_index to 0
        while ang_fce_index < ang_fce_width
            set ang_fce_digit to math.floor(ang_fce_remaining / ang_fce_divisor)
            append("ang_fce_parts", text.slice(ANG_HEX_DIGITS, ang_fce_digit, 1))
            set ang_fce_remaining to ang_fce_remaining - ang_fce_digit * ang_fce_divisor
            set ang_fce_divisor to ang_fce_divisor / 16
            set ang_fce_index to ang_fce_index + 1
        end
        give back ang_fce_prefix + join(ang_fce_parts, "")
    end

    to _ang_sanitize_error_text(value, max_chars)
        // Single linear, UTF-8 validated error sanitizer shared by _ang_fail
        // and _ang_safe_error_text. Returns nothing for invalid input.
        if not is_text(value) then
            give back nothing
        end
        if not _ang_is_whole_number(max_chars) or max_chars < 0 then
            give back nothing
        end
        set ang_set_input_len to length(value)
        if not _ang_is_whole_number(ang_set_input_len) or ang_set_input_len > ANG_MAX_INPUT_CHARS then
            give back nothing
        end
        if max_chars > ANG_MAX_INPUT_CHARS then
            set max_chars to ANG_MAX_INPUT_CHARS
        end
        set ang_set_bytes to nothing
        try
            set ang_set_bytes to bytes.from_text(value)
        catch problem
            give back nothing
        end
        if not is_list(ang_set_bytes) then
            give back nothing
        end
        set ang_set_byte_count to length(ang_set_bytes)
        set ang_set_parts to []
        set ang_set_run to []
        set ang_set_i to 0
        set ang_set_chars to 0
        while ang_set_i < ang_set_byte_count and ang_set_chars < max_chars
            set ang_set_b0 to ang_set_bytes[ang_set_i]
            if not is_number(ang_set_b0) then
                give back nothing
            end
            if ang_set_b0 is not math.floor(ang_set_b0) then
                give back nothing
            end
            set ang_set_cp to -1
            set ang_set_width to 0
            if ang_set_b0 < 128 then
                set ang_set_cp to ang_set_b0
                set ang_set_width to 1
            else if ang_set_b0 >= 194 and ang_set_b0 <= 223 then
                if ang_set_i + 1 >= ang_set_byte_count then
                    give back nothing
                end
                set ang_set_b1 to ang_set_bytes[ang_set_i + 1]
                if not is_number(ang_set_b1) or ang_set_b1 is not math.floor(ang_set_b1) then
                    give back nothing
                end
                if ang_set_b1 < 128 or ang_set_b1 > 191 then
                    give back nothing
                end
                set ang_set_cp to (ang_set_b0 - 192) * 64 + (ang_set_b1 - 128)
                set ang_set_width to 2
            else if ang_set_b0 >= 224 and ang_set_b0 <= 239 then
                if ang_set_i + 2 >= ang_set_byte_count then
                    give back nothing
                end
                set ang_set_b1 to ang_set_bytes[ang_set_i + 1]
                set ang_set_b2 to ang_set_bytes[ang_set_i + 2]
                if not is_number(ang_set_b1) or ang_set_b1 is not math.floor(ang_set_b1) then
                    give back nothing
                end
                if not is_number(ang_set_b2) or ang_set_b2 is not math.floor(ang_set_b2) then
                    give back nothing
                end
                if ang_set_b1 < 128 or ang_set_b1 > 191 or ang_set_b2 < 128 or ang_set_b2 > 191 then
                    give back nothing
                end
                if ang_set_b0 is 224 and ang_set_b1 < 160 then
                    give back nothing
                end
                if ang_set_b0 is 237 and ang_set_b1 > 159 then
                    give back nothing
                end
                set ang_set_cp to (ang_set_b0 - 224) * 4096 + (ang_set_b1 - 128) * 64 + (ang_set_b2 - 128)
                set ang_set_width to 3
            else if ang_set_b0 >= 240 and ang_set_b0 <= 244 then
                if ang_set_i + 3 >= ang_set_byte_count then
                    give back nothing
                end
                set ang_set_b1 to ang_set_bytes[ang_set_i + 1]
                set ang_set_b2 to ang_set_bytes[ang_set_i + 2]
                set ang_set_b3 to ang_set_bytes[ang_set_i + 3]
                if not is_number(ang_set_b1) or ang_set_b1 is not math.floor(ang_set_b1) then
                    give back nothing
                end
                if not is_number(ang_set_b2) or ang_set_b2 is not math.floor(ang_set_b2) then
                    give back nothing
                end
                if not is_number(ang_set_b3) or ang_set_b3 is not math.floor(ang_set_b3) then
                    give back nothing
                end
                if ang_set_b1 < 128 or ang_set_b1 > 191 or ang_set_b2 < 128 or ang_set_b2 > 191 or ang_set_b3 < 128 or ang_set_b3 > 191 then
                    give back nothing
                end
                if ang_set_b0 is 240 and ang_set_b1 < 144 then
                    give back nothing
                end
                if ang_set_b0 is 244 and ang_set_b1 > 143 then
                    give back nothing
                end
                set ang_set_cp to (ang_set_b0 - 240) * 262144 + (ang_set_b1 - 128) * 4096 + (ang_set_b2 - 128) * 64 + (ang_set_b3 - 128)
                set ang_set_width to 4
            else
                give back nothing
            end
            if ang_set_cp is 92 then
                if length(ang_set_run) > 0 then
                    set ang_set_chunk to nothing
                    try
                        set ang_set_chunk to bytes.text(ang_set_run)
                    catch problem
                        give back nothing
                    end
                    if not is_text(ang_set_chunk) then
                        give back nothing
                    end
                    append("ang_set_parts", ang_set_chunk)
                    set ang_set_run to []
                end
                append("ang_set_parts", "\\\\")
            else if _ang_is_unsafe_codepoint(ang_set_cp) then
                if length(ang_set_run) > 0 then
                    set ang_set_chunk to nothing
                    try
                        set ang_set_chunk to bytes.text(ang_set_run)
                    catch problem
                        give back nothing
                    end
                    if not is_text(ang_set_chunk) then
                        give back nothing
                    end
                    append("ang_set_parts", ang_set_chunk)
                    set ang_set_run to []
                end
                append("ang_set_parts", _ang_format_codepoint_escape(ang_set_cp))
            else
                set ang_set_j to 0
                while ang_set_j < ang_set_width
                    append("ang_set_run", ang_set_bytes[ang_set_i + ang_set_j])
                    set ang_set_j to ang_set_j + 1
                end
            end
            set ang_set_i to ang_set_i + ang_set_width
            set ang_set_chars to ang_set_chars + 1
        end
        if length(ang_set_run) > 0 then
            set ang_set_chunk to nothing
            try
                set ang_set_chunk to bytes.text(ang_set_run)
            catch problem
                give back nothing
            end
            if not is_text(ang_set_chunk) then
                give back nothing
            end
            append("ang_set_parts", ang_set_chunk)
        end
        give back join(ang_set_parts, "")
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
        // Single deterministic fail-closed primitive: non-numeric conversion
        // raises an unconditional Runtime failure carrying the package-prefixed
        // message. No fallback chain or unbounded guard loop is needed.
        set ang_fail_guard to to_number(ang_fail_message)
        give back ang_fail_guard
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
            if not is_number(ang_vub_b0) then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 is not ang_vub_b0 then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 < 0 or ang_vub_b0 > 255 then
                _ang_fail("text must be valid UTF-8")
            end
            if ang_vub_b0 is not math.floor(ang_vub_b0) then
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

    to _ang_utf8_preflight(value, max_chars, max_bytes, overflow_reason)
        // Validate UTF-8 and count bytes in bounded character chunks so a
        // near-limit supplementary-plane string cannot allocate an oversized
        // byte list before the package byte cap is enforced.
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
            give back 0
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
            give back ang_up_fast_total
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
            set ang_up_chunk to text.slice(value, ang_up_index, ang_up_chunk_chars)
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
        give back ang_up_total
    end

    to _ang_validate_utf8_limited(value, max_chars)
        if not is_text(value) then
            _ang_fail("text must be valid UTF-8")
        end
        _ang_utf8_preflight(value, max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        give back nothing
    end

    to _ang_validate_utf8(value)
        set ang_vu_max to ANG_MAX_INPUT_CHARS
        if is_text(value) and text.starts_with(value, "~") then
            set ang_vu_max to ANG_MAX_ENCODED_KEY_CHARS
        end
        _ang_validate_utf8_limited(value, ang_vu_max)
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

    to _ang_has_unsafe_key_bytes(ang_hub_bytes)
        _ang_validate_utf8_bytes(ang_hub_bytes)
        set ang_hub_count to _ang_checked_length(ang_hub_bytes, "key bytes")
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
                if ang_hub_cp < 19968 or ang_hub_cp > 40959 then
                    if _ang_is_unsafe_codepoint(ang_hub_cp) then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to _ang_text_has_unsafe_bytes(value)
        if not is_text(value) then
            _ang_fail("text must be text")
        end
        set ang_thub_len to _ang_checked_length(value, "text")
        set ang_thub_max_chars to ANG_MAX_INPUT_CHARS
        if text.starts_with(value, "~") then
            set ang_thub_max_chars to ANG_MAX_ENCODED_KEY_CHARS
        end
        if ang_thub_len > ang_thub_max_chars then
            _ang_fail("text must contain at most " + to_text(ang_thub_max_chars) + " characters")
        end
        // At four UTF-8 bytes per scalar, lengths at or below 500000 cannot
        // exceed the 2,000,000-byte cap. Only longer values need chunked
        // preflight before the safe fast path or a whole-text byte list.
        if ang_thub_len > math.floor(ANG_MAX_ENCODED_KEY_CHARS / 4) then
            _ang_utf8_preflight(value, ang_thub_max_chars, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        end
        // Printable ASCII and CJK ideographs are stable safe scalars. Length
        // caps above bound this scan; matching text needs no byte copy so large
        // frequency tables stay linear and cheap.
        if regex.is_match(value, ANG_SAFE_KEY_FAST_PATTERN) then
            give back no
        end
        // Non-fast-path text was already preflighted and byte-capped above.
        set ang_thub_bytes to nothing
        try
            set ang_thub_bytes to bytes.from_text(value)
        catch problem
            _ang_fail("text must be valid UTF-8")
        end
        if not is_list(ang_thub_bytes) then
            _ang_fail("text must be valid UTF-8")
        end
        give back _ang_has_unsafe_key_bytes(ang_thub_bytes)
    end

    to _ang_mode_text(value)
        if not is_text(value) then
            _ang_fail("mode must be text")
        end
        if _ang_checked_length(value, "mode") > ANG_MAX_OPTION_CHARS then
            _ang_fail("mode must contain at most " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_utf8(value)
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
        _ang_fail("unknown ngram mode: " + ang_mt_value)
        give back "auto"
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
            // Text options are a mode alias; validate the mode contract here
            // so every helper shares the same fail-closed option behavior.
            _ang_mode_text(options)
            give back nothing
        end
        if is_record(options) then
            set ang_co_keys to keys(options)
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
                _ang_validate_utf8(ang_co_key)
                if _ang_text_has_unsafe_bytes(ang_co_key) then
                    _ang_fail("option names must not contain unsafe characters")
                end
                if not (ang_co_key is in ANG_OPTION_KEYS) then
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
                    _ang_validate_utf8(ang_co_separator_item)
                end
                if ang_co_has_joiner then
                    _ang_validate_utf8(ang_co_joiner_item)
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

    to _ang_separator(options)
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
        if ang_sep_has_separator then
            if _ang_checked_length(ang_sep_separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
        end
        if ang_sep_has_joiner then
            if _ang_checked_length(ang_sep_joiner, "separator") > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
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

    to _ang_codepoint(char)
        if not is_text(char) then
            _ang_fail("text contains an invalid scalar value")
        end
        if _ang_checked_length(char, "character") is not 1 then
            _ang_fail("text contains an invalid scalar value")
        end
        _ang_validate_utf8(char)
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
        set ang_heb_parts to []
        for each ang_heb_byte in byte_values
            set ang_heb_high to math.floor(ang_heb_byte / 16)
            set ang_heb_low to ang_heb_byte - ang_heb_high * 16
            append("ang_heb_parts", text.slice(ANG_HEX_DIGITS, ang_heb_high, 1) + text.slice(ANG_HEX_DIGITS, ang_heb_low, 1))
        end
        give back join(ang_heb_parts, "")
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
        give back _ang_hex_encode_bytes(ang_he_bytes)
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
        give back _ang_hex_encode_bytes(ang_hte_bytes)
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
        _ang_validate_utf8(value)
        set ang_se_safe to _ang_sanitize_error_text(value, ang_se_length)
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

    to _ang_check_sep_budget(size, sep_length, label)
        set ang_csb_size to _ang_size(size, "separator budget n")
        set ang_csb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_csb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if ang_csb_size > 1 and ang_csb_sep > 0 then
            if ang_csb_size - 1 > math.floor(ANG_MAX_OUTPUT_CHARS / ang_csb_sep) then
                _ang_fail(label + " output is too large")
            end
        end
        give back nothing
    end

    to _ang_sat_safe_floor(value)
        if not _ang_is_whole_number(value) or value < 0 then
            _ang_fail("budget arithmetic requires non-negative whole numbers")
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
                if ang_tl_total_chars > ANG_MAX_INPUT_CHARS then
                    _ang_fail(label + " contains too many token characters")
                end
                append("ang_tl_out", ang_tl_token)
            end
        end
        give back ang_tl_out
    end

    to _ang_token_total_chars(tokens, label)
        if not is_list(tokens) then
            _ang_fail(label + " tokens must be a list")
        end
        set ang_ttc_count to _ang_checked_length(tokens, label + " tokens")
        if ang_ttc_count > ANG_MAX_TOKENS then
            _ang_fail(label + " tokens must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        set ang_ttc_token_label to "tokens"
        if label is "token output" then
            set ang_ttc_token_label to "token"
        end
        set ang_ttc_total to 0
        for each ang_ttc_item in tokens
            set ang_ttc_token to _ang_token_text(ang_ttc_item, ang_ttc_token_label)
            set ang_ttc_total to ang_ttc_total + _ang_checked_length(ang_ttc_token, "token")
            if ang_ttc_total > ANG_MAX_INPUT_CHARS then
                _ang_fail(label + " tokens contain too many characters")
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
        if not is_list(tokens) then
            _ang_fail(label + " tokens must be a list")
        end
        set ang_ctb_size to _ang_size(size, label + " n")
        set ang_ctb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_ctb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_token_total_chars(tokens, label)
        set ang_ctb_total to _ang_checked_length(tokens, label + " tokens")
        if ang_ctb_size > ang_ctb_total then
            give back 0
        end
        set ang_ctb_windows to _ang_check_gram_budget(ang_ctb_total - ang_ctb_size + 1, label)
        _ang_check_sep_budget(ang_ctb_size, ang_ctb_sep, label)
        set ang_ctb_chars to _ang_token_output_chars(tokens, ang_ctb_size, ang_ctb_sep)
        if ang_ctb_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(label + " output is too large")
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
        if not is_text(joiner) then
            _ang_fail("separator must be text")
        end
        if _ang_checked_length(joiner, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(joiner)
        set ang_tn_total to _ang_checked_length(ang_tn_valid_tokens, "tokens")
        if ang_tn_size > ang_tn_total then
            give back ang_tn_out
        end
        set ang_tn_joiner_len to _ang_checked_length(joiner, "separator")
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
    // Unicode 18.0.0 GCB=Control plus CR/LF (handled by GB4/GB5).
    constant ANG_GCB_CONTROL_RANGES to [
        0, 31, 127, 159, 173, 173, 1564, 1564, 6158, 6158, 8203, 8203,
        8206, 8207, 8232, 8238, 8288, 8303, 65279, 65279, 65520, 65531, 78896, 78911,
        113824, 113827, 119155, 119162, 917504, 917535, 917632, 917759, 918000, 921599
    ]
    to _ang_control_codepoint_ranges()
        give back ANG_GCB_CONTROL_RANGES
    end

    // Unicode 18.0.0 GCB=Prepend ranges.
    constant ANG_GCB_PREPEND_RANGES to [
        1536, 1541, 1757, 1757, 1807, 1807, 2192, 2193, 2274, 2274, 3406, 3406,
        69821, 69821, 69837, 69837, 70082, 70083, 70609, 70609, 71999, 71999, 72001, 72001,
        72324, 72329, 73030, 73030, 73474, 73474
    ]
    // Unicode 18.0.0 GCB=Extend ranges.
    constant ANG_GCB_EXTEND_RANGES to [
        768, 879, 1155, 1161, 1425, 1469, 1471, 1471, 1473, 1474, 1476, 1477,
        1479, 1481, 1552, 1562, 1611, 1631, 1648, 1648, 1750, 1756, 1759, 1764,
        1767, 1768, 1770, 1773, 1809, 1809, 1840, 1866, 1958, 1968, 2027, 2035,
        2045, 2045, 2070, 2073, 2075, 2083, 2085, 2087, 2089, 2093, 2137, 2139,
        2199, 2207, 2250, 2273, 2275, 2306, 2362, 2362, 2364, 2364, 2369, 2376,
        2381, 2381, 2385, 2391, 2402, 2403, 2433, 2433, 2492, 2492, 2494, 2494,
        2497, 2500, 2509, 2509, 2519, 2519, 2530, 2531, 2558, 2558, 2561, 2562,
        2620, 2620, 2625, 2626, 2631, 2632, 2635, 2637, 2641, 2641, 2672, 2673,
        2677, 2677, 2689, 2690, 2748, 2748, 2753, 2757, 2759, 2760, 2765, 2765,
        2786, 2787, 2810, 2815, 2817, 2817, 2876, 2876, 2878, 2879, 2881, 2884,
        2893, 2893, 2899, 2903, 2914, 2915, 2946, 2946, 3006, 3006, 3008, 3008,
        3021, 3021, 3031, 3031, 3072, 3072, 3076, 3076, 3132, 3132, 3134, 3136,
        3142, 3144, 3146, 3149, 3157, 3158, 3170, 3171, 3201, 3201, 3260, 3260,
        3263, 3264, 3266, 3266, 3270, 3272, 3274, 3277, 3285, 3286, 3298, 3299,
        3328, 3329, 3387, 3388, 3390, 3390, 3393, 3396, 3405, 3405, 3415, 3415,
        3426, 3427, 3457, 3457, 3530, 3530, 3535, 3535, 3538, 3540, 3542, 3542,
        3551, 3551, 3633, 3633, 3636, 3642, 3655, 3662, 3761, 3761, 3764, 3772,
        3784, 3790, 3864, 3865, 3893, 3893, 3895, 3895, 3897, 3897, 3953, 3966,
        3968, 3972, 3974, 3975, 3981, 3991, 3993, 4028, 4038, 4038, 4141, 4144,
        4146, 4151, 4153, 4154, 4157, 4158, 4184, 4185, 4190, 4192, 4209, 4212,
        4226, 4226, 4229, 4230, 4237, 4237, 4253, 4253, 4957, 4959, 5906, 5909,
        5938, 5940, 5970, 5971, 6002, 6003, 6068, 6069, 6071, 6077, 6086, 6086,
        6089, 6099, 6109, 6109, 6155, 6157, 6159, 6159, 6277, 6278, 6313, 6313,
        6432, 6434, 6439, 6440, 6450, 6450, 6457, 6459, 6679, 6680, 6683, 6683,
        6742, 6742, 6744, 6750, 6752, 6752, 6754, 6754, 6757, 6764, 6771, 6780,
        6783, 6783, 6832, 6896, 6912, 6915, 6964, 6973, 6978, 6980, 7019, 7027,
        7040, 7041, 7074, 7077, 7080, 7085, 7142, 7142, 7144, 7145, 7149, 7149,
        7151, 7155, 7212, 7219, 7222, 7223, 7376, 7378, 7380, 7392, 7394, 7400,
        7405, 7405, 7412, 7412, 7416, 7417, 7616, 7679, 8204, 8204, 8400, 8432,
        11503, 11505, 11647, 11647, 11744, 11775, 12330, 12335, 12441, 12442, 42607, 42610,
        42612, 42621, 42654, 42655, 42736, 42737, 43010, 43010, 43014, 43014, 43019, 43019,
        43045, 43046, 43052, 43052, 43204, 43205, 43232, 43249, 43263, 43263, 43302, 43309,
        43335, 43345, 43347, 43347, 43392, 43394, 43443, 43443, 43446, 43449, 43452, 43453,
        43456, 43456, 43493, 43493, 43561, 43566, 43569, 43570, 43573, 43574, 43587, 43587,
        43596, 43596, 43644, 43644, 43696, 43696, 43698, 43700, 43703, 43704, 43710, 43711,
        43713, 43713, 43756, 43757, 43766, 43766, 44005, 44005, 44008, 44008, 44013, 44013,
        64286, 64286, 65024, 65039, 65056, 65071, 65438, 65439, 66045, 66045, 66272, 66272,
        66422, 66426, 68097, 68099, 68101, 68102, 68108, 68111, 68152, 68154, 68159, 68159,
        68325, 68326, 68900, 68903, 68969, 68973, 69291, 69292, 69323, 69327, 69360, 69375,
        69446, 69456, 69506, 69509, 69633, 69633, 69688, 69702, 69744, 69744, 69747, 69748,
        69759, 69761, 69811, 69814, 69817, 69818, 69826, 69826, 69888, 69890, 69927, 69931,
        69933, 69940, 70003, 70003, 70016, 70017, 70070, 70078, 70080, 70080, 70089, 70092,
        70095, 70095, 70191, 70193, 70196, 70199, 70206, 70206, 70209, 70209, 70367, 70367,
        70371, 70378, 70400, 70401, 70459, 70460, 70462, 70462, 70464, 70464, 70477, 70477,
        70487, 70487, 70502, 70508, 70512, 70516, 70584, 70584, 70587, 70592, 70594, 70594,
        70597, 70597, 70599, 70601, 70606, 70608, 70610, 70610, 70625, 70626, 70712, 70719,
        70722, 70724, 70726, 70726, 70750, 70750, 70832, 70832, 70835, 70840, 70842, 70842,
        70845, 70845, 70847, 70848, 70850, 70851, 71087, 71087, 71090, 71093, 71100, 71101,
        71103, 71104, 71132, 71133, 71219, 71226, 71229, 71229, 71231, 71232, 71339, 71339,
        71341, 71341, 71344, 71351, 71453, 71453, 71455, 71455, 71458, 71461, 71463, 71467,
        71727, 71735, 71737, 71738, 71984, 71984, 71995, 71998, 72003, 72003, 72148, 72151,
        72154, 72155, 72160, 72160, 72193, 72202, 72243, 72248, 72251, 72254, 72263, 72263,
        72273, 72278, 72281, 72283, 72330, 72342, 72344, 72345, 72544, 72544, 72546, 72548,
        72550, 72550, 72752, 72758, 72760, 72765, 72767, 72767, 72850, 72871, 72874, 72880,
        72882, 72883, 72885, 72886, 73009, 73014, 73018, 73018, 73020, 73021, 73023, 73029,
        73031, 73031, 73104, 73105, 73109, 73109, 73111, 73111, 73200, 73200, 73459, 73460,
        73472, 73473, 73526, 73530, 73536, 73538, 73562, 73562, 78912, 78912, 78919, 78933,
        90398, 90409, 90413, 90415, 92912, 92916, 92976, 92982, 94031, 94031, 94095, 94098,
        94180, 94180, 94192, 94193, 113821, 113822, 118528, 118573, 118576, 118598, 119079, 119080,
        119141, 119145, 119149, 119154, 119163, 119170, 119173, 119179, 119210, 119213, 119362, 119364,
        119376, 119378, 119387, 119388, 119391, 119391, 119424, 119425, 121344, 121398, 121403, 121452,
        121461, 121461, 121476, 121476, 121499, 121503, 121505, 121519, 122880, 122886, 122888, 122904,
        122907, 122913, 122915, 122916, 122918, 122922, 123023, 123023, 123184, 123190, 123566, 123566,
        123628, 123631, 124140, 124143, 124398, 124399, 124643, 124643, 124646, 124646, 124654, 124655,
        124661, 124661, 125136, 125142, 125252, 125258, 127995, 127999, 917536, 917631, 917760, 917999
    ]
    // Unicode 18.0.0 GCB=SpacingMark ranges.
    constant ANG_GCB_SPACING_MARK_RANGES to [
        2307, 2307, 2363, 2363, 2366, 2368, 2377, 2380, 2382, 2383, 2434, 2435,
        2495, 2496, 2503, 2504, 2507, 2508, 2563, 2563, 2622, 2624, 2691, 2691,
        2750, 2752, 2761, 2761, 2763, 2764, 2818, 2819, 2880, 2880, 2887, 2888,
        2891, 2892, 3007, 3007, 3009, 3010, 3014, 3016, 3018, 3020, 3073, 3075,
        3137, 3140, 3202, 3203, 3262, 3262, 3265, 3265, 3267, 3268, 3315, 3315,
        3330, 3331, 3391, 3392, 3398, 3400, 3402, 3404, 3458, 3459, 3536, 3537,
        3544, 3550, 3570, 3571, 3635, 3635, 3763, 3763, 3902, 3903, 3967, 3967,
        4145, 4145, 4155, 4156, 4182, 4183, 4228, 4228, 6070, 6070, 6078, 6085,
        6087, 6088, 6435, 6438, 6441, 6443, 6448, 6449, 6451, 6456, 6681, 6682,
        6741, 6741, 6743, 6743, 6765, 6770, 6916, 6916, 6974, 6977, 7042, 7042,
        7073, 7073, 7078, 7079, 7143, 7143, 7146, 7148, 7150, 7150, 7204, 7211,
        7220, 7221, 7393, 7393, 7415, 7415, 43043, 43044, 43047, 43047, 43136, 43137,
        43188, 43203, 43346, 43346, 43395, 43395, 43444, 43445, 43450, 43451, 43454, 43455,
        43567, 43568, 43571, 43572, 43597, 43597, 43755, 43755, 43758, 43759, 43765, 43765,
        44003, 44004, 44006, 44007, 44009, 44010, 44012, 44012, 69632, 69632, 69634, 69634,
        69762, 69762, 69808, 69810, 69815, 69816, 69932, 69932, 69957, 69958, 70018, 70018,
        70067, 70069, 70079, 70079, 70094, 70094, 70188, 70190, 70194, 70195, 70368, 70370,
        70402, 70403, 70463, 70463, 70465, 70468, 70471, 70472, 70475, 70476, 70498, 70499,
        70585, 70586, 70602, 70602, 70604, 70605, 70709, 70711, 70720, 70721, 70725, 70725,
        70833, 70834, 70841, 70841, 70843, 70844, 70846, 70846, 70849, 70849, 71088, 71089,
        71096, 71099, 71102, 71102, 71216, 71218, 71227, 71228, 71230, 71230, 71340, 71340,
        71342, 71343, 71454, 71454, 71462, 71462, 71724, 71726, 71736, 71736, 71985, 71989,
        71991, 71992, 72000, 72000, 72002, 72002, 72145, 72147, 72156, 72159, 72164, 72164,
        72249, 72249, 72279, 72280, 72343, 72343, 72545, 72545, 72549, 72549, 72551, 72551,
        72751, 72751, 72766, 72766, 72873, 72873, 72881, 72881, 72884, 72884, 73098, 73102,
        73107, 73108, 73110, 73110, 73461, 73462, 73475, 73475, 73524, 73525, 73534, 73535,
        90410, 90412, 94033, 94087
    ]
    // Unicode 18.0.0 GCB=L ranges.
    constant ANG_GCB_HANGUL_L_RANGES to [
        4352, 4447, 43360, 43388
    ]
    // Unicode 18.0.0 GCB=V ranges.
    constant ANG_GCB_HANGUL_V_RANGES to [
        4448, 4519, 55216, 55238, 93539, 93539, 93543, 93546
    ]
    // Unicode 18.0.0 GCB=T ranges.
    constant ANG_GCB_HANGUL_T_RANGES to [
        4520, 4607, 55243, 55291
    ]
    // Unicode 18.0.0 GCB=Regional_Indicator ranges.
    constant ANG_GCB_REGIONAL_INDICATOR_RANGES to [
        127462, 127487
    ]
    // Unicode 18.0.0 emoji-data.txt Extended_Pictographic ranges.
    constant ANG_EXTENDED_PICTOGRAPHIC_RANGES to [
        169, 169, 174, 174, 8252, 8252, 8265, 8265, 8482, 8482, 8505, 8505,
        8596, 8601, 8617, 8618, 8986, 8987, 9000, 9000, 9167, 9167, 9193, 9203,
        9208, 9210, 9410, 9410, 9642, 9643, 9654, 9654, 9664, 9664, 9723, 9726,
        9728, 9732, 9742, 9742, 9745, 9745, 9748, 9749, 9752, 9752, 9757, 9757,
        9760, 9760, 9762, 9763, 9766, 9766, 9770, 9770, 9774, 9775, 9784, 9786,
        9792, 9792, 9794, 9794, 9800, 9811, 9823, 9824, 9827, 9827, 9829, 9830,
        9832, 9832, 9851, 9851, 9854, 9855, 9874, 9879, 9881, 9881, 9883, 9884,
        9888, 9889, 9895, 9895, 9898, 9899, 9904, 9905, 9917, 9918, 9924, 9925,
        9928, 9928, 9934, 9935, 9937, 9937, 9939, 9940, 9961, 9962, 9968, 9973,
        9975, 9978, 9981, 9981, 9986, 9986, 9989, 9989, 9992, 9997, 9999, 9999,
        10002, 10002, 10004, 10004, 10006, 10006, 10013, 10013, 10017, 10017, 10024, 10024,
        10035, 10036, 10052, 10052, 10055, 10055, 10060, 10060, 10062, 10062, 10067, 10069,
        10071, 10071, 10083, 10084, 10133, 10135, 10145, 10145, 10160, 10160, 10175, 10175,
        10548, 10549, 11013, 11015, 11035, 11036, 11088, 11088, 11093, 11093, 12336, 12336,
        12349, 12349, 12951, 12951, 12953, 12953, 126980, 126980, 127020, 127023, 127124, 127135,
        127151, 127152, 127168, 127168, 127183, 127184, 127222, 127231, 127344, 127345, 127358, 127359,
        127374, 127374, 127377, 127386, 127407, 127461, 127489, 127503, 127514, 127514, 127535, 127535,
        127538, 127546, 127548, 127551, 127561, 127583, 127590, 127777, 127780, 127891, 127894, 127895,
        127897, 127899, 127902, 127984, 127987, 127989, 127991, 127994, 128000, 128253, 128255, 128317,
        128329, 128334, 128336, 128359, 128367, 128368, 128371, 128378, 128391, 128391, 128394, 128397,
        128400, 128400, 128405, 128406, 128420, 128421, 128424, 128424, 128433, 128434, 128444, 128444,
        128450, 128452, 128465, 128467, 128476, 128478, 128481, 128481, 128483, 128483, 128488, 128488,
        128495, 128495, 128499, 128499, 128506, 128591, 128640, 128709, 128715, 128722, 128725, 128741,
        128745, 128745, 128747, 128752, 128755, 128767, 128988, 129008, 129036, 129039, 129096, 129103,
        129114, 129119, 129160, 129167, 129198, 129199, 129212, 129215, 129218, 129231, 129241, 129279,
        129292, 129338, 129340, 129349, 129351, 129535, 129624, 129631, 129646, 129791, 130048, 131069
    ]
    // Unicode 18.0.0 InCB=Linker plus legacy Gurmukhi/Tamil/Sinhala linkers.
    constant ANG_INCB_LINKER_RANGES to [
        2381, 2381, 2509, 2509, 2637, 2637, 2765, 2765, 2893, 2893, 3021, 3021,
        3149, 3149, 3405, 3405, 3530, 3530, 4153, 4153, 6098, 6098, 6752, 6752,
        6980, 6980, 7083, 7083, 7413, 7414, 43456, 43456, 43766, 43766, 68159, 68159,
        69939, 69939, 70608, 70608, 71998, 71998, 72250, 72250, 72263, 72263, 72345, 72345,
        73538, 73538
    ]
    // Unicode 18.0.0 InCB=Consonant plus legacy Gurmukhi/Tamil/Sinhala consonants.
    constant ANG_INCB_CONSONANT_RANGES to [
        2325, 2361, 2392, 2399, 2424, 2431, 2453, 2472, 2474, 2480, 2482, 2482,
        2486, 2489, 2524, 2525, 2527, 2527, 2544, 2545, 2581, 2617, 2709, 2728,
        2730, 2736, 2738, 2739, 2741, 2745, 2809, 2809, 2837, 2856, 2858, 2864,
        2866, 2867, 2869, 2873, 2908, 2909, 2911, 2911, 2929, 2929, 2965, 3001,
        3093, 3112, 3114, 3129, 3160, 3162, 3349, 3386, 3482, 3505, 3507, 3515,
        3517, 3517, 3520, 3526, 4096, 4138, 4159, 4159, 4176, 4181, 4186, 4189,
        4193, 4193, 4197, 4198, 4206, 4208, 4213, 4225, 4238, 4238, 6016, 6067,
        6688, 6740, 6923, 6924, 6931, 6963, 6981, 6988, 7043, 7072, 7086, 7087,
        7099, 7101, 43401, 43403, 43407, 43442, 43488, 43492, 43495, 43503, 43514, 43518,
        43616, 43631, 43633, 43635, 43642, 43642, 43646, 43647, 43744, 43754, 43968, 43994,
        68096, 68096, 68112, 68115, 68117, 68119, 68121, 68149, 69891, 69926, 69956, 69956,
        69959, 69959, 70528, 70537, 70539, 70539, 70542, 70542, 70544, 70581, 71936, 71942,
        71945, 71945, 71948, 71955, 71957, 71958, 71960, 71983, 72192, 72192, 72203, 72242,
        72272, 72272, 72284, 72323, 72458, 72458, 73201, 73201, 73476, 73488, 73490, 73523
    ]
    // Unicode 18.0.0 InCB=Extend plus ZWNJ.
    constant ANG_INCB_EXTEND_RANGES to [
        768, 879, 1155, 1161, 1425, 1469, 1471, 1471, 1473, 1474, 1476, 1477,
        1479, 1481, 1552, 1562, 1611, 1631, 1648, 1648, 1750, 1756, 1759, 1764,
        1767, 1768, 1770, 1773, 1809, 1809, 1840, 1866, 1958, 1968, 2027, 2035,
        2045, 2045, 2070, 2073, 2075, 2083, 2085, 2087, 2089, 2093, 2137, 2139,
        2199, 2207, 2250, 2273, 2275, 2306, 2362, 2362, 2364, 2364, 2369, 2376,
        2385, 2391, 2402, 2403, 2433, 2433, 2492, 2492, 2494, 2494, 2497, 2500,
        2519, 2519, 2530, 2531, 2558, 2558, 2561, 2562, 2620, 2620, 2625, 2626,
        2631, 2632, 2635, 2637, 2641, 2641, 2672, 2673, 2677, 2677, 2689, 2690,
        2748, 2748, 2753, 2757, 2759, 2760, 2786, 2787, 2810, 2815, 2817, 2817,
        2876, 2876, 2878, 2879, 2881, 2884, 2899, 2903, 2914, 2915, 2946, 2946,
        3006, 3006, 3008, 3008, 3021, 3021, 3031, 3031, 3072, 3072, 3076, 3076,
        3132, 3132, 3134, 3136, 3142, 3144, 3146, 3148, 3157, 3158, 3170, 3171,
        3201, 3201, 3260, 3260, 3263, 3264, 3266, 3266, 3270, 3272, 3274, 3277,
        3285, 3286, 3298, 3299, 3328, 3329, 3387, 3388, 3390, 3390, 3393, 3396,
        3415, 3415, 3426, 3427, 3457, 3457, 3530, 3530, 3535, 3535, 3538, 3540,
        3542, 3542, 3551, 3551, 3633, 3633, 3636, 3642, 3655, 3662, 3761, 3761,
        3764, 3772, 3784, 3790, 3864, 3865, 3893, 3893, 3895, 3895, 3897, 3897,
        3953, 3966, 3968, 3972, 3974, 3975, 3981, 3991, 3993, 4028, 4038, 4038,
        4141, 4144, 4146, 4151, 4154, 4154, 4157, 4158, 4184, 4185, 4190, 4192,
        4209, 4212, 4226, 4226, 4229, 4230, 4237, 4237, 4253, 4253, 4957, 4959,
        5906, 5909, 5938, 5940, 5970, 5971, 6002, 6003, 6068, 6069, 6071, 6077,
        6086, 6086, 6089, 6097, 6099, 6099, 6109, 6109, 6155, 6157, 6159, 6159,
        6277, 6278, 6313, 6313, 6432, 6434, 6439, 6440, 6450, 6450, 6457, 6459,
        6679, 6680, 6683, 6683, 6742, 6742, 6744, 6750, 6754, 6754, 6757, 6764,
        6771, 6780, 6783, 6783, 6832, 6896, 6912, 6915, 6964, 6973, 6978, 6979,
        7019, 7027, 7040, 7041, 7074, 7077, 7080, 7082, 7084, 7085, 7142, 7142,
        7144, 7145, 7149, 7149, 7151, 7155, 7212, 7219, 7222, 7223, 7376, 7378,
        7380, 7392, 7394, 7400, 7405, 7405, 7412, 7412, 7416, 7417, 7616, 7679,
        8204, 8205, 8400, 8432, 11503, 11505, 11647, 11647, 11744, 11775, 12330, 12335,
        12441, 12442, 42607, 42610, 42612, 42621, 42654, 42655, 42736, 42737, 43010, 43010,
        43014, 43014, 43019, 43019, 43045, 43046, 43052, 43052, 43204, 43205, 43232, 43249,
        43263, 43263, 43302, 43309, 43335, 43345, 43347, 43347, 43392, 43394, 43443, 43443,
        43446, 43449, 43452, 43453, 43493, 43493, 43561, 43566, 43569, 43570, 43573, 43574,
        43587, 43587, 43596, 43596, 43644, 43644, 43696, 43696, 43698, 43700, 43703, 43704,
        43710, 43711, 43713, 43713, 43756, 43757, 44005, 44005, 44008, 44008, 44013, 44013,
        64286, 64286, 65024, 65039, 65056, 65071, 65438, 65439, 66045, 66045, 66272, 66272,
        66422, 66426, 68097, 68099, 68101, 68102, 68108, 68111, 68152, 68154, 68325, 68326,
        68900, 68903, 68969, 68973, 69291, 69292, 69323, 69327, 69360, 69375, 69446, 69456,
        69506, 69509, 69633, 69633, 69688, 69702, 69744, 69744, 69747, 69748, 69759, 69761,
        69811, 69814, 69817, 69818, 69826, 69826, 69888, 69890, 69927, 69931, 69933, 69938,
        69940, 69940, 70003, 70003, 70016, 70017, 70070, 70078, 70080, 70080, 70089, 70092,
        70095, 70095, 70191, 70193, 70196, 70199, 70206, 70206, 70209, 70209, 70367, 70367,
        70371, 70378, 70400, 70401, 70459, 70460, 70462, 70462, 70464, 70464, 70477, 70477,
        70487, 70487, 70502, 70508, 70512, 70516, 70584, 70584, 70587, 70592, 70594, 70594,
        70597, 70597, 70599, 70601, 70606, 70607, 70610, 70610, 70625, 70626, 70712, 70719,
        70722, 70724, 70726, 70726, 70750, 70750, 70832, 70832, 70835, 70840, 70842, 70842,
        70845, 70845, 70847, 70848, 70850, 70851, 71087, 71087, 71090, 71093, 71100, 71101,
        71103, 71104, 71132, 71133, 71219, 71226, 71229, 71229, 71231, 71232, 71339, 71339,
        71341, 71341, 71344, 71351, 71453, 71453, 71455, 71455, 71458, 71461, 71463, 71467,
        71727, 71735, 71737, 71738, 71984, 71984, 71995, 71997, 72003, 72003, 72148, 72151,
        72154, 72155, 72160, 72160, 72193, 72202, 72243, 72248, 72251, 72254, 72273, 72278,
        72281, 72283, 72330, 72342, 72344, 72344, 72544, 72544, 72546, 72548, 72550, 72550,
        72752, 72758, 72760, 72765, 72767, 72767, 72850, 72871, 72874, 72880, 72882, 72883,
        72885, 72886, 73009, 73014, 73018, 73018, 73020, 73021, 73023, 73029, 73031, 73031,
        73104, 73105, 73109, 73109, 73111, 73111, 73200, 73200, 73459, 73460, 73472, 73473,
        73526, 73530, 73536, 73537, 73562, 73562, 78912, 78912, 78919, 78933, 90398, 90409,
        90413, 90415, 92912, 92916, 92976, 92982, 94031, 94031, 94095, 94098, 94180, 94180,
        94192, 94193, 113821, 113822, 118528, 118573, 118576, 118598, 119079, 119080, 119141, 119145,
        119149, 119154, 119163, 119170, 119173, 119179, 119210, 119213, 119362, 119364, 119376, 119378,
        119387, 119388, 119391, 119391, 119424, 119425, 121344, 121398, 121403, 121452, 121461, 121461,
        121476, 121476, 121499, 121503, 121505, 121519, 122880, 122886, 122888, 122904, 122907, 122913,
        122915, 122916, 122918, 122922, 123023, 123023, 123184, 123190, 123566, 123566, 123628, 123631,
        124140, 124143, 124398, 124399, 124643, 124643, 124646, 124646, 124654, 124655, 124661, 124661,
        125136, 125142, 125252, 125258, 127995, 127999, 917536, 917631, 917760, 917999
    ]

    to _ang_is_regional_indicator(cp)
        give back _ang_ranges_contains(ANG_GCB_REGIONAL_INDICATOR_RANGES, cp)
    end

    to _ang_is_extend_codepoint(cp)
        // GCB=Extend plus ZWJ (GB9 attaches both to the preceding cluster).
        if _ang_ranges_contains(ANG_GCB_EXTEND_RANGES, cp) then
            give back yes
        end
        if _ang_is_whole_number(cp) and cp is 8205 then
            give back yes
        end
        give back no
    end

    to _ang_is_hangul_l(cp)
        give back _ang_ranges_contains(ANG_GCB_HANGUL_L_RANGES, cp)
    end

    to _ang_is_hangul_v(cp)
        give back _ang_ranges_contains(ANG_GCB_HANGUL_V_RANGES, cp)
    end

    to _ang_is_hangul_t(cp)
        give back _ang_ranges_contains(ANG_GCB_HANGUL_T_RANGES, cp)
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
        give back _ang_ranges_contains(ANG_GCB_CONTROL_RANGES, cp)
    end

    to _ang_is_spacing_mark_codepoint(cp)
        give back _ang_ranges_contains(ANG_GCB_SPACING_MARK_RANGES, cp)
    end

    to _ang_is_extended_pictographic(cp)
        give back _ang_ranges_contains(ANG_EXTENDED_PICTOGRAPHIC_RANGES, cp)
    end

    to _ang_is_prepend_codepoint(cp)
        give back _ang_ranges_contains(ANG_GCB_PREPEND_RANGES, cp)
    end

    to _ang_is_incb_linker(cp)
        give back _ang_ranges_contains(ANG_INCB_LINKER_RANGES, cp)
    end

    to _ang_is_incb_consonant(cp)
        give back _ang_ranges_contains(ANG_INCB_CONSONANT_RANGES, cp)
    end

    to _ang_is_incb_extend_codepoint(cp)
        // Linkers are tracked as their own GB9c state; ZWNJ/ZWJ extend the state.
        if _ang_ranges_contains(ANG_INCB_LINKER_RANGES, cp) then
            give back no
        end
        give back _ang_ranges_contains(ANG_INCB_EXTEND_RANGES, cp)
    end

    to _ang_grapheme_class(cp)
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
        if not is_text(label) then
            _ang_fail("label must be text")
        end
        set ang_gr_label_len to _ang_checked_length(label, "label")
        if ang_gr_label_len < 1 or ang_gr_label_len > ANG_MAX_OPTION_CHARS then
            _ang_fail("label must contain between 1 and " + to_text(ANG_MAX_OPTION_CHARS) + " characters")
        end
        _ang_validate_utf8(label)
        _ang_require_text(value, label)
        set ang_gr_out to []
        set ang_gr_length to _ang_checked_length(value, label)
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
        set ang_gr_class_cache to collections.defaultdict(nothing)
        set ang_gr_parts to []
        set ang_gr_has_current to no
        set ang_gr_prev_cp to -1
        set ang_gr_prev_class to {control: no, prepend: no, extend: no, spacing: no, extpict: no, ri: no, incb_cons: no, incb_linker: no, incb_extend: no, hl: no, hv: no, ht: no, hlv: no, hlvt: no}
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
                set ang_gr_cp to ang_gr_cps[ang_gr_cp_index]
                set ang_gr_cp_index to ang_gr_cp_index + 1
                set ang_gr_cache_key to to_text(ang_gr_cp)
                set ang_gr_cache_hit to collections.get(ang_gr_class_cache, ang_gr_cache_key)
                set ang_gr_class to ang_gr_cache_hit.value
                if ang_gr_class is nothing then
                    set ang_gr_class to _ang_grapheme_class(ang_gr_cp)
                    set ang_gr_class_cache to collections.put(ang_gr_class_cache, ang_gr_cache_key, ang_gr_class)
                end
                // U+4E00..U+9FFF are Grapheme_Cluster_Break=Other: each starts
                // a fresh cluster, except GB9b keeps it attached after Prepend.
                if ang_gr_cp >= 19968 and ang_gr_cp <= 40959 and not (ang_gr_has_current and ang_gr_prev_class.prepend) then
                    if ang_gr_has_current then
                        append("ang_gr_out", join(ang_gr_parts, ""))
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
                    else if ang_gr_class.incb_cons and ang_gr_incb_cons and ang_gr_incb_linker then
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
                            if ang_gr_incb_cons then
                                set ang_gr_incb_linker to yes
                            end
                        else if ang_gr_class.incb_extend then
                            // preserve Indic conjunct state across extenders
                        else
                            set ang_gr_incb_cons to no
                            set ang_gr_incb_linker to no
                        end
                    else
                        append("ang_gr_out", join(ang_gr_parts, ""))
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
            append("ang_gr_out", join(ang_gr_parts, ""))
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
        set ang_cc_clusters to _ang_graphemes_validated_label(ang_cc_text, "char_ngrams text")
        set ang_cc_scalar_count to length(ang_cc_text)
        if ang_cc_size > ang_cc_scalar_count then
            give back []
        end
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
        // Reserved names are length 5..8; this avoids per-key list scans in
        // hot frequency validation for short sanitized keys.
        set ang_irk_len to length(value)
        if ang_irk_len < 5 or ang_irk_len > 8 then
            give back no
        end
        give back value is in ANG_RESERVED_KEYS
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
        _ang_validate_utf8(value)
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
        _ang_validate_utf8(separator)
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
        if not is_list(raw_bytes) or not _ang_is_whole_number(start_index) or not _ang_is_whole_number(hex_length) then
            give back nothing
        end
        if hex_length % 2 is not 0 then
            give back nothing
        end
        if start_index < 0 or hex_length < 0 or start_index + hex_length > length(raw_bytes) then
            give back nothing
        end
        set ang_dlh_out to []
        set ang_dlh_i to 0
        while ang_dlh_i < hex_length
            set ang_dlh_b0 to raw_bytes[start_index + ang_dlh_i]
            set ang_dlh_b1 to raw_bytes[start_index + ang_dlh_i + 1]
            if not _ang_is_whole_number(ang_dlh_b0) or not _ang_is_whole_number(ang_dlh_b1) then
                _ang_fail("encoded key bytes must be whole numbers between 0 and 255")
            end
            if ang_dlh_b0 < 0 or ang_dlh_b0 > 255 or ang_dlh_b1 < 0 or ang_dlh_b1 > 255 then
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
        set ang_kps_m to length(pattern_bytes)
        if ang_kps_m < 1 then
            give back no
        end
        set ang_kps_text_len to length(text_bytes)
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
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {overlap: no, exceeded: yes, work: work}
        end
        if not is_text(part) or not is_text(separator) then
            give back {overlap: no, exceeded: no, work: work}
        end
        set ang_psob_sep_len to _ang_checked_length(separator, "separator")
        set ang_psob_part_len to _ang_checked_length(part, "key part")
        if ang_psob_sep_len > ANG_MAX_SEPARATOR_CHARS or ang_psob_part_len > ANG_MAX_ENCODED_KEY_CHARS then
            give back {overlap: no, exceeded: no, work: work}
        end
        // Charge the exact worst-case native scan multiplicity before any
        // substring/boundary scan: contains can cost part_len * sep_len and the
        // two KMP passes each cost part_len + sep_len.
        set ang_psob_cost to ang_psob_part_len * ang_psob_sep_len + (ang_psob_part_len + ang_psob_sep_len) * 2 + 1
        set ang_psob_work to work + ang_psob_cost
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
        set ang_psob_preflight_ok to yes
        try
            _ang_utf8_preflight(part, ANG_MAX_ENCODED_KEY_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
            _ang_utf8_preflight(separator, ANG_MAX_SEPARATOR_CHARS, ANG_MAX_ENCODED_KEY_CHARS, "text must be valid UTF-8")
        catch problem
            set ang_psob_preflight_ok to no
        end
        if not ang_psob_preflight_ok then
            give back {overlap: no, exceeded: no, work: ang_psob_work}
        end
        set ang_psob_part_bytes to nothing
        set ang_psob_sep_bytes to nothing
        try
            set ang_psob_part_bytes to bytes.from_text(part)
            set ang_psob_sep_bytes to bytes.from_text(separator)
        catch problem
            give back {overlap: no, exceeded: no, work: ang_psob_work}
        end
        if not is_list(ang_psob_part_bytes) or not is_list(ang_psob_sep_bytes) then
            give back {overlap: no, exceeded: no, work: ang_psob_work}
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
        _ang_validate_utf8(separator)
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
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(text_value) then
            give back {ok: no, exceeded: no, work: work}
        end
        // The encoded empty part is the canonical "~e" form.
        if text_value is "" then
            give back {ok: yes, exceeded: no, work: work}
        end
        if text.starts_with(text_value, "~") or text.starts_with(text_value, "_") then
            give back {ok: yes, exceeded: no, work: work}
        end
        if _ang_is_reserved_key(text_value) then
            give back {ok: yes, exceeded: no, work: work}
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
        if ang_cep_text is nothing then
            give back nothing
        end
        if _ang_hex_text_encoded(ang_cep_text) is not ang_cep_hex then
            give back nothing
        end
        give back ang_cep_text
    end

    to _ang_encoded_part_is_canonical_budgeted(part, separator, structural, work, enforce)
        // "~e<hex>" is canonical only when the decoded text must be encoded:
        // empty, reserved/unsafe/prefix, or (non-structural) contains separator.
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if is_text(part) then
            set work to _ang_saturating_add(work, _ang_saturating_add(_ang_checked_length(part, "encoded key part"), 1))
            if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                give back {ok: no, exceeded: yes, work: work}
            end
        end
        set ang_epcb_text to _ang_canonical_encoded_part_text(part)
        if ang_epcb_text is nothing then
            give back {ok: no, exceeded: no, work: work}
        end
        give back _ang_decoded_part_is_canonical_budgeted(ang_epcb_text, separator, structural, work, enforce)
    end

    to _ang_encoded_part_is_canonical(part, separator, structural)
        set ang_epc_res to _ang_encoded_part_is_canonical_budgeted(part, separator, structural, 0, yes)
        if ang_epc_res.exceeded then
            _ang_fail("canonical candidate exceeds work budget")
        end
        give back ang_epc_res.ok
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
        _ang_validate_utf8(value)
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
        set work to _ang_saturating_add(work, _ang_saturating_mul(ang_icsb_rest_len, 2))
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_icsb_parts to text.split(ang_icsb_rest, ",")
        if to_text(length(ang_icsb_parts)) is not ang_icsb_count_text then
            give back {ok: no, exceeded: no, work: work}
        end
        if length(ang_icsb_parts) > ANG_MAX_N then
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
            if _ang_hex_text_encoded(ang_icsb_ptext) is not ang_icsb_phex then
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

    to _ang_canonical_rest_with_sep_budgeted(value, hex_end, separator, work, enforce)
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        set ang_ccws_len to _ang_checked_length(value, "key")
        if not is_text(separator) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccws_sep_len to _ang_checked_length(separator, "separator")
        if ang_ccws_sep_len < 1 or ang_ccws_sep_len > ANG_MAX_SEPARATOR_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        if hex_end + ang_ccws_sep_len > ang_ccws_len then
            give back {ok: no, exceeded: no, work: work}
        end
        if text.slice(value, hex_end, ang_ccws_sep_len) is not separator then
            give back {ok: no, exceeded: no, work: work}
        end
        if _ang_has_unsafe_key_char(separator) then
            give back {ok: no, exceeded: no, work: work}
        end
        if ang_ccws_sep_len is 1 and text.index_of(ANG_HEX_ALPHABET, separator) is not nothing then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccws_rest_len to ang_ccws_len - hex_end - ang_ccws_sep_len
        if ang_ccws_rest_len < 1 then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccws_rest to text.slice(value, hex_end + ang_ccws_sep_len, ang_ccws_rest_len)
        // Charge prefix scans, separator counting, and the native split before
        // any of them execute. Count parts first so a repeated one-character
        // separator cannot allocate an unbounded split list.
        set ang_ccws_work to work + ang_ccws_rest_len * ang_ccws_sep_len + ang_ccws_rest_len + ang_ccws_sep_len * 2 + 1
        if ang_ccws_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: ang_ccws_work}
        end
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
        set ang_ccws_work to ang_ccws_work + ang_ccws_sep_len * length(ang_ccws_parts)
        for each ang_ccws_part in ang_ccws_parts
            if not is_text(ang_ccws_part) or ang_ccws_part is "" then
                give back {ok: no, exceeded: no, work: ang_ccws_work}
            end
            if text.starts_with(ang_ccws_part, "~") then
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
                if _ang_is_reserved_key(ang_ccws_part) then
                    give back {ok: no, exceeded: no, work: ang_ccws_work}
                end
                if _ang_text_has_unsafe_bytes(ang_ccws_part) then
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
        set work to _ang_checked_whole_count(work, "canonical work")
        if work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            give back {ok: no, exceeded: yes, work: work}
        end
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        _ang_checked_length(value, "key")
        if not is_text(separator) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ccwdb_sep_len to _ang_checked_length(separator, "separator")
        if ang_ccwdb_sep_len < 1 or ang_ccwdb_sep_len > ANG_MAX_SEPARATOR_CHARS then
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

    to _ang_canonical_composed_with_sep(value, hex_text, hex_end, separator, structural)
        if not is_text(value) then
            give back no
        end
        set ang_ccws_len to _ang_checked_length(value, "key")
        if _ang_saturating_add(_ang_saturating_mul(ang_ccws_len, 4), 1) > ANG_MAX_CANONICAL_CANDIDATE_WORK then
            _ang_fail("canonical candidate exceeds work budget")
        end
        if not _ang_is_whole_number(hex_end) or hex_end < 2 or hex_end > ang_ccws_len then
            give back no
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
        if not is_text(value) then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ice_len to _ang_checked_length(value, "key")
        if ang_ice_len > ANG_MAX_ENCODED_KEY_CHARS then
            give back {ok: no, exceeded: no, work: work}
        end
        set ang_ice_work to work + ang_ice_len * 4 + 1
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
                _ang_validate_utf8(value)
                if _ang_text_has_unsafe_bytes(value) then
                    set ang_ice_plain_ok to no
                end
            catch problem
                set ang_ice_plain_ok to no
            end
            if not ang_ice_plain_ok then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
            if _ang_separator_allows_marker(separator) then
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
        if not text.starts_with(value, "~e") and not text.starts_with(value, "~m") then
            give back {ok: no, exceeded: no, work: ang_ice_work}
        end
        set ang_ice_utf8_ok to yes
        try
            _ang_validate_utf8(value)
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
        if ang_ice_len is 2 then
            give back {ok: yes, exceeded: no, work: ang_ice_work}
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
            set ang_ice_single_text to _ang_canonical_encoded_part_text(ang_ice_single_part)
            if ang_ice_single_text is not nothing then
                if ang_ice_single_text is "" then
                    give back {ok: yes, exceeded: no, work: ang_ice_work}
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
                        set ang_ice_single_contains_cost to _ang_checked_length(ang_ice_single_text, "decoded key part") * _ang_checked_length(separator, "separator") + 1
                        set ang_ice_work to _ang_saturating_add(ang_ice_work, ang_ice_single_contains_cost)
                        if ang_ice_work > ANG_MAX_CANONICAL_CANDIDATE_WORK then
                            give back {ok: no, exceeded: yes, work: ang_ice_work}
                        end
                        if text.contains(ang_ice_single_text, separator) then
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
        // An empty leading encoded part followed immediately by an ASCII
        // letter (for example "~escaped") is ambiguous with an invalid encoded
        // scalar run and is not accepted as an inferred-separator key. Keys
        // with an explicit supplied separator remain unambiguous.
        if ang_ice_hex_len_val is 0 then
            set ang_ice_next_char to text.slice(value, ang_ice_hex_end, 1)
            if regex.is_match(ang_ice_next_char, "\\A[A-Za-z]\\z") then
                give back {ok: no, exceeded: no, work: ang_ice_work}
            end
        end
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
                set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                // Do not backtrack into the greedy hex run merely to create
                // an empty first part; that would accept malformed encodings
                // such as "~e6<html>" as empty + inferred separator.
                if ang_ice_text is "" and ang_ice_boundary < ang_ice_hex_end then
                    set ang_ice_text to nothing
                end
                if ang_ice_text is not nothing then
                    set ang_ice_prefix_base to no
                    if ang_ice_text is "" then
                        set ang_ice_prefix_base to yes
                    else if text.starts_with(ang_ice_text, "~") or text.starts_with(ang_ice_text, "_") then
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
                                set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_mul(ang_ice_decoded_len, ang_ice_l), ang_ice_l + 1))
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
                set ang_ice_text to _ang_canonical_encoded_part_text(ang_ice_first_part)
                if ang_ice_text is "" and ang_ice_boundary < ang_ice_hex_end then
                    set ang_ice_text to nothing
                end
                if ang_ice_text is not nothing then
                    set ang_ice_prefix_base to no
                    if ang_ice_text is "" then
                        set ang_ice_prefix_base to yes
                    else if text.starts_with(ang_ice_text, "~") or text.starts_with(ang_ice_text, "_") then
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
                            set ang_ice_work to _ang_saturating_add(ang_ice_work, _ang_saturating_add(_ang_saturating_mul(ang_ice_decoded_len, ang_ice_l), ang_ice_l + 1))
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

    to _ang_sanitize_key_part(part, separator, structural)
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        if _ang_checked_length(separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        if not is_text(part) then
            _ang_fail("key parts must be text")
        end
        set ang_skp_len to _ang_checked_length(part, "key part")
        if ang_skp_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key part is too long")
        end
        _ang_validate_utf8(part)
        if ang_skp_len is 0 then
            give back "~e"
        end
        if text.starts_with(part, "~") then
            // Raw token parts are always literal payloads; only the final
            // composed key may accept a canonical pre-sanitized shape.
            give back "~e" + _ang_hex_text(part)
        end
        if text.starts_with(part, "_") then
            give back "~e" + _ang_hex_text(part)
        end
        if _ang_is_reserved_key(part) then
            give back "~e" + _ang_hex_text(part)
        end
        if _ang_has_unsafe_key_char(part) then
            give back "~e" + _ang_hex_text(part)
        end
        if not structural and _ang_part_separator_overlap(part, separator) then
            give back "~e" + _ang_hex_text(part)
        end
        give back part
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
        _ang_validate_utf8(value)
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

    to _ang_sanitize_composed_key(value, separator)
        if separator is not nothing then
            if not is_text(separator) then
                _ang_fail("separator must be text")
            end
            if _ang_checked_length(separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
                _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
            end
            _ang_validate_utf8(separator)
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
        _ang_validate_utf8(value)
        if ang_sck_len is 0 then
            give back "~e"
        end
        if text.starts_with(value, "~") then
            if _ang_is_sanitized_key_shape(value, separator) then
                if _ang_text_has_unsafe_bytes(value) then
                    give back "~e" + _ang_hex_text(value)
                end
                give back value
            end
            give back "~e" + _ang_hex_text(value)
        end
        if text.starts_with(value, "_") then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_is_reserved_key(value) then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_text_has_unsafe_bytes(value) then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_separator_allows_marker(separator) then
            if _ang_part_separator_overlap(value, separator) then
                set ang_sck_split to text.split(value, separator)
                if length(ang_sck_split) > 1 then
                    set ang_sck_parts to []
                    set ang_sck_index to 0
                    set ang_sck_valid to yes
                    for each ang_sck_part in ang_sck_split
                        if ang_sck_part is "" then
                            set ang_sck_valid to no
                        else
                            set ang_sck_clean to _ang_sanitize_key_part(ang_sck_part, separator, no)
                            if ang_sck_index is 0 and not text.starts_with(ang_sck_clean, "~") then
                                set ang_sck_clean to "~e" + _ang_hex_text(ang_sck_clean)
                            end
                            append("ang_sck_parts", ang_sck_clean)
                            set ang_sck_index to ang_sck_index + 1
                        end
                    end
                    if ang_sck_valid then
                        set ang_sck_candidate to join(ang_sck_parts, separator)
                        if _ang_is_canonical_encoded_key(ang_sck_candidate, separator) then
                            give back ang_sck_candidate
                        end
                    end
                end
                give back "~e" + _ang_hex_text(value)
            end
        end
        give back value
    end

    to _ang_key_raw(value)
        if not is_text(value) then
            _ang_fail("key must be text")
        end
        set ang_kr_len to _ang_checked_length(value, "key")
        if ang_kr_len > ANG_MAX_INPUT_CHARS then
            _ang_fail("key is too long")
        end
        if ang_kr_len is 0 then
            give back "~e"
        end
        if text.starts_with(value, "~") or text.starts_with(value, "_") then
            give back "~e" + _ang_hex_text(value)
        end
        if _ang_is_reserved_key(value) then
            give back "~e" + _ang_hex_text(value)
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
        _ang_validate_utf8(separator)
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
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        if _ang_checked_length(separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        set ang_tkp_length to _ang_checked_length(token, "token")
        if ang_tkp_length > ANG_MAX_INPUT_CHARS then
            _ang_fail("token is too long")
        end
        if ang_tkp_length is 0 then
            give back "~e"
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
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        if _ang_checked_length(separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(separator)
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
        if not is_list(parts) then
            _ang_fail(label + " key parts must be a list")
        end
        set ang_ckb_size to _ang_size(size, label + " n")
        set ang_ckb_sep to _ang_checked_whole_count(sep_length, "separator length")
        if ang_ckb_sep > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        set ang_ckb_total to _ang_checked_length(parts, label + " tokens")
        if ang_ckb_total > ANG_MAX_TOKENS then
            _ang_fail(label + " key parts must contain at most " + to_text(ANG_MAX_TOKENS) + " tokens")
        end
        set ang_ckb_validate_index to 0
        while ang_ckb_validate_index < ang_ckb_total
            if not is_text(parts[ang_ckb_validate_index]) then
                _ang_fail(label + " key parts must be text")
            end
            set ang_ckb_validate_index to ang_ckb_validate_index + 1
        end
        if ang_ckb_size > ang_ckb_total then
            give back nothing
        end
        set ang_ckb_windows to _ang_check_gram_budget(ang_ckb_total - ang_ckb_size + 1, label)
        set ang_ckb_total_chars to 0
        if structural then
            set ang_ckb_header to "~m" + to_text(ang_ckb_size) + ":"
            set ang_ckb_header_chars to _ang_checked_length(ang_ckb_header, "key header")
            set ang_ckb_total_chars to _ang_saturating_mul(ang_ckb_windows, _ang_saturating_add(ang_ckb_header_chars, ang_ckb_size - 1))
        else if ang_ckb_size > 1 and ang_ckb_sep > 0 then
            _ang_check_sep_budget(ang_ckb_size, ang_ckb_sep, label)
            set ang_ckb_total_chars to _ang_saturating_mul(_ang_saturating_mul(ang_ckb_windows, ang_ckb_size - 1), ang_ckb_sep)
        end
        set ang_ckb_max_start to ang_ckb_total - ang_ckb_size
        set ang_ckb_index to 0
        while ang_ckb_index < ang_ckb_total
            if not is_text(parts[ang_ckb_index]) then
                _ang_fail(label + " key parts must be text")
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
                    _ang_fail(label + " output is too large")
                end
            end
            set ang_ckb_index to ang_ckb_index + 1
        end
        if ang_ckb_total_chars > ANG_MAX_OUTPUT_CHARS then
            _ang_fail(label + " output is too large")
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
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        set ang_kw_sep_len to _ang_checked_length(separator, "separator")
        if ang_kw_sep_len > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(separator)
        if structural is not yes and structural is not no then
            _ang_fail("structural flag must be yes or no")
        end
        if not structural then
            _ang_check_sep_budget(ang_kw_size, ang_kw_sep_len, "key")
        end
        // Validate and normalize every selected part at this reachable seam so
        // direct calls cannot inject reserved or non-canonical composed keys.
        set ang_kw_composed to ""
        if structural then
            // Structural keys must use the exact generator schema. Re-encode
            // raw selected parts through the same token descriptor encoder.
            set ang_kw_selected to []
            set ang_kw_offset to 0
            while ang_kw_offset < ang_kw_size
                append("ang_kw_selected", parts[ang_kw_start + ang_kw_offset])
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
                set ang_kw_joined_len to ang_kw_joined_len + _ang_checked_length(ang_kw_parts[ang_kw_offset], "token key part")
                if ang_kw_joined_len > ANG_MAX_OUTPUT_CHARS then
                    _ang_fail("key output is too large")
                end
                set ang_kw_offset to ang_kw_offset + 1
            end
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
                set ang_kw_part to _ang_sanitize_key_part(ang_kw_raw_part, separator, no)
                if ang_kw_marker and ang_kw_offset is 0 and not text.starts_with(ang_kw_part, "~") then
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
            set ang_kw_composed to join(ang_kw_parts, separator)
        end
        set ang_kw_composed to _ang_sanitize_composed_key(ang_kw_composed, separator)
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
        _ang_validate_utf8(key)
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
        if _ang_text_has_unsafe_bytes(key) then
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

    to _ang_count_keys(keys)
        if not is_list(keys) then
            _ang_fail("keys must be a list")
        end
        set ang_ck_total to _ang_checked_length(keys, "keys")
        if ang_ck_total > ANG_MAX_OUTPUT_GRAMS then
            _ang_fail("keys must contain at most " + to_text(ANG_MAX_OUTPUT_GRAMS) + " keys")
        end
        set ang_ck_total_chars to 0
        set ang_ck_sortable to []
        set ang_ck_canonical_work to 0
        set ang_ck_index to 0
        for each ang_ck_key in keys
            if not is_text(ang_ck_key) then
                _ang_fail("keys must be text")
            end
            set ang_ck_key_len to _ang_checked_length(ang_ck_key, "key")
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
                if ang_ck_shape_res.exceeded or not ang_ck_shape_res.ok then
                    _ang_fail("keys must not start with reserved prefixes")
                end
            end
            if _ang_text_has_unsafe_bytes(ang_ck_key) then
                _ang_fail("keys must not contain unsafe characters")
            end
            set ang_ck_total_chars to ang_ck_total_chars + ang_ck_key_len
            if ang_ck_total_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("keys are too large")
            end
            append("ang_ck_sortable", {key: ang_ck_key, first: ang_ck_index})
            set ang_ck_index to ang_ck_index + 1
        end
        set ang_ck_sorted to sort(ang_ck_sortable, "key")
        set ang_ck_groups to []
        set ang_ck_have to no
        set ang_ck_cur_key to ""
        set ang_ck_cur_count to 0
        set ang_ck_cur_first to 0
        for each ang_ck_item in ang_ck_sorted
            if ang_ck_have and ang_ck_item.key is ang_ck_cur_key then
                set ang_ck_cur_count to ang_ck_cur_count + 1
                if ang_ck_item.first < ang_ck_cur_first then
                    set ang_ck_cur_first to ang_ck_item.first
                end
            else
                if ang_ck_have then
                    append("ang_ck_groups", {key: ang_ck_cur_key, count: ang_ck_cur_count, first: ang_ck_cur_first})
                end
                set ang_ck_have to yes
                set ang_ck_cur_key to ang_ck_item.key
                set ang_ck_cur_count to 1
                set ang_ck_cur_first to ang_ck_item.first
            end
        end
        if ang_ck_have then
            append("ang_ck_groups", {key: ang_ck_cur_key, count: ang_ck_cur_count, first: ang_ck_cur_first})
        end
        set ang_ck_ordered to sort(ang_ck_groups, "first")
        set ang_ck_entries to []
        for each ang_ck_group in ang_ck_ordered
            append("ang_ck_entries", [ang_ck_group.key, ang_ck_group.count])
        end
        give back {entries: ang_ck_entries}
    end

    to _ang_count_token_ngrams(tokens, size, separator)
        if not is_list(tokens) then
            _ang_fail("ngram_frequencies tokens must be a list")
        end
        set ang_ctn_size to _ang_size(size, "ngram_frequencies n")
        if not is_text(separator) then
            _ang_fail("separator must be text")
        end
        if _ang_checked_length(separator, "separator") > ANG_MAX_SEPARATOR_CHARS then
            _ang_fail("separator must contain at most " + to_text(ANG_MAX_SEPARATOR_CHARS) + " characters")
        end
        _ang_validate_utf8(separator)
        set ang_ctn_keys to []
        set ang_ctn_total to _ang_checked_length(tokens, "tokens")
        set ang_ctn_joiner_len to _ang_checked_length(separator, "separator")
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
        give back _ang_count_keys(ang_ctn_keys)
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
        set ang_csk_sortable to []
        set ang_csk_index to 0
        set ang_csk_total_chars to 0
        set ang_csk_canonical_work to 0
        for each ang_csk_key in keys
            if not is_text(ang_csk_key) then
                _ang_fail("keys must be text")
            end
            set ang_csk_key_len to _ang_checked_length(ang_csk_key, "key")
            if ang_csk_key_len is 0 then
                _ang_fail("keys must not be empty")
            end
            if text.starts_with(ang_csk_key, "~") then
                if ang_csk_key_len > ANG_MAX_ENCODED_KEY_CHARS then
                    _ang_fail("key is too long")
                end
            else if ang_csk_key_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("key is too long")
            end
            if _ang_is_reserved_key(ang_csk_key) then
                _ang_fail("keys must not be reserved")
            end
            if text.starts_with(ang_csk_key, "_") then
                _ang_fail("keys must not start with reserved prefixes")
            end
            if text.starts_with(ang_csk_key, "~") then
                set ang_csk_shape_res to _ang_is_sanitized_key_shape_budgeted(ang_csk_key, nothing, ang_csk_canonical_work)
                set ang_csk_canonical_work to ang_csk_shape_res.work
                if ang_csk_shape_res.exceeded or not ang_csk_shape_res.ok then
                    _ang_fail("keys must not start with reserved prefixes")
                end
            end
            if _ang_text_has_unsafe_bytes(ang_csk_key) then
                _ang_fail("keys must not contain unsafe characters")
            end
            set ang_csk_total_chars to ang_csk_total_chars + ang_csk_key_len
            if ang_csk_total_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("keys are too large")
            end
            append("ang_csk_sortable", {key: ang_csk_key, first: ang_csk_index})
            set ang_csk_index to ang_csk_index + 1
        end
        set ang_csk_sorted to sort(ang_csk_sortable, "key")
        set ang_csk_groups to []
        set ang_csk_have to no
        set ang_csk_cur_key to ""
        set ang_csk_cur_count to 0
        set ang_csk_cur_first to 0
        for each ang_csk_item in ang_csk_sorted
            if ang_csk_have and ang_csk_item.key is ang_csk_cur_key then
                set ang_csk_cur_count to ang_csk_cur_count + 1
                if ang_csk_item.first < ang_csk_cur_first then
                    set ang_csk_cur_first to ang_csk_item.first
                end
            else
                if ang_csk_have then
                    append("ang_csk_groups", {key: ang_csk_cur_key, count: ang_csk_cur_count, first: ang_csk_cur_first})
                end
                set ang_csk_have to yes
                set ang_csk_cur_key to ang_csk_item.key
                set ang_csk_cur_count to 1
                set ang_csk_cur_first to ang_csk_item.first
            end
        end
        if ang_csk_have then
            append("ang_csk_groups", {key: ang_csk_cur_key, count: ang_csk_cur_count, first: ang_csk_cur_first})
        end
        set ang_csk_ordered to sort(ang_csk_groups, "first")
        set ang_csk_entries to []
        for each ang_csk_group in ang_csk_ordered
            append("ang_csk_entries", [ang_csk_group.key, ang_csk_group.count])
        end
        give back {entries: ang_csk_entries}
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
            set ang_crt_len to _ang_checked_length(ang_crt_gram, "grams")
            if ang_crt_len is 0 then
                _ang_fail("grams must not be empty")
            end
            if ang_crt_len > ANG_MAX_INPUT_CHARS then
                _ang_fail("grams is too long")
            end
            set ang_crt_key to _ang_key_raw(ang_crt_gram)
            set ang_crt_key_chars to ang_crt_key_chars + _ang_checked_length(ang_crt_key, "key")
            if ang_crt_key_chars > ANG_MAX_OUTPUT_CHARS then
                _ang_fail("ngram_frequencies output is too large")
            end
            append("ang_crt_keys", ang_crt_key)
        end
        give back _ang_count_sanitized_keys(ang_crt_keys)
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
            if not is_list(ang_cres_entry) or _ang_checked_length(ang_cres_entry, "counter entry") is not 2 then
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
                if ang_cres_shape_res.exceeded or not ang_cres_shape_res.ok then
                    _ang_fail("counter entry names must not start with reserved prefixes")
                end
            end
            if _ang_text_has_unsafe_bytes(ang_cres_name) then
                _ang_fail("counter entry names must not contain unsafe characters")
            end
            append("ang_cres_names", ang_cres_name)
            append("ang_cres_counts", ang_cres_pair[1])
        end
        set ang_cres_sorted_names to sort(ang_cres_names)
        set ang_cres_name_index to 1
        while ang_cres_name_index < length(ang_cres_sorted_names)
            if ang_cres_sorted_names[ang_cres_name_index] is ang_cres_sorted_names[ang_cres_name_index - 1] then
                _ang_fail("counter entry names must be unique")
            end
            set ang_cres_name_index to ang_cres_name_index + 1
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
        give back _ang_counter_result_impl(ang_nf_counter, yes)
    end

    export char_ngrams, word_ngrams, ngram_frequencies
end
