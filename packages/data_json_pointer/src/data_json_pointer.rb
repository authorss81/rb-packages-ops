// data_json_pointer - a pure Redblue RFC 6901 JSON Pointer toolkit.
//
// The public surface is parse_json_pointer, resolve_json_pointer, and
// escape_pointer_token. A document is an already-decoded Redblue value: a
// record for JSON objects, a list for JSON arrays, and scalars for JSON
// primitives.

module data_json_pointer
    to _djp_refuse(reason)
        assert(no, "data_json_pointer: " + reason)
        give back nothing
    end

    to _djp_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to _djp_valid_escape(token)
        set djp_escape_position to 0
        while djp_escape_position is less than length(token)
            if text.slice(token, djp_escape_position, 1) is "~" then
                if djp_escape_position + 1 is greater than or equal to length(token) then
                    give back no
                end
                set djp_escape_next to text.slice(token, djp_escape_position + 1, 1)
                if djp_escape_next is not "0" then
                    if djp_escape_next is not "1" then
                        give back no
                    end
                end
                set djp_escape_position to djp_escape_position + 2
            else
                set djp_escape_position to djp_escape_position + 1
            end
        end
        give back yes
    end

    to _djp_decode_token(token)
        if not _djp_valid_escape(token) then
            _djp_refuse("invalid escape sequence in token '" + token + "'")
        end
        set djp_decoded_token to text.replace(token, "~1", "/")
        set djp_decoded_token to text.replace(djp_decoded_token, "~0", "~")
        give back djp_decoded_token
    end

    to _djp_is_array_index(token)
        if token is "" then
            give back no
        end
        if token is "-" then
            give back no
        end
        if length(token) is greater than 1 then
            if starts_with(token, "0") then
                give back no
            end
        end
        set djp_index_position to 0
        while djp_index_position is less than length(token)
            if not _djp_is_digit(text.slice(token, djp_index_position, 1)) then
                give back no
            end
            set djp_index_position to djp_index_position + 1
        end
        give back yes
    end

    to _djp_resolve_tokens(document, tokens)
        set djp_current to document
        set djp_token_position to 0
        while djp_token_position is less than length(tokens)
            set djp_token to tokens[djp_token_position]
            if not is_text(djp_token) then
                _djp_refuse("token at position " + to_text(djp_token_position) + " must be text")
            end
            if is_record(djp_current) then
                if not (djp_token is in keys(djp_current)) then
                    _djp_refuse("record has no key '" + djp_token + "'")
                end
                set djp_current to collections.field(djp_current, djp_token)
            else if is_list(djp_current) then
                if djp_token is "-" then
                    _djp_refuse("'-' does not reference an existing array element")
                end
                if not _djp_is_array_index(djp_token) then
                    _djp_refuse("'" + djp_token + "' is not a valid array index")
                end
                set djp_array_index to to_number(djp_token)
                if djp_array_index is greater than or equal to length(djp_current) then
                    _djp_refuse("array index " + djp_token + " is out of range")
                end
                set djp_current to djp_current[djp_array_index]
            else
                _djp_refuse("cannot descend into " + type_of(djp_current) + " with token '" + djp_token + "'")
            end
            set djp_token_position to djp_token_position + 1
        end
        give back djp_current
    end

    to escape_pointer_token(token)
        if not is_text(token) then
            _djp_refuse("token must be text")
        end
        set djp_escaped_token to text.replace(token, "~", "~0")
        set djp_escaped_token to text.replace(djp_escaped_token, "/", "~1")
        give back djp_escaped_token
    end

    to parse_json_pointer(pointer)
        if not is_text(pointer) then
            _djp_refuse("pointer must be text")
        end
        if pointer is "" then
            give back []
        end
        if not starts_with(pointer, "/") then
            _djp_refuse("pointer must be empty or start with '/'")
        end
        set djp_pointer_parts to text.split(pointer, "/")
        set djp_pointer_tokens to []
        set djp_pointer_position to 1
        while djp_pointer_position is less than length(djp_pointer_parts)
            set djp_pointer_part to djp_pointer_parts[djp_pointer_position]
            set djp_pointer_tokens to push(djp_pointer_tokens, _djp_decode_token(djp_pointer_part))
            set djp_pointer_position to djp_pointer_position + 1
        end
        give back djp_pointer_tokens
    end

    to resolve_json_pointer(document, pointer)
        if is_list(pointer) then
            give back _djp_resolve_tokens(document, pointer)
        end
        give back _djp_resolve_tokens(document, parse_json_pointer(pointer))
    end

    export all
end
