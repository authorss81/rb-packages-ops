// web_cookie_parse - pure Redblue HTTP Cookie and Set-Cookie parsing.
//
// The public surface covers both directions of the HTTP cookie wire format:
// parse_cookie_header reads a request Cookie header into a name/value record,
// serialize_cookie builds a response Set-Cookie value, parse_set_cookie reads a
// response header into a cookie record with its attributes, and
// cookie_attributes extracts only the attribute record.
//
// Redblue assignment searches the live scopes for a binding before it writes
// one, so every non-parameter local below carries a function-specific prefix.
module web_cookie_parse
    export parse_cookie_header, serialize_cookie, parse_set_cookie, cookie_attributes, format_set_cookie, get_cookie_value
    // Bounds checked before any per-character scan so untrusted headers cannot
    // trigger quadratic work or exhaust the interpreter step budget.
    set wcp_max_header_length to 131072
    set wcp_max_cookie_count to 32768
    set wcp_max_attribute_count to 1024
    set wcp_max_name_length to 1024
    set wcp_max_value_length to 65536
    set wcp_max_attribute_length to 16384
    set wcp_max_attribute_name_length to 1024
    // A list of headers is one logical message. The byte budget is shared by
    // every list/record entry so a caller cannot smuggle gigabytes of text
    // through many individually small values. The scan budget bounds loops
    // that only count accepted entries, so junk cannot force a full walk.
    set wcp_max_total_input_bytes to 1048576
    set wcp_max_scan_attempts to 4096
    // Largest integer that survives an exact round trip through the
    // interpreter's number formatting. Anything above it would be emitted as
    // silently rounded digits, so numeric Max-Age values are rejected instead.
    set wcp_max_safe_integer to 9007199254740991
    set wcp_max_max_age_digits to 16
    // Cookie and attribute names are identifiers on the wire; a control byte
    // inside one is never legal and would smuggle CR/LF into logs or into a
    // reserialised header. Values stay permissive for compatibility.
    to _has_control_byte(value)
        if not is_text(value) then
            give back yes
        end
        for each wcp_control_byte in bytes.from_text(value)
            if wcp_control_byte < 32 or wcp_control_byte is 127 then
                give back yes
            end
        end
        give back no
    end
    // A canonical cookie name is a non-empty identifier, never a reserved
    // "$" entry, and never contains a control byte. Every parser and lookup
    // path routes through this single predicate.
    to _is_valid_cookie_name(value)
        if not is_text(value) then
            give back no
        end
        set wcp_valid_name_text to trim(value)
        if wcp_valid_name_text is "" or starts_with(wcp_valid_name_text, "$") then
            give back no
        end
        if _has_control_byte(wcp_valid_name_text) then
            give back no
        end
        if _byte_length(wcp_valid_name_text) > wcp_max_name_length then
            give back no
        end
        give back yes
    end
    to _is_valid_cookie_value(value)
        if not is_text(value) then
            give back no
        end
        if _has_control_byte(value) then
            give back no
        end
        if _byte_length(value) > wcp_max_value_length then
            give back no
        end
        give back yes
    end
    // All wire caps are byte caps: advertised limits apply to the UTF-8 bytes
    // that would travel on the wire, not to the interpreter's character count.
    to _byte_length(value)
        if not is_text(value) then
            give back 0
        end
        give back length(bytes.from_text(value))
    end
    to _join_chunks(parts)
        if length(parts) is 0 then
            give back ""
        end
        give back text.join(parts, "")
    end
    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end
    to _first_option(options, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        for each wcp_option_name in names
            if _has_field(options, wcp_option_name) then
                set wcp_option_value to _field(options, wcp_option_name, nothing)
                if wcp_option_value is not nothing then
                    give back wcp_option_value
                end
            end
        end
        give back fallback
    end
    to _as_text(value, fallback)
        if value is nothing then
            give back fallback
        end
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end
    to _is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no or value is nothing then
            give back no
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set wcp_yes_word to lowercase(trim(value))
            if wcp_yes_word is "yes" or wcp_yes_word is "true" or wcp_yes_word is "1" or wcp_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end
    to _has_name(names, wanted)
        for each wcp_has_name_item in names
            if wcp_has_name_item is wanted then
                give back yes
            end
        end
        give back no
    end
    to _put_entry(entries, key, value)
        set wcp_put_result to []
        set wcp_put_found to no
        for each wcp_put_entry in entries
            if wcp_put_entry.key is key then
                set wcp_put_result to push(wcp_put_result, {key: key, value: value})
                set wcp_put_found to yes
            else
                set wcp_put_result to push(wcp_put_result, wcp_put_entry)
            end
        end
        if wcp_put_found is no then
            set wcp_put_result to push(wcp_put_result, {key: key, value: value})
        end
        give back wcp_put_result
    end
    to _entries_to_record(entries)
        set wcp_record_names to []
        set wcp_record_values to []
        for each wcp_record_entry in entries
            set wcp_record_names to push(wcp_record_names, wcp_record_entry.key)
            set wcp_record_values to push(wcp_record_values, wcp_record_entry.value)
        end
        give back collections.namedtuple(wcp_record_names, wcp_record_values)
    end
    to _header_label(header)
        set wcp_label_text to trim(header)
        set wcp_label_colon to text.index_of(wcp_label_text, ":")
        if wcp_label_colon is nothing then
            give back ""
        end
        give back lowercase(trim(text.slice(wcp_label_text, 0, wcp_label_colon)))
    end
    // Remove the optional "Cookie:" or "Set-Cookie:" label from a header line.
    to _header_value(header)
        set wcp_header_text to trim(header)
        set wcp_header_colon to text.index_of(wcp_header_text, ":")
        if wcp_header_colon is not nothing then
            set wcp_header_label to lowercase(trim(text.slice(wcp_header_text, 0, wcp_header_colon)))
            if wcp_header_label is "cookie" or wcp_header_label is "set-cookie" then
                give back trim(text.slice(wcp_header_text, wcp_header_colon + 1, length(wcp_header_text) - wcp_header_colon - 1))
            end
        end
        give back wcp_header_text
    end
    // Multiple Cookie header lines are equivalent to one semicolon-joined line.
    to _header_text(header)
        if is_text(header) then
            give back header
        end
        if header is nothing then
            give back ""
        end
        if is_list(header) then
            set wcp_header_parts to []
            set wcp_header_bytes to 0
            for each wcp_header_item in header
                set wcp_header_piece to nothing
                if is_text(wcp_header_item) then
                    set wcp_header_piece to wcp_header_item
                else if is_record(wcp_header_item) then
                    set wcp_header_piece to _as_text(_field(wcp_header_item, "name", ""), "") + "=" + _as_text(_field(wcp_header_item, "value", ""), "")
                end
                if wcp_header_piece is not nothing then
                    set wcp_header_bytes to wcp_header_bytes + _byte_length(wcp_header_piece) + 2
                    if wcp_header_bytes > wcp_max_header_length then
                        // Return a value that the caller's byte-cap check must
                        // reject without ever materialising the full join.
                        set wcp_header_joined to text.join(wcp_header_parts, "; ")
                        if _byte_length(wcp_header_joined) + 8 <= wcp_max_header_length then
                            set wcp_header_joined to wcp_header_joined + wcp_header_piece
                        end
                        if _byte_length(wcp_header_joined) > wcp_max_header_length then
                            set wcp_header_joined to text.slice(wcp_header_joined, 0, wcp_max_header_length)
                        end
                        give back wcp_header_joined + "xxxxxxxx"
                    end
                    set wcp_header_parts to push(wcp_header_parts, wcp_header_piece)
                end
            end
            give back text.join(wcp_header_parts, "; ")
        end
        give back ""
    end
    to _split_plain(text_value, separator)
        if text_value is "" then
            give back [""]
        end
        give back text.split(text_value, separator)
    end
    // Split on a separator while respecting double quotes and backslash escapes.
    // A double quote only opens a quoted value when it is the first
    // non-whitespace byte after an equals sign. Quotes embedded in an unquoted
    // value are literal, so a stray quote cannot hide separators.
    //
    // When a quote is left unterminated, only the segment that contains it is
    // re-split literally. Segments that were already completed keep their
    // quoted separators, so an earlier valid quoted value is never corrupted.
    to _split_quoted(text_value, separator)
        set wcp_split_parts to []
        set wcp_split_chunks to []
        set wcp_split_quoted to no
        set wcp_split_escaped to no
        set wcp_split_has_equals to no
        set wcp_split_after_equals to no
        set wcp_split_length to length(text_value)
        set wcp_split_index to 0
        while wcp_split_index < wcp_split_length
            set wcp_split_character to text.slice(text_value, wcp_split_index, 1)
            if wcp_split_escaped then
                append("wcp_split_chunks", wcp_split_character)
                set wcp_split_escaped to no
            else if wcp_split_character is "\\" and wcp_split_quoted then
                append("wcp_split_chunks", wcp_split_character)
                set wcp_split_escaped to yes
                set wcp_split_after_equals to no
            else if wcp_split_character is "\"" then
                if wcp_split_quoted then
                    set wcp_split_quoted to no
                    append("wcp_split_chunks", wcp_split_character)
                    set wcp_split_after_equals to no
                else if wcp_split_has_equals and wcp_split_after_equals then
                    set wcp_split_quoted to yes
                    append("wcp_split_chunks", wcp_split_character)
                    set wcp_split_after_equals to no
                else
                    append("wcp_split_chunks", wcp_split_character)
                    if wcp_split_has_equals then
                        set wcp_split_after_equals to no
                    end
                end
            else if wcp_split_character is separator and not wcp_split_quoted then
                append("wcp_split_parts", _join_chunks(wcp_split_chunks))
                set wcp_split_chunks to []
                set wcp_split_has_equals to no
                set wcp_split_after_equals to no
            else
                append("wcp_split_chunks", wcp_split_character)
                if wcp_split_character is "=" and not wcp_split_quoted and not wcp_split_has_equals then
                    set wcp_split_has_equals to yes
                    set wcp_split_after_equals to yes
                else if wcp_split_has_equals then
                    if trim(wcp_split_character) is not "" then
                        set wcp_split_after_equals to no
                    end
                end
            end
            set wcp_split_index to wcp_split_index + 1
        end
        if wcp_split_quoted then
            for each wcp_split_tail in _split_plain(_join_chunks(wcp_split_chunks), separator)
                append("wcp_split_parts", wcp_split_tail)
            end
            give back wcp_split_parts
        end
        append("wcp_split_parts", _join_chunks(wcp_split_chunks))
        give back wcp_split_parts
    end
    // A quoted cookie value loses its enclosing quotes and backslash escapes.
    to _unquote(value)
        set wcp_quote_length to length(value)
        if wcp_quote_length < 2 then
            give back value
        end
        if not (starts_with(value, "\"") and ends_with(value, "\"")) then
            give back value
        end
        set wcp_quote_inner to text.slice(value, 1, wcp_quote_length - 2)
        set wcp_quote_inner_length to length(wcp_quote_inner)
        set wcp_quote_chunks to []
        set wcp_quote_index to 0
        while wcp_quote_index < wcp_quote_inner_length
            set wcp_quote_character to text.slice(wcp_quote_inner, wcp_quote_index, 1)
            if wcp_quote_character is "\\" and wcp_quote_index + 1 < wcp_quote_inner_length then
                set wcp_quote_index to wcp_quote_index + 1
                set wcp_quote_character to text.slice(wcp_quote_inner, wcp_quote_index, 1)
            end
            append("wcp_quote_chunks", wcp_quote_character)
            set wcp_quote_index to wcp_quote_index + 1
        end
        give back _join_chunks(wcp_quote_chunks)
    end
    // Return the raw [{name, value}] entries for one header line.
    to _single_header_pairs(header)
        set wcp_single_pairs to []
        set wcp_single_text to _header_text(header)
        if _byte_length(wcp_single_text) > wcp_max_header_length then
            give back wcp_single_pairs
        end
        set wcp_single_header to _header_value(wcp_single_text)
        if wcp_single_header is "" then
            give back wcp_single_pairs
        end
        if _header_label(wcp_single_text) is "set-cookie" then
            set wcp_single_segments to _split_quoted(wcp_single_header, ";")
            if length(wcp_single_segments) > 0 then
                set wcp_single_header to trim(wcp_single_segments[0])
            end
        end
        set wcp_single_count to 0
        for each wcp_single_segment in _split_quoted(wcp_single_header, ";")
            set wcp_single_part to trim(wcp_single_segment)
            if wcp_single_part is not "" then
                set wcp_single_equals to text.index_of(wcp_single_part, "=")
                if wcp_single_equals is not nothing then
                    set wcp_single_name to trim(text.slice(wcp_single_part, 0, wcp_single_equals))
                    set wcp_single_value to trim(text.slice(wcp_single_part, wcp_single_equals + 1, length(wcp_single_part) - wcp_single_equals - 1))
                    set wcp_single_unquoted to _unquote(wcp_single_value)
                    if _is_valid_cookie_name(wcp_single_name) and _is_valid_cookie_value(wcp_single_unquoted) then
                        if wcp_single_count < wcp_max_cookie_count then
                            set wcp_single_pairs to push(wcp_single_pairs, {name: wcp_single_name, value: wcp_single_unquoted})
                            set wcp_single_count to wcp_single_count + 1
                        end
                    end
                end
            end
        end
        give back wcp_single_pairs
    end
    // Convert an explicit record entry in a header list into one literal pair.
    // The record is already separated into a name and value, so separators and
    // equals signs inside either field must never be re-parsed as extra cookies.
    to _record_cookie_pair(record)
        set wcp_record_pair_name to trim(_as_text(_first_option(record, ["name", "key"], ""), ""))
        set wcp_record_pair_value to trim(_as_text(_field(record, "value", ""), ""))
        if not _is_valid_cookie_name(wcp_record_pair_name) or not _is_valid_cookie_value(wcp_record_pair_value) then
            give back nothing
        end
        give back {name: wcp_record_pair_name, value: wcp_record_pair_value}
    end
    // Return the raw [{name, value}] entries in header order.
    to _cookie_pairs(header)
        set wcp_pairs to []
        if not is_text(header) and not is_list(header) then
            give back wcp_pairs
        end
        if is_list(header) then
            set wcp_pairs_count to 0
            set wcp_pairs_bytes to 0
            for each wcp_pairs_header_item in header
                if wcp_pairs_count >= wcp_max_cookie_count then
                    give back wcp_pairs
                end
                if wcp_pairs_bytes > wcp_max_total_input_bytes then
                    give back wcp_pairs
                end
                if is_text(wcp_pairs_header_item) then
                    set wcp_pairs_bytes to wcp_pairs_bytes + _byte_length(wcp_pairs_header_item) + 2
                    if wcp_pairs_bytes <= wcp_max_total_input_bytes then
                        for each wcp_pairs_header_pair in _single_header_pairs(wcp_pairs_header_item)
                            if wcp_pairs_count < wcp_max_cookie_count then
                                set wcp_pairs to push(wcp_pairs, wcp_pairs_header_pair)
                                set wcp_pairs_count to wcp_pairs_count + 1
                            end
                        end
                    end
                else if is_record(wcp_pairs_header_item) then
                    set wcp_pairs_bytes to wcp_pairs_bytes + _byte_length(_as_text(_first_option(wcp_pairs_header_item, ["name", "key"], ""), "")) + _byte_length(_as_text(_field(wcp_pairs_header_item, "value", ""), "")) + 2
                    if wcp_pairs_bytes <= wcp_max_total_input_bytes then
                        set wcp_pairs_record_pair to _record_cookie_pair(wcp_pairs_header_item)
                        if wcp_pairs_record_pair is not nothing and wcp_pairs_count < wcp_max_cookie_count then
                            set wcp_pairs to push(wcp_pairs, wcp_pairs_record_pair)
                            set wcp_pairs_count to wcp_pairs_count + 1
                        end
                    end
                end
            end
            give back wcp_pairs
        end
        give back _single_header_pairs(header)
    end
    // Parse a Cookie header into a record keyed by cookie name. Later duplicates
    // replace earlier values, matching browser and Go net/http behaviour.
    to parse_cookie_header(header)
        if is_record(header) then
            // Rebuild a validated copy instead of returning the caller's object
            // by reference. Reserved names, control bytes, and oversized fields
            // are dropped exactly as they are for wire headers.
            set wcp_passthrough_names to []
            set wcp_passthrough_values to []
            set wcp_passthrough_count to 0
            set wcp_passthrough_scanned to 0
            set wcp_passthrough_bytes to 0
            for each wcp_passthrough_key in keys(header)
                if wcp_passthrough_count >= wcp_max_cookie_count or wcp_passthrough_scanned >= wcp_max_scan_attempts then
                    break
                end
                set wcp_passthrough_scanned to wcp_passthrough_scanned + 1
                set wcp_passthrough_name to _as_text(wcp_passthrough_key, "")
                set wcp_passthrough_value to _as_text(_field(header, wcp_passthrough_key, nothing), "")
                set wcp_passthrough_bytes to wcp_passthrough_bytes + _byte_length(wcp_passthrough_name) + _byte_length(wcp_passthrough_value)
                if wcp_passthrough_bytes > wcp_max_total_input_bytes then
                    break
                end
                if _is_valid_cookie_name(wcp_passthrough_name) and _is_valid_cookie_value(wcp_passthrough_value) then
                    set wcp_passthrough_names to push(wcp_passthrough_names, trim(wcp_passthrough_name))
                    set wcp_passthrough_values to push(wcp_passthrough_values, wcp_passthrough_value)
                    set wcp_passthrough_count to wcp_passthrough_count + 1
                end
            end
            give back collections.namedtuple(wcp_passthrough_names, wcp_passthrough_values)
        end
        set wcp_parse_entries to []
        set wcp_parse_index to 0
        for each wcp_parse_pair in _cookie_pairs(header)
            set wcp_parse_entries to push(wcp_parse_entries, {name: wcp_parse_pair.name, value: wcp_parse_pair.value, index: wcp_parse_index})
            set wcp_parse_index to wcp_parse_index + 1
        end
        // Group equal names with a stable sort, then keep the last value and the
        // first position so duplicate collapsing stays linear-ish and ordered.
        set wcp_parse_sorted to sort(wcp_parse_entries, "name")
        set wcp_parse_sorted_length to length(wcp_parse_sorted)
        set wcp_parse_unique to []
        set wcp_parse_pos to 0
        while wcp_parse_pos < wcp_parse_sorted_length
            set wcp_parse_current to wcp_parse_sorted[wcp_parse_pos]
            set wcp_parse_first_index to wcp_parse_current.index
            set wcp_parse_last_value to wcp_parse_current.value
            set wcp_parse_pos to wcp_parse_pos + 1
            while wcp_parse_pos < wcp_parse_sorted_length
                if wcp_parse_sorted[wcp_parse_pos].name is not wcp_parse_current.name then
                    break
                end
                set wcp_parse_last_value to wcp_parse_sorted[wcp_parse_pos].value
                set wcp_parse_pos to wcp_parse_pos + 1
            end
            set wcp_parse_unique to push(wcp_parse_unique, {name: wcp_parse_current.name, value: wcp_parse_last_value, index: wcp_parse_first_index})
        end
        set wcp_parse_ordered to sort(wcp_parse_unique, "index")
        set wcp_parse_names to []
        set wcp_parse_ordered_values to []
        for each wcp_parse_entry in wcp_parse_ordered
            set wcp_parse_names to push(wcp_parse_names, wcp_parse_entry.name)
            set wcp_parse_ordered_values to push(wcp_parse_ordered_values, wcp_parse_entry.value)
        end
        give back collections.namedtuple(wcp_parse_names, wcp_parse_ordered_values)
    end
    to _valid_pair_list_candidate(candidate_name, candidate_value, name)
        if not is_text(candidate_name) then
            give back nothing
        end
        if trim(candidate_name) is not name then
            give back nothing
        end
        if not _is_valid_cookie_name(candidate_name) or candidate_value is nothing then
            give back nothing
        end
        if is_text(candidate_value) then
            if not _is_valid_cookie_value(candidate_value) then
                give back nothing
            end
        end
        give back candidate_value
    end
    // Lookup fallback for explicit pair lists. It applies the same canonical
    // name/value validation and cumulative scan/byte budgets as the header
    // parser, so a pair the parser rejected can never be read back here.
    to _pair_list_value(items, name)
        set wcp_pair_list_result to nothing
        set wcp_pair_list_scanned to 0
        set wcp_pair_list_bytes to 0
        for each wcp_pair_list_item in items
            if wcp_pair_list_scanned >= wcp_max_scan_attempts or wcp_pair_list_bytes > wcp_max_total_input_bytes then
                break
            end
            set wcp_pair_list_scanned to wcp_pair_list_scanned + 1
            if is_record(wcp_pair_list_item) then
                set wcp_pair_list_candidate to _first_option(wcp_pair_list_item, ["name", "key"], nothing)
                set wcp_pair_list_value to _field(wcp_pair_list_item, "value", nothing)
                if is_text(wcp_pair_list_candidate) then
                    set wcp_pair_list_bytes to wcp_pair_list_bytes + _byte_length(wcp_pair_list_candidate)
                end
                if is_text(wcp_pair_list_value) then
                    set wcp_pair_list_bytes to wcp_pair_list_bytes + _byte_length(wcp_pair_list_value)
                end
                if wcp_pair_list_result is nothing then
                    set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                    if wcp_pair_list_checked is not nothing then
                        set wcp_pair_list_result to wcp_pair_list_checked
                    end
                end
            else if is_list(wcp_pair_list_item) then
                if length(wcp_pair_list_item) >= 2 then
                    set wcp_pair_list_candidate to wcp_pair_list_item[0]
                    set wcp_pair_list_value to wcp_pair_list_item[1]
                    if is_text(wcp_pair_list_candidate) then
                        set wcp_pair_list_bytes to wcp_pair_list_bytes + _byte_length(wcp_pair_list_candidate)
                    end
                    if is_text(wcp_pair_list_value) then
                        set wcp_pair_list_bytes to wcp_pair_list_bytes + _byte_length(wcp_pair_list_value)
                    end
                    if wcp_pair_list_result is nothing then
                        set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                        if wcp_pair_list_checked is not nothing then
                            set wcp_pair_list_result to wcp_pair_list_checked
                        end
                    end
                end
            end
        end
        give back wcp_pair_list_result
    end
    to get_cookie_value(source, name)
        if not _is_valid_cookie_name(name) then
            give back nothing
        end
        if is_text(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, name) then
                give back _field(wcp_get_cookies, name, nothing)
            end
            give back nothing
        end
        if is_list(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, name) then
                give back _field(wcp_get_cookies, name, nothing)
            end
            set wcp_get_pair_value to _pair_list_value(source, name)
            if wcp_get_pair_value is not nothing then
                give back wcp_get_pair_value
            end
            give back nothing
        end
        if is_record(source) then
            if _has_field(source, name) then
                give back _field(source, name, nothing)
            end
            set wcp_get_nested to _field(source, "cookies", nothing)
            if is_record(wcp_get_nested) and _has_field(wcp_get_nested, name) then
                give back _field(wcp_get_nested, name, nothing)
            end
            set wcp_get_pairs to _field(source, "pairs", nothing)
            if is_list(wcp_get_pairs) then
                set wcp_get_pair_value to _pair_list_value(wcp_get_pairs, name)
                if wcp_get_pair_value is not nothing then
                    give back wcp_get_pair_value
                end
            end
            give back nothing
        end
        give back nothing
    end
    to _is_token_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 33 or byte is 35 or byte is 36 or byte is 37 or byte is 38 or byte is 39 then
            give back yes
        end
        if byte is 42 or byte is 43 or byte is 45 or byte is 46 then
            give back yes
        end
        if byte is 94 or byte is 95 or byte is 96 or byte is 124 or byte is 126 then
            give back yes
        end
        give back no
    end
    to _percent_byte(byte)
        give back "%" + uppercase(hex.encode([byte]))
    end
    to _is_unsafe_byte(byte)
        if byte < 32 or byte is 127 or byte > 126 then
            give back yes
        end
        give back no
    end
    // Normalise a cookie name (or unknown attribute name) to an RFC 6265 token.
    to _encode_token(value)
        set wcp_enc_token_chunks to []
        for each wcp_enc_token_byte in bytes.from_text(value)
            if _is_token_byte(wcp_enc_token_byte) then
                append("wcp_enc_token_chunks", bytes.text([wcp_enc_token_byte]))
            else
                append("wcp_enc_token_chunks", _percent_byte(wcp_enc_token_byte))
            end
        end
        give back _join_chunks(wcp_enc_token_chunks)
    end
    to _is_cookie_octet(byte)
        if byte is 33 then
            give back yes
        end
        if byte >= 35 and byte <= 43 then
            give back yes
        end
        if byte >= 45 and byte <= 58 then
            give back yes
        end
        if byte >= 60 and byte <= 91 then
            give back yes
        end
        if byte >= 93 and byte <= 126 then
            give back yes
        end
        give back no
    end
    // A literal space is safe because _needs_quotes wraps such values. Every
    // other byte outside the RFC 6265 cookie-octet set is percent-encoded, so
    // ';', '"', '\' and commas can never act as delimiters or escapes.
    to _is_value_byte(byte)
        if byte is 32 then
            give back yes
        end
        give back _is_cookie_octet(byte)
    end
    // Percent-encode every byte that a Set-Cookie value cannot carry literally.
    to _encode_value(value)
        set wcp_enc_value_chunks to []
        for each wcp_enc_value_byte in bytes.from_text(value)
            if _is_value_byte(wcp_enc_value_byte) then
                append("wcp_enc_value_chunks", bytes.text([wcp_enc_value_byte]))
            else
                append("wcp_enc_value_chunks", _percent_byte(wcp_enc_value_byte))
            end
        end
        give back _join_chunks(wcp_enc_value_chunks)
    end
    // Raw output has no automatic quoting, so a literal space is not legal and
    // must be percent-encoded like every other non-cookie-octet byte.
    to _encode_raw_value(value)
        set wcp_enc_raw_chunks to []
        for each wcp_enc_raw_byte in bytes.from_text(value)
            if _is_cookie_octet(wcp_enc_raw_byte) then
                append("wcp_enc_raw_chunks", bytes.text([wcp_enc_raw_byte]))
            else
                append("wcp_enc_raw_chunks", _percent_byte(wcp_enc_raw_byte))
            end
        end
        give back _join_chunks(wcp_enc_raw_chunks)
    end
    // Attribute values may not contain semicolons, quotes, backslashes,
    // control bytes, or non-ASCII.
    to _encode_attribute(value)
        set wcp_enc_attr_chunks to []
        for each wcp_enc_attr_byte in bytes.from_text(value)
            if _is_unsafe_byte(wcp_enc_attr_byte) or wcp_enc_attr_byte is 34 or wcp_enc_attr_byte is 59 or wcp_enc_attr_byte is 92 then
                append("wcp_enc_attr_chunks", _percent_byte(wcp_enc_attr_byte))
            else
                append("wcp_enc_attr_chunks", bytes.text([wcp_enc_attr_byte]))
            end
        end
        give back _join_chunks(wcp_enc_attr_chunks)
    end
    to _max_age_text(value)
        if value is nothing then
            give back ""
        end
        // Reject numeric values that cannot be formatted exactly before their
        // digits are rounded (or turned into exponent notation).
        if is_number(value) then
            if value > wcp_max_safe_integer or (0 - value) > wcp_max_safe_integer then
                give back ""
            end
        end
        if is_text(value) and _byte_length(value) > wcp_max_attribute_length then
            give back ""
        end
        set wcp_age_text to trim(_as_text(value, ""))
        if wcp_age_text is "" or _byte_length(wcp_age_text) > wcp_max_attribute_length then
            give back ""
        end
        set wcp_age_length to length(wcp_age_text)
        set wcp_age_index to 0
        if starts_with(wcp_age_text, "-") then
            if length(wcp_age_text) is 1 then
                give back ""
            end
            set wcp_age_index to 1
        end
        while wcp_age_index < wcp_age_length
            set wcp_age_character to text.slice(wcp_age_text, wcp_age_index, 1)
            if text.index_of("0123456789", wcp_age_character) is nothing then
                give back ""
            end
            set wcp_age_index to wcp_age_index + 1
        end
        // Textual Max-Age values must satisfy the same exactness bound as
        // numeric ones. Without this an arbitrarily long digit string would
        // be emitted verbatim and overflow or lose precision downstream.
        set wcp_age_digits to wcp_age_text
        if starts_with(wcp_age_digits, "-") then
            set wcp_age_digits to text.slice(wcp_age_digits, 1, length(wcp_age_digits) - 1)
        end
        if length(wcp_age_digits) > wcp_max_max_age_digits then
            give back ""
        end
        if to_number(wcp_age_digits) > wcp_max_safe_integer then
            give back ""
        end
        give back wcp_age_text
    end
    // Serialise a value only when RFC 6265 cookie-octets require quoting.
    to _needs_quotes(value)
        for each wcp_quote_byte in bytes.from_text(value)
            if wcp_quote_byte < 33 or wcp_quote_byte > 126 then
                give back yes
            end
            if wcp_quote_byte is 34 or wcp_quote_byte is 44 or wcp_quote_byte is 59 or wcp_quote_byte is 92 then
                give back yes
            end
        end
        give back no
    end
    to _quote_value(value)
        set wcp_escape_chunks to []
        set wcp_escape_length to length(value)
        set wcp_escape_index to 0
        while wcp_escape_index < wcp_escape_length
            set wcp_escape_character to text.slice(value, wcp_escape_index, 1)
            if wcp_escape_character is "\\" or wcp_escape_character is "\"" then
                append("wcp_escape_chunks", "\\")
            end
            append("wcp_escape_chunks", wcp_escape_character)
            set wcp_escape_index to wcp_escape_index + 1
        end
        give back "\"" + _join_chunks(wcp_escape_chunks) + "\""
    end
    to _serialize_value(value, options)
        if _is_yes(_first_option(options, ["raw", "unquoted", "no_quote", "noQuotes"], no)) then
            give back _encode_raw_value(value)
        end
        set wcp_serialize_safe_value to _encode_value(value)
        if _needs_quotes(wcp_serialize_safe_value) then
            give back _quote_value(wcp_serialize_safe_value)
        end
        give back wcp_serialize_safe_value
    end
    to _same_site(value)
        if value is yes then
            give back "Strict"
        end
        if is_text(value) then
            set wcp_same_site_word to lowercase(trim(value))
            if wcp_same_site_word is "strict" then
                give back "Strict"
            end
            if wcp_same_site_word is "lax" then
                give back "Lax"
            end
            if wcp_same_site_word is "none" then
                give back "None"
            end
        end
        give back ""
    end
    to _priority(value)
        if is_text(value) then
            set wcp_priority_word to lowercase(trim(value))
            if wcp_priority_word is "low" then
                give back "Low"
            end
            if wcp_priority_word is "medium" then
                give back "Medium"
            end
            if wcp_priority_word is "high" then
                give back "High"
            end
        end
        give back ""
    end
    to _attribute_key(raw_name)
        if not is_text(raw_name) then
            give back ""
        end
        if _byte_length(raw_name) > wcp_max_attribute_name_length then
            give back ""
        end
        set wcp_attribute_trimmed to trim(raw_name)
        if wcp_attribute_trimmed is "" or _byte_length(wcp_attribute_trimmed) > wcp_max_attribute_name_length then
            give back ""
        end
        set wcp_attribute_word to lowercase(wcp_attribute_trimmed)
        if wcp_attribute_word is "max-age" or wcp_attribute_word is "max_age" or wcp_attribute_word is "maxage" then
            give back "max_age"
        end
        if wcp_attribute_word is "http-only" or wcp_attribute_word is "http_only" or wcp_attribute_word is "httponly" then
            give back "http_only"
        end
        if wcp_attribute_word is "same-site" or wcp_attribute_word is "same_site" or wcp_attribute_word is "samesite" then
            give back "same_site"
        end
        set wcp_attribute_chunks to []
        set wcp_attribute_length to length(wcp_attribute_word)
        set wcp_attribute_index to 0
        while wcp_attribute_index < wcp_attribute_length
            set wcp_attribute_character to text.slice(wcp_attribute_word, wcp_attribute_index, 1)
            if wcp_attribute_character is "-" or wcp_attribute_character is " " then
                append("wcp_attribute_chunks", "_")
            else
                append("wcp_attribute_chunks", wcp_attribute_character)
            end
            set wcp_attribute_index to wcp_attribute_index + 1
        end
        give back _join_chunks(wcp_attribute_chunks)
    end
    to _is_flag_attribute(key)
        if key is "secure" or key is "http_only" or key is "partitioned" then
            give back yes
        end
        give back no
    end
    to _is_known_attribute(key)
        if key is "path" or key is "domain" or key is "expires" or key is "max_age" then
            give back yes
        end
        if key is "same_site" or key is "priority" then
            give back yes
        end
        give back _is_flag_attribute(key)
    end
    // A labeled Set-Cookie with a bare known attribute and no equals sign may
    // omit the cookie pair and contain attributes only. Any segment containing
    // "=" is a cookie-pair candidate even when its name looks like an attribute,
    // so Set-Cookie: Path=/ or Set-Cookie: Secure=1 keeps its name/value.
    to _is_attribute_segment(segment)
        set wcp_attribute_segment_text to trim(segment)
        if wcp_attribute_segment_text is "" then
            give back no
        end
        if text.index_of(wcp_attribute_segment_text, "=") is not nothing then
            give back no
        end
        give back _is_known_attribute(_attribute_key(wcp_attribute_segment_text))
    end
    // Validate a structured attribute value the same way wire text is validated.
    // Flags become booleans; Max-Age, SameSite, and required-value attributes are
    // dropped when invalid. Priority keeps its original spelling unless the
    // caller asks for canonical output, which preserves the historical
    // cookie_attributes list behaviour while parse_set_cookie canonicalises.
    to _structured_attribute_value(key, value, canonical)
        if is_text(value) then
            if _has_control_byte(value) then
                give back nothing
            end
            if _byte_length(trim(value)) > wcp_max_attribute_length then
                give back nothing
            end
        end
        if _is_flag_attribute(key) then
            give back _is_yes(value)
        end
        if key is "max_age" then
            set wcp_norm_age to _max_age_text(value)
            if wcp_norm_age is "" or _byte_length(wcp_norm_age) > wcp_max_attribute_length then
                give back nothing
            end
            give back wcp_norm_age
        end
        if key is "same_site" then
            if not is_text(value) then
                give back nothing
            end
            set wcp_norm_same_site to _same_site(value)
            if wcp_norm_same_site is "" then
                give back nothing
            end
            give back wcp_norm_same_site
        end
        if key is "priority" then
            if not is_text(value) then
                give back nothing
            end
            set wcp_norm_priority to _priority(value)
            if wcp_norm_priority is "" then
                give back nothing
            end
            if canonical is yes then
                give back wcp_norm_priority
            end
            give back trim(value)
        end
        if key is "path" or key is "domain" or key is "expires" then
            if not is_text(value) then
                give back nothing
            end
            set wcp_norm_attribute_text to trim(value)
            if wcp_norm_attribute_text is "" or _byte_length(wcp_norm_attribute_text) > wcp_max_attribute_length then
                give back nothing
            end
            give back wcp_norm_attribute_text
        end
        give back value
    end
    // Convert an attribute record into entries, dropping invalid values and
    // enforcing the same attribute-count cap as wire parsing.
    to _attribute_entries_from_record(source, canonical)
        set wcp_rec_entries to []
        set wcp_rec_count to 0
        set wcp_rec_scanned to 0
        set wcp_rec_bytes to 0
        for each wcp_rec_key in keys(source)
            if wcp_rec_count >= wcp_max_attribute_count or wcp_rec_scanned >= wcp_max_scan_attempts or wcp_rec_bytes > wcp_max_total_input_bytes then
                give back wcp_rec_entries
            end
            set wcp_rec_scanned to wcp_rec_scanned + 1
            set wcp_rec_key_text to _as_text(wcp_rec_key, "")
            set wcp_rec_raw_value to _field(source, wcp_rec_key, nothing)
            set wcp_rec_bytes to wcp_rec_bytes + _byte_length(wcp_rec_key_text)
            if is_text(wcp_rec_raw_value) then
                set wcp_rec_bytes to wcp_rec_bytes + _byte_length(wcp_rec_raw_value)
            end
            set wcp_rec_attribute_key to _attribute_key(wcp_rec_key_text)
            if wcp_rec_attribute_key is not "" and not _has_control_byte(wcp_rec_key_text) then
                set wcp_rec_value to _structured_attribute_value(wcp_rec_attribute_key, wcp_rec_raw_value, canonical)
                if wcp_rec_value is not nothing then
                    set wcp_rec_entries to _put_entry(wcp_rec_entries, wcp_rec_attribute_key, wcp_rec_value)
                    set wcp_rec_count to wcp_rec_count + 1
                end
            end
        end
        give back wcp_rec_entries
    end
    to _attribute_entries_from_segments(segments, start)
        set wcp_attr_entries to []
        set wcp_attr_count to 0
        set wcp_attr_segment_length to length(segments)
        set wcp_attr_index to start
        while wcp_attr_index < wcp_attr_segment_length
            if wcp_attr_count >= wcp_max_attribute_count then
                give back wcp_attr_entries
            end
            set wcp_attr_part to trim(segments[wcp_attr_index])
            if wcp_attr_part is not "" then
                set wcp_attr_equals to text.index_of(wcp_attr_part, "=")
                if wcp_attr_equals is nothing then
                    set wcp_attr_name to trim(wcp_attr_part)
                    set wcp_attr_value to yes
                else
                    set wcp_attr_name to trim(text.slice(wcp_attr_part, 0, wcp_attr_equals))
                    set wcp_attr_value to trim(text.slice(wcp_attr_part, wcp_attr_equals + 1, length(wcp_attr_part) - wcp_attr_equals - 1))
                    set wcp_attr_value to _unquote(wcp_attr_value)
                end
                set wcp_attr_key to _attribute_key(wcp_attr_name)
                if wcp_attr_key is not "" and not _has_control_byte(wcp_attr_name) then
                    set wcp_attr_keep to yes
                    if is_text(wcp_attr_value) then
                        if _byte_length(wcp_attr_value) > wcp_max_attribute_length or _has_control_byte(wcp_attr_value) then
                            set wcp_attr_keep to no
                        end
                    end
                    if _is_flag_attribute(wcp_attr_key) then
                        set wcp_attr_value to yes
                    else if wcp_attr_key is "max_age" then
                        if is_text(wcp_attr_value) then
                            set wcp_attr_value to _max_age_text(wcp_attr_value)
                        else
                            set wcp_attr_value to ""
                        end
                        if wcp_attr_value is "" then
                            set wcp_attr_keep to no
                        end
                    else if wcp_attr_key is "same_site" then
                        if is_text(wcp_attr_value) then
                            set wcp_attr_value to _same_site(wcp_attr_value)
                        else
                            set wcp_attr_value to ""
                        end
                        if wcp_attr_value is "" then
                            set wcp_attr_keep to no
                        end
                    else if wcp_attr_key is "priority" then
                        if is_text(wcp_attr_value) then
                            set wcp_attr_value to _priority(wcp_attr_value)
                        else
                            set wcp_attr_value to ""
                        end
                        if wcp_attr_value is "" then
                            set wcp_attr_keep to no
                        end
                    else if wcp_attr_key is "path" or wcp_attr_key is "domain" or wcp_attr_key is "expires" then
                        if not is_text(wcp_attr_value) then
                            set wcp_attr_keep to no
                        else
                            set wcp_attr_value to trim(wcp_attr_value)
                            if wcp_attr_value is "" then
                                set wcp_attr_keep to no
                            end
                        end
                    end
                    if wcp_attr_keep is yes then
                        set wcp_attr_entries to _put_entry(wcp_attr_entries, wcp_attr_key, wcp_attr_value)
                        set wcp_attr_count to wcp_attr_count + 1
                    end
                end
            end
            set wcp_attr_index to wcp_attr_index + 1
        end
        give back wcp_attr_entries
    end
    to _attributes_record(entries)
        give back _entries_to_record(entries)
    end
    to _parse_set_cookie_record(name, value, attr_entries)
        set wcp_set_entries to attr_entries
        set wcp_set_same_site_value to nothing
        set wcp_set_has_secure_key to no
        set wcp_set_secure_is_set to no
        for each wcp_set_attr_entry in wcp_set_entries
            if wcp_set_attr_entry.key is "same_site" then
                set wcp_set_same_site_value to wcp_set_attr_entry.value
            end
            if wcp_set_attr_entry.key is "secure" then
                set wcp_set_has_secure_key to yes
                if _is_yes(wcp_set_attr_entry.value) then
                    set wcp_set_secure_is_set to yes
                end
            end
        end
        if wcp_set_same_site_value is "None" and not wcp_set_secure_is_set then
            if wcp_set_has_secure_key or length(wcp_set_entries) < wcp_max_attribute_count then
                set wcp_set_entries to _put_entry(wcp_set_entries, "secure", yes)
            else
                // Keep the attribute cap while still reporting Secure consistently
                // for SameSite=None by replacing the last non-SameSite entry.
                set wcp_set_trimmed to []
                set wcp_set_drop_index to -1
                set wcp_set_scan to 0
                while wcp_set_scan < length(wcp_set_entries)
                    if wcp_set_entries[wcp_set_scan].key is not "same_site" then
                        set wcp_set_drop_index to wcp_set_scan
                    end
                    set wcp_set_scan to wcp_set_scan + 1
                end
                set wcp_set_scan to 0
                while wcp_set_scan < length(wcp_set_entries)
                    if wcp_set_scan is not wcp_set_drop_index then
                        append("wcp_set_trimmed", wcp_set_entries[wcp_set_scan])
                    end
                    set wcp_set_scan to wcp_set_scan + 1
                end
                if wcp_set_drop_index >= 0 then
                    set wcp_set_entries to _put_entry(wcp_set_trimmed, "secure", yes)
                end
            end
        end
        set wcp_set_attributes to _attributes_record(wcp_set_entries)
        set wcp_set_names to ["name", "value", "path", "domain", "expires", "max_age", "same_site", "secure", "http_only", "partitioned", "priority", "attributes"]
        set wcp_set_values to [name, value, _field(wcp_set_attributes, "path", nothing), _field(wcp_set_attributes, "domain", nothing), _field(wcp_set_attributes, "expires", nothing), _field(wcp_set_attributes, "max_age", nothing), _field(wcp_set_attributes, "same_site", nothing), _is_yes(_field(wcp_set_attributes, "secure", no)), _is_yes(_field(wcp_set_attributes, "http_only", no)), _is_yes(_field(wcp_set_attributes, "partitioned", no)), _field(wcp_set_attributes, "priority", nothing), wcp_set_attributes]
        give back collections.namedtuple(wcp_set_names, wcp_set_values)
    end
    to _parse_set_cookie_text(header)
        if not is_text(header) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_text to header
        if wcp_set_text is "" or _byte_length(wcp_set_text) > wcp_max_header_length then
            give back _parse_set_cookie_record("", "", [])
        end
        if _header_label(wcp_set_text) is "cookie" then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_segments to _split_quoted(_header_value(wcp_set_text), ";")
        if length(wcp_set_segments) is 0 then
            give back _parse_set_cookie_record("", "", [])
        end
        // Match cookie_attributes and the record path: a labeled Set-Cookie
        // whose first segment is a known attribute carries attributes only and
        // must not turn that attribute into a cookie name.
        if _header_label(wcp_set_text) is "set-cookie" and _is_attribute_segment(wcp_set_segments[0]) then
            give back _parse_set_cookie_record("", "", _attribute_entries_from_segments(wcp_set_segments, 0))
        end
        set wcp_set_first to trim(wcp_set_segments[0])
        set wcp_set_equals to text.index_of(wcp_set_first, "=")
        if wcp_set_equals is nothing then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_name to trim(text.slice(wcp_set_first, 0, wcp_set_equals))
        if not _is_valid_cookie_name(wcp_set_name) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_value to _unquote(trim(text.slice(wcp_set_first, wcp_set_equals + 1, length(wcp_set_first) - wcp_set_equals - 1)))
        if not _is_valid_cookie_value(wcp_set_value) then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_attr_entries to _attribute_entries_from_segments(wcp_set_segments, 1)
        give back _parse_set_cookie_record(wcp_set_name, wcp_set_value, wcp_set_attr_entries)
    end
    to _attribute_entries_from_list(items, canonical)
        set wcp_attr_list_entries to []
        set wcp_attr_list_count to 0
        set wcp_attr_list_scanned to 0
        set wcp_attr_list_bytes to 0
        for each wcp_attr_list_item in items
            if wcp_attr_list_count >= wcp_max_attribute_count or wcp_attr_list_scanned >= wcp_max_scan_attempts or wcp_attr_list_bytes > wcp_max_total_input_bytes then
                give back wcp_attr_list_entries
            end
            set wcp_attr_list_scanned to wcp_attr_list_scanned + 1
            if is_record(wcp_attr_list_item) then
                if _has_field(wcp_attr_list_item, "name") then
                    set wcp_attr_list_raw_key to _as_text(_field(wcp_attr_list_item, "name", ""), "")
                    set wcp_attr_list_raw_value to _field(wcp_attr_list_item, "value", yes)
                    set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_key)
                    if is_text(wcp_attr_list_raw_value) then
                        set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_value)
                    end
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and not _has_control_byte(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                else if _has_field(wcp_attr_list_item, "key") then
                    set wcp_attr_list_raw_key to _as_text(_field(wcp_attr_list_item, "key", ""), "")
                    set wcp_attr_list_raw_value to _field(wcp_attr_list_item, "value", yes)
                    set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_key)
                    if is_text(wcp_attr_list_raw_value) then
                        set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_value)
                    end
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and not _has_control_byte(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_list(wcp_attr_list_item) then
                if length(wcp_attr_list_item) >= 2 then
                    set wcp_attr_list_raw_key to _as_text(wcp_attr_list_item[0], "")
                    set wcp_attr_list_raw_value to wcp_attr_list_item[1]
                    set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_key)
                    if is_text(wcp_attr_list_raw_value) then
                        set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_raw_value)
                    end
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and not _has_control_byte(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_text(wcp_attr_list_item) then
                set wcp_attr_list_bytes to wcp_attr_list_bytes + _byte_length(wcp_attr_list_item)
                if _header_label(wcp_attr_list_item) is not "cookie" and _byte_length(wcp_attr_list_item) <= wcp_max_header_length then
                    set wcp_attr_list_text to _header_value(wcp_attr_list_item)
                    if wcp_attr_list_text is not "" then
                        set wcp_attr_list_segments to _split_quoted(wcp_attr_list_text, ";")
                        set wcp_attr_list_start to 0
                        if _header_label(wcp_attr_list_item) is "set-cookie" then
                            set wcp_attr_list_start to 1
                            if length(wcp_attr_list_segments) > 0 and _is_attribute_segment(wcp_attr_list_segments[0]) then
                                set wcp_attr_list_start to 0
                            end
                        end
                        for each wcp_attr_list_entry in _attribute_entries_from_segments(wcp_attr_list_segments, wcp_attr_list_start)
                            if wcp_attr_list_count >= wcp_max_attribute_count then
                                give back wcp_attr_list_entries
                            end
                            set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_entry.key, wcp_attr_list_entry.value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            end
        end
        give back wcp_attr_list_entries
    end
    to _nested_attribute_entries(source)
        if is_record(source) then
            give back _attribute_entries_from_record(source, yes)
        end
        if is_list(source) then
            give back _attribute_entries_from_list(source, yes)
        end
        if is_text(source) then
            if _header_label(source) is "cookie" or _byte_length(source) > wcp_max_header_length then
                give back []
            end
            set wcp_nested_segments to _split_quoted(_header_value(source), ";")
            set wcp_nested_start to 0
            if _header_label(source) is "set-cookie" then
                set wcp_nested_start to 1
                if length(wcp_nested_segments) > 0 and _is_attribute_segment(wcp_nested_segments[0]) then
                    set wcp_nested_start to 0
                end
            end
            give back _attribute_entries_from_segments(wcp_nested_segments, wcp_nested_start)
        end
        give back []
    end
    // Validate and rebuild a structured cookie record instead of returning or
    // appending the caller's object by reference.
    to _parse_set_cookie_record_input(record)
        if not is_record(record) then
            give back _parse_set_cookie_text(record)
        end
        if _has_field(record, "name") or _has_field(record, "key") or _has_field(record, "value") then
            set wcp_rec_cookie_name to trim(_as_text(_first_option(record, ["name", "key"], ""), ""))
            set wcp_rec_cookie_value to _as_text(_field(record, "value", ""), "")
            if not _is_valid_cookie_name(wcp_rec_cookie_name) or not _is_valid_cookie_value(wcp_rec_cookie_value) then
                give back _parse_set_cookie_record("", "", [])
            end
            set wcp_rec_cookie_entries to []
            set wcp_rec_cookie_count to 0
            set wcp_rec_cookie_scanned to 0
            set wcp_rec_cookie_bytes to 0
            for each wcp_rec_cookie_key in keys(record)
                if wcp_rec_cookie_count >= wcp_max_attribute_count or wcp_rec_cookie_scanned >= wcp_max_scan_attempts or wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    break
                end
                if wcp_rec_cookie_key is not "name" and wcp_rec_cookie_key is not "key" and wcp_rec_cookie_key is not "value" and wcp_rec_cookie_key is not "raw" and wcp_rec_cookie_key is not "attributes" then
                    set wcp_rec_cookie_scanned to wcp_rec_cookie_scanned + 1
                    set wcp_rec_cookie_key_text to _as_text(wcp_rec_cookie_key, "")
                    set wcp_rec_cookie_raw_value to _field(record, wcp_rec_cookie_key, nothing)
                    set wcp_rec_cookie_bytes to wcp_rec_cookie_bytes + _byte_length(wcp_rec_cookie_key_text)
                    if is_text(wcp_rec_cookie_raw_value) then
                        set wcp_rec_cookie_bytes to wcp_rec_cookie_bytes + _byte_length(wcp_rec_cookie_raw_value)
                    end
                    set wcp_rec_cookie_attr_key to _attribute_key(wcp_rec_cookie_key_text)
                    if wcp_rec_cookie_attr_key is not "" and not _has_control_byte(wcp_rec_cookie_key_text) then
                        set wcp_rec_cookie_attr_value to _structured_attribute_value(wcp_rec_cookie_attr_key, wcp_rec_cookie_raw_value, yes)
                        if wcp_rec_cookie_attr_value is not nothing then
                            set wcp_rec_cookie_entries to _put_entry(wcp_rec_cookie_entries, wcp_rec_cookie_attr_key, wcp_rec_cookie_attr_value)
                            set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                        end
                    end
                end
            end
            if _has_field(record, "attributes") then
                set wcp_rec_cookie_nested to _field(record, "attributes", nothing)
                for each wcp_rec_cookie_nested_entry in _nested_attribute_entries(wcp_rec_cookie_nested)
                    if wcp_rec_cookie_count < wcp_max_attribute_count then
                        set wcp_rec_cookie_entries to _put_entry(wcp_rec_cookie_entries, wcp_rec_cookie_nested_entry.key, wcp_rec_cookie_nested_entry.value)
                        set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                    end
                end
            end
            give back _parse_set_cookie_record(wcp_rec_cookie_name, wcp_rec_cookie_value, wcp_rec_cookie_entries)
        end
        if _has_field(record, "attributes") then
            set wcp_rec_nested_attrs to _field(record, "attributes", nothing)
            if is_record(wcp_rec_nested_attrs) or is_list(wcp_rec_nested_attrs) or is_text(wcp_rec_nested_attrs) then
                give back _parse_set_cookie_record("", "", _nested_attribute_entries(wcp_rec_nested_attrs))
            end
            set wcp_rec_attrs_entries to []
            set wcp_rec_attrs_count to 0
            set wcp_rec_attrs_scanned to 0
            set wcp_rec_attrs_bytes to 0
            for each wcp_rec_attrs_key in keys(record)
                if wcp_rec_attrs_count >= wcp_max_attribute_count or wcp_rec_attrs_scanned >= wcp_max_scan_attempts or wcp_rec_attrs_bytes > wcp_max_total_input_bytes then
                    break
                end
                if wcp_rec_attrs_key is not "attributes" then
                    set wcp_rec_attrs_scanned to wcp_rec_attrs_scanned + 1
                    set wcp_rec_attrs_key_text to _as_text(wcp_rec_attrs_key, "")
                    set wcp_rec_attrs_raw_value to _field(record, wcp_rec_attrs_key, nothing)
                    set wcp_rec_attrs_bytes to wcp_rec_attrs_bytes + _byte_length(wcp_rec_attrs_key_text)
                    if is_text(wcp_rec_attrs_raw_value) then
                        set wcp_rec_attrs_bytes to wcp_rec_attrs_bytes + _byte_length(wcp_rec_attrs_raw_value)
                    end
                    set wcp_rec_attrs_norm_key to _attribute_key(wcp_rec_attrs_key_text)
                    if wcp_rec_attrs_norm_key is not "" and not _has_control_byte(wcp_rec_attrs_key_text) then
                        set wcp_rec_attrs_value to _structured_attribute_value(wcp_rec_attrs_norm_key, wcp_rec_attrs_raw_value, yes)
                        if wcp_rec_attrs_value is not nothing then
                            set wcp_rec_attrs_entries to _put_entry(wcp_rec_attrs_entries, wcp_rec_attrs_norm_key, wcp_rec_attrs_value)
                            set wcp_rec_attrs_count to wcp_rec_attrs_count + 1
                        end
                    end
                end
            end
            give back _parse_set_cookie_record("", "", wcp_rec_attrs_entries)
        end
        give back _parse_set_cookie_record("", "", _attribute_entries_from_record(record, yes))
    end
    // Parse one Set-Cookie value, or a list of them, into cookie records.
    to parse_set_cookie(header)
        if is_record(header) then
            give back _parse_set_cookie_record_input(header)
        end
        if is_list(header) then
            set wcp_set_list_result to []
            set wcp_set_list_count to 0
            set wcp_set_list_bytes to 0
            for each wcp_set_list_item in header
                if wcp_set_list_count >= wcp_max_cookie_count or wcp_set_list_bytes > wcp_max_total_input_bytes then
                    give back wcp_set_list_result
                end
                if is_text(wcp_set_list_item) then
                    set wcp_set_list_bytes to wcp_set_list_bytes + _byte_length(wcp_set_list_item)
                else if is_record(wcp_set_list_item) then
                    set wcp_set_list_bytes to wcp_set_list_bytes + _byte_length(_as_text(_field(wcp_set_list_item, "name", ""), "")) + _byte_length(_as_text(_field(wcp_set_list_item, "value", ""), ""))
                end
                if wcp_set_list_bytes <= wcp_max_total_input_bytes then
                    if is_record(wcp_set_list_item) then
                        append("wcp_set_list_result", _parse_set_cookie_record_input(wcp_set_list_item))
                    else
                        append("wcp_set_list_result", _parse_set_cookie_text(wcp_set_list_item))
                    end
                    set wcp_set_list_count to wcp_set_list_count + 1
                else
                    give back wcp_set_list_result
                end
            end
            give back wcp_set_list_result
        end
        give back _parse_set_cookie_text(header)
    end
    // Return only the attributes of a Set-Cookie value, or of an attribute list.
    // A leading cookie pair is stripped only when the source is explicitly
    // labeled "Set-Cookie:"; unlabeled text is treated as attribute-only so an
    // unknown leading attribute is never silently discarded.
    to cookie_attributes(source)
        if source is nothing then
            give back collections.namedtuple([], [])
        end
        if is_text(source) then
            if _header_label(source) is "cookie" then
                give back collections.namedtuple([], [])
            end
            if _byte_length(source) > wcp_max_header_length then
                give back collections.namedtuple([], [])
            end
            if _header_label(source) is "set-cookie" then
                set wcp_attrs_segments to _split_quoted(_header_value(source), ";")
                set wcp_attrs_start to 1
                if length(wcp_attrs_segments) > 0 and _is_attribute_segment(wcp_attrs_segments[0]) then
                    set wcp_attrs_start to 0
                end
                give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_segments, wcp_attrs_start))
            end
            set wcp_attrs_segments to _split_quoted(_header_value(source), ";")
            give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_segments, 0))
        end
        if is_list(source) then
            give back _attributes_record(_attribute_entries_from_list(source, no))
        end
        if is_record(source) then
            if _has_field(source, "attributes") then
                set wcp_attrs_nested to _field(source, "attributes", nothing)
                if is_record(wcp_attrs_nested) then
                    give back _attributes_record(_attribute_entries_from_record(wcp_attrs_nested, no))
                end
                if is_list(wcp_attrs_nested) then
                    give back _attributes_record(_attribute_entries_from_list(wcp_attrs_nested, no))
                end
                if is_text(wcp_attrs_nested) then
                    if _header_label(wcp_attrs_nested) is "cookie" or _byte_length(wcp_attrs_nested) > wcp_max_header_length then
                        give back collections.namedtuple([], [])
                    end
                    if _header_label(wcp_attrs_nested) is "set-cookie" then
                        set wcp_attrs_nested_segments to _split_quoted(_header_value(wcp_attrs_nested), ";")
                        set wcp_attrs_nested_start to 1
                        if length(wcp_attrs_nested_segments) > 0 and _is_attribute_segment(wcp_attrs_nested_segments[0]) then
                            set wcp_attrs_nested_start to 0
                        end
                        give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_nested_segments, wcp_attrs_nested_start))
                    end
                    set wcp_attrs_nested_segments to _split_quoted(_header_value(wcp_attrs_nested), ";")
                    give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_nested_segments, 0))
                end
            end
            set wcp_attrs_entries to []
            set wcp_attrs_count to 0
            set wcp_attrs_scanned to 0
            set wcp_attrs_bytes to 0
            for each wcp_attrs_key in keys(source)
                if wcp_attrs_count >= wcp_max_attribute_count or wcp_attrs_scanned >= wcp_max_scan_attempts or wcp_attrs_bytes > wcp_max_total_input_bytes then
                    give back _attributes_record(wcp_attrs_entries)
                end
                if wcp_attrs_key is not "name" and wcp_attrs_key is not "value" and wcp_attrs_key is not "raw" and wcp_attrs_key is not "attributes" then
                    set wcp_attrs_scanned to wcp_attrs_scanned + 1
                    set wcp_attrs_raw_key to _as_text(wcp_attrs_key, "")
                    set wcp_attrs_raw_value to _field(source, wcp_attrs_key, nothing)
                    set wcp_attrs_bytes to wcp_attrs_bytes + _byte_length(wcp_attrs_raw_key)
                    if is_text(wcp_attrs_raw_value) then
                        set wcp_attrs_bytes to wcp_attrs_bytes + _byte_length(wcp_attrs_raw_value)
                    end
                    set wcp_attrs_norm_key to _attribute_key(wcp_attrs_raw_key)
                    if wcp_attrs_norm_key is not "" and not _has_control_byte(wcp_attrs_raw_key) then
                        set wcp_attrs_value to _structured_attribute_value(wcp_attrs_norm_key, wcp_attrs_raw_value, no)
                        if wcp_attrs_value is not nothing then
                            set wcp_attrs_entries to _put_entry(wcp_attrs_entries, wcp_attrs_norm_key, wcp_attrs_value)
                            set wcp_attrs_count to wcp_attrs_count + 1
                        end
                    end
                end
            end
            give back _attributes_record(wcp_attrs_entries)
        end
        give back collections.namedtuple([], [])
    end
    to _attribute_output_name(key)
        if key is "path" then
            give back "Path"
        end
        if key is "domain" then
            give back "Domain"
        end
        if key is "expires" then
            give back "Expires"
        end
        if key is "max_age" then
            give back "Max-Age"
        end
        if key is "same_site" then
            give back "SameSite"
        end
        if key is "secure" then
            give back "Secure"
        end
        if key is "http_only" then
            give back "HttpOnly"
        end
        if key is "partitioned" then
            give back "Partitioned"
        end
        if key is "priority" then
            give back "Priority"
        end
        give back key
    end
    to _render_attribute(key, value)
        if is_text(key) and _byte_length(key) > wcp_max_attribute_name_length then
            give back ""
        end
        set wcp_render_key to _attribute_key(key)
        if _is_known_attribute(wcp_render_key) then
            set wcp_render_name to _attribute_output_name(wcp_render_key)
        else
            set wcp_render_name to _encode_token(trim(_as_text(key, wcp_render_key)))
        end
        if wcp_render_name is "" then
            give back ""
        end
        if _is_flag_attribute(wcp_render_key) then
            if _is_yes(value) then
                give back wcp_render_name
            end
            give back ""
        end
        if wcp_render_key is "same_site" then
            if value is nothing then
                give back ""
            end
            set wcp_render_same_site to _same_site(value)
            if wcp_render_same_site is "" then
                give back ""
            end
            give back wcp_render_name + "=" + wcp_render_same_site
        end
        if wcp_render_key is "priority" then
            if value is nothing then
                give back ""
            end
            set wcp_render_priority to _priority(value)
            if wcp_render_priority is "" then
                give back ""
            end
            give back wcp_render_name + "=" + wcp_render_priority
        end
        if value is nothing then
            give back ""
        end
        set wcp_render_value_text to _as_text(value, "")
        if wcp_render_key is "path" or wcp_render_key is "domain" or wcp_render_key is "expires" then
            set wcp_render_value_text to trim(wcp_render_value_text)
        end
        if _byte_length(wcp_render_value_text) > wcp_max_attribute_length then
            give back ""
        end
        if wcp_render_key is "max_age" then
            set wcp_render_text to _max_age_text(value)
        else
            set wcp_render_text to _encode_attribute(wcp_render_value_text)
        end
        if wcp_render_text is "" then
            give back ""
        end
        give back wcp_render_name + "=" + wcp_render_text
    end
    // Append a rendered extra attribute and record its normalized key. The
    // first successful attribute for a key wins, so duplicate SameSite, Path,
    // Domain, or Secure text can never smuggle a conflicting value. A
    // SameSite=None attribute also forces Secure, matching browser policy.
    to _append_output_attribute(state, key, rendered, emitted)
        if rendered is "" then
            give back [state, emitted]
        end
        set wcp_output_cost to _byte_length(rendered) + 2
        if state.bytes + wcp_output_cost > wcp_max_header_length then
            give back [state, emitted]
        end
        give back [{chunks: push(state.chunks, rendered), bytes: state.bytes + wcp_output_cost}, push(emitted, key)]
    end
    to _append_rendered_attribute(state, key, rendered, emitted)
        set wcp_rendered_applied to _append_output_attribute(state, key, rendered, emitted)
        set wcp_rendered_state to wcp_rendered_applied[0]
        set wcp_rendered_emitted to wcp_rendered_applied[1]
        if _has_name(wcp_rendered_emitted, key) and key is "same_site" and rendered is "SameSite=None" and not _has_name(wcp_rendered_emitted, "secure") then
            set wcp_rendered_secure to _append_output_attribute(wcp_rendered_state, "secure", "Secure", wcp_rendered_emitted)
            set wcp_rendered_state to wcp_rendered_secure[0]
            set wcp_rendered_emitted to wcp_rendered_secure[1]
        end
        give back [wcp_rendered_state, wcp_rendered_emitted]
    end
    // Append one textual extra attribute. Bare tokens keep their previous
    // spelling; name=value text is routed through the normal renderer so known
    // attributes are validated, canonicalised, and cannot duplicate an option.
    to _append_extra_text(state, raw, emitted)
        set wcp_extra_text to trim(raw)
        if wcp_extra_text is "" or _byte_length(wcp_extra_text) > wcp_max_attribute_length then
            give back [state, emitted]
        end
        set wcp_extra_equals to text.index_of(wcp_extra_text, "=")
        if wcp_extra_equals is nothing then
            set wcp_extra_key to _attribute_key(wcp_extra_text)
            if wcp_extra_key is "" or _byte_length(wcp_extra_text) > wcp_max_attribute_name_length or _has_name(emitted, wcp_extra_key) then
                give back [state, emitted]
            end
            // A bare value-required attribute such as Path or SameSite would be
            // an invalid header. Only flags and unknown extension tokens may be
            // emitted without a value.
            if _is_known_attribute(wcp_extra_key) and not _is_flag_attribute(wcp_extra_key) then
                give back [state, emitted]
            end
            give back _append_rendered_attribute(state, wcp_extra_key, _encode_token(wcp_extra_text), emitted)
        end
        set wcp_extra_name to trim(text.slice(wcp_extra_text, 0, wcp_extra_equals))
        set wcp_extra_value to trim(text.slice(wcp_extra_text, wcp_extra_equals + 1, length(wcp_extra_text) - wcp_extra_equals - 1))
        set wcp_extra_key to _attribute_key(wcp_extra_name)
        if wcp_extra_key is "" or _has_name(emitted, wcp_extra_key) then
            give back [state, emitted]
        end
        set wcp_extra_rendered to _render_attribute(wcp_extra_name, wcp_extra_value)
        give back _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
    end
    to _append_extra_attributes(state, extra, emitted)
        set wcp_extra_count to 0
        set wcp_extra_scanned to 0
        if is_list(extra) then
            for each wcp_extra_item in extra
                if wcp_extra_count >= wcp_max_attribute_count or wcp_extra_scanned >= wcp_max_scan_attempts then
                    give back [state, emitted]
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                if is_record(wcp_extra_item) then
                    if _has_field(wcp_extra_item, "name") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "name", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _field(wcp_extra_item, "value", yes))
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            set wcp_extra_count to wcp_extra_count + 1
                        end
                    else if _has_field(wcp_extra_item, "key") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "key", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _field(wcp_extra_item, "value", yes))
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            set wcp_extra_count to wcp_extra_count + 1
                        end
                    end
                else if is_list(wcp_extra_item) then
                    if length(wcp_extra_item) >= 2 then
                        set wcp_extra_raw_name to _as_text(wcp_extra_item[0], "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, wcp_extra_item[1])
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            set wcp_extra_count to wcp_extra_count + 1
                        end
                    end
                else if is_text(wcp_extra_item) then
                    set wcp_extra_applied to _append_extra_text(state, wcp_extra_item, emitted)
                    set state to wcp_extra_applied[0]
                    set emitted to wcp_extra_applied[1]
                    set wcp_extra_count to wcp_extra_count + 1
                end
            end
        else if is_record(extra) then
            for each wcp_extra_key_raw in keys(extra)
                if wcp_extra_count >= wcp_max_attribute_count or wcp_extra_scanned >= wcp_max_scan_attempts then
                    give back [state, emitted]
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                set wcp_extra_key to _attribute_key(wcp_extra_key_raw)
                if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                    set wcp_extra_rendered to _render_attribute(wcp_extra_key_raw, _field(extra, wcp_extra_key_raw, nothing))
                    set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                    set state to wcp_extra_applied[0]
                    set emitted to wcp_extra_applied[1]
                    set wcp_extra_count to wcp_extra_count + 1
                end
            end
        else if is_text(extra) then
            set wcp_extra_applied to _append_extra_text(state, extra, emitted)
            set state to wcp_extra_applied[0]
            set emitted to wcp_extra_applied[1]
        end
        give back [state, emitted]
    end
    // Build a Set-Cookie value. It accepts either (name, value, options) or a
    // single cookie record containing name, value, and attribute fields.
    to serialize_cookie(name, value, options)
        set wcp_serialize_options to options
        if is_record(name) then
            set wcp_serialize_options to name
            set wcp_serialize_name to _as_text(_first_option(name, ["name", "key"], ""), "")
            set wcp_serialize_value to _as_text(_first_option(name, ["value"], ""), "")
        else if is_record(value) and options is nothing then
            set wcp_serialize_options to value
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(_first_option(value, ["value"], ""), "")
        else
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(value, "")
        end
        if not is_record(wcp_serialize_options) then
            set wcp_serialize_options to {}
        end
        set wcp_serialize_trimmed_name to trim(wcp_serialize_name)
        if _byte_length(wcp_serialize_trimmed_name) > wcp_max_name_length or _byte_length(wcp_serialize_value) > wcp_max_value_length then
            give back ""
        end
        // Reserved "$" names are skipped by every parser, so emitting one
        // would create a Set-Cookie that cannot round-trip.
        if wcp_serialize_trimmed_name is "" or starts_with(wcp_serialize_trimmed_name, "$") then
            give back ""
        end
        set wcp_serialize_path to trim(_as_text(_first_option(wcp_serialize_options, ["path", "Path"], nothing), ""))
        set wcp_serialize_domain to trim(_as_text(_first_option(wcp_serialize_options, ["domain", "Domain"], nothing), ""))
        set wcp_serialize_same_site_text to ""
        set wcp_serialize_same_site to _first_option(wcp_serialize_options, ["same_site", "same-site", "sameSite", "samesite", "SameSite"], nothing)
        if wcp_serialize_same_site is not nothing and wcp_serialize_same_site is not no then
            set wcp_serialize_same_site_text to _same_site(wcp_serialize_same_site)
        end
        set wcp_serialize_secure_requested to no
        if _is_yes(_first_option(wcp_serialize_options, ["secure", "Secure"], no)) or wcp_serialize_same_site_text is "None" then
            set wcp_serialize_secure_requested to yes
        end
        // Cookie prefixes are part of the wire contract. Refuse configurations
        // a browser would reject instead of emitting an invalid Set-Cookie.
        if starts_with(wcp_serialize_trimmed_name, "__Secure-") and not wcp_serialize_secure_requested then
            give back ""
        end
        if starts_with(wcp_serialize_trimmed_name, "__Host-") then
            if not wcp_serialize_secure_requested or wcp_serialize_path is not "/" or wcp_serialize_domain is not "" then
                give back ""
            end
        end
        set wcp_serialize_token to _encode_token(wcp_serialize_trimmed_name)
        if wcp_serialize_token is "" then
            give back ""
        end
        set wcp_serialize_base to wcp_serialize_token + "=" + _serialize_value(wcp_serialize_value, wcp_serialize_options)
        set wcp_serialize_base_bytes to _byte_length(wcp_serialize_base)
        if wcp_serialize_base_bytes > wcp_max_header_length then
            give back ""
        end
        set wcp_serialize_state to {chunks: [wcp_serialize_base], bytes: wcp_serialize_base_bytes}
        set wcp_serialize_emitted to []
        if wcp_serialize_path is not "" and _byte_length(wcp_serialize_path) <= wcp_max_attribute_length then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "path", "Path=" + _encode_attribute(wcp_serialize_path), wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if wcp_serialize_domain is not "" and _byte_length(wcp_serialize_domain) <= wcp_max_attribute_length then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "domain", "Domain=" + _encode_attribute(wcp_serialize_domain), wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_expires to trim(_as_text(_first_option(wcp_serialize_options, ["expires", "Expires"], nothing), ""))
        if wcp_serialize_expires is not "" and _byte_length(wcp_serialize_expires) <= wcp_max_attribute_length then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "expires", "Expires=" + _encode_attribute(wcp_serialize_expires), wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_max_age to _first_option(wcp_serialize_options, ["max_age", "max-age", "maxAge", "maxage", "Max-Age"], nothing)
        if wcp_serialize_max_age is not nothing then
            set wcp_serialize_max_age_text to _max_age_text(wcp_serialize_max_age)
            if wcp_serialize_max_age_text is not "" and _byte_length(wcp_serialize_max_age_text) <= wcp_max_attribute_length then
                set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "max_age", "Max-Age=" + wcp_serialize_max_age_text, wcp_serialize_emitted)
                set wcp_serialize_state to wcp_serialize_applied[0]
                set wcp_serialize_emitted to wcp_serialize_applied[1]
            end
        end
        if wcp_serialize_same_site_text is not "" then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "same_site", "SameSite=" + wcp_serialize_same_site_text, wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if wcp_serialize_secure_requested and not _has_name(wcp_serialize_emitted, "secure") then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "secure", "Secure", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if _is_yes(_first_option(wcp_serialize_options, ["http_only", "http-only", "httponly", "httpOnly", "HttpOnly"], no)) then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "http_only", "HttpOnly", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if _is_yes(_first_option(wcp_serialize_options, ["partitioned", "Partitioned"], no)) then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "partitioned", "Partitioned", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        set wcp_serialize_priority to _first_option(wcp_serialize_options, ["priority", "Priority"], nothing)
        if wcp_serialize_priority is not nothing then
            set wcp_serialize_priority_text to _priority(wcp_serialize_priority)
            if wcp_serialize_priority_text is not "" then
                set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "priority", "Priority=" + wcp_serialize_priority_text, wcp_serialize_emitted)
                set wcp_serialize_state to wcp_serialize_applied[0]
                set wcp_serialize_emitted to wcp_serialize_applied[1]
            end
        end
        set wcp_serialize_extra to _first_option(wcp_serialize_options, ["attributes", "extra", "extensions"], [])
        set wcp_serialize_applied to _append_extra_attributes(wcp_serialize_state, wcp_serialize_extra, wcp_serialize_emitted)
        set wcp_serialize_state to wcp_serialize_applied[0]
        set wcp_serialize_emitted to wcp_serialize_applied[1]
        give back text.join(wcp_serialize_state.chunks, "; ")
    end
    to format_set_cookie(name, value, options)
        give back serialize_cookie(name, value, options)
    end
end
