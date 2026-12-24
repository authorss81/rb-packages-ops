// web_etag - pure Redblue HTTP entity-tag generation and comparison.
//
// The package follows RFC 7232 entity-tag syntax and the behaviour of the npm
// jshttp/etag package (MIT): stat-based tags use "<size hex>-<mtime hex>" and
// are weak by default, while content tags use a SHA-1 digest of the body with
// the UTF-8 byte length in hexadecimal. Strong comparison requires both tags
// to be strong and their opaque tags to match; weak comparison compares only
// the opaque tags. If-Match and If-Range use strong comparison, while
// If-None-Match uses weak comparison.
//
// This is an original pure Redblue implementation with no FFI, native shim,
// external process, or dependency on another package.
module web_etag
    constant ET_MAX_INPUT to 1048576
    constant ET_SHA1_MAX to 8192
    constant ET_MAX_TAG_LENGTH to 8192
    constant ET_SAFE_MAX to 9007199254740991
    constant ET_HEX_DIGITS to "0123456789abcdef"
    constant ET_B64_ALPHABET to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    constant ET_EMPTY_TAG to "\"0-2jmj7l5rSw0yVb/vlWAYkK/YBwk\""

    set _et_pow2s to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    set _et_xor4_table_cache to []

    to _et_fail(reason)
        assert(no, "web_etag: " + reason)
        give back nothing
    end

    to _et_has(record, name)
        if not is_record(record) then
            give back no
        end
        if contains(keys(record), name) then
            give back yes
        end
        give back no
    end

    to _et_field(record, names, fallback)
        if is_record(record) then
            for each et_f_name in names
                if contains(keys(record), et_f_name) then
                    give back collections.field(record, et_f_name)
                end
            end
        end
        give back fallback
    end

    to _et_is_whole(value)
        if value is yes or value is no then
            give back no
        end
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
        if value > ET_SAFE_MAX or value < 0 - ET_SAFE_MAX then
            give back no
        end
        give back yes
    end

    to _et_to_number(value, label)
        set et_tn_value to value
        if type_of(et_tn_value) is "decimal" then
            set et_tn_ok to yes
            set et_tn_number to 0
            try
                set et_tn_number to decimal.to_number(et_tn_value)
            catch et_tn_problem
                set et_tn_ok to no
            end
            if et_tn_ok is no then
                _et_fail(label + " must be a whole number")
            end
            set et_tn_value to et_tn_number
        end
        if is_text(et_tn_value) then
            set et_tn_parsed to nothing
            try
                set et_tn_parsed to to_number(text.trim(et_tn_value))
            catch et_tn_problem
                _et_fail(label + " must be a whole number")
            end
            set et_tn_value to et_tn_parsed
        end
        if not _et_is_whole(et_tn_value) then
            _et_fail(label + " must be a whole number in the safe integer range")
        end
        give back et_tn_value
    end

    to _et_is_byte(value)
        if value is yes or value is no then
            give back no
        end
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
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _et_to_bytes(value, label)
        if is_text(value) then
            set et_tb_text_bytes to bytes.from_text(value)
            if length(et_tb_text_bytes) > ET_MAX_INPUT then
                _et_fail(label + " must be at most " + to_text(ET_MAX_INPUT) + " bytes")
            end
            give back et_tb_text_bytes
        end
        if not is_list(value) then
            _et_fail(label + " must be text or a list of byte values")
        end
        if length(value) > ET_MAX_INPUT then
            _et_fail(label + " must be at most " + to_text(ET_MAX_INPUT) + " bytes")
        end
        set et_tb_out to []
        set et_tb_index to 0
        while et_tb_index < length(value)
            set et_tb_end to et_tb_index + 65536
            if et_tb_end > length(value) then
                set et_tb_end to length(value)
            end
            set et_tb_inner to et_tb_index
            while et_tb_inner < et_tb_end
                set et_tb_item to value[et_tb_inner]
                if not _et_is_byte(et_tb_item) then
                    _et_fail(label + " byte at index " + to_text(et_tb_inner) + " must be a whole number between 0 and 255")
                end
                set et_tb_out to push(et_tb_out, et_tb_item)
                set et_tb_inner to et_tb_inner + 1
            end
            set et_tb_index to et_tb_end
        end
        give back et_tb_out
    end

    to _et_has_control(value, allow_tab)
        if not is_text(value) then
            give back yes
        end
        set et_hc_bytes to bytes.from_text(value)
        set et_hc_index to 0
        while et_hc_index < length(et_hc_bytes)
            set et_hc_byte to et_hc_bytes[et_hc_index]
            if et_hc_byte < 32 then
                if allow_tab is no or et_hc_byte is not 9 then
                    give back yes
                end
            end
            if et_hc_byte is 127 then
                give back yes
            end
            set et_hc_index to et_hc_index + 1
        end
        give back no
    end

    to _et_starts_with(value, prefix)
        if not is_text(value) or not is_text(prefix) then
            give back no
        end
        if length(value) < length(prefix) then
            give back no
        end
        if text.slice(value, 0, length(prefix)) is prefix then
            give back yes
        end
        give back no
    end

    to _et_has_invalid_opaque(value)
        if not is_text(value) then
            give back yes
        end
        set et_hio_bytes to bytes.from_text(value)
        set et_hio_index to 0
        while et_hio_index < length(et_hio_bytes)
            set et_hio_byte to et_hio_bytes[et_hio_index]
            if et_hio_byte < 33 then
                give back yes
            end
            if et_hio_byte is 34 then
                give back yes
            end
            if et_hio_byte is 127 then
                give back yes
            end
            set et_hio_index to et_hio_index + 1
        end
        give back no
    end

    to _et_hex_pad(value, width)
        set et_hpad_out to _et_hex_positive(value)
        while length(et_hpad_out) < width
            set et_hpad_out to "0" + et_hpad_out
        end
        give back et_hpad_out
    end

    to _et_fast_hash(data)
        set et_fh_a to 5381
        set et_fh_b to 2166136261 % 4294967296
        set et_fh_index to 0
        while et_fh_index < length(data)
            set et_fh_end to et_fh_index + 65536
            if et_fh_end > length(data) then
                set et_fh_end to length(data)
            end
            set et_fh_inner to et_fh_index
            while et_fh_inner < et_fh_end
                set et_fh_byte to data[et_fh_inner]
                set et_fh_a to (et_fh_a * 65599 + et_fh_byte) % 4294967296
                set et_fh_b to (et_fh_b * 131071 + et_fh_byte) % 4294967296
                set et_fh_inner to et_fh_inner + 1
            end
            set et_fh_index to et_fh_end
        end
        give back _et_hex_pad(et_fh_a, 8) + _et_hex_pad(et_fh_b, 8)
    end

    to _et_xor4(left, right)
        set et_x4_left to left
        set et_x4_right to right
        set et_x4_result to 0
        set et_x4_place to 1
        set et_x4_step to 0
        while et_x4_step < 4
            if et_x4_left % 2 is not et_x4_right % 2 then
                set et_x4_result to et_x4_result + et_x4_place
            end
            set et_x4_left to math.floor(et_x4_left / 2)
            set et_x4_right to math.floor(et_x4_right / 2)
            set et_x4_place to et_x4_place * 2
            set et_x4_step to et_x4_step + 1
        end
        give back et_x4_result
    end

    to _et_xor4_table()
        if length(_et_xor4_table_cache) is 0 then
            set et_xt_table to []
            set et_xt_left to 0
            while et_xt_left < 16
                set et_xt_right to 0
                while et_xt_right < 16
                    set et_xt_table to push(et_xt_table, _et_xor4(et_xt_left, et_xt_right))
                    set et_xt_right to et_xt_right + 1
                end
                set et_xt_left to et_xt_left + 1
            end
            set _et_xor4_table_cache to et_xt_table
        end
        give back _et_xor4_table_cache
    end

    to _et_xor8(left, right)
        set et_x8_table to _et_xor4_table()
        set et_x8_high to et_x8_table[math.floor(left / 16) * 16 + math.floor(right / 16)]
        set et_x8_low to et_x8_table[left % 16 * 16 + right % 16]
        give back et_x8_high * 16 + et_x8_low
    end

    to _et_xor32(left, right)
        set et_x32_left to left
        set et_x32_right to right
        set et_x32_result to 0
        set et_x32_place to 1
        set et_x32_step to 0
        while et_x32_step < 4
            set et_x32_result to et_x32_result + _et_xor8(et_x32_left % 256, et_x32_right % 256) * et_x32_place
            set et_x32_left to math.floor(et_x32_left / 256)
            set et_x32_right to math.floor(et_x32_right / 256)
            set et_x32_place to et_x32_place * 256
            set et_x32_step to et_x32_step + 1
        end
        give back et_x32_result
    end

    to _et_and32(left, right)
        give back math.floor((left + right - _et_xor32(left, right)) / 2)
    end

    to _et_or32(left, right)
        give back _et_xor32(_et_xor32(left, right), _et_and32(left, right))
    end

    to _et_not32(value)
        give back _et_xor32(value, 4294967295)
    end

    to _et_add32(left, right)
        give back (left + right) % 4294967296
    end

    to _et_rotl(value, count)
        if count is 0 then
            give back value
        end
        set et_r_divisor to _et_pow2s[32 - count]
        set et_r_multiplier to _et_pow2s[count]
        give back ((value % et_r_divisor) * et_r_multiplier + math.floor(value / et_r_divisor)) % 4294967296
    end

    to _et_read32(data, offset)
        give back data[offset] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3]
    end

    to _et_bytes32(value)
        set et_b32_bytes to []
        set et_b32_bytes to push(et_b32_bytes, math.floor(value / 16777216) % 256)
        set et_b32_bytes to push(et_b32_bytes, math.floor(value / 65536) % 256)
        set et_b32_bytes to push(et_b32_bytes, math.floor(value / 256) % 256)
        set et_b32_bytes to push(et_b32_bytes, value % 256)
        give back et_b32_bytes
    end

    to _et_take_block(data, offset)
        set et_tk_block to []
        set et_tk_index to 0
        while et_tk_index < 64
            set et_tk_block to push(et_tk_block, data[offset + et_tk_index])
            set et_tk_index to et_tk_index + 1
        end
        give back et_tk_block
    end

    to _et_sha1_compress(initial, block)
        set et_c_w to []
        set et_c_index to 0
        while et_c_index < 16
            set et_c_w to push(et_c_w, _et_read32(block, et_c_index * 4))
            set et_c_index to et_c_index + 1
        end
        while et_c_index < 80
            set et_c_word to _et_rotl(_et_xor32(_et_xor32(et_c_w[et_c_index - 3], et_c_w[et_c_index - 8]), _et_xor32(et_c_w[et_c_index - 14], et_c_w[et_c_index - 16])), 1)
            set et_c_w to push(et_c_w, et_c_word)
            set et_c_index to et_c_index + 1
        end
        set et_c_a to initial[0]
        set et_c_b to initial[1]
        set et_c_c to initial[2]
        set et_c_d to initial[3]
        set et_c_e to initial[4]
        set et_c_round to 0
        while et_c_round < 80
            set et_c_f to 0
            set et_c_k to 0
            if et_c_round < 20 then
                set et_c_f to _et_or32(_et_and32(et_c_b, et_c_c), _et_and32(_et_not32(et_c_b), et_c_d))
                set et_c_k to 1518500249
            else if et_c_round < 40 then
                set et_c_f to _et_xor32(_et_xor32(et_c_b, et_c_c), et_c_d)
                set et_c_k to 1859775393
            else if et_c_round < 60 then
                set et_c_f to _et_or32(_et_and32(et_c_b, et_c_c), _et_or32(_et_and32(et_c_b, et_c_d), _et_and32(et_c_c, et_c_d)))
                set et_c_k to 2400959708
            else
                set et_c_f to _et_xor32(_et_xor32(et_c_b, et_c_c), et_c_d)
                set et_c_k to 3395469782
            end
            set et_c_temp to _et_add32(_et_add32(_et_add32(_et_add32(_et_rotl(et_c_a, 5), et_c_f), et_c_e), et_c_k), et_c_w[et_c_round])
            set et_c_e to et_c_d
            set et_c_d to et_c_c
            set et_c_c to _et_rotl(et_c_b, 30)
            set et_c_b to et_c_a
            set et_c_a to et_c_temp
            set et_c_round to et_c_round + 1
        end
        set et_c_hash to []
        set et_c_hash to push(et_c_hash, _et_add32(initial[0], et_c_a))
        set et_c_hash to push(et_c_hash, _et_add32(initial[1], et_c_b))
        set et_c_hash to push(et_c_hash, _et_add32(initial[2], et_c_c))
        set et_c_hash to push(et_c_hash, _et_add32(initial[3], et_c_d))
        set et_c_hash to push(et_c_hash, _et_add32(initial[4], et_c_e))
        give back et_c_hash
    end

    to _et_sha1_process(hash, data)
        set et_sp_hash to hash
        set et_sp_offset to 0
        while et_sp_offset + 64 <= length(data)
            set et_sp_hash to _et_sha1_compress(et_sp_hash, _et_take_block(data, et_sp_offset))
            set et_sp_offset to et_sp_offset + 64
        end
        give back {hash: et_sp_hash, consumed: et_sp_offset}
    end

    to _et_sha1_length_bytes(byte_length)
        set et_slb_bits to byte_length * 8
        set et_slb_high to math.floor(et_slb_bits / 4294967296)
        set et_slb_low to et_slb_bits % 4294967296
        set et_slb_bytes to _et_bytes32(et_slb_high)
        set et_slb_tail to _et_bytes32(et_slb_low)
        set et_slb_index to 0
        while et_slb_index < 4
            set et_slb_bytes to push(et_slb_bytes, et_slb_tail[et_slb_index])
            set et_slb_index to et_slb_index + 1
        end
        give back et_slb_bytes
    end

    to _et_sha1_hash_bytes(hash)
        set et_shb_bytes to []
        set et_shb_index to 0
        while et_shb_index < 5
            set et_shb_part to _et_bytes32(hash[et_shb_index])
            set et_shb_inner to 0
            while et_shb_inner < 4
                set et_shb_bytes to push(et_shb_bytes, et_shb_part[et_shb_inner])
                set et_shb_inner to et_shb_inner + 1
            end
            set et_shb_index to et_shb_index + 1
        end
        give back et_shb_bytes
    end

    to _et_sha1(data)
        set et_s_data to data
        set et_s_padding to [128]
        while (length(et_s_data) + length(et_s_padding)) % 64 is not 56
            set et_s_padding to push(et_s_padding, 0)
        end
        set et_s_length_bytes to _et_sha1_length_bytes(length(et_s_data))
        set et_s_index to 0
        while et_s_index < length(et_s_length_bytes)
            set et_s_padding to push(et_s_padding, et_s_length_bytes[et_s_index])
            set et_s_index to et_s_index + 1
        end
        set et_s_final to chain(et_s_data, et_s_padding)
        set et_s_processed to _et_sha1_process([1732584193, 4023233417, 2562383102, 271733878, 3285377520], et_s_final)
        give back _et_sha1_hash_bytes(et_s_processed.hash)
    end

    to _et_base64(data)
        set et_b64_total to length(data)
        set et_b64_index to 0
        set et_b64_out to ""
        while et_b64_index + 2 < et_b64_total
            set et_b64_triple to data[et_b64_index] * 65536 + data[et_b64_index + 1] * 256 + data[et_b64_index + 2]
            set et_b64_c1 to math.floor(et_b64_triple / 262144) % 64
            set et_b64_c2 to math.floor(et_b64_triple / 4096) % 64
            set et_b64_c3 to math.floor(et_b64_triple / 64) % 64
            set et_b64_c4 to et_b64_triple % 64
            set et_b64_out to et_b64_out + text.slice(ET_B64_ALPHABET, et_b64_c1, 1) + text.slice(ET_B64_ALPHABET, et_b64_c2, 1) + text.slice(ET_B64_ALPHABET, et_b64_c3, 1) + text.slice(ET_B64_ALPHABET, et_b64_c4, 1)
            set et_b64_index to et_b64_index + 3
        end
        set et_b64_remain to et_b64_total - et_b64_index
        if et_b64_remain is 1 then
            set et_b64_triple to data[et_b64_index] * 65536
            set et_b64_c1 to math.floor(et_b64_triple / 262144) % 64
            set et_b64_c2 to math.floor(et_b64_triple / 4096) % 64
            set et_b64_out to et_b64_out + text.slice(ET_B64_ALPHABET, et_b64_c1, 1) + text.slice(ET_B64_ALPHABET, et_b64_c2, 1) + "=="
        else if et_b64_remain is 2 then
            set et_b64_triple to data[et_b64_index] * 65536 + data[et_b64_index + 1] * 256
            set et_b64_c1 to math.floor(et_b64_triple / 262144) % 64
            set et_b64_c2 to math.floor(et_b64_triple / 4096) % 64
            set et_b64_c3 to math.floor(et_b64_triple / 64) % 64
            set et_b64_out to et_b64_out + text.slice(ET_B64_ALPHABET, et_b64_c1, 1) + text.slice(ET_B64_ALPHABET, et_b64_c2, 1) + text.slice(ET_B64_ALPHABET, et_b64_c3, 1) + "="
        end
        give back et_b64_out
    end

    to _et_hex_positive(value)
        if value is 0 then
            give back "0"
        end
        set et_hp_number to value
        set et_hp_out to ""
        while et_hp_number > 0
            set et_hp_digit to et_hp_number % 16
            set et_hp_out to text.slice(ET_HEX_DIGITS, et_hp_digit, 1) + et_hp_out
            set et_hp_number to math.floor(et_hp_number / 16)
        end
        give back et_hp_out
    end

    to _et_hex_signed(value)
        if value < 0 then
            give back "-" + _et_hex_positive(0 - value)
        end
        give back _et_hex_positive(value)
    end

    to _et_weak_value(value, fallback)
        if value is nothing then
            give back fallback
        end
        if is_record(value) then
            if _et_has(value, "weak") then
                give back _et_weak_value(collections.field(value, "weak"), fallback)
            end
            if _et_has(value, "type") then
                give back _et_weak_value(collections.field(value, "type"), fallback)
            end
            _et_fail("weak option record must include a weak or type field")
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set et_wv_text to text.lowercase(text.trim(value))
            if et_wv_text is "weak" or et_wv_text is "w" or et_wv_text is "yes" or et_wv_text is "true" or et_wv_text is "1" then
                give back yes
            end
            if et_wv_text is "strong" or et_wv_text is "s" or et_wv_text is "no" or et_wv_text is "false" or et_wv_text is "0" then
                give back no
            end
        end
        _et_fail("weak option must be yes, no, 'weak', or 'strong'")
        give back fallback
    end

    to _et_weak_mode(mode)
        if mode is nothing then
            give back no
        end
        if mode is yes then
            give back yes
        end
        if mode is no then
            give back no
        end
        if not is_text(mode) then
            _et_fail("comparison mode must be text or a boolean")
        end
        set et_wm_text to text.lowercase(text.trim(mode))
        if et_wm_text is "weak" or et_wm_text is "w" or et_wm_text is "lax" then
            give back yes
        end
        if et_wm_text is "strong" or et_wm_text is "s" or et_wm_text is "exact" then
            give back no
        end
        if text.index_of(et_wm_text, "none") is not nothing then
            give back yes
        end
        give back no
    end

    to _et_stat_tag(stat)
        set et_st_size to _et_field(stat, ["size", "bytes", "byte_length", "length"], nothing)
        set et_st_mtime to _et_field(stat, ["mtime", "mtime_ms", "mtimeMs", "modified"], nothing)
        if et_st_size is nothing then
            _et_fail("stat entity must include a size field")
        end
        if et_st_mtime is nothing then
            _et_fail("stat entity must include an mtime field")
        end
        if is_record(et_st_mtime) then
            set et_st_mtime to _et_field(et_st_mtime, ["ms", "time", "milliseconds", "value"], nothing)
            if et_st_mtime is nothing then
                _et_fail("stat mtime record must include a millisecond value")
            end
        end
        set et_st_size_number to _et_to_number(et_st_size, "stat size")
        set et_st_mtime_number to _et_to_number(et_st_mtime, "stat mtime")
        if et_st_size_number < 0 then
            _et_fail("stat size must not be negative")
        end
        give back "\"" + _et_hex_positive(et_st_size_number) + "-" + _et_hex_signed(et_st_mtime_number) + "\""
    end

    to _et_is_stat(entity)
        if not is_record(entity) then
            give back no
        end
        if not _et_has(entity, "size") then
            give back no
        end
        if _et_has(entity, "mtime") or _et_has(entity, "mtime_ms") or _et_has(entity, "mtimeMs") or _et_has(entity, "modified") then
            give back yes
        end
        give back no
    end

    to generate_etag(entity, options)
        if entity is nothing then
            _et_fail("entity is required")
        end
        set et_g_stat to _et_is_stat(entity)
        set et_g_weak to no
        if et_g_stat then
            set et_g_weak to yes
        end
        set et_g_algorithm to "sha1"
        if is_record(options) then
            if _et_has(options, "weak") then
                set et_g_weak to _et_weak_value(collections.field(options, "weak"), et_g_weak)
            end
            if _et_has(options, "algorithm") then
                set et_g_algorithm to collections.field(options, "algorithm")
            else if _et_has(options, "algo") then
                set et_g_algorithm to collections.field(options, "algo")
            else if _et_has(options, "hash") then
                set et_g_algorithm to collections.field(options, "hash")
            end
        else if options is not nothing then
            set et_g_weak to _et_weak_value(options, et_g_weak)
        end
        if not is_text(et_g_algorithm) then
            _et_fail("hash algorithm must be text")
        end
        set et_g_algorithm_text to text.lowercase(text.trim(et_g_algorithm))
        if et_g_algorithm_text is not "sha1" and et_g_algorithm_text is not "sha-1" and et_g_algorithm_text is not "sha" then
            _et_fail("unsupported hash algorithm '" + et_g_algorithm + "'; only SHA-1 is supported")
        end
        if et_g_stat then
            set et_g_tag to _et_stat_tag(entity)
            if et_g_weak then
                give back "W/" + et_g_tag
            end
            give back et_g_tag
        end
        set et_g_content to entity
        if is_record(entity) then
            if _et_has(entity, "content") then
                set et_g_content to collections.field(entity, "content")
            else if _et_has(entity, "body") then
                set et_g_content to collections.field(entity, "body")
            else if _et_has(entity, "data") then
                set et_g_content to collections.field(entity, "data")
            else
                _et_fail("entity must be text, a byte list, or a stat/content record")
            end
        end
        set et_g_bytes to _et_to_bytes(et_g_content, "entity")
        set et_g_tag to ""
        if length(et_g_bytes) is 0 then
            set et_g_tag to ET_EMPTY_TAG
        else if length(et_g_bytes) <= ET_SHA1_MAX then
            set et_g_hash to _et_base64(_et_sha1(et_g_bytes))
            set et_g_hash_text to text.slice(et_g_hash, 0, 27)
            set et_g_tag to "\"" + _et_hex_positive(length(et_g_bytes)) + "-" + et_g_hash_text + "\""
        else
            set et_g_tag to "\"" + _et_hex_positive(length(et_g_bytes)) + "-" + _et_fast_hash(et_g_bytes) + "\""
        end
        if et_g_weak then
            give back "W/" + et_g_tag
        end
        give back et_g_tag
    end

    to _et_tag_record(value, weak, opaque)
        set et_tr_full to "\"" + opaque + "\""
        set et_tr_type to "strong"
        if weak then
            set et_tr_full to "W/" + et_tr_full
            set et_tr_type to "weak"
        end
        give back {
            ok: yes,
            valid: yes,
            weak: weak,
            strong: (weak is no),
            quoted: yes,
            opaque: opaque,
            tag: et_tr_full,
            etag: et_tr_full,
            value: et_tr_full,
            raw: value,
            type: et_tr_type
        }
    end

    to _et_invalid_record(value, reason)
        give back {
            ok: no,
            valid: no,
            weak: no,
            strong: no,
            quoted: no,
            opaque: nothing,
            tag: nothing,
            etag: nothing,
            value: nothing,
            raw: value,
            type: "invalid",
            error: reason,
            reason: reason,
            message: "web_etag: " + reason
        }
    end

    to parse_etag(value)
        if not is_text(value) then
            _et_fail("entity-tag must be text")
        end
        if length(value) > ET_MAX_TAG_LENGTH then
            _et_fail("entity-tag must be at most " + to_text(ET_MAX_TAG_LENGTH) + " characters")
        end
        if _et_has_control(value, no) then
            _et_fail("entity-tag contains a control or NUL character")
        end
        set et_p_work to value
        set et_p_weak to no
        if _et_starts_with(et_p_work, "W/") then
            set et_p_weak to yes
            set et_p_work to text.slice(et_p_work, 2, length(et_p_work) - 2)
        end
        if length(et_p_work) < 2 then
            _et_fail("entity-tag must be a quoted string")
        end
        if text.slice(et_p_work, 0, 1) is not "\"" then
            _et_fail("entity-tag must start with a double quote")
        end
        if text.slice(et_p_work, length(et_p_work) - 1, 1) is not "\"" then
            _et_fail("entity-tag must end with a double quote")
        end
        set et_p_opaque to text.slice(et_p_work, 1, length(et_p_work) - 2)
        if text.index_of(et_p_opaque, "\"") is not nothing then
            _et_fail("entity-tag opaque value must not contain a double quote")
        end
        if _et_has_invalid_opaque(et_p_opaque) then
            _et_fail("entity-tag opaque value contains a space, control, NUL, or DEL character")
        end
        give back _et_tag_record(value, et_p_weak, et_p_opaque)
    end

    to try_parse_etag(value)
        set et_tp_result to nothing
        try
            set et_tp_result to parse_etag(value)
        catch et_tp_problem
            set et_tp_result to _et_invalid_record(value, "invalid entity-tag")
        end
        give back et_tp_result
    end

    to is_weak_etag(value)
        if is_record(value) then
            if _et_has(value, "weak") then
                give back collections.field(value, "weak")
            end
            give back no
        end
        set et_iw_result to try_parse_etag(value)
        if et_iw_result.valid is no then
            give back no
        end
        give back et_iw_result.weak
    end

    to is_strong_etag(value)
        if is_record(value) then
            if _et_has(value, "strong") then
                give back collections.field(value, "strong")
            end
            if _et_has(value, "weak") then
                if collections.field(value, "weak") is yes then
                    give back no
                end
                give back yes
            end
            give back no
        end
        set et_is_result to try_parse_etag(value)
        if et_is_result.valid is no then
            give back no
        end
        give back et_is_result.strong
    end

    to _et_as_tag(value)
        if is_record(value) then
            if _et_has(value, "opaque") then
                set et_at_opaque to collections.field(value, "opaque")
                if not is_text(et_at_opaque) then
                    _et_fail("parsed entity-tag opaque value must be text")
                end
                set et_at_weak to no
                if _et_has(value, "weak") then
                    set et_at_weak to collections.field(value, "weak")
                    if et_at_weak is not yes and et_at_weak is not no then
                        _et_fail("parsed entity-tag weak field must be yes or no")
                    end
                end
                _et_validate_opaque(et_at_opaque)
                give back _et_tag_record(value, et_at_weak, et_at_opaque)
            end
            if _et_has(value, "tag") then
                give back parse_etag(collections.field(value, "tag"))
            end
            if _et_has(value, "etag") then
                give back parse_etag(collections.field(value, "etag"))
            end
            _et_fail("record is not a parsed entity-tag")
        end
        give back parse_etag(value)
    end

    to _et_validate_opaque(opaque)
        if not is_text(opaque) then
            _et_fail("opaque entity-tag must be text")
        end
        if _et_has_control(opaque, no) then
            _et_fail("opaque entity-tag contains a control or NUL character")
        end
        if text.index_of(opaque, "\"") is not nothing then
            _et_fail("opaque entity-tag must not contain a double quote")
        end
        if _et_has_invalid_opaque(opaque) then
            _et_fail("opaque entity-tag contains a space, control, NUL, or DEL character")
        end
        if length(opaque) + 4 > ET_MAX_TAG_LENGTH then
            _et_fail("entity-tag must be at most " + to_text(ET_MAX_TAG_LENGTH) + " characters")
        end
        give back nothing
    end

    to format_etag(first, second)
        set et_f_opaque to nothing
        set et_f_weak to no
        if is_record(first) then
            set et_f_parsed to _et_as_tag(first)
            set et_f_opaque to et_f_parsed.opaque
            set et_f_weak to et_f_parsed.weak
        else if is_text(first) then
            set et_f_text to first
            set et_f_looks_quoted to no
            if _et_starts_with(et_f_text, "W/") then
                set et_f_looks_quoted to yes
            else if _et_starts_with(et_f_text, "\"") then
                set et_f_looks_quoted to yes
            end
            if et_f_looks_quoted then
                set et_f_parsed to parse_etag(et_f_text)
                set et_f_opaque to et_f_parsed.opaque
                set et_f_weak to et_f_parsed.weak
            else
                set et_f_opaque to et_f_text
            end
        else
            _et_fail("format_etag expects text or a parsed entity-tag")
        end
        if second is not nothing then
            set et_f_weak to _et_weak_value(second, et_f_weak)
        end
        _et_validate_opaque(et_f_opaque)
        if et_f_weak then
            give back "W/\"" + et_f_opaque + "\""
        end
        give back "\"" + et_f_opaque + "\""
    end

    to compare_etag(first, second, mode)
        set et_c_first to _et_as_tag(first)
        set et_c_second to _et_as_tag(second)
        if _et_weak_mode(mode) then
            if et_c_first.opaque is et_c_second.opaque then
                give back yes
            end
            give back no
        end
        if et_c_first.weak is yes or et_c_second.weak is yes then
            give back no
        end
        if et_c_first.opaque is et_c_second.opaque then
            give back yes
        end
        give back no
    end

    to _et_split_list(value)
        if not is_text(value) then
            _et_fail("entity-tag list must be text")
        end
        set et_sl_parts to []
        set et_sl_current to ""
        set et_sl_in_quotes to no
        set et_sl_index to 0
        while et_sl_index < length(value)
            set et_sl_char to text.slice(value, et_sl_index, 1)
            if et_sl_char is "\"" then
                if et_sl_in_quotes then
                    set et_sl_in_quotes to no
                else
                    set et_sl_in_quotes to yes
                end
                set et_sl_current to et_sl_current + et_sl_char
            else if et_sl_char is "," and et_sl_in_quotes is no then
                set et_sl_parts to push(et_sl_parts, text.trim(et_sl_current))
                set et_sl_current to ""
            else
                set et_sl_current to et_sl_current + et_sl_char
            end
            set et_sl_index to et_sl_index + 1
        end
        set et_sl_parts to push(et_sl_parts, text.trim(et_sl_current))
        set et_sl_index to 0
        while et_sl_index < length(et_sl_parts)
            if length(et_sl_parts[et_sl_index]) is 0 then
                _et_fail("entity-tag list contains an empty element")
            end
            set et_sl_index to et_sl_index + 1
        end
        give back et_sl_parts
    end

    to parse_etag_list(value)
        if not is_text(value) then
            _et_fail("entity-tag list must be text")
        end
        if _et_has_control(value, yes) then
            _et_fail("entity-tag list contains a control, NUL, or header-injection byte")
        end
        set et_pl_trimmed to text.trim(value)
        if length(et_pl_trimmed) is 0 then
            _et_fail("entity-tag list must not be empty")
        end
        set et_pl_parts to _et_split_list(et_pl_trimmed)
        set et_pl_out to []
        for each et_pl_part in et_pl_parts
            if et_pl_part is "*" then
                set et_pl_out to push(et_pl_out, {ok: yes, valid: yes, weak: no, strong: yes, quoted: no, opaque: "*", tag: "*", etag: "*", value: "*", raw: et_pl_part, type: "wildcard"})
            else
                set et_pl_out to push(et_pl_out, parse_etag(et_pl_part))
            end
        end
        give back et_pl_out
    end

    to _et_is_wildcard_item(value)
        if is_text(value) then
            give back value is "*"
        end
        if is_record(value) then
            if _et_has(value, "type") then
                if collections.field(value, "type") is "wildcard" then
                    give back yes
                end
            end
            if _et_has(value, "tag") then
                if collections.field(value, "tag") is "*" then
                    give back yes
                end
            end
        end
        give back no
    end

    to _et_headerish(value)
        if is_list(value) then
            give back yes
        end
        if is_record(value) then
            give back _et_is_wildcard_item(value)
        end
        if not is_text(value) then
            give back no
        end
        set et_hi_trimmed to text.trim(value)
        if et_hi_trimmed is "*" then
            give back yes
        end
        if text.index_of(et_hi_trimmed, ",") is not nothing then
            give back yes
        end
        give back no
    end

    to _et_header_matches(candidate, header, weak)
        if header is nothing then
            give back no
        end
        if is_list(header) then
            set et_hm_tags to header
        else if is_record(header) then
            set et_hm_tags to [header]
        else if is_text(header) then
            if _et_has_control(header, yes) then
                _et_fail("entity-tag header contains a control, NUL, or header-injection byte")
            end
            set et_hm_trimmed to text.trim(header)
            if length(et_hm_trimmed) is 0 then
                give back no
            end
            if et_hm_trimmed is "*" then
                give back yes
            end
            set et_hm_tags to parse_etag_list(et_hm_trimmed)
        else
            _et_fail("entity-tag header must be text or a list of tags")
        end
        if is_list(candidate) then
            for each et_hm_candidate_item in candidate
                set et_hm_candidate_tag to _et_as_tag(et_hm_candidate_item)
                for each et_hm_header_item in et_hm_tags
                    if _et_is_wildcard_item(et_hm_header_item) then
                        give back yes
                    end
                    set et_hm_header_tag to _et_as_tag(et_hm_header_item)
                    if weak then
                        if et_hm_candidate_tag.opaque is et_hm_header_tag.opaque then
                            give back yes
                        end
                    else
                        if et_hm_candidate_tag.weak is no and et_hm_header_tag.weak is no and et_hm_candidate_tag.opaque is et_hm_header_tag.opaque then
                            give back yes
                        end
                    end
                end
            end
            give back no
        end
        set et_hm_candidate_tag to _et_as_tag(candidate)
        for each et_hm_header_item in et_hm_tags
            if _et_is_wildcard_item(et_hm_header_item) then
                give back yes
            end
            set et_hm_header_tag to _et_as_tag(et_hm_header_item)
            if weak then
                if et_hm_candidate_tag.opaque is et_hm_header_tag.opaque then
                    give back yes
                end
            else
                if et_hm_candidate_tag.weak is no and et_hm_header_tag.weak is no and et_hm_candidate_tag.opaque is et_hm_header_tag.opaque then
                    give back yes
                end
            end
        end
        give back no
    end

    to _et_single_valid(value)
        if not is_text(value) then
            give back no
        end
        set et_sv_result to try_parse_etag(value)
        give back et_sv_result.valid
    end

    to _et_pick_header(first, second)
        if _et_headerish(first) or _et_headerish(second) then
            set et_ph_first_single to _et_single_valid(first)
            set et_ph_second_single to _et_single_valid(second)
            if et_ph_first_single and et_ph_second_single is no then
                give back {header: second, candidate: first}
            end
            if et_ph_second_single and et_ph_first_single is no then
                give back {header: first, candidate: second}
            end
            if _et_headerish(first) then
                give back {header: first, candidate: second}
            end
            give back {header: second, candidate: first}
        end
        give back {header: second, candidate: first}
    end

    to matches_if_none_match(first, second)
        set et_mn_pick to _et_pick_header(first, second)
        give back _et_header_matches(et_mn_pick.candidate, et_mn_pick.header, yes)
    end

    to matches_if_match(first, second)
        set et_mm_pick to _et_pick_header(first, second)
        give back _et_header_matches(et_mm_pick.candidate, et_mm_pick.header, no)
    end

    export all
end
