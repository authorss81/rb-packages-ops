// data_uuid_parse - pure Redblue UUID parsing and formatting.
//
// A UUID is represented as a list of sixteen byte values from 0 to 255.
// uuid_parse accepts canonical 8-4-4-4-12 text, compact 32-digit hex, a
// braced form, and the RFC 8141 urn:uuid form. uuid_format accepts either
// text or a byte list and always returns lowercase canonical text, while
// uuid_hex and the format helper functions expose compact, uppercase, braced,
// and URN renderings. The accepted wrapper dialect is lenient for input:
// "urn:uuid:{...}" and compact values are accepted and normalized to
// canonical output; callers crossing trust boundaries must emit uuid_format,
// uuid_hex, uuid_format_braced, or uuid_format_urn output (not raw input) for
// conformant downstream parsers such as strict RFC 8141 URN consumers. uuid_version reads the 4-bit version field,
// uuid_variant classifies byte 8, uuid_is_nil / uuid_is_max distinguish the
// RFC 9562 special UUIDs, uuid_is_valid reports whether a value is any accepted
// text form or a valid sixteen-byte list, and uuid_equal compares two values
// after normalization. Note the input-domain asymmetry: uuid_parse is
// text-only, while uuid_is_valid, uuid_format, and the rest of the byte-aware
// API also accept sixteen-byte lists; use uuid_parse_bytes (or uuid_normalize
// for canonical text) when a strict list-aware path is needed. uuid_is_canonical
// accepts only exact lowercase 8-4-4-4-12 text with no trimming or wrappers.
// uuid_equal_bytes compares two already-parsed byte lists in constant time.
// Only ASCII text is accepted, and parsing is strict-first:
// raw text is capped at DUP_MAX_RAW_TEXT characters before any trimming, and
// every raw byte must be printable ASCII or one of the six ASCII whitespace
// characters (space, tab, LF, VT, FF, CR). NUL, other control bytes, DEL,
// Unicode whitespace (including NBSP), BOMs, zero-width characters, and
// lookalike digits/letters are rejected outright, even at the outer edges.
// Only leading/trailing ASCII whitespace is trimmed; interior whitespace is
// never accepted.
//
// Sentinel note: uuid_is_valid, uuid_equal, uuid_is_canonical,
// uuid_equal_bytes, uuid_is_nil, and uuid_is_max return `no` for malformed
// input as well as for a legitimate negative answer; they are predicates, not
// error channels. Authorization checks must use the strict path: require
// uuid_parse(candidate) (text input) or uuid_parse_bytes(candidate) (text or
// byte-list input) to return a fresh sixteen-byte list (non-nothing), then
// compare yielded bytes against the expected parsed bytes with uuid_equal_bytes.
// Because uuid_parse is text-only while uuid_is_valid also accepts lists,
// callers validating mixed input must not infer parseability from
// uuid_is_valid. uuid_equal is a convenience comparison and must not be used to
// distinguish "malformed" from "not equal". uuid_equal_bytes and uuid_equal
// compare all sixteen bytes in a fixed iteration count with branchless
// difference accumulation once both operands are valid byte lists; malformed
// inputs still return early as `no`, so secret/token comparison must parse
// first and handle parse failure as a hard rejection. Decimal byte elements are
// bounded to the 0..255 finite range and checked for whole values before
// decimal text/number conversion.
//
// The layout follows RFC 9562 (which obsoletes RFC 4122) and the parsing
// behaviour is informed by Python's uuid module, Go's google/uuid package,
// and the Rust uuid crate.

module data_uuid_parse
    constant DUP_HEX to "0123456789abcdef"
    constant DUP_MAX_RAW_TEXT to 64
    set _dup_dec_zero to decimal.from_text("0")
    set _dup_dec_max to decimal.from_text("255")

    to _dup_hex_value(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        give back text.index_of(DUP_HEX, character)
    end

    to _dup_decimal_byte_number(value)
        set dup_dbn_bounded to no
        try
            if value is value then
                if value - value is _dup_dec_zero then
                    if value >= _dup_dec_zero then
                        if value <= _dup_dec_max then
                            set dup_dbn_bounded to yes
                        end
                    end
                end
            end
        catch dup_dbn_guard_problem
            set dup_dbn_bounded to no
        end
        if dup_dbn_bounded is no then
            give back nothing
        end
        set dup_dbn_text to nothing
        try
            set dup_dbn_text to decimal.to_text(value)
        catch dup_dbn_text_problem
            give back nothing
        end
        if dup_dbn_text is nothing then
            give back nothing
        end
        if text.index_of(dup_dbn_text, ".") is not nothing then
            give back nothing
        end
        set dup_dbn_number to nothing
        try
            set dup_dbn_number to decimal.to_number(value)
        catch dup_dbn_number_problem
            give back nothing
        end
        give back dup_dbn_number
    end

    to _dup_try_number(value)
        if type_of(value) is "decimal" then
            set dup_tn_number to _dup_decimal_byte_number(value)
            if dup_tn_number is nothing then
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

    to _dup_is_ascii_space(byte_value)
        if byte_value is 32 then
            give back yes
        end
        if byte_value is 9 then
            give back yes
        end
        if byte_value is 10 then
            give back yes
        end
        if byte_value is 11 then
            give back yes
        end
        if byte_value is 12 then
            give back yes
        end
        if byte_value is 13 then
            give back yes
        end
        give back no
    end

    to _dup_sanitize_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > DUP_MAX_RAW_TEXT then
            give back nothing
        end
        set dup_san_bytes to nothing
        try
            set dup_san_bytes to bytes.from_text(value)
        catch dup_san_problem
            give back nothing
        end
        if length(dup_san_bytes) is not length(value) then
            give back nothing
        end
        set dup_san_total to length(dup_san_bytes)
        if dup_san_total is 0 then
            give back nothing
        end
        set dup_san_index to 0
        while dup_san_index < dup_san_total
            set dup_san_byte to dup_san_bytes[dup_san_index]
            if dup_san_byte > 127 then
                give back nothing
            end
            if dup_san_byte is 127 then
                give back nothing
            end
            if dup_san_byte < 32 then
                if _dup_is_ascii_space(dup_san_byte) is no then
                    give back nothing
                end
            end
            set dup_san_index to dup_san_index + 1
        end
        set dup_san_lo to 0
        set dup_san_more to yes
        while dup_san_more is yes
            if dup_san_lo < dup_san_total then
                if _dup_is_ascii_space(dup_san_bytes[dup_san_lo]) then
                    set dup_san_lo to dup_san_lo + 1
                else
                    set dup_san_more to no
                end
            else
                set dup_san_more to no
            end
        end
        set dup_san_hi to dup_san_total
        set dup_san_more to yes
        while dup_san_more is yes
            if dup_san_hi > dup_san_lo then
                if _dup_is_ascii_space(dup_san_bytes[dup_san_hi - 1]) then
                    set dup_san_hi to dup_san_hi - 1
                else
                    set dup_san_more to no
                end
            else
                set dup_san_more to no
            end
        end
        set dup_san_len to dup_san_hi - dup_san_lo
        if dup_san_len < 1 then
            give back nothing
        end
        give back text.slice(value, dup_san_lo, dup_san_len)
    end

    to _dup_hex_text(value)
        set dup_body to _dup_sanitize_text(value)
        if dup_body is nothing then
            give back nothing
        end
        set dup_lower to lowercase(dup_body)
        // Accepted wrappers are a lenient input dialect, not RFC 8141 URN
        // syntax: "urn:uuid:{...}" and "urn:uuid:compact" are normalized to
        // canonical output by uuid_format before crossing trust boundaries.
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

    to _dup_hex_from_bytes(dup_hfb_bytes)
        set dup_hfb_parts to []
        for each dup_hfb_byte in dup_hfb_bytes
            set dup_hfb_parts to push(dup_hfb_parts, _dup_byte_to_hex(dup_hfb_byte))
        end
        give back text.join(dup_hfb_parts, "")
    end

    to _dup_canonical_from_bytes(dup_cfb_bytes)
        set dup_cfb_hex to _dup_hex_from_bytes(dup_cfb_bytes)
        give back text.slice(dup_cfb_hex, 0, 8) + "-" + text.slice(dup_cfb_hex, 8, 4) + "-" + text.slice(dup_cfb_hex, 12, 4) + "-" + text.slice(dup_cfb_hex, 16, 4) + "-" + text.slice(dup_cfb_hex, 20, 12)
    end

    to uuid_parse(value)
        give back _dup_parse_text(value)
    end

    to uuid_parse_bytes(value)
        give back _dup_normalize_bytes(value)
    end

    to uuid_normalize(value)
        set dup_normalize_bytes to _dup_normalize_bytes(value)
        if dup_normalize_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_normalize_bytes)
    end

    to uuid_is_canonical(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is not 36 then
            give back no
        end
        set dup_canonical_index to 0
        while dup_canonical_index < 36
            set dup_canonical_char to text.slice(value, dup_canonical_index, 1)
            if dup_canonical_index is 8 or dup_canonical_index is 13 or dup_canonical_index is 18 or dup_canonical_index is 23 then
                if dup_canonical_char is not "-" then
                    give back no
                end
            else
                if text.index_of(DUP_HEX, dup_canonical_char) is nothing then
                    give back no
                end
            end
            set dup_canonical_index to dup_canonical_index + 1
        end
        give back yes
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

    to uuid_equal_bytes(left, right)
        set dup_eqb_left to _dup_normalize_bytes(left)
        set dup_eqb_right to _dup_normalize_bytes(right)
        if dup_eqb_left is nothing then
            give back no
        end
        if dup_eqb_right is nothing then
            give back no
        end
        set dup_eqb_diff to 0
        set dup_eqb_index to 0
        while dup_eqb_index < 16
            set dup_eqb_delta to dup_eqb_left[dup_eqb_index] - dup_eqb_right[dup_eqb_index]
            set dup_eqb_diff to dup_eqb_diff + dup_eqb_delta * dup_eqb_delta
            set dup_eqb_index to dup_eqb_index + 1
        end
        if dup_eqb_diff is 0 then
            give back yes
        end
        give back no
    end

    to uuid_equal(left, right)
        give back uuid_equal_bytes(left, right)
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
    export uuid_parse_bytes, uuid_normalize, uuid_is_canonical, uuid_equal_bytes
end
