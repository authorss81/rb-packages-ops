module crypto_hkdf
    set _sx_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _sx_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    set _sx_pow2s to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _sx_xor4_table_cache to []
    set _hk_max_input_bytes to 1048576
    set _hk_max_output_bytes to 8160
    to _sx_fail(reason)
        assert(no, "crypto_hkdf: " + reason)
    end
    to _sx_xor4(left, right)
        set sx_x4_left to left
        set sx_x4_right to right
        set sx_x4_result to 0
        set sx_x4_place to 1
        set sx_x4_step to 0
        while sx_x4_step < 4
            if sx_x4_left % 2 is not sx_x4_right % 2 then
                set sx_x4_result to sx_x4_result + sx_x4_place
            end
            set sx_x4_left to math.floor(sx_x4_left / 2)
            set sx_x4_right to math.floor(sx_x4_right / 2)
            set sx_x4_place to sx_x4_place * 2
            set sx_x4_step to sx_x4_step + 1
        end
        give back sx_x4_result
    end
    to _sx_xor4_table()
        if length(_sx_xor4_table_cache) is 0 then
            set sx_xt_table to []
            set sx_xt_left to 0
            while sx_xt_left < 16
                set sx_xt_right to 0
                while sx_xt_right < 16
                    set sx_xt_table to push(sx_xt_table, _sx_xor4(sx_xt_left, sx_xt_right))
                    set sx_xt_right to sx_xt_right + 1
                end
                set sx_xt_left to sx_xt_left + 1
            end
            set _sx_xor4_table_cache to sx_xt_table
        end
        give back _sx_xor4_table_cache
    end
    to _sx_xor8(left, right)
        set sx_x8_table to _sx_xor4_table()
        set sx_x8_high to sx_x8_table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set sx_x8_low to sx_x8_table[left % 16 * 16 + right % 16]
        give back sx_x8_high * 16 + sx_x8_low
    end
    to _sx_xor32(left, right)
        set sx_x32_left to left
        set sx_x32_right to right
        set sx_x32_result to 0
        set sx_x32_place to 1
        set sx_x32_step to 0
        while sx_x32_step < 4
            set sx_x32_result to sx_x32_result + _sx_xor8(sx_x32_left % 256, sx_x32_right % 256) * sx_x32_place
            set sx_x32_left to math.floor(sx_x32_left / 256)
            set sx_x32_right to math.floor(sx_x32_right / 256)
            set sx_x32_place to sx_x32_place * 256
            set sx_x32_step to sx_x32_step + 1
        end
        give back sx_x32_result
    end
    to _sx_and32(left, right)
        give back math.floor((left + right - _sx_xor32(left, right)) / 2)
    end
    to _sx_add32(left, right)
        give back (left + right) % 4294967296
    end
    to _sx_rotr(value, count)
        if count is 0 then
            give back value
        end
        set sx_r_divisor to _sx_pow2s[count]
        set sx_r_multiplier to _sx_pow2s[32 - count]
        give back math.floor(value / sx_r_divisor) + value % sx_r_divisor * sx_r_multiplier
    end
    to _sx_ch(x, y, z)
        give back _sx_xor32(z, _sx_and32(x, _sx_xor32(y, z)))
    end
    to _sx_maj(x, y, z)
        give back _sx_xor32(_sx_and32(x, y), _sx_and32(z, _sx_xor32(x, y)))
    end
    to _sx_big_sigma0(value)
        give back _sx_xor32(_sx_xor32(_sx_rotr(value, 2), _sx_rotr(value, 13)), _sx_rotr(value, 22))
    end
    to _sx_big_sigma1(value)
        give back _sx_xor32(_sx_xor32(_sx_rotr(value, 6), _sx_rotr(value, 11)), _sx_rotr(value, 25))
    end
    to _sx_small_sigma0(value)
        give back _sx_xor32(_sx_xor32(_sx_rotr(value, 7), _sx_rotr(value, 18)), math.floor(value / 8))
    end
    to _sx_small_sigma1(value)
        give back _sx_xor32(_sx_xor32(_sx_rotr(value, 17), _sx_rotr(value, 19)), math.floor(value / 1024))
    end
    to _sx_is_byte(value)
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
    to _sx_to_bytes(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_tb_bytes to []
        set sx_tb_index to 0
        while sx_tb_index < length(value)
            set sx_tb_item to value[sx_tb_index]
            if not _sx_is_byte(sx_tb_item) then
                _sx_fail("byte at index " + to_text(sx_tb_index) + " must be a whole number between 0 and 255")
            end
            set sx_tb_bytes to push(sx_tb_bytes, sx_tb_item)
            set sx_tb_index to sx_tb_index + 1
        end
        give back sx_tb_bytes
    end
    to _sx_read32(data, offset)
        give back data[offset] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3]
    end
    to _sx_bytes32(value)
        set sx_b32_bytes to []
        set sx_b32_bytes to push(sx_b32_bytes, math.floor(value / 16777216) % 256)
        set sx_b32_bytes to push(sx_b32_bytes, math.floor(value / 65536) % 256)
        set sx_b32_bytes to push(sx_b32_bytes, math.floor(value / 256) % 256)
        set sx_b32_bytes to push(sx_b32_bytes, value % 256)
        give back sx_b32_bytes
    end
    to _sx_take_block(data, offset)
        set sx_tk_block to []
        set sx_tk_index to 0
        while sx_tk_index < 64
            set sx_tk_block to push(sx_tk_block, data[offset + sx_tk_index])
            set sx_tk_index to sx_tk_index + 1
        end
        give back sx_tk_block
    end
    to _sx_compress(initial, block)
        set sx_c_w to []
        set sx_c_index to 0
        while sx_c_index < 16
            set sx_c_w to push(sx_c_w, _sx_read32(block, sx_c_index * 4))
            set sx_c_index to sx_c_index + 1
        end
        while sx_c_index < 64
            set sx_c_s0 to _sx_small_sigma0(sx_c_w[sx_c_index - 15])
            set sx_c_s1 to _sx_small_sigma1(sx_c_w[sx_c_index - 2])
            set sx_c_next to _sx_add32(_sx_add32(sx_c_s1, sx_c_w[sx_c_index - 7]), _sx_add32(sx_c_s0, sx_c_w[sx_c_index - 16]))
            set sx_c_w to push(sx_c_w, sx_c_next)
            set sx_c_index to sx_c_index + 1
        end
        set sx_c_a to initial[0]
        set sx_c_b to initial[1]
        set sx_c_c to initial[2]
        set sx_c_d to initial[3]
        set sx_c_e to initial[4]
        set sx_c_f to initial[5]
        set sx_c_g to initial[6]
        set sx_c_h to initial[7]
        set sx_c_round to 0
        while sx_c_round < 64
            set sx_c_temp1 to _sx_add32(_sx_add32(_sx_add32(_sx_add32(sx_c_h, _sx_big_sigma1(sx_c_e)), _sx_ch(sx_c_e, sx_c_f, sx_c_g)), _sx_k[sx_c_round]), sx_c_w[sx_c_round])
            set sx_c_temp2 to _sx_add32(_sx_big_sigma0(sx_c_a), _sx_maj(sx_c_a, sx_c_b, sx_c_c))
            set sx_c_h to sx_c_g
            set sx_c_g to sx_c_f
            set sx_c_f to sx_c_e
            set sx_c_e to _sx_add32(sx_c_d, sx_c_temp1)
            set sx_c_d to sx_c_c
            set sx_c_c to sx_c_b
            set sx_c_b to sx_c_a
            set sx_c_a to _sx_add32(sx_c_temp1, sx_c_temp2)
            set sx_c_round to sx_c_round + 1
        end
        set sx_c_hash to []
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[0], sx_c_a))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[1], sx_c_b))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[2], sx_c_c))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[3], sx_c_d))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[4], sx_c_e))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[5], sx_c_f))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[6], sx_c_g))
        set sx_c_hash to push(sx_c_hash, _sx_add32(initial[7], sx_c_h))
        give back sx_c_hash
    end
    to _sx_state_guard(state)
        if state is nothing then
            give back sha256_init()
        end
        if not is_record(state) then
            _sx_fail("state must be a record returned by sha256_init or sha256_update")
        end
        if not ("hash" is in keys(state)) or not ("buffer" is in keys(state)) or not ("length" is in keys(state)) then
            _sx_fail("state is missing required fields")
        end
        if not is_list(state.hash) or length(state.hash) is not 8 then
            _sx_fail("state hash must be a list of eight 32-bit words")
        end
        set sx_sg_index to 0
        while sx_sg_index < 8
            set sx_sg_word to state.hash[sx_sg_index]
            if not is_number(sx_sg_word) or sx_sg_word is not math.floor(sx_sg_word) or sx_sg_word < 0 or sx_sg_word > 4294967295 then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            set sx_sg_index to sx_sg_index + 1
        end
        if not is_list(state.buffer) then
            _sx_fail("state buffer must be a list of bytes")
        end
        if length(state.buffer) >= 64 then
            _sx_fail("state buffer must be shorter than one SHA-256 block")
        end
        set sx_sg_index to 0
        while sx_sg_index < length(state.buffer)
            if not _sx_is_byte(state.buffer[sx_sg_index]) then
                _sx_fail("state buffer must be a list of bytes")
            end
            set sx_sg_index to sx_sg_index + 1
        end
        if not is_number(state.length) or state.length is not math.floor(state.length) or state.length < 0 then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length % 64 is not length(state.buffer) then
            _sx_fail("state length is inconsistent with the buffered bytes")
        end
        give back state
    end
    to _sx_hash_bytes(hash)
        set sx_hb_bytes to []
        set sx_hb_index to 0
        while sx_hb_index < 8
            set sx_hb_part to _sx_bytes32(hash[sx_hb_index])
            set sx_hb_inner to 0
            while sx_hb_inner < 4
                set sx_hb_bytes to push(sx_hb_bytes, sx_hb_part[sx_hb_inner])
                set sx_hb_inner to sx_hb_inner + 1
            end
            set sx_hb_index to sx_hb_index + 1
        end
        give back sx_hb_bytes
    end
    to _sx_length_bytes(byte_length)
        set sx_lb_bits to byte_length * 8
        set sx_lb_high to math.floor(sx_lb_bits / 4294967296)
        set sx_lb_low to sx_lb_bits % 4294967296
        set sx_lb_bytes to _sx_bytes32(sx_lb_high)
        set sx_lb_tail to _sx_bytes32(sx_lb_low)
        set sx_lb_index to 0
        while sx_lb_index < 4
            set sx_lb_bytes to push(sx_lb_bytes, sx_lb_tail[sx_lb_index])
            set sx_lb_index to sx_lb_index + 1
        end
        give back sx_lb_bytes
    end
    to _sx_process_blocks(hash, data)
        set sx_pb_hash to hash
        set sx_pb_offset to 0
        while sx_pb_offset + 64 <= length(data)
            set sx_pb_hash to _sx_compress(sx_pb_hash, _sx_take_block(data, sx_pb_offset))
            set sx_pb_offset to sx_pb_offset + 64
        end
        give back {hash: sx_pb_hash, consumed: sx_pb_offset}
    end
    to sha256_init()
        give back {hash: _sx_h0, buffer: [], length: 0}
    end
    to sha256_update(state, data)
        set sx_u_state to _sx_state_guard(state)
        set sx_u_incoming to _sx_to_bytes(data)
        set sx_u_buffer to chain(sx_u_state.buffer, sx_u_incoming)
        set sx_u_processed to _sx_process_blocks(sx_u_state.hash, sx_u_buffer)
        set sx_u_remaining to []
        set sx_u_index to sx_u_processed.consumed
        while sx_u_index < length(sx_u_buffer)
            set sx_u_remaining to push(sx_u_remaining, sx_u_buffer[sx_u_index])
            set sx_u_index to sx_u_index + 1
        end
        give back {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_state.length + length(sx_u_incoming)}
    end
    to sha256_final(state)
        set sx_f_state to _sx_state_guard(state)
        set sx_f_padding to [128]
        while (length(sx_f_state.buffer) + length(sx_f_padding)) % 64 is not 56
            set sx_f_padding to push(sx_f_padding, 0)
        end
        set sx_f_length_bytes to _sx_length_bytes(sx_f_state.length)
        set sx_f_index to 0
        while sx_f_index < length(sx_f_length_bytes)
            set sx_f_padding to push(sx_f_padding, sx_f_length_bytes[sx_f_index])
            set sx_f_index to sx_f_index + 1
        end
        set sx_f_data to chain(sx_f_state.buffer, sx_f_padding)
        set sx_f_processed to _sx_process_blocks(sx_f_state.hash, sx_f_data)
        give back _sx_hash_bytes(sx_f_processed.hash)
    end
    to sha256_digest(data)
        give back sha256_final(sha256_update(nothing, data))
    end
    to sha256_hex(data)
        give back hex.encode(sha256_digest(data))
    end
    to _hk_input(value, label)
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        if is_text(value) and length(value) > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if is_list(value) and length(value) > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        set hk_i_bytes to _sx_to_bytes(value)
        if length(hk_i_bytes) > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        give back hk_i_bytes
    end
    to _hk_require_length(value, label)
        if not is_number(value) then
            _sx_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _sx_fail(label + " must be a whole number")
        end
        if value < 0 then
            _sx_fail(label + " must not be negative")
        end
        if value > _hk_max_output_bytes then
            _sx_fail(label + " must not exceed " + to_text(_hk_max_output_bytes) + " bytes (255 * HashLen)")
        end
        give back value
    end
    to _hk_sha256_bytes(data)
        give back hex.decode(hash.sha256(data))
    end
    to _hk_hmac_prepare(key)
        set hk_hp_key to _sx_to_bytes(key)
        if length(hk_hp_key) > 64 then
            set hk_hp_key to _hk_sha256_bytes(hk_hp_key)
        end
        while length(hk_hp_key) < 64
            set hk_hp_key to push(hk_hp_key, 0)
        end
        set hk_hp_inner_pad to []
        set hk_hp_outer_pad to []
        set hk_hp_index to 0
        while hk_hp_index < 64
            set hk_hp_inner_pad to push(hk_hp_inner_pad, _sx_xor8(hk_hp_key[hk_hp_index], 54))
            set hk_hp_outer_pad to push(hk_hp_outer_pad, _sx_xor8(hk_hp_key[hk_hp_index], 92))
            set hk_hp_index to hk_hp_index + 1
        end
        give back {inner_prefix: hk_hp_inner_pad, outer_prefix: hk_hp_outer_pad}
    end
    to _hk_hmac_prepared(prepared, message)
        set hk_hd_inner_digest to _hk_sha256_bytes(chain(prepared.inner_prefix, _sx_to_bytes(message)))
        give back _hk_sha256_bytes(chain(prepared.outer_prefix, hk_hd_inner_digest))
    end
    to _hk_hmac_sha256(key, message)
        give back _hk_hmac_prepared(_hk_hmac_prepare(key), message)
    end
    to _hk_salt_bytes(salt)
        if salt is nothing then
            set hk_sb_bytes to []
            set hk_sb_index to 0
            while hk_sb_index < 32
                set hk_sb_bytes to push(hk_sb_bytes, 0)
                set hk_sb_index to hk_sb_index + 1
            end
            give back hk_sb_bytes
        end
        give back _hk_input(salt, "salt")
    end
    to _hk_info_bytes(info)
        if info is nothing then
            give back []
        end
        give back _hk_input(info, "info")
    end
    to _hk_extract_bytes(salt_bytes, ikm_bytes)
        give back _hk_hmac_sha256(salt_bytes, ikm_bytes)
    end
    to _hk_expand_bytes(prk_bytes, info_bytes, output_length)
        set hk_eb_okm to []
        if output_length is 0 then
            give back hk_eb_okm
        end
        set hk_eb_previous to []
        set hk_eb_counter to 1
        set hk_eb_prepared to _hk_hmac_prepare(prk_bytes)
        while length(hk_eb_okm) < output_length
            if hk_eb_counter > 255 then
                _sx_fail("output length exceeds the RFC 5869 block counter limit")
            end
            set hk_eb_input to chain(hk_eb_previous, info_bytes)
            set hk_eb_input to push(hk_eb_input, hk_eb_counter)
            set hk_eb_previous to _hk_hmac_prepared(hk_eb_prepared, hk_eb_input)
            set hk_eb_index to 0
            while hk_eb_index < length(hk_eb_previous) and length(hk_eb_okm) < output_length
                set hk_eb_okm to push(hk_eb_okm, hk_eb_previous[hk_eb_index])
                set hk_eb_index to hk_eb_index + 1
            end
            set hk_eb_counter to hk_eb_counter + 1
        end
        give back hk_eb_okm
    end
    to hkdf_extract(salt, ikm)
        set hk_e_ikm to _hk_input(ikm, "ikm")
        set hk_e_salt to _hk_salt_bytes(salt)
        give back _hk_extract_bytes(hk_e_salt, hk_e_ikm)
    end
    to hkdf_expand(prk, info, output_length)
        set hk_x_prk to _hk_input(prk, "prk")
        if length(hk_x_prk) is 0 then
            _sx_fail("prk must not be empty")
        end
        set hk_x_info to _hk_info_bytes(info)
        set hk_x_length to _hk_require_length(output_length, "output length")
        give back _hk_expand_bytes(hk_x_prk, hk_x_info, hk_x_length)
    end
    to hkdf_derive(ikm, salt, info, output_length)
        set hk_d_ikm to _hk_input(ikm, "ikm")
        set hk_d_salt to _hk_salt_bytes(salt)
        set hk_d_info to _hk_info_bytes(info)
        set hk_d_length to _hk_require_length(output_length, "output length")
        set hk_d_prk to _hk_extract_bytes(hk_d_salt, hk_d_ikm)
        give back _hk_expand_bytes(hk_d_prk, hk_d_info, hk_d_length)
    end
    to hkdf_sha256(ikm, salt, info, output_length)
        give back hkdf_derive(ikm, salt, info, output_length)
    end
    export hkdf_extract, hkdf_expand, hkdf_derive, hkdf_sha256
end
