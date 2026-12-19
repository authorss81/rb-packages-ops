module crypto_hkdf
    set _sx_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _sx_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    set _sx_pow2s to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _sx_max_input_bytes to 2097152
    set _sx_max_state_bytes to 1125899906842624
    set _sx_max_work_blocks to 32768
    set _sx_text_chunk_chars to 4096
    set _hk_max_input_bytes to 1048576
    set _hk_max_output_bytes to 8160
    set _hk_min_prk_bytes to 32
    to _sx_fail(reason)
        assert(no, "crypto_hkdf: " + reason)
    end
    to _sx_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value > 1.7976931348623157e308 then
            give back no
        end
        if value < 0 - 1.7976931348623157e308 then
            give back no
        end
        give back yes
    end
    to _sx_blocks_for_bytes(byte_length)
        if not _sx_is_finite_number(byte_length) then
            _sx_fail("work budget length must be a finite number")
        end
        if byte_length < 0 then
            _sx_fail("work budget length must not be negative")
        end
        // SHA-256 padding adds one bit, between zero and 63 zero bits, and an
        // eight-byte length, so ceil((byte_length + 9) / 64) blocks are needed.
        give back math.floor((byte_length + 72) / 64)
    end
    to _sx_require_work_blocks(blocks, label)
        if not _sx_is_finite_number(blocks) then
            _sx_fail(label + " work budget must be a finite number of compression blocks")
        end
        if blocks < 0 then
            _sx_fail(label + " work budget must not be negative")
        end
        if blocks > _sx_max_work_blocks then
            _sx_fail(label + " exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        give back blocks
    end
    to _sx_state_work(state)
        if "work" is in keys(state) then
            give back state.work
        end
        give back 0
    end
    to _sx_hmac_key_blocks(key_length)
        // HMAC hashes a key longer than one block before building its pads.
        if key_length > 64 then
            give back _sx_blocks_for_bytes(key_length)
        end
        give back 0
    end
    to _hk_extract_work_blocks(salt_length, ikm_length)
        // Two pad blocks, the inner message digest, and the outer digest.
        give back _sx_hmac_key_blocks(salt_length) + 3 + _sx_blocks_for_bytes(ikm_length)
    end
    to _hk_expand_work_blocks(prk_length, info_length, output_length)
        if output_length is 0 then
            give back 0
        end
        set hk_wb_blocks to math.floor((output_length + 31) / 32)
        // The first HMAC input is info || 0x01; later inputs add the previous
        // 32-byte block. The pads are prepared once and reused.
        set hk_wb_total to _sx_hmac_key_blocks(prk_length) + 3 + _sx_blocks_for_bytes(info_length + 1)
        if hk_wb_blocks > 1 then
            set hk_wb_total to hk_wb_total + (hk_wb_blocks - 1) * (1 + _sx_blocks_for_bytes(info_length + 33))
        end
        give back hk_wb_total
    end
    to _sx_xor4(left, right)
        give back _sx_xor8(left, right)
    end
    to _sx_xor8(left, right)
        set sx_x8_result to 0
        set sx_x8_result to sx_x8_result + ((((left % 2) + (right % 2)) % 2) * 1)
        set sx_x8_result to sx_x8_result + (((((left % 4 - left % 2) / 2) + ((right % 4 - right % 2) / 2)) % 2) * 2)
        set sx_x8_result to sx_x8_result + (((((left % 8 - left % 4) / 4) + ((right % 8 - right % 4) / 4)) % 2) * 4)
        set sx_x8_result to sx_x8_result + (((((left % 16 - left % 8) / 8) + ((right % 16 - right % 8) / 8)) % 2) * 8)
        set sx_x8_result to sx_x8_result + (((((left % 32 - left % 16) / 16) + ((right % 32 - right % 16) / 16)) % 2) * 16)
        set sx_x8_result to sx_x8_result + (((((left % 64 - left % 32) / 32) + ((right % 64 - right % 32) / 32)) % 2) * 32)
        set sx_x8_result to sx_x8_result + (((((left % 128 - left % 64) / 64) + ((right % 128 - right % 64) / 64)) % 2) * 64)
        set sx_x8_result to sx_x8_result + (((((left % 256 - left % 128) / 128) + ((right % 256 - right % 128) / 128)) % 2) * 128)
        give back sx_x8_result
    end
    to _sx_add32(left, right)
        give back (left + right) % 4294967296
    end
    to _sx_rotr(value, count)
        set sx_r_shift to count % 32
        set sx_r_divisor to _sx_pow2s[sx_r_shift]
        set sx_r_multiplier to _sx_pow2s[32 - sx_r_shift]
        give back math.floor(value / sx_r_divisor) + (value % sx_r_divisor) * sx_r_multiplier
    end
    to _sx_shr(value, count)
        give back math.floor(value / _sx_pow2s[count])
    end
    to _sx_bits32(value)
        give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
    end
    to _sx_bits_big_sigma0(a)
        set sx_sb0_result to 0
        set sx_sb0_result to sx_sb0_result + (a[2] + a[13] + a[22]) % 2 * 1
        set sx_sb0_result to sx_sb0_result + (a[3] + a[14] + a[23]) % 2 * 2
        set sx_sb0_result to sx_sb0_result + (a[4] + a[15] + a[24]) % 2 * 4
        set sx_sb0_result to sx_sb0_result + (a[5] + a[16] + a[25]) % 2 * 8
        set sx_sb0_result to sx_sb0_result + (a[6] + a[17] + a[26]) % 2 * 16
        set sx_sb0_result to sx_sb0_result + (a[7] + a[18] + a[27]) % 2 * 32
        set sx_sb0_result to sx_sb0_result + (a[8] + a[19] + a[28]) % 2 * 64
        set sx_sb0_result to sx_sb0_result + (a[9] + a[20] + a[29]) % 2 * 128
        set sx_sb0_result to sx_sb0_result + (a[10] + a[21] + a[30]) % 2 * 256
        set sx_sb0_result to sx_sb0_result + (a[11] + a[22] + a[31]) % 2 * 512
        set sx_sb0_result to sx_sb0_result + (a[12] + a[23] + a[0]) % 2 * 1024
        set sx_sb0_result to sx_sb0_result + (a[13] + a[24] + a[1]) % 2 * 2048
        set sx_sb0_result to sx_sb0_result + (a[14] + a[25] + a[2]) % 2 * 4096
        set sx_sb0_result to sx_sb0_result + (a[15] + a[26] + a[3]) % 2 * 8192
        set sx_sb0_result to sx_sb0_result + (a[16] + a[27] + a[4]) % 2 * 16384
        set sx_sb0_result to sx_sb0_result + (a[17] + a[28] + a[5]) % 2 * 32768
        set sx_sb0_result to sx_sb0_result + (a[18] + a[29] + a[6]) % 2 * 65536
        set sx_sb0_result to sx_sb0_result + (a[19] + a[30] + a[7]) % 2 * 131072
        set sx_sb0_result to sx_sb0_result + (a[20] + a[31] + a[8]) % 2 * 262144
        set sx_sb0_result to sx_sb0_result + (a[21] + a[0] + a[9]) % 2 * 524288
        set sx_sb0_result to sx_sb0_result + (a[22] + a[1] + a[10]) % 2 * 1048576
        set sx_sb0_result to sx_sb0_result + (a[23] + a[2] + a[11]) % 2 * 2097152
        set sx_sb0_result to sx_sb0_result + (a[24] + a[3] + a[12]) % 2 * 4194304
        set sx_sb0_result to sx_sb0_result + (a[25] + a[4] + a[13]) % 2 * 8388608
        set sx_sb0_result to sx_sb0_result + (a[26] + a[5] + a[14]) % 2 * 16777216
        set sx_sb0_result to sx_sb0_result + (a[27] + a[6] + a[15]) % 2 * 33554432
        set sx_sb0_result to sx_sb0_result + (a[28] + a[7] + a[16]) % 2 * 67108864
        set sx_sb0_result to sx_sb0_result + (a[29] + a[8] + a[17]) % 2 * 134217728
        set sx_sb0_result to sx_sb0_result + (a[30] + a[9] + a[18]) % 2 * 268435456
        set sx_sb0_result to sx_sb0_result + (a[31] + a[10] + a[19]) % 2 * 536870912
        set sx_sb0_result to sx_sb0_result + (a[0] + a[11] + a[20]) % 2 * 1073741824
        set sx_sb0_result to sx_sb0_result + (a[1] + a[12] + a[21]) % 2 * 2147483648
        give back sx_sb0_result
    end
    to _sx_bits_big_sigma1(e)
        set sx_sb1_result to 0
        set sx_sb1_result to sx_sb1_result + (e[6] + e[11] + e[25]) % 2 * 1
        set sx_sb1_result to sx_sb1_result + (e[7] + e[12] + e[26]) % 2 * 2
        set sx_sb1_result to sx_sb1_result + (e[8] + e[13] + e[27]) % 2 * 4
        set sx_sb1_result to sx_sb1_result + (e[9] + e[14] + e[28]) % 2 * 8
        set sx_sb1_result to sx_sb1_result + (e[10] + e[15] + e[29]) % 2 * 16
        set sx_sb1_result to sx_sb1_result + (e[11] + e[16] + e[30]) % 2 * 32
        set sx_sb1_result to sx_sb1_result + (e[12] + e[17] + e[31]) % 2 * 64
        set sx_sb1_result to sx_sb1_result + (e[13] + e[18] + e[0]) % 2 * 128
        set sx_sb1_result to sx_sb1_result + (e[14] + e[19] + e[1]) % 2 * 256
        set sx_sb1_result to sx_sb1_result + (e[15] + e[20] + e[2]) % 2 * 512
        set sx_sb1_result to sx_sb1_result + (e[16] + e[21] + e[3]) % 2 * 1024
        set sx_sb1_result to sx_sb1_result + (e[17] + e[22] + e[4]) % 2 * 2048
        set sx_sb1_result to sx_sb1_result + (e[18] + e[23] + e[5]) % 2 * 4096
        set sx_sb1_result to sx_sb1_result + (e[19] + e[24] + e[6]) % 2 * 8192
        set sx_sb1_result to sx_sb1_result + (e[20] + e[25] + e[7]) % 2 * 16384
        set sx_sb1_result to sx_sb1_result + (e[21] + e[26] + e[8]) % 2 * 32768
        set sx_sb1_result to sx_sb1_result + (e[22] + e[27] + e[9]) % 2 * 65536
        set sx_sb1_result to sx_sb1_result + (e[23] + e[28] + e[10]) % 2 * 131072
        set sx_sb1_result to sx_sb1_result + (e[24] + e[29] + e[11]) % 2 * 262144
        set sx_sb1_result to sx_sb1_result + (e[25] + e[30] + e[12]) % 2 * 524288
        set sx_sb1_result to sx_sb1_result + (e[26] + e[31] + e[13]) % 2 * 1048576
        set sx_sb1_result to sx_sb1_result + (e[27] + e[0] + e[14]) % 2 * 2097152
        set sx_sb1_result to sx_sb1_result + (e[28] + e[1] + e[15]) % 2 * 4194304
        set sx_sb1_result to sx_sb1_result + (e[29] + e[2] + e[16]) % 2 * 8388608
        set sx_sb1_result to sx_sb1_result + (e[30] + e[3] + e[17]) % 2 * 16777216
        set sx_sb1_result to sx_sb1_result + (e[31] + e[4] + e[18]) % 2 * 33554432
        set sx_sb1_result to sx_sb1_result + (e[0] + e[5] + e[19]) % 2 * 67108864
        set sx_sb1_result to sx_sb1_result + (e[1] + e[6] + e[20]) % 2 * 134217728
        set sx_sb1_result to sx_sb1_result + (e[2] + e[7] + e[21]) % 2 * 268435456
        set sx_sb1_result to sx_sb1_result + (e[3] + e[8] + e[22]) % 2 * 536870912
        set sx_sb1_result to sx_sb1_result + (e[4] + e[9] + e[23]) % 2 * 1073741824
        set sx_sb1_result to sx_sb1_result + (e[5] + e[10] + e[24]) % 2 * 2147483648
        give back sx_sb1_result
    end
    to _sx_bits_small_sigma0(w)
        set sx_ss0_result to 0
        set sx_ss0_result to sx_ss0_result + (w[7] + w[18] + w[3]) % 2 * 1
        set sx_ss0_result to sx_ss0_result + (w[8] + w[19] + w[4]) % 2 * 2
        set sx_ss0_result to sx_ss0_result + (w[9] + w[20] + w[5]) % 2 * 4
        set sx_ss0_result to sx_ss0_result + (w[10] + w[21] + w[6]) % 2 * 8
        set sx_ss0_result to sx_ss0_result + (w[11] + w[22] + w[7]) % 2 * 16
        set sx_ss0_result to sx_ss0_result + (w[12] + w[23] + w[8]) % 2 * 32
        set sx_ss0_result to sx_ss0_result + (w[13] + w[24] + w[9]) % 2 * 64
        set sx_ss0_result to sx_ss0_result + (w[14] + w[25] + w[10]) % 2 * 128
        set sx_ss0_result to sx_ss0_result + (w[15] + w[26] + w[11]) % 2 * 256
        set sx_ss0_result to sx_ss0_result + (w[16] + w[27] + w[12]) % 2 * 512
        set sx_ss0_result to sx_ss0_result + (w[17] + w[28] + w[13]) % 2 * 1024
        set sx_ss0_result to sx_ss0_result + (w[18] + w[29] + w[14]) % 2 * 2048
        set sx_ss0_result to sx_ss0_result + (w[19] + w[30] + w[15]) % 2 * 4096
        set sx_ss0_result to sx_ss0_result + (w[20] + w[31] + w[16]) % 2 * 8192
        set sx_ss0_result to sx_ss0_result + (w[21] + w[0] + w[17]) % 2 * 16384
        set sx_ss0_result to sx_ss0_result + (w[22] + w[1] + w[18]) % 2 * 32768
        set sx_ss0_result to sx_ss0_result + (w[23] + w[2] + w[19]) % 2 * 65536
        set sx_ss0_result to sx_ss0_result + (w[24] + w[3] + w[20]) % 2 * 131072
        set sx_ss0_result to sx_ss0_result + (w[25] + w[4] + w[21]) % 2 * 262144
        set sx_ss0_result to sx_ss0_result + (w[26] + w[5] + w[22]) % 2 * 524288
        set sx_ss0_result to sx_ss0_result + (w[27] + w[6] + w[23]) % 2 * 1048576
        set sx_ss0_result to sx_ss0_result + (w[28] + w[7] + w[24]) % 2 * 2097152
        set sx_ss0_result to sx_ss0_result + (w[29] + w[8] + w[25]) % 2 * 4194304
        set sx_ss0_result to sx_ss0_result + (w[30] + w[9] + w[26]) % 2 * 8388608
        set sx_ss0_result to sx_ss0_result + (w[31] + w[10] + w[27]) % 2 * 16777216
        set sx_ss0_result to sx_ss0_result + (w[0] + w[11] + w[28]) % 2 * 33554432
        set sx_ss0_result to sx_ss0_result + (w[1] + w[12] + w[29]) % 2 * 67108864
        set sx_ss0_result to sx_ss0_result + (w[2] + w[13] + w[30]) % 2 * 134217728
        set sx_ss0_result to sx_ss0_result + (w[3] + w[14] + w[31]) % 2 * 268435456
        set sx_ss0_result to sx_ss0_result + (w[4] + w[15]) % 2 * 536870912
        set sx_ss0_result to sx_ss0_result + (w[5] + w[16]) % 2 * 1073741824
        set sx_ss0_result to sx_ss0_result + (w[6] + w[17]) % 2 * 2147483648
        give back sx_ss0_result
    end
    to _sx_bits_small_sigma1(w)
        set sx_ss1_result to 0
        set sx_ss1_result to sx_ss1_result + (w[17] + w[19] + w[10]) % 2 * 1
        set sx_ss1_result to sx_ss1_result + (w[18] + w[20] + w[11]) % 2 * 2
        set sx_ss1_result to sx_ss1_result + (w[19] + w[21] + w[12]) % 2 * 4
        set sx_ss1_result to sx_ss1_result + (w[20] + w[22] + w[13]) % 2 * 8
        set sx_ss1_result to sx_ss1_result + (w[21] + w[23] + w[14]) % 2 * 16
        set sx_ss1_result to sx_ss1_result + (w[22] + w[24] + w[15]) % 2 * 32
        set sx_ss1_result to sx_ss1_result + (w[23] + w[25] + w[16]) % 2 * 64
        set sx_ss1_result to sx_ss1_result + (w[24] + w[26] + w[17]) % 2 * 128
        set sx_ss1_result to sx_ss1_result + (w[25] + w[27] + w[18]) % 2 * 256
        set sx_ss1_result to sx_ss1_result + (w[26] + w[28] + w[19]) % 2 * 512
        set sx_ss1_result to sx_ss1_result + (w[27] + w[29] + w[20]) % 2 * 1024
        set sx_ss1_result to sx_ss1_result + (w[28] + w[30] + w[21]) % 2 * 2048
        set sx_ss1_result to sx_ss1_result + (w[29] + w[31] + w[22]) % 2 * 4096
        set sx_ss1_result to sx_ss1_result + (w[30] + w[0] + w[23]) % 2 * 8192
        set sx_ss1_result to sx_ss1_result + (w[31] + w[1] + w[24]) % 2 * 16384
        set sx_ss1_result to sx_ss1_result + (w[0] + w[2] + w[25]) % 2 * 32768
        set sx_ss1_result to sx_ss1_result + (w[1] + w[3] + w[26]) % 2 * 65536
        set sx_ss1_result to sx_ss1_result + (w[2] + w[4] + w[27]) % 2 * 131072
        set sx_ss1_result to sx_ss1_result + (w[3] + w[5] + w[28]) % 2 * 262144
        set sx_ss1_result to sx_ss1_result + (w[4] + w[6] + w[29]) % 2 * 524288
        set sx_ss1_result to sx_ss1_result + (w[5] + w[7] + w[30]) % 2 * 1048576
        set sx_ss1_result to sx_ss1_result + (w[6] + w[8] + w[31]) % 2 * 2097152
        set sx_ss1_result to sx_ss1_result + (w[7] + w[9]) % 2 * 4194304
        set sx_ss1_result to sx_ss1_result + (w[8] + w[10]) % 2 * 8388608
        set sx_ss1_result to sx_ss1_result + (w[9] + w[11]) % 2 * 16777216
        set sx_ss1_result to sx_ss1_result + (w[10] + w[12]) % 2 * 33554432
        set sx_ss1_result to sx_ss1_result + (w[11] + w[13]) % 2 * 67108864
        set sx_ss1_result to sx_ss1_result + (w[12] + w[14]) % 2 * 134217728
        set sx_ss1_result to sx_ss1_result + (w[13] + w[15]) % 2 * 268435456
        set sx_ss1_result to sx_ss1_result + (w[14] + w[16]) % 2 * 536870912
        set sx_ss1_result to sx_ss1_result + (w[15] + w[17]) % 2 * 1073741824
        set sx_ss1_result to sx_ss1_result + (w[16] + w[18]) % 2 * 2147483648
        give back sx_ss1_result
    end
    to _sx_bits_ch(e, f, g)
        set sx_bc_result to 0
        set sx_bc_result to sx_bc_result + (g[0] + e[0] * (f[0] - g[0])) * 1
        set sx_bc_result to sx_bc_result + (g[1] + e[1] * (f[1] - g[1])) * 2
        set sx_bc_result to sx_bc_result + (g[2] + e[2] * (f[2] - g[2])) * 4
        set sx_bc_result to sx_bc_result + (g[3] + e[3] * (f[3] - g[3])) * 8
        set sx_bc_result to sx_bc_result + (g[4] + e[4] * (f[4] - g[4])) * 16
        set sx_bc_result to sx_bc_result + (g[5] + e[5] * (f[5] - g[5])) * 32
        set sx_bc_result to sx_bc_result + (g[6] + e[6] * (f[6] - g[6])) * 64
        set sx_bc_result to sx_bc_result + (g[7] + e[7] * (f[7] - g[7])) * 128
        set sx_bc_result to sx_bc_result + (g[8] + e[8] * (f[8] - g[8])) * 256
        set sx_bc_result to sx_bc_result + (g[9] + e[9] * (f[9] - g[9])) * 512
        set sx_bc_result to sx_bc_result + (g[10] + e[10] * (f[10] - g[10])) * 1024
        set sx_bc_result to sx_bc_result + (g[11] + e[11] * (f[11] - g[11])) * 2048
        set sx_bc_result to sx_bc_result + (g[12] + e[12] * (f[12] - g[12])) * 4096
        set sx_bc_result to sx_bc_result + (g[13] + e[13] * (f[13] - g[13])) * 8192
        set sx_bc_result to sx_bc_result + (g[14] + e[14] * (f[14] - g[14])) * 16384
        set sx_bc_result to sx_bc_result + (g[15] + e[15] * (f[15] - g[15])) * 32768
        set sx_bc_result to sx_bc_result + (g[16] + e[16] * (f[16] - g[16])) * 65536
        set sx_bc_result to sx_bc_result + (g[17] + e[17] * (f[17] - g[17])) * 131072
        set sx_bc_result to sx_bc_result + (g[18] + e[18] * (f[18] - g[18])) * 262144
        set sx_bc_result to sx_bc_result + (g[19] + e[19] * (f[19] - g[19])) * 524288
        set sx_bc_result to sx_bc_result + (g[20] + e[20] * (f[20] - g[20])) * 1048576
        set sx_bc_result to sx_bc_result + (g[21] + e[21] * (f[21] - g[21])) * 2097152
        set sx_bc_result to sx_bc_result + (g[22] + e[22] * (f[22] - g[22])) * 4194304
        set sx_bc_result to sx_bc_result + (g[23] + e[23] * (f[23] - g[23])) * 8388608
        set sx_bc_result to sx_bc_result + (g[24] + e[24] * (f[24] - g[24])) * 16777216
        set sx_bc_result to sx_bc_result + (g[25] + e[25] * (f[25] - g[25])) * 33554432
        set sx_bc_result to sx_bc_result + (g[26] + e[26] * (f[26] - g[26])) * 67108864
        set sx_bc_result to sx_bc_result + (g[27] + e[27] * (f[27] - g[27])) * 134217728
        set sx_bc_result to sx_bc_result + (g[28] + e[28] * (f[28] - g[28])) * 268435456
        set sx_bc_result to sx_bc_result + (g[29] + e[29] * (f[29] - g[29])) * 536870912
        set sx_bc_result to sx_bc_result + (g[30] + e[30] * (f[30] - g[30])) * 1073741824
        set sx_bc_result to sx_bc_result + (g[31] + e[31] * (f[31] - g[31])) * 2147483648
        give back sx_bc_result
    end
    to _sx_bits_maj(a, b, c)
        set sx_bm_result to 0
        set sx_bm_result to sx_bm_result + (a[0] * b[0] + c[0] * ((a[0] + b[0]) % 2)) * 1
        set sx_bm_result to sx_bm_result + (a[1] * b[1] + c[1] * ((a[1] + b[1]) % 2)) * 2
        set sx_bm_result to sx_bm_result + (a[2] * b[2] + c[2] * ((a[2] + b[2]) % 2)) * 4
        set sx_bm_result to sx_bm_result + (a[3] * b[3] + c[3] * ((a[3] + b[3]) % 2)) * 8
        set sx_bm_result to sx_bm_result + (a[4] * b[4] + c[4] * ((a[4] + b[4]) % 2)) * 16
        set sx_bm_result to sx_bm_result + (a[5] * b[5] + c[5] * ((a[5] + b[5]) % 2)) * 32
        set sx_bm_result to sx_bm_result + (a[6] * b[6] + c[6] * ((a[6] + b[6]) % 2)) * 64
        set sx_bm_result to sx_bm_result + (a[7] * b[7] + c[7] * ((a[7] + b[7]) % 2)) * 128
        set sx_bm_result to sx_bm_result + (a[8] * b[8] + c[8] * ((a[8] + b[8]) % 2)) * 256
        set sx_bm_result to sx_bm_result + (a[9] * b[9] + c[9] * ((a[9] + b[9]) % 2)) * 512
        set sx_bm_result to sx_bm_result + (a[10] * b[10] + c[10] * ((a[10] + b[10]) % 2)) * 1024
        set sx_bm_result to sx_bm_result + (a[11] * b[11] + c[11] * ((a[11] + b[11]) % 2)) * 2048
        set sx_bm_result to sx_bm_result + (a[12] * b[12] + c[12] * ((a[12] + b[12]) % 2)) * 4096
        set sx_bm_result to sx_bm_result + (a[13] * b[13] + c[13] * ((a[13] + b[13]) % 2)) * 8192
        set sx_bm_result to sx_bm_result + (a[14] * b[14] + c[14] * ((a[14] + b[14]) % 2)) * 16384
        set sx_bm_result to sx_bm_result + (a[15] * b[15] + c[15] * ((a[15] + b[15]) % 2)) * 32768
        set sx_bm_result to sx_bm_result + (a[16] * b[16] + c[16] * ((a[16] + b[16]) % 2)) * 65536
        set sx_bm_result to sx_bm_result + (a[17] * b[17] + c[17] * ((a[17] + b[17]) % 2)) * 131072
        set sx_bm_result to sx_bm_result + (a[18] * b[18] + c[18] * ((a[18] + b[18]) % 2)) * 262144
        set sx_bm_result to sx_bm_result + (a[19] * b[19] + c[19] * ((a[19] + b[19]) % 2)) * 524288
        set sx_bm_result to sx_bm_result + (a[20] * b[20] + c[20] * ((a[20] + b[20]) % 2)) * 1048576
        set sx_bm_result to sx_bm_result + (a[21] * b[21] + c[21] * ((a[21] + b[21]) % 2)) * 2097152
        set sx_bm_result to sx_bm_result + (a[22] * b[22] + c[22] * ((a[22] + b[22]) % 2)) * 4194304
        set sx_bm_result to sx_bm_result + (a[23] * b[23] + c[23] * ((a[23] + b[23]) % 2)) * 8388608
        set sx_bm_result to sx_bm_result + (a[24] * b[24] + c[24] * ((a[24] + b[24]) % 2)) * 16777216
        set sx_bm_result to sx_bm_result + (a[25] * b[25] + c[25] * ((a[25] + b[25]) % 2)) * 33554432
        set sx_bm_result to sx_bm_result + (a[26] * b[26] + c[26] * ((a[26] + b[26]) % 2)) * 67108864
        set sx_bm_result to sx_bm_result + (a[27] * b[27] + c[27] * ((a[27] + b[27]) % 2)) * 134217728
        set sx_bm_result to sx_bm_result + (a[28] * b[28] + c[28] * ((a[28] + b[28]) % 2)) * 268435456
        set sx_bm_result to sx_bm_result + (a[29] * b[29] + c[29] * ((a[29] + b[29]) % 2)) * 536870912
        set sx_bm_result to sx_bm_result + (a[30] * b[30] + c[30] * ((a[30] + b[30]) % 2)) * 1073741824
        set sx_bm_result to sx_bm_result + (a[31] * b[31] + c[31] * ((a[31] + b[31]) % 2)) * 2147483648
        give back sx_bm_result
    end
    to _sx_round_ch_bits(e, f, g)
        give back (_sx_bits_big_sigma1(e) + _sx_bits_ch(e, f, g)) % 4294967296
    end
    to _sx_round_maj_bits(a, b, c)
        give back (_sx_bits_big_sigma0(a) + _sx_bits_maj(a, b, c)) % 4294967296
    end
    to _sx_is_byte(value)
        if not _sx_is_finite_number(value) then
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
    to _sx_text_chunk_byte_length(chunk)
        set sx_tcb_result to 0 - 1
        try
            set sx_tcb_bytes to bytes.from_text(chunk)
            if bytes.text(sx_tcb_bytes) is chunk then
                set sx_tcb_result to length(sx_tcb_bytes)
            end
        catch error of Runtime failure
            set sx_tcb_result to 0 - 1
        end
        give back sx_tcb_result
    end
    to _sx_text_preflight(value, limit, label)
        set sx_tp_total to 0
        set sx_tp_offset to 0
        set sx_tp_length to length(value)
        while sx_tp_offset < sx_tp_length
            set sx_tp_take to _sx_text_chunk_chars
            if sx_tp_length - sx_tp_offset < sx_tp_take then
                set sx_tp_take to sx_tp_length - sx_tp_offset
            end
            set sx_tp_chunk to text.slice(value, sx_tp_offset, sx_tp_take)
            set sx_tp_chunk_len to length(sx_tp_chunk)
            if sx_tp_chunk_len is 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tp_chunk_bytes to _sx_text_chunk_byte_length(sx_tp_chunk)
            if sx_tp_chunk_bytes < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tp_total to sx_tp_total + sx_tp_chunk_bytes
            if sx_tp_total > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tp_offset to sx_tp_offset + sx_tp_chunk_len
        end
        give back sx_tp_total
    end
    to _sx_to_bytes_limited(value, limit, label)
        if is_text(value) then
            if length(value) > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tb_preflight to _sx_text_preflight(value, limit, label)
            if sx_tb_preflight > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tb_bytes to []
            set sx_tb_ok to yes
            try
                set sx_tb_bytes to bytes.from_text(value)
                if bytes.text(sx_tb_bytes) is not value then
                    set sx_tb_ok to no
                end
            catch error of Runtime failure
                set sx_tb_ok to no
            end
            if not sx_tb_ok then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            if length(sx_tb_bytes) > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            give back sx_tb_bytes
        end
        if not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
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
    to _sx_to_bytes(value)
        give back _sx_to_bytes_limited(value, _sx_max_input_bytes, "data")
    end
    to _sx_read32(data, offset)
        give back data[offset] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3]
    end
    to _sx_bytes32(value)
        set sx_b32_hi0 to value % 256
        set sx_b32_v to (value - sx_b32_hi0) / 256
        set sx_b32_hi1 to sx_b32_v % 256
        set sx_b32_v to (sx_b32_v - sx_b32_hi1) / 256
        set sx_b32_hi2 to sx_b32_v % 256
        set sx_b32_hi3 to (sx_b32_v - sx_b32_hi2) / 256
        give back [sx_b32_hi3, sx_b32_hi2, sx_b32_hi1, sx_b32_hi0]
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
        give back _sx_compress_at(initial, block, 0)
    end
    to _sx_compress_at(initial, data, offset)
        set sx_c_w to [
            data[offset + 0] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3],
            data[offset + 4] * 16777216 + data[offset + 5] * 65536 + data[offset + 6] * 256 + data[offset + 7],
            data[offset + 8] * 16777216 + data[offset + 9] * 65536 + data[offset + 10] * 256 + data[offset + 11],
            data[offset + 12] * 16777216 + data[offset + 13] * 65536 + data[offset + 14] * 256 + data[offset + 15],
            data[offset + 16] * 16777216 + data[offset + 17] * 65536 + data[offset + 18] * 256 + data[offset + 19],
            data[offset + 20] * 16777216 + data[offset + 21] * 65536 + data[offset + 22] * 256 + data[offset + 23],
            data[offset + 24] * 16777216 + data[offset + 25] * 65536 + data[offset + 26] * 256 + data[offset + 27],
            data[offset + 28] * 16777216 + data[offset + 29] * 65536 + data[offset + 30] * 256 + data[offset + 31],
            data[offset + 32] * 16777216 + data[offset + 33] * 65536 + data[offset + 34] * 256 + data[offset + 35],
            data[offset + 36] * 16777216 + data[offset + 37] * 65536 + data[offset + 38] * 256 + data[offset + 39],
            data[offset + 40] * 16777216 + data[offset + 41] * 65536 + data[offset + 42] * 256 + data[offset + 43],
            data[offset + 44] * 16777216 + data[offset + 45] * 65536 + data[offset + 46] * 256 + data[offset + 47],
            data[offset + 48] * 16777216 + data[offset + 49] * 65536 + data[offset + 50] * 256 + data[offset + 51],
            data[offset + 52] * 16777216 + data[offset + 53] * 65536 + data[offset + 54] * 256 + data[offset + 55],
            data[offset + 56] * 16777216 + data[offset + 57] * 65536 + data[offset + 58] * 256 + data[offset + 59],
            data[offset + 60] * 16777216 + data[offset + 61] * 65536 + data[offset + 62] * 256 + data[offset + 63]
        ]
        set sx_c_wb to []
        set sx_c_wi to 0
        while sx_c_wi < 16
            set sx_c_wb to push(sx_c_wb, _sx_bits32(sx_c_w[sx_c_wi]))
            set sx_c_wi to sx_c_wi + 1
        end
        set sx_c_index to 16
        while sx_c_index < 64
            set sx_c_s0 to _sx_bits_small_sigma0(sx_c_wb[sx_c_index - 15])
            set sx_c_s1 to _sx_bits_small_sigma1(sx_c_wb[sx_c_index - 2])
            set sx_c_next to (sx_c_s1 + sx_c_w[sx_c_index - 7]) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_s0) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_w[sx_c_index - 16]) % 4294967296
            set sx_c_w to push(sx_c_w, sx_c_next)
            if sx_c_index < 62 then
                set sx_c_wb to push(sx_c_wb, _sx_bits32(sx_c_next))
            end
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
        set sx_c_ab to _sx_bits32(sx_c_a)
        set sx_c_bb to _sx_bits32(sx_c_b)
        set sx_c_cb to _sx_bits32(sx_c_c)
        set sx_c_eb to _sx_bits32(sx_c_e)
        set sx_c_fb to _sx_bits32(sx_c_f)
        set sx_c_gb to _sx_bits32(sx_c_g)
        set sx_c_round to 0
        while sx_c_round < 64
            set sx_c_temp1 to (sx_c_h + _sx_round_ch_bits(sx_c_eb, sx_c_fb, sx_c_gb)) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + _sx_k[sx_c_round]) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + sx_c_w[sx_c_round]) % 4294967296
            set sx_c_temp2 to _sx_round_maj_bits(sx_c_ab, sx_c_bb, sx_c_cb)
            set sx_c_h to sx_c_g
            set sx_c_g to sx_c_f
            set sx_c_gb to sx_c_fb
            set sx_c_f to sx_c_e
            set sx_c_fb to sx_c_eb
            set sx_c_e to (sx_c_d + sx_c_temp1) % 4294967296
            set sx_c_eb to _sx_bits32(sx_c_e)
            set sx_c_d to sx_c_c
            set sx_c_c to sx_c_b
            set sx_c_cb to sx_c_bb
            set sx_c_b to sx_c_a
            set sx_c_bb to sx_c_ab
            set sx_c_a to (sx_c_temp1 + sx_c_temp2) % 4294967296
            set sx_c_ab to _sx_bits32(sx_c_a)
            set sx_c_round to sx_c_round + 1
        end
        set sx_c_hash to []
        set sx_c_hash to push(sx_c_hash, (initial[0] + sx_c_a) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[1] + sx_c_b) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[2] + sx_c_c) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[3] + sx_c_d) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[4] + sx_c_e) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[5] + sx_c_f) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[6] + sx_c_g) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[7] + sx_c_h) % 4294967296)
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
        if not is_list(state.hash) then
            _sx_fail("state hash must be a list of eight 32-bit words")
        end
        if length(state.hash) is not 8 then
            _sx_fail("state hash must be a list of eight 32-bit words")
        end
        set sx_sg_index to 0
        while sx_sg_index < 8
            set sx_sg_word to state.hash[sx_sg_index]
            if not _sx_is_finite_number(sx_sg_word) then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            if sx_sg_word is not math.floor(sx_sg_word) then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            if sx_sg_word < 0 or sx_sg_word > 4294967295 then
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
        if not _sx_is_finite_number(state.length) then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length is not math.floor(state.length) then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length < 0 then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length > _sx_max_state_bytes then
            _sx_fail("state length must not exceed " + to_text(_sx_max_state_bytes) + " bytes")
        end
        if state.length % 64 is not length(state.buffer) then
            _sx_fail("state length is inconsistent with the buffered bytes")
        end
        if "work" is in keys(state) then
            if not _sx_is_finite_number(state.work) then
                _sx_fail("state work must be a non-negative whole number of compression blocks")
            end
            if state.work is not math.floor(state.work) then
                _sx_fail("state work must be a non-negative whole number of compression blocks")
            end
            if state.work < 0 then
                _sx_fail("state work must be a non-negative whole number of compression blocks")
            end
            if state.work > _sx_max_work_blocks then
                _sx_fail("state work must not exceed " + to_text(_sx_max_work_blocks) + " compression blocks")
            end
        end
        give back state
    end
    to _sx_hash_bytes(hash)
        give back chain(chain(chain(chain(chain(chain(chain(_sx_bytes32(hash[0]), _sx_bytes32(hash[1])), _sx_bytes32(hash[2])), _sx_bytes32(hash[3])), _sx_bytes32(hash[4])), _sx_bytes32(hash[5])), _sx_bytes32(hash[6])), _sx_bytes32(hash[7]))
    end
    to _sx_length_bytes(byte_length)
        if not _sx_is_finite_number(byte_length) then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        if byte_length is not math.floor(byte_length) then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        if byte_length < 0 or byte_length > _sx_max_state_bytes then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        set sx_lb_bits to byte_length * 8
        set sx_lb_high to (sx_lb_bits - sx_lb_bits % 4294967296) / 4294967296
        set sx_lb_low to sx_lb_bits % 4294967296
        give back chain(_sx_bytes32(sx_lb_high), _sx_bytes32(sx_lb_low))
    end
    to _sx_process_blocks(hash, data)
        set sx_pb_hash to hash
        set sx_pb_offset to 0
        while sx_pb_offset + 64 <= length(data)
            set sx_pb_hash to _sx_compress_at(sx_pb_hash, data, sx_pb_offset)
            set sx_pb_offset to sx_pb_offset + 64
        end
        give back {hash: sx_pb_hash, consumed: sx_pb_offset}
    end
    to _sx_digest_continue(initial_hash, message)
        set sx_dc_hash to initial_hash
        set sx_dc_offset to 0
        set sx_dc_len to length(message)
        while sx_dc_offset + 64 <= sx_dc_len
            set sx_dc_hash to _sx_compress_at(sx_dc_hash, message, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        set sx_dc_rem to sx_dc_len - sx_dc_offset
        if sx_dc_offset is 0 then
            set sx_dc_tail to message
        else
            set sx_dc_tail to []
            while sx_dc_offset < sx_dc_len
                set sx_dc_tail to push(sx_dc_tail, message[sx_dc_offset])
                set sx_dc_offset to sx_dc_offset + 1
            end
        end
        set sx_dc_tail to chain(sx_dc_tail, [128])
        while (length(sx_dc_tail) + 8) % 64 is not 0
            set sx_dc_tail to push(sx_dc_tail, 0)
        end
        set sx_dc_tail to chain(sx_dc_tail, _sx_length_bytes(64 + sx_dc_len))
        set sx_dc_offset to 0
        while sx_dc_offset < length(sx_dc_tail)
            set sx_dc_hash to _sx_compress_at(sx_dc_hash, sx_dc_tail, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        give back _sx_hash_bytes(sx_dc_hash)
    end
    to sha256_init()
        set sx_i_hash to []
        set sx_i_index to 0
        while sx_i_index < length(_sx_h0)
            set sx_i_hash to push(sx_i_hash, _sx_h0[sx_i_index])
            set sx_i_index to sx_i_index + 1
        end
        give back {hash: sx_i_hash, buffer: [], length: 0, work: 0}
    end
    to sha256_update(state, data)
        set sx_u_state to _sx_state_guard(state)
        set sx_u_incoming to _sx_to_bytes_limited(data, _sx_max_input_bytes, "data")
        set sx_u_new_length to sx_u_state.length + length(sx_u_incoming)
        if sx_u_new_length > _sx_max_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_input_bytes) + " bytes")
        end
        set sx_u_work_before to _sx_state_work(sx_u_state)
        set sx_u_buffered to length(sx_u_state.buffer) + length(sx_u_incoming)
        set sx_u_update_blocks to math.floor(sx_u_buffered / 64)
        set sx_u_remainder_len to sx_u_buffered % 64
        set sx_u_work_after to sx_u_work_before + sx_u_update_blocks
        // Include the final padding blocks so a state that has reached the
        // budget cannot be advanced to a digest that would exceed it.
        _sx_require_work_blocks(sx_u_work_after + _sx_blocks_for_bytes(sx_u_remainder_len), "SHA-256 update")
        set sx_u_buffer to chain(sx_u_state.buffer, sx_u_incoming)
        set sx_u_processed to _sx_process_blocks(sx_u_state.hash, sx_u_buffer)
        set sx_u_remaining to []
        set sx_u_index to sx_u_processed.consumed
        while sx_u_index < length(sx_u_buffer)
            set sx_u_remaining to push(sx_u_remaining, sx_u_buffer[sx_u_index])
            set sx_u_index to sx_u_index + 1
        end
        give back {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_new_length, work: sx_u_work_after}
    end
    to sha256_final(state)
        set sx_f_state to _sx_state_guard(state)
        _sx_require_work_blocks(_sx_state_work(sx_f_state) + _sx_blocks_for_bytes(length(sx_f_state.buffer)), "SHA-256 final")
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
        give back _sx_to_bytes_limited(value, _hk_max_input_bytes, label)
    end
    to _hk_require_length(value, label)
        if not is_number(value) then
            _sx_fail(label + " must be a number")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " must be a finite number")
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
        give back sha256_digest(data)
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
        give back {inner_hash: _sx_compress_at(_sx_h0, hk_hp_inner_pad, 0), outer_hash: _sx_compress_at(_sx_h0, hk_hp_outer_pad, 0)}
    end
    to _hk_hmac_prepared_bytes(prepared, message_bytes)
        set hk_hd_inner_digest to _sx_digest_continue(prepared.inner_hash, message_bytes)
        give back _sx_digest_continue(prepared.outer_hash, hk_hd_inner_digest)
    end
    to _hk_hmac_prepared(prepared, message)
        give back _hk_hmac_prepared_bytes(prepared, _sx_to_bytes(message))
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
        _sx_require_work_blocks(_hk_extract_work_blocks(length(salt_bytes), length(ikm_bytes)), "HKDF extract")
        give back _hk_hmac_sha256(salt_bytes, ikm_bytes)
    end
    to _hk_expand_bytes(prk_bytes, info_bytes, output_length)
        set hk_eb_okm to []
        if output_length is 0 then
            give back hk_eb_okm
        end
        _sx_require_work_blocks(_hk_expand_work_blocks(length(prk_bytes), length(info_bytes), output_length), "HKDF expand")
        set hk_eb_previous to []
        set hk_eb_counter to 1
        set hk_eb_prepared to _hk_hmac_prepare(prk_bytes)
        while length(hk_eb_okm) < output_length
            if hk_eb_counter > 255 then
                _sx_fail("output length exceeds the RFC 5869 block counter limit")
            end
            set hk_eb_input to chain(hk_eb_previous, info_bytes)
            set hk_eb_input to push(hk_eb_input, hk_eb_counter)
            set hk_eb_previous to _hk_hmac_prepared_bytes(hk_eb_prepared, hk_eb_input)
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
        if length(hk_x_prk) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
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
        _sx_require_work_blocks(_hk_extract_work_blocks(length(hk_d_salt), length(hk_d_ikm)) + _hk_expand_work_blocks(32, length(hk_d_info), hk_d_length), "HKDF derive")
        set hk_d_prk to _hk_extract_bytes(hk_d_salt, hk_d_ikm)
        give back _hk_expand_bytes(hk_d_prk, hk_d_info, hk_d_length)
    end
    to hkdf_sha256(ikm, salt, info, output_length)
        give back hkdf_derive(ikm, salt, info, output_length)
    end
    export hkdf_extract, hkdf_expand, hkdf_derive, hkdf_sha256
    export sha256_init, sha256_update, sha256_final, sha256_digest, sha256_hex
end
