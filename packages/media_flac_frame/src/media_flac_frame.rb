// media_flac_frame - pure Redblue FLAC frame header parser and CRC helpers.
//
// The parser follows the FLAC bitstream format (RFC 9639 and the Xiph.Org FLAC
// reference implementation) for frame headers: the 14-bit sync code, reserved
// bit, blocking strategy, block-size code, sample-rate code, channel
// assignment, sample-size code, and the UTF-8-coded frame or sample number.
// It validates the header CRC-8 and exposes CRC-16 verification for a complete
// frame. All input is treated as bytes: text is UTF-8 encoded and byte lists
// are checked element by element. There are no host FFI shims or dependencies.
module media_flac_frame
    constant MFF_SYNC_CODE to 16382
    constant MFF_SYNC_FIRST to 255
    constant MFF_SYNC_SECOND_FIXED to 248
    constant MFF_SYNC_SECOND_VARIABLE to 249
    constant MFF_MAX_INPUT_BYTES to 1048576
    constant MFF_MAX_UTF8_NUMBER to 68719476735
    constant MFF_MAX_FIXED_FRAME_NUMBER to 2147483647
    constant MFF_UTF8_SEVEN_MIN to 2147483648
    constant MFF_MAX_KEY_LENGTH to 64
    constant MFF_UNSAFE_KEY_PATTERN to "\u005c" + "p" + "{" + "C" + "}|" + "\u005c" + "p" + "{" + "Z" + "}|" + "\u005c" + "p" + "{" + "Default_Ignorable_Code_Point" + "}|\u2800"
    set _mff_crc8_table_cache to []
    set _mff_crc16_table_cache to []
    set _mff_xor_nibble_table_cache to []

    to _mff_fail(reason)
        assert(no, "media_flac_frame: " + reason)
        give back nothing
    end

    to _mff_error(code, message)
        give back {ok: no, valid: no, error_code: code, code: code, error: message, reason: message, message: message}
    end

    to _mff_unsafe_key_char(char)
        if char is "'" or char is "[" or char is "]" then
            give back yes
        end
        if regex.is_match(char, MFF_UNSAFE_KEY_PATTERN) then
            give back yes
        end
        give back no
    end

    to _mff_safe_key(key)
        if not is_text(key) then
            give back "<non-text-key>"
        end
        set mff_sk_parts to []
        set mff_sk_bytes to 0
        set mff_sk_index to 0
        set mff_sk_size to length(key)
        set mff_sk_truncated to no
        while mff_sk_index < mff_sk_size
            set mff_sk_char to text.slice(key, mff_sk_index, 1)
            set mff_sk_codes to bytes.from_text(mff_sk_char)
            set mff_sk_char_bytes to length(mff_sk_codes)
            if mff_sk_char_bytes is 0 then
                set mff_sk_index to mff_sk_index + 1
            else if mff_sk_bytes + mff_sk_char_bytes > MFF_MAX_KEY_LENGTH then
                set mff_sk_truncated to yes
                set mff_sk_index to mff_sk_size
            else
                set mff_sk_code to mff_sk_codes[0]
                if mff_sk_char_bytes is 2 then
                    set mff_sk_code to (mff_sk_codes[0] - 192) * 64 + (mff_sk_codes[1] - 128)
                else if mff_sk_char_bytes is 3 then
                    set mff_sk_code to (mff_sk_codes[0] - 224) * 4096 + (mff_sk_codes[1] - 128) * 64 + (mff_sk_codes[2] - 128)
                else if mff_sk_char_bytes is 4 then
                    set mff_sk_code to (mff_sk_codes[0] - 240) * 262144 + (mff_sk_codes[1] - 128) * 4096 + (mff_sk_codes[2] - 128) * 64 + (mff_sk_codes[3] - 128)
                end
                if _mff_unsafe_key_char(mff_sk_char) is yes then
                    set mff_sk_parts to push(mff_sk_parts, "?")
                    set mff_sk_bytes to mff_sk_bytes + 1
                else
                    set mff_sk_parts to push(mff_sk_parts, mff_sk_char)
                    set mff_sk_bytes to mff_sk_bytes + mff_sk_char_bytes
                end
                set mff_sk_index to mff_sk_index + 1
            end
        end
        if mff_sk_truncated is yes then
            set mff_sk_parts to push(mff_sk_parts, "...(truncated)")
        end
        give back text.join(mff_sk_parts, "")
    end

    to _mff_is_finite(value)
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

    to _mff_is_whole(value)
        if not _mff_is_finite(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    to _mff_is_byte(value)
        if not _mff_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _mff_text_over_byte_cap(value)
        set mff_tobc_total to 0
        set mff_tobc_index to 0
        set mff_tobc_size to length(value)
        while mff_tobc_index < mff_tobc_size
            set mff_tobc_count to 8192
            if mff_tobc_index + mff_tobc_count > mff_tobc_size then
                set mff_tobc_count to mff_tobc_size - mff_tobc_index
            end
            set mff_tobc_chunk to text.slice(value, mff_tobc_index, mff_tobc_count)
            set mff_tobc_total to mff_tobc_total + length(bytes.from_text(mff_tobc_chunk))
            if mff_tobc_total > MFF_MAX_INPUT_BYTES then
                give back yes
            end
            set mff_tobc_index to mff_tobc_index + mff_tobc_count
        end
        give back no
    end

    to _mff_try_bytes(value, label)
        if is_text(value) then
            if length(value) > MFF_MAX_INPUT_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: label + " must be at most " + to_text(MFF_MAX_INPUT_BYTES) + " bytes"}
            end
            if _mff_text_over_byte_cap(value) then
                give back {ok: no, data: [], error_code: "too_large", error: label + " must be at most " + to_text(MFF_MAX_INPUT_BYTES) + " bytes"}
            end
            set mff_tb_data to bytes.from_text(value)
            give back {ok: yes, data: mff_tb_data, error_code: "", error: ""}
        end
        if not is_list(value) then
            give back {ok: no, data: [], error_code: "bad_type", error: label + " must be text or a list of byte values"}
        end
        if length(value) > MFF_MAX_INPUT_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: label + " must be at most " + to_text(MFF_MAX_INPUT_BYTES) + " bytes"}
        end
        set mff_tb_needs_copy to no
        set mff_tb_index to 0
        set mff_tb_stop to length(value)
        while mff_tb_index < mff_tb_stop
            set mff_tb_chunk_end to mff_tb_index + 65536
            if mff_tb_chunk_end > mff_tb_stop then
                set mff_tb_chunk_end to mff_tb_stop
            end
            while mff_tb_index < mff_tb_chunk_end
                set mff_tb_item to value[mff_tb_index]
                if not _mff_is_byte(mff_tb_item) then
                    give back {ok: no, data: [], error_code: "bad_type", error: label + " byte at index " + to_text(mff_tb_index) + " must be a whole number from 0 to 255"}
                end
                if mff_tb_item is not math.floor(mff_tb_item) then
                    set mff_tb_needs_copy to yes
                end
                set mff_tb_index to mff_tb_index + 1
            end
        end
        if mff_tb_needs_copy is no then
            give back {ok: yes, data: value, error_code: "", error: ""}
        end
        // Build a canonicalized copy only when whole-valued floats were supplied;
        // plain integer lists stay alias-free because Redblue lists are values.
        set mff_tb_copy to []
        set mff_tb_index to 0
        while mff_tb_index < mff_tb_stop
            set mff_tb_copy to push(mff_tb_copy, math.floor(value[mff_tb_index]))
            set mff_tb_index to mff_tb_index + 1
        end
        give back {ok: yes, data: mff_tb_copy, error_code: "", error: ""}
    end

    to _mff_bytes(value, label)
        set mff_b_conv to _mff_try_bytes(value, label)
        if mff_b_conv.ok is no then
            _mff_fail("[" + mff_b_conv.error_code + "] " + mff_b_conv.error)
        end
        give back mff_b_conv.data
    end

    to _mff_slice(data, start, stop)
        set mff_s_out to []
        set mff_s_index to start
        while mff_s_index < stop and mff_s_index < length(data)
            set mff_s_out to push(mff_s_out, data[mff_s_index])
            set mff_s_index to mff_s_index + 1
        end
        give back mff_s_out
    end

    to _mff_try_offset(value, label, fallback)
        if value is nothing then
            give back {ok: yes, value: fallback, error_code: "", error: ""}
        end
        if not _mff_is_whole(value) then
            give back {ok: no, value: fallback, error_code: "bad_offset", error: "[" + label + "] must be a whole number"}
        end
        if value < 0 then
            give back {ok: no, value: fallback, error_code: "bad_offset", error: "[" + label + "] must not be negative"}
        end
        give back {ok: yes, value: math.floor(value), error_code: "", error: ""}
    end

    to _mff_offset(value, label, fallback)
        set mff_off_result to _mff_try_offset(value, label, fallback)
        if mff_off_result.ok is no then
            _mff_fail("[" + mff_off_result.error_code + "] " + mff_off_result.error)
        end
        give back mff_off_result.value
    end

    to _mff_xor8_slow(left, right)
        set mff_x8_left to left
        set mff_x8_right to right
        set mff_x8_result to 0
        set mff_x8_place to 1
        set mff_x8_step to 0
        while mff_x8_step < 8
            if mff_x8_left % 2 is not mff_x8_right % 2 then
                set mff_x8_result to mff_x8_result + mff_x8_place
            end
            set mff_x8_left to math.floor(mff_x8_left / 2)
            set mff_x8_right to math.floor(mff_x8_right / 2)
            set mff_x8_place to mff_x8_place * 2
            set mff_x8_step to mff_x8_step + 1
        end
        give back mff_x8_result
    end

    to _mff_xor_nibble_table()
        if length(_mff_xor_nibble_table_cache) is 0 then
            set mff_xnt_table to []
            set mff_xnt_left to 0
            while mff_xnt_left < 16
                set mff_xnt_right to 0
                while mff_xnt_right < 16
                    set mff_xnt_table to push(mff_xnt_table, _mff_xor8_slow(mff_xnt_left, mff_xnt_right))
                    set mff_xnt_right to mff_xnt_right + 1
                end
                set mff_xnt_left to mff_xnt_left + 1
            end
            set _mff_xor_nibble_table_cache to mff_xnt_table
        end
        give back _mff_xor_nibble_table_cache
    end

    to _mff_xor8_with(table, left, right)
        set mff_x8w_high to table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set mff_x8w_low to table[(left % 16) * 16 + (right % 16)]
        give back mff_x8w_high * 16 + mff_x8w_low
    end

    to _mff_xor8(left, right)
        give back _mff_xor8_with(_mff_xor_nibble_table(), left, right)
    end

    to _mff_xor16(left, right)
        give back _mff_xor8(left % 256, right % 256) + _mff_xor8(math.floor(left / 256) % 256, math.floor(right / 256) % 256) * 256
    end

    to _mff_crc8_table()
        if length(_mff_crc8_table_cache) is 0 then
            set mff_c8_table to []
            set mff_c8_entry to 0
            while mff_c8_entry < 256
                set mff_c8_value to mff_c8_entry
                set mff_c8_bit to 0
                while mff_c8_bit < 8
                    if mff_c8_value >= 128 then
                        set mff_c8_value to _mff_xor8((mff_c8_value * 2) % 256, 7)
                    else
                        set mff_c8_value to (mff_c8_value * 2) % 256
                    end
                    set mff_c8_bit to mff_c8_bit + 1
                end
                set mff_c8_table to push(mff_c8_table, mff_c8_value)
                set mff_c8_entry to mff_c8_entry + 1
            end
            set _mff_crc8_table_cache to mff_c8_table
        end
        give back _mff_crc8_table_cache
    end

    to _mff_crc16_table()
        if length(_mff_crc16_table_cache) is 0 then
            set mff_c16_table to []
            set mff_c16_entry to 0
            while mff_c16_entry < 256
                set mff_c16_value to mff_c16_entry * 256
                set mff_c16_bit to 0
                while mff_c16_bit < 8
                    if mff_c16_value >= 32768 then
                        set mff_c16_value to _mff_xor16((mff_c16_value * 2) % 65536, 32773)
                    else
                        set mff_c16_value to (mff_c16_value * 2) % 65536
                    end
                    set mff_c16_bit to mff_c16_bit + 1
                end
                set mff_c16_table to push(mff_c16_table, mff_c16_value)
                set mff_c16_entry to mff_c16_entry + 1
            end
            set _mff_crc16_table_cache to mff_c16_table
        end
        give back _mff_crc16_table_cache
    end

    to _mff_crc8_range(crc, data, start, stop)
        set mff_c8r_value to crc
        set mff_c8r_table to _mff_crc8_table()
        set mff_c8r_xor_table to _mff_xor_nibble_table()
        set mff_c8r_index to start
        while mff_c8r_index < stop
            set mff_c8r_chunk_end to mff_c8r_index + 65536
            if mff_c8r_chunk_end > stop then
                set mff_c8r_chunk_end to stop
            end
            while mff_c8r_index < mff_c8r_chunk_end
                set mff_c8r_byte to data[mff_c8r_index]
                set mff_c8r_value to mff_c8r_table[_mff_xor8_with(mff_c8r_xor_table, mff_c8r_value, mff_c8r_byte)]
                set mff_c8r_index to mff_c8r_index + 1
            end
        end
        give back mff_c8r_value
    end

    to _mff_crc16_range(crc, data, start, stop)
        set mff_c16r_value to crc
        set mff_c16r_table to _mff_crc16_table()
        set mff_c16r_xor_table to _mff_xor_nibble_table()
        set mff_c16r_index to start
        while mff_c16r_index < stop
            set mff_c16r_chunk_end to mff_c16r_index + 65536
            if mff_c16r_chunk_end > stop then
                set mff_c16r_chunk_end to stop
            end
            while mff_c16r_index < mff_c16r_chunk_end
                set mff_c16r_byte to data[mff_c16r_index]
                set mff_c16r_lookup to _mff_xor8_with(mff_c16r_xor_table, math.floor(mff_c16r_value / 256) % 256, mff_c16r_byte)
                set mff_c16r_entry to mff_c16r_table[mff_c16r_lookup]
                set mff_c16r_high to _mff_xor8_with(mff_c16r_xor_table, mff_c16r_value % 256, math.floor(mff_c16r_entry / 256))
                set mff_c16r_value to mff_c16r_high * 256 + (mff_c16r_entry % 256)
                set mff_c16r_index to mff_c16r_index + 1
            end
        end
        give back mff_c16r_value
    end

    to _mff_try_crc_range(value, offset, count, label)
        set mff_tcr_conv to _mff_try_bytes(value, label)
        if mff_tcr_conv.ok is no then
            give back {ok: no, data: [], start: 0, stop: 0, error_code: mff_tcr_conv.error_code, error: mff_tcr_conv.error}
        end
        set mff_tcr_offset to _mff_try_offset(offset, "offset", 0)
        if mff_tcr_offset.ok is no then
            give back {ok: no, data: [], start: 0, stop: 0, error_code: mff_tcr_offset.error_code, error: mff_tcr_offset.error}
        end
        set mff_tcr_start to mff_tcr_offset.value
        if mff_tcr_start > length(mff_tcr_conv.data) then
            give back {ok: no, data: [], start: 0, stop: 0, error_code: "bad_offset", error: "offset is beyond the end of the input"}
        end
        set mff_tcr_stop to length(mff_tcr_conv.data)
        if count is not nothing then
            if not _mff_is_whole(count) then
                give back {ok: no, data: [], start: 0, stop: 0, error_code: "bad_count", error: "count must be a whole number"}
            end
            if count < 0 then
                give back {ok: no, data: [], start: 0, stop: 0, error_code: "bad_count", error: "count must not be negative"}
            end
            set mff_tcr_stop to mff_tcr_start + math.floor(count)
            if mff_tcr_stop > length(mff_tcr_conv.data) then
                give back {ok: no, data: [], start: 0, stop: 0, error_code: "bad_count", error: "count extends beyond the end of the input"}
            end
        end
        give back {ok: yes, data: mff_tcr_conv.data, start: mff_tcr_start, stop: mff_tcr_stop, error_code: "", error: ""}
    end

    to _mff_crc_range(value, offset, count, label)
        set mff_cr_result to _mff_try_crc_range(value, offset, count, label)
        if mff_cr_result.ok is no then
            _mff_fail("[" + mff_cr_result.error_code + "] " + mff_cr_result.error)
        end
        give back {start: mff_cr_result.start, stop: mff_cr_result.stop, data: mff_cr_result.data}
    end

    to crc8(value, offset, count)
        set mff_c8_data to _mff_crc_range(value, offset, count, "CRC-8 data")
        give back _mff_crc8_range(0, mff_c8_data.data, mff_c8_data.start, mff_c8_data.stop)
    end

    to crc16(value, offset, count)
        set mff_c16_data to _mff_crc_range(value, offset, count, "CRC-16 data")
        give back _mff_crc16_range(0, mff_c16_data.data, mff_c16_data.start, mff_c16_data.stop)
    end

    to try_crc8(value, offset, count)
        set mff_tc8_range to _mff_try_crc_range(value, offset, count, "CRC-8 data")
        if mff_tc8_range.ok is no then
            give back {ok: no, valid: no, value: 0, crc: 0, crc8: 0, error_code: mff_tc8_range.error_code, code: mff_tc8_range.error_code, error: mff_tc8_range.error, reason: mff_tc8_range.error, message: mff_tc8_range.error}
        end
        set mff_tc8_value to _mff_crc8_range(0, mff_tc8_range.data, mff_tc8_range.start, mff_tc8_range.stop)
        give back {ok: yes, valid: yes, value: mff_tc8_value, crc: mff_tc8_value, crc8: mff_tc8_value, error_code: "", code: "", error: "", reason: "", message: ""}
    end

    to try_crc16(value, offset, count)
        set mff_tc16_range to _mff_try_crc_range(value, offset, count, "CRC-16 data")
        if mff_tc16_range.ok is no then
            give back {ok: no, valid: no, value: 0, crc: 0, crc16: 0, error_code: mff_tc16_range.error_code, code: mff_tc16_range.error_code, error: mff_tc16_range.error, reason: mff_tc16_range.error, message: mff_tc16_range.error}
        end
        set mff_tc16_value to _mff_crc16_range(0, mff_tc16_range.data, mff_tc16_range.start, mff_tc16_range.stop)
        give back {ok: yes, valid: yes, value: mff_tc16_value, crc: mff_tc16_value, crc16: mff_tc16_value, error_code: "", code: "", error: "", reason: "", message: ""}
    end

    to _mff_utf8_at(data, start)
        give back _mff_utf8_at_max(data, start, MFF_MAX_UTF8_NUMBER)
    end

    to _mff_utf8_at_max(data, start, max_value)
        if start < 0 or start > length(data) then
            give back _mff_error("bad_offset", "FLAC UTF-8 coded number offset is outside the input at byte " + to_text(start))
        end
        if start is length(data) then
            give back _mff_error("truncated_number", "FLAC UTF-8 coded number is truncated at byte " + to_text(start))
        end
        set mff_u8_first to data[start]
        if mff_u8_first < 128 then
            give back {ok: yes, valid: yes, value: mff_u8_first, next: start + 1, size: 1, start: start, end_offset: start + 1, error_code: "", error: "", code: "", reason: "", message: ""}
        end
        if mff_u8_first >= 128 and mff_u8_first <= 191 then
            give back _mff_error("invalid_utf8", "FLAC UTF-8 coded number begins with a continuation byte " + to_text(mff_u8_first) + " at byte " + to_text(start))
        end
        if mff_u8_first is 255 then
            give back _mff_error("invalid_utf8", "FLAC UTF-8 coded number begins with 0xFF at byte " + to_text(start))
        end
        set mff_u8_size to 0
        set mff_u8_prefix to 0
        set mff_u8_minimum to 0
        if mff_u8_first >= 192 and mff_u8_first <= 223 then
            set mff_u8_size to 2
            set mff_u8_prefix to 192
            set mff_u8_minimum to 128
        else if mff_u8_first >= 224 and mff_u8_first <= 239 then
            set mff_u8_size to 3
            set mff_u8_prefix to 224
            set mff_u8_minimum to 2048
        else if mff_u8_first >= 240 and mff_u8_first <= 247 then
            set mff_u8_size to 4
            set mff_u8_prefix to 240
            set mff_u8_minimum to 65536
        else if mff_u8_first >= 248 and mff_u8_first <= 251 then
            set mff_u8_size to 5
            set mff_u8_prefix to 248
            set mff_u8_minimum to 2097152
        else if mff_u8_first >= 252 and mff_u8_first <= 253 then
            set mff_u8_size to 6
            set mff_u8_prefix to 252
            set mff_u8_minimum to 67108864
        else
            set mff_u8_size to 7
            set mff_u8_prefix to 254
            set mff_u8_minimum to MFF_UTF8_SEVEN_MIN
        end
        if length(data) - start < mff_u8_size then
            give back _mff_error("truncated_number", "FLAC UTF-8 coded number needs " + to_text(mff_u8_size) + " bytes at byte " + to_text(start) + " but the input ends early")
        end
        set mff_u8_value to mff_u8_first - mff_u8_prefix
        set mff_u8_index to 1
        while mff_u8_index < mff_u8_size
            set mff_u8_byte to data[start + mff_u8_index]
            if mff_u8_byte < 128 or mff_u8_byte > 191 then
                give back _mff_error("invalid_utf8", "FLAC UTF-8 coded number has an invalid continuation byte " + to_text(mff_u8_byte) + " at byte " + to_text(start + mff_u8_index))
            end
            set mff_u8_value to mff_u8_value * 64 + (mff_u8_byte - 128)
            set mff_u8_index to mff_u8_index + 1
        end
        if mff_u8_value < mff_u8_minimum then
            give back _mff_error("overlong_utf8", "FLAC UTF-8 coded number uses an overlong " + to_text(mff_u8_size) + "-byte encoding at byte " + to_text(start))
        end
        if mff_u8_value > max_value then
            if max_value is MFF_MAX_FIXED_FRAME_NUMBER then
                give back _mff_error("invalid_utf8", "FLAC fixed-blocking frame number exceeds 31 bits at byte " + to_text(start))
            end
            give back _mff_error("invalid_utf8", "FLAC UTF-8 coded number exceeds 36 bits at byte " + to_text(start))
        end
        give back {ok: yes, valid: yes, value: mff_u8_value, next: start + mff_u8_size, size: mff_u8_size, start: start, end_offset: start + mff_u8_size, error_code: "", error: "", code: "", reason: "", message: ""}
    end

    to decode_utf8_number(value, offset)
        set mff_dun_data to _mff_bytes(value, "FLAC UTF-8 coded number")
        set mff_dun_start to _mff_offset(offset, "offset", 0)
        set mff_dun_result to _mff_utf8_at(mff_dun_data, mff_dun_start)
        if mff_dun_result.ok is no then
            _mff_fail("[" + mff_dun_result.error_code + "] " + mff_dun_result.error)
        end
        give back mff_dun_result.value
    end

    to decode_utf8_number_at(value, offset)
        set mff_dua_conv to _mff_try_bytes(value, "FLAC UTF-8 coded number")
        if mff_dua_conv.ok is no then
            give back _mff_error(mff_dua_conv.error_code, mff_dua_conv.error)
        end
        set mff_dua_offset to _mff_try_offset(offset, "offset", 0)
        if mff_dua_offset.ok is no then
            give back _mff_error(mff_dua_offset.error_code, mff_dua_offset.error)
        end
        give back _mff_utf8_at(mff_dua_conv.data, mff_dua_offset.value)
    end

    to _mff_block_size_from_code(code)
        if code is 1 then
            give back 192
        end
        if code >= 2 and code <= 5 then
            set mff_bs_value to 576
            set mff_bs_step to 0
            while mff_bs_step < code - 2
                set mff_bs_value to mff_bs_value * 2
                set mff_bs_step to mff_bs_step + 1
            end
            give back mff_bs_value
        end
        if code >= 8 and code <= 15 then
            set mff_bs_value to 256
            set mff_bs_step to 0
            while mff_bs_step < code - 8
                set mff_bs_value to mff_bs_value * 2
                set mff_bs_step to mff_bs_step + 1
            end
            give back mff_bs_value
        end
        give back nothing
    end

    to _mff_frame_sample_count_known_keys()
        give back ["block_size_code", "blocksize_code", "size_code", "code", "block_size_minus_one", "extra", "value", "raw", "offset_value", "block_size"]
    end

    to _mff_try_frame_sample_count_record(record)
        set mff_fsc_keys to keys(record)
        set mff_fsc_known to _mff_frame_sample_count_known_keys()
        for each mff_fsc_key in mff_fsc_keys
            if mff_fsc_key is in mff_fsc_known then
                set mff_fsc_known to mff_fsc_known
            else
                give back {ok: no, parts: nothing, error_code: "bad_block_size_record", error: "'" + _mff_safe_key(mff_fsc_key) + "' is not a supported block size record field"}
            end
        end
        set mff_fsc_code_key to nothing
        set mff_fsc_code to nothing
        for each mff_fsc_name in ["block_size_code", "blocksize_code", "size_code", "code"]
            if mff_fsc_name is in mff_fsc_keys then
                if mff_fsc_code_key is not nothing then
                    give back {ok: no, parts: nothing, error_code: "ambiguous_block_size_record", error: "block size code aliases '" + mff_fsc_code_key + "' and '" + mff_fsc_name + "' cannot be combined"}
                end
                set mff_fsc_code_key to mff_fsc_name
                set mff_fsc_code to collections.field(record, mff_fsc_name)
            end
        end
        set mff_fsc_extra_key to nothing
        set mff_fsc_extra to nothing
        for each mff_fsc_name in ["block_size_minus_one", "extra", "value", "raw", "offset_value"]
            if mff_fsc_name is in mff_fsc_keys then
                if mff_fsc_extra_key is not nothing then
                    give back {ok: no, parts: nothing, error_code: "ambiguous_block_size_record", error: "block size extra aliases '" + mff_fsc_extra_key + "' and '" + mff_fsc_name + "' cannot be combined"}
                end
                set mff_fsc_extra_key to mff_fsc_name
                set mff_fsc_extra to collections.field(record, mff_fsc_name)
            end
        end
        if "block_size" is in mff_fsc_keys then
            if mff_fsc_code_key is not nothing or mff_fsc_extra_key is not nothing then
                give back {ok: no, parts: nothing, error_code: "ambiguous_block_size_record", error: "block_size cannot be combined with block size code or extra aliases"}
            end
            give back {ok: yes, parts: {code: nothing, extra: nothing, direct: collections.field(record, "block_size"), has_direct: yes}, error_code: "", error: ""}
        end
        give back {ok: yes, parts: {code: mff_fsc_code, extra: mff_fsc_extra, direct: nothing, has_direct: no}, error_code: "", error: ""}
    end

    to _mff_fsc_value(value)
        give back {ok: yes, valid: yes, value: value, error_code: "", code: "", error: "", reason: "", message: ""}
    end

    to _mff_try_frame_sample_count(block_size_code, extra, beyond)
        if beyond is not nothing then
            give back _mff_error("bad_block_size_arguments", "too many arguments")
        end
        set mff_fsc_code to block_size_code
        set mff_fsc_extra to extra
        if is_record(block_size_code) then
            if extra is not nothing then
                give back _mff_error("mixed_block_size_arguments", "record and positional block-size arguments cannot be combined")
            end
            set mff_fsc_parts_result to _mff_try_frame_sample_count_record(block_size_code)
            if mff_fsc_parts_result.ok is no then
                give back _mff_error(mff_fsc_parts_result.error_code, mff_fsc_parts_result.error)
            end
            set mff_fsc_parts to mff_fsc_parts_result.parts
            if mff_fsc_parts.has_direct is yes then
                if not _mff_is_whole(mff_fsc_parts.direct) then
                    give back _mff_error("bad_block_size", "block_size must be a whole number")
                end
                set mff_fsc_direct to math.floor(mff_fsc_parts.direct)
                if mff_fsc_direct < 1 or mff_fsc_direct > 65535 then
                    give back _mff_error("bad_block_size", "block_size must be between 1 and 65535")
                end
                give back _mff_fsc_value(mff_fsc_direct)
            end
            set mff_fsc_code to mff_fsc_parts.code
            set mff_fsc_extra to mff_fsc_parts.extra
        end
        if mff_fsc_code is nothing then
            give back _mff_error("bad_block_size_code", "block size code is required")
        end
        if not _mff_is_whole(mff_fsc_code) then
            give back _mff_error("bad_block_size_code", "block size code must be a whole number")
        end
        set mff_fsc_code to math.floor(mff_fsc_code)
        if mff_fsc_code < 0 or mff_fsc_code > 15 then
            give back _mff_error("bad_block_size_code", "block size code must be between 0 and 15")
        end
        if mff_fsc_code is 0 then
            give back _mff_error("reserved_block_size", "block size code 0 is reserved")
        end
        if mff_fsc_extra is not nothing and mff_fsc_code is not 6 and mff_fsc_code is not 7 then
            give back _mff_error("bad_block_size", "block size code " + to_text(mff_fsc_code) + " does not take a block size payload")
        end
        if mff_fsc_code is 6 then
            if mff_fsc_extra is nothing then
                give back _mff_error("missing_block_size", "block size code 6 requires an 8-bit (block size - 1) value")
            end
            if not _mff_is_whole(mff_fsc_extra) then
                give back _mff_error("bad_block_size", "block size code 6 value must be a whole number")
            end
            set mff_fsc_extra to math.floor(mff_fsc_extra)
            if mff_fsc_extra < 0 or mff_fsc_extra > 255 then
                give back _mff_error("bad_block_size", "block size code 6 value must be between 0 and 255")
            end
            give back _mff_fsc_value(mff_fsc_extra + 1)
        end
        if mff_fsc_code is 7 then
            if mff_fsc_extra is nothing then
                give back _mff_error("missing_block_size", "block size code 7 requires a 16-bit (block size - 1) value")
            end
            if not _mff_is_whole(mff_fsc_extra) then
                give back _mff_error("bad_block_size", "block size code 7 value must be a whole number")
            end
            set mff_fsc_extra to math.floor(mff_fsc_extra)
            if mff_fsc_extra < 0 or mff_fsc_extra > 65534 then
                give back _mff_error("bad_block_size", "block size code 7 value must be between 0 and 65534")
            end
            give back _mff_fsc_value(mff_fsc_extra + 1)
        end
        give back _mff_fsc_value(_mff_block_size_from_code(mff_fsc_code))
    end

    to frame_sample_count(block_size_code, extra, beyond)
        set mff_fsc_result to _mff_try_frame_sample_count(block_size_code, extra, beyond)
        if mff_fsc_result.ok is no then
            _mff_fail("[" + mff_fsc_result.error_code + "] " + mff_fsc_result.error)
        end
        give back mff_fsc_result.value
    end

    to try_frame_sample_count(block_size_code, extra, beyond)
        give back _mff_try_frame_sample_count(block_size_code, extra, beyond)
    end

    to _mff_channel_info(code)
        if code >= 0 and code <= 7 then
            set mff_ci_channels to code + 1
            set mff_ci_mode to "independent"
            if mff_ci_channels is 1 then
                set mff_ci_mode to "mono"
            else if mff_ci_channels is 2 then
                set mff_ci_mode to "stereo"
            end
            give back {ok: yes, channels: mff_ci_channels, mode: mff_ci_mode, stereo: no, left_side: no, right_side: no, mid_side: no, error_code: "", error: ""}
        end
        if code is 8 then
            give back {ok: yes, channels: 2, mode: "left_side", stereo: yes, left_side: yes, right_side: no, mid_side: no, error_code: "", error: ""}
        end
        if code is 9 then
            give back {ok: yes, channels: 2, mode: "right_side", stereo: yes, left_side: no, right_side: yes, mid_side: no, error_code: "", error: ""}
        end
        if code is 10 then
            give back {ok: yes, channels: 2, mode: "mid_side", stereo: yes, left_side: no, right_side: no, mid_side: yes, error_code: "", error: ""}
        end
        give back _mff_error("reserved_channel", "FLAC channel assignment code " + to_text(code) + " is reserved")
    end

    to _mff_sample_size_info(code)
        if code is 0 then
            give back {ok: yes, bits: nothing, from_streaminfo: yes, error_code: "", error: ""}
        end
        if code is 1 then
            give back {ok: yes, bits: 8, from_streaminfo: no, error_code: "", error: ""}
        end
        if code is 2 then
            give back {ok: yes, bits: 12, from_streaminfo: no, error_code: "", error: ""}
        end
        if code is 3 then
            give back _mff_error("reserved_sample_size", "FLAC sample size code 3 is reserved")
        end
        if code is 4 then
            give back {ok: yes, bits: 16, from_streaminfo: no, error_code: "", error: ""}
        end
        if code is 5 then
            give back {ok: yes, bits: 20, from_streaminfo: no, error_code: "", error: ""}
        end
        if code is 6 then
            give back {ok: yes, bits: 24, from_streaminfo: no, error_code: "", error: ""}
        end
        if code is 7 then
            give back {ok: yes, bits: 32, from_streaminfo: no, error_code: "", error: ""}
        end
        give back _mff_error("reserved_sample_size", "FLAC sample size code " + to_text(code) + " is reserved")
    end

    to _mff_sample_rate_from_code(code)
        if code is 1 then
            give back 88200
        end
        if code is 2 then
            give back 176400
        end
        if code is 3 then
            give back 192000
        end
        if code is 4 then
            give back 8000
        end
        if code is 5 then
            give back 16000
        end
        if code is 6 then
            give back 22050
        end
        if code is 7 then
            give back 24000
        end
        if code is 8 then
            give back 32000
        end
        if code is 9 then
            give back 44100
        end
        if code is 10 then
            give back 48000
        end
        if code is 11 then
            give back 96000
        end
        give back nothing
    end

    to _mff_try_yes_no(value, label, fallback)
        if value is yes or value is no then
            give back {ok: yes, value: value, error_code: "", error: ""}
        end
        give back {ok: no, value: fallback, error_code: "bad_options", error: "[" + label + "] must be yes or no"}
    end

    to _mff_yes_no(value, label, fallback)
        set mff_yn_result to _mff_try_yes_no(value, label, fallback)
        if mff_yn_result.ok is no then
            _mff_fail("[" + mff_yn_result.error_code + "] " + mff_yn_result.error)
        end
        give back mff_yn_result.value
    end

    to _mff_option_known_keys()
        give back ["offset", "verify_crc8", "verify_crc", "verify", "verify_crc16", "verify_frame_crc16", "verify_frame", "frame_size"]
    end

    to _mff_try_apply_options(opts, source, seen)
        // Work on copies so an error return never exposes partially updated state.
        set mff_tao_opts to {offset: opts.offset, verify_crc8: opts.verify_crc8, verify_crc16: opts.verify_crc16, frame_size: opts.frame_size}
        set mff_tao_seen to {verify_crc8: no, verify_crc16: no, offset: no, frame_size: no, crc16_value: nothing}
        if seen is not nothing then
            set mff_tao_seen.verify_crc8 to seen.verify_crc8
            set mff_tao_seen.verify_crc16 to seen.verify_crc16
            set mff_tao_seen.offset to seen.offset
            set mff_tao_seen.frame_size to seen.frame_size
            set mff_tao_seen.crc16_value to seen.crc16_value
        end
        if not is_record(source) then
            give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "options must be a record"}
        end
        set mff_tao_keys to keys(source)
        set mff_tao_known to _mff_option_known_keys()
        for each mff_tao_key in mff_tao_keys
            if mff_tao_key is in mff_tao_known then
                set mff_tao_known to mff_tao_known
            else
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "[" + _mff_safe_key(mff_tao_key) + "] is not a supported option"}
            end
        end
        set mff_tao_crc8_names to []
        for each mff_tao_name in ["verify_crc8", "verify_crc", "verify"]
            if mff_tao_name is in mff_tao_keys then
                set mff_tao_crc8_names to push(mff_tao_crc8_names, mff_tao_name)
            end
        end
        if length(mff_tao_crc8_names) > 1 then
            give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting verify_crc8 aliases '" + mff_tao_crc8_names[0] + "' and '" + mff_tao_crc8_names[1] + "' cannot be combined"}
        end
        if length(mff_tao_crc8_names) is 1 then
            if mff_tao_seen.verify_crc8 is yes then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting verify_crc8 option '" + mff_tao_crc8_names[0] + "' is set by more than one options record"}
            end
            set mff_tao_seen.verify_crc8 to yes
        end
        set mff_tao_crc16_names to []
        for each mff_tao_name in ["verify_crc16", "verify_frame_crc16", "verify_frame"]
            if mff_tao_name is in mff_tao_keys then
                set mff_tao_crc16_names to push(mff_tao_crc16_names, mff_tao_name)
            end
        end
        if length(mff_tao_crc16_names) > 1 then
            give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting verify_crc16 aliases '" + mff_tao_crc16_names[0] + "' and '" + mff_tao_crc16_names[1] + "' cannot be combined"}
        end
        if length(mff_tao_crc16_names) is 1 then
            if mff_tao_seen.verify_crc16 is yes then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting verify_crc16 option '" + mff_tao_crc16_names[0] + "' is set by more than one options record"}
            end
            set mff_tao_crc16_key to mff_tao_crc16_names[0]
            set mff_tao_crc16_parts to _mff_try_yes_no(collections.field(source, mff_tao_crc16_key), mff_tao_crc16_key, nothing)
            if mff_tao_crc16_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_crc16_parts.error_code, error: mff_tao_crc16_parts.error}
            end
            if mff_tao_seen.crc16_value is not nothing and mff_tao_seen.crc16_value is not mff_tao_crc16_parts.value then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting verify_crc16 option '" + mff_tao_crc16_key + "' disagrees with the implicit frame_size CRC-16 setting"}
            end
            set mff_tao_seen.verify_crc16 to yes
            set mff_tao_seen.crc16_value to mff_tao_crc16_parts.value
            set mff_tao_opts.verify_crc16 to mff_tao_crc16_parts.value
        end
        if "offset" is in keys(source) then
            if mff_tao_seen.offset is yes then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting offset option 'offset' is set by more than one options record or positional argument"}
            end
            if source.offset is nothing then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_offset", error: "[offset] must be a whole number"}
            end
            set mff_tao_parts to _mff_try_offset(source.offset, "offset", 0)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_seen.offset to yes
            set mff_tao_opts.offset to mff_tao_parts.value
        end
        if "verify_crc8" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify_crc8, "verify_crc8", yes)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc8 to mff_tao_parts.value
        end
        if "verify_crc" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify_crc, "verify_crc", yes)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc8 to mff_tao_parts.value
        end
        if "verify" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify, "verify", yes)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc8 to mff_tao_parts.value
        end
        if "verify_crc16" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify_crc16, "verify_crc16", nothing)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc16 to mff_tao_parts.value
        end
        if "verify_frame_crc16" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify_frame_crc16, "verify_frame_crc16", nothing)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc16 to mff_tao_parts.value
        end
        if "verify_frame" is in keys(source) then
            set mff_tao_parts to _mff_try_yes_no(source.verify_frame, "verify_frame", nothing)
            if mff_tao_parts.ok is no then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: mff_tao_parts.error_code, error: mff_tao_parts.error}
            end
            set mff_tao_opts.verify_crc16 to mff_tao_parts.value
        end
        if "frame_size" is in keys(source) then
            if mff_tao_seen.frame_size is yes then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting frame_size option is set by more than one options record"}
            end
            if not _mff_is_whole(source.frame_size) then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_frame_size", error: "frame_size must be a whole number"}
            end
            if source.frame_size < 2 then
                give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_frame_size", error: "frame_size must be at least two bytes"}
            end
            if length(mff_tao_crc16_names) is 0 then
                if mff_tao_seen.crc16_value is no then
                    give back {ok: no, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "bad_options", error: "conflicting frame_size option implies CRC-16 verification but verify_crc16 was disabled by another options record"}
                end
                set mff_tao_seen.crc16_value to yes
                set mff_tao_opts.verify_crc16 to yes
            end
            set mff_tao_seen.frame_size to yes
            set mff_tao_opts.frame_size to math.floor(source.frame_size)
        end
        give back {ok: yes, opts: mff_tao_opts, seen: mff_tao_seen, error_code: "", error: ""}
    end

    to _mff_apply_options(opts, source)
        set mff_ao_result to _mff_try_apply_options(opts, source, nothing)
        if mff_ao_result.ok is no then
            _mff_fail("[" + mff_ao_result.error_code + "] " + mff_ao_result.error)
        end
        give back mff_ao_result.opts
    end

    to _mff_try_normalize_options(offset_or_options, options)
        set mff_no_opts to {offset: 0, verify_crc8: yes, verify_crc16: nothing, frame_size: nothing, ok: yes}
        set mff_no_seen to {verify_crc8: no, verify_crc16: no, offset: no, frame_size: no, crc16_value: nothing}
        if is_record(offset_or_options) then
            set mff_no_result to _mff_try_apply_options(mff_no_opts, offset_or_options, mff_no_seen)
            if mff_no_result.ok is no then
                give back {ok: no, opts: mff_no_opts, error_code: mff_no_result.error_code, error: mff_no_result.error}
            end
            set mff_no_opts to mff_no_result.opts
            set mff_no_seen to mff_no_result.seen
        else if offset_or_options is yes or offset_or_options is no then
            set mff_no_opts.verify_crc8 to offset_or_options
            set mff_no_seen.verify_crc8 to yes
        else if offset_or_options is not nothing then
            set mff_no_parts to _mff_try_offset(offset_or_options, "offset", 0)
            if mff_no_parts.ok is no then
                give back {ok: no, opts: mff_no_opts, error_code: mff_no_parts.error_code, error: mff_no_parts.error}
            end
            set mff_no_opts.offset to mff_no_parts.value
            set mff_no_seen.offset to yes
        end
        if is_record(options) then
            set mff_no_result to _mff_try_apply_options(mff_no_opts, options, mff_no_seen)
            if mff_no_result.ok is no then
                give back {ok: no, opts: mff_no_opts, error_code: mff_no_result.error_code, error: mff_no_result.error}
            end
            set mff_no_opts to mff_no_result.opts
            set mff_no_seen to mff_no_result.seen
        else if options is yes or options is no then
            if mff_no_seen.verify_crc8 is yes then
                give back {ok: no, opts: mff_no_opts, error_code: "bad_options", error: "conflicting verify_crc8 option is set by more than one options record or positional argument"}
            end
            set mff_no_opts.verify_crc8 to options
            set mff_no_seen.verify_crc8 to yes
        else if options is not nothing then
            give back {ok: no, opts: mff_no_opts, error_code: "bad_options", error: "options must be a record or yes/no"}
        end
        if mff_no_opts.verify_crc16 is yes then
            if mff_no_opts.frame_size is nothing then
                give back {ok: no, opts: mff_no_opts, error_code: "missing_frame_size", error: "frame_size is required when CRC-16 verification is requested"}
            end
        end
        if mff_no_opts.verify_crc16 is nothing then
            if mff_no_opts.frame_size is nothing then
                set mff_no_opts.verify_crc16 to no
            else
                set mff_no_opts.verify_crc16 to yes
            end
        end
        give back {ok: yes, opts: mff_no_opts, error_code: "", error: ""}
    end

    to _mff_normalize_options(offset_or_options, options)
        set mff_no_result to _mff_try_normalize_options(offset_or_options, options)
        if mff_no_result.ok is no then
            _mff_fail("[" + mff_no_result.error_code + "] " + mff_no_result.error)
        end
        give back mff_no_result.opts
    end

    to _mff_u16be(data, offset)
        give back data[offset] * 256 + data[offset + 1]
    end

    to _mff_parse_at(data, start, opts)
        if start < 0 or start > length(data) then
            give back _mff_error("bad_offset", "frame offset is outside the input")
        end
        if length(data) - start < 2 then
            give back _mff_error("truncated_header", "FLAC frame header requires at least two sync bytes")
        end
        set mff_ph_b0 to data[start]
        set mff_ph_b1 to data[start + 1]
        if mff_ph_b0 is not MFF_SYNC_FIRST then
            give back _mff_error("bad_sync", "invalid FLAC frame sync code: first byte is " + to_text(mff_ph_b0) + " instead of 255")
        end
        if mff_ph_b1 is not MFF_SYNC_SECOND_FIXED and mff_ph_b1 is not MFF_SYNC_SECOND_VARIABLE then
            if mff_ph_b1 is 250 or mff_ph_b1 is 251 then
                give back _mff_error("reserved_bit", "FLAC frame header reserved bit after the sync code must be zero")
            end
            give back _mff_error("bad_sync", "invalid FLAC frame sync code: second byte is " + to_text(mff_ph_b1) + " instead of 248 or 249")
        end
        if length(data) - start < 4 then
            give back _mff_error("truncated_header", "FLAC frame header requires four bytes before the coded number")
        end
        set mff_ph_blocking to mff_ph_b1 % 2
        set mff_ph_b2 to data[start + 2]
        set mff_ph_block_code to math.floor(mff_ph_b2 / 16)
        set mff_ph_rate_code to mff_ph_b2 % 16
        set mff_ph_b3 to data[start + 3]
        set mff_ph_channel_code to math.floor(mff_ph_b3 / 16)
        set mff_ph_size_code to math.floor(mff_ph_b3 / 2) % 8
        set mff_ph_reserved_low to mff_ph_b3 % 2
        if mff_ph_reserved_low is not 0 then
            give back _mff_error("reserved_bit", "FLAC frame header reserved bit in the channel/sample-size byte must be zero")
        end
        if mff_ph_block_code is 0 then
            give back _mff_error("reserved_block_size", "FLAC block size code 0 is reserved")
        end
        if mff_ph_rate_code is 15 then
            give back _mff_error("reserved_sample_rate", "FLAC sample rate code 15 is reserved")
        end
        set mff_ph_channels to _mff_channel_info(mff_ph_channel_code)
        if mff_ph_channels.ok is no then
            give back mff_ph_channels
        end
        set mff_ph_size to _mff_sample_size_info(mff_ph_size_code)
        if mff_ph_size.ok is no then
            give back mff_ph_size
        end
        set mff_ph_max_number to MFF_MAX_FIXED_FRAME_NUMBER
        if mff_ph_blocking is 1 then
            set mff_ph_max_number to MFF_MAX_UTF8_NUMBER
        end
        set mff_ph_number to _mff_utf8_at_max(data, start + 4, mff_ph_max_number)
        if mff_ph_number.ok is no then
            give back mff_ph_number
        end
        set mff_ph_pos to mff_ph_number.next
        set mff_ph_block_size to nothing
        if mff_ph_block_code is 6 then
            if mff_ph_pos >= length(data) then
                give back _mff_error("truncated_block_size", "FLAC block size code 6 needs one extra byte but the input ends early")
            end
            set mff_ph_block_size to data[mff_ph_pos] + 1
            set mff_ph_pos to mff_ph_pos + 1
        else if mff_ph_block_code is 7 then
            if length(data) - mff_ph_pos < 2 then
                give back _mff_error("truncated_block_size", "FLAC block size code 7 needs two extra bytes but the input ends early")
            end
            set mff_ph_block_size to _mff_u16be(data, mff_ph_pos) + 1
            set mff_ph_pos to mff_ph_pos + 2
        else
            set mff_ph_block_size to _mff_block_size_from_code(mff_ph_block_code)
        end
        if mff_ph_block_size > 65535 then
            give back _mff_error("bad_block_size", "FLAC block size " + to_text(mff_ph_block_size) + " exceeds the 65535 sample maximum")
        end
        set mff_ph_sample_rate to nothing
        set mff_ph_rate_from_streaminfo to no
        if mff_ph_rate_code is 0 then
            set mff_ph_rate_from_streaminfo to yes
        else if mff_ph_rate_code <= 11 then
            set mff_ph_sample_rate to _mff_sample_rate_from_code(mff_ph_rate_code)
        else if mff_ph_rate_code is 12 then
            if mff_ph_pos >= length(data) then
                give back _mff_error("truncated_sample_rate", "FLAC sample rate code 12 needs one extra byte but the input ends early")
            end
            set mff_ph_sample_rate to data[mff_ph_pos] * 1000
            set mff_ph_pos to mff_ph_pos + 1
        else if mff_ph_rate_code is 13 then
            if length(data) - mff_ph_pos < 2 then
                give back _mff_error("truncated_sample_rate", "FLAC sample rate code 13 needs two extra bytes but the input ends early")
            end
            set mff_ph_sample_rate to _mff_u16be(data, mff_ph_pos)
            set mff_ph_pos to mff_ph_pos + 2
        else if mff_ph_rate_code is 14 then
            if length(data) - mff_ph_pos < 2 then
                give back _mff_error("truncated_sample_rate", "FLAC sample rate code 14 needs two extra bytes but the input ends early")
            end
            set mff_ph_sample_rate to _mff_u16be(data, mff_ph_pos) * 10
            set mff_ph_pos to mff_ph_pos + 2
        end
        if mff_ph_rate_code >= 12 and mff_ph_rate_code <= 14 and mff_ph_sample_rate is 0 then
            give back _mff_error("bad_sample_rate", "FLAC sample rate code " + to_text(mff_ph_rate_code) + " must not encode a zero sample rate")
        end
        set mff_ph_crc8_offset to mff_ph_pos
        if mff_ph_crc8_offset >= length(data) then
            give back _mff_error("truncated_header", "FLAC frame header is missing its CRC-8 byte")
        end
        set mff_ph_stored_crc8 to data[mff_ph_crc8_offset]
        set mff_ph_computed_crc8 to _mff_crc8_range(0, data, start, mff_ph_crc8_offset)
        set mff_ph_crc8_ok to no
        if mff_ph_stored_crc8 is mff_ph_computed_crc8 then
            set mff_ph_crc8_ok to yes
        end
        set mff_ph_header_end to mff_ph_crc8_offset + 1
        if opts.verify_crc8 is yes and mff_ph_crc8_ok is no then
            give back _mff_error("bad_crc8", "FLAC frame header CRC-8 mismatch: stored " + to_text(mff_ph_stored_crc8) + " but computed " + to_text(mff_ph_computed_crc8))
        end
        set mff_ph_frame_size to nothing
        set mff_ph_frame_end to nothing
        set mff_ph_stored_crc16 to nothing
        set mff_ph_computed_crc16 to nothing
        set mff_ph_crc16_ok to nothing
        if opts.frame_size is not nothing or opts.verify_crc16 is yes then
            set mff_ph_frame_size to opts.frame_size
            if mff_ph_frame_size is nothing then
                set mff_ph_frame_size to length(data) - start
            end
            set mff_ph_frame_end to start + mff_ph_frame_size
            if mff_ph_frame_end > length(data) then
                give back _mff_error("truncated_frame", "FLAC frame declares " + to_text(mff_ph_frame_size) + " bytes but the input ends early")
            end
            if mff_ph_frame_end < mff_ph_header_end + 2 then
                give back _mff_error("bad_frame_size", "FLAC frame_size " + to_text(mff_ph_frame_size) + " is too small for the " + to_text(mff_ph_header_end - start) + "-byte header plus its CRC-16")
            end
            set mff_ph_stored_crc16 to _mff_u16be(data, mff_ph_frame_end - 2)
            set mff_ph_computed_crc16 to _mff_crc16_range(0, data, start, mff_ph_frame_end - 2)
            set mff_ph_crc16_ok to no
            if mff_ph_stored_crc16 is mff_ph_computed_crc16 then
                set mff_ph_crc16_ok to yes
            end
            if opts.verify_crc16 is yes and mff_ph_crc16_ok is no then
                give back _mff_error("bad_crc16", "FLAC frame CRC-16 mismatch: stored " + to_text(mff_ph_stored_crc16) + " but computed " + to_text(mff_ph_computed_crc16))
            end
        end
        set mff_ph_result to {
            ok: yes,
            valid: yes,
            error_code: "",
            code: "",
            error: "",
            reason: "",
            message: "",
            sync_code: MFF_SYNC_CODE,
            sync: MFF_SYNC_CODE,
            sync_bits: 14,
            sync_bytes: [mff_ph_b0, mff_ph_b1],
            blocking_strategy: mff_ph_blocking,
            blocking: mff_ph_blocking,
            blocking_strategy_name: "fixed",
            variable_blocking: no,
            variable_blocksize: no,
            fixed_blocking: yes,
            fixed_blocksize: yes,
            block_size_code: mff_ph_block_code,
            blocksize_code: mff_ph_block_code,
            block_size: mff_ph_block_size,
            blocksize: mff_ph_block_size,
            samples: mff_ph_block_size,
            sample_count: mff_ph_block_size,
            frame_sample_count: mff_ph_block_size,
            sample_rate_code: mff_ph_rate_code,
            sample_rate: mff_ph_sample_rate,
            sample_rate_hz: mff_ph_sample_rate,
            sample_rate_from_streaminfo: mff_ph_rate_from_streaminfo,
            channel_assignment: mff_ph_channel_code,
            channel_assignment_code: mff_ph_channel_code,
            channels: mff_ph_channels.channels,
            channel_count: mff_ph_channels.channels,
            channel_mode: mff_ph_channels.mode,
            channel_assignment_name: mff_ph_channels.mode,
            stereo: mff_ph_channels.stereo,
            left_side: mff_ph_channels.left_side,
            right_side: mff_ph_channels.right_side,
            mid_side: mff_ph_channels.mid_side,
            sample_size_code: mff_ph_size_code,
            sample_size: mff_ph_size.bits,
            bits_per_sample: mff_ph_size.bits,
            bit_depth: mff_ph_size.bits,
            bps: mff_ph_size.bits,
            sample_size_from_streaminfo: mff_ph_size.from_streaminfo,
            number: mff_ph_number.value,
            frame_or_sample_number: mff_ph_number.value,
            frame_number: nothing,
            sample_number: nothing,
            number_type: "frame",
            number_size: mff_ph_number.size,
            number_start: mff_ph_number.start,
            number_end: mff_ph_number.end_offset,
            header_size: mff_ph_header_end - start,
            header_end: mff_ph_header_end,
            crc8_offset: mff_ph_crc8_offset,
            crc8: mff_ph_stored_crc8,
            stored_crc8: mff_ph_stored_crc8,
            computed_crc8: mff_ph_computed_crc8,
            crc8_computed: mff_ph_computed_crc8,
            crc8_ok: mff_ph_crc8_ok,
            crc8_verified: opts.verify_crc8,
            frame_size: mff_ph_frame_size,
            frame_end: mff_ph_frame_end,
            stored_crc16: mff_ph_stored_crc16,
            computed_crc16: mff_ph_computed_crc16,
            crc16: mff_ph_stored_crc16,
            crc16_ok: mff_ph_crc16_ok,
            crc16_verified: opts.verify_crc16,
            offset: start,
            start: start,
            next: mff_ph_header_end,
            header: _mff_slice(data, start, mff_ph_header_end),
            remaining: length(data) - mff_ph_header_end
        }
        if mff_ph_blocking is 1 then
            set mff_ph_result.blocking_strategy_name to "variable"
            set mff_ph_result.variable_blocking to yes
            set mff_ph_result.variable_blocksize to yes
            set mff_ph_result.fixed_blocking to no
            set mff_ph_result.fixed_blocksize to no
            set mff_ph_result.sample_number to mff_ph_number.value
            set mff_ph_result.number_type to "sample"
        else
            set mff_ph_result.frame_number to mff_ph_number.value
        end
        give back mff_ph_result
    end

    to parse_frame_header(value, offset, options)
        set mff_pfh_conv to _mff_try_bytes(value, "FLAC frame")
        if mff_pfh_conv.ok is no then
            _mff_fail("[" + mff_pfh_conv.error_code + "] " + mff_pfh_conv.error)
        end
        set mff_pfh_opts to _mff_normalize_options(offset, options)
        set mff_pfh_result to _mff_parse_at(mff_pfh_conv.data, mff_pfh_opts.offset, mff_pfh_opts)
        if mff_pfh_result.ok is no then
            _mff_fail("[" + mff_pfh_result.error_code + "] " + mff_pfh_result.error)
        end
        give back mff_pfh_result
    end

    to try_parse_frame_header(value, offset, options)
        set mff_tpfh_conv to _mff_try_bytes(value, "FLAC frame")
        if mff_tpfh_conv.ok is no then
            give back _mff_error(mff_tpfh_conv.error_code, mff_tpfh_conv.error)
        end
        set mff_tpfh_norm to _mff_try_normalize_options(offset, options)
        if mff_tpfh_norm.ok is no then
            give back _mff_error(mff_tpfh_norm.error_code, mff_tpfh_norm.error)
        end
        set mff_tpfh_opts to mff_tpfh_norm.opts
        give back _mff_parse_at(mff_tpfh_conv.data, mff_tpfh_opts.offset, mff_tpfh_opts)
    end

    to _mff_frame_crc16_info(data, frame_size, offset)
        set mff_fci_start to 0
        if offset is not nothing then
            set mff_fci_off to _mff_try_offset(offset, "offset", 0)
            if mff_fci_off.ok is no then
                give back _mff_error(mff_fci_off.error_code, mff_fci_off.error)
            end
            set mff_fci_start to mff_fci_off.value
        end
        if mff_fci_start > length(data) then
            give back _mff_error("bad_offset", "offset is beyond the end of the input")
        end
        set mff_fci_size to frame_size
        if mff_fci_size is nothing then
            set mff_fci_size to length(data) - mff_fci_start
        end
        if not _mff_is_whole(mff_fci_size) then
            give back _mff_error("bad_frame_size", "frame_size must be a whole number")
        end
        set mff_fci_size to math.floor(mff_fci_size)
        if mff_fci_size < 2 then
            give back _mff_error("bad_frame_size", "frame_size must be at least two bytes")
        end
        set mff_fci_end to mff_fci_start + mff_fci_size
        if mff_fci_end > length(data) then
            give back _mff_error("truncated_frame", "FLAC frame declares " + to_text(mff_fci_size) + " bytes but the input ends early")
        end
        set mff_fci_parsed to _mff_parse_at(data, mff_fci_start, {verify_crc8: yes, frame_size: nothing, verify_crc16: no})
        if mff_fci_parsed.ok is no then
            give back mff_fci_parsed
        end
        if mff_fci_parsed.header_end > mff_fci_end - 2 then
            give back _mff_error("bad_frame_size", "FLAC frame_size " + to_text(mff_fci_size) + " is too small for the " + to_text(mff_fci_parsed.header_size) + "-byte header plus its CRC-16")
        end
        set mff_fci_stored to _mff_u16be(data, mff_fci_end - 2)
        set mff_fci_computed to _mff_crc16_range(0, data, mff_fci_start, mff_fci_end - 2)
        give back {ok: yes, valid: yes, frame_size: mff_fci_size, frame_start: mff_fci_start, frame_end: mff_fci_end, stored_crc16: mff_fci_stored, computed_crc16: mff_fci_computed, error_code: "", error: "", reason: "", message: ""}
    end

    to verify_frame_crc16(value, frame_size, offset)
        set mff_vfc_conv to _mff_try_bytes(value, "FLAC frame")
        if mff_vfc_conv.ok is no then
            give back _mff_error(mff_vfc_conv.error_code, mff_vfc_conv.error)
        end
        set mff_vfc_info to _mff_frame_crc16_info(mff_vfc_conv.data, frame_size, offset)
        if mff_vfc_info.ok is no then
            give back mff_vfc_info
        end
        set mff_vfc_ok to no
        if mff_vfc_info.stored_crc16 is mff_vfc_info.computed_crc16 then
            set mff_vfc_ok to yes
        end
        set mff_vfc_result to {ok: mff_vfc_ok, valid: mff_vfc_ok, crc16_ok: mff_vfc_ok, stored_crc16: mff_vfc_info.stored_crc16, computed_crc16: mff_vfc_info.computed_crc16, crc16: mff_vfc_info.stored_crc16, frame_size: mff_vfc_info.frame_size, frame_start: mff_vfc_info.frame_start, frame_end: mff_vfc_info.frame_end, error_code: "", error: "", reason: "", message: ""}
        if mff_vfc_ok is no then
            set mff_vfc_result.error_code to "bad_crc16"
            set mff_vfc_result.error to "FLAC frame CRC-16 mismatch: stored " + to_text(mff_vfc_info.stored_crc16) + " but computed " + to_text(mff_vfc_info.computed_crc16)
            set mff_vfc_result.reason to mff_vfc_result.error
            set mff_vfc_result.message to mff_vfc_result.error
        end
        give back mff_vfc_result
    end

    to validate_frame_crc16(value, frame_size, offset)
        set mff_lfc_result to verify_frame_crc16(value, frame_size, offset)
        give back mff_lfc_result.ok
    end

    to compute_frame_crc16(value, frame_size, offset)
        set mff_cfc_data to _mff_bytes(value, "FLAC frame")
        set mff_cfc_info to _mff_frame_crc16_info(mff_cfc_data, frame_size, offset)
        if mff_cfc_info.ok is no then
            _mff_fail("[" + mff_cfc_info.error_code + "] " + mff_cfc_info.error)
        end
        give back mff_cfc_info.computed_crc16
    end

    export parse_frame_header, try_parse_frame_header, decode_utf8_number
    export decode_utf8_number_at, frame_sample_count, try_frame_sample_count
    export crc8, crc16, try_crc8, try_crc16
    export verify_frame_crc16, validate_frame_crc16, compute_frame_crc16
end
