// crypto_crc32_checksum - pure Redblue CRC-32 checksum primitives.
//
// Public functions:
//   crc32_ieee(data, initial)        CRC-32 IEEE 802.3 one-shot checksum
//   crc32_castagnoli(data, initial)  CRC-32C Castagnoli one-shot checksum
//   crc32_bytes(data, initial)       alias for crc32_ieee
//   crc32_update(...)                streaming update of a running checksum
//   crc32_init / crc32_final         explicit streaming state helpers
//   crc32_hex(data, ...)             eight lowercase hexadecimal digits
//   crc32_verify(...)                boolean comparison against a checksum
//   verify_checksum(...)             algorithm-dispatching verifier
//   adler32(data)                    Adler-32 checksum
//   fnv1a_64 / fnv1a_64_hex          FNV-1a 64-bit hash helpers
//
// Both CRC families use the reflected form with initial value 0xFFFFFFFF and
// final XOR 0xFFFFFFFF. The empty input therefore produces 0x00000000.
// Data may be text (hashed as its UTF-8 bytes) or a list of whole-number
// bytes from 0 to 255. All intermediate arithmetic stays in the exact integer
// range below 2^32, so no signed overflow or floating-point rounding occurs
// for any input byte or table entry.
//
// The CRC parameters follow the public Rocksoft/Williams catalogue. The API is
// modeled on zlib crc32 (zlib License), Python binascii.crc32 (PSF-2.0), Go
// hash/crc32 (BSD-3-Clause), and the Rust crc and crc32fast crates
// (MIT/Apache-2.0). This is original pure Redblue code with no native shims.
module crypto_crc32_checksum
    export crc32_ieee, crc32_castagnoli, crc32_bytes, crc32_update, crc32_init, crc32_final
    export crc32_hex, crc32_verify, verify_checksum, adler32, fnv1a_64, fnv1a_64_hex
    set _ccc_ieee_cache to []
    set _ccc_castagnoli_cache to []
    set _ccc_u32_max to 4294967295
    set _ccc_u32_mask to 4294967295
    set _ccc_poly_ieee to 3988292384
    set _ccc_poly_castagnoli to 2197175160
    set _ccc_max_input to 32768
    set _ccc_max_expected_chars to 1024
    set _ccc_max_algorithm_chars to 64
    set _ccc_max_length to 9007199254740991

    to _ccc_fail(reason)
        assert(no, "crypto_crc32_checksum: " + reason)
        give back nothing
    end

    to _ccc_is_whole(value)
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

    to _ccc_try_u32(value)
        set ccc_tu_decimal to nothing
        if type_of(value) is "decimal" then
            set ccc_tu_decimal to value
            set ccc_tu_ok to yes
            set ccc_tu_number to 0
            try
                set ccc_tu_number to decimal.to_number(value)
            catch ccc_tu_problem
                set ccc_tu_ok to no
            end
            if ccc_tu_ok is no then
                give back nothing
            end
            set value to ccc_tu_number
        end
        if not _ccc_is_whole(value) then
            give back nothing
        end
        if value < 0 or value > _ccc_u32_max then
            give back nothing
        end
        if ccc_tu_decimal is not nothing then
            if ccc_tu_decimal is not decimal.from_number(value) then
                give back nothing
            end
        end
        give back value
    end

    to _ccc_require_u32(value, label)
        set ccc_ru_value to _ccc_try_u32(value)
        if ccc_ru_value is nothing then
            _ccc_fail(label + " must be a whole number from 0 to 4294967295")
        end
        give back ccc_ru_value
    end

    to _ccc_require_length(value)
        set ccc_rl_decimal to nothing
        if type_of(value) is "decimal" then
            set ccc_rl_decimal to value
            set ccc_rl_ok to yes
            set ccc_rl_number to 0
            try
                set ccc_rl_number to decimal.to_number(value)
            catch ccc_rl_problem
                set ccc_rl_ok to no
            end
            if ccc_rl_ok is no then
                _ccc_fail("state length must be a whole number that is not negative")
            end
            set value to ccc_rl_number
        end
        if not _ccc_is_whole(value) then
            _ccc_fail("state length must be a whole number that is not negative")
        end
        if value < 0 then
            _ccc_fail("state length must be a whole number that is not negative")
        end
        if value > _ccc_max_length then
            _ccc_fail("state length must be at most " + to_text(_ccc_max_length))
        end
        if ccc_rl_decimal is not nothing then
            if ccc_rl_decimal is not decimal.from_number(value) then
                _ccc_fail("state length must be a whole number that is not negative")
            end
        end
        give back value
    end

    to _ccc_bytes(data, label)
        if is_text(data) then
            if length(data) > _ccc_max_input then
                _ccc_fail(label + " must be at most " + to_text(_ccc_max_input) + " bytes")
            end
            set ccc_b_text to bytes.from_text(data)
            if length(ccc_b_text) > _ccc_max_input then
                _ccc_fail(label + " must be at most " + to_text(_ccc_max_input) + " bytes")
            end
            give back ccc_b_text
        end
        if not is_list(data) then
            _ccc_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _ccc_max_input then
            _ccc_fail(label + " must be at most " + to_text(_ccc_max_input) + " bytes")
        end
        set ccc_b_needs_copy to no
        set ccc_b_index to 0
        while ccc_b_index < length(data)
            set ccc_b_value to data[ccc_b_index]
            if type_of(ccc_b_value) is "decimal" then
                set ccc_b_needs_copy to yes
            end
            set ccc_b_number to _ccc_try_u32(ccc_b_value)
            if ccc_b_number is nothing then
                _ccc_fail("byte at index " + to_text(ccc_b_index) + " must be a whole number from 0 to 255")
            end
            if ccc_b_number > 255 then
                _ccc_fail("byte at index " + to_text(ccc_b_index) + " must be a whole number from 0 to 255")
            end
            set ccc_b_index to ccc_b_index + 1
        end
        if ccc_b_needs_copy is no then
            give back data
        end
        set ccc_b_result to []
        set ccc_b_index to 0
        while ccc_b_index < length(data)
            append("ccc_b_result", _ccc_try_u32(data[ccc_b_index]))
            set ccc_b_index to ccc_b_index + 1
        end
        give back ccc_b_result
    end

    to _ccc_algorithm(value)
        if value is nothing then
            give back "ieee"
        end
        if not is_text(value) then
            _ccc_fail("algorithm must be text")
        end
        if length(value) > _ccc_max_algorithm_chars then
            _ccc_fail("algorithm name is too long")
        end
        set ccc_a_name to text.lowercase(text.trim(value))
        if ccc_a_name is "ieee" or ccc_a_name is "crc32" or ccc_a_name is "crc-32" or ccc_a_name is "crc_32" then
            give back "ieee"
        end
        if ccc_a_name is "crc32_ieee" or ccc_a_name is "crc-32-ieee" or ccc_a_name is "crc32-ieee" or ccc_a_name is "crc_32_ieee" or ccc_a_name is "crc32ieee" or ccc_a_name is "crc32/ieee" or ccc_a_name is "crc-32/ieee" then
            give back "ieee"
        end
        if ccc_a_name is "ieee8023" or ccc_a_name is "ieee802.3" or ccc_a_name is "ieee-802.3" or ccc_a_name is "ieee_802_3" or ccc_a_name is "ieee-8023" or ccc_a_name is "ieee_8023" or ccc_a_name is "802.3" or ccc_a_name is "802-3" or ccc_a_name is "8023" then
            give back "ieee"
        end
        if ccc_a_name is "iso-hdlc" or ccc_a_name is "iso_hdlc" or ccc_a_name is "isohdlc" or ccc_a_name is "hdlc" or ccc_a_name is "crc-32/iso-hdlc" or ccc_a_name is "crc32/iso-hdlc" or ccc_a_name is "crc-32-iso-hdlc" or ccc_a_name is "crc32-iso-hdlc" or ccc_a_name is "crc_32_iso_hdlc" or ccc_a_name is "crc32_iso_hdlc" or ccc_a_name is "crc-32/iso_hdlc" then
            give back "ieee"
        end
        if ccc_a_name is "crc32/iso_hdlc" or ccc_a_name is "crc_32/iso_hdlc" or ccc_a_name is "crc32-iso_hdlc" or ccc_a_name is "crc32/hdlc" or ccc_a_name is "crc-32/hdlc" or ccc_a_name is "crc_32/hdlc" then
            give back "ieee"
        end
        if ccc_a_name is "castagnoli" or ccc_a_name is "castagnoli32" or ccc_a_name is "crc32c" or ccc_a_name is "crc-32c" or ccc_a_name is "crc_32c" or ccc_a_name is "crc_32_c" or ccc_a_name is "crc32-c" or ccc_a_name is "crc32_c" then
            give back "castagnoli"
        end
        if ccc_a_name is "crc32_castagnoli" or ccc_a_name is "crc32-castagnoli" or ccc_a_name is "crc_32_castagnoli" or ccc_a_name is "crc32c_castagnoli" or ccc_a_name is "crc32c-castagnoli" or ccc_a_name is "crc-32-castagnoli" or ccc_a_name is "crc-32c-castagnoli" or ccc_a_name is "iscsi" then
            give back "castagnoli"
        end
        if ccc_a_name is "crc-32/iscsi" or ccc_a_name is "crc32/iscsi" or ccc_a_name is "crc-32c/iscsi" or ccc_a_name is "crc32c/iscsi" or ccc_a_name is "crc-32c-iscsi" or ccc_a_name is "crc32c-iscsi" or ccc_a_name is "crc-32-c/iscsi" or ccc_a_name is "crc32-c/iscsi" or ccc_a_name is "crc32c_iscsi" or ccc_a_name is "crc-32c_iscsi" then
            give back "castagnoli"
        end
        if ccc_a_name is "crc_32c/iscsi" or ccc_a_name is "crc32_c/iscsi" or ccc_a_name is "crc-32_c/iscsi" or ccc_a_name is "crc32_c_iscsi" or ccc_a_name is "crc32-c_iscsi" or ccc_a_name is "crc_32c_iscsi" or ccc_a_name is "crc32_c-iscsi" or ccc_a_name is "crc_32c-iscsi" then
            give back "castagnoli"
        end
        _ccc_fail("unknown CRC algorithm")
    end

    to _ccc_xor8(left, right)
        set ccc_x8_left to left
        set ccc_x8_right to right
        set ccc_x8_result to 0
        set ccc_x8_place to 1
        set ccc_x8_step to 0
        while ccc_x8_step < 8
            set ccc_x8_a to ccc_x8_left % 2
            set ccc_x8_b to ccc_x8_right % 2
            if ccc_x8_a is not ccc_x8_b then
                set ccc_x8_result to ccc_x8_result + ccc_x8_place
            end
            set ccc_x8_left to math.floor(ccc_x8_left / 2)
            set ccc_x8_right to math.floor(ccc_x8_right / 2)
            set ccc_x8_place to ccc_x8_place * 2
            set ccc_x8_step to ccc_x8_step + 1
        end
        give back ccc_x8_result
    end

    to _ccc_xor32(left, right)
        set ccc_x32_left to left
        set ccc_x32_right to right
        set ccc_x32_result to 0
        set ccc_x32_place to 1
        set ccc_x32_step to 0
        while ccc_x32_step < 4
            set ccc_x32_result to ccc_x32_result + _ccc_xor8(ccc_x32_left % 256, ccc_x32_right % 256) * ccc_x32_place
            set ccc_x32_left to math.floor(ccc_x32_left / 256)
            set ccc_x32_right to math.floor(ccc_x32_right / 256)
            set ccc_x32_place to ccc_x32_place * 256
            set ccc_x32_step to ccc_x32_step + 1
        end
        give back ccc_x32_result
    end

    to _ccc_hex32(value)
        set ccc_h32_digits to "0123456789abcdef"
        set ccc_h32_hex to ""
        set ccc_h32_divisor to 268435456
        while ccc_h32_divisor >= 1
            set ccc_h32_nibble to math.floor(value / ccc_h32_divisor) % 16
            set ccc_h32_hex to ccc_h32_hex + text.slice(ccc_h32_digits, ccc_h32_nibble, 1)
            set ccc_h32_divisor to ccc_h32_divisor / 16
        end
        give back ccc_h32_hex
    end

    to _ccc_build_table(polynomial)
        set ccc_bt_table to []
        set ccc_bt_entry to 0
        while ccc_bt_entry < 256
            set ccc_bt_value to ccc_bt_entry
            set ccc_bt_bit to 0
            while ccc_bt_bit < 8
                if ccc_bt_value % 2 is 1 then
                    set ccc_bt_value to _ccc_xor32(math.floor(ccc_bt_value / 2), polynomial)
                else
                    set ccc_bt_value to math.floor(ccc_bt_value / 2)
                end
                set ccc_bt_bit to ccc_bt_bit + 1
            end
            set ccc_bt_table to push(ccc_bt_table, ccc_bt_value)
            set ccc_bt_entry to ccc_bt_entry + 1
        end
        give back ccc_bt_table
    end

    to _ccc_table(algorithm)
        if algorithm is "castagnoli" then
            if length(_ccc_castagnoli_cache) is 0 then
                set _ccc_castagnoli_cache to _ccc_build_table(_ccc_poly_castagnoli)
            end
            give back _ccc_castagnoli_cache
        end
        if length(_ccc_ieee_cache) is 0 then
            set _ccc_ieee_cache to _ccc_build_table(_ccc_poly_ieee)
        end
        give back _ccc_ieee_cache
    end

    to _ccc_update_raw(value, data, table)
        set ccc_ur_value to value
        for each ccc_ur_byte in data
            set ccc_ur_index to _ccc_xor8(ccc_ur_value % 256, ccc_ur_byte)
            set ccc_ur_value to _ccc_xor32(math.floor(ccc_ur_value / 256), table[ccc_ur_index])
        end
        give back ccc_ur_value
    end

    to _ccc_checksum_bytes(data, algorithm, initial)
        set ccc_cb_prior to 0
        if initial is not nothing then
            set ccc_cb_prior to _ccc_require_u32(initial, "initial checksum")
        end
        set ccc_cb_table to _ccc_table(algorithm)
        set ccc_cb_internal to _ccc_xor32(ccc_cb_prior, _ccc_u32_mask)
        set ccc_cb_internal to _ccc_update_raw(ccc_cb_internal, data, ccc_cb_table)
        give back _ccc_xor32(ccc_cb_internal, _ccc_u32_mask)
    end

    to _ccc_checksum(data, algorithm, initial)
        set ccc_c_data to _ccc_bytes(data, "data")
        give back _ccc_checksum_bytes(ccc_c_data, algorithm, initial)
    end

    to _ccc_is_hex_text(value)
        if length(value) is 0 then
            give back no
        end
        set ccc_iht_index to 0
        while ccc_iht_index < length(value)
            if text.index_of("0123456789abcdef", text.slice(value, ccc_iht_index, 1)) is nothing then
                give back no
            end
            set ccc_iht_index to ccc_iht_index + 1
        end
        give back yes
    end

    to _ccc_is_decimal_text(value)
        if length(value) is 0 then
            give back no
        end
        set ccc_idt_index to 0
        while ccc_idt_index < length(value)
            if text.index_of("0123456789", text.slice(value, ccc_idt_index, 1)) is nothing then
                give back no
            end
            set ccc_idt_index to ccc_idt_index + 1
        end
        give back yes
    end

    to _ccc_trim_leading_zeros(value)
        set ccc_tlz_index to 0
        set ccc_tlz_length to length(value)
        while ccc_tlz_index < ccc_tlz_length - 1 and text.slice(value, ccc_tlz_index, 1) is "0"
            set ccc_tlz_index to ccc_tlz_index + 1
        end
        if ccc_tlz_index is 0 then
            give back value
        end
        give back text.slice(value, ccc_tlz_index, ccc_tlz_length - ccc_tlz_index)
    end

    to _ccc_hex_to_number(value)
        if length(value) > 8 or not _ccc_is_hex_text(value) then
            give back nothing
        end
        set ccc_hn_value to 0
        set ccc_hn_index to 0
        while ccc_hn_index < length(value)
            set ccc_hn_digit to text.index_of("0123456789abcdef", text.slice(value, ccc_hn_index, 1))
            set ccc_hn_value to ccc_hn_value * 16 + ccc_hn_digit
            set ccc_hn_index to ccc_hn_index + 1
        end
        give back ccc_hn_value
    end

    to _ccc_decimal_to_u32(value)
        if length(value) is 0 or length(value) > _ccc_max_expected_chars then
            give back nothing
        end
        set ccc_dt_text to _ccc_trim_leading_zeros(value)
        if length(ccc_dt_text) > 10 then
            give back nothing
        end
        set ccc_dt_value to 0
        set ccc_dt_index to 0
        while ccc_dt_index < length(ccc_dt_text)
            set ccc_dt_char to text.slice(ccc_dt_text, ccc_dt_index, 1)
            set ccc_dt_digit to text.index_of("0123456789", ccc_dt_char)
            if ccc_dt_digit is nothing then
                give back nothing
            end
            set ccc_dt_value to ccc_dt_value * 10 + ccc_dt_digit
            set ccc_dt_index to ccc_dt_index + 1
        end
        if ccc_dt_value > _ccc_u32_max then
            give back nothing
        end
        give back ccc_dt_value
    end

    to _ccc_add_candidate(values, candidate)
        if candidate is nothing then
            give back values
        end
        give back push(values, candidate)
    end

    to _ccc_parse_expected(value)
        set ccc_pe_values to []
        if is_number(value) or type_of(value) is "decimal" then
            give back _ccc_add_candidate(ccc_pe_values, _ccc_try_u32(value))
        end
        if not is_text(value) then
            give back ccc_pe_values
        end
        if length(value) > _ccc_max_expected_chars then
            give back ccc_pe_values
        end
        set ccc_pe_text to text.lowercase(text.trim(value))
        if length(ccc_pe_text) is 0 or length(ccc_pe_text) > _ccc_max_expected_chars then
            give back ccc_pe_values
        end
        if starts_with(ccc_pe_text, "0x") then
            set ccc_pe_text to text.slice(ccc_pe_text, 2, length(ccc_pe_text) - 2)
            if length(ccc_pe_text) is 0 then
                give back ccc_pe_values
            end
            set ccc_pe_text to _ccc_trim_leading_zeros(ccc_pe_text)
            if length(ccc_pe_text) > 8 then
                give back ccc_pe_values
            end
            give back _ccc_add_candidate(ccc_pe_values, _ccc_hex_to_number(ccc_pe_text))
        end
        if _ccc_is_decimal_text(ccc_pe_text) then
            give back _ccc_add_candidate(ccc_pe_values, _ccc_decimal_to_u32(ccc_pe_text))
        end
        if _ccc_is_hex_text(ccc_pe_text) then
            set ccc_pe_hex_text to _ccc_trim_leading_zeros(ccc_pe_text)
            if length(ccc_pe_hex_text) <= 8 then
                set ccc_pe_values to _ccc_add_candidate(ccc_pe_values, _ccc_hex_to_number(ccc_pe_hex_text))
            end
        end
        give back ccc_pe_values
    end

    to _ccc_hex_to_decimal(value)
        if length(value) is 0 or length(value) > 16 or not _ccc_is_hex_text(value) then
            give back nothing
        end
        set ccc_hd_ok to yes
        set ccc_hd_value to decimal.from_text("0")
        set ccc_hd_index to 0
        try
            set ccc_hd_sixteen to decimal.from_text("16")
            while ccc_hd_index < length(value)
                set ccc_hd_digit to text.index_of("0123456789abcdef", text.slice(value, ccc_hd_index, 1))
                set ccc_hd_value to ccc_hd_value * ccc_hd_sixteen + decimal.from_number(ccc_hd_digit)
                set ccc_hd_index to ccc_hd_index + 1
            end
        catch ccc_hd_problem
            set ccc_hd_ok to no
        end
        if ccc_hd_ok is no then
            give back nothing
        end
        give back ccc_hd_value
    end

    to _ccc_u64_max_decimal()
        give back decimal.from_text("18446744073709551615")
    end

    to _ccc_bound_expected64(value)
        set ccc_be_zero to decimal.from_number(0)
        set ccc_be_one to decimal.from_number(1)
        set ccc_be_ok to yes
        try
            if value < ccc_be_zero then
                set ccc_be_ok to no
            end
            if value % ccc_be_one is not ccc_be_zero then
                set ccc_be_ok to no
            end
            if value > _ccc_u64_max_decimal() then
                set ccc_be_ok to no
            end
        catch ccc_be_problem
            set ccc_be_ok to no
        end
        if ccc_be_ok is no then
            give back nothing
        end
        give back value
    end

    to _ccc_parse_expected64(value)
        set ccc_p64_values to []
        if type_of(value) is "decimal" then
            give back _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(value))
        end
        if is_number(value) then
            if not _ccc_is_whole(value) then
                give back ccc_p64_values
            end
            if value < 0 then
                give back ccc_p64_values
            end
            if value >= 18446744073709551616 then
                give back ccc_p64_values
            end
            set ccc_p64_number_ok to yes
            set ccc_p64_number to nothing
            try
                set ccc_p64_number to decimal.from_number(value)
            catch ccc_p64_number_problem
                set ccc_p64_number_ok to no
            end
            if ccc_p64_number_ok is no then
                give back ccc_p64_values
            end
            give back _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(ccc_p64_number))
        end
        if not is_text(value) then
            give back ccc_p64_values
        end
        if length(value) > _ccc_max_expected_chars then
            give back ccc_p64_values
        end
        set ccc_p64_text to text.lowercase(text.trim(value))
        if length(ccc_p64_text) is 0 then
            give back ccc_p64_values
        end
        if starts_with(ccc_p64_text, "0x") then
            set ccc_p64_text to text.slice(ccc_p64_text, 2, length(ccc_p64_text) - 2)
            if length(ccc_p64_text) is 0 then
                give back ccc_p64_values
            end
            set ccc_p64_text to _ccc_trim_leading_zeros(ccc_p64_text)
            set ccc_p64_hex to _ccc_hex_to_decimal(ccc_p64_text)
            if ccc_p64_hex is nothing then
                give back ccc_p64_values
            end
            give back _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(ccc_p64_hex))
        end
        if _ccc_is_decimal_text(ccc_p64_text) then
            set ccc_p64_dec_text to _ccc_trim_leading_zeros(ccc_p64_text)
            if length(ccc_p64_dec_text) <= 20 then
                set ccc_p64_dec_ok to yes
                set ccc_p64_dec to nothing
                try
                    set ccc_p64_dec to decimal.from_text(ccc_p64_dec_text)
                catch ccc_p64_dec_problem
                    set ccc_p64_dec_ok to no
                end
                if ccc_p64_dec_ok is yes then
                    set ccc_p64_values to _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(ccc_p64_dec))
                end
            end
            give back ccc_p64_values
        end
        if _ccc_is_hex_text(ccc_p64_text) then
            set ccc_p64_hex_text to _ccc_trim_leading_zeros(ccc_p64_text)
            set ccc_p64_hex to _ccc_hex_to_decimal(ccc_p64_hex_text)
            if ccc_p64_hex is not nothing then
                set ccc_p64_values to _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(ccc_p64_hex))
            end
        end
        give back ccc_p64_values
    end

    to crc32_ieee(data, initial)
        give back _ccc_checksum(data, "ieee", initial)
    end

    to crc32_castagnoli(data, initial)
        give back _ccc_checksum(data, "castagnoli", initial)
    end

    to crc32_bytes(data, initial)
        give back _ccc_checksum(data, "ieee", initial)
    end

    to adler32(data)
        set ccc_ad_data to _ccc_bytes(data, "data")
        set ccc_ad_a to 1
        set ccc_ad_b to 0
        for each ccc_ad_byte in ccc_ad_data
            set ccc_ad_a to (ccc_ad_a + ccc_ad_byte) % 65521
            set ccc_ad_b to (ccc_ad_b + ccc_ad_a) % 65521
        end
        give back ccc_ad_b * 65536 + ccc_ad_a
    end

    to _ccc_fnv1a_parts(value)
        set ccc_fp_data to _ccc_bytes(value, "data")
        set ccc_fp_high to 3421674724
        set ccc_fp_low to 2216829733
        for each ccc_fp_byte in ccc_fp_data
            set ccc_fp_low to ccc_fp_low - ccc_fp_low % 256 + _ccc_xor8(ccc_fp_low % 256, ccc_fp_byte)
            set ccc_fp_product to ccc_fp_low * 435
            set ccc_fp_new_low to ccc_fp_product % 4294967296
            set ccc_fp_carry to math.floor(ccc_fp_product / 4294967296)
            set ccc_fp_new_high to (ccc_fp_low % 16777216 * 256 + ccc_fp_high * 435 + ccc_fp_carry) % 4294967296
            set ccc_fp_low to ccc_fp_new_low
            set ccc_fp_high to ccc_fp_new_high
        end
        give back {high: ccc_fp_high, low: ccc_fp_low}
    end

    to fnv1a_64(data)
        set ccc_fn_parts to _ccc_fnv1a_parts(data)
        give back decimal.from_number(ccc_fn_parts.high) * decimal.from_text("4294967296") + decimal.from_number(ccc_fn_parts.low)
    end

    to fnv1a_64_hex(data)
        set ccc_fnh_parts to _ccc_fnv1a_parts(data)
        give back _ccc_hex32(ccc_fnh_parts.high) + _ccc_hex32(ccc_fnh_parts.low)
    end

    to crc32_init(algorithm)
        set ccc_i_algorithm to _ccc_algorithm(algorithm)
        give back {algorithm: ccc_i_algorithm, value: 0, length: 0}
    end

    to crc32_final(state)
        if state is nothing then
            give back 0
        end
        if is_record(state) then
            if "value" is in keys(state) then
                give back _ccc_require_u32(state.value, "state checksum")
            end
            _ccc_fail("state is missing a checksum value")
        end
        give back _ccc_require_u32(state, "state checksum")
    end

    to crc32_update(first, second, third)
        if is_record(first) then
            if not ("algorithm" is in keys(first)) or not ("value" is in keys(first)) then
                _ccc_fail("state must be a record returned by crc32_init or crc32_update")
            end
            set ccc_u_state_algorithm to _ccc_algorithm(first.algorithm)
            set ccc_u_algorithm to ccc_u_state_algorithm
            if third is not nothing then
                set ccc_u_algorithm to _ccc_algorithm(third)
            end
            set ccc_u_prior to _ccc_require_u32(first.value, "state checksum")
            set ccc_u_length to 0
            if "length" is in keys(first) then
                set ccc_u_length to _ccc_require_length(first.length)
            end
            if ccc_u_algorithm is not ccc_u_state_algorithm then
                if ccc_u_length > 0 or ccc_u_prior is not 0 then
                    _ccc_fail("cannot change algorithm on a non-empty state")
                end
            end
            set ccc_u_incoming to _ccc_bytes(second, "data")
            set ccc_u_new_length to ccc_u_length + length(ccc_u_incoming)
            if ccc_u_new_length > _ccc_max_length then
                _ccc_fail("state length must be at most " + to_text(_ccc_max_length))
            end
            set ccc_u_new to _ccc_checksum_bytes(ccc_u_incoming, ccc_u_algorithm, ccc_u_prior)
            give back {algorithm: ccc_u_algorithm, value: ccc_u_new, length: ccc_u_new_length}
        end
        set ccc_u_data to first
        set ccc_u_prior to 0
        set ccc_u_algorithm_value to nothing
        if is_text(first) or is_list(first) then
            if second is nothing then
                set ccc_u_prior to 0
                if third is not nothing then
                    set ccc_u_algorithm_value to third
                end
            else if is_text(second) then
                set ccc_u_algorithm_value to second
                if third is not nothing then
                    set ccc_u_prior to _ccc_require_u32(third, "initial checksum")
                end
            else
                set ccc_u_prior to _ccc_require_u32(second, "initial checksum")
                if third is not nothing then
                    set ccc_u_algorithm_value to third
                end
            end
        else if is_number(first) or type_of(first) is "decimal" or first is nothing then
            if first is not nothing then
                set ccc_u_prior to _ccc_require_u32(first, "initial checksum")
            end
            set ccc_u_data to second
            if third is not nothing then
                set ccc_u_algorithm_value to third
            end
        else
            _ccc_fail("first argument must be data, a running checksum, or a state record")
        end
        set ccc_u_algorithm to _ccc_algorithm(ccc_u_algorithm_value)
        give back _ccc_checksum(ccc_u_data, ccc_u_algorithm, ccc_u_prior)
    end

    to crc32_hex(data, option, extra)
        set ccc_h_algorithm_value to nothing
        set ccc_h_initial to 0
        set ccc_h_has_initial to no
        set ccc_h_has_algorithm to no
        set ccc_h_upper to no
        if option is not nothing then
            if is_text(option) then
                if length(option) > _ccc_max_algorithm_chars then
                    _ccc_fail("algorithm name is too long")
                end
                set ccc_h_name to text.lowercase(text.trim(option))
                if ccc_h_name is "upper" or ccc_h_name is "uppercase" or ccc_h_name is "upperhex" then
                    set ccc_h_upper to yes
                else
                    set ccc_h_algorithm_value to option
                    set ccc_h_has_algorithm to yes
                end
            else
                set ccc_h_initial to _ccc_require_u32(option, "initial checksum")
                set ccc_h_has_initial to yes
            end
        end
        if extra is not nothing then
            if is_text(extra) then
                if length(extra) > _ccc_max_algorithm_chars then
                    _ccc_fail("algorithm name is too long")
                end
                set ccc_h_name to text.lowercase(text.trim(extra))
                if ccc_h_name is "upper" or ccc_h_name is "uppercase" or ccc_h_name is "upperhex" then
                    set ccc_h_upper to yes
                else
                    if ccc_h_has_algorithm is yes then
                        _ccc_fail("algorithm must be specified at most once")
                    end
                    set ccc_h_algorithm_value to extra
                    set ccc_h_has_algorithm to yes
                end
            else
                if ccc_h_has_initial is yes then
                    _ccc_fail("initial checksum must be specified at most once")
                end
                set ccc_h_initial to _ccc_require_u32(extra, "initial checksum")
                set ccc_h_has_initial to yes
            end
        end
        set ccc_h_algorithm to _ccc_algorithm(ccc_h_algorithm_value)
        set ccc_h_hex to _ccc_hex32(_ccc_checksum(data, ccc_h_algorithm, ccc_h_initial))
        if ccc_h_upper is yes then
            give back uppercase(ccc_h_hex)
        end
        give back ccc_h_hex
    end

    to _ccc_verify_u32(data, expected, algorithm)
        set ccc_v_actual to _ccc_checksum(data, algorithm, 0)
        set ccc_v_wanted to _ccc_parse_expected(expected)
        if length(ccc_v_wanted) is 0 then
            give back no
        end
        set ccc_v_index to 0
        while ccc_v_index < length(ccc_v_wanted)
            if ccc_v_actual is ccc_v_wanted[ccc_v_index] then
                give back yes
            end
            set ccc_v_index to ccc_v_index + 1
        end
        give back no
    end

    to crc32_verify(first, second, third)
        set ccc_v_data to first
        set ccc_v_expected to second
        set ccc_v_algorithm_value to third
        if (is_number(first) or type_of(first) is "decimal") and (is_text(second) or is_list(second)) then
            set ccc_v_data to second
            set ccc_v_expected to first
        end
        if is_text(first) and is_list(second) then
            set ccc_v_data to second
            set ccc_v_expected to first
        end
        if ccc_v_data is nothing then
            _ccc_fail("data must be text or a list of byte values")
        end
        set ccc_v_algorithm to _ccc_algorithm(ccc_v_algorithm_value)
        give back _ccc_verify_u32(ccc_v_data, ccc_v_expected, ccc_v_algorithm)
    end

    to verify_checksum(data, expected, algorithm)
        set ccc_vc_algorithm to "crc32"
        if algorithm is not nothing then
            if not is_text(algorithm) then
                _ccc_fail("algorithm must be text")
            end
            if length(algorithm) > _ccc_max_algorithm_chars then
                _ccc_fail("algorithm name is too long")
            end
            set ccc_vc_algorithm to text.lowercase(text.trim(algorithm))
        end
        if ccc_vc_algorithm is "adler32" or ccc_vc_algorithm is "adler-32" or ccc_vc_algorithm is "adler_32" or ccc_vc_algorithm is "adler" then
            set ccc_vc_actual to adler32(data)
            set ccc_vc_wanted to _ccc_parse_expected(expected)
            set ccc_vc_index to 0
            while ccc_vc_index < length(ccc_vc_wanted)
                if ccc_vc_actual is ccc_vc_wanted[ccc_vc_index] then
                    give back yes
                end
                set ccc_vc_index to ccc_vc_index + 1
            end
            give back no
        end
        if ccc_vc_algorithm is "fnv1a_64" or ccc_vc_algorithm is "fnv1a" or ccc_vc_algorithm is "fnv" or ccc_vc_algorithm is "fnv-1a-64" or ccc_vc_algorithm is "fnv_1a_64" or ccc_vc_algorithm is "fnv1a-64" or ccc_vc_algorithm is "fnv-1a" or ccc_vc_algorithm is "fnv_1a" or ccc_vc_algorithm is "fnv64" then
            set ccc_vc_actual64 to fnv1a_64(data)
            set ccc_vc_wanted64 to _ccc_parse_expected64(expected)
            set ccc_vc_index64 to 0
            while ccc_vc_index64 < length(ccc_vc_wanted64)
                if ccc_vc_actual64 is ccc_vc_wanted64[ccc_vc_index64] then
                    give back yes
                end
                set ccc_vc_index64 to ccc_vc_index64 + 1
            end
            give back no
        end
        set ccc_vc_crc to _ccc_algorithm(ccc_vc_algorithm)
        give back _ccc_verify_u32(data, expected, ccc_vc_crc)
    end
end
