module data_base32_codec
    constant B32_ALPHABET to "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    constant B32_MAX_BYTES to 1000000
    constant B32_MAX_TEXT_BYTES to 3000000
    constant B32_MAX_ENCODED to 5000000
    to _b32_fail(reason)
        assert(no, "data_base32_codec: " + reason)
        give back nothing
    end
    to _b32_is_byte(value)
        if not is_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _b32_bytes(data, label)
        if is_text(data) then
            if length(data) > B32_MAX_TEXT_BYTES then
                _b32_fail(label + " must be at most " + to_text(B32_MAX_TEXT_BYTES) + " bytes")
            end
            set b32_b_text to bytes.from_text(data)
            if length(b32_b_text) > B32_MAX_TEXT_BYTES then
                _b32_fail(label + " must be at most " + to_text(B32_MAX_TEXT_BYTES) + " bytes")
            end
            give back b32_b_text
        end
        if not is_list(data) then
            _b32_fail(label + " must be text or a list of byte values")
        end
        if length(data) > B32_MAX_BYTES then
            _b32_fail(label + " must be at most " + to_text(B32_MAX_BYTES) + " bytes")
        end
        set b32_b_index to 0
        while b32_b_index < length(data)
            if not _b32_is_byte(data[b32_b_index]) then
                _b32_fail("byte at index " + to_text(b32_b_index) + " must be a whole number from 0 to 255")
            end
            set b32_b_index to b32_b_index + 1
        end
        give back data
    end
    to _b32_output(data, mode)
        if mode is nothing then
            give back data
        end
        if not is_text(mode) then
            _b32_fail("output mode must be text or bytes")
        end
        set b32_o_mode to text.lowercase(text.trim(mode))
        if b32_o_mode is "bytes" or b32_o_mode is "byte" or b32_o_mode is "list" or b32_o_mode is "raw" then
            give back data
        end
        if b32_o_mode is "auto" then
            set b32_o_text to ""
            set b32_o_ok to yes
            try
                set b32_o_text to bytes.text(data)
            catch b32_o_problem
                set b32_o_ok to no
            end
            if b32_o_ok is yes then
                give back b32_o_text
            end
            give back data
        end
        if b32_o_mode is not "text" and b32_o_mode is not "string" and b32_o_mode is not "utf8" and b32_o_mode is not "utf-8" then
            _b32_fail("output mode must be text or bytes")
        end
        set b32_o_text to ""
        set b32_o_ok to yes
        try
            set b32_o_text to bytes.text(data)
        catch b32_o_problem
            set b32_o_ok to no
        end
        if b32_o_ok is no then
            _b32_fail("decoded bytes are not valid UTF-8 text")
        end
        give back b32_o_text
    end
    to _b32_emit(digit)
        give back text.slice(B32_ALPHABET, digit, 1)
    end
    to _b32_group(total)
        set b32_g_text to ""
        set b32_g_divisor to 34359738368
        set b32_g_index to 0
        while b32_g_index < 8
            set b32_g_text to b32_g_text + _b32_emit(math.floor(total / b32_g_divisor) % 32)
            set b32_g_divisor to math.floor(b32_g_divisor / 32)
            set b32_g_index to b32_g_index + 1
        end
        give back b32_g_text
    end
    to _b32_encode_bytes(data, pad)
        set b32_e_parts to []
        set b32_e_chunk to ""
        set b32_e_index to 0
        set b32_e_total to length(data)
        while b32_e_index < b32_e_total
            set b32_e_b1 to data[b32_e_index]
            set b32_e_b2 to 0
            set b32_e_b3 to 0
            set b32_e_b4 to 0
            set b32_e_b5 to 0
            set b32_e_have to 1
            if b32_e_index + 1 < b32_e_total then
                set b32_e_b2 to data[b32_e_index + 1]
                set b32_e_have to 2
            end
            if b32_e_index + 2 < b32_e_total then
                set b32_e_b3 to data[b32_e_index + 2]
                set b32_e_have to 3
            end
            if b32_e_index + 3 < b32_e_total then
                set b32_e_b4 to data[b32_e_index + 3]
                set b32_e_have to 4
            end
            if b32_e_index + 4 < b32_e_total then
                set b32_e_b5 to data[b32_e_index + 4]
                set b32_e_have to 5
            end
            set b32_e_total_bits to b32_e_b1 * 4294967296 + b32_e_b2 * 16777216 + b32_e_b3 * 65536 + b32_e_b4 * 256 + b32_e_b5
            set b32_e_group to _b32_group(b32_e_total_bits)
            set b32_e_chars to 8
            if b32_e_have is 1 then
                set b32_e_chars to 2
            else if b32_e_have is 2 then
                set b32_e_chars to 4
            else if b32_e_have is 3 then
                set b32_e_chars to 5
            else if b32_e_have is 4 then
                set b32_e_chars to 7
            end
            set b32_e_chunk to b32_e_chunk + text.slice(b32_e_group, 0, b32_e_chars)
            if pad is yes and b32_e_chars < 8 then
                set b32_e_pads to 8 - b32_e_chars
                while b32_e_pads > 0
                    set b32_e_chunk to b32_e_chunk + "="
                    set b32_e_pads to b32_e_pads - 1
                end
            end
            if length(b32_e_chunk) >= 64 then
                append("b32_e_parts", b32_e_chunk)
                set b32_e_chunk to ""
            end
            set b32_e_index to b32_e_index + 5
        end
        if b32_e_chunk is not "" then
            append("b32_e_parts", b32_e_chunk)
        end
        give back text.join(b32_e_parts, "")
    end
    to _b32_digit(code)
        if code >= 65 and code <= 90 then
            give back code - 65
        end
        if code >= 50 and code <= 55 then
            give back code - 50 + 26
        end
        give back nothing
    end
    to _b32_problem(value)
        if not is_text(value) then
            give back "base32 text must be text"
        end
        if length(value) > B32_MAX_ENCODED then
            give back "base32 text is too long"
        end
        set b32_p_in to bytes.from_text(value)
        set b32_p_total to length(b32_p_in)
        if b32_p_total > B32_MAX_ENCODED then
            give back "base32 text is too long"
        end
        set b32_p_equals to -1
        set b32_p_index to 0
        while b32_p_index < b32_p_total
            if b32_p_in[b32_p_index] is 61 then
                set b32_p_equals to b32_p_index
                break
            end
            set b32_p_index to b32_p_index + 1
        end
        set b32_p_body to b32_p_total
        set b32_p_pad to 0
        if b32_p_equals >= 0 then
            set b32_p_body to b32_p_equals
            set b32_p_pad to b32_p_total - b32_p_equals
            set b32_p_index to b32_p_equals
            while b32_p_index < b32_p_total
                if b32_p_in[b32_p_index] is not 61 then
                    give back "base32 padding must be at the end"
                end
                set b32_p_index to b32_p_index + 1
            end
        end
        if b32_p_body is 0 then
            give back nothing
        end
        set b32_p_index to 0
        while b32_p_index < b32_p_body
            if _b32_digit(b32_p_in[b32_p_index]) is nothing then
                give back "base32 text has an invalid character at position " + to_text(b32_p_index)
            end
            set b32_p_index to b32_p_index + 1
        end
        set b32_p_remainder to b32_p_body % 8
        if b32_p_remainder is 1 or b32_p_remainder is 3 or b32_p_remainder is 6 then
            give back "base32 text has an invalid length"
        end
        if b32_p_pad is not 0 then
            set b32_p_required to (8 - b32_p_remainder) % 8
            if b32_p_pad is not b32_p_required then
                give back "base32 text has incorrect padding"
            end
        end
        set b32_p_last to _b32_digit(b32_p_in[b32_p_body - 1])
        if b32_p_remainder is 2 and b32_p_last % 4 is not 0 then
            give back "base32 text has non-zero trailing bits"
        end
        if b32_p_remainder is 4 and b32_p_last % 16 is not 0 then
            give back "base32 text has non-zero trailing bits"
        end
        if b32_p_remainder is 5 and b32_p_last % 2 is not 0 then
            give back "base32 text has non-zero trailing bits"
        end
        if b32_p_remainder is 7 and b32_p_last % 8 is not 0 then
            give back "base32 text has non-zero trailing bits"
        end
        give back nothing
    end
    to _b32_decode_bytes(value, mode)
        set b32_d_reason to _b32_problem(value)
        if b32_d_reason is not nothing then
            _b32_fail(b32_d_reason)
        end
        set b32_d_in to bytes.from_text(value)
        set b32_d_total to length(b32_d_in)
        set b32_d_equals to -1
        set b32_d_index to 0
        while b32_d_index < b32_d_total
            if b32_d_in[b32_d_index] is 61 then
                set b32_d_equals to b32_d_index
                break
            end
            set b32_d_index to b32_d_index + 1
        end
        set b32_d_body to b32_d_total
        if b32_d_equals >= 0 then
            set b32_d_body to b32_d_equals
        end
        set b32_d_out to []
        if b32_d_body is 0 then
            give back _b32_output(b32_d_out, mode)
        end
        set b32_d_index to 0
        while b32_d_index + 8 <= b32_d_body
            set b32_d_d1 to _b32_digit(b32_d_in[b32_d_index])
            set b32_d_d2 to _b32_digit(b32_d_in[b32_d_index + 1])
            set b32_d_d3 to _b32_digit(b32_d_in[b32_d_index + 2])
            set b32_d_d4 to _b32_digit(b32_d_in[b32_d_index + 3])
            set b32_d_d5 to _b32_digit(b32_d_in[b32_d_index + 4])
            set b32_d_d6 to _b32_digit(b32_d_in[b32_d_index + 5])
            set b32_d_d7 to _b32_digit(b32_d_in[b32_d_index + 6])
            set b32_d_d8 to _b32_digit(b32_d_in[b32_d_index + 7])
            append("b32_d_out", b32_d_d1 * 8 + math.floor(b32_d_d2 / 4))
            append("b32_d_out", b32_d_d2 % 4 * 64 + b32_d_d3 * 2 + math.floor(b32_d_d4 / 16))
            append("b32_d_out", b32_d_d4 % 16 * 16 + math.floor(b32_d_d5 / 2))
            append("b32_d_out", b32_d_d5 % 2 * 128 + b32_d_d6 * 4 + math.floor(b32_d_d7 / 8))
            append("b32_d_out", b32_d_d7 % 8 * 32 + b32_d_d8)
            set b32_d_index to b32_d_index + 8
        end
        set b32_d_remainder to b32_d_body % 8
        if b32_d_remainder is 2 then
            set b32_d_d1 to _b32_digit(b32_d_in[b32_d_index])
            set b32_d_d2 to _b32_digit(b32_d_in[b32_d_index + 1])
            append("b32_d_out", b32_d_d1 * 8 + math.floor(b32_d_d2 / 4))
        else if b32_d_remainder is 4 then
            set b32_d_d1 to _b32_digit(b32_d_in[b32_d_index])
            set b32_d_d2 to _b32_digit(b32_d_in[b32_d_index + 1])
            set b32_d_d3 to _b32_digit(b32_d_in[b32_d_index + 2])
            set b32_d_d4 to _b32_digit(b32_d_in[b32_d_index + 3])
            append("b32_d_out", b32_d_d1 * 8 + math.floor(b32_d_d2 / 4))
            append("b32_d_out", b32_d_d2 % 4 * 64 + b32_d_d3 * 2 + math.floor(b32_d_d4 / 16))
        else if b32_d_remainder is 5 then
            set b32_d_d1 to _b32_digit(b32_d_in[b32_d_index])
            set b32_d_d2 to _b32_digit(b32_d_in[b32_d_index + 1])
            set b32_d_d3 to _b32_digit(b32_d_in[b32_d_index + 2])
            set b32_d_d4 to _b32_digit(b32_d_in[b32_d_index + 3])
            set b32_d_d5 to _b32_digit(b32_d_in[b32_d_index + 4])
            append("b32_d_out", b32_d_d1 * 8 + math.floor(b32_d_d2 / 4))
            append("b32_d_out", b32_d_d2 % 4 * 64 + b32_d_d3 * 2 + math.floor(b32_d_d4 / 16))
            append("b32_d_out", b32_d_d4 % 16 * 16 + math.floor(b32_d_d5 / 2))
        else if b32_d_remainder is 7 then
            set b32_d_d1 to _b32_digit(b32_d_in[b32_d_index])
            set b32_d_d2 to _b32_digit(b32_d_in[b32_d_index + 1])
            set b32_d_d3 to _b32_digit(b32_d_in[b32_d_index + 2])
            set b32_d_d4 to _b32_digit(b32_d_in[b32_d_index + 3])
            set b32_d_d5 to _b32_digit(b32_d_in[b32_d_index + 4])
            set b32_d_d6 to _b32_digit(b32_d_in[b32_d_index + 5])
            set b32_d_d7 to _b32_digit(b32_d_in[b32_d_index + 6])
            append("b32_d_out", b32_d_d1 * 8 + math.floor(b32_d_d2 / 4))
            append("b32_d_out", b32_d_d2 % 4 * 64 + b32_d_d3 * 2 + math.floor(b32_d_d4 / 16))
            append("b32_d_out", b32_d_d4 % 16 * 16 + math.floor(b32_d_d5 / 2))
            append("b32_d_out", b32_d_d5 % 2 * 128 + b32_d_d6 * 4 + math.floor(b32_d_d7 / 8))
        end
        give back _b32_output(b32_d_out, mode)
    end
    to encode_base32(data)
        set b32_enc_data to _b32_bytes(data, "data")
        give back _b32_encode_bytes(b32_enc_data, yes)
    end
    to encode_base32_nopad(data)
        set b32_encn_data to _b32_bytes(data, "data")
        give back _b32_encode_bytes(b32_encn_data, no)
    end
    to decode_base32(value, mode)
        give back _b32_decode_bytes(value, mode)
    end
    to decode_base32_nopad(value, mode)
        give back _b32_decode_bytes(value, mode)
    end
    to validate_base32(value)
        set b32_v_reason to _b32_problem(value)
        if b32_v_reason is nothing then
            give back yes
        end
        give back no
    end
    export encode_base32, decode_base32, encode_base32_nopad, decode_base32_nopad, validate_base32
end
