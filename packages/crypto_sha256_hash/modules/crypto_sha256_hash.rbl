module crypto_sha256_hash
    set _csh_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _csh_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    set _csh_pow2s to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _csh_max_input to 4096
    set _csh_max_hmac_input to 4160
    set _csh_max_state_length to 2305843009213693952
    set _csh_xor4_table_cache to []
    to _csh_fail(reason)
        assert(no, "crypto_sha256_hash: " + reason)
    end
    to _csh_xor4(left, right)
        set csh_x4_left to left
        set csh_x4_right to right
        set csh_x4_result to 0
        set csh_x4_place to 1
        set csh_x4_step to 0
        while csh_x4_step < 4
            if csh_x4_left % 2 is not csh_x4_right % 2 then
                set csh_x4_result to csh_x4_result + csh_x4_place
            end
            set csh_x4_left to math.floor(csh_x4_left / 2)
            set csh_x4_right to math.floor(csh_x4_right / 2)
            set csh_x4_place to csh_x4_place * 2
            set csh_x4_step to csh_x4_step + 1
        end
        give back csh_x4_result
    end
    to _csh_xor4_table()
        if length(_csh_xor4_table_cache) is 0 then
            set csh_xt_table to []
            set csh_xt_left to 0
            while csh_xt_left < 16
                set csh_xt_right to 0
                while csh_xt_right < 16
                    set csh_xt_table to push(csh_xt_table, _csh_xor4(csh_xt_left, csh_xt_right))
                    set csh_xt_right to csh_xt_right + 1
                end
                set csh_xt_left to csh_xt_left + 1
            end
            set _csh_xor4_table_cache to csh_xt_table
        end
        give back _csh_xor4_table_cache
    end
    to _csh_xor8(left, right)
        set csh_x8_table to _csh_xor4_table()
        set csh_x8_high to csh_x8_table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set csh_x8_low to csh_x8_table[left % 16 * 16 + right % 16]
        give back csh_x8_high * 16 + csh_x8_low
    end
    to _csh_xor32(left, right)
        set csh_x32_left to left
        set csh_x32_right to right
        set csh_x32_result to 0
        set csh_x32_place to 1
        set csh_x32_step to 0
        while csh_x32_step < 4
            set csh_x32_result to csh_x32_result + _csh_xor8(csh_x32_left % 256, csh_x32_right % 256) * csh_x32_place
            set csh_x32_left to math.floor(csh_x32_left / 256)
            set csh_x32_right to math.floor(csh_x32_right / 256)
            set csh_x32_place to csh_x32_place * 256
            set csh_x32_step to csh_x32_step + 1
        end
        give back csh_x32_result
    end
    to _csh_and32(left, right)
        give back math.floor((left + right - _csh_xor32(left, right)) / 2)
    end
    to _csh_add32(left, right)
        give back (left + right) % 4294967296
    end
    to _csh_rotr(value, count)
        if count is 0 then
            give back value
        end
        set csh_r_divisor to _csh_pow2s[count]
        set csh_r_multiplier to _csh_pow2s[32 - count]
        give back math.floor(value / csh_r_divisor) + value % csh_r_divisor * csh_r_multiplier
    end
    to _csh_ch(x, y, z)
        give back _csh_xor32(z, _csh_and32(x, _csh_xor32(y, z)))
    end
    to _csh_maj(x, y, z)
        give back _csh_xor32(_csh_and32(x, y), _csh_and32(z, _csh_xor32(x, y)))
    end
    to _csh_big_sigma0(value)
        give back _csh_xor32(_csh_xor32(_csh_rotr(value, 2), _csh_rotr(value, 13)), _csh_rotr(value, 22))
    end
    to _csh_big_sigma1(value)
        give back _csh_xor32(_csh_xor32(_csh_rotr(value, 6), _csh_rotr(value, 11)), _csh_rotr(value, 25))
    end
    to _csh_small_sigma0(value)
        give back _csh_xor32(_csh_xor32(_csh_rotr(value, 7), _csh_rotr(value, 18)), math.floor(value / 8))
    end
    to _csh_small_sigma1(value)
        give back _csh_xor32(_csh_xor32(_csh_rotr(value, 17), _csh_rotr(value, 19)), math.floor(value / 1024))
    end
    to _csh_is_byte(value)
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
    to _csh_to_bytes(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _csh_fail("data must be text or a list of byte values")
        end
        set csh_tb_bytes to []
        set csh_tb_index to 0
        while csh_tb_index < length(value)
            set csh_tb_item to value[csh_tb_index]
            if not _csh_is_byte(csh_tb_item) then
                _csh_fail("byte at index " + to_text(csh_tb_index) + " must be a whole number between 0 and 255")
            end
            set csh_tb_bytes to push(csh_tb_bytes, csh_tb_item)
            set csh_tb_index to csh_tb_index + 1
        end
        give back csh_tb_bytes
    end
    to _csh_data_ok(value)
        if is_text(value) then
            give back yes
        end
        if not is_list(value) then
            give back no
        end
        if length(value) > _csh_max_input then
            give back no
        end
        set csh_do_index to 0
        while csh_do_index < length(value)
            if not _csh_is_byte(value[csh_do_index]) then
                give back no
            end
            set csh_do_index to csh_do_index + 1
        end
        give back yes
    end
    to _csh_read32(data, offset)
        give back data[offset] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3]
    end
    to _csh_bytes32(value)
        set csh_b32_bytes to []
        set csh_b32_bytes to push(csh_b32_bytes, math.floor(value / 16777216) % 256)
        set csh_b32_bytes to push(csh_b32_bytes, math.floor(value / 65536) % 256)
        set csh_b32_bytes to push(csh_b32_bytes, math.floor(value / 256) % 256)
        set csh_b32_bytes to push(csh_b32_bytes, value % 256)
        give back csh_b32_bytes
    end
    to _csh_take_block(data, offset)
        set csh_tk_block to []
        set csh_tk_index to 0
        while csh_tk_index < 64
            set csh_tk_block to push(csh_tk_block, data[offset + csh_tk_index])
            set csh_tk_index to csh_tk_index + 1
        end
        give back csh_tk_block
    end
    to _csh_compress(initial, block)
        set csh_c_w to []
        set csh_c_index to 0
        while csh_c_index < 16
            set csh_c_w to push(csh_c_w, _csh_read32(block, csh_c_index * 4))
            set csh_c_index to csh_c_index + 1
        end
        while csh_c_index < 64
            set csh_c_s0 to _csh_small_sigma0(csh_c_w[csh_c_index - 15])
            set csh_c_s1 to _csh_small_sigma1(csh_c_w[csh_c_index - 2])
            set csh_c_next to _csh_add32(_csh_add32(csh_c_s1, csh_c_w[csh_c_index - 7]), _csh_add32(csh_c_s0, csh_c_w[csh_c_index - 16]))
            set csh_c_w to push(csh_c_w, csh_c_next)
            set csh_c_index to csh_c_index + 1
        end
        set csh_c_a to initial[0]
        set csh_c_b to initial[1]
        set csh_c_c to initial[2]
        set csh_c_d to initial[3]
        set csh_c_e to initial[4]
        set csh_c_f to initial[5]
        set csh_c_g to initial[6]
        set csh_c_h to initial[7]
        set csh_c_round to 0
        while csh_c_round < 64
            set csh_c_temp1 to _csh_add32(_csh_add32(_csh_add32(_csh_add32(csh_c_h, _csh_big_sigma1(csh_c_e)), _csh_ch(csh_c_e, csh_c_f, csh_c_g)), _csh_k[csh_c_round]), csh_c_w[csh_c_round])
            set csh_c_temp2 to _csh_add32(_csh_big_sigma0(csh_c_a), _csh_maj(csh_c_a, csh_c_b, csh_c_c))
            set csh_c_h to csh_c_g
            set csh_c_g to csh_c_f
            set csh_c_f to csh_c_e
            set csh_c_e to _csh_add32(csh_c_d, csh_c_temp1)
            set csh_c_d to csh_c_c
            set csh_c_c to csh_c_b
            set csh_c_b to csh_c_a
            set csh_c_a to _csh_add32(csh_c_temp1, csh_c_temp2)
            set csh_c_round to csh_c_round + 1
        end
        set csh_c_hash to []
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[0], csh_c_a))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[1], csh_c_b))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[2], csh_c_c))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[3], csh_c_d))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[4], csh_c_e))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[5], csh_c_f))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[6], csh_c_g))
        set csh_c_hash to push(csh_c_hash, _csh_add32(initial[7], csh_c_h))
        give back csh_c_hash
    end
    to _csh_is_uint32(value)
        if not is_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 4294967295 then
            give back no
        end
        give back yes
    end
    to _csh_hash_ok(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 8 then
            give back no
        end
        set csh_ho_index to 0
        while csh_ho_index < 8
            if not _csh_is_uint32(value[csh_ho_index]) then
                give back no
            end
            set csh_ho_index to csh_ho_index + 1
        end
        give back yes
    end
    to _csh_state_ok(state)
        if not is_record(state) then
            give back no
        end
        if not ("hash" is in keys(state)) or not ("buffer" is in keys(state)) or not ("length" is in keys(state)) then
            give back no
        end
        if not _csh_hash_ok(state.hash) then
            give back no
        end
        if not is_list(state.buffer) then
            give back no
        end
        if length(state.buffer) >= 64 then
            give back no
        end
        if not _csh_data_ok(state.buffer) then
            give back no
        end
        if not is_number(state.length) then
            give back no
        end
        if state.length is not math.floor(state.length) then
            give back no
        end
        if state.length < 0 then
            give back no
        end
        if state.length >= _csh_max_state_length then
            give back no
        end
        if state.length < length(state.buffer) then
            give back no
        end
        if state.length % 64 is not length(state.buffer) then
            give back no
        end
        give back yes
    end
    to _csh_state_guard(state)
        if state is nothing then
            give back sha256_init()
        end
        if not is_record(state) then
            _csh_fail("state must be a record returned by sha256_init or sha256_update")
        end
        if not ("hash" is in keys(state)) or not ("buffer" is in keys(state)) or not ("length" is in keys(state)) then
            _csh_fail("state is missing required fields")
        end
        if not _csh_state_ok(state) then
            _csh_fail("state contains an invalid hash, buffer, or length field")
        end
        give back {hash: state.hash, buffer: state.buffer, length: state.length}
    end
    to _csh_hash_bytes(hash)
        set csh_hb_bytes to []
        set csh_hb_index to 0
        while csh_hb_index < 8
            set csh_hb_part to _csh_bytes32(hash[csh_hb_index])
            set csh_hb_inner to 0
            while csh_hb_inner < 4
                set csh_hb_bytes to push(csh_hb_bytes, csh_hb_part[csh_hb_inner])
                set csh_hb_inner to csh_hb_inner + 1
            end
            set csh_hb_index to csh_hb_index + 1
        end
        give back csh_hb_bytes
    end
    to _csh_length_bytes(byte_length)
        set csh_lb_bits to byte_length * 8
        set csh_lb_high to math.floor(csh_lb_bits / 4294967296)
        set csh_lb_low to csh_lb_bits % 4294967296
        set csh_lb_bytes to _csh_bytes32(csh_lb_high)
        set csh_lb_tail to _csh_bytes32(csh_lb_low)
        set csh_lb_index to 0
        while csh_lb_index < 4
            set csh_lb_bytes to push(csh_lb_bytes, csh_lb_tail[csh_lb_index])
            set csh_lb_index to csh_lb_index + 1
        end
        give back csh_lb_bytes
    end
    to _csh_process_blocks(hash, data)
        set csh_pb_hash to hash
        set csh_pb_offset to 0
        while csh_pb_offset + 64 <= length(data)
            set csh_pb_hash to _csh_compress(csh_pb_hash, _csh_take_block(data, csh_pb_offset))
            set csh_pb_offset to csh_pb_offset + 64
        end
        give back {hash: csh_pb_hash, consumed: csh_pb_offset}
    end
    to sha256_init()
        give back {hash: _csh_h0, buffer: [], length: 0}
    end
    to _csh_update_bytes(state, incoming, max_total)
        if state.length + length(incoming) > max_total then
            _csh_fail("message exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
        end
        set csh_ub_buffer to chain(state.buffer, incoming)
        set csh_ub_processed to _csh_process_blocks(state.hash, csh_ub_buffer)
        set csh_ub_remaining to []
        set csh_ub_index to csh_ub_processed.consumed
        while csh_ub_index < length(csh_ub_buffer)
            set csh_ub_remaining to push(csh_ub_remaining, csh_ub_buffer[csh_ub_index])
            set csh_ub_index to csh_ub_index + 1
        end
        give back {hash: csh_ub_processed.hash, buffer: csh_ub_remaining, length: state.length + length(incoming)}
    end
    to _csh_update_checked(state, data, max_total)
        set csh_uc_state to _csh_state_guard(state)
        if is_text(data) or is_list(data) then
            if length(data) > _csh_max_input then
                _csh_fail("message exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
            end
        end
        set csh_uc_incoming to _csh_to_bytes(data)
        give back _csh_update_bytes(csh_uc_state, csh_uc_incoming, max_total)
    end
    to sha256_update(state, data)
        give back _csh_update_checked(state, data, _csh_max_input)
    end
    to sha256_final(state)
        set csh_f_state to _csh_state_guard(state)
        set csh_f_padding to [128]
        while (length(csh_f_state.buffer) + length(csh_f_padding)) % 64 is not 56
            set csh_f_padding to push(csh_f_padding, 0)
        end
        if csh_f_state.length + length(csh_f_padding) + 8 >= _csh_max_state_length then
            _csh_fail("message exceeds the maximum supported size for the 64-bit length field")
        end
        set csh_f_length_bytes to _csh_length_bytes(csh_f_state.length)
        set csh_f_index to 0
        while csh_f_index < length(csh_f_length_bytes)
            set csh_f_padding to push(csh_f_padding, csh_f_length_bytes[csh_f_index])
            set csh_f_index to csh_f_index + 1
        end
        set csh_f_data to chain(csh_f_state.buffer, csh_f_padding)
        set csh_f_processed to _csh_process_blocks(csh_f_state.hash, csh_f_data)
        give back _csh_hash_bytes(csh_f_processed.hash)
    end
    to sha256_digest(data)
        give back sha256_final(sha256_update(nothing, data))
    end
    to sha256_bytes(data)
        give back sha256_digest(data)
    end
    to sha256(data)
        give back hex.encode(sha256_digest(data))
    end
    to sha256_hex(data)
        give back sha256(data)
    end
    to _csh_hmac_prepare(key)
        if is_text(key) or is_list(key) then
            if length(key) > _csh_max_input then
                _csh_fail("key exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
            end
        end
        set csh_hp_key to _csh_to_bytes(key)
        if length(csh_hp_key) > _csh_max_input then
            _csh_fail("key exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
        end
        if length(csh_hp_key) > 64 then
            set csh_hp_key to sha256_digest(csh_hp_key)
        end
        while length(csh_hp_key) < 64
            set csh_hp_key to push(csh_hp_key, 0)
        end
        set csh_hp_inner_pad to []
        set csh_hp_outer_pad to []
        set csh_hp_index to 0
        while csh_hp_index < 64
            set csh_hp_inner_pad to push(csh_hp_inner_pad, _csh_xor8(csh_hp_key[csh_hp_index], 54))
            set csh_hp_outer_pad to push(csh_hp_outer_pad, _csh_xor8(csh_hp_key[csh_hp_index], 92))
            set csh_hp_index to csh_hp_index + 1
        end
        give back {inner_state: sha256_update(nothing, csh_hp_inner_pad), outer_state: sha256_update(nothing, csh_hp_outer_pad)}
    end
    to _csh_hmac_state_guard(state)
        if not is_record(state) then
            _csh_fail("hmac state must be a record returned by hmac_init or hmac_update")
        end
        if not ("inner_state" is in keys(state)) or not ("outer_state" is in keys(state)) then
            _csh_fail("hmac state is missing required fields")
        end
        if not _csh_state_ok(state.inner_state) then
            _csh_fail("hmac inner_state is not a valid sha256 state")
        end
        if not _csh_state_ok(state.outer_state) then
            _csh_fail("hmac outer_state is not a valid sha256 state")
        end
        give back state
    end
    to _csh_hmac_update(state, message)
        set csh_hu_state to _csh_hmac_state_guard(state)
        give back {inner_state: _csh_update_checked(csh_hu_state.inner_state, message, _csh_max_hmac_input), outer_state: csh_hu_state.outer_state}
    end
    to _csh_hmac_prepared(prepared, message)
        set csh_hd_state to _csh_hmac_update(prepared, message)
        set csh_hd_inner_digest to sha256_final(csh_hd_state.inner_state)
        give back sha256_final(sha256_update(csh_hd_state.outer_state, csh_hd_inner_digest))
    end
    to sha256_hmac_bytes(key, message)
        give back _csh_hmac_prepared(_csh_hmac_prepare(key), message)
    end
    to sha256_hmac(key, message)
        give back hex.encode(sha256_hmac_bytes(key, message))
    end
    to sha256_hmac_hex(key, message)
        give back sha256_hmac(key, message)
    end
    to hmac_sha256(key, message)
        give back sha256_hmac_bytes(key, message)
    end
    to hmac_init(key)
        give back _csh_hmac_prepare(key)
    end
    to hmac_update(state, message)
        give back _csh_hmac_update(state, message)
    end
    to hmac_final(state)
        give back _csh_hmac_prepared(state, [])
    end
    to hmac_final_hex(state)
        give back hex.encode(hmac_final(state))
    end
    to _csh_is_hex_text(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is not 64 then
            give back no
        end
        set csh_iht_index to 0
        while csh_iht_index < length(value)
            if text.index_of("0123456789abcdefABCDEF", text.slice(value, csh_iht_index, 1)) is nothing then
                give back no
            end
            set csh_iht_index to csh_iht_index + 1
        end
        give back yes
    end
    to _csh_tag_bytes(value)
        if _csh_is_hex_text(value) then
            give back hex.decode(value)
        end
        if is_list(value) then
            if length(value) is 32 then
                if _csh_data_ok(value) then
                    give back _csh_to_bytes(value)
                end
            end
        end
        give back nothing
    end
    to _csh_is_tag(value)
        if _csh_tag_bytes(value) is nothing then
            give back no
        end
        give back yes
    end
    to _csh_constant_compare(left, right)
        set csh_cc_left_length to length(left)
        set csh_cc_right_length to length(right)
        set csh_cc_length_delta to csh_cc_left_length - csh_cc_right_length
        set csh_cc_difference to csh_cc_length_delta * csh_cc_length_delta
        set csh_cc_longest to csh_cc_left_length
        if csh_cc_right_length > csh_cc_longest then
            set csh_cc_longest to csh_cc_right_length
        end
        set csh_cc_index to 0
        while csh_cc_index < csh_cc_longest
            set csh_cc_a to 0
            set csh_cc_b to 0
            if csh_cc_index < csh_cc_left_length then
                set csh_cc_a to left[csh_cc_index]
            end
            if csh_cc_index < csh_cc_right_length then
                set csh_cc_b to right[csh_cc_index]
            end
            set csh_cc_byte_delta to csh_cc_a - csh_cc_b
            set csh_cc_difference to csh_cc_difference + csh_cc_byte_delta * csh_cc_byte_delta
            set csh_cc_index to csh_cc_index + 1
        end
        if csh_cc_difference is 0 then
            give back yes
        end
        give back no
    end
    to constant_time_eq(first, second)
        if is_text(first) or is_list(first) then
            if length(first) > _csh_max_input then
                _csh_fail("comparison input exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
            end
        end
        if is_text(second) or is_list(second) then
            if length(second) > _csh_max_input then
                _csh_fail("comparison input exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
            end
        end
        set csh_cte_first to _csh_to_bytes(first)
        set csh_cte_second to _csh_to_bytes(second)
        if length(csh_cte_first) > _csh_max_input or length(csh_cte_second) > _csh_max_input then
            _csh_fail("comparison input exceeds the maximum supported size of " + to_text(_csh_max_input) + " bytes")
        end
        give back _csh_constant_compare(csh_cte_first, csh_cte_second)
    end
    to _csh_verify_try(key, message, tag_value)
        set csh_vt_tag to _csh_tag_bytes(tag_value)
        if csh_vt_tag is nothing then
            give back no
        end
        if not _csh_data_ok(key) then
            give back no
        end
        if not _csh_data_ok(message) then
            give back no
        end
        set csh_vt_expected to sha256_hmac_bytes(key, message)
        give back _csh_constant_compare(csh_vt_expected, csh_vt_tag)
    end
    to verify_hmac(key, message, tag)
        set csh_vh_ok to no
        try
            set csh_vh_ok to _csh_verify_try(key, message, tag)
        catch csh_vh_problem
            set csh_vh_ok to no
        end
        give back csh_vh_ok
    end
    to verify_hmac_sha256(key, message, tag)
        give back verify_hmac(key, message, tag)
    end
    to _csh_verify_sha256_try(data, digest_value)
        set csh_vs_digest to _csh_tag_bytes(digest_value)
        if csh_vs_digest is nothing then
            give back no
        end
        if not _csh_data_ok(data) then
            give back no
        end
        set csh_vs_expected to sha256_digest(data)
        give back _csh_constant_compare(csh_vs_expected, csh_vs_digest)
    end
    to verify_sha256(data, digest)
        set csh_vsh_ok to no
        try
            set csh_vsh_ok to _csh_verify_sha256_try(data, digest)
        catch csh_vsh_problem
            set csh_vsh_ok to no
        end
        give back csh_vsh_ok
    end
    to sha256_verify(data, digest)
        give back verify_sha256(data, digest)
    end
    export sha256, sha256_hex, sha256_bytes, sha256_digest
    export sha256_init, sha256_update, sha256_final
    export sha256_hmac, sha256_hmac_bytes, sha256_hmac_hex, hmac_sha256
    export hmac_init, hmac_update, hmac_final, hmac_final_hex
    export verify_hmac, verify_hmac_sha256, verify_sha256, sha256_verify
    export constant_time_eq
end
