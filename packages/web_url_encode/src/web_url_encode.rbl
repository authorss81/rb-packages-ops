// web_url_encode - pure Redblue URL component and form-urlencoded codec.
//
// Public functions:
//   url_encode_component     RFC 3986 component percent-encoding
//   url_decode_component     percent-decoding with literal '+'
//   form_urlencoded_parse    application/x-www-form-urlencoded parser
//   form_urlencoded_build    application/x-www-form-urlencoded builder
//
// Extra helpers expose the same battle-tested form component codec used by the
// parser and builder. Invalid percent escapes and malformed builder input raise
// a catchable Redblue runtime error.
//
// Redblue assignment searches live scopes for a binding before it writes one,
// so every local below carries a function-specific `wue_` prefix. This keeps a
// helper write from landing in a caller's same-named variable.

module web_url_encode
    to refuse(reason)
        assert(no, "web_url_encode: " + reason)
        give back nothing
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

    to hex_value(character)
        set wue_hex_digit to text.index_of("0123456789abcdef", lowercase(character))
        if wue_hex_digit is nothing then
            give back nothing
        end
        give back wue_hex_digit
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
        if not is_text(value) then
            set wue_encode_text to to_text(value)
        else
            set wue_encode_text to value
        end
        set wue_encode_bytes to nothing
        try
            set wue_encode_bytes to bytes.from_text(wue_encode_text)
        catch error
            refuse("input text is not valid UTF-8")
        end
        set wue_encode_parts to []
        for each wue_encode_byte in wue_encode_bytes
            if wue_encode_byte is 32 and space_as_plus then
                set wue_encode_parts to push(wue_encode_parts, "+")
            else if is_unreserved(wue_encode_byte) then
                set wue_encode_parts to push(wue_encode_parts, bytes.text([wue_encode_byte]))
            else
                set wue_encode_parts to push(wue_encode_parts, "%" + uppercase(hex.encode([wue_encode_byte])))
            end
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
            set wue_decode_text to to_text(value)
        else
            set wue_decode_text to value
        end
        set wue_decode_bytes to nothing
        try
            set wue_decode_bytes to bytes.from_text(wue_decode_text)
        catch error
            refuse("input text is not valid UTF-8")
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
                    refuse("invalid percent-encoding at position " + to_text(wue_decode_index))
                end
                set wue_decode_high to hex_value_byte(wue_decode_bytes[wue_decode_index + 1])
                set wue_decode_low to hex_value_byte(wue_decode_bytes[wue_decode_index + 2])
                if wue_decode_high is nothing or wue_decode_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(wue_decode_index))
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
        catch error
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
        if starts_with(wue_pairs_text, "?") then
            set wue_pairs_text to text.slice(wue_pairs_text, 1, length(wue_pairs_text) - 1)
        end
        if wue_pairs_text is "" then
            give back []
        end

        set wue_pairs_result to []
        for each wue_pairs_part in text.split(wue_pairs_text, "&")
            if wue_pairs_part is not "" then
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

    to put_entry(entries, key, value)
        set wue_put_result to []
        set wue_put_found to no
        for each wue_put_entry in entries
            if wue_put_entry.key is key then
                set wue_put_result to push(wue_put_result, {key: key, value: value})
                set wue_put_found to yes
            else
                set wue_put_result to push(wue_put_result, wue_put_entry)
            end
        end
        if wue_put_found is no then
            set wue_put_result to push(wue_put_result, {key: key, value: value})
        end
        give back wue_put_result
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
        catch error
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

        set wue_parse_entries to []
        for each wue_parse_pair in form_urlencoded_parse_pairs(query)
            set wue_parse_entries to put_entry(wue_parse_entries, wue_parse_pair[0], wue_parse_pair[1])
        end
        give back entries_to_record(wue_parse_entries)
    end

    to add_form_pair(pairs, key, value)
        if not is_form_key(key) then
            refuse("a form key must be text, a number, or nothing")
        end
        if not is_form_value(value) then
            refuse("a form value must be text, a number, a boolean, or nothing")
        end
        set wue_pair_encoded_key to form_encode_component(to_text(key))
        if value is nothing then
            give back push(pairs, wue_pair_encoded_key + "=")
        end
        give back push(pairs, wue_pair_encoded_key + "=" + form_encode_component(to_text(value)))
    end

    to add_form_value(pairs, key, value)
        if is_list(value) then
            set wue_value_result to pairs
            for each wue_value_item in value
                set wue_value_result to add_form_pair(wue_value_result, key, wue_value_item)
            end
            give back wue_value_result
        end
        give back add_form_pair(pairs, key, value)
    end

    to form_urlencoded_build(input)
        if input is nothing then
            give back ""
        end

        set wue_build_pairs to []

        if is_record(input) then
            for each wue_build_key in keys(input)
                set wue_build_pairs to add_form_value(wue_build_pairs, wue_build_key, collections.field(input, wue_build_key))
            end
            give back text.join(wue_build_pairs, "&")
        end

        if is_list(input) then
            for each wue_build_item in input
                if is_record(wue_build_item) then
                    if wue_build_item.key is nothing then
                        refuse("a form_urlencoded_build record needs a key field")
                    end
                    set wue_build_pairs to add_form_value(wue_build_pairs, wue_build_item.key, wue_build_item.value)
                else if is_list(wue_build_item) then
                    if length(wue_build_item) is not 2 then
                        refuse("a form_urlencoded_build pair needs exactly a key and a value")
                    end
                    set wue_build_pairs to add_form_value(wue_build_pairs, wue_build_item[0], wue_build_item[1])
                else
                    refuse("a form_urlencoded_build list item must be a record or a pair")
                end
            end
            give back text.join(wue_build_pairs, "&")
        end

        refuse("form_urlencoded_build expects a record or a list")
        give back ""
    end

    export url_encode_component, url_decode_component, form_urlencoded_parse, form_urlencoded_build, form_urlencoded_parse_pairs, form_encode_component, form_decode_component
end
