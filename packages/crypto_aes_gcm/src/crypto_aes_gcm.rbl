import math
import bytes
module crypto_aes_gcm
    constant _ag_sbox to [99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118, 202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192, 183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21, 4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117, 9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132, 83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207, 208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168, 81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210, 205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115, 96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219, 224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121, 231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8, 186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138, 112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158, 225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223, 140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22]
    constant _ag_rcon to [1, 2, 4, 8, 16, 32, 64, 128, 27, 54]
    constant _ag_zero_block to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant _ag_r to [225, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant _ag_pow2 to [1, 2, 4, 8, 16, 32, 64, 128]
    // Practical resource limits. Pure Redblue interprets AES and GHASH per
    // block/bit, so these caps keep worst-case work bounded under the runtime
    // step budget and reject untrusted input before any hashing or encryption.
    // Adjust them here in source if a host raises its execution budget.
    constant _ag_max_data_bytes to 4096
    constant _ag_max_sealed_bytes to 4112
    constant _ag_max_nonce_bytes to 256
    constant _ag_max_aad_bytes to 4096
    // PRODUCTION QUARANTINE: this module is educational/non-production. The
    // exported AEAD API is correct and fail-closed, but it is not constant
    // time and MUST NOT be presented as production crypto. Callers can query
    // this classification at runtime with aes_gcm_security_boundary() and can
    // assert the quarantine with aes_gcm_require_production_safe(), which
    // always fails closed.
    constant _ag_api_classification to "educational-non-production"
    constant _ag_production_ready to no
    constant _ag_side_channel_resistant to no
    // NORMATIVE SECURITY BOUNDARY: this pure-Redblue implementation is NOT
    // side-channel resistant. The AES S-box, nibble XOR table, and GF(2^128)
    // helpers execute secret-dependent interpreter operations. Deployments MUST
    // keep local cache/timing/power observation outside the threat model or
    // place this module behind a platform constant-time AES-GCM implementation.
    // See README "Side-channel usage boundary (normative)".
    constant _ag_xor_table to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 15, 14, 2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13, 3, 2, 1, 0, 7, 6, 5, 4, 11, 10, 9, 8, 15, 14, 13, 12, 4, 5, 6, 7, 0, 1, 2, 3, 12, 13, 14, 15, 8, 9, 10, 11, 5, 4, 7, 6, 1, 0, 3, 2, 13, 12, 15, 14, 9, 8, 11, 10, 6, 7, 4, 5, 2, 3, 0, 1, 14, 15, 12, 13, 10, 11, 8, 9, 7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7, 9, 8, 11, 10, 13, 12, 15, 14, 1, 0, 3, 2, 5, 4, 7, 6, 10, 11, 8, 9, 14, 15, 12, 13, 2, 3, 0, 1, 6, 7, 4, 5, 11, 10, 9, 8, 15, 14, 13, 12, 3, 2, 1, 0, 7, 6, 5, 4, 12, 13, 14, 15, 8, 9, 10, 11, 4, 5, 6, 7, 0, 1, 2, 3, 13, 12, 15, 14, 9, 8, 11, 10, 5, 4, 7, 6, 1, 0, 3, 2, 14, 15, 12, 13, 10, 11, 8, 9, 6, 7, 4, 5, 2, 3, 0, 1, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
    to _ag_fail(reason)
        // Explicit always-on failure: assertion text plus a runtime division
        // guard so validation cannot silently return if assertions are disabled.
        assert(no, "crypto_aes_gcm: " + reason)
        set ag_fail_guard to 1 / 0
        give back ag_fail_guard
    end
    to _ag_is_byte(value)
        if not is_number(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end
    to _ag_to_bytes_limited(value, max_bytes, label)
        if is_text(value) then
            // Character count is a lower bound on UTF-8 byte count, so this
            // caps conversion allocation at 4x max_bytes, then the encoded
            // byte length is enforced before any byte-list copy or crypto.
            if length(value) > max_bytes then
                give back _ag_fail(label + " exceeds the supported maximum of " + to_text(max_bytes) + " bytes")
            end
            set ag_tbl_text to bytes.from_text(value)
            if length(ag_tbl_text) > max_bytes then
                give back _ag_fail(label + " exceeds the supported maximum of " + to_text(max_bytes) + " bytes")
            end
            give back ag_tbl_text
        end
        if not is_list(value) then
            give back _ag_fail(label + " must be text or a list of byte values")
        end
        if length(value) > max_bytes then
            give back _ag_fail(label + " exceeds the supported maximum of " + to_text(max_bytes) + " bytes")
        end
        set ag_tbl_out to []
        set ag_tbl_i to 0
        while ag_tbl_i < length(value)
            set ag_tbl_b to value[ag_tbl_i]
            if not _ag_is_byte(ag_tbl_b) then
                give back _ag_fail(label + " byte at index " + to_text(ag_tbl_i) + " must be a whole number between 0 and 255")
            end
            // Canonicalize accepted whole-number floats and negative zero to
            // an integer byte so internal state never carries -0 or 12.0.
            set ag_tbl_out to push(ag_tbl_out, math.floor(ag_tbl_b) + 0)
            set ag_tbl_i to ag_tbl_i + 1
        end
        give back ag_tbl_out
    end
    to _ag_xor8(left, right)
        set ag_x8_high to _ag_xor_table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set ag_x8_low to _ag_xor_table[left % 16 * 16 + right % 16]
        give back ag_x8_high * 16 + ag_x8_low
    end
    to _ag_xor16(left, right)
        set ag_x16_out to []
        set ag_x16_i to 0
        while ag_x16_i < 16
            set ag_x16_out to push(ag_x16_out, _ag_xor8(left[ag_x16_i], right[ag_x16_i]))
            set ag_x16_i to ag_x16_i + 1
        end
        give back ag_x16_out
    end
    to _ag_bytes32(value)
        set ag_b32_out to []
        set ag_b32_out to push(ag_b32_out, math.floor(value / 16777216) % 256)
        set ag_b32_out to push(ag_b32_out, math.floor(value / 65536) % 256)
        set ag_b32_out to push(ag_b32_out, math.floor(value / 256) % 256)
        set ag_b32_out to push(ag_b32_out, value % 256)
        give back ag_b32_out
    end
    to _ag_len64(bits)
        set ag_l64_hi to math.floor(bits / 4294967296)
        set ag_l64_lo to bits % 4294967296
        set ag_l64_out to _ag_bytes32(ag_l64_hi)
        set ag_l64_tail to _ag_bytes32(ag_l64_lo)
        set ag_l64_i to 0
        while ag_l64_i < 4
            set ag_l64_out to push(ag_l64_out, ag_l64_tail[ag_l64_i])
            set ag_l64_i to ag_l64_i + 1
        end
        give back ag_l64_out
    end
    to _ag_xtime(value)
        if value >= 128 then
            give back _ag_xor8(value * 2 % 256, 27)
        end
        give back value * 2 % 256
    end
    to _ag_expand_key(key)
        set ag_ek_key to _ag_to_bytes_limited(key, 32, "key")
        set ag_ek_length to length(ag_ek_key)
        if ag_ek_length is not 16 and ag_ek_length is not 24 and ag_ek_length is not 32 then
            give back _ag_fail("key must be 16, 24, or 32 bytes")
        end
        set ag_ek_nk to math.floor(ag_ek_length / 4)
        set ag_ek_nr to ag_ek_nk + 6
        set ag_ek_words to []
        set ag_ek_i to 0
        while ag_ek_i < ag_ek_nk
            set ag_ek_words to push(ag_ek_words, [ag_ek_key[4 * ag_ek_i], ag_ek_key[4 * ag_ek_i + 1], ag_ek_key[4 * ag_ek_i + 2], ag_ek_key[4 * ag_ek_i + 3]])
            set ag_ek_i to ag_ek_i + 1
        end
        set ag_ek_total to 4 * (ag_ek_nr + 1)
        while ag_ek_i < ag_ek_total
            set ag_ek_prev to ag_ek_words[ag_ek_i - 1]
            set ag_ek_temp to ag_ek_prev
            if ag_ek_i % ag_ek_nk is 0 then
                set ag_ek_rot to [ag_ek_prev[1], ag_ek_prev[2], ag_ek_prev[3], ag_ek_prev[0]]
                set ag_ek_rcon to _ag_rcon[math.floor(ag_ek_i / ag_ek_nk) - 1]
                set ag_ek_temp to [_ag_xor8(_ag_sbox[ag_ek_rot[0]], ag_ek_rcon), _ag_sbox[ag_ek_rot[1]], _ag_sbox[ag_ek_rot[2]], _ag_sbox[ag_ek_rot[3]]]
            else
                if ag_ek_nk > 6 and ag_ek_i % ag_ek_nk is 4 then
                    set ag_ek_temp to [_ag_sbox[ag_ek_prev[0]], _ag_sbox[ag_ek_prev[1]], _ag_sbox[ag_ek_prev[2]], _ag_sbox[ag_ek_prev[3]]]
                end
            end
            set ag_ek_base to ag_ek_words[ag_ek_i - ag_ek_nk]
            set ag_ek_words to push(ag_ek_words, [_ag_xor8(ag_ek_base[0], ag_ek_temp[0]), _ag_xor8(ag_ek_base[1], ag_ek_temp[1]), _ag_xor8(ag_ek_base[2], ag_ek_temp[2]), _ag_xor8(ag_ek_base[3], ag_ek_temp[3])])
            set ag_ek_i to ag_ek_i + 1
        end
        set ag_ek_bytes to []
        set ag_ek_w to 0
        while ag_ek_w < ag_ek_total
            set ag_ek_word to ag_ek_words[ag_ek_w]
            set ag_ek_bytes to push(ag_ek_bytes, ag_ek_word[0])
            set ag_ek_bytes to push(ag_ek_bytes, ag_ek_word[1])
            set ag_ek_bytes to push(ag_ek_bytes, ag_ek_word[2])
            set ag_ek_bytes to push(ag_ek_bytes, ag_ek_word[3])
            set ag_ek_w to ag_ek_w + 1
        end
        give back {rounds: ag_ek_nr, bytes: ag_ek_bytes}
    end
    to _ag_add_round_key(state, expanded, round)
        set ag_ar_out to []
        set ag_ar_i to 0
        while ag_ar_i < 16
            set ag_ar_out to push(ag_ar_out, _ag_xor8(state[ag_ar_i], expanded[round * 16 + ag_ar_i]))
            set ag_ar_i to ag_ar_i + 1
        end
        give back ag_ar_out
    end
    to _ag_sub_bytes(state)
        set ag_sb_out to []
        set ag_sb_i to 0
        while ag_sb_i < 16
            set ag_sb_out to push(ag_sb_out, _ag_sbox[state[ag_sb_i]])
            set ag_sb_i to ag_sb_i + 1
        end
        give back ag_sb_out
    end
    to _ag_shift_rows(state)
        set ag_sr_out to []
        set ag_sr_i to 0
        while ag_sr_i < 16
            set ag_sr_row to ag_sr_i % 4
            set ag_sr_col to math.floor(ag_sr_i / 4)
            set ag_sr_src to 4 * ((ag_sr_col + ag_sr_row) % 4) + ag_sr_row
            set ag_sr_out to push(ag_sr_out, state[ag_sr_src])
            set ag_sr_i to ag_sr_i + 1
        end
        give back ag_sr_out
    end
    to _ag_mix_columns(state)
        set ag_mc_out to []
        set ag_mc_col to 0
        while ag_mc_col < 4
            set ag_mc_a0 to state[4 * ag_mc_col]
            set ag_mc_a1 to state[4 * ag_mc_col + 1]
            set ag_mc_a2 to state[4 * ag_mc_col + 2]
            set ag_mc_a3 to state[4 * ag_mc_col + 3]
            set ag_mc_t0 to _ag_xtime(ag_mc_a0)
            set ag_mc_t1 to _ag_xtime(ag_mc_a1)
            set ag_mc_t2 to _ag_xtime(ag_mc_a2)
            set ag_mc_t3 to _ag_xtime(ag_mc_a3)
            set ag_mc_b0 to _ag_xor8(_ag_xor8(_ag_xor8(ag_mc_t0, ag_mc_t1), ag_mc_a1), _ag_xor8(ag_mc_a2, ag_mc_a3))
            set ag_mc_b1 to _ag_xor8(_ag_xor8(_ag_xor8(ag_mc_a0, ag_mc_t1), ag_mc_t2), _ag_xor8(ag_mc_a2, ag_mc_a3))
            set ag_mc_b2 to _ag_xor8(_ag_xor8(_ag_xor8(ag_mc_a0, ag_mc_a1), ag_mc_t2), _ag_xor8(ag_mc_t3, ag_mc_a3))
            set ag_mc_b3 to _ag_xor8(_ag_xor8(_ag_xor8(ag_mc_t0, ag_mc_a0), ag_mc_a1), _ag_xor8(ag_mc_a2, ag_mc_t3))
            set ag_mc_out to push(ag_mc_out, ag_mc_b0)
            set ag_mc_out to push(ag_mc_out, ag_mc_b1)
            set ag_mc_out to push(ag_mc_out, ag_mc_b2)
            set ag_mc_out to push(ag_mc_out, ag_mc_b3)
            set ag_mc_col to ag_mc_col + 1
        end
        give back ag_mc_out
    end
    to _ag_encrypt_block(expanded, block)
        set ag_eb_state to _ag_add_round_key(block, expanded.bytes, 0)
        set ag_eb_round to 1
        while ag_eb_round <= expanded.rounds
            set ag_eb_state to _ag_sub_bytes(ag_eb_state)
            set ag_eb_state to _ag_shift_rows(ag_eb_state)
            if ag_eb_round < expanded.rounds then
                set ag_eb_state to _ag_mix_columns(ag_eb_state)
            end
            set ag_eb_state to _ag_add_round_key(ag_eb_state, expanded.bytes, ag_eb_round)
            set ag_eb_round to ag_eb_round + 1
        end
        give back ag_eb_state
    end
    to _ag_shr1(value)
        set ag_s1_out to []
        set ag_s1_i to 0
        while ag_s1_i < 16
            set ag_s1_byte to math.floor(value[ag_s1_i] / 2)
            if ag_s1_i > 0 then
                if value[ag_s1_i - 1] % 2 is 1 then
                    set ag_s1_byte to ag_s1_byte + 128
                end
            end
            set ag_s1_out to push(ag_s1_out, ag_s1_byte)
            set ag_s1_i to ag_s1_i + 1
        end
        give back ag_s1_out
    end
    to _ag_gf128_mul(left, right)
        set ag_gm_z to _ag_zero_block
        set ag_gm_v to right
        set ag_gm_i to 0
        while ag_gm_i < 128
            set ag_gm_byte to left[math.floor(ag_gm_i / 8)]
            set ag_gm_bit to math.floor(ag_gm_byte / _ag_pow2[7 - ag_gm_i % 8]) % 2
            if ag_gm_bit is 1 then
                set ag_gm_z to _ag_xor16(ag_gm_z, ag_gm_v)
            end
            set ag_gm_lsb to ag_gm_v[15] % 2
            set ag_gm_v to _ag_shr1(ag_gm_v)
            if ag_gm_lsb is 1 then
                set ag_gm_v to _ag_xor16(ag_gm_v, _ag_r)
            end
            set ag_gm_i to ag_gm_i + 1
        end
        give back ag_gm_z
    end
    to _ag_pad16(data)
        set ag_p16_out to []
        set ag_p16_i to 0
        while ag_p16_i < length(data)
            set ag_p16_out to push(ag_p16_out, data[ag_p16_i])
            set ag_p16_i to ag_p16_i + 1
        end
        while length(ag_p16_out) % 16 is not 0
            set ag_p16_out to push(ag_p16_out, 0)
        end
        give back ag_p16_out
    end
    to _ag_ghash(hash_subkey, data)
        set ag_gh_y to _ag_zero_block
        set ag_gh_offset to 0
        while ag_gh_offset + 16 <= length(data)
            set ag_gh_block to []
            set ag_gh_j to 0
            while ag_gh_j < 16
                set ag_gh_block to push(ag_gh_block, data[ag_gh_offset + ag_gh_j])
                set ag_gh_j to ag_gh_j + 1
            end
            set ag_gh_y to _ag_gf128_mul(_ag_xor16(ag_gh_y, ag_gh_block), hash_subkey)
            set ag_gh_offset to ag_gh_offset + 16
        end
        give back ag_gh_y
    end
    to _ag_inc32(block)
        set ag_i32_value to block[12] * 16777216 + block[13] * 65536 + block[14] * 256 + block[15]
        set ag_i32_value to (ag_i32_value + 1) % 4294967296
        set ag_i32_out to []
        set ag_i32_i to 0
        while ag_i32_i < 12
            set ag_i32_out to push(ag_i32_out, block[ag_i32_i])
            set ag_i32_i to ag_i32_i + 1
        end
        set ag_i32_tail to _ag_bytes32(ag_i32_value)
        set ag_i32_j to 0
        while ag_i32_j < 4
            set ag_i32_out to push(ag_i32_out, ag_i32_tail[ag_i32_j])
            set ag_i32_j to ag_i32_j + 1
        end
        give back ag_i32_out
    end
    to _ag_gctr(expanded, counter, data)
        _ag_check_data_length(data, "data")
        set ag_gc_out to []
        set ag_gc_counter to _ag_inc32(counter)
        set ag_gc_offset to 0
        while ag_gc_offset < length(data)
            set ag_gc_stream to _ag_encrypt_block(expanded, ag_gc_counter)
            set ag_gc_j to 0
            while ag_gc_j < 16 and ag_gc_offset + ag_gc_j < length(data)
                set ag_gc_out to push(ag_gc_out, _ag_xor8(data[ag_gc_offset + ag_gc_j], ag_gc_stream[ag_gc_j]))
                set ag_gc_j to ag_gc_j + 1
            end
            set ag_gc_offset to ag_gc_offset + 16
            set ag_gc_counter to _ag_inc32(ag_gc_counter)
        end
        give back ag_gc_out
    end
    to _ag_nonce(value)
        set ag_nonce_bytes to _ag_to_bytes_limited(value, _ag_max_nonce_bytes, "nonce")
        if length(ag_nonce_bytes) is 0 then
            give back _ag_fail("nonce must not be empty")
        end
        give back ag_nonce_bytes
    end
    to _ag_aad(value)
        if value is nothing then
            give back []
        end
        give back _ag_to_bytes_limited(value, _ag_max_aad_bytes, "additional authenticated data")
    end
    to _ag_check_data_length(data, label)
        if length(data) > _ag_max_data_bytes then
            give back _ag_fail(label + " exceeds the supported maximum of " + to_text(_ag_max_data_bytes) + " bytes")
        end
        give back data
    end
    to _ag_expected_tag_length(value)
        if value is nothing then
            give back 16
        end
        if not is_number(value) then
            give back _ag_fail("tag length must be a whole number between 12 and 16")
        end
        if value < 12 or value > 16 then
            give back _ag_fail("tag length must be between 12 and 16 bytes")
        end
        if value is not math.floor(value) then
            give back _ag_fail("tag length must be a whole number between 12 and 16")
        end
        give back math.floor(value) + 0
    end
    to _ag_j0(hash_subkey, nonce)
        if length(nonce) is 12 then
            set ag_j0_out to []
            set ag_j0_i to 0
            while ag_j0_i < 12
                set ag_j0_out to push(ag_j0_out, nonce[ag_j0_i])
                set ag_j0_i to ag_j0_i + 1
            end
            set ag_j0_out to push(ag_j0_out, 0)
            set ag_j0_out to push(ag_j0_out, 0)
            set ag_j0_out to push(ag_j0_out, 0)
            set ag_j0_out to push(ag_j0_out, 1)
            give back ag_j0_out
        end
        set ag_j0_padded to _ag_pad16(nonce)
        set ag_j0_length to _ag_len64(length(nonce) * 8)
        set ag_j0_data to chain(ag_j0_padded, [0, 0, 0, 0, 0, 0, 0, 0])
        set ag_j0_index to 0
        while ag_j0_index < 8
            set ag_j0_data to push(ag_j0_data, ag_j0_length[ag_j0_index])
            set ag_j0_index to ag_j0_index + 1
        end
        give back _ag_ghash(hash_subkey, ag_j0_data)
    end
    to _ag_tag(expanded, hash_subkey, j0, aad, ciphertext)
        set ag_tag_data to chain(_ag_pad16(aad), _ag_pad16(ciphertext))
        set ag_tag_data to chain(ag_tag_data, _ag_len64(length(aad) * 8))
        set ag_tag_data to chain(ag_tag_data, _ag_len64(length(ciphertext) * 8))
        set ag_tag_s to _ag_ghash(hash_subkey, ag_tag_data)
        set ag_tag_mask to _ag_encrypt_block(expanded, j0)
        give back _ag_xor16(ag_tag_mask, ag_tag_s)
    end
    // Internal authentication primitive. Length must match exactly (callers
    // truncate the computed tag to the caller-selected tag_length first). The
    // loop always visits every tag byte with no early exit or data-dependent
    // branch on the tag contents; length itself is public by API contract.
    // This is fixed-iteration in interpreter operation count, not a hardware
    // side-channel guarantee (see README Side-channel usage boundary).
    to _ag_tags_equal(expected, supplied)
        if not is_list(expected) or not is_list(supplied) then
            give back no
        end
        if length(expected) is not length(supplied) then
            give back no
        end
        if length(expected) < 12 or length(expected) > 16 then
            give back no
        end
        set ag_te_difference to 0
        set ag_te_i to 0
        while ag_te_i < length(expected)
            set ag_te_delta to expected[ag_te_i] - supplied[ag_te_i]
            set ag_te_difference to ag_te_difference + ag_te_delta * ag_te_delta
            set ag_te_i to ag_te_i + 1
        end
        give back ag_te_difference is 0
    end
    to aes_gcm_encrypt(key, nonce, plaintext, aad)
        set ag_e_nonce to _ag_nonce(nonce)
        set ag_e_plaintext to _ag_check_data_length(_ag_to_bytes_limited(plaintext, _ag_max_data_bytes, "plaintext"), "plaintext")
        set ag_e_aad to _ag_aad(aad)
        set ag_e_expanded to _ag_expand_key(key)
        set ag_e_h to _ag_encrypt_block(ag_e_expanded, _ag_zero_block)
        set ag_e_j0 to _ag_j0(ag_e_h, ag_e_nonce)
        set ag_e_ciphertext to _ag_gctr(ag_e_expanded, ag_e_j0, ag_e_plaintext)
        set ag_e_tag to _ag_tag(ag_e_expanded, ag_e_h, ag_e_j0, ag_e_aad, ag_e_ciphertext)
        give back {ciphertext: ag_e_ciphertext, tag: ag_e_tag}
    end
    to aes_gcm_decrypt(key, nonce, ciphertext, tag, aad, tag_length)
        set ag_d_expected_tag_length to _ag_expected_tag_length(tag_length)
        set ag_d_ciphertext to ciphertext
        set ag_d_tag to tag
        if is_record(ag_d_ciphertext) then
            if "ciphertext" is in keys(ag_d_ciphertext) then
                if "tag" is in keys(ag_d_ciphertext) then
                    if ag_d_ciphertext.tag is not nothing then
                        if ag_d_tag is not nothing then
                            give back _ag_fail("tag must be omitted or nothing when the ciphertext record already contains a tag")
                        end
                        set ag_d_tag to ag_d_ciphertext.tag
                    end
                end
                set ag_d_ciphertext to ag_d_ciphertext.ciphertext
            else
                give back _ag_fail("ciphertext record must contain a ciphertext field")
            end
        end
        if ag_d_tag is nothing then
            give back _ag_fail("tag is required")
        end
        set ag_d_nonce to _ag_nonce(nonce)
        set ag_d_ciphertext_bytes to _ag_check_data_length(_ag_to_bytes_limited(ag_d_ciphertext, _ag_max_data_bytes, "ciphertext"), "ciphertext")
        set ag_d_tag_bytes to _ag_to_bytes_limited(ag_d_tag, 16, "tag")
        if length(ag_d_tag_bytes) is not ag_d_expected_tag_length then
            if ag_d_expected_tag_length is 16 then
                give back _ag_fail("tag must be exactly 16 bytes; pass an explicit tag_length of 12 to 15 only for legacy truncated-tag verification")
            end
            give back _ag_fail("tag length must match the expected tag length of " + to_text(ag_d_expected_tag_length) + " bytes")
        end
        set ag_d_aad to _ag_aad(aad)
        set ag_d_expanded to _ag_expand_key(key)
        set ag_d_h to _ag_encrypt_block(ag_d_expanded, _ag_zero_block)
        set ag_d_j0 to _ag_j0(ag_d_h, ag_d_nonce)
        set ag_d_expected_full to _ag_tag(ag_d_expanded, ag_d_h, ag_d_j0, ag_d_aad, ag_d_ciphertext_bytes)
        set ag_d_expected to []
        set ag_d_expected_i to 0
        while ag_d_expected_i < ag_d_expected_tag_length
            set ag_d_expected to push(ag_d_expected, ag_d_expected_full[ag_d_expected_i])
            set ag_d_expected_i to ag_d_expected_i + 1
        end
        if not _ag_tags_equal(ag_d_expected, ag_d_tag_bytes) then
            give back _ag_fail("authentication failed")
        end
        give back _ag_gctr(ag_d_expanded, ag_d_j0, ag_d_ciphertext_bytes)
    end
    to aes_gcm_seal(key, nonce, plaintext, aad, tag_length)
        set ag_s_tag_length to _ag_expected_tag_length(tag_length)
        set ag_s_result to aes_gcm_encrypt(key, nonce, plaintext, aad)
        set ag_s_tag to []
        set ag_s_i to 0
        while ag_s_i < ag_s_tag_length
            set ag_s_tag to push(ag_s_tag, ag_s_result.tag[ag_s_i])
            set ag_s_i to ag_s_i + 1
        end
        give back chain(ag_s_result.ciphertext, ag_s_tag)
    end
    to aes_gcm_open(key, nonce, sealed, aad, tag_length)
        set ag_o_tag_length to _ag_expected_tag_length(tag_length)
        set ag_o_limit to _ag_max_data_bytes + ag_o_tag_length
        if ag_o_limit > _ag_max_sealed_bytes then
            set ag_o_limit to _ag_max_sealed_bytes
        end
        set ag_o_sealed to _ag_to_bytes_limited(sealed, ag_o_limit, "sealed data")
        if length(ag_o_sealed) < ag_o_tag_length then
            give back _ag_fail("sealed data must contain at least a " + to_text(ag_o_tag_length) + "-byte tag")
        end
        set ag_o_ciphertext to []
        set ag_o_i to 0
        while ag_o_i < length(ag_o_sealed) - ag_o_tag_length
            set ag_o_ciphertext to push(ag_o_ciphertext, ag_o_sealed[ag_o_i])
            set ag_o_i to ag_o_i + 1
        end
        set ag_o_tag to []
        while ag_o_i < length(ag_o_sealed)
            set ag_o_tag to push(ag_o_tag, ag_o_sealed[ag_o_i])
            set ag_o_i to ag_o_i + 1
        end
        give back aes_gcm_decrypt(key, nonce, ag_o_ciphertext, ag_o_tag, aad, ag_o_tag_length)
    end
    // Machine-readable production quarantine. Returns the normative security
    // boundary for this module so hosts can gate deployment automatically.
    to aes_gcm_security_boundary()
        give back {
            classification: _ag_api_classification,
            production_ready: _ag_production_ready,
            side_channel_resistant: _ag_side_channel_resistant,
            constant_time: no,
            educational: yes,
            threat_model: "local cache, timing, and power observers must be outside the threat model",
            required_mitigation: "deploy behind a platform-provided constant-time AES-GCM implementation"
        }
    end
    // Always-failing production gate. Callers that require production-grade
    // side-channel resistance must call this before encrypting; it fails closed
    // with an explicit quarantine reason instead of silently using this module.
    to aes_gcm_require_production_safe()
        give back _ag_fail("crypto_aes_gcm is quarantined as educational/non-production: it is not side-channel resistant and must not be used where local cache, timing, or power observers are in scope; deploy behind a platform-provided constant-time AES-GCM implementation")
    end
    export aes_gcm_encrypt, aes_gcm_decrypt, aes_gcm_seal, aes_gcm_open, aes_gcm_security_boundary, aes_gcm_require_production_safe
end
