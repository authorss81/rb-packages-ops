// data_uuid_parse - pure Redblue UUID parsing and formatting.
//
// A UUID is represented as a list of sixteen byte values from 0 to 255.
// uuid_parse accepts canonical 8-4-4-4-12 text, compact 32-digit hex, a
// braced form, and the RFC 8141 urn:uuid form. uuid_format accepts either
// text or a byte list and always returns lowercase canonical text, while
// uuid_hex and the format helper functions expose compact, uppercase, braced,
// and URN renderings. uuid_version reads the 4-bit version field,
// uuid_variant classifies byte 8, uuid_is_nil / uuid_is_max distinguish the
// RFC 9562 special UUIDs, uuid_is_valid reports whether a value is any accepted
// text form or a valid sixteen-byte list, and uuid_equal compares two values
// after normalization. Only ASCII text is accepted, so Unicode lookalike
// digits, whitespace, and letters can never be mistaken for UUID syntax.
//
// The layout follows RFC 9562 (which obsoletes RFC 4122) and the parsing
// behaviour is informed by Python's uuid module, Go's google/uuid package,
// and the Rust uuid crate.

module data_uuid_parse
    constant DUP_HEX to "0123456789abcdef"
    constant DUP_MAX_TEXT to 64

    to _dup_hex_value(character)
        give back text.index_of(DUP_HEX, character)
    end

    to _dup_is_ascii(value)
        set dup_ascii_ok to no
        try
            set dup_ascii_bytes to bytes.from_text(value)
            set dup_ascii_ok to length(dup_ascii_bytes) is length(value)
        catch dup_ascii_problem
            set dup_ascii_ok to no
        end
        give back dup_ascii_ok
    end

    to _dup_try_number(value)
        if type_of(value) is "decimal" then
            set dup_tn_ok to yes
            set dup_tn_number to 0
            set dup_tn_text to ""
            try
                set dup_tn_text to decimal.to_text(value)
            catch dup_tn_text_problem
                set dup_tn_ok to no
            end
            if dup_tn_ok is yes then
                if text.index_of(dup_tn_text, ".") is not nothing then
                    set dup_tn_ok to no
                end
            end
            if dup_tn_ok is yes then
                try
                    set dup_tn_number to decimal.to_number(value)
                catch dup_tn_problem
                    set dup_tn_ok to no
                end
            end
            if dup_tn_ok is no then
                give back nothing
            end
            set value to dup_tn_number
        end
        if not is_number(value) then
            give back nothing
        end
        set dup_tn_result to nothing
        try
            if value is value then
                if value - value is 0 then
                    if value is math.floor(value) then
                        if value is 0 then
                            set dup_tn_result to 0
                        else
                            set dup_tn_result to math.floor(value)
                        end
                    end
                end
            end
        catch dup_tn_math_problem
            set dup_tn_result to nothing
        end
        give back dup_tn_result
    end

    to _dup_hex_text(value)
        if not is_text(value) then
            give back nothing
        end
        set dup_body to text.trim(value)
        if length(dup_body) is 0 then
            give back nothing
        end
        if length(dup_body) > DUP_MAX_TEXT then
            give back nothing
        end
        if not _dup_is_ascii(dup_body) then
            give back nothing
        end
        set dup_lower to lowercase(dup_body)
        if length(dup_lower) >= 9 then
            if text.slice(dup_lower, 0, 9) is "urn:uuid:" then
                set dup_lower to text.slice(dup_lower, 9, length(dup_lower) - 9)
            end
        end
        set dup_length to length(dup_lower)
        if dup_length >= 2 then
            if text.slice(dup_lower, 0, 1) is "{" and text.slice(dup_lower, dup_length - 1, 1) is "}" then
                set dup_lower to text.slice(dup_lower, 1, dup_length - 2)
                set dup_length to length(dup_lower)
            end
        end
        if dup_length is 32 then
            set dup_hex to ""
            set dup_index to 0
            while dup_index < 32
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
                set dup_index to dup_index + 1
            end
            give back dup_hex
        end
        if dup_length is not 36 then
            give back nothing
        end
        set dup_hex to ""
        set dup_index to 0
        while dup_index < 36
            if dup_index is 8 or dup_index is 13 or dup_index is 18 or dup_index is 23 then
                if text.slice(dup_lower, dup_index, 1) is not "-" then
                    give back nothing
                end
            else
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
            end
            set dup_index to dup_index + 1
        end
        give back dup_hex
    end

    to _dup_bytes_from_hex(hex_text)
        set dup_bytes to []
        set dup_index to 0
        while dup_index < 32
            set dup_high to _dup_hex_value(text.slice(hex_text, dup_index, 1))
            set dup_low to _dup_hex_value(text.slice(hex_text, dup_index + 1, 1))
            if dup_high is nothing or dup_low is nothing then
                give back nothing
            end
            set dup_bytes to push(dup_bytes, dup_high * 16 + dup_low)
            set dup_index to dup_index + 2
        end
        give back dup_bytes
    end

    to _dup_parse_text(value)
        set dup_parse_hex to _dup_hex_text(value)
        if dup_parse_hex is nothing then
            give back nothing
        end
        give back _dup_bytes_from_hex(dup_parse_hex)
    end

    to _dup_normalize_bytes(value)
        if is_text(value) then
            give back _dup_parse_text(value)
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 16 then
            give back nothing
        end
        set dup_normalized to []
        for each dup_item in value
            set dup_byte to _dup_try_number(dup_item)
            if dup_byte is nothing then
                give back nothing
            end
            if dup_byte < 0 or dup_byte > 255 then
                give back nothing
            end
            set dup_normalized to push(dup_normalized, dup_byte)
        end
        give back dup_normalized
    end

    to _dup_byte_to_hex(value)
        set dup_high to math.floor(value / 16)
        set dup_low to value % 16
        give back text.slice(DUP_HEX, dup_high, 1) + text.slice(DUP_HEX, dup_low, 1)
    end

    to _dup_hex_from_bytes(bytes)
        set dup_hfb_parts to []
        for each dup_hfb_byte in bytes
            set dup_hfb_parts to push(dup_hfb_parts, _dup_byte_to_hex(dup_hfb_byte))
        end
        give back text.join(dup_hfb_parts, "")
    end

    to _dup_canonical_from_bytes(bytes)
        set dup_cfb_hex to _dup_hex_from_bytes(bytes)
        give back text.slice(dup_cfb_hex, 0, 8) + "-" + text.slice(dup_cfb_hex, 8, 4) + "-" + text.slice(dup_cfb_hex, 12, 4) + "-" + text.slice(dup_cfb_hex, 16, 4) + "-" + text.slice(dup_cfb_hex, 20, 12)
    end

    to uuid_parse(value)
        give back _dup_parse_text(value)
    end

    to uuid_format(value)
        set dup_format_bytes to _dup_normalize_bytes(value)
        if dup_format_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_format_bytes)
    end

    to uuid_hex(value)
        set dup_hex_bytes to _dup_normalize_bytes(value)
        if dup_hex_bytes is nothing then
            give back nothing
        end
        give back _dup_hex_from_bytes(dup_hex_bytes)
    end

    to uuid_format_upper(value)
        set dup_upper_text to uuid_format(value)
        if dup_upper_text is nothing then
            give back nothing
        end
        give back uppercase(dup_upper_text)
    end

    to uuid_format_compact(value)
        give back uuid_hex(value)
    end

    to uuid_format_braced(value)
        set dup_braced_text to uuid_format(value)
        if dup_braced_text is nothing then
            give back nothing
        end
        give back "{" + dup_braced_text + "}"
    end

    to uuid_format_urn(value)
        set dup_urn_text to uuid_format(value)
        if dup_urn_text is nothing then
            give back nothing
        end
        give back "urn:uuid:" + dup_urn_text
    end

    to uuid_version(value)
        set dup_version_bytes to _dup_normalize_bytes(value)
        if dup_version_bytes is nothing then
            give back nothing
        end
        give back math.floor(dup_version_bytes[6] / 16)
    end

    to uuid_variant(value)
        set dup_variant_bytes to _dup_normalize_bytes(value)
        if dup_variant_bytes is nothing then
            give back nothing
        end
        set dup_variant_byte to dup_variant_bytes[8]
        if dup_variant_byte < 128 then
            give back "ncs"
        end
        if dup_variant_byte < 192 then
            give back "rfc9562"
        end
        if dup_variant_byte < 224 then
            give back "microsoft"
        end
        give back "future"
    end

    to uuid_is_valid(value)
        if _dup_normalize_bytes(value) is nothing then
            give back no
        end
        give back yes
    end

    to uuid_equal(left, right)
        set dup_equal_left to _dup_normalize_bytes(left)
        if dup_equal_left is nothing then
            give back no
        end
        set dup_equal_right to _dup_normalize_bytes(right)
        if dup_equal_right is nothing then
            give back no
        end
        set dup_equal_index to 0
        while dup_equal_index < 16
            if dup_equal_left[dup_equal_index] is not dup_equal_right[dup_equal_index] then
                give back no
            end
            set dup_equal_index to dup_equal_index + 1
        end
        give back yes
    end

    to uuid_is_nil(value)
        set dup_nil_bytes to _dup_normalize_bytes(value)
        if dup_nil_bytes is nothing then
            give back no
        end
        for each dup_nil_byte in dup_nil_bytes
            if dup_nil_byte is not 0 then
                give back no
            end
        end
        give back yes
    end

    to uuid_is_max(value)
        set dup_max_bytes to _dup_normalize_bytes(value)
        if dup_max_bytes is nothing then
            give back no
        end
        for each dup_max_byte in dup_max_bytes
            if dup_max_byte is not 255 then
                give back no
            end
        end
        give back yes
    end

    export uuid_parse, uuid_format, uuid_version, uuid_is_nil
    export uuid_hex, uuid_format_upper, uuid_format_compact, uuid_format_braced, uuid_format_urn
    export uuid_variant, uuid_is_valid, uuid_equal, uuid_is_max
end
