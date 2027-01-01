// web_url_encode - pure Redblue URL component and form-urlencoded codec.
//
// Public functions:
//   url_encode_component     RFC 3986 component percent-encoding
//   url_decode_component     percent-decoding with literal '+'
//   form_urlencoded_parse    application/x-www-form-urlencoded parser
//   form_urlencoded_build    application/x-www-form-urlencoded builder
//   form_urlencoded_parse_pairs  ordered key/value pair parser
//   form_encode_component    form component encoding with space as '+'
//   form_decode_component    form component decoding with '+' as space
//
// Extra helpers expose the same battle-tested form component codec used by the
// parser and builder. Invalid percent escapes, oversized inputs, containers in
// scalar codec slots, and malformed builder input raise a catchable Redblue
// runtime error prefixed with "web_url_encode: ".
//
// Contract notes: decoded form field names are exact Unicode scalar sequences
// and are never NFC/NFD-normalized. Duplicate parse_pairs keys are preserved in
// order; form_urlencoded_parse keeps the first key position and last value.
// Builder keys may be text, finite numbers within the IEEE-754 safe integer
// range, or nothing (encoded as "nothing"); a list record item must contain a
// key field, while a missing value field is treated like a nothing value.
//
// Redblue assignment searches live scopes for a binding before it writes one.
// Every mutable implementation lives in a module-level closure whose state
// names are explicit parameters, so public codec calls never write into a
// caller's live bindings even when the caller uses the same variable names.

import bytes
import text
import hex
import collections
import regex

module web_url_encode
    constant WUE_MAX_QUERY_CHARS to 1048576
    constant WUE_MAX_DECODE_BYTES to 1048576
    constant WUE_MAX_ENCODE_INPUT_BYTES to 1048576
    constant WUE_MAX_ENCODE_OUTPUT_BYTES to 1048576
    constant WUE_MAX_BUILD_BYTES to 1048576
    constant WUE_MAX_FORM_PAIRS to 10000
    constant WUE_MAX_FORM_ITEMS to 10000
    constant WUE_MAX_FORM_SEGMENTS to 20000
    constant WUE_MAX_SAFE_INTEGER to 9007199254740991
    constant WUE_MAX_RECORD_FIELDS to 64
    constant WUE_MAX_PARSED_RECORD_FIELDS to 10000
    constant WUE_ENCODE_CHUNK_CHARS to 16384
    constant WUE_DECODE_CHUNK_CHARS to 16384
    // Hard cap for any single native decode intermediate string. Each chunk
    // is processed independently, so escape-dense inputs cannot amplify memory
    // beyond this bound before the decoded bytes are folded into the output.
    constant WUE_MAX_DECODE_INTERMEDIATE_BYTES to 1048576
    // Accumulated decoded-hex output is bounded at two hex characters per
    // maximum input byte before the final native decode.
    constant WUE_MAX_DECODE_HEX_BYTES to 2097152
    // Combined uppercase/lowercase hex-byte encodings of the ASCII hex digit
    // characters, mapped to the nibble hex digit they represent. Pairing both
    // cases in one alternation halves the rewrite pass count while preserving
    // the same input language.
    constant WUE_HEX_ASCII_NIBBLES to [["41|61", "a"], ["42|62", "b"], ["43|63", "c"], ["44|64", "d"], ["45|65", "e"], ["46|66", "f"]]
    // Hard per-call budget for the decode rewrite pipeline. Each chunk runs a
    // fixed, small number of native passes; charging the scanned length of
    // every pass keeps total native character work linear and explicitly
    // bounded even for adversarial escape-dense multibyte inputs at the cap.
    constant WUE_MAX_DECODE_WORK_BYTES to 67108864

    // Single-pass byte lookup tables for percent-encoding. Byte 32 (space)
    // maps to "+" in form mode and to "%20" in URL component mode; every
    // other byte maps to its RFC 3986 representation (unreserved bytes stay
    // literal, all others become uppercase %XX).
    constant WUE_PERCENT_BYTES to ["%00", "%01", "%02", "%03", "%04", "%05", "%06", "%07", "%08", "%09", "%0A", "%0B", "%0C", "%0D", "%0E", "%0F", "%10", "%11", "%12", "%13", "%14", "%15", "%16", "%17", "%18", "%19", "%1A", "%1B", "%1C", "%1D", "%1E", "%1F", "%20", "%21", "%22", "%23", "%24", "%25", "%26", "%27", "%28", "%29", "%2A", "%2B", "%2C", "-", ".", "%2F", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "%3A", "%3B", "%3C", "%3D", "%3E", "%3F", "%40", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "%5B", "%5C", "%5D", "%5E", "_", "%60", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "%7B", "%7C", "%7D", "~", "%7F", "%80", "%81", "%82", "%83", "%84", "%85", "%86", "%87", "%88", "%89", "%8A", "%8B", "%8C", "%8D", "%8E", "%8F", "%90", "%91", "%92", "%93", "%94", "%95", "%96", "%97", "%98", "%99", "%9A", "%9B", "%9C", "%9D", "%9E", "%9F", "%A0", "%A1", "%A2", "%A3", "%A4", "%A5", "%A6", "%A7", "%A8", "%A9", "%AA", "%AB", "%AC", "%AD", "%AE", "%AF", "%B0", "%B1", "%B2", "%B3", "%B4", "%B5", "%B6", "%B7", "%B8", "%B9", "%BA", "%BB", "%BC", "%BD", "%BE", "%BF", "%C0", "%C1", "%C2", "%C3", "%C4", "%C5", "%C6", "%C7", "%C8", "%C9", "%CA", "%CB", "%CC", "%CD", "%CE", "%CF", "%D0", "%D1", "%D2", "%D3", "%D4", "%D5", "%D6", "%D7", "%D8", "%D9", "%DA", "%DB", "%DC", "%DD", "%DE", "%DF", "%E0", "%E1", "%E2", "%E3", "%E4", "%E5", "%E6", "%E7", "%E8", "%E9", "%EA", "%EB", "%EC", "%ED", "%EE", "%EF", "%F0", "%F1", "%F2", "%F3", "%F4", "%F5", "%F6", "%F7", "%F8", "%F9", "%FA", "%FB", "%FC", "%FD", "%FE", "%FF"]
    constant WUE_FORM_BYTES to ["%00", "%01", "%02", "%03", "%04", "%05", "%06", "%07", "%08", "%09", "%0A", "%0B", "%0C", "%0D", "%0E", "%0F", "%10", "%11", "%12", "%13", "%14", "%15", "%16", "%17", "%18", "%19", "%1A", "%1B", "%1C", "%1D", "%1E", "%1F", "+", "%21", "%22", "%23", "%24", "%25", "%26", "%27", "%28", "%29", "%2A", "%2B", "%2C", "-", ".", "%2F", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "%3A", "%3B", "%3C", "%3D", "%3E", "%3F", "%40", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "%5B", "%5C", "%5D", "%5E", "_", "%60", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "%7B", "%7C", "%7D", "~", "%7F", "%80", "%81", "%82", "%83", "%84", "%85", "%86", "%87", "%88", "%89", "%8A", "%8B", "%8C", "%8D", "%8E", "%8F", "%90", "%91", "%92", "%93", "%94", "%95", "%96", "%97", "%98", "%99", "%9A", "%9B", "%9C", "%9D", "%9E", "%9F", "%A0", "%A1", "%A2", "%A3", "%A4", "%A5", "%A6", "%A7", "%A8", "%A9", "%AA", "%AB", "%AC", "%AD", "%AE", "%AF", "%B0", "%B1", "%B2", "%B3", "%B4", "%B5", "%B6", "%B7", "%B8", "%B9", "%BA", "%BB", "%BC", "%BD", "%BE", "%BF", "%C0", "%C1", "%C2", "%C3", "%C4", "%C5", "%C6", "%C7", "%C8", "%C9", "%CA", "%CB", "%CC", "%CD", "%CE", "%CF", "%D0", "%D1", "%D2", "%D3", "%D4", "%D5", "%D6", "%D7", "%D8", "%D9", "%DA", "%DB", "%DC", "%DD", "%DE", "%DF", "%E0", "%E1", "%E2", "%E3", "%E4", "%E5", "%E6", "%E7", "%E8", "%E9", "%EA", "%EB", "%EC", "%ED", "%EE", "%EF", "%F0", "%F1", "%F2", "%F3", "%F4", "%F5", "%F6", "%F7", "%F8", "%F9", "%FA", "%FB", "%FC", "%FD", "%FE", "%FF"]

    to refuse(reason)
        // Single unconditional abort path: non-numeric conversion is a
        // language-guaranteed catchable Runtime failure independent of any
        // removable assertion, and the meaningful message (including the
        // package prefix) is retained as a substring of the host failure.
        // This helper has no mutable locals.
        give back to_number("web_url_encode: " + reason)
    end

    to is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    // Canonical numeric text: finite values use Redblue's deterministic
    // `to_text`, and both 0 and -0 serialize as "0". Non-finite values and
    // magnitudes beyond the IEEE-754 exact safe-integer range are rejected
    // instead of leaking "nan"/"infinity" or silently rounding identifiers.
    to number_text(value, label)
        if not is_finite_number(value) then
            refuse(label + " must be a finite number")
        end
        if value > WUE_MAX_SAFE_INTEGER or value < 0 - WUE_MAX_SAFE_INTEGER then
            refuse(label + " exceeds the safe numeric range of " + to_text(WUE_MAX_SAFE_INTEGER))
        end
        if value is 0 then
            give back "0"
        end
        give back to_text(value)
    end

    to is_form_key(value)
        if is_text(value) then
            give back yes
        end
        if is_number(value) then
            if not is_finite_number(value) then
                give back no
            end
            if value > WUE_MAX_SAFE_INTEGER or value < 0 - WUE_MAX_SAFE_INTEGER then
                give back no
            end
            give back yes
        end
        if value is nothing then
            give back yes
        end
        give back no
    end

    to is_form_value(value)
        if is_text(value) then
            give back yes
        end
        if is_number(value) then
            if not is_finite_number(value) then
                give back no
            end
            if value > WUE_MAX_SAFE_INTEGER or value < 0 - WUE_MAX_SAFE_INTEGER then
                give back no
            end
            give back yes
        end
        if value is yes or value is no then
            give back yes
        end
        if value is nothing then
            give back yes
        end
        give back no
    end

    to hex_value_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back byte - 48
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back byte - 55
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back byte - 87
        end
        give back nothing
    end

    to wue_percent_byte_token(byte)
        give back WUE_PERCENT_BYTES[byte]
    end

    to wue_form_byte_token(byte)
        give back WUE_FORM_BYTES[byte]
    end

    to is_valid_form_field_name(name)
        // Redblue records are text-keyed maps: reserved host/runtime names,
        // empty strings, punctuation, leading underscores, NULs and Unicode
        // are all ordinary data keys and cannot shadow record operations.
        give back is_text(name)
    end

    to wue_validate_parsed_fields(names)
        if length(names) > WUE_MAX_PARSED_RECORD_FIELDS then
            refuse("decoded form record exceeds maximum field count of " + to_text(WUE_MAX_PARSED_RECORD_FIELDS))
        end
        for each wue_validated_name in names
            if not is_valid_form_field_name(wue_validated_name) then
                refuse("decoded form field names must be text")
            end
        end
        give back names
    end

    // Measure UTF-8 byte length in bounded scalar chunks so oversized text is
    // rejected before a full-size byte array is allocated. Slice from a fixed
    // offset instead of copying the remaining suffix on every chunk so total
    // work stays linear at the 1 MiB cap.
    set wue_utf8_length_bounded_impl to to (value, limit, label, invalid_label, wue_u8_offset, wue_u8_chars, wue_u8_take, wue_u8_piece, wue_u8_bytes, wue_u8_total)
        set wue_u8_offset to 0
        set wue_u8_chars to length(value)
        set wue_u8_total to 0
        while wue_u8_offset < wue_u8_chars
            set wue_u8_take to wue_u8_chars - wue_u8_offset
            if wue_u8_take > WUE_DECODE_CHUNK_CHARS then
                set wue_u8_take to WUE_DECODE_CHUNK_CHARS
            end
            set wue_u8_piece to text.slice(value, wue_u8_offset, wue_u8_take)
            set wue_u8_offset to wue_u8_offset + wue_u8_take
            set wue_u8_bytes to nothing
            try
                set wue_u8_bytes to bytes.from_text(wue_u8_piece)
            catch wue_u8_error
                refuse(invalid_label)
            end
            set wue_u8_total to wue_u8_total + length(wue_u8_bytes)
            if wue_u8_total > limit then
                refuse(label + " exceeds maximum length of " + to_text(limit) + " bytes")
            end
        end
        give back wue_u8_total
    end

    to wue_utf8_length_bounded(value, limit, label, invalid_label)
        give back wue_utf8_length_bounded_impl(value, limit, label, invalid_label)
    end

    set wue_percent_encode_impl to to (value, space_as_plus, wue_encode_text, wue_encode_offset, wue_encode_chars, wue_encode_take, wue_encode_piece, wue_encode_chunk_bytes, wue_encode_tokens, wue_encode_chunk_text, wue_encode_parts, wue_encode_input_bytes, wue_encode_output_length)
        if is_text(value) then
            set wue_encode_text to value
        else if is_number(value) then
            set wue_encode_text to number_text(value, "input number")
        else if value is yes or value is no or value is nothing then
            set wue_encode_text to to_text(value)
        else
            refuse("cannot encode a list or record as a URL component")
        end
        if length(wue_encode_text) > WUE_MAX_ENCODE_INPUT_BYTES then
            refuse("encode input exceeds maximum length of " + to_text(WUE_MAX_ENCODE_INPUT_BYTES) + " bytes")
        end
        // Single-pass bounded encoder: convert and encode bounded scalar
        // chunks, never materializing an intermediate hex/escaped expansion
        // larger than one chunk. Input and output caps are enforced before
        // appending each chunk.
        set wue_encode_parts to []
        set wue_encode_input_bytes to 0
        set wue_encode_output_length to 0
        set wue_encode_offset to 0
        set wue_encode_chars to length(wue_encode_text)
        while wue_encode_offset < wue_encode_chars
            set wue_encode_take to wue_encode_chars - wue_encode_offset
            if wue_encode_take > WUE_ENCODE_CHUNK_CHARS then
                set wue_encode_take to WUE_ENCODE_CHUNK_CHARS
            end
            set wue_encode_piece to text.slice(wue_encode_text, wue_encode_offset, wue_encode_take)
            set wue_encode_offset to wue_encode_offset + wue_encode_take
            set wue_encode_chunk_bytes to nothing
            try
                set wue_encode_chunk_bytes to bytes.from_text(wue_encode_piece)
            catch wue_encode_error
                refuse("input text is not valid UTF-8")
            end
            set wue_encode_input_bytes to wue_encode_input_bytes + length(wue_encode_chunk_bytes)
            if wue_encode_input_bytes > WUE_MAX_ENCODE_INPUT_BYTES then
                refuse("encode input exceeds maximum length of " + to_text(WUE_MAX_ENCODE_INPUT_BYTES) + " bytes")
            end
            if space_as_plus then
                set wue_encode_tokens to map(wue_encode_chunk_bytes, wue_form_byte_token)
            else
                set wue_encode_tokens to map(wue_encode_chunk_bytes, wue_percent_byte_token)
            end
            set wue_encode_chunk_text to text.join(wue_encode_tokens, "")
            set wue_encode_output_length to wue_encode_output_length + length(wue_encode_chunk_text)
            if wue_encode_output_length > WUE_MAX_ENCODE_OUTPUT_BYTES then
                refuse("encoded output exceeds maximum length of " + to_text(WUE_MAX_ENCODE_OUTPUT_BYTES) + " bytes")
            end
            set wue_encode_parts to push(wue_encode_parts, wue_encode_chunk_text)
        end
        give back text.join(wue_encode_parts, "")
    end

    to percent_encode(value, space_as_plus)
        give back wue_percent_encode_impl(value, space_as_plus)
    end

    to url_encode_component(value)
        give back percent_encode(value, no)
    end

    to form_encode_component(value)
        give back percent_encode(value, yes)
    end

    to wue_decode_charge_work(work_bytes, scanned_bytes, wue_decode_work_total)
        set wue_decode_work_total to work_bytes + scanned_bytes
        if wue_decode_work_total > WUE_MAX_DECODE_WORK_BYTES then
            refuse("percent-decoding rewrite exceeds maximum work budget of " + to_text(WUE_MAX_DECODE_WORK_BYTES) + " bytes")
        end
        give back wue_decode_work_total
    end

    set wue_percent_decode_impl to to (value, plus_to_space, wue_decode_text, wue_decode_input_bytes, wue_decode_bytes, wue_dfast_hex, wue_dfast_result, wue_decode_fast_text, wue_decode_fast_hex, wue_decode_fast_bytes, wue_decode_fast_result, wue_decode_output, wue_decode_index, wue_decode_total, wue_decode_byte, wue_decode_high, wue_decode_low, wue_decode_result, wue_decode_offset, wue_decode_remaining_chars, wue_decode_take, wue_decode_chunk_text, wue_decode_chunk_bytes, wue_decode_chunk_hex, wue_decode_chunk_output, wue_decode_chunk_index, wue_decode_hex_total, wue_decode_hex_all, wue_decode_work_bytes)
        if not is_text(value) then
            refuse("percent decoding expects a text value")
        end
        set wue_decode_text to value
        if length(wue_decode_text) > WUE_MAX_DECODE_BYTES then
            refuse("percent-encoded input exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
        set wue_decode_input_bytes to wue_utf8_length_bounded(wue_decode_text, WUE_MAX_DECODE_BYTES, "percent-encoded input", "input text is not valid UTF-8")
        if wue_decode_input_bytes > WUE_MAX_DECODE_BYTES then
            refuse("percent-encoded input exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
        set wue_decode_bytes to nothing
        try
            set wue_decode_bytes to bytes.from_text(wue_decode_text)
        catch wue_decode_input_error
            refuse("input text is not valid UTF-8")
        end
        // Inputs without escapes (and without '+' in form mode) decode to
        // themselves after the validation and cap checks above.
        if not text.contains(wue_decode_text, "%") then
            if not plus_to_space then
                give back wue_decode_text
            end
            if not text.contains(wue_decode_text, "+") then
                give back wue_decode_text
            end
        end
        // Valid syntax (pure or mixed escapes) uses the bounded native path:
        // process complete escape-delimited text chunks independently, rewrite
        // each %XX marker to decoded byte nibbles, and fold decoded bytes into
        // a single output buffer before validating UTF-8 once. Every native
        // intermediate is capped per chunk so memory/CPU amplification stays
        // bounded even for dense escape input. Invalid syntax falls through to
        // the byte-wise decoder below for uniform diagnostics.
        if regex.is_match(wue_decode_text, "\\A[^%]*(%[0-9A-Fa-f][0-9A-Fa-f][^%]*)*\\z") then
            set wue_decode_fast_result to []
            set wue_decode_offset to 0
            set wue_decode_remaining_chars to length(wue_decode_text)
            set wue_decode_hex_total to 0
            // Charge the full-input syntax validation pass to the same work
            // budget as the per-chunk rewrite passes.
            set wue_decode_work_bytes to length(wue_decode_text)
            set wue_decode_fast_hex to ""
            while wue_decode_remaining_chars > 0
                if wue_decode_remaining_chars > WUE_DECODE_CHUNK_CHARS then
                    set wue_decode_take to WUE_DECODE_CHUNK_CHARS
                    // Never split a three-character %XX escape across chunks.
                    if text.slice(wue_decode_text, wue_decode_offset + wue_decode_take - 1, 1) is "%" then
                        set wue_decode_take to wue_decode_take - 1
                    else if wue_decode_take >= 2 and text.slice(wue_decode_text, wue_decode_offset + wue_decode_take - 2, 1) is "%" then
                        set wue_decode_take to wue_decode_take - 2
                    end
                else
                    set wue_decode_take to wue_decode_remaining_chars
                end
                set wue_decode_chunk_text to text.slice(wue_decode_text, wue_decode_offset, wue_decode_take)
                if plus_to_space then
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_chunk_text))
                    try
                        set wue_decode_fast_text to text.replace(wue_decode_chunk_text, "+", " ")
                    catch wue_decode_fast_plus_error
                        refuse("percent-decoding plus replacement failed")
                    end
                else
                    set wue_decode_fast_text to wue_decode_chunk_text
                end
                set wue_decode_chunk_hex to nothing
                set wue_decode_fast_bytes to nothing
                try
                    set wue_decode_chunk_bytes to bytes.from_text(wue_decode_fast_text)
                    set wue_decode_chunk_hex to hex.encode(wue_decode_chunk_bytes)
                catch wue_decode_fast_encode_error
                    refuse("input text is not valid UTF-8")
                end
                if length(wue_decode_chunk_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                    refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                end
                try
                    // Insert a delimiter after every encoded byte so markers only
                    // match at real byte boundaries.
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_chunk_hex))
                    set wue_decode_fast_hex to regex.replace(wue_decode_chunk_hex, "([0-9a-f][0-9a-f])", "$1~")
                    if length(wue_decode_fast_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                        refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                    end
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                    set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, "25~([0-9a-f][0-9a-f])~([0-9a-f][0-9a-f])~", "X$1:$2~")
                    if length(wue_decode_fast_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                        refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                    end
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                    set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, "X3([0-9]):", "X$1:")
                    for each wue_decode_fast_pair in WUE_HEX_ASCII_NIBBLES
                        set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                        set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, "X(" + wue_decode_fast_pair[0] + "):", "X" + wue_decode_fast_pair[1] + ":")
                        if length(wue_decode_fast_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                            refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                        end
                    end
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                    set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, ":3([0-9])", "$1")
                    for each wue_decode_fast_pair in WUE_HEX_ASCII_NIBBLES
                        set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                        set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, ":(" + wue_decode_fast_pair[0] + ")", wue_decode_fast_pair[1])
                        if length(wue_decode_fast_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                            refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                        end
                    end
                    set wue_decode_work_bytes to wue_decode_charge_work(wue_decode_work_bytes, length(wue_decode_fast_hex))
                    set wue_decode_fast_hex to regex.replace(wue_decode_fast_hex, "[X~]", "")
                    if length(wue_decode_fast_hex) > WUE_MAX_DECODE_INTERMEDIATE_BYTES then
                        refuse("percent-decoding intermediate exceeds maximum length of " + to_text(WUE_MAX_DECODE_INTERMEDIATE_BYTES) + " bytes")
                    end
                catch wue_decode_fast_decode_error
                    if text.contains(to_text(wue_decode_fast_decode_error.message), "web_url_encode: ") then
                        refuse(text.replace(to_text(wue_decode_fast_decode_error.message), "web_url_encode: ", ""))
                    end
                    refuse("invalid percent-encoded input")
                end
                set wue_decode_hex_total to wue_decode_hex_total + length(wue_decode_fast_hex)
                if wue_decode_hex_total > WUE_MAX_DECODE_HEX_BYTES then
                    refuse("percent-decoded output exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
                end
                set wue_decode_fast_result to push(wue_decode_fast_result, wue_decode_fast_hex)
                set wue_decode_offset to wue_decode_offset + wue_decode_take
                set wue_decode_remaining_chars to wue_decode_remaining_chars - wue_decode_take
            end
            set wue_decode_hex_all to text.join(wue_decode_fast_result, "")
            if length(wue_decode_hex_all) > WUE_MAX_DECODE_HEX_BYTES then
                refuse("percent-decoded output exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
            end
            set wue_decode_fast_bytes to nothing
            try
                set wue_decode_fast_bytes to hex.decode(wue_decode_hex_all)
            catch wue_decode_fast_hex_error
                refuse("invalid percent-encoded input")
            end
            set wue_dfast_result to nothing
            try
                set wue_dfast_result to bytes.text(wue_decode_fast_bytes)
            catch wue_decode_fast_utf8_error
                refuse("invalid UTF-8 in percent-decoded input")
            end
            give back wue_dfast_result
        end
        // Invalid mixed syntax uses the bounded single-pass byte decoder so
        // error offsets and '+' handling remain uniform.
        set wue_decode_output to []
        set wue_decode_index to 0
        set wue_decode_total to length(wue_decode_bytes)
        while wue_decode_index is less than wue_decode_total
            set wue_decode_byte to wue_decode_bytes[wue_decode_index]
            if wue_decode_byte is 43 and plus_to_space then
                set wue_decode_output to push(wue_decode_output, 32)
                set wue_decode_index to wue_decode_index + 1
            else if wue_decode_byte is 37 then
                if wue_decode_index + 2 is greater than or equal to wue_decode_total then
                    refuse("invalid percent-encoding at byte offset " + to_text(wue_decode_index))
                end
                set wue_decode_high to hex_value_byte(wue_decode_bytes[wue_decode_index + 1])
                set wue_decode_low to hex_value_byte(wue_decode_bytes[wue_decode_index + 2])
                if wue_decode_high is nothing or wue_decode_low is nothing then
                    refuse("invalid percent-encoding at byte offset " + to_text(wue_decode_index))
                end
                set wue_decode_output to push(wue_decode_output, wue_decode_high * 16 + wue_decode_low)
                set wue_decode_index to wue_decode_index + 3
            else
                set wue_decode_output to push(wue_decode_output, wue_decode_byte)
                set wue_decode_index to wue_decode_index + 1
            end
        end
        set wue_decode_result to nothing
        try
            set wue_decode_result to bytes.text(wue_decode_output)
        catch wue_decode_output_error
            refuse("invalid UTF-8 in percent-decoded input")
        end
        give back wue_decode_result
    end

    to percent_decode(value, plus_to_space)
        give back wue_percent_decode_impl(value, plus_to_space)
    end

    to url_decode_component(value)
        give back percent_decode(value, no)
    end

    to form_decode_component(value)
        give back percent_decode(value, yes)
    end

    set wue_form_urlencoded_parse_pairs_impl to to (query, wue_pairs_text, wue_pairs_bytes, wue_pairs_result, wue_pairs_count, wue_pairs_equals, wue_pairs_key, wue_pairs_value)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("form_urlencoded_parse expects a text query string")
        end

        if length(query) > WUE_MAX_QUERY_CHARS then
            refuse("form query exceeds maximum length of " + to_text(WUE_MAX_QUERY_CHARS) + " characters")
        end
        set wue_pairs_text to query
        // Enforce the raw-byte cap on the original input before stripping an
        // optional leading '?', so multibyte queries cannot exceed the byte
        // cap by one raw byte while staying under the character cap.
        set wue_pairs_bytes to wue_utf8_length_bounded(query, WUE_MAX_DECODE_BYTES, "form query", "form query is not valid UTF-8")
        if starts_with(wue_pairs_text, "?") then
            // Both `length` and `text.slice` count Unicode scalar values, so
            // leading '?' removal is safe for multibyte queries. The raw input
            // is capped before stripping so an optional '?' does not grant an
            // extra character beyond the documented query cap.
            set wue_pairs_text to text.slice(wue_pairs_text, 1, length(wue_pairs_text) - 1)
            set wue_pairs_bytes to wue_pairs_bytes - 1
        end
        if wue_pairs_text is "" then
            give back []
        end
        if wue_pairs_bytes > WUE_MAX_DECODE_BYTES then
            refuse("form query exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
        if text.count(wue_pairs_text, "&") >= WUE_MAX_FORM_SEGMENTS then
            refuse("form query exceeds maximum segment count of " + to_text(WUE_MAX_FORM_SEGMENTS))
        end

        set wue_pairs_result to []
        set wue_pairs_count to 0
        for each wue_pairs_part in text.split(wue_pairs_text, "&")
            if wue_pairs_part is not "" then
                set wue_pairs_count to wue_pairs_count + 1
                if wue_pairs_count > WUE_MAX_FORM_PAIRS then
                    refuse("form query exceeds maximum pair count of " + to_text(WUE_MAX_FORM_PAIRS))
                end
                set wue_pairs_equals to text.index_of(wue_pairs_part, "=")
                if wue_pairs_equals is nothing then
                    set wue_pairs_key to percent_decode(wue_pairs_part, yes)
                    set wue_pairs_value to ""
                else
                    set wue_pairs_key to percent_decode(text.slice(wue_pairs_part, 0, wue_pairs_equals), yes)
                    set wue_pairs_value to percent_decode(text.slice(wue_pairs_part, wue_pairs_equals + 1, length(wue_pairs_part) - wue_pairs_equals - 1), yes)
                end
                set wue_pairs_result to push(wue_pairs_result, [wue_pairs_key, wue_pairs_value])
            end
        end
        give back wue_pairs_result
    end

    to form_urlencoded_parse_pairs(query)
        give back wue_form_urlencoded_parse_pairs_impl(query)
    end

    set wue_entries_to_record_impl to to (entries, wue_record_names, wue_record_values, wue_record_result)
        set wue_record_names to []
        set wue_record_values to []
        for each wue_record_entry in entries
            set wue_record_names to push(wue_record_names, wue_record_entry.key)
            set wue_record_values to push(wue_record_values, wue_record_entry.value)
        end
        set wue_record_names to wue_validate_parsed_fields(wue_record_names)
        set wue_record_result to nothing
        try
            set wue_record_result to collections.namedtuple(wue_record_names, wue_record_values)
        catch wue_record_error
            refuse("cannot build a form record from decoded field names")
        end
        give back wue_record_result
    end

    to entries_to_record(entries)
        give back wue_entries_to_record_impl(entries)
    end

    set wue_form_urlencoded_parse_impl to to (query, wue_parse_entries, wue_parse_sorted, wue_parse_summaries, wue_parse_group_key, wue_parse_group_first, wue_parse_group_last, wue_parse_group_value, wue_parse_pair_index, wue_parse_ordered_summaries, wue_parse_names, wue_parse_fields, wue_parse_record)
        if query is nothing then
            give back collections.namedtuple([], [])
        end
        if not is_text(query) then
            refuse("form_urlencoded_parse expects a text query string")
        end

        // Encode and harden decoded fields. Sorting pairs by key finds all
        // duplicates without an O(n^2) associative-map update on untrusted
        // field counts; first occurrence decides order, last value wins.
        set wue_parse_entries to []
        set wue_parse_pair_index to 0
        for each wue_parse_pair in form_urlencoded_parse_pairs(query)
            set wue_parse_entries to push(wue_parse_entries, {key: wue_parse_pair[0], value: wue_parse_pair[1], position: wue_parse_pair_index})
            set wue_parse_pair_index to wue_parse_pair_index + 1
        end
        set wue_parse_sorted to sort(wue_parse_entries, "key")
        set wue_parse_summaries to []
        set wue_parse_group_key to nothing
        set wue_parse_group_first to 0
        set wue_parse_group_last to -1
        set wue_parse_group_value to ""
        for each wue_parse_entry in wue_parse_sorted
            if wue_parse_group_key is nothing or wue_parse_entry.key is not wue_parse_group_key then
                if wue_parse_group_key is not nothing then
                    set wue_parse_summaries to push(wue_parse_summaries, {key: wue_parse_group_key, value: wue_parse_group_value, position: wue_parse_group_first})
                end
                set wue_parse_group_key to wue_parse_entry.key
                set wue_parse_group_first to wue_parse_entry.position
                set wue_parse_group_last to wue_parse_entry.position
                set wue_parse_group_value to wue_parse_entry.value
            else
                if wue_parse_entry.position < wue_parse_group_first then
                    set wue_parse_group_first to wue_parse_entry.position
                end
                if wue_parse_entry.position > wue_parse_group_last then
                    set wue_parse_group_last to wue_parse_entry.position
                    set wue_parse_group_value to wue_parse_entry.value
                end
            end
        end
        if wue_parse_group_key is not nothing then
            set wue_parse_summaries to push(wue_parse_summaries, {key: wue_parse_group_key, value: wue_parse_group_value, position: wue_parse_group_first})
        end
        set wue_parse_ordered_summaries to sort(wue_parse_summaries, "position")
        set wue_parse_names to []
        set wue_parse_fields to []
        for each wue_parse_summary_row in wue_parse_ordered_summaries
            set wue_parse_names to push(wue_parse_names, wue_parse_summary_row.key)
            set wue_parse_fields to push(wue_parse_fields, wue_parse_summary_row.value)
        end
        set wue_parse_names to wue_validate_parsed_fields(wue_parse_names)
        set wue_parse_record to nothing
        try
            set wue_parse_record to collections.namedtuple(wue_parse_names, wue_parse_fields)
        catch wue_parse_record_error
            refuse("cannot build a form record from decoded field names")
        end
        give back wue_parse_record
    end

    to form_urlencoded_parse(query)
        give back wue_form_urlencoded_parse_impl(query)
    end

    set wue_add_form_pair_impl to to (pairs, used_bytes, items, work_bytes, key, value, wue_pair_encoded_key, wue_pair_encoded_value, wue_pair_text, wue_pair_separator, wue_pair_new_bytes)
        if items + 1 > WUE_MAX_FORM_ITEMS then
            refuse("form build exceeds maximum item count of " + to_text(WUE_MAX_FORM_ITEMS))
        end
        if length(pairs) >= WUE_MAX_FORM_PAIRS then
            refuse("form build exceeds maximum pair count of " + to_text(WUE_MAX_FORM_PAIRS))
        end
        if not is_form_key(key) then
            refuse("a form key must be text, a finite number within the safe integer range, or nothing")
        end
        if not is_form_value(value) then
            refuse("a form value must be text, a finite number within the safe integer range, a boolean, or nothing")
        end
        set wue_pair_encoded_key to form_encode_component(key)
        set wue_pair_encoded_value to ""
        if value is not nothing then
            set wue_pair_encoded_value to form_encode_component(value)
        end
        set wue_pair_text to wue_pair_encoded_key + "=" + wue_pair_encoded_value
        set wue_pair_separator to 0
        if length(pairs) > 0 then
            set wue_pair_separator to 1
        end
        set wue_pair_new_bytes to used_bytes + wue_pair_separator + length(wue_pair_text)
        if wue_pair_new_bytes > WUE_MAX_BUILD_BYTES then
            refuse("form build output exceeds maximum length of " + to_text(WUE_MAX_BUILD_BYTES) + " bytes")
        end
        give back {pairs: push(pairs, wue_pair_text), bytes: wue_pair_new_bytes, items: items + 1, work_bytes: work_bytes}
    end

    to add_form_pair(pairs, used_bytes, items, work_bytes, key, value)
        give back wue_add_form_pair_impl(pairs, used_bytes, items, work_bytes, key, value)
    end

    set wue_add_form_value_impl to to (pairs, used_bytes, items, work_bytes, key, value, wue_value_state, wue_value_encoded_key, wue_value_new_work)
        if not is_form_key(key) then
            refuse("a form key must be text, a finite number within the safe integer range, or nothing")
        end
        if is_list(value) then
            if length(value) is 0 then
                // An empty expansion emits no pair, so charge the item budget
                // and validate/account for the key explicitly. Otherwise a
                // large list of empty-list values would loop unbounded and an
                // oversized key would be accepted without ever being encoded.
                if items + 1 > WUE_MAX_FORM_ITEMS then
                    refuse("form build exceeds maximum item count of " + to_text(WUE_MAX_FORM_ITEMS))
                end
                if is_text(key) then
                    if length(key) > WUE_MAX_ENCODE_INPUT_BYTES then
                        refuse("encode input exceeds maximum length of " + to_text(WUE_MAX_ENCODE_INPUT_BYTES) + " bytes")
                    end
                    if work_bytes + length(key) > WUE_MAX_BUILD_BYTES then
                        refuse("form build output exceeds maximum length of " + to_text(WUE_MAX_BUILD_BYTES) + " bytes")
                    end
                end
                set wue_value_encoded_key to form_encode_component(key)
                set wue_value_new_work to work_bytes + length(wue_value_encoded_key)
                if wue_value_new_work > WUE_MAX_BUILD_BYTES then
                    refuse("form build output exceeds maximum length of " + to_text(WUE_MAX_BUILD_BYTES) + " bytes")
                end
                give back {pairs: pairs, bytes: used_bytes, items: items + 1, work_bytes: wue_value_new_work}
            end
            set wue_value_state to {pairs: pairs, bytes: used_bytes, items: items, work_bytes: work_bytes}
            for each wue_value_item in value
                set wue_value_state to add_form_pair(wue_value_state.pairs, wue_value_state.bytes, wue_value_state.items, wue_value_state.work_bytes, key, wue_value_item)
            end
            give back wue_value_state
        end
        give back add_form_pair(pairs, used_bytes, items, work_bytes, key, value)
    end

    to add_form_value(pairs, used_bytes, items, work_bytes, key, value)
        give back wue_add_form_value_impl(pairs, used_bytes, items, work_bytes, key, value)
    end

    set wue_form_urlencoded_build_impl to to (input, wue_build_state, wue_build_key_names, wue_build_item_value, wue_build_item_names, wue_build_item_has_key, wue_build_item_key)
        if input is nothing then
            give back ""
        end

        set wue_build_state to {pairs: [], bytes: 0, items: 0, work_bytes: 0}

        if is_record(input) then
            set wue_build_key_names to keys(input)
            if length(wue_build_key_names) > WUE_MAX_RECORD_FIELDS then
                refuse("a form_urlencoded_build record exceeds maximum field count of " + to_text(WUE_MAX_RECORD_FIELDS))
            end
            for each wue_build_key in wue_build_key_names
                set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, wue_build_state.items, wue_build_state.work_bytes, wue_build_key, collections.field(input, wue_build_key))
            end
            give back text.join(wue_build_state.pairs, "&")
        end

        if is_list(input) then
            for each wue_build_item in input
                if is_record(wue_build_item) then
                    // Extract key/value in one bounded pass over record fields.
                    // Extra ignored fields are capped so repeated records cannot
                    // force unbounded field-inspection work while output stays
                    // small and under byte/pair caps.
                    set wue_build_item_names to keys(wue_build_item)
                    if length(wue_build_item_names) > WUE_MAX_RECORD_FIELDS then
                        refuse("a form_urlencoded_build record item exceeds maximum field count of " + to_text(WUE_MAX_RECORD_FIELDS))
                    end
                    set wue_build_item_has_key to no
                    set wue_build_item_key to nothing
                    set wue_build_item_value to nothing
                    for each wue_build_item_name in wue_build_item_names
                        if wue_build_item_name is "key" then
                            set wue_build_item_has_key to yes
                            set wue_build_item_key to collections.field(wue_build_item, "key")
                        else if wue_build_item_name is "value" then
                            set wue_build_item_value to collections.field(wue_build_item, "value")
                        end
                    end
                    if wue_build_item_has_key is not yes then
                        refuse("a form_urlencoded_build record needs a key field")
                    end
                    set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, wue_build_state.items, wue_build_state.work_bytes, wue_build_item_key, wue_build_item_value)
                else if is_list(wue_build_item) then
                    if length(wue_build_item) is not 2 then
                        refuse("a form_urlencoded_build pair needs exactly a key and a value")
                    end
                    set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, wue_build_state.items, wue_build_state.work_bytes, wue_build_item[0], wue_build_item[1])
                else
                    refuse("a form_urlencoded_build list item must be a record or a pair")
                end
            end
            give back text.join(wue_build_state.pairs, "&")
        end

        refuse("form_urlencoded_build expects a record or a list")
        give back ""
    end

    to form_urlencoded_build(input)
        give back wue_form_urlencoded_build_impl(input)
    end

    export url_encode_component, url_decode_component, form_urlencoded_parse, form_urlencoded_build, form_urlencoded_parse_pairs, form_encode_component, form_decode_component
end
