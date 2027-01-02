module crypto_otp_frame
    set _of_pow2 to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _of_xor4_table_data to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 15, 14, 2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13, 3, 2, 1, 0, 7, 6, 5, 4, 11, 10, 9, 8, 15, 14, 13, 12, 4, 5, 6, 7, 0, 1, 2, 3, 12, 13, 14, 15, 8, 9, 10, 11, 5, 4, 7, 6, 1, 0, 3, 2, 13, 12, 15, 14, 9, 8, 11, 10, 6, 7, 4, 5, 2, 3, 0, 1, 14, 15, 12, 13, 10, 11, 8, 9, 7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7, 9, 8, 11, 10, 13, 12, 15, 14, 1, 0, 3, 2, 5, 4, 7, 6, 10, 11, 8, 9, 14, 15, 12, 13, 2, 3, 0, 1, 6, 7, 4, 5, 11, 10, 9, 8, 15, 14, 13, 12, 3, 2, 1, 0, 7, 6, 5, 4, 12, 13, 14, 15, 8, 9, 10, 11, 4, 5, 6, 7, 0, 1, 2, 3, 13, 12, 15, 14, 9, 8, 11, 10, 5, 4, 7, 6, 1, 0, 3, 2, 14, 15, 12, 13, 10, 11, 8, 9, 6, 7, 4, 5, 2, 3, 0, 1, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
    set _of_sha1_k_table to [1518500249, 1859775393, 2400959708, 3395469782]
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
    set _of_max_algorithm_characters to 64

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

    to _of_check_known_keys(record, allowed, label)
        if not is_record(record) then
            _of_fail(label + " must be a record")
        end
        // Probe only the small allowlist instead of materializing an
        // attacker-supplied record's complete key list. A fixed-shape
        // namedtuple comparison both caps key work and rejects extra keys
        // without ever reflecting untrusted key text in errors.
        if length(allowed) > 32 then
            _of_fail(label + " allowlist exceeds the supported option cap")
        end
        set of_ckk_names to []
        set of_ckk_values to []
        set of_ckk_index to 0
        while of_ckk_index < length(allowed)
            set of_ckk_candidate to allowed[of_ckk_index]
            if not is_text(of_ckk_candidate) then
                _of_fail(label + " allowlist is malformed")
            end
            if of_ckk_candidate is in of_ckk_names then
                _of_fail(label + " allowlist contains duplicate entries")
            end
            set of_ckk_found to no
            set of_ckk_value to nothing
            try
                set of_ckk_value to collections.field(record, of_ckk_candidate)
                set of_ckk_found to yes
            catch error
                set of_ckk_found to no
            end
            if of_ckk_found then
                set of_ckk_names to push(of_ckk_names, of_ckk_candidate)
                set of_ckk_values to push(of_ckk_values, of_ckk_value)
            end
            set of_ckk_index to of_ckk_index + 1
        end
        set of_ckk_exact to collections.namedtuple(of_ckk_names, of_ckk_values)
        if record is not of_ckk_exact then
            _of_fail(label + " contains an unknown or unsupported option")
        end
    end

    to _of_merge_present_option(current, current_present, candidate, candidate_present, label)
        if not candidate_present then
            give back {present: current_present, value: current}
        end
        if current_present and current is not candidate then
            _of_fail(label + " options conflict")
        end
        give back {present: yes, value: candidate}
    end

    to _of_parse_decimal_integer(value, label)
        if not is_text(value) then
            _of_fail(label + " must be a decimal integer")
        end
        if length(value) > _of_max_period_digits then
            _of_fail(label + " must not exceed " + to_text(_of_max_period_digits) + " digits")
        end
        _of_check_text_bytes_only(value, label, _of_max_period_digits)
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
        if not _of_is_finite_number(value) then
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

    to _of_check_text_bytes(value, label, max_bytes)
        if not is_text(value) then
            _of_fail(label + " must be text")
        end
        // Every character encodes to at least one UTF-8 byte, so reject an
        // oversized character count before materializing any bytes.
        if length(value) > max_bytes then
            _of_fail(label + " must not exceed " + to_text(max_bytes) + " UTF-8 bytes")
        end
        set of_ctb_bytes to nothing
        try
            set of_ctb_bytes to bytes.from_text(value)
        catch problem
            _of_fail(label + " is not valid UTF-8")
        end
        if length(of_ctb_bytes) > max_bytes then
            _of_fail(label + " must not exceed " + to_text(max_bytes) + " UTF-8 bytes")
        end
        give back of_ctb_bytes
    end

    to _of_check_text_bytes_only(value, label, max_bytes)
        set of_ctbo_bytes to _of_check_text_bytes(value, label, max_bytes)
        give back length(of_ctbo_bytes)
    end

    to _of_to_bytes(value)
        if is_text(value) then
            give back _of_check_text_bytes(value, "data", _of_max_byte_list_length)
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
        // Immutable precomputed XOR table; no shared mutable state and no
        // per-call bit arithmetic in hot digest loops.
        give back _of_xor4_table_data[(left % 16) * 16 + right % 16]
    end

    to _of_xor8(left, right)
        set of_x8_high to _of_xor4_table_data[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set of_x8_low to _of_xor4_table_data[left % 16 * 16 + right % 16]
        give back of_x8_high * 16 + of_x8_low
    end

    to _of_xor32(left, right)
        // Inline the four byte-wise table XORs to keep SHA-1 loops fast.
        set of_x32_a0 to left % 256
        set of_x32_b0 to right % 256
        set of_x32_a1 to math.floor(left / 256) % 256
        set of_x32_b1 to math.floor(right / 256) % 256
        set of_x32_a2 to math.floor(left / 65536) % 256
        set of_x32_b2 to math.floor(right / 65536) % 256
        set of_x32_a3 to math.floor(left / 16777216) % 256
        set of_x32_b3 to math.floor(right / 16777216) % 256
        set of_x32_x0 to _of_xor4_table_data[(of_x32_a0 - of_x32_a0 % 16) + math.floor(of_x32_b0 / 16)] * 16 + _of_xor4_table_data[(of_x32_a0 % 16) * 16 + of_x32_b0 % 16]
        set of_x32_x1 to _of_xor4_table_data[(of_x32_a1 - of_x32_a1 % 16) + math.floor(of_x32_b1 / 16)] * 16 + _of_xor4_table_data[(of_x32_a1 % 16) * 16 + of_x32_b1 % 16]
        set of_x32_x2 to _of_xor4_table_data[(of_x32_a2 - of_x32_a2 % 16) + math.floor(of_x32_b2 / 16)] * 16 + _of_xor4_table_data[(of_x32_a2 % 16) * 16 + of_x32_b2 % 16]
        set of_x32_x3 to _of_xor4_table_data[(of_x32_a3 - of_x32_a3 % 16) + math.floor(of_x32_b3 / 16)] * 16 + _of_xor4_table_data[(of_x32_a3 % 16) * 16 + of_x32_b3 % 16]
        give back of_x32_x0 + of_x32_x1 * 256 + of_x32_x2 * 65536 + of_x32_x3 * 16777216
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
            // d ^ (b & (c ^ d))
            set of_sf_x to _of_xor32(c, d)
            set of_sf_and to math.floor((b + of_sf_x - _of_xor32(b, of_sf_x)) / 2)
            give back _of_xor32(d, of_sf_and)
        end
        if index < 40 then
            give back _of_xor32(_of_xor32(b, c), d)
        end
        if index < 60 then
            // b ^ ((b ^ c) & (b ^ d))
            set of_sf_x to _of_xor32(b, c)
            set of_sf_y to _of_xor32(b, d)
            set of_sf_and to math.floor((of_sf_x + of_sf_y - _of_xor32(of_sf_x, of_sf_y)) / 2)
            give back _of_xor32(b, of_sf_and)
        end
        give back _of_xor32(_of_xor32(b, c), d)
    end

    to _of_sha1_k(index)
        give back _of_sha1_k_table[math.floor(index / 20)]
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
            set of_sb_w to push(of_sb_w, (of_sb_word * 2) % 4294967296 + math.floor(of_sb_word / 2147483648))
            set of_sb_index to of_sb_index + 1
        end
        set of_sb_a to state[0]
        set of_sb_b to state[1]
        set of_sb_c to state[2]
        set of_sb_d to state[3]
        set of_sb_e to state[4]
        set of_sb_round to 0
        while of_sb_round < 80
            set of_sb_rol_a to (of_sb_a * 32) % 4294967296 + math.floor(of_sb_a / 134217728)
            set of_sb_f to _of_sha1_f(of_sb_round, of_sb_b, of_sb_c, of_sb_d)
            set of_sb_k to _of_sha1_k_table[math.floor(of_sb_round / 20)]
            set of_sb_temp to (of_sb_rol_a + of_sb_f + of_sb_e + of_sb_k + of_sb_w[of_sb_round]) % 4294967296
            set of_sb_e to of_sb_d
            set of_sb_d to of_sb_c
            set of_sb_c to (of_sb_b * 1073741824) % 4294967296 + math.floor(of_sb_b / 4)
            set of_sb_b to of_sb_a
            set of_sb_a to of_sb_temp
            set of_sb_round to of_sb_round + 1
        end
        set of_sb_hash to []
        set of_sb_hash to push(of_sb_hash, (state[0] + of_sb_a) % 4294967296)
        set of_sb_hash to push(of_sb_hash, (state[1] + of_sb_b) % 4294967296)
        set of_sb_hash to push(of_sb_hash, (state[2] + of_sb_c) % 4294967296)
        set of_sb_hash to push(of_sb_hash, (state[3] + of_sb_d) % 4294967296)
        set of_sb_hash to push(of_sb_hash, (state[4] + of_sb_e) % 4294967296)
        give back of_sb_hash
    end

    to _of_sha1_bytes(of_sha_msg)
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

    to _of_sha1(data)
        give back _of_sha1_bytes(_of_to_bytes(data))
    end

    to _of_normalize_algorithm(value)
        if not is_text(value) then
            _of_fail("algorithm must be text")
        end
        _of_check_text_bytes_only(value, "algorithm", _of_max_algorithm_characters)
        set of_na_algorithm to uppercase(trim(value))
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
            // Never reflect attacker-controlled algorithm text into errors.
            _of_fail("unsupported OTP algorithm")
        end
        give back of_na_algorithm
    end

    to _of_record_algorithm(options)
        if not is_record(options) then
            give back nothing
        end
        set of_rra_keys to keys(options)
        set of_rra_has_algorithm to "algorithm" is in of_rra_keys
        set of_rra_has_algo to "algo" is in of_rra_keys
        if of_rra_has_algorithm and of_rra_has_algo then
            set of_rra_primary to _of_normalize_algorithm(options.algorithm)
            set of_rra_alias to _of_normalize_algorithm(options.algo)
            if of_rra_primary is not of_rra_alias then
                _of_fail("algorithm and algo options conflict")
            end
            give back of_rra_primary
        end
        if of_rra_has_algorithm then
            give back _of_normalize_algorithm(options.algorithm)
        end
        if of_rra_has_algo then
            give back _of_normalize_algorithm(options.algo)
        end
        give back nothing
    end

    to _of_merge_algorithm(record_algorithm, positional_algorithm)
        if positional_algorithm is nothing then
            if record_algorithm is nothing then
                give back "SHA1"
            end
            give back record_algorithm
        end
        set of_ma_positional to _of_normalize_algorithm(positional_algorithm)
        if record_algorithm is not nothing and record_algorithm is not of_ma_positional then
            _of_fail("record and positional algorithm options conflict")
        end
        give back of_ma_positional
    end

    to _of_totp_record_options(record, label)
        _of_check_known_keys(record, ["timestamp", "time", "unix", "period", "digits", "t0", "start", "algorithm", "algo"], label)
        set of_tro_keys to keys(record)
        set of_tro_timestamp_present to no
        set of_tro_timestamp to nothing
        if "timestamp" is in of_tro_keys then
            set of_tro_timestamp_present to yes
            set of_tro_timestamp to record.timestamp
        end
        if "time" is in of_tro_keys then
            if of_tro_timestamp_present and of_tro_timestamp is not record.time then
                _of_fail(label + " timestamp and time conflict")
            end
            set of_tro_timestamp_present to yes
            set of_tro_timestamp to record.time
        end
        if "unix" is in of_tro_keys then
            if of_tro_timestamp_present and of_tro_timestamp is not record.unix then
                _of_fail(label + " timestamp and unix conflict")
            end
            set of_tro_timestamp_present to yes
            set of_tro_timestamp to record.unix
        end
        set of_tro_t0_present to no
        set of_tro_t0 to nothing
        if "t0" is in of_tro_keys then
            set of_tro_t0_present to yes
            set of_tro_t0 to _of_require_counter(record.t0, "t0")
        end
        if "start" is in of_tro_keys then
            set of_tro_start to _of_require_counter(record.start, "t0")
            if of_tro_t0_present and of_tro_t0 is not of_tro_start then
                _of_fail(label + " t0 and start conflict")
            end
            set of_tro_t0_present to yes
            set of_tro_t0 to of_tro_start
        end
        set of_tro_period_present to no
        set of_tro_period to nothing
        if "period" is in of_tro_keys then
            set of_tro_period_present to yes
            set of_tro_period to _of_require_period(record.period)
        end
        set of_tro_digits_present to no
        set of_tro_digits to nothing
        if "digits" is in of_tro_keys then
            set of_tro_digits_present to yes
            set of_tro_digits to _of_require_digits(record.digits)
        end
        give back {timestamp_present: of_tro_timestamp_present, timestamp: of_tro_timestamp, period_present: of_tro_period_present, period: of_tro_period, digits_present: of_tro_digits_present, digits: of_tro_digits, t0_present: of_tro_t0_present, t0: of_tro_t0, algorithm: _of_record_algorithm(record)}
    end

    to _of_digest_bytes(data_bytes, algorithm)
        if algorithm is "SHA1" then
            give back _of_sha1_bytes(data_bytes)
        end
        if algorithm is "SHA256" then
            give back hex.decode(hash.sha256(data_bytes))
        end
        give back hex.decode(hash.sha512(data_bytes))
    end

    to _of_hmac_key_state(key_bytes, algorithm)
        set of_hks_algorithm to _of_normalize_algorithm(algorithm)
        set of_hks_key to key_bytes
        set of_hks_block_size to 64
        if of_hks_algorithm is "SHA512" then
            set of_hks_block_size to 128
        end
        if length(of_hks_key) > of_hks_block_size then
            set of_hks_key to _of_digest_bytes(of_hks_key, of_hks_algorithm)
        end
        while length(of_hks_key) < of_hks_block_size
            set of_hks_key to push(of_hks_key, 0)
        end
        set of_hks_inner_pad to []
        set of_hks_outer_pad to []
        set of_hks_index to 0
        while of_hks_index < of_hks_block_size
            set of_hks_inner_pad to push(of_hks_inner_pad, _of_xor8(of_hks_key[of_hks_index], 54))
            set of_hks_outer_pad to push(of_hks_outer_pad, _of_xor8(of_hks_key[of_hks_index], 92))
            set of_hks_index to of_hks_index + 1
        end
        give back {algorithm: of_hks_algorithm, block_size: of_hks_block_size, inner_pad: of_hks_inner_pad, outer_pad: of_hks_outer_pad}
    end

    to _of_hmac_state_bytes(state, message_bytes)
        set of_hsb_inner to _of_digest_bytes(chain(state.inner_pad, message_bytes), state.algorithm)
        give back _of_digest_bytes(chain(state.outer_pad, of_hsb_inner), state.algorithm)
    end

    to _of_hmac_bytes(key, message, algorithm)
        set of_hb_algorithm to _of_normalize_algorithm(algorithm)
        set of_hb_key to _of_to_bytes(key)
        set of_hb_message to _of_to_bytes(message)
        set of_hb_state to _of_hmac_key_state(of_hb_key, of_hb_algorithm)
        give back _of_hmac_state_bytes(of_hb_state, of_hb_message)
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
        _of_check_text_bytes_only(value, "secret", _of_max_secret_characters)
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

    to _of_has_base32_signal(value)
        set of_hbs_index to 0
        while of_hbs_index < length(value)
            set of_hbs_char to text.slice(value, of_hbs_index, 1)
            if text.index_of("234567=", of_hbs_char) is not nothing then
                give back yes
            end
            set of_hbs_index to of_hbs_index + 1
        end
        give back no
    end

    to _of_looks_like_base32(value)
        set of_llb_has_letter to no
        set of_llb_has_digit_or_pad to no
        set of_llb_has_invalid_ascii to no
        set of_llb_has_non_ascii to no
        set of_llb_index to 0
        while of_llb_index < length(value)
            set of_llb_char to text.slice(value, of_llb_index, 1)
            if text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", of_llb_char) is not nothing then
                set of_llb_has_letter to yes
            else if text.index_of("0123456789=", of_llb_char) is not nothing then
                set of_llb_has_digit_or_pad to yes
            else if not _of_is_ignorable(of_llb_char) then
                if length(bytes.from_text(of_llb_char)) is 1 then
                    set of_llb_has_invalid_ascii to yes
                else
                    set of_llb_has_non_ascii to yes
                end
            end
            set of_llb_index to of_llb_index + 1
        end
        set of_llb_corrupted to of_llb_has_digit_or_pad or (of_llb_has_invalid_ascii and not of_llb_has_non_ascii)
        give back of_llb_has_letter and of_llb_corrupted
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
        _of_check_text_bytes_only(value, "secret", _of_max_secret_characters)
        // Markers are parsed against the untrimmed input and raw payloads keep
        // their bytes exactly, including leading or trailing whitespace.
        set of_sb_text to value
        if length(of_sb_text) is 0 then
            _of_fail("secret must not be empty")
        end
        set of_sb_lower to lowercase(of_sb_text)
        if starts_with(of_sb_lower, "raw:") then
            set of_sb_raw to text.slice(of_sb_text, 4, length(of_sb_text) - 4)
            if length(of_sb_raw) is 0 then
                _of_fail("raw secret must not be empty")
            end
            _of_check_text_bytes_only(of_sb_raw, "secret", _of_max_secret_characters)
            give back bytes.from_text(of_sb_raw)
        end
        if starts_with(of_sb_lower, "base32:") then
            set of_sb_base32 to text.slice(of_sb_text, 7, length(of_sb_text) - 7)
            if length(of_sb_base32) is 0 then
                _of_fail("base32 secret must not be empty")
            end
            give back _of_base32_decode(of_sb_base32)
        end
        if starts_with(of_sb_lower, "hex:") then
            give back _of_hex_decode_secret(text.slice(of_sb_text, 4, length(of_sb_text) - 4))
        end
        if not _of_is_base32_text(of_sb_text) then
            if _of_looks_like_base32(of_sb_text) then
                _of_fail("secret is not valid base32; prefix raw: for raw text")
            end
            give back bytes.from_text(of_sb_text)
        end
        if not _of_has_base32_signal(of_sb_text) then
            _of_fail("ambiguous secret format: prefix base32: or raw:")
        end
        give back _of_base32_decode(of_sb_text)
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

    to _of_constant_time_equal(first, second, width)
        // Convert both normalized digit strings to fixed-width byte lists
        // once, then accumulate a branch-free arithmetic/XOR difference over
        // every position without text slicing, allocation, or library search.
        if not is_text(first) or not is_text(second) then
            give back no
        end
        set of_cte_width to _of_require_whole(width, "width")
        if of_cte_width < 1 or of_cte_width > 10 then
            give back no
        end
        if length(first) is not of_cte_width or length(second) is not of_cte_width then
            give back no
        end
        set of_cte_left_bytes to bytes.from_text(first)
        set of_cte_right_bytes to bytes.from_text(second)
        if length(of_cte_left_bytes) is not of_cte_width or length(of_cte_right_bytes) is not of_cte_width then
            give back no
        end
        set of_cte_difference to 0
        set of_cte_valid to yes
        set of_cte_index to 0
        while of_cte_index < of_cte_width
            set of_cte_left to of_cte_left_bytes[of_cte_index]
            set of_cte_right to of_cte_right_bytes[of_cte_index]
            if of_cte_left < 48 or of_cte_left > 57 or of_cte_right < 48 or of_cte_right > 57 then
                set of_cte_valid to no
            end
            set of_cte_delta to of_cte_left - of_cte_right
            set of_cte_difference to of_cte_difference + of_cte_delta * of_cte_delta
            set of_cte_index to of_cte_index + 1
        end
        if not of_cte_valid then
            give back no
        end
        if of_cte_difference is 0 then
            give back yes
        end
        give back no
    end

    to _of_normalize_numeric_text(value)
        if length(value) > _of_max_code_characters then
            _of_fail("code must not exceed " + to_text(_of_max_code_characters) + " characters")
        end
        _of_check_text_bytes_only(value, "code", _of_max_code_characters)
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
            _of_check_known_keys(digits, ["digits", "length"], "format_code options")
            if "digits" is in keys(digits) and "length" is in keys(digits) then
                if _of_require_digits(digits.digits) is not _of_require_digits(digits.length) then
                    _of_fail("format_code digits and length options conflict")
                end
            end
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
            if of_fc_value > 9007199254740991 then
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

    to _of_floor_div_exact(numerator, denominator)
        // Exact non-negative integer floor division for values up to 2^53-1.
        // Splitting by 2^26 keeps both the residual product and the quotient
        // well inside the exact double-integer range before final adjustment.
        set of_fde_base to 67108864
        set of_fde_high to math.floor(numerator / of_fde_base)
        set of_fde_low to numerator - of_fde_high * of_fde_base
        set of_fde_q_high to math.floor(of_fde_high / denominator)
        set of_fde_rem_high to of_fde_high - of_fde_q_high * denominator
        set of_fde_partial to of_fde_rem_high * of_fde_base + of_fde_low
        set of_fde_q_low to math.floor(of_fde_partial / denominator)
        set of_fde_prod to of_fde_q_low * denominator
        if of_fde_prod > of_fde_partial then
            set of_fde_q_low to of_fde_q_low - 1
        else if of_fde_partial - of_fde_prod >= denominator then
            set of_fde_q_low to of_fde_q_low + 1
        end
        give back of_fde_q_high * of_fde_base + of_fde_q_low
    end

    to counter_steps(timestamp, period, t0)
        set of_cs_timestamp to timestamp
        set of_cs_period to period
        set of_cs_t0 to t0
        if is_record(period) then
            set of_cs_options to period
            _of_check_known_keys(of_cs_options, ["period", "t0", "start"], "counter_steps period options")
            set of_cs_option_keys to keys(of_cs_options)
            set of_cs_period to nothing
            if "period" is in of_cs_option_keys then
                set of_cs_period to _of_require_period(of_cs_options.period)
            end
            set of_cs_option_t0 to nothing
            if "t0" is in of_cs_option_keys then
                set of_cs_option_t0 to _of_require_counter(of_cs_options.t0, "t0")
            end
            if "start" is in of_cs_option_keys then
                set of_cs_option_start to _of_require_counter(of_cs_options.start, "t0")
                if of_cs_option_t0 is not nothing and of_cs_option_t0 is not of_cs_option_start then
                    _of_fail("counter_steps period options t0 and start conflict")
                end
                set of_cs_option_t0 to of_cs_option_start
            end
            if of_cs_option_t0 is not nothing then
                if of_cs_t0 is nothing then
                    set of_cs_t0 to of_cs_option_t0
                else
                    set of_cs_positional_t0 to _of_require_counter(of_cs_t0, "t0")
                    if of_cs_positional_t0 is not of_cs_option_t0 then
                        _of_fail("counter_steps period options and positional t0 conflict")
                    end
                    set of_cs_t0 to of_cs_positional_t0
                end
            end
        end
        if is_record(timestamp) then
            set of_cs_record to timestamp
            _of_check_known_keys(of_cs_record, ["timestamp", "time", "unix", "period", "t0", "start"], "counter_steps timestamp options")
            set of_cs_record_keys to keys(of_cs_record)
            set of_cs_timestamp_present to no
            if "timestamp" is in of_cs_record_keys then
                set of_cs_timestamp to of_cs_record.timestamp
                set of_cs_timestamp_present to yes
            end
            if "time" is in of_cs_record_keys then
                if of_cs_timestamp_present and of_cs_timestamp is not of_cs_record.time then
                    _of_fail("counter_steps timestamp and time options conflict")
                end
                set of_cs_timestamp to of_cs_record.time
                set of_cs_timestamp_present to yes
            end
            if "unix" is in of_cs_record_keys then
                if of_cs_timestamp_present and of_cs_timestamp is not of_cs_record.unix then
                    _of_fail("counter_steps timestamp and unix options conflict")
                end
                set of_cs_timestamp to of_cs_record.unix
                set of_cs_timestamp_present to yes
            end
            if not of_cs_timestamp_present then
                _of_fail("counter_steps record must contain timestamp, time, or unix")
            end
            set of_cs_record_t0 to nothing
            if "t0" is in of_cs_record_keys then
                set of_cs_record_t0 to _of_require_counter(of_cs_record.t0, "t0")
            end
            if "start" is in of_cs_record_keys then
                set of_cs_record_start to _of_require_counter(of_cs_record.start, "t0")
                if of_cs_record_t0 is not nothing and of_cs_record_t0 is not of_cs_record_start then
                    _of_fail("counter_steps record t0 and start conflict")
                end
                set of_cs_record_t0 to of_cs_record_start
            end
            if "period" is in of_cs_record_keys then
                set of_cs_record_period to _of_require_period(of_cs_record.period)
                if of_cs_period is nothing then
                    set of_cs_period to of_cs_record_period
                else
                    set of_cs_checked_period to _of_require_period(of_cs_period)
                    if of_cs_checked_period is not of_cs_record_period then
                        _of_fail("counter_steps record and positional period options conflict")
                    end
                    set of_cs_period to of_cs_checked_period
                end
            end
            if of_cs_record_t0 is not nothing then
                if of_cs_t0 is nothing then
                    set of_cs_t0 to of_cs_record_t0
                else
                    set of_cs_checked_t0 to _of_require_counter(of_cs_t0, "t0")
                    if of_cs_checked_t0 is not of_cs_record_t0 then
                        _of_fail("counter_steps record and positional t0 options conflict")
                    end
                    set of_cs_t0 to of_cs_checked_t0
                end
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
        // Fractional timestamps share the floor of their whole part because
        // t0 and period are integers; divide the exact integer difference.
        set of_cs_whole_timestamp to math.floor(of_cs_timestamp)
        set of_cs_difference to of_cs_whole_timestamp - of_cs_t0
        give back _of_require_counter(_of_floor_div_exact(of_cs_difference, of_cs_period), "counter")
    end

    to _of_hotp_with_key_state(state, counter, digits)
        set of_hwks_digest to _of_hmac_state_bytes(state, _of_counter_bytes(counter))
        give back _of_zero_pad(_of_unsigned_digits(_of_dynamic_truncate(of_hwks_digest, digits)), digits)
    end

    to _of_hotp_with_secret_bytes(secret_bytes, counter, digits, algorithm)
        if length(secret_bytes) is 0 then
            _of_fail("secret must not decode to an empty key")
        end
        set of_hwsb_state to _of_hmac_key_state(secret_bytes, algorithm)
        give back _of_hotp_with_key_state(of_hwsb_state, counter, digits)
    end

    to hotp(secret, counter, digits, algorithm)
        set of_h_digits to 6
        set of_h_algorithm to "SHA1"
        if is_record(digits) then
            set of_h_options to digits
            _of_check_known_keys(of_h_options, ["digits", "algorithm", "algo"], "hotp options")
            if "digits" is in keys(of_h_options) then
                set of_h_digits to _of_require_digits(of_h_options.digits)
            end
            set of_h_record_algorithm to _of_record_algorithm(of_h_options)
            set of_h_algorithm to _of_merge_algorithm(of_h_record_algorithm, algorithm)
        else
            if digits is not nothing then
                set of_h_digits to _of_require_digits(digits)
            end
            set of_h_algorithm to _of_merge_algorithm(nothing, algorithm)
        end
        set of_h_secret to _of_secret_bytes(secret)
        give back _of_hotp_with_secret_bytes(of_h_secret, counter, of_h_digits, of_h_algorithm)
    end

    to hotp_code(secret, counter, digits, algorithm)
        give back hotp(secret, counter, digits, algorithm)
    end

    to totp(secret, timestamp, period, digits, t0, algorithm)
        set of_t_timestamp to {present: no, value: nothing}
        set of_t_period to {present: no, value: nothing}
        set of_t_digits to {present: no, value: nothing}
        set of_t_t0 to {present: no, value: nothing}
        set of_t_algorithm_option to nothing
        if timestamp is not nothing and not is_record(timestamp) then
            set of_t_timestamp to {present: yes, value: timestamp}
        end
        if period is not nothing and not is_record(period) then
            set of_t_period to {present: yes, value: period}
        end
        if digits is not nothing then
            set of_t_digits to {present: yes, value: digits}
            if is_record(digits) then
                _of_check_known_keys(digits, ["digits", "algorithm", "algo"], "totp digits options")
                set of_t_digits_algorithm to _of_record_algorithm(digits)
                if of_t_digits_algorithm is not nothing then
                    if of_t_algorithm_option is not nothing and of_t_algorithm_option is not of_t_digits_algorithm then
                        _of_fail("totp digits and other algorithm options conflict")
                    end
                    set of_t_algorithm_option to of_t_digits_algorithm
                end
            end
        end
        if t0 is not nothing then
            set of_t_t0 to {present: yes, value: t0}
        end
        if is_record(timestamp) then
            set of_t_timestamp_options to _of_totp_record_options(timestamp, "totp timestamp options")
            set of_t_timestamp to _of_merge_present_option(of_t_timestamp.value, of_t_timestamp.present, of_t_timestamp_options.timestamp, of_t_timestamp_options.timestamp_present, "totp timestamp")
            set of_t_period to _of_merge_present_option(of_t_period.value, of_t_period.present, of_t_timestamp_options.period, of_t_timestamp_options.period_present, "totp period")
            set of_t_digits to _of_merge_present_option(of_t_digits.value, of_t_digits.present, of_t_timestamp_options.digits, of_t_timestamp_options.digits_present, "totp digits")
            set of_t_t0 to _of_merge_present_option(of_t_t0.value, of_t_t0.present, of_t_timestamp_options.t0, of_t_timestamp_options.t0_present, "totp t0")
            if of_t_timestamp_options.algorithm is not nothing then
                if of_t_algorithm_option is not nothing and of_t_algorithm_option is not of_t_timestamp_options.algorithm then
                    _of_fail("totp timestamp and other algorithm options conflict")
                end
                set of_t_algorithm_option to of_t_timestamp_options.algorithm
            end
        end
        if is_record(period) then
            set of_t_period_options to _of_totp_record_options(period, "totp period options")
            set of_t_timestamp to _of_merge_present_option(of_t_timestamp.value, of_t_timestamp.present, of_t_period_options.timestamp, of_t_period_options.timestamp_present, "totp timestamp")
            set of_t_period to _of_merge_present_option(of_t_period.value, of_t_period.present, of_t_period_options.period, of_t_period_options.period_present, "totp period")
            set of_t_digits to _of_merge_present_option(of_t_digits.value, of_t_digits.present, of_t_period_options.digits, of_t_period_options.digits_present, "totp digits")
            set of_t_t0 to _of_merge_present_option(of_t_t0.value, of_t_t0.present, of_t_period_options.t0, of_t_period_options.t0_present, "totp t0")
            if of_t_period_options.algorithm is not nothing then
                if of_t_algorithm_option is not nothing and of_t_algorithm_option is not of_t_period_options.algorithm then
                    _of_fail("totp algorithm options conflict")
                end
                set of_t_algorithm_option to of_t_period_options.algorithm
            end
        end
        if not of_t_timestamp.present or of_t_timestamp.value is nothing then
            _of_fail("timestamp is required for TOTP")
        end
        set of_t_algorithm to _of_merge_algorithm(of_t_algorithm_option, algorithm)
        set of_t_counter to counter_steps(of_t_timestamp.value, of_t_period.value, of_t_t0.value)
        give back hotp(secret, of_t_counter, of_t_digits.value, of_t_algorithm)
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
            _of_check_text_bytes_only(code, "code", _of_max_code_characters)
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
            if of_vc_value > 9007199254740991 then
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
        set of_vwc_index to 0
        while of_vwc_index < length(expected)
            set of_vwc_entry to expected[of_vwc_index]
            if not (is_text(of_vwc_entry) or is_number(of_vwc_entry)) then
                _of_fail("batch codes must contain only numbers or digit strings")
            end
            set of_vwc_index to of_vwc_index + 1
        end
        set of_vwc_code to _of_verification_code(code, digits)
        if of_vwc_code is nothing then
            give back no
        end
        set of_vwc_matched to no
        set of_vwc_index to 0
        while of_vwc_index < length(expected)
            set of_vwc_expected to _of_verification_code(expected[of_vwc_index], digits)
            if of_vwc_expected is not nothing then
                if _of_constant_time_equal(of_vwc_code, of_vwc_expected, digits) then
                    set of_vwc_matched to yes
                end
            end
            set of_vwc_index to of_vwc_index + 1
        end
        give back of_vwc_matched
    end

    to _of_resolve_verify_options(window, digits, algorithm, caller_label)
        set of_rvo_window to 1
        set of_rvo_digits to 6
        set of_rvo_algorithm to "SHA1"
        set of_rvo_period to nothing
        set of_rvo_t0 to nothing
        set of_rvo_last_used to nothing
        if is_record(window) then
            if digits is not nothing or algorithm is not nothing then
                _of_fail(caller_label + " options record cannot be combined with positional digits or algorithm")
            end
            set of_rvo_options to window
            _of_check_known_keys(of_rvo_options, ["window", "digits", "algorithm", "algo", "period", "t0", "last_used_counter"], caller_label + " options")
            if "window" is in keys(of_rvo_options) then
                set of_rvo_window to _of_require_window(of_rvo_options.window)
            end
            if "digits" is in keys(of_rvo_options) then
                set of_rvo_digits to _of_require_digits(of_rvo_options.digits)
            end
            set of_rvo_record_algorithm to _of_record_algorithm(of_rvo_options)
            if of_rvo_record_algorithm is not nothing then
                set of_rvo_algorithm to of_rvo_record_algorithm
            end
            if "period" is in keys(of_rvo_options) then
                set of_rvo_period to _of_require_period(of_rvo_options.period)
            end
            if "t0" is in keys(of_rvo_options) then
                set of_rvo_t0 to _of_require_counter(of_rvo_options.t0, "t0")
            end
            if "last_used_counter" is in keys(of_rvo_options) then
                set of_rvo_last_used to _of_require_counter(of_rvo_options.last_used_counter, "last_used_counter")
            end
        else
            if window is not nothing then
                set of_rvo_window to _of_require_window(window)
            end
            if digits is not nothing then
                set of_rvo_digits to _of_require_digits(digits)
            end
            if algorithm is not nothing then
                set of_rvo_algorithm to _of_normalize_algorithm(algorithm)
            end
        end
        give back {window: of_rvo_window, digits: of_rvo_digits, algorithm: of_rvo_algorithm, period: of_rvo_period, t0: of_rvo_t0, last_used_counter: of_rvo_last_used}
    end

    to _of_verify_window_offset(secret, code, counter, window, digits, algorithm, last_used_counter)
        set of_vwo_digits to _of_require_digits(digits)
        set of_vwo_algorithm to _of_normalize_algorithm(algorithm)
        set of_vwo_window to _of_require_window(window)
        set of_vwo_counter to _of_require_counter(counter, "counter")
        set of_vwo_last_used to nothing
        if last_used_counter is not nothing then
            set of_vwo_last_used to _of_require_counter(last_used_counter, "last_used_counter")
        end
        // Validate and resolve the secret before normalizing the submitted
        // code so an empty or malformed secret can never be masked by a
        // wrong-length code returning a plain verification miss.
        set of_vwo_secret_bytes to _of_secret_bytes(secret)
        if length(of_vwo_secret_bytes) is 0 then
            _of_fail("secret must not decode to an empty key")
        end
        set of_vwo_code to _of_verification_code(code, of_vwo_digits)
        if of_vwo_code is nothing then
            give back nothing
        end
        // Resolve the HMAC key schedule once; scanning the whole
        // window must not reparse the secret on every offset.
        set of_vwo_state to _of_hmac_key_state(of_vwo_secret_bytes, of_vwo_algorithm)
        set of_vwo_matched to nothing
        set of_vwo_offset to -of_vwo_window
        while of_vwo_offset <= of_vwo_window
            set of_vwo_candidate to of_vwo_counter + of_vwo_offset
            if of_vwo_candidate >= 0 and of_vwo_candidate <= 9007199254740991 then
                set of_vwo_expected to _of_hotp_with_key_state(of_vwo_state, of_vwo_candidate, of_vwo_digits)
                if _of_constant_time_equal(of_vwo_code, of_vwo_expected, of_vwo_digits) then
                    // Consume the highest matching counter in the window so a
                    // code that collides across multiple counters cannot be
                    // replayed by advancing one match per call.
                    if of_vwo_last_used is nothing then
                        set of_vwo_matched to of_vwo_offset
                    else if of_vwo_candidate > of_vwo_last_used then
                        set of_vwo_matched to of_vwo_offset
                    end
                end
            end
            set of_vwo_offset to of_vwo_offset + 1
        end
        give back of_vwo_matched
    end

    to _of_check_verify_counter_options(counter, period, t0, caller_label)
        if period is nothing and t0 is nothing then
            give back nothing
        end
        set of_cvco_timestamp_style to no
        if is_record(counter) then
            // Probe only fixed field names; never materialize keys() on an
            // untrusted record before its allowlist has been validated.
            set of_cvco_has_direct to no
            set of_cvco_has_timestamp to no
            set of_cvco_probe_keys to ["counter", "step", "timestamp", "time", "unix"]
            set of_cvco_probe_index to 0
            while of_cvco_probe_index < length(of_cvco_probe_keys)
                set of_cvco_probe_key to of_cvco_probe_keys[of_cvco_probe_index]
                set of_cvco_probe_found to no
                try
                    set of_cvco_probe_value to collections.field(counter, of_cvco_probe_key)
                    set of_cvco_probe_found to yes
                catch error
                    set of_cvco_probe_found to no
                end
                if of_cvco_probe_found then
                    if of_cvco_probe_key is "counter" or of_cvco_probe_key is "step" then
                        set of_cvco_has_direct to yes
                    else
                        set of_cvco_has_timestamp to yes
                    end
                end
                set of_cvco_probe_index to of_cvco_probe_index + 1
            end
            if not of_cvco_has_direct and of_cvco_has_timestamp then
                set of_cvco_timestamp_style to yes
            end
        end
        if not of_cvco_timestamp_style then
            _of_fail(caller_label + " period and t0 options require a timestamp-style counter record")
        end
    end

    to _of_resolve_counter(counter, period, t0)
        set of_rc_counter to counter
        if is_record(counter) then
            _of_check_known_keys(counter, ["counter", "step", "period", "t0", "start", "timestamp", "time", "unix"], "counter options")
            set of_rc_keys to keys(counter)
            if "counter" is in of_rc_keys and "step" is in of_rc_keys then
                _of_fail("counter record must not contain both counter and step")
            end
            set of_rc_direct_present to ("counter" is in of_rc_keys) or ("step" is in of_rc_keys)
            set of_rc_time_present to no
            set of_rc_time_keys to ["timestamp", "time", "unix", "period", "t0", "start"]
            set of_rc_time_index to 0
            while of_rc_time_index < length(of_rc_time_keys)
                if of_rc_time_keys[of_rc_time_index] is in of_rc_keys then
                    set of_rc_time_present to yes
                end
                set of_rc_time_index to of_rc_time_index + 1
            end
            if of_rc_direct_present and of_rc_time_present then
                _of_fail("counter record must not mix counter or step with timestamp, time, unix, period, t0, or start")
            end
            if "counter" is in of_rc_keys then
                set of_rc_counter to counter.counter
            else if "step" is in of_rc_keys then
                set of_rc_counter to counter.step
            else
                set of_rc_counter to counter_steps(counter, period, t0)
            end
        end
        if is_text(of_rc_counter) then
            set of_rc_counter to _of_parse_decimal_integer(trim(of_rc_counter), "counter")
        end
        give back _of_require_counter(of_rc_counter, "counter")
    end

    to verify_window(secret, code, counter, window, digits, algorithm)
        if is_record(secret) then
            _of_fail("verify_window secret must be text or a list of byte values")
        end
        if is_record(code) or is_list(code) then
            _of_fail("verify_window requires a single code; use verify_window_codes for batch code lists")
        end
        if not (is_text(secret) or is_list(secret)) then
            _of_fail("verify_window secret must be text or a list of byte values")
        end
        if not (is_text(code) or is_number(code)) then
            _of_fail("verify_window code must be text or a number")
        end
        set of_vw_options to _of_resolve_verify_options(window, digits, algorithm, "verify_window")
        _of_check_verify_counter_options(counter, of_vw_options.period, of_vw_options.t0, "verify_window")
        set of_vw_counter to _of_resolve_counter(counter, of_vw_options.period, of_vw_options.t0)
        if _of_verify_window_offset(secret, code, of_vw_counter, of_vw_options.window, of_vw_options.digits, of_vw_options.algorithm, of_vw_options.last_used_counter) is nothing then
            give back no
        end
        give back yes
    end

    to verify_window_detail(secret, code, counter, window, digits, algorithm)
        if is_record(secret) then
            _of_fail("verify_window_detail secret must be text or a list of byte values")
        end
        if is_record(code) or is_list(code) then
            _of_fail("verify_window_detail requires a single code")
        end
        if not (is_text(secret) or is_list(secret)) then
            _of_fail("verify_window_detail secret must be text or a list of byte values")
        end
        if not (is_text(code) or is_number(code)) then
            _of_fail("verify_window_detail code must be text or a number")
        end
        set of_vwd_options to _of_resolve_verify_options(window, digits, algorithm, "verify_window_detail")
        _of_check_verify_counter_options(counter, of_vwd_options.period, of_vwd_options.t0, "verify_window_detail")
        set of_vwd_counter to _of_resolve_counter(counter, of_vwd_options.period, of_vwd_options.t0)
        set of_vwd_offset to _of_verify_window_offset(secret, code, of_vwd_counter, of_vwd_options.window, of_vwd_options.digits, of_vwd_options.algorithm, of_vwd_options.last_used_counter)
        if of_vwd_offset is nothing then
            give back {valid: no, offset: nothing, counter: nothing, next_counter: of_vwd_options.last_used_counter}
        end
        set of_vwd_matched to of_vwd_counter + of_vwd_offset
        give back {valid: yes, offset: of_vwd_offset, counter: of_vwd_matched, next_counter: of_vwd_matched}
    end

    to verify_window_once(secret, code, counter, last_used_counter, window, digits, algorithm)
        if is_record(secret) then
            _of_fail("verify_window_once secret must be text or a list of byte values")
        end
        if is_record(code) or is_list(code) then
            _of_fail("verify_window_once requires a single code")
        end
        if not (is_text(secret) or is_list(secret)) then
            _of_fail("verify_window_once secret must be text or a list of byte values")
        end
        if not (is_text(code) or is_number(code)) then
            _of_fail("verify_window_once code must be text or a number")
        end
        set of_vwo_once_options to _of_resolve_verify_options(window, digits, algorithm, "verify_window_once")
        set of_vwo_once_last_used to nothing
        if last_used_counter is not nothing then
            set of_vwo_once_last_used to _of_require_counter(last_used_counter, "last_used_counter")
        end
        if of_vwo_once_options.last_used_counter is not nothing then
            if of_vwo_once_last_used is not nothing and of_vwo_once_last_used is not of_vwo_once_options.last_used_counter then
                _of_fail("last_used_counter and options last_used_counter conflict")
            end
            set of_vwo_once_last_used to of_vwo_once_options.last_used_counter
        end
        _of_check_verify_counter_options(counter, of_vwo_once_options.period, of_vwo_once_options.t0, "verify_window_once")
        set of_vwo_once_counter to _of_resolve_counter(counter, of_vwo_once_options.period, of_vwo_once_options.t0)
        set of_vwo_once_offset to _of_verify_window_offset(secret, code, of_vwo_once_counter, of_vwo_once_options.window, of_vwo_once_options.digits, of_vwo_once_options.algorithm, of_vwo_once_last_used)
        if of_vwo_once_offset is nothing then
            give back {valid: no, offset: nothing, counter: nothing, next_counter: of_vwo_once_last_used}
        end
        set of_vwo_once_matched to of_vwo_once_counter + of_vwo_once_offset
        give back {valid: yes, offset: of_vwo_once_offset, counter: of_vwo_once_matched, next_counter: of_vwo_once_matched}
    end

    to verify_window_codes(code, expected_codes, counter, options, digits, algorithm)
        if not is_list(expected_codes) then
            _of_fail("expected codes must be a list")
        end
        if length(expected_codes) > _of_max_batch_code_length then
            _of_fail("batch code list must not exceed " + to_text(_of_max_batch_code_length) + " codes")
        end
        if counter is not nothing then
            set of_vwc_counter to _of_require_counter(counter, "batch verification counter")
            if of_vwc_counter is not 0 then
                _of_fail("batch code verification does not support a non-zero counter")
            end
        end
        set of_vwc_digits to 6
        if is_record(options) then
            if digits is not nothing or algorithm is not nothing then
                _of_fail("batch code verification options record cannot be combined with positional digits or algorithm")
            end
            _of_check_known_keys(options, ["digits", "algorithm", "algo", "window", "period", "t0", "last_used_counter"], "batch code verification options")
            set of_vwc_keys to keys(options)
            if "algorithm" is in of_vwc_keys or "algo" is in of_vwc_keys then
                _of_fail("batch code verification does not support algorithm options")
            end
            if "window" is in of_vwc_keys or "period" is in of_vwc_keys or "t0" is in of_vwc_keys or "last_used_counter" is in of_vwc_keys then
                _of_fail("batch code verification does not support window, period, t0, or last_used_counter options")
            end
            if "digits" is in of_vwc_keys then
                set of_vwc_digits to _of_require_digits(options.digits)
            end
        else
            if options is not nothing then
                _of_fail("batch code verification does not support a numeric window argument")
            end
            if digits is not nothing then
                set of_vwc_digits to _of_require_digits(digits)
            end
            if algorithm is not nothing then
                _of_fail("batch code verification does not support an algorithm argument")
            end
        end
        give back _of_verify_window_codes(code, expected_codes, of_vwc_digits)
    end

    to verify_codes(code, expected_codes, counter, options, digits, algorithm)
        give back verify_window_codes(code, expected_codes, counter, options, digits, algorithm)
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
        _of_check_text_bytes_only(value, "URI component", _of_max_uri_component_characters)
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
        _of_check_text_bytes_only(value, "URI component", _of_max_uri_characters)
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
        _of_check_text_bytes_only(value, "URI query", _of_max_uri_characters)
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

    to _of_check_period_uri_prefix(prefix)
        if not starts_with(lowercase(prefix), "otpauth://") then
            _of_fail("period URI scheme must be otpauth://")
        end
        if length(prefix) <= 10 then
            _of_fail("period URI must contain a host and path")
        end
    end

    to _of_query_period(query)
        if length(query) > _of_max_uri_characters then
            _of_fail("URI query must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        _of_check_text_bytes_only(query, "URI query", _of_max_uri_characters)
        if length(query) is 0 then
            give back nothing
        end
        set of_qp_pairs to split(query, "&")
        set of_qp_index to 0
        set of_qp_found to no
        set of_qp_period to nothing
        while of_qp_index < length(of_qp_pairs)
            set of_qp_pair to of_qp_pairs[of_qp_index]
            if length(of_qp_pair) is 0 then
                _of_fail("URI query contains an empty parameter")
            end
            set of_qp_equals to text.index_of(of_qp_pair, "=")
            if of_qp_equals is not nothing then
                set of_qp_key to text.slice(of_qp_pair, 0, of_qp_equals)
                set of_qp_value to text.slice(of_qp_pair, of_qp_equals + 1, length(of_qp_pair) - of_qp_equals - 1)
                set of_qp_normalized_key to _of_query_key(of_qp_key)
                if of_qp_normalized_key is not nothing then
                    if length(of_qp_normalized_key) is 0 then
                        _of_fail("URI query parameter key must not be empty")
                    end
                    if of_qp_normalized_key is "period" then
                        if of_qp_found then
                            _of_fail("URI query contains duplicate period parameter")
                        end
                        set of_qp_found to yes
                        set of_qp_period to _of_digits_from_bytes(_of_uri_decode_bytes(of_qp_value))
                    end
                end
            else
                set of_qp_normalized_bare to _of_query_key(of_qp_pair)
                if of_qp_normalized_bare is not nothing then
                    if length(of_qp_normalized_bare) is 0 then
                        _of_fail("URI query parameter key must not be empty")
                    end
                    if of_qp_normalized_bare is "period" then
                        _of_fail("URI query period parameter must have a value")
                    end
                end
            end
            set of_qp_index to of_qp_index + 1
        end
        if of_qp_found then
            give back of_qp_period
        end
        give back nothing
    end

    to _of_period_from_text(value, default_period)
        if length(value) > _of_max_uri_characters then
            _of_fail("period URI must not exceed " + to_text(_of_max_uri_characters) + " characters")
        end
        _of_check_text_bytes_only(value, "period URI", _of_max_uri_characters)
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
            set of_pft_prefix to text.slice(of_pft_effective, 0, of_pft_question)
            if length(of_pft_prefix) > 0 then
                if text.index_of(of_pft_prefix, "://") is nothing then
                    _of_fail("period URI scheme must be otpauth://")
                end
                _of_check_period_uri_prefix(of_pft_prefix)
            end
            set of_pft_query to text.slice(of_pft_effective, of_pft_question + 1, length(of_pft_effective) - of_pft_question - 1)
            set of_pft_period to _of_query_period(of_pft_query)
            if of_pft_period is nothing then
                give back default_period
            end
            give back of_pft_period
        end
        if text.index_of(of_pft_effective, "://") is not nothing then
            _of_check_period_uri_prefix(of_pft_effective)
            give back default_period
        end
        if text.index_of(of_pft_effective, "=") is not nothing then
            set of_pft_period to _of_query_period(of_pft_effective)
            if of_pft_period is nothing then
                _of_fail("period query must contain a period parameter")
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
            _of_check_known_keys(uri, ["period", "uri", "otpauth_uri", "query"], "period options")
            set of_pp_keys to keys(uri)
            set of_pp_merged to {present: no, value: nothing}
            if "period" is in of_pp_keys then
                set of_pp_candidate to _of_require_period(uri.period)
                set of_pp_merged to _of_merge_present_option(of_pp_merged.value, of_pp_merged.present, of_pp_candidate, yes, "period")
            end
            if "uri" is in of_pp_keys then
                if not is_text(uri.uri) then
                    _of_fail("period uri must be text")
                end
                set of_pp_candidate to _of_require_period(_of_period_from_text(uri.uri, of_pp_default))
                set of_pp_merged to _of_merge_present_option(of_pp_merged.value, of_pp_merged.present, of_pp_candidate, yes, "period")
            end
            if "otpauth_uri" is in of_pp_keys then
                if not is_text(uri.otpauth_uri) then
                    _of_fail("period otpauth_uri must be text")
                end
                set of_pp_candidate to _of_require_period(_of_period_from_text(uri.otpauth_uri, of_pp_default))
                set of_pp_merged to _of_merge_present_option(of_pp_merged.value, of_pp_merged.present, of_pp_candidate, yes, "period")
            end
            if "query" is in of_pp_keys then
                if not is_text(uri.query) then
                    _of_fail("period query must be text")
                end
                set of_pp_query_period to _of_query_period(_of_clean_query(uri.query))
                set of_pp_candidate to of_pp_default
                if of_pp_query_period is not nothing then
                    set of_pp_candidate to _of_require_period(of_pp_query_period)
                end
                set of_pp_merged to _of_merge_present_option(of_pp_merged.value, of_pp_merged.present, of_pp_candidate, yes, "period")
            end
            if not of_pp_merged.present then
                _of_fail("period record must contain period, uri, otpauth_uri, or query")
            end
            give back of_pp_merged.value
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
        _of_check_text_bytes_only(of_pp_input, "period URI", _of_max_uri_characters)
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

    to _of_resolve_record_alias(options, names, label)
        set of_rra_present to no
        set of_rra_result to nothing
        set of_rra_index to 0
        while of_rra_index < length(names)
            set of_rra_name to names[of_rra_index]
            set of_rra_found to no
            set of_rra_candidate to nothing
            try
                set of_rra_candidate to collections.field(options, of_rra_name)
                set of_rra_found to yes
            catch error
                set of_rra_found to no
            end
            if of_rra_found then
                if of_rra_present and of_rra_candidate is not of_rra_result then
                    _of_fail(label + " options conflict (" + names[0] + " and " + of_rra_name + ")")
                end
                set of_rra_result to of_rra_candidate
                set of_rra_present to yes
            end
            set of_rra_index to of_rra_index + 1
        end
        give back {present: of_rra_present, value: of_rra_result}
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
        _of_check_text_bytes_only(of_lb_account, "account label", _of_max_label_characters)
        if of_lb_issuer is not nothing then
            if not is_text(of_lb_issuer) then
                _of_fail("issuer must be text")
            end
            if length(of_lb_issuer) > _of_max_label_characters then
                _of_fail("issuer label must not exceed " + to_text(_of_max_label_characters) + " characters")
            end
            _of_check_text_bytes_only(of_lb_issuer, "issuer label", _of_max_label_characters)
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
            // Without an explicit issuer, encode any colon as %3A so a
            // caller-supplied account cannot spoof an issuer label prefix.
            give back _of_uri_encode(of_lb_account)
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
        set of_ou_options to nothing
        set of_ou_allowed_keys to ["secret", "issuer", "account", "name", "label", "type", "kind", "algorithm", "algo", "digits", "period", "counter"]
        if is_record(secret) then
            if account is not nothing or issuer is not nothing or options is not nothing then
                _of_fail("otpauth record cannot be combined with positional account, issuer, or options")
            end
            set of_ou_record to secret
            _of_check_known_keys(of_ou_record, of_ou_allowed_keys, "otpauth record")
            if not ("secret" is in keys(of_ou_record)) then
                _of_fail("otpauth record must contain secret")
            end
            set of_ou_secret to of_ou_record.secret
            set of_ou_account to nothing
            set of_ou_issuer to nothing
            set of_ou_options to of_ou_record
        else
            set of_ou_option_records to 0
            if is_record(account) then
                set of_ou_options to account
                set of_ou_account to nothing
                set of_ou_option_records to of_ou_option_records + 1
            end
            if is_record(issuer) then
                set of_ou_options to issuer
                set of_ou_issuer to nothing
                set of_ou_option_records to of_ou_option_records + 1
            end
            if options is not nothing then
                if not is_record(options) then
                    _of_fail("otpauth options must be a record")
                end
                set of_ou_options to options
                set of_ou_option_records to of_ou_option_records + 1
            end
            if of_ou_option_records > 1 then
                _of_fail("otpauth options record cannot be supplied in multiple arguments")
            end
            if is_record(of_ou_options) then
                _of_check_known_keys(of_ou_options, of_ou_allowed_keys, "otpauth options")
            end
        end
        set of_ou_type to "totp"
        set of_ou_algorithm to "SHA1"
        set of_ou_digits to 6
        set of_ou_period to 30
        set of_ou_counter to 0
        set of_ou_period_present to no
        set of_ou_counter_present to no
        if is_record(of_ou_options) then
            set of_ou_options_keys to keys(of_ou_options)
            if "secret" is in of_ou_options_keys then
                if of_ou_options.secret is not of_ou_secret then
                    _of_fail("otpauth secret options conflict")
                end
            end
            set of_ou_type_candidate to nothing
            set of_ou_type_present to no
            if "type" is in of_ou_options_keys then
                if not is_text(of_ou_options.type) then
                    _of_fail("otpauth type must be text")
                end
                _of_check_text_bytes_only(of_ou_options.type, "otpauth type", _of_max_algorithm_characters)
                set of_ou_type_candidate to lowercase(trim(of_ou_options.type))
                set of_ou_type_present to yes
            end
            if "kind" is in of_ou_options_keys then
                if not is_text(of_ou_options.kind) then
                    _of_fail("otpauth type must be text")
                end
                _of_check_text_bytes_only(of_ou_options.kind, "otpauth type", _of_max_algorithm_characters)
                set of_ou_kind_candidate to lowercase(trim(of_ou_options.kind))
                if of_ou_type_present and of_ou_type_candidate is not of_ou_kind_candidate then
                    _of_fail("otpauth type and kind options conflict")
                end
                set of_ou_type_candidate to of_ou_kind_candidate
                set of_ou_type_present to yes
            end
            if of_ou_type_present then
                set of_ou_type to of_ou_type_candidate
            end
            set of_ou_record_algorithm to _of_record_algorithm(of_ou_options)
            if of_ou_record_algorithm is not nothing then
                set of_ou_algorithm to of_ou_record_algorithm
            end
            if "digits" is in of_ou_options_keys then
                set of_ou_digits to _of_require_digits(of_ou_options.digits)
            end
            if "period" is in of_ou_options_keys then
                set of_ou_period to _of_require_period(of_ou_options.period)
                set of_ou_period_present to yes
            end
            if "counter" is in of_ou_options_keys then
                set of_ou_counter to _of_require_counter(of_ou_options.counter, "counter")
                set of_ou_counter_present to yes
            end
            set of_ou_account_alias to _of_resolve_record_alias(of_ou_options, ["account", "name", "label"], "otpauth account")
            if of_ou_account_alias.present then
                if of_ou_account is not nothing and of_ou_account is not of_ou_account_alias.value then
                    _of_fail("otpauth account options conflict")
                end
                set of_ou_account to of_ou_account_alias.value
            end
            if "issuer" is in of_ou_options_keys then
                if of_ou_issuer is not nothing and of_ou_issuer is not of_ou_options.issuer then
                    _of_fail("otpauth issuer options conflict")
                end
                set of_ou_issuer to of_ou_options.issuer
            end
        end
        if of_ou_type is not "totp" and of_ou_type is not "hotp" then
            _of_fail("otpauth type must be totp or hotp")
        end
        if of_ou_period_present and of_ou_type is "hotp" then
            _of_fail("otpauth hotp options do not support period")
        end
        if of_ou_counter_present and of_ou_type is "totp" then
            _of_fail("otpauth totp options do not support counter")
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

    export format_code, counter_steps, hotp, hotp_code, totp, totp_code
    export verify_window, verify_window_detail, verify_window_once, verify_window_codes, verify_codes
    export parse_period, otpauth_uri, generate_otpauth_uri, totp_counter, counter_within_window
    export base32_encode, base32_decode, sha1, hmac_sha1, hmac_sha256, hmac_sha512, dynamic_truncate
end
