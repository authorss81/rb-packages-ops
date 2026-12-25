module crypto_otp_frame
    set _of_pow2 to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _of_xor4_cache to []
    set _of_base32_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    set _of_hex_alphabet to "0123456789ABCDEF"
    set _of_max_code_characters to 256
    set _of_max_period_digits to 20
    set _of_max_secret_characters to 4096
    set _of_max_label_characters to 1024
    set _of_max_uri_component_characters to 4096
    set _of_max_uri_characters to 16384
    set _of_max_byte_list_length to 4096
    set _of_max_batch_code_length to 10

    to _of_fail(reason)
        assert(no, "crypto_otp_frame: " + reason)
    end

    to _of_is_finite_number(value)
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

    to _of_require_whole(value, label)
        if not is_number(value) then
            _of_fail(label + " must be a number")
        end
        if not _of_is_finite_number(value) then
            _of_fail(label + " must be finite")
        end
        if value is not math.floor(value) then
            _of_fail(label + " must be a whole number")
        end
        give back value
    end

    to _of_require_counter(value, label)
        set of_rc_value to _of_require_whole(value, label)
        if of_rc_value < 0 then
            _of_fail(label + " must not be negative")
        end
        if of_rc_value > 9007199254740991 then
            _of_fail(label + " exceeds the safe integer range supported by Redblue")
        end
        give back of_rc_value
    end

    to _of_parse_decimal_integer(value, label)
        if not is_text(value) then
            _of_fail(label + " must be a decimal integer")
        end
        if length(value) > _of_max_period_digits then
            _of_fail(label + " must not exceed " + to_text(_of_max_period_digits) + " digits")
        end
        if length(value) is 0 then
            _of_fail(label + " must not be empty")
        end
        set of_pdi_index to 0
        while of_pdi_index < length(value)
            if text.index_of("0123456789", text.slice(value, of_pdi_index, 1)) is nothing then
                _of_fail(label + " must contain only decimal digits")
            end
            set of_pdi_index to of_pdi_index + 1
        end
        give back to_number(value)
    end

    to _of_parse_counter_text(value, label)
        set of_pct_value to _of_parse_decimal_integer(trim(value), label)
        give back _of_require_counter(of_pct_value, label)
    end

    to _of_require_timestamp(value, label)
        if not is_number(value) then
            _of_fail(label + " must be a number")
        end
        if not _of_is_finite_number(value) then
            _of_fail(label + " must be finite")
        end
        if value < 0 then
            _of_fail(label + " must not be negative")
        end
        if value > 9007199254740991 then
            _of_fail(label + " exceeds the safe integer range supported by Redblue")
        end
        give back value
    end

    to _of_require_digits(value)
        set of_rd_digits to _of_require_whole(value, "digits")
        if of_rd_digits < 1 or of_rd_digits > 10 then
            _of_fail("digits must be between 1 and 10")
        end
        give back of_rd_digits
    end

    to _of_require_period(value)
        set of_rp_period to _of_require_whole(value, "period")
        if of_rp_period < 1 then
            _of_fail("period must be at least 1 second")
        end
        if of_rp_period > 604800 then
            _of_fail("period must not exceed 604800 seconds")
        end
        give back of_rp_period
    end

    to _of_require_window(value)
        set of_rw_window to _of_require_whole(value, "window")
        if of_rw_window < 0 then
            _of_fail("window must not be negative")
        end
        if of_rw_window > 100 then
            _of_fail("window must not exceed 100 steps")
        end
        give back of_rw_window
    end

    to _of_is_ignorable(character)
        if character is " " or character is "-" then
            give back yes
        end
        if character is "\t" or character is "\n" or character is "\r" then
            give back yes
        end
        give back no
    end

    to _of_is_byte(value)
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

    to _of_to_bytes(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _of_fail("data must be text or a list of byte values")
        end
        if length(value) > _of_max_byte_list_length then
            _of_fail("byte list must not exceed " + to_text(_of_max_byte_list_length) + " elements")
        end
        set of_tb_bytes to []
        set of_tb_index to 0
        while of_tb_index < length(value)
            set of_tb_item to value[of_tb_index]
            if not _of_is_byte(of_tb_item) then
                _of_fail("byte at index " + to_text(of_tb_index) + " must be a whole number between 0 and 255")
            end
            set of_tb_bytes to push(of_tb_bytes, of_tb_item)
            set of_tb_index to of_tb_index + 1
        end
        give back of_tb_bytes
    end

    to _of_xor4(left, right)
        set of_x4_left to left
        set of_x4_right to right
        set of_x4_result to 0
        set of_x4_place to 1
        set of_x4_step to 0
        while of_x4_step < 4
            if of_x4_left % 2 is not of_x4_right % 2 then
                set of_x4_result to of_x4_result + of_x4_place
            end
            set of_x4_left to math.floor(of_x4_left / 2)
            set of_x4_right to math.floor(of_x4_right / 2)
            set of_x4_place to of_x4_place * 2
            set of_x4_step to of_x4_step + 1
        end
        give back of_x4_result
    end

    to _of_xor4_table()
        if length(_of_xor4_cache) is 0 then
            set of_xt_table to []
            set of_xt_left to 0
            while of_xt_left < 16
                set of_xt_right to 0
                while of_xt_right < 16
                    set of_xt_table to push(of_xt_table, _of_xor4(of_xt_left, of_xt_right))
                    set of_xt_right to of_xt_right + 1
                end
                set of_xt_left to of_xt_left + 1
            end
            set _of_xor4_cache to of_xt_table
        end
        give back _of_xor4_cache
    end

    to _of_xor8(left, right)
        set of_x8_table to _of_xor4_table()
        set of_x8_high to of_x8_table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set of_x8_low to of_x8_table[left % 16 * 16 + right % 16]
        give back of_x8_high * 16 + of_x8_low
    end

    to _of_xor32(left, right)
        set of_x32_left to left
        set of_x32_right to right
        set of_x32_result to 0
        set of_x32_place to 1
        set of_x32_step to 0
        while of_x32_step < 4
            set of_x32_result to of_x32_result + _of_xor8(of_x32_left % 256, of_x32_right % 256) * of_x32_place
            set of_x32_left to math.floor(of_x32_left / 256)
            set of_x32_right to math.floor(of_x32_right / 256)
            set of_x32_place to of_x32_place * 256
            set of_x32_step to of_x32_step + 1
        end
        give back of_x32_result
    end

    to _of_and32(left, right)
        give back math.floor((left + right - _of_xor32(left, right)) / 2)
    end

    to _of_or32(left, right)
        give back (left + right - _of_and32(left, right)) % 4294967296
    end

    to _of_not32(value)
        give back 4294967295 - value % 4294967296
    end

    to _of_add32(left, right)
        give back (left + right) % 4294967296
    end

    to _of_rol32(value, count)
        set of_rl_value to value % 4294967296
        if count is 0 then
            give back of_rl_value
        end
        set of_rl_high to (of_rl_value * _of_pow2[count]) % 4294967296
        set of_rl_low to math.floor(of_rl_value / _of_pow2[32 - count])
        give back of_rl_high + of_rl_low
    end

    to _of_read32(data, offset)
        give back data[offset] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3]
    end

    to _of_bytes32(value)
        set of_b32_bytes to []
        set of_b32_bytes to push(of_b32_bytes, math.floor(value / 16777216) % 256)
        set of_b32_bytes to push(of_b32_bytes, math.floor(value / 65536) % 256)
        set of_b32_bytes to push(of_b32_bytes, math.floor(value / 256) % 256)
        set of_b32_bytes to push(of_b32_bytes, value % 256)
        give back of_b32_bytes
    end

    to _of_sha1_f(index, b, c, d)
        if index < 20 then
            give back _of_or32(_of_and32(b, c), _of_and32(_of_not32(b), d))
        end
        if index < 40 then
            give back _of_xor32(_of_xor32(b, c), d)
        end
        if index < 60 then
            give back _of_or32(_of_or32(_of_and32(b, c), _of_and32(b, d)), _of_and32(c, d))
        end
        give back _of_xor32(_of_xor32(b, c), d)
    end

    to _of_sha1_k(index)
        if index < 20 then
            give back 1518500249
        end
        if index < 40 then
            give back 1859775393
        end
        if index < 60 then
            give back 2400959708
        end
        give back 3395469782
    end

    to _of_sha1_block(state, block)
        set of_sb_w to []
        set of_sb_index to 0
        while of_sb_index < 16
            set of_sb_w to push(of_sb_w, _of_read32(block, of_sb_index * 4))
            set of_sb_index to of_sb_index + 1
        end
        while of_sb_index < 80
            set of_sb_word to _of_xor32(_of_xor32(of_sb_w[of_sb_index - 3], of_sb_w[of_sb_index - 8]), _of_xor32(of_sb_w[of_sb_index - 14], of_sb_w[of_sb_index - 16]))
            set of_sb_w to push(of_sb_w, _of_rol32(of_sb_word, 1))
            set of_sb_index to of_sb_index + 1
        end
        set of_sb_a to state[0]
        set of_sb_b to state[1]
        set of_sb_c to state[2]
        set of_sb_d to state[3]
        set of_sb_e to state[4]
        set of_sb_round to 0
        while of_sb_round < 80
            set of_sb_temp to _of_add32(_of_add32(_of_add32(_of_add32(_of_rol32(of_sb_a, 5), _of_sha1_f(of_sb_round, of_sb_b, of_sb_c, of_sb_d)), of_sb_e), _of_sha1_k(of_sb_round)), of_sb_w[of_sb_round])
            set of_sb_e to of_sb_d
            set of_sb_d to of_sb_c
            set of_sb_c to _of_rol32(of_sb_b, 30)
            set of_sb_b to of_sb_a
            set of_sb_a to of_sb_temp
            set of_sb_round to of_sb_round + 1
        end
        set of_sb_hash to []
        set of_sb_hash to push(of_sb_hash, _of_add32(state[0], of_sb_a))
        set of_sb_hash to push(of_sb_hash, _of_add32(state[1], of_sb_b))
        set of_sb_hash to push(of_sb_hash, _of_add32(state[2], of_sb_c))
        set of_sb_hash to push(of_sb_hash, _of_add32(state[3], of_sb_d))
        set of_sb_hash to push(of_sb_hash, _of_add32(state[4], of_sb_e))
        give back of_sb_hash
    end

    to _of_sha1(data)
        set of_sha_msg to _of_to_bytes(data)
        set of_sha_bits to length(of_sha_msg) * 8
        set of_sha_high to math.floor(of_sha_bits / 4294967296)
        set of_sha_low to of_sha_bits % 4294967296
        set of_sha_padded to of_sha_msg
        set of_sha_padded to push(of_sha_padded, 128)
        while length(of_sha_padded) % 64 is not 56
            set of_sha_padded to push(of_sha_padded, 0)
        end
        set of_sha_length to chain(_of_bytes32(of_sha_high), _of_bytes32(of_sha_low))
        set of_sha_index to 0
        while of_sha_index < length(of_sha_length)
            set of_sha_padded to push(of_sha_padded, of_sha_length[of_sha_index])
            set of_sha_index to of_sha_index + 1
        end
        set of_sha_state to [1732584193, 4023233417, 2562383102, 271733878, 3285377520]
        set of_sha_offset to 0
        while of_sha_offset < length(of_sha_padded)
            set of_sha_block to []
            set of_sha_index to 0
            while of_sha_index < 64
                set of_sha_block to push(of_sha_block, of_sha_padded[of_sha_offset + of_sha_index])
                set of_sha_index to of_sha_index + 1
            end
            set of_sha_state to _of_sha1_block(of_sha_state, of_sha_block)
            set of_sha_offset to of_sha_offset + 64
        end
        set of_sha_digest to []
        set of_sha_index to 0
        while of_sha_index < 5
            set of_sha_digest to chain(of_sha_digest, _of_bytes32(of_sha_state[of_sha_index]))
            set of_sha_index to of_sha_index + 1
        end
        give back of_sha_digest
    end

    to _of_normalize_algorithm(value)
        set of_na_algorithm to "SHA1"
        if value is not nothing then
            if not is_text(value) then
                _of_fail("algorithm must be text")
            end
            set of_na_algorithm to uppercase(trim(value))
        end
        if of_na_algorithm is "SHA-1" then
            set of_na_algorithm to "SHA1"
        end
        if of_na_algorithm is "SHA-256" then
            set of_na_algorithm to "SHA256"
        end
        if of_na_algorithm is "SHA-512" then
            set of_na_algorithm to "SHA512"
        end
        if of_na_algorithm is not "SHA1" and of_na_algorithm is not "SHA256" and of_na_algorithm is not "SHA512" then
            _of_fail("unsupported OTP algorithm '" + of_na_algorithm + "'")
        end
        give back of_na_algorithm
    end

    to _of_digest_bytes(data, algorithm)
        set of_db_bytes to _of_to_bytes(data)
        if algorithm is "SHA1" then
            give back _of_sha1(of_db_bytes)
        end
        if algorithm is "SHA256" then
            give back hex.decode(hash.sha256(of_db_bytes))
        end
        give back hex.decode(hash.sha512(of_db_bytes))
    end

    to _of_hmac_bytes(key, message, algorithm)
        set of_hb_algorithm to _of_normalize_algorithm(algorithm)
        set of_hb_key to _of_to_bytes(key)
        set of_hb_block_size to 64
        if of_hb_algorithm is "SHA512" then
            set of_hb_block_size to 128
        end
        if length(of_hb_key) > of_hb_block_size then
            set of_hb_key to _of_digest_bytes(of_hb_key, of_hb_algorithm)
        end
        while length(of_hb_key) < of_hb_block_size
            set of_hb_key to push(of_hb_key, 0)
        end
        set of_hb_inner_pad to []
        set of_hb_outer_pad to []
        set of_hb_index to 0
        while of_hb_index < of_hb_block_size
            set of_hb_inner_pad to push(of_hb_inner_pad, _of_xor8(of_hb_key[of_hb_index], 54))
            set of_hb_outer_pad to push(of_hb_outer_pad, _of_xor8(of_hb_key[of_hb_index], 92))
            set of_hb_index to of_hb_index + 1
        end
        set of_hb_inner to _of_digest_bytes(chain(of_hb_inner_pad, _of_to_bytes(message)), of_hb_algorithm)
        give back _of_digest_bytes(chain(of_hb_outer_pad, of_hb_inner), of_hb_algorithm)
    end

    to _of_base32_value(character)
        set of_bv_index to text.index_of(_of_base32_alphabet, character)
        if of_bv_index is nothing then
            give back nothing
        end
        give back of_bv_index
    end

    to _of_base32_normalize_character(character)
        set of_bnc_bytes to bytes.from_text(character)
        if length(of_bnc_bytes) is not 1 then
            give back nothing
        end
        set of_bnc_value to of_bnc_bytes[0]
        if of_bnc_value >= 97 and of_bnc_value <= 122 then
            give back text.slice("ABCDEFGHIJKLMNOPQRSTUVWXYZ", of_bnc_value - 97, 1)
        end
        if (of_bnc_value >= 65 and of_bnc_value <= 90) or (of_bnc_value >= 50 and of_bnc_value <= 55) or of_bnc_value is 61 then
            give back text.slice(character, 0, 1)
        end
        give back nothing
    end

    to _of_is_base32_text(value)
        if not is_text(value) then
            give back no
        end
        set of_ibt_seen to no
        set of_ibt_index to 0
        while of_ibt_index < length(value)
            set of_ibt_char to text.slice(value, of_ibt_index, 1)
            if _of_is_ignorable(of_ibt_char) or of_ibt_char is "=" then
                set of_ibt_index to of_ibt_index + 1
                skip
            end
            set of_ibt_char to _of_base32_normalize_character(of_ibt_char)
            if of_ibt_char is nothing then
                give back no
            end
            if text.index_of(_of_base32_alphabet, of_ibt_char) is nothing then
                give back no
            end
            set of_ibt_seen to yes
            set of_ibt_index to of_ibt_index + 1
        end
        give back of_ibt_seen
    end

    to _of_base32_compact(value)
        set of_bc_parts to []
        set of_bc_index to 0
        while of_bc_index < length(value)
            set of_bc_char to text.slice(value, of_bc_index, 1)
            if not _of_is_ignorable(of_bc_char) then
                set of_bc_char to _of_base32_normalize_character(of_bc_char)
                if of_bc_char is nothing then
                    _of_fail("secret is not valid base32")
                end
                set of_bc_parts to push(of_bc_parts, of_bc_char)
            end
            set of_bc_index to of_bc_index + 1
        end
        give back join(of_bc_parts, "")
    end

    to _of_base32_validate(value)
        if not is_text(value) then
            _of_fail("base32 secret must be text")
        end
        if length(value) > _of_max_secret_characters then
            _of_fail("secret must not exceed " + to_text(_of_max_secret_characters) + " characters")
        end
        if not _of_is_base32_text(value) then
            _of_fail("secret is not valid base32")
        end
        set of_bval_compact to _of_base32_compact(value)
        set of_bval_parts to []
        set of_bval_padding to no
        set of_bval_pad_count to 0
        set of_bval_index to 0
        while of_bval_index < length(of_bval_compact)
            set of_bval_char to text.slice(of_bval_compact, of_bval_index, 1)
            if of_bval_char is "=" then
                set of_bval_padding to yes
                set of_bval_pad_count to of_bval_pad_count + 1
            else
                if of_bval_padding then
                    _of_fail("base32 padding must appear only at the end")
                end
                if text.index_of(_of_base32_alphabet, of_bval_char) is nothing then
                    _of_fail("secret is not valid base32")
                end
                set of_bval_parts to push(of_bval_parts, of_bval_char)
            end
            set of_bval_index to of_bval_index + 1
        end
        set of_bval_data to join(of_bval_parts, "")
        set of_bval_length to length(of_bval_data)
        if of_bval_length is 0 then
            _of_fail("base32 secret must not be empty")
        end
        set of_bval_remainder to of_bval_length % 8
        if of_bval_remainder is not 0 and of_bval_remainder is not 2 and of_bval_remainder is not 4 and of_bval_remainder is not 5 and of_bval_remainder is not 7 then
            _of_fail("base32 secret has an invalid length")
        end
        set of_bval_required to 0
        if of_bval_remainder is not 0 then
            set of_bval_required to 8 - of_bval_remainder
        end
        if of_bval_pad_count is not 0 then
            if of_bval_pad_count is not of_bval_required then
                _of_fail("base32 secret has invalid padding")
            end
            if (of_bval_length + of_bval_pad_count) % 8 is not 0 then
                _of_fail("base32 secret has invalid padding")
            end
        end
        set of_bval_remainder_bits to (of_bval_length * 5) % 8
        if of_bval_remainder_bits is not 0 then
            set of_bval_last_value to _of_base32_value(text.slice(of_bval_data, of_bval_length - 1, 1))
            if of_bval_last_value % _of_pow2[of_bval_remainder_bits] is not 0 then
                _of_fail("secret has non-zero trailing base32 bits")
            end
        end
        give back of_bval_data
    end

    to _of_base32_decode(value)
        set of_bd_clean to _of_base32_validate(value)
        set of_bd_bytes to []
        set of_bd_buffer to 0
        set of_bd_bits to 0
        set of_bd_index to 0
        while of_bd_index < length(of_bd_clean)
            set of_bd_value to _of_base32_value(text.slice(of_bd_clean, of_bd_index, 1))
            set of_bd_buffer to of_bd_buffer * 32 + of_bd_value
            set of_bd_bits to of_bd_bits + 5
            while of_bd_bits >= 8
                set of_bd_bits to of_bd_bits - 8
                set of_bd_divisor to _of_pow2[of_bd_bits]
                set of_bd_bytes to push(of_bd_bytes, math.floor(of_bd_buffer / of_bd_divisor) % 256)
                set of_bd_buffer to of_bd_buffer % of_bd_divisor
            end
            set of_bd_index to of_bd_index + 1
        end
        if of_bd_bits > 0 and of_bd_buffer is not 0 then
            _of_fail("secret has non-zero trailing base32 bits")
        end
        give back of_bd_bytes
    end

    to _of_base32_encode(value)
        set of_be_bytes to _of_to_bytes(value)
        set of_be_buffer to 0
        set of_be_bits to 0
        set of_be_parts to []
        set of_be_index to 0
        while of_be_index < length(of_be_bytes)
            set of_be_buffer to of_be_buffer * 256 + of_be_bytes[of_be_index]
            set of_be_bits to of_be_bits + 8
            while of_be_bits >= 5
                set of_be_bits to of_be_bits - 5
                set of_be_divisor to _of_pow2[of_be_bits]
                set of_be_value to math.floor(of_be_buffer / of_be_divisor) % 32
                set of_be_parts to push(of_be_parts, text.slice(_of_base32_alphabet, of_be_value, 1))
                set of_be_buffer to of_be_buffer % of_be_divisor
            end
            set of_be_index to of_be_index + 1
        end
        if of_be_bits > 0 then
            set of_be_value to (of_be_buffer * _of_pow2[5 - of_be_bits]) % 32
            set of_be_parts to push(of_be_parts, text.slice(_of_base32_alphabet, of_be_value, 1))
        end
        give back join(of_be_parts, "")
    end

    to _of_is_hex_digit(character)
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to _of_hex_decode_secret(value)
        if length(value) is 0 then
            _of_fail("hex secret must not be empty")
        end
        if length(value) % 2 is not 0 then
            _of_fail("hex secret must contain an even number of digits")
        end
        set of_hds_index to 0
        while of_hds_index < length(value)
            if not _of_is_hex_digit(text.slice(value, of_hds_index, 1)) then
                _of_fail("hex secret must contain only hexadecimal digits")
            end
            set of_hds_index to of_hds_index + 1
        end
        give back hex.decode(value)
    end

    to _of_secret_bytes(value)
        if is_list(value) then
            if length(value) > _of_max_secret_characters then
                _of_fail("secret must not exceed " + to_text(_of_max_secret_characters) + " bytes")
            end
            give back _of_to_bytes(value)
        end
        if not is_text(value) then
            _of_fail("secret must be base32 text or a list of byte values")
        end
        set of_sb_text to trim(value)
        if length(of_sb_text) is 0 then
            _of_fail("secret must not be empty")
        end
        if length(of_sb_text) > _of_max_secret_characters then
            _of_fail("secret must not exceed " + to_text(_of_max_secret_characters) + " characters")
        end
        if starts_with(lowercase(of_sb_text), "hex:") then
            give back _of_hex_decode_secret(text.slice(of_sb_text, 4, length(of_sb_text) - 4))
        end
        if _of_is_base32_text(of_sb_text) then
            give back _of_base32_decode(of_sb_text)
        end
        give back bytes.from_text(of_sb_text)
    end

    to _of_power10(exponent)
        set of_p10_value to 1
        set of_p10_index to 0
        while of_p10_index < exponent
            set of_p10_value to of_p10_value * 10
            set of_p10_index to of_p10_index + 1
        end
        give back of_p10_value
    end

    to _of_digit_character(value)
        give back text.slice("0123456789", value, 1)
    end

    to _of_unsigned_digits(value)
        set of_ud_value to _of_require_counter(value, "code")
        if of_ud_value is 0 then
            give back "0"
        end
        set of_ud_remaining to of_ud_value
        set of_ud_text to ""
        while of_ud_remaining > 0
            set of_ud_digit to of_ud_remaining % 10
            set of_ud_text to _of_digit_character(of_ud_digit) + of_ud_text
            set of_ud_remaining to math.floor(of_ud_remaining / 10)
        end
        give back of_ud_text
    end

    to _of_zero_pad(value, digits)
        set of_zp_text to value
        while length(of_zp_text) < digits
            set of_zp_text to "0" + of_zp_text
        end
        give back of_zp_text
    end

    to _of_dynamic_truncate(digest, digits)
        set of_dt_digest to _of_to_bytes(digest)
        if length(of_dt_digest) < 4 then
            _of_fail("digest must contain at least four bytes")
        end
        set of_dt_offset to of_dt_digest[length(of_dt_digest) - 1] % 16
        if of_dt_offset + 4 > length(of_dt_digest) then
            _of_fail("digest is too short for its dynamic truncation offset")
        end
        set of_dt_binary to (of_dt_digest[of_dt_offset] % 128) * 16777216 + of_dt_digest[of_dt_offset + 1] * 65536 + of_dt_digest[of_dt_offset + 2] * 256 + of_dt_digest[of_dt_offset + 3]
        give back of_dt_binary % _of_power10(digits)
    end

    to _of_counter_bytes(counter)
        set of_cb_counter to _of_require_counter(counter, "counter")
        set of_cb_high to math.floor(of_cb_counter / 4294967296)
        set of_cb_low to of_cb_counter % 4294967296
        give back chain(_of_bytes32(of_cb_high), _of_bytes32(of_cb_low))
    end

    to _of_constant_time_equal(first, second)
        set of_ct_left to bytes.from_text(first)
        set of_ct_right to bytes.from_text(second)
        set of_ct_difference to (length(of_ct_left) - length(of_ct_right)) * (length(of_ct_left) - length(of_ct_right))
        set of_ct_longest to length(of_ct_left)
        if length(of_ct_right) > of_ct_longest then
            set of_ct_longest to length(of_ct_right)
        end
        set of_ct_index to 0
        while of_ct_index < of_ct_longest
            set of_ct_a to 0
            set of_ct_b to 0
            if of_ct_index < length(of_ct_left) then
                set of_ct_a to of_ct_left[of_ct_index]
            end
            if of_ct_index < length(of_ct_right) then
                set of_ct_b to of_ct_right[of_ct_index]
            end
            set of_ct_delta to of_ct_a - of_ct_b
            set of_ct_difference to of_ct_difference + of_ct_delta * of_ct_delta
            set of_ct_index to of_ct_index + 1
        end
        if of_ct_difference is 0 then
            give back yes
        end
        give back no
    end

    to _of_normalize_numeric_text(value)
        if length(value) > _of_max_code_characters then
            _of_fail("code must not exceed " + to_text(_of_max_code_characters) + " characters")
        end
        set of_nnt_parts to []
        set of_nnt_index to 0
        while of_nnt_index < length(value)
            set of_nnt_char to text.slice(value, of_nnt_index, 1)
            if not _of_is_ignorable(of_nnt_char) then
                set of_nnt_parts to push(of_nnt_parts, of_nnt_char)
            end
            set of_nnt_index to of_nnt_index + 1
        end
        set of_nnt_text to join(of_nnt_parts, "")
        if length(of_nnt_text) is 0 then
            _of_fail("code must not be empty")
        end
        set of_nnt_index to 0
        while of_nnt_index < length(of_nnt_text)
            set of_nnt_char to text.slice(of_nnt_text, of_nnt_index, 1)
            if text.index_of("0123456789", of_nnt_char) is nothing then
                _of_fail("code must contain only decimal digits")
            end
            set of_nnt_index to of_nnt_index + 1
        end
        give back of_nnt_text
    end

    to _of_is_byte_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        if length(value) > _of_max_byte_list_length then
            give back no
        end
        set of_ibl_index to 0
        while of_ibl_index < length(value)
            if not _of_is_byte(value[of_ibl_index]) then
                give back no
            end
            set of_ibl_index to of_ibl_index + 1
        end
        give back yes
    end

    to _of_is_digits_text(value)
        if not is_text(value) then
            give back no
        end
        set of_idt_text to trim(value)
        if length(of_idt_text) is 0 then
            give back no
        end
        set of_idt_index to 0
        while of_idt_index < length(of_idt_text)
            if text.index_of("0123456789", text.slice(of_idt_text, of_idt_index, 1)) is nothing then
                give back no
            end
            set of_idt_index to of_idt_index + 1
        end
        give back yes
    end

    to format_code(code, digits)
        set of_fc_digits to 6
        if is_record(digits) then
            if "digits" is in keys(digits) then
                set of_fc_digits to _of_require_digits(digits.digits)
            else if "length" is in keys(digits) then
                set of_fc_digits to _of_require_digits(digits.length)
            end
        else if digits is not nothing then
            set of_fc_digits to _of_require_digits(digits)
        end
        if is_text(code) then
            set of_fc_text to _of_normalize_numeric_text(code)
            give back _of_zero_pad(of_fc_text, of_fc_digits)
        end
        if is_number(code) then
            set of_fc_value to _of_require_whole(code, "code")
            if of_fc_value < 0 then
                _of_fail("code must not be negative")
            end
            if of_fc_value >= 9007199254740991 then
                _of_fail("code exceeds the safe integer range supported by Redblue")
            end
            give back _of_zero_pad(_of_unsigned_digits(of_fc_value), of_fc_digits)
        end
        if is_list(code) then
            set of_fc_value to _of_dynamic_truncate(code, of_fc_digits)
            give back _of_zero_pad(_of_unsigned_digits(of_fc_value), of_fc_digits)
        end
        _of_fail("code must be a number, a digit string, or a digest byte list")
    end

    to counter_steps(timestamp, period, t0)
        set of_cs_timestamp to timestamp
        set of_cs_period to period
        set of_cs_t0 to t0
        if is_record(period) then
            set of_cs_options to period
            set of_cs_period to 30
            if "period" is in keys(of_cs_options) then
                set of_cs_period to of_cs_options.period
            end
            if "t0" is in keys(of_cs_options) then
                set of_cs_t0 to of_cs_options.t0
            else if "start" is in keys(of_cs_options) then
                set of_cs_t0 to of_cs_options.start
            end
        end
        if is_record(timestamp) then
            set of_cs_record to timestamp
            if "timestamp" is in keys(of_cs_record) then
                set of_cs_timestamp to of_cs_record.timestamp
            else if "time" is in keys(of_cs_record) then
                set of_cs_timestamp to of_cs_record.time
            else if "unix" is in keys(of_cs_record) then
                set of_cs_timestamp to of_cs_record.unix
            else
                _of_fail("counter_steps record must contain timestamp, time, or unix")
            end
            if of_cs_period is nothing and "period" is in keys(of_cs_record) then
                set of_cs_period to of_cs_record.period
            end
            if of_cs_t0 is nothing and "t0" is in keys(of_cs_record) then
                set of_cs_t0 to of_cs_record.t0
            else if of_cs_t0 is nothing and "start" is in keys(of_cs_record) then
                set of_cs_t0 to of_cs_record.start
            end
        end
        if of_cs_period is nothing then
            set of_cs_period to 30
        end
        if of_cs_t0 is nothing then
            set of_cs_t0 to 0
        end
        if is_text(of_cs_timestamp) then
            set of_cs_timestamp to _of_parse_decimal_integer(trim(of_cs_timestamp), "timestamp")
        end
        set of_cs_timestamp to _of_require_timestamp(of_cs_timestamp, "timestamp")
        set of_cs_period to _of_require_period(of_cs_period)
        set of_cs_t0 to _of_require_counter(of_cs_t0, "t0")
        if of_cs_timestamp < of_cs_t0 then
            _of_fail("timestamp must not be earlier than t0")
        end
        give back _of_require_counter(math.floor((of_cs_timestamp - of_cs_t0) / of_cs_period), "counter")
    end

    to hotp(secret, counter, digits, algorithm)
        set of_h_digits to 6
        set of_h_algorithm to "SHA1"
        if is_record(digits) then
            set of_h_options to digits
            if "digits" is in keys(of_h_options) then
                set of_h_digits to _of_require_digits(of_h_options.digits)
            end
            if "algorithm" is in keys(of_h_options) then
                set of_h_algorithm to _of_normalize_algorithm(of_h_options.algorithm)
            else if "algo" is in keys(of_h_options) then
                set of_h_algorithm to _of_normalize_algorithm(of_h_options.algo)
            else if algorithm is not nothing then
                set of_h_algorithm to _of_normalize_algorithm(algorithm)
            end
        else
            if digits is not nothing then
                set of_h_digits to _of_require_digits(digits)
            end
            if algorithm is not nothing then
                set of_h_algorithm to _of_normalize_algorithm(algorithm)
            end
        end
        set of_h_secret to _of_secret_bytes(secret)
        if length(of_h_secret) is 0 then
            _of_fail("secret must not decode to an empty key")
        end
        set of_h_digest to _of_hmac_bytes(of_h_secret, _of_counter_bytes(counter), of_h_algorithm)
        give back _of_zero_pad(_of_unsigned_digits(_of_dynamic_truncate(of_h_digest, of_h_digits)), of_h_digits)
    end

    to hotp_code(secret, counter, digits, algorithm)
        give back hotp(secret, counter, digits, algorithm)
    end

    to totp(secret, timestamp, period, digits, t0, algorithm)
        set of_t_period to period
        set of_t_digits to digits
        set of_t_t0 to t0
        set of_t_algorithm to algorithm
        set of_t_timestamp to timestamp
        if is_record(timestamp) then
            set of_t_options to timestamp
            set of_t_timestamp to nothing
            if "timestamp" is in keys(of_t_options) then
                set of_t_timestamp to of_t_options.timestamp
            else if "time" is in keys(of_t_options) then
                set of_t_timestamp to of_t_options.time
            else if "unix" is in keys(of_t_options) then
                set of_t_timestamp to of_t_options.unix
            end
            if "period" is in keys(of_t_options) then
                set of_t_period to of_t_options.period
            end
            if "digits" is in keys(of_t_options) then
                set of_t_digits to of_t_options.digits
            end
            if "t0" is in keys(of_t_options) then
                set of_t_t0 to of_t_options.t0
            end
            if "algorithm" is in keys(of_t_options) then
                set of_t_algorithm to of_t_options.algorithm
            else if "algo" is in keys(of_t_options) then
                set of_t_algorithm to of_t_options.algo
            end
        end
        if is_record(period) then
            set of_t_options to period
            set of_t_period to nothing
            if "period" is in keys(of_t_options) then
                set of_t_period to of_t_options.period
            end
            if "digits" is in keys(of_t_options) then
                set of_t_digits to of_t_options.digits
            end
            if "t0" is in keys(of_t_options) then
                set of_t_t0 to of_t_options.t0
            end
            if "algorithm" is in keys(of_t_options) then
                set of_t_algorithm to of_t_options.algorithm
            else if "algo" is in keys(of_t_options) then
                set of_t_algorithm to of_t_options.algo
            end
            if "timestamp" is in keys(of_t_options) then
                set of_t_timestamp to of_t_options.timestamp
            else if "time" is in keys(of_t_options) then
                set of_t_timestamp to of_t_options.time
            end
        end
        if of_t_timestamp is nothing then
            _of_fail("timestamp is required for TOTP")
        end
        set of_t_counter to counter_steps(of_t_timestamp, of_t_period, of_t_t0)
        give back hotp(secret, of_t_counter, of_t_digits, of_t_algorithm)
    end

    to totp_code(secret, timestamp, period, digits, t0, algorithm)
        give back totp(secret, timestamp, period, digits, t0, algorithm)
    end

    to _of_verification_code(code, digits)
        set of_vc_text to nothing
        if is_text(code) then
            if length(code) > _of_max_code_characters then
                _of_fail("code must not exceed " + to_text(_of_max_code_characters) + " characters")
            end
            set of_vc_source to trim(code)
            set of_vc_parts to []
            set of_vc_index to 0
            while of_vc_index < length(of_vc_source)
                set of_vc_char to text.slice(of_vc_source, of_vc_index, 1)
                if not _of_is_ignorable(of_vc_char) then
                    if text.index_of("0123456789", of_vc_char) is nothing then
                        _of_fail("code must contain only decimal digits")
                    end
                    set of_vc_parts to push(of_vc_parts, of_vc_char)
                end
                set of_vc_index to of_vc_index + 1
            end
            set of_vc_text to join(of_vc_parts, "")
            if length(of_vc_text) is 0 then
                give back nothing
            end
        else if is_number(code) then
            set of_vc_value to _of_require_whole(code, "code")
            if of_vc_value < 0 then
                _of_fail("code must not be negative")
            end
            if of_vc_value >= 9007199254740991 then
                _of_fail("code exceeds the safe integer range supported by Redblue")
            end
            set of_vc_text to _of_unsigned_digits(of_vc_value)
        else
            _of_fail("code must be a number or a digit string")
        end
        if length(of_vc_text) is not digits then
            give back nothing
        end
        give back of_vc_text
    end

    to _of_verify_window_codes(code, expected, digits)
        set of_vwc_code to _of_verification_code(code, digits)
        if of_vwc_code is nothing then
            give back no
        end
        set of_vwc_index to 0
        while of_vwc_index < length(expected)
            set of_vwc_entry to expected[of_vwc_index]
            if not (is_text(of_vwc_entry) or is_number(of_vwc_entry)) then
                _of_fail("batch codes must contain only numbers or digit strings")
            end
            set of_vwc_expected to _of_verification_code(of_vwc_entry, digits)
            if of_vwc_expected is not nothing then
                if _of_constant_time_equal(of_vwc_code, of_vwc_expected) then
                    give back yes
                end
            end
            set of_vwc_index to of_vwc_index + 1
        end
        give back no
    end

    to _of_verify_window_offset(secret, code, counter, window, digits, algorithm)
        set of_vwo_digits to _of_require_digits(digits)
        set of_vwo_algorithm to _of_normalize_algorithm(algorithm)
        set of_vwo_window to _of_require_window(window)
        set of_vwo_counter to _of_require_counter(counter, "counter")
        set of_vwo_code to _of_verification_code(code, of_vwo_digits)
        if of_vwo_code is nothing then
            give back nothing
        end
        set of_vwo_offset to -of_vwo_window
        while of_vwo_offset <= of_vwo_window
            set of_vwo_candidate to of_vwo_counter + of_vwo_offset
            if of_vwo_candidate >= 0 and of_vwo_candidate <= 9007199254740991 then
                set of_vwo_expected to hotp(secret, of_vwo_candidate, of_vwo_digits, of_vwo_algorithm)
                if _of_constant_time_equal(of_vwo_code, of_vwo_expected) then
                    give back of_vwo_offset
                end
            end
            set of_vwo_offset to of_vwo_offset + 1
        end
        give back nothing
    end

    to _of_resolve_counter(counter, period, t0)
        set of_rc_counter to counter
        set of_rc_period to period
        set of_rc_t0 to t0
        if is_record(counter) then
            if "counter" is in keys(counter) then
                set of_rc_counter to counter.counter
            else if "step" is in keys(counter) then
                set of_rc_counter to counter.step
            else
                if "period" is in keys(counter) then
                    set of_rc_period to _of_require_period(counter.period)
                end
                if "t0" is in keys(counter) then
                    set of_rc_t0 to _of_require_counter(counter.t0, "t0")
                else if "start" is in keys(counter) then
                    set of_rc_t0 to _of_require_counter(counter.start, "t0")
                end
                set of_rc_counter to counter_steps(counter, of_rc_period, of_rc_t0)
            end
        end
        if is_text(of_rc_counter) then
            set of_rc_counter to _of_parse_decimal_integer(trim(of_rc_counter), "counter")
        end
        give back _of_require_counter(of_rc_counter, "counter")
    end

    to _of_normalize_verify_args(secret, code)
        set of_nva_secret to secret
        set of_nva_code to code
        set of_nva_reversed to no
        if is_record(of_nva_code) then
            if "secret" is in keys(of_nva_code) then
                set of_nva_code to of_nva_code.secret
                set of_nva_reversed to yes
            else if "codes" is in keys(of_nva_code) then
                set of_nva_code to of_nva_code.codes
            else if "expected" is in keys(of_nva_code) then
                set of_nva_code to of_nva_code.expected
            end
        end
        if not of_nva_reversed and (is_number(of_nva_secret) or is_text(of_nva_secret)) and _of_is_byte_list(of_nva_code) then
            if length(of_nva_code) > _of_max_batch_code_length then
                set of_nva_reversed to yes
            end
        end
        if of_nva_reversed and (is_number(of_nva_secret) or is_text(of_nva_secret)) then
            set of_nva_swap to of_nva_secret
            set of_nva_secret to of_nva_code
            set of_nva_code to of_nva_swap
        end
        give back {secret: of_nva_secret, code: of_nva_code}
    end

    to verify_window(secret, code, counter, window, digits, algorithm)
        set of_vw_args to _of_normalize_verify_args(secret, code)
        set secret to of_vw_args.secret
        set code to of_vw_args.code
        if is_number(secret) and is_number(code) and is_number(counter) then
            if window is not nothing or digits is not nothing or algorithm is not nothing then
                _of_fail("numeric counter verification does not support window, digits, or algorithm arguments")
            end
            set of_vw_provided to _of_require_counter(secret, "provided counter")
            set of_vw_expected to _of_require_counter(code, "expected counter")
            set of_vw_numeric_window to _of_require_window(counter)
            if of_vw_provided >= of_vw_expected - of_vw_numeric_window and of_vw_provided <= of_vw_expected + of_vw_numeric_window then
                give back yes
            end
            give back no
        end
        if (is_text(secret) or is_number(secret)) and is_list(code) then
            if length(code) > _of_max_batch_code_length then
                _of_fail("batch code list must not exceed " + to_text(_of_max_batch_code_length) + " codes")
            end
            set of_vw_is_code_list to yes
            if length(code) > 0 then
                if not (is_text(code[0]) or is_number(code[0])) then
                    set of_vw_is_code_list to no
                end
            end
            if of_vw_is_code_list then
                set of_vw_list_digits to nothing
                if is_record(window) then
                    if "digits" is in keys(window) then
                        set of_vw_list_digits to _of_require_digits(window.digits)
                    end
                    if "algorithm" is in keys(window) or "algo" is in keys(window) then
                        _of_fail("batch code verification does not support algorithm options")
                    end
                    if "window" is in keys(window) or "period" is in keys(window) or "t0" is in keys(window) then
                        _of_fail("batch code verification does not support window, period, or t0 options")
                    end
                else if window is not nothing then
                    _of_fail("batch code verification does not support a numeric window argument")
                end
                if digits is not nothing then
                    set of_vw_list_digits to _of_require_digits(digits)
                end
                if algorithm is not nothing then
                    _of_fail("batch code verification does not support an algorithm argument")
                end
                if of_vw_list_digits is nothing then
                    set of_vw_list_digits to 6
                    if is_text(secret) then
                        if length(secret) > _of_max_code_characters then
                            _of_fail("code must not exceed " + to_text(_of_max_code_characters) + " characters")
                        end
                        set of_vw_parts to []
                        set of_vw_text to trim(secret)
                        set of_vw_index to 0
                        while of_vw_index < length(of_vw_text)
                            set of_vw_char to text.slice(of_vw_text, of_vw_index, 1)
                            if not _of_is_ignorable(of_vw_char) then
                                if text.index_of("0123456789", of_vw_char) is nothing then
                                    _of_fail("code must contain only decimal digits")
                                end
                                set of_vw_parts to push(of_vw_parts, of_vw_char)
                            end
                            set of_vw_index to of_vw_index + 1
                        end
                        set of_vw_clean to join(of_vw_parts, "")
                        if length(of_vw_clean) is 0 then
                            give back no
                        end
                        set of_vw_list_digits to length(of_vw_clean)
                    else
                        set of_vw_list_digits to length(_of_unsigned_digits(secret))
                    end
                end
                give back _of_verify_window_codes(secret, code, of_vw_list_digits)
            end
        end
        set of_vw_window to 1
        set of_vw_digits to 6
        set of_vw_algorithm to "SHA1"
        set of_vw_period to 30
        set of_vw_t0 to 0
        if is_record(window) then
            set of_vw_options to window
            if "window" is in keys(of_vw_options) then
                set of_vw_window to _of_require_window(of_vw_options.window)
            end
            if "digits" is in keys(of_vw_options) then
                set of_vw_digits to _of_require_digits(of_vw_options.digits)
            end
            if "algorithm" is in keys(of_vw_options) then
                set of_vw_algorithm to _of_normalize_algorithm(of_vw_options.algorithm)
            else if "algo" is in keys(of_vw_options) then
                set of_vw_algorithm to _of_normalize_algorithm(of_vw_options.algo)
            end
            if "period" is in keys(of_vw_options) then
                set of_vw_period to _of_require_period(of_vw_options.period)
            end
            if "t0" is in keys(of_vw_options) then
                set of_vw_t0 to _of_require_counter(of_vw_options.t0, "t0")
            end
        else
            if window is not nothing then
                set of_vw_window to _of_require_window(window)
            end
            if digits is not nothing then
                set of_vw_digits to _of_require_digits(digits)
            end
            if algorithm is not nothing then
                set of_vw_algorithm to _of_normalize_algorithm(algorithm)
            end
        end
        set of_vw_counter to _of_resolve_counter(counter, of_vw_period, of_vw_t0)
        if _of_verify_window_offset(secret, code, of_vw_counter, of_vw_window, of_vw_digits, of_vw_algorithm) is nothing then
            give back no
        end
        give back yes
    end

    to verify_window_detail(secret, code, counter, window, digits, algorithm)
        set of_vwd_args to _of_normalize_verify_args(secret, code)
        set secret to of_vwd_args.secret
        set code to of_vwd_args.code
        set of_vwd_window to 1
        set of_vwd_digits to 6
        set of_vwd_algorithm to "SHA1"
        set of_vwd_period to 30
        set of_vwd_t0 to 0
        if is_record(window) then
            if "window" is in keys(window) then
                set of_vwd_window to _of_require_window(window.window)
            end
            if "digits" is in keys(window) then
                set of_vwd_digits to _of_require_digits(window.digits)
            end
            if "algorithm" is in keys(window) then
                set of_vwd_algorithm to _of_normalize_algorithm(window.algorithm)
            else if "algo" is in keys(window) then
                set of_vwd_algorithm to _of_normalize_algorithm(window.algo)
            end
            if "period" is in keys(window) then
                set of_vwd_period to _of_require_period(window.period)
            end
            if "t0" is in keys(window) then
                set of_vwd_t0 to _of_require_counter(window.t0, "t0")
            end
        else
            if window is not nothing then
                set of_vwd_window to _of_require_window(window)
            end
            if digits is not nothing then
                set of_vwd_digits to _of_require_digits(digits)
            end
            if algorithm is not nothing then
                set of_vwd_algorithm to _of_normalize_algorithm(algorithm)
            end
        end
        set of_vwd_counter to _of_resolve_counter(counter, of_vwd_period, of_vwd_t0)
        set of_vwd_offset to _of_verify_window_offset(secret, code, of_vwd_counter, of_vwd_window, of_vwd_digits, of_vwd_algorithm)
        if of_vwd_offset is nothing then
            give back {valid: no, offset: nothing, counter: nothing}
        end
        give back {valid: yes, offset: of_vwd_offset, counter: of_vwd_counter + of_vwd_offset}
    end

    to _of_uri_safe_character(value)
        if value >= 65 and value <= 90 then
            give back text.slice("ABCDEFGHIJKLMNOPQRSTUVWXYZ", value - 65, 1)
        end
        if value >= 97 and value <= 122 then
            give back text.slice("abcdefghijklmnopqrstuvwxyz", value - 97, 1)
        end
        if value >= 48 and value <= 57 then
            give back text.slice("0123456789", value - 48, 1)
        end
        if value is 45 then
            give back "-"
        end
        if value is 46 then
            give back "."
        end
        if value is 95 then
            give back "_"
        end
        if value is 126 then
            give back "~"
        end
        give back nothing
    end

    to _of_hex_character(value)
        give back text.slice(_of_hex_alphabet, value % 16, 1)
    end

    to _of_uri_encode(value)
        if not is_text(value) then
            _of_fail("URI component must be text")
        end
        if length(value) > _of_max_uri_component_characters then
            _of_fail("URI component must not exceed " + to_text(_of_max_uri_component_characters) + " characters")
        end
        set of_ue_bytes to bytes.from_text(value)
        set of_ue_parts to []
        set of_ue_index to 0
        while of_ue_index < length(of_ue_bytes)
            set of_ue_byte to of_ue_bytes[of_ue_index]
            set of_ue_safe to _of_uri_safe_character(of_ue_byte)
            if of_ue_safe is nothing then
                set of_ue_parts to push(of_ue_parts, "%" + _of_hex_character(math.floor(of_ue_byte / 16)) + _of_hex_character(of_ue_byte % 16))
            else
                set of_ue_parts to push(of_ue_parts, of_ue_safe)
            end
            set of_ue_index to of_ue_index + 1
        end
        give back join(of_ue_parts, "")
    end

    to _of_hex_value(character)
        set of_hv_index to text.index_of("0123456789abcdef", lowercase(character))
        if of_hv_index is nothing then
            give back nothing
        end
        give back of_hv_index
    end

    to _of_uri_decode_bytes(value)
        if not is_text(value) then
            _of_fail("URI component must be text")
        end
        if length(value) > _of_max_uri_characters then
            _of_fail("URI component must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        set of_udb_bytes to []
        set of_udb_index to 0
        while of_udb_index < length(value)
            set of_udb_char to text.slice(value, of_udb_index, 1)
            if of_udb_char is "+" then
                set of_udb_bytes to push(of_udb_bytes, 32)
                set of_udb_index to of_udb_index + 1
            else if of_udb_char is "%" then
                if of_udb_index + 2 >= length(value) then
                    _of_fail("truncated percent escape in URI")
                end
                set of_udb_high to _of_hex_value(text.slice(value, of_udb_index + 1, 1))
                set of_udb_low to _of_hex_value(text.slice(value, of_udb_index + 2, 1))
                if of_udb_high is nothing or of_udb_low is nothing then
                    _of_fail("invalid percent escape in URI")
                end
                set of_udb_bytes to push(of_udb_bytes, of_udb_high * 16 + of_udb_low)
                set of_udb_index to of_udb_index + 3
            else
                set of_udb_piece to bytes.from_text(of_udb_char)
                set of_udb_piece_index to 0
                while of_udb_piece_index < length(of_udb_piece)
                    set of_udb_bytes to push(of_udb_bytes, of_udb_piece[of_udb_piece_index])
                    set of_udb_piece_index to of_udb_piece_index + 1
                end
                set of_udb_index to of_udb_index + 1
            end
        end
        give back of_udb_bytes
    end

    to _of_digits_from_bytes(bytes_value)
        if length(bytes_value) > _of_max_period_digits then
            _of_fail("period must not exceed " + to_text(_of_max_period_digits) + " digits")
        end
        set of_dfb_parts to []
        set of_dfb_index to 0
        while of_dfb_index < length(bytes_value)
            set of_dfb_byte to bytes_value[of_dfb_index]
            if of_dfb_byte < 48 or of_dfb_byte > 57 then
                _of_fail("period must contain only decimal digits")
            end
            set of_dfb_parts to push(of_dfb_parts, _of_digit_character(of_dfb_byte - 48))
            set of_dfb_index to of_dfb_index + 1
        end
        if length(of_dfb_parts) is 0 then
            _of_fail("period must not be empty")
        end
        give back to_number(join(of_dfb_parts, ""))
    end

    to _of_clean_query(value)
        if length(value) > _of_max_uri_characters then
            _of_fail("URI query must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        set of_cq_text to trim(value)
        if starts_with(of_cq_text, "?") then
            set of_cq_text to text.slice(of_cq_text, 1, length(of_cq_text) - 1)
        end
        set of_cq_hash to text.index_of(of_cq_text, "#")
        if of_cq_hash is not nothing then
            set of_cq_text to text.slice(of_cq_text, 0, of_cq_hash)
        end
        give back of_cq_text
    end

    to _of_query_key(value)
        set of_qk_text to trim(value)
        if text.index_of(of_qk_text, "%") is not nothing then
            set of_qk_decoded to _of_uri_decode_bytes(of_qk_text)
            try
                set of_qk_text to bytes.text(of_qk_decoded)
            catch problem
                give back nothing
            end
        end
        give back lowercase(trim(of_qk_text))
    end

    to _of_query_period(query)
        if length(query) > _of_max_uri_characters then
            _of_fail("URI query must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        set of_qp_pairs to split(query, "&")
        set of_qp_index to 0
        while of_qp_index < length(of_qp_pairs)
            set of_qp_pair to of_qp_pairs[of_qp_index]
            set of_qp_equals to text.index_of(of_qp_pair, "=")
            if of_qp_equals is not nothing then
                set of_qp_key to text.slice(of_qp_pair, 0, of_qp_equals)
                set of_qp_value to text.slice(of_qp_pair, of_qp_equals + 1, length(of_qp_pair) - of_qp_equals - 1)
                set of_qp_normalized_key to _of_query_key(of_qp_key)
                if of_qp_normalized_key is not nothing and of_qp_normalized_key is "period" then
                    give back _of_digits_from_bytes(_of_uri_decode_bytes(of_qp_value))
                end
            end
            set of_qp_index to of_qp_index + 1
        end
        give back nothing
    end

    to _of_period_from_text(value, default_period)
        if length(value) > _of_max_uri_characters then
            _of_fail("period URI must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        set of_pft_text to trim(value)
        if length(of_pft_text) is 0 then
            _of_fail("period input must not be empty")
        end
        set of_pft_effective to of_pft_text
        set of_pft_hash to text.index_of(of_pft_text, "#")
        if of_pft_hash is not nothing then
            set of_pft_effective to text.slice(of_pft_text, 0, of_pft_hash)
        end
        set of_pft_question to text.index_of(of_pft_effective, "?")
        if of_pft_question is not nothing then
            set of_pft_query to text.slice(of_pft_effective, of_pft_question + 1, length(of_pft_effective) - of_pft_question - 1)
            set of_pft_period to _of_query_period(of_pft_query)
            if of_pft_period is nothing then
                give back default_period
            end
            give back of_pft_period
        end
        if text.index_of(of_pft_effective, "://") is not nothing then
            give back default_period
        end
        if text.index_of(of_pft_effective, "=") is not nothing then
            set of_pft_period to _of_query_period(of_pft_effective)
            if of_pft_period is nothing then
                give back default_period
            end
            give back of_pft_period
        end
        if length(of_pft_effective) is 0 then
            _of_fail("period input must not be empty")
        end
        if length(of_pft_effective) > _of_max_period_digits then
            _of_fail("period must not exceed " + to_text(_of_max_period_digits) + " digits")
        end
        set of_pft_index to 0
        while of_pft_index < length(of_pft_effective)
            if text.index_of("0123456789", text.slice(of_pft_effective, of_pft_index, 1)) is nothing then
                _of_fail("period must be a whole number of seconds or an otpauth URI")
            end
            set of_pft_index to of_pft_index + 1
        end
        give back to_number(of_pft_effective)
    end

    to parse_period(uri, default_period)
        set of_pp_default to 30
        if default_period is not nothing then
            set of_pp_default to _of_require_period(default_period)
        end
        set of_pp_input to uri
        if is_record(uri) then
            if "period" is in keys(uri) then
                give back _of_require_period(uri.period)
            end
            if "uri" is in keys(uri) then
                set of_pp_input to uri.uri
            else if "otpauth_uri" is in keys(uri) then
                set of_pp_input to uri.otpauth_uri
            else if "query" is in keys(uri) then
                if not is_text(uri.query) then
                    _of_fail("period query must be text")
                end
                set of_pp_period to _of_query_period(_of_clean_query(uri.query))
                if of_pp_period is nothing then
                    give back of_pp_default
                end
                give back _of_require_period(of_pp_period)
            else
                _of_fail("period record must contain period, uri, otpauth_uri, or query")
            end
        end
        if is_number(of_pp_input) then
            give back _of_require_period(of_pp_input)
        end
        if not is_text(of_pp_input) then
            _of_fail("period input must be text, a number, or a record")
        end
        if length(of_pp_input) > _of_max_uri_characters then
            _of_fail("period URI must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        if length(trim(of_pp_input)) is 0 then
            _of_fail("period input must not be empty")
        end
        give back _of_require_period(_of_period_from_text(of_pp_input, of_pp_default))
    end

    to _of_secret_text_canonical(value)
        if not is_text(value) then
            _of_fail("otpauth secret must be base32 text")
        end
        give back _of_base32_validate(value)
    end

    to _of_label(issuer, account)
        set of_lb_issuer to issuer
        set of_lb_account to account
        if of_lb_account is nothing then
            set of_lb_account to ""
        end
        if not is_text(of_lb_account) then
            _of_fail("account must be text")
        end
        if length(of_lb_account) > _of_max_label_characters then
            _of_fail("account label must not exceed " + to_text(_of_max_label_characters) + " characters")
        end
        if of_lb_issuer is not nothing then
            if not is_text(of_lb_issuer) then
                _of_fail("issuer must be text")
            end
            if length(of_lb_issuer) > _of_max_label_characters then
                _of_fail("issuer label must not exceed " + to_text(_of_max_label_characters) + " characters")
            end
            set of_lb_issuer to trim(of_lb_issuer)
        end
        if of_lb_issuer is nothing then
            set of_lb_issuer to ""
        end
        if length(of_lb_issuer) is 0 then
            set of_lb_account to trim(of_lb_account)
            if length(of_lb_account) is 0 then
                _of_fail("account or issuer is required")
            end
            set of_lb_separator to text.index_of(of_lb_account, ":")
            if of_lb_separator is nothing then
                give back _of_uri_encode(of_lb_account)
            end
            give back _of_uri_encode(text.slice(of_lb_account, 0, of_lb_separator)) + ":" + _of_uri_encode(text.slice(of_lb_account, of_lb_separator + 1, length(of_lb_account) - of_lb_separator - 1))
        end
        set of_lb_account to trim(of_lb_account)
        if length(of_lb_account) is 0 then
            give back _of_uri_encode(of_lb_issuer)
        end
        if starts_with(of_lb_account, of_lb_issuer + ":") then
            set of_lb_account to text.slice(of_lb_account, length(of_lb_issuer) + 1, length(of_lb_account) - length(of_lb_issuer) - 1)
        end
        give back _of_uri_encode(of_lb_issuer) + ":" + _of_uri_encode(of_lb_account)
    end

    to otpauth_uri(secret, account, issuer, options)
        set of_ou_secret to secret
        set of_ou_account to account
        set of_ou_issuer to issuer
        set of_ou_options to options
        if is_record(secret) then
            set of_ou_record to secret
            if not ("secret" is in keys(of_ou_record)) then
                _of_fail("otpauth record must contain secret")
            end
            set of_ou_secret to of_ou_record.secret
            if "issuer" is in keys(of_ou_record) then
                set of_ou_issuer to of_ou_record.issuer
            end
            if "account" is in keys(of_ou_record) then
                set of_ou_account to of_ou_record.account
            else if "name" is in keys(of_ou_record) then
                set of_ou_account to of_ou_record.name
            else if "label" is in keys(of_ou_record) then
                set of_ou_account to of_ou_record.label
            end
            set of_ou_options to of_ou_record
        else
            if is_record(account) then
                set of_ou_options to account
                set of_ou_account to nothing
            end
            if is_record(issuer) then
                set of_ou_options to issuer
                set of_ou_issuer to nothing
            end
        end
        if is_text(of_ou_account) and is_text(of_ou_issuer) then
            if text.index_of(of_ou_account, "@") is nothing and text.index_of(of_ou_issuer, "@") is not nothing then
                set of_ou_swap to of_ou_account
                set of_ou_account to of_ou_issuer
                set of_ou_issuer to of_ou_swap
            end
        end
        set of_ou_type to "totp"
        set of_ou_algorithm to "SHA1"
        set of_ou_digits to 6
        set of_ou_period to 30
        set of_ou_counter to 0
        if is_record(of_ou_options) then
            if "type" is in keys(of_ou_options) then
                if not is_text(of_ou_options.type) then
                    _of_fail("otpauth type must be text")
                end
                set of_ou_type to lowercase(trim(of_ou_options.type))
            else if "kind" is in keys(of_ou_options) then
                if not is_text(of_ou_options.kind) then
                    _of_fail("otpauth type must be text")
                end
                set of_ou_type to lowercase(trim(of_ou_options.kind))
            end
            if "algorithm" is in keys(of_ou_options) then
                set of_ou_algorithm to _of_normalize_algorithm(of_ou_options.algorithm)
            else if "algo" is in keys(of_ou_options) then
                set of_ou_algorithm to _of_normalize_algorithm(of_ou_options.algo)
            end
            if "digits" is in keys(of_ou_options) then
                set of_ou_digits to _of_require_digits(of_ou_options.digits)
            end
            if "period" is in keys(of_ou_options) then
                set of_ou_period to _of_require_period(of_ou_options.period)
            end
            if "counter" is in keys(of_ou_options) then
                set of_ou_counter to _of_require_counter(of_ou_options.counter, "counter")
            end
            if of_ou_account is nothing and "account" is in keys(of_ou_options) then
                set of_ou_account to of_ou_options.account
            else if of_ou_account is nothing and "name" is in keys(of_ou_options) then
                set of_ou_account to of_ou_options.name
            end
            if of_ou_issuer is nothing and "issuer" is in keys(of_ou_options) then
                set of_ou_issuer to of_ou_options.issuer
            end
        end
        if of_ou_type is not "totp" and of_ou_type is not "hotp" then
            _of_fail("otpauth type must be totp or hotp")
        end
        set of_ou_secret_text to _of_secret_text_canonical(of_ou_secret)
        set of_ou_label to _of_label(of_ou_issuer, of_ou_account)
        set of_ou_query to "secret=" + _of_uri_encode(of_ou_secret_text)
        if of_ou_issuer is not nothing then
            if length(trim(of_ou_issuer)) > 0 then
                set of_ou_query to of_ou_query + "&issuer=" + _of_uri_encode(trim(of_ou_issuer))
            end
        end
        set of_ou_query to of_ou_query + "&algorithm=" + of_ou_algorithm + "&digits=" + to_text(of_ou_digits)
        if of_ou_type is "totp" then
            set of_ou_query to of_ou_query + "&period=" + to_text(of_ou_period)
        else
            set of_ou_query to of_ou_query + "&counter=" + to_text(of_ou_counter)
        end
        give back "otpauth://" + of_ou_type + "/" + of_ou_label + "?" + of_ou_query
    end

    to generate_otpauth_uri(secret, account, issuer, options)
        give back otpauth_uri(secret, account, issuer, options)
    end

    to totp_counter(timestamp, period, t0)
        give back counter_steps(timestamp, period, t0)
    end

    to counter_within_window(provided, expected, window)
        set of_cww_provided to _of_require_counter(provided, "provided counter")
        set of_cww_expected to _of_require_counter(expected, "expected counter")
        set of_cww_window to _of_require_window(window)
        if of_cww_provided >= of_cww_expected - of_cww_window and of_cww_provided <= of_cww_expected + of_cww_window then
            give back yes
        end
        give back no
    end

    to base32_encode(value)
        give back _of_base32_encode(value)
    end

    to base32_decode(value)
        give back _of_base32_decode(value)
    end

    to sha1(value)
        give back _of_sha1(value)
    end

    to hmac_sha1(key, message)
        give back _of_hmac_bytes(key, message, "SHA1")
    end

    to hmac_sha256(key, message)
        give back _of_hmac_bytes(key, message, "SHA256")
    end

    to hmac_sha512(key, message)
        give back _of_hmac_bytes(key, message, "SHA512")
    end

    to dynamic_truncate(digest, digits)
        set of_dyn_digits to 6
        if digits is not nothing then
            set of_dyn_digits to _of_require_digits(digits)
        end
        give back _of_dynamic_truncate(digest, of_dyn_digits)
    end

    export all
end
