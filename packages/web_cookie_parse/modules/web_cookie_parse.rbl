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
    set wcp_max_raw_nodes to 16384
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
        for each wcp_valid_name_byte in bytes.from_text(wcp_valid_name_text)
            if not _is_token_byte(wcp_valid_name_byte) then
                give back no
            end
        end
        give back yes
    end
    // Attribute names on the wire and structured attribute keys use the same
    // RFC 6265 token alphabet as cookie names, so parse/serialize cannot
    // silently rewrite a name.
    to _is_valid_attribute_name(value)
        if not is_text(value) then
            give back no
        end
        // Structured keys are already tokenized; only wire segments are trimmed
        // before reaching this predicate. Reject surrounding whitespace here so
        // record keys cannot silently normalise to a different attribute name.
        if value is not trim(value) then
            give back no
        end
        if value is "" or _byte_length(value) > wcp_max_attribute_name_length then
            give back no
        end
        for each wcp_valid_attr_byte in bytes.from_text(value)
            if not _is_token_byte(wcp_valid_attr_byte) then
                give back no
            end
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
    // Structured cookie values are not quoted or escaped on the caller's
    // behalf. Reject bytes that a Set-Cookie wire value cannot carry literally
    // so parse/serialize cannot silently rewrite a caller's value to %, or
    // smuggle separators/quotes/non-ASCII through a structured record.
    to _is_structured_cookie_value(value)
        if not _is_valid_cookie_value(value) then
            give back no
        end
        for each wcp_structured_value_byte in bytes.from_text(value)
            if wcp_structured_value_byte is 34 or wcp_structured_value_byte is 44 or wcp_structured_value_byte is 59 or wcp_structured_value_byte is 92 then
                give back no
            end
            if wcp_structured_value_byte > 126 then
                give back no
            end
        end
        give back yes
    end
    // Wire Cookie header values reject delimiters/quotes/backslashes so they
    // cannot smuggle separators, but stay permissive for UTF-8 octets observed
    // in real-world headers. Structured records remain strictly ASCII.
    to _is_wire_cookie_value(value)
        if not _is_valid_cookie_value(value) then
            give back no
        end
        for each wcp_wire_value_byte in bytes.from_text(value)
            if wcp_wire_value_byte is 34 or wcp_wire_value_byte is 44 or wcp_wire_value_byte is 59 or wcp_wire_value_byte is 92 then
                give back no
            end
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
        if not is_record(record) then
            give back fallback
        end
        try
            give back collections.field(record, key)
        catch wcp_field_missing
            give back fallback
        end
    end
    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        try
            set wcp_has_field_probe to collections.field(record, key)
            give back yes
        catch wcp_has_field_missing
            give back no
        end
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
        if value is nothing or is_record(value) or is_list(value) then
            give back fallback
        end
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end
    // Bound the raw bytes represented by any supported input shape with a
    // global work queue: nested/aliased containers are counted once per visit
    // and a hard node budget makes fan-out and cyclic graphs terminate without
    // unbounded recursion. Overflow fails closed by returning over the cap.
    to _raw_input_bytes(value, depth)
        if is_text(value) then
            give back _byte_length(value)
        end
        if not is_record(value) and not is_list(value) then
            give back 0
        end
        if depth <= 0 then
            give back 0
        end
        set wcp_raw_total to 0
        set wcp_raw_nodes to 0
        set wcp_raw_work to collections.deque([[value, depth]])
        while length(wcp_raw_work) > 0
            set wcp_raw_popped to collections.pop_right(wcp_raw_work)
            set wcp_raw_work to wcp_raw_popped.deque
            set wcp_raw_task to wcp_raw_popped.value
            set wcp_raw_item_value to wcp_raw_task[0]
            set wcp_raw_item_depth to wcp_raw_task[1]
            set wcp_raw_nodes to wcp_raw_nodes + 1
            if wcp_raw_nodes > wcp_max_raw_nodes then
                give back wcp_max_total_input_bytes + 1
            end
            if is_text(wcp_raw_item_value) then
                set wcp_raw_total to wcp_raw_total + _byte_length(wcp_raw_item_value)
                if wcp_raw_total > wcp_max_total_input_bytes then
                    give back wcp_raw_total
                end
            else if wcp_raw_item_depth > 0 then
                if is_record(wcp_raw_item_value) then
                    for each wcp_raw_record_key in keys(wcp_raw_item_value)
                        set wcp_raw_total to wcp_raw_total + _byte_length(_as_text(wcp_raw_record_key, ""))
                        set wcp_raw_record_item to collections.field(wcp_raw_item_value, wcp_raw_record_key)
                        set wcp_raw_work to collections.push_right(wcp_raw_work, [wcp_raw_record_item, wcp_raw_item_depth - 1])
                    end
                    if wcp_raw_total > wcp_max_total_input_bytes then
                        give back wcp_raw_total
                    end
                else if is_list(wcp_raw_item_value) then
                    for each wcp_raw_list_item in wcp_raw_item_value
                        set wcp_raw_work to collections.push_right(wcp_raw_work, [wcp_raw_list_item, wcp_raw_item_depth - 1])
                    end
                end
            end
        end
        give back wcp_raw_total
    end
    to _option_text(value)
        if value is nothing or is_record(value) or is_list(value) then
            give back ""
        end
        give back _as_text(value, "")
    end
    to _is_finite_number(value)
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
    to _is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no or value is nothing then
            give back no
        end
        if is_number(value) then
            if not _is_finite_number(value) then
                give back no
            end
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
    to _entry_map_entries(entry_map)
        set wcp_map_entries to []
        for each wcp_map_pair in entry_map.entries
            set wcp_map_entries to push(wcp_map_entries, {key: wcp_map_pair[0], value: wcp_map_pair[1]})
        end
        give back wcp_map_entries
    end
    to _entry_map_record(entry_map)
        set wcp_map_names to []
        set wcp_map_values to []
        for each wcp_map_pair in entry_map.entries
            set wcp_map_names to push(wcp_map_names, wcp_map_pair[0])
            set wcp_map_values to push(wcp_map_values, wcp_map_pair[1])
        end
        give back collections.namedtuple(wcp_map_names, wcp_map_values)
    end
    to _entries_to_map(entries)
        set wcp_entries_map to collections.defaultdict(nothing)
        for each wcp_entries_entry in entries
            set wcp_entries_map to collections.put(wcp_entries_map, wcp_entries_entry.key, wcp_entries_entry.value)
        end
        give back wcp_entries_map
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
    // Header labels are exactly "Cookie" or "Set-Cookie" (case-insensitive)
    // immediately followed by the colon. Whitespace inside the label field,
    // such as "Cookie : x", is not a valid HTTP header label and must not be
    // silently treated as one.
    to _header_label(header)
        set wcp_label_text to trim(header)
        set wcp_label_colon to text.index_of(wcp_label_text, ":")
        if wcp_label_colon is nothing then
            give back ""
        end
        set wcp_label_raw to text.slice(wcp_label_text, 0, wcp_label_colon)
        if wcp_label_raw is not trim(wcp_label_raw) then
            give back ""
        end
        give back lowercase(wcp_label_raw)
    end
    // Remove the optional "Cookie:" or "Set-Cookie:" label from a header line.
    to _header_value(header)
        set wcp_header_text to trim(header)
        set wcp_header_colon to text.index_of(wcp_header_text, ":")
        if wcp_header_colon is not nothing then
            set wcp_header_raw_label to text.slice(wcp_header_text, 0, wcp_header_colon)
            if wcp_header_raw_label is trim(wcp_header_raw_label) then
                set wcp_header_label to lowercase(wcp_header_raw_label)
                if wcp_header_label is "cookie" or wcp_header_label is "set-cookie" then
                    give back trim(text.slice(wcp_header_text, wcp_header_colon + 1, length(wcp_header_text) - wcp_header_colon - 1))
                end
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
                        // Fail closed directly instead of returning a truncated
                        // sentinel that a future caller could mistake for input.
                        give back ""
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
    to _has_quote_or_backslash_byte(value)
        for each wcp_qb_byte in bytes.from_text(value)
            if wcp_qb_byte is 34 or wcp_qb_byte is 92 then
                give back yes
            end
        end
        give back no
    end
    // Return the raw [{name, value}] entries for one header line plus whether
    // the per-header cookie cap overflowed. Labeled Cookie request headers do
    // not use quote/escape semantics: a quoted value cannot hide separators
    // from a downstream server, and DQUOTE/backslash bytes are rejected. Quote
    // handling remains for Set-Cookie lines and legacy unlabeled inputs.
    to _single_header_pairs_result(header)
        set wcp_single_pairs to []
        set wcp_single_text to _header_text(header)
        if _byte_length(wcp_single_text) > wcp_max_header_length then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        set wcp_single_label to _header_label(wcp_single_text)
        set wcp_single_cookie_label to no
        if wcp_single_label is "cookie" then
            set wcp_single_cookie_label to yes
        end
        set wcp_single_header to _header_value(wcp_single_text)
        if wcp_single_header is "" then
            give back {pairs: wcp_single_pairs, overflow: no}
        end
        if wcp_single_label is "set-cookie" then
            set wcp_single_segments to _split_quoted(wcp_single_header, ";")
            if length(wcp_single_segments) > 0 then
                set wcp_single_header to trim(wcp_single_segments[0])
            end
        end
        set wcp_single_count to 0
        set wcp_single_overflow to no
        if wcp_single_cookie_label then
            set wcp_single_scan_segments to _split_plain(wcp_single_header, ";")
        else
            set wcp_single_scan_segments to _split_quoted(wcp_single_header, ";")
        end
        for each wcp_single_segment in wcp_single_scan_segments
            if wcp_single_overflow then
                break
            end
            set wcp_single_part to trim(wcp_single_segment)
            if wcp_single_part is not "" then
                set wcp_single_equals to text.index_of(wcp_single_part, "=")
                if wcp_single_equals is not nothing then
                    set wcp_single_name to trim(text.slice(wcp_single_part, 0, wcp_single_equals))
                    set wcp_single_value to trim(text.slice(wcp_single_part, wcp_single_equals + 1, length(wcp_single_part) - wcp_single_equals - 1))
                    set wcp_single_accept to yes
                    if wcp_single_cookie_label then
                        if _has_quote_or_backslash_byte(wcp_single_value) then
                            set wcp_single_accept to no
                        end
                    else
                        set wcp_single_value to _unquote(wcp_single_value)
                    end
                    if wcp_single_accept and _is_valid_cookie_name(wcp_single_name) and _is_wire_cookie_value(wcp_single_value) then
                        if wcp_single_count < wcp_max_cookie_count then
                            set wcp_single_pairs to push(wcp_single_pairs, {name: wcp_single_name, value: wcp_single_value})
                            set wcp_single_count to wcp_single_count + 1
                        else
                            set wcp_single_overflow to yes
                        end
                    end
                end
            end
        end
        give back {pairs: wcp_single_pairs, overflow: wcp_single_overflow}
    end
    to _single_header_pairs(header)
        give back _single_header_pairs_result(header).pairs
    end
    // Convert an explicit record entry in a header list into one literal pair.
    // The record is already separated into a name and value, so separators and
    // equals signs inside either field must never be re-parsed as extra cookies.
    to _record_cookie_pair(record)
        set wcp_record_pair_raw_name to _first_option(record, ["name", "key"], "")
        set wcp_record_pair_raw_value to _field(record, "value", "")
        if is_record(wcp_record_pair_raw_name) or is_list(wcp_record_pair_raw_name) or is_record(wcp_record_pair_raw_value) or is_list(wcp_record_pair_raw_value) then
            give back nothing
        end
        if is_text(wcp_record_pair_raw_name) and _byte_length(wcp_record_pair_raw_name) > wcp_max_name_length then
            give back nothing
        end
        if is_text(wcp_record_pair_raw_value) and _byte_length(wcp_record_pair_raw_value) > wcp_max_value_length then
            give back nothing
        end
        if is_number(wcp_record_pair_raw_value) and not _is_finite_number(wcp_record_pair_raw_value) then
            give back nothing
        end
        set wcp_record_pair_name to trim(_as_text(wcp_record_pair_raw_name, ""))
        set wcp_record_pair_value to trim(_as_text(wcp_record_pair_raw_value, ""))
        if not _is_valid_cookie_name(wcp_record_pair_name) or not _is_structured_cookie_value(wcp_record_pair_value) then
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
            set wcp_pairs_junk to 0
            set wcp_pairs_bytes to 0
            for each wcp_pairs_header_item in header
                if wcp_pairs_count >= wcp_max_cookie_count then
                    give back wcp_pairs
                end
                if wcp_pairs_junk >= wcp_max_scan_attempts or wcp_pairs_bytes > wcp_max_total_input_bytes then
                    give back []
                end
                if is_text(wcp_pairs_header_item) then
                    set wcp_pairs_before to wcp_pairs_count
                    set wcp_pairs_bytes to wcp_pairs_bytes + _byte_length(wcp_pairs_header_item) + 2
                    if wcp_pairs_bytes > wcp_max_total_input_bytes then
                        give back []
                    end
                    set wcp_pairs_single_result to _single_header_pairs_result(wcp_pairs_header_item)
                    if wcp_pairs_single_result.overflow then
                        give back []
                    end
                    for each wcp_pairs_header_pair in wcp_pairs_single_result.pairs
                        if wcp_pairs_count < wcp_max_cookie_count then
                            set wcp_pairs to push(wcp_pairs, wcp_pairs_header_pair)
                            set wcp_pairs_count to wcp_pairs_count + 1
                        else
                            give back wcp_pairs
                        end
                    end
                    if wcp_pairs_count is wcp_pairs_before then
                        set wcp_pairs_junk to wcp_pairs_junk + 1
                    end
                else if is_record(wcp_pairs_header_item) then
                    set wcp_pairs_bytes to wcp_pairs_bytes + _raw_input_bytes(wcp_pairs_header_item, 3) + 2
                    if wcp_pairs_bytes > wcp_max_total_input_bytes then
                        give back []
                    end
                    set wcp_pairs_record_pair to _record_cookie_pair(wcp_pairs_header_item)
                    if wcp_pairs_record_pair is nothing then
                        set wcp_pairs_junk to wcp_pairs_junk + 1
                    else if wcp_pairs_count < wcp_max_cookie_count then
                        set wcp_pairs to push(wcp_pairs, wcp_pairs_record_pair)
                        set wcp_pairs_count to wcp_pairs_count + 1
                    end
                else
                    set wcp_pairs_junk to wcp_pairs_junk + 1
                end
            end
            give back wcp_pairs
        end
        set wcp_pairs_text_result to _single_header_pairs_result(header)
        if wcp_pairs_text_result.overflow then
            give back []
        end
        give back wcp_pairs_text_result.pairs
    end
    // Parse a Cookie header into a record keyed by cookie name. Later duplicates
    // replace earlier values, matching browser and Go net/http behaviour.
    to parse_cookie_header(header)
        if is_record(header) then
            // Rebuild a validated copy instead of returning the caller's object
            // by reference. Reserved names, control bytes, and oversized fields
            // are dropped exactly as they are for wire headers.
            set wcp_passthrough_map to collections.defaultdict(nothing)
            set wcp_passthrough_count to 0
            set wcp_passthrough_scanned to 0
            set wcp_passthrough_bytes to 0
            for each wcp_passthrough_key in keys(header)
                if wcp_passthrough_count >= wcp_max_cookie_count then
                    break
                end
                if wcp_passthrough_scanned >= wcp_max_scan_attempts or wcp_passthrough_bytes > wcp_max_total_input_bytes then
                    give back collections.namedtuple([], [])
                end
                set wcp_passthrough_scanned to wcp_passthrough_scanned + 1
                set wcp_passthrough_raw_value to collections.field(header, wcp_passthrough_key)
                set wcp_passthrough_name to _as_text(wcp_passthrough_key, "")
                set wcp_passthrough_value to _as_text(wcp_passthrough_raw_value, "")
                set wcp_passthrough_bytes to wcp_passthrough_bytes + _byte_length(wcp_passthrough_name) + _raw_input_bytes(wcp_passthrough_raw_value, 3)
                if wcp_passthrough_bytes > wcp_max_total_input_bytes then
                    give back collections.namedtuple([], [])
                end
                if not is_record(wcp_passthrough_raw_value) and not is_list(wcp_passthrough_raw_value) and _is_valid_cookie_name(wcp_passthrough_name) and _is_structured_cookie_value(wcp_passthrough_value) then
                    // Keys that collapse to the same trimmed name must merge
                    // like wire duplicates: first position, last value. Passing
                    // duplicates to namedtuple would raise on untrusted records.
                    set wcp_passthrough_map to collections.put(wcp_passthrough_map, trim(wcp_passthrough_name), wcp_passthrough_value)
                    set wcp_passthrough_count to wcp_passthrough_count + 1
                end
            end
            give back _entry_map_record(wcp_passthrough_map)
        end
        set wcp_parse_entries to []
        set wcp_parse_index to 0
        for each wcp_parse_pair in _cookie_pairs(header)
            // Sort by [name, index] explicitly. The zero-padded index is an
            // unambiguous tie-breaker, so last-value-wins duplicates never
            // depend on the runtime's sort stability.
            set wcp_parse_index_text to "0000000000" + to_text(wcp_parse_index)
            set wcp_parse_index_key to text.slice(wcp_parse_index_text, length(wcp_parse_index_text) - 10, 10)
            set wcp_parse_sort_key to wcp_parse_pair.name + "\u0000" + wcp_parse_index_key
            set wcp_parse_entries to push(wcp_parse_entries, {name: wcp_parse_pair.name, value: wcp_parse_pair.value, index: wcp_parse_index, sort_key: wcp_parse_sort_key})
            set wcp_parse_index to wcp_parse_index + 1
        end
        set wcp_parse_sorted to sort(wcp_parse_entries, "sort_key")
        set wcp_parse_sorted_length to length(wcp_parse_sorted)
        set wcp_parse_unique to []
        set wcp_parse_pos to 0
        while wcp_parse_pos < wcp_parse_sorted_length
            set wcp_parse_current to wcp_parse_sorted[wcp_parse_pos]
            set wcp_parse_first_index to wcp_parse_current.index
            set wcp_parse_last_index to wcp_parse_current.index
            set wcp_parse_last_value to wcp_parse_current.value
            set wcp_parse_pos to wcp_parse_pos + 1
            while wcp_parse_pos < wcp_parse_sorted_length
                if wcp_parse_sorted[wcp_parse_pos].name is not wcp_parse_current.name then
                    break
                end
                set wcp_parse_candidate to wcp_parse_sorted[wcp_parse_pos]
                if wcp_parse_candidate.index < wcp_parse_first_index then
                    set wcp_parse_first_index to wcp_parse_candidate.index
                end
                if wcp_parse_candidate.index >= wcp_parse_last_index then
                    set wcp_parse_last_index to wcp_parse_candidate.index
                    set wcp_parse_last_value to wcp_parse_candidate.value
                end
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
        if _byte_length(candidate_name) > wcp_max_name_length then
            give back nothing
        end
        if trim(candidate_name) is not name then
            give back nothing
        end
        if not _is_valid_cookie_name(candidate_name) or candidate_value is nothing then
            give back nothing
        end
        if is_record(candidate_value) or is_list(candidate_value) then
            give back nothing
        end
        if is_number(candidate_value) and not _is_finite_number(candidate_value) then
            give back nothing
        end
        if not is_text(candidate_value) and not _is_structured_cookie_value(_as_text(candidate_value, "")) then
            give back nothing
        end
        if is_text(candidate_value) then
            if not _is_structured_cookie_value(candidate_value) then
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
            if wcp_pair_list_scanned >= wcp_max_scan_attempts then
                give back nothing
            end
            set wcp_pair_list_scanned to wcp_pair_list_scanned + 1
            if is_record(wcp_pair_list_item) then
                set wcp_pair_list_candidate to _first_option(wcp_pair_list_item, ["name", "key"], nothing)
                set wcp_pair_list_value to _field(wcp_pair_list_item, "value", nothing)
                set wcp_pair_list_bytes to wcp_pair_list_bytes + _raw_input_bytes(wcp_pair_list_item, 3)
                if wcp_pair_list_bytes > wcp_max_total_input_bytes then
                    give back nothing
                end
                set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                if wcp_pair_list_checked is not nothing then
                    set wcp_pair_list_result to wcp_pair_list_checked
                end
            else if is_list(wcp_pair_list_item) then
                set wcp_pair_list_bytes to wcp_pair_list_bytes + _raw_input_bytes(wcp_pair_list_item, 3)
                if wcp_pair_list_bytes > wcp_max_total_input_bytes then
                    give back nothing
                end
                if length(wcp_pair_list_item) >= 2 then
                    set wcp_pair_list_candidate to wcp_pair_list_item[0]
                    set wcp_pair_list_value to wcp_pair_list_item[1]
                    set wcp_pair_list_checked to _valid_pair_list_candidate(wcp_pair_list_candidate, wcp_pair_list_value, name)
                    if wcp_pair_list_checked is not nothing then
                        set wcp_pair_list_result to wcp_pair_list_checked
                    end
                end
            end
        end
        give back wcp_pair_list_result
    end
    // Direct and nested record lookups must reject the same malformed values
    // as wire parsing: control bytes, oversized text, and containers. Scalar
    // non-text values remain readable for backwards compatibility, except
    // non-finite numbers which fail closed.
    to _validated_lookup_value(value)
        if value is nothing then
            give back nothing
        end
        if is_record(value) or is_list(value) then
            give back nothing
        end
        if is_text(value) then
            if not _is_valid_cookie_value(value) then
                give back nothing
            end
            give back value
        end
        if is_number(value) and not _is_finite_number(value) then
            give back nothing
        end
        give back value
    end
    // Record keys are trimmed for lookup exactly like parse_cookie_header trims
    // structured keys. Exact matches keep precedence; trimmed aliases are
    // scanned with the same scan/byte budgets as other record inputs.
    to _record_trimmed_lookup(record, name)
        if _has_field(record, name) then
            set wcp_rtl_direct to _field(record, name, nothing)
            give back _validated_lookup_value(wcp_rtl_direct)
        end
        set wcp_rtl_found to no
        set wcp_rtl_result to nothing
        set wcp_rtl_scanned to 0
        set wcp_rtl_bytes to 0
        for each wcp_rtl_key in keys(record)
            if wcp_rtl_scanned >= wcp_max_scan_attempts or wcp_rtl_bytes > wcp_max_total_input_bytes then
                give back nothing
            end
            set wcp_rtl_scanned to wcp_rtl_scanned + 1
            set wcp_rtl_key_text to _as_text(wcp_rtl_key, "")
            set wcp_rtl_raw_value to collections.field(record, wcp_rtl_key)
            set wcp_rtl_bytes to wcp_rtl_bytes + _byte_length(wcp_rtl_key_text) + _raw_input_bytes(wcp_rtl_raw_value, 3)
            if wcp_rtl_bytes > wcp_max_total_input_bytes then
                give back nothing
            end
            if trim(wcp_rtl_key_text) is name then
                set wcp_rtl_validated to _validated_lookup_value(wcp_rtl_raw_value)
                if wcp_rtl_validated is not nothing then
                    set wcp_rtl_found to yes
                    set wcp_rtl_result to wcp_rtl_validated
                end
            end
        end
        if wcp_rtl_found then
            give back wcp_rtl_result
        end
        give back nothing
    end
    to get_cookie_value(source, name)
        if not _is_valid_cookie_name(name) then
            give back nothing
        end
        set wcp_get_name to trim(name)
        if is_text(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, wcp_get_name) then
                give back _field(wcp_get_cookies, wcp_get_name, nothing)
            end
            give back nothing
        end
        if is_list(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, wcp_get_name) then
                give back _field(wcp_get_cookies, wcp_get_name, nothing)
            end
            set wcp_get_pair_value to _pair_list_value(source, wcp_get_name)
            if wcp_get_pair_value is not nothing then
                give back wcp_get_pair_value
            end
            give back nothing
        end
        if is_record(source) then
            set wcp_get_direct to _record_trimmed_lookup(source, wcp_get_name)
            if wcp_get_direct is not nothing then
                give back wcp_get_direct
            end
            if _has_field(source, wcp_get_name) then
                give back nothing
            end
            set wcp_get_nested to _field(source, "cookies", nothing)
            if is_record(wcp_get_nested) then
                set wcp_get_nested_value to _record_trimmed_lookup(wcp_get_nested, wcp_get_name)
                if wcp_get_nested_value is not nothing then
                    give back wcp_get_nested_value
                end
            end
            set wcp_get_pairs to _field(source, "pairs", nothing)
            if is_list(wcp_get_pairs) then
                set wcp_get_pair_value to _pair_list_value(wcp_get_pairs, wcp_get_name)
                if wcp_get_pair_value is not nothing then
                    give back wcp_get_pair_value
                end
            end
            give back nothing
        end
        give back nothing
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
            if not _is_finite_number(value) then
                give back ""
            end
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
        if not _is_valid_attribute_name(wcp_attribute_segment_text) then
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
            if _byte_length(value) > wcp_max_attribute_length then
                give back nothing
            end
        end
        if is_number(value) and not _is_finite_number(value) then
            give back nothing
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
        // Unknown structured attributes keep scalar values, but a nested
        // record or list is not a cookie value and would alias caller data.
        if is_record(value) or is_list(value) then
            give back nothing
        end
        give back value
    end
    // Convert an attribute record into entries, dropping invalid values and
    // enforcing the same attribute-count cap as wire parsing.
    to _attribute_entries_from_record(source, canonical)
        set wcp_rec_map to collections.defaultdict(nothing)
        set wcp_rec_count to 0
        set wcp_rec_scanned to 0
        set wcp_rec_bytes to 0
        for each wcp_rec_key in keys(source)
            if wcp_rec_count >= wcp_max_attribute_count then
                give back _entry_map_entries(wcp_rec_map)
            end
            if wcp_rec_scanned >= wcp_max_scan_attempts or wcp_rec_bytes > wcp_max_total_input_bytes then
                give back []
            end
            set wcp_rec_scanned to wcp_rec_scanned + 1
            set wcp_rec_key_text to _as_text(wcp_rec_key, "")
            set wcp_rec_raw_value to collections.field(source, wcp_rec_key)
            set wcp_rec_bytes to wcp_rec_bytes + _byte_length(wcp_rec_key_text) + _raw_input_bytes(wcp_rec_raw_value, 3)
            if wcp_rec_bytes > wcp_max_total_input_bytes then
                give back []
            end
            set wcp_rec_attribute_key to _attribute_key(wcp_rec_key_text)
            if wcp_rec_attribute_key is not "" and _is_valid_attribute_name(wcp_rec_key_text) then
                set wcp_rec_value to _structured_attribute_value(wcp_rec_attribute_key, wcp_rec_raw_value, canonical)
                if wcp_rec_value is not nothing then
                    set wcp_rec_map to collections.put(wcp_rec_map, wcp_rec_attribute_key, wcp_rec_value)
                    set wcp_rec_count to wcp_rec_count + 1
                end
            end
        end
        give back _entry_map_entries(wcp_rec_map)
    end
    to _attribute_entries_from_segments(segments, start)
        set wcp_attr_map to collections.defaultdict(nothing)
        set wcp_attr_count to 0
        set wcp_attr_scanned to 0
        set wcp_attr_segment_length to length(segments)
        set wcp_attr_index to start
        while wcp_attr_index < wcp_attr_segment_length
            if wcp_attr_count >= wcp_max_attribute_count then
                give back _entry_map_entries(wcp_attr_map)
            end
            if wcp_attr_scanned >= wcp_max_scan_attempts then
                give back []
            end
            set wcp_attr_scanned to wcp_attr_scanned + 1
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
                if wcp_attr_key is not "" and _is_valid_attribute_name(wcp_attr_name) then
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
                        set wcp_attr_map to collections.put(wcp_attr_map, wcp_attr_key, wcp_attr_value)
                        set wcp_attr_count to wcp_attr_count + 1
                    end
                end
            end
            set wcp_attr_index to wcp_attr_index + 1
        end
        give back _entry_map_entries(wcp_attr_map)
    end
    to _entries_have_key(entries, key)
        for each wcp_have_key_entry in entries
            if wcp_have_key_entry.key is key then
                give back yes
            end
        end
        give back no
    end
    // SameSite=None requires Secure everywhere attributes are exposed, not
    // only inside parse_set_cookie. Preserve the attribute count cap even when
    // the record is already full by replacing the last non-SameSite entry.
    to _attributes_record(entries)
        set wcp_ar_map to _entries_to_map(entries)
        set wcp_ar_has_none to no
        set wcp_ar_has_secure to no
        set wcp_ar_has_secure_key to no
        for each wcp_ar_entry in wcp_ar_map.entries
            if wcp_ar_entry[0] is "same_site" and wcp_ar_entry[1] is "None" then
                set wcp_ar_has_none to yes
            end
            if wcp_ar_entry[0] is "secure" then
                set wcp_ar_has_secure_key to yes
                if _is_yes(wcp_ar_entry[1]) then
                    set wcp_ar_has_secure to yes
                end
            end
        end
        if wcp_ar_has_none and not wcp_ar_has_secure then
            if wcp_ar_has_secure_key or length(wcp_ar_map.entries) < wcp_max_attribute_count then
                set wcp_ar_map to collections.put(wcp_ar_map, "secure", yes)
            else
                set wcp_ar_entries to _entry_map_entries(wcp_ar_map)
                set wcp_ar_trimmed to []
                set wcp_ar_drop_index to -1
                set wcp_ar_scan to 0
                while wcp_ar_scan < length(wcp_ar_entries)
                    if wcp_ar_entries[wcp_ar_scan].key is not "same_site" then
                        set wcp_ar_drop_index to wcp_ar_scan
                    end
                    set wcp_ar_scan to wcp_ar_scan + 1
                end
                set wcp_ar_scan to 0
                while wcp_ar_scan < length(wcp_ar_entries)
                    if wcp_ar_scan is not wcp_ar_drop_index then
                        append("wcp_ar_trimmed", wcp_ar_entries[wcp_ar_scan])
                    end
                    set wcp_ar_scan to wcp_ar_scan + 1
                end
                if wcp_ar_drop_index >= 0 then
                    set wcp_ar_map to _entries_to_map(wcp_ar_trimmed)
                    set wcp_ar_map to collections.put(wcp_ar_map, "secure", yes)
                end
            end
        end
        give back _entry_map_record(wcp_ar_map)
    end
    to _parse_set_cookie_record(name, value, attr_entries)
        set wcp_set_attributes to _attributes_record(attr_entries)
        // Enforce cookie-prefix invariants against attributes actually observed
        // on the wire, before SameSite=None adds its Secure companion. A cookie
        // that only becomes Secure through normalisation must not qualify as
        // __Secure-/__Host-, and an empty or malformed Domain still counts as
        // an observed Domain attribute for __Host-.
        set wcp_set_raw_secure to no
        set wcp_set_raw_has_domain to no
        set wcp_set_raw_path to nothing
        for each wcp_set_raw_entry in attr_entries
            if wcp_set_raw_entry.key is "secure" and _is_yes(wcp_set_raw_entry.value) then
                set wcp_set_raw_secure to yes
            end
            if wcp_set_raw_entry.key is "domain" then
                set wcp_set_raw_has_domain to yes
            end
            if wcp_set_raw_entry.key is "path" then
                set wcp_set_raw_path to wcp_set_raw_entry.value
            end
        end
        if starts_with(name, "__Secure-") and not wcp_set_raw_secure then
            give back _parse_set_cookie_record("", "", [])
        end
        if starts_with(name, "__Host-") then
            if not wcp_set_raw_secure or wcp_set_raw_path is not "/" or wcp_set_raw_has_domain then
                give back _parse_set_cookie_record("", "", [])
            end
        end
        set wcp_set_names to ["name", "value", "path", "domain", "expires", "max_age", "same_site", "secure", "http_only", "partitioned", "priority", "attributes"]
        set wcp_set_values to [name, value, _field(wcp_set_attributes, "path", nothing), _field(wcp_set_attributes, "domain", nothing), _field(wcp_set_attributes, "expires", nothing), _field(wcp_set_attributes, "max_age", nothing), _field(wcp_set_attributes, "same_site", nothing), _is_yes(_field(wcp_set_attributes, "secure", no)), _is_yes(_field(wcp_set_attributes, "http_only", no)), _is_yes(_field(wcp_set_attributes, "partitioned", no)), _field(wcp_set_attributes, "priority", nothing), wcp_set_attributes]
        give back collections.namedtuple(wcp_set_names, wcp_set_values)
    end
    to _segments_have_attribute(segments, start, wanted_key)
        set wcp_sha_index to start
        while wcp_sha_index < length(segments)
            set wcp_sha_part to trim(segments[wcp_sha_index])
            if wcp_sha_part is not "" then
                set wcp_sha_equals to text.index_of(wcp_sha_part, "=")
                set wcp_sha_name to wcp_sha_part
                if wcp_sha_equals is not nothing then
                    set wcp_sha_name to trim(text.slice(wcp_sha_part, 0, wcp_sha_equals))
                end
                if _is_valid_attribute_name(wcp_sha_name) and _attribute_key(wcp_sha_name) is wanted_key then
                    give back yes
                end
            end
            set wcp_sha_index to wcp_sha_index + 1
        end
        give back no
    end
    // RFC 6265bis requires Partitioned cookies to be Secure. On wire text we
    // drop Partitioned when no Secure attribute was observed instead of
    // auto-repairing the header with a Secure attribute that was never sent.
    to _filter_wire_partitioned(attr_entries)
        set wcp_fwp_secure to no
        for each wcp_fwp_entry in attr_entries
            if wcp_fwp_entry.key is "secure" and _is_yes(wcp_fwp_entry.value) then
                set wcp_fwp_secure to yes
            end
        end
        if wcp_fwp_secure then
            give back attr_entries
        end
        set wcp_fwp_kept to []
        for each wcp_fwp_entry in attr_entries
            if wcp_fwp_entry.key is not "partitioned" then
                set wcp_fwp_kept to push(wcp_fwp_kept, wcp_fwp_entry)
            end
        end
        give back wcp_fwp_kept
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
            give back _parse_set_cookie_record("", "", _filter_wire_partitioned(_attribute_entries_from_segments(wcp_set_segments, 0)))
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
        set wcp_set_raw_value to trim(text.slice(wcp_set_first, wcp_set_equals + 1, length(wcp_set_first) - wcp_set_equals - 1))
        set wcp_set_value to _unquote(wcp_set_raw_value)
        if not _is_valid_cookie_value(wcp_set_value) then
            give back _parse_set_cookie_record("", "", [])
        end
        // Unquoted commas would merge cookies when a Set-Cookie header list
        // is joined or re-split downstream, so reject them on the wire value.
        set wcp_set_quoted to no
        if length(wcp_set_raw_value) >= 2 and starts_with(wcp_set_raw_value, "\"") and ends_with(wcp_set_raw_value, "\"") then
            set wcp_set_quoted to yes
        end
        if not wcp_set_quoted and text.index_of(wcp_set_value, ",") is not nothing then
            give back _parse_set_cookie_record("", "", [])
        end
        if starts_with(wcp_set_name, "__Host-") and _segments_have_attribute(wcp_set_segments, 1, "domain") then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_attr_entries to _attribute_entries_from_segments(wcp_set_segments, 1)
        give back _parse_set_cookie_record(wcp_set_name, wcp_set_value, _filter_wire_partitioned(wcp_set_attr_entries))
    end
    to _attribute_entries_from_list(items, canonical)
        set wcp_attr_list_map to collections.defaultdict(nothing)
        set wcp_attr_list_count to 0
        set wcp_attr_list_scanned to 0
        set wcp_attr_list_bytes to 0
        for each wcp_attr_list_item in items
            if wcp_attr_list_count >= wcp_max_attribute_count then
                give back _entry_map_entries(wcp_attr_list_map)
            end
            if wcp_attr_list_scanned >= wcp_max_scan_attempts or wcp_attr_list_bytes > wcp_max_total_input_bytes then
                give back []
            end
            set wcp_attr_list_scanned to wcp_attr_list_scanned + 1
            set wcp_attr_list_bytes to wcp_attr_list_bytes + _raw_input_bytes(wcp_attr_list_item, 3) + 2
            if wcp_attr_list_bytes > wcp_max_total_input_bytes then
                give back []
            end
            if is_record(wcp_attr_list_item) then
                if _has_field(wcp_attr_list_item, "name") then
                    set wcp_attr_list_raw_key to _as_text(_field(wcp_attr_list_item, "name", ""), "")
                    set wcp_attr_list_raw_value to _field(wcp_attr_list_item, "value", yes)
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and _is_valid_attribute_name(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_map to collections.put(wcp_attr_list_map, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                else if _has_field(wcp_attr_list_item, "key") then
                    set wcp_attr_list_raw_key to _as_text(_field(wcp_attr_list_item, "key", ""), "")
                    set wcp_attr_list_raw_value to _field(wcp_attr_list_item, "value", yes)
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and _is_valid_attribute_name(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_map to collections.put(wcp_attr_list_map, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_list(wcp_attr_list_item) then
                if length(wcp_attr_list_item) >= 2 then
                    set wcp_attr_list_raw_key to _as_text(wcp_attr_list_item[0], "")
                    set wcp_attr_list_raw_value to wcp_attr_list_item[1]
                    set wcp_attr_list_key to _attribute_key(wcp_attr_list_raw_key)
                    if wcp_attr_list_key is not "" and _is_valid_attribute_name(wcp_attr_list_raw_key) then
                        set wcp_attr_list_value to _structured_attribute_value(wcp_attr_list_key, wcp_attr_list_raw_value, canonical)
                        if wcp_attr_list_value is not nothing then
                            set wcp_attr_list_map to collections.put(wcp_attr_list_map, wcp_attr_list_key, wcp_attr_list_value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            else if is_text(wcp_attr_list_item) then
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
                                give back _entry_map_entries(wcp_attr_list_map)
                            end
                            set wcp_attr_list_map to collections.put(wcp_attr_list_map, wcp_attr_list_entry.key, wcp_attr_list_entry.value)
                            set wcp_attr_list_count to wcp_attr_list_count + 1
                        end
                    end
                end
            end
        end
        give back _entry_map_entries(wcp_attr_list_map)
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
    to _structured_mentions_domain(value)
        set wcp_smd_nodes to 0
        set wcp_smd_work to collections.deque([[value, 0]])
        while length(wcp_smd_work) > 0
            set wcp_smd_popped to collections.pop_right(wcp_smd_work)
            set wcp_smd_work to wcp_smd_popped.deque
            set wcp_smd_task to wcp_smd_popped.value
            set wcp_smd_item to wcp_smd_task[0]
            set wcp_smd_depth to wcp_smd_task[1]
            set wcp_smd_nodes to wcp_smd_nodes + 1
            if wcp_smd_nodes > wcp_max_raw_nodes then
                give back yes
            end
            if is_record(wcp_smd_item) then
                for each wcp_smd_key in keys(wcp_smd_item)
                    if _attribute_key(_as_text(wcp_smd_key, "")) is "domain" then
                        give back yes
                    end
                end
                if (_has_field(wcp_smd_item, "key") or _has_field(wcp_smd_item, "name")) and _has_field(wcp_smd_item, "value") then
                    set wcp_smd_entry_name to _first_option(wcp_smd_item, ["key", "name"], nothing)
                    if is_text(wcp_smd_entry_name) and _attribute_key(wcp_smd_entry_name) is "domain" then
                        give back yes
                    end
                end
            else if is_text(wcp_smd_item) then
                set wcp_smd_segments to _split_plain(wcp_smd_item, ";")
                for each wcp_smd_segment in wcp_smd_segments
                    set wcp_smd_part to trim(wcp_smd_segment)
                    if wcp_smd_part is not "" then
                        set wcp_smd_equals to text.index_of(wcp_smd_part, "=")
                        set wcp_smd_name to wcp_smd_part
                        if wcp_smd_equals is not nothing then
                            set wcp_smd_name to trim(text.slice(wcp_smd_part, 0, wcp_smd_equals))
                        end
                        if _attribute_key(wcp_smd_name) is "domain" then
                            give back yes
                        end
                    end
                end
            else if is_list(wcp_smd_item) and wcp_smd_depth < 16 then
                for each wcp_smd_child in wcp_smd_item
                    set wcp_smd_work to collections.push_right(wcp_smd_work, [wcp_smd_child, wcp_smd_depth + 1])
                end
            end
        end
        give back no
    end
    // Validate and rebuild a structured cookie record instead of returning or
    // appending the caller's object by reference.
    to _parse_set_cookie_record_input(record)
        if not is_record(record) then
            give back _parse_set_cookie_text(record)
        end
        if _has_field(record, "name") or _has_field(record, "key") or _has_field(record, "value") then
            set wcp_rec_cookie_raw_name to _first_option(record, ["name", "key"], "")
            set wcp_rec_cookie_raw_value to _field(record, "value", "")
            if is_record(wcp_rec_cookie_raw_name) or is_list(wcp_rec_cookie_raw_name) or is_record(wcp_rec_cookie_raw_value) or is_list(wcp_rec_cookie_raw_value) then
                give back _parse_set_cookie_record("", "", [])
            end
            set wcp_rec_cookie_name to trim(_as_text(wcp_rec_cookie_raw_name, ""))
            set wcp_rec_cookie_value to _as_text(wcp_rec_cookie_raw_value, "")
            if not _is_valid_cookie_name(wcp_rec_cookie_name) or not _is_structured_cookie_value(wcp_rec_cookie_value) then
                give back _parse_set_cookie_record("", "", [])
            end
            if starts_with(wcp_rec_cookie_name, "__Host-") then
                for each wcp_rec_host_key in keys(record)
                    set wcp_rec_host_key_text to _as_text(wcp_rec_host_key, "")
                    if wcp_rec_host_key_text is not "name" and wcp_rec_host_key_text is not "key" and wcp_rec_host_key_text is not "value" and wcp_rec_host_key_text is not "raw" then
                        if _attribute_key(wcp_rec_host_key_text) is "domain" then
                            if wcp_rec_host_key_text is not "attributes" then
                                give back _parse_set_cookie_record("", "", [])
                            end
                        end
                    end
                end
            end
            set wcp_rec_cookie_map to collections.defaultdict(nothing)
            set wcp_rec_cookie_count to 0
            set wcp_rec_cookie_scanned to 0
            set wcp_rec_cookie_bytes to 0
            for each wcp_rec_cookie_key in keys(record)
                if wcp_rec_cookie_count >= wcp_max_attribute_count then
                    break
                end
                if wcp_rec_cookie_scanned >= wcp_max_scan_attempts or wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    give back _parse_set_cookie_record("", "", [])
                end
                if wcp_rec_cookie_key is not "name" and wcp_rec_cookie_key is not "key" and wcp_rec_cookie_key is not "value" and wcp_rec_cookie_key is not "raw" and wcp_rec_cookie_key is not "attributes" then
                    set wcp_rec_cookie_scanned to wcp_rec_cookie_scanned + 1
                    set wcp_rec_cookie_key_text to _as_text(wcp_rec_cookie_key, "")
                    set wcp_rec_cookie_raw_value to collections.field(record, wcp_rec_cookie_key)
                    set wcp_rec_cookie_bytes to wcp_rec_cookie_bytes + _byte_length(wcp_rec_cookie_key_text) + _raw_input_bytes(wcp_rec_cookie_raw_value, 3)
                    if wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                        give back _parse_set_cookie_record("", "", [])
                    end
                    set wcp_rec_cookie_attr_key to _attribute_key(wcp_rec_cookie_key_text)
                    if wcp_rec_cookie_attr_key is not "" and _is_valid_attribute_name(wcp_rec_cookie_key_text) then
                        set wcp_rec_cookie_attr_value to _structured_attribute_value(wcp_rec_cookie_attr_key, wcp_rec_cookie_raw_value, yes)
                        if wcp_rec_cookie_attr_value is not nothing then
                            set wcp_rec_cookie_map to collections.put(wcp_rec_cookie_map, wcp_rec_cookie_attr_key, wcp_rec_cookie_attr_value)
                            set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                        end
                    end
                end
            end
            if _has_field(record, "attributes") then
                set wcp_rec_cookie_nested to _field(record, "attributes", nothing)
                if _raw_input_bytes(wcp_rec_cookie_nested, 3) + wcp_rec_cookie_bytes > wcp_max_total_input_bytes then
                    give back _parse_set_cookie_record("", "", [])
                end
                for each wcp_rec_cookie_nested_entry in _nested_attribute_entries(wcp_rec_cookie_nested)
                    if wcp_rec_cookie_count < wcp_max_attribute_count then
                        set wcp_rec_cookie_map to collections.put(wcp_rec_cookie_map, wcp_rec_cookie_nested_entry.key, wcp_rec_cookie_nested_entry.value)
                        set wcp_rec_cookie_count to wcp_rec_cookie_count + 1
                    end
                end
            end
            if starts_with(wcp_rec_cookie_name, "__Host-") and _has_field(record, "attributes") then
                if _structured_mentions_domain(_field(record, "attributes", nothing)) then
                    give back _parse_set_cookie_record("", "", [])
                end
            end
            give back _parse_set_cookie_record(wcp_rec_cookie_name, wcp_rec_cookie_value, _entry_map_entries(wcp_rec_cookie_map))
        end
        if _has_field(record, "attributes") then
            set wcp_rec_nested_attrs to _field(record, "attributes", nothing)
            if is_record(wcp_rec_nested_attrs) or is_list(wcp_rec_nested_attrs) or is_text(wcp_rec_nested_attrs) then
                give back _parse_set_cookie_record("", "", _nested_attribute_entries(wcp_rec_nested_attrs))
            end
            set wcp_rec_attrs_map to collections.defaultdict(nothing)
            set wcp_rec_attrs_count to 0
            set wcp_rec_attrs_scanned to 0
            set wcp_rec_attrs_bytes to 0
            for each wcp_rec_attrs_key in keys(record)
                if wcp_rec_attrs_count >= wcp_max_attribute_count then
                    break
                end
                if wcp_rec_attrs_scanned >= wcp_max_scan_attempts or wcp_rec_attrs_bytes > wcp_max_total_input_bytes then
                    give back _parse_set_cookie_record("", "", [])
                end
                if wcp_rec_attrs_key is not "attributes" then
                    set wcp_rec_attrs_scanned to wcp_rec_attrs_scanned + 1
                    set wcp_rec_attrs_key_text to _as_text(wcp_rec_attrs_key, "")
                    set wcp_rec_attrs_raw_value to collections.field(record, wcp_rec_attrs_key)
                    set wcp_rec_attrs_bytes to wcp_rec_attrs_bytes + _byte_length(wcp_rec_attrs_key_text) + _raw_input_bytes(wcp_rec_attrs_raw_value, 3)
                    if wcp_rec_attrs_bytes > wcp_max_total_input_bytes then
                        give back _parse_set_cookie_record("", "", [])
                    end
                    set wcp_rec_attrs_norm_key to _attribute_key(wcp_rec_attrs_key_text)
                    if wcp_rec_attrs_norm_key is not "" and _is_valid_attribute_name(wcp_rec_attrs_key_text) then
                        set wcp_rec_attrs_value to _structured_attribute_value(wcp_rec_attrs_norm_key, wcp_rec_attrs_raw_value, yes)
                        if wcp_rec_attrs_value is not nothing then
                            set wcp_rec_attrs_map to collections.put(wcp_rec_attrs_map, wcp_rec_attrs_norm_key, wcp_rec_attrs_value)
                            set wcp_rec_attrs_count to wcp_rec_attrs_count + 1
                        end
                    end
                end
            end
            give back _parse_set_cookie_record("", "", _entry_map_entries(wcp_rec_attrs_map))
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
            set wcp_set_list_junk to 0
            for each wcp_set_list_item in header
                if wcp_set_list_count >= wcp_max_cookie_count then
                    give back wcp_set_list_result
                end
                set wcp_set_list_bytes to wcp_set_list_bytes + _raw_input_bytes(wcp_set_list_item, 3) + 2
                if wcp_set_list_bytes > wcp_max_total_input_bytes then
                    give back []
                end
                if is_record(wcp_set_list_item) then
                    set wcp_set_list_entry to _parse_set_cookie_record_input(wcp_set_list_item)
                else
                    set wcp_set_list_entry to _parse_set_cookie_text(wcp_set_list_item)
                end
                if wcp_set_list_entry.name is "" then
                    set wcp_set_list_junk to wcp_set_list_junk + 1
                    if wcp_set_list_junk > wcp_max_scan_attempts then
                        give back []
                    end
                else
                    append("wcp_set_list_result", wcp_set_list_entry)
                end
                set wcp_set_list_count to wcp_set_list_count + 1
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
            set wcp_attrs_map to collections.defaultdict(nothing)
            set wcp_attrs_count to 0
            set wcp_attrs_scanned to 0
            set wcp_attrs_bytes to 0
            for each wcp_attrs_key in keys(source)
                if wcp_attrs_count >= wcp_max_attribute_count then
                    give back _attributes_record(_entry_map_entries(wcp_attrs_map))
                end
                if wcp_attrs_scanned >= wcp_max_scan_attempts or wcp_attrs_bytes > wcp_max_total_input_bytes then
                    give back collections.namedtuple([], [])
                end
                if wcp_attrs_key is not "name" and wcp_attrs_key is not "key" and wcp_attrs_key is not "value" and wcp_attrs_key is not "raw" and wcp_attrs_key is not "attributes" then
                    set wcp_attrs_scanned to wcp_attrs_scanned + 1
                    set wcp_attrs_raw_key to _as_text(wcp_attrs_key, "")
                    set wcp_attrs_raw_value to collections.field(source, wcp_attrs_key)
                    set wcp_attrs_bytes to wcp_attrs_bytes + _byte_length(wcp_attrs_raw_key) + _raw_input_bytes(wcp_attrs_raw_value, 3)
                    if wcp_attrs_bytes > wcp_max_total_input_bytes then
                        give back collections.namedtuple([], [])
                    end
                    set wcp_attrs_norm_key to _attribute_key(wcp_attrs_raw_key)
                    if wcp_attrs_norm_key is not "" and _is_valid_attribute_name(wcp_attrs_raw_key) then
                        set wcp_attrs_value to _structured_attribute_value(wcp_attrs_norm_key, wcp_attrs_raw_value, no)
                        if wcp_attrs_value is not nothing then
                            set wcp_attrs_map to collections.put(wcp_attrs_map, wcp_attrs_norm_key, wcp_attrs_value)
                            set wcp_attrs_count to wcp_attrs_count + 1
                        end
                    end
                end
            end
            give back _attributes_record(_entry_map_entries(wcp_attrs_map))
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
        if is_record(value) or is_list(value) then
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
        set wcp_output_value to yes
        if not _is_flag_attribute(key) then
            set wcp_output_equals to text.index_of(rendered, "=")
            if wcp_output_equals is nothing then
                set wcp_output_value to nothing
            else
                set wcp_output_value to text.slice(rendered, wcp_output_equals + 1, length(rendered) - wcp_output_equals - 1)
            end
        end
        set wcp_output_state to {chunks: push(state.chunks, rendered), bytes: state.bytes + wcp_output_cost, attrs: push(state.attrs, [key, wcp_output_value])}
        give back [wcp_output_state, push(emitted, key)]
    end
    to _append_rendered_attribute(state, key, rendered, emitted)
        set wcp_rendered_before_state to state
        set wcp_rendered_before_emitted to emitted
        set wcp_rendered_applied to _append_output_attribute(state, key, rendered, emitted)
        set wcp_rendered_state to wcp_rendered_applied[0]
        set wcp_rendered_emitted to wcp_rendered_applied[1]
        if _has_name(wcp_rendered_emitted, key) and key is "same_site" and rendered is "SameSite=None" and not _has_name(wcp_rendered_emitted, "secure") then
            set wcp_rendered_secure to _append_output_attribute(wcp_rendered_state, "secure", "Secure", wcp_rendered_emitted)
            set wcp_rendered_state to wcp_rendered_secure[0]
            set wcp_rendered_emitted to wcp_rendered_secure[1]
            // If the byte cap prevented the mandatory Secure companion, roll
            // back SameSite=None rather than emit an unsafe header.
            if not _has_name(wcp_rendered_emitted, "secure") then
                give back [wcp_rendered_before_state, wcp_rendered_before_emitted]
            end
        end
        give back [wcp_rendered_state, wcp_rendered_emitted]
    end
    // Append one textual extra attribute. Bare tokens keep their previous
    // spelling; name=value text is routed through the normal renderer so known
    // attributes are validated, canonicalised, and cannot duplicate an option.
    to _append_extra_text(state, raw, emitted)
        if _byte_length(raw) > wcp_max_attribute_length then
            give back [state, emitted]
        end
        set wcp_extra_text to trim(raw)
        if wcp_extra_text is "" then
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
    // A structured extra record without a value is a flag when the key is a
    // known flag (or an unknown extension), but must not invent a value for a
    // value-required attribute such as Path or SameSite.
    to _extra_record_value(item, key)
        if _has_field(item, "value") then
            give back _field(item, "value", nothing)
        end
        if _is_known_attribute(key) and not _is_flag_attribute(key) then
            give back nothing
        end
        give back yes
    end
    to _append_extra_attributes(state, extra, emitted)
        set wcp_extra_initial_state to state
        set wcp_extra_initial_emitted to emitted
        set wcp_extra_count to 0
        set wcp_extra_scanned to 0
        set wcp_extra_bytes to 0
        if is_list(extra) then
            for each wcp_extra_item in extra
                if wcp_extra_count >= wcp_max_attribute_count then
                    give back [state, emitted]
                end
                if wcp_extra_scanned >= wcp_max_scan_attempts then
                    give back [wcp_extra_initial_state, wcp_extra_initial_emitted]
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                set wcp_extra_bytes to wcp_extra_bytes + _raw_input_bytes(wcp_extra_item, 3) + 2
                if wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back [wcp_extra_initial_state, wcp_extra_initial_emitted]
                end
                if is_text(wcp_extra_item) and _byte_length(wcp_extra_item) > wcp_max_attribute_length then
                    // Oversized textual extras are dropped before trimming/scanning.
                else if is_record(wcp_extra_item) then
                    if _has_field(wcp_extra_item, "name") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "name", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _extra_record_value(wcp_extra_item, wcp_extra_key))
                            set wcp_extra_before_len to length(emitted)
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            if length(emitted) > wcp_extra_before_len then
                                set wcp_extra_count to wcp_extra_count + 1
                            end
                        end
                    else if _has_field(wcp_extra_item, "key") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "key", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _extra_record_value(wcp_extra_item, wcp_extra_key))
                            set wcp_extra_before_len to length(emitted)
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            if length(emitted) > wcp_extra_before_len then
                                set wcp_extra_count to wcp_extra_count + 1
                            end
                        end
                    end
                else if is_list(wcp_extra_item) then
                    if length(wcp_extra_item) >= 2 then
                        set wcp_extra_raw_name to _as_text(wcp_extra_item[0], "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, wcp_extra_item[1])
                            set wcp_extra_before_len to length(emitted)
                            set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                            set state to wcp_extra_applied[0]
                            set emitted to wcp_extra_applied[1]
                            if length(emitted) > wcp_extra_before_len then
                                set wcp_extra_count to wcp_extra_count + 1
                            end
                        end
                    end
                else if is_text(wcp_extra_item) then
                    set wcp_extra_before_len to length(emitted)
                    set wcp_extra_applied to _append_extra_text(state, wcp_extra_item, emitted)
                    set state to wcp_extra_applied[0]
                    set emitted to wcp_extra_applied[1]
                    if length(emitted) > wcp_extra_before_len then
                        set wcp_extra_count to wcp_extra_count + 1
                    end
                end
            end
        else if is_record(extra) then
            for each wcp_extra_key_raw in keys(extra)
                if wcp_extra_count >= wcp_max_attribute_count then
                    give back [state, emitted]
                end
                if wcp_extra_scanned >= wcp_max_scan_attempts or wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back [wcp_extra_initial_state, wcp_extra_initial_emitted]
                end
                set wcp_extra_scanned to wcp_extra_scanned + 1
                set wcp_extra_raw_value to collections.field(extra, wcp_extra_key_raw)
                set wcp_extra_bytes to wcp_extra_bytes + _byte_length(_as_text(wcp_extra_key_raw, "")) + _raw_input_bytes(wcp_extra_raw_value, 3)
                if wcp_extra_bytes > wcp_max_total_input_bytes then
                    give back [wcp_extra_initial_state, wcp_extra_initial_emitted]
                end
                set wcp_extra_key to _attribute_key(wcp_extra_key_raw)
                if wcp_extra_key is not "" and not _has_name(emitted, wcp_extra_key) then
                    set wcp_extra_rendered to _render_attribute(wcp_extra_key_raw, wcp_extra_raw_value)
                    set wcp_extra_before_len to length(emitted)
                    set wcp_extra_applied to _append_rendered_attribute(state, wcp_extra_key, wcp_extra_rendered, emitted)
                    set state to wcp_extra_applied[0]
                    set emitted to wcp_extra_applied[1]
                    if length(emitted) > wcp_extra_before_len then
                        set wcp_extra_count to wcp_extra_count + 1
                    end
                end
            end
        else if is_text(extra) then
            if _byte_length(extra) > wcp_max_total_input_bytes then
                give back [wcp_extra_initial_state, wcp_extra_initial_emitted]
            end
            if _byte_length(extra) <= wcp_max_attribute_length then
                set wcp_extra_applied to _append_extra_text(state, extra, emitted)
                set state to wcp_extra_applied[0]
                set emitted to wcp_extra_applied[1]
            end
        end
        give back [state, emitted]
    end
    to _option_merge_key(key)
        set wcp_omk_text to _as_text(key, "")
        set wcp_omk_norm to _attribute_key(wcp_omk_text)
        if wcp_omk_norm is "" then
            give back wcp_omk_text
        end
        give back wcp_omk_norm
    end
    // Merge two option records by canonical attribute key. Identical duplicate
    // spellings are harmless; two different non-empty values for the same
    // option fail closed instead of silently dropping one source.
    to _merge_option_records(base, extra)
        set wcp_mor_map to collections.defaultdict(nothing)
        set wcp_mor_keys to collections.defaultdict(nothing)
        if is_record(base) then
            for each wcp_mor_base_key in keys(base)
                set wcp_mor_base_canon to _option_merge_key(wcp_mor_base_key)
                set wcp_mor_base_list to collections.get(wcp_mor_keys, wcp_mor_base_canon).value
                if not is_list(wcp_mor_base_list) then
                    set wcp_mor_base_list to []
                end
                set wcp_mor_base_list to push(wcp_mor_base_list, wcp_mor_base_key)
                set wcp_mor_keys to collections.put(wcp_mor_keys, wcp_mor_base_canon, wcp_mor_base_list)
                set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_base_key, collections.field(base, wcp_mor_base_key))
            end
        end
        if is_record(extra) then
            for each wcp_mor_extra_key in keys(extra)
                set wcp_mor_canon to _option_merge_key(wcp_mor_extra_key)
                set wcp_mor_new_value to collections.field(extra, wcp_mor_extra_key)
                set wcp_mor_existing_list to collections.get(wcp_mor_keys, wcp_mor_canon).value
                set wcp_mor_handled to no
                if is_list(wcp_mor_existing_list) then
                    if length(wcp_mor_existing_list) > 0 then
                        for each wcp_mor_existing_key in wcp_mor_existing_list
                            set wcp_mor_old_value to collections.get(wcp_mor_map, wcp_mor_existing_key).value
                            if wcp_mor_old_value is not nothing and wcp_mor_new_value is not nothing and wcp_mor_old_value is not wcp_mor_new_value then
                                give back nothing
                            end
                        end
                        set wcp_mor_target_key to wcp_mor_existing_list[0]
                        if wcp_mor_new_value is not nothing then
                            set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_target_key, wcp_mor_new_value)
                        end
                        set wcp_mor_handled to yes
                    end
                end
                if not wcp_mor_handled then
                    set wcp_mor_map to collections.put(wcp_mor_map, wcp_mor_extra_key, wcp_mor_new_value)
                    set wcp_mor_keys to collections.put(wcp_mor_keys, wcp_mor_canon, [wcp_mor_extra_key])
                end
            end
        end
        give back _entry_map_record(wcp_mor_map)
    end
    // Build a Set-Cookie value. It accepts either (name, value, options) or a
    // single cookie record containing name, value, and attribute fields.
    to serialize_cookie(name, value, options)
        set wcp_serialize_record_form to no
        set wcp_serialize_options to options
        set wcp_serialize_option_layers to []
        if is_record(name) then
            set wcp_serialize_record_form to yes
            set wcp_serialize_options to name
            set wcp_serialize_raw_name to _first_option(name, ["name", "key"], "")
            set wcp_serialize_raw_value to _first_option(name, ["value"], "")
            if is_record(wcp_serialize_raw_name) or is_list(wcp_serialize_raw_name) or is_record(wcp_serialize_raw_value) or is_list(wcp_serialize_raw_value) then
                give back ""
            end
            set wcp_serialize_name to _as_text(wcp_serialize_raw_name, "")
            set wcp_serialize_value to _as_text(wcp_serialize_raw_value, "")
            if is_record(value) then
                set wcp_serialize_option_layers to push(wcp_serialize_option_layers, value)
            end
            if is_record(options) then
                set wcp_serialize_option_layers to push(wcp_serialize_option_layers, options)
            end
        else if is_record(value) and options is nothing then
            set wcp_serialize_record_form to yes
            set wcp_serialize_options to value
            set wcp_serialize_raw_value to _first_option(value, ["value"], "")
            if is_record(name) or is_list(name) or is_record(wcp_serialize_raw_value) or is_list(wcp_serialize_raw_value) then
                give back ""
            end
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(wcp_serialize_raw_value, "")
        else
            if is_record(name) or is_list(name) or is_record(value) or is_list(value) then
                give back ""
            end
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(value, "")
        end
        if not is_record(wcp_serialize_options) then
            set wcp_serialize_options to {}
        end
        if _has_field(wcp_serialize_options, "options") then
            set wcp_serialize_nested_options to _field(wcp_serialize_options, "options", nothing)
            if is_record(wcp_serialize_nested_options) then
                set wcp_serialize_ordered_layers to [wcp_serialize_nested_options]
                for each wcp_serialize_existing_layer in wcp_serialize_option_layers
                    set wcp_serialize_ordered_layers to push(wcp_serialize_ordered_layers, wcp_serialize_existing_layer)
                end
                set wcp_serialize_option_layers to wcp_serialize_ordered_layers
            end
        end
        if length(wcp_serialize_option_layers) > 0 then
            // Nested options first, then explicit option layers already in order.
            set wcp_serialize_merged_options to wcp_serialize_options
            set wcp_serialize_layer_index to 0
            while wcp_serialize_layer_index < length(wcp_serialize_option_layers)
                set wcp_serialize_merged_options to _merge_option_records(wcp_serialize_merged_options, wcp_serialize_option_layers[wcp_serialize_layer_index])
                if wcp_serialize_merged_options is nothing then
                    give back ""
                end
                set wcp_serialize_layer_index to wcp_serialize_layer_index + 1
            end
            set wcp_serialize_options to wcp_serialize_merged_options
        end
        if wcp_serialize_record_form and not _is_structured_cookie_value(wcp_serialize_value) then
            give back ""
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
        set wcp_serialize_path to trim(_option_text(_first_option(wcp_serialize_options, ["path", "Path"], nothing)))
        set wcp_serialize_domain to trim(_option_text(_first_option(wcp_serialize_options, ["domain", "Domain"], nothing)))
        set wcp_serialize_same_site_text to ""
        set wcp_serialize_same_site to _first_option(wcp_serialize_options, ["same_site", "same-site", "sameSite", "samesite", "SameSite"], nothing)
        if wcp_serialize_same_site is not nothing and wcp_serialize_same_site is not no then
            set wcp_serialize_same_site_text to _same_site(wcp_serialize_same_site)
        end
        set wcp_serialize_secure_requested to no
        if _is_yes(_first_option(wcp_serialize_options, ["secure", "Secure"], no)) or wcp_serialize_same_site_text is "None" then
            set wcp_serialize_secure_requested to yes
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
        set wcp_serialize_state to {chunks: [wcp_serialize_base], bytes: wcp_serialize_base_bytes, attrs: []}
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
        set wcp_serialize_expires to trim(_option_text(_first_option(wcp_serialize_options, ["expires", "Expires"], nothing)))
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
            set wcp_serialize_applied to _append_rendered_attribute(wcp_serialize_state, "same_site", "SameSite=" + wcp_serialize_same_site_text, wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
        end
        if wcp_serialize_secure_requested and not _has_name(wcp_serialize_emitted, "secure") then
            set wcp_serialize_applied to _append_output_attribute(wcp_serialize_state, "secure", "Secure", wcp_serialize_emitted)
            set wcp_serialize_state to wcp_serialize_applied[0]
            set wcp_serialize_emitted to wcp_serialize_applied[1]
            if not _has_name(wcp_serialize_emitted, "secure") and _has_name(wcp_serialize_emitted, "same_site") and wcp_serialize_same_site_text is "None" then
                give back ""
            end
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
        // Cookie prefixes are part of the wire contract. Enforce them against
        // the normalized emitted attribute values collected during rendering,
        // not by string-matching serialized chunks, so extras cannot smuggle
        // Domain, a non-root Path, or a missing Secure past the checks.
        if starts_with(wcp_serialize_trimmed_name, "__Secure-") or starts_with(wcp_serialize_trimmed_name, "__Host-") then
            set wcp_serialize_secure_ok to no
            set wcp_serialize_path_ok to no
            set wcp_serialize_domain_seen to no
            for each wcp_serialize_attr in wcp_serialize_state.attrs
                if wcp_serialize_attr[0] is "secure" and _is_yes(wcp_serialize_attr[1]) then
                    set wcp_serialize_secure_ok to yes
                else if wcp_serialize_attr[0] is "path" then
                    if wcp_serialize_attr[1] is "/" then
                        set wcp_serialize_path_ok to yes
                    end
                else if wcp_serialize_attr[0] is "domain" then
                    set wcp_serialize_domain_seen to yes
                end
            end
            if not wcp_serialize_secure_ok then
                give back ""
            end
            if starts_with(wcp_serialize_trimmed_name, "__Host-") then
                if wcp_serialize_domain_seen or not wcp_serialize_path_ok then
                    give back ""
                end
                if _first_option(wcp_serialize_options, ["domain", "Domain"], nothing) is not nothing then
                    give back ""
                end
                if _structured_mentions_domain(wcp_serialize_extra) then
                    give back ""
                end
            end
        end
        give back text.join(wcp_serialize_state.chunks, "; ")
    end
    to format_set_cookie(name, value, options)
        give back serialize_cookie(name, value, options)
    end
end
