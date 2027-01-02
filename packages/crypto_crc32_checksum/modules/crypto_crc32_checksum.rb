// crypto_crc32_checksum - pure Redblue CRC-32 checksum primitives.
//
// Public functions:
//   crc32_ieee(data, initial)        CRC-32 IEEE 802.3 one-shot checksum
//   crc32_castagnoli(data, initial)  CRC-32C Castagnoli one-shot checksum
//   crc32_bytes(data, initial)       alias for crc32_ieee
//   crc32_update(...)                streaming update of a running checksum
//   crc32_init / crc32_final         explicit streaming state helpers
//   crc32_final_raw(...)              raw checksum finalization helper
//   crc32_hex(data, ...)             eight lowercase hexadecimal digits
//   crc32_verify(...)                boolean comparison against a checksum
//   verify_checksum(...)             algorithm-dispatching verifier
//   adler32(data)                    Adler-32 checksum
//   fnv1a_64 / fnv1a_64_hex          FNV-1a 64-bit hash helpers
//
// Both CRC families use the reflected form with initial value 0xFFFFFFFF and
// final XOR 0xFFFFFFFF. The empty input therefore produces 0x00000000.
// Data may be text (hashed as its UTF-8 bytes) or a list of whole-number
// bytes from 0 to 255. CRC-32, CRC-32C, and Adler-32 intermediate arithmetic
// stays below 2^32. FNV-1a 64 uses exact integer products and high-word sums
// up to roughly 1.9e12 (well inside IEEE-754's exact integer range below
// 2^53), so no signed overflow or floating-point rounding occurs for any input
// byte or table entry.
//
// The CRC parameters follow the public Rocksoft/Williams catalogue. The API is
// modeled on zlib crc32 (zlib License), Python binascii.crc32 (PSF-2.0), Go
// hash/crc32 (BSD-3-Clause), and the Rust crc and crc32fast crates
// (MIT/Apache-2.0). This is original pure Redblue code with no native shims.
module crypto_crc32_checksum
    export crc32_ieee, crc32_castagnoli, crc32_bytes, crc32_update, crc32_init, crc32_final, crc32_final_raw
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
    set _ccc_max_decimal_chars to 32
    set _ccc_nibble_xor_cache to []
    set _ccc_state_key to nothing
    set _ccc_dec_min_cache to nothing
    set _ccc_dec_max_cache to nothing

    to _ccc_fail(reason)
        // Fail closed with a deterministic catchable Runtime error. The fixed
        // package prefix is always retained and caller-controlled text is
        // never interpolated here. The explicit assertion guarantees this
        // failure path cannot fall through and return a value.
        assert(no, "crypto_crc32_checksum: " + reason)
        // Assert-independent fail-closed fallback: even if a host compiles
        // out assertion checks, formatting the non-decimal prefixed marker
        // below raises an unconditional runtime error carrying the package
        // prefix. The empty-list index after it is a second unconditional
        // guard in case a future runtime ever accepts that marker text, so no
        // sentinel value or normal return is reachable on either path.
        set ccc_f_abort to decimal.from_text("crypto_crc32_checksum: " + reason)
        if ccc_f_abort is nothing then
            set ccc_f_guard to []
            give back ccc_f_guard[length(ccc_f_guard) + 1]
        end
        set ccc_f_guard to []
        give back ccc_f_guard[length(ccc_f_guard) + 1]
    end

    to _ccc_safe_length(value, label)
        set ccc_sl_result to nothing
        set ccc_sl_ok to yes
        try
            set ccc_sl_result to length(value)
        catch ccc_sl_problem
            set ccc_sl_ok to no
        end
        if ccc_sl_ok is no or not _ccc_is_whole(ccc_sl_result) then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_sl_result
    end

    to _ccc_safe_trim(value, label)
        set ccc_st_result to nothing
        set ccc_st_ok to yes
        try
            set ccc_st_result to text.trim(value)
        catch ccc_st_problem
            set ccc_st_ok to no
        end
        if ccc_st_ok is no or not is_text(ccc_st_result) then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_st_result
    end

    to _ccc_safe_lowercase(value, label)
        set ccc_slo_result to nothing
        set ccc_slo_ok to yes
        try
            set ccc_slo_result to text.lowercase(value)
        catch ccc_slo_problem
            set ccc_slo_ok to no
        end
        if ccc_slo_ok is no or not is_text(ccc_slo_result) then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_slo_result
    end

    to _ccc_safe_uppercase(value, label)
        set ccc_su_result to nothing
        set ccc_su_ok to yes
        try
            set ccc_su_result to uppercase(value)
        catch ccc_su_problem
            set ccc_su_ok to no
        end
        if ccc_su_ok is no or not is_text(ccc_su_result) then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_su_result
    end

    to _ccc_safe_slice(value, start, count, label)
        set ccc_ss_result to nothing
        set ccc_ss_ok to yes
        try
            set ccc_ss_result to text.slice(value, start, count)
        catch ccc_ss_problem
            set ccc_ss_ok to no
        end
        if ccc_ss_ok is no or not is_text(ccc_ss_result) then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_ss_result
    end

    to _ccc_safe_index_of(haystack, needle, label)
        set ccc_si_result to nothing
        set ccc_si_ok to yes
        try
            set ccc_si_result to text.index_of(haystack, needle)
        catch ccc_si_problem
            set ccc_si_ok to no
        end
        if ccc_si_ok is no then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_si_result
    end

    to _ccc_safe_starts_with(value, prefix, label)
        set ccc_sw_result to no
        set ccc_sw_ok to yes
        try
            set ccc_sw_result to starts_with(value, prefix)
        catch ccc_sw_problem
            set ccc_sw_ok to no
        end
        if ccc_sw_ok is no then
            _ccc_fail(label + " must be valid UTF-8 text")
        end
        give back ccc_sw_result
    end

    to _ccc_state_key_material()
        // Process-local secret material mixed from host UUID output and kept
        // only in private module state. Tokens are keyed digests over canonical
        // fields rather than public constant formulas, but this is tamper
        // evidence, not an adversarial security boundary.
        if _ccc_state_key is not nothing then
            give back _ccc_state_key
        end
        set ccc_skm_ok to yes
        set ccc_skm_material to nothing
        set ccc_skm_key to nothing
        try
            set ccc_skm_uuid1 to uuid_generate()
            set ccc_skm_uuid2 to uuid_generate()
            set ccc_skm_material to "crypto_crc32_checksum:state-key:v1:" + to_text(ccc_skm_uuid1) + ":" + to_text(ccc_skm_uuid2)
            set ccc_skm_key to hash_sha256(ccc_skm_material)
        catch ccc_skm_problem
            set ccc_skm_ok to no
        end
        if ccc_skm_ok is no or not is_text(ccc_skm_key) then
            _ccc_fail("state key source unavailable")
        end
        if _ccc_safe_length(ccc_skm_key, "state key") is not 64 then
            _ccc_fail("state key source unavailable")
        end
        set _ccc_state_key to ccc_skm_key
        give back _ccc_state_key
    end

    to _ccc_state_token(algorithm, checksum, state_length)
        // Stateless keyed digest over canonical fields using a process-local
        // secret. This detects accidental or naive field tampering, but it is
        // NOT an adversarial authentication boundary: callers who can invoke
        // the streaming API can mint valid states for reachable checksums and
        // lengths, and the host UUID source is trusted only as far as the host
        // runtime. No module-global registry is retained, so repeated updates
        // consume bounded memory. States are process-local and non-portable.
        set ccc_st_key to _ccc_state_key_material()
        set ccc_st_material to ccc_st_key + "|" + algorithm + "|" + to_text(checksum) + "|" + to_text(state_length)
        set ccc_st_digest to nothing
        set ccc_st_ok to yes
        try
            set ccc_st_digest to hash_sha256(ccc_st_material)
        catch ccc_st_problem
            set ccc_st_ok to no
        end
        if ccc_st_ok is no or not is_text(ccc_st_digest) then
            _ccc_fail("state token derivation failed")
        end
        if _ccc_safe_length(ccc_st_digest, "state token") is not 64 then
            _ccc_fail("state token derivation failed")
        end
        give back ccc_st_digest
    end

    to _ccc_register_state(algorithm, checksum, state_length)
        set ccc_rs_token to _ccc_state_token(algorithm, checksum, state_length)
        give back {algorithm: algorithm, value: checksum, length: state_length, token: ccc_rs_token}
    end

    to _ccc_validate_state(state)
        // Fixed-field validation only. Never call keys(state): a caller can
        // pass an arbitrarily wide record, and enumerating keys would allocate
        // and scan all attacker-controlled extra fields. Missing fields read
        // as nothing and fail closed; extra fields are ignored.
        if not is_record(state) then
            _ccc_fail("state must be an issued streaming state record")
        end
        set ccc_vs_algorithm to state.algorithm
        set ccc_vs_value to state.value
        set ccc_vs_length to state.length
        set ccc_vs_token to state.token
        if not is_text(ccc_vs_algorithm) then
            _ccc_fail("state must include algorithm, value, length, and token fields from crc32_init or crc32_update")
        end
        if ccc_vs_algorithm is not "ieee" and ccc_vs_algorithm is not "castagnoli" then
            _ccc_fail("state record fields are not a valid issued state: algorithm mismatch")
        end
        if type_of(ccc_vs_value) is not "number" then
            _ccc_fail("state record fields are not a valid issued state: checksum mismatch")
        end
        if not _ccc_is_whole(ccc_vs_value) or ccc_vs_value < 0 or ccc_vs_value > _ccc_u32_max then
            _ccc_fail("state record fields are not a valid issued state: checksum mismatch")
        end
        if type_of(ccc_vs_length) is not "number" then
            _ccc_fail("state record fields are not a valid issued state: length mismatch")
        end
        if not _ccc_is_whole(ccc_vs_length) or ccc_vs_length < 0 or ccc_vs_length > _ccc_max_length then
            _ccc_fail("state record fields are not a valid issued state: length mismatch")
        end
        if ccc_vs_length is 0 and ccc_vs_value is not 0 then
            _ccc_fail("state record invariant violation: zero-length state must have zero checksum")
        end
        if not is_text(ccc_vs_token) or _ccc_safe_length(ccc_vs_token, "state token") is not 64 then
            _ccc_fail("state record token is not a valid handle for these canonical fields")
        end
        set ccc_vs_expected_token to _ccc_state_token(ccc_vs_algorithm, ccc_vs_value, ccc_vs_length)
        if ccc_vs_token is not ccc_vs_expected_token then
            _ccc_fail("state record token is not a valid handle for these canonical fields")
        end
        give back {algorithm: ccc_vs_algorithm, value: ccc_vs_value, length: ccc_vs_length}
    end

    to _ccc_is_whole(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        // Reject non-finite and astronomically large numbers before any
        // floor/bounds arithmetic so Infinity/NaN can never leak a generic
        // interpreter error. Valid checksums and lengths are far below 1e18.
        if value > 1000000000000000000 or value < -1000000000000000000 then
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

    to _ccc_decimal_bounds()
        // Cache conservative O(1) magnitude bounds before any decimal.to_text
        // conversion so hostile out-of-range decimals never reach formatting.
        if _ccc_dec_min_cache is not nothing and _ccc_dec_max_cache is not nothing then
            give back {min: _ccc_dec_min_cache, max: _ccc_dec_max_cache}
        end
        set ccc_db_min to nothing
        set ccc_db_max to nothing
        set ccc_db_ok to yes
        try
            set ccc_db_min to decimal.from_text("-100000000000000000000000000000000")
            set ccc_db_max to decimal.from_text("100000000000000000000000000000000")
        catch ccc_db_problem
            set ccc_db_ok to no
        end
        if ccc_db_ok is no or ccc_db_min is nothing or ccc_db_max is nothing then
            give back nothing
        end
        set _ccc_dec_min_cache to ccc_db_min
        set _ccc_dec_max_cache to ccc_db_max
        give back {min: ccc_db_min, max: ccc_db_max}
    end

    to _ccc_decimal_in_range(value)
        set ccc_dir_bounds to _ccc_decimal_bounds()
        if ccc_dir_bounds is nothing then
            give back no
        end
        set ccc_dir_out to no
        set ccc_dir_ok to yes
        try
            if value is less than ccc_dir_bounds.min then
                set ccc_dir_out to yes
            end
            if value is greater than ccc_dir_bounds.max then
                set ccc_dir_out to yes
            end
        catch ccc_dir_problem
            set ccc_dir_ok to no
        end
        if ccc_dir_ok is no then
            give back no
        end
        give back not ccc_dir_out
    end

    to _ccc_decimal_canonical_text(value, max_chars)
        // Reject out-of-range and fractional decimals with O(1) comparisons
        // and floor arithmetic before any formatting. Every caller only needs
        // whole canonical decimals, so rejecting fractions and huge/tiny
        // exponents here prevents a hostile compact decimal from expanding
        // during decimal.to_text. The runtime caps decimal scale (18 places)
        // and coefficient size, so in-range whole canonical text is bounded;
        // the final length gate enforces the caller cap before any arithmetic
        // or parsing.
        if type_of(value) is not "decimal" then
            give back nothing
        end
        if not _ccc_decimal_in_range(value) then
            give back nothing
        end
        set ccc_dct_floor to nothing
        set ccc_dct_floor_ok to yes
        try
            set ccc_dct_floor to math.floor(value)
        catch ccc_dct_floor_problem
            set ccc_dct_floor_ok to no
        end
        if ccc_dct_floor_ok is no or ccc_dct_floor is nothing or value is not ccc_dct_floor then
            give back nothing
        end
        set ccc_dct_text to nothing
        set ccc_dct_ok to yes
        try
            set ccc_dct_text to decimal.to_text(value)
        catch ccc_dct_problem
            set ccc_dct_ok to no
        end
        if ccc_dct_ok is no or not is_text(ccc_dct_text) then
            give back nothing
        end
        set ccc_dct_length to _ccc_safe_length(ccc_dct_text, "decimal text")
        if ccc_dct_length is 0 or ccc_dct_length > max_chars then
            give back nothing
        end
        give back ccc_dct_text
    end

    to _ccc_decimal_digits_to_number(value, max_digits)
        set ccc_ddn_length to _ccc_safe_length(value, "decimal text")
        if ccc_ddn_length is 0 or ccc_ddn_length > max_digits then
            give back nothing
        end
        set ccc_ddn_value to 0
        set ccc_ddn_index to 0
        while ccc_ddn_index < ccc_ddn_length
            set ccc_ddn_char to _ccc_safe_slice(value, ccc_ddn_index, 1, "decimal text")
            set ccc_ddn_digit to _ccc_safe_index_of("0123456789", ccc_ddn_char, "decimal text")
            if ccc_ddn_digit is nothing then
                give back nothing
            end
            set ccc_ddn_value to ccc_ddn_value * 10 + ccc_ddn_digit
            set ccc_ddn_index to ccc_ddn_index + 1
        end
        give back ccc_ddn_value
    end

    to _ccc_try_u32(value)
        if type_of(value) is "decimal" then
            set ccc_tu_text to _ccc_decimal_canonical_text(value, _ccc_max_decimal_chars)
            if ccc_tu_text is nothing then
                give back nothing
            end
            set ccc_tu_number to _ccc_decimal_digits_to_number(ccc_tu_text, 10)
            if ccc_tu_number is nothing then
                give back nothing
            end
            if ccc_tu_number > _ccc_u32_max then
                give back nothing
            end
            give back ccc_tu_number
        end
        if not _ccc_is_whole(value) then
            give back nothing
        end
        if value < 0 or value > _ccc_u32_max then
            give back nothing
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
        if type_of(value) is "decimal" then
            set ccc_rl_text to _ccc_decimal_canonical_text(value, _ccc_max_decimal_chars)
            if ccc_rl_text is nothing then
                _ccc_fail("state length must be a whole number that is not negative")
            end
            set ccc_rl_number to _ccc_decimal_digits_to_number(ccc_rl_text, 16)
            if ccc_rl_number is nothing then
                _ccc_fail("state length must be a whole number that is not negative")
            end
            if ccc_rl_number > _ccc_max_length then
                _ccc_fail("state length must be at most " + to_text(_ccc_max_length))
            end
            give back ccc_rl_number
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
        give back value
    end

    to _ccc_bytes(data, label)
        if is_text(data) then
            set ccc_b_char_length to _ccc_safe_length(data, label)
            if ccc_b_char_length > _ccc_max_input then
                _ccc_fail(label + " must be at most " + to_text(_ccc_max_input) + " bytes")
            end
            // Wrap Unicode encoding failures (for example lone surrogates
            // or invalid scalar text if a host ever permits constructing it)
            // in the package-prefixed fail-closed error without echoing input.
            set ccc_b_text to nothing
            set ccc_b_ok to yes
            try
                set ccc_b_text to bytes.from_text(data)
            catch ccc_b_problem
                set ccc_b_ok to no
            end
            if ccc_b_ok is no or ccc_b_text is nothing then
                _ccc_fail(label + " must be valid UTF-8 text")
            end
            set ccc_b_byte_length to _ccc_safe_length(ccc_b_text, label)
            if ccc_b_byte_length > _ccc_max_input then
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
        // Always return a fresh normalized list so caller-owned byte lists are
        // never aliased or mutated by downstream checksum code.
        set ccc_b_result to []
        set ccc_b_index to 0
        while ccc_b_index < length(data)
            set ccc_b_value to data[ccc_b_index]
            set ccc_b_number to _ccc_try_u32(ccc_b_value)
            if ccc_b_number is nothing then
                _ccc_fail("byte at index " + to_text(ccc_b_index) + " must be a whole number from 0 to 255")
            end
            if ccc_b_number > 255 then
                _ccc_fail("byte at index " + to_text(ccc_b_index) + " must be a whole number from 0 to 255")
            end
            append("ccc_b_result", ccc_b_number)
            set ccc_b_index to ccc_b_index + 1
        end
        give back ccc_b_result
    end

    to _ccc_alias_key(value, label)
        // Catalogue spellings mix '-', '_' and '/' freely. Build a separator
        // free key so every separator combination reaches the same family.
        set ccc_ak_key to ""
        set ccc_ak_index to 0
        set ccc_ak_length to _ccc_safe_length(value, label)
        while ccc_ak_index < ccc_ak_length
            set ccc_ak_char to _ccc_safe_slice(value, ccc_ak_index, 1, label)
            if ccc_ak_char is not "-" and ccc_ak_char is not "_" and ccc_ak_char is not "/" then
                set ccc_ak_key to ccc_ak_key + ccc_ak_char
            end
            set ccc_ak_index to ccc_ak_index + 1
        end
        give back ccc_ak_key
    end

    to _ccc_algorithm(value)
        if value is nothing then
            give back "ieee"
        end
        if not is_text(value) then
            _ccc_fail("algorithm must be text")
        end
        if _ccc_safe_length(value, "algorithm") > _ccc_max_algorithm_chars then
            _ccc_fail("algorithm name is too long")
        end
        set ccc_a_name to _ccc_safe_lowercase(_ccc_safe_trim(value, "algorithm"), "algorithm")
        if _ccc_safe_length(ccc_a_name, "algorithm") > _ccc_max_algorithm_chars then
            _ccc_fail("algorithm name is too long")
        end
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
        // Separator-mixed fallback: accept any mix of '-', '_' and '/' for
        // the catalogue names above, but never guess an unknown family.
        set ccc_a_key to _ccc_alias_key(ccc_a_name, "algorithm")
        if ccc_a_key is "ieee" or ccc_a_key is "crc32" or ccc_a_key is "crc32ieee" or ccc_a_key is "ieee8023" or ccc_a_key is "8023" then
            give back "ieee"
        end
        if ccc_a_key is "isohdlc" or ccc_a_key is "hdlc" or ccc_a_key is "crc32isohdlc" or ccc_a_key is "crc32hdlc" then
            give back "ieee"
        end
        if ccc_a_key is "castagnoli" or ccc_a_key is "castagnoli32" or ccc_a_key is "crc32c" then
            give back "castagnoli"
        end
        if ccc_a_key is "crc32castagnoli" or ccc_a_key is "crc32ccastagnoli" or ccc_a_key is "iscsi" or ccc_a_key is "crc32iscsi" or ccc_a_key is "crc32ciscsi" then
            give back "castagnoli"
        end
        _ccc_fail("unknown CRC algorithm")
    end

    to _ccc_build_nibble_xor_table()
        // 16x16 nibble XOR lookup built once. This replaces the deeply nested
        // per-bit XOR loops that amplified CPU work on the 32 KiB input cap
        // while keeping the implementation pure Redblue arithmetic.
        set ccc_bnx_table to []
        set ccc_bnx_left to 0
        while ccc_bnx_left < 16
            set ccc_bnx_right to 0
            while ccc_bnx_right < 16
                set ccc_bnx_a to ccc_bnx_left
                set ccc_bnx_b to ccc_bnx_right
                set ccc_bnx_value to 0
                set ccc_bnx_place to 1
                set ccc_bnx_step to 0
                while ccc_bnx_step < 4
                    set ccc_bnx_abit to ccc_bnx_a % 2
                    set ccc_bnx_bbit to ccc_bnx_b % 2
                    if ccc_bnx_abit is not ccc_bnx_bbit then
                        set ccc_bnx_value to ccc_bnx_value + ccc_bnx_place
                    end
                    set ccc_bnx_a to math.floor(ccc_bnx_a / 2)
                    set ccc_bnx_b to math.floor(ccc_bnx_b / 2)
                    set ccc_bnx_place to ccc_bnx_place * 2
                    set ccc_bnx_step to ccc_bnx_step + 1
                end
                set ccc_bnx_table to push(ccc_bnx_table, ccc_bnx_value)
                set ccc_bnx_right to ccc_bnx_right + 1
            end
            set ccc_bnx_left to ccc_bnx_left + 1
        end
        give back ccc_bnx_table
    end

    to _ccc_nibble_xor_table()
        if length(_ccc_nibble_xor_cache) is 0 then
            set _ccc_nibble_xor_cache to _ccc_build_nibble_xor_table()
        end
        give back _ccc_nibble_xor_cache
    end

    to _ccc_xor8(left, right)
        set ccc_x8_table to _ccc_nibble_xor_table()
        set ccc_x8_left to left % 256
        set ccc_x8_right to right % 256
        set ccc_x8_high to ccc_x8_table[math.floor(ccc_x8_left / 16) * 16 + math.floor(ccc_x8_right / 16)]
        set ccc_x8_low to ccc_x8_table[ccc_x8_left % 16 * 16 + ccc_x8_right % 16]
        give back ccc_x8_high * 16 + ccc_x8_low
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
        set ccc_h32_value to _ccc_require_u32(value, "hex checksum") % 4294967296
        set ccc_h32_digits to "0123456789abcdef"
        set ccc_h32_hex to ""
        set ccc_h32_divisor to 268435456
        while ccc_h32_divisor >= 1
            set ccc_h32_nibble to math.floor(ccc_h32_value / ccc_h32_divisor) % 16
            set ccc_h32_hex to ccc_h32_hex + text.slice(ccc_h32_digits, ccc_h32_nibble, 1)
            set ccc_h32_divisor to math.floor(ccc_h32_divisor / 16)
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

    to _ccc_is_hex_text(value, label)
        set ccc_iht_length to _ccc_safe_length(value, label)
        if ccc_iht_length is 0 then
            give back no
        end
        set ccc_iht_index to 0
        while ccc_iht_index < ccc_iht_length
            if _ccc_safe_index_of("0123456789abcdef", _ccc_safe_slice(value, ccc_iht_index, 1, label), label) is nothing then
                give back no
            end
            set ccc_iht_index to ccc_iht_index + 1
        end
        give back yes
    end

    to _ccc_is_decimal_text(value, label)
        set ccc_idt_length to _ccc_safe_length(value, label)
        if ccc_idt_length is 0 then
            give back no
        end
        set ccc_idt_index to 0
        while ccc_idt_index < ccc_idt_length
            if _ccc_safe_index_of("0123456789", _ccc_safe_slice(value, ccc_idt_index, 1, label), label) is nothing then
                give back no
            end
            set ccc_idt_index to ccc_idt_index + 1
        end
        give back yes
    end

    to _ccc_trim_leading_zeros(value, label)
        set ccc_tlz_index to 0
        set ccc_tlz_length to _ccc_safe_length(value, label)
        while ccc_tlz_index < ccc_tlz_length - 1 and _ccc_safe_slice(value, ccc_tlz_index, 1, label) is "0"
            set ccc_tlz_index to ccc_tlz_index + 1
        end
        if ccc_tlz_index is 0 then
            give back value
        end
        give back _ccc_safe_slice(value, ccc_tlz_index, ccc_tlz_length - ccc_tlz_index, label)
    end

    to _ccc_hex_to_number(value, label)
        if _ccc_safe_length(value, label) > 8 or not _ccc_is_hex_text(value, label) then
            give back nothing
        end
        set ccc_hn_value to 0
        set ccc_hn_index to 0
        set ccc_hn_length to _ccc_safe_length(value, label)
        while ccc_hn_index < ccc_hn_length
            set ccc_hn_digit to _ccc_safe_index_of("0123456789abcdef", _ccc_safe_slice(value, ccc_hn_index, 1, label), label)
            set ccc_hn_value to ccc_hn_value * 16 + ccc_hn_digit
            set ccc_hn_index to ccc_hn_index + 1
        end
        give back ccc_hn_value
    end

    to _ccc_decimal_to_u32(value, label)
        set ccc_dt_length to _ccc_safe_length(value, label)
        if ccc_dt_length is 0 or ccc_dt_length > _ccc_max_expected_chars then
            give back nothing
        end
        set ccc_dt_text to _ccc_trim_leading_zeros(value, label)
        if _ccc_safe_length(ccc_dt_text, label) > 10 then
            give back nothing
        end
        set ccc_dt_value to 0
        set ccc_dt_index to 0
        set ccc_dt_text_length to _ccc_safe_length(ccc_dt_text, label)
        while ccc_dt_index < ccc_dt_text_length
            set ccc_dt_char to _ccc_safe_slice(ccc_dt_text, ccc_dt_index, 1, label)
            set ccc_dt_digit to _ccc_safe_index_of("0123456789", ccc_dt_char, label)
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
        set ccc_pe_input_length to _ccc_safe_length(value, "expected checksum")
        if ccc_pe_input_length > _ccc_max_expected_chars then
            give back ccc_pe_values
        end
        set ccc_pe_text to _ccc_safe_lowercase(_ccc_safe_trim(value, "expected checksum"), "expected checksum")
        set ccc_pe_text_length to _ccc_safe_length(ccc_pe_text, "expected checksum")
        if ccc_pe_text_length is 0 or ccc_pe_text_length > _ccc_max_expected_chars then
            give back ccc_pe_values
        end
        if _ccc_safe_starts_with(ccc_pe_text, "0x", "expected checksum") then
            set ccc_pe_text to _ccc_safe_slice(ccc_pe_text, 2, ccc_pe_text_length - 2, "expected checksum")
            set ccc_pe_text_length to _ccc_safe_length(ccc_pe_text, "expected checksum")
            if ccc_pe_text_length is 0 then
                give back ccc_pe_values
            end
            set ccc_pe_text to _ccc_trim_leading_zeros(ccc_pe_text, "expected checksum")
            if _ccc_safe_length(ccc_pe_text, "expected checksum") > 8 then
                give back ccc_pe_values
            end
            give back _ccc_add_candidate(ccc_pe_values, _ccc_hex_to_number(ccc_pe_text, "expected checksum"))
        end
        if _ccc_is_decimal_text(ccc_pe_text, "expected checksum") then
            // Unambiguous rule for 32-bit expectations: unprefixed all-digit
            // text is always decimal. Hexadecimal text requires an explicit
            // 0x/0X prefix, or contains at least one a-f digit.
            give back _ccc_add_candidate(ccc_pe_values, _ccc_decimal_to_u32(ccc_pe_text, "expected checksum"))
        end
        if _ccc_is_hex_text(ccc_pe_text, "expected checksum") then
            set ccc_pe_hex_text to _ccc_trim_leading_zeros(ccc_pe_text, "expected checksum")
            if _ccc_safe_length(ccc_pe_hex_text, "expected checksum") <= 8 then
                set ccc_pe_values to _ccc_add_candidate(ccc_pe_values, _ccc_hex_to_number(ccc_pe_hex_text, "expected checksum"))
            end
        end
        give back ccc_pe_values
    end

    to _ccc_hex_to_decimal(value, label)
        set ccc_hd_length to _ccc_safe_length(value, label)
        if ccc_hd_length is 0 or ccc_hd_length > 16 or not _ccc_is_hex_text(value, label) then
            give back nothing
        end
        set ccc_hd_ok to yes
        set ccc_hd_value to nothing
        set ccc_hd_index to 0
        try
            set ccc_hd_value to decimal.from_text("0")
            set ccc_hd_sixteen to decimal.from_text("16")
            while ccc_hd_index < ccc_hd_length
                set ccc_hd_digit to _ccc_safe_index_of("0123456789abcdef", _ccc_safe_slice(value, ccc_hd_index, 1, label), label)
                set ccc_hd_value to ccc_hd_value * ccc_hd_sixteen + decimal.from_number(ccc_hd_digit)
                set ccc_hd_index to ccc_hd_index + 1
            end
        catch ccc_hd_problem
            set ccc_hd_ok to no
        end
        if ccc_hd_ok is no or ccc_hd_value is nothing then
            give back nothing
        end
        give back ccc_hd_value
    end

    to _ccc_u64_max_decimal()
        give back decimal.from_text("18446744073709551615")
    end

    to _ccc_bound_expected64(value)
        if type_of(value) is not "decimal" then
            give back nothing
        end
        set ccc_be_text to _ccc_decimal_canonical_text(value, _ccc_max_decimal_chars)
        if ccc_be_text is nothing then
            give back nothing
        end
        // Canonical decimal text from decimal.to_text contains no sign, no
        // exponent, and no decimal point for exact whole values. Reject any
        // remaining character and cap at 20 decimal digits before parsing.
        set ccc_be_trimmed to _ccc_trim_leading_zeros(ccc_be_text, "expected checksum")
        set ccc_be_trimmed_length to _ccc_safe_length(ccc_be_trimmed, "expected checksum")
        if ccc_be_trimmed_length is 0 or ccc_be_trimmed_length > 20 then
            give back nothing
        end
        set ccc_be_all_digits to yes
        set ccc_be_index to 0
        while ccc_be_index < ccc_be_trimmed_length
            if _ccc_safe_index_of("0123456789", _ccc_safe_slice(ccc_be_trimmed, ccc_be_index, 1, "expected checksum"), "expected checksum") is nothing then
                set ccc_be_all_digits to no
            end
            set ccc_be_index to ccc_be_index + 1
        end
        if ccc_be_all_digits is no then
            give back nothing
        end
        set ccc_be_ok to yes
        set ccc_be_decimal to nothing
        try
            set ccc_be_decimal to decimal.from_text(ccc_be_trimmed)
            if ccc_be_decimal > _ccc_u64_max_decimal() then
                set ccc_be_ok to no
            end
        catch ccc_be_problem
            set ccc_be_ok to no
        end
        if ccc_be_ok is no or ccc_be_decimal is nothing then
            give back nothing
        end
        give back ccc_be_decimal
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
            // Numbers above the exact safe integer range may already be
            // rounded by the interpreter, so reject them as ambiguous instead
            // of accepting a lossy value. Use decimal or hex for 64-bit hashes.
            if value > 9007199254740991 then
                give back ccc_p64_values
            end
            set ccc_p64_number_ok to yes
            set ccc_p64_number to nothing
            try
                set ccc_p64_number to decimal.from_number(value)
                if decimal.to_number(ccc_p64_number) is not value then
                    set ccc_p64_number_ok to no
                end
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
        if _ccc_safe_length(value, "expected checksum") > _ccc_max_expected_chars then
            give back ccc_p64_values
        end
        set ccc_p64_text to _ccc_safe_lowercase(_ccc_safe_trim(value, "expected checksum"), "expected checksum")
        set ccc_p64_text_length to _ccc_safe_length(ccc_p64_text, "expected checksum")
        if ccc_p64_text_length > _ccc_max_expected_chars then
            give back ccc_p64_values
        end
        if ccc_p64_text_length is 0 then
            give back ccc_p64_values
        end
        if _ccc_safe_starts_with(ccc_p64_text, "0x", "expected checksum") then
            set ccc_p64_text to _ccc_safe_slice(ccc_p64_text, 2, ccc_p64_text_length - 2, "expected checksum")
            set ccc_p64_text_length to _ccc_safe_length(ccc_p64_text, "expected checksum")
            if ccc_p64_text_length is 0 then
                give back ccc_p64_values
            end
            set ccc_p64_text to _ccc_trim_leading_zeros(ccc_p64_text, "expected checksum")
            set ccc_p64_hex to _ccc_hex_to_decimal(ccc_p64_text, "expected checksum")
            if ccc_p64_hex is nothing then
                give back ccc_p64_values
            end
            give back _ccc_add_candidate(ccc_p64_values, _ccc_bound_expected64(ccc_p64_hex))
        end
        if _ccc_is_decimal_text(ccc_p64_text, "expected checksum") then
            // Unambiguous rule for 64-bit expectations: unprefixed all-digit
            // text is always decimal. Hexadecimal text requires an explicit
            // 0x/0X prefix, or contains at least one a-f digit.
            set ccc_p64_dec_text to _ccc_trim_leading_zeros(ccc_p64_text, "expected checksum")
            if _ccc_safe_length(ccc_p64_dec_text, "expected checksum") <= 20 then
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
        if _ccc_is_hex_text(ccc_p64_text, "expected checksum") then
            set ccc_p64_hex_text to _ccc_trim_leading_zeros(ccc_p64_text, "expected checksum")
            set ccc_p64_hex to _ccc_hex_to_decimal(ccc_p64_hex_text, "expected checksum")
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

    // Returns an exact decimal rather than a binary number because a 64-bit
    // result cannot be represented without rounding in Redblue's number type.
    // This type difference from the 32-bit CRC/Adler helpers is intentional;
    // use fnv1a_64_hex for a fixed-width text representation.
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
        give back _ccc_register_state(ccc_i_algorithm, 0, 0)
    end

    to crc32_final(state)
        // Strict issued-state finalization: only records returned by
        // crc32_init/crc32_update are accepted. Raw checksum values and
        // nothing are rejected; use crc32_final_raw for legacy raw values.
        if not is_record(state) then
            _ccc_fail("state must be an issued streaming state record; use crc32_final_raw for raw checksum values")
        end
        set ccc_f_state to _ccc_validate_state(state)
        give back ccc_f_state.value
    end

    to crc32_final_raw(value)
        // Explicit raw finalization path for callers with a bare running
        // checksum. Nothing is treated as the empty-input initial value 0.
        if value is nothing then
            give back 0
        end
        if is_record(value) then
            _ccc_fail("crc32_final_raw accepts only raw checksum values")
        end
        give back _ccc_require_u32(value, "state checksum")
    end

    to crc32_update(first, second, third)
        if is_record(first) then
            set ccc_u_state to _ccc_validate_state(first)
            set ccc_u_state_algorithm to ccc_u_state.algorithm
            set ccc_u_algorithm to ccc_u_state_algorithm
            if third is not nothing then
                set ccc_u_algorithm to _ccc_algorithm(third)
            end
            set ccc_u_prior to ccc_u_state.value
            set ccc_u_length to ccc_u_state.length
            if ccc_u_algorithm is not ccc_u_state_algorithm then
                if ccc_u_length > 0 or ccc_u_prior is not 0 then
                    _ccc_fail("cannot change algorithm on a non-empty issued state")
                end
            end
            set ccc_u_incoming to _ccc_bytes(second, "data")
            set ccc_u_new_length to ccc_u_length + length(ccc_u_incoming)
            if ccc_u_new_length > _ccc_max_length then
                _ccc_fail("state length must be at most " + to_text(_ccc_max_length))
            end
            set ccc_u_new to _ccc_checksum_bytes(ccc_u_incoming, ccc_u_algorithm, ccc_u_prior)
            give back _ccc_register_state(ccc_u_algorithm, ccc_u_new, ccc_u_new_length)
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
                if _ccc_safe_length(option, "algorithm option") > _ccc_max_algorithm_chars then
                    _ccc_fail("algorithm name is too long")
                end
                set ccc_h_name to _ccc_safe_lowercase(_ccc_safe_trim(option, "algorithm option"), "algorithm option")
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
                if _ccc_safe_length(extra, "algorithm option") > _ccc_max_algorithm_chars then
                    _ccc_fail("algorithm name is too long")
                end
                set ccc_h_name to _ccc_safe_lowercase(_ccc_safe_trim(extra, "algorithm option"), "algorithm option")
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
            give back _ccc_safe_uppercase(ccc_h_hex, "hex checksum")
        end
        give back ccc_h_hex
    end

    // Plain fixed-width checksum equality. This is NOT constant-time and NOT
    // side-channel hardened: the interpreter loops and table lookups branch on
    // data-derived values, and table indices depend on input bytes. CRC-32,
    // CRC-32C, Adler-32, and FNV-1a are non-cryptographic checksums for
    // accidental corruption detection only; they must never be used for
    // authentication, MACs, secrets, or adversarial tamper resistance.
    to _ccc_equal_u32(left, right)
        set ccc_ce32_left to left
        set ccc_ce32_right to right
        set ccc_ce32_diff to 0
        set ccc_ce32_step to 0
        while ccc_ce32_step < 4
            set ccc_ce32_diff to ccc_ce32_diff + _ccc_xor8(ccc_ce32_left % 256, ccc_ce32_right % 256)
            set ccc_ce32_left to math.floor(ccc_ce32_left / 256)
            set ccc_ce32_right to math.floor(ccc_ce32_right / 256)
            set ccc_ce32_step to ccc_ce32_step + 1
        end
        give back ccc_ce32_diff is 0
    end

    to _ccc_equal_u64(left, right)
        set ccc_ce64_base to decimal.from_text("4294967296")
        set ccc_ce64_left_low to left % ccc_ce64_base
        set ccc_ce64_right_low to right % ccc_ce64_base
        set ccc_ce64_left_high to (left - ccc_ce64_left_low) / ccc_ce64_base
        set ccc_ce64_right_high to (right - ccc_ce64_right_low) / ccc_ce64_base
        set ccc_ce64_low_eq to _ccc_equal_u32(decimal.to_number(ccc_ce64_left_low), decimal.to_number(ccc_ce64_right_low))
        set ccc_ce64_high_eq to _ccc_equal_u32(decimal.to_number(ccc_ce64_left_high), decimal.to_number(ccc_ce64_right_high))
        if ccc_ce64_low_eq is yes and ccc_ce64_high_eq is yes then
            give back yes
        end
        give back no
    end

    to _ccc_verify_candidates32(actual, candidates)
        set ccc_vc32_matches to 0
        set ccc_vc32_index to 0
        while ccc_vc32_index < length(candidates)
            if _ccc_equal_u32(actual, candidates[ccc_vc32_index]) then
                set ccc_vc32_matches to ccc_vc32_matches + 1
            end
            set ccc_vc32_index to ccc_vc32_index + 1
        end
        if ccc_vc32_matches > 0 then
            give back yes
        end
        give back no
    end

    to _ccc_verify_candidates64(actual, candidates)
        set ccc_vc64_matches to 0
        set ccc_vc64_index to 0
        while ccc_vc64_index < length(candidates)
            if _ccc_equal_u64(actual, candidates[ccc_vc64_index]) then
                set ccc_vc64_matches to ccc_vc64_matches + 1
            end
            set ccc_vc64_index to ccc_vc64_index + 1
        end
        if ccc_vc64_matches > 0 then
            give back yes
        end
        give back no
    end

    to _ccc_verify_u32(data, expected, algorithm)
        set ccc_v_actual to _ccc_checksum(data, algorithm, 0)
        set ccc_v_wanted to _ccc_parse_expected(expected)
        if length(ccc_v_wanted) is 0 then
            give back no
        end
        give back _ccc_verify_candidates32(ccc_v_actual, ccc_v_wanted)
    end

    to _ccc_looks_like_checksum_text(value)
        if not is_text(value) then
            give back no
        end
        set ccc_lct_length to _ccc_safe_length(value, "expected checksum")
        if ccc_lct_length is 0 or ccc_lct_length > _ccc_max_expected_chars then
            give back no
        end
        set ccc_lct_candidates to _ccc_parse_expected(value)
        if length(ccc_lct_candidates) is 0 then
            give back no
        end
        give back yes
    end

    to _ccc_is_valid_byte_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) > _ccc_max_input then
            give back no
        end
        set ccc_ivbl_index to 0
        while ccc_ivbl_index < length(value)
            set ccc_ivbl_number to _ccc_try_u32(value[ccc_ivbl_index])
            if ccc_ivbl_number is nothing then
                give back no
            end
            if ccc_ivbl_number > 255 then
                give back no
            end
            set ccc_ivbl_index to ccc_ivbl_index + 1
        end
        give back yes
    end

    to crc32_verify(first, second, third)
        // Strict data-first verifier: the first argument is always checksum
        // data and the second is always the expected checksum. Argument
        // swapping based on value shape or content is intentionally not
        // performed, eliminating ambiguous reinterpretation of caller input.
        set ccc_v_data to first
        set ccc_v_expected to second
        set ccc_v_algorithm_value to third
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
            if _ccc_safe_length(algorithm, "algorithm") > _ccc_max_algorithm_chars then
                _ccc_fail("algorithm name is too long")
            end
            set ccc_vc_algorithm to _ccc_safe_lowercase(_ccc_safe_trim(algorithm, "algorithm"), "algorithm")
            if _ccc_safe_length(ccc_vc_algorithm, "algorithm") > _ccc_max_algorithm_chars then
                _ccc_fail("algorithm name is too long")
            end
        end
        set ccc_vc_alias_key to _ccc_alias_key(ccc_vc_algorithm, "algorithm")
        if ccc_vc_alias_key is "adler32" or ccc_vc_alias_key is "adler" then
            set ccc_vc_actual to adler32(data)
            set ccc_vc_wanted to _ccc_parse_expected(expected)
            if length(ccc_vc_wanted) is 0 then
                give back no
            end
            give back _ccc_verify_candidates32(ccc_vc_actual, ccc_vc_wanted)
        end
        if ccc_vc_alias_key is "fnv1a64" or ccc_vc_alias_key is "fnv1a" or ccc_vc_alias_key is "fnv" or ccc_vc_alias_key is "fnv64" then
            set ccc_vc_actual64 to fnv1a_64(data)
            set ccc_vc_wanted64 to _ccc_parse_expected64(expected)
            if length(ccc_vc_wanted64) is 0 then
                give back no
            end
            give back _ccc_verify_candidates64(ccc_vc_actual64, ccc_vc_wanted64)
        end
        set ccc_vc_crc to _ccc_algorithm(ccc_vc_algorithm)
        give back _ccc_verify_u32(data, expected, ccc_vc_crc)
    end
end
