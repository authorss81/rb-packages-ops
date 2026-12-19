// media_ogg_page - pure Redblue codec for Ogg transport stream pages.
//
// The wire format follows RFC 3533 (The Ogg Encapsulation Format) and the
// behaviour of the reference libogg implementation (BSD-3-Clause), the Go
// github.com/giorgisio/goav/ogg bindings, and Python's struct-based page
// readers. A page is:
//
//   "OggS" | version(1) | header_type(1) | granule(8 LE) | serial(4 LE)
//         | sequence(4 LE) | checksum(4 LE) | segments(1) | lacing[N]
//         | body[sum(lacing)]
//
// The checksum is the Ogg CRC-32 (polynomial 0x04C11DB7, initial value 0,
// no reflection, no final XOR) over the complete page with the four checksum
// bytes replaced by zero. There are no host FFI shims and no dependencies.
module media_ogg_page
    constant OGG_CAPTURE_TEXT to "OggS"
    constant OGG_MIN_HEADER_SIZE to 27
    constant OGG_CHECKSUM_OFFSET to 22
    constant OGG_MAX_SEGMENTS to 255
    constant OGG_CRC_POLY to 79764919
    constant OGG_U32_MOD to 4294967296
    constant OGG_U32_TOP to 16777216
    constant OGG_CHECKSUM_END to 26
    constant OGG_MAX_INPUT_BYTES to 262144
    constant OGG_MAX_CRC_BYTES to 65307
    constant OGG_MAX_CRC_CHUNKS to 65536
    constant OGG_MAX_CRC_STREAM_BYTES to 1048576
    constant OGG_SAFE_NUMBER_LIMIT to 9007199254740991
    constant OGG_MAX_DECIMAL_TEXT to 64

    set _mop_zero to decimal.from_text("0")
    set _mop_one to decimal.from_text("1")
    set _mop_256 to decimal.from_text("256")
    set _mop_255 to decimal.from_text("255")
    set _mop_seven to decimal.from_text("7")
    set _mop_safe to decimal.from_text("9007199254740991")
    set _mop_neg_safe to decimal.from_text("-9007199254740991")
    set _mop_two_63 to decimal.from_text("9223372036854775808")
    set _mop_two_64 to decimal.from_text("18446744073709551616")
    set _mop_min_s64 to decimal.from_text("-9223372036854775808")
    set _mop_max_u32 to decimal.from_text("4294967295")
    set _mop_max_u64 to decimal.from_text("18446744073709551615")
    set _mop_ten to decimal.from_text("10")
    set _mop_dec_upper to decimal.from_text("100000000000000000000000000000000000000")
    set _mop_dec_lower to decimal.from_text("-100000000000000000000000000000000000000")

    to _mop_fail(reason)
        assert(no, "media_ogg_page: " + reason)
        give back nothing
    end

    to _mop_error(code, message)
        give back {ok: no, valid: no, error_code: code, code: code, error: message, reason: message, message: message}
    end

    to _mop_is_whole(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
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

    to _mop_is_byte(value)
        if not _mop_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _mop_text_within_byte_cap(twc_value, twc_cap)
        if not is_text(twc_value) then
            give back no
        end
        set twc_chars to length(twc_value)
        if twc_chars > twc_cap then
            give back no
        end
        // Never accept from length() alone: its counting unit is not a
        // guaranteed one-to-one match for a Unicode scalar, and multi-codepoint
        // grapheme clusters (ZWJ emoji, combining marks) can exceed four UTF-8
        // bytes per counted unit. Encode once in linear time and compare the
        // actual byte count.
        set twc_bytes to bytes.from_text(twc_value)
        if length(twc_bytes) <= twc_cap then
            give back yes
        end
        give back no
    end

    to _mop_bytes(value, label)
        if is_text(value) then
            if not _mop_text_within_byte_cap(value, OGG_MAX_INPUT_BYTES) then
                _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            set mop_b_text to bytes.from_text(value)
            if length(mop_b_text) > OGG_MAX_INPUT_BYTES then
                _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            give back mop_b_text
        end
        if not is_list(value) then
            _mop_fail(label + " must be text or a list of byte values")
        end
        if length(value) > OGG_MAX_INPUT_BYTES then
            _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
        end
        set mop_b_index to 0
        set mop_b_copy to []
        try
            while mop_b_index < length(value)
                set mop_b_item to value[mop_b_index]
                if not is_number(mop_b_item) then
                    _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
                end
                if mop_b_item < 0 or mop_b_item > 255 or mop_b_item % 1 is not 0 then
                    _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
                end
                append("mop_b_copy", math.floor(mop_b_item))
                set mop_b_index to mop_b_index + 1
            end
        catch mop_b_problem
            _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
        end
        give back mop_b_copy
    end

    to _mop_try_bytes(value)
        if is_text(value) then
            if not _mop_text_within_byte_cap(value, OGG_MAX_INPUT_BYTES) then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
            end
            set mop_tb_text to bytes.from_text(value)
            if length(mop_tb_text) > OGG_MAX_INPUT_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
            end
            give back {ok: yes, data: mop_tb_text, error_code: "", error: ""}
        end
        if not is_list(value) then
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page must be text or a list of byte values"}
        end
        if length(value) > OGG_MAX_INPUT_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
        end
        set mop_tb_index to 0
        set mop_tb_copy to []
        try
            while mop_tb_index < length(value)
                set mop_tb_item to value[mop_tb_index]
                if not is_number(mop_tb_item) then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
                end
                if mop_tb_item < 0 or mop_tb_item > 255 or mop_tb_item % 1 is not 0 then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
                end
                append("mop_tb_copy", math.floor(mop_tb_item))
                set mop_tb_index to mop_tb_index + 1
            end
        catch mop_tb_problem
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
        end
        give back {ok: yes, data: mop_tb_copy, error_code: "", error: ""}
    end

    to _mop_try_stream_bytes(value)
        if is_text(value) then
            if not _mop_text_within_byte_cap(value, OGG_MAX_CRC_STREAM_BYTES) then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
            end
            set mop_tsb_text to bytes.from_text(value)
            if length(mop_tsb_text) > OGG_MAX_CRC_STREAM_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
            end
            give back {ok: yes, data: mop_tsb_text, error_code: "", error: ""}
        end
        if not is_list(value) then
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream must be text or a list of byte values"}
        end
        if length(value) > OGG_MAX_CRC_STREAM_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
        end
        set mop_tsb_index to 0
        set mop_tsb_copy to []
        try
            while mop_tsb_index < length(value)
                set mop_tsb_item to value[mop_tsb_index]
                if not is_number(mop_tsb_item) then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
                end
                if mop_tsb_item < 0 or mop_tsb_item > 255 or mop_tsb_item % 1 is not 0 then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
                end
                append("mop_tsb_copy", math.floor(mop_tsb_item))
                set mop_tsb_index to mop_tsb_index + 1
            end
        catch mop_tsb_problem
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
        end
        give back {ok: yes, data: mop_tsb_copy, error_code: "", error: ""}
    end

    to _mop_try_crc_bytes(value)
        if is_list(value) then
            if length(value) > OGG_MAX_CRC_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
            end
        else if is_text(value) then
            if not _mop_text_within_byte_cap(value, OGG_MAX_CRC_BYTES) then
                give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
            end
        end
        set mop_tcb_conv to _mop_try_bytes(value)
        if mop_tcb_conv.ok is no then
            give back mop_tcb_conv
        end
        if length(mop_tcb_conv.data) > OGG_MAX_CRC_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
        end
        give back mop_tcb_conv
    end

    to _mop_slice(data, start, stop)
        if not is_list(data) then
            _mop_fail("slice input must be a list")
        end
        if not _mop_is_whole(start) or not _mop_is_whole(stop) then
            _mop_fail("slice bounds must be whole numbers")
        end
        if start < 0 or stop < start then
            _mop_fail("slice bounds are invalid")
        end
        set mop_s_out to []
        set mop_s_index to math.floor(start)
        set mop_s_stop to math.floor(stop)
        while mop_s_index < mop_s_stop and mop_s_index < length(data)
            append("mop_s_out", data[mop_s_index])
            set mop_s_index to mop_s_index + 1
        end
        give back mop_s_out
    end

    to _mop_copy_list(values)
        if not is_list(values) then
            _mop_fail("copy input must be a list")
        end
        set mop_cl_out to []
        set mop_cl_index to 0
        while mop_cl_index < length(values)
            append("mop_cl_out", values[mop_cl_index])
            set mop_cl_index to mop_cl_index + 1
        end
        give back mop_cl_out
    end

    to _mop_capture_matches_at(data, offset, trusted)
        if trusted is yes then
            set mop_cm_start to offset
        else
            if not is_list(data) then
                _mop_fail("capture input must be a list of byte values")
            end
            if not _mop_is_whole(offset) or offset < 0 then
                _mop_fail("capture offset must be a non-negative whole number")
            end
            set mop_cm_start to math.floor(offset)
        end
        if length(data) - mop_cm_start < 4 then
            give back no
        end
        // Compare against immutable literals so no shared module list can be
        // mutated to make arbitrary bytes pass capture validation.
        if data[mop_cm_start] is not 79 then
            give back no
        end
        if data[mop_cm_start + 1] is not 103 then
            give back no
        end
        if data[mop_cm_start + 2] is not 103 then
            give back no
        end
        if data[mop_cm_start + 3] is not 83 then
            give back no
        end
        give back yes
    end

    to _mop_capture_matches(data)
        give back _mop_capture_matches_at(data, 0)
    end

    to _mop_u32le(data, offset, trusted)
        if trusted is not yes then
            if not is_list(data) then
                _mop_fail("u32 input must be a list of byte values")
            end
            if not _mop_is_whole(offset) or offset < 0 or offset + 4 > length(data) then
                _mop_fail("u32 offset is out of range")
            end
            set mop_u32_pos to math.floor(offset)
            set mop_u32_index to 0
            while mop_u32_index < 4
                if not _mop_is_byte(data[mop_u32_pos + mop_u32_index]) then
                    _mop_fail("u32 input bytes must be whole numbers from 0 to 255")
                end
                set mop_u32_index to mop_u32_index + 1
            end
            give back data[mop_u32_pos] + data[mop_u32_pos + 1] * 256 + data[mop_u32_pos + 2] * 65536 + data[mop_u32_pos + 3] * 16777216
        end
        set mop_u32_pos to offset
        give back data[mop_u32_pos] + data[mop_u32_pos + 1] * 256 + data[mop_u32_pos + 2] * 65536 + data[mop_u32_pos + 3] * 16777216
    end

    to _mop_u64le(data, offset, trusted)
        if trusted is not yes then
            if not is_list(data) then
                _mop_fail("u64 input must be a list of byte values")
            end
            if not _mop_is_whole(offset) or offset < 0 or offset + 8 > length(data) then
                _mop_fail("u64 offset is out of range")
            end
            set mop_u64_pos to math.floor(offset)
            set mop_u64_index_check to 0
            while mop_u64_index_check < 8
                if not _mop_is_byte(data[mop_u64_pos + mop_u64_index_check]) then
                    _mop_fail("u64 input bytes must be whole numbers from 0 to 255")
                end
                set mop_u64_index_check to mop_u64_index_check + 1
            end
        else
            set mop_u64_pos to offset
        end
        set mop_u64_value to _mop_zero
        set mop_u64_place to _mop_one
        set mop_u64_index to 0
        while mop_u64_index < 8
            set mop_u64_value to mop_u64_value + decimal.from_number(data[mop_u64_pos + mop_u64_index]) * mop_u64_place
            set mop_u64_place to mop_u64_place * _mop_256
            set mop_u64_index to mop_u64_index + 1
        end
        if mop_u64_value <= _mop_safe then
            give back decimal.to_number(mop_u64_value)
        end
        give back mop_u64_value
    end

    to _mop_u64_signed(value)
        set mop_gs_value to _mop_zero
        if type_of(value) is "decimal" then
            set mop_gs_value to value
        else
            set mop_gs_value to decimal.from_number(value)
        end
        if mop_gs_value >= _mop_two_63 then
            set mop_gs_value to mop_gs_value - _mop_two_64
        end
        if mop_gs_value >= _mop_neg_safe and mop_gs_value <= _mop_safe then
            give back decimal.to_number(mop_gs_value)
        end
        give back mop_gs_value
    end

    to _mop_decimal_is_bounded(value)
        if type_of(value) is not "decimal" then
            give back no
        end
        // Enforce magnitude and fractional-scale bounds arithmetically before
        // any to_text() expansion so exponent bombs cannot allocate giant
        // strings or throw during conversion.
        try
            if value >= _mop_dec_upper or value <= _mop_dec_lower then
                give back no
            end
            set mop_db_frac to value % _mop_one
            set mop_db_steps to 0
            while mop_db_frac is not _mop_zero and mop_db_steps < OGG_MAX_DECIMAL_TEXT
                set mop_db_frac to (mop_db_frac * _mop_ten) % _mop_one
                set mop_db_steps to mop_db_steps + 1
            end
            if mop_db_frac is not _mop_zero then
                give back no
            end
        catch mop_db_problem
            give back no
        end
        try
            set mop_db_text to to_text(value)
        catch mop_db_problem
            give back no
        end
        if length(mop_db_text) > OGG_MAX_DECIMAL_TEXT then
            give back no
        end
        if text.contains(mop_db_text, "e") or text.contains(mop_db_text, "E") then
            give back no
        end
        give back yes
    end

    to _mop_decimal_is_finite(value)
        if type_of(value) is not "decimal" then
            give back no
        end
        if not _mop_decimal_is_bounded(value) then
            give back no
        end
        try
            if value is not value then
                give back no
            end
            set mop_df_diff to value - value
            if mop_df_diff is not _mop_zero then
                give back no
            end
            set mop_df_probe to value % _mop_one
            if mop_df_probe is not mop_df_probe then
                give back no
            end
        catch mop_df_problem
            give back no
        end
        give back yes
    end

    to _mop_decimal(value, label)
        if type_of(value) is "decimal" then
            if not _mop_decimal_is_bounded(value) then
                _mop_fail(label + " numeric value must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters as a plain non-exponential decimal")
            end
            if not _mop_decimal_is_finite(value) then
                _mop_fail(label + " must be a finite whole number")
            end
            give back value
        end
        if is_number(value) then
            if not _mop_is_whole(value) then
                _mop_fail(label + " must be a whole number")
            end
            if value > OGG_SAFE_NUMBER_LIMIT or value < -OGG_SAFE_NUMBER_LIMIT then
                _mop_fail(label + " exceeds the exact numeric range; pass a decimal or text value")
            end
            give back decimal.from_number(value)
        end
        if is_text(value) then
            if length(value) > OGG_MAX_DECIMAL_TEXT then
                _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
            end
            set mop_d_text to text.trim(value)
            if length(mop_d_text) is 0 then
                _mop_fail(label + " must not be empty")
            end
            if length(mop_d_text) > OGG_MAX_DECIMAL_TEXT then
                _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
            end
            if text.contains(mop_d_text, "e") or text.contains(mop_d_text, "E") then
                _mop_fail(label + " must be a plain whole number without an exponent")
            end
            set mop_d_parsed to _mop_zero
            try
                set mop_d_parsed to decimal.from_text(mop_d_text)
            catch mop_d_problem
                _mop_fail(label + " must be a whole number")
            end
            if not _mop_decimal_is_finite(mop_d_parsed) then
                _mop_fail(label + " must be a finite whole number")
            end
            give back mop_d_parsed
        end
        _mop_fail(label + " must be a whole number")
        give back _mop_zero
    end

    to _mop_uint_bytes(value, count, label)
        set mop_ub_value to _mop_decimal(value, label)
        if not _mop_decimal_is_finite(mop_ub_value) then
            _mop_fail(label + " must be a finite whole number")
        end
        if mop_ub_value % _mop_one is not _mop_zero then
            _mop_fail(label + " must be a whole number")
        end
        if mop_ub_value < _mop_zero then
            _mop_fail(label + " must not be negative")
        end
        set mop_ub_max to _mop_max_u32
        if count is 8 then
            set mop_ub_max to _mop_max_u64
        end
        if mop_ub_value > mop_ub_max then
            _mop_fail(label + " does not fit in " + to_text(count) + " bytes")
        end
        set mop_ub_out to []
        set mop_ub_index to 0
        while mop_ub_index < count
            set mop_ub_out to push(mop_ub_out, decimal.to_number(mop_ub_value % _mop_256))
            set mop_ub_value to math.floor(mop_ub_value / _mop_256)
            set mop_ub_index to mop_ub_index + 1
        end
        give back mop_ub_out
    end

    to _mop_granule_bytes(value)
        set mop_gb_value to _mop_decimal(value, "granule_position")
        if not _mop_decimal_is_finite(mop_gb_value) then
            _mop_fail("granule_position must be a finite whole number")
        end
        if mop_gb_value % _mop_one is not _mop_zero then
            _mop_fail("granule_position must be a whole number")
        end
        if mop_gb_value < _mop_min_s64 or mop_gb_value > _mop_max_u64 then
            _mop_fail("granule_position must be between -9223372036854775808 and 18446744073709551615")
        end
        if mop_gb_value < _mop_zero then
            set mop_gb_value to mop_gb_value + _mop_two_64
        end
        set mop_gb_out to []
        set mop_gb_index to 0
        while mop_gb_index < 8
            append("mop_gb_out", decimal.to_number(mop_gb_value % _mop_256))
            set mop_gb_value to math.floor(mop_gb_value / _mop_256)
            set mop_gb_index to mop_gb_index + 1
        end
        give back mop_gb_out
    end

    to _mop_zero_checksum(data)
        if not is_list(data) then
            _mop_fail("zero_checksum input must be a list of byte values")
        end
        set mop_zc_out to []
        set mop_zc_index to 0
        while mop_zc_index < length(data)
            if not _mop_is_byte(data[mop_zc_index]) then
                _mop_fail("zero_checksum input bytes must be whole numbers from 0 to 255")
            end
            if mop_zc_index >= OGG_CHECKSUM_OFFSET and mop_zc_index < OGG_CHECKSUM_OFFSET + 4 then
                append("mop_zc_out", 0)
            else
                append("mop_zc_out", math.floor(data[mop_zc_index]))
            end
            set mop_zc_index to mop_zc_index + 1
        end
        give back mop_zc_out
    end

    to _mop_nibble_table()
        // Build a fresh 16x16 nibble-XOR table. Nothing is cached at module
        // scope, so there is no mutable lookup state to poison.
        set mop_nt_table to []
        set mop_nt_left to 0
        while mop_nt_left < 16
            set mop_nt_right to 0
            while mop_nt_right < 16
                set mop_nt_value to 0
                set mop_nt_place to 1
                set mop_nt_a to mop_nt_left
                set mop_nt_b to mop_nt_right
                set mop_nt_bit to 0
                while mop_nt_bit < 4
                    if mop_nt_a % 2 is not mop_nt_b % 2 then
                        set mop_nt_value to mop_nt_value + mop_nt_place
                    end
                    set mop_nt_a to math.floor(mop_nt_a / 2)
                    set mop_nt_b to math.floor(mop_nt_b / 2)
                    set mop_nt_place to mop_nt_place * 2
                    set mop_nt_bit to mop_nt_bit + 1
                end
                append("mop_nt_table", mop_nt_value)
                set mop_nt_right to mop_nt_right + 1
            end
            set mop_nt_left to mop_nt_left + 1
        end
        give back mop_nt_table
    end

    to _mop_xor8_nib(nibble, left, right)
        set mop_xn_low to nibble[(left % 16) * 16 + (right % 16)]
        set mop_xn_high to nibble[math.floor(left / 16) * 16 + math.floor(right / 16)]
        give back mop_xn_low + mop_xn_high * 16
    end

    to _mop_xor8_with_table(nibble, left, right)
        if not is_list(nibble) or length(nibble) < 256 then
            _mop_fail("nibble table must contain 256 entries")
        end
        if not _mop_is_byte(left) or not _mop_is_byte(right) then
            _mop_fail("xor operands must be whole numbers from 0 to 255")
        end
        set mop_xw_l to math.floor(left)
        set mop_xw_r to math.floor(right)
        give back _mop_xor8_nib(nibble, mop_xw_l, mop_xw_r)
    end

    to _mop_xor8(left, right)
        // Direct bitwise XOR avoids any lookup-table dependency.
        if not _mop_is_byte(left) or not _mop_is_byte(right) then
            _mop_fail("xor operands must be whole numbers from 0 to 255")
        end
        set mop_x8_a to math.floor(left)
        set mop_x8_b to math.floor(right)
        set mop_x8_result to 0
        set mop_x8_place to 1
        set mop_x8_bit to 0
        while mop_x8_bit < 8
            if mop_x8_a % 2 is not mop_x8_b % 2 then
                set mop_x8_result to mop_x8_result + mop_x8_place
            end
            set mop_x8_a to math.floor(mop_x8_a / 2)
            set mop_x8_b to math.floor(mop_x8_b / 2)
            set mop_x8_place to mop_x8_place * 2
            set mop_x8_bit to mop_x8_bit + 1
        end
        give back mop_x8_result
    end

    to _mop_xor32(left, right)
        if not _mop_is_whole(left) or not _mop_is_whole(right) then
            _mop_fail("xor32 operands must be whole numbers")
        end
        if left < 0 or left > 4294967295 or right < 0 or right > 4294967295 then
            _mop_fail("xor32 operands must be 32-bit unsigned values")
        end
        set mop_x32_left to math.floor(left)
        set mop_x32_right to math.floor(right)
        set mop_x32_result to 0
        set mop_x32_place to 1
        set mop_x32_step to 0
        while mop_x32_step < 4
            set mop_x32_result to mop_x32_result + _mop_xor8(mop_x32_left % 256, mop_x32_right % 256) * mop_x32_place
            set mop_x32_left to math.floor(mop_x32_left / 256)
            set mop_x32_right to math.floor(mop_x32_right / 256)
            set mop_x32_place to mop_x32_place * 256
            set mop_x32_step to mop_x32_step + 1
        end
        give back mop_x32_result
    end

    to _mop_crc_table_from_nibble(nibble)
        if not is_list(nibble) or length(nibble) is not 256 then
            _mop_fail("nibble table must contain exactly 256 entries")
        end
        set mop_ct_check to 0
        while mop_ct_check < 256
            if not _mop_is_byte(nibble[mop_ct_check]) or nibble[mop_ct_check] > 15 then
                _mop_fail("nibble table entries must be whole numbers from 0 to 15")
            end
            set mop_ct_check to mop_ct_check + 1
        end
        set mop_ct_table to []
        set mop_ct_entry to 0
        while mop_ct_entry < 256
            set mop_ct_value to mop_ct_entry * OGG_U32_TOP
            set mop_ct_bit to 0
            while mop_ct_bit < 8
                if mop_ct_value >= 2147483648 then
                    set mop_ct_shifted to (mop_ct_value * 2) % OGG_U32_MOD
                    set mop_ct_b0 to _mop_xor8_nib(nibble, mop_ct_shifted % 256, OGG_CRC_POLY % 256)
                    set mop_ct_b1 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / 256) % 256, math.floor(OGG_CRC_POLY / 256) % 256)
                    set mop_ct_b2 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / 65536) % 256, math.floor(OGG_CRC_POLY / 65536) % 256)
                    set mop_ct_b3 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / OGG_U32_TOP) % 256, math.floor(OGG_CRC_POLY / OGG_U32_TOP) % 256)
                    set mop_ct_value to mop_ct_b0 + mop_ct_b1 * 256 + mop_ct_b2 * 65536 + mop_ct_b3 * OGG_U32_TOP
                else
                    set mop_ct_value to (mop_ct_value * 2) % OGG_U32_MOD
                end
                set mop_ct_bit to mop_ct_bit + 1
            end
            append("mop_ct_table", mop_ct_value)
            set mop_ct_entry to mop_ct_entry + 1
        end
        give back mop_ct_table
    end

    to _mop_crc_table_ref()
        // Rebuild deterministically on every call; no mutable module cache.
        give back _mop_crc_table_from_nibble(_mop_nibble_table())
    end

    to _mop_crc_table()
        // Return an independent freshly built table; no shared cache exists.
        give back _mop_copy_list(_mop_crc_table_ref())
    end

    to _mop_crc_tables()
        // Build the nibble table and byte-split CRC tables once per public
        // call, then thread the record through every page in that call.
        set mop_ctb_nibble to _mop_nibble_table()
        set mop_ctb_full to _mop_crc_table_from_nibble(mop_ctb_nibble)
        set mop_ctb_layers to [mop_ctb_full]
        set mop_ctb_prev to mop_ctb_full
        set mop_ctb_layer to 1
        while mop_ctb_layer < 4
            set mop_ctb_next to []
            for each mop_ctb_pval in mop_ctb_prev
                set mop_ctb_p0 to mop_ctb_pval % 256
                set mop_ctb_p1 to math.floor(mop_ctb_pval / 256) % 256
                set mop_ctb_p2 to math.floor(mop_ctb_pval / 65536) % 256
                set mop_ctb_ptop to math.floor(mop_ctb_pval / OGG_U32_TOP) % 256
                set mop_ctb_base to mop_ctb_full[mop_ctb_ptop]
                set mop_ctb_e0 to mop_ctb_base % 256
                set mop_ctb_e1 to math.floor(mop_ctb_base / 256) % 256
                set mop_ctb_e2 to math.floor(mop_ctb_base / 65536) % 256
                set mop_ctb_e3 to math.floor(mop_ctb_base / OGG_U32_TOP) % 256
                set mop_ctb_n1 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p0, mop_ctb_e1)
                set mop_ctb_n2 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p1, mop_ctb_e2)
                set mop_ctb_n3 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p2, mop_ctb_e3)
                append("mop_ctb_next", mop_ctb_e0 + mop_ctb_n1 * 256 + mop_ctb_n2 * 65536 + mop_ctb_n3 * OGG_U32_TOP)
            end
            append("mop_ctb_layers", mop_ctb_next)
            set mop_ctb_prev to mop_ctb_next
            set mop_ctb_layer to mop_ctb_layer + 1
        end
        set mop_ctb_l0 to []
        set mop_ctb_l1 to []
        set mop_ctb_l2 to []
        set mop_ctb_l3 to []
        set mop_ctb_m00 to []
        set mop_ctb_m01 to []
        set mop_ctb_m02 to []
        set mop_ctb_m03 to []
        set mop_ctb_m10 to []
        set mop_ctb_m11 to []
        set mop_ctb_m12 to []
        set mop_ctb_m13 to []
        set mop_ctb_m20 to []
        set mop_ctb_m21 to []
        set mop_ctb_m22 to []
        set mop_ctb_m23 to []
        set mop_ctb_m30 to []
        set mop_ctb_m31 to []
        set mop_ctb_m32 to []
        set mop_ctb_m33 to []
        set mop_ctb_x to 0
        while mop_ctb_x < 256
            set mop_ctb_e to mop_ctb_full[mop_ctb_x]
            append("mop_ctb_m00", mop_ctb_e % 256)
            append("mop_ctb_m01", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m02", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m03", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[1][mop_ctb_x]
            append("mop_ctb_m10", mop_ctb_e % 256)
            append("mop_ctb_m11", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m12", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m13", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[2][mop_ctb_x]
            append("mop_ctb_m20", mop_ctb_e % 256)
            append("mop_ctb_m21", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m22", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m23", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[3][mop_ctb_x]
            append("mop_ctb_m30", mop_ctb_e % 256)
            append("mop_ctb_m31", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m32", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m33", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_x to mop_ctb_x + 1
        end
        set mop_ctb_lo to []
        set mop_ctb_lo16 to []
        set mop_ctb_hi to []
        set mop_ctb_hi16 to []
        set mop_ctb_x to 0
        while mop_ctb_x < 256
            set mop_ctb_lob to mop_ctb_x % 16
            set mop_ctb_hib to math.floor(mop_ctb_x / 16)
            append("mop_ctb_lo", mop_ctb_lob)
            append("mop_ctb_lo16", mop_ctb_lob * 16)
            append("mop_ctb_hi", mop_ctb_hib)
            append("mop_ctb_hi16", mop_ctb_hib * 16)
            set mop_ctb_x to mop_ctb_x + 1
        end
        give back {
            nibble: mop_ctb_nibble,
            table: mop_ctb_full,
            t0: mop_ctb_m00,
            t1: mop_ctb_m01,
            t2: mop_ctb_m02,
            t3: mop_ctb_m03,
            m00: mop_ctb_m00,
            m01: mop_ctb_m01,
            m02: mop_ctb_m02,
            m03: mop_ctb_m03,
            m10: mop_ctb_m10,
            m11: mop_ctb_m11,
            m12: mop_ctb_m12,
            m13: mop_ctb_m13,
            m20: mop_ctb_m20,
            m21: mop_ctb_m21,
            m22: mop_ctb_m22,
            m23: mop_ctb_m23,
            m30: mop_ctb_m30,
            m31: mop_ctb_m31,
            m32: mop_ctb_m32,
            m33: mop_ctb_m33,
            lo: mop_ctb_lo,
            lo16: mop_ctb_lo16,
            hi: mop_ctb_hi,
            hi16: mop_ctb_hi16
        }
    end

    to _mop_crc_range(crc, data, start, stop, tables, zero_from, zero_to)
        set mop_cr_nibble to tables.nibble
        set mop_cr_lo to tables.lo
        set mop_cr_lo16 to tables.lo16
        set mop_cr_hi to tables.hi
        set mop_cr_hi16 to tables.hi16
        set mop_cr_t0 to tables.m00
        set mop_cr_t1 to tables.m01
        set mop_cr_t2 to tables.m02
        set mop_cr_t3 to tables.m03
        set mop_cr_b0 to crc % 256
        set mop_cr_b1 to math.floor(crc / 256) % 256
        set mop_cr_b2 to math.floor(crc / 65536) % 256
        set mop_cr_b3 to math.floor(crc / OGG_U32_TOP) % 256
        set mop_cr_pos to start
        // Slicing-by-4: process full four-byte blocks without carrying state
        // bytes through four separate scalar update steps.
        while stop - mop_cr_pos >= 4
            if mop_cr_pos + 4 > zero_from and mop_cr_pos < zero_to then
                set mop_cr_x0 to 0
                if mop_cr_pos < zero_from or mop_cr_pos >= zero_to then
                    set mop_cr_x0 to data[mop_cr_pos]
                end
                set mop_cr_x1 to 0
                if mop_cr_pos + 1 < zero_from or mop_cr_pos + 1 >= zero_to then
                    set mop_cr_x1 to data[mop_cr_pos + 1]
                end
                set mop_cr_x2 to 0
                if mop_cr_pos + 2 < zero_from or mop_cr_pos + 2 >= zero_to then
                    set mop_cr_x2 to data[mop_cr_pos + 2]
                end
                set mop_cr_x3 to 0
                if mop_cr_pos + 3 < zero_from or mop_cr_pos + 3 >= zero_to then
                    set mop_cr_x3 to data[mop_cr_pos + 3]
                end
            else
                set mop_cr_x0 to data[mop_cr_pos]
                set mop_cr_x1 to data[mop_cr_pos + 1]
                set mop_cr_x2 to data[mop_cr_pos + 2]
                set mop_cr_x3 to data[mop_cr_pos + 3]
            end
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b3] + mop_cr_lo[mop_cr_x0]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b3] + mop_cr_hi[mop_cr_x0]]
            set mop_cr_i0 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b2] + mop_cr_lo[mop_cr_x1]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b2] + mop_cr_hi[mop_cr_x1]]
            set mop_cr_i1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b1] + mop_cr_lo[mop_cr_x2]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b1] + mop_cr_hi[mop_cr_x2]]
            set mop_cr_i2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b0] + mop_cr_lo[mop_cr_x3]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b0] + mop_cr_hi[mop_cr_x3]]
            set mop_cr_i3 to mop_cr_low + mop_cr_high * 16
            // T3[i0] ^ T2[i1] ^ T1[i2] ^ T0[i3] split per output byte.
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m30[mop_cr_i0]] + mop_cr_lo[tables.m20[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m30[mop_cr_i0]] + mop_cr_hi[tables.m20[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m10[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m10[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m00[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m00[mop_cr_i3]]]
            set mop_cr_b0 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m31[mop_cr_i0]] + mop_cr_lo[tables.m21[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m31[mop_cr_i0]] + mop_cr_hi[tables.m21[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m11[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m11[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m01[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m01[mop_cr_i3]]]
            set mop_cr_b1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m32[mop_cr_i0]] + mop_cr_lo[tables.m22[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m32[mop_cr_i0]] + mop_cr_hi[tables.m22[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m12[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m12[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m02[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m02[mop_cr_i3]]]
            set mop_cr_b2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m33[mop_cr_i0]] + mop_cr_lo[tables.m23[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m33[mop_cr_i0]] + mop_cr_hi[tables.m23[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m13[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m13[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m03[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m03[mop_cr_i3]]]
            set mop_cr_b3 to mop_cr_low + mop_cr_high * 16
            set mop_cr_pos to mop_cr_pos + 4
        end
        while mop_cr_pos < stop
            set mop_cr_byte to data[mop_cr_pos]
            if mop_cr_pos >= zero_from and mop_cr_pos < zero_to then
                set mop_cr_byte to 0
            end
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b3] + mop_cr_lo[mop_cr_byte]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b3] + mop_cr_hi[mop_cr_byte]]
            set mop_cr_idx to mop_cr_low + mop_cr_high * 16
            set mop_cr_t0v to mop_cr_t0[mop_cr_idx]
            set mop_cr_t1v to mop_cr_t1[mop_cr_idx]
            set mop_cr_t2v to mop_cr_t2[mop_cr_idx]
            set mop_cr_t3v to mop_cr_t3[mop_cr_idx]
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b0] + mop_cr_lo[mop_cr_t1v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b0] + mop_cr_hi[mop_cr_t1v]]
            set mop_cr_nb1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b1] + mop_cr_lo[mop_cr_t2v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b1] + mop_cr_hi[mop_cr_t2v]]
            set mop_cr_nb2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b2] + mop_cr_lo[mop_cr_t3v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b2] + mop_cr_hi[mop_cr_t3v]]
            set mop_cr_nb3 to mop_cr_low + mop_cr_high * 16
            set mop_cr_b0 to mop_cr_t0v
            set mop_cr_b1 to mop_cr_nb1
            set mop_cr_b2 to mop_cr_nb2
            set mop_cr_b3 to mop_cr_nb3
            set mop_cr_pos to mop_cr_pos + 1
        end
        give back mop_cr_b0 + mop_cr_b1 * 256 + mop_cr_b2 * 65536 + mop_cr_b3 * OGG_U32_TOP
    end

    to _mop_crc_update(crc, data, tables)
        if not _mop_is_whole(crc) or crc < 0 or crc > 4294967295 then
            _mop_fail("crc must be a 32-bit unsigned whole number")
        end
        set mop_cu_conv to _mop_bytes(data, "CRC input")
        set mop_cu_tables to tables
        if mop_cu_tables is nothing then
            set mop_cu_tables to _mop_crc_tables()
        end
        if not is_record(mop_cu_tables) then
            _mop_fail("CRC tables must be a record produced by the codec")
        end
        give back _mop_crc_range(math.floor(crc), mop_cu_conv, 0, length(mop_cu_conv), mop_cu_tables, -1, -1)
    end

    to _mop_is_complete_page_structure(data, trusted)
        set mop_ic_data to data
        if trusted is not yes then
            if not is_list(mop_ic_data) then
                _mop_fail("page structure input must be a list of byte values")
            end
            set mop_ic_conv to _mop_try_bytes(mop_ic_data)
            if mop_ic_conv.ok is no then
                _mop_fail(mop_ic_conv.error)
            end
            set mop_ic_data to mop_ic_conv.data
        end
        if length(mop_ic_data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        if not _mop_capture_matches(mop_ic_data) then
            give back no
        end
        if mop_ic_data[4] is not 0 then
            give back no
        end
        if mop_ic_data[5] >= 8 then
            give back no
        end
        set mop_ic_segment_count to mop_ic_data[26]
        set mop_ic_table_end to OGG_MIN_HEADER_SIZE + mop_ic_segment_count
        if length(mop_ic_data) < mop_ic_table_end then
            give back no
        end
        set mop_ic_body_length to 0
        set mop_ic_index to OGG_MIN_HEADER_SIZE
        while mop_ic_index < mop_ic_table_end
            if not _mop_is_byte(mop_ic_data[mop_ic_index]) then
                give back no
            end
            set mop_ic_body_length to mop_ic_body_length + mop_ic_data[mop_ic_index]
            set mop_ic_index to mop_ic_index + 1
        end
        if length(mop_ic_data) is not mop_ic_table_end + mop_ic_body_length then
            give back no
        end
        give back yes
    end

    to compute_crc32(value, zero_checksum_field)
        set mop_cc_conv to _mop_try_crc_bytes(value)
        if mop_cc_conv.ok is no then
            _mop_fail(mop_cc_conv.error)
        end
        set mop_cc_data to mop_cc_conv.data
        set mop_cc_zero to no
        if zero_checksum_field is yes then
            set mop_cc_zero to yes
        else if zero_checksum_field is no then
            set mop_cc_zero to no
        else if zero_checksum_field is nothing then
            if _mop_is_complete_page_structure(mop_cc_data, yes) then
                set mop_cc_zero to yes
            end
        else
            _mop_fail("zero_checksum must be yes or no")
        end
        set mop_cc_tables to _mop_crc_tables()
        if mop_cc_zero is yes then
            give back _mop_crc_range(0, mop_cc_data, 0, length(mop_cc_data), mop_cc_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        end
        give back _mop_crc_range(0, mop_cc_data, 0, length(mop_cc_data), mop_cc_tables, -1, -1)
    end

    to _mop_validate_crc_data(mop_vc_data, mop_vc_tables, mop_vc_trusted)
        set mop_vc_bytes_data to mop_vc_data
        if mop_vc_trusted is not yes then
            if not is_list(mop_vc_bytes_data) then
                _mop_fail("CRC input must be a list of byte values")
            end
            set mop_vc_conv to _mop_try_bytes(mop_vc_bytes_data)
            if mop_vc_conv.ok is no then
                _mop_fail(mop_vc_conv.error)
            end
            set mop_vc_bytes_data to mop_vc_conv.data
        end
        set mop_vc_tbl to mop_vc_tables
        if mop_vc_tbl is nothing then
            set mop_vc_tbl to _mop_crc_tables()
        end
        if length(mop_vc_bytes_data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        set mop_vc_offset to 0
        while mop_vc_offset < length(mop_vc_bytes_data)
            if length(mop_vc_bytes_data) - mop_vc_offset < OGG_MIN_HEADER_SIZE then
                give back no
            end
            if not _mop_capture_matches_at(mop_vc_bytes_data, mop_vc_offset, yes) then
                give back no
            end
            if mop_vc_bytes_data[mop_vc_offset + 4] is not 0 then
                give back no
            end
            if mop_vc_bytes_data[mop_vc_offset + 5] >= 8 then
                give back no
            end
            set mop_vc_segment_count to mop_vc_bytes_data[mop_vc_offset + 26]
            set mop_vc_table_end to mop_vc_offset + OGG_MIN_HEADER_SIZE + mop_vc_segment_count
            if length(mop_vc_bytes_data) < mop_vc_table_end then
                give back no
            end
            set mop_vc_body_length to 0
            set mop_vc_index to mop_vc_offset + OGG_MIN_HEADER_SIZE
            while mop_vc_index < mop_vc_table_end
                if mop_vc_trusted is not yes and not _mop_is_byte(mop_vc_bytes_data[mop_vc_index]) then
                    give back no
                end
                set mop_vc_body_length to mop_vc_body_length + mop_vc_bytes_data[mop_vc_index]
                set mop_vc_index to mop_vc_index + 1
            end
            set mop_vc_total to mop_vc_table_end + mop_vc_body_length
            if length(mop_vc_bytes_data) < mop_vc_total then
                give back no
            end
            set mop_vc_stored to _mop_u32le(mop_vc_bytes_data, mop_vc_offset + OGG_CHECKSUM_OFFSET, yes)
            set mop_vc_computed to _mop_crc_range(0, mop_vc_bytes_data, mop_vc_offset, mop_vc_total, mop_vc_tbl, mop_vc_offset + OGG_CHECKSUM_OFFSET, mop_vc_offset + OGG_CHECKSUM_OFFSET + 4)
            if mop_vc_stored is not mop_vc_computed then
                give back no
            end
            set mop_vc_offset to mop_vc_total
        end
        give back yes
    end

    to _mop_validate_single_page_data(data, tables)
        if length(data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        if not _mop_capture_matches(data) then
            give back no
        end
        if data[4] is not 0 or data[5] >= 8 then
            give back no
        end
        set mop_vs_count to data[26]
        set mop_vs_table_end to OGG_MIN_HEADER_SIZE + mop_vs_count
        if length(data) < mop_vs_table_end then
            give back no
        end
        set mop_vs_body_length to 0
        set mop_vs_index to OGG_MIN_HEADER_SIZE
        while mop_vs_index < mop_vs_table_end
            if not _mop_is_byte(data[mop_vs_index]) then
                give back no
            end
            set mop_vs_body_length to mop_vs_body_length + data[mop_vs_index]
            set mop_vs_index to mop_vs_index + 1
        end
        if length(data) is not mop_vs_table_end + mop_vs_body_length then
            give back no
        end
        set mop_vs_stored to _mop_u32le(data, OGG_CHECKSUM_OFFSET, yes)
        set mop_vs_computed to _mop_crc_range(0, data, 0, length(data), tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        if mop_vs_stored is mop_vs_computed then
            give back yes
        end
        give back no
    end

    to validate_crc(value, single_page)
        set mop_vc_single to no
        if single_page is yes then
            set mop_vc_single to yes
        else if single_page is no or single_page is nothing then
            set mop_vc_single to no
        else
            _mop_fail("single_page must be yes or no")
        end
        set mop_vc_conv to _mop_try_crc_bytes(value)
        if mop_vc_conv.ok is no then
            if mop_vc_conv.error_code is "bad_type" then
                _mop_fail(mop_vc_conv.error)
            end
            give back no
        end
        set mop_vc_tables to _mop_crc_tables()
        if mop_vc_single is yes then
            give back _mop_validate_single_page_data(mop_vc_conv.data, mop_vc_tables)
        end
        give back _mop_validate_crc_data(mop_vc_conv.data, mop_vc_tables, yes)
    end

    to validate_single_page(value)
        give back validate_crc(value, yes)
    end

    to validate_crc_chunks(chunks, single_page)
        if not is_list(chunks) then
            _mop_fail("chunks must be a list of page byte buffers")
        end
        set mop_vcc_single to no
        if single_page is yes then
            set mop_vcc_single to yes
        else if single_page is no or single_page is nothing then
            set mop_vcc_single to no
        else
            _mop_fail("single_page must be yes or no")
        end
        if length(chunks) is 0 then
            give back no
        end
        if length(chunks) > OGG_MAX_CRC_CHUNKS then
            give back no
        end
        set mop_vcc_total to 0
        for each mop_vcc_chunk in chunks
            if is_list(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
                set mop_vcc_total to mop_vcc_total + length(mop_vcc_chunk)
            else if is_text(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
                set mop_vcc_text_bytes to bytes.from_text(mop_vcc_chunk)
                if length(mop_vcc_text_bytes) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
                set mop_vcc_total to mop_vcc_total + length(mop_vcc_text_bytes)
            else
                _mop_fail("Ogg page must be text or a list of byte values")
            end
        end
        set mop_vcc_tables to _mop_crc_tables()
        set mop_vcc_total to 0
        for each mop_vcc_chunk in chunks
            if is_list(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
            else if is_text(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
            end
            set mop_vcc_conv to _mop_try_crc_bytes(mop_vcc_chunk)
            if mop_vcc_conv.ok is no then
                if mop_vcc_conv.error_code is "bad_type" then
                    _mop_fail(mop_vcc_conv.error)
                end
                give back no
            end
            set mop_vcc_total to mop_vcc_total + length(mop_vcc_conv.data)
            if mop_vcc_total > OGG_MAX_CRC_STREAM_BYTES then
                give back no
            end
            if mop_vcc_single is yes then
                if _mop_validate_single_page_data(mop_vcc_conv.data, mop_vcc_tables) is not yes then
                    give back no
                end
            else
                if _mop_validate_crc_data(mop_vcc_conv.data, mop_vcc_tables, yes) is not yes then
                    give back no
                end
            end
        end
        give back yes
    end

    to _mop_lacing_analyze(segments)
        if not is_list(segments) then
            _mop_fail("segment table must be a list of lacing byte values")
        end
        if length(segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
        end
        set mop_ls_segments to []
        set mop_ls_copy_index to 0
        while mop_ls_copy_index < length(segments)
            if not _mop_is_byte(segments[mop_ls_copy_index]) then
                _mop_fail("lacing value at index " + to_text(mop_ls_copy_index) + " must be a whole number from 0 to 255")
            end
            append("mop_ls_segments", math.floor(segments[mop_ls_copy_index]))
            set mop_ls_copy_index to mop_ls_copy_index + 1
        end
        set mop_ls_body_length to 0
        set mop_ls_cont_indices to []
        set mop_ls_packet_count to 0
        set mop_ls_index to 0
        while mop_ls_index < length(mop_ls_segments)
            set mop_ls_byte to mop_ls_segments[mop_ls_index]
            set mop_ls_body_length to mop_ls_body_length + mop_ls_byte
            if mop_ls_byte is 255 then
                append("mop_ls_cont_indices", mop_ls_index)
            else
                set mop_ls_packet_count to mop_ls_packet_count + 1
            end
            set mop_ls_index to mop_ls_index + 1
        end
        // An empty lacing table contains no packet at all: nothing is
        // completed (packet_count stays 0) and no packet is left open, so
        // ends_packet is no rather than the "yes" used for a closed table.
        set mop_ls_ends_packet to no
        set mop_ls_last to nothing
        if length(mop_ls_segments) > 0 then
            set mop_ls_last to mop_ls_segments[length(mop_ls_segments) - 1]
            if mop_ls_last is not 255 then
                set mop_ls_ends_packet to yes
            end
        end
        set mop_ls_segments_out to []
        set mop_ls_lacing_out to []
        set mop_ls_out_index to 0
        while mop_ls_out_index < length(mop_ls_segments)
            append("mop_ls_segments_out", mop_ls_segments[mop_ls_out_index])
            append("mop_ls_lacing_out", mop_ls_segments[mop_ls_out_index])
            set mop_ls_out_index to mop_ls_out_index + 1
        end
        set mop_ls_has_continuation to no
        if length(mop_ls_cont_indices) > 0 then
            set mop_ls_has_continuation to yes
        end
        give back {
            ok: yes,
            count: length(mop_ls_segments),
            segment_count: length(mop_ls_segments),
            segments: mop_ls_segments_out,
            lacing: mop_ls_lacing_out,
            body_length: mop_ls_body_length,
            body_size: mop_ls_body_length,
            has_continuation: mop_ls_has_continuation,
            lacing_has_255: mop_ls_has_continuation,
            // Raw lacing tables have no page header: 255 lacing values are
            // reported through has_continuation/lacing_has_255, never as the
            // header continuation flag.
            continued: no,
            header_continued: no,
            cont_count: length(mop_ls_cont_indices),
            continued_segments: mop_ls_cont_indices,
            packet_count: mop_ls_packet_count,
            packets: mop_ls_packet_count,
            ends_packet: mop_ls_ends_packet,
            last: mop_ls_last
        }
    end

    to _mop_flag(header_type, place)
        if not _mop_is_whole(header_type) or header_type < 0 or header_type > 255 then
            _mop_fail("header_type must be a whole number from 0 to 255")
        end
        if not _mop_is_whole(place) or place < 1 then
            _mop_fail("flag mask must be a positive whole number")
        end
        if math.floor(math.floor(header_type) / place) % 2 is 1 then
            give back yes
        end
        give back no
    end

    to _mop_lacing_from_page(data, trusted)
        set mop_lfp_data to data
        if trusted is not yes then
            if is_text(mop_lfp_data) then
                set mop_lfp_data to _mop_bytes(mop_lfp_data, "page")
            else if is_list(mop_lfp_data) then
                set mop_lfp_conv to _mop_try_bytes(mop_lfp_data)
                if mop_lfp_conv.ok is no then
                    _mop_fail(mop_lfp_conv.error)
                end
                set mop_lfp_data to mop_lfp_conv.data
            else
                _mop_fail("page must be text or a list of byte values")
            end
        end
        if length(mop_lfp_data) < OGG_MIN_HEADER_SIZE then
            give back nothing
        end
        if not _mop_capture_matches_at(mop_lfp_data, 0, yes) then
            give back nothing
        end
        if mop_lfp_data[4] is not 0 then
            give back nothing
        end
        if mop_lfp_data[5] >= 8 then
            give back nothing
        end
        set mop_lfp_count to mop_lfp_data[26]
        set mop_lfp_table_end to OGG_MIN_HEADER_SIZE + mop_lfp_count
        if length(mop_lfp_data) < mop_lfp_table_end then
            give back nothing
        end
        set mop_lfp_segments to _mop_slice(mop_lfp_data, OGG_MIN_HEADER_SIZE, mop_lfp_table_end)
        set mop_lfp_info to _mop_lacing_analyze(mop_lfp_segments)
        set mop_lfp_page_size to mop_lfp_table_end + mop_lfp_info.body_length
        if length(mop_lfp_data) is not mop_lfp_page_size then
            give back nothing
        end
        set mop_lfp_tables to _mop_crc_tables()
        set mop_lfp_stored to _mop_u32le(mop_lfp_data, OGG_CHECKSUM_OFFSET, yes)
        set mop_lfp_computed to _mop_crc_range(0, mop_lfp_data, 0, mop_lfp_page_size, mop_lfp_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        if mop_lfp_stored is not mop_lfp_computed then
            give back nothing
        end
        set mop_lfp_info.from_page to yes
        set mop_lfp_info.version to mop_lfp_data[4]
        set mop_lfp_info.header_type to mop_lfp_data[5]
        set mop_lfp_info.header_flags to mop_lfp_data[5]
        set mop_lfp_info.flags to mop_lfp_data[5]
        set mop_lfp_continued to _mop_flag(mop_lfp_data[5], 1)
        set mop_lfp_bos to _mop_flag(mop_lfp_data[5], 2)
        set mop_lfp_eos to _mop_flag(mop_lfp_data[5], 4)
        set mop_lfp_info.continued to mop_lfp_continued
        set mop_lfp_info.continued_packet to mop_lfp_continued
        set mop_lfp_info.header_continued to mop_lfp_continued
        set mop_lfp_info.lacing_has_255 to mop_lfp_info.has_continuation
        set mop_lfp_info.bos to mop_lfp_bos
        set mop_lfp_info.beginning_of_stream to mop_lfp_bos
        set mop_lfp_info.eos to mop_lfp_eos
        set mop_lfp_info.end_of_stream to mop_lfp_eos
        set mop_lfp_info.serial to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.serial_number to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.stream_serial to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.stream_serial_number to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.sequence to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.sequence_number to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.page_sequence to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.granule_position to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granule to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granulepos to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granule_position_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        set mop_lfp_info.granule_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        set mop_lfp_info.granulepos_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        give back mop_lfp_info
    end

    to is_ogg_page(value)
        if is_text(value) then
            if not _mop_text_within_byte_cap(value, OGG_MAX_INPUT_BYTES) then
                give back no
            end
            if length(value) < 4 then
                give back no
            end
            if text.slice(value, 0, 4) is not OGG_CAPTURE_TEXT then
                give back no
            end
        else if is_list(value) then
            if length(value) < 4 or length(value) > OGG_MAX_INPUT_BYTES then
                give back no
            end
            set mop_iop_index to 0
            while mop_iop_index < 4
                if not _mop_is_byte(value[mop_iop_index]) then
                    give back no
                end
                set mop_iop_index to mop_iop_index + 1
            end
            if value[0] is not 79 then
                give back no
            end
            if value[1] is not 103 then
                give back no
            end
            if value[2] is not 103 then
                give back no
            end
            if value[3] is not 83 then
                give back no
            end
        else
            give back no
        end
        // The capture prefix alone is not enough: require one complete,
        // structurally valid, CRC-valid Ogg page with no trailing bytes.
        set mop_iop_conv to _mop_try_bytes(value)
        if mop_iop_conv.ok is no then
            give back no
        end
        if _mop_lacing_from_page(mop_iop_conv.data, yes) is nothing then
            give back no
        end
        give back yes
    end

    to lacing_segments(value, from_page)
        set mop_ls_mode to nothing
        if from_page is yes then
            set mop_ls_mode to yes
        else if from_page is no then
            set mop_ls_mode to no
        else if from_page is not nothing then
            _mop_fail("from_page must be yes or no")
        end
        if is_list(value) then
            if length(value) > OGG_MAX_INPUT_BYTES then
                _mop_fail("segment table or page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            if length(value) > OGG_MAX_SEGMENTS then
                if mop_ls_mode is no then
                    _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
                end
                if mop_ls_mode is nothing and not _mop_capture_matches(value) then
                    _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
                end
            end
        else if is_text(value) then
            if length(value) > OGG_MAX_INPUT_BYTES then
                _mop_fail("segment table or page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            if length(value) > OGG_MAX_SEGMENTS and mop_ls_mode is no then
                _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
            end
        end
        set mop_ls_data to _mop_bytes(value, "segment table or page")
        if mop_ls_mode is no then
            give back _mop_lacing_analyze(mop_ls_data)
        end
        set mop_ls_page_info to _mop_lacing_from_page(mop_ls_data, yes)
        if mop_ls_page_info is not nothing then
            give back mop_ls_page_info
        end
        if mop_ls_mode is yes then
            _mop_fail("input is not a complete valid Ogg page")
        end
        if _mop_capture_matches(mop_ls_data) and length(mop_ls_data) >= OGG_MIN_HEADER_SIZE then
            _mop_fail("OggS-prefixed input must be exactly one complete valid Ogg page; pass from_page: no to analyse it as a raw lacing table")
        end
        give back _mop_lacing_analyze(mop_ls_data)
    end

    to page_lacing(value)
        give back lacing_segments(value, yes)
    end

    to _mop_parse_error(code, message, version, header_type, segment_count, segments, body_length, expected_size, actual_size)
        set mop_pe_result to _mop_error(code, message)
        set mop_pe_result.version to version
        set mop_pe_result.header_type to header_type
        set mop_pe_result.segment_count to segment_count
        if is_list(segments) then
            set mop_pe_result.segments to _mop_copy_list(segments)
        else
            set mop_pe_result.segments to segments
        end
        set mop_pe_result.body_length to body_length
        set mop_pe_result.expected_size to expected_size
        set mop_pe_result.actual_size to actual_size
        give back mop_pe_result
    end

    to _mop_verify_wanted(value)
        if value is no then
            give back no
        end
        if value is yes or value is nothing then
            give back yes
        end
        give back nothing
    end

    to _mop_parse_at(data, start, wants, tables)
        if not is_list(data) then
            _mop_fail("parse input must be a list of byte values")
        end
        if not _mop_is_whole(start) or start < 0 or start > length(data) then
            _mop_fail("parse offset must be a non-negative whole number within the input")
        end
        set mop_ph_start to math.floor(start)
        if wants is not yes and wants is not no then
            _mop_fail("verify_crc must be yes or no")
        end
        set mop_ph_available to length(data) - mop_ph_start
        if mop_ph_available < 4 then
            give back _mop_parse_error("truncated_header", "Ogg page capture pattern requires four bytes", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if not _mop_capture_matches_at(data, mop_ph_start) then
            give back _mop_parse_error("bad_capture", "invalid Ogg capture pattern; expected OggS", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if mop_ph_available < OGG_MIN_HEADER_SIZE then
            give back _mop_parse_error("truncated_header", "Ogg page header requires at least 27 bytes", nothing, nothing, nothing, nothing, nothing, OGG_MIN_HEADER_SIZE, mop_ph_available)
        end
        set mop_ph_version to data[mop_ph_start + 4]
        if mop_ph_version is not 0 then
            give back _mop_parse_error("bad_version", "unsupported Ogg stream structure version " + to_text(mop_ph_version), mop_ph_version, nothing, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_header_type to data[mop_ph_start + 5]
        if mop_ph_header_type >= 8 then
            give back _mop_parse_error("bad_header_type", "Ogg header type uses reserved flag bits: " + to_text(mop_ph_header_type), mop_ph_version, mop_ph_header_type, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_segment_count to data[mop_ph_start + 26]
        set mop_ph_header_size to OGG_MIN_HEADER_SIZE + mop_ph_segment_count
        if mop_ph_available < mop_ph_header_size then
            give back _mop_parse_error("truncated_segment_table", "Ogg segment table declares " + to_text(mop_ph_segment_count) + " values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, nothing, nothing, mop_ph_header_size, mop_ph_available)
        end
        set mop_ph_segments to _mop_slice(data, mop_ph_start + OGG_MIN_HEADER_SIZE, mop_ph_start + mop_ph_header_size)
        set mop_ph_lacing to _mop_lacing_analyze(mop_ph_segments)
        set mop_ph_body_length to mop_ph_lacing.body_length
        set mop_ph_page_size to mop_ph_header_size + mop_ph_body_length
        if mop_ph_available < mop_ph_page_size then
            give back _mop_parse_error("truncated_body", "Ogg page declares " + to_text(mop_ph_body_length) + " body bytes from its lacing values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, mop_ph_segments, mop_ph_body_length, mop_ph_page_size, mop_ph_available)
        end
        set mop_ph_page_end to mop_ph_start + mop_ph_page_size
        set mop_ph_granule_unsigned to _mop_u64le(data, mop_ph_start + 6, yes)
        set mop_ph_granule to _mop_u64_signed(mop_ph_granule_unsigned)
        set mop_ph_serial to _mop_u32le(data, mop_ph_start + 14, yes)
        set mop_ph_sequence to _mop_u32le(data, mop_ph_start + 18, yes)
        set mop_ph_stored to _mop_u32le(data, mop_ph_start + OGG_CHECKSUM_OFFSET, yes)
        set mop_ph_computed to 0
        set mop_ph_crc_ok to no
        if wants is yes then
            set mop_ph_tables to tables
            if mop_ph_tables is nothing then
                set mop_ph_tables to _mop_crc_tables()
            end
            set mop_ph_computed to _mop_crc_range(0, data, mop_ph_start, mop_ph_page_end, mop_ph_tables, mop_ph_start + OGG_CHECKSUM_OFFSET, mop_ph_start + OGG_CHECKSUM_OFFSET + 4)
            if mop_ph_stored is mop_ph_computed then
                set mop_ph_crc_ok to yes
            end
        end
        set mop_ph_body to _mop_slice(data, mop_ph_start + mop_ph_header_size, mop_ph_page_end)
        set mop_ph_continued to _mop_flag(mop_ph_header_type, 1)
        set mop_ph_bos to _mop_flag(mop_ph_header_type, 2)
        set mop_ph_eos to _mop_flag(mop_ph_header_type, 4)
        set mop_ph_segments_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_lacing_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_segment_table_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_body_view to _mop_copy_list(mop_ph_body)
        set mop_ph_data_view to _mop_copy_list(mop_ph_body)
        set mop_ph_payload_view to _mop_copy_list(mop_ph_body)
        set mop_ph_magic_view to [79, 103, 103, 83]
        set mop_ph_result to {
            ok: yes,
            valid: yes,
            error_code: "",
            code: "",
            error: "",
            reason: "",
            message: "",
            capture: OGG_CAPTURE_TEXT,
            magic: mop_ph_magic_view,
            capture_pattern: OGG_CAPTURE_TEXT,
            version: mop_ph_version,
            stream_structure_version: mop_ph_version,
            header_type: mop_ph_header_type,
            header_flags: mop_ph_header_type,
            flags: mop_ph_header_type,
            continued: mop_ph_continued,
            continued_packet: mop_ph_continued,
            header_continued: mop_ph_continued,
            lacing_has_255: mop_ph_lacing.has_continuation,
            bos: mop_ph_bos,
            beginning_of_stream: mop_ph_bos,
            eos: mop_ph_eos,
            end_of_stream: mop_ph_eos,
            granule_position: mop_ph_granule,
            granule: mop_ph_granule,
            granulepos: mop_ph_granule,
            granule_position_unsigned: mop_ph_granule_unsigned,
            granule_unsigned: mop_ph_granule_unsigned,
            granulepos_unsigned: mop_ph_granule_unsigned,
            serial: mop_ph_serial,
            serial_number: mop_ph_serial,
            stream_serial: mop_ph_serial,
            stream_serial_number: mop_ph_serial,
            sequence: mop_ph_sequence,
            sequence_number: mop_ph_sequence,
            page_sequence: mop_ph_sequence,
            page_sequence_number: mop_ph_sequence,
            checksum: mop_ph_stored,
            crc: mop_ph_stored,
            stored_crc: mop_ph_stored,
            computed_crc: mop_ph_computed,
            crc_computed: mop_ph_computed,
            crc_ok: mop_ph_crc_ok,
            crc_verified: wants,
            segment_count: mop_ph_segment_count,
            page_segments: mop_ph_segment_count,
            segments: mop_ph_segments_view,
            lacing: mop_ph_lacing_view,
            segment_table: mop_ph_segment_table_view,
            body_length: mop_ph_body_length,
            body_size: mop_ph_body_length,
            body: mop_ph_body_view,
            data: mop_ph_data_view,
            payload: mop_ph_payload_view,
            header_size: mop_ph_header_size,
            body_offset: mop_ph_start + mop_ph_header_size,
            offset: mop_ph_start,
            start: mop_ph_start,
            next: mop_ph_page_end,
            end_offset: mop_ph_page_end,
            page_size: mop_ph_page_size,
            total_size: mop_ph_page_size,
            remaining_size: length(data) - mop_ph_page_end,
            has_continuation: mop_ph_lacing.has_continuation,
            continuation_count: mop_ph_lacing.cont_count,
            continued_segments: mop_ph_lacing.continued_segments,
            packet_count: mop_ph_lacing.packet_count,
            ends_packet: mop_ph_lacing.ends_packet
        }
        if wants is yes and mop_ph_crc_ok is no then
            set mop_ph_result.ok to no
            set mop_ph_result.valid to no
            set mop_ph_result.error_code to "bad_checksum"
            set mop_ph_result.code to "bad_checksum"
            set mop_ph_result.error to "Ogg page CRC mismatch: stored " + to_text(mop_ph_stored) + " but computed " + to_text(mop_ph_computed)
            set mop_ph_result.reason to mop_ph_result.error
            set mop_ph_result.message to mop_ph_result.error
        end
        give back mop_ph_result
    end

    to parse_page_header(value, verify_crc)
        set mop_ph_wants to _mop_verify_wanted(verify_crc)
        if mop_ph_wants is nothing then
            give back _mop_error("bad_verify", "verify_crc must be yes or no")
        end
        set mop_ph_conv to _mop_try_bytes(value)
        if mop_ph_conv.ok is no then
            give back _mop_error(mop_ph_conv.error_code, mop_ph_conv.error)
        end
        set mop_ph_header to _mop_parse_at(mop_ph_conv.data, 0, mop_ph_wants)
        if mop_ph_header.ok is yes and mop_ph_header.next is not length(mop_ph_conv.data) then
            set mop_ph_trailing to _mop_parse_error("trailing_data", "Ogg page has trailing bytes; use parse_page with an offset to walk concatenated pages", mop_ph_header.version, mop_ph_header.header_type, mop_ph_header.segment_count, mop_ph_header.segments, mop_ph_header.body_length, mop_ph_header.page_size, length(mop_ph_conv.data))
            give back mop_ph_trailing
        end
        give back mop_ph_header
    end

    to parse_page(value, offset, verify_crc)
        set mop_pp_conv to _mop_try_bytes(value)
        if mop_pp_conv.ok is no then
            give back _mop_error(mop_pp_conv.error_code, mop_pp_conv.error)
        end
        set mop_pp_start to 0
        set mop_pp_data to mop_pp_conv.data
        if offset is not nothing then
            if is_number(offset) then
                if not _mop_is_whole(offset) then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if offset < 0 then
                    give back _mop_error("bad_offset", "offset must not be negative")
                end
                if offset > length(mop_pp_data) then
                    give back _mop_error("truncated_header", "offset is beyond the end of the input")
                end
                set mop_pp_start to math.floor(offset)
            else
                set mop_pp_offset_ok to yes
                set mop_pp_offset_value to _mop_zero
                try
                    set mop_pp_offset_value to _mop_decimal(offset, "offset")
                catch mop_pp_problem
                    set mop_pp_offset_ok to no
                end
                if mop_pp_offset_ok is no then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if mop_pp_offset_value % _mop_one is not _mop_zero then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if mop_pp_offset_value < _mop_zero then
                    give back _mop_error("bad_offset", "offset must not be negative")
                end
                if mop_pp_offset_value > decimal.from_number(length(mop_pp_data)) then
                    give back _mop_error("truncated_header", "offset is beyond the end of the input")
                end
                set mop_pp_start to decimal.to_number(mop_pp_offset_value)
            end
        end
        set mop_pp_wants to _mop_verify_wanted(verify_crc)
        if mop_pp_wants is nothing then
            give back _mop_error("bad_verify", "verify_crc must be yes or no")
        end
        give back _mop_parse_at(mop_pp_data, mop_pp_start, mop_pp_wants)
    end

    to _mop_option(options, names, fallback)
        for each mop_o_name in names
            if mop_o_name is in keys(options) then
                set mop_o_value to collections.field(options, mop_o_name)
                if mop_o_value is not nothing then
                    give back mop_o_value
                end
            end
        end
        give back fallback
    end

    to _mop_alias_normalize(value, label)
        if label is "version" or label is "header_type" or label is "granule_position" or label is "serial" or label is "sequence" then
            give back _mop_decimal(value, label)
        end
        if label is "body" or label is "segments" then
            give back _mop_bytes(value, label)
        end
        give back value
    end

    to _mop_alias(options, names, label, fallback)
        set mop_oa_found to no
        set mop_oa_value to fallback
        for each mop_oa_name in names
            if mop_oa_name is in keys(options) then
                set mop_oa_candidate to collections.field(options, mop_oa_name)
                if mop_oa_candidate is not nothing then
                    set mop_oa_candidate to _mop_alias_normalize(mop_oa_candidate, label)
                    if mop_oa_found is yes then
                        if mop_oa_candidate is not mop_oa_value then
                            _mop_fail("conflicting values supplied for " + label + " aliases")
                        end
                    else
                        set mop_oa_found to yes
                        set mop_oa_value to mop_oa_candidate
                    end
                end
            end
        end
        give back mop_oa_value
    end

    to _mop_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _mop_fail(label + " must be yes or no")
        give back no
    end

    to _mop_derive_segments(body, end_packet, trusted)
        set mop_ds_body to body
        if trusted is not yes then
            set mop_ds_body to _mop_bytes(mop_ds_body, "body")
        end
        if end_packet is not yes and end_packet is not no then
            _mop_fail("end_packet must be yes or no")
        end
        if end_packet is no then
            if length(mop_ds_body) is 0 then
                _mop_fail("end_packet no requires a non-empty body that ends on a 255-byte lacing boundary")
            end
            if length(mop_ds_body) % 255 is not 0 then
                _mop_fail("end_packet no cannot be represented for a body that does not end on a 255-byte lacing boundary; pass an explicit continuation page or use end_packet yes")
            end
        end
        set mop_ds_segments to []
        set mop_ds_remaining to length(mop_ds_body)
        while mop_ds_remaining >= 255
            append("mop_ds_segments", 255)
            set mop_ds_remaining to mop_ds_remaining - 255
        end
        if mop_ds_remaining > 0 then
            append("mop_ds_segments", mop_ds_remaining)
        else if end_packet is yes then
            if length(mop_ds_segments) >= OGG_MAX_SEGMENTS then
                _mop_fail("end_packet yes cannot be represented at the 255-lace boundary; use end_packet no for an open continuation page or split the packet")
            end
            append("mop_ds_segments", 0)
        end
        give back mop_ds_segments
    end

    to _mop_splice_checksum(page, checksum)
        if not is_list(page) or length(page) < OGG_MIN_HEADER_SIZE then
            _mop_fail("checksum splice page must be a byte list with a complete header")
        end
        set mop_sc_crc to _mop_uint_bytes(checksum, 4, "checksum")
        set mop_sc_out to []
        set mop_sc_index to 0
        while mop_sc_index < OGG_CHECKSUM_OFFSET
            append("mop_sc_out", page[mop_sc_index])
            set mop_sc_index to mop_sc_index + 1
        end
        for each mop_sc_byte in mop_sc_crc
            append("mop_sc_out", mop_sc_byte)
        end
        set mop_sc_index to OGG_CHECKSUM_OFFSET + 4
        while mop_sc_index < length(page)
            append("mop_sc_out", page[mop_sc_index])
            set mop_sc_index to mop_sc_index + 1
        end
        give back mop_sc_out
    end

    to _mop_is_build_page_key(key)
        // Immutable whitelist: no module-scope list exists that callers could
        // mutate to widen the accepted build_page option set.
        if key is "version" then
            give back yes
        end
        if key is "stream_structure_version" then
            give back yes
        end
        if key is "allow_invalid_version" then
            give back yes
        end
        if key is "header_type" then
            give back yes
        end
        if key is "header_flags" then
            give back yes
        end
        if key is "flags" then
            give back yes
        end
        if key is "continued" then
            give back yes
        end
        if key is "continued_packet" then
            give back yes
        end
        if key is "bos" then
            give back yes
        end
        if key is "beginning_of_stream" then
            give back yes
        end
        if key is "eos" then
            give back yes
        end
        if key is "end_of_stream" then
            give back yes
        end
        if key is "body" then
            give back yes
        end
        if key is "data" then
            give back yes
        end
        if key is "payload" then
            give back yes
        end
        if key is "segments" then
            give back yes
        end
        if key is "lacing" then
            give back yes
        end
        if key is "segment_table" then
            give back yes
        end
        if key is "synthesize_body" then
            give back yes
        end
        if key is "end_packet" then
            give back yes
        end
        if key is "ends_packet" then
            give back yes
        end
        if key is "complete_packet" then
            give back yes
        end
        if key is "granule_position" then
            give back yes
        end
        if key is "granule" then
            give back yes
        end
        if key is "granulepos" then
            give back yes
        end
        if key is "serial" then
            give back yes
        end
        if key is "serial_number" then
            give back yes
        end
        if key is "stream_serial" then
            give back yes
        end
        if key is "stream_serial_number" then
            give back yes
        end
        if key is "sequence" then
            give back yes
        end
        if key is "sequence_number" then
            give back yes
        end
        if key is "page_sequence" then
            give back yes
        end
        if key is "page_sequence_number" then
            give back yes
        end
        if key is "seq" then
            give back yes
        end
        give back no
    end

    to build_page(options)
        if not is_record(options) then
            _mop_fail("build_page options must be a record")
        end
        for each mop_bp_key in keys(options)
            if not _mop_is_build_page_key(mop_bp_key) then
                _mop_fail("unknown build_page option; see README for supported option names")
            end
        end
        set mop_bp_version to _mop_decimal(_mop_alias(options, ["version", "stream_structure_version"], "version", 0), "version")
        if mop_bp_version < _mop_zero or mop_bp_version > _mop_255 then
            _mop_fail("version must be between 0 and 255")
        end
        if mop_bp_version % _mop_one is not _mop_zero then
            _mop_fail("version must be a whole number")
        end
        set mop_bp_allow_invalid to _mop_yes_no(_mop_option(options, ["allow_invalid_version"], no), "allow_invalid_version")
        if mop_bp_version is not _mop_zero and mop_bp_allow_invalid is not yes then
            _mop_fail("version must be 0 unless allow_invalid_version is yes; nonzero versions produce fixture pages that the parser rejects as bad_version")
        end
        set mop_bp_header_type_value to _mop_alias(options, ["header_type", "header_flags", "flags"], "header_type", nothing)
        set mop_bp_continued_value to _mop_alias(options, ["continued", "continued_packet"], "continued", nothing)
        set mop_bp_bos_value to _mop_alias(options, ["bos", "beginning_of_stream"], "bos", nothing)
        set mop_bp_eos_value to _mop_alias(options, ["eos", "end_of_stream"], "eos", nothing)
        set mop_bp_header_type to 0
        if mop_bp_header_type_value is nothing then
            set mop_bp_continued to no
            if mop_bp_continued_value is not nothing then
                set mop_bp_continued to _mop_yes_no(mop_bp_continued_value, "continued")
            end
            set mop_bp_bos to no
            if mop_bp_bos_value is not nothing then
                set mop_bp_bos to _mop_yes_no(mop_bp_bos_value, "bos")
            end
            set mop_bp_eos to no
            if mop_bp_eos_value is not nothing then
                set mop_bp_eos to _mop_yes_no(mop_bp_eos_value, "eos")
            end
            if mop_bp_continued is yes then
                set mop_bp_header_type to mop_bp_header_type + 1
            end
            if mop_bp_bos is yes then
                set mop_bp_header_type to mop_bp_header_type + 2
            end
            if mop_bp_eos is yes then
                set mop_bp_header_type to mop_bp_header_type + 4
            end
        else
            set mop_bp_ht to _mop_decimal(mop_bp_header_type_value, "header_type")
            if mop_bp_ht < _mop_zero or mop_bp_ht > _mop_255 then
                _mop_fail("header_type must be between 0 and 7")
            end
            if mop_bp_ht % _mop_one is not _mop_zero then
                _mop_fail("header_type must be a whole number")
            end
            if mop_bp_ht > _mop_seven then
                _mop_fail("header_type uses reserved flag bits; it must be between 0 and 7")
            end
            set mop_bp_header_type to decimal.to_number(mop_bp_ht)
            if mop_bp_continued_value is not nothing then
                set mop_bp_continued to _mop_yes_no(mop_bp_continued_value, "continued")
                if _mop_flag(mop_bp_header_type, 1) is not mop_bp_continued then
                    _mop_fail("conflicting values supplied for header_type and continued flags")
                end
            end
            if mop_bp_bos_value is not nothing then
                set mop_bp_bos to _mop_yes_no(mop_bp_bos_value, "bos")
                if _mop_flag(mop_bp_header_type, 2) is not mop_bp_bos then
                    _mop_fail("conflicting values supplied for header_type and bos flags")
                end
            end
            if mop_bp_eos_value is not nothing then
                set mop_bp_eos to _mop_yes_no(mop_bp_eos_value, "eos")
                if _mop_flag(mop_bp_header_type, 4) is not mop_bp_eos then
                    _mop_fail("conflicting values supplied for header_type and eos flags")
                end
            end
        end
        set mop_bp_synthesize_body to _mop_yes_no(_mop_option(options, ["synthesize_body"], no), "synthesize_body")
        set mop_bp_body_value to _mop_alias(options, ["body", "data", "payload"], "body", nothing)
        set mop_bp_has_body to no
        set mop_bp_body to []
        if mop_bp_body_value is not nothing then
            set mop_bp_has_body to yes
            set mop_bp_body to _mop_bytes(mop_bp_body_value, "body")
        end
        set mop_bp_segments_value to _mop_alias(options, ["segments", "lacing", "segment_table"], "segments", nothing)
        set mop_bp_segments to []
        if mop_bp_segments_value is not nothing then
            set mop_bp_segments to _mop_bytes(mop_bp_segments_value, "segment table")
            if length(mop_bp_segments) > OGG_MAX_SEGMENTS then
                _mop_fail("segment count " + to_text(length(mop_bp_segments)) + " exceeds " + to_text(OGG_MAX_SEGMENTS))
            end
            set mop_bp_sum to 0
            for each mop_bp_lace in mop_bp_segments
                set mop_bp_sum to mop_bp_sum + mop_bp_lace
            end
            if mop_bp_has_body is yes then
                if length(mop_bp_body) is not mop_bp_sum then
                    _mop_fail("body length " + to_text(length(mop_bp_body)) + " does not match the lacing sum " + to_text(mop_bp_sum))
                end
            else
                if mop_bp_synthesize_body is not yes then
                    _mop_fail("segments requires an explicit body (pass body: [] for an empty body) unless synthesize_body is yes")
                end
                // Explicit opt-in: synthesize a zero-filled body of the
                // matching lacing sum when synthesize_body is yes.
                set mop_bp_index to 0
                while mop_bp_index < mop_bp_sum
                    append("mop_bp_body", 0)
                    set mop_bp_index to mop_bp_index + 1
                end
            end
            // Reject contradictory cross-field options: an explicit
            // end_packet flag must agree with whether the supplied lacing
            // table actually closes a packet (last value is not 255; an
            // empty table closes none, so its ends_packet is no).
            set mop_bp_ep_given to no
            for each mop_bp_ep_name in ["end_packet", "ends_packet", "complete_packet"]
                if mop_bp_ep_name is in keys(options) then
                    if collections.field(options, mop_bp_ep_name) is not nothing then
                        set mop_bp_ep_given to yes
                    end
                end
            end
            if mop_bp_ep_given is yes then
                set mop_bp_ep_requested to _mop_yes_no(_mop_alias(options, ["end_packet", "ends_packet", "complete_packet"], "end_packet", yes), "end_packet")
                set mop_bp_ep_derived to no
                if length(mop_bp_segments) > 0 then
                    if mop_bp_segments[length(mop_bp_segments) - 1] is not 255 then
                        set mop_bp_ep_derived to yes
                    end
                end
                if mop_bp_ep_requested is not mop_bp_ep_derived then
                    _mop_fail("conflicting values supplied for segments and end_packet")
                end
            end
        else
            set mop_bp_end_packet to _mop_yes_no(_mop_alias(options, ["end_packet", "ends_packet", "complete_packet"], "end_packet", yes), "end_packet")
            set mop_bp_segments to _mop_derive_segments(mop_bp_body, mop_bp_end_packet, yes)
        end
        if length(mop_bp_segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment count " + to_text(length(mop_bp_segments)) + " exceeds " + to_text(OGG_MAX_SEGMENTS))
        end
        set mop_bp_granule to _mop_granule_bytes(_mop_alias(options, ["granule_position", "granule", "granulepos"], "granule_position", 0))
        set mop_bp_serial to _mop_uint_bytes(_mop_alias(options, ["serial", "serial_number", "stream_serial", "stream_serial_number"], "serial", 0), 4, "serial")
        set mop_bp_sequence to _mop_uint_bytes(_mop_alias(options, ["sequence", "sequence_number", "page_sequence", "page_sequence_number", "seq"], "sequence", 0), 4, "sequence")
        set mop_bp_page to []
        append("mop_bp_page", 79)
        append("mop_bp_page", 103)
        append("mop_bp_page", 103)
        append("mop_bp_page", 83)
        append("mop_bp_page", decimal.to_number(mop_bp_version))
        append("mop_bp_page", mop_bp_header_type)
        for each mop_bp_granule_byte in mop_bp_granule
            append("mop_bp_page", mop_bp_granule_byte)
        end
        for each mop_bp_serial_byte in mop_bp_serial
            append("mop_bp_page", mop_bp_serial_byte)
        end
        for each mop_bp_sequence_byte in mop_bp_sequence
            append("mop_bp_page", mop_bp_sequence_byte)
        end
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", length(mop_bp_segments))
        for each mop_bp_segment in mop_bp_segments
            append("mop_bp_page", mop_bp_segment)
        end
        for each mop_bp_body_byte in mop_bp_body
            append("mop_bp_page", mop_bp_body_byte)
        end
        set mop_bp_tables to _mop_crc_tables()
        set mop_bp_checksum to _mop_crc_range(0, mop_bp_page, 0, length(mop_bp_page), mop_bp_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        give back _mop_splice_checksum(mop_bp_page, mop_bp_checksum)
    end

    to _mop_is_stream_option_key(key)
        // Immutable whitelist so misspelled stream options cannot silently
        // fall back to the default EOS requirement.
        if key is "require_eos" then
            give back yes
        end
        if key is "require_end_of_stream" then
            give back yes
        end
        give back no
    end

    to _mop_stream_option_require_eos(options)
        if options is nothing then
            give back yes
        end
        if options is yes or options is no then
            give back options
        end
        if is_record(options) then
            for each mop_so_key in keys(options)
                if not _mop_is_stream_option_key(mop_so_key) then
                    _mop_fail("unknown stream option; supported options are require_eos and require_end_of_stream")
                end
            end
            set mop_so_value to _mop_alias(options, ["require_eos", "require_end_of_stream"], "require_eos", yes)
            give back _mop_yes_no(mop_so_value, "require_eos")
        end
        _mop_fail("stream options must be a record or yes/no")
        give back yes
    end

    to _mop_stream_apply(page, state)
        set mop_sa_serial to page.serial
        set mop_sa_prev to collections.get(state.last, mop_sa_serial).value
        set mop_sa_open to no
        if length(page.segments) > 0 then
            if page.segments[length(page.segments) - 1] is 255 then
                set mop_sa_open to yes
            end
        end
        if page.continued is yes and length(page.segments) is 0 then
            give back {ok: no, state: state}
        end
        if page.eos is yes and mop_sa_open is yes then
            give back {ok: no, state: state}
        end
        set mop_sa_next_seq to 0
        if page.sequence is 4294967295 then
            set mop_sa_next_seq to 0
        else
            set mop_sa_next_seq to page.sequence + 1
        end
        set mop_sa_serials to state.serials
        if mop_sa_prev is nothing then
            if page.bos is not yes then
                give back {ok: no, state: state}
            end
            if page.continued is yes then
                give back {ok: no, state: state}
            end
            if page.sequence is not 0 then
                give back {ok: no, state: state}
            end
            set mop_sa_serials to push(mop_sa_serials, mop_sa_serial)
        else
            if mop_sa_prev.ended is yes then
                give back {ok: no, state: state}
            end
            if page.bos is yes then
                give back {ok: no, state: state}
            end
            if page.sequence is not mop_sa_prev.next_seq then
                give back {ok: no, state: state}
            end
            if page.continued is not mop_sa_prev.open_packet then
                give back {ok: no, state: state}
            end
        end
        set mop_sa_entry to {next_seq: mop_sa_next_seq, open_packet: mop_sa_open, ended: page.eos}
        set mop_sa_new_state to {
            serials: mop_sa_serials,
            last: collections.put(state.last, mop_sa_serial, mop_sa_entry)
        }
        give back {ok: yes, state: mop_sa_new_state}
    end

    to _mop_stream_check_bytes(data, tables, state, require_eos)
        if length(data) is 0 then
            give back {ok: no, state: state}
        end
        set mop_scb_pos to 0
        while mop_scb_pos < length(data)
            if length(data) - mop_scb_pos < OGG_MIN_HEADER_SIZE then
                give back {ok: no, state: state}
            end
            set mop_scb_page to _mop_parse_at(data, mop_scb_pos, yes, tables)
            if mop_scb_page.ok is not yes then
                give back {ok: no, state: state}
            end
            set mop_scb_applied to _mop_stream_apply(mop_scb_page, state)
            if mop_scb_applied.ok is not yes then
                give back {ok: no, state: state}
            end
            set state to mop_scb_applied.state
            set mop_scb_pos to mop_scb_page.next
        end
        if require_eos is yes then
            for each mop_scb_serial in state.serials
                set mop_scb_entry to collections.get(state.last, mop_scb_serial).value
                if mop_scb_entry.ended is not yes then
                    give back {ok: no, state: state}
                end
            end
        end
        give back {ok: yes, state: state}
    end

    to _mop_stream_layout_at(data, start)
        set mop_sl_rem to length(data) - start
        if mop_sl_rem >= 4 then
            if not _mop_capture_matches_at(data, start, yes) then
                give back {ok: no, complete: no, target: 0}
            end
        end
        if mop_sl_rem < OGG_MIN_HEADER_SIZE then
            give back {ok: yes, complete: no, target: OGG_MIN_HEADER_SIZE}
        end
        set mop_sl_count to data[start + 26]
        if not _mop_is_byte(mop_sl_count) then
            give back {ok: no, complete: no, target: 0}
        end
        set mop_sl_header_size to OGG_MIN_HEADER_SIZE + mop_sl_count
        if mop_sl_rem < mop_sl_header_size then
            give back {ok: yes, complete: no, target: mop_sl_header_size}
        end
        set mop_sl_body_length to 0
        set mop_sl_index to 0
        while mop_sl_index < mop_sl_count
            set mop_sl_lace to data[start + OGG_MIN_HEADER_SIZE + mop_sl_index]
            if not _mop_is_byte(mop_sl_lace) then
                give back {ok: no, complete: no, target: 0}
            end
            set mop_sl_body_length to mop_sl_body_length + mop_sl_lace
            set mop_sl_index to mop_sl_index + 1
        end
        set mop_sl_total to mop_sl_header_size + mop_sl_body_length
        if mop_sl_rem < mop_sl_total then
            give back {ok: yes, complete: no, target: mop_sl_total}
        end
        give back {ok: yes, complete: yes, target: mop_sl_total}
    end

    to _mop_stream_check_chunk(data, tables, state, pending)
        // Pending is a cursor record: the buffer holds the bytes of the page
        // currently being assembled and "need" caches the total byte count
        // required for that page. Caching the target means the lacing table is
        // scanned at most a constant number of times per page instead of once
        // per chunk, so 1-byte fragmentation of a maximum page stays linear.
        set mop_scc_buf to []
        set mop_scc_need to 0
        if is_record(pending) then
            set mop_scc_buf to pending.buf
            set mop_scc_need to pending.need
        else if is_list(pending) then
            // Accept the legacy bare-list pending form for private callers.
            set mop_scc_buf to pending
        end
        set mop_scc_pos to 0
        set mop_scc_state to state
        while yes
            if length(mop_scc_buf) > 0 then
                if mop_scc_need > 0 and length(mop_scc_buf) < mop_scc_need then
                    set mop_scc_take to mop_scc_need - length(mop_scc_buf)
                    if length(data) - mop_scc_pos < mop_scc_take then
                        set mop_scc_take to length(data) - mop_scc_pos
                    end
                    set mop_scc_fill to 0
                    while mop_scc_fill < mop_scc_take
                        append("mop_scc_buf", data[mop_scc_pos])
                        set mop_scc_pos to mop_scc_pos + 1
                        set mop_scc_fill to mop_scc_fill + 1
                    end
                    if length(mop_scc_buf) < mop_scc_need then
                        give back {ok: yes, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
                    end
                else
                    set mop_scc_layout to _mop_stream_layout_at(mop_scc_buf, 0)
                    if mop_scc_layout.ok is not yes then
                        give back {ok: no, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
                    end
                    if mop_scc_layout.complete is no then
                        // The cached target only covered a partial header; the
                        // layout call discovered the next (still bounded)
                        // header/total milestone.
                        set mop_scc_need to mop_scc_layout.target
                    else
                        set mop_scc_page to _mop_parse_at(mop_scc_buf, 0, yes, tables)
                        if mop_scc_page.ok is not yes then
                            give back {ok: no, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
                        end
                        set mop_scc_applied to _mop_stream_apply(mop_scc_page, mop_scc_state)
                        if mop_scc_applied.ok is not yes then
                            give back {ok: no, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
                        end
                        set mop_scc_state to mop_scc_applied.state
                        if length(mop_scc_buf) > mop_scc_page.next then
                            set mop_scc_buf to _mop_slice(mop_scc_buf, mop_scc_page.next, length(mop_scc_buf))
                        else
                            set mop_scc_buf to []
                        end
                        set mop_scc_need to 0
                    end
                end
            else if mop_scc_pos >= length(data) then
                give back {ok: yes, state: mop_scc_state, pending: {buf: [], need: 0}}
            else
                set mop_scc_layout to _mop_stream_layout_at(data, mop_scc_pos)
                if mop_scc_layout.ok is not yes then
                    give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                end
                if mop_scc_layout.complete is no then
                    set mop_scc_need to mop_scc_layout.target
                    while mop_scc_pos < length(data)
                        append("mop_scc_buf", data[mop_scc_pos])
                        set mop_scc_pos to mop_scc_pos + 1
                    end
                    if length(mop_scc_buf) < mop_scc_need then
                        give back {ok: yes, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
                    end
                else
                    set mop_scc_page to _mop_parse_at(data, mop_scc_pos, yes, tables)
                    if mop_scc_page.ok is not yes then
                        give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                    end
                    set mop_scc_applied to _mop_stream_apply(mop_scc_page, mop_scc_state)
                    if mop_scc_applied.ok is not yes then
                        give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                    end
                    set mop_scc_state to mop_scc_applied.state
                    set mop_scc_pos to mop_scc_page.next
                end
            end
        end
        give back {ok: yes, state: mop_scc_state, pending: {buf: mop_scc_buf, need: mop_scc_need}}
    end

    to validate_stream_chunks(chunks, options)
        if not is_list(chunks) then
            _mop_fail("stream chunks must be a list of page byte buffers")
        end
        if length(chunks) is 0 or length(chunks) > OGG_MAX_CRC_CHUNKS then
            give back no
        end
        set mop_vsc_require_eos to _mop_stream_option_require_eos(options)
        set mop_vsc_tables to _mop_crc_tables()
        set mop_vsc_state to {serials: [], last: collections.defaultdict(nothing)}
        set mop_vsc_pending to {buf: [], need: 0}
        set mop_vsc_total to 0
        for each mop_vsc_chunk in chunks
            set mop_vsc_conv to _mop_try_stream_bytes(mop_vsc_chunk)
            if mop_vsc_conv.ok is no then
                if mop_vsc_conv.error_code is "bad_type" then
                    _mop_fail(mop_vsc_conv.error)
                end
                give back no
            end
            set mop_vsc_total to mop_vsc_total + length(mop_vsc_conv.data)
            if mop_vsc_total > OGG_MAX_CRC_STREAM_BYTES then
                give back no
            end
            set mop_vsc_checked to _mop_stream_check_chunk(mop_vsc_conv.data, mop_vsc_tables, mop_vsc_state, mop_vsc_pending)
            if mop_vsc_checked.ok is not yes then
                give back no
            end
            set mop_vsc_state to mop_vsc_checked.state
            set mop_vsc_pending to mop_vsc_checked.pending
        end
        if mop_vsc_total is 0 then
            give back no
        end
        if length(mop_vsc_pending.buf) > 0 then
            give back no
        end
        if mop_vsc_require_eos is yes then
            for each mop_vsc_serial in mop_vsc_state.serials
                set mop_vsc_entry to collections.get(mop_vsc_state.last, mop_vsc_serial).value
                if mop_vsc_entry.ended is not yes then
                    give back no
                end
            end
        end
        give back yes
    end

    to validate_stream(value, options)
        set mop_vs_req_eos to _mop_stream_option_require_eos(options)
        if is_text(value) then
            set mop_vs_conv to _mop_try_stream_bytes(value)
            if mop_vs_conv.ok is no then
                if mop_vs_conv.error_code is "bad_type" then
                    _mop_fail(mop_vs_conv.error)
                end
                give back no
            end
            set mop_vs_tables to _mop_crc_tables()
            set mop_vs_state to {serials: [], last: collections.defaultdict(nothing)}
            set mop_vs_checked to _mop_stream_check_bytes(mop_vs_conv.data, mop_vs_tables, mop_vs_state, mop_vs_req_eos)
            if mop_vs_checked.ok is yes then
                give back yes
            end
            give back no
        end
        if not is_list(value) then
            _mop_fail("stream must be text or a list of byte values or page buffers")
        end
        if length(value) is 0 then
            give back no
        end
        if is_list(value[0]) or is_text(value[0]) then
            give back validate_stream_chunks(value, options)
        end
        set mop_vs_conv to _mop_try_stream_bytes(value)
        if mop_vs_conv.ok is no then
            if mop_vs_conv.error_code is "bad_type" then
                _mop_fail(mop_vs_conv.error)
            end
            give back no
        end
        set mop_vs_tables to _mop_crc_tables()
        set mop_vs_state to {serials: [], last: collections.defaultdict(nothing)}
        set mop_vs_checked to _mop_stream_check_bytes(mop_vs_conv.data, mop_vs_tables, mop_vs_state, mop_vs_req_eos)
        if mop_vs_checked.ok is yes then
            give back yes
        end
        give back no
    end

    to validate_stream_invariants(value, options)
        give back validate_stream(value, options)
    end

    to validate_page_stream(value, options)
        give back validate_stream(value, options)
    end

    export is_ogg_page, compute_crc32, validate_crc, validate_crc_chunks, validate_single_page
    export validate_stream, validate_stream_chunks, validate_stream_invariants, validate_page_stream
    export lacing_segments, page_lacing
    export parse_page_header, parse_page, build_page
end
