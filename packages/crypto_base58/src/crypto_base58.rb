// crypto_base58 - pure Redblue Base58 and Base58Check codecs.
//
// Public functions:
//   base58_encode / base58_decode              Bitcoin Base58 alphabet
//   base58check_encode / base58check_decode    Base58 with a 4-byte checksum
//   base58_decode_bytes / base58check_decode_bytes
//   is_valid_base58 / is_valid_base58check
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders return text when the decoded bytes are valid UTF-8, otherwise the
// byte list is returned. Pass "text" or "bytes" as the optional mode argument
// to require one exact output kind. Invalid input raises a catchable error.
//
// The alphabet and leading-zero rules are the Bitcoin Base58 convention used
// by Bitcoin Core (MIT), the Python base58 package (MIT), the Rust bs58 crate
// (MIT/Apache-2.0), and the Go btcutil/base58 package (ISC). Base58Check adds
// the first four bytes of SHA-256(SHA-256(payload)) as a checksum. The
// implementation is original pure Redblue and uses only bounded integer and
// byte-array arithmetic.
module crypto_base58
    set _b58_alphabet to "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
    set _b58_max_text to 4160
    set _b58_max_bytes to 3000
    set _b58_limb_bits to 23
    set _b58_limb_base to 8388608
    set _b58_digit_chunk_size to 5
    set _b58_digit_chunk_divisor to 656356768
    set _b58_max_mode_length to 64
    set _b58_pow2_table to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824]
    set _b58_pow58_table to [1, 58, 3364, 195112, 11316496, 656356768]
    to _b58_fail(reason)
        assert(no, "crypto_base58: " + reason)
        give back nothing
    end
    to _b58_is_byte(value)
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
    to _b58_trim_leading_zeros(limbs)
        set b58_tl_index to 0
        while b58_tl_index < length(limbs)
            if limbs[b58_tl_index] is not 0 then
                break
            end
            set b58_tl_index to b58_tl_index + 1
        end
        if b58_tl_index is 0 then
            give back limbs
        end
        set b58_tl_rest to skip(limbs, b58_tl_index)
        give back b58_tl_rest
    end
    to _b58_scan_digits(value, label)
        set b58_sd_digits to []
        set b58_sd_index to 0
        while b58_sd_index < length(value)
            set b58_sd_character to text.slice(value, b58_sd_index, 1)
            set b58_sd_digit to text.index_of(_b58_alphabet, b58_sd_character)
            if b58_sd_digit is nothing then
                _b58_fail(label + " has an invalid character at position " + to_text(b58_sd_index))
            end
            append("b58_sd_digits", b58_sd_digit)
            set b58_sd_index to b58_sd_index + 1
        end
        give back b58_sd_digits
    end
    to _b58_bytes(data, label)
        if is_text(data) then
            if length(data) > _b58_max_bytes then
                _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
            end
            set b58_b_text to bytes.from_text(data)
            if length(b58_b_text) > _b58_max_bytes then
                _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
            end
            give back b58_b_text
        end
        if not is_list(data) then
            _b58_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _b58_max_bytes then
            _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
        end
        set b58_b_result to []
        set b58_b_index to 0
        while b58_b_index < length(data)
            if not _b58_is_byte(data[b58_b_index]) then
                _b58_fail("byte at index " + to_text(b58_b_index) + " must be a whole number from 0 to 255")
            end
            append("b58_b_result", data[b58_b_index])
            set b58_b_index to b58_b_index + 1
        end
        give back b58_b_result
    end
    to _b58_text(value, label)
        if not is_text(value) then
            _b58_fail(label + " must be text")
        end
        give back value
    end
    to _b58_mode_kind(mode)
        if mode is nothing then
            give back nothing
        end
        if not is_text(mode) then
            _b58_fail("output mode must be text or bytes")
        end
        if length(mode) > _b58_max_mode_length then
            _b58_fail("output mode must be text or bytes")
        end
        set b58_mk_mode to text.lowercase(text.trim(mode))
        if b58_mk_mode is "bytes" or b58_mk_mode is "byte" or b58_mk_mode is "list" then
            give back "bytes"
        end
        if b58_mk_mode is "text" or b58_mk_mode is "string" then
            give back "text"
        end
        _b58_fail("output mode must be text or bytes")
    end
    to _b58_output(data, mode)
        set b58_o_kind to _b58_mode_kind(mode)
        if b58_o_kind is "bytes" then
            give back data
        end
        if b58_o_kind is "text" then
            set b58_o_text to ""
            set b58_o_ok to yes
            try
                set b58_o_text to bytes.text(data)
            catch b58_o_problem
                set b58_o_ok to no
            end
            if b58_o_ok is no then
                _b58_fail("decoded bytes are not valid UTF-8 text")
            end
            give back b58_o_text
        end
        set b58_o_text to ""
        set b58_o_ok to yes
        try
            set b58_o_text to bytes.text(data)
        catch b58_o_problem
            set b58_o_ok to no
        end
        if b58_o_ok is yes then
            give back b58_o_text
        end
        give back data
    end
    to _b58_encode_bytes(data)
        set b58_e_zeros to 0
        while b58_e_zeros < length(data)
            if data[b58_e_zeros] is not 0 then
                break
            end
            set b58_e_zeros to b58_e_zeros + 1
        end
        set b58_e_body to skip(data, b58_e_zeros)
        set b58_e_limbs to []
        set b58_e_buffer to 0
        set b58_e_bits to 0
        set b58_e_index to length(b58_e_body) - 1
        while b58_e_index >= 0
            set b58_e_buffer to b58_e_buffer + b58_e_body[b58_e_index] * _b58_pow2_table[b58_e_bits]
            set b58_e_bits to b58_e_bits + 8
            while b58_e_bits >= _b58_limb_bits
                append("b58_e_limbs", b58_e_buffer % _b58_limb_base)
                set b58_e_buffer to math.floor(b58_e_buffer / _b58_limb_base)
                set b58_e_bits to b58_e_bits - _b58_limb_bits
            end
            set b58_e_index to b58_e_index - 1
        end
        if b58_e_buffer > 0 then
            append("b58_e_limbs", b58_e_buffer)
        end
        set b58_e_limbs to reverse(b58_e_limbs)
        set b58_e_digits to []
        while length(b58_e_limbs) > 0
            set b58_e_quotient to []
            set b58_e_carry to 0
            set b58_e_index to 0
            while b58_e_index < length(b58_e_limbs)
                set b58_e_accumulator to b58_e_carry * _b58_limb_base + b58_e_limbs[b58_e_index]
                set b58_e_quotient_digit to math.floor(b58_e_accumulator / _b58_digit_chunk_divisor)
                append("b58_e_quotient", b58_e_quotient_digit)
                set b58_e_carry to b58_e_accumulator - b58_e_quotient_digit * _b58_digit_chunk_divisor
                set b58_e_index to b58_e_index + 1
            end
            set b58_e_limbs to _b58_trim_leading_zeros(b58_e_quotient)
            set b58_e_needed to 0
            if length(b58_e_limbs) > 0 then
                set b58_e_needed to _b58_digit_chunk_size
            end
            set b58_e_digit_count to 0
            while b58_e_carry > 0 or b58_e_digit_count < b58_e_needed
                append("b58_e_digits", b58_e_carry % 58)
                set b58_e_carry to math.floor(b58_e_carry / 58)
                set b58_e_digit_count to b58_e_digit_count + 1
            end
        end
        set b58_e_parts to []
        set b58_e_chunk to ""
        set b58_e_prefix to 0
        while b58_e_prefix < b58_e_zeros
            set b58_e_chunk to b58_e_chunk + "1"
            if length(b58_e_chunk) >= 64 then
                append("b58_e_parts", b58_e_chunk)
                set b58_e_chunk to ""
            end
            set b58_e_prefix to b58_e_prefix + 1
        end
        set b58_e_digit_index to length(b58_e_digits) - 1
        while b58_e_digit_index >= 0
            set b58_e_symbol to text.slice(_b58_alphabet, b58_e_digits[b58_e_digit_index], 1)
            set b58_e_chunk to b58_e_chunk + b58_e_symbol
            if length(b58_e_chunk) >= 64 then
                append("b58_e_parts", b58_e_chunk)
                set b58_e_chunk to ""
            end
            set b58_e_digit_index to b58_e_digit_index - 1
        end
        if b58_e_chunk is not "" then
            append("b58_e_parts", b58_e_chunk)
        end
        give back text.join(b58_e_parts, "")
    end
    to _b58_decode_bytes(value, label, limit)
        set b58_d_text to _b58_text(value, label)
        set b58_d_length to length(b58_d_text)
        if b58_d_length > _b58_max_text then
            _b58_fail(label + " must be at most " + to_text(_b58_max_text) + " characters")
        end
        set b58_d_digits to _b58_scan_digits(b58_d_text, label)
        set b58_d_zeros to 0
        while b58_d_zeros < b58_d_length
            if b58_d_digits[b58_d_zeros] is not 0 then
                break
            end
            set b58_d_zeros to b58_d_zeros + 1
        end
        set b58_d_limbs to []
        set b58_d_index to b58_d_zeros
        while b58_d_index < b58_d_length
            set b58_d_chunk_length to _b58_digit_chunk_size
            if b58_d_length - b58_d_index < b58_d_chunk_length then
                set b58_d_chunk_length to b58_d_length - b58_d_index
            end
            set b58_d_chunk_value to 0
            set b58_d_chunk_index to 0
            while b58_d_chunk_index < b58_d_chunk_length
                set b58_d_chunk_value to b58_d_chunk_value * 58 + b58_d_digits[b58_d_index + b58_d_chunk_index]
                set b58_d_chunk_index to b58_d_chunk_index + 1
            end
            set b58_d_multiplier to _b58_pow58_table[b58_d_chunk_length]
            set b58_d_carry to b58_d_chunk_value
            set b58_d_updated to []
            set b58_d_inner to 0
            while b58_d_inner < length(b58_d_limbs)
                set b58_d_accumulator to b58_d_limbs[b58_d_inner] * b58_d_multiplier + b58_d_carry
                append("b58_d_updated", b58_d_accumulator % _b58_limb_base)
                set b58_d_carry to math.floor(b58_d_accumulator / _b58_limb_base)
                set b58_d_inner to b58_d_inner + 1
            end
            while b58_d_carry > 0
                append("b58_d_updated", b58_d_carry % _b58_limb_base)
                set b58_d_carry to math.floor(b58_d_carry / _b58_limb_base)
            end
            set b58_d_limbs to b58_d_updated
            set b58_d_index to b58_d_index + b58_d_chunk_length
        end
        set b58_d_little to []
        set b58_d_buffer to 0
        set b58_d_bits to 0
        set b58_d_limb_index to 0
        while b58_d_limb_index < length(b58_d_limbs)
            set b58_d_buffer to b58_d_buffer + b58_d_limbs[b58_d_limb_index] * _b58_pow2_table[b58_d_bits]
            set b58_d_bits to b58_d_bits + _b58_limb_bits
            while b58_d_bits >= 8
                append("b58_d_little", b58_d_buffer % 256)
                set b58_d_buffer to math.floor(b58_d_buffer / 256)
                set b58_d_bits to b58_d_bits - 8
            end
            set b58_d_limb_index to b58_d_limb_index + 1
        end
        if b58_d_buffer > 0 then
            append("b58_d_little", b58_d_buffer)
        end
        while length(b58_d_little) > 0
            if b58_d_little[length(b58_d_little) - 1] is not 0 then
                break
            end
            set b58_d_little to take(b58_d_little, length(b58_d_little) - 1)
        end
        set b58_d_result to []
        set b58_d_prefix to 0
        while b58_d_prefix < b58_d_zeros
            append("b58_d_result", 0)
            set b58_d_prefix to b58_d_prefix + 1
        end
        set b58_d_byte_index to length(b58_d_little) - 1
        while b58_d_byte_index >= 0
            append("b58_d_result", b58_d_little[b58_d_byte_index])
            set b58_d_byte_index to b58_d_byte_index - 1
        end
        if length(b58_d_result) > limit then
            _b58_fail(label + " decodes to more than " + to_text(limit) + " bytes")
        end
        give back b58_d_result
    end
    to _b58_sha256(data)
        give back hex.decode(hash.sha256(data))
    end
    to _b58_checksum(data)
        set b58_c_first to _b58_sha256(data)
        set b58_c_second to _b58_sha256(b58_c_first)
        set b58_c_result to []
        set b58_c_index to 0
        while b58_c_index < 4
            set b58_c_result to push(b58_c_result, b58_c_second[b58_c_index])
            set b58_c_index to b58_c_index + 1
        end
        give back b58_c_result
    end
    to _b58_checksum_matches(expected, actual)
        set b58_cm_difference to 0
        set b58_cm_index to 0
        while b58_cm_index < 4
            set b58_cm_delta to expected[b58_cm_index] - actual[b58_cm_index]
            set b58_cm_difference to b58_cm_difference + b58_cm_delta * b58_cm_delta
            set b58_cm_index to b58_cm_index + 1
        end
        if b58_cm_difference is 0 then
            give back yes
        end
        give back no
    end
    to base58_encode(data)
        give back _b58_encode_bytes(_b58_bytes(data, "data"))
    end
    to base58_decode(value, mode)
        _b58_mode_kind(mode)
        give back _b58_output(_b58_decode_bytes(value, "base58 text", _b58_max_bytes), mode)
    end
    to base58_decode_bytes(value)
        give back _b58_decode_bytes(value, "base58 text", _b58_max_bytes)
    end
    to base58check_encode(data)
        set b58_ce_payload to _b58_bytes(data, "data")
        set b58_ce_checksum to _b58_checksum(b58_ce_payload)
        set b58_ce_full to chain(b58_ce_payload, b58_ce_checksum)
        give back _b58_encode_bytes(b58_ce_full)
    end
    to base58check_decode(value, mode)
        _b58_mode_kind(mode)
        set b58_cd_raw to _b58_decode_bytes(value, "Base58Check text", _b58_max_bytes + 4)
        if length(b58_cd_raw) < 4 then
            _b58_fail("Base58Check value must contain a payload and a 4-byte checksum")
        end
        set b58_cd_payload_end to length(b58_cd_raw) - 4
        set b58_cd_payload to take(b58_cd_raw, b58_cd_payload_end)
        set b58_cd_actual to skip(b58_cd_raw, b58_cd_payload_end)
        set b58_cd_expected to _b58_checksum(b58_cd_payload)
        if not _b58_checksum_matches(b58_cd_expected, b58_cd_actual) then
            _b58_fail("Base58Check checksum mismatch")
        end
        give back _b58_output(b58_cd_payload, mode)
    end
    to base58check_decode_bytes(value)
        give back base58check_decode(value, "bytes")
    end
    to is_valid_base58(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > _b58_max_text then
            give back no
        end
        set b58_vb_index to 0
        while b58_vb_index < length(value)
            set b58_vb_character to text.slice(value, b58_vb_index, 1)
            if text.index_of(_b58_alphabet, b58_vb_character) is nothing then
                give back no
            end
            set b58_vb_index to b58_vb_index + 1
        end
        give back yes
    end
    to is_valid_base58check(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > _b58_max_text then
            give back no
        end
        set b58_vc_ok to yes
        try
            base58check_decode(value, "bytes")
        catch b58_vc_problem
            set b58_vc_ok to no
        end
        give back b58_vc_ok
    end
    export all
end
