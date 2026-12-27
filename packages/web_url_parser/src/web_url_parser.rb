// web_url_parser - a pure Redblue URL and query-string parser and builder.
//
// The public surface is parse, encode_query, decode_query, resolve and format.
// Parsed URLs are ordinary records whose fields are the URL components.
//
// Redblue assignment searches the live scopes for a binding before it writes
// one, so every non-parameter local below carries a function-specific prefix.
// That keeps a helper's write from landing in a caller's same-named variable.

module web_url_parser
    // Raise a catchable runtime failure that carries the given reason.
    //
    // Redblue has no raise statement, so the failure is produced by asking
    // to_number to read a text that is deliberately not a number. The reason
    // is part of the message, which keeps the refusal readable.
    to refuse(reason)
        set wup_refuse_ignored to to_number("web_url_parser: " + reason)
        give back wup_refuse_ignored
    end

    to is_letter(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set wup_digits_index to 0
        while wup_digits_index is less than length(value)
            if not is_digit(text.slice(value, wup_digits_index, 1)) then
                give back no
            end
            set wup_digits_index to wup_digits_index + 1
        end
        give back yes
    end

    to is_scheme(value)
        if value is "" then
            give back no
        end
        if not is_letter(text.slice(value, 0, 1)) then
            give back no
        end
        set wup_scheme_index to 1
        while wup_scheme_index is less than length(value)
            set wup_scheme_character to text.slice(value, wup_scheme_index, 1)
            if not (is_letter(wup_scheme_character) or is_digit(wup_scheme_character) or wup_scheme_character is "+" or wup_scheme_character is "-" or wup_scheme_character is ".") then
                give back no
            end
            set wup_scheme_index to wup_scheme_index + 1
        end
        give back yes
    end

    to remove_last_segment(value)
        set wup_last_slash to text.last_index_of(value, "/")
        if wup_last_slash is nothing then
            give back ""
        end
        give back text.slice(value, 0, wup_last_slash)
    end

    // RFC 3986 section 5.2.4: remove "." and ".." path segments.
    to remove_dot_segments(path)
        set wup_dots_input to path
        set wup_dots_output to ""
        while length(wup_dots_input) is greater than 0
            if starts_with(wup_dots_input, "../") then
                set wup_dots_input to text.slice(wup_dots_input, 3, length(wup_dots_input) - 3)
            else if starts_with(wup_dots_input, "./") then
                set wup_dots_input to text.slice(wup_dots_input, 2, length(wup_dots_input) - 2)
            else if starts_with(wup_dots_input, "/./") then
                set wup_dots_input to "/" + text.slice(wup_dots_input, 3, length(wup_dots_input) - 3)
            else if wup_dots_input is "/." then
                set wup_dots_input to "/"
            else if starts_with(wup_dots_input, "/../") then
                set wup_dots_input to "/" + text.slice(wup_dots_input, 4, length(wup_dots_input) - 4)
                set wup_dots_output to remove_last_segment(wup_dots_output)
            else if wup_dots_input is "/.." then
                set wup_dots_input to "/"
                set wup_dots_output to remove_last_segment(wup_dots_output)
            else if wup_dots_input is "." or wup_dots_input is ".." then
                set wup_dots_input to ""
            else
                set wup_dots_first to ""
                if starts_with(wup_dots_input, "/") then
                    set wup_dots_rest to text.slice(wup_dots_input, 1, length(wup_dots_input) - 1)
                    set wup_dots_slash to text.index_of(wup_dots_rest, "/")
                    if wup_dots_slash is nothing then
                        set wup_dots_first to wup_dots_input
                        set wup_dots_input to ""
                    else
                        set wup_dots_first to text.slice(wup_dots_input, 0, wup_dots_slash + 1)
                        set wup_dots_input to text.slice(wup_dots_input, wup_dots_slash + 1, length(wup_dots_input) - wup_dots_slash - 1)
                    end
                else
                    set wup_dots_slash to text.index_of(wup_dots_input, "/")
                    if wup_dots_slash is nothing then
                        set wup_dots_first to wup_dots_input
                        set wup_dots_input to ""
                    else
                        set wup_dots_first to text.slice(wup_dots_input, 0, wup_dots_slash)
                        set wup_dots_input to text.slice(wup_dots_input, wup_dots_slash, length(wup_dots_input) - wup_dots_slash)
                    end
                end
                set wup_dots_output to wup_dots_output + wup_dots_first
            end
        end
        give back wup_dots_output
    end

    to parse_port(value)
        if value is "" then
            give back nothing
        end
        if not is_all_digits(value) then
            refuse("invalid port '" + value + "'")
        end
        set wup_port_number to to_number(value)
        if wup_port_number is less than 0 or wup_port_number is greater than 65535 then
            refuse("port " + value + " is outside 0 to 65535")
        end
        give back wup_port_number
    end

    to parse_authority(authority)
        set wup_auth_userinfo to nothing
        set wup_auth_hostport to authority
        set wup_auth_at to text.last_index_of(authority, "@")
        if wup_auth_at is not nothing then
            set wup_auth_userinfo to text.slice(authority, 0, wup_auth_at)
            set wup_auth_hostport to text.slice(authority, wup_auth_at + 1, length(authority) - wup_auth_at - 1)
        end

        set wup_auth_username to nothing
        set wup_auth_password to nothing
        if wup_auth_userinfo is not nothing then
            set wup_auth_colon to text.index_of(wup_auth_userinfo, ":")
            if wup_auth_colon is nothing then
                set wup_auth_username to wup_auth_userinfo
            else
                set wup_auth_username to text.slice(wup_auth_userinfo, 0, wup_auth_colon)
                set wup_auth_password to text.slice(wup_auth_userinfo, wup_auth_colon + 1, length(wup_auth_userinfo) - wup_auth_colon - 1)
            end
        end

        set wup_auth_host to ""
        set wup_auth_port to nothing
        if starts_with(wup_auth_hostport, "[") then
            set wup_auth_close to text.index_of(wup_auth_hostport, "]")
            if wup_auth_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set wup_auth_host to text.slice(wup_auth_hostport, 0, wup_auth_close + 1)
            set wup_auth_rest to text.slice(wup_auth_hostport, wup_auth_close + 1, length(wup_auth_hostport) - wup_auth_close - 1)
            if wup_auth_rest is not "" then
                if not starts_with(wup_auth_rest, ":") then
                    refuse("unexpected text after an IPv6 host")
                end
                set wup_auth_port to parse_port(text.slice(wup_auth_rest, 1, length(wup_auth_rest) - 1))
            end
        else
            set wup_auth_colon to text.last_index_of(wup_auth_hostport, ":")
            if wup_auth_colon is nothing then
                set wup_auth_host to wup_auth_hostport
            else
                set wup_auth_maybe_host to text.slice(wup_auth_hostport, 0, wup_auth_colon)
                set wup_auth_maybe_port to text.slice(wup_auth_hostport, wup_auth_colon + 1, length(wup_auth_hostport) - wup_auth_colon - 1)
                if wup_auth_maybe_port is "" then
                    set wup_auth_host to wup_auth_maybe_host
                else if is_all_digits(wup_auth_maybe_port) then
                    set wup_auth_host to wup_auth_maybe_host
                    set wup_auth_port to parse_port(wup_auth_maybe_port)
                else
                    refuse("invalid port '" + wup_auth_maybe_port + "'")
                end
            end
        end

        give back {
            username: wup_auth_username,
            password: wup_auth_password,
            host: lowercase(wup_auth_host),
            port: wup_auth_port
        }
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

    to encode_component(value, space_as_plus)
        set wup_component_output to ""
        for each wup_component_byte in bytes.from_text(value)
            if wup_component_byte is 32 and space_as_plus then
                set wup_component_output to wup_component_output + "+"
            else if is_unreserved(wup_component_byte) then
                set wup_component_output to wup_component_output + bytes.text([wup_component_byte])
            else
                set wup_component_output to wup_component_output + "%" + uppercase(hex.encode([wup_component_byte]))
            end
        end
        give back wup_component_output
    end

    to add_query_pair(pairs, key, value)
        set wup_pair_encoded_key to encode_component(to_text(key), yes)
        if value is nothing then
            give back push(pairs, wup_pair_encoded_key + "=")
        end
        give back push(pairs, wup_pair_encoded_key + "=" + encode_component(to_text(value), yes))
    end

    to add_query_value(pairs, key, value)
        if is_list(value) then
            set wup_value_result to pairs
            for each wup_value_item in value
                set wup_value_result to add_query_pair(wup_value_result, key, wup_value_item)
            end
            give back wup_value_result
        end
        give back add_query_pair(pairs, key, value)
    end

    to encode_query(input)
        if input is nothing then
            give back ""
        end

        set wup_encode_pairs to []

        if is_record(input) then
            for each wup_encode_key in keys(input)
                set wup_encode_pairs to add_query_value(wup_encode_pairs, wup_encode_key, collections.field(input, wup_encode_key))
            end
            give back text.join(wup_encode_pairs, "&")
        end

        if is_list(input) then
            for each wup_encode_item in input
                if is_record(wup_encode_item) then
                    if wup_encode_item.key is nothing then
                        refuse("an encode_query record needs a key field")
                    end
                    set wup_encode_pairs to add_query_value(wup_encode_pairs, wup_encode_item.key, wup_encode_item.value)
                else if is_list(wup_encode_item) then
                    if length(wup_encode_item) is less than 2 then
                        refuse("an encode_query pair needs a key and a value")
                    end
                    set wup_encode_pairs to add_query_value(wup_encode_pairs, wup_encode_item[0], wup_encode_item[1])
                else
                    refuse("an encode_query list item must be a record or a pair")
                end
            end
            give back text.join(wup_encode_pairs, "&")
        end

        refuse("encode_query expects a record or a list")
        give back ""
    end

    to format(parts)
        if not is_record(parts) then
            refuse("format expects a URL record")
        end

        set wup_fmt_scheme to parts.scheme
        set wup_fmt_username to parts.username
        set wup_fmt_password to parts.password
        set wup_fmt_host to parts.host
        set wup_fmt_port to parts.port
        set wup_fmt_path to parts.path
        set wup_fmt_query to parts.query
        set wup_fmt_fragment to parts.fragment

        set wup_fmt_output to ""

        if wup_fmt_scheme is not nothing and to_text(wup_fmt_scheme) is not "" then
            set wup_fmt_output to wup_fmt_output + lowercase(to_text(wup_fmt_scheme)) + ":"
        end

        if wup_fmt_host is not nothing then
            set wup_fmt_output to wup_fmt_output + "//"
            if wup_fmt_username is not nothing then
                set wup_fmt_output to wup_fmt_output + to_text(wup_fmt_username)
                if wup_fmt_password is not nothing then
                    set wup_fmt_output to wup_fmt_output + ":" + to_text(wup_fmt_password)
                end
                set wup_fmt_output to wup_fmt_output + "@"
            end
            set wup_fmt_output to wup_fmt_output + to_text(wup_fmt_host)
            if wup_fmt_port is not nothing then
                set wup_fmt_output to wup_fmt_output + ":" + to_text(wup_fmt_port)
            end
        end

        if wup_fmt_path is not nothing then
            set wup_fmt_output to wup_fmt_output + to_text(wup_fmt_path)
        end

        if wup_fmt_query is not nothing then
            if is_record(wup_fmt_query) or is_list(wup_fmt_query) then
                set wup_fmt_output to wup_fmt_output + "?" + encode_query(wup_fmt_query)
            else
                set wup_fmt_output to wup_fmt_output + "?" + to_text(wup_fmt_query)
            end
        end

        if wup_fmt_fragment is not nothing then
            set wup_fmt_output to wup_fmt_output + "#" + to_text(wup_fmt_fragment)
        end

        give back wup_fmt_output
    end

    to parse(raw)
        if not is_text(raw) then
            refuse("parse expects a text URL")
        end

        set wup_parse_url to trim(raw)

        set wup_parse_fragment to nothing
        set wup_parse_hash_at to text.index_of(wup_parse_url, "#")
        if wup_parse_hash_at is not nothing then
            set wup_parse_fragment to text.slice(wup_parse_url, wup_parse_hash_at + 1, length(wup_parse_url) - wup_parse_hash_at - 1)
            set wup_parse_url to text.slice(wup_parse_url, 0, wup_parse_hash_at)
        end

        set wup_parse_query to nothing
        set wup_parse_question_at to text.index_of(wup_parse_url, "?")
        if wup_parse_question_at is not nothing then
            set wup_parse_query to text.slice(wup_parse_url, wup_parse_question_at + 1, length(wup_parse_url) - wup_parse_question_at - 1)
            set wup_parse_url to text.slice(wup_parse_url, 0, wup_parse_question_at)
        end

        set wup_parse_scheme to nothing
        set wup_parse_colon_at to text.index_of(wup_parse_url, ":")
        if wup_parse_colon_at is not nothing then
            set wup_parse_possible_scheme to text.slice(wup_parse_url, 0, wup_parse_colon_at)
            if is_scheme(wup_parse_possible_scheme) then
                set wup_parse_scheme to lowercase(wup_parse_possible_scheme)
                set wup_parse_url to text.slice(wup_parse_url, wup_parse_colon_at + 1, length(wup_parse_url) - wup_parse_colon_at - 1)
            end
        end

        set wup_parse_username to nothing
        set wup_parse_password to nothing
        set wup_parse_host to nothing
        set wup_parse_port to nothing

        if starts_with(wup_parse_url, "//") then
            set wup_parse_after to text.slice(wup_parse_url, 2, length(wup_parse_url) - 2)
            set wup_parse_slash_at to text.index_of(wup_parse_after, "/")
            if wup_parse_slash_at is nothing then
                set wup_parse_authority to wup_parse_after
                set wup_parse_url to ""
            else
                set wup_parse_authority to text.slice(wup_parse_after, 0, wup_parse_slash_at)
                set wup_parse_url to text.slice(wup_parse_after, wup_parse_slash_at, length(wup_parse_after) - wup_parse_slash_at)
            end
            set wup_parse_authority_parts to parse_authority(wup_parse_authority)
            set wup_parse_username to wup_parse_authority_parts.username
            set wup_parse_password to wup_parse_authority_parts.password
            set wup_parse_host to wup_parse_authority_parts.host
            set wup_parse_port to wup_parse_authority_parts.port
        end

        set wup_parse_path to wup_parse_url
        set wup_parse_result to {
            scheme: wup_parse_scheme,
            username: wup_parse_username,
            password: wup_parse_password,
            host: wup_parse_host,
            port: wup_parse_port,
            path: wup_parse_path,
            query: wup_parse_query,
            fragment: wup_parse_fragment,
            href: ""
        }
        set wup_parse_result.href to format(wup_parse_result)
        give back wup_parse_result
    end

    to hex_value(character)
        set wup_hex_digit to text.index_of("0123456789abcdef", lowercase(character))
        if wup_hex_digit is nothing then
            give back nothing
        end
        give back wup_hex_digit
    end

    to percent_decode(value, plus_to_space)
        set wup_decode_output to []
        set wup_decode_index to 0
        set wup_decode_total to length(value)
        while wup_decode_index is less than wup_decode_total
            set wup_decode_character to text.slice(value, wup_decode_index, 1)
            if wup_decode_character is "+" and plus_to_space then
                set wup_decode_output to push(wup_decode_output, 32)
                set wup_decode_index to wup_decode_index + 1
            else if wup_decode_character is "%" then
                if wup_decode_index + 2 is greater than or equal to wup_decode_total then
                    refuse("invalid percent-encoding at position " + to_text(wup_decode_index))
                end
                set wup_decode_high to hex_value(text.slice(value, wup_decode_index + 1, 1))
                set wup_decode_low to hex_value(text.slice(value, wup_decode_index + 2, 1))
                if wup_decode_high is nothing or wup_decode_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(wup_decode_index))
                end
                set wup_decode_output to push(wup_decode_output, wup_decode_high * 16 + wup_decode_low)
                set wup_decode_index to wup_decode_index + 3
            else
                for each wup_decode_byte in bytes.from_text(wup_decode_character)
                    set wup_decode_output to push(wup_decode_output, wup_decode_byte)
                end
                set wup_decode_index to wup_decode_index + 1
            end
        end
        give back bytes.text(wup_decode_output)
    end

    to decode_query(query)
        if query is nothing then
            give back collections.namedtuple([], [])
        end
        if not is_text(query) then
            refuse("decode_query expects a text query string")
        end
        if query is "" then
            give back collections.namedtuple([], [])
        end

        set wup_query_entries to collections.defaultdict("")
        for each wup_query_part in text.split(query, "&")
            if wup_query_part is not "" then
                set wup_query_equals_at to text.index_of(wup_query_part, "=")
                if wup_query_equals_at is nothing then
                    set wup_query_key to percent_decode(wup_query_part, yes)
                    set wup_query_value to ""
                else
                    set wup_query_key to percent_decode(text.slice(wup_query_part, 0, wup_query_equals_at), yes)
                    set wup_query_value to percent_decode(text.slice(wup_query_part, wup_query_equals_at + 1, length(wup_query_part) - wup_query_equals_at - 1), yes)
                end
                set wup_query_entries to collections.put(wup_query_entries, wup_query_key, wup_query_value)
            end
        end

        set wup_query_names to []
        set wup_query_values to []
        for each wup_query_entry in wup_query_entries.entries
            set wup_query_names to push(wup_query_names, wup_query_entry[0])
            set wup_query_values to push(wup_query_values, wup_query_entry[1])
        end
        give back collections.namedtuple(wup_query_names, wup_query_values)
    end

    to merge_path(base, reference_path)
        if base.host is not nothing and base.path is "" then
            give back "/" + reference_path
        end
        set wup_merge_slash to text.last_index_of(base.path, "/")
        if wup_merge_slash is nothing then
            give back reference_path
        end
        give back text.slice(base.path, 0, wup_merge_slash + 1) + reference_path
    end

    to resolve(base_text, reference_text)
        set wup_resolve_base to parse(base_text)
        set wup_resolve_reference to parse(reference_text)

        if wup_resolve_base.scheme is nothing then
            refuse("resolve needs an absolute base URL")
        end

        if wup_resolve_reference.scheme is not nothing then
            if wup_resolve_reference.host is not nothing then
                set wup_resolve_reference.path to remove_dot_segments(wup_resolve_reference.path)
            end
            give back format(wup_resolve_reference)
        end

        set wup_resolve_result to {
            scheme: wup_resolve_base.scheme,
            username: wup_resolve_base.username,
            password: wup_resolve_base.password,
            host: wup_resolve_base.host,
            port: wup_resolve_base.port,
            path: wup_resolve_base.path,
            query: wup_resolve_base.query,
            fragment: wup_resolve_reference.fragment,
            href: ""
        }

        if wup_resolve_reference.host is not nothing then
            set wup_resolve_result.username to wup_resolve_reference.username
            set wup_resolve_result.password to wup_resolve_reference.password
            set wup_resolve_result.host to wup_resolve_reference.host
            set wup_resolve_result.port to wup_resolve_reference.port
            set wup_resolve_result.path to remove_dot_segments(wup_resolve_reference.path)
            set wup_resolve_result.query to wup_resolve_reference.query
        else
            if wup_resolve_reference.path is "" then
                if wup_resolve_reference.query is not nothing then
                    set wup_resolve_result.query to wup_resolve_reference.query
                end
            else
                if starts_with(wup_resolve_reference.path, "/") then
                    set wup_resolve_result.path to remove_dot_segments(wup_resolve_reference.path)
                else
                    set wup_resolve_result.path to remove_dot_segments(merge_path(wup_resolve_base, wup_resolve_reference.path))
                end
                set wup_resolve_result.query to wup_resolve_reference.query
            end
        end

        give back format(wup_resolve_result)
    end

    export parse, encode_query, decode_query, resolve, format
end
