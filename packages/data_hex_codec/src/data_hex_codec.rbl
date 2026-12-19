// data_hex_codec - pure Redblue hexadecimal encoding and decoding.
//
// Public functions:
//   hex_encode / hex_decode              lowercase-friendly hexadecimal codec
//   hex_encode_upper / hex_decode_upper  uppercase encoder and strict decoder
//   hex_is_valid / hex_is_valid_upper     validates hexadecimal text
//   hex_encoded_len                      reports the encoded character count
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Every input byte produces exactly two ASCII hexadecimal characters. Decoders
// return the exact byte list, including an empty list for empty input, so a
// round trip is lossless for every value from 0 through 255. Invalid input
// raises a catchable runtime error and never returns a partial result.
//
// hex_decode accepts either letter case. hex_decode_upper accepts only
// uppercase A-F (digits 0-9 are always accepted). hex_is_valid accepts either
// letter case, matching hex_decode. The optional output mode "bytes" or "text"
// can request an exact representation from either decoder; the default is
// always the byte list.
//
// The alphabet and validation rules follow RFC 4648 Base16. The API shape is
// modeled on Go encoding/hex (BSD-3-Clause), the Rust hex crate
// (MIT/Apache-2.0), and Python binascii (PSF-2.0). The implementation is
// original pure Redblue with no FFI, native extension, or external process.
module data_hex_codec
    set _dhx_lower to "0123456789abcdef"
    set _dhx_upper to "0123456789ABCDEF"
    set _dhx_max_bytes to 16777216
    set _dhx_max_hex_chars to 33554432
    set _dhx_max_safe_length to 4503599627370495
    set _dhx_max_option_length to 64
    set _dhx_dec_zero to decimal.from_text("0")
    set _dhx_dec_one to decimal.from_text("1")
    set _dhx_dec_max_safe_length to decimal.from_text("4503599627370495")

    to _dhx_fail(reason)
        assert(no, "data_hex_codec: " + reason)
        give back nothing
    end

    to _dhx_is_byte(value)
        if value is yes or value is no then
            give back no
        end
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
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _dhx_bytes(data, label)
        if is_text(data) then
            if length(data) > _dhx_max_bytes then
                _dhx_fail(label + " must be at most " + to_text(_dhx_max_bytes) + " bytes")
            end
            set dhx_b_text to bytes.from_text(data)
            if length(dhx_b_text) > _dhx_max_bytes then
                _dhx_fail(label + " must be at most " + to_text(_dhx_max_bytes) + " bytes")
            end
            give back dhx_b_text
        end
        if not is_list(data) then
            _dhx_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _dhx_max_bytes then
            _dhx_fail(label + " must be at most " + to_text(_dhx_max_bytes) + " bytes")
        end
        set dhx_b_result to []
        set dhx_b_index to 0
        while dhx_b_index < length(data)
            set dhx_b_value to data[dhx_b_index]
            if not _dhx_is_byte(dhx_b_value) then
                _dhx_fail("byte at index " + to_text(dhx_b_index) + " must be a whole number from 0 to 255")
            end
            append("dhx_b_result", dhx_b_value)
            set dhx_b_index to dhx_b_index + 1
        end
        give back dhx_b_result
    end

    to _dhx_style_upper(style, label)
        if style is nothing then
            give back no
        end
        if style is yes then
            give back yes
        end
        if style is no then
            give back no
        end
        if not is_text(style) then
            _dhx_fail(label + " must be lower or upper")
        end
        if length(style) > _dhx_max_option_length then
            _dhx_fail(label + " must be lower or upper")
        end
        set dhx_su_codes to bytes.from_text(style)
        if length(dhx_su_codes) is not length(style) then
            _dhx_fail(label + " must be lower or upper")
        end
        set dhx_su_value to text.lowercase(text.trim(style))
        if dhx_su_value is "upper" or dhx_su_value is "uppercase" or dhx_su_value is "yes" or dhx_su_value is "true" or dhx_su_value is "on" then
            give back yes
        end
        if dhx_su_value is "lower" or dhx_su_value is "lowercase" or dhx_su_value is "no" or dhx_su_value is "false" or dhx_su_value is "off" then
            give back no
        end
        _dhx_fail(label + " must be lower or upper")
    end

    to _dhx_encode(data, upper)
        set dhx_e_data to _dhx_bytes(data, "data")
        set dhx_e_alphabet to _dhx_lower
        if upper is yes then
            set dhx_e_alphabet to _dhx_upper
        end
        set dhx_e_parts to []
        set dhx_e_chunk to ""
        set dhx_e_index to 0
        while dhx_e_index < length(dhx_e_data)
            set dhx_e_byte to dhx_e_data[dhx_e_index]
            set dhx_e_high to math.floor(dhx_e_byte / 16)
            set dhx_e_low to dhx_e_byte % 16
            set dhx_e_chunk to dhx_e_chunk + text.slice(dhx_e_alphabet, dhx_e_high, 1) + text.slice(dhx_e_alphabet, dhx_e_low, 1)
            if length(dhx_e_chunk) >= 256 then
                append("dhx_e_parts", dhx_e_chunk)
                set dhx_e_chunk to ""
            end
            set dhx_e_index to dhx_e_index + 1
        end
        if dhx_e_chunk is not "" then
            append("dhx_e_parts", dhx_e_chunk)
        end
        give back text.join(dhx_e_parts, "")
    end

    to _dhx_digit(code, upper_only)
        if code >= 48 and code <= 57 then
            give back code - 48
        end
        if code >= 65 and code <= 70 then
            give back code - 65 + 10
        end
        if upper_only is not yes then
            if code >= 97 and code <= 102 then
                give back code - 97 + 10
            end
        end
        give back nothing
    end

    to _dhx_is_space(code)
        if code is 32 or code is 9 or code is 10 or code is 11 or code is 12 or code is 13 then
            give back yes
        end
        give back no
    end

    to _dhx_bad_character(code, position, label, upper_only)
        if _dhx_is_space(code) then
            _dhx_fail(label + " must not contain whitespace at position " + to_text(position))
        end
        if upper_only is yes and code >= 97 and code <= 102 then
            _dhx_fail(label + " must use uppercase hexadecimal digits; lowercase found at position " + to_text(position))
        end
        _dhx_fail(label + " has an invalid hexadecimal digit at position " + to_text(position))
    end

    to _dhx_text(value, label)
        if not is_text(value) then
            _dhx_fail(label + " must be text")
        end
        if length(value) > _dhx_max_hex_chars then
            _dhx_fail(label + " must be at most " + to_text(_dhx_max_hex_chars) + " characters")
        end
        give back value
    end

    to _dhx_valid(value, upper_only)
        if not is_text(value) then
            give back no
        end
        if length(value) > _dhx_max_hex_chars then
            give back no
        end
        if length(value) % 2 is not 0 then
            give back no
        end
        set dhx_v_codes to bytes.from_text(value)
        if length(dhx_v_codes) is not length(value) then
            give back no
        end
        if length(dhx_v_codes) > _dhx_max_hex_chars then
            give back no
        end
        if length(dhx_v_codes) % 2 is not 0 then
            give back no
        end
        if math.floor(length(dhx_v_codes) / 2) > _dhx_max_bytes then
            give back no
        end
        set dhx_v_index to 0
        while dhx_v_index < length(dhx_v_codes)
            if _dhx_digit(dhx_v_codes[dhx_v_index], upper_only) is nothing then
                give back no
            end
            set dhx_v_index to dhx_v_index + 1
        end
        give back yes
    end

    to _dhx_output(data, mode)
        if mode is nothing then
            give back data
        end
        if not is_text(mode) then
            _dhx_fail("output mode must be text or bytes")
        end
        if length(mode) > _dhx_max_option_length then
            _dhx_fail("output mode must be text or bytes")
        end
        set dhx_o_codes to bytes.from_text(mode)
        if length(dhx_o_codes) is not length(mode) then
            _dhx_fail("output mode must be text or bytes")
        end
        set dhx_o_mode to text.lowercase(text.trim(mode))
        if dhx_o_mode is "bytes" or dhx_o_mode is "byte" or dhx_o_mode is "list" then
            give back data
        end
        if dhx_o_mode is not "text" and dhx_o_mode is not "string" then
            _dhx_fail("output mode must be text or bytes")
        end
        set dhx_o_text to ""
        set dhx_o_ok to yes
        try
            set dhx_o_text to bytes.text(data)
        catch dhx_o_problem
            set dhx_o_ok to no
        end
        if dhx_o_ok is no then
            _dhx_fail("decoded bytes are not valid UTF-8 text")
        end
        give back dhx_o_text
    end

    to _dhx_decode(value, upper_only, mode, label)
        set dhx_d_text to _dhx_text(value, label)
        set dhx_d_codes to bytes.from_text(dhx_d_text)
        if length(dhx_d_codes) is not length(dhx_d_text) then
            _dhx_fail(label + " contains a non-ASCII character")
        end
        if length(dhx_d_codes) > _dhx_max_hex_chars then
            _dhx_fail(label + " must be at most " + to_text(_dhx_max_hex_chars) + " characters")
        end
        if length(dhx_d_codes) % 2 is not 0 then
            _dhx_fail(label + " must have an even number of hexadecimal digits")
        end
        if math.floor(length(dhx_d_codes) / 2) > _dhx_max_bytes then
            _dhx_fail(label + " decodes to more than " + to_text(_dhx_max_bytes) + " bytes")
        end
        set dhx_d_output to []
        set dhx_d_index to 0
        while dhx_d_index < length(dhx_d_codes)
            set dhx_d_high_code to dhx_d_codes[dhx_d_index]
            set dhx_d_low_code to dhx_d_codes[dhx_d_index + 1]
            set dhx_d_high to _dhx_digit(dhx_d_high_code, upper_only)
            if dhx_d_high is nothing then
                _dhx_bad_character(dhx_d_high_code, dhx_d_index, label, upper_only)
            end
            set dhx_d_low to _dhx_digit(dhx_d_low_code, upper_only)
            if dhx_d_low is nothing then
                _dhx_bad_character(dhx_d_low_code, dhx_d_index + 1, label, upper_only)
            end
            append("dhx_d_output", dhx_d_high * 16 + dhx_d_low)
            set dhx_d_index to dhx_d_index + 2
        end
        give back _dhx_output(dhx_d_output, mode)
    end

    to _dhx_length_value(value, label)
        if is_number(value) then
            if value is not value then
                _dhx_fail(label + " must be a whole number")
            end
            if value - value is not 0 then
                _dhx_fail(label + " must be a whole number")
            end
            if value is not math.floor(value) then
                _dhx_fail(label + " must be a whole number")
            end
            if value < 0 then
                _dhx_fail(label + " must not be negative")
            end
            if value > _dhx_max_safe_length then
                _dhx_fail(label + " is too large to represent safely")
            end
            give back value
        end
        if type_of(value) is "decimal" then
            if value % _dhx_dec_one is not _dhx_dec_zero then
                _dhx_fail(label + " must be a whole number")
            end
            if value < _dhx_dec_zero then
                _dhx_fail(label + " must not be negative")
            end
            if value > _dhx_dec_max_safe_length then
                _dhx_fail(label + " is too large to represent safely")
            end
            give back decimal.to_number(value)
        end
        _dhx_fail(label + " must be a whole number")
    end

    to hex_encode(data, style)
        give back _dhx_encode(data, _dhx_style_upper(style, "hex style"))
    end

    to hex_encode_upper(data)
        give back _dhx_encode(data, yes)
    end

    to hex_decode(value, mode)
        give back _dhx_decode(value, no, mode, "hex text")
    end

    to hex_decode_upper(value, mode)
        give back _dhx_decode(value, yes, mode, "uppercase hex text")
    end

    to hex_is_valid(value)
        give back _dhx_valid(value, no)
    end

    to hex_is_valid_upper(value)
        give back _dhx_valid(value, yes)
    end

    to hex_encoded_len(size)
        set dhx_l_size to _dhx_length_value(size, "size")
        give back dhx_l_size * 2
    end

    to hex_decoded_len(size)
        set dhx_dl_size to _dhx_length_value(size, "size")
        if dhx_dl_size % 2 is not 0 then
            _dhx_fail("size must be an even number of hexadecimal characters")
        end
        give back dhx_dl_size / 2
    end

    to hex_normalize(value)
        set dhx_n_bytes to _dhx_decode(value, no, nothing, "hex text")
        give back _dhx_encode(dhx_n_bytes, no)
    end

    to hex_normalize_upper(value)
        set dhx_nu_bytes to _dhx_decode(value, no, nothing, "hex text")
        give back _dhx_encode(dhx_nu_bytes, yes)
    end

    export all
end
