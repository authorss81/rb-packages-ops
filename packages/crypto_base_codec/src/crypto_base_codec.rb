// crypto_base_codec - pure Redblue RFC 4648 base codecs.
//
// Public functions:
//   encode_b64url / decode_b64url   URL-safe base64, unpadded by default
//   encode_b64 / decode_b64         standard base64
//   encode_b32 / decode_b32         standard base32
//   encode_b32hex / decode_b32hex   base32hex
//   encode_hex / decode_hex         lowercase hexadecimal
//   is_valid_hex and matching validators for the base codecs
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders accept padded and unpadded input where the RFC allows it. Invalid
// input raises a catchable runtime error.
//
// Decoders return bytes by default for a deterministic result type. Pass
// "text" to require UTF-8 text, or "auto" for the legacy content-dependent
// behavior (text when valid UTF-8, otherwise bytes). Strict canonical mode is
// available through the optional trailing argument (yes, "strict", "canonical",
// or {strict: yes}) or by adding "canonical"/"strict" to a comma-separated
// mode such as "bytes,canonical" or "text,strict". Strict mode requires the
// canonical padded/unpadded form of the codec and canonical letter case.
// Validators are validation-only and do not allocate decoded output; they
// accept the same optional strict flag.
//
// The alphabets, padding rules, and canonical test vectors follow RFC 4648.
// The encoder and decoder shapes are modeled on Go encoding/base64 and
// encoding/base32 (BSD-3-Clause), Python base64 (PSF-2.0), and the Rust
// base64 crate (MIT/Apache-2.0). The implementation is original pure Redblue.
module crypto_base_codec
    set _cbc_hex_digits to "0123456789abcdef"
    set _cbc_b64url_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    set _cbc_b64_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    set _cbc_b32_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    set _cbc_b32hex_alphabet to "0123456789ABCDEFGHIJKLMNOPQRSTUV"
    set _cbc_pow2_table to [1, 2, 4, 8, 16, 32, 64, 128, 256]
    set _cbc_max_encode_bytes to 1000000
    set _cbc_max_encoded_b64 to 1333336
    set _cbc_max_encoded_b32 to 1600000
    set _cbc_max_encoded_hex to 2000000
    set _cbc_max_encoded to 2000000
    set _cbc_max_decoded to 1000000
    set _cbc_chunk_size to 500000
    set _cbc_preflight_chunk_size to 4096
    set _cbc_max_option_length to 64
    set _cbc_max_option_depth to 8
    to _cbc_fail(reason)
        // Keep the diagnostic in uncaught runtime logs through the assertion
        // path, then retain the language's own empty-list failure as a
        // fail-closed fallback if assertions are disabled by configuration.
        assert(no, "crypto_base_codec: " + reason)
        set cbc_fail_impossible to [][0]
        give back cbc_fail_impossible
    end
    to _cbc_utf8_bytes_within(value, limit)
        set cbc_uw_chars to length(value)
        set cbc_uw_offset to 0
        set cbc_uw_total to 0
        while cbc_uw_offset < cbc_uw_chars
            set cbc_uw_take to _cbc_preflight_chunk_size
            if cbc_uw_offset + cbc_uw_take > cbc_uw_chars then
                set cbc_uw_take to cbc_uw_chars - cbc_uw_offset
            end
            set cbc_uw_piece to text.slice(value, cbc_uw_offset, cbc_uw_take)
            set cbc_uw_ok to yes
            try
                set cbc_uw_codes to bytes.from_text(cbc_uw_piece)
            catch cbc_uw_problem
                set cbc_uw_ok to no
            end
            if cbc_uw_ok is no then
                give back no
            end
            set cbc_uw_total to cbc_uw_total + length(cbc_uw_codes)
            if cbc_uw_total > limit then
                give back no
            end
            set cbc_uw_offset to cbc_uw_offset + cbc_uw_take
        end
        give back yes
    end
    to _cbc_check_utf8_bytes(value, limit, label)
        if _cbc_utf8_bytes_within(value, limit) is no then
            _cbc_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
    end
    to _cbc_trim_ascii_spaces(value)
        set cbc_tas_start to 0
        set cbc_tas_end to length(value)
        while cbc_tas_start < cbc_tas_end
            if text.slice(value, cbc_tas_start, 1) is not " " then
                break
            end
            set cbc_tas_start to cbc_tas_start + 1
        end
        while cbc_tas_end > cbc_tas_start
            if text.slice(value, cbc_tas_end - 1, 1) is not " " then
                break
            end
            set cbc_tas_end to cbc_tas_end - 1
        end
        give back text.slice(value, cbc_tas_start, cbc_tas_end - cbc_tas_start)
    end
    to _cbc_pow2(exponent)
        give back _cbc_pow2_table[exponent]
    end
    to _cbc_is_byte(value)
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
    to _cbc_bytes(data, label)
        if is_text(data) then
            if length(data) > _cbc_max_encode_bytes then
                _cbc_fail(label + " must be at most " + to_text(_cbc_max_encode_bytes) + " bytes")
            end
            _cbc_check_utf8_bytes(data, _cbc_max_encode_bytes, label)
            set cbc_b_text to bytes.from_text(data)
            give back cbc_b_text
        end
        if not is_list(data) then
            _cbc_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _cbc_max_encode_bytes then
            _cbc_fail(label + " must be at most " + to_text(_cbc_max_encode_bytes) + " bytes")
        end
        set cbc_b_copy to []
        set cbc_b_index to 0
        while cbc_b_index < length(data)
            if not _cbc_is_byte(data[cbc_b_index]) then
                _cbc_fail("byte at index " + to_text(cbc_b_index) + " must be a whole number from 0 to 255")
            end
            append("cbc_b_copy", data[cbc_b_index])
            set cbc_b_index to cbc_b_index + 1
        end
        give back cbc_b_copy
    end
    to _cbc_text(value, label, max_encoded)
        if not is_text(value) then
            _cbc_fail(label + " must be text")
        end
        if length(value) > max_encoded then
            _cbc_fail(label + " must be at most " + to_text(max_encoded) + " characters")
        end
        _cbc_check_utf8_bytes(value, max_encoded, label)
        give back value
    end
    to _cbc_strict_flag(value)
        give back _cbc_strict_flag_depth(value, 0)
    end
    to _cbc_strict_flag_depth(value, depth)
        if value is nothing then
            give back no
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_record(value) then
            if depth >= _cbc_max_option_depth then
                _cbc_fail("strict option record nesting exceeds " + to_text(_cbc_max_option_depth) + " levels")
            end
            set cbc_sf_seen_strict to no
            set cbc_sf_strict to no
            set cbc_sf_seen_canonical to no
            set cbc_sf_canonical to no
            for each cbc_sf_key in keys(value)
                if not is_text(cbc_sf_key) then
                    _cbc_fail("strict option record keys must be text")
                end
                if cbc_sf_key is "strict" then
                    set cbc_sf_seen_strict to yes
                    set cbc_sf_strict to _cbc_strict_flag_depth(collections.field(value, cbc_sf_key), depth + 1)
                else if cbc_sf_key is "canonical" then
                    set cbc_sf_seen_canonical to yes
                    set cbc_sf_canonical to _cbc_strict_flag_depth(collections.field(value, cbc_sf_key), depth + 1)
                else
                    _cbc_fail("unknown strict option '" + to_text(cbc_sf_key) + "'")
                end
            end
            if cbc_sf_seen_strict is yes and cbc_sf_seen_canonical is yes then
                if cbc_sf_strict is not cbc_sf_canonical then
                    _cbc_fail("conflicting strict and canonical options")
                end
                give back cbc_sf_strict
            end
            if cbc_sf_seen_strict is yes then
                give back cbc_sf_strict
            end
            if cbc_sf_seen_canonical is yes then
                give back cbc_sf_canonical
            end
            give back no
        end
        if not is_text(value) then
            _cbc_fail("strict option must be yes, no, strict, or canonical")
        end
        if length(value) > _cbc_max_option_length then
            _cbc_fail("strict option must be yes, no, strict, or canonical")
        end
        set cbc_sf_text to text.lowercase(_cbc_trim_ascii_spaces(value))
        if cbc_sf_text is "yes" or cbc_sf_text is "true" or cbc_sf_text is "on" or cbc_sf_text is "strict" or cbc_sf_text is "canonical" then
            give back yes
        end
        if cbc_sf_text is "no" or cbc_sf_text is "false" or cbc_sf_text is "off" or cbc_sf_text is "lenient" or cbc_sf_text is "auto" or cbc_sf_text is "default" then
            give back no
        end
        _cbc_fail("unknown strict option '" + value + "'")
        give back no
    end
    to _cbc_mode(mode, options)
        set cbc_m_strict to _cbc_strict_flag(options)
        if mode is nothing then
            give back ["bytes", cbc_m_strict]
        end
        if not is_text(mode) then
            _cbc_fail("output mode must be text or bytes")
        end
        if length(mode) > _cbc_max_option_length then
            _cbc_fail("output mode must be text or bytes")
        end
        set cbc_m_text to text.lowercase(_cbc_trim_ascii_spaces(mode))
        if cbc_m_text is "" then
            _cbc_fail("output mode must be text or bytes")
        end
        set cbc_m_kind to ""
        set cbc_m_found_mode to no
        set cbc_m_seen_modifier to no
        set cbc_m_modifier to no
        for each cbc_m_token in text.split(cbc_m_text, ",")
            set cbc_m_part to _cbc_trim_ascii_spaces(cbc_m_token)
            if cbc_m_part is "" then
                _cbc_fail("output mode must be text or bytes")
            end
            if cbc_m_part is "strict" or cbc_m_part is "canonical" then
                if cbc_m_seen_modifier is yes then
                    _cbc_fail("conflicting strict options in output mode")
                end
                set cbc_m_seen_modifier to yes
                set cbc_m_modifier to yes
            else if cbc_m_part is "lenient" then
                if cbc_m_seen_modifier is yes then
                    _cbc_fail("conflicting strict options in output mode")
                end
                set cbc_m_seen_modifier to yes
                set cbc_m_modifier to no
            else if cbc_m_part is "bytes" or cbc_m_part is "byte" or cbc_m_part is "list" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "bytes"
                set cbc_m_found_mode to yes
            else if cbc_m_part is "text" or cbc_m_part is "string" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "text"
                set cbc_m_found_mode to yes
            else if cbc_m_part is "auto" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "auto"
                set cbc_m_found_mode to yes
            else
                _cbc_fail("output mode must be text or bytes")
            end
        end
        if cbc_m_found_mode is no then
            set cbc_m_kind to "bytes"
        end
        if cbc_m_seen_modifier is yes then
            if options is not nothing and cbc_m_modifier is not cbc_m_strict then
                _cbc_fail("conflicting strict and output mode options")
            end
            set cbc_m_strict to cbc_m_modifier
        end
        give back [cbc_m_kind, cbc_m_strict]
    end
    to _cbc_output(data, kind)
        if kind is "bytes" then
            give back data
        end
        if kind is "auto" then
            set cbc_o_text to ""
            set cbc_o_ok to yes
            try
                set cbc_o_text to bytes.text(data)
            catch cbc_o_problem
                set cbc_o_ok to no
            end
            if cbc_o_ok is yes then
                give back cbc_o_text
            end
            give back data
        end
        set cbc_o_text to ""
        set cbc_o_ok to yes
        try
            set cbc_o_text to bytes.text(data)
        catch cbc_o_problem
            set cbc_o_ok to no
        end
        if cbc_o_ok is no then
            _cbc_fail("decoded bytes are not valid UTF-8 text")
        end
        give back cbc_o_text
    end
    to _cbc_pad_flag(pad, default)
        if pad is nothing then
            give back default
        end
        if pad is yes or pad is no then
            give back pad
        end
        if not is_text(pad) then
            _cbc_fail("padding option must be yes, no, or a padding name")
        end
        if length(pad) > _cbc_max_option_length then
            _cbc_fail("padding option must be yes, no, or a padding name")
        end
        set cbc_pf_text to text.lowercase(_cbc_trim_ascii_spaces(pad))
        if cbc_pf_text is "yes" or cbc_pf_text is "true" or cbc_pf_text is "on" or cbc_pf_text is "pad" or cbc_pf_text is "padded" or cbc_pf_text is "standard" then
            give back yes
        end
        if cbc_pf_text is "no" or cbc_pf_text is "false" or cbc_pf_text is "off" or cbc_pf_text is "raw" or cbc_pf_text is "unpadded" or cbc_pf_text is "nopad" or cbc_pf_text is "none" or cbc_pf_text is "nopadding" or cbc_pf_text is "without" then
            give back no
        end
        _cbc_fail("unknown padding option '" + pad + "'")
    end
    to _cbc_hex_char(value)
        set cbc_hc_high to math.floor(value / 16)
        set cbc_hc_low to value % 16
        give back text.slice(_cbc_hex_digits, cbc_hc_high, 1) + text.slice(_cbc_hex_digits, cbc_hc_low, 1)
    end
    set _cbc_b64_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 62, -1, -1, -1, 63,
        52, 53, 54, 55, 56, 57, 58, 59, 60, 61, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
        41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b64url_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 62, -1, -1,
        52, 53, 54, 55, 56, 57, 58, 59, 60, 61, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, 63,
        -1, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
        41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b32_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b32hex_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
        25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
        25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_hex_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    to _cbc_encode_bits(data, alphabet, bits_per_symbol, symbols_per_group, pad)
        set cbc_eb_data to _cbc_bytes(data, "data")
        set cbc_eb_parts to []
        set cbc_eb_chunk to ""
        set cbc_eb_total to length(cbc_eb_data)
        set cbc_eb_index to 0
        if bits_per_symbol is 6 then
            while cbc_eb_index + 3 <= cbc_eb_total
                set cbc_eb_b0 to cbc_eb_data[cbc_eb_index]
                set cbc_eb_b1 to cbc_eb_data[cbc_eb_index + 1]
                set cbc_eb_b2 to cbc_eb_data[cbc_eb_index + 2]
                set cbc_eb_value to cbc_eb_b0 * 65536 + cbc_eb_b1 * 256 + cbc_eb_b2
                set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, math.floor(cbc_eb_value / 262144) % 64, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 4096) % 64, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 64) % 64, 1) + text.slice(alphabet, cbc_eb_value % 64, 1)
                if length(cbc_eb_chunk) >= 64 then
                    append("cbc_eb_parts", cbc_eb_chunk)
                    set cbc_eb_chunk to ""
                end
                set cbc_eb_index to cbc_eb_index + 3
            end
        else
            while cbc_eb_index + 5 <= cbc_eb_total
                set cbc_eb_value to cbc_eb_data[cbc_eb_index]
                set cbc_eb_value to cbc_eb_value * 256 + cbc_eb_data[cbc_eb_index + 1]
                set cbc_eb_value to cbc_eb_value * 256 + cbc_eb_data[cbc_eb_index + 2]
                set cbc_eb_value to cbc_eb_value * 256 + cbc_eb_data[cbc_eb_index + 3]
                set cbc_eb_value to cbc_eb_value * 256 + cbc_eb_data[cbc_eb_index + 4]
                set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, math.floor(cbc_eb_value / 34359738368) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 1073741824) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 33554432) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 1048576) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 32768) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 1024) % 32, 1) + text.slice(alphabet, math.floor(cbc_eb_value / 32) % 32, 1) + text.slice(alphabet, cbc_eb_value % 32, 1)
                if length(cbc_eb_chunk) >= 64 then
                    append("cbc_eb_parts", cbc_eb_chunk)
                    set cbc_eb_chunk to ""
                end
                set cbc_eb_index to cbc_eb_index + 5
            end
        end
        set cbc_eb_symbols to 0
        set cbc_eb_buffer to 0
        set cbc_eb_bits to 0
        while cbc_eb_index < cbc_eb_total
            set cbc_eb_buffer to cbc_eb_buffer * 256 + cbc_eb_data[cbc_eb_index]
            set cbc_eb_bits to cbc_eb_bits + 8
            while cbc_eb_bits >= bits_per_symbol
                set cbc_eb_bits to cbc_eb_bits - bits_per_symbol
                set cbc_eb_divisor to _cbc_pow2(cbc_eb_bits)
                set cbc_eb_symbol to math.floor(cbc_eb_buffer / cbc_eb_divisor) % length(alphabet)
                set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, cbc_eb_symbol, 1)
                set cbc_eb_symbols to cbc_eb_symbols + 1
                if length(cbc_eb_chunk) >= 64 then
                    append("cbc_eb_parts", cbc_eb_chunk)
                    set cbc_eb_chunk to ""
                end
                if cbc_eb_bits is 0 then
                    set cbc_eb_buffer to 0
                else
                    set cbc_eb_buffer to cbc_eb_buffer % cbc_eb_divisor
                end
            end
            set cbc_eb_index to cbc_eb_index + 1
        end
        if cbc_eb_bits > 0 then
            set cbc_eb_symbol to cbc_eb_buffer * _cbc_pow2(bits_per_symbol - cbc_eb_bits) % length(alphabet)
            set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, cbc_eb_symbol, 1)
            set cbc_eb_symbols to cbc_eb_symbols + 1
        end
        if pad is yes then
            while cbc_eb_symbols % symbols_per_group is not 0
                set cbc_eb_chunk to cbc_eb_chunk + "="
                set cbc_eb_symbols to cbc_eb_symbols + 1
            end
        end
        if cbc_eb_chunk is not "" then
            append("cbc_eb_parts", cbc_eb_chunk)
        end
        give back text.join(cbc_eb_parts, "")
    end
    to _cbc_decode_bits(value, table, bits_per_symbol, symbols_per_group, mode, options, label, default_pad, case_mode, max_encoded)
        set cbc_db_mode to _cbc_mode(mode, options)
        set cbc_db_strict to cbc_db_mode[1]
        set cbc_db_text to _cbc_text(value, label, max_encoded)
        set cbc_db_codes to bytes.from_text(cbc_db_text)
        set cbc_db_total to length(cbc_db_codes)
        if cbc_db_total > max_encoded then
            _cbc_fail(label + " must be at most " + to_text(max_encoded) + " characters")
        end
        set cbc_db_equals to -1
        set cbc_db_index to 0
        while cbc_db_index < cbc_db_total
            set cbc_db_chunk_end to cbc_db_index + _cbc_chunk_size
            if cbc_db_chunk_end > cbc_db_total then
                set cbc_db_chunk_end to cbc_db_total
            end
            while cbc_db_index < cbc_db_chunk_end
                if cbc_db_codes[cbc_db_index] is 61 then
                    set cbc_db_equals to cbc_db_index
                    break
                end
                set cbc_db_index to cbc_db_index + 1
            end
            if cbc_db_equals >= 0 then
                break
            end
        end
        set cbc_db_length to cbc_db_total
        set cbc_db_pad to 0
        if cbc_db_equals >= 0 then
            set cbc_db_length to cbc_db_equals
            set cbc_db_pad to cbc_db_total - cbc_db_equals
            set cbc_db_index to cbc_db_equals
            while cbc_db_index < cbc_db_total
                set cbc_db_chunk_end to cbc_db_index + _cbc_chunk_size
                if cbc_db_chunk_end > cbc_db_total then
                    set cbc_db_chunk_end to cbc_db_total
                end
                while cbc_db_index < cbc_db_chunk_end
                    if cbc_db_codes[cbc_db_index] is not 61 then
                        _cbc_fail(label + " padding must be at the end")
                    end
                    set cbc_db_index to cbc_db_index + 1
                end
            end
        end
        set cbc_db_remainder to cbc_db_length % symbols_per_group
        set cbc_db_required to 0
        if cbc_db_remainder is not 0 then
            set cbc_db_required to symbols_per_group - cbc_db_remainder
        end
        if cbc_db_pad is not 0 and cbc_db_pad is not cbc_db_required then
            _cbc_fail(label + " has incorrect padding")
        end
        if cbc_db_pad is not 0 then
            if cbc_db_pad >= symbols_per_group then
                _cbc_fail(label + " has incorrect padding")
            end
            if (cbc_db_length + cbc_db_pad) % symbols_per_group is not 0 then
                _cbc_fail(label + " has incorrect padding")
            end
        end
        if cbc_db_strict is yes then
            if default_pad is yes then
                if cbc_db_pad is not cbc_db_required then
                    _cbc_fail(label + " is not canonical padded input")
                end
            else
                if cbc_db_pad is not 0 then
                    _cbc_fail(label + " is not canonical unpadded input")
                end
            end
        end
        set cbc_db_leftover to cbc_db_length * bits_per_symbol % 8
        if cbc_db_leftover >= bits_per_symbol then
            _cbc_fail(label + " has an invalid length")
        end
        set cbc_db_output_length to math.floor(cbc_db_length * bits_per_symbol / 8)
        if cbc_db_output_length > _cbc_max_decoded then
            _cbc_fail(label + " decodes to more than " + to_text(_cbc_max_decoded) + " bytes")
        end
        set cbc_db_output to []
        set cbc_db_index to 0
        if bits_per_symbol is 6 then
            while cbc_db_index + 4 <= cbc_db_length
                set cbc_db_c0 to cbc_db_codes[cbc_db_index]
                set cbc_db_c1 to cbc_db_codes[cbc_db_index + 1]
                set cbc_db_c2 to cbc_db_codes[cbc_db_index + 2]
                set cbc_db_c3 to cbc_db_codes[cbc_db_index + 3]
                set cbc_db_d0 to table[cbc_db_c0]
                if cbc_db_d0 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index))
                end
                set cbc_db_d1 to table[cbc_db_c1]
                if cbc_db_d1 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 1))
                end
                set cbc_db_d2 to table[cbc_db_c2]
                if cbc_db_d2 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 2))
                end
                set cbc_db_d3 to table[cbc_db_c3]
                if cbc_db_d3 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 3))
                end
                set cbc_db_value to cbc_db_d0
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d1
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d2
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d3
                append("cbc_db_output", math.floor(cbc_db_value / 65536))
                append("cbc_db_output", math.floor(cbc_db_value / 256) % 256)
                append("cbc_db_output", cbc_db_value % 256)
                set cbc_db_index to cbc_db_index + 4
            end
        else
            while cbc_db_index + 8 <= cbc_db_length
                set cbc_db_c0 to cbc_db_codes[cbc_db_index]
                set cbc_db_c1 to cbc_db_codes[cbc_db_index + 1]
                set cbc_db_c2 to cbc_db_codes[cbc_db_index + 2]
                set cbc_db_c3 to cbc_db_codes[cbc_db_index + 3]
                set cbc_db_c4 to cbc_db_codes[cbc_db_index + 4]
                set cbc_db_c5 to cbc_db_codes[cbc_db_index + 5]
                set cbc_db_c6 to cbc_db_codes[cbc_db_index + 6]
                set cbc_db_c7 to cbc_db_codes[cbc_db_index + 7]
                if cbc_db_strict is yes then
                    if (cbc_db_c0 >= 97 and cbc_db_c0 <= 122) or (cbc_db_c1 >= 97 and cbc_db_c1 <= 122) or (cbc_db_c2 >= 97 and cbc_db_c2 <= 122) or (cbc_db_c3 >= 97 and cbc_db_c3 <= 122) or (cbc_db_c4 >= 97 and cbc_db_c4 <= 122) or (cbc_db_c5 >= 97 and cbc_db_c5 <= 122) or (cbc_db_c6 >= 97 and cbc_db_c6 <= 122) or (cbc_db_c7 >= 97 and cbc_db_c7 <= 122) then
                        _cbc_fail(label + " must use canonical uppercase letters")
                    end
                end
                set cbc_db_d0 to table[cbc_db_c0]
                if cbc_db_d0 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index))
                end
                set cbc_db_d1 to table[cbc_db_c1]
                if cbc_db_d1 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 1))
                end
                set cbc_db_d2 to table[cbc_db_c2]
                if cbc_db_d2 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 2))
                end
                set cbc_db_d3 to table[cbc_db_c3]
                if cbc_db_d3 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 3))
                end
                set cbc_db_d4 to table[cbc_db_c4]
                if cbc_db_d4 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 4))
                end
                set cbc_db_d5 to table[cbc_db_c5]
                if cbc_db_d5 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 5))
                end
                set cbc_db_d6 to table[cbc_db_c6]
                if cbc_db_d6 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 6))
                end
                set cbc_db_d7 to table[cbc_db_c7]
                if cbc_db_d7 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index + 7))
                end
                set cbc_db_value to cbc_db_d0
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d1
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d2
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d3
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d4
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d5
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d6
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d7
                append("cbc_db_output", math.floor(cbc_db_value / 4294967296) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 16777216) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 65536) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 256) % 256)
                append("cbc_db_output", cbc_db_value % 256)
                set cbc_db_index to cbc_db_index + 8
            end
        end
        set cbc_db_buffer to 0
        set cbc_db_bits to 0
        while cbc_db_index < cbc_db_length
            set cbc_db_code to cbc_db_codes[cbc_db_index]
            if cbc_db_strict is yes then
                if case_mode is 1 and cbc_db_code >= 97 and cbc_db_code <= 122 then
                    _cbc_fail(label + " must use canonical uppercase letters")
                end
                if case_mode is 2 and cbc_db_code >= 65 and cbc_db_code <= 70 then
                    _cbc_fail(label + " must use canonical lowercase letters")
                end
            end
            set cbc_db_digit to table[cbc_db_code]
            if cbc_db_digit < 0 then
                _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index))
            end
            set cbc_db_buffer to cbc_db_buffer * _cbc_pow2(bits_per_symbol) + cbc_db_digit
            set cbc_db_bits to cbc_db_bits + bits_per_symbol
            if cbc_db_bits >= 8 then
                set cbc_db_bits to cbc_db_bits - 8
                set cbc_db_divisor to _cbc_pow2(cbc_db_bits)
                set cbc_db_byte to math.floor(cbc_db_buffer / cbc_db_divisor) % 256
                append("cbc_db_output", cbc_db_byte)
                if cbc_db_bits is 0 then
                    set cbc_db_buffer to 0
                else
                    set cbc_db_buffer to cbc_db_buffer % cbc_db_divisor
                end
            end
            set cbc_db_index to cbc_db_index + 1
        end
        if cbc_db_bits > 0 and cbc_db_buffer is not 0 then
            _cbc_fail(label + " has non-zero trailing bits")
        end
        give back _cbc_output(cbc_db_output, cbc_db_mode[0])
    end
    to encode_hex(data, style)
        set cbc_eh_data to _cbc_bytes(data, "data")
        set cbc_eh_upper to no
        if style is not nothing then
            if style is yes then
                set cbc_eh_upper to yes
            else if style is no then
                set cbc_eh_upper to no
            else if is_text(style) then
                if length(style) > _cbc_max_option_length then
                    _cbc_fail("hex style must be lower or upper")
                end
                set cbc_eh_style to text.lowercase(_cbc_trim_ascii_spaces(style))
                if cbc_eh_style is "upper" or cbc_eh_style is "uppercase" or cbc_eh_style is "yes" or cbc_eh_style is "true" or cbc_eh_style is "on" then
                    set cbc_eh_upper to yes
                else if cbc_eh_style is not "lower" and cbc_eh_style is not "lowercase" and cbc_eh_style is not "no" and cbc_eh_style is not "false" and cbc_eh_style is not "off" then
                    _cbc_fail("hex style must be lower or upper")
                end
            else
                _cbc_fail("hex style must be lower or upper")
            end
        end
        set cbc_eh_parts to []
        set cbc_eh_chunk to ""
        for each cbc_eh_byte in cbc_eh_data
            set cbc_eh_pair to _cbc_hex_char(cbc_eh_byte)
            if cbc_eh_upper is yes then
                set cbc_eh_pair to uppercase(cbc_eh_pair)
            end
            set cbc_eh_chunk to cbc_eh_chunk + cbc_eh_pair
            if length(cbc_eh_chunk) >= 64 then
                append("cbc_eh_parts", cbc_eh_chunk)
                set cbc_eh_chunk to ""
            end
        end
        if cbc_eh_chunk is not "" then
            append("cbc_eh_parts", cbc_eh_chunk)
        end
        give back text.join(cbc_eh_parts, "")
    end
    to decode_hex(value, mode, options)
        set cbc_dh_mode to _cbc_mode(mode, options)
        set cbc_dh_strict to cbc_dh_mode[1]
        set cbc_dh_text to _cbc_text(value, "hex text", _cbc_max_encoded_hex)
        if length(cbc_dh_text) % 2 is not 0 then
            _cbc_fail("hex text must have an even number of digits")
        end
        set cbc_dh_codes to bytes.from_text(cbc_dh_text)
        set cbc_dh_total to length(cbc_dh_codes)
        if cbc_dh_total > _cbc_max_encoded_hex then
            _cbc_fail("hex text must be at most " + to_text(_cbc_max_encoded_hex) + " characters")
        end
        if cbc_dh_total % 2 is not 0 then
            _cbc_fail("hex text has an invalid character")
        end
        if math.floor(cbc_dh_total / 2) > _cbc_max_decoded then
            _cbc_fail("hex text decodes to more than " + to_text(_cbc_max_decoded) + " bytes")
        end
        set cbc_dh_output to []
        set cbc_dh_index to 0
        while cbc_dh_index < cbc_dh_total
            set cbc_dh_raw_high to cbc_dh_codes[cbc_dh_index]
            set cbc_dh_raw_low to cbc_dh_codes[cbc_dh_index + 1]
            if cbc_dh_strict is yes then
                if (cbc_dh_raw_high >= 65 and cbc_dh_raw_high <= 70) or (cbc_dh_raw_low >= 65 and cbc_dh_raw_low <= 70) then
                    _cbc_fail("hex text must use canonical lowercase letters")
                end
            end
            set cbc_dh_high to _cbc_hex_table[cbc_dh_raw_high]
            set cbc_dh_low to _cbc_hex_table[cbc_dh_raw_low]
            if cbc_dh_high < 0 or cbc_dh_low < 0 then
                _cbc_fail("hex text has an invalid digit at position " + to_text(cbc_dh_index))
            end
            append("cbc_dh_output", cbc_dh_high * 16 + cbc_dh_low)
            set cbc_dh_index to cbc_dh_index + 2
        end
        give back _cbc_output(cbc_dh_output, cbc_dh_mode[0])
    end
    to decode_hex_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to _cbc_hex_pair_ok(high, low, strict)
        if strict is yes then
            if (high >= 65 and high <= 70) or (low >= 65 and low <= 70) then
                give back no
            end
        end
        if _cbc_hex_table[high] < 0 or _cbc_hex_table[low] < 0 then
            give back no
        end
        give back yes
    end
    to is_valid_hex(value, strict)
        set cbc_ivh_strict to _cbc_strict_flag(strict)
        if not is_text(value) then
            give back no
        end
        if length(value) > _cbc_max_encoded_hex then
            give back no
        end
        if _cbc_utf8_bytes_within(value, _cbc_max_encoded_hex) is no then
            give back no
        end
        if length(value) % 2 is not 0 then
            give back no
        end
        if math.floor(length(value) / 2) > _cbc_max_decoded then
            give back no
        end
        set cbc_ivh_chars to length(value)
        set cbc_ivh_offset to 0
        set cbc_ivh_total to 0
        set cbc_ivh_carry to -1
        while cbc_ivh_offset < cbc_ivh_chars
            set cbc_ivh_take to _cbc_chunk_size
            if cbc_ivh_offset + cbc_ivh_take > cbc_ivh_chars then
                set cbc_ivh_take to cbc_ivh_chars - cbc_ivh_offset
            end
            set cbc_ivh_codes to bytes.from_text(text.slice(value, cbc_ivh_offset, cbc_ivh_take))
            set cbc_ivh_offset to cbc_ivh_offset + cbc_ivh_take
            set cbc_ivh_total to cbc_ivh_total + length(cbc_ivh_codes)
            if cbc_ivh_total > _cbc_max_encoded_hex then
                give back no
            end
            set cbc_ivh_index to 0
            if cbc_ivh_carry >= 0 then
                if length(cbc_ivh_codes) is 0 then
                    give back no
                end
                if _cbc_hex_pair_ok(cbc_ivh_carry, cbc_ivh_codes[0], cbc_ivh_strict) is no then
                    give back no
                end
                set cbc_ivh_carry to -1
                set cbc_ivh_index to 1
            end
            while cbc_ivh_index + 1 < length(cbc_ivh_codes)
                if _cbc_hex_pair_ok(cbc_ivh_codes[cbc_ivh_index], cbc_ivh_codes[cbc_ivh_index + 1], cbc_ivh_strict) is no then
                    give back no
                end
                set cbc_ivh_index to cbc_ivh_index + 2
            end
            if cbc_ivh_index < length(cbc_ivh_codes) then
                set cbc_ivh_carry to cbc_ivh_codes[cbc_ivh_index]
            end
        end
        if cbc_ivh_carry >= 0 then
            give back no
        end
        if cbc_ivh_total % 2 is not 0 then
            give back no
        end
        if math.floor(cbc_ivh_total / 2) > _cbc_max_decoded then
            give back no
        end
        give back yes
    end
    to encode_b64url(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, _cbc_pad_flag(pad, no))
    end
    to decode_b64url(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, mode, options, "base64url text", no, 0, _cbc_max_encoded_b64)
    end
    to encode_b64url_padded(data)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, yes)
    end
    to decode_b64url_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, "bytes", strict, "base64url text", no, 0, _cbc_max_encoded_b64)
    end
    to encode_b64(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, _cbc_pad_flag(pad, yes))
    end
    to encode_b64_padded(data)
        give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, yes)
    end
    to decode_b64(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, mode, options, "base64 text", yes, 0, _cbc_max_encoded_b64)
    end
    to decode_b64_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, "bytes", strict, "base64 text", yes, 0, _cbc_max_encoded_b64)
    end
    to encode_b32(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, _cbc_pad_flag(pad, yes))
    end
    to encode_b32_padded(data)
        give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, yes)
    end
    to decode_b32(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, mode, options, "base32 text", yes, 1, _cbc_max_encoded_b32)
    end
    to decode_b32_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, "bytes", strict, "base32 text", yes, 1, _cbc_max_encoded_b32)
    end
    to encode_b32hex(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, _cbc_pad_flag(pad, yes))
    end
    to encode_b32hex_padded(data)
        give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, yes)
    end
    to decode_b32hex(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, mode, options, "base32hex text", yes, 1, _cbc_max_encoded_b32)
    end
    to decode_b32hex_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, "bytes", strict, "base32hex text", yes, 1, _cbc_max_encoded_b32)
    end
    to _cbc_validate_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, strict, max_encoded)
        if not is_text(value) then
            give back no
        end
        if length(value) > max_encoded then
            give back no
        end
        if _cbc_utf8_bytes_within(value, max_encoded) is no then
            give back no
        end
        set cbc_vb_chars to length(value)
        if math.floor(cbc_vb_chars * bits_per_symbol / 8) > _cbc_max_decoded then
            set cbc_vb_symbols to cbc_vb_chars
            set cbc_vb_pad_char to text.index_of(value, "=")
            if cbc_vb_pad_char is not nothing then
                set cbc_vb_symbols to cbc_vb_pad_char
            end
            if math.floor(cbc_vb_symbols * bits_per_symbol / 8) > _cbc_max_decoded then
                give back no
            end
            if cbc_vb_symbols * bits_per_symbol % 8 >= bits_per_symbol then
                give back no
            end
        end
        set cbc_vb_offset to 0
        set cbc_vb_total to 0
        set cbc_vb_length to 0
        set cbc_vb_pad to 0
        set cbc_vb_seen_pad to no
        set cbc_vb_last_digit to 0
        while cbc_vb_offset < cbc_vb_chars
            set cbc_vb_take to _cbc_chunk_size
            if cbc_vb_offset + cbc_vb_take > cbc_vb_chars then
                set cbc_vb_take to cbc_vb_chars - cbc_vb_offset
            end
            set cbc_vb_codes to bytes.from_text(text.slice(value, cbc_vb_offset, cbc_vb_take))
            set cbc_vb_offset to cbc_vb_offset + cbc_vb_take
            set cbc_vb_total to cbc_vb_total + length(cbc_vb_codes)
            if cbc_vb_total > max_encoded then
                give back no
            end
            set cbc_vb_index to 0
            while cbc_vb_index < length(cbc_vb_codes)
                set cbc_vb_code to cbc_vb_codes[cbc_vb_index]
                if cbc_vb_code is 61 then
                    set cbc_vb_seen_pad to yes
                    set cbc_vb_pad to cbc_vb_pad + 1
                else
                    if cbc_vb_seen_pad is yes then
                        give back no
                    end
                    if strict is yes then
                        if case_mode is 1 and cbc_vb_code >= 97 and cbc_vb_code <= 122 then
                            give back no
                        end
                        if case_mode is 2 and cbc_vb_code >= 65 and cbc_vb_code <= 70 then
                            give back no
                        end
                    end
                    set cbc_vb_digit to table[cbc_vb_code]
                    if cbc_vb_digit < 0 then
                        give back no
                    end
                    set cbc_vb_length to cbc_vb_length + 1
                    set cbc_vb_last_digit to cbc_vb_digit
                end
                set cbc_vb_index to cbc_vb_index + 1
            end
        end
        set cbc_vb_remainder to cbc_vb_length % symbols_per_group
        set cbc_vb_required to 0
        if cbc_vb_remainder is not 0 then
            set cbc_vb_required to symbols_per_group - cbc_vb_remainder
        end
        if cbc_vb_pad is not 0 and cbc_vb_pad is not cbc_vb_required then
            give back no
        end
        if cbc_vb_pad is not 0 then
            if cbc_vb_pad >= symbols_per_group then
                give back no
            end
            if (cbc_vb_length + cbc_vb_pad) % symbols_per_group is not 0 then
                give back no
            end
        end
        if strict is yes then
            if default_pad is yes then
                if cbc_vb_pad is not cbc_vb_required then
                    give back no
                end
            else
                if cbc_vb_pad is not 0 then
                    give back no
                end
            end
        end
        set cbc_vb_leftover to cbc_vb_length * bits_per_symbol % 8
        if cbc_vb_leftover >= bits_per_symbol then
            give back no
        end
        if math.floor(cbc_vb_length * bits_per_symbol / 8) > _cbc_max_decoded then
            give back no
        end
        if cbc_vb_leftover > 0 then
            if cbc_vb_last_digit % _cbc_pow2(cbc_vb_leftover) is not 0 then
                give back no
            end
        end
        give back yes
    end
    to _cbc_valid_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, strict, max_encoded)
        give back _cbc_validate_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, _cbc_strict_flag(strict), max_encoded)
    end
    to is_valid_b64url(value, strict)
        give back _cbc_valid_bits(value, _cbc_b64url_table, 6, 4, no, 0, strict, _cbc_max_encoded_b64)
    end
    to is_valid_b64(value, strict)
        give back _cbc_valid_bits(value, _cbc_b64_table, 6, 4, yes, 0, strict, _cbc_max_encoded_b64)
    end
    to is_valid_b32(value, strict)
        give back _cbc_valid_bits(value, _cbc_b32_table, 5, 8, yes, 1, strict, _cbc_max_encoded_b32)
    end
    to is_valid_b32hex(value, strict)
        give back _cbc_valid_bits(value, _cbc_b32hex_table, 5, 8, yes, 1, strict, _cbc_max_encoded_b32)
    end
    to is_valid_base64url(value, strict)
        give back is_valid_b64url(value, strict)
    end
    to is_valid_base64(value, strict)
        give back is_valid_b64(value, strict)
    end
    to is_valid_base32(value, strict)
        give back is_valid_b32(value, strict)
    end
    to is_valid_base32hex(value, strict)
        give back is_valid_b32hex(value, strict)
    end
    to encode_base64url(data, pad)
        give back encode_b64url(data, pad)
    end
    to encode_base64url_padded(data)
        give back encode_b64url_padded(data)
    end
    to decode_base64url(value, mode, options)
        give back decode_b64url(value, mode, options)
    end
    to decode_base64url_bytes(value, strict)
        give back decode_b64url_bytes(value, strict)
    end
    to encode_base64(data, pad)
        give back encode_b64(data, pad)
    end
    to encode_base64_padded(data)
        give back encode_b64_padded(data)
    end
    to decode_base64(value, mode, options)
        give back decode_b64(value, mode, options)
    end
    to decode_base64_bytes(value, strict)
        give back decode_b64_bytes(value, strict)
    end
    to encode_base32(data, pad)
        give back encode_b32(data, pad)
    end
    to encode_base32_padded(data)
        give back encode_b32_padded(data)
    end
    to decode_base32(value, mode, options)
        give back decode_b32(value, mode, options)
    end
    to decode_base32_bytes(value, strict)
        give back decode_b32_bytes(value, strict)
    end
    to encode_base32hex(data, pad)
        give back encode_b32hex(data, pad)
    end
    to encode_base32hex_padded(data)
        give back encode_b32hex_padded(data)
    end
    to decode_base32hex(value, mode, options)
        give back decode_b32hex(value, mode, options)
    end
    to decode_base32hex_bytes(value, strict)
        give back decode_b32hex_bytes(value, strict)
    end
    to encode_b16(data, style)
        give back encode_hex(data, style)
    end
    to decode_b16(value, mode, options)
        give back decode_hex(value, mode, options)
    end
    to decode_b16_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to is_valid_b16(value, strict)
        give back is_valid_hex(value, strict)
    end
    to encode_base16(data, style)
        give back encode_hex(data, style)
    end
    to decode_base16(value, mode, options)
        give back decode_hex(value, mode, options)
    end
    to decode_base16_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to is_valid_base16(value, strict)
        give back is_valid_hex(value, strict)
    end
    export encode_hex, decode_hex, decode_hex_bytes, is_valid_hex
    export encode_b64url, decode_b64url, encode_b64url_padded, decode_b64url_bytes
    export encode_b64, encode_b64_padded, decode_b64, decode_b64_bytes
    export encode_b32, encode_b32_padded, decode_b32, decode_b32_bytes
    export encode_b32hex, encode_b32hex_padded, decode_b32hex, decode_b32hex_bytes
    export is_valid_b64url, is_valid_b64, is_valid_b32, is_valid_b32hex
    export is_valid_base64url, is_valid_base64, is_valid_base32, is_valid_base32hex
    export encode_base64url, encode_base64url_padded, decode_base64url, decode_base64url_bytes
    export encode_base64, encode_base64_padded, decode_base64, decode_base64_bytes
    export encode_base32, encode_base32_padded, decode_base32, decode_base32_bytes
    export encode_base32hex, encode_base32hex_padded, decode_base32hex, decode_base32hex_bytes
    export encode_b16, decode_b16, decode_b16_bytes, is_valid_b16
    export encode_base16, decode_base16, decode_base16_bytes, is_valid_base16
end
