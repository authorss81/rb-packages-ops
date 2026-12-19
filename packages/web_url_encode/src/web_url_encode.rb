// web_url_encode - pure Redblue URL component and form-urlencoded codec.
//
// Public functions:
//   url_encode_component     RFC 3986 component percent-encoding
//   url_decode_component     percent-decoding with literal '+'
//   form_urlencoded_parse    application/x-www-form-urlencoded parser
//   form_urlencoded_build    application/x-www-form-urlencoded builder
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
// Redblue assignment searches live scopes for a binding before it writes one,
// so every local below carries a function-specific `wue_` prefix. This keeps a
// helper write from landing in a caller's same-named variable.

import bytes
import text
import hex
import collections

module web_url_encode
    constant WUE_MAX_QUERY_CHARS to 1048576
    constant WUE_MAX_DECODE_BYTES to 1048576
    constant WUE_MAX_ENCODE_INPUT_BYTES to 1048576
    constant WUE_MAX_ENCODE_OUTPUT_BYTES to 1048576
    constant WUE_MAX_BUILD_BYTES to 1048576
    constant WUE_MAX_FORM_PAIRS to 10000
    constant WUE_MAX_FORM_SEGMENTS to 20000
    constant WUE_MAX_SAFE_INTEGER to 9007199254740991

    to refuse(reason)
        assert(no, "web_url_encode: " + reason)
        // Fail closed even if a host compiles assertions out: indexing an empty
        // list aborts unconditionally instead of letting a rejected path return.
        set wue_refuse_impossible to [][0]
        give back wue_refuse_impossible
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

    to is_unreserved(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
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
            give back is_finite_number(value)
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

    to percent_encode(value, space_as_plus)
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
        set wue_encode_bytes to nothing
        try
            set wue_encode_bytes to bytes.from_text(wue_encode_text)
        catch wue_encode_error
            refuse("input text is not valid UTF-8")
        end
        if length(wue_encode_bytes) > WUE_MAX_ENCODE_INPUT_BYTES then
            refuse("encode input exceeds maximum length of " + to_text(WUE_MAX_ENCODE_INPUT_BYTES) + " bytes")
        end
        set wue_encode_parts to []
        set wue_encode_output_length to 0
        for each wue_encode_byte in wue_encode_bytes
            set wue_encode_chunk to ""
            if wue_encode_byte is 32 and space_as_plus then
                set wue_encode_chunk to "+"
            else if is_unreserved(wue_encode_byte) then
                set wue_encode_chunk to bytes.text([wue_encode_byte])
            else
                set wue_encode_chunk to "%" + uppercase(hex.encode([wue_encode_byte]))
            end
            set wue_encode_output_length to wue_encode_output_length + length(wue_encode_chunk)
            if wue_encode_output_length > WUE_MAX_ENCODE_OUTPUT_BYTES then
                refuse("encoded output exceeds maximum length of " + to_text(WUE_MAX_ENCODE_OUTPUT_BYTES) + " bytes")
            end
            set wue_encode_parts to push(wue_encode_parts, wue_encode_chunk)
        end
        give back text.join(wue_encode_parts, "")
    end

    to url_encode_component(value)
        give back percent_encode(value, no)
    end

    to form_encode_component(value)
        give back percent_encode(value, yes)
    end

    to percent_decode(value, plus_to_space)
        if not is_text(value) then
            refuse("percent decoding expects a text value")
        end
        set wue_decode_text to value
        if length(wue_decode_text) > WUE_MAX_DECODE_BYTES then
            refuse("percent-encoded input exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
        set wue_decode_bytes to nothing
        try
            set wue_decode_bytes to bytes.from_text(wue_decode_text)
        catch wue_decode_input_error
            refuse("input text is not valid UTF-8")
        end
        if length(wue_decode_bytes) > WUE_MAX_DECODE_BYTES then
            refuse("percent-encoded input exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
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

    to url_decode_component(value)
        give back percent_decode(value, no)
    end

    to form_decode_component(value)
        give back percent_decode(value, yes)
    end

    to form_urlencoded_parse_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("form_urlencoded_parse expects a text query string")
        end

        set wue_pairs_text to query
        if length(wue_pairs_text) > WUE_MAX_QUERY_CHARS then
            refuse("form query exceeds maximum length of " + to_text(WUE_MAX_QUERY_CHARS) + " characters")
        end
        if starts_with(wue_pairs_text, "?") then
            // Both `length` and `text.slice` count Unicode scalar values, so
            // leading '?' removal is safe for multibyte queries.
            set wue_pairs_text to text.slice(wue_pairs_text, 1, length(wue_pairs_text) - 1)
        end
        if wue_pairs_text is "" then
            give back []
        end
        set wue_pairs_bytes to nothing
        try
            set wue_pairs_bytes to bytes.from_text(wue_pairs_text)
        catch wue_pairs_bytes_error
            refuse("form query is not valid UTF-8")
        end
        if length(wue_pairs_bytes) > WUE_MAX_DECODE_BYTES then
            refuse("form query exceeds maximum length of " + to_text(WUE_MAX_DECODE_BYTES) + " bytes")
        end
        set wue_pairs_segments to 1
        for each wue_pairs_segment_byte in wue_pairs_bytes
            if wue_pairs_segment_byte is 38 then
                set wue_pairs_segments to wue_pairs_segments + 1
                if wue_pairs_segments > WUE_MAX_FORM_SEGMENTS then
                    refuse("form query exceeds maximum segment count of " + to_text(WUE_MAX_FORM_SEGMENTS))
                end
            end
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

    to entries_to_record(entries)
        set wue_record_names to []
        set wue_record_values to []
        for each wue_record_entry in entries
            set wue_record_names to push(wue_record_names, wue_record_entry.key)
            set wue_record_values to push(wue_record_values, wue_record_entry.value)
        end
        set wue_record_result to nothing
        try
            set wue_record_result to collections.namedtuple(wue_record_names, wue_record_values)
        catch wue_record_error
            refuse("cannot build a form record from decoded field names")
        end
        give back wue_record_result
    end

    to form_urlencoded_parse(query)
        if query is nothing then
            give back collections.namedtuple([], [])
        end
        if not is_text(query) then
            refuse("form_urlencoded_parse expects a text query string")
        end

        // Single-pass order-preserving accumulation: hash lookups keep this
        // linear instead of scanning and rebuilding the entry list per pair.
        set wue_parse_values to collections.defaultdict(nothing)
        set wue_parse_seen to collections.defaultdict(no)
        set wue_parse_order to []
        for each wue_parse_pair in form_urlencoded_parse_pairs(query)
            set wue_parse_key to wue_parse_pair[0]
            if collections.get(wue_parse_seen, wue_parse_key).value is no then
                set wue_parse_order to push(wue_parse_order, wue_parse_key)
                set wue_parse_seen to collections.put(wue_parse_seen, wue_parse_key, yes)
            end
            set wue_parse_values to collections.put(wue_parse_values, wue_parse_key, wue_parse_pair[1])
        end
        set wue_parse_entries to []
        for each wue_parse_name in wue_parse_order
            set wue_parse_entries to push(wue_parse_entries, {key: wue_parse_name, value: collections.get(wue_parse_values, wue_parse_name).value})
        end
        give back entries_to_record(wue_parse_entries)
    end

    to add_form_pair(pairs, used_bytes, key, value)
        if length(pairs) >= WUE_MAX_FORM_PAIRS then
            refuse("form build exceeds maximum pair count of " + to_text(WUE_MAX_FORM_PAIRS))
        end
        if not is_form_key(key) then
            refuse("a form key must be text, a number, or nothing")
        end
        if not is_form_value(value) then
            refuse("a form value must be text, a number, a boolean, or nothing")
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
        give back {pairs: push(pairs, wue_pair_text), bytes: wue_pair_new_bytes}
    end

    to add_form_value(pairs, used_bytes, key, value)
        if not is_form_key(key) then
            refuse("a form key must be text, a number, or nothing")
        end
        if is_list(value) then
            set wue_value_state to {pairs: pairs, bytes: used_bytes}
            for each wue_value_item in value
                set wue_value_state to add_form_pair(wue_value_state.pairs, wue_value_state.bytes, key, wue_value_item)
            end
            give back wue_value_state
        end
        give back add_form_pair(pairs, used_bytes, key, value)
    end

    to record_has_field(record, name)
        for each wue_has_field_name in keys(record)
            if wue_has_field_name is name then
                give back yes
            end
        end
        give back no
    end

    to form_urlencoded_build(input)
        if input is nothing then
            give back ""
        end

        set wue_build_state to {pairs: [], bytes: 0}

        if is_record(input) then
            for each wue_build_key in keys(input)
                set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, wue_build_key, collections.field(input, wue_build_key))
            end
            give back text.join(wue_build_state.pairs, "&")
        end

        if is_list(input) then
            for each wue_build_item in input
                if is_record(wue_build_item) then
                    if record_has_field(wue_build_item, "key") is not yes then
                        refuse("a form_urlencoded_build record needs a key field")
                    end
                    set wue_build_item_value to nothing
                    if record_has_field(wue_build_item, "value") is yes then
                        set wue_build_item_value to collections.field(wue_build_item, "value")
                    end
                    set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, collections.field(wue_build_item, "key"), wue_build_item_value)
                else if is_list(wue_build_item) then
                    if length(wue_build_item) is not 2 then
                        refuse("a form_urlencoded_build pair needs exactly a key and a value")
                    end
                    set wue_build_state to add_form_value(wue_build_state.pairs, wue_build_state.bytes, wue_build_item[0], wue_build_item[1])
                else
                    refuse("a form_urlencoded_build list item must be a record or a pair")
                end
            end
            give back text.join(wue_build_state.pairs, "&")
        end

        refuse("form_urlencoded_build expects a record or a list")
        give back ""
    end

    export url_encode_component, url_decode_component, form_urlencoded_parse, form_urlencoded_build, form_urlencoded_parse_pairs, form_encode_component, form_decode_component
end
