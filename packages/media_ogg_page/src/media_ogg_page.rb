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
    constant OGG_CAPTURE to [79, 103, 103, 83]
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
    constant OGG_BUILD_PAGE_KEYS to [
        "version", "stream_structure_version", "allow_invalid_version",
        "header_type", "header_flags", "flags",
        "continued", "continued_packet", "bos", "beginning_of_stream",
        "eos", "end_of_stream",
        "body", "data", "payload", "segments", "lacing", "segment_table",
        "synthesize_body", "end_packet", "ends_packet", "complete_packet",
        "granule_position", "granule", "granulepos",
        "serial", "serial_number", "stream_serial", "stream_serial_number",
        "sequence", "sequence_number", "page_sequence", "page_sequence_number", "seq"
    ]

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
    set _mop_crc_table_cache to []
    set _mop_xor_table_cache to []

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
        set twc_chars to length(twc_value)
        if twc_chars > twc_cap then
            give back no
        end
        // Every code point is at least one byte and at most four UTF-8 bytes.
        // Small strings are therefore provably within the cap without a scan.
        if twc_chars * 4 <= twc_cap then
            give back yes
        end
        set twc_total to 0
        set twc_index to 0
        while twc_index < twc_chars
            set twc_take to 1024
            if twc_chars - twc_index < twc_take then
                set twc_take to twc_chars - twc_index
            end
            set twc_chunk to text.slice(twc_value, twc_index, twc_take)
            set twc_total to twc_total + length(bytes.from_text(twc_chunk))
            if twc_total > twc_cap then
                give back no
            end
            set twc_index to twc_index + twc_take
        end
        give back yes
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
        while mop_b_index < length(value)
            set mop_b_item to value[mop_b_index]
            if not _mop_is_byte(mop_b_item) then
                _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
            end
            append("mop_b_copy", math.floor(mop_b_item))
            set mop_b_index to mop_b_index + 1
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
        while mop_tb_index < length(value)
            if not _mop_is_byte(value[mop_tb_index]) then
                give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
            end
            append("mop_tb_copy", math.floor(value[mop_tb_index]))
            set mop_tb_index to mop_tb_index + 1
        end
        give back {ok: yes, data: mop_tb_copy, error_code: "", error: ""}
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
        set mop_s_out to []
        set mop_s_index to start
        while mop_s_index < stop and mop_s_index < length(data)
            append("mop_s_out", data[mop_s_index])
            set mop_s_index to mop_s_index + 1
        end
        give back mop_s_out
    end

    to _mop_copy_list(values)
        set mop_cl_out to []
        set mop_cl_index to 0
        while mop_cl_index < length(values)
            append("mop_cl_out", values[mop_cl_index])
            set mop_cl_index to mop_cl_index + 1
        end
        give back mop_cl_out
    end

    to _mop_capture_matches_at(data, offset)
        if length(data) - offset < 4 then
            give back no
        end
        set mop_cm_index to 0
        while mop_cm_index < 4
            if data[offset + mop_cm_index] is not OGG_CAPTURE[mop_cm_index] then
                give back no
            end
            set mop_cm_index to mop_cm_index + 1
        end
        give back yes
    end

    to _mop_capture_matches(data)
        give back _mop_capture_matches_at(data, 0)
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
            give back yes
        end
        if is_list(value) then
            if length(value) < 4 or length(value) > OGG_MAX_INPUT_BYTES then
                give back no
            end
            set mop_iop_index to 0
            while mop_iop_index < 4
                if not _mop_is_byte(value[mop_iop_index]) then
                    give back no
                end
                if value[mop_iop_index] is not OGG_CAPTURE[mop_iop_index] then
                    give back no
                end
                set mop_iop_index to mop_iop_index + 1
            end
            give back yes
        end
        give back no
    end

    to _mop_u32le(data, offset)
        give back data[offset] + data[offset + 1] * 256 + data[offset + 2] * 65536 + data[offset + 3] * 16777216
    end

    to _mop_u64le(data, offset)
        set mop_u64_value to _mop_zero
        set mop_u64_place to _mop_one
        set mop_u64_index to 0
        while mop_u64_index < 8
            set mop_u64_value to mop_u64_value + decimal.from_number(data[offset + mop_u64_index]) * mop_u64_place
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
        set mop_zc_out to []
        set mop_zc_index to 0
        while mop_zc_index < length(data)
            if mop_zc_index >= OGG_CHECKSUM_OFFSET and mop_zc_index < OGG_CHECKSUM_OFFSET + 4 then
                append("mop_zc_out", 0)
            else
                append("mop_zc_out", data[mop_zc_index])
            end
            set mop_zc_index to mop_zc_index + 1
        end
        give back mop_zc_out
    end

    to _mop_xor_table_ref()
        set mop_xtr_rebuild to no
        if length(_mop_xor_table_cache) is not 65536 then
            set mop_xtr_rebuild to yes
        else if _mop_xor_table_cache[0] is not 0 or _mop_xor_table_cache[256] is not 1 or _mop_xor_table_cache[257] is not 0 or _mop_xor_table_cache[65535] is not 0 then
            set mop_xtr_rebuild to yes
        end
        if mop_xtr_rebuild is yes then
            set mop_xt_nibble to []
            set mop_xt_left to 0
            while mop_xt_left < 16
                set mop_xt_right to 0
                while mop_xt_right < 16
                    set mop_xt_value to 0
                    set mop_xt_place to 1
                    set mop_xt_a to mop_xt_left
                    set mop_xt_b to mop_xt_right
                    set mop_xt_bit to 0
                    while mop_xt_bit < 4
                        if mop_xt_a % 2 is not mop_xt_b % 2 then
                            set mop_xt_value to mop_xt_value + mop_xt_place
                        end
                        set mop_xt_a to math.floor(mop_xt_a / 2)
                        set mop_xt_b to math.floor(mop_xt_b / 2)
                        set mop_xt_place to mop_xt_place * 2
                        set mop_xt_bit to mop_xt_bit + 1
                    end
                    append("mop_xt_nibble", mop_xt_value)
                    set mop_xt_right to mop_xt_right + 1
                end
                set mop_xt_left to mop_xt_left + 1
            end
            set mop_xt_table to []
            set mop_xt_a to 0
            while mop_xt_a < 256
                set mop_xt_b to 0
                while mop_xt_b < 256
                    set mop_xt_low to mop_xt_nibble[(mop_xt_a % 16) * 16 + (mop_xt_b % 16)]
                    set mop_xt_high to mop_xt_nibble[math.floor(mop_xt_a / 16) * 16 + math.floor(mop_xt_b / 16)]
                    append("mop_xt_table", mop_xt_low + mop_xt_high * 16)
                    set mop_xt_b to mop_xt_b + 1
                end
                set mop_xt_a to mop_xt_a + 1
            end
            set _mop_xor_table_cache to mop_xt_table
        end
        give back _mop_xor_table_cache
    end

    to _mop_xor_table()
        // Hand callers a copy so a returned table cannot poison the cache
        // used by later CRC computations.
        give back _mop_copy_list(_mop_xor_table_ref())
    end

    to _mop_xor8(left, right)
        set mop_x8_table to _mop_xor_table_ref()
        give back mop_x8_table[left * 256 + right]
    end

    to _mop_xor32(left, right)
        set mop_x32_left to left
        set mop_x32_right to right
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

    to _mop_crc_table_ref()
        set mop_ctr_rebuild to no
        if length(_mop_crc_table_cache) is not 256 then
            set mop_ctr_rebuild to yes
        else if _mop_crc_table_cache[0] is not 0 or _mop_crc_table_cache[1] is not 79764919 or _mop_crc_table_cache[255] is not 2985771188 then
            set mop_ctr_rebuild to yes
        end
        if mop_ctr_rebuild is yes then
            set mop_ct_table to []
            set mop_ct_entry to 0
            while mop_ct_entry < 256
                set mop_ct_value to mop_ct_entry * OGG_U32_TOP
                set mop_ct_bit to 0
                while mop_ct_bit < 8
                    if mop_ct_value >= 2147483648 then
                        set mop_ct_value to _mop_xor32((mop_ct_value * 2) % OGG_U32_MOD, OGG_CRC_POLY)
                    else
                        set mop_ct_value to (mop_ct_value * 2) % OGG_U32_MOD
                    end
                    set mop_ct_bit to mop_ct_bit + 1
                end
                append("mop_ct_table", mop_ct_value)
                set mop_ct_entry to mop_ct_entry + 1
            end
            set _mop_crc_table_cache to mop_ct_table
        end
        give back _mop_crc_table_cache
    end

    to _mop_crc_table()
        // Hand callers a copy so a returned table cannot poison the cache
        // used by later CRC computations.
        give back _mop_copy_list(_mop_crc_table_ref())
    end

    to _mop_crc_update(crc, data)
        set mop_cu_value to crc
        set mop_cu_table to _mop_crc_table_ref()
        set mop_cu_xor to _mop_xor_table_ref()
        for each mop_cu_byte in data
            set mop_cu_b0 to mop_cu_value % 256
            set mop_cu_b1 to math.floor(mop_cu_value / 256) % 256
            set mop_cu_b2 to math.floor(mop_cu_value / 65536) % 256
            set mop_cu_b3 to math.floor(mop_cu_value / OGG_U32_TOP) % 256
            set mop_cu_index to mop_cu_xor[mop_cu_b3 * 256 + mop_cu_byte]
            set mop_cu_entry to mop_cu_table[mop_cu_index]
            set mop_cu_t0 to mop_cu_entry % 256
            set mop_cu_t1 to math.floor(mop_cu_entry / 256) % 256
            set mop_cu_t2 to math.floor(mop_cu_entry / 65536) % 256
            set mop_cu_t3 to math.floor(mop_cu_entry / OGG_U32_TOP) % 256
            set mop_cu_value to mop_cu_t0 + mop_cu_xor[mop_cu_b0 * 256 + mop_cu_t1] * 256 + mop_cu_xor[mop_cu_b1 * 256 + mop_cu_t2] * 65536 + mop_cu_xor[mop_cu_b2 * 256 + mop_cu_t3] * OGG_U32_TOP
        end
        give back mop_cu_value
    end

    to _mop_is_complete_page_structure(data)
        if length(data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        if not _mop_capture_matches(data) then
            give back no
        end
        if data[4] is not 0 then
            give back no
        end
        if data[5] >= 8 then
            give back no
        end
        set mop_ic_segment_count to data[26]
        set mop_ic_table_end to OGG_MIN_HEADER_SIZE + mop_ic_segment_count
        if length(data) < mop_ic_table_end then
            give back no
        end
        set mop_ic_body_length to 0
        set mop_ic_index to OGG_MIN_HEADER_SIZE
        while mop_ic_index < mop_ic_table_end
            set mop_ic_body_length to mop_ic_body_length + data[mop_ic_index]
            set mop_ic_index to mop_ic_index + 1
        end
        if length(data) is not mop_ic_table_end + mop_ic_body_length then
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
            if _mop_is_complete_page_structure(mop_cc_data) then
                set mop_cc_zero to yes
            end
        else
            _mop_fail("zero_checksum must be yes or no")
        end
        if mop_cc_zero is yes then
            give back _mop_crc_update(0, _mop_zero_checksum(mop_cc_data))
        end
        give back _mop_crc_update(0, mop_cc_data)
    end

    to _mop_validate_crc_data(mop_vc_data)
        if length(mop_vc_data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        set mop_vc_offset to 0
        while mop_vc_offset < length(mop_vc_data)
            if length(mop_vc_data) - mop_vc_offset < OGG_MIN_HEADER_SIZE then
                give back no
            end
            if not _mop_capture_matches_at(mop_vc_data, mop_vc_offset) then
                give back no
            end
            if mop_vc_data[mop_vc_offset + 4] is not 0 then
                give back no
            end
            if mop_vc_data[mop_vc_offset + 5] >= 8 then
                give back no
            end
            set mop_vc_segment_count to mop_vc_data[mop_vc_offset + 26]
            set mop_vc_table_end to mop_vc_offset + OGG_MIN_HEADER_SIZE + mop_vc_segment_count
            if length(mop_vc_data) < mop_vc_table_end then
                give back no
            end
            set mop_vc_body_length to 0
            set mop_vc_index to mop_vc_offset + OGG_MIN_HEADER_SIZE
            while mop_vc_index < mop_vc_table_end
                set mop_vc_body_length to mop_vc_body_length + mop_vc_data[mop_vc_index]
                set mop_vc_index to mop_vc_index + 1
            end
            set mop_vc_total to mop_vc_table_end + mop_vc_body_length
            if length(mop_vc_data) < mop_vc_total then
                give back no
            end
            set mop_vc_page to _mop_slice(mop_vc_data, mop_vc_offset, mop_vc_total)
            set mop_vc_stored to _mop_u32le(mop_vc_page, OGG_CHECKSUM_OFFSET)
            set mop_vc_computed to _mop_crc_update(0, _mop_zero_checksum(mop_vc_page))
            if mop_vc_stored is not mop_vc_computed then
                give back no
            end
            set mop_vc_offset to mop_vc_total
        end
        give back yes
    end

    to validate_crc(value)
        set mop_vc_conv to _mop_try_crc_bytes(value)
        if mop_vc_conv.ok is no then
            if mop_vc_conv.error_code is "bad_type" then
                _mop_fail(mop_vc_conv.error)
            end
            give back no
        end
        give back _mop_validate_crc_data(mop_vc_conv.data)
    end

    to validate_crc_chunks(chunks)
        if not is_list(chunks) then
            _mop_fail("chunks must be a list of page byte buffers")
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
                // Character count is a lower bound for UTF-8 byte length, so
                // reject oversized chunks before any text-to-bytes allocation.
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
                if length(mop_vcc_chunk) <= OGG_MAX_CRC_BYTES then
                    set mop_vcc_text_bytes to bytes.from_text(mop_vcc_chunk)
                    if length(mop_vcc_text_bytes) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                        give back no
                    end
                    set mop_vcc_total to mop_vcc_total + length(mop_vcc_text_bytes)
                else
                    // Too large for a single page chunk; defer exact rejection
                    // to the bounded second pass without converting it here.
                    set mop_vcc_total to mop_vcc_total + length(mop_vcc_chunk)
                end
            else
                _mop_fail("Ogg page must be text or a list of byte values")
            end
        end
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
            if _mop_validate_crc_data(mop_vcc_conv.data) is not yes then
                give back no
            end
        end
        give back yes
    end

    to _mop_lacing_analyze(segments)
        if length(segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
        end
        set mop_ls_segments to []
        set mop_ls_copy_index to 0
        while mop_ls_copy_index < length(segments)
            append("mop_ls_segments", segments[mop_ls_copy_index])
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
            continued: mop_ls_has_continuation,
            cont_count: length(mop_ls_cont_indices),
            continued_segments: mop_ls_cont_indices,
            packet_count: mop_ls_packet_count,
            packets: mop_ls_packet_count,
            ends_packet: mop_ls_ends_packet,
            last: mop_ls_last
        }
    end

    to _mop_flag(header_type, place)
        if math.floor(header_type / place) % 2 is 1 then
            give back yes
        end
        give back no
    end

    to _mop_lacing_from_page(data)
        if length(data) < OGG_MIN_HEADER_SIZE then
            give back nothing
        end
        if not _mop_capture_matches(data) then
            give back nothing
        end
        if data[4] is not 0 then
            give back nothing
        end
        if data[5] >= 8 then
            give back nothing
        end
        set mop_lfp_count to data[26]
        set mop_lfp_table_end to OGG_MIN_HEADER_SIZE + mop_lfp_count
        if length(data) < mop_lfp_table_end then
            give back nothing
        end
        set mop_lfp_segments to _mop_slice(data, OGG_MIN_HEADER_SIZE, mop_lfp_table_end)
        set mop_lfp_info to _mop_lacing_analyze(mop_lfp_segments)
        set mop_lfp_page_size to mop_lfp_table_end + mop_lfp_info.body_length
        if length(data) is not mop_lfp_page_size then
            give back nothing
        end
        set mop_lfp_page to _mop_slice(data, 0, mop_lfp_page_size)
        set mop_lfp_stored to _mop_u32le(mop_lfp_page, OGG_CHECKSUM_OFFSET)
        set mop_lfp_computed to _mop_crc_update(0, _mop_zero_checksum(mop_lfp_page))
        if mop_lfp_stored is not mop_lfp_computed then
            give back nothing
        end
        set mop_lfp_info.from_page to yes
        set mop_lfp_info.version to data[4]
        set mop_lfp_info.header_type to data[5]
        set mop_lfp_info.header_flags to data[5]
        set mop_lfp_info.flags to data[5]
        set mop_lfp_continued to _mop_flag(data[5], 1)
        set mop_lfp_bos to _mop_flag(data[5], 2)
        set mop_lfp_eos to _mop_flag(data[5], 4)
        set mop_lfp_info.continued to mop_lfp_continued
        set mop_lfp_info.continued_packet to mop_lfp_continued
        set mop_lfp_info.bos to mop_lfp_bos
        set mop_lfp_info.beginning_of_stream to mop_lfp_bos
        set mop_lfp_info.eos to mop_lfp_eos
        set mop_lfp_info.end_of_stream to mop_lfp_eos
        set mop_lfp_info.serial to _mop_u32le(data, 14)
        set mop_lfp_info.serial_number to _mop_u32le(data, 14)
        set mop_lfp_info.stream_serial to _mop_u32le(data, 14)
        set mop_lfp_info.stream_serial_number to _mop_u32le(data, 14)
        set mop_lfp_info.sequence to _mop_u32le(data, 18)
        set mop_lfp_info.sequence_number to _mop_u32le(data, 18)
        set mop_lfp_info.page_sequence to _mop_u32le(data, 18)
        set mop_lfp_info.granule_position to _mop_u64_signed(_mop_u64le(data, 6))
        set mop_lfp_info.granule to _mop_u64_signed(_mop_u64le(data, 6))
        set mop_lfp_info.granulepos to _mop_u64_signed(_mop_u64le(data, 6))
        set mop_lfp_info.granule_position_unsigned to _mop_u64le(data, 6)
        set mop_lfp_info.granule_unsigned to _mop_u64le(data, 6)
        set mop_lfp_info.granulepos_unsigned to _mop_u64le(data, 6)
        give back mop_lfp_info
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
        set mop_ls_page_info to _mop_lacing_from_page(mop_ls_data)
        if mop_ls_page_info is not nothing then
            give back mop_ls_page_info
        end
        if mop_ls_mode is yes then
            _mop_fail("input is not a complete valid Ogg page")
        end
        if _mop_capture_matches(mop_ls_data) then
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

    to _mop_parse_at(data, start, wants)
        set mop_ph_available to length(data) - start
        if mop_ph_available < 4 then
            give back _mop_parse_error("truncated_header", "Ogg page capture pattern requires four bytes", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if not _mop_capture_matches_at(data, start) then
            give back _mop_parse_error("bad_capture", "invalid Ogg capture pattern; expected OggS", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if mop_ph_available < OGG_MIN_HEADER_SIZE then
            give back _mop_parse_error("truncated_header", "Ogg page header requires at least 27 bytes", nothing, nothing, nothing, nothing, nothing, OGG_MIN_HEADER_SIZE, mop_ph_available)
        end
        set mop_ph_version to data[start + 4]
        if mop_ph_version is not 0 then
            give back _mop_parse_error("bad_version", "unsupported Ogg stream structure version " + to_text(mop_ph_version), mop_ph_version, nothing, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_header_type to data[start + 5]
        if mop_ph_header_type >= 8 then
            give back _mop_parse_error("bad_header_type", "Ogg header type uses reserved flag bits: " + to_text(mop_ph_header_type), mop_ph_version, mop_ph_header_type, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_segment_count to data[start + 26]
        set mop_ph_header_size to OGG_MIN_HEADER_SIZE + mop_ph_segment_count
        if mop_ph_available < mop_ph_header_size then
            give back _mop_parse_error("truncated_segment_table", "Ogg segment table declares " + to_text(mop_ph_segment_count) + " values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, nothing, nothing, mop_ph_header_size, mop_ph_available)
        end
        set mop_ph_segments to _mop_slice(data, start + OGG_MIN_HEADER_SIZE, start + mop_ph_header_size)
        set mop_ph_lacing to _mop_lacing_analyze(mop_ph_segments)
        set mop_ph_body_length to mop_ph_lacing.body_length
        set mop_ph_page_size to mop_ph_header_size + mop_ph_body_length
        if mop_ph_available < mop_ph_page_size then
            give back _mop_parse_error("truncated_body", "Ogg page declares " + to_text(mop_ph_body_length) + " body bytes from its lacing values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, mop_ph_segments, mop_ph_body_length, mop_ph_page_size, mop_ph_available)
        end
        set mop_ph_page_end to start + mop_ph_page_size
        set mop_ph_granule_unsigned to _mop_u64le(data, start + 6)
        set mop_ph_granule to _mop_u64_signed(mop_ph_granule_unsigned)
        set mop_ph_serial to _mop_u32le(data, start + 14)
        set mop_ph_sequence to _mop_u32le(data, start + 18)
        set mop_ph_page_bytes to _mop_slice(data, start, mop_ph_page_end)
        set mop_ph_stored to _mop_u32le(mop_ph_page_bytes, OGG_CHECKSUM_OFFSET)
        set mop_ph_computed to 0
        set mop_ph_crc_ok to no
        if wants is yes then
            set mop_ph_computed to _mop_crc_update(0, _mop_zero_checksum(mop_ph_page_bytes))
            if mop_ph_stored is mop_ph_computed then
                set mop_ph_crc_ok to yes
            end
        end
        set mop_ph_body to _mop_slice(data, start + mop_ph_header_size, mop_ph_page_end)
        set mop_ph_continued to _mop_flag(mop_ph_header_type, 1)
        set mop_ph_bos to _mop_flag(mop_ph_header_type, 2)
        set mop_ph_eos to _mop_flag(mop_ph_header_type, 4)
        set mop_ph_segments_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_lacing_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_segment_table_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_body_view to _mop_copy_list(mop_ph_body)
        set mop_ph_data_view to _mop_copy_list(mop_ph_body)
        set mop_ph_payload_view to _mop_copy_list(mop_ph_body)
        set mop_ph_magic_view to _mop_copy_list(OGG_CAPTURE)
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
            body_offset: start + mop_ph_header_size,
            offset: start,
            start: start,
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
        give back _mop_parse_at(mop_ph_conv.data, 0, mop_ph_wants)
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

    to _mop_derive_segments(body, end_packet)
        if end_packet is no then
            if length(body) is 0 then
                _mop_fail("end_packet no requires a non-empty body that ends on a 255-byte lacing boundary")
            end
            if length(body) % 255 is not 0 then
                _mop_fail("end_packet no cannot be represented for a body that does not end on a 255-byte lacing boundary; pass an explicit continuation page or use end_packet yes")
            end
        end
        set mop_ds_segments to []
        set mop_ds_remaining to length(body)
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

    to build_page(options)
        if not is_record(options) then
            _mop_fail("build_page options must be a record")
        end
        for each mop_bp_key in keys(options)
            if not (mop_bp_key is in OGG_BUILD_PAGE_KEYS) then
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
            set mop_bp_segments to _mop_derive_segments(mop_bp_body, mop_bp_end_packet)
        end
        if length(mop_bp_segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment count " + to_text(length(mop_bp_segments)) + " exceeds " + to_text(OGG_MAX_SEGMENTS))
        end
        set mop_bp_granule to _mop_granule_bytes(_mop_alias(options, ["granule_position", "granule", "granulepos"], "granule_position", 0))
        set mop_bp_serial to _mop_uint_bytes(_mop_alias(options, ["serial", "serial_number", "stream_serial", "stream_serial_number"], "serial", 0), 4, "serial")
        set mop_bp_sequence to _mop_uint_bytes(_mop_alias(options, ["sequence", "sequence_number", "page_sequence", "page_sequence_number", "seq"], "sequence", 0), 4, "sequence")
        set mop_bp_page to []
        for each mop_bp_capture_byte in OGG_CAPTURE
            append("mop_bp_page", mop_bp_capture_byte)
        end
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
        set mop_bp_checksum to _mop_crc_update(0, _mop_zero_checksum(mop_bp_page))
        give back _mop_splice_checksum(mop_bp_page, mop_bp_checksum)
    end

    export is_ogg_page, compute_crc32, validate_crc, validate_crc_chunks
    export lacing_segments, page_lacing
    export parse_page_header, parse_page, build_page
end
