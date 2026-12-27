module web_query_string
    to refuse(reason)
        set wqs_refuse_ignored to to_number("web_query_string: " + reason)
        give back wqs_refuse_ignored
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

    to hex_value(character)
        set wqs_hex_digit to text.index_of("0123456789abcdef", lowercase(character))
        if wqs_hex_digit is nothing then
            give back nothing
        end
        give back wqs_hex_digit
    end

    to encode_component(value)
        if not is_text(value) then
            set wqs_encode_text to to_text(value)
        else
            set wqs_encode_text to value
        end
        set wqs_encode_output to ""
        for each wqs_encode_byte in bytes.from_text(wqs_encode_text)
            if is_unreserved(wqs_encode_byte) then
                set wqs_encode_output to wqs_encode_output + bytes.text([wqs_encode_byte])
            else
                set wqs_encode_output to wqs_encode_output + "%" + uppercase(hex.encode([wqs_encode_byte]))
            end
        end
        give back wqs_encode_output
    end

    to percent_decode(value, plus_to_space)
        if not is_text(value) then
            set wqs_decode_text to to_text(value)
        else
            set wqs_decode_text to value
        end
        set wqs_decode_output to []
        set wqs_decode_index to 0
        set wqs_decode_total to length(wqs_decode_text)
        while wqs_decode_index is less than wqs_decode_total
            set wqs_decode_character to text.slice(wqs_decode_text, wqs_decode_index, 1)
            if wqs_decode_character is "+" and plus_to_space then
                set wqs_decode_output to push(wqs_decode_output, 32)
                set wqs_decode_index to wqs_decode_index + 1
            else if wqs_decode_character is "%" then
                if wqs_decode_index + 2 is greater than or equal to wqs_decode_total then
                    refuse("invalid percent-encoding at position " + to_text(wqs_decode_index))
                end
                set wqs_decode_high to hex_value(text.slice(wqs_decode_text, wqs_decode_index + 1, 1))
                set wqs_decode_low to hex_value(text.slice(wqs_decode_text, wqs_decode_index + 2, 1))
                if wqs_decode_high is nothing or wqs_decode_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(wqs_decode_index))
                end
                set wqs_decode_output to push(wqs_decode_output, wqs_decode_high * 16 + wqs_decode_low)
                set wqs_decode_index to wqs_decode_index + 3
            else
                for each wqs_decode_byte in bytes.from_text(wqs_decode_character)
                    set wqs_decode_output to push(wqs_decode_output, wqs_decode_byte)
                end
                set wqs_decode_index to wqs_decode_index + 1
            end
        end
        give back bytes.text(wqs_decode_output)
    end

    to decode_component(value)
        give back percent_decode(value, no)
    end

    to encode_form_component(value)
        if not is_text(value) then
            set wqs_form_text to to_text(value)
        else
            set wqs_form_text to value
        end
        set wqs_form_output to ""
        for each wqs_form_byte in bytes.from_text(wqs_form_text)
            if wqs_form_byte is 32 then
                set wqs_form_output to wqs_form_output + "+"
            else if is_unreserved(wqs_form_byte) then
                set wqs_form_output to wqs_form_output + bytes.text([wqs_form_byte])
            else
                set wqs_form_output to wqs_form_output + "%" + uppercase(hex.encode([wqs_form_byte]))
            end
        end
        give back wqs_form_output
    end

    to encode_query_component(value)
        give back encode_form_component(value)
    end

    to decode_query_component(value)
        give back percent_decode(value, yes)
    end

    to parse_query_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("parse_query expects a text query string")
        end

        set wqs_pairs_text to query
        if starts_with(wqs_pairs_text, "?") then
            set wqs_pairs_text to text.slice(wqs_pairs_text, 1, length(wqs_pairs_text) - 1)
        end
        if wqs_pairs_text is "" then
            give back []
        end

        set wqs_pairs_result to []
        for each wqs_pairs_part in text.split(wqs_pairs_text, "&")
            if wqs_pairs_part is not "" then
                set wqs_pairs_equals to text.index_of(wqs_pairs_part, "=")
                if wqs_pairs_equals is nothing then
                    set wqs_pairs_key to percent_decode(wqs_pairs_part, yes)
                    set wqs_pairs_value to ""
                else
                    set wqs_pairs_key to percent_decode(text.slice(wqs_pairs_part, 0, wqs_pairs_equals), yes)
                    set wqs_pairs_value to percent_decode(text.slice(wqs_pairs_part, wqs_pairs_equals + 1, length(wqs_pairs_part) - wqs_pairs_equals - 1), yes)
                end
                set wqs_pairs_result to push(wqs_pairs_result, [wqs_pairs_key, wqs_pairs_value])
            end
        end
        give back wqs_pairs_result
    end

    to put_entry(entries, key, value)
        set wqs_put_result to []
        set wqs_put_found to no
        for each wqs_put_entry in entries
            if wqs_put_entry.key is key then
                set wqs_put_result to push(wqs_put_result, {key: key, value: value})
                set wqs_put_found to yes
            else
                set wqs_put_result to push(wqs_put_result, wqs_put_entry)
            end
        end
        if wqs_put_found is no then
            set wqs_put_result to push(wqs_put_result, {key: key, value: value})
        end
        give back wqs_put_result
    end

    to entries_to_record(entries)
        set wqs_record_names to []
        set wqs_record_values to []
        for each wqs_record_entry in entries
            set wqs_record_names to push(wqs_record_names, wqs_record_entry.key)
            set wqs_record_values to push(wqs_record_values, wqs_record_entry.value)
        end
        give back collections.namedtuple(wqs_record_names, wqs_record_values)
    end

    to parse_query(query)
        if query is nothing then
            give back collections.namedtuple([], [])
        end
        if not is_text(query) then
            refuse("parse_query expects a text query string")
        end

        set wqs_parse_entries to []
        for each wqs_parse_pair in parse_query_pairs(query)
            set wqs_parse_entries to put_entry(wqs_parse_entries, wqs_parse_pair[0], wqs_parse_pair[1])
        end
        give back entries_to_record(wqs_parse_entries)
    end

    to add_query_pair(pairs, key, value)
        set wqs_pair_encoded_key to encode_form_component(to_text(key))
        if value is nothing then
            give back push(pairs, wqs_pair_encoded_key + "=")
        end
        give back push(pairs, wqs_pair_encoded_key + "=" + encode_form_component(to_text(value)))
    end

    to add_query_value(pairs, key, value)
        if is_list(value) then
            set wqs_value_result to pairs
            for each wqs_value_item in value
                set wqs_value_result to add_query_pair(wqs_value_result, key, wqs_value_item)
            end
            give back wqs_value_result
        end
        give back add_query_pair(pairs, key, value)
    end

    to build_query(input)
        if input is nothing then
            give back ""
        end

        set wqs_build_pairs to []

        if is_record(input) then
            for each wqs_build_key in keys(input)
                set wqs_build_pairs to add_query_value(wqs_build_pairs, wqs_build_key, collections.field(input, wqs_build_key))
            end
            give back text.join(wqs_build_pairs, "&")
        end

        if is_list(input) then
            for each wqs_build_item in input
                if is_record(wqs_build_item) then
                    if wqs_build_item.key is nothing then
                        refuse("a build_query record needs a key field")
                    end
                    set wqs_build_pairs to add_query_value(wqs_build_pairs, wqs_build_item.key, wqs_build_item.value)
                else if is_list(wqs_build_item) then
                    if length(wqs_build_item) is less than 2 then
                        refuse("a build_query pair needs a key and a value")
                    end
                    set wqs_build_pairs to add_query_value(wqs_build_pairs, wqs_build_item[0], wqs_build_item[1])
                else
                    refuse("a build_query list item must be a record or a pair")
                end
            end
            give back text.join(wqs_build_pairs, "&")
        end

        refuse("build_query expects a record or a list")
        give back ""
    end

    to is_pair_item(item)
        if is_record(item) then
            if "key" is in keys(item) then
                give back yes
            end
            give back no
        end
        if is_list(item) then
            if length(item) is greater than or equal to 2 then
                give back yes
            end
        end
        give back no
    end

    to is_collection_item(item)
        if is_text(item) then
            give back yes
        end
        if is_record(item) then
            if "key" is in keys(item) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to collection_entries(value)
        if value is nothing then
            give back []
        end
        if is_text(value) then
            set wqs_entries_result to []
            for each wqs_entries_pair in parse_query_pairs(value)
                set wqs_entries_result to push(wqs_entries_result, {key: wqs_entries_pair[0], value: wqs_entries_pair[1]})
            end
            give back wqs_entries_result
        end
        if is_record(value) then
            set wqs_entries_result to []
            for each wqs_entries_key in keys(value)
                set wqs_entries_result to push(wqs_entries_result, {key: wqs_entries_key, value: collections.field(value, wqs_entries_key)})
            end
            give back wqs_entries_result
        end
        if is_list(value) then
            set wqs_entries_result to []
            for each wqs_entries_item in value
                if is_record(wqs_entries_item) then
                    set wqs_entries_result to push(wqs_entries_result, {key: wqs_entries_item.key, value: wqs_entries_item.value})
                else if is_list(wqs_entries_item) then
                    if length(wqs_entries_item) is less than 2 then
                        refuse("a merge_params pair needs a key and a value")
                    end
                    set wqs_entries_result to push(wqs_entries_result, {key: wqs_entries_item[0], value: wqs_entries_item[1]})
                else
                    refuse("a merge_params list item must be a record or a pair")
                end
            end
            give back wqs_entries_result
        end
        refuse("merge_params expects a record, a pair list, a list of collections, or a query string")
        give back []
    end

    to collection_pairs(value)
        if is_list(value) then
            set wqs_collection_all_pairs to yes
            set wqs_collection_all_collections to yes
            for each wqs_collection_item in value
                if not is_pair_item(wqs_collection_item) then
                    set wqs_collection_all_pairs to no
                end
                if not is_collection_item(wqs_collection_item) then
                    set wqs_collection_all_collections to no
                end
            end
            if wqs_collection_all_collections and not wqs_collection_all_pairs then
                set wqs_collection_merged to []
                for each wqs_collection_item in value
                    set wqs_collection_item_entries to collection_entries(wqs_collection_item)
                    for each wqs_collection_item_entry in wqs_collection_item_entries
                        set wqs_collection_merged to put_entry(wqs_collection_merged, wqs_collection_item_entry.key, wqs_collection_item_entry.value)
                    end
                end
                give back wqs_collection_merged
            end
        end
        give back collection_entries(value)
    end

    to merge_params(base, overlay)
        set wqs_merge_entries to []
        for each wqs_merge_entry in collection_pairs(base)
            set wqs_merge_entries to put_entry(wqs_merge_entries, wqs_merge_entry.key, wqs_merge_entry.value)
        end
        for each wqs_merge_entry in collection_pairs(overlay)
            set wqs_merge_entries to put_entry(wqs_merge_entries, wqs_merge_entry.key, wqs_merge_entry.value)
        end
        give back entries_to_record(wqs_merge_entries)
    end

    export parse_query, parse_query_pairs, build_query, encode_component, decode_component, encode_query_component, decode_query_component, merge_params
end
