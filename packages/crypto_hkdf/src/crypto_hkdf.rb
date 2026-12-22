module crypto_hkdf
    set _sx_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _sx_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    // Largest SHA-256 one-shot input that fits the reachable 1,024-block
    // budget: 65,527 bytes = 1,023 full blocks plus one final padding block.
    // Anything larger is rejected before text conversion or byte-list copying.
    set _sx_max_input_bytes to 65527
    // Largest single streaming update accepted from a fresh state after
    // reserving the state checksum, final padding, and update work: 65,394
    // bytes (1,021 full blocks, 50 buffered bytes). Updates are also checked
    // against the exact per-state budget before conversion.
    set _sx_max_stream_input_bytes to 65394
    // Reachable bound on a state's processed length. The 1,024-block work cap
    // already implies a 65,536-byte maximum (1,024 * 64), and every real state
    // is additionally capped by _sx_max_input_bytes, so the structural guard
    // uses the same reachable limit instead of an unreachable 2^50 allowance.
    set _sx_max_state_bytes to _sx_max_input_bytes
    // Calibrated for the interpreted bit-level SHA-256 core. A worst-case
    // accepted call performs at most 1,024 compression blocks (about 64 KiB of
    // hashing), which keeps a single request inside a bounded CPU budget while
    // still allowing the 8,160-byte maximum HKDF output with small info.
    set _sx_max_work_blocks to 1024
    set _sx_text_chunk_chars to 4096
    // Global per-field validation ceiling. Execution paths additionally apply
    // role-specific caps derived from the 1,024-block budget before any text
    // preflight or byte-list scan: salt/prk 65,271 bytes (key normalization),
    // ikm 65,335 bytes (message blocks), and info 65,334 bytes (info || 0x01
    // message blocks for one output block). Derived single-shot calls use the
    // tighter combined caps below. Zero-output calls still validate up to this
    // global ceiling because they perform no compression work.
    set _hk_max_input_bytes to 65335
    set _hk_salt_exec_bytes to 65271
    set _hk_ikm_exec_bytes to 65335
    set _hk_info_exec_bytes to 65334
    set _hk_prk_exec_bytes to 65271
    // Exact per-role caps for one-shot derive with nonzero output (minimum
    // 1..32-byte output), reserving both extract and expand overhead.
    set _hk_derive_salt_exec_bytes to 65015
    set _hk_derive_ikm_exec_bytes to 65079
    set _hk_derive_info_exec_bytes to 65078
    // Aggregate byte-validation budget for one HKDF call. This bounds the
    // interpreted UTF-8/byte-list validation and copying work even when the
    // output length is zero and no compression blocks run. With the per-field
    // cap above, two maximum fields fit (130,670 bytes) while a third large
    // field is refused before its bytes are converted.
    set _hk_max_validation_bytes to 131072
    set _hk_max_output_bytes to 8160
    // RFC 5869 HashLen for SHA-256. Extract always emits exactly this many
    // bytes and salt defaults to HashLen zero bytes.
    set _hk_hash_len_bytes to 32
    set _hk_min_prk_bytes to _hk_hash_len_bytes
    // Streaming states are plain records, not capabilities. States produced
    // after at least one compressed block carry an unkeyed, domain-separated
    // SHA-256 checksum over the full state tuple. The checksum detects
    // accidental corruption and naive forgery (a changed tuple without a
    // recomputed tag is rejected), but it is NOT a secret-keyed authenticator:
    // every module member is reachable in this runtime, so a caller that
    // deliberately recomputes the tag can still build a state. States must
    // never cross an untrusted trust boundary; see _sx_state_guard.
    to _sx_fail(reason)
        if not is_text(reason) then
            assert(no, "crypto_hkdf: failure reason must be text")
        end
        assert(no, "crypto_hkdf: " + reason)
    end
    to _sx_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        set sx_ifn_finite to yes
        try
            if value is not value then
                set sx_ifn_finite to no
            end
            if value > 1.7976931348623157e308 then
                set sx_ifn_finite to no
            end
            if value < 0 - 1.7976931348623157e308 then
                set sx_ifn_finite to no
            end
        catch error of Runtime
            // Some hosts raise on NaN/Infinity arithmetic or comparisons
            // instead of producing a non-finite value. Treat that host
            // boundary as a finite-number guard rejection, never as an
            // unprefixed host error.
            set sx_ifn_finite to no
        end
        give back sx_ifn_finite
    end
    to _sx_blocks_for_bytes(byte_length)
        if not _sx_is_finite_number(byte_length) then
            _sx_fail("work budget length must be a finite number")
        end
        if byte_length < 0 then
            _sx_fail("work budget length must not be negative")
        end
        if byte_length is not math.floor(byte_length) then
            _sx_fail("work budget length must be a whole number")
        end
        // SHA-256 padding adds one bit, between zero and 63 zero bits, and an
        // eight-byte length, so ceil((byte_length + 9) / 64) blocks are needed.
        give back math.floor((byte_length + 72) / 64)
    end
    to _sx_require_work_blocks(blocks, label)
        if not is_text(label) then
            _sx_fail("work budget label must be text")
        end
        if not _sx_is_finite_number(blocks) then
            _sx_fail(label + " work budget must be a finite number of compression blocks")
        end
        if blocks < 0 then
            _sx_fail(label + " work budget must not be negative")
        end
        if blocks is not math.floor(blocks) then
            _sx_fail(label + " work budget must be a whole number of compression blocks")
        end
        if blocks > _sx_max_work_blocks then
            _sx_fail(label + " exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        give back blocks
    end
    to _sx_state_work(state)
        // _sx_state_guard requires "work" and pins it to the processed byte
        // count, so the counter can never be omitted or forged here.
        set sx_sw_state to _sx_state_guard(state)
        give back sx_sw_state.work
    end
    to _sx_hmac_key_blocks(key_length)
        // HMAC hashes a key longer than one block before building its pads.
        if not _sx_is_finite_number(key_length) then
            _sx_fail("HMAC key length must be a finite number")
        end
        if key_length < 0 or key_length is not math.floor(key_length) then
            _sx_fail("HMAC key length must be a non-negative whole number")
        end
        if key_length > 64 then
            give back _sx_blocks_for_bytes(key_length)
        end
        give back 0
    end
    to _hk_require_byte_length(value, label)
        if not is_text(label) then
            _sx_fail("length label must be text")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " length must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail(label + " length must be a non-negative whole number")
        end
        give back value
    end
    to _hk_hmac_work_blocks(message_length)
        // Exact HMAC-SHA256 compression-block cost for one message: the inner
        // digest hashes the 64-byte inner pad plus the message, then the outer
        // digest hashes the 64-byte outer pad plus the 32-byte inner digest.
        _hk_require_byte_length(message_length, "HMAC message")
        give back _sx_blocks_for_bytes(64 + message_length) + _sx_blocks_for_bytes(64 + _hk_hash_len_bytes)
    end
    to _hk_extract_work_blocks(salt_length, ikm_length)
        // Optional key normalization plus the inner and outer HMAC digests.
        _hk_require_byte_length(ikm_length, "ikm")
        give back _sx_hmac_key_blocks(salt_length) + _hk_hmac_work_blocks(ikm_length)
    end
    to _hk_expand_work_blocks(prk_length, info_length, output_length)
        _sx_hmac_key_blocks(prk_length)
        _hk_require_byte_length(info_length, "info")
        if not _sx_is_finite_number(output_length) then
            _sx_fail("output length must be a finite number")
        end
        if output_length < 0 or output_length is not math.floor(output_length) then
            _sx_fail("output length must be a non-negative whole number")
        end
        if output_length is 0 then
            give back 0
        end
        set hk_wb_blocks to math.floor((output_length + _hk_hash_len_bytes - 1) / _hk_hash_len_bytes)
        // The first HMAC input is info || 0x01; later inputs add the previous
        // 32-byte block. Every expansion block is a full HMAC (inner pad block,
        // outer pad block, and both digests), not just the message blocks.
        set hk_wb_total to _sx_hmac_key_blocks(prk_length) + _hk_hmac_work_blocks(info_length + 1)
        if hk_wb_blocks > 1 then
            set hk_wb_total to hk_wb_total + (hk_wb_blocks - 1) * _hk_hmac_work_blocks(_hk_hash_len_bytes + info_length + 1)
        end
        give back hk_wb_total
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
    to _sx_bits_guard(value, label)
        if not is_text(label) then
            _sx_fail("bit list label must be text")
        end
        if not is_list(value) then
            _sx_fail(label + " must be a list of 32 bits")
        end
        if length(value) is not 32 then
            _sx_fail(label + " must be a list of 32 bits")
        end
        set sx_bg_index to 0
        while sx_bg_index < 32
            set sx_bg_bit to value[sx_bg_index]
            if sx_bg_bit is not 0 and sx_bg_bit is not 1 then
                _sx_fail(label + " must be a list of 32 bits")
            end
            set sx_bg_index to sx_bg_index + 1
        end
        give back yes
    end
    to _sx_xor8(left, right)
        if not _sx_is_byte(left) or not _sx_is_byte(right) then
            _sx_fail("xor operands must be whole numbers between 0 and 255")
        end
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
    to _sx_bits32(value)
        if not _sx_is_finite_number(value) then
            _sx_fail("32-bit word must be a finite number")
        end
        if value < 0 or value is not math.floor(value) or value > 4294967295 then
            _sx_fail("32-bit word must be a whole number between 0 and 4294967295")
        end
        give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
    end
    to _sx_bits_big_sigma0(a)
        _sx_bits_guard(a, "SHA-256 bit list")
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
        _sx_bits_guard(e, "SHA-256 bit list")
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
        _sx_bits_guard(w, "SHA-256 bit list")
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
        _sx_bits_guard(w, "SHA-256 bit list")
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
        _sx_bits_guard(e, "SHA-256 bit list")
        _sx_bits_guard(f, "SHA-256 bit list")
        _sx_bits_guard(g, "SHA-256 bit list")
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
        _sx_bits_guard(a, "SHA-256 bit list")
        _sx_bits_guard(b, "SHA-256 bit list")
        _sx_bits_guard(c, "SHA-256 bit list")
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
    to _sx_text_chunk_byte_length(chunk)
        set sx_tcb_result to 0 - 1
        try
            set sx_tcb_bytes to bytes.from_text(chunk)
            if bytes.text(sx_tcb_bytes) is chunk then
                set sx_tcb_result to length(sx_tcb_bytes)
            end
        catch error of Runtime
            // Normalize every host conversion failure/problem to the
            // package-level sentinel so callers only observe crypto_hkdf:
            // errors.
            set sx_tcb_result to 0 - 1
        end
        give back sx_tcb_result
    end
    to _sx_text_scalar_indexed()
        // Prove that length/text.slice address Unicode scalar values rather
        // than UTF-16 code units or bytes before relying on fixed-size chunks.
        // Host conversion failures/problems select the whole-string fallback
        // instead of leaking an unprefixed runtime error.
        set sx_tsi_indexed to yes
        try
            set sx_tsi_probe to bytes.text([240, 159, 148, 145])
            if length(sx_tsi_probe) is not 1 then
                set sx_tsi_indexed to no
            end
            if sx_tsi_indexed is yes then
                set sx_tsi_slice to text.slice(sx_tsi_probe, 0, 1)
                if sx_tsi_slice is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
            if sx_tsi_indexed is yes then
                if length(text.slice(sx_tsi_probe + "a", 0, 1)) is not 1 then
                    set sx_tsi_indexed to no
                end
            end
            // Probe a slice that starts past offset zero: a runtime that slices
            // by code unit or byte can still return one character at offset 0,
            // but must return the whole scalar when the offset lands inside it.
            if sx_tsi_indexed is yes then
                if text.slice("a" + sx_tsi_probe, 1, 1) is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
            if sx_tsi_indexed is yes then
                if text.slice(sx_tsi_probe + sx_tsi_probe, 1, 1) is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
        catch error of Runtime
            set sx_tsi_indexed to no
        end
        give back sx_tsi_indexed
    end
    to _sx_text_preflight(value, limit, label)
        if not is_text(label) then
            _sx_fail("text preflight label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        set sx_tp_total to 0
        set sx_tp_length to length(value)
        if not _sx_text_scalar_indexed() then
            // Fallback for code-unit/byte indexing runtimes: validate the
            // whole string at once instead of risking a split scalar.
            set sx_tp_whole to _sx_text_chunk_byte_length(value)
            if sx_tp_whole < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            if sx_tp_whole > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            give back sx_tp_whole
        end
        set sx_tp_offset to 0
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
    to _sx_text_preflight_budget(value, max_limit, label, remaining, context, budget_total)
        // Budget-aware single-pass preflight: aborts as soon as accumulated
        // UTF-8 bytes exceed either the remaining aggregate validation budget
        // or the role-specific byte limit, before full conversion/copying.
        if not is_text(label) or not is_text(context) then
            _sx_fail("budget preflight label and context must be text")
        end
        if not _sx_is_finite_number(budget_total) or budget_total < 0 or budget_total is not math.floor(budget_total) then
            _sx_fail("validation budget total must be a non-negative whole number")
        end
        if not _sx_is_finite_number(max_limit) or max_limit < 0 or max_limit is not math.floor(max_limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not _sx_is_finite_number(remaining) or remaining < 0 or remaining is not math.floor(remaining) then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        set sx_tpb_total to 0
        set sx_tpb_length to length(value)
        if not _sx_text_scalar_indexed() then
            set sx_tpb_whole to _sx_text_chunk_byte_length(value)
            if sx_tpb_whole < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            if sx_tpb_whole > remaining then
                _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
            end
            if sx_tpb_whole > max_limit then
                if max_limit is _hk_max_input_bytes then
                    _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
                end
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
            end
            give back sx_tpb_whole
        end
        set sx_tpb_offset to 0
        while sx_tpb_offset < sx_tpb_length
            set sx_tpb_take to _sx_text_chunk_chars
            if sx_tpb_length - sx_tpb_offset < sx_tpb_take then
                set sx_tpb_take to sx_tpb_length - sx_tpb_offset
            end
            set sx_tpb_chunk to text.slice(value, sx_tpb_offset, sx_tpb_take)
            set sx_tpb_chunk_len to length(sx_tpb_chunk)
            if sx_tpb_chunk_len is 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tpb_chunk_bytes to _sx_text_chunk_byte_length(sx_tpb_chunk)
            if sx_tpb_chunk_bytes < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tpb_total to sx_tpb_total + sx_tpb_chunk_bytes
            if sx_tpb_total > remaining then
                _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
            end
            if sx_tpb_total > max_limit then
                if max_limit is _hk_max_input_bytes then
                    _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
                end
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
            end
            set sx_tpb_offset to sx_tpb_offset + sx_tpb_chunk_len
        end
        give back sx_tpb_total
    end
    to _sx_to_bytes_limited(value, limit, label)
        if not is_text(label) then
            _sx_fail("byte conversion label must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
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
            catch error of Runtime
                // Catch both Runtime failure and Runtime problem so malformed
                // text always becomes a crypto_hkdf: validation error.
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
            if sx_tb_item is 0 then
                set sx_tb_item to 0
            end
            append("sx_tb_bytes", sx_tb_item)
            set sx_tb_index to sx_tb_index + 1
        end
        give back sx_tb_bytes
    end
    to _sx_to_bytes(value)
        give back _sx_to_bytes_limited(value, _sx_max_input_bytes, "data")
    end
    to _sx_bytes_list_guard(data, max_length, label)
        if not is_text(label) then
            _sx_fail("byte list label must be text")
        end
        if not _sx_is_finite_number(max_length) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if max_length < 0 or max_length is not math.floor(max_length) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_list(data) then
            _sx_fail(label + " must be a list of bytes")
        end
        if length(data) > max_length then
            _sx_fail(label + " must be at most " + to_text(max_length) + " bytes")
        end
        set sx_blg_out to []
        set sx_blg_index to 0
        while sx_blg_index < length(data)
            set sx_blg_item to data[sx_blg_index]
            if not _sx_is_byte(sx_blg_item) then
                _sx_fail(label + " byte at index " + to_text(sx_blg_index) + " must be a whole number between 0 and 255")
            end
            // Normalize negative zero and detach from the caller-owned list.
            if sx_blg_item is 0 then
                set sx_blg_item to 0
            end
            append("sx_blg_out", sx_blg_item)
            set sx_blg_index to sx_blg_index + 1
        end
        give back sx_blg_out
    end
    to _sx_hash_words_guard(hash, label)
        if not is_text(label) then
            _sx_fail("hash words label must be text")
        end
        if not is_list(hash) then
            _sx_fail(label + " must be a list of eight 32-bit words")
        end
        if length(hash) is not 8 then
            _sx_fail(label + " must be a list of eight 32-bit words")
        end
        set sx_hwg_index to 0
        while sx_hwg_index < 8
            set sx_hwg_word to hash[sx_hwg_index]
            if not _sx_is_finite_number(sx_hwg_word) then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            if sx_hwg_word is not math.floor(sx_hwg_word) then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            if sx_hwg_word < 0 or sx_hwg_word > 4294967295 then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            set sx_hwg_index to sx_hwg_index + 1
        end
        give back hash
    end
    to _sx_bytes32(value)
        if not _sx_is_finite_number(value) then
            _sx_fail("32-bit byte value must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail("32-bit byte value must be a non-negative whole number")
        end
        if value > 4294967295 then
            _sx_fail("32-bit byte value must be at most 4294967295")
        end
        if value is 0 then
            set value to 0
        end
        set sx_b32_hi0 to value % 256
        set sx_b32_v to (value - sx_b32_hi0) / 256
        set sx_b32_hi1 to sx_b32_v % 256
        set sx_b32_v to (sx_b32_v - sx_b32_hi1) / 256
        set sx_b32_hi2 to sx_b32_v % 256
        set sx_b32_hi3 to (sx_b32_v - sx_b32_hi2) / 256
        give back [sx_b32_hi3, sx_b32_hi2, sx_b32_hi1, sx_b32_hi0]
    end
    to _sx_compress_at_core(initial, data, offset)
        // Bounded single-block core: validates the chaining words, container
        // size, offset range, and the exact 64 accessed bytes before indexing.
        // Local validated-input fast helpers avoid per-round validation in the
        // hot compression loop while the module-level helpers stay guarded.
        to lc_bits32(value)
            give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
        end
        to lc_big_sigma0(a)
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
        to lc_big_sigma1(e)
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
        to lc_small_sigma0(w)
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
        to lc_small_sigma1(w)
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
        to lc_ch(e, f, g)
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
        to lc_maj(a, b, c)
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
        to lc_round_ch_bits(e, f, g)
            give back (lc_big_sigma1(e) + lc_ch(e, f, g)) % 4294967296
        end
        to lc_round_maj_bits(a, b, c)
            give back (lc_big_sigma0(a) + lc_maj(a, b, c)) % 4294967296
        end
        _sx_hash_words_guard(initial, "compression hash")
        if not is_list(data) then
            _sx_fail("compression data must be a list of bytes")
        end
        if length(data) > _sx_max_input_bytes then
            _sx_fail("compression data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        if not _sx_is_finite_number(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset is not math.floor(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset < 0 or offset + 64 > length(data) then
            _sx_fail("compression offset must address a complete 64-byte block")
        end
        set sx_c_bi to 0
        while sx_c_bi < 64
            if not _sx_is_byte(data[offset + sx_c_bi]) then
                _sx_fail("compression block byte at index " + to_text(offset + sx_c_bi) + " must be a whole number between 0 and 255")
            end
            set sx_c_bi to sx_c_bi + 1
        end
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
            set sx_c_wb to push(sx_c_wb, lc_bits32(sx_c_w[sx_c_wi]))
            set sx_c_wi to sx_c_wi + 1
        end
        set sx_c_index to 16
        while sx_c_index < 64
            set sx_c_s0 to lc_small_sigma0(sx_c_wb[sx_c_index - 15])
            set sx_c_s1 to lc_small_sigma1(sx_c_wb[sx_c_index - 2])
            set sx_c_next to (sx_c_s1 + sx_c_w[sx_c_index - 7]) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_s0) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_w[sx_c_index - 16]) % 4294967296
            set sx_c_w to push(sx_c_w, sx_c_next)
            if sx_c_index < 62 then
                set sx_c_wb to push(sx_c_wb, lc_bits32(sx_c_next))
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
        set sx_c_ab to lc_bits32(sx_c_a)
        set sx_c_bb to lc_bits32(sx_c_b)
        set sx_c_cb to lc_bits32(sx_c_c)
        set sx_c_eb to lc_bits32(sx_c_e)
        set sx_c_fb to lc_bits32(sx_c_f)
        set sx_c_gb to lc_bits32(sx_c_g)
        set sx_c_round to 0
        while sx_c_round < 64
            set sx_c_temp1 to (sx_c_h + lc_round_ch_bits(sx_c_eb, sx_c_fb, sx_c_gb)) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + _sx_k[sx_c_round]) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + sx_c_w[sx_c_round]) % 4294967296
            set sx_c_temp2 to lc_round_maj_bits(sx_c_ab, sx_c_bb, sx_c_cb)
            set sx_c_h to sx_c_g
            set sx_c_g to sx_c_f
            set sx_c_gb to sx_c_fb
            set sx_c_f to sx_c_e
            set sx_c_fb to sx_c_eb
            set sx_c_e to (sx_c_d + sx_c_temp1) % 4294967296
            set sx_c_eb to lc_bits32(sx_c_e)
            set sx_c_d to sx_c_c
            set sx_c_c to sx_c_b
            set sx_c_cb to sx_c_bb
            set sx_c_b to sx_c_a
            set sx_c_bb to sx_c_ab
            set sx_c_a to (sx_c_temp1 + sx_c_temp2) % 4294967296
            set sx_c_ab to lc_bits32(sx_c_a)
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
    to _sx_compress_at(initial, data, offset)
        _sx_hash_words_guard(initial, "compression hash")
        set sx_ca_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "compression data")
        if not _sx_is_finite_number(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset is not math.floor(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset < 0 or offset + 64 > length(sx_ca_data) then
            _sx_fail("compression offset must address a complete 64-byte block")
        end
        give back _sx_compress_at_core(initial, sx_ca_data, offset)
    end
    to _sx_state_guard(state)
        if state is nothing then
            give back sha256_init()
        end
        if not is_record(state) then
            _sx_fail("state must be a record returned by sha256_init or sha256_update")
        end
        if not ("hash" is in keys(state)) or not ("buffer" is in keys(state)) or not ("length" is in keys(state)) or not ("work" is in keys(state)) then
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
        set sx_sg_buffer to []
        set sx_sg_index to 0
        while sx_sg_index < length(state.buffer)
            set sx_sg_byte to state.buffer[sx_sg_index]
            if not _sx_is_byte(sx_sg_byte) then
                _sx_fail("state buffer must be a list of bytes")
            end
            if sx_sg_byte is 0 then
                set sx_sg_byte to 0
            end
            set sx_sg_buffer to push(sx_sg_buffer, sx_sg_byte)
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
        // "work" is a required field (checked above), so its validation is
        // unconditional here.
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
        // The work counter is not caller-trusted bookkeeping: it must match the
        // number of full blocks implied by the processed byte length. A state
        // that claims fewer blocks than it processed (for example work=0 with a
        // large length) could otherwise reset the aggregate streaming budget.
        set sx_sg_expected_work to math.floor((state.length - length(state.buffer)) / 64)
        if state.work is not sx_sg_expected_work then
            _sx_fail("state work is inconsistent with the processed byte length")
        end
        // Trust boundary: streaming states are plain records for compatibility
        // with callers that inspect/round-trip them. The optional `auth` field
        // is an unkeyed integrity checksum, not a MAC, so states are not
        // authenticated capabilities and must not cross an untrusted trust
        // boundary. Within
        // the record shape we still pin the one externally checkable hash
        // invariant: before any full block is compressed (work=0), the
        // chaining words must equal the SHA-256 IV. Forged hash/buffer records
        // that have not processed a block are therefore rejected.
        if sx_sg_expected_work is 0 then
            set sx_sg_index to 0
            while sx_sg_index < 8
                if state.hash[sx_sg_index] is not _sx_h0[sx_sg_index] then
                    _sx_fail("state hash is inconsistent with the processed byte length")
                end
                set sx_sg_index to sx_sg_index + 1
            end
        end
        // Normalize negative zero on the public counters.
        set sx_sg_length to state.length
        if sx_sg_length is 0 then
            set sx_sg_length to 0
        end
        set sx_sg_work to state.work
        if sx_sg_work is 0 then
            set sx_sg_work to 0
        end
        // Validate the optional authentication tag's shape when present.
        if "auth" is in keys(state) then
            if not is_list(state.auth) then
                _sx_fail("state auth must be a list of bytes")
            end
            if length(state.auth) is not 32 then
                _sx_fail("state auth must be 32 bytes")
            end
            set sx_sg_index to 0
            while sx_sg_index < 32
                if not _sx_is_byte(state.auth[sx_sg_index]) then
                    _sx_fail("state auth must be a list of bytes")
                end
                set sx_sg_index to sx_sg_index + 1
            end
        end
        // Return a fresh, detached record instead of mutating the caller's
        // record: reusing the caller-owned hash/buffer lists after an
        // update/final must not be able to alter the validated state, and the
        // caller's record itself must stay untouched.
        if "auth" is in keys(state) then
            set sx_sg_auth to []
            set sx_sg_index to 0
            while sx_sg_index < length(state.auth)
                set sx_sg_auth_byte to state.auth[sx_sg_index]
                if sx_sg_auth_byte is 0 then
                    set sx_sg_auth_byte to 0
                end
                set sx_sg_auth to push(sx_sg_auth, sx_sg_auth_byte)
                set sx_sg_index to sx_sg_index + 1
            end
            give back {hash: chain([], state.hash), buffer: sx_sg_buffer, length: sx_sg_length, work: sx_sg_work, auth: sx_sg_auth}
        end
        give back {hash: chain([], state.hash), buffer: sx_sg_buffer, length: sx_sg_length, work: sx_sg_work}
    end
    to _sx_hash_bytes(hash)
        _sx_hash_words_guard(hash, "hash")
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
        if byte_length is 0 then
            set byte_length to 0
        end
        set sx_lb_bits to byte_length * 8
        set sx_lb_high to (sx_lb_bits - sx_lb_bits % 4294967296) / 4294967296
        set sx_lb_low to sx_lb_bits % 4294967296
        give back chain(_sx_bytes32(sx_lb_high), _sx_bytes32(sx_lb_low))
    end
    to _sx_bytes_equal_ct(left, right)
        // Constant-time comparison over equal-length byte lists: always walks
        // every position and accumulates a mismatch flag.
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        set sx_bec_mismatch to 0
        set sx_bec_index to 0
        while sx_bec_index < length(left)
            if left[sx_bec_index] is not right[sx_bec_index] then
                set sx_bec_mismatch to 1
            end
            set sx_bec_index to sx_bec_index + 1
        end
        if sx_bec_mismatch is 0 then
            give back yes
        end
        give back no
    end
    to _sx_host_digest_from_hex(hex_text)
        // Validate and decode the native hash output. Any malformed or failing
        // host result is normalized to a crypto_hkdf: error instead of leaking
        // an unprefixed runtime failure.
        if not is_text(hex_text) then
            _sx_fail("hash.sha256 returned non-text output")
        end
        if length(hex_text) is not 64 then
            _sx_fail("hash.sha256 returned a digest that is not 64 hex characters")
        end
        set sx_hdh_bytes to []
        set sx_hdh_ok to yes
        try
            set sx_hdh_bytes to hex.decode(hex_text)
        catch error of Runtime
            set sx_hdh_ok to no
        end
        if not sx_hdh_ok then
            _sx_fail("hash.sha256 returned malformed hex output")
        end
        if not is_list(sx_hdh_bytes) or length(sx_hdh_bytes) is not 32 then
            _sx_fail("hash.sha256 returned a digest that is not 32 bytes")
        end
        set sx_hdh_index to 0
        while sx_hdh_index < 32
            if not _sx_is_byte(sx_hdh_bytes[sx_hdh_index]) then
                _sx_fail("hash.sha256 returned a digest with invalid byte values")
            end
            set sx_hdh_index to sx_hdh_index + 1
        end
        give back sx_hdh_bytes
    end
    to _sx_local_sha256(message)
        // Self-contained local one-shot SHA-256 over a validated byte list.
        // Used for the import-time cross-check against the native primitive and
        // as an independent oracle in tests.
        set sx_ls_message to _sx_bytes_list_guard(message, _sx_max_input_bytes, "local message")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_ls_message)), "local SHA-256")
        set sx_ls_tail to chain([], sx_ls_message)
        set sx_ls_tail to push(sx_ls_tail, 128)
        while (length(sx_ls_tail) + 8) % 64 is not 0
            set sx_ls_tail to push(sx_ls_tail, 0)
        end
        set sx_ls_tail to chain(sx_ls_tail, _sx_length_bytes(length(sx_ls_message)))
        set sx_ls_hash to chain([], _sx_h0)
        set sx_ls_offset to 0
        while sx_ls_offset < length(sx_ls_tail)
            set sx_ls_hash to _sx_compress_at_core(sx_ls_hash, sx_ls_tail, sx_ls_offset)
            set sx_ls_offset to sx_ls_offset + 64
        end
        give back _sx_hash_bytes(sx_ls_hash)
    end
    to _sx_host_sha256(data)
        // Validated single entry point to the runtime's native `hash.sha256`
        // binding. The complete byte list is checked before the primitive sees
        // it, the exact compression-block cost is charged, and malformed or
        // failing host output fails closed with a prefixed error. The binding
        // is a runtime builtin, not a user module: `set hash to ...` and a
        // same-named module do not shadow it (pinned by the shadowing test).
        set sx_hs_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "hash input")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_hs_data)), "SHA-256")
        set sx_hs_hex to nothing
        set sx_hs_ok to yes
        try
            set sx_hs_hex to hash.sha256(sx_hs_data)
        catch error of Runtime
            set sx_hs_ok to no
        end
        if not sx_hs_ok then
            _sx_fail("hash.sha256 failed")
        end
        give back _sx_host_digest_from_hex(sx_hs_hex)
    end
    to _sx_sha256_bytes(data)
        // Public one-shot digest path. The host binding is the only bulk
        // primitive that fits the interpreter step budget; its work is charged
        // exactly, and there is no per-call probe or revalidation hash.
        give back _sx_host_sha256(data)
    end
    to _sx_host_self_check()
        // Import-time cross-check of the native primitive against the local
        // core, including a multi-block probe. A diverging host fails closed at
        // import instead of returning attacker-controlled digests later. This
        // runs once during module initialization and is not part of any
        // request's work budget; per-call paths contain no extra hashing.
        set sx_hsc_probe to bytes.from_text("abc")
        set sx_hsc_host to _sx_host_sha256(sx_hsc_probe)
        set sx_hsc_local to _sx_local_sha256(sx_hsc_probe)
        if not _sx_bytes_equal_ct(sx_hsc_host, sx_hsc_local) then
            _sx_fail("hash.sha256 failed the local SHA-256 cross-check")
        end
        set sx_hsc_probe2 to []
        set sx_hsc_i to 0
        while sx_hsc_i < 130
            set sx_hsc_probe2 to push(sx_hsc_probe2, sx_hsc_i % 251)
            set sx_hsc_i to sx_hsc_i + 1
        end
        set sx_hsc_host2 to _sx_host_sha256(sx_hsc_probe2)
        set sx_hsc_local2 to _sx_local_sha256(sx_hsc_probe2)
        if not _sx_bytes_equal_ct(sx_hsc_host2, sx_hsc_local2) then
            _sx_fail("hash.sha256 failed the multi-block local SHA-256 cross-check")
        end
        give back yes
    end
    to _sx_state_tag_material(hash, buffer, length_total, work_blocks)
        // Domain-separated checksum material: label, NUL separator, then the
        // full state tuple (eight chaining words, buffered byte count, buffer
        // bytes, total length, and work blocks). Full validation keeps this
        // reachable helper from leaking raw host/runtime failures or unbounded
        // copies.
        set sx_stm_hash_bytes to _sx_hash_bytes(hash)
        set sx_stm_buffer to _sx_bytes_list_guard(buffer, 63, "state tag buffer")
        if not _sx_is_finite_number(length_total) or length_total < 0 or length_total is not math.floor(length_total) then
            _sx_fail("state tag length must be a non-negative whole number")
        end
        if not _sx_is_finite_number(work_blocks) or work_blocks < 0 or work_blocks is not math.floor(work_blocks) then
            _sx_fail("state tag work must be a non-negative whole number")
        end
        set sx_stm_mat to bytes.from_text("crypto_hkdf/state-tag/v1")
        set sx_stm_mat to push(sx_stm_mat, 0)
        set sx_stm_mat to chain(sx_stm_mat, sx_stm_hash_bytes)
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(length(sx_stm_buffer)))
        set sx_stm_mat to chain(sx_stm_mat, sx_stm_buffer)
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(length_total))
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(work_blocks))
        give back sx_stm_mat
    end
    to _sx_state_tag_work_blocks(buffer_length)
        // Exact SHA-256 block cost of one state checksum over the
        // domain-separated material: the label (24 bytes), NUL separator, eight
        // hash words, the buffered-byte count, the buffer, the total length,
        // and the work count (69 bytes plus the buffer).
        if not _sx_is_finite_number(buffer_length) or buffer_length < 0 or buffer_length is not math.floor(buffer_length) then
            _sx_fail("state tag buffer length must be a non-negative whole number")
        end
        if buffer_length > 63 then
            _sx_fail("state tag buffer must be shorter than one SHA-256 block")
        end
        give back _sx_blocks_for_bytes(69 + buffer_length)
    end
    to _sx_state_tag(hash, buffer, length_total, work_blocks)
        // Unkeyed, domain-separated integrity checksum. This is deliberately
        // not a secret-keyed MAC: no per-process key exists, so nothing secret
        // is exposed by this reachable helper. It rejects corrupted or naively
        // forged state tuples; it does not turn plain records into capabilities.
        set sx_st_mat to _sx_state_tag_material(hash, buffer, length_total, work_blocks)
        give back _sx_host_sha256(sx_st_mat)
    end
    to _sx_state_authentic(state)
        // States that have compressed blocks must carry a checksum that matches
        // their full tuple. This catches corruption and naive forgery (including
        // a forged work>0 state with no tag or a copied tag). It is an
        // integrity check, not a secret-keyed capability: see _sx_state_guard.
        set sx_sa_state to _sx_state_guard(state)
        if sx_sa_state.work <= 0 then
            give back yes
        end
        if not ("auth" is in keys(sx_sa_state)) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        set sx_sa_expected to _sx_state_tag(sx_sa_state.hash, sx_sa_state.buffer, sx_sa_state.length, sx_sa_state.work)
        if not _sx_bytes_equal_ct(sx_sa_expected, sx_sa_state.auth) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        give back yes
    end
    to _sx_process_blocks(hash, data)
        _sx_hash_words_guard(hash, "block hash")
        if not is_list(data) then
            _sx_fail("block data must be a list of bytes")
        end
        if length(data) > _sx_max_input_bytes then
            _sx_fail("block data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(math.floor(length(data) / 64), "SHA-256 block processing")
        set sx_pb_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "block data")
        // Always start from a fresh list so a zero-block call cannot return a
        // state whose hash aliases the caller's (possibly reusable) input.
        set sx_pb_hash to chain([], hash)
        set sx_pb_offset to 0
        while sx_pb_offset + 64 <= length(sx_pb_data)
            set sx_pb_hash to _sx_compress_at_core(sx_pb_hash, sx_pb_data, sx_pb_offset)
            set sx_pb_offset to sx_pb_offset + 64
        end
        give back {hash: sx_pb_hash, consumed: sx_pb_offset}
    end
    to _sx_digest_continue(initial_hash, message)
        _sx_hash_words_guard(initial_hash, "continuation hash")
        if not is_list(message) then
            _sx_fail("continuation message must be a list of bytes")
        end
        if length(message) > _sx_max_input_bytes then
            _sx_fail("continuation message must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_sx_blocks_for_bytes(64 + length(message)), "SHA-256 continuation")
        set sx_dc_message to _sx_bytes_list_guard(message, _sx_max_input_bytes, "continuation message")
        set sx_dc_hash to initial_hash
        set sx_dc_offset to 0
        set sx_dc_len to length(sx_dc_message)
        while sx_dc_offset + 64 <= sx_dc_len
            set sx_dc_hash to _sx_compress_at_core(sx_dc_hash, sx_dc_message, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        set sx_dc_rem to sx_dc_len - sx_dc_offset
        if sx_dc_offset is 0 then
            set sx_dc_tail to chain([], sx_dc_message)
        else
            set sx_dc_tail to []
            while sx_dc_offset < sx_dc_len
                set sx_dc_tail to push(sx_dc_tail, sx_dc_message[sx_dc_offset])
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
            set sx_dc_hash to _sx_compress_at_core(sx_dc_hash, sx_dc_tail, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        give back _sx_hash_bytes(sx_dc_hash)
    end
    to _sx_require_nonneg_whole(value, label)
        if not is_text(label) then
            _sx_fail("whole-number label must be text")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail(label + " must be a non-negative whole number")
        end
        give back value
    end
    to _sx_update_intra_cost(work_total_blocks, verify_blocks, low_rem, high_rem)
        // Minimum total block cost for a fixed total-length block count and a
        // remainder interval. The state checksum is only attached when at
        // least one block has been processed.
        _sx_require_nonneg_whole(work_total_blocks, "update work total")
        _sx_require_nonneg_whole(verify_blocks, "update verification blocks")
        _sx_require_nonneg_whole(low_rem, "update low remainder")
        _sx_require_nonneg_whole(high_rem, "update high remainder")
        if low_rem > 63 or high_rem > 63 then
            _sx_fail("update remainder must be between 0 and 63")
        end
        if low_rem > high_rem then
            _sx_fail("update remainder range must be ordered")
        end
        set sx_uic_work to work_total_blocks
        if sx_uic_work is 0 then
            // Only padding applies; no state checksum is generated.
            if low_rem <= 55 then
                give back 1
            end
            give back 2
        end
        if low_rem <= 50 then
            give back sx_uic_work + 3 + verify_blocks
        end
        if low_rem <= 55 then
            give back sx_uic_work + 4 + verify_blocks
        end
        give back sx_uic_work + 5 + verify_blocks
    end
    to _sx_update_min_total_cost(state_work, verify_blocks, lower_total, upper_total)
        // Minimum exact block cost over all achievable total byte lengths in
        // [lower_total, upper_total]. Used to reject over-budget updates
        // before converting/copying untrusted input without rejecting valid
        // padding-boundary transitions.
        _sx_require_nonneg_whole(state_work, "update state work")
        _sx_require_nonneg_whole(verify_blocks, "update verification blocks")
        _sx_require_nonneg_whole(lower_total, "update lower length")
        _sx_require_nonneg_whole(upper_total, "update upper length")
        if lower_total > upper_total then
            _sx_fail("update length range must be ordered")
        end
        set sx_umc_low_w to math.floor(lower_total / 64)
        set sx_umc_low_r to lower_total % 64
        set sx_umc_high_w to math.floor(upper_total / 64)
        set sx_umc_high_r to upper_total % 64
        if sx_umc_low_w is sx_umc_high_w then
            give back _sx_update_intra_cost(sx_umc_low_w, verify_blocks, sx_umc_low_r, sx_umc_high_r)
        end
        set sx_umc_first to _sx_update_intra_cost(sx_umc_low_w, verify_blocks, sx_umc_low_r, 63)
        // Within the next and later block ranges, the minimum is always at
        // remainder 0 and increases by one block per range.
        set sx_umc_next to sx_umc_low_w + 4 + verify_blocks
        if sx_umc_next < sx_umc_first then
            give back sx_umc_next
        end
        give back sx_umc_first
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
        // Authenticate the incoming state before touching untrusted input:
        // forged work>0 states must be rejected without paying for text/UTF-8
        // conversion, byte-list validation, or preflight scanning.
        set sx_u_verify_blocks to 0
        if sx_u_state.work > 0 then
            set sx_u_verify_blocks to _sx_state_tag_work_blocks(length(sx_u_state.buffer))
        end
        _sx_state_authentic(sx_u_state)
        // Cheap pre-conversion bounds: validate the container type and reject
        // inputs whose declared scalar/item count already blows the reachable
        // input or work budget, before UTF-8 conversion or byte-list validation.
        if not is_text(data) and not is_list(data) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_u_declared_length to length(data)
        if sx_u_declared_length > _sx_max_stream_input_bytes then
            _sx_fail("data must be at most " + to_text(_sx_max_stream_input_bytes) + " bytes (streaming maximum; one-shot data must be at most " + to_text(_sx_max_input_bytes) + " bytes); SHA-256 update exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        // Both Unicode scalar counts and byte-list item counts are lower bounds
        // on the encoded byte length. Reserve verification/tag/padding
        // overhead before conversion so an over-budget update is rejected
        // without materializing or scanning the input.
        set sx_u_lower_length to sx_u_state.length + sx_u_declared_length
        if sx_u_lower_length > _sx_max_stream_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_stream_input_bytes) + " bytes")
        end
        if is_list(data) then
            set sx_u_upper_length to sx_u_lower_length
        else
            set sx_u_max_extra to sx_u_declared_length * 4
            if sx_u_max_extra > _sx_max_stream_input_bytes then
                set sx_u_max_extra to _sx_max_stream_input_bytes
            end
            set sx_u_upper_length to sx_u_state.length + sx_u_max_extra
        end
        set sx_u_early_cost to _sx_update_min_total_cost(sx_u_state.work, sx_u_verify_blocks, sx_u_lower_length, sx_u_upper_length)
        _sx_require_work_blocks(sx_u_early_cost, "SHA-256 update")
        set sx_u_incoming_limit to _sx_max_stream_input_bytes - sx_u_state.length
        set sx_u_incoming to _sx_to_bytes_limited(data, sx_u_incoming_limit, "data")
        set sx_u_new_length to sx_u_state.length + length(sx_u_incoming)
        if sx_u_new_length > _sx_max_stream_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_stream_input_bytes) + " bytes")
        end
        // sx_u_state was already validated and normalized by _sx_state_guard.
        set sx_u_work_before to sx_u_state.work
        set sx_u_buffered to length(sx_u_state.buffer) + length(sx_u_incoming)
        set sx_u_update_blocks to math.floor(sx_u_buffered / 64)
        set sx_u_remainder_len to sx_u_buffered % 64
        set sx_u_work_after to sx_u_work_before + sx_u_update_blocks
        // Charge every compression block this call can reach: the new full
        // blocks, the final padding blocks, verification of the incoming state
        // tag, and generation of the resulting state tag. Without the tag
        // charges a max-budget stream could force unaccounted HMAC work.
        set sx_u_reserved_blocks to _sx_blocks_for_bytes(sx_u_remainder_len) + sx_u_verify_blocks
        if sx_u_work_after > 0 then
            set sx_u_reserved_blocks to sx_u_reserved_blocks + _sx_state_tag_work_blocks(sx_u_remainder_len)
        end
        _sx_require_work_blocks(sx_u_work_after + sx_u_reserved_blocks, "SHA-256 update")
        set sx_u_buffer to chain(sx_u_state.buffer, sx_u_incoming)
        set sx_u_processed to _sx_process_blocks(sx_u_state.hash, sx_u_buffer)
        set sx_u_remaining to []
        set sx_u_index to sx_u_processed.consumed
        while sx_u_index < length(sx_u_buffer)
            set sx_u_remaining to push(sx_u_remaining, sx_u_buffer[sx_u_index])
            set sx_u_index to sx_u_index + 1
        end
        set sx_u_result to {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_new_length, work: sx_u_work_after}
        if sx_u_work_after > 0 then
            // Attach a per-state HMAC-SHA256 tag over the complete resulting
            // tuple. No global registry is needed, so unrelated streams can
            // never evict or invalidate this live state.
            set sx_u_result to {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_new_length, work: sx_u_work_after, auth: _sx_state_tag(sx_u_result.hash, sx_u_result.buffer, sx_u_result.length, sx_u_result.work)}
        end
        give back sx_u_result
    end
    to sha256_final(state)
        set sx_f_state to _sx_state_guard(state)
        // Authenticate before any padding/digest work so forged states fail
        // closed at the earliest possible point.
        set sx_f_verify_blocks to 0
        if sx_f_state.work > 0 then
            set sx_f_verify_blocks to _sx_state_tag_work_blocks(length(sx_f_state.buffer))
        end
        _sx_state_authentic(sx_f_state)
        _sx_require_work_blocks(sx_f_state.work + _sx_blocks_for_bytes(length(sx_f_state.buffer)) + sx_f_verify_blocks, "SHA-256 final")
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
        // One-shot hashing uses the self-contained local SHA-256 core after
        // these budget checks. No host primitive is consulted, so builtin
        // shadowing/replacement cannot change results or escape the work cap;
        // the exact block cost is charged by _sx_sha256_bytes.
        if not is_text(data) and not is_list(data) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_d_declared to length(data)
        if sx_d_declared > _sx_max_input_bytes then
            _sx_fail("data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_sx_blocks_for_bytes(sx_d_declared), "SHA-256 update")
        set sx_d_bytes to _sx_to_bytes_limited(data, _sx_max_input_bytes, "data")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_d_bytes)), "SHA-256 update")
        give back _sx_sha256_bytes(sx_d_bytes)
    end
    to sha256_hex(data)
        give back hex.encode(sha256_digest(data))
    end
    to _hk_require_validation(total, label)
        if not _sx_is_finite_number(total) or total < 0 or total is not math.floor(total) then
            _sx_fail("validation byte total must be a non-negative whole number")
        end
        if not is_text(label) then
            _sx_fail("validation label must be text")
        end
        if total > _hk_max_validation_bytes then
            _sx_fail(label + " input validation exceeds the aggregate validation budget of " + to_text(_hk_max_validation_bytes) + " bytes")
        end
        give back total
    end
    to _hk_work_fail(context, label, max_bytes)
        if not is_text(context) then
            _sx_fail("work failure context must be text")
        end
        set hk_wf_msg to context + " exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks"
        if max_bytes is not nothing then
            if not is_text(label) then
                _sx_fail("work failure label must be text")
            end
            if not _sx_is_finite_number(max_bytes) or max_bytes < 0 or max_bytes is not math.floor(max_bytes) then
                _sx_fail("work failure byte limit must be a non-negative whole number")
            end
            set hk_wf_msg to hk_wf_msg + " (" + label + " must be at most " + to_text(max_bytes) + " bytes for this operation)"
        end
        _sx_fail(hk_wf_msg)
    end
    to _hk_declared_length(value, label, allow_nothing)
        if not is_text(label) then
            _sx_fail("declared length label must be text")
        end
        if allow_nothing and value is nothing then
            give back nothing
        end
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        set hk_dl_len to length(value)
        if hk_dl_len > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        give back hk_dl_len
    end
    to _hk_optional_lower_length(value, label)
        set hk_oll_declared to _hk_declared_length(value, label, yes)
        if hk_oll_declared is nothing then
            give back 0
        end
        give back hk_oll_declared
    end
    to _hk_output_positive(value)
        if not is_number(value) then
            give back no
        end
        if not _sx_is_finite_number(value) then
            give back no
        end
        if value < 0 or value is not math.floor(value) then
            give back no
        end
        if value > _hk_max_output_bytes then
            give back no
        end
        if value is 0 then
            give back no
        end
        give back yes
    end
    to _hk_convert_preflighted(value, label)
        // Convert text after validating its UTF-8 scalar sequence and global
        // byte bound. Direct calls cannot skip preflight and force unbounded
        // conversion; public callers also pass already-preflighted values.
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        _sx_text_preflight(value, _hk_max_input_bytes, label)
        set hk_cp_bytes to []
        set hk_cp_ok to yes
        try
            set hk_cp_bytes to bytes.from_text(value)
            if bytes.text(hk_cp_bytes) is not value then
                set hk_cp_ok to no
            end
        catch error of Runtime
            set hk_cp_ok to no
        end
        if not hk_cp_ok then
            _sx_fail(label + " must contain only valid Unicode scalar values")
        end
        give back hk_cp_bytes
    end
    to _hk_text_bytes_preflighted(value, limit, label)
        // Direct-call hardened entry point: never trust a caller's claim that
        // preflight already ran. Validate and preflight before conversion.
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if limit > _hk_max_input_bytes then
            _sx_fail(label + " byte limit must be at most " + to_text(_hk_max_input_bytes))
        end
        set hk_tbp_checked to _sx_text_preflight(value, limit, label)
        set hk_tbp_bytes to _hk_convert_preflighted(value, label)
        if hk_tbp_checked > limit or length(hk_tbp_bytes) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        give back hk_tbp_bytes
    end
    to _hk_list_bytes(value, limit, label)
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_list(value) then
            _sx_fail(label + " must be a list of bytes")
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set hk_lb_bytes to []
        set hk_lb_index to 0
        while hk_lb_index < length(value)
            set hk_lb_item to value[hk_lb_index]
            if not _sx_is_byte(hk_lb_item) then
                _sx_fail("byte at index " + to_text(hk_lb_index) + " must be a whole number between 0 and 255")
            end
            // Normalize negative zero to positive zero in the copied byte list.
            if hk_lb_item is 0 then
                set hk_lb_item to 0
            end
            append("hk_lb_bytes", hk_lb_item)
            set hk_lb_index to hk_lb_index + 1
        end
        give back hk_lb_bytes
    end
    to _hk_field_limited(value, label, context, charged, max_limit)
        // Single-pass field preparation: validate shape, check remaining and
        // role-specific budget BEFORE any text preflight or list scan, then
        // preflight with the remaining allowance, convert once, and detach.
        if not is_text(label) or not is_text(context) then
            _sx_fail("field label and context must be text")
        end
        if not _sx_is_finite_number(charged) or charged < 0 or charged is not math.floor(charged) then
            _sx_fail("charged validation bytes must be a non-negative whole number")
        end
        if not _sx_is_finite_number(max_limit) or max_limit < 0 or max_limit is not math.floor(max_limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        set hk_fl_declared to length(value)
        set hk_fl_remaining to _hk_max_validation_bytes - charged
        if hk_fl_remaining < 0 then
            _hk_require_validation(charged, context)
        end
        if hk_fl_declared > hk_fl_remaining then
            _hk_require_validation(charged + hk_fl_declared, context)
        end
        if hk_fl_declared > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if max_limit < _hk_max_input_bytes and hk_fl_declared > max_limit then
            _hk_work_fail(context, label, max_limit)
        end
        if is_text(value) then
            _sx_text_preflight_budget(value, max_limit, label, hk_fl_remaining, context, _hk_max_validation_bytes)
            give back _hk_convert_preflighted(value, label)
        end
        give back _hk_list_bytes(value, max_limit, label)
    end
    to _hk_field(value, label, context, charged)
        give back _hk_field_limited(value, label, context, charged, _hk_max_input_bytes)
    end
    to _hk_salt_field_limited(salt, context, charged, max_limit)
        if not is_text(context) then
            _sx_fail("field context must be text")
        end
        _sx_require_nonneg_whole(charged, "charged validation bytes")
        _sx_require_nonneg_whole(max_limit, "salt byte limit")
        if salt is nothing then
            set hk_sf_zeros to []
            set hk_sf_index to 0
            while hk_sf_index < _hk_hash_len_bytes
                set hk_sf_zeros to push(hk_sf_zeros, 0)
                set hk_sf_index to hk_sf_index + 1
            end
            give back hk_sf_zeros
        end
        give back _hk_field_limited(salt, "salt", context, charged, max_limit)
    end
    to _hk_salt_field(salt, context, charged)
        give back _hk_salt_field_limited(salt, context, charged, _hk_max_input_bytes)
    end
    to _hk_info_field_limited(info, context, charged, max_limit)
        if not is_text(context) then
            _sx_fail("field context must be text")
        end
        _sx_require_nonneg_whole(charged, "charged validation bytes")
        _sx_require_nonneg_whole(max_limit, "info byte limit")
        if info is nothing then
            give back []
        end
        give back _hk_field_limited(info, "info", context, charged, max_limit)
    end
    to _hk_info_field(info, context, charged)
        give back _hk_info_field_limited(info, context, charged, _hk_max_input_bytes)
    end
    to _hk_require_length(value, label)
        if not is_text(label) then
            _sx_fail("length label must be text")
        end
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
        // Normalize negative zero so the returned length is always +0.
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _hk_fast_pads(key_bytes)
        set hk_fp_key to _sx_bytes_list_guard(key_bytes, _sx_max_input_bytes, "HMAC key")
        if length(hk_fp_key) > 64 then
            _sx_require_work_blocks(_sx_hmac_key_blocks(length(hk_fp_key)), "HMAC key normalization")
            set hk_fp_key to _sx_sha256_bytes(hk_fp_key)
        end
        set hk_fp_inner to []
        set hk_fp_outer to []
        set hk_fp_i to 0
        while hk_fp_i < 64
            set hk_fp_byte to 0
            if hk_fp_i < length(hk_fp_key) then
                set hk_fp_byte to hk_fp_key[hk_fp_i]
            end
            set hk_fp_inner to push(hk_fp_inner, _sx_xor8(hk_fp_byte, 54))
            set hk_fp_outer to push(hk_fp_outer, _sx_xor8(hk_fp_byte, 92))
            set hk_fp_i to hk_fp_i + 1
        end
        give back {inner: hk_fp_inner, outer: hk_fp_outer}
    end
    to _hk_fast_hmac_padded(pads, message_bytes)
        // Direct-call hardened helper: validate pads and message, charge the
        // complete HMAC block cost before scanning/copying, then hash with the
        // normalized detached lists. The two SHA-256 calls together remain
        // inside the single aggregate 1,024-block budget.
        if not is_record(pads) then
            _sx_fail("HMAC pads must be a record with inner and outer byte lists")
        end
        if not ("inner" is in keys(pads)) or not ("outer" is in keys(pads)) then
            _sx_fail("HMAC pads must be a record with inner and outer byte lists")
        end
        set hk_fh_inner_pad to _sx_bytes_list_guard(pads.inner, 64, "HMAC inner pad")
        set hk_fh_outer_pad to _sx_bytes_list_guard(pads.outer, 64, "HMAC outer pad")
        if length(hk_fh_inner_pad) is not 64 then
            _sx_fail("HMAC inner pad must be 64 bytes")
        end
        if length(hk_fh_outer_pad) is not 64 then
            _sx_fail("HMAC outer pad must be 64 bytes")
        end
        if not is_list(message_bytes) then
            _sx_fail("HMAC message must be a list of bytes")
        end
        if length(message_bytes) > _sx_max_input_bytes then
            _sx_fail("HMAC message must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_hk_hmac_work_blocks(length(message_bytes)), "HMAC")
        set hk_fh_message to _sx_bytes_list_guard(message_bytes, _hk_ikm_exec_bytes, "HMAC message")
        set hk_fh_inner_msg to chain(hk_fh_inner_pad, hk_fh_message)
        set hk_fh_inner to _sx_sha256_bytes(hk_fh_inner_msg)
        set hk_fh_outer_msg to chain(hk_fh_outer_pad, hk_fh_inner)
        give back _sx_sha256_bytes(hk_fh_outer_msg)
    end
    to _hk_hmac_sha256(key, message)
        set hk_hs_key_len to _hk_declared_length(key, "HMAC key", no)
        set hk_hs_msg_len to _hk_declared_length(message, "HMAC message", no)
        set hk_hs_lower_work to _hk_extract_work_blocks(hk_hs_key_len, hk_hs_msg_len)
        if hk_hs_lower_work > _sx_max_work_blocks then
            _sx_fail("HMAC exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        set hk_hs_key to _sx_to_bytes(key)
        set hk_hs_message to _sx_to_bytes(message)
        _sx_require_work_blocks(_hk_extract_work_blocks(length(hk_hs_key), length(hk_hs_message)), "HMAC")
        give back _hk_fast_hmac_padded(_hk_fast_pads(hk_hs_key), hk_hs_message)
    end
    to _hk_extract_bytes(salt_bytes, ikm_bytes)
        if not is_list(salt_bytes) then
            _sx_fail("salt must be a list of bytes")
        end
        if not is_list(ikm_bytes) then
            _sx_fail("ikm must be a list of bytes")
        end
        if length(salt_bytes) > _hk_max_input_bytes then
            _sx_fail("salt must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(ikm_bytes) > _hk_max_input_bytes then
            _sx_fail("ikm must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_hk_extract_work_blocks(length(salt_bytes), length(ikm_bytes)), "HKDF extract")
        set hk_eb_salt to _sx_bytes_list_guard(salt_bytes, _hk_salt_exec_bytes, "salt")
        set hk_eb_ikm to _sx_bytes_list_guard(ikm_bytes, _hk_ikm_exec_bytes, "ikm")
        give back _hk_hmac_sha256(hk_eb_salt, hk_eb_ikm)
    end
    to _hk_expand_bytes(prk_bytes, info_bytes, output_length)
        if not is_list(prk_bytes) then
            _sx_fail("prk must be a list of bytes")
        end
        if not is_list(info_bytes) then
            _sx_fail("info must be a list of bytes")
        end
        if length(prk_bytes) > _hk_max_input_bytes then
            _sx_fail("prk must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(info_bytes) > _hk_max_input_bytes then
            _sx_fail("info must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(prk_bytes) is 0 then
            _sx_fail("prk must not be empty")
        end
        if length(prk_bytes) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
        end
        set hk_eb_length to _hk_require_length(output_length, "output length")
        if hk_eb_length > 0 then
            _sx_require_work_blocks(_hk_expand_work_blocks(length(prk_bytes), length(info_bytes), hk_eb_length), "HKDF expand")
        end
        set hk_eb_prk_cap to _hk_max_input_bytes
        set hk_eb_info_cap to _hk_max_input_bytes
        if hk_eb_length > 0 then
            set hk_eb_prk_cap to _hk_prk_exec_bytes
            set hk_eb_info_cap to _hk_info_exec_bytes
        end
        set hk_eb_prk to _sx_bytes_list_guard(prk_bytes, hk_eb_prk_cap, "prk")
        set hk_eb_info to _sx_bytes_list_guard(info_bytes, hk_eb_info_cap, "info")
        set hk_eb_okm to []
        if hk_eb_length is 0 then
            give back hk_eb_okm
        end
        set hk_eb_previous to []
        set hk_eb_counter to 1
        set hk_eb_pads to _hk_fast_pads(hk_eb_prk)
        while length(hk_eb_okm) < hk_eb_length
            if hk_eb_counter > 255 then
                _sx_fail("output length exceeds the RFC 5869 block counter limit")
            end
            set hk_eb_input to chain(hk_eb_previous, hk_eb_info)
            set hk_eb_input to push(hk_eb_input, hk_eb_counter)
            set hk_eb_previous to _hk_fast_hmac_padded(hk_eb_pads, hk_eb_input)
            set hk_eb_index to 0
            while hk_eb_index < length(hk_eb_previous) and length(hk_eb_okm) < hk_eb_length
                append("hk_eb_okm", hk_eb_previous[hk_eb_index])
                set hk_eb_index to hk_eb_index + 1
            end
            set hk_eb_counter to hk_eb_counter + 1
        end
        give back hk_eb_okm
    end
    to hkdf_extract(salt, ikm)
        if not is_text(ikm) and not is_list(ikm) then
            _sx_fail("ikm must be text or a list of byte values")
        end
        set hk_e_ikm_declared to length(ikm)
        if hk_e_ikm_declared > _hk_ikm_exec_bytes then
            _hk_work_fail("HKDF extract", "ikm", _hk_ikm_exec_bytes)
        end
        set hk_e_ikm to _hk_field_limited(ikm, "ikm", "HKDF extract", 0, _hk_ikm_exec_bytes)
        set hk_e_salt_lower to _hk_optional_lower_length(salt, "salt")
        set hk_e_lower_work to _hk_extract_work_blocks(hk_e_salt_lower, length(hk_e_ikm))
        if hk_e_lower_work > _sx_max_work_blocks then
            if hk_e_salt_lower > _hk_salt_exec_bytes then
                _hk_work_fail("HKDF extract", "salt", _hk_salt_exec_bytes)
            end
            _hk_work_fail("HKDF extract", nothing, nothing)
        end
        set hk_e_salt to _hk_salt_field_limited(salt, "HKDF extract", length(hk_e_ikm), _hk_salt_exec_bytes)
        give back _hk_extract_bytes(hk_e_salt, hk_e_ikm)
    end
    to hkdf_expand(prk, info, output_length)
        set hk_x_out_pos to _hk_output_positive(output_length)
        set hk_x_prk_cap to _hk_max_input_bytes
        if hk_x_out_pos then
            set hk_x_prk_cap to _hk_prk_exec_bytes
        end
        _hk_declared_length(prk, "prk", no)
        set hk_x_prk to _hk_field_limited(prk, "prk", "HKDF expand", 0, hk_x_prk_cap)
        if length(hk_x_prk) is 0 then
            _sx_fail("prk must not be empty")
        end
        if length(hk_x_prk) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
        end
        set hk_x_info_lower to _hk_optional_lower_length(info, "info")
        if hk_x_out_pos then
            set hk_x_lower_work to _hk_expand_work_blocks(length(hk_x_prk), hk_x_info_lower, output_length)
            if hk_x_lower_work > _sx_max_work_blocks then
                if hk_x_info_lower > _hk_info_exec_bytes then
                    _hk_work_fail("HKDF expand", "info", _hk_info_exec_bytes)
                end
                _hk_work_fail("HKDF expand", nothing, nothing)
            end
        end
        set hk_x_info_cap to _hk_max_input_bytes
        if hk_x_out_pos then
            set hk_x_info_cap to _hk_info_exec_bytes
        end
        set hk_x_info to _hk_info_field_limited(info, "HKDF expand", length(hk_x_prk), hk_x_info_cap)
        set hk_x_length to _hk_require_length(output_length, "output length")
        give back _hk_expand_bytes(hk_x_prk, hk_x_info, hk_x_length)
    end
    to hkdf_derive(ikm, salt, info, output_length)
        set hk_d_out_pos to _hk_output_positive(output_length)
        set hk_d_ikm_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_ikm_cap to _hk_derive_ikm_exec_bytes
        end
        _hk_declared_length(ikm, "ikm", no)
        set hk_d_ikm to _hk_field_limited(ikm, "ikm", "HKDF derive", 0, hk_d_ikm_cap)
        set hk_d_salt_lower to _hk_optional_lower_length(salt, "salt")
        if hk_d_out_pos then
            set hk_d_work_lower to _hk_extract_work_blocks(hk_d_salt_lower, length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, 0, output_length)
            if hk_d_work_lower > _sx_max_work_blocks then
                if hk_d_salt_lower > _hk_derive_salt_exec_bytes then
                    _hk_work_fail("HKDF derive", "salt", _hk_derive_salt_exec_bytes)
                end
                if length(hk_d_ikm) > _hk_derive_ikm_exec_bytes then
                    _hk_work_fail("HKDF derive", "ikm", _hk_derive_ikm_exec_bytes)
                end
                _hk_work_fail("HKDF derive", nothing, nothing)
            end
        end
        set hk_d_salt_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_salt_cap to _hk_derive_salt_exec_bytes
        end
        set hk_d_salt to _hk_salt_field_limited(salt, "HKDF derive", length(hk_d_ikm), hk_d_salt_cap)
        set hk_d_info_lower to _hk_optional_lower_length(info, "info")
        if hk_d_out_pos then
            set hk_d_work_lower to _hk_extract_work_blocks(length(hk_d_salt), length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, hk_d_info_lower, output_length)
            if hk_d_work_lower > _sx_max_work_blocks then
                if hk_d_info_lower > _hk_derive_info_exec_bytes then
                    _hk_work_fail("HKDF derive", "info", _hk_derive_info_exec_bytes)
                end
                _hk_work_fail("HKDF derive", nothing, nothing)
            end
        end
        set hk_d_info_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_info_cap to _hk_derive_info_exec_bytes
        end
        set hk_d_info to _hk_info_field_limited(info, "HKDF derive", length(hk_d_ikm) + length(hk_d_salt), hk_d_info_cap)
        set hk_d_length to _hk_require_length(output_length, "output length")
        if hk_d_length is 0 then
            // Zero-length derivation validates every argument (including the
            // aggregate validation budget) but performs no extract or expand
            // compression work.
            give back []
        end
        _sx_require_work_blocks(_hk_extract_work_blocks(length(hk_d_salt), length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, length(hk_d_info), hk_d_length), "HKDF derive")
        set hk_d_prk to _hk_extract_bytes(hk_d_salt, hk_d_ikm)
        give back _hk_expand_bytes(hk_d_prk, hk_d_info, hk_d_length)
    end
    to hkdf_sha256(ikm, salt, info, output_length)
        give back hkdf_derive(ikm, salt, info, output_length)
    end
    export hkdf_extract, hkdf_expand, hkdf_derive, hkdf_sha256
    export sha256_init, sha256_update, sha256_final, sha256_digest, sha256_hex
    // One-time integrity check of the native hash binding at import time.
    _sx_host_self_check()
end
