// data_crc32_checksum - pure Redblue CRC-32 checksums.
//
// Public functions:
//   crc32_ieee(data)        CRC-32 IEEE 802.3 one-shot checksum
//   crc32_castagnoli(data)  CRC-32C Castagnoli one-shot checksum
//   crc32_update(...)       streaming update of a running checksum
//   crc32_hex(...)          eight lowercase hexadecimal digits
//   crc32_verify(...)       boolean comparison against a checksum
//   crc32_init / crc32_final  optional explicit streaming state
//
// Both algorithms use the reflected form with initial value 0xFFFFFFFF and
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
module data_crc32_checksum
    export crc32_ieee, crc32_castagnoli, crc32_update, crc32_hex, crc32_verify, crc32_init, crc32_final
    set _dcx_ieee_cache to []
    set _dcx_castagnoli_cache to []
    set _dcx_u32_max to 4294967295
    set _dcx_u32_mask to 4294967295
    set _dcx_poly_ieee to 3988292384
    set _dcx_poly_castagnoli to 2197175160
    set _dcx_max_input to 32768
    set _dcx_max_expected_chars to 1024
    set _dcx_max_algorithm_chars to 64
    set _dcx_max_length to 9007199254740991

    to _dcx_fail(reason)
        assert(no, "data_crc32_checksum: " + reason)
        give back nothing
    end

    to _dcx_is_whole(value)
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

    to _dcx_try_u32(value)
        if type_of(value) is "decimal" then
            set dcx_tu_ok to yes
            set dcx_tu_number to 0
            try
                set dcx_tu_number to decimal.to_number(value)
            catch dcx_tu_problem
                set dcx_tu_ok to no
            end
            if dcx_tu_ok is no then
                give back nothing
            end
            set value to dcx_tu_number
        end
        if not _dcx_is_whole(value) then
            give back nothing
        end
        if value < 0 or value > _dcx_u32_max then
            give back nothing
        end
        give back value
    end

    to _dcx_require_u32(value, label)
        set dcx_ru_value to _dcx_try_u32(value)
        if dcx_ru_value is nothing then
            _dcx_fail(label + " must be a whole number from 0 to 4294967295")
        end
        give back dcx_ru_value
    end

    to _dcx_require_length(value)
        if type_of(value) is "decimal" then
            set dcx_rl_ok to yes
            set dcx_rl_number to 0
            try
                set dcx_rl_number to decimal.to_number(value)
            catch dcx_rl_problem
                set dcx_rl_ok to no
            end
            if dcx_rl_ok is no then
                _dcx_fail("state length must be a whole number that is not negative")
            end
            set value to dcx_rl_number
        end
        if not _dcx_is_whole(value) then
            _dcx_fail("state length must be a whole number that is not negative")
        end
        if value < 0 then
            _dcx_fail("state length must be a whole number that is not negative")
        end
        if value > _dcx_max_length then
            _dcx_fail("state length must be at most " + to_text(_dcx_max_length))
        end
        give back value
    end

    to _dcx_bytes(data, label)
        if is_text(data) then
            if length(data) > _dcx_max_input then
                _dcx_fail(label + " must be at most " + to_text(_dcx_max_input) + " bytes")
            end
            set dcx_b_text to bytes.from_text(data)
            if length(dcx_b_text) > _dcx_max_input then
                _dcx_fail(label + " must be at most " + to_text(_dcx_max_input) + " bytes")
            end
            give back dcx_b_text
        end
        if not is_list(data) then
            _dcx_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _dcx_max_input then
            _dcx_fail(label + " must be at most " + to_text(_dcx_max_input) + " bytes")
        end
        set dcx_b_needs_copy to no
        set dcx_b_index to 0
        while dcx_b_index < length(data)
            set dcx_b_value to data[dcx_b_index]
            if type_of(dcx_b_value) is "decimal" then
                set dcx_b_needs_copy to yes
            end
            set dcx_b_number to _dcx_try_u32(dcx_b_value)
            if dcx_b_number is nothing then
                _dcx_fail("byte at index " + to_text(dcx_b_index) + " must be a whole number from 0 to 255")
            end
            if dcx_b_number > 255 then
                _dcx_fail("byte at index " + to_text(dcx_b_index) + " must be a whole number from 0 to 255")
            end
            set dcx_b_index to dcx_b_index + 1
        end
        if dcx_b_needs_copy is no then
            give back data
        end
        set dcx_b_result to []
        set dcx_b_index to 0
        while dcx_b_index < length(data)
            append("dcx_b_result", _dcx_try_u32(data[dcx_b_index]))
            set dcx_b_index to dcx_b_index + 1
        end
        give back dcx_b_result
    end

    to _dcx_algorithm(value)
        if value is nothing then
            give back "ieee"
        end
        if not is_text(value) then
            _dcx_fail("algorithm must be text")
        end
        if length(value) > _dcx_max_algorithm_chars then
            _dcx_fail("algorithm name is too long")
        end
        set dcx_a_name to text.lowercase(text.trim(value))
        if dcx_a_name is "ieee" or dcx_a_name is "crc32" or dcx_a_name is "crc-32" or dcx_a_name is "crc_32" then
            give back "ieee"
        end
        if dcx_a_name is "crc32_ieee" or dcx_a_name is "crc-32-ieee" or dcx_a_name is "crc32-ieee" or dcx_a_name is "crc_32_ieee" or dcx_a_name is "crc32ieee" or dcx_a_name is "crc32/ieee" or dcx_a_name is "crc-32/ieee" then
            give back "ieee"
        end
        if dcx_a_name is "ieee8023" or dcx_a_name is "ieee802.3" or dcx_a_name is "ieee-802.3" or dcx_a_name is "ieee_802_3" or dcx_a_name is "ieee-8023" or dcx_a_name is "ieee_8023" or dcx_a_name is "802.3" or dcx_a_name is "802-3" or dcx_a_name is "8023" then
            give back "ieee"
        end
        if dcx_a_name is "iso-hdlc" or dcx_a_name is "iso_hdlc" or dcx_a_name is "isohdlc" or dcx_a_name is "hdlc" or dcx_a_name is "crc-32/iso-hdlc" or dcx_a_name is "crc32/iso-hdlc" or dcx_a_name is "crc-32-iso-hdlc" or dcx_a_name is "crc32-iso-hdlc" or dcx_a_name is "crc_32_iso_hdlc" or dcx_a_name is "crc32_iso_hdlc" or dcx_a_name is "crc-32/iso_hdlc" then
            give back "ieee"
        end
        if dcx_a_name is "crc32/iso_hdlc" or dcx_a_name is "crc_32/iso_hdlc" or dcx_a_name is "crc32-iso_hdlc" or dcx_a_name is "crc32/hdlc" or dcx_a_name is "crc-32/hdlc" or dcx_a_name is "crc_32/hdlc" then
            give back "ieee"
        end
        if dcx_a_name is "castagnoli" or dcx_a_name is "castagnoli32" or dcx_a_name is "crc32c" or dcx_a_name is "crc-32c" or dcx_a_name is "crc_32c" or dcx_a_name is "crc_32_c" or dcx_a_name is "crc32-c" or dcx_a_name is "crc32_c" then
            give back "castagnoli"
        end
        if dcx_a_name is "crc32_castagnoli" or dcx_a_name is "crc32-castagnoli" or dcx_a_name is "crc_32_castagnoli" or dcx_a_name is "crc32c_castagnoli" or dcx_a_name is "crc32c-castagnoli" or dcx_a_name is "crc-32-castagnoli" or dcx_a_name is "crc-32c-castagnoli" or dcx_a_name is "iscsi" then
            give back "castagnoli"
        end
        if dcx_a_name is "crc-32/iscsi" or dcx_a_name is "crc32/iscsi" or dcx_a_name is "crc-32c/iscsi" or dcx_a_name is "crc32c/iscsi" or dcx_a_name is "crc-32c-iscsi" or dcx_a_name is "crc32c-iscsi" or dcx_a_name is "crc-32-c/iscsi" or dcx_a_name is "crc32-c/iscsi" or dcx_a_name is "crc32c_iscsi" or dcx_a_name is "crc-32c_iscsi" then
            give back "castagnoli"
        end
        if dcx_a_name is "crc_32c/iscsi" or dcx_a_name is "crc32_c/iscsi" or dcx_a_name is "crc-32_c/iscsi" or dcx_a_name is "crc32_c_iscsi" or dcx_a_name is "crc32-c_iscsi" or dcx_a_name is "crc_32c_iscsi" or dcx_a_name is "crc32_c-iscsi" or dcx_a_name is "crc_32c-iscsi" then
            give back "castagnoli"
        end
        _dcx_fail("unknown CRC algorithm")
    end

    to _dcx_xor8(left, right)
        set dcx_x8_left to left
        set dcx_x8_right to right
        set dcx_x8_result to 0
        set dcx_x8_place to 1
        set dcx_x8_step to 0
        while dcx_x8_step < 8
            set dcx_x8_a to dcx_x8_left % 2
            set dcx_x8_b to dcx_x8_right % 2
            if dcx_x8_a is not dcx_x8_b then
                set dcx_x8_result to dcx_x8_result + dcx_x8_place
            end
            set dcx_x8_left to math.floor(dcx_x8_left / 2)
            set dcx_x8_right to math.floor(dcx_x8_right / 2)
            set dcx_x8_place to dcx_x8_place * 2
            set dcx_x8_step to dcx_x8_step + 1
        end
        give back dcx_x8_result
    end

    to _dcx_xor32(left, right)
        set dcx_x32_left to left
        set dcx_x32_right to right
        set dcx_x32_result to 0
        set dcx_x32_place to 1
        set dcx_x32_step to 0
        while dcx_x32_step < 4
            set dcx_x32_result to dcx_x32_result + _dcx_xor8(dcx_x32_left % 256, dcx_x32_right % 256) * dcx_x32_place
            set dcx_x32_left to math.floor(dcx_x32_left / 256)
            set dcx_x32_right to math.floor(dcx_x32_right / 256)
            set dcx_x32_place to dcx_x32_place * 256
            set dcx_x32_step to dcx_x32_step + 1
        end
        give back dcx_x32_result
    end

    to _dcx_hex32(value)
        set dcx_h32_digits to "0123456789abcdef"
        set dcx_h32_hex to ""
        set dcx_h32_divisor to 268435456
        while dcx_h32_divisor >= 1
            set dcx_h32_nibble to math.floor(value / dcx_h32_divisor) % 16
            set dcx_h32_hex to dcx_h32_hex + text.slice(dcx_h32_digits, dcx_h32_nibble, 1)
            set dcx_h32_divisor to dcx_h32_divisor / 16
        end
        give back dcx_h32_hex
    end

    to _dcx_build_table(polynomial)
        set dcx_bt_table to []
        set dcx_bt_entry to 0
        while dcx_bt_entry < 256
            set dcx_bt_value to dcx_bt_entry
            set dcx_bt_bit to 0
            while dcx_bt_bit < 8
                if dcx_bt_value % 2 is 1 then
                    set dcx_bt_value to _dcx_xor32(math.floor(dcx_bt_value / 2), polynomial)
                else
                    set dcx_bt_value to math.floor(dcx_bt_value / 2)
                end
                set dcx_bt_bit to dcx_bt_bit + 1
            end
            set dcx_bt_table to push(dcx_bt_table, dcx_bt_value)
            set dcx_bt_entry to dcx_bt_entry + 1
        end
        give back dcx_bt_table
    end

    to _dcx_table(algorithm)
        if algorithm is "castagnoli" then
            if length(_dcx_castagnoli_cache) is 0 then
                set _dcx_castagnoli_cache to _dcx_build_table(_dcx_poly_castagnoli)
            end
            give back _dcx_castagnoli_cache
        end
        if length(_dcx_ieee_cache) is 0 then
            set _dcx_ieee_cache to _dcx_build_table(_dcx_poly_ieee)
        end
        give back _dcx_ieee_cache
    end

    to _dcx_update_raw(value, data, table)
        set dcx_ur_value to value
        for each dcx_ur_byte in data
            set dcx_ur_index to _dcx_xor8(dcx_ur_value % 256, dcx_ur_byte)
            set dcx_ur_value to _dcx_xor32(math.floor(dcx_ur_value / 256), table[dcx_ur_index])
        end
        give back dcx_ur_value
    end

    to _dcx_checksum_bytes(data, algorithm, initial)
        set dcx_cb_prior to 0
        if initial is not nothing then
            set dcx_cb_prior to _dcx_require_u32(initial, "initial checksum")
        end
        set dcx_cb_table to _dcx_table(algorithm)
        set dcx_cb_internal to _dcx_xor32(dcx_cb_prior, _dcx_u32_mask)
        set dcx_cb_internal to _dcx_update_raw(dcx_cb_internal, data, dcx_cb_table)
        give back _dcx_xor32(dcx_cb_internal, _dcx_u32_mask)
    end

    to _dcx_checksum(data, algorithm, initial)
        set dcx_c_data to _dcx_bytes(data, "data")
        give back _dcx_checksum_bytes(dcx_c_data, algorithm, initial)
    end

    to _dcx_is_hex_text(value)
        if length(value) is 0 then
            give back no
        end
        set dcx_iht_index to 0
        while dcx_iht_index < length(value)
            if text.index_of("0123456789abcdef", text.slice(value, dcx_iht_index, 1)) is nothing then
                give back no
            end
            set dcx_iht_index to dcx_iht_index + 1
        end
        give back yes
    end

    to _dcx_is_decimal_text(value)
        if length(value) is 0 then
            give back no
        end
        set dcx_idt_index to 0
        while dcx_idt_index < length(value)
            if text.index_of("0123456789", text.slice(value, dcx_idt_index, 1)) is nothing then
                give back no
            end
            set dcx_idt_index to dcx_idt_index + 1
        end
        give back yes
    end

    to _dcx_trim_leading_zeros(value)
        set dcx_tlz_index to 0
        set dcx_tlz_length to length(value)
        while dcx_tlz_index < dcx_tlz_length - 1 and text.slice(value, dcx_tlz_index, 1) is "0"
            set dcx_tlz_index to dcx_tlz_index + 1
        end
        if dcx_tlz_index is 0 then
            give back value
        end
        give back text.slice(value, dcx_tlz_index, dcx_tlz_length - dcx_tlz_index)
    end

    to _dcx_hex_to_number(value)
        if length(value) > 8 or not _dcx_is_hex_text(value) then
            give back nothing
        end
        set dcx_hn_value to 0
        set dcx_hn_index to 0
        while dcx_hn_index < length(value)
            set dcx_hn_digit to text.index_of("0123456789abcdef", text.slice(value, dcx_hn_index, 1))
            set dcx_hn_value to dcx_hn_value * 16 + dcx_hn_digit
            set dcx_hn_index to dcx_hn_index + 1
        end
        give back dcx_hn_value
    end

    to _dcx_decimal_to_u32(value)
        if length(value) is 0 or length(value) > _dcx_max_expected_chars then
            give back nothing
        end
        set dcx_dt_text to _dcx_trim_leading_zeros(value)
        if length(dcx_dt_text) > 10 then
            give back nothing
        end
        set dcx_dt_value to 0
        set dcx_dt_index to 0
        while dcx_dt_index < length(dcx_dt_text)
            set dcx_dt_char to text.slice(dcx_dt_text, dcx_dt_index, 1)
            set dcx_dt_digit to text.index_of("0123456789", dcx_dt_char)
            if dcx_dt_digit is nothing then
                give back nothing
            end
            set dcx_dt_value to dcx_dt_value * 10 + dcx_dt_digit
            set dcx_dt_index to dcx_dt_index + 1
        end
        if dcx_dt_value > _dcx_u32_max then
            give back nothing
        end
        give back dcx_dt_value
    end

    to _dcx_add_candidate(values, candidate)
        if candidate is nothing then
            give back values
        end
        give back push(values, candidate)
    end

    to _dcx_parse_expected(value)
        set dcx_pe_values to []
        if is_number(value) or type_of(value) is "decimal" then
            give back _dcx_add_candidate(dcx_pe_values, _dcx_try_u32(value))
        end
        if not is_text(value) then
            give back dcx_pe_values
        end
        if length(value) > _dcx_max_expected_chars then
            give back dcx_pe_values
        end
        set dcx_pe_text to text.lowercase(text.trim(value))
        if length(dcx_pe_text) is 0 or length(dcx_pe_text) > _dcx_max_expected_chars then
            give back dcx_pe_values
        end
        if starts_with(dcx_pe_text, "0x") then
            set dcx_pe_text to text.slice(dcx_pe_text, 2, length(dcx_pe_text) - 2)
            if length(dcx_pe_text) is 0 then
                give back dcx_pe_values
            end
            set dcx_pe_text to _dcx_trim_leading_zeros(dcx_pe_text)
            if length(dcx_pe_text) > 8 then
                give back dcx_pe_values
            end
            give back _dcx_add_candidate(dcx_pe_values, _dcx_hex_to_number(dcx_pe_text))
        end
        if _dcx_is_decimal_text(dcx_pe_text) then
            give back _dcx_add_candidate(dcx_pe_values, _dcx_decimal_to_u32(dcx_pe_text))
        end
        if _dcx_is_hex_text(dcx_pe_text) then
            set dcx_pe_hex_text to _dcx_trim_leading_zeros(dcx_pe_text)
            if length(dcx_pe_hex_text) <= 8 then
                set dcx_pe_values to _dcx_add_candidate(dcx_pe_values, _dcx_hex_to_number(dcx_pe_hex_text))
            end
        end
        give back dcx_pe_values
    end

    to crc32_ieee(data, initial)
        give back _dcx_checksum(data, "ieee", initial)
    end

    to crc32_castagnoli(data, initial)
        give back _dcx_checksum(data, "castagnoli", initial)
    end

    to crc32_init(algorithm)
        set dcx_i_algorithm to _dcx_algorithm(algorithm)
        give back {algorithm: dcx_i_algorithm, value: 0, length: 0}
    end

    to crc32_final(state)
        if state is nothing then
            give back 0
        end
        if is_record(state) then
            if "value" is in keys(state) then
                give back _dcx_require_u32(state.value, "state checksum")
            end
            _dcx_fail("state is missing a checksum value")
        end
        give back _dcx_require_u32(state, "state checksum")
    end

    to crc32_update(first, second, third)
        if is_record(first) then
            if not ("algorithm" is in keys(first)) or not ("value" is in keys(first)) then
                _dcx_fail("state must be a record returned by crc32_init or crc32_update")
            end
            set dcx_u_state_algorithm to _dcx_algorithm(first.algorithm)
            set dcx_u_algorithm to dcx_u_state_algorithm
            if third is not nothing then
                set dcx_u_algorithm to _dcx_algorithm(third)
            end
            set dcx_u_prior to _dcx_require_u32(first.value, "state checksum")
            set dcx_u_length to 0
            if "length" is in keys(first) then
                set dcx_u_length to _dcx_require_length(first.length)
            end
            if dcx_u_algorithm is not dcx_u_state_algorithm then
                if dcx_u_length > 0 or dcx_u_prior is not 0 then
                    _dcx_fail("cannot change algorithm on a non-empty state")
                end
            end
            set dcx_u_incoming to _dcx_bytes(second, "data")
            set dcx_u_new_length to dcx_u_length + length(dcx_u_incoming)
            if dcx_u_new_length > _dcx_max_length then
                _dcx_fail("state length must be at most " + to_text(_dcx_max_length))
            end
            set dcx_u_new to _dcx_checksum_bytes(dcx_u_incoming, dcx_u_algorithm, dcx_u_prior)
            give back {algorithm: dcx_u_algorithm, value: dcx_u_new, length: dcx_u_new_length}
        end
        set dcx_u_data to first
        set dcx_u_prior to 0
        set dcx_u_algorithm_value to nothing
        if is_text(first) or is_list(first) then
            if second is nothing then
                set dcx_u_prior to 0
                if third is not nothing then
                    set dcx_u_algorithm_value to third
                end
            else if is_text(second) then
                set dcx_u_algorithm_value to second
                if third is not nothing then
                    set dcx_u_prior to _dcx_require_u32(third, "initial checksum")
                end
            else
                set dcx_u_prior to _dcx_require_u32(second, "initial checksum")
                if third is not nothing then
                    set dcx_u_algorithm_value to third
                end
            end
        else if is_number(first) or type_of(first) is "decimal" or first is nothing then
            if first is not nothing then
                set dcx_u_prior to _dcx_require_u32(first, "initial checksum")
            end
            set dcx_u_data to second
            if third is not nothing then
                set dcx_u_algorithm_value to third
            end
        else
            _dcx_fail("first argument must be data, a running checksum, or a state record")
        end
        set dcx_u_algorithm to _dcx_algorithm(dcx_u_algorithm_value)
        give back _dcx_checksum(dcx_u_data, dcx_u_algorithm, dcx_u_prior)
    end

    to crc32_hex(data, option, extra)
        set dcx_h_algorithm_value to nothing
        set dcx_h_initial to 0
        set dcx_h_has_initial to no
        set dcx_h_has_algorithm to no
        set dcx_h_upper to no
        if option is not nothing then
            if is_text(option) then
                if length(option) > _dcx_max_algorithm_chars then
                    _dcx_fail("algorithm name is too long")
                end
                set dcx_h_name to text.lowercase(text.trim(option))
                if dcx_h_name is "upper" or dcx_h_name is "uppercase" or dcx_h_name is "upperhex" then
                    set dcx_h_upper to yes
                else
                    set dcx_h_algorithm_value to option
                    set dcx_h_has_algorithm to yes
                end
            else
                set dcx_h_initial to _dcx_require_u32(option, "initial checksum")
                set dcx_h_has_initial to yes
            end
        end
        if extra is not nothing then
            if is_text(extra) then
                if length(extra) > _dcx_max_algorithm_chars then
                    _dcx_fail("algorithm name is too long")
                end
                set dcx_h_name to text.lowercase(text.trim(extra))
                if dcx_h_name is "upper" or dcx_h_name is "uppercase" or dcx_h_name is "upperhex" then
                    set dcx_h_upper to yes
                else
                    if dcx_h_has_algorithm is yes then
                        _dcx_fail("algorithm must be specified at most once")
                    end
                    set dcx_h_algorithm_value to extra
                    set dcx_h_has_algorithm to yes
                end
            else
                if dcx_h_has_initial is yes then
                    _dcx_fail("initial checksum must be specified at most once")
                end
                set dcx_h_initial to _dcx_require_u32(extra, "initial checksum")
                set dcx_h_has_initial to yes
            end
        end
        set dcx_h_algorithm to _dcx_algorithm(dcx_h_algorithm_value)
        set dcx_h_hex to _dcx_hex32(_dcx_checksum(data, dcx_h_algorithm, dcx_h_initial))
        if dcx_h_upper is yes then
            give back uppercase(dcx_h_hex)
        end
        give back dcx_h_hex
    end

    to crc32_verify(first, second, third)
        set dcx_v_data to first
        set dcx_v_expected to second
        set dcx_v_algorithm_value to third
        if (is_number(first) or type_of(first) is "decimal") and (is_text(second) or is_list(second)) then
            set dcx_v_data to second
            set dcx_v_expected to first
        end
        if dcx_v_data is nothing then
            _dcx_fail("data must be text or a list of byte values")
        end
        set dcx_v_algorithm to _dcx_algorithm(dcx_v_algorithm_value)
        set dcx_v_actual to _dcx_checksum(dcx_v_data, dcx_v_algorithm, 0)
        set dcx_v_wanted to _dcx_parse_expected(dcx_v_expected)
        if length(dcx_v_wanted) is 0 then
            give back no
        end
        set dcx_v_index to 0
        while dcx_v_index < length(dcx_v_wanted)
            if dcx_v_actual is dcx_v_wanted[dcx_v_index] then
                give back yes
            end
            set dcx_v_index to dcx_v_index + 1
        end
        give back no
    end
end
