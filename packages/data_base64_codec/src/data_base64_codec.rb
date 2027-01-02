// data_base64_codec - pure Redblue RFC 4648 base64 and base64url codecs.
//
// Public functions:
//   base64_encode             standard alphabet, padded by default
//   base64_encode_url_safe    URL-safe alphabet, unpadded by default
//   base64_decode             standard alphabet
//   base64_decode_url_safe    URL-safe alphabet
//   base64_is_valid           validate standard, URL-safe, or either alphabet
//   base64_encoded_len        encoded length for padded or unpadded output
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders return a byte list by default; pass "text" as the optional second
// argument to require valid UTF-8 text output. Padding is optional when
// decoding, but any padding that is present must be canonical. Invalid
// alphabet characters, misplaced or incorrect padding, length modulo four
// equal to one, and non-zero trailing bits raise explicit catchable errors.
//
// The alphabets, padding rules, and test vectors follow RFC 4648. The API and
// validation behaviour are modeled on Go encoding/base64 (BSD-3-Clause),
// Python base64 (PSF-2.0), and the Rust base64 crate (MIT/Apache-2.0). The
// implementation is original pure Redblue with no FFI or native code.
module data_base64_codec
    constant B64_STANDARD to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    constant B64_URL_SAFE to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    constant B64_MAX_BYTES to 1000000
    constant B64_MAX_TEXT_BYTES to 3000000
    constant B64_MAX_ENCODED to 1000000
    constant B64_MAX_LEN_INPUT to 1000000
    to _b64_fail(reason)
        assert(no, "data_base64_codec: " + reason)
        give back nothing
    end
    to _b64_is_byte(value)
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
    to _b64_bytes(data, label)
        if is_text(data) then
            if length(data) > B64_MAX_TEXT_BYTES then
                _b64_fail(label + " must be at most " + to_text(B64_MAX_TEXT_BYTES) + " bytes")
            end
            set b64_b_text to bytes.from_text(data)
            if length(b64_b_text) > B64_MAX_TEXT_BYTES then
                _b64_fail(label + " must be at most " + to_text(B64_MAX_TEXT_BYTES) + " bytes")
            end
            give back b64_b_text
        end
        if not is_list(data) then
            _b64_fail(label + " must be text or a list of byte values")
        end
        if length(data) > B64_MAX_BYTES then
            _b64_fail(label + " must be at most " + to_text(B64_MAX_BYTES) + " bytes")
        end
        set b64_b_index to 0
        while b64_b_index < length(data)
            if not _b64_is_byte(data[b64_b_index]) then
                _b64_fail("byte at index " + to_text(b64_b_index) + " must be a whole number from 0 to 255")
            end
            set b64_b_index to b64_b_index + 1
        end
        give back data
    end
    to _b64_text(value, label)
        if not is_text(value) then
            _b64_fail(label + " must be text")
        end
        give back value
    end
    to _b64_padding(option, default, label)
        if option is nothing then
            give back default
        end
        if option is yes or option is no then
            give back option
        end
        if not is_text(option) then
            _b64_fail(label + " must be yes, no, padded, or unpadded")
        end
        set b64_p_text to text.lowercase(text.trim(option))
        if b64_p_text is "yes" or b64_p_text is "true" or b64_p_text is "pad" or b64_p_text is "padded" then
            give back yes
        end
        if b64_p_text is "no" or b64_p_text is "false" or b64_p_text is "raw" or b64_p_text is "unpadded" or b64_p_text is "nopad" then
            give back no
        end
        _b64_fail(label + " must be yes, no, padded, or unpadded")
    end
    to _b64_variant(mode)
        if mode is nothing then
            give back "auto"
        end
        if not is_text(mode) then
            _b64_fail("base64 variant must be standard, url_safe, or auto")
        end
        set b64_v_text to text.lowercase(text.trim(mode))
        if b64_v_text is "standard" or b64_v_text is "std" or b64_v_text is "base64" or b64_v_text is "normal" or b64_v_text is "basic" or b64_v_text is "rfc4648" then
            give back "standard"
        end
        if b64_v_text is "url" or b64_v_text is "url_safe" or b64_v_text is "urlsafe" or b64_v_text is "websafe" or b64_v_text is "web" or b64_v_text is "base64url" or b64_v_text is "base64_url" or b64_v_text is "base64-url" or b64_v_text is "url-safe" or b64_v_text is "url safe" then
            give back "url"
        end
        if b64_v_text is "auto" or b64_v_text is "any" or b64_v_text is "either" or b64_v_text is "both" then
            give back "auto"
        end
        _b64_fail("base64 variant must be standard, url_safe, or auto")
    end
    to _b64_output(data, mode)
        if mode is nothing then
            give back data
        end
        if not is_text(mode) then
            _b64_fail("output mode must be text or bytes")
        end
        set b64_o_mode to text.lowercase(text.trim(mode))
        if b64_o_mode is "bytes" or b64_o_mode is "byte" or b64_o_mode is "list" or b64_o_mode is "raw" then
            give back data
        end
        if b64_o_mode is "auto" then
            set b64_o_text to ""
            set b64_o_ok to yes
            try
                set b64_o_text to bytes.text(data)
            catch b64_o_problem
                set b64_o_ok to no
            end
            if b64_o_ok is yes then
                give back b64_o_text
            end
            give back data
        end
        if b64_o_mode is not "text" and b64_o_mode is not "string" and b64_o_mode is not "utf8" and b64_o_mode is not "utf-8" then
            _b64_fail("output mode must be text or bytes")
        end
        set b64_o_text to ""
        set b64_o_ok to yes
        try
            set b64_o_text to bytes.text(data)
        catch b64_o_problem
            set b64_o_ok to no
        end
        if b64_o_ok is no then
            _b64_fail("decoded bytes are not valid UTF-8 text")
        end
        give back b64_o_text
    end
    to _b64_emit(digit, alphabet)
        give back text.slice(alphabet, digit, 1)
    end
    to _b64_encode_bytes(data, alphabet, pad)
        set b64_e_parts to []
        set b64_e_chunk to ""
        set b64_e_index to 0
        set b64_e_total to length(data)
        while b64_e_index < b64_e_total
            set b64_e_b1 to data[b64_e_index]
            set b64_e_b2 to 0
            set b64_e_b3 to 0
            set b64_e_have2 to no
            set b64_e_have3 to no
            if b64_e_index + 1 < b64_e_total then
                set b64_e_b2 to data[b64_e_index + 1]
                set b64_e_have2 to yes
            end
            if b64_e_index + 2 < b64_e_total then
                set b64_e_b3 to data[b64_e_index + 2]
                set b64_e_have3 to yes
            end
            set b64_e_triple to b64_e_b1 * 65536 + b64_e_b2 * 256 + b64_e_b3
            set b64_e_c1 to math.floor(b64_e_triple / 262144) % 64
            set b64_e_c2 to math.floor(b64_e_triple / 4096) % 64
            set b64_e_c3 to math.floor(b64_e_triple / 64) % 64
            set b64_e_c4 to b64_e_triple % 64
            set b64_e_chunk to b64_e_chunk + _b64_emit(b64_e_c1, alphabet)
            if length(b64_e_chunk) >= 64 then
                append("b64_e_parts", b64_e_chunk)
                set b64_e_chunk to ""
            end
            set b64_e_chunk to b64_e_chunk + _b64_emit(b64_e_c2, alphabet)
            if length(b64_e_chunk) >= 64 then
                append("b64_e_parts", b64_e_chunk)
                set b64_e_chunk to ""
            end
            if b64_e_have3 is yes then
                set b64_e_chunk to b64_e_chunk + _b64_emit(b64_e_c3, alphabet)
                if length(b64_e_chunk) >= 64 then
                    append("b64_e_parts", b64_e_chunk)
                    set b64_e_chunk to ""
                end
                set b64_e_chunk to b64_e_chunk + _b64_emit(b64_e_c4, alphabet)
                if length(b64_e_chunk) >= 64 then
                    append("b64_e_parts", b64_e_chunk)
                    set b64_e_chunk to ""
                end
            else if b64_e_have2 is yes then
                set b64_e_chunk to b64_e_chunk + _b64_emit(b64_e_c3, alphabet)
                if length(b64_e_chunk) >= 64 then
                    append("b64_e_parts", b64_e_chunk)
                    set b64_e_chunk to ""
                end
                if pad is yes then
                    set b64_e_chunk to b64_e_chunk + "="
                end
            else
                if pad is yes then
                    set b64_e_chunk to b64_e_chunk + "=="
                end
            end
            set b64_e_index to b64_e_index + 3
        end
        if b64_e_chunk is not "" then
            append("b64_e_parts", b64_e_chunk)
        end
        give back text.join(b64_e_parts, "")
    end
    to _b64_digit(code, url_safe)
        if code >= 65 and code <= 90 then
            give back code - 65
        end
        if code >= 97 and code <= 122 then
            give back code - 97 + 26
        end
        if code >= 48 and code <= 57 then
            give back code - 48 + 52
        end
        if url_safe is yes then
            if code is 45 then
                give back 62
            end
            if code is 95 then
                give back 63
            end
        else
            if code is 43 then
                give back 62
            end
            if code is 47 then
                give back 63
            end
        end
        give back nothing
    end
    to _b64_decode_bytes(value, url_safe, mode)
        set b64_d_text to _b64_text(value, "base64 text")
        if length(b64_d_text) > B64_MAX_ENCODED then
            _b64_fail("base64 text must be at most " + to_text(B64_MAX_ENCODED) + " characters")
        end
        set b64_d_in to bytes.from_text(b64_d_text)
        set b64_d_total to length(b64_d_in)
        if b64_d_total > B64_MAX_ENCODED then
            _b64_fail("base64 text must be at most " + to_text(B64_MAX_ENCODED) + " characters")
        end
        set b64_d_equals to -1
        set b64_d_index to 0
        while b64_d_index < b64_d_total
            if b64_d_in[b64_d_index] is 61 then
                set b64_d_equals to b64_d_index
                break
            end
            set b64_d_index to b64_d_index + 1
        end
        set b64_d_body to b64_d_total
        set b64_d_pad to 0
        if b64_d_equals >= 0 then
            set b64_d_body to b64_d_equals
            set b64_d_pad to b64_d_total - b64_d_equals
            set b64_d_index to b64_d_equals
            while b64_d_index < b64_d_total
                if b64_d_in[b64_d_index] is not 61 then
                    _b64_fail("base64 padding must be at the end")
                end
                set b64_d_index to b64_d_index + 1
            end
        end
        set b64_d_remainder to b64_d_body % 4
        if b64_d_remainder is 1 then
            _b64_fail("base64 text has an invalid length")
        end
        if b64_d_pad is not 0 then
            set b64_d_required to (4 - b64_d_remainder) % 4
            if b64_d_pad is not b64_d_required then
                _b64_fail("base64 text has incorrect padding")
            end
        end
        set b64_d_index to 0
        while b64_d_index < b64_d_body
            set b64_d_code to b64_d_in[b64_d_index]
            set b64_d_value to _b64_digit(b64_d_code, url_safe)
            if b64_d_value is nothing then
                _b64_fail("base64 text has an invalid character at position " + to_text(b64_d_index))
            end
            if b64_d_index is b64_d_body - 1 then
                if b64_d_remainder is 2 and b64_d_value % 16 is not 0 then
                    _b64_fail("base64 text has non-zero trailing bits")
                end
                if b64_d_remainder is 3 and b64_d_value % 4 is not 0 then
                    _b64_fail("base64 text has non-zero trailing bits")
                end
            end
            set b64_d_index to b64_d_index + 1
        end
        set b64_d_out to []
        set b64_d_index to 0
        while b64_d_index + 4 <= b64_d_body
            set b64_d_d1 to _b64_digit(b64_d_in[b64_d_index], url_safe)
            set b64_d_d2 to _b64_digit(b64_d_in[b64_d_index + 1], url_safe)
            set b64_d_d3 to _b64_digit(b64_d_in[b64_d_index + 2], url_safe)
            set b64_d_d4 to _b64_digit(b64_d_in[b64_d_index + 3], url_safe)
            append("b64_d_out", b64_d_d1 * 4 + math.floor(b64_d_d2 / 16))
            append("b64_d_out", b64_d_d2 % 16 * 16 + math.floor(b64_d_d3 / 4))
            append("b64_d_out", b64_d_d3 % 4 * 64 + b64_d_d4)
            set b64_d_index to b64_d_index + 4
        end
        if b64_d_remainder is 2 then
            set b64_d_d1 to _b64_digit(b64_d_in[b64_d_index], url_safe)
            set b64_d_d2 to _b64_digit(b64_d_in[b64_d_index + 1], url_safe)
            append("b64_d_out", b64_d_d1 * 4 + math.floor(b64_d_d2 / 16))
        else if b64_d_remainder is 3 then
            set b64_d_d1 to _b64_digit(b64_d_in[b64_d_index], url_safe)
            set b64_d_d2 to _b64_digit(b64_d_in[b64_d_index + 1], url_safe)
            set b64_d_d3 to _b64_digit(b64_d_in[b64_d_index + 2], url_safe)
            append("b64_d_out", b64_d_d1 * 4 + math.floor(b64_d_d2 / 16))
            append("b64_d_out", b64_d_d2 % 16 * 16 + math.floor(b64_d_d3 / 4))
        end
        give back _b64_output(b64_d_out, mode)
    end
    to _b64_validate(value, url_safe)
        if not is_text(value) then
            give back no
        end
        if length(value) > B64_MAX_ENCODED then
            give back no
        end
        set b64_v_in to bytes.from_text(value)
        set b64_v_total to length(b64_v_in)
        if b64_v_total > B64_MAX_ENCODED then
            give back no
        end
        set b64_v_equals to -1
        set b64_v_index to 0
        while b64_v_index < b64_v_total
            if b64_v_in[b64_v_index] is 61 then
                set b64_v_equals to b64_v_index
                break
            end
            set b64_v_index to b64_v_index + 1
        end
        set b64_v_body to b64_v_total
        set b64_v_pad to 0
        if b64_v_equals >= 0 then
            set b64_v_body to b64_v_equals
            set b64_v_pad to b64_v_total - b64_v_equals
            set b64_v_index to b64_v_equals
            while b64_v_index < b64_v_total
                if b64_v_in[b64_v_index] is not 61 then
                    give back no
                end
                set b64_v_index to b64_v_index + 1
            end
        end
        set b64_v_remainder to b64_v_body % 4
        if b64_v_remainder is 1 then
            give back no
        end
        if b64_v_pad is not 0 then
            set b64_v_required to (4 - b64_v_remainder) % 4
            if b64_v_pad is not b64_v_required then
                give back no
            end
        end
        set b64_v_index to 0
        while b64_v_index < b64_v_body
            set b64_v_value to _b64_digit(b64_v_in[b64_v_index], url_safe)
            if b64_v_value is nothing then
                give back no
            end
            if b64_v_index is b64_v_body - 1 then
                if b64_v_remainder is 2 and b64_v_value % 16 is not 0 then
                    give back no
                end
                if b64_v_remainder is 3 and b64_v_value % 4 is not 0 then
                    give back no
                end
            end
            set b64_v_index to b64_v_index + 1
        end
        give back yes
    end
    to base64_encode(data, padding)
        set b64_enc_data to _b64_bytes(data, "data")
        set b64_enc_pad to _b64_padding(padding, yes, "padding option")
        give back _b64_encode_bytes(b64_enc_data, B64_STANDARD, b64_enc_pad)
    end
    to base64_encode_url_safe(data, padding)
        set b64_encu_data to _b64_bytes(data, "data")
        set b64_encu_pad to _b64_padding(padding, no, "padding option")
        give back _b64_encode_bytes(b64_encu_data, B64_URL_SAFE, b64_encu_pad)
    end
    to base64_decode(value, mode)
        give back _b64_decode_bytes(value, no, mode)
    end
    to base64_decode_url_safe(value, mode)
        give back _b64_decode_bytes(value, yes, mode)
    end
    to base64_is_valid(value, variant)
        if not is_text(value) then
            give back no
        end
        set b64_iv_variant to "auto"
        if variant is yes then
            set b64_iv_variant to "url"
        else if variant is no then
            set b64_iv_variant to "standard"
        else if variant is not nothing then
            set b64_iv_known to yes
            try
                set b64_iv_variant to _b64_variant(variant)
            catch b64_iv_problem
                set b64_iv_known to no
            end
            if b64_iv_known is no then
                give back no
            end
        end
        if b64_iv_variant is "standard" then
            give back _b64_validate(value, no)
        end
        if b64_iv_variant is "url" then
            give back _b64_validate(value, yes)
        end
        if _b64_validate(value, no) is yes then
            give back yes
        end
        give back _b64_validate(value, yes)
    end
    to _b64_size(value)
        if value is yes or value is no then
            _b64_fail("byte count must be a whole number")
        end
        if not is_number(value) then
            _b64_fail("byte count must be a whole number")
        end
        if value is not value then
            _b64_fail("byte count must be a whole number")
        end
        if value - value is not 0 then
            _b64_fail("byte count must be a whole number")
        end
        if value is not math.floor(value) then
            _b64_fail("byte count must be a whole number")
        end
        if value < 0 then
            _b64_fail("byte count must not be negative")
        end
        if value > B64_MAX_LEN_INPUT then
            _b64_fail("byte count is too large")
        end
        give back value
    end
    to base64_encoded_len(byte_count, padding)
        set b64_el_count to _b64_size(byte_count)
        set b64_el_pad to _b64_padding(padding, yes, "padding option")
        set b64_el_groups to math.floor(b64_el_count / 3)
        set b64_el_remainder to b64_el_count % 3
        if b64_el_remainder is not 0 then
            set b64_el_groups to b64_el_groups + 1
        end
        set b64_el_length to b64_el_groups * 4
        if b64_el_pad is no then
            if b64_el_remainder is 1 then
                set b64_el_length to b64_el_length - 2
            else if b64_el_remainder is 2 then
                set b64_el_length to b64_el_length - 1
            end
        end
        give back b64_el_length
    end
    export base64_encode, base64_encode_url_safe, base64_decode, base64_decode_url_safe
    export base64_is_valid, base64_encoded_len
end
